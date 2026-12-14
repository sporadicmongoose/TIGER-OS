; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; swapset.asm - the Memory page of Settings (0.672; 2026-11-18,
; the wording "into something that a user who don't know what 3k means
; will understand"; the mock-ups agreed, "Build it as drawn":
; art/memory_mock.py). Three tabs: This computer (what memory there is),
; Swap files (each drive's swap file, in 8K steps, as Swap Files was) and
; Windows (where what a window covers is kept: in memory, or on the hard
; drive's swap with the memory for a disk cache or for programs), and a
; Details box with the numbers. The file keeps its name, "Swap Files": the
; Kernal runs it at start-up (utilCmd 2: drive A's swap file as big as its
; kind allows, nothing shown). The Windows choice is TIGER Prefs' byte 47
; (0 in memory, 1 the hard drive and a disk cache, 2 the hard drive and the
; memory for programs), read by the Drivers module at start-up.
;
; Resizing keeps a swap file in one piece (the memory manager reaches slot N
; at its first sector + 1 + 32 N): the old run is freed in the disk's
; allocation map, the first free run long enough is taken, the header
; ("TIGERSWP", 1, slots) written at its start, the descriptor's one
; segment and size set, the map written back; then SwapScan reads it
; again.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "iolib.inc"
                include "devtab.inc"    ; (0.740) sname.inc

WX0             equ     16              ; (within the save-under area, 3K:
WX1             equ     239             ;   28 byte columns x 107 rows)
WY0             equ     26
WY1             equ     131
CY              equ     WY0+24          ; the tab's page: from here
BY              equ     WY1-16          ; its buttons
RY0             equ     WY0+41          ; the Swap tab's first drive row
RH              equ     15
VX              equ     WX0+104         ; This computer: labels end here
SPX             equ     168             ; a row's spinner (a multiple of 8)
OY              equ     WY0+36          ; Windows: the first choice's top
OH              equ     17
SW_ENT          equ     8               ; the Kernal's pool entries (VMInfo X)
SW_DRV          equ     0
SW_SLOTS        equ     5
SW_FD           equ     6
MAXSL           equ     255
PF_MEM          equ     47              ; TIGER Prefs: the Windows choice
POOL_PG0        equ     FREE_POOL/256
POOL_PGN        equ     (FREE_POOL_END-FREE_POOL)/256

BUF_SEC         equ     0               ; data after the module: a sector,
BUF_MAP         equ     256             ;   the map (2 sectors at most)
DATSZ           equ     768

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     DATSZ
mod_name        fcs     "Swap Files"

;----------------------------------------------------------------------
; its window, so TIGER keeps only that area while it is open (0.535): "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"
                fcb     WY1+1,WY0
                fdb     WX0,WX1+1
da_start        lda     curDrive        ; (the deskTop's drive, back after)
                sta     p_drv0,pcr
                clr     p_i,pcr
                lda     utilCmd         ; start-up (utilCmd 2): drive A's
                cmpa    #2              ;   swap file as big as its disk's
                lbeq    p_auto          ;   kind allows, nothing shown
ds_l            lda     p_i,pcr         ; every drive: name, swap, free
                cmpa    numDrives
                bhs     ds_e
                lbsr    p_look
                inc     p_i,pcr
                bra     ds_l
ds_e            lbsr    pf_read         ; the Windows choice (0: none saved)
                sta     m_cfg,pcr
                sta     m_cfg0,pcr
                lbsr    hd_swap         ; a hard drive's swap file: the two
                sta     m_hd,pcr        ;   other choices offered
                bne     ds_h
                clr     m_cfg,pcr
ds_h            lda     p_drv0,pcr
                adda    #8
                jsr     SetDevice
                clr     m_tab,pcr
                lbsr    w_draw
                leax    p_click,pcr
                stx     otherPressVec
                leax    p_key,pcr
                stx     keyVector
                rts

p_look          lbsr    p_ent           ; U = its state
                clr     ,u              ; 0: no disk
                lda     p_i,pcr
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                bcs     pl_x
                lbsr    p_ent
                leay    4,u             ; the name (16, from DD.NAM)
                ldx     #curDirHead+$1F
                ldb     #16
pl_n            lda     ,x+
                beq     pl_ne
                pshs    a
                anda    #$7F
                sta     ,y+
                puls    a
                tsta
                bmi     pl_ne
                decb
                bne     pl_n
pl_ne           clr     ,y
                jsr     SwapScan
                jsr     CalcBlksFree    ; r4 free sectors
                lbsr    p_ent
                lda     #2              ; 2: a disk, no swap file (0.702:
                sta     ,u              ;   0K, one can be made: p_new)
                clr     1,u
                clr     2,u
                jsr     VMInfo          ; X = the pool
                lda     p_i,pcr
                ldb     #SW_ENT
                mul
                abx
                lbsr    p_ent
                lda     SW_DRV,x
                cmpa    p_i,pcr
                bne     pl_f
                lda     #1              ; 1: a swap file
                sta     ,u
                lda     SW_SLOTS,x
                sta     1,u             ; its size now
                sta     2,u             ;   and as wanted
pl_f            ldd     <r4             ; free K = sectors / 4
                lsra
                rorb
                lsra
                rorb
                std     22,u
                ldd     <r4             ; the most it can have: what it
                lsra                    ;   has and the free space, in 8K
                rorb                    ;   (32-sector) slots
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                tsta
                bne     pl_max
                addb    1,u
                bcs     pl_max
                stb     3,u
                bra     pl_x
pl_max          lda     #MAXSL
                sta     3,u
pl_x            rts

; U -> drive p_i's state: status, slots now, slots wanted, slots at most,
; name (17), spare, free K (word at 22): 24 bytes
p_ent           lda     p_i,pcr
                ldb     #24
                mul
                leau    p_tab,pcr
                leau    d,u
                rts

;----------------------------------------------------------------------

; A = 1 if a drive with a swap file is a hard drive, SD card, DriveWire or
; FujiNet (its kind not a floppy's), else 0
hd_swap         clr     p_i,pcr
hs_l            lda     p_i,pcr
                cmpa    numDrives
                bhs     hs_no
                lbsr    p_ent
                lda     ,u
                cmpa    #1
                bne     hs_n
                tst     1,u             ; (the 0K stub is not a swap file)
                beq     hs_n
                ldx     #driveType
                lda     p_i,pcr
                lda     a,x
                anda    #DRV_KIND
                bne     hs_y
hs_n            inc     p_i,pcr
                bra     hs_l
hs_no           clra
                rts
hs_y            lda     #1
                rts

;----------------------------------------------------------------------
; drawing
;----------------------------------------------------------------------
w_draw          lda     #WY0            ; the window (the UI Library), then
                sta     <r2L            ;   the tabs and the page
                lda     #WY1
                sta     <r2H
                ldd     #WX0
                std     <r3
                ldd     #WX1
                std     <r4
                leax    s_title,pcr
                UI      UI_WIN
pg_draw         lda     #WY0+10         ; the tabs under the title bar
                sta     ui_rec+UR_PGT,pcr
                lda     m_tab,pcr
                ldb     #3
                leax    s_tabs,pcr
                lbsr    p_tabs
                clra                    ; the page cleared
                jsr     SetPattern
                lda     #CY
                sta     <r2L
                lda     #WY1-1
                sta     <r2H
                ldd     #WX0+1
                std     <r3
                ldd     #WX1-1
                std     <r4
                jsr     Rectangle
                lda     #BY             ; OK, at the right (each page's)
                ldy     #WX1-40
                ldx     #WX1-10
                leau    s_ok,pcr
                lbsr    btn
                lda     m_tab,pcr
                lbeq    t0_draw
                deca
                lbeq    t1_draw
                lbra    t2_draw

; This computer: what memory there is
t0_draw         leax    p_num,pcr       ; main memory: 64K, a CoCo 3's own
                leay    s_64k,pcr
                lda     mmuKind
                cmpa    #2
                bne     t0_m
                clra
                ldb     moohN
                addb    #8
                lbsr    kb8
                bra     t0_m2
t0_m            lbsr    cat
t0_m2           lda     #CY+12
                leay    s_lmain,pcr
                lbsr    lv
                leax    p_num,pcr       ; extra memory: a MOOH's
                leay    s_none,pcr
                lda     mmuKind
                cmpa    #2
                beq     t0_x0
                tst     moohN
                beq     t0_x0
                clra
                ldb     moohN
                lbsr    kb8
                leay    s_mooh,pcr
t0_x0           lbsr    cat
                lda     #CY+23
                leay    s_lext,pcr
                lbsr    lv
                lbsr    sw_tot          ; swap: in all, and where
                leax    p_num,pcr
                std     <r5
                bne     t0_s
                leay    s_none,pcr
                lbsr    cat
                bra     t0_s2
t0_s            lbsr    kb8
                lda     sw_n,pcr
                cmpa    #1
                bne     t0_s3
                leay    s_ondrv,pcr
                lbsr    cat
                lda     sw_d,pcr        ; (0.740: " on FD0:", the device's
                lbsr    sn_put          ;   name)
                bra     t0_s2
t0_s3           leay    s_indrv,pcr
                lbsr    cat
t0_s2           lda     #CY+34
                leay    s_lswap,pcr
                lbsr    lv
                leax    p_num,pcr       ; free for programs: the pool's
                lbsr    freepg
                lsra
                lsra
                lbsr    dec
                leay    s_k,pcr
                lbsr    cat
                lda     #CY+45
                leay    s_lfree,pcr
                lbsr    lv
                lda     #BY             ; Details...
                ldy     #WX0+6
                ldx     #WX0+62
                leau    s_det,pcr
                lbra    btn

; label Y right-aligned at VX, value p_num after it, baseline A
lv              pshs    a
                tfr     y,x
                pshs    x
                lbsr    strw
                pshs    d
                ldd     #VX
                subd    ,s++
                tfr     d,y
                puls    x
                lda     ,s
                lbsr    text
                puls    a
                ldy     #VX+4
                leax    p_num,pcr
                lbra    text

; D = the swap slots in all (the files as they are now); sw_n how many
; drives have one, sw_d the last of them
sw_tot          clr     sw_n,pcr
                ldd     #0
                std     sw_s,pcr
                clr     p_i,pcr
st_l            lda     p_i,pcr
                cmpa    numDrives
                bhs     st_x
                lbsr    p_ent
                lda     ,u
                cmpa    #1
                bne     st_n
                ldb     1,u
                beq     st_n
                clra
                addd    sw_s,pcr
                std     sw_s,pcr
                inc     sw_n,pcr
                lda     p_i,pcr
                sta     sw_d,pcr
st_n            inc     p_i,pcr
                bra     st_l
st_x            ldd     sw_s,pcr
                rts

; Swap files: a note, then each drive with a disk: its swap file
t1_draw         lbsr    small
                ldy     #WX0+6
                leax    s_sw1,pcr
                lda     #CY+7
                lbsr    text
                ldy     #WX0+6
                leax    s_sw2,pcr
                lda     #CY+14
                lbsr    text
                jsr     UseSystemFont
                clr     p_i,pcr
                clr     p_r,pcr
t1_l            lda     p_i,pcr
                cmpa    numDrives
                bhs     t1_x
                lbsr    p_ent
                tst     ,u
                beq     t1_n
                lda     p_r,pcr         ; (three rows: the room there is)
                cmpa    #3
                bhs     t1_x
                lbsr    p_row
                inc     p_r,pcr
t1_n            inc     p_i,pcr
                bra     t1_l
t1_x            rts

; drive p_i's row (row p_r): "C: HARD DISK  [ 1024K ]^v  590K free"
p_row           lbsr    p_ent
                lda     p_i,pcr
                sta     p_rd,pcr        ; (which drive each row shows)
                lda     p_r,pcr
                leax    r_drv,pcr
                ldb     p_i,pcr
                stb     a,x
                clra                    ; the row cleared
                jsr     SetPattern
                lbsr    p_ry
                sta     <r2L
                adda    #13
                sta     <r2H
                ldd     #WX0+2
                std     <r3
                ldd     #WX1-2
                std     <r4
                jsr     Rectangle
                lda     p_i,pcr         ; "HD0:" (0.740: the device's name)
                leax    s_drv,pcr
                lbsr    sn_put
                lbsr    p_ry
                adda    #10
                ldy     #WX0+6
                leax    s_drv,pcr
                lbsr    text
                lbsr    p_ent           ; its name
                lbsr    p_ry
                adda    #10
                ldy     #WX0+30
                leax    4,u
                lbsr    text
prw_s           lbsr    p_ry            ; the field
                sta     <r2L
                adda    #13
                sta     <r2H
                ldd     #SPX-46
                std     <r3
                ldd     #SPX-2
                std     <r4
                ldx     #0
                UI      UI_BTN
                lbsr    p_ry
                ldx     #SPX
                UI      UI_SPIN
                lbsr    p_ent           ; the size wanted, in K
                lda     2,u
                ldb     #8
                mul
                leax    p_num,pcr
                lbsr    decw
                leay    s_k,pcr
                lbsr    cat
                leax    p_num,pcr
                lbsr    strw
                pshs    d
                ldd     #SPX-5
                subd    ,s++
                tfr     d,y
                lbsr    p_ry
                adda    #10
                leax    p_num,pcr
                lbsr    text
                lbsr    p_ent           ; the disk's free space (as it would
                ldd     22,u            ;   be: now + (now - wanted) * 8)
                pshs    d
                lda     1,u
                ldb     #8
                mul
                addd    ,s
                std     ,s
                lda     2,u
                ldb     #8
                mul
                pshs    d
                ldd     2,s
                subd    ,s++
                leas    2,s
                leax    p_num,pcr
                lbsr    decw
                leay    s_free,pcr
                lbsr    cat
                lbsr    p_ry
                adda    #10
                ldy     #SPX+12
                leax    p_num,pcr
                lbra    text

; A = row p_r's top
p_ry            lda     p_r,pcr
                ldb     #RH
                mul
                addb    #RY0
                tfr     b,a
                rts

; Windows: where what a window covers is kept
t2_draw         lda     #CY+9
                ldy     #WX0+8
                leax    s_keep,pcr
                ldb     #SET_BOLD
                stb     currentMode
                lbsr    text
                clr     currentMode
                clr     p_i,pcr
t2_l            lda     p_i,pcr
                lbsr    opt
                tst     m_hd,pcr        ; (no hard drive swap: the first only)
                beq     t2_e
                inc     p_i,pcr
                lda     p_i,pcr
                cmpa    #3
                blo     t2_l
t2_e            lbsr    small
                tst     m_hd,pcr
                bne     t2_n
                ldy     #WX0+18
                leax    s_nohd,pcr      ; why there are no more
                lda     #OY+OH+6
                lbsr    text
t2_n            ldy     #WX0+8
                leax    s_next,pcr
                lda     #WY1-5
                lbsr    text
                jmp     UseSystemFont

; A = a choice (0-2): its radio button, its words and its hint
opt             pshs    a
                ldb     #OH
                mul
                addb    #OY
                stb     o_y,pcr
                tfr     b,a
                ldx     #WX0+8
                clrb
                lda     ,s
                cmpa    m_cfg,pcr
                bne     op_r
                incb
op_r            lda     o_y,pcr
                UI      UI_RADIO
                lda     ,s
                lsla
                leax    o_tab,pcr
                ldd     a,x
                leax    mod_start,pcr
                leax    d,x
                pshs    x
                lda     o_y,pcr
                adda    #6
                ldy     #WX0+18
                lbsr    text
                puls    x
                lbsr    small
op_h            tst     ,x+             ; (the hint follows its 0)
                bne     op_h
                lda     o_y,pcr
                adda    #13
                ldy     #WX0+18
                lbsr    text
                jsr     UseSystemFont
                puls    a,pc
o_tab           fdb     s_o1,s_o2,s_o3

; TIGER 4 for the hints
small           pshs    x
                leax    tiger4_rec,pcr
                stx     <r0
                jsr     LoadCharSet
                puls    x,pc

; a labelled button: A = top, Y = left, X = right, U = the label
btn             sta     <r2L
                adda    #11
                sta     <r2H
                sty     <r3
                stx     <r4
                tfr     u,x
                clrb
                UI      UI_LBTN
                rts

; Y = x, X = string, A = baseline
text            sty     <r11
                sta     <r1H
                stx     <r0
                jmp     PutString

; X = a string -> D = its width in the current font
strw            ldd     #0
                pshs    d
sw_l            lda     ,x+
                beq     sw_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     sw_l
sw_x            puls    d,pc

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
p_key           lda     keyData
                cmpa    #22             ; BREAK: Cancel
                lbeq    p_cancel
                cmpa    #27             ; ESC
                lbeq    p_cancel
                cmpa    #13             ; ENTER: OK
                lbeq    p_ok
                rts

p_click         tst     <mouseData      ; presses only
                bmi     pc_x
                UI      UI_INCLOSE      ; the close box: Cancel
                lbcs    p_cancel
                ldb     #3              ; a tab
                leax    s_tabs,pcr
                lbsr    p_tabhit
                tsta
                bmi     pc_nt
                cmpa    m_tab,pcr
                beq     pc_x
                sta     m_tab,pcr
                lbra    pg_draw
pc_nt           ldd     <mouseXPos
                std     p_mx,pcr
                lda     <mouseYPos
                cmpa    #BY             ; the buttons' row
                blo     pc_p
                cmpa    #BY+11
                bhi     pc_x
                ldd     p_mx,pcr
                cmpd    #WX1-40
                lbhs    p_ok
                tst     m_tab,pcr       ; Details (This computer's)
                bne     pc_x
                cmpd    #WX0+62
                lbls    p_det
pc_x            rts
pc_p            lda     m_tab,pcr
                deca
                beq     pc_sw
                deca
                beq     pc_w
                rts
pc_w            lda     <mouseYPos      ; Windows: a choice
                suba    #OY-2
                blo     pc_x
                clrb
pc_wd           cmpa    #OH
                blo     pc_wr
                suba    #OH
                incb
                bra     pc_wd
pc_wr           cmpb    #3
                bhs     pc_x
                tstb
                beq     pc_wg
                tst     m_hd,pcr
                beq     pc_x
pc_wg           cmpb    m_cfg,pcr
                beq     pc_x
                stb     m_cfg,pcr
                clr     p_i,pcr         ; the radio buttons again
pc_wl           lda     p_i,pcr
                lbsr    opt
                tst     m_hd,pcr
                beq     pc_x
                inc     p_i,pcr
                lda     p_i,pcr
                cmpa    #3
                blo     pc_wl
                rts
pc_sw           lda     <mouseYPos      ; Swap files: a row's spinner
                suba    #RY0
                lblo    pc_x
                clrb
pc_rd           cmpa    #RH
                blo     pc_rr
                suba    #RH
                incb
                bra     pc_rd
pc_rr           cmpa    #13
                lbhi    pc_x
                cmpb    #3
                lbhs    pc_x
                stb     p_r,pcr
                sta     p_ty,pcr
                leax    r_drv,pcr       ; the drive on that row
                lda     b,x
                cmpa    #$FF
                lbeq    pc_x
                sta     p_i,pcr
                lbsr    p_ent
                lda     ,u
                beq     pcs_x           ; (0.702: 2, no swap file, as well)
                cmpa    #2
                bls     pcs_ok
pcs_x           lbra    pc_x
pcs_ok          ldd     p_mx,pcr        ; the spinner (SPX..SPX+7)
                cmpd    #SPX
                lblo    pc_x
                cmpd    #SPX+7
                lbhi    pc_x
                lda     p_ty,pcr
                cmpa    #7
                bhs     pc_dn
                lda     2,u             ; up: +8K, up to what fits
                cmpa    3,u
                lbhs    pc_x
                inc     2,u
                lbra    p_row
pc_dn           tst     2,u             ; down: -8K, down to 0K
                lbeq    pc_x
                dec     2,u
                lbra    p_row

p_cancel        jmp     RstrAppl

; OK: every drive whose size changed is resized; the Windows choice saved
p_ok            clr     p_i,pcr
pok_l           lda     p_i,pcr
                cmpa    numDrives
                bhs     pok_e
                lbsr    p_ent
                lda     ,u
                cmpa    #2              ; (0.702) no swap file: one made
                bne     pok_1           ;   first if a size was asked for
                tst     2,u
                beq     pok_n
                lbsr    p_new
                bcc     pok_r
                lbsr    p_err
                bra     pok_e
pok_1           cmpa    #1
                bne     pok_n
                lda     2,u
                cmpa    1,u
                beq     pok_n
pok_r           lbsr    resize
                bcc     pok_n
                lbsr    p_err           ; stopped: said why
                bra     pok_e
pok_n           inc     p_i,pcr
                bra     pok_l
pok_e           lda     m_cfg,pcr       ; the Windows choice, if changed:
                cmpa    m_cfg0,pcr      ;   the system drive's TIGER Prefs
                beq     pok_x           ;   and drive A's (start-up reads
                lda     sysDrv          ;   the launch disk's)
                lbsr    pf_write
                lda     sysDrv
                beq     pok_x
                clra
                lbsr    pf_write
pok_x
                lda     sysDrv          ; (a floppy system: no registry,
                ldx     #driveType      ;   the I/O Library not read)
                ldb     a,x
                andb    #DRV_KIND
                beq     pok_x2
                leax    s_rgmem,pcr     ; (0.705) the registry too, if any
                leay    m_cfg,pcr
                ldb     #1
                IO      IO_RSET
pok_x2          lda     p_drv0,pcr
                adda    #8
                jsr     SetDevice
                lda     #1              ; the deskTop: its free space changed
                sta     diskChanged
                jmp     RstrAppl

; Details: the numbers, in a box
p_det           leax    d_l1,pcr        ; what a window covers
                stx     <a2
                leay    s_d1,pcr
                lbsr    cat
                leay    s_d1m,pcr
                tst     m_cfg,pcr
                beq     pd_1
                leay    s_d1h,pcr
pd_1            lbsr    cat
                leax    d_l2,pcr        ; the disk cache
                stx     <a3
                leay    s_d2,pcr
                lbsr    cat
                leay    s_none,pcr
                lda     m_cfg,pcr
                cmpa    #1
                bne     pd_2
                leay    s_d2c,pcr
pd_2            lbsr    cat
                leax    d_l3,pcr        ; the programs' room
                stx     <a4
                leay    s_d3,pcr
                lbsr    cat
                lda     #POOL_PGN
                ldb     m_cfg,pcr
                beq     pd_3            ; (0.674: either hard drive choice
                adda    #8              ;   gives the area's 8 pages to
pd_3            pshs    a
                lbsr    dec
                leay    s_pages,pcr
                lbsr    cat
                puls    a
                lsra
                lsra
                lbsr    dec
                leay    s_k,pcr
                lbsr    cat
                leax    d_l4,pcr        ; extra memory: blocks
                stx     <a5
                leay    s_d4,pcr
                lbsr    cat
                leay    s_none,pcr
                lda     moohN
                beq     pd_4
                lbsr    dec
                leay    s_blocks,pcr
pd_4            lbsr    cat
                leax    dlg_det,pcr
                stx     <r0
                jsr     DoDlgBox
                rts
dlg_det         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,10,16
                fcb     a2
                fcb     DBVARSTR,10,28
                fcb     a3
                fcb     DBVARSTR,10,40
                fcb     a4
                fcb     DBVARSTR,10,52
                fcb     a5
                fcb     OK,16,70
                fcb     0

; TIGER Prefs on the system drive: A = byte PF_MEM (0 if none)
pf_read         lda     sysDrv
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                bcs     pr_0
                leax    s_file,pcr
                stx     <r6
                jsr     FindFile
                bcs     pr_0
                ldd     #256
                std     <r2
                leax    mod_end+BUF_SEC,pcr
                stx     <r7
                jsr     ReadFile
                bcs     pr_0
                lda     mod_end+BUF_SEC+PF_MEM,pcr
                cmpa    #3
                blo     pr_x
pr_0            clra
pr_x            rts

; A = a drive: its TIGER Prefs' byte PF_MEM set to m_cfg
pf_write        adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                bcs     pw_x
                leax    s_file,pcr
                stx     <r6
                jsr     FindFile
                bcs     pw_x
                ldd     #256
                std     <r2
                leax    mod_end+BUF_SEC,pcr
                stx     <r7
                jsr     ReadFile
                bcs     pw_x
                lda     fileTrScTab     ; its sector, for WriteFile
                beq     pw_x
                sta     d_wt,pcr
                lda     fileTrScTab+1
                sta     d_wt+1,pcr
                clr     d_wt+2,pcr
                clr     d_wt+3,pcr
                lda     m_cfg,pcr
                sta     mod_end+BUF_SEC+PF_MEM,pcr
                leax    d_wt,pcr
                stx     <r6
                leax    mod_end+BUF_SEC,pcr
                stx     <r7
                jsr     WriteFile
pw_x            rts

; the pool's free pages (System Info's count)
freepg          pshs    x
                clra
                ldb     #POOL_PG0-8     ; (0.674: from $2000, as System Info)
                pshs    a,b             ; ,s count  1,s page
fp_l            ldb     1,s
                lsrb
                lsrb
                lsrb
                ldx     #ALLOC_MAP
                abx
                ldb     1,s
                andb    #7
                lda     #$80
fp_s            tstb
                beq     fp_t
                lsra
                decb
                bra     fp_s
fp_t            anda    ,x
                bne     fp_n
                inc     ,s
fp_n            inc     1,s
                lda     1,s
                cmpa    #POOL_PG0+POOL_PGN
                blo     fp_l
                puls    a,b,x,pc

; D = 8K slots: "nK" onto X, X left at the zero
kb8             lslb
                rola
                lslb
                rola
                lslb
                rola
                lbsr    decw
                lda     #'K
                sta     ,x+
                clr     ,x
                rts

; A = 0..255 in decimal onto X (zero after it), X left at the zero
dec             tfr     a,b
                clra
                lbra    decw

cat             lda     ,y+
                sta     ,x+
                bne     cat
                leax    -1,x
                rts

; the tabs (System Info's and the Panels module's)
                include "uitabs.inc"

p_err           lda     p_i,pcr         ; (0.740: "FD0: swap file ...")
                leax    s_e1,pcr
                leay    s_nul,pcr
                leau    s_e1b,pcr
                lbsr    sn_msg
                leax    s_e1,pcr
                stx     <a2
                ldx     p_why,pcr
                stx     <a3
                leax    dlg_err,pcr
                stx     <r0
                jmp     DoDlgBox
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBVARSTR,16,38
                fcb     a3
                fcb     OK,16,70
                fcb     0

;----------------------------------------------------------------------
; p_auto (start-up, no extended RAM; 2026-11-08): the boot
; disk's swap file made the largest its kind allows, 32K on a 360K disk
; or smaller, 64K on a larger one, if there is room; never made smaller.
; A write-protected or full disk: left as it is. Nothing is drawn.
p_auto          clr     utilCmd
                lda     swOnly          ; (0.546: a hard drive's swap file is
                bpl     pa_x            ;   the one; the floppy's left alone)
                lbsr    p_look          ; drive A (p_i 0)
                lbsr    p_ent
                lda     ,u
                cmpa    #1              ; (a swap file: the 0K stub at least)
                bne     pa_x
                ldb     #4              ; 4 slots of 8K, or 8 above 1440
                ldx     curDirHead+1    ;   sectors (DD.TOT's low word)
                cmpx    #1440
                bls     pa_1
                ldb     #8
pa_1            cmpb    3,u             ; no more than the disk can give
                bls     pa_2
                ldb     3,u
pa_2            cmpb    1,u             ; bigger than now only
                bls     pa_x
                stb     2,u
                lbsr    resize          ; (an error: left as it was)
pa_x            lda     p_drv0,pcr
                adda    #8
                jsr     SetDevice
                jmp     RstrAppl

;----------------------------------------------------------------------
; resize drive p_i's swap file to the slots wanted. Carry set: p_why says
; why (nothing written then)
;----------------------------------------------------------------------
resize          lda     p_i,pcr
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                lbcs    rz_rd
                jsr     SwapScan
                jsr     VMInfo          ; its descriptor's LSN
                lda     p_i,pcr
                ldb     #SW_ENT
                mul
                abx
                lda     SW_DRV,x
                cmpa    p_i,pcr
                lbne    rz_rd
                ldd     SW_FD,x
                std     r_fd,pcr
                ldd     #0              ; LSN 0: the map's size, the total
                leax    mod_end+BUF_SEC,pcr
                jsr     ReadLSN
                lbcs    rz_rd
                lbsr    m_init          ; (0.702) the map a sector at a time
                lbcs    rz_big          ;   (any size: a hard drive too)
rz_m1           ldd     r_fd,pcr        ; the descriptor: its one segment
                leax    mod_end+BUF_SEC,pcr
                jsr     ReadLSN
                lbcs    rz_rd
                ldd     mod_end+BUF_SEC+$11,pcr
                std     r_os,pcr
                ldd     mod_end+BUF_SEC+$13,pcr
                std     r_ol,pcr
                ldd     r_os,pcr        ; free the old run (in the copy)
                std     r_b,pcr
                ldd     r_ol,pcr
                std     r_n,pcr
rz_f            ldd     r_n,pcr
                beq     rz_fe
                ldd     r_b,pcr
                lbsr    bit
                lbcs    rz_rd
                coma
                anda    ,x
                sta     ,x
                inc     m_dty,pcr
                ldd     r_b,pcr
                addd    #1
                std     r_b,pcr
                ldd     r_n,pcr
                subd    #1
                std     r_n,pcr
                bra     rz_f
rz_fe           lbsr    p_ent           ; the new length: 1 + 32 slots
                ldb     2,u
                lda     #32
                mul
                addd    #1
                std     r_len,pcr
                ldd     #0              ; the first free run that long
                std     r_b,pcr
                std     r_n,pcr
rz_s            ldd     r_b,pcr
                cmpd    r_tot,pcr
                lbhs    rz_none
                lbsr    bit
                lbcs    rz_rd
                anda    ,x
                bne     rz_used
                ldd     r_n,pcr
                addd    #1
                std     r_n,pcr
                cmpd    r_len,pcr
                beq     rz_got
                bra     rz_nx
rz_used         ldd     #0
                std     r_n,pcr
rz_nx           ldd     r_b,pcr
                addd    #1
                std     r_b,pcr
                bra     rz_s
rz_got          ldd     r_b,pcr         ; start = last - length + 1
                subd    r_len,pcr
                addd    #1
                std     r_st,pcr
                std     r_b,pcr         ; taken
                ldd     r_len,pcr
                std     r_n,pcr
rz_t            ldd     r_b,pcr
                lbsr    bit
                lbcs    rz_rd
                ora     ,x
                sta     ,x
                inc     m_dty,pcr
                ldd     r_b,pcr
                addd    #1
                std     r_b,pcr
                ldd     r_n,pcr
                subd    #1
                std     r_n,pcr
                bne     rz_t
                leax    mod_end+BUF_SEC,pcr ; the header at its start
                ldb     #0
rz_z            clr     ,x+
                decb
                bne     rz_z
                leax    mod_end+BUF_SEC,pcr
                leay    s_magic,pcr
                ldb     #9
rz_h            lda     ,y+
                sta     ,x+
                decb
                bne     rz_h
                clr     ,x+             ; slots (a word)
                lbsr    p_ent
                lda     2,u
                sta     ,x
                ldd     r_st,pcr
                leax    mod_end+BUF_SEC,pcr
                jsr     WriteLSN
                lbcs    rz_wr
                ldd     r_fd,pcr        ; the descriptor: one segment, its
                leax    mod_end+BUF_SEC,pcr ;   size
                jsr     ReadLSN
                lbcs    rz_wr
                leax    mod_end+BUF_SEC,pcr
                clr     $09,x           ; FD.SIZ = length * 256
                ldd     r_len,pcr
                std     $0A,x
                clr     $0C,x
                clr     $10,x           ; segment 0: start, length
                ldd     r_st,pcr
                std     $11,x
                ldd     r_len,pcr
                std     $13,x
                ldb     #5              ; segment 1: none
                leax    $15,x
rz_s1           clr     ,x+
                decb
                bne     rz_s1
                ldd     r_fd,pcr
                leax    mod_end+BUF_SEC,pcr
                jsr     WriteLSN
                lbcs    rz_wr
                lbsr    m_flush         ; the map
                bcs     rz_wr
rz_m2           jsr     VMInfo          ; the pool: read it again
                lda     p_i,pcr
                ldb     #SW_ENT
                mul
                abx
                lda     #$FF
                sta     SW_DRV,x
                jsr     SwapScan
                andcc   #$FE
                rts
rz_none         leax    s_eroom,pcr     ; nothing written
                bra     rz_e
rz_big          leax    s_ebig,pcr
                bra     rz_e
rz_rd           leax    s_eread,pcr
                bra     rz_e
rz_wr           leax    s_ewrite,pcr
rz_e            stx     p_why,pcr
                orcc    #1
                rts

; (0.702) The allocation map a sector at a time in BUF_MAP (m_sec its
; number, $FF none; m_dty: changed), so a disk of any size (a hard drive's
; map is 30 sectors) can have its swap file made or changed: before 0.702
; the whole map had to fit in 512 bytes ("this kind of disk is not done").
; m_init: LSN 0 read (BUF_SEC), r_tot its sectors, carry set if not a TIGER
; disk this can do (DD.BIT not 1, more than 65535 sectors).
m_init          ldd     #0
                leax    mod_end+BUF_SEC,pcr
                jsr     ReadLSN
                bcs     mi_x
                ldd     mod_end+BUF_SEC+6,pcr ; one sector a bit only
                cmpd    #1
                bne     mi_no
                tst     mod_end+BUF_SEC,pcr   ; DD.TOT's top byte
                bne     mi_no
                ldd     mod_end+BUF_SEC+1,pcr
                std     r_tot,pcr
                lda     #$FF
                sta     m_sec,pcr
                clr     m_dty,pcr
                andcc   #$FE
mi_x            rts
mi_no           orcc    #1
                rts
; m_flush: the map's sector written back if changed. Carry: an error
m_flush         tst     m_dty,pcr
                beq     mf_ok
                clra
                ldb     m_sec,pcr
                addd    #1
                leax    mod_end+BUF_MAP,pcr
                jsr     WriteLSN
                bcs     mf_x
                clr     m_dty,pcr
mf_ok           andcc   #$FE
mf_x            rts
; D = a sector -> X its map byte, A its bit (the map's sector read in if
; need be). Carry set: a disk error
bit             pshs    b
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; A = the map's sector, B its byte
                cmpa    m_sec,pcr
                beq     bt_in
                pshs    d
                bsr     m_flush
                bcs     bt_e
                lda     ,s              ; that sector: LSN 1 + A
                tfr     a,b
                clra
                addd    #1
                leax    mod_end+BUF_MAP,pcr
                jsr     ReadLSN
                bcs     bt_e
                lda     ,s
                sta     m_sec,pcr
                puls    d
bt_in           leax    mod_end+BUF_MAP,pcr
                abx
                puls    b
                andb    #7
                lda     #$80
bt_sm           tstb
                beq     bt_x
                lsra
                decb
                bra     bt_sm
bt_x            andcc   #$FE
                rts
bt_e            leas    3,s
                orcc    #1
                rts
m_sec           fcb     $FF
m_dty           fcb     0

;----------------------------------------------------------------------
; p_new (0.702; 2026-11-28):
; drive p_i gets an empty swap file (".swap" in its root: a descriptor and
; a header sector, 0 slots, as tools/mkhdd.py makes the 0K one), so resize
; can then make it the size asked for. Carry set: p_why says why.
;----------------------------------------------------------------------
p_new           lda     p_i,pcr
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                lbcs    rz_rd
                lbsr    m_init
                lbcs    rz_big
                ldd     mod_end+BUF_SEC+9,pcr ; DD.DIR (its low 16 bits): the root
                std     r_os,pcr
                ldd     #0              ; two free sectors: the descriptor
                std     r_b,pcr         ;   and the header
                lbsr    pn_free
                lbcs    pn_e
                std     r_fd,pcr
                lbsr    pn_free
                lbcs    pn_e
                std     r_st,pcr
                leax    mod_end+BUF_SEC,pcr ; the header: "TIGERSWP", 1, 0
                lbsr    pn_clr
                leax    mod_end+BUF_SEC,pcr
                leay    s_magic,pcr
                ldb     #9
pn_h            lda     ,y+
                sta     ,x+
                decb
                bne     pn_h
                ldd     r_st,pcr
                leax    mod_end+BUF_SEC,pcr
                jsr     WriteLSN
                lbcs    rz_wr
                leax    mod_end+BUF_SEC,pcr ; the descriptor
                lbsr    pn_clr
                leax    mod_end+BUF_SEC,pcr
                lda     #$03            ; owner read and write (as mkrbf's)
                sta     ,x
                lda     year
                sta     3,x
                sta     13,x
                lda     month
                sta     4,x
                sta     14,x
                lda     day
                sta     5,x
                sta     15,x
                lda     hour
                sta     6,x
                lda     minutes
                sta     7,x
                lda     #1              ; FD.LNK
                sta     8,x
                inc     11,x            ; FD.SIZ = 256
                ldd     r_st,pcr        ; one segment: the header
                std     $11,x
                ldd     #1
                std     $13,x
                ldd     r_fd,pcr
                jsr     WriteLSN
                lbcs    rz_wr
                lbsr    m_flush
                lbcs    rz_wr
                lbsr    pn_dir          ; its name in the root
                lbcs    pn_e
                jsr     VMInfo          ; the pool: read again, the new one
                lda     p_i,pcr         ;   found (0 slots)
                ldb     #SW_ENT
                mul
                abx
                lda     #$FF
                sta     SW_DRV,x
                jsr     SwapScan
                lbsr    p_ent
                lda     #1
                sta     ,u
                clr     1,u
                andcc   #$FE
                rts
pn_e            leax    s_eroom,pcr
                lbra    rz_e
; pn_free: the next free sector from r_b on -> D, taken (in the map copy)
pn_free         ldd     r_b,pcr
                cmpd    r_tot,pcr
                bhs     pnf_no
                lbsr    bit
                bcs     pnf_no
                anda    ,x
                beq     pnf_got
                ldd     r_b,pcr
                addd    #1
                std     r_b,pcr
                bra     pn_free
pnf_got         ldd     r_b,pcr
                lbsr    bit
                ora     ,x
                sta     ,x
                inc     m_dty,pcr
                ldd     r_b,pcr
                addd    #1
                std     r_b,pcr
                subd    #1
                andcc   #$FE
                rts
pnf_no          orcc    #1
                rts
pn_clr          clrb
pnc_l           clr     ,x+
                decb
                bne     pnc_l
                rts
; pn_dir: ".swap" (descriptor r_fd) in the root folder (descriptor r_os):
; a free entry in its sectors (a name's first byte 0), or the first past
; its size within them (the size then 32 more). BUF_MAP: the root's
; descriptor, BUF_SEC: a sector of it. Carry set: no room (or an error)
pn_dir          lda     #$FF            ; (the map's buffer is used now)
                sta     m_sec,pcr
                ldd     r_os,pcr
                leax    mod_end+BUF_MAP,pcr
                jsr     ReadLSN
                lbcs    pd_no
                ldd     #0              ; the byte offset in the folder
                std     r_n,pcr
                leau    mod_end+BUF_MAP+$10,pcr ; its segments
pd_sg           ldd     3,u             ; (count 0: the end)
                lbeq    pd_no
                std     r_len,pcr
                ldd     1,u
                std     r_b,pcr
pd_sc           pshs    u
                ldd     r_b,pcr
                leax    mod_end+BUF_SEC,pcr
                jsr     ReadLSN
                puls    u
                lbcs    pd_no
                leax    mod_end+BUF_SEC,pcr
pd_en           ldd     r_n,pcr         ; past the folder's size: free
                cmpd    mod_end+BUF_MAP+$0B,pcr
                bhs     pd_grow
                tst     ,x
                beq     pd_got
pd_nx           leax    32,x
                ldd     r_n,pcr
                addd    #32
                std     r_n,pcr
                leay    mod_end+BUF_SEC+256,pcr
                pshs    y
                cmpx    ,s++
                bne     pd_en
                ldd     r_b,pcr         ; the next sector of the segment
                addd    #1
                std     r_b,pcr
                ldd     r_len,pcr
                subd    #1
                std     r_len,pcr
                bne     pd_sc
                leau    5,u
                bra     pd_sg
pd_grow         ldd     r_n,pcr         ; the size: 32 more
                addd    #32
                std     mod_end+BUF_MAP+$0B,pcr
                pshs    x
                ldd     r_os,pcr
                leax    mod_end+BUF_MAP,pcr
                jsr     WriteLSN
                puls    x
                lbcs    pd_no
pd_got          pshs    x               ; the entry: ".swap", 0s, its LSN
                ldb     #32
pd_z            clr     ,x+
                decb
                bne     pd_z
                ldx     ,s
                leay    s_swnm,pcr
                ldb     #5
pd_c            lda     ,y+
                sta     ,x+
                decb
                bne     pd_c
                puls    x
                ldd     r_fd,pcr
                std     30,x
                ldd     r_b,pcr
                leax    mod_end+BUF_SEC,pcr
                jsr     WriteLSN
                rts
pd_no           orcc    #1
                rts
s_swnm          fcc     ".swa"
                fcb     'p+$80

;----------------------------------------------------------------------
; helpers
;----------------------------------------------------------------------
; X = string -> D = its width in the system font

; D = 0..65535 in decimal at X (no leading zeros), X left at its zero
decw            pshs    d               ; the value
                clr     ,-s             ; a digit written yet
                leay    dw_tab,pcr
dw_n            clr     ,-s             ; 0 digit, 1 written, 2-3 value
                ldd     2,s
dw_s            cmpd    ,y
                blo     dw_d
                subd    ,y
                inc     ,s
                bra     dw_s
dw_d            std     2,s
                puls    a               ; 0 written, 1-2 value
                tsta
                bne     dw_p
                tst     ,s
                bne     dw_p
                ldd     ,y              ; the units: always
                cmpd    #1
                bne     dw_q
                clra
dw_p            adda    #'0
                sta     ,x+
                sta     ,s
dw_q            ldd     ,y++
                cmpd    #1
                bne     dw_n
                clr     ,x
                leas    3,s
                rts
dw_tab          fdb     10000,1000,100,10,1


s_title         fcn     "Memory"
s_tabs          fcn     "This computer"
                fcn     "Swap files"
                fcn     "Windows"
s_ok            fcn     "OK"
s_det           fcn     "Details..."
s_lmain         fcn     "Main memory:"
s_lext          fcn     "Extra memory:"
s_lswap         fcn     "Swap file:"
s_lfree         fcn     "Free for programs:"
s_64k           fcn     "64K"
s_mooh          fcn     " (MOOH)"
s_ondrv         fcn     " on "
s_indrv         fcn     " on several drives"
s_sw1           fcn     "A swap file is space on a disk that TIGER"
s_sw2           fcn     "uses as extra memory when its own is full."
s_keep          fcn     "GUI Refresh Memory"
s_o1            fcn     "In memory"
                fcn     "Fastest. Best with floppy disks."
s_o2            fcn     "On the hard drive: a faster disk"
                fcn     "Windows open a moment slower; files faster."
s_o3            fcn     "On the hard drive: more for programs"
                fcn     "Recommended. Programs get more room."
s_nohd          fcn     "With a swap file on a hard drive: two more."
s_next          fcn     "Takes effect the next time TIGER starts."
s_d1            fcn     "Behind windows: "
s_d1m           fcn     "3K of memory"
s_d1h           fcn     "1K + hard drive"
s_d2            fcn     "Disk speed-up: "
s_d2c           fcn     "11 sectors (2.75K)"
s_d3            fcn     "Program room: "
s_pages         fcn     " pages, "
s_d4            fcn     "Extra memory: "
s_blocks        fcn     " blocks of 8K"
s_none          fcn     "none"
s_file          fcn     "TIGER Prefs"
s_rgmem         fcn     "Memory/Windows"
s_drv           zmb     8               ; (0.740: sn_put)
s_noswap        fcn     "no swap file"
s_k             fcn     "K"
s_free          fcn     "K free"
s_magic         fcc     "TIGERSWP"
                fcb     1
s_e1            zmb     30              ; (0.740: built, sn_msg)
s_e1b           fcn     " swap file unchanged:"
s_nul           fcb     0
                include "sname.inc"
s_eroom         fcn     "not that much room in one piece."
s_ebig          fcn     "this kind of disk is not done yet."
s_eread         fcn     "the disk could not be read."
s_ewrite        fcn     "the disk could not be written."

p_drv0          fcb     0
p_i             fcb     0
p_r             fcb     0
p_rd            fcb     0
p_ty            fcb     0
p_mx            fdb     0
p_why           fdb     0
p_num           zmb     24
m_tab           fcb     0
m_cfg           fcb     0
m_cfg0          fcb     0
m_hd            fcb     0
o_y             fcb     0
sw_n            fcb     0
sw_d            fcb     0
sw_s            fdb     0
r_drv           fcb     $FF,$FF,$FF
d_wt            zmb     4
d_l1            zmb     40
d_l2            zmb     40
d_l3            zmb     40
d_l4            zmb     40
r_fd            fdb     0
r_tot           fdb     0
r_msz           fdb     0
r_os            fdb     0
r_ol            fdb     0
r_b             fdb     0
r_n             fdb     0
r_len           fdb     0
r_st            fdb     0
p_tab           zmb     4*24

ui_rec          zmb     UR_SIZE         ; the UI Library's record (include/uilib.inc)
                include "tiger4.inc"    ; (TIGER 4: tools/mkbsw.py)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
