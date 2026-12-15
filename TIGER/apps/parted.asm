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
; below. Next: New, Delete, Rename and Change type into a list of pending
; operations applied only on Apply; then Resize and Move.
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
PT_TIGER        equ     $54
PT_NITROS       equ     $4F
PT_RSDOS        equ     $52
PT_SWAP         equ     $82

; the data, after the module
BUF             equ     0               ; the device's sector 0
ROWS            equ     256             ; rows: entry (0-6, $FF free), start
ROWSZ           equ     7               ;   (3), size (3)
DATSZ           equ     256+ROWSZ*16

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
app_start       clr     p_sel,pcr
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
                clr     p_tab,pcr
                bcs     pl_x
                leax    mod_end+BUF,pcr ; the mark
                ldd     ,x
                cmpd    #$5450          ; "TP"
                bne     pl_x
                ldd     2,x
                cmpd    #$5431          ; "T1"
                bne     pl_x
                inc     p_tab,pcr
pl_x            clr     p_sel,pcr
                ;
; p_rows: the table's entries in order of their start, with the free space
; between and after them (the device's size from the table)
p_rows          clr     p_nr,pcr
                tst     p_tab,pcr
                lbeq    pr_x
                ldd     #0              ; the next sector to account for: 1
                std     p_at,pcr        ;   (sector 0 is the table)
                lda     #1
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
                ldy     #CX_NAME
                lda     #46
                leax    s_notab,pcr
                lbsr    text
                ldy     #CX_NAME
                lda     #58
                leax    s_notab2,pcr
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
pdw_b           lda     #WY1-19         ; Close
                ldx     #192
                leay    s_close,pcr
                ldb     #1
                UI      UI_BUTTON
                rts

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
psn_x           rts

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
                bmi     pc_x
                UI      UI_INCLOSE
                bcs     p_quit
                lda     #WY1-19         ; Close
                sta     <r2L
                lda     #WY1-3
                sta     <r2H
                ldd     #192
                std     <r3
                ldd     #239
                std     <r4
                UI      UI_INRECT
                bcs     p_quit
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

p_quit          jmp     EnterDeskTop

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
                beq     p_quit
                cmpa    #KEY_ESC
                beq     p_quit
                rts
pk_u            lda     p_sel,pcr
                beq     pc_x
                deca
                bra     p_pick
pk_d            lda     p_sel,pcr
                inca
                cmpa    p_nr,pcr
                bhs     pc_x
                cmpa    #NROW
                bhs     pc_x
                bra     p_pick

dlg_none        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,24
                fdb     s_none1
                fcb     DBTXTSTR,12,36
                fdb     s_none2
                fcb     OK,2,72
                fcb     0

s_title         fcn     "Partitions"
s_drive         fcn     "Drive"
s_lt            fcn     "<"
s_gt            fcn     ">"
s_diskid        fcn     "Disk ID"
s_notab         fcn     "This drive's disk has no partition table:"
s_notab2        fcn     "it is one volume (or the old 16MB slices)."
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
ui_rec          zmb     UR_SIZE

                include "sname.inc"

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
