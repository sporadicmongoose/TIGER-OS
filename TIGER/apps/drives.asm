; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; drives.asm - the Drives control panel (2026-11-01: as GEOS's
; CONFIGURE, before the OS utilities; it joins one Settings panel later).
; A desk accessory, opened by geos > Settings...: how many drives the
; CoCo has and of which kind, for the Kernal (numDrives, driveType) and
; the deskTop (one drive icon each).
;
; Each drive: its tracks (35, the CoCo's standard; 40; 80), its sides and
; its size (5.25 or 3.5: 40-track 3 1/2" and 80-track 5 1/4" drives were
; made too), each chosen on its own (DRV_* bits). A double-sided drive picks its side
; with DSKREG bit 6, the line drive D is selected with, so once any drive
; is double sided there can be 3 drives at most: "4" is shown dimmed then,
; and with 4 drives the double-sided kinds are dimmed. Neither can be
; chosen by accident.
;
;
; (2026-12-20) The drives are a list (the UI Library's list box): the
; floppies first, four at most, then every drive of another kind by its
; device's name, and "Add a drive..." while there is room for one; more
; than show scroll. The chosen one's settings are under the list: a
; floppy's tracks, sides and size, another kind's Change kind and Remove.
; The arrow keys choose the drive above or below.
;
; OK: the Kernal takes the setup and it is saved in "TIGER Prefs" (read
; at start-up). Cancel, the close box or BREAK: nothing changes.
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

WX0             equ     24              ; the window (0.550: within the save-
WX1             equ     231             ;   under area, 3K: 27 byte columns
WY0             equ     40              ;   x 112 rows)
WY1             equ     150
CY              equ     WY0+15          ; the count buttons' top
LX              equ     WX0+6           ; (2026-12-20: the drives as a list)
LY              equ     WY0+30          ;   the list box: every drive, the
LROWS           equ     3               ;   floppies first, then the others,
LRH             equ     12              ;   scrolled when there are more
ESZ             equ     32              ;   than show; an entry's text
LMAX            equ     5               ;   (4 drives and "Add a drive...")
SY              equ     LY+LROWS*LRH+4  ; the chosen drive's settings
KX0             equ     74              ; another kind's: Change kind,
KX1             equ     144             ;   Remove
RX0             equ     150
RX1             equ     200
BY              equ     WY1-20          ; OK / Cancel top

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     256             ; a sector for TIGER Prefs
mod_name        fcs     "Drives"

;----------------------------------------------------------------------
; its window, so TIGER keeps only that area while it is open (0.535): "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"
                fcb     WY1+1,WY0
                fdb     WX0,WX1+1
da_start        clr     c_n,pcr         ; a copy to change: the floppies (0.548:
                clr     o_n,pcr         ;   2026-11-09: the hard
                ldd     #0              ;   drive was not listed, and fewer
                std     c_t,pcr         ;   floppies took it away), apart
                std     c_t+2,pcr       ;   from the drives of other kinds (a
                ldx     #driveType      ;   hard drive, DriveWire), which are
                clrb                    ;   listed after them as they are
ds_cp           cmpb    numDrives
                bhs     ds_d
                lda     b,x
                pshs    b
                bita    #DRV_KIND
                bne     ds_o
                leay    c_t,pcr
                ldb     c_n,pcr
                sta     b,y
                inc     c_n,pcr
                bra     ds_n
ds_o            ldb     o_n,pcr
                leay    o_t,pcr
                sta     b,y
                leay    o_s,pcr         ; (2026-12-20) its place now: its
                lda     ,s              ;   device's name in the list
                sta     b,y
                inc     o_n,pcr
                tst     o_l,pcr         ; (the first one's letter)
                bne     ds_n
                ldb     ,s
                incb
                stb     o_l,pcr
ds_n            puls    b
                incb
                cmpb    #4
                blo     ds_cp
ds_d            lda     #$FF            ; none chosen
                sta     d_sel,pcr
                lbsr    w_draw
                lbsr    d_cnt
                lbsr    s_draw
                leax    d_click,pcr
                stx     otherPressVec
                leax    d_key,pcr
                stx     keyVector
                rts

;----------------------------------------------------------------------
; drawing
;----------------------------------------------------------------------
w_draw          lda     #WY0            ; the window (0.536: the UI Library)
                sta     <r2L
                lda     #WY1
                sta     <r2H
                ldd     #WX0
                std     <r3
                ldd     #WX1
                std     <r4
                leax    s_title,pcr
                UI      UI_WIN
                ldy     #WX0+6          ; the fixed words
                leax    s_count,pcr
                lda     #CY+8
                lbsr    text
                ldd     #LX             ; the list (2026-12-20: the UI
                std     ui_lst+UL_X,pcr ;   Library's list box, as the File
                lda     #LY             ;   Selector's)
                sta     ui_lst+UL_Y,pcr
                ldd     #(WX1-WX0-12)*256+LROWS
                std     ui_lst+UL_W,pcr
                lda     #LRH
                sta     ui_lst+UL_RH,pcr
                leax    l_tab,pcr
                stx     ui_lst+UL_TAB,pcr
                lda     #ESZ
                sta     ui_lst+UL_ESZ,pcr
                clr     ui_lst+UL_FLG,pcr
                clr     ui_lst+UL_TOP,pcr
                lda     #$FF
                sta     ui_lst+UL_SEL,pcr
                lbsr    l_build
                sta     ui_lst+UL_CNT,pcr
                UIL     UI_LIST
                lda     #BY             ; Cancel, OK: placed by the UI
                leax    s_cancel,pcr    ;   (0.536: the UI Library)
                leay    s_ok,pcr
                UI      UI_PAIR
                rts

; Y = x, X = string, A = baseline: draw it
text            sty     <r11
                sta     <r1H
                stx     <r0
                jmp     PutString

; what changes: the count buttons, the list, the chosen drive's settings
d_dyn           bsr     d_cnt
                lbsr    d_lst
                lbra    s_draw

; the count buttons: 1 2 3 4
d_cnt           clra                    ; clear them
                jsr     SetPattern
                lda     #CY
                sta     <r2L
                lda     #CY+11
                sta     <r2H
                ldd     #140
                std     <r3
                ldd     #WX1-2
                std     <r4
                jsr     Rectangle
                lda     #CY
                sta     b_y0,pcr
                clr     d_i,pcr
dd_c            lda     d_i,pcr
                leax    cnt_x,pcr
                ldb     a,x
                clra
                std     b_x0,pcr
                addd    #15
                std     b_x1,pcr
                lda     d_i,pcr
                lsla
                leax    s_digits,pcr
                leax    a,x
                stx     b_lbl,pcr
                lda     d_i,pcr
                inca
                clr     b_sel,pcr
                cmpa    c_n,pcr
                bne     dd_c1
                inc     b_sel,pcr
dd_c1           clr     b_dim,pcr
                lbsr    cnt_ok          ; (0.548: room for the other drives)
                bne     dd_c3
                cmpa    #4              ; 4: not with a double-sided drive
                bne     dd_c2
                lbsr    any_ds
                beq     dd_c2
dd_c3           inc     b_dim,pcr
dd_c2           lbsr    btn
                inc     d_i,pcr
                lda     d_i,pcr
                cmpa    #4
                blo     dd_c
                rts

; the list's entries again, its rows redrawn (the chosen one kept if it is
; still there, the first row showing limited)
d_lst           lbsr    l_build
                sta     ui_lst+UL_CNT,pcr
                ldb     c_n,pcr         ; (a drive: not "Add a drive...")
                addb    o_n,pcr
                pshs    b
                ldb     d_sel,pcr
                cmpb    ,s+
                blo     dl_1
                ldb     #$FF
                stb     d_sel,pcr
dl_1            stb     ui_lst+UL_SEL,pcr
                suba    #LROWS
                bcc     dl_2
                clra
dl_2            cmpa    ui_lst+UL_TOP,pcr
                bhs     dl_3
                sta     ui_lst+UL_TOP,pcr
dl_3            UIL     UI_LROWS
                rts

; the entries into l_tab: "FD0:  35 tracks, SS, 5.25 in.", then the
; others, "HD0:  Hard drive (IDE)", then "Add a drive..." if there is room
; for one; A = how many
l_build         leau    l_tab,pcr
                clr     d_i,pcr
lb_f            lda     d_i,pcr
                cmpa    c_n,pcr
                bhs     lb_o
                tfr     u,x
                lbsr    f_ent
                leau    ESZ,u
                inc     d_i,pcr
                bra     lb_f
lb_o            clr     d_i,pcr
lb_ol           lda     d_i,pcr
                cmpa    o_n,pcr
                bhs     lb_a
                tfr     u,x
                lbsr    o_ent
                leau    ESZ,u
                inc     d_i,pcr
                bra     lb_ol
lb_a            lda     c_n,pcr
                adda    o_n,pcr
                lbsr    room
                bne     lb_x
                tfr     u,x
                leay    s_add,pcr
                lbsr    sn_cat
                lda     c_n,pcr
                adda    o_n,pcr
                inca
                rts
lb_x            lda     c_n,pcr
                adda    o_n,pcr
                rts

; Z set if another drive can be added (after A and B floppies, four in
; all, as DOS letters them: cnt_ok)
room            lda     c_n,pcr
                cmpa    #2
                blo     rm_n
                adda    o_n,pcr
                cmpa    #4
                bhs     rm_n
                clra                    ; Z set
                rts
rm_n            lda     #1              ; Z clear
                rts

; X = where, A = a floppy (0-3): its entry
f_ent           pshs    a
                ldd     #$4644          ; "FD"
                std     ,x++
                lda     ,s
                adda    #'0
                ldb     #':
                std     ,x++
                ldd     #$2020
                std     ,x++
                puls    a
                leay    c_t,pcr
                lda     a,y
                pshs    a
                anda    #DRV_TRACKS
                leay    b_tab+4,pcr     ; (the buttons' labels: "35")
                cmpa    #DRV_T35
                beq     fe_t
                leay    b_tab+13,pcr
                cmpa    #DRV_T40
                beq     fe_t
                leay    b_tab+22,pcr
fe_t            lbsr    sn_cat
                leay    s_trk,pcr
                lbsr    sn_cat
                lda     ,s
                leay    b_tab+31,pcr    ; "SS", "DS"
                bita    #DRV_DS
                beq     fe_s
                leay    b_tab+40,pcr
fe_s            lbsr    sn_cat
                leay    s_comma,pcr
                lbsr    sn_cat
                puls    a
                leay    b_tab+49,pcr    ; "5.25", "3.5"
                bita    #DRV_35IN
                beq     fe_z
                leay    b_tab+58,pcr
fe_z            lbsr    sn_cat
                leay    s_inch,pcr
                lbra    sn_cat

; X = where, A = another kind's drive (0-3 of o_t): its entry, by its
; device's name (a drive added here has none yet: "-")
o_ent           pshs    a
                leay    o_s,pcr
                lda     a,y
                bmi     oe_new
                lbsr    sn_put
                bra     oe_k
oe_new          lda     #'-
                sta     ,x+
oe_k            ldd     #$2020
                std     ,x++
                clr     ,x
                puls    a
                leay    o_t,pcr
                lda     a,y
                lbsr    k_str
                lbra    sn_cat

; A = a drive's type -> Y = its kind's name
k_str           anda    #DRV_KIND
                leay    s_kdw,pcr
                cmpa    #DRK_DW
                beq     ks_x
                leay    s_kbk,pcr
                cmpa    #DRK_BK
                beq     ks_x
                leay    s_khd,pcr       ; (0.560) the hard drive image served
                cmpa    #DRK_HD         ;   by DriveWire (FujiNet)
                beq     ks_x
                leay    s_ksdc,pcr      ; (0.616) an image on the CoCo SDC
                cmpa    #DRK_SDC
                beq     ks_x
                leay    s_kmsd,pcr      ; (0.666) the MOOH's SD card
                cmpa    #DRK_MSD
                beq     ks_x
                leay    s_kvhd,pcr      ; (0.738) an emulator's virtual disk
                cmpa    #DRK_VHD
                beq     ks_x
                leay    s_kpsg,pcr      ; (0.746) RAM0, the CoCoPSG's RAM
                cmpa    #DRK_PSG
                beq     ks_x
                leay    s_kauto,pcr     ; (2026-12-20) found at start-up
                cmpa    #DRK_AUTO
                beq     ks_x
                leay    s_kide,pcr
ks_x            rts

; the chosen drive's settings, under the list: a floppy's tracks, sides
; and size; another kind's Change kind and Remove; none chosen: a word
s_draw          clra
                jsr     SetPattern
                lda     #SY
                sta     <r2L
                sta     b_y0,pcr
                lda     #SY+11
                sta     <r2H
                ldd     #WX0+2
                std     <r3
                ldd     #WX1-2
                std     <r4
                jsr     Rectangle
                lda     d_sel,pcr
                bpl     sd_1
                ldy     #LX
                leax    s_pick,pcr
                lda     #SY+8
                lbra    text
sd_1            ldb     #ESZ            ; its name: the entry's, to the colon
                mul                     ;   ("-": a drive added here)
                leax    l_tab,pcr
                leax    d,x
                leay    s_drv,pcr
sd_n            lda     ,x+
                sta     ,y+
                cmpa    #':
                beq     sd_e
                cmpa    #$20
                bne     sd_n
                leay    -1,y
sd_e            clr     ,y
                ldy     #LX
                leax    s_drv,pcr
                lda     #SY+8
                lbsr    text
                lda     d_sel,pcr
                cmpa    c_n,pcr
                blo     sd_f
                clr     b_sel,pcr       ; another kind's: its two buttons
                clr     b_dim,pcr
                ldd     #KX0
                std     b_x0,pcr
                ldd     #KX1
                std     b_x1,pcr
                leax    s_kind,pcr
                stx     b_lbl,pcr
                lbsr    btn
                ldd     #RX0
                std     b_x0,pcr
                ldd     #RX1
                std     b_x1,pcr
                leax    s_rem,pcr
                stx     b_lbl,pcr
                lbra    btn
sd_f            sta     d_i,pcr         ; a floppy: its 7 buttons (b_tab)
                clr     d_j,pcr
dd_t            lda     d_j,pcr
                ldb     #9
                mul
                leax    b_tab,pcr
                leax    b,x
                ldb     ,x
                clra
                std     b_x0,pcr
                ldb     1,x
                std     b_x1,pcr
                leay    4,x
                sty     b_lbl,pcr
                lda     d_i,pcr         ; on when the drive's bits match
                leay    c_t,pcr
                lda     a,y
                anda    2,x
                clr     b_sel,pcr
                cmpa    3,x
                bne     dd_t1
                inc     b_sel,pcr
dd_t1           clr     b_dim,pcr       ; double sided: not with 4 drives
                lda     2,x
                cmpa    #DRV_DS
                bne     dd_t2
                lda     3,x
                beq     dd_t2
                lda     c_n,pcr
                cmpa    #4
                bne     dd_t2
                inc     b_dim,pcr
dd_t2           lbsr    btn
                inc     d_j,pcr
                lda     d_j,pcr
                cmpa    #7
                blo     dd_t
                rts

; A = a count of floppies: Z set if the other drives leave room for it
; (four letters in all; with others, A and B floppies, as DOS has them)
cnt_ok          pshs    a
                tst     o_n,pcr
                beq     cok_y
                cmpa    #2
                blo     cok_n
                adda    o_n,pcr
                cmpa    #4
                bhi     cok_n
cok_y           clra                    ; Z set
                puls    a,pc
cok_n           lda     #1              ; Z clear
                puls    a,pc

; Z clear if any drive is double sided
any_ds          leax    c_t,pcr
                ldb     #4
ad_l            lda     ,x+
                bita    #DRV_DS
                bne     ad_y
                decb
                bne     ad_l
                clra                    ; Z set: none
                rts
ad_y            lda     #1              ; Z clear
                rts

; a button 12 high from b_y0: b_x0..b_x1, b_lbl centred, inverted when
; b_sel, a dotted frame when b_dim
btn             lda     b_y0,pcr
                adda    #11
                sta     b_y1,pcr
                lda     #8
                sta     b_base,pcr
bt_go           lda     b_y0,pcr        ; (0.541: the UI Library's)
                sta     <r2L
                lda     b_y1,pcr
                sta     <r2H
                ldd     b_x0,pcr
                std     <r3
                ldd     b_x1,pcr
                std     <r4
                clrb
                tst     b_sel,pcr
                beq     bt_s
                incb
bt_s            tst     b_dim,pcr
                beq     bt_d
                orb     #2
bt_d            ldx     b_lbl,pcr
                UI      UI_LBTN
bt_x            rts

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
d_key           lda     keyData
                cmpa    #22             ; BREAK: Cancel
                lbeq    d_cancel
                cmpa    #27             ; (0.687) ESC too
                lbeq    d_cancel
                cmpa    #13             ; ENTER: OK
                lbeq    d_ok
                cmpa    #KEY_UP         ; (2026-12-20) the arrows: the drive
                beq     dk_up           ;   above or below in the list
                cmpa    #KEY_DOWN
                bne     dk_x
                lda     d_sel,pcr       ; ($FF: to the first)
                inca
                ldb     c_n,pcr
                addb    o_n,pcr
                pshs    b
                cmpa    ,s+
                blo     dk_s
dk_x            rts
dk_up           lda     d_sel,pcr
                bmi     dk_0
                beq     dk_x
                deca
                bra     dk_s
dk_0            clra
                tst     ui_lst+UL_CNT,pcr
                beq     dk_x
dk_s            sta     d_sel,pcr
                UIL     UI_LSEL
                lbra    s_draw

d_click         tst     <mouseData      ; presses (a release: the list's
                bmi     dc_rel          ;   thumb let go)
                ldd     <mouseXPos
                tsta
                bne     dc_x
                stb     d_mx,pcr
                lda     <mouseYPos
                sta     d_my,pcr
                UI      UI_INCLOSE      ; the close box: Cancel
                lbcs    d_cancel
                lda     d_my,pcr
                cmpa    #CY             ; the count
                blo     dc_x
                cmpa    #CY+11
                bhi     dc_l
                clr     d_i,pcr
dc_cl           lda     d_i,pcr
                leax    cnt_x,pcr
                ldb     a,x
                cmpb    d_mx,pcr
                bhi     dc_cn
                addb    #15
                cmpb    d_mx,pcr
                blo     dc_cn
                inca
                lbra    set_n
dc_cn           inc     d_i,pcr
                lda     d_i,pcr
                cmpa    #4
                blo     dc_cl
dc_x            rts
dc_rel          tst     ui_lst+UL_FLG,pcr
                bpl     dc_x
                UIL     UI_LHIT
                rts
dc_l            UIL     UI_LHIT         ; the list: a drive chosen, or
                cmpa    #1              ;   "Add a drive..."; the scroll
                beq     dc_e            ;   bar: done there
                tsta
                bne     dc_x
                lda     d_my,pcr
                cmpa    #SY             ; the chosen drive's settings
                blo     dc_x
                cmpa    #SY+11
                bhi     dc_b
                lda     d_sel,pcr
                bmi     dc_x
                cmpa    c_n,pcr
                bhs     dc_o
                sta     d_i,pcr         ; a floppy's buttons
                clr     d_j,pcr
dc_tl           lda     d_j,pcr
                ldb     #9
                mul
                leax    b_tab,pcr
                leax    b,x
                lda     d_mx,pcr
                cmpa    ,x
                blo     dc_tn
                cmpa    1,x
                lbls    set_f
dc_tn           inc     d_j,pcr
                lda     d_j,pcr
                cmpa    #7
                blo     dc_tl
                rts
dc_o            suba    c_n,pcr         ; another kind's: B = which
                tfr     a,b
                lda     d_mx,pcr
                cmpa    #KX0
                blo     dc_x
                cmpa    #KX1
                lbls    k_next
                cmpa    #RX0
                blo     dc_x
                cmpa    #RX1
                lbls    o_rem
                rts
dc_e            lda     c_n,pcr         ; B = the entry
                adda    o_n,pcr
                pshs    a
                cmpb    ,s+
                lbhs    o_add
                stb     d_sel,pcr
                tfr     b,a
                UIL     UI_LSEL
                lbra    s_draw
dc_b            cmpa    #BY             ; OK, Cancel
                lblo    dc_x
                cmpa    #BY+13
                lbhi    dc_x
                UI      UI_PAIRHIT      ; (placed by the UI: 0.532)
                deca
                lbeq    d_cancel
                deca
                lbeq    d_ok
                rts

; (0.554; 2026-11-09: Settings > Drives chooses the kinds; 2026-12-20: a
; button) B = another kind's drive: its next kind, in turn DriveWire,
; Becker, IDE, the CoCo SDC (0.616), the MOOH's SD card (0.666), the
; virtual hard disk (0.738), the CoCoPSG's RAM disk (0.746), the hard drive
; found at start-up, then DriveWire again. Their drivers load at the next
; start-up.
k_next          leax    o_t,pcr
                lda     b,x
                anda    #DRV_KIND
                adda    #$10            ; the next kind
                cmpa    #DRK_HD         ; (past IDE, the CoCo SDC: the hard
                bne     kn_k            ;   drive image served by DriveWire
                adda    #$10            ;   is the launch disk's)
kn_k            cmpa    #DRK_AUTO
                bls     kn_s
                lda     #DRK_DW
kn_s            ora     #3
                sta     b,x
kn_d            inc     d_kch,pcr       ; (the drivers: at the next start-up)
                lbra    d_dyn

; (2026-12-20) B = another kind's drive: taken out of the list, the ones
; after it moved up
o_rem           leax    o_t,pcr
                leay    o_s,pcr
or_l            incb
                cmpb    #4
                bhs     or_e
                lda     b,x
                decb
                sta     b,x
                incb
                lda     b,y
                decb
                sta     b,y
                incb
                bra     or_l
or_e            clr     3,x
                dec     o_n,pcr
                bra     kn_d

; "Add a drive...": a DriveWire drive after the others, chosen (a press
; on another kind to change it)
o_add           lbsr    room
                bne     oa_x
                ldb     o_n,pcr
                leax    o_t,pcr
                lda     #DRK_DW|3
                sta     b,x
                leax    o_s,pcr
                lda     #$FF            ; (no device's name yet)
                sta     b,x
                inc     o_n,pcr
                addb    c_n,pcr
                stb     d_sel,pcr
                inc     d_kch,pcr
                lbsr    d_dyn
                lda     d_sel,pcr       ; (scrolled to it)
                UIL     UI_LSEL
oa_x            rts

; A = drives wanted: 4 not with a double-sided drive; new drives standard,
; drives gone none
set_n           lbsr    cnt_ok          ; (0.548) not with the other drives
                bne     sn_x
                cmpa    #4
                bne     sn_1
                lbsr    any_ds
                bne     sn_x
                lda     #4
sn_1            sta     c_n,pcr
                leax    c_t,pcr
                clrb
sn_l            cmpb    c_n,pcr
                bhs     sn_off
                tst     b,x
                bne     sn_n
                lda     #DRV_SS35
                sta     b,x
                bra     sn_n
sn_off          clr     b,x
sn_n            incb
                cmpb    #4
                blo     sn_l
                lda     #$FF            ; (the list's places moved)
                sta     d_sel,pcr
                lbra    d_dyn
sn_x            rts

; X = a b_tab button for drive d_i: its bits into the drive's kind;
; double sided not with 4 drives
set_f           lda     2,x
                cmpa    #DRV_DS
                bne     sf_1
                tst     3,x
                beq     sf_1
                lda     c_n,pcr
                cmpa    #4
                beq     sn_x
sf_1            leay    c_t,pcr
                ldb     d_i,pcr
                leay    b,y
                lda     2,x             ; (kind & ~mask) | value
                coma
                anda    ,y
                ora     3,x
                sta     ,y
                lbra    d_dyn

d_cancel        jmp     RstrAppl

; OK: to the Kernal, then to "TIGER Prefs" (its one sector rewritten);
; no such file: kept until the CoCo is switched off, and said so
d_ok            leay    n_t,pcr         ; the setup: the floppies, then the
                ldd     #0              ;   others
                std     ,y
                std     2,y
                leax    c_t,pcr
                ldb     c_n,pcr
dok_f           lda     ,x+
                sta     ,y+
                decb
                bne     dok_f
                leax    o_t,pcr
                ldb     o_n,pcr
                beq     dok_e
dok_o           lda     ,x+
                sta     ,y+
                decb
                bne     dok_o
dok_e           lda     c_n,pcr
                adda    o_n,pcr
                sta     n_n,pcr
                clr     d_late,pcr      ; the others' letters moved: their
                lda     d_kch,pcr       ;   (or their kinds, 0.554)
                lbne    dok_l
                tst     o_n,pcr         ;   drivers, the system drive, swap
                beq     dok_k           ;   follow at the next start-up
                lda     c_n,pcr
                inca
                cmpa    o_l,pcr
                beq     dok_k
dok_l           inc     d_late,pcr
                bra     dok_s
dok_k           lda     n_n,pcr         ; else into effect now
                sta     numDrives
                leax    n_t,pcr
                ldy     #driveType
                ldb     #4
dok_cp          lda     ,x+
                sta     ,y+
                decb
                bne     dok_cp
dok_s           lda     sysDrv          ; the system drive's TIGER Prefs
                lbsr    dk_save         ;   (0.546), and (0.614) the launch
                lbcs    dok_no          ;   disk's, drive A, which start-up
                lda     sysDrv          ;   reads (a hard drive started from
                beq     dok_y           ;   a floppy); a failure there is
                clra                    ;   not said: the hard drive has them
                lbsr    dk_save
dok_y
                lda     sysDrv          ; (a floppy system: no registry,
                ldx     #driveType      ;   the I/O Library not read)
                ldb     a,x
                andb    #DRV_KIND
                beq     dok_y2
                IO      IO_RSYNC        ; (0.705) the registry too, if any
dok_y2
                tst     d_late,pcr
                beq     dok_x
                leax    dlg_late,pcr    ; (said: the letters at start-up)
                stx     <r0
                jsr     DoDlgBox
dok_x           jmp     RstrAppl
; dk_save: TIGER Prefs on drive A (0-3) given the drives; carry set if not
dk_save         adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                lbcs    dks_n
                leax    s_file,pcr
                stx     <r6
                jsr     FindFile
                lbcs    dks_n
                ldd     #256
                std     <r2
                leax    mod_end,pcr
                stx     <r7
                jsr     ReadFile
                lbcs    dks_n
                leay    d_wt,pcr        ; its sector, for WriteFile
                lda     fileTrScTab
                lbeq    dks_n
                sta     ,y
                lda     fileTrScTab+1
                sta     1,y
                clr     2,y
                clr     3,y
                leax    mod_end,pcr
                lda     #'T
                sta     ,x
                lda     #2              ; version 2
                sta     1,x
                lda     n_n,pcr
                sta     2,x
                leay    n_t,pcr
                ldb     #4
dok_t           lda     ,y+
                sta     3,x
                leax    1,x
                decb
                bne     dok_t
                leax    d_wt,pcr
                stx     <r6
                leax    mod_end,pcr
                stx     <r7
                jsr     WriteFile
                lbcs    dks_n
                andcc   #$FE
                rts
dks_n           orcc    #1
                rts
dlg_late        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_late1
                fcb     DBTXTSTR,16,38
                fdb     s_late2
                fcb     OK,16,70
                fcb     0
dok_no          leax    dlg_nos,pcr     ; no TIGER Prefs: said in a box
                stx     <r0             ;   (0.550: the window has no room
                jsr     DoDlgBox        ;   for a note)
                jmp     RstrAppl
dlg_nos         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_nos1
                fcb     DBTXTSTR,16,38
                fdb     s_nos2
                fcb     OK,16,70
                fcb     0

;----------------------------------------------------------------------
; helpers
;----------------------------------------------------------------------

; X = string -> D = its width in the system font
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

cnt_x           fcb     150,168,186,204 ; the count buttons' left edges
; a drive's buttons: x0, x1, mask, value, label (5 bytes)
b_tab           fcb     74,90,DRV_TRACKS,DRV_T35
                fcn     "35"
                fcb     0,0
                fcb     93,109,DRV_TRACKS,DRV_T40
                fcn     "40"
                fcb     0,0
                fcb     112,128,DRV_TRACKS,DRV_T80
                fcn     "80"
                fcb     0,0
                fcb     136,153,DRV_DS,0
                fcn     "SS"
                fcb     0,0
                fcb     156,173,DRV_DS,DRV_DS
                fcn     "DS"
                fcb     0,0
                fcb     181,203,DRV_35IN,0
                fcn     "5.25"
                fcb     206,226,DRV_35IN,DRV_35IN
                fcn     "3.5"
                fcb     0
s_digits        fcn     "1"
                fcn     "2"
                fcn     "3"
                fcn     "4"
s_title         fcn     "Drives"
s_count         fcn     "Floppy drives:"
s_drv           zmb     8               ; (0.740: sn_put)
                include "sname.inc"
s_add           fcn     "Add a drive..."
s_pick          fcn     "Pick a drive in the list."
s_kind          fcn     "Change kind"
s_rem           fcn     "Remove"
s_trk           fcn     " tracks, "
s_comma         fcn     ", "
s_inch          fcn     " in."
s_kauto         fcn     "Hard drive (auto)"
s_kdw           fcn     "DriveWire"
s_kbk           fcn     "DriveWire (Becker)"
s_kide          fcn     "Hard drive (IDE)"
s_ksdc          fcn     "CoCo SDC image"
s_kmsd          fcn     "MOOH SD card"
s_kvhd          fcn     "Virtual hard disk"
s_kpsg          fcn     "CoCoPSG RAM disk"
s_khd           fcn     "Hard drive (DriveWire)"
s_late1         fcn     "The device names change"
s_late2         fcn     "when TIGER starts again."
s_nos1          fcn     "Kept until power-off: this disk has"
s_nos2          fcn     "no TIGER Prefs file to save it in."
s_cancel        fcn     "Cancel"
s_ok            fcn     "OK"
s_file          fcn     "TIGER Prefs"

c_n             fcb     0               ; the setup being made: the floppies
c_t             zmb     4
o_n             fcb     0               ; the other kinds' drives (as they are)
o_t             zmb     4
o_s             zmb     4               ; their places at the start ($FF: new)
o_l             fcb     0               ; the first one's letter + 1 (0: none)
d_kch           fcb     0               ; a kind changed (0.554)
n_n             fcb     0               ; the setup made
n_t             zmb     4
d_late          fcb     0
d_i             fcb     0
d_sel           fcb     $FF             ; the drive chosen in the list
d_j             fcb     0
d_w             fdb     0
d_x             fdb     0
d_mx            fcb     0
d_my            fcb     0
d_wt            zmb     4               ; TIGER Prefs' sector, then the end
b_x0            fdb     0               ; the button being drawn
b_x1            fdb     0
b_y0            fcb     0
b_y1            fcb     0
b_base          fcb     0
b_lbl           fdb     0
b_sel           fcb     0
b_dim           fcb     0

ui_rec          zmb     UR_SIZE         ; the UI Library's record (include/uilib.inc)
ui_lst          zmb     UL_SIZE         ; the list's
l_tab           zmb     LMAX*ESZ        ; its entries

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
