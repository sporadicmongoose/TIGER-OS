; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; parted.asm - Partitions (0.750; docs/partitions.md): a drive's partition
; table shown, as GParted or KDE Partition Manager shows one. An
; application kept as a SYSTEM file, run from Disk Utilities.
;
; Stage 1, the view: a drive picker (the drives of kinds that can hold a
; table: IDE, the MOOH's SD card, the CoCo SDC, DriveWire, the virtual hard
; disk), the device drawn as one bar of its partitions and free space to
; scale, and a list: each partition's name, type and size, then free space
; between them; the selected one's ID, start, size and the drive using it
; below.
;
; Stage 2 (2026-12-19): New (on free space: a name and a size asked),
; Delete, Name and Type (each press the next type) change the table in
; memory only; Undo takes the last change back (4 deep); Apply writes the
; table and gives each new TIGER or NitrOS-9 partition an empty RBF volume,
; each new swap partition its header. A partition a drive is using cannot
; be deleted or retyped. (2026-12-27) New on a disk without a table makes an
; empty one, in memory like the rest: Apply writes it. Not on another
; system's disk. (2026-12-30: nor on the device TIGER runs from, all of which
; is its volume then; one with another volume is asked about: Apply writes over
; its first sector.) Next: Resize and Move.
;
; Started by Install TIGER (utilCmd PT_RET), Close goes back to it.
;
; The device's sector 0 is read with the drive's partition start set to 0
; for the moment (the Kernal's dv_part), then put back.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"
                include "devtab.inc"
                include "aksyms.inc"

WX0             equ     4               ; the window
WX1             equ     251
WY0             equ     4
WY1             equ     187
BX0             equ     12              ; the bar
BX1             equ     243
BW              equ     BX1-BX0-1       ; its inside's width
BY0             equ     34
BY1             equ     52
HY              equ     64              ; the list's heading (a baseline)
RY              equ     76              ; its first row's baseline
RH              equ     11
NROW            equ     8
CX_NAME         equ     12              ; its columns
CX_TYPE         equ     100
CX_SIZE         equ     150
CX_USE          equ     200
DY              equ     166             ; the detail line
PT_MAX          equ     7
PT_RET          equ     $49             ; (apps/instui.inc)
P_FIRST         equ     64              ; a table's first free sector (a GPT's
                                        ;   place, 1-33, left: docs/gpt-standard.md)
PT_TIGER        equ     $54
PT_NITROS       equ     $4F
PT_RSDOS        equ     $52
PT_SWAP         equ     $82

; the data, after the module
BUF             equ     0               ; the device's sector 0
ROWS            equ     256             ; rows: entry (0-6, $FF free), start
ROWSZ           equ     7               ;   (3), size (3)
UNDO            equ     256+ROWSZ*16    ; (2026-12-19) the table before each
NUNDO           equ     4               ;   change, 4 deep; Apply's sector
DATSZ           equ     UNDO+256*NUNDO  ;   buffer afterwards
BTY0            equ     169             ; the buttons' row
BTY1            equ     183
BTX0            equ     10              ; the first's left, the step, width
BTDX            equ     34
BTW             equ     31
NBTN            equ     7
NDIR            equ     4               ; a new volume's root directory

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     DATSZ
mod_name        fcs     "Partitions"

;----------------------------------------------------------------------
app_start       lda     utilCmd
                clr     utilCmd
                cmpa    #PT_RET
                bne     as_n
                inc     p_ret,pcr
as_n            clr     p_sel,pcr
                lbsr    p_drives        ; the drives that can hold a table
                tst     p_nd,pcr
                bne     as_d
                leax    dlg_none,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop
as_d            lda     utilDrive       ; the deskTop's drive, if one of them
                anda    #3
                clr     p_di,pcr
                leax    p_dl,pcr
                ldb     p_nd,pcr
as_f            cmpa    ,x+
                beq     as_g
                inc     p_di,pcr
                decb
                bne     as_f
                clr     p_di,pcr
as_g            lbsr    p_load
                lbsr    p_draw
                leax    p_click,pcr
                stx     otherPressVec
                leax    p_key,pcr
                stx     keyVector
                rts

; the drives of the kinds that can hold a table: p_dl, p_nd
p_drives        clr     p_nd,pcr
                leau    p_dl,pcr
                ldx     #driveType
                clrb
pd_l            lda     b,x
                anda    #DRV_KIND
                beq     pd_n            ; (a floppy)
                cmpa    #DRK_PSG
                bhs     pd_n            ; (a RAM disk)
                stb     ,u+
                inc     p_nd,pcr
pd_n            incb
                cmpb    numDrives
                blo     pd_l
                rts

;----------------------------------------------------------------------
; p_load: the drive p_dl[p_di]'s sector 0 into BUF (its partition start set
; to 0 meanwhile), then the rows (p_rows)
;----------------------------------------------------------------------
p_load          ldb     p_di,pcr
                leax    p_dl,pcr
                lda     b,x
                sta     p_drv,pcr
                jsr     SetDevice
                lda     p_drv,pcr       ; its partition start, kept
                ldb     #3
                mul
                ldx     #dv_part
                abx
                stx     p_pp,pcr
                ldd     ,x
                std     p_ps,pcr
                lda     2,x
                sta     p_ps+2,pcr
                clr     ,x
                clr     1,x
                clr     2,x
                leax    mod_end+BUF,pcr
                clr     ,x
                ldd     #0
                jsr     ReadLSN
                pshs    cc
                ldx     p_pp,pcr        ; put back
                ldd     p_ps,pcr
                std     ,x
                lda     p_ps+2,pcr
                sta     2,x
                puls    cc
                pshs    cc              ; (2026-12-19) the caches forget the
                jsr     xc_inval        ;   drive: sector 0 was read as its
                puls    cc              ;   LSN 0
                clr     p_frn,pcr
                bcs     pl_f
                bsr     p_mark
                bne     pl_x
                lda     p_ps,pcr        ; no table, and Drivers found another
                inca                    ;   system's ($FF0000): left alone
                bne     pl_x
pl_f            clr     p_tab,pcr
                inc     p_frn,pcr
pl_x            clr     p_sel,pcr
                clr     p_nu,pcr        ; (a new drive: nothing pending)
                clr     p_newm,pcr
                ;
                bra     p_rows
; p_mark: p_tab = 1 if BUF holds a table (Z clear), else 0
p_mark          clr     p_tab,pcr
                leax    mod_end+BUF,pcr
                ldd     ,x
                cmpd    #$5450          ; "TP"
                bne     pmk_x
                ldd     2,x
                cmpd    #$5431          ; "T1"
                bne     pmk_x
                inc     p_tab,pcr
pmk_x           tst     p_tab,pcr
                rts

; p_rows: the table's entries in order of their start, with the free space
; between and after them (the device's size from the table)
p_rows          clr     p_nr,pcr
                tst     p_tab,pcr
                lbeq    pr_x
                ldd     #0              ; the next sector to account for: P_FIRST
                std     p_at,pcr        ;   (sector 0 is the table)
                lda     #P_FIRST
                sta     p_at+2,pcr
                clr     p_done,pcr      ; (entries placed: a bit each)
pr_l            lbsr    pr_next         ; the lowest start not yet placed
                bcs     pr_end
                pshs    a,x
                lbsr    pr_gap          ; free space before it
                puls    a,x
                lbsr    pr_put          ; it
                bra     pr_l
pr_end          leax    mod_end+BUF+6,pcr ; free space to the device's end
                lbsr    pr_gap2
pr_x            rts

; pr_next: X -> the unplaced entry with the lowest start, A = its index,
; set placed; carry set: none
pr_next         lda     #$FF
                sta     p_bi,pcr
                leax    mod_end+BUF+$20,pcr
                clrb
pn_l            cmpb    mod_end+BUF+5,pcr
                bhs     pn_d
                cmpb    #PT_MAX
                bhs     pn_d
                tst     ,x              ; (empty)
                beq     pn_s
                lda     #1              ; placed already?
                pshs    b
pn_b            tstb
                beq     pn_bt
                lsla
                decb
                bra     pn_b
pn_bt           puls    b
                bita    p_done,pcr
                bne     pn_s
                tst     p_bi,pcr        ; lower than the best so far?
                bmi     pn_t
                pshs    x
                ldy     p_bx,pcr
                ldd     2,x
                cmpd    2,y
                bhi     pn_nt
                blo     pn_t2
                lda     4,x
                cmpa    4,y
                bhs     pn_nt
pn_t2           puls    x
                bra     pn_t
pn_nt           puls    x
                bra     pn_s
pn_t            stb     p_bi,pcr
                stx     p_bx,pcr
pn_s            leax    32,x
                incb
                bra     pn_l
pn_d            lda     p_bi,pcr
                bmi     pn_no
                ldb     #1
                tfr     a,b
                lda     #1
pn_m            tstb
                beq     pn_md
                lsla
                decb
                bra     pn_m
pn_md           ora     p_done,pcr
                sta     p_done,pcr
                ldx     p_bx,pcr
                lda     p_bi,pcr
                andcc   #$FE
                rts
pn_no           orcc    #1
                rts

; pr_gap: X -> an entry: a free row from p_at to its start, if any
pr_gap          leax    2,x
pr_gap2         pshs    x               ; (X -> a 3-byte end)
                ldd     1,x             ; the end - p_at
                subd    p_at+1,pcr
                std     p_tmp+1,pcr
                lda     ,x
                sbca    p_at,pcr
                sta     p_tmp,pcr
                bcs     pg_x            ; (overlapping: none)
                ora     p_tmp+1,pcr
                ora     p_tmp+2,pcr
                beq     pg_x
                lbsr    pr_row          ; a free row: p_at, p_tmp
                lda     #$FF
                sta     ,y
                ldd     p_at,pcr
                std     1,y
                lda     p_at+2,pcr
                sta     3,y
                ldd     p_tmp,pcr
                std     4,y
                lda     p_tmp+2,pcr
                sta     6,y
pg_x            puls    x,pc

; pr_put: X -> entry A: its row; p_at past it
pr_put          pshs    a
                lbsr    pr_row
                puls    a
                sta     ,y
                ldd     2,x
                std     1,y
                lda     4,x
                sta     3,y
                ldd     5,x
                std     4,y
                lda     7,x
                sta     6,y
                ldd     3,x             ; p_at = start + size
                addd    6,x
                std     p_at+1,pcr
                lda     2,x
                adca    5,x
                sta     p_at,pcr
                rts

; pr_row: Y -> the next row (p_nr counted; 7 entries make 15 at most)
pr_row          lda     p_nr,pcr
                ldb     #ROWSZ
                mul
                leay    mod_end+ROWS,pcr
                leay    d,y
                inc     p_nr,pcr
                rts

;----------------------------------------------------------------------
; drawing
;----------------------------------------------------------------------
p_draw          lda     #0              ; the screen cleared
                jsr     SetPattern
                clr     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                lda     #WY0
                sta     <r2L
                lda     #WY1
                sta     <r2H
                ldd     #WX0
                std     <r3
                ldd     #WX1
                std     <r4
                leax    s_title,pcr
                UI      UI_WIN
                ldy     #CX_NAME        ; "Drive: HD0:"
                lda     #26
                leax    s_drive,pcr
                lbsr    text
                lda     p_drv,pcr
                leax    p_nm,pcr
                lbsr    sn_put
                ldy     #48
                lda     #26
                leax    p_nm,pcr
                lbsr    text
                lda     #17             ; the drive buttons: < >
                sta     <r2L
                lda     #28
                sta     <r2H
                ldd     #80
                std     <r3
                ldd     #92
                std     <r4
                ldb     p_nd,pcr
                cmpb    #2
                blo     pdw_1
                clrb
                bra     pdw_2
pdw_1           ldb     #2
pdw_2           pshs    b
                leax    s_lt,pcr
                UI      UI_LBTN
                ldd     #96
                std     <r3
                ldd     #108
                std     <r4
                puls    b
                leax    s_gt,pcr
                UI      UI_LBTN
                tst     p_tab,pcr       ; the disk's ID, or "no table"
                bne     pdw_t
                leax    s_frn1,pcr
                leau    s_frn2,pcr
                tst     p_frn,pcr
                bne     pdw_n
                leax    s_notab3,pcr
                ldy     #CX_NAME
                lda     #70
                lbsr    text
                leax    s_notab,pcr
                leau    s_notab2,pcr
pdw_n           pshs    u
                ldy     #CX_NAME
                lda     #46
                lbsr    text
                puls    x
                ldy     #CX_NAME
                lda     #58
                lbsr    text
                lbra    pdw_b
pdw_t           ldy     #124
                lda     #26
                leax    s_diskid,pcr
                lbsr    text
                leax    mod_end+BUF+9,pcr
                lbsr    hexid
                ldy     #172
                lda     #26
                leax    p_str,pcr
                lbsr    text
                lbsr    p_bar
                ldy     #CX_NAME        ; the list's heading
                lda     #HY
                leax    s_hname,pcr
                lbsr    text
                ldy     #CX_TYPE
                lda     #HY
                leax    s_htype,pcr
                lbsr    text
                ldy     #CX_SIZE
                lda     #HY
                leax    s_hsize,pcr
                lbsr    text
                ldy     #CX_USE
                lda     #HY
                leax    s_huse,pcr
                lbsr    text
                lda     #HY+2
                ldx     #CX_NAME
                ldy     #BX1
                lbsr    hline
                clr     p_i,pcr
pdw_r           lda     p_i,pcr
                cmpa    p_nr,pcr
                bhs     pdw_s
                cmpa    #NROW
                bhs     pdw_s
                lbsr    p_row
                inc     p_i,pcr
                bra     pdw_r
pdw_s           lbsr    p_seln          ; the selection
pdw_b           lbra    p_btns          ; the buttons

; p_bar: the device as one bar: each row to scale, its type's pattern
p_bar           clra
                jsr     SetPattern
                lda     #BY0
                sta     <r2L
                lda     #BY1
                sta     <r2H
                ldd     #BX0
                std     <r3
                ldd     #BX1
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                clr     p_i,pcr
pb_l            lda     p_i,pcr
                cmpa    p_nr,pcr
                bhs     pb_x
                lbsr    p_rowy          ; Y -> the row
                lda     ,y
                bmi     pb_n            ; (free: white)
                lbsr    p_ent           ; X -> its entry
                lda     ,x
                lbsr    tpat
                jsr     SetPattern
                lbsr    p_rowy          ; (SetPattern does not keep Y)
                leax    1,y             ; its left: BX0+1 + start * BW / total
                lbsr    p_scale
                addd    #BX0+1
                std     <r3
                lbsr    p_rowy
                ldd     2,y             ; its right: (start + size) ...
                addd    5,y
                std     p_tmp+1,pcr
                lda     1,y
                adca    4,y
                sta     p_tmp,pcr
                leax    p_tmp,pcr
                lbsr    p_scale
                addd    #BX0
                std     <r4
                cmpd    <r3             ; (at least a pixel)
                bhs     pb_w
                ldd     <r3
                std     <r4
pb_w            lda     #BY0+1
                sta     <r2L
                lda     #BY1-1
                sta     <r2H
                jsr     Rectangle
                lda     #$FF            ; its edges
                jsr     FrameRectangle
pb_n            inc     p_i,pcr
                bra     pb_l
pb_x            rts

; p_scale: X -> 3 bytes (sectors) -> D = them * BW / the device's sectors
p_scale         pshs    x,y
                ldd     1,x             ; n and the total, shifted down
                std     p_n+1,pcr       ;   together until the total < $8000
                lda     ,x
                sta     p_n,pcr
                ldd     mod_end+BUF+7,pcr
                std     p_t+1,pcr
                lda     mod_end+BUF+6,pcr
                sta     p_t,pcr
ps_s            tst     p_t,pcr
                bne     ps_sh
                lda     p_t+1,pcr
                bita    #$80
                beq     ps_m
ps_sh           lsr     p_t,pcr
                ror     p_t+1,pcr
                ror     p_t+2,pcr
                lsr     p_n,pcr
                ror     p_n+1,pcr
                ror     p_n+2,pcr
                bra     ps_s
ps_m            ldd     p_t+1,pcr       ; (0: none)
                beq     ps_z
                lda     p_n+2,pcr       ; n (16 bits now) * BW, 24 bits
                ldb     #BW
                mul
                std     p_m+1,pcr
                clr     p_m,pcr
                lda     p_n+1,pcr
                ldb     #BW
                mul
                addd    p_m,pcr
                std     p_m,pcr
                ldd     #0              ; / the total: subtracted, counted
ps_d            pshs    d
                ldd     p_m+1,pcr
                subd    p_t+1,pcr
                std     p_q,pcr
                lda     p_m,pcr
                sbca    #0
                bcs     ps_e
                sta     p_m,pcr
                ldd     p_q,pcr
                std     p_m+1,pcr
                puls    d
                addd    #1
                cmpd    #BW
                blo     ps_d
                puls    x,y,pc
ps_e            puls    d
                puls    x,y,pc
ps_z            ldd     #0
                puls    x,y,pc

; tpat: A = a type ID -> A = its pattern in the bar
tpat            cmpa    #PT_TIGER
                bne     tp_n
                lda     #1              ; (black)
                rts
tp_n            cmpa    #PT_NITROS
                bne     tp_r
                lda     #2
                rts
tp_r            cmpa    #PT_RSDOS
                bne     tp_s
                lda     #9
                rts
tp_s            cmpa    #PT_SWAP
                bne     tp_o
                lda     #18
                rts
tp_o            lda     #11
                rts

; p_row: row p_i of the list
p_row           lbsr    p_rowy
                lda     p_i,pcr
                ldb     #RH
                mul
                addb    #RY
                stb     p_ry,pcr
                lda     ,y
                bmi     prw_f
                lbsr    p_ent           ; a partition: its name, type
                leax    12,x
                leau    p_str,pcr       ; (16 at most)
                ldb     #16
prw_n           lda     ,x+
                beq     prw_ne
                sta     ,u+
                decb
                bne     prw_n
prw_ne          clr     ,u
                ldy     #CX_NAME
                lda     p_ry,pcr
                leax    p_str,pcr
                lbsr    text
                lbsr    p_rowy
                lda     ,y
                lbsr    p_ent
                lda     ,x
                lbsr    tname
                ldy     #CX_TYPE
                lda     p_ry,pcr
                lbsr    text
                lbsr    p_rowy
                lbsr    p_drvof         ; the drive using it
                bcs     prw_s
                lda     p_uses,pcr
                leax    p_str,pcr
                lbsr    sn_put
                ldy     #CX_USE
                lda     p_ry,pcr
                leax    p_str,pcr
                lbsr    text
                bra     prw_s
prw_f           ldy     #CX_NAME        ; free space
                lda     p_ry,pcr
                leax    s_free,pcr
                lbsr    text
prw_s           ldd     #CX_SIZE        ; its size
                std     p_px,pcr
                lbsr    p_rowy
                leax    4,y
                lbsr    psize
                rts

; p_seln: the selected row inverted, its detail line
p_seln          lda     p_nr,pcr
                beq     psn_x
                lbsr    p_inv
                lda     #DY-8           ; the detail line cleared
                sta     <r2L
                lda     #DY+2
                sta     <r2H
                ldd     #CX_NAME
                std     <r3
                ldd     #186
                std     <r4
                clra
                jsr     SetPattern
                jsr     Rectangle
                lda     p_sel,pcr
                sta     p_i,pcr
                lbsr    p_rowy
                ldy     #CX_NAME        ; "At 4096K  ID 51C9-BC70"
                lda     #DY
                leax    s_start,pcr
                lbsr    text
                lda     #DY
                sta     p_ry,pcr
                ldd     #CX_NAME+16
                std     p_px,pcr
                lbsr    p_rowy
                leax    1,y
                lbsr    psize
                lbsr    p_rowy
                lda     ,y
                bmi     psn_x
                lbsr    p_ent
                leax    8,x
                lbsr    hexid
                ldy     #96
                lda     #DY
                leax    s_id,pcr
                lbsr    text
                ldy     #110
                lda     #DY
                leax    p_str,pcr
                lbsr    text
psn_x           lbra    p_btns

; p_inv: the selected row inverted (again: back)
p_inv           lda     p_sel,pcr
                cmpa    #NROW
                bhs     pi_x
                ldb     #RH
                mul
                addb    #RY-RH+3
                stb     <r2L
                addb    #RH-1
                stb     <r2H
                ldd     #CX_NAME-2
                std     <r3
                ldd     #BX1
                std     <r4
                jsr     InvertRectangle
pi_x            rts

; p_rowy: Y -> row p_i; p_ent: X -> row Y's entry (A = its index)
p_rowy          lda     p_i,pcr
                ldb     #ROWSZ
                mul
                leay    mod_end+ROWS,pcr
                leay    d,y
                rts
p_ent           ldb     #32
                mul
                leax    mod_end+BUF+$20,pcr
                leax    d,x
                rts

; p_drvof: row Y's partition: the drive using it (p_uses); carry set: none
p_drvof         pshs    y
                clr     p_uses,pcr
pdo_l           lda     p_uses,pcr
                cmpa    numDrives
                bhs     pdo_n
                ldx     #driveType      ; of this device's kind
                ldb     p_drv,pcr
                lda     b,x
                anda    #DRV_KIND
                pshs    a
                ldb     p_uses,pcr
                lda     b,x
                anda    #DRV_KIND
                cmpa    ,s+
                bne     pdo_s
                cmpa    #DRK_IDE        ; (another drive of an image kind:
                beq     pdo_k           ;   another image, not this one)
                cmpa    #DRK_MSD
                beq     pdo_k
                lda     p_uses,pcr
                cmpa    p_drv,pcr
                bne     pdo_s
pdo_k           lda     p_uses,pcr      ; starting at it
                ldb     #3
                mul
                ldx     #dv_part
                abx
                ldd     ,x
                cmpd    1,y
                bne     pdo_s
                lda     2,x
                cmpa    3,y
                bne     pdo_s
                puls    y
                andcc   #$FE
                rts
pdo_s           inc     p_uses,pcr
                bra     pdo_l
pdo_n           puls    y
                orcc    #1
                rts

; tname: A = a type ID -> X = its name
tname           leax    s_tiger,pcr
                cmpa    #PT_TIGER
                beq     tn_x
                leax    s_nitros,pcr
                cmpa    #PT_NITROS
                beq     tn_x
                leax    s_rsdos,pcr
                cmpa    #PT_RSDOS
                beq     tn_x
                leax    s_swap,pcr
                cmpa    #PT_SWAP
                beq     tn_x
                leax    s_other,pcr
tn_x            rts

; psize: X -> 3 bytes (sectors): "4096K" or "16M" at p_px on p_ry
psize           ldd     1,x             ; K = sectors / 4
                std     p_n+1,pcr
                lda     ,x
                sta     p_n,pcr
                lsr     p_n,pcr
                ror     p_n+1,pcr
                ror     p_n+2,pcr
                lsr     p_n,pcr
                ror     p_n+1,pcr
                ror     p_n+2,pcr
                leax    s_k,pcr
                tst     p_n,pcr         ; 10,000K or more: M
                bne     psz_m
                ldd     p_n+1,pcr
                cmpd    #10000
                blo     psz_p
psz_m           ldb     #10             ; / 1024
psz_d           lsr     p_n,pcr
                ror     p_n+1,pcr
                ror     p_n+2,pcr
                decb
                bne     psz_d
                leax    s_m,pcr
psz_p           pshs    x
                ldd     p_n+1,pcr
                std     <r0
                ldd     p_px,pcr
                std     <r11
                lda     p_ry,pcr
                sta     <r1H
                lda     #$C0
                jsr     PutDecimal
                puls    x
                stx     <r0
                jmp     PutString

; hexid: X -> 4 bytes -> p_str "XXXX-XXXX"
hexid           leau    p_str,pcr
                ldb     #4
hx_l            lda     ,x
                lsra
                lsra
                lsra
                lsra
                bsr     hx_d
                lda     ,x+
                bsr     hx_d
                cmpb    #3
                bne     hx_n
                lda     #'-
                sta     ,u+
hx_n            decb
                bne     hx_l
                clr     ,u
                rts
hx_d            anda    #$0F
                adda    #'0
                cmpa    #'9
                bls     hx_s
                adda    #'A-'9-1
hx_s            sta     ,u+
                rts

; Y = x, X = a string, A = its baseline
text            sty     <r11
                sta     <r1H
                stx     <r0
                jmp     PutString
; A = the row, X..Y the line
hline           sta     <r11L
                stx     <r3
                sty     <r4
                lda     #$FF
                jmp     HorizontalLine

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
p_click         tst     <mouseData      ; (presses only)
                lbmi    pc_x
                UI      UI_INCLOSE
                bcs     p_quit
                lda     <mouseYPos      ; (2026-12-19) the buttons' row
                cmpa    #BTY0
                blo     pc_nb
                cmpa    #BTY1
                bhi     pc_nb
                ldd     <mouseXPos
                subd    #BTX0
                bcs     pc_x
                tsta
                bne     pc_x
                clra                    ; / BTDX: the button
pc_bd           cmpb    #BTDX
                blo     pc_bt
                subb    #BTDX
                inca
                bra     pc_bd
pc_bt           cmpb    #BTW
                bhs     pc_x
                lbra    p_act
pc_nb
                lda     #17             ; < and >
                sta     <r2L
                lda     #28
                sta     <r2H
                ldd     #80
                std     <r3
                ldd     #92
                std     <r4
                UI      UI_INRECT
                bcs     p_prev
                ldd     #96
                std     <r3
                ldd     #108
                std     <r4
                UI      UI_INRECT
                bcs     p_next
                tst     p_tab,pcr       ; a row of the list
                beq     pc_x
                ldb     <mouseYPos
                subb    #RY-RH+3
                bcs     pc_x
                clra                    ; / RH
pc_dv           cmpb    #RH
                blo     pc_dd
                subb    #RH
                inca
                bra     pc_dv
pc_dd           tfr     a,b
                cmpb    p_nr,pcr
                bhs     pc_x
                cmpb    #NROW
                bhs     pc_x
                tfr     b,a
                lbra    p_pick
pc_x            rts

p_quit          tst     p_ret,pcr
                lbne    pq_i
                jmp     EnterDeskTop
p_prev          lda     p_di,pcr
                bne     pp_d
                lda     p_nd,pcr
pp_d            deca
                bra     p_go
p_next          lda     p_di,pcr
                inca
                cmpa    p_nd,pcr
                blo     p_go
                clra
p_go            cmpa    p_di,pcr
                beq     pc_x
                sta     p_di,pcr
                lbsr    p_load
                lbra    p_draw

; p_pick: A = a row: selected
p_pick          cmpa    p_sel,pcr
                beq     pc_x
                pshs    a
                lbsr    p_inv           ; the old one back
                puls    a
                sta     p_sel,pcr
                lbra    p_seln

p_key           lda     keyData
                cmpa    #KEY_UP
                beq     pk_u
                cmpa    #KEY_DOWN
                beq     pk_d
                cmpa    #KEY_LEFT
                beq     p_prev
                cmpa    #KEY_RIGHT
                beq     p_next
                cmpa    #KEY_STOP
                lbeq    p_quit
                cmpa    #KEY_ESC
                lbeq    p_quit
                leax    p_keys,pcr      ; (2026-12-19) a button's letter
                clrb
pk_l            cmpa    b,x
                beq     pk_b
                incb
                cmpb    #NBTN
                blo     pk_l
                rts
pk_b            tfr     b,a
                lbra    p_act
pk_u            lda     p_sel,pcr
                lbeq    pc_x
                deca
                bra     p_pick
pk_d            lda     p_sel,pcr
                inca
                cmpa    p_nr,pcr
                lbhs    pc_x
                cmpa    #NROW
                lbhs    pc_x
                bra     p_pick


pq_d            jmp     EnterDeskTop
pq_i            clra                    ; Install TIGER again, at this drive
                jsr     SetDevice
                jsr     OpenDisk
                bcs     pq_d
                leax    s_instf,pcr
                stx     <r6
                jsr     FindFile
                bcs     pq_d
                ldx     #dirEntryBuf
                stx     <r9
                clr     <r0L
                lda     p_drv,pcr
                sta     utilDrive
                lda     #PT_RET
                sta     utilCmd
                jsr     td_evict        ; the libraries this used split the
                ldx     #gs_desc        ;   pool: it needs 40 pages in a piece
                jsr     md_free
                lda     ft_desc
                bmi     pq_f
                ldx     #ft_desc
                jsr     md_free
pq_f            lda     ui_desc
                bmi     pq_g
                ldx     #ui_desc
                jsr     md_free
pq_g
                lda     app_h           ; (this one's pages first: 64K)
                jsr     mm_dispose
                lda     #$FF
                sta     app_h
                ldx     #EnterDeskTop
                pshs    x
                jmp     LdApplic

;----------------------------------------------------------------------
; stage 2 (2026-12-19): the buttons and the changes
;----------------------------------------------------------------------
; p_btns: the row of buttons, each dotted when it cannot be had now
p_btns          clr     p_i,pcr
pbt_l           lda     #BTY0
                sta     <r2L
                lda     #BTY1
                sta     <r2H
                lda     p_i,pcr
                ldb     #BTDX
                mul
                addd    #BTX0
                std     <r3
                addd    #BTW-1
                std     <r4
                lda     p_i,pcr
                lbsr    p_can           ; carry clear: it can be had
                ldb     #0
                bcc     pbt_b
                ldb     #2
pbt_b           pshs    b
                lda     p_i,pcr
                lsla
                leax    p_blab,pcr
                ldd     a,x
                leax    mod_start,pcr
                leax    d,x
                puls    b
                UI      UI_LBTN
                inc     p_i,pcr
                lda     p_i,pcr
                cmpa    #NBTN
                blo     pbt_l
                rts

; p_can: A = a button: carry clear if it can be had now
p_can           cmpa    #6              ; Close: always
                beq     pcn_y
                cmpa    #4              ; Undo, Apply: something to do
                blo     pcn_r
                tst     p_nu,pcr
                beq     pcn_n
pcn_y           andcc   #$FE
                rts
pcn_r           tst     p_tab,pcr       ; the rest: a table and a row
                bne     pcn_t
                tsta                    ; New: a table, on no one else's disk
                bne     pcn_n
                tst     p_frn,pcr
                bne     pcn_n
                bsr     p_issys         ; (nor TIGER's own)
                beq     pcn_n
                bra     pcn_y
pcn_t
                tst     p_nr,pcr
                beq     pcn_n
                pshs    a
                lda     p_sel,pcr
                sta     p_i2,pcr
                lbsr    p_sely          ; Y -> the selected row
                puls    a
                tsta
                bne     pcn_p
                tst     ,y              ; New: free space, a slot
                bpl     pcn_n
                lbsr    p_slot
                rts                     ; (its carry)
pcn_p           tst     ,y              ; the others: a partition
                bmi     pcn_n
                cmpa    #2              ; Name: any
                beq     pcn_y
                lbsr    p_drvof         ; Delete, Type: none in use
                bcc     pcn_n
                bra     pcn_y
pcn_n           orcc    #1
                rts

; p_issys: Z set: the device shown is the one TIGER runs from (all IDE drives
; and all of the MOOH's are partitions of one device, as p_drvof has it)
p_issys         lda     sysDrv
                cmpa    p_drv,pcr
                beq     pis_x
                ldx     #driveType
                ldb     p_drv,pcr
                ldb     b,x
                andb    #DRV_KIND
                cmpb    #DRK_IDE
                beq     pis_k
                cmpb    #DRK_MSD
                bne     pis_x
pis_k           pshs    b
                lda     a,x
                anda    #DRV_KIND
                cmpa    ,s+
pis_x           rts

; p_sely: Y -> the selected row (p_rowy keeps p_i)
p_sely          lda     p_i,pcr
                pshs    a
                lda     p_sel,pcr
                sta     p_i,pcr
                lbsr    p_rowy
                puls    a
                sta     p_i,pcr
                rts

; p_slot: A = a free entry's index (an empty one, else the next); carry
; set: the table is full
p_slot          leax    mod_end+BUF+$20,pcr
                clra
psl_l           cmpa    mod_end+BUF+5,pcr
                bhs     psl_e
                tst     ,x
                beq     psl_y
                leax    32,x
                inca
                bra     psl_l
psl_e           cmpa    #PT_MAX
                bhs     pcn_n
psl_y           andcc   #$FE
                rts

; p_act: A = a button: done, if it can be had
p_act           pshs    a
                lbsr    p_can
                puls    a
                bcs     pa_x
                lsla
                leax    p_acts,pcr
                ldd     a,x
                leax    mod_start,pcr
                jmp     d,x
pa_x            rts

; p_snap: the table kept for Undo (the oldest let go past 4)
p_snap          lda     p_nu,pcr
                cmpa    #NUNDO
                blo     psn_k
                leax    mod_end+UNDO+256,pcr ; the oldest out
                leay    mod_end+UNDO,pcr
                ldb     #NUNDO-1
psn_s           pshs    b
                lbsr    cp256
                puls    b
                decb
                bne     psn_s
                leax    p_un,pcr
                ldd     1,x
                std     ,x
                lda     3,x
                sta     2,x
                dec     p_nu,pcr
psn_k           lda     p_nu,pcr
                leax    p_un,pcr
                ldb     p_newm,pcr
                stb     a,x
                ldb     #0
                tfr     d,y             ; Y = its place (A * 256)
                leax    mod_end+UNDO,pcr
                leay    d,x
                leax    mod_end+BUF,pcr
                lbsr    cp256
                inc     p_nu,pcr
                rts

; cp256: 256 bytes X -> Y (both moved past them)
cp256           clrb
cp_l            lda     ,x+
                sta     ,y+
                decb
                bne     cp_l
                rts

; after a change: the rows again, the screen
p_redo          lda     p_sel,pcr
                pshs    a
                lbsr    p_rows
                puls    a
                cmpa    p_nr,pcr
                blo     prd_s
                clra
prd_s           sta     p_sel,pcr
                lbra    p_draw

; Undo
p_undo          dec     p_nu,pcr
                lda     p_nu,pcr
                leax    p_un,pcr
                ldb     a,x
                stb     p_newm,pcr
                ldb     #0
                leax    mod_end+UNDO,pcr
                leax    d,x
                leay    mod_end+BUF,pcr
                lbsr    cp256
                lbsr    p_mark          ; (before there was a table)
                bra     p_redo

; p_selent: X -> the selected row's entry, A = its index
p_selent        lbsr    p_sely
                lda     ,y
                pshs    a
                lbsr    p_ent
                puls    a,pc

; Delete
p_del           lbsr    p_snap
                bsr     p_selent
                lbsr    bitof           ; not new any more
                coma
                anda    p_newm,pcr
                sta     p_newm,pcr
                ldb     #32
pd_c            clr     ,x+
                decb
                bne     pd_c
pd_t            lda     mod_end+BUF+5,pcr ; empty entries off the end
                beq     p_redo
                deca
                ldb     #32
                mul
                leax    mod_end+BUF+$20,pcr
                tst     d,x
                bne     p_redo
                dec     mod_end+BUF+5,pcr
                bra     pd_t

; Type: the next of TIGER, NitrOS-9, RS-DOS, swap
p_type          lbsr    p_snap
                bsr     p_selent
                leay    p_tcyc,pcr
                lda     ,x
pt_l            cmpa    ,y+
                beq     pt_f
                tst     ,y
                bne     pt_l
                leay    p_tcyc,pcr      ; (another: TIGER)
                lda     ,y
                bra     pt_s
pt_f            lda     ,y
                bne     pt_s
                lda     p_tcyc,pcr
pt_s            sta     ,x
                lbra    p_redo

; Name: asked, the old one offered
p_name          bsr     p_selent
                stx     p_ex,pcr
                leax    12,x            ; the old name into p_in
                lbsr    nm_in
                lbsr    ask_nm
                bcs     pn_x2
                lbsr    p_snap
                ldx     p_ex,pcr
                leax    12,x
                lbsr    nm_out
                lbra    p_redo
pn_x2           lbra    p_draw

; an empty table on a disk without one: its sectors found by reading (24
; bits, through the drive's partition start), the largest that answers
p_mktab         lda     p_drv,pcr
                jsr     SetDevice
                jsr     OpenDisk        ; (2026-12-30) a volume on it: asked
                bcs     pmt_go
                leax    dlg_vol,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                lbne    p_draw
pmt_go
                lbsr    pp_zero
                leax    p_tmp,pcr
                clr     ,x
                clr     1,x
                clr     2,x
                ldy     #0              ; Y: the bit's place, from the top
pmt_l           ldx     p_pp,pcr        ; the sector tried: found so far with
                ldd     p_tmp,pcr       ;   this bit
                std     ,x
                lda     p_tmp+2,pcr
                sta     2,x
                lbsr    pmt_bit         ; A = its mask, B = its byte
                ora     b,x
                sta     b,x
                pshs    y
                leax    mod_end+UNDO,pcr
                ldd     #0
                jsr     ReadLSN
                puls    y
                bcs     pmt_n
                ldx     p_pp,pcr
                ldd     ,x
                std     p_tmp,pcr
                lda     2,x
                sta     p_tmp+2,pcr
pmt_n           leay    1,y
                cmpy    #24
                blo     pmt_l
                lbsr    pp_back
                ldd     p_tmp+1,pcr     ; how many: one more
                addd    #1
                std     p_tmp+1,pcr
                bcc     pmt_1
                inc     p_tmp,pcr
pmt_1           lda     p_tmp,pcr       ; (under 1K sectors: no use)
                bne     pmt_2
                ldd     p_tmp+1,pcr
                cmpd    #1024
                lblo    p_draw
pmt_2           lbsr    p_snap          ; Undo: no table again
                leax    mod_end+BUF,pcr
                clrb
pmt_c           clr     ,x+
                decb
                bne     pmt_c
                leax    mod_end+BUF,pcr
                ldd     #$5450          ; "TPT1", version 1, no entries
                std     ,x
                ldd     #$5431
                std     2,x
                lda     #1
                sta     4,x
                ldd     p_tmp,pcr
                std     6,x
                lda     p_tmp+2,pcr
                sta     8,x
                ldd     k_ticks         ; its ID
                std     9,x
                eora    <mouseXPos+1
                eorb    year
                std     11,x
                inc     p_tab,pcr
                lbra    p_redo
; pmt_bit: Y = 0-23 -> A = the bit's mask, B = its byte (0-2)
pmt_bit         tfr     y,d
                pshs    b
                lsrb
                lsrb
                lsrb
                pshs    b
                ldb     1,s
                andb    #7
                lda     #$80
pmb_l           tstb
                beq     pmb_x
                lsra
                decb
                bra     pmb_l
pmb_x           puls    b
                leas    1,s
                rts

; New: on the selected free space, a name and a size asked; without a table:
; the table
p_new           tst     p_tab,pcr
                lbeq    p_mktab
                lbsr    p_sely
                sty     p_ey,pcr
                leax    s_newnm,pcr     ; "WORK"
                lbsr    nm_in
                lbsr    ask_nm
                lbcs    pn_x2
                ldy     p_ey,pcr        ; the size offered: all of it, in K
                ldd     5,y
                std     p_n+1,pcr
                lda     4,y
                sta     p_n,pcr
                lbsr    p_k             ; (D = K, at most 65535)
                lbsr    dec_in
                leax    p_in2,pcr
                stx     <a3
                leax    dlg_size,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #CANCEL
                lbeq    pn_x2
                lbsr    dec_out         ; D = K asked (0: all)
                clr     p_n,pcr
                lslb                    ; sectors = K * 4 (to 18 bits)
                rola
                rol     p_n,pcr         ; (p_n's top: 0, then the carries)
                lslb
                rola
                rol     p_n,pcr
                std     p_n+1,pcr
                lda     p_n,pcr
                anda    #3
                sta     p_n,pcr
                ora     p_n+1,pcr
                ora     p_n+2,pcr
                beq     pnw_all
                ldy     p_ey,pcr        ; no more than the free space
                ldd     p_n+1,pcr
                subd    5,y
                lda     p_n,pcr
                sbca    4,y
                bcs     pnw_ok
pnw_all         ldy     p_ey,pcr
                ldd     5,y
                std     p_n+1,pcr
                lda     4,y
                sta     p_n,pcr
pnw_ok          lbsr    p_snap
                lbsr    p_slot          ; the entry
                pshs    a
                cmpa    mod_end+BUF+5,pcr
                blo     pnw_e
                inca
                sta     mod_end+BUF+5,pcr
pnw_e           lda     ,s
                lbsr    p_ent
                ldb     #32
pnw_c           clr     ,x+
                decb
                bne     pnw_c
                leax    -32,x
                lda     #PT_TIGER
                sta     ,x
                ldy     p_ey,pcr        ; start: the free space's
                ldd     1,y
                std     2,x
                lda     3,y
                sta     4,x
                ldd     p_n,pcr         ; size
                std     5,x
                lda     p_n+2,pcr
                sta     7,x
                ldd     k_ticks         ; an ID
                std     8,x
                eora    <mouseXPos+1
                eorb    year
                addd    p_n+1,pcr
                std     10,x
                leax    12,x
                lbsr    nm_out
                puls    a
                lbsr    bitof           ; new: a volume on Apply
                ora     p_newm,pcr
                sta     p_newm,pcr
                lbra    p_redo

; Apply: asked, then the table written, the new partitions' contents
; (2026-12-27) Not on a drive shared with other systems: one with a GPT (the
; table's byte $0D is 1), or a partition of a type that is not TIGER's to make.
; A PC's own table stands in sector 0's second half, which the write below
; would clear (the drivers write 256 bytes of each sector, the rest zeros).
p_apply         lda     mod_end+BUF+$0D,pcr
                lbne    pap_sh
                leax    mod_end+BUF+$20,pcr
                ldb     #PT_MAX
pas_l           lda     ,x
                beq     pas_n
                cmpa    #PT_TIGER
                beq     pas_n
                cmpa    #PT_NITROS
                beq     pas_n
                cmpa    #PT_RSDOS
                beq     pas_n
                cmpa    #PT_SWAP
                lbne    pap_sh
pas_n           leax    32,x
                decb
                bne     pas_l
                leax    dlg_apply,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OK
                lbne    p_draw
                lda     p_drv,pcr
                jsr     SetDevice
                lbsr    pp_zero         ; the device's sector 0
                leax    mod_end+BUF,pcr
                ldd     #0
                jsr     WriteLSN
                lbsr    pp_back
                bcs     pap_e
                clr     p_i2,pcr        ; each new partition
pap_l           lda     p_i2,pcr
                cmpa    #PT_MAX
                bhs     pap_d
                lbsr    bitof
                bita    p_newm,pcr
                beq     pap_n
                lda     p_i2,pcr
                lbsr    p_ent
                stx     p_ex,pcr
                lda     ,x
                cmpa    #PT_TIGER
                beq     pap_v
                cmpa    #PT_NITROS
                beq     pap_v
                cmpa    #PT_SWAP
                bne     pap_n
                lbsr    mkswap
                bra     pap_c
pap_v           lbsr    mkvol
pap_c           bcs     pap_e
pap_n           inc     p_i2,pcr
                bra     pap_l
pap_d           clr     p_nu,pcr
                clr     p_newm,pcr
                tst     p_ret,pcr       ; (Install TIGER uses them at once)
                bne     pap_d2
                leax    dlg_done,pcr
                stx     <r0
                jsr     DoDlgBox
pap_d2
                lbsr    p_load
                lbra    p_draw
pap_sh          leax    dlg_shr,pcr
                stx     <r0
                jsr     DoDlgBox
                lbra    p_draw
pap_e           leax    dlg_err,pcr
                stx     <r0
                jsr     DoDlgBox
                lbsr    p_load
                lbra    p_draw

; pp_zero: the drive's partition start kept, set to 0; pp_back: put back
; (the caches told: its sectors are not what they were); the carry kept
pp_zero         lda     p_drv,pcr
                ldb     #3
                mul
                ldx     #dv_part
                abx
                stx     p_pp,pcr
                ldd     ,x
                std     p_ps,pcr
                lda     2,x
                sta     p_ps+2,pcr
                clr     ,x
                clr     1,x
                clr     2,x
                rts
pp_back         pshs    cc
                ldx     p_pp,pcr
                ldd     p_ps,pcr
                std     ,x
                lda     p_ps+2,pcr
                sta     2,x
                jsr     xc_inval
                puls    cc,pc
; pp_to: the drive's partition start = entry p_ex's (kept first)
pp_to           bsr     pp_zero
                ldy     p_ex,pcr
                ldx     p_pp,pcr
                ldd     2,y
                std     ,x
                lda     4,y
                sta     2,x
                rts

; mkswap: entry p_ex: its first sector the swap header, no slots yet
mkswap          bsr     pp_to
                lbsr    sclr
                leau    s_swhdr,pcr
                ldb     #9
msw_l           lda     ,u+
                sta     ,x+
                decb
                bne     msw_l
                ldd     #0
                lbsr    wsec
                bra     pp_back

; mkvol: entry p_ex: an empty RBF volume as Format makes one (LSN 0, the
; allocation map, the root directory: its descriptor and NDIR sectors)
mkvol           bsr     pp_to
                ldy     p_ex,pcr        ; its sectors, at most 65535
                ldd     6,y
                tst     5,y
                beq     mv_1
                ldd     #$FFFF
mv_1            std     f_tot,pcr
                addd    #7              ; map bytes = (total + 7) / 8
                rora
                rorb
                lsra
                rorb
                lsra
                rorb
                std     f_mapb,pcr
                addd    #255            ; its sectors
                sta     f_maps,pcr
                inca                    ; the root's descriptor after them
                tfr     a,b
                clra
                std     f_root,pcr
                addd    #1+NDIR
                std     f_used,pcr
                lbsr    sclr            ; LSN 0
                ldd     f_tot,pcr
                std     1,x             ; DD.TOT
                lda     #18
                sta     3,x             ; DD.TKS
                ldd     f_mapb,pcr
                std     4,x             ; DD.MAP
                ldd     #1
                std     6,x             ; DD.BIT
                ldd     f_root,pcr
                std     9,x             ; DD.DIR
                lda     #$FF
                sta     $0D,x           ; DD.ATT
                ldd     k_ticks
                std     $0E,x           ; DD.DSK
                ldd     #18
                std     $11,x           ; DD.SPT
                leay    $1A,x           ; DD.DAT
                lbsr    date5
                leay    $1F,x           ; DD.NAM, bit 7 on its last
                ldu     p_ex,pcr
                leau    12,u
                ldb     #16
mv_n            lda     ,u+
                beq     mv_ne
                cmpa    #' '
                bne     mv_nc
                lda     #'_
mv_nc           sta     ,y+
                decb
                bne     mv_n
mv_ne           cmpb    #16
                bne     mv_nb
                ldd     #$5449          ; (no name: TIGER)
                std     ,y++
                ldd     #$4745
                std     ,y++
                lda     #'R
                sta     ,y+
mv_nb           lda     -1,y
                ora     #$80
                sta     -1,y
                ldd     #0
                lbsr    wsec
                lbcs    mv_x
                clr     f_k,pcr         ; the map, a sector at a time
mv_m            lbsr    sclr
                clr     f_bi,pcr
mv_mb           lda     f_k,pcr
                ldb     f_bi,pcr
                std     f_g,pcr
                cmpd    f_mapb,pcr
                bhs     mv_ff
                clr     f_v,pcr
                lda     #8
                sta     f_nn,pcr
                ldd     f_g,pcr
                lslb
                rola
                lslb
                rola
                lslb
                rola
                std     f_l,pcr
mv_bit          lsl     f_v,pcr
                ldd     f_l,pcr
                cmpd    f_used,pcr
                blo     mv_set
                cmpd    f_tot,pcr
                blo     mv_nb2
mv_set          inc     f_v,pcr
mv_nb2          ldd     f_l,pcr
                addd    #1
                std     f_l,pcr
                dec     f_nn,pcr
                bne     mv_bit
                lda     f_v,pcr
                bra     mv_st
mv_ff           lda     #$FF
mv_st           leax    mod_end+UNDO,pcr
                ldb     f_bi,pcr
                abx
                sta     ,x
                inc     f_bi,pcr
                bne     mv_mb
                lda     f_k,pcr
                inca
                tfr     a,b
                clra
                lbsr    wsec
                lbcs    mv_x
                inc     f_k,pcr
                lda     f_k,pcr
                cmpa    f_maps,pcr
                lblo    mv_m
                lbsr    sclr            ; the root's descriptor
                lda     #$BF
                sta     ,x
                leay    3,x
                lbsr    date5
                lda     #1
                sta     8,x
                lda     #64             ; FD.SIZ: . and ..
                sta     12,x
                lda     year
                adda    #100
                sta     13,x
                ldd     month
                std     14,x
                ldd     f_root,pcr
                addd    #1
                std     $11,x
                ldd     #NDIR
                std     $13,x
                ldd     f_root,pcr
                lbsr    wsec
                bcs     mv_x
                lbsr    sclr            ; its first sector: . and ..
                lda     #$AE
                sta     ,x
                ldd     f_root,pcr
                std     30,x
                ldd     #$2EAE
                std     32,x
                ldd     f_root,pcr
                std     32+30,x
                addd    #1
                lbsr    wsec
                bcs     mv_x
                lbsr    sclr            ; the rest empty
                lda     #NDIR-1
                sta     f_nn,pcr
                ldd     f_root,pcr
                addd    #2
mv_d            std     f_l,pcr
                lbsr    wsec
                bcs     mv_x
                ldd     f_l,pcr
                addd    #1
                dec     f_nn,pcr
                bne     mv_d
                andcc   #$FE
mv_x            lbra    pp_back

; sclr: X -> the sector buffer, cleared; wsec: D = an LSN: written there
sclr            leax    mod_end+UNDO,pcr
                clrb
sc_l            clr     ,x+
                decb
                bne     sc_l
                leax    mod_end+UNDO,pcr
                rts
wsec            leax    mod_end+UNDO,pcr
                jsr     WriteLSN
                leax    mod_end+UNDO,pcr
                rts

; date5: Y -> 5 bytes: the date and time, as RBF keeps them
date5           lda     year
                adda    #100
                sta     ,y
                lda     month
                sta     1,y
                lda     day
                sta     2,y
                lda     hour
                sta     3,y
                lda     minutes
                sta     4,y
                rts

; bitof: A = an entry's index -> A = its bit
bitof           pshs    b
                tfr     a,b
                lda     #1
bo_l            tstb
                beq     bo_x
                lsla
                decb
                bra     bo_l
bo_x            puls    b,pc

; nm_in: X -> a name (16 at most) -> p_in, 0-ended; nm_out: p_in -> X (16,
; the rest 0)
nm_in           leau    p_in,pcr
                ldb     #16
ni_l            lda     ,x+
                sta     ,u+
                beq     ni_x
                decb
                bne     ni_l
                clr     ,u
ni_x            rts
nm_out          leau    p_in,pcr
                ldb     #16
no_l            lda     ,u
                beq     no_z
                leau    1,u
no_z            sta     ,x+
                decb
                bne     no_l
                rts

; ask_nm: the name asked into p_in; carry set: cancelled (or empty)
ask_nm          leax    p_in,pcr
                stx     <a3
                leax    dlg_name,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #CANCEL
                beq     an_n
                tst     p_in,pcr
                beq     an_n
                andcc   #$FE
                rts
an_n            orcc    #1
                rts

; p_k: p_n (sectors) -> D = K (sectors / 4), at most 65535
p_k             lda     p_n,pcr
                cmpa    #4
                bhs     pk_max
                ldd     p_n+1,pcr
                lsr     p_n,pcr
                rora
                rorb
                lsr     p_n,pcr
                rora
                rorb
                rts
pk_max          ldd     #$FFFF
                rts

; dec_in: D -> p_in2 in decimal; dec_out: p_in2 -> D (0 if none)
dec_in          leau    p_in2+6,pcr
                clr     ,u
di_l            pshs    u               ; D / 10
                ldu     #0              ; quotient in U, by subtraction
di_d            cmpd    #10
                blo     di_r
                subd    #10
                leau    1,u
                bra     di_d
di_r            tfr     u,x
                puls    u
                addb    #'0
                stb     ,-u
                tfr     x,d
                cmpd    #0
                bne     di_l
                leax    p_in2,pcr       ; moved to the front
di_m            lda     ,u+
                sta     ,x+
                bne     di_m
                rts
dec_out         leax    p_in2,pcr
                ldd     #0
do_l            pshs    d
                lda     ,x+
                suba    #'0
                cmpa    #9
                bhi     do_x
                sta     p_q,pcr
                puls    d
                lslb                    ; D * 10 + the digit
                rola
                pshs    d
                lslb
                rola
                lslb
                rola
                addd    ,s++
                addb    p_q,pcr
                adca    #0
                bra     do_l
do_x            puls    d,pc

dlg_none        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,24
                fdb     s_none1
                fcb     DBTXTSTR,12,36
                fdb     s_none2
                fcb     OK,2,72
                fcb     0

dlg_name        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,20
                fdb     s_askn
                fcb     DBGETSTRING,12,30
                fcb     a3,16
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
dlg_size        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,20
                fdb     s_asks
                fcb     DBTXTSTR,12,32
                fdb     s_asks2
                fcb     DBGETSTRING,12,44
                fcb     a3,6
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
dlg_apply       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,20
                fdb     s_ap1
                fcb     DBTXTSTR,12,32
                fdb     s_ap2
                fcb     DBTXTSTR,12,44
                fdb     s_ap3
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
dlg_done        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,20
                fdb     s_dn1
                fcb     DBTXTSTR,12,32
                fdb     s_dn2
                fcb     OK,16,72
                fcb     0
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,20
                fdb     s_er1
                fcb     DBTXTSTR,12,32
                fdb     s_er2
                fcb     OK,16,72
                fcb     0

dlg_vol         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,20
                fdb     s_vo1
                fcb     DBTXTSTR,12,32
                fdb     s_vo2
                fcb     YES,2,72
                fcb     NO,16,72
                fcb     0
s_vo1           fcn     "There is a disk volume on this"
s_vo2           fcn     "drive. Lose everything on it?"

dlg_shr         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,20
                fdb     s_sh1
                fcb     DBTXTSTR,12,32
                fdb     s_sh2
                fcb     DBTXTSTR,12,44
                fdb     s_sh3
                fcb     OK,16,72
                fcb     0
s_sh1           fcn     "Other systems share this"
s_sh2           fcn     "disk. TIGER cannot change"
s_sh3           fcn     "its table safely yet."

s_title         fcn     "Partitions"
s_drive         fcn     "Drive"
s_lt            fcn     "<"
s_gt            fcn     ">"
s_diskid        fcn     "Disk ID"
s_notab         fcn     "This drive's disk has no partition table:"
s_notab2        fcn     "it is one volume, or empty. New makes a"
s_notab3        fcn     "table: all that is on the disk is lost."
s_frn1          fcn     "Another system uses this disk, or it does"
s_frn2          fcn     "not answer. TIGER leaves it alone."
s_instf         fcn     "Install TIGER"
s_hname         fcn     "Name"
s_htype         fcn     "Type"
s_hsize         fcn     "Size"
s_huse          fcn     "Drive"
s_free          fcn     "(free space)"
s_start         fcn     "At"
s_id            fcn     "ID"
s_close         fcn     "Close"
s_tiger         fcn     "TIGER"
s_nitros        fcn     "NitrOS-9"
s_rsdos         fcn     "RS-DOS"
s_swap          fcn     "Swap"
s_other         fcn     "Other"
s_k             fcn     "K"
s_m             fcn     "M"
s_bnew          fcn     "New"
s_bdel          fcn     "Delete"
s_bname         fcn     "Name"
s_btype         fcn     "Type"
s_bundo         fcn     "Undo"
s_bapply        fcn     "Apply"
p_blab          fdb     s_bnew-mod_start,s_bdel-mod_start,s_bname-mod_start
                fdb     s_btype-mod_start,s_bundo-mod_start
                fdb     s_bapply-mod_start,s_close-mod_start
p_acts          fdb     p_new-mod_start,p_del-mod_start,p_name-mod_start
                fdb     p_type-mod_start,p_undo-mod_start
                fdb     p_apply-mod_start,p_quit-mod_start
p_keys          fcc     "ndrtua"
                fcb     $FF
p_tcyc          fcb     PT_TIGER,PT_NITROS,PT_RSDOS,PT_SWAP,0
s_newnm         fcn     "WORK"
s_askn          fcn     "The partition's name:"
s_asks          fcn     "Its size in K (all the free"
s_asks2         fcn     "space is offered):"
s_ap1           fcn     "Write the new table to the disk?"
s_ap2           fcn     "New partitions get an empty"
s_ap3           fcn     "volume; what was there is lost."
s_dn1           fcn     "The table is written. Restart"
s_dn2           fcn     "to use new partitions."
s_er1           fcn     "The disk could not be written:"
s_er2           fcn     "the changes may be partly done."
s_swhdr         fcc     "TIGERSWP"
                fcb     1
s_none1         fcn     "No drive here can hold partitions:"
s_none2         fcn     "set a hard drive in Settings > Drives."

p_dl            zmb     4               ; the drives that can hold a table
p_nd            fcb     0               ;   how many
p_di            fcb     0               ;   the one shown
p_drv           fcb     0               ; its drive (0-3)
p_pp            fdb     0               ; its dv_part entry
p_ps            zmb     3               ;   its start, kept while reading
p_tab           fcb     0               ; a table read
p_nr            fcb     0               ; rows
p_sel           fcb     0               ; the selected row
p_i             fcb     0
p_ry            fcb     0
p_at            zmb     3
p_tmp           zmb     3
p_done          fcb     0
p_bi            fcb     0
p_bx            fdb     0
p_n             zmb     3
p_t             zmb     3
p_m             zmb     3
p_q             fdb     0
p_uses          fcb     0
p_px            fdb     0               ; psize's x
p_nm            zmb     8
p_str           zmb     20
p_nu            fcb     0               ; (2026-12-19) changes kept for Undo
p_un            zmb     NUNDO           ;   p_newm before each
p_ret           fcb     0               ; Install TIGER started this
p_frn           fcb     0               ; another system's disk
p_newm          fcb     0               ; entries new since the last Apply
p_i2            fcb     0
p_ex            fdb     0
p_ey            fdb     0
p_in            zmb     17
p_in2           zmb     8
f_tot           fdb     0
f_mapb          fdb     0
f_maps          fcb     0
f_root          fdb     0
f_used          fdb     0
f_k             fcb     0
f_bi            fcb     0
f_g             fdb     0
f_v             fcb     0
f_nn            fcb     0
f_l             fdb     0
ui_rec          zmb     UR_SIZE

                include "sname.inc"

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
