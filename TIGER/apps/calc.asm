; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; calc.asm - Calculator, TIGER's first desk accessory (
; 2026-11-01). An OS-9 program module like any TIGER app; the Kernal's
; LdDeskAcc runs it over the application, RstrAppl puts the application
; back (screen, vectors, everything).
;
; Decimal arithmetic, so 0.1 + 0.2 is 0.3: a number is a sign and 12
; decimal digits, one a byte, most significant first: 8 before the point
; and 4 after (n_*). Add and subtract digit by digit; multiply by shifted
; additions into 24 digits; divide by long division. Too big: "Error".
;
; Mouse: the buttons, the close box. Keys: 0-9 . + - * / , = or ENTER,
; CLEAR = C, BREAK closes.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"

ND              equ     12              ; digits of a number
NI              equ     8               ; of them before the point
WX0             equ     64              ; the window
WX1             equ     191
WY0             equ     36
WY1             equ     178
BW              equ     21              ; a button: 5 columns, 23 apart
PX              equ     23
KEYY            equ     WY0+45          ; the keypad's top
; internal key codes beyond the keyboard's
K_CE            equ     $F3
K_HEX           equ     $F0
K_DEC           equ     $F1
K_BIN           equ     $F2

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     256
mod_name        fcs     "Calculator"

;----------------------------------------------------------------------
; start: draw the window, take the mouse and keys, back to the MainLoop
;----------------------------------------------------------------------
; its window, so TIGER keeps only that area while it is open (0.532): "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"
                fcb     WY1+1,WY0
                fdb     WX0,WX1+1
da_start        lbsr    c_clear
                lbsr    w_draw
                leax    c_click,pcr
                stx     otherPressVec
                leax    c_key,pcr
                stx     keyVector
                rts

w_draw          lda     #WY0            ; the window (the UI Library)
                sta     <r2L
                lda     #WY1
                sta     <r2H
                ldd     #WX0
                std     <r3
                ldd     #WX1
                std     <r4
                leax    s_title,pcr
                UI      UI_WIN
                lda     #$FF            ; the display's box
                sta     dummy,pcr
                lda     #WY0+16
                sta     <r2L
                lda     #WY0+40
                sta     <r2H
                ldd     #WX0+6
                std     <r3
                ldd     #WX1-6
                std     <r4
                clra                    ; (rounded, inset: no shadow)
                jsr     RoundBox
                lbsr    k_draw
                lbra    d_show

; the keypad of the mode on show (c_mode): its table, button height and
; row spacing; the area cleared first (switching modes)
k_draw          leax    b_tab_s,pcr
                ldd     #NB_S*256+17
                std     c_nbut,pcr      ; c_nbut, c_bh
                lda     #19
                sta     c_pitch,pcr
                tst     c_mode,pcr
                beq     kd_1
                leax    b_tab_p,pcr
                ldd     #NB_P*256+11
                std     c_nbut,pcr
                lda     #13
                sta     c_pitch,pcr
kd_1            stx     c_tab,pcr
                clra
                jsr     SetPattern
                lda     #KEYY-1
                sta     <r2L
                lda     #WY1-1
                sta     <r2H
                ldd     #WX0+1
                std     <r3
                ldd     #WX1-1
                std     <r4
                jsr     Rectangle
                clr     c_i,pcr
wd_b            lda     c_i,pcr
                cmpa    c_nbut,pcr
                bhs     wd_bx
                lbsr    b_rect
                UI      UI_BTN          ; rounded, 1-pixel shadow
                lda     c_i,pcr
                lbsr    b_label
                inc     c_i,pcr
                bra     wd_b
wd_bx           rts



;----------------------------------------------------------------------
; buttons: label, key, column, row, columns wide
;----------------------------------------------------------------------
; standard: 5 x 5
NB_S            equ     24
b_tab_s         fdb     l_prg
                fcb     'p,0,0,1
                fdb     l_c
                fcb     19,1,0,1
                fdb     l_ce
                fcb     K_CE,2,0,1
                fdb     l_pm
                fcb     'n,3,0,1
                fdb     l_div
                fcb     '/,4,0,1
                fdb     l_7
                fcb     '7,0,1,1
                fdb     l_8
                fcb     '8,1,1,1
                fdb     l_9
                fcb     '9,2,1,1
                fdb     l_pct
                fcb     '%,3,1,1
                fdb     l_mul
                fcb     '*,4,1,1
                fdb     l_4
                fcb     '4,0,2,1
                fdb     l_5
                fcb     '5,1,2,1
                fdb     l_6
                fcb     '6,2,2,1
                fdb     l_sq
                fcb     'q,3,2,1
                fdb     l_sub
                fcb     '-,4,2,1
                fdb     l_1
                fcb     '1,0,3,1
                fdb     l_2
                fcb     '2,1,3,1
                fdb     l_3
                fcb     '3,2,3,1
                fdb     l_inv
                fcb     'r,3,3,1
                fdb     l_add
                fcb     '+,4,3,1
                fdb     l_0
                fcb     '0,0,4,2
                fdb     l_pt
                fcb     '.,2,4,1
                fdb     l_rt
                fcb     'v,3,4,1
                fdb     l_eq
                fcb     '=,4,4,1
; programmer: 5 x 7, 16-bit
NB_P            equ     34
b_tab_p         fdb     l_std
                fcb     'p,0,0,1
                fdb     l_hex
                fcb     K_HEX,1,0,1
                fdb     l_dec
                fcb     K_DEC,2,0,1
                fdb     l_bin
                fcb     K_BIN,3,0,1
                fdb     l_c
                fcb     19,4,0,1
                fdb     l_hd
                fcb     'd,0,1,1
                fdb     l_he
                fcb     'e,1,1,1
                fdb     l_hf
                fcb     'f,2,1,1
                fdb     l_and
                fcb     '&,3,1,1
                fdb     l_ce
                fcb     K_CE,4,1,1
                fdb     l_ha
                fcb     'a,0,2,1
                fdb     l_hb
                fcb     'b,1,2,1
                fdb     l_hc
                fcb     'c,2,2,1
                fdb     l_or
                fcb     'o,3,2,1
                fdb     l_xor
                fcb     'x,4,2,1
                fdb     l_7
                fcb     '7,0,3,1
                fdb     l_8
                fcb     '8,1,3,1
                fdb     l_9
                fcb     '9,2,3,1
                fdb     l_not
                fcb     '!,3,3,1
                fdb     l_mod
                fcb     'm,4,3,1
                fdb     l_4
                fcb     '4,0,4,1
                fdb     l_5
                fcb     '5,1,4,1
                fdb     l_6
                fcb     '6,2,4,1
                fdb     l_shl
                fcb     '<,3,4,1
                fdb     l_shr
                fcb     '>,4,4,1
                fdb     l_1
                fcb     '1,0,5,1
                fdb     l_2
                fcb     '2,1,5,1
                fdb     l_3
                fcb     '3,2,5,1
                fdb     l_mul
                fcb     '*,3,5,1
                fdb     l_div
                fcb     '/,4,5,1
                fdb     l_0
                fcb     '0,0,6,2
                fdb     l_sub
                fcb     '-,2,6,1
                fdb     l_add
                fcb     '+,3,6,1
                fdb     l_eq
                fcb     '=,4,6,1
l_prg           fcn     "PRG"
l_std           fcn     "STD"
l_hex           fcn     "HEX"
l_dec           fcn     "DEC"
l_bin           fcn     "BIN"
l_and           fcn     "AND"
l_or            fcn     "OR"
l_xor           fcn     "XOR"
l_not           fcn     "NOT"
l_mod           fcn     "MOD"
l_shl           fcn     "<<"
l_shr           fcn     ">>"
l_ha            fcn     "A"
l_hb            fcn     "B"
l_hc            fcn     "C"
l_hd            fcn     "D"
l_he            fcn     "E"
l_hf            fcn     "F"
l_sq            fcb     'x,131,0        ; x squared
l_inv           fcn     "1/x"
l_rt            fcb     132,'x,0        ; root x
l_c             fcn     "CLR"
l_ce            fcn     "CE"
l_pm            fcn     "+/-"
l_pct           fcn     "%"
l_div           fcb     130,0           ; the system font's divide sign
l_mul           fcb     129,0           ;   and times sign
l_sub           fcn     "-"
l_add           fcn     "+"
l_eq            fcn     "="
l_pt            fcn     "."
l_0             fcn     "0"
l_1             fcn     "1"
l_2             fcn     "2"
l_3             fcn     "3"
l_4             fcn     "4"
l_5             fcn     "5"
l_6             fcn     "6"
l_7             fcn     "7"
l_8             fcn     "8"
l_9             fcn     "9"

; A = button -> X = its table entry
b_ent           ldb     #6
                mul
                addd    c_tab,pcr
                tfr     d,x
                rts
; A = button -> r2L/r2H/r3/r4: its rectangle
b_rect          bsr     b_ent
                lda     3,x             ; x0 = WX0 + 6 + col * PX
                ldb     #PX
                mul
                addd    #WX0+6
                std     <r3
                lda     5,x             ; width: span * PX - 2
                ldb     #PX
                mul
                subd    #2+1
                addd    <r3
                std     <r4
                lda     4,x             ; y0 = KEYY + row * c_pitch
                ldb     c_pitch,pcr
                mul
                addb    #KEYY
                stb     <r2L
                addb    c_bh,pcr
                decb
                stb     <r2H
                rts
; the button in r2-r4 inverted inside its rounded frame
b_inv           ldd     <r3
                addd    #2
                std     <r3
                ldd     <r4
                subd    #2
                std     <r4
                inc     <r2L
                inc     <r2L
                dec     <r2H
                dec     <r2H
                jmp     InvertRectangle
; A = button: its label, centred in it (b_rect done)
b_label         lbsr    b_ent
                ldd     ,x
                lbsr    abs_
                tfr     d,x
                pshs    x
                lbsr    strw
                pshs    d
                ldd     <r3
                addd    <r4
                lsra
                rorb
                std     c_tx,pcr
                puls    d
                lsra
                rorb
                pshs    d
                ldd     c_tx,pcr
                subd    ,s++
                std     <r11
                lda     c_bh,pcr        ; baseline: top + height / 2 + 2 (a
                lsra                    ;   letter's cell reaches 2 rows
                adda    #2              ;   below it: not the frame)
                adda    <r2L
                sta     <r1H
                puls    x
                stx     <r0
                jmp     PutString

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
c_click         tst     <mouseData      ; presses only
                bmi     ck_x
                UI      UI_INCLOSE      ; the close box
                bcc     ck_b
                jmp     RstrAppl
ck_b            clr     c_i,pcr         ; a button?
ck_lp           lda     c_i,pcr
                cmpa    c_nbut,pcr
                bhs     ck_x
                lbsr    b_rect
                ldd     <mouseXPos
                cmpd    <r3
                blo     ck_nx
                cmpd    <r4
                bhi     ck_nx
                lda     <mouseYPos
                cmpa    <r2L
                blo     ck_nx
                cmpa    <r2H
                bhi     ck_nx
                lbsr    b_inv           ; pressed: shown until let go
ck_up           tst     <mouseData
                bpl     ck_up
                lda     c_i,pcr
                lbsr    b_rect
                lbsr    b_inv
                lda     c_i,pcr
                lbsr    b_ent
                lda     2,x
                lbra    c_do
ck_nx           inc     c_i,pcr
                bra     ck_lp
ck_x            rts

c_key           lda     keyData
                cmpa    #22             ; BREAK: close
                beq     ckk_1_q
                cmpa    #27             ; (0.687) ESC too
                bne     ckk_1
ckk_1_q         jmp     RstrAppl
ckk_1           cmpa    #13             ; ENTER: =
                bne     ckk_2
                lda     #'=
ckk_2           cmpa    #8              ; LEFT or SHIFT-LEFT: CE
                beq     ckk_ce
                cmpa    #KEY_DELETE
                bne     ckk_3
ckk_ce          lda     #K_CE
ckk_3           cmpa    #',             ; , as the point too
                bne     c_do
                lda     #'.

; A = a key: digits, ., + - * /, =, 19 (C), 'e' (CE), 'n' (+/-)
c_do            sta     c_key0,pcr
                cmpa    #'p             ; PRG / STD: the other mode
                lbeq    c_mode_sw
                tst     c_mode,pcr
                lbne    p_do
                cmpa    #'0
                blo     cd_nd
                cmpa    #'9
                bhi     cd_nd
                sta     c_key0,pcr
                lbra    e_digit
cd_nd           cmpa    #'.
                lbeq    e_point
                cmpa    #19
                bne     cd_1
                lbsr    c_clear
                lbra    d_show
cd_1            cmpa    #K_CE
                bne     cd_2
                lbsr    e_clear
                lbra    d_show
cd_2            cmpa    #'n
                lbeq    e_neg
                cmpa    #'=
                lbeq    c_equals
                cmpa    #'%
                lbeq    c_pct
                cmpa    #'q
                lbeq    c_sq
                cmpa    #'r
                lbeq    c_inv
                cmpa    #'v
                lbeq    c_root
                cmpa    #'+
                lbeq    c_op
                cmpa    #'-
                lbeq    c_op
                cmpa    #'*
                lbeq    c_op
                cmpa    #'/
                lbeq    c_op
                rts

;----------------------------------------------------------------------
; the calculator: e_* the number being typed (as text), acc and op
;----------------------------------------------------------------------
c_clear         clr     c_op_p,pcr
                clr     c_err,pcr
                clr     h_len,pcr
                leax    acc,pcr
                lbsr    n_zero
e_clear         clr     e_len,pcr
                clr     e_dot,pcr
                clr     e_neg_f,pcr
                clr     e_on,pcr
                rts

e_digit         tst     c_err,pcr
                bne     ed_x
                tst     e_on,pcr        ; a new number starts
                bne     ed_1
                lbsr    e_clear
                inc     e_on,pcr
ed_1            ldb     e_len,pcr
                cmpb    #12             ; room for 8 + . + digits
                bhs     ed_x
                lbsr    e_counts        ; at most 8 before, 4 after
                tst     e_dot,pcr
                bne     ed_fr
                cmpb    #NI
                bhs     ed_x
                bra     ed_put
ed_fr           cmpa    #ND-NI
                bhs     ed_x
ed_put          ldb     e_len,pcr
                leax    e_buf,pcr
                lda     c_key0,pcr
                sta     b,x
                inc     e_len,pcr
                lbra    d_show
ed_x            rts
; -> B = digits before the point, A = after
e_counts        clr     c_nb,pcr
                clr     c_na,pcr
                clr     c_af,pcr
                ldb     e_len,pcr
                leax    e_buf,pcr
ec_l            tstb
                beq     ec_x
                lda     ,x+
                cmpa    #'.
                bne     ec_d
                inc     c_af,pcr
                bra     ec_n
ec_d            tst     c_af,pcr
                bne     ec_a
                inc     c_nb,pcr
                bra     ec_n
ec_a            inc     c_na,pcr
ec_n            decb
                bra     ec_l
ec_x            ldb     c_nb,pcr
                lda     c_na,pcr
                rts

e_point         tst     c_err,pcr
                bne     ep_x
                tst     e_on,pcr
                bne     ep_1
                lbsr    e_clear
                inc     e_on,pcr
ep_1            tst     e_dot,pcr
                bne     ep_x
                inc     e_dot,pcr
                ldb     e_len,pcr
                leax    e_buf,pcr
                bne     ep_2
                lda     #'0             ; ".5" is "0.5"
                sta     ,x
                incb
ep_2            lda     #'.
                sta     b,x
                incb
                stb     e_len,pcr
                lbra    d_show
ep_x            rts

e_neg           tst     c_err,pcr
                bne     en_x
                tst     e_on,pcr
                bne     en_e
                lda     acc,pcr         ; the result's sign
                eora    #1
                sta     acc,pcr
                lbra    d_show
en_e            lda     e_neg_f,pcr
                eora    #1
                sta     e_neg_f,pcr
                lbra    d_show
en_x            rts

; + - * /: the pending operation first (acc = acc op entry), or the entry
; becomes acc
c_op            sta     c_key0,pcr
                tst     c_err,pcr
                bne     co_x
                tst     e_on,pcr
                beq     co_set          ; no number typed: change the op
                lbsr    e_value         ; -> num_b
                tst     c_op_p,pcr
                bne     co_do
                leax    num_b,pcr
                leau    acc,pcr
                lbsr    n_copy
                bra     co_set
co_do           lbsr    c_apply
co_set          lda     c_key0,pcr
                sta     c_op_p,pcr
                clr     e_on,pcr
                clr     h_len,pcr       ; above: "total +"
                leax    acc,pcr
                lbsr    h_num
                lda     c_op_p,pcr
                lbsr    h_op
                lbra    d_show
co_x            rts

c_equals        tst     c_err,pcr
                bne     ce_x
                tst     c_op_p,pcr
                beq     ce_x
                tst     e_on,pcr
                bne     ce_1
                leax    acc,pcr         ; "5 + =": 5 + 5
                leau    num_b,pcr
                lbsr    n_copy
                bra     ce_2
ce_1            lbsr    e_value
ce_2            clr     h_len,pcr       ; above: "a + b ="
                leax    acc,pcr
                lbsr    h_num
                lda     c_op_p,pcr
                lbsr    h_op
                leax    num_b,pcr
                lbsr    h_num
                lda     #$20
                lbsr    h_chr
                lda     #'=
                lbsr    h_chr
                lbsr    c_apply
                clr     c_op_p,pcr
                clr     e_on,pcr
                lbra    d_show
ce_x            rts

; %: the typed number as a percentage: of the total for + and - (200 +
; 10% = 200 + 20), else a hundredth (50 * 10% = 50 * 0.1)
c_pct           tst     c_err,pcr
                bne     cp_x
                tst     e_on,pcr
                beq     cp_x
                lbsr    e_value         ; num_b = the typed number
                leax    acc,pcr         ; keep the total
                leau    acc_sv,pcr
                lbsr    n_copy
                lda     c_op_p,pcr
                cmpa    #'+
                beq     cp_of
                cmpa    #'-
                beq     cp_of
                leax    num_b,pcr       ; a hundredth: acc = num_b
                leau    acc,pcr
                lbsr    n_copy
                bra     cp_100
cp_of           lbsr    n_mul           ; of the total: acc = acc * num_b
cp_100          leax    num_b,pcr       ; then / 100
                lbsr    n_zero
                lda     #1
                sta     num_b+NI-2,pcr  ; 100: digit index NI-3, after sign
                lbsr    n_div
                leax    acc,pcr         ; the result becomes the typed text
                leau    e_buf,pcr
                lbsr    n_textx
                leax    acc_sv,pcr      ; the total back
                leau    acc,pcr
                lbsr    n_copy
                lbsr    e_retext
                lbra    d_show
cp_x            rts

; e_buf holds a number's text: set e_len, e_dot, e_neg_f from it (the sign
; comes off the front)
e_retext        clr     e_neg_f,pcr
                clr     e_dot,pcr
                leax    e_buf,pcr
                lda     ,x
                cmpa    #'-
                bne     er_n
                inc     e_neg_f,pcr
                leau    e_buf,pcr       ; drop the "-"
er_sh           lda     1,u
                sta     ,u+
                bne     er_sh
er_n            clrb
                leax    e_buf,pcr
er_l            lda     ,x+
                beq     er_x
                cmpa    #'.
                bne     er_c
                inc     e_dot,pcr
er_c            incb
                bra     er_l
er_x            stb     e_len,pcr
                rts

; the history line: h_num (X = a number), h_op (A = + - * /), h_chr
h_num           leau    h_tmp,pcr
                lbsr    n_textx
                leax    h_tmp,pcr
hn_l            lda     ,x+
                beq     hn_x
                pshs    x
                bsr     h_chr
                puls    x
                bra     hn_l
hn_x            rts
h_op            pshs    a
                lda     #$20
                bsr     h_chr
                puls    a
                cmpa    #'*             ; the font's times and divide signs
                bne     ho_1
                lda     #129
ho_1            cmpa    #'/
                bne     ho_2
                lda     #130
ho_2            bsr     h_chr
                lda     #$20
h_chr           ldb     h_len,pcr
                cmpb    #40
                bhs     hc_x
                leax    h_buf,pcr
                sta     b,x
                incb
                stb     h_len,pcr
                clr     b,x
hc_x            rts

;----------------------------------------------------------------------
; standard mode's x squared, 1/x and root x: of the typed number (or the
; result), the answer becoming the typed number, as %
;----------------------------------------------------------------------
u_get           tst     c_err,pcr       ; num_b = the number; acc kept
                bne     ug_no
                tst     e_on,pcr
                beq     ug_acc
                lbsr    e_value
                bra     ug_1
ug_acc          leax    acc,pcr
                leau    num_b,pcr
                lbsr    n_copy
ug_1            leax    acc,pcr
                leau    acc_sv,pcr
                lbsr    n_copy
                clr     h_len,pcr
                andcc   #~1
                rts
ug_no           orcc    #1
                rts
u_put           tst     c_err,pcr       ; acc = the answer: to the typed
                bne     up_e            ;   text, the result back
                leax    acc,pcr
                leau    e_buf,pcr
                lbsr    n_textx
                leax    acc_sv,pcr
                leau    acc,pcr
                lbsr    n_copy
                lbsr    e_retext
                lda     #1
                sta     e_on,pcr
up_e            lbra    d_show

c_sq            bsr     u_get           ; "9 squared"
                bcs     cs_x
                leax    num_b,pcr
                lbsr    h_num
                lda     #131
                lbsr    h_chr
                leax    num_b,pcr       ; acc = b * b
                leau    acc,pcr
                lbsr    n_copy
                lbsr    n_mul
                bra     u_put
cs_x            rts

c_inv           bsr     u_get           ; "1/9"
                bcs     cs_x
                lda     #'1
                lbsr    h_chr
                lda     #'/
                lbsr    h_chr
                leax    num_b,pcr
                lbsr    h_num
                leax    acc,pcr         ; acc = 1 / b
                lbsr    n_zero
                lda     #1
                sta     acc+NI,pcr
                lbsr    n_div
                bra     u_put

; root: Newton's x = (x + a / x) / 2, from x = a (or 1 below 1), 24 times
c_root          lbsr    u_get
                bcs     cs_x
                lda     #132
                lbsr    h_chr
                leax    num_b,pcr
                lbsr    h_num
                lda     num_b,pcr       ; negative: Error
                beq     cr_1
                leax    num_b+1,pcr
                ldb     #ND
cr_z            tst     ,x+
                lbne    cr_err
                decb
                bne     cr_z
cr_1            leax    num_b,pcr       ; a
                leau    r_a,pcr
                lbsr    n_copy
                leax    num_b,pcr       ; x = a, or 1 if a < 1
                leau    r_x,pcr
                lbsr    n_copy
                leax    r_a+1,pcr
                ldb     #NI
cr_ip           tst     ,x+
                bne     cr_go
                decb
                bne     cr_ip
                leax    r_x,pcr
                lbsr    n_zero
                lda     #1
                sta     r_x+NI,pcr
                leax    r_a+1,pcr       ; a = 0: the root is 0
                ldb     #ND
cr_az           tst     ,x+
                bne     cr_go
                decb
                bne     cr_az
                leax    r_a,pcr
                leau    acc,pcr
                lbsr    n_copy
                lbra    u_put
cr_go           lda     #24
                sta     r_n,pcr
cr_lp           leax    r_a,pcr         ; acc = a / x
                leau    acc,pcr
                lbsr    n_copy
                leax    r_x,pcr
                leau    num_b,pcr
                lbsr    n_copy
                lbsr    n_div
                tst     c_err,pcr
                bne     cr_done
                leax    r_x,pcr         ; + x
                leau    num_b,pcr
                lbsr    n_copy
                lbsr    n_add
                leax    num_b,pcr       ; * 0.5
                lbsr    n_zero
                lda     #5
                sta     num_b+NI+1,pcr
                lbsr    n_mul
                leax    acc,pcr
                leau    r_x,pcr
                lbsr    n_copy
                dec     r_n,pcr
                bne     cr_lp
cr_done         leax    r_x,pcr
                leau    acc,pcr
                lbsr    n_copy
                lbra    u_put
cr_err          lda     #1
                sta     c_err,pcr
                lbra    d_show

;----------------------------------------------------------------------
; PRG / STD: the other keypad; the value goes across (its whole part, if
; it fits 16 bits)
;----------------------------------------------------------------------
c_mode_sw       clr     h_len,pcr
                tst     c_mode,pcr
                bne     cm_std
                clr     c_err,pcr       ; standard -> programmer
                tst     e_on,pcr
                beq     cm_1
                lbsr    e_value
                bra     cm_2
cm_1            leax    acc,pcr
                leau    num_b,pcr
                lbsr    n_copy
cm_2            ldd     #0              ; num_b's whole part -> 16 bits
                std     p_acc,pcr
                lda     num_b,pcr       ; negative: 0
                bne     cm_3
                leax    num_b+1,pcr
                lda     ,x+             ; more than 5 digits: 0
                ora     ,x+
                ora     ,x+
                bne     cm_3
                ldb     #5
                pshs    b
                ldd     #0
cm_d            pshs    x               ; D = D * 10 + digit
                lbsr    p_mul10
                puls    x
                bcs     cm_big
                addb    ,x+
                adca    #0
                bcs     cm_big
                dec     ,s
                bne     cm_d
                leas    1,s
                std     p_acc,pcr
                bra     cm_3
cm_big          leas    1,s
cm_3            clr     p_eon,pcr
                clr     p_op,pcr
                lda     #16
                sta     p_base,pcr
                inc     c_mode,pcr
                bra     cm_draw
cm_std          ldd     p_acc,pcr       ; programmer -> standard: the value
                tst     p_eon,pcr       ;   in decimal
                beq     cm_s1
                ldd     p_ent,pcr
cm_s1           pshs    d
                leax    acc,pcr
                lbsr    n_zero
                puls    d
                leax    acc+4,pcr       ; digits 3..7: 10000s down to 1s
                leay    p_tens,pcr
cm_dd           pshs    d
                clr     c_n,pcr
cm_ds           ldd     ,s
                subd    ,y
                blo     cm_dn
                std     ,s
                inc     c_n,pcr
                bra     cm_ds
cm_dn           lda     c_n,pcr
                sta     ,x+
                puls    d
                leay    2,y
                tst     1,y
                bne     cm_dd
                tst     ,y
                bne     cm_dd
                lbsr    e_clear
                clr     c_op_p,pcr
                clr     c_err,pcr
                clr     c_mode,pcr
cm_draw         lbsr    k_draw
                lbra    d_show
p_tens          fdb     10000,1000,100,10,1,0

; D = D * 10, C set if over 16 bits
p_mul10         pshs    d
                lslb
                rola
                bcs     pm_o
                lslb
                rola
                bcs     pm_o
                addd    ,s              ; * 5
                bcs     pm_o
                lslb                    ; * 10
                rola
                bcs     pm_o
                leas    2,s
                andcc   #~1
                rts
pm_o            leas    2,s
                orcc    #1
                rts

;----------------------------------------------------------------------
; programmer mode: 16-bit values, shown in hex, decimal or binary
;----------------------------------------------------------------------
p_do            cmpa    #'0
                blo     pd_1
                cmpa    #'9
                bhi     pd_1
                suba    #'0
                lbra    p_digit
pd_1            cmpa    #'a
                blo     pd_2
                cmpa    #'f
                bhi     pd_2
                suba    #'a-10
                lbra    p_digit
pd_2            cmpa    #K_HEX
                bne     pd_3
                lda     #16
                bra     pd_base
pd_3            cmpa    #K_DEC
                bne     pd_4
                lda     #10
                bra     pd_base
pd_4            cmpa    #K_BIN
                bne     pd_5
                lda     #2
pd_base         sta     p_base,pcr
                clr     h_len,pcr
                lbra    d_show
pd_5            cmpa    #19             ; CLR
                bne     pd_6
                ldd     #0
                std     p_acc,pcr
                std     p_ent,pcr
                clr     p_eon,pcr
                clr     p_op,pcr
                clr     c_err,pcr
                clr     h_len,pcr
                lbra    d_show
pd_6            cmpa    #K_CE
                bne     pd_7
                ldd     #0
                std     p_ent,pcr
                clr     p_eon,pcr
                lbra    d_show
pd_7            tst     c_err,pcr
                bne     pd_x
                cmpa    #'=
                lbeq    p_equals
                cmpa    #'!
                lbeq    p_not
                leax    p_ops,pcr       ; a two-number operation?
pd_o            tst     ,x
                beq     pd_x
                cmpa    ,x
                lbeq    p_opk
                leax    1,x
                bra     pd_o
pd_x            rts
p_ops           fcc     "+-*/&oxm<>"
                fcb     0

p_digit         cmpa    p_base,pcr      ; not a digit of this base
                bhs     pdg_x
                tst     c_err,pcr
                bne     pdg_x
                sta     c_n,pcr
                tst     p_eon,pcr
                bne     pdg_1
                ldd     #0
                std     p_ent,pcr
                inc     p_eon,pcr
pdg_1           ldd     p_ent,pcr       ; ent * base + digit, if it fits
                pshs    d
                lda     ,s              ; high byte * base: must fit 8 bits
                ldb     p_base,pcr
                mul
                tsta
                bne     pdg_o
                stb     c_w,pcr
                lda     1,s             ; low byte * base
                ldb     p_base,pcr
                mul
                adda    c_w,pcr
                bcs     pdg_o
                addb    c_n,pcr
                adca    #0
                bcs     pdg_o
                std     p_ent,pcr
pdg_o           leas    2,s
                lbra    d_show
pdg_x           rts

p_opk           sta     c_key0,pcr
                tst     p_eon,pcr
                beq     pk_set
                ldd     p_ent,pcr
                tst     p_op,pcr
                bne     pk_do
                std     p_acc,pcr
                bra     pk_set
pk_do           std     p_t,pcr
                lbsr    p_apply
pk_set          lda     c_key0,pcr
                sta     p_op,pcr
                clr     p_eon,pcr
                clr     h_len,pcr       ; above: "total op"
                ldd     p_acc,pcr
                lbsr    h_pnum
                lda     p_op,pcr
                lbsr    h_pop
                lbra    d_show

p_equals        tst     p_op,pcr
                beq     pe_x
                ldd     p_acc,pcr       ; the other number: typed, or the
                tst     p_eon,pcr       ;   total again
                beq     pe_1
                ldd     p_ent,pcr
pe_1            std     p_t,pcr
                clr     h_len,pcr       ; above: "a op b ="
                ldd     p_acc,pcr
                lbsr    h_pnum
                lda     p_op,pcr
                lbsr    h_pop
                ldd     p_t,pcr
                lbsr    h_pnum
                lda     #$20
                lbsr    h_chr
                lda     #'=
                lbsr    h_chr
                lbsr    p_apply
                clr     p_op,pcr
                clr     p_eon,pcr
                lbra    d_show
pe_x            rts

p_not           clr     h_len,pcr       ; "NOT a" (the typed number, or the
                leax    l_not,pcr       ;   total), its answer in its place
                lbsr    h_str
                lda     #$20
                lbsr    h_chr
                tst     p_eon,pcr
                beq     pn_a
                ldd     p_ent,pcr
                lbsr    h_pnum
                ldd     p_ent,pcr
                coma
                comb
                std     p_ent,pcr
                lbra    d_show
pn_a            ldd     p_acc,pcr
                lbsr    h_pnum
                ldd     p_acc,pcr
                coma
                comb
                std     p_acc,pcr
                lbra    d_show

; p_acc = p_acc (p_op) p_t; division by 0: Error
p_apply         lda     p_op,pcr
                ldx     p_t,pcr
                cmpa    #'+
                bne     pa_1
                ldd     p_acc,pcr
                addd    p_t,pcr
                lbra    pa_st
pa_1            cmpa    #'-
                bne     pa_2
                ldd     p_acc,pcr
                subd    p_t,pcr
                lbra    pa_st
pa_2            cmpa    #'&
                bne     pa_3
                ldd     p_acc,pcr
                anda    p_t,pcr
                andb    p_t+1,pcr
                lbra    pa_st
pa_3            cmpa    #'o
                bne     pa_4
                ldd     p_acc,pcr
                ora     p_t,pcr
                orb     p_t+1,pcr
                lbra    pa_st
pa_4            cmpa    #'x
                bne     pa_5
                ldd     p_acc,pcr
                eora    p_t,pcr
                eorb    p_t+1,pcr
                lbra    pa_st
pa_5            cmpa    #'*
                bne     pa_6
                lda     p_acc+1,pcr     ; the low 16 bits of the product:
                ldb     p_t+1,pcr       ;   aL*bL + ((aH*bL + aL*bH) << 8)
                mul
                std     c_w,pcr
                lda     p_acc,pcr
                ldb     p_t+1,pcr
                mul
                stb     c_n,pcr
                lda     p_acc+1,pcr
                ldb     p_t,pcr
                mul
                addb    c_n,pcr
                addb    c_w,pcr
                lda     c_w+1,pcr
                exg     a,b
                bra     pa_st
pa_6            cmpa    #'<
                bne     pa_7
                ldd     p_acc,pcr
                bsr     pa_cnt
pa_sl           tst     c_n,pcr
                beq     pa_st
                lslb
                rola
                dec     c_n,pcr
                bra     pa_sl
pa_7            cmpa    #'>
                bne     pa_8
                ldd     p_acc,pcr
                bsr     pa_cnt
pa_sr           tst     c_n,pcr
                beq     pa_st
                lsra
                rorb
                dec     c_n,pcr
                bra     pa_sr
pa_8            ldd     p_t,pcr         ; / and MOD
                bne     pa_div
                lda     #1
                sta     c_err,pcr
                rts
pa_div          lbsr    p_divmod        ; D = quotient, p_t = remainder
                lda     p_op,pcr
                cmpa    #'m
                bne     pa_q
                ldd     p_rem,pcr
                bra     pa_st
pa_q            ldd     p_quo,pcr
pa_st           std     p_acc,pcr
                rts
pa_cnt          pshs    d               ; the shift count: p_t, 16 at most
                ldd     p_t,pcr
                cmpd    #16
                bls     pc_1
                ldd     #16
pc_1            stb     c_n,pcr
                puls    d,pc

; p_acc / p_t (16 bits, unsigned): p_quo and p_rem, by shift and subtract
p_divmod        ldd     p_acc,pcr
                std     p_quo,pcr
                ldd     #0
                std     p_rem,pcr
                lda     #16
                sta     c_n,pcr
pdm_l           lsl     p_quo+1,pcr     ; the next bit of the dividend into
                rol     p_quo,pcr       ;   the remainder
                rol     p_rem+1,pcr
                rol     p_rem,pcr
                ldd     p_rem,pcr
                subd    p_t,pcr
                blo     pdm_n
                std     p_rem,pcr
                inc     p_quo+1,pcr     ; a 1 bit of the quotient
pdm_n           dec     c_n,pcr
                bne     pdm_l
                rts

; the value on show in p_base -> text at U
p_text          pshs    d
                lda     p_base,pcr
                cmpa    #10
                beq     pt_dec
                cmpa    #2
                lbeq    pt_bin
                ldb     #4              ; hex: 4 digits, no leading zeroes
                stb     c_n,pcr
                clr     c_af,pcr
pt_hl           lda     ,s              ; the top nibble
                lsra
                lsra
                lsra
                lsra
                ldb     c_n,pcr
                cmpb    #1
                beq     pt_hd
                tsta
                bne     pt_hd
                tst     c_af,pcr
                beq     pt_hn
pt_hd           inc     c_af,pcr
                cmpa    #10
                blo     pt_h9
                adda    #'A-'0-10
pt_h9           adda    #'0
                sta     ,u+
pt_hn           ldd     ,s              ; next nibble up
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                std     ,s
                dec     c_n,pcr
                bne     pt_hl
                lbra    pt_end
pt_dec          leay    p_tens,pcr      ; decimal: no leading zeroes
                clr     c_af,pcr
pt_dl           clr     c_n,pcr
pt_ds           ldd     ,s
                subd    ,y
                blo     pt_dd
                std     ,s
                inc     c_n,pcr
                bra     pt_ds
pt_dd           lda     c_n,pcr
                ldx     ,y
                cmpx    #1
                beq     pt_dp
                tsta
                bne     pt_dp
                tst     c_af,pcr
                beq     pt_dn
pt_dp           inc     c_af,pcr
                adda    #'0
                sta     ,u+
pt_dn           leay    2,y
                ldx     ,y
                bne     pt_dl
                bra     pt_end
pt_bin          ldb     #16             ; binary: in groups of 4, from the
                stb     c_n,pcr         ;   first group with a 1
                clr     c_af,pcr
pt_bl           ldb     c_n,pcr         ; a group starts: after one shown, a
                andb    #3              ;   space; before, skipped if all 0
                bne     pt_bb           ;   (not the last group)
                tst     c_af,pcr
                beq     pt_b1
                lda     #$20
                sta     ,u+
                bra     pt_bg
pt_b1           ldb     c_n,pcr
                cmpb    #4
                beq     pt_bg
                lda     ,s
                anda    #$F0
                beq     pt_bskip
pt_bg           inc     c_af,pcr
pt_bb           ldd     ,s
                lslb
                rola
                std     ,s
                lda     #'0
                adca    #0
                sta     ,u+
                dec     c_n,pcr
                bne     pt_bl
                bra     pt_end
pt_bskip        ldd     ,s              ; skip a zero group
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                std     ,s
                ldb     c_n,pcr
                subb    #4
                stb     c_n,pcr
                bra     pt_bl
pt_end          clr     ,u
                puls    d,pc

; the history in the current base: h_pnum (D = a value), h_pop (A = op),
; h_str (X = text)
h_pnum          leau    h_tmp,pcr
                lbsr    p_text
                leax    h_tmp,pcr
h_str           lda     ,x+
                beq     hs_x
                pshs    x
                lbsr    h_chr
                puls    x
                bra     h_str
hs_x            rts
h_pop           pshs    a
                lda     #$20
                lbsr    h_chr
                puls    a
                leax    p_onm,pcr       ; its name
hp_l            cmpa    ,x
                beq     hp_f
                leax    5,x
                tst     ,x
                bne     hp_l
                lbsr    h_chr
                bra     hp_sp
hp_f            leax    1,x
                bsr     h_str
hp_sp           lda     #$20
                lbra    h_chr
p_onm           fcb     '*,129,0,0,0
                fcb     '/,130,0,0,0
                fcb     '&
                fcn     "AND"
                fcb     'o
                fcn     "OR "
                fcb     'x
                fcn     "XOR"
                fcb     'm
                fcn     "MOD"
                fcb     '<
                fcc     "<<"
                fcb     0,0
                fcb     '>
                fcc     ">>"
                fcb     0,0
                fcb     0

; acc = acc (c_op_p) num_b
c_apply         lda     c_op_p,pcr
                cmpa    #'-
                bne     ca_1
                lda     num_b,pcr
                eora    #1
                sta     num_b,pcr
                lda     #'+
ca_1            cmpa    #'+
                lbeq    n_add
                cmpa    #'*
                lbeq    n_mul
                lbra    n_div

; the typed text -> num_b
e_value         leax    num_b,pcr
                lbsr    n_zero
                lda     e_neg_f,pcr
                sta     num_b,pcr
                lbsr    e_counts        ; B = digits before the point
                pshs    b
                leax    e_buf,pcr       ; integer digits end at index NI-1
                leau    num_b+1,pcr
                lda     #NI
                suba    ,s+
                leau    a,u
                ldb     e_len,pcr
ev_l            tstb
                beq     ev_x
                lda     ,x+
                cmpa    #'.
                beq     ev_n
                suba    #'0
                sta     ,u+
ev_n            decb
                bra     ev_l
ev_x            rts

;----------------------------------------------------------------------
; the display: the typed number, or the result
;----------------------------------------------------------------------
d_show          clra                    ; clear inside the box
                jsr     SetPattern
                lda     #WY0+18
                sta     <r2L
                lda     #WY0+38
                sta     <r2H
                ldd     #WX0+8
                std     <r3
                ldd     #WX1-8
                std     <r4
                jsr     Rectangle
                leau    d_buf,pcr
                tst     c_err,pcr
                beq     ds_0
                leax    s_err,pcr
                bra     ds_cp
ds_0            tst     c_mode,pcr
                beq     ds_1
                ldd     p_acc,pcr       ; programmer: the value in its base
                tst     p_eon,pcr
                beq     ds_p
                ldd     p_ent,pcr
ds_p            lbsr    p_text
                bra     ds_put

                leax    s_err,pcr
                bra     ds_cp
ds_1            tst     e_on,pcr
                beq     ds_acc
                tst     e_neg_f,pcr     ; the typed text
                beq     ds_t
                lda     #'-
                sta     ,u+
ds_t            leax    e_buf,pcr
                ldb     e_len,pcr
                bne     ds_tl
                lda     #'0
                sta     ,u+
ds_tl           tstb
                beq     ds_end
                lda     ,x+
                sta     ,u+
                decb
                bra     ds_tl
ds_acc          leax    acc,pcr         ; the result
                lbsr    n_textx
                bra     ds_put
ds_cp           lda     ,x+
                sta     ,u+
                bne     ds_cp
                bra     ds_put
ds_end          clr     ,u
ds_put          ldd     #WX1-WX0-20     ; the lower line: right-aligned
                std     dsl_w,pcr
                leax    d_buf,pcr
                lda     #WY0+37
                bsr     ds_line
                tst     c_mode,pcr      ; programmer: the base at the top
                beq     ds_hist         ;   left, the history beside it
                leax    l_hex,pcr
                lda     p_base,pcr
                cmpa    #16
                beq     ds_tg
                leax    l_dec,pcr
                cmpa    #10
                beq     ds_tg
                leax    l_bin,pcr
ds_tg           stx     <r0
                ldd     #WX0+9
                std     <r11
                lda     #WY0+26
                sta     <r1H
                lda     #SET_BOLD
                sta     <currentMode
                jsr     PutString
                clr     <currentMode
                ldd     #WX1-WX0-44
                std     dsl_w,pcr
ds_hist
                ldb     h_len,pcr       ; the history above, its newest end
                leax    h_buf,pcr       ;   if it is too wide
                clr     b,x
                lda     #WY0+26
ds_line         sta     <r1H            ; X = text, A = baseline: right-
                stx     dsl_p,pcr       ;   aligned; from the left, letters
dsl_fit         lbsr    strw            ;   dropped until it fits
                cmpd    dsl_w,pcr
                bls     dsl_go
                ldx     dsl_p,pcr
                leax    1,x
                stx     dsl_p,pcr
                bra     dsl_fit
dsl_go          pshs    d
                ldd     #WX1-10
                subd    ,s++
                std     <r11
                ldx     dsl_p,pcr
                stx     <r0
                jmp     PutString

; acc -> text at U: sign, digits (no leading zeroes), the fraction without
; trailing zeroes
n_textx         pshs    u               ; X = a number -> its text at U
                leau    ntn,pcr
                lbsr    n_copy
                puls    u
                lda     ntn,pcr
                beq     nt_1
                leax    ntn+1,pcr       ; no "-0"
                ldb     #ND
nt_z            tst     ,x+
                bne     nt_m
                decb
                bne     nt_z
                bra     nt_1
nt_m            lda     #'-
                sta     ,u+
nt_1            leax    ntn+1,pcr
                ldb     #NI-1           ; skip leading zeroes (keep one)
nt_lz           tst     ,x
                bne     nt_i
                leax    1,x
                decb
                bne     nt_lz
nt_i            incb
nt_il           lda     ,x+
                adda    #'0
                sta     ,u+
                decb
                bne     nt_il
                leay    ntn+1+ND,pcr    ; last nonzero fraction digit
                ldb     #ND-NI
nt_tz           tst     -1,y
                bne     nt_f
                leay    -1,y
                decb
                bne     nt_tz
                clr     ,u
                rts
nt_f            lda     #'.
                sta     ,u+
nt_fl           lda     ,x+
                adda    #'0
                sta     ,u+
                decb
                bne     nt_fl
                clr     ,u
                rts

;----------------------------------------------------------------------
; arithmetic. A number: sign (0 +, 1 -) then ND digits, most significant
; first. acc = acc op num_b; c_err on overflow or /0.
;----------------------------------------------------------------------
n_zero          ldb     #ND+1
nz_l            clr     ,x+
                decb
                bne     nz_l
                rts
n_copy          ldb     #ND+1           ; X -> U
ncp_l           lda     ,x+
                sta     ,u+
                decb
                bne     ncp_l
                rts
n_iszero        leax    acc+1,pcr       ; Z set if acc's digits are all 0
                ldb     #ND
niz_l           tst     ,x+
                bne     niz_x
                decb
                bne     niz_l
niz_x           rts

; X += Y, B digits, from the right; C set on a carry out
d_add           abx
                pshs    b
                tfr     y,d
                addb    ,s
                adca    #0
                tfr     d,y
                puls    b
                clr     c_cy,pcr
da_l            lda     ,-x
                adda    ,-y
                adda    c_cy,pcr
                clr     c_cy,pcr
                cmpa    #10
                blo     da_s
                suba    #10
                inc     c_cy,pcr
da_s            sta     ,x
                decb
                bne     da_l
                lda     c_cy,pcr
                lsra                    ; -> C
                rts
; X -= Y, B digits (X >= Y)
d_sub           abx
                pshs    b
                tfr     y,d
                addb    ,s
                adca    #0
                tfr     d,y
                puls    b
                clr     c_cy,pcr
ds_l            lda     ,-x
                suba    ,-y
                suba    c_cy,pcr
                clr     c_cy,pcr        ; (CLR clears N: test A again)
                tsta
                bpl     ds_s
                adda    #10
                inc     c_cy,pcr
ds_s            sta     ,x
                decb
                bne     ds_l
                rts
; compare X with Y, B digits: flags as CMPA (lo, eq, hi)
d_cmp           lda     ,x+
                cmpa    ,y+
                bne     dc_x
                decb
                bne     d_cmp
dc_x            rts

; acc = acc + num_b (signed)
n_add           lda     acc,pcr
                cmpa    num_b,pcr
                bne     nad_d
                leax    acc+1,pcr       ; same signs: add the digits
                leay    num_b+1,pcr
                ldb     #ND
                lbsr    d_add
                bcs     n_ovf
                rts
nad_d           leax    acc+1,pcr       ; signs differ: the larger less
                leay    num_b+1,pcr     ;   the smaller, the larger's sign
                ldb     #ND
                lbsr    d_cmp
                bhs     nad_ab
                leax    num_b+1,pcr     ; |b| > |acc|
                leay    acc+1,pcr
                ldb     #ND
                lbsr    d_sub
                leax    num_b,pcr
                leau    acc,pcr
                lbra    n_copy
nad_ab          leax    acc+1,pcr
                leay    num_b+1,pcr
                ldb     #ND
                lbra    d_sub
n_ovf           lda     #1
                sta     c_err,pcr
                rts

; acc = acc * num_b: P (24 digits) = sum of acc shifted by each digit of
; num_b; the result is P less its last 4 digits; the first 8 must be 0
n_mul           leax    prod,pcr
                ldb     #2*ND
nm_z            clr     ,x+
                decb
                bne     nm_z
                lda     #ND-1           ; i: num_b's digits, last first
                sta     c_i2,pcr
nm_dig          leax    num_b+1,pcr
                lda     c_i2,pcr
                ldb     a,x
                stb     c_n,pcr
nm_rep          tst     c_n,pcr
                beq     nm_nx
                leax    prod+1,pcr      ; acc's digits into prod[i+1..i+12]
                lda     c_i2,pcr
                leax    a,x
                leay    acc+1,pcr
                ldb     #ND
                lbsr    d_add
                bcc     nm_nc
                leax    prod,pcr        ; carry into prod[i], upwards
                lda     c_i2,pcr
                leax    a,x
nm_cy           inc     ,x
                lda     ,x
                cmpa    #10
                blo     nm_nc
                clr     ,x
                leax    -1,x
                bra     nm_cy
nm_nc           dec     c_n,pcr
                bra     nm_rep
nm_nx           dec     c_i2,pcr
                bpl     nm_dig
                leax    prod,pcr        ; the first 8 must be 0
                ldb     #2*ND-ND-(ND-NI)
nm_ov           tst     ,x+
                lbne    n_ovf
                decb
                bne     nm_ov
                leax    prod+2*ND-ND-(ND-NI),pcr ; digits 8..19
                leau    acc+1,pcr
                ldb     #ND
nm_cp           lda     ,x+
                sta     ,u+
                decb
                bne     nm_cp
                lda     acc,pcr         ; sign: different = negative
                eora    num_b,pcr
                sta     acc,pcr
                rts

; acc = acc / num_b: long division of acc's digits followed by 4 zeroes
; (16 digits) by num_b's, digit by digit; the quotient's first 4 must be 0
n_div           leax    num_b+1,pcr     ; / 0
                ldb     #ND
nd_z0           tst     ,x+
                bne     nd_go
                decb
                bne     nd_z0
                lbra    n_ovf
nd_go           leax    rem,pcr         ; rem (13 digits) = 0, dvs = 0b
                ldb     #ND+1
nd_rz           clr     ,x+
                decb
                bne     nd_rz
                clr     dvs,pcr
                leax    num_b+1,pcr
                leau    dvs+1,pcr
                ldb     #ND
nd_dc           lda     ,x+
                sta     ,u+
                decb
                bne     nd_dc
                clr     c_i2,pcr        ; k = 0..15
nd_k            leax    rem,pcr         ; rem = rem * 10 + digit k
                ldb     #ND
nd_sh           lda     1,x
                sta     ,x+
                decb
                bne     nd_sh
                clra
                ldb     c_i2,pcr
                cmpb    #ND
                bhs     nd_d0
                leay    acc+1,pcr
                lda     b,y
nd_d0           sta     rem+ND,pcr
                clr     c_n,pcr
nd_s            leax    rem,pcr         ; while rem >= dvs: subtract
                leay    dvs,pcr
                ldb     #ND+1
                lbsr    d_cmp
                blo     nd_q
                leax    rem,pcr
                leay    dvs,pcr
                ldb     #ND+1
                lbsr    d_sub
                inc     c_n,pcr
                bra     nd_s
nd_q            leax    quo,pcr
                ldb     c_i2,pcr
                lda     c_n,pcr
                sta     b,x
                inc     c_i2,pcr
                lda     c_i2,pcr
                cmpa    #ND+ND-NI
                blo     nd_k
                leax    quo,pcr         ; first 4 digits must be 0
                ldb     #ND-NI
nd_ov           tst     ,x+
                lbne    n_ovf
                decb
                bne     nd_ov
                leax    quo+ND-NI,pcr
                leau    acc+1,pcr
                ldb     #ND
nd_cp           lda     ,x+
                sta     ,u+
                decb
                bne     nd_cp
                lda     acc,pcr
                eora    num_b,pcr
                sta     acc,pcr
                rts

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
; D = an offset in this module -> D = its address
abs_            pshs    x
                leax    mod_start,pcr
                pshs    x
                addd    ,s++
                puls    x,pc

s_title         fcn     "Calculator"
s_err           fcn     "Error"
dummy           fcb     0
c_i             fcb     0
c_mode          fcb     0               ; 0 standard, 1 programmer
c_nbut          fcb     0               ; the keypad on show: buttons,
c_bh            fcb     0               ;   their height, row spacing,
c_pitch         fcb     0               ;   table
c_tab           fdb     0
c_i2            fcb     0
c_n             fcb     0
c_cy            fcb     0
c_nb            fcb     0
c_na            fcb     0
c_af            fcb     0
c_w             fdb     0
c_tx            fdb     0
c_op_p          fcb     0               ; the pending + - * /, 0 none
c_key0          fcb     0               ; the key being handled
c_ci            fcb     0
c_cf            fcb     0
c_sd            fcb     0
c_err           fcb     0
e_on            fcb     0               ; a number is being typed
e_len           fcb     0
e_dot           fcb     0
e_neg_f         fcb     0
e_buf           zmb     14
d_buf           zmb     20
acc             zmb     ND+1
acc_sv          zmb     ND+1
ntn             zmb     ND+1
h_len           fcb     0
h_buf           zmb     41
h_tmp           zmb     20
dsl_p           fdb     0
dsl_w           fdb     0
r_a             zmb     ND+1
r_x             zmb     ND+1
r_n             fcb     0
p_acc           fdb     0               ; programmer mode: total, typed,
p_ent           fdb     0               ;   typed-yet, pending op, base,
p_eon           fcb     0               ;   the other number, quotient,
p_op            fcb     0               ;   remainder
p_base          fcb     16
p_t             fdb     0
p_quo           fdb     0
p_rem           fdb     0
num_b           zmb     ND+1
prod            zmb     2*ND
rem             zmb     ND+1
dvs             zmb     ND+1
quo             zmb     ND+ND-NI

ui_rec          zmb     UR_SIZE         ; the UI Library's record (include/uilib.inc)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
