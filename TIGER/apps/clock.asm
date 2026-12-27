; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; clock.asm - the Clock panel of System Settings (2026-11-02; then: the first one was
; "busy": redrawn after GS/OS's Time panel and the Mac's Date & Time). A
; desk accessory kept as a SYSTEM file.
;
; One narrow column: the time in a box, the date in a box (the month by
; name: "Nov 02 2026", in the order chosen), each with a small up/down
; arrow at its right (as BeOS's); a line; the date order (MM/DD/YY,
; DD/MM/YY, YY-MM-DD) and 12-hour / 24-hour as radio buttons; a line;
; Cancel and OK. Click a number (or LEFT/RIGHT) to choose it; the arrows
; or UP/DOWN change it; AM/PM is a number too (it flips the hour by 12).
;
; The CoCo has no clock chip: the Kernal counts the time from the 60 Hz
; field interrupt and forgets it at power-off. OK sets the clock only if a
; number changed (so it does not go back by however long the panel was
; open) and saves the format in clkFmt and "TIGER Prefs" (byte 7).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "iolib.inc"

WX0             equ     56
WX1             equ     199
WY0             equ     26
WY1             equ     152
BX0             equ     80              ; the boxes
BX1             equ     163
SPX             equ     168             ; the arrows (a byte column)
TB              equ     46              ; time box top (14 high)
DB              equ     64              ; date box top
L1              equ     85              ; the lines
L2              equ     126
RY              equ     91              ; radio rows: RY, +12, +24
RL              equ     64              ; radio columns (byte columns)
RR              equ     136
BY              equ     132             ; Cancel, OK
BW              equ     48

F_MO            equ     0               ; the numbers
F_DY            equ     1
F_YR            equ     2
F_HR            equ     3
F_MI            equ     4
F_AP            equ     5

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     256             ; TIGER Prefs' sector
mod_name        fcs     "Clock"

;----------------------------------------------------------------------
; its window, so TIGER keeps only that area while it is open (0.532): "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"
                fcb     WY1+1,WY0
                fdb     WX0,WX1+1
da_start        pshs    cc              ; the clock now (one moment; FIRQ
                orcc    #$50            ;   stays as it was)
                lda     month
                sta     v,pcr
                lda     day
                sta     v+1,pcr
                lda     year
                sta     v+2,pcr
                lda     hour
                sta     v+3,pcr
                lda     minutes
                sta     v+4,pcr
                puls    cc
                lda     clkFmt
                sta     fmt,pcr
                clr     chg,pcr
                clr     done,pcr
                clr     pg2,pcr         ; (0.641: the clock's page)
                lda     utilCmd         ; offered at start-up (the deskTop:
                clr     utilCmd         ;   utilCmd 1): from the time last
                sta     st,pcr          ;   (0.641: the colours asked after)
                deca                    ;   set, kept in TIGER Prefs (bytes
                bne     ds_now          ;   32-36; 2026-11-07)
                lbsr    rd_prefs
                pshs    cc
                lbsr    ok_back         ; (the drive it was on)
                puls    cc
                bcs     ds_now
                lda     mod_end+P_TIME,pcr ; (a month: one was kept)
                beq     ds_now
                cmpa    #12
                bhi     ds_now
                leax    mod_end+P_TIME,pcr
                leay    v,pcr
                ldb     #5
ds_c            lda     ,x+
                sta     ,y+
                decb
                bne     ds_c
                inc     chg,pcr         ; (OK sets it even unchanged)
ds_now
                lda     #F_HR
                sta     sel,pcr
                bsr     w_draw
                bsr     redraw
                leax    p_click,pcr
                stx     otherPressVec
                leax    p_key,pcr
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
                lda     #L1
                ldx     #WX0+6
                ldy     #WX1-6
                lbsr    hline
                lda     #L2
                ldx     #WX0+6
                ldy     #WX1-6
                lbsr    hline
                lda     #TB             ; the arrows
                lbsr    spin
                lda     #DB
                lbsr    spin
                lda     #BY             ; Cancel, OK: placed by the UI
                leax    s_cancel,pcr    ;   (0.536: the UI Library)
                leay    s_ok,pcr
                UI      UI_PAIR
                rts

; the boxes' contents and the radio buttons, as they are now
redraw          lda     #TB             ; the boxes: cleared and framed
                lbsr    box
                lda     #DB
                lbsr    box
                clr     f_i,pcr         ; every number
rd_l            lda     f_i,pcr
                bsr     draw_f
                inc     f_i,pcr
                lda     f_i,pcr
                cmpa    #6
                blo     rd_l
                ldy     #0              ; the time's ":" (after the hour)
                lda     #F_HR
                lbsr    f_rect
                leay    13,y
                leax    s_colon,pcr
                lda     #TB+10
                lbsr    text
                clr     c_i,pcr         ; the radio buttons
rd_c            lbsr    radio
                inc     c_i,pcr
                lda     c_i,pcr
                cmpa    #5
                blo     rd_c
                rts

; draw_f: number A in its slot (cleared first), inverted if chosen; not
; shown (AM/PM on a 24-hour clock): nothing. Only that slot changes on the
; screen (2026-11-02: the boxes flickered as a whole).
draw_f          sta     d_f,pcr
                lbsr    f_rect
                lbcs    dw_x
                tfr     y,d             ; the slot
                subd    #1
                std     d_x0,pcr
                lda     d_f,pcr
                lbsr    f_wid
                addd    d_x0,pcr
                std     d_x1,pcr
                lda     d_f,pcr
                lbsr    f_base
                suba    #8
                sta     d_y0,pcr
                clra                    ; cleared
                jsr     SetPattern
                lda     d_y0,pcr
                tfr     a,b
                addb    #10
                ldx     d_x0,pcr
                ldy     d_x1,pcr
                lbsr    rect
                lda     d_f,pcr         ; its text (f_str uses Y)
                sta     f_i,pcr
                lbsr    f_str
                pshs    x
                lda     d_f,pcr
                lbsr    f_rect          ; (f_rect uses X)
                puls    x
                lda     d_f,pcr
                lbsr    f_base
                lbsr    text
                lda     d_f,pcr         ; the chosen one: inverted
                cmpa    sel,pcr
                bne     dw_x
                lda     d_y0,pcr
                sta     <r2L
                adda    #10
                sta     <r2H
                ldd     d_x0,pcr
                std     <r3
                ldd     d_x1,pcr
                std     <r4
                jsr     InvertRectangle
dw_x            rts

; sel_to: A = the number to choose: the old one and the new one redrawn
sel_to          clr     typed,pcr       ; (another field: typing starts anew)
                ldb     sel,pcr
                sta     sel,pcr
                pshs    a
                tfr     b,a
                lbsr    draw_f
                puls    a
                lbra    draw_f

; after a change: the chosen number, and what follows from it (the hour
; and AM/PM together; the day, kept within its month)
draw_chg        lda     sel,pcr
                lbsr    draw_f
                lda     sel,pcr
                cmpa    #F_HR
                blo     dc_d
                lda     #F_HR
                lbsr    draw_f
                lda     #F_AP
                lbra    draw_f
dc_d            lda     #F_DY
                lbra    draw_f

; A = a box's top: cleared inside, framed
box             sta     t_y,pcr
                clra
                jsr     SetPattern
                lda     t_y,pcr
                tfr     a,b
                addb    #13
                ldx     #BX0
                ldy     #BX1
                lbsr    rect
                clra                    ; (rounded, inset)
                jmp     RoundBox

; A = a box's top: the up/down arrows beside it
spin            ldx     #SPX            ; (0.541: the UI Library's)
                UI      UI_SPIN
                rts

; radio button c_i: 0-2 the date orders, 3-4 12/24 hour
radio           lda     c_i,pcr         ; (0.541: the UI Library's)
                bsr     c_xy            ; X = x, A = top
                pshs    a,x
                bsr     c_on
                bne     ra_f
                ldb     #1
                bra     ra_d
ra_f            clrb
ra_d            puls    a,x
                UI      UI_RADIO
                lda     c_i,pcr         ; its label
                bsr     c_xy
                leay    10,x
                adda    #7
                pshs    a,y
                lda     c_i,pcr
                leax    s_choices,pcr
ra_n            deca
                bmi     ra_l
ra_s            tst     ,x+
                bne     ra_s
                bra     ra_n
ra_l            puls    a,y
                lbra    text
; A = a choice -> X = its x, A = its top
c_xy            ldx     #RL
                cmpa    #3
                blo     cx_y
                ldx     #RR
                suba    #3
cx_y            ldb     #12
                mul
                addb    #RY
                tfr     b,a
                rts

; Z set if choice c_i is in force
c_on            lda     c_i,pcr
                ldb     fmt,pcr
                cmpa    #3
                bhs     co_h
                andb    #CLK_DMY|CLK_YMD ; 0 MDY, 1 DMY, 2 YMD
                lsrb
                bra     co_c
co_h            andb    #CLK_24H        ; 3: 12-hour, 4: 24-hour
                addb    #3
co_c            pshs    b
                cmpa    ,s+
                rts


;----------------------------------------------------------------------
; the numbers: where, how wide, what
;----------------------------------------------------------------------
; A = a number -> Y = its x; carry set if not shown (AM/PM, 24-hour)
f_rect          cmpa    #F_HR
                bhs     fr_t
                ldb     fmt,pcr         ; the date: by the order chosen
                leax    x_mdy,pcr
                bitb    #CLK_DMY
                beq     fr_1
                leax    x_dmy,pcr
fr_1            bitb    #CLK_YMD
                beq     fr_2
                leax    x_ymd,pcr
fr_2            ldb     a,x
                clra
                tfr     d,y
                andcc   #$FE
                rts
fr_t            suba    #F_HR           ; the time
                ldb     fmt,pcr
                leax    x_12,pcr
                bitb    #CLK_24H
                beq     fr_3
                leax    x_24,pcr
fr_3            ldb     a,x
                beq     fr_no
                clra
                tfr     d,y
                andcc   #$FE
                rts
fr_no           orcc    #$01
                rts
x_mdy           fcb     89,113,133      ; month, day, year: x
x_dmy           fcb     105,89,133
x_ymd           fcb     117,141,89
x_12            fcb     93,110,129      ; hour, minute, AM/PM
x_24            fcb     102,119,0

; A = a number -> D = its width
f_wid           leax    w_f,pcr
                ldb     a,x
                clra
                rts
w_f             fcb     21,13,25,13,13,14

; A = a number -> A = its baseline
f_base          cmpa    #F_HR
                lda     #DB+10
                blo     fb_x            ; (LDA keeps C)
                lda     #TB+10
fb_x            rts

; A = a number -> X = its text (in t_num)
f_str           leax    t_num,pcr
                cmpa    #F_MO
                beq     fs_mo
                cmpa    #F_AP
                beq     fs_ap
                cmpa    #F_YR
                bne     fs_2
                pshs    a               ; the year: 20yy
                lda     #'2
                sta     ,x+
                lda     #'0
                sta     ,x+
                puls    a
fs_2            leay    v,pcr
                lda     a,y
                ldb     f_i,pcr         ; the hour on a 12-hour clock
                cmpb    #F_HR
                bne     fs_d
                ldb     fmt,pcr
                bitb    #CLK_24H
                bne     fs_d
                cmpa    #12
                blo     fs_h0
                suba    #12
fs_h0           tsta
                bne     fs_d
                lda     #12
fs_d            lbsr    dec2
                clr     ,x
                leax    t_num,pcr
                rts
fs_mo           lda     v,pcr           ; "Jan" .. "Dec"
                deca
                ldb     #4
                mul
                leax    s_mon,pcr
                abx
                rts
fs_ap           leax    s_am,pcr
                lda     v+3,pcr
                cmpa    #12
                blo     fa_x
                leax    s_pm,pcr
fa_x            rts

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
p_key           lda     keyData
                tst     pg2,pcr         ; (0.641) the colours' page
                lbne    aa_key
                cmpa    #KEY_STOP       ; BREAK, SHIFT+BREAK: Cancel
                lbeq    p_cancel
                cmpa    #KEY_ESC
                lbeq    p_cancel
                cmpa    #13             ; ENTER: OK
                lbeq    p_ok
                cmpa    #KEY_UP
                lbeq    up
                cmpa    #KEY_DOWN
                lbeq    down
                cmpa    #KEY_LEFT
                beq     pk_l
                cmpa    #KEY_RIGHT
                beq     pk_r
                cmpa    #KEY_TAB        ; Tab (SHIFT+RIGHT): the next field
                beq     pk_r            ;   (2026-11-08)
                cmpa    #'0             ; a digit: typed into the field
                blo     pk_ap
                cmpa    #'9
                bls     pk_dig
pk_ap           anda    #$DF            ; A or P: AM or PM
                cmpa    #'A
                beq     pk_am
                cmpa    #'P
                beq     pk_pm
                rts
pk_am           lda     v+3,pcr         ; (an hour of 12 up: back 12)
                cmpa    #12
                blo     pk_x
                bra     pk_ud
pk_pm           lda     v+3,pcr
                cmpa    #12
                bhs     pk_x
pk_ud           lda     fmt,pcr
                bita    #CLK_24H
                bne     pk_x
                lbra    ud_ap
pk_x            rts
pk_l            lbsr    o_build         ; the order on screen: B = count,
                lbsr    o_find          ;   A = the chosen one's place
                deca
                bpl     pk_s
                tfr     b,a
                deca
                bra     pk_s
pk_r            lbsr    o_build
                lbsr    o_find
                inca
                pshs    b
                cmpa    ,s+
                blo     pk_s
                clra
pk_s            leax    ord,pcr
                lda     a,x
                lbra    sel_to

;----------------------------------------------------------------------
; a digit typed (0.522; 2026-11-08: the time and date by
; keyboard): the first sets the number if it can be one alone, the
; second makes the two-digit number and moves on to the next field. A
; pair that cannot be one starts again from the second digit. The hour in
; 12-hour form is 1-12, its AM or PM kept.
pk_dig          suba    #'0
                sta     kd,pcr
                lda     sel,pcr
                cmpa    #F_AP
                beq     pd_x
                tst     typed,pcr
                beq     pd_1
                lda     tv,pcr          ; the second: tv x 10 + d
                ldb     #10
                mul
                addb    kd,pcr
                bsr     pd_set
                bcs     pd_1            ; (not a number here: as a first)
                clr     typed,pcr
                bra     pk_r            ; on to the next field
pd_1            lda     kd,pcr          ; the first
                sta     tv,pcr
                inc     typed,pcr
                tfr     a,b
                bsr     pd_set          ; (set if it can be one alone)
pd_x            rts
; pd_set: B = the number typed: into the chosen field if it fits (carry
; clear), else carry set
pd_set          lda     sel,pcr
                cmpa    #F_HR
                bne     pds_n
                lda     fmt,pcr         ; the hour
                bita    #CLK_24H
                bne     pds_n
                tstb                    ; 12-hour: 1-12, AM/PM kept
                beq     pds_no
                cmpb    #12
                bhi     pds_no
                cmpb    #12
                bne     pds_h
                clrb                    ; (12 is 0, plus 12 for PM)
pds_h           lda     v+3,pcr
                cmpa    #12
                blo     pds_s
                addb    #12
                bra     pds_s
pds_n           pshs    b               ; any other: its lowest to highest
                lbsr    f_ptr           ; (X -> it, B = its highest)
                cmpb    ,s
                blo     pds_n2
                lbsr    f_low
                cmpa    ,s
                bhi     pds_n2
                puls    b
pds_s           pshs    b
                lbsr    f_ptr           ; (X -> it; A and B its own)
                puls    b
                stb     ,x
                lda     #1
                sta     chg,pcr
                lbsr    d_fix
                lbsr    draw_chg
                andcc   #$FE
                rts
pds_n2          leas    1,s
pds_no          orcc    #1
                rts

; the numbers in screen order into ord: the time's, then the date's;
; B = how many
o_build         leax    ord,pcr
                lda     #F_HR
                sta     ,x+
                lda     #F_MI
                sta     ,x+
                ldb     #2
                lda     fmt,pcr
                bita    #CLK_24H
                bne     ob_d
                lda     #F_AP
                sta     ,x+
                incb
ob_d            leay    o_mdy,pcr
                lda     fmt,pcr
                bita    #CLK_DMY
                beq     ob_1
                leay    o_dmy,pcr
ob_1            bita    #CLK_YMD
                beq     ob_2
                leay    o_ymd,pcr
ob_2            lda     ,y+
                sta     ,x+
                lda     ,y+
                sta     ,x+
                lda     ,y
                sta     ,x
                addb    #3
                rts
o_mdy           fcb     F_MO,F_DY,F_YR
o_dmy           fcb     F_DY,F_MO,F_YR
o_ymd           fcb     F_YR,F_MO,F_DY
; A = the chosen number's place in ord (B kept)
o_find          leax    ord,pcr
                clra
of_l            pshs    a
                lda     a,x
                cmpa    sel,pcr
                puls    a
                beq     of_x
                inca
                bra     of_l
of_x            rts

p_click         tst     <mouseData      ; presses only
                bmi     pc_x
                tst     pg2,pcr         ; (0.641) the colours' page
                lbne    aa_click
                UI      UI_INCLOSE      ; the close box: as Cancel
                lbcs    p_cancel
                ldd     <mouseXPos
                std     p_mx,pcr
                lda     <mouseYPos
                sta     p_my,pcr
                cmpa    #BY             ; Cancel, OK
                blo     pc_1
                cmpa    #BY+13
                bhi     pc_x
                UI      UI_PAIRHIT      ; (placed by the UI: 0.532)
                deca
                lbeq    p_cancel
                deca
                lbeq    p_ok
pc_x            rts
pc_1            cmpa    #TB             ; the boxes' rows
                blo     pc_x
                cmpa    #DB+13
                lbhi    pc_r
                ldd     p_mx,pcr        ; the arrows
                cmpd    #SPX
                blo     pc_n
                cmpd    #SPX+7
                bhi     pc_x
                lda     p_my,pcr        ; which box: one of its numbers
                cmpa    #DB             ;   chosen if none is
                bhs     pc_db
                lda     sel,pcr         ; the time's
                cmpa    #F_HR
                bhs     pc_ud
                lda     #F_HR
                lbsr    sel_to
                bra     pc_ud
pc_db           lda     sel,pcr         ; the date's
                cmpa    #F_HR
                blo     pc_ud
                lda     #F_MO
                lbsr    sel_to
pc_ud           lda     p_my,pcr        ; up or down half
                cmpa    #DB
                blo     pc_t
                suba    #DB-TB
pc_t            cmpa    #TB+6
                lbls    up
                lbra    down
pc_n            clr     f_i,pcr         ; a number clicked
pcn_l           lda     f_i,pcr
                lbsr    f_rect
                bcs     pcn_nx
                lda     f_i,pcr
                lbsr    f_base
                suba    #9
                cmpa    p_my,pcr
                bhi     pcn_nx
                adda    #12
                cmpa    p_my,pcr
                blo     pcn_nx
                tfr     y,d
                subd    #1
                cmpd    p_mx,pcr
                bhi     pcn_nx
                pshs    d
                lda     f_i,pcr
                lbsr    f_wid
                addd    ,s++
                cmpd    p_mx,pcr
                blo     pcn_nx
                lda     f_i,pcr
                lbra    sel_to
pcn_nx          inc     f_i,pcr
                lda     f_i,pcr
                cmpa    #6
                blo     pcn_l
                rts
pc_r            clr     c_i,pcr         ; a radio button (or its label)
pcr_l           lda     c_i,pcr
                lbsr    c_xy
                cmpa    p_my,pcr
                bhi     pcr_n
                adda    #8
                cmpa    p_my,pcr
                blo     pcr_n
                cmpx    p_mx,pcr
                bhi     pcr_n
                leax    60,x
                cmpx    p_mx,pcr
                blo     pcr_n
                lda     c_i,pcr         ; this one
                ldb     fmt,pcr
                cmpa    #3
                bhs     pcr_h
                andb    #CLK_24H        ; a date order: 0, DMY, YMD
                lsla
                pshs    a
                orb     ,s+
                bra     pcr_s
pcr_h           andb    #~CLK_24H       ; 12 / 24 hour
                cmpa    #3
                beq     pcr_s
                orb     #CLK_24H
                lda     sel,pcr         ; (no AM/PM to choose now)
                cmpa    #F_AP
                bne     pcr_s
                lda     #F_HR
                sta     sel,pcr
pcr_s           stb     fmt,pcr
                lbra    redraw
pcr_n           inc     c_i,pcr
                lda     c_i,pcr
                cmpa    #5
                blo     pcr_l
                rts

; the chosen number + 1 / - 1, wrapping within its range
up              clr     typed,pcr
                lda     sel,pcr
                cmpa    #F_AP
                beq     ud_ap
                bsr     f_ptr           ; X -> it, A = it, B = its top
                inca
                pshs    b
                cmpa    ,s+
                bls     ud_s
                bsr     f_low
                bra     ud_s
down            clr     typed,pcr
                lda     sel,pcr
                cmpa    #F_AP
                beq     ud_ap
                bsr     f_ptr
                pshs    a
                bsr     f_low
                cmpa    ,s+
                bhs     dn_w
                lda     ,x
                deca
                bra     ud_s
dn_w            bsr     f_ptr           ; at the lowest: the top
                tfr     b,a
ud_s            sta     ,x
ud_c            lda     #1
                sta     chg,pcr
                bsr     d_fix           ; the day within its month
                lbra    draw_chg
ud_ap           lda     v+3,pcr         ; AM/PM: the hour +/- 12
                adda    #12
                cmpa    #24
                blo     ua_s
                suba    #24
ua_s            sta     v+3,pcr
                bra     ud_c

; X -> the chosen number, A = its value, B = its highest
f_ptr           lda     sel,pcr
                leax    v,pcr
                leax    a,x
                leay    f_top,pcr
                ldb     a,y
                cmpa    #F_DY
                bne     fpt_x
                bsr     d_max
fpt_x           lda     ,x
                rts
f_top           fcb     12,31,99,23,59
; A = the chosen number's lowest
f_low           lda     sel,pcr
                leay    f_bot,pcr
                lda     a,y
                rts
f_bot           fcb     1,1,0,0,0

; B = the days in the month chosen (February: 29 in years divisible by 4,
; as in 2000-2099)
d_max           lda     v,pcr
                leay    m_days-1,pcr
                ldb     a,y
                cmpa    #2
                bne     dm_x
                lda     v+2,pcr
                anda    #3
                bne     dm_x
                incb
dm_x            rts
m_days          fcb     31,28,31,30,31,30,31,31,30,31,30,31

; the day kept within its month (after the month or year changed)
d_fix           bsr     d_max
                cmpb    v+1,pcr
                bhs     df_x
                stb     v+1,pcr
df_x            rts

;----------------------------------------------------------------------
; Cancel, OK
;----------------------------------------------------------------------
p_cancel        lbsr    art_ask         ; (0.641: the colours' page, or
                bcc     pca_x           ;   leave)
                jmp     RstrAppl
pca_x           rts

p_ok            tst     done,pcr        ; (said why it could not save:
                bne     p_cancel        ;   the next OK leaves)
                tst     chg,pcr         ; the clock: only if changed
                beq     ok_f
                pshs    cc
                orcc    #$50
                lda     v,pcr
                sta     month
                lda     v+1,pcr
                sta     day
                lda     v+2,pcr
                sta     year
                lda     v+3,pcr
                sta     hour
                lda     v+4,pcr
                sta     minutes
                clr     seconds
                puls    cc
ok_f            lda     fmt,pcr         ; the format: now, then in TIGER
                sta     clkFmt          ;   Prefs (byte 7) on drive A, with
                lbsr    rd_prefs        ;   the time set (32-36: offered
                bcs     ok_no           ;   from it at the next start-up)
                leax    v,pcr
                leay    mod_end+P_TIME,pcr
                ldb     #5
ok_t            lda     ,x+
                sta     ,y+
                decb
                bne     ok_t
                leay    d_wt,pcr        ; its sector, for WriteFile
                lda     fileTrScTab
                beq     ok_no
                sta     ,y
                lda     fileTrScTab+1
                sta     1,y
                clr     2,y
                clr     3,y
                lda     fmt,pcr
                sta     mod_end+7,pcr
                leax    d_wt,pcr
                stx     <r6
                leax    mod_end,pcr
                stx     <r7
                jsr     WriteFile
                bcs     ok_no
                lda     sysDrv          ; (a floppy system: no registry,
                ldx     #driveType      ;   the I/O Library not read)
                ldb     a,x
                andb    #DRV_KIND
                beq     ok_rg
                IO      IO_RSYNC        ; (0.705) the registry too, if any
ok_rg           bsr     ok_back
                lda     #1              ; the deskTop: draw again
                sta     diskChanged
                lbra    p_cancel        ; (the colours' page, or leave)
ok_no           bsr     ok_back         ; kept until power-off: said so,
                clra                    ;   over the lower line's part
                jsr     SetPattern
                lda     #L1+1           ; (in place of the radio buttons)
                ldb     #L2-1
                ldx     #WX0+2
                ldy     #WX1-2
                bsr     rect
                ldy     #WX0+6
                leax    s_nos1,pcr
                lda     #L1+16
                bsr     text
                ldy     #WX0+6
                leax    s_nos2,pcr
                lda     #L1+28
                bsr     text
                inc     done,pcr        ; the next OK leaves
                rts
ok_back         lda     p_drv,pcr       ; the deskTop's drive again
                adda    #8
                jmp     SetDevice

;----------------------------------------------------------------------
; rd_prefs: TIGER Prefs from drive A into mod_end (its sector's place in
; fileTrScTab); carry set if it cannot be. The drive: p_drv (ok_back).
P_TIME          equ     32              ; the time last set: month, day,
                                        ;   year, hour, minute (0: none)
rd_prefs        lda     curDrive
                sta     p_drv,pcr
                leax    mod_end,pcr     ; (a short, older file: no time kept)
                ldb     #64
rp_z            clr     ,x+
                decb
                bne     rp_z
                lda     sysDrv          ; the system drive's (0.546)
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                bcs     rp_x
                leax    s_file,pcr
                stx     <r6
                jsr     FindFile
                bcs     rp_x
                ldd     #256
                std     <r2
                leax    mod_end,pcr
                stx     <r7
                jmp     ReadFile
rp_x            rts

;----------------------------------------------------------------------
; helpers
;----------------------------------------------------------------------
; A = top, B = bottom, X = left, Y = right: Rectangle in the pattern set
rect            sta     <r2L
                stb     <r2H
                stx     <r3
                sty     <r4
                jmp     Rectangle

; A = y, X = left, Y = right: a black line
hline           sta     <r11L
                stx     <r3
                sty     <r4
                lda     #$FF
                jmp     HorizontalLine

; Y = x, X = string, A = baseline
text            sty     <r11
                sta     <r1H
                stx     <r0
                jmp     PutString

; A = 0..99 as two digits at X
dec2            pshs    b
                ldb     #'0-1
d2_l            incb
                suba    #10
                bhs     d2_l
                adda    #10+'0
                stb     ,x+
                sta     ,x+
                puls    b,pc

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

s_title         fcn     "Clock"
s_colon         fcn     ":"
s_am            fcn     "AM"
s_pm            fcn     "PM"
s_mon           fcn     "Jan"
                fcn     "Feb"
                fcn     "Mar"
                fcn     "Apr"
                fcn     "May"
                fcn     "Jun"
                fcn     "Jul"
                fcn     "Aug"
                fcn     "Sep"
                fcn     "Oct"
                fcn     "Nov"
                fcn     "Dec"
s_choices       fcn     "MM/DD/YY"
                fcn     "DD/MM/YY"
                fcn     "YY-MM-DD"
                fcn     "12-hour"
                fcn     "24-hour"
s_cancel        fcn     "Cancel"
s_ok            fcn     "OK"
s_nos1          fcn     "Set until the Color Computer is"
s_nos2          fcn     "off: no TIGER Prefs on A."
s_file          fcn     "TIGER Prefs"

v               zmb     5               ; month, day, year, hour, minute
fmt             fcb     0
chg             fcb     0
done            fcb     0
sel             fcb     0
typed           fcb     0               ; a digit typed in this field already
tv              fcb     0               ;   (that digit)
kd              fcb     0               ; the digit now
f_i             fcb     0
c_i             fcb     0
t_y             fcb     0
d_f             fcb     0
d_y0            fcb     0
d_x0            fdb     0
d_x1            fdb     0
p_mx            fdb     0
p_my            fcb     0
p_drv           fcb     0
ord             zmb     6
t_num           zmb     6
d_wt            zmb     4

ui_rec          zmb     UR_SIZE         ; the UI Library's record (include/uilib.inc)

;-----------------------------------------------------------------------
; art_ask (0.641; 2026-11-15, as the CoCo 2's DeskMate): after the
; clock at start-up, "What color is this box?" Red / Blue - PMODE 4's
; artifact colours swap from one power-on to the next. Asked after the
; start-up clock (0.661: every time; before, once per power-on), on the buff colour set
; (Settings > Display, Screen: Black and white; not Green), not on a CoCo 3
; (its palette is set) nor PAL (no artifact colours). The panel's window
; shows it as a second page; the answer to the Kernal's ArtPhase.
; Carry clear: the page is up (the panel stays); set: not asked.
;----------------------------------------------------------------------
art_ask         lda     st,pcr          ; the start-up's offer only
                deca
                bne     aa_no
                clr     st,pcr          ; (0.661; 2026-11-17: not
                                        ;   shown after the start-up clock once
                                        ;   a wallpaper was chosen, "green
                                        ;   screen mode should be the only
                                        ;   exception": asked at every start-up
                                        ;   clock, the phase kept from a reset
                                        ;   or not)
                lda     mmuKind         ; (2026-12-19) a Color Computer 3:
                cmpa    #2              ;   RGB or composite in its place
                lbeq    mon_ask
                lda     uiNoAsk         ; (2026-12-27) only with colour fills on
                bita    #4
                beq     aa_no
                tst     vidCfg          ; Green: none (0.662;
                bne     aa_no           ;   2026-11-17 : no longer left out on a CoCo
                                        ;   3 or a PAL machine)
                inc     pg2,pcr
                lda     #WY0            ; the window again, its new title
                sta     <r2L
                lda     #WY1
                sta     <r2H
                ldd     #WX0
                std     <r3
                ldd     #WX1
                std     <r4
                leax    s_art0,pcr
                UI      UI_WIN
                ldy     #WX0+22
                leax    s_art1,pcr
                lda     #WY0+30
                lbsr    text
                lda     #34             ; the sample: pattern 34, framed
                jsr     SetPattern
                lda     #WY0+44
                ldb     #WY0+90
                ldx     #WX0+40
                ldy     #WX1-40
                lbsr    rect            ; (r2-r4 left set)
                lda     #$FF
                jsr     FrameRectangle
                lda     #BY             ; Red, Blue: placed by the UI
                leax    s_red,pcr
                leay    s_blue,pcr
                UI      UI_PAIR
                andcc   #~1
                rts
aa_no           orcc    #1
                rts
; a press on the page: Red or Blue; the close box leaves, none set
aa_click        lda     pg2,pcr         ; (2026-12-19) the monitor's page
                cmpa    #2
                lbeq    ma_click
                UI      UI_INCLOSE
                lbcs    p_leave
                lda     <mouseYPos
                cmpa    #BY
                blo     aa_x
                cmpa    #BY+13
                bhi     aa_x
                UI      UI_PAIRHIT
                deca
                beq     aa_r            ; Red: pattern 34 red, the Kernal's
                deca                    ;   phase 0; Blue: swapped
                bne     aa_x
aa_b            lda     #1
                bra     aa_s
aa_r            clra
aa_s            jsr     ArtPhase        ; (the Kernal keeps it to power-off)
p_leave         jmp     RstrAppl
aa_x            rts
; keys on the page: R red, B blue, BREAK leaves
aa_key          lda     pg2,pcr         ; (2026-12-19) the monitor's page
                cmpa    #2
                lbeq    ma_key
                lda     keyData
                anda    #$DF            ; (either case)
                cmpa    #'R
                beq     aa_r
                cmpa    #'B
                beq     aa_b
                lda     keyData
                cmpa    #KEY_STOP
                beq     p_leave
                rts
s_art0          fcn     "Screen colors"

;----------------------------------------------------------------------
; mon_ask (2026-12-19): on a Color Computer 3, in place of the red or blue
; box, "RGB or composite?", asked after the start-up clock until it is
; answered once. The answer is kept: vidCfg+6 (0 RGB, 1 composite; TIGER
; Prefs 30, the registry's Display/Settings) and uiNoAsk bit 1 (Prefs 46,
; UI/NoAsk). Settings > Display changes it (the Video driver's table).
; BREAK or the close box leaves it unanswered: asked again next time.
;----------------------------------------------------------------------
mon_ask         lda     uiNoAsk
                bita    #2
                lbne    aa_no
                lda     #2
                sta     pg2,pcr
                lda     #WY0            ; the window again, its new title
                sta     <r2L
                lda     #WY1
                sta     <r2H
                ldd     #WX0
                std     <r3
                ldd     #WX1
                std     <r4
                leax    s_mon0,pcr
                UI      UI_WIN
                ldy     #WX0+10
                leax    s_mon1,pcr
                lda     #WY0+34
                lbsr    text
                ldy     #WX0+10
                leax    s_mon2,pcr
                lda     #WY0+46
                lbsr    text
                ldy     #WX0+10
                leax    s_mon3,pcr
                lda     #WY0+66
                lbsr    text
                ldy     #WX0+10
                leax    s_mon4,pcr
                lda     #WY0+78
                lbsr    text
                ldx     #MB0            ; RGB, Composite: wider than the
                leay    s_rgb,pcr       ;   UI's pair ("Composite" does not
                lda     #MB0+22         ;   fit a 48-pixel button)
                bsr     mb_draw
                ldx     #MB1
                leay    s_comp,pcr
                lda     #MB1+10
                bsr     mb_draw
                andcc   #~1
                rts
MB0             equ     WX0+8           ; the buttons' left edges, MBW wide
MB1             equ     WX1-8-MBW
MBW             equ     58
; X = a button's left, Y = its text, A = the text's x (from 0)
mb_draw         pshs    a,y
                lda     #BY
                sta     <r2L
                lda     #BY+14
                sta     <r2H
                stx     <r3
                leax    MBW,x
                stx     <r4
                UI      UI_BTN
                puls    a,x
                tfr     a,b
                clra
                tfr     d,y
                lda     #BY+10
                lbra    text
ma_click        UI      UI_INCLOSE
                lbcs    p_leave
                lda     <mouseYPos
                cmpa    #BY
                blo     ma_x
                cmpa    #BY+14
                bhi     ma_x
                ldd     <mouseXPos
                cmpd    #MB0
                blo     ma_x
                cmpd    #MB0+MBW
                bls     ma_r            ; RGB: 0
                cmpd    #MB1
                blo     ma_x
                cmpd    #MB1+MBW
                bls     ma_c            ; Composite: 1
ma_x            rts
ma_key          lda     keyData
                anda    #$DF            ; (either case)
                cmpa    #'R
                beq     ma_r
                cmpa    #'C
                beq     ma_c
                lda     keyData
                cmpa    #KEY_STOP
                lbeq    p_leave
                rts
ma_r            clra
                bra     ma_set
ma_c            lda     #1
; A = the answer: kept, then saved to TIGER Prefs (and the registry, if
; any); if the disk cannot be written it is kept until power-off
ma_set          sta     vidCfg+6
                lda     uiNoAsk
                ora     #2
                sta     uiNoAsk
                lbsr    rd_prefs
                bcs     ma_back
                lda     fileTrScTab
                beq     ma_back
                leay    d_wt,pcr        ; its sector, for WriteFile
                sta     ,y
                lda     fileTrScTab+1
                sta     1,y
                clr     2,y
                clr     3,y
                lda     vidCfg+6
                sta     mod_end+30,pcr  ; (24 + 6)
                lda     uiNoAsk
                sta     mod_end+46,pcr
                leax    d_wt,pcr
                stx     <r6
                leax    mod_end,pcr
                stx     <r7
                jsr     WriteFile
                bcs     ma_back
                lda     sysDrv          ; (a floppy system: no registry)
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                beq     ma_back
                IO      IO_RSYNC
ma_back         lbsr    ok_back
                lbra    p_leave
s_mon0          fcn     "Monitor"
s_mon1          fcn     "Which monitor is this"
s_mon2          fcn     "computer connected to?"
s_mon3          fcn     "Settings > Display can"
s_mon4          fcn     "change it later."
s_rgb           fcn     "RGB"
s_comp          fcn     "Composite"
s_art1          fcn     "What color is this box?"
s_red           fcn     "Red"
s_blue          fcn     "Blue"
st              fcb     0
pg2             fcb     0

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
