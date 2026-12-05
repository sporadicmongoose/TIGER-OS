;----------------------------------------------------------------------
; mines.asm - Minesweeper, a desk accessory (the user, 2026-11-17: "for
; productivity ... minesweeper, solitare ... and a chess game"; this one
; first). TIGER's own: the game's rules are common knowledge, the drawing
; and code are ours.
;
; 9 x 9 squares, 10 mines. A click opens a square; one with no mines
; around it opens its neighbours too. Hold the button on a square (half a
; second) to put a flag on it or take one off: a one-button mouse or a
; joystick needs no second button. A click on an opened number whose flags
; are all placed opens the rest around it. The first square opened is never
; a mine (the mines are laid after it, away from it). The counter at the
; left: mines less flags; at the right: seconds. The face starts a new game;
; so does N. BREAK or the close box: back to the program.
; (0.665; the user, 2026-11-18: "for the smiley face can graphical emojis
; be created ... also can a tiny help menu be added so the user knows how
; to play it. I found I had to hold the button in order to plant a flag")
; the face drawn (smiling, sad, sunglasses), and a Help button under the
; field (H or ? too): the rules shown in the field's place, the clock
; paused, until the next click or key; beside it the hint "Hold: flag".
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"

NC              equ     9               ; columns
NR              equ     9               ; rows
NCELL           equ     NC*NR
NMINE           equ     10
CS              equ     11              ; a square's pitch (10 inside, a line)
HOLD            equ     30              ; 60ths held: a flag
WX0             equ     72              ; the window
WX1             equ     183
WY0             equ     28
WY1             equ     WY0+156
GX0             equ     WX0+6           ; the field
GY0             equ     WY0+35
GX1             equ     GX0+NC*CS       ; (its last line)
GY1             equ     GY0+NR*CS
SY0             equ     WY0+16          ; the row of counter, face, clock
SY1             equ     WY0+29
FX0             equ     WX0+40          ; the face's button (byte-aligned:
FX1             equ     WX1-40          ;   its picture is a bitmap)
HY0             equ     GY1+3           ; the Help button, under the field
HY1             equ     GY1+16
HX0             equ     WX0+6
HX1             equ     WX0+36
; a square's state (st_tab)
S_HID           equ     0
S_OPEN          equ     1
S_FLAG          equ     2
S_BOOM          equ     3               ; the mine that was opened
S_Q             equ     4               ; queued to open (the flood)
S_AVOID         equ     5               ; (laying the mines: kept clear)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     256
mod_name        fcs     "Minesweeper"

; its window, so TIGER keeps only that area while it is open: "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"
                fcb     WY1+1,WY0
                fdb     WX0,WX1+1
da_start        lbsr    g_new
                lbsr    w_draw
                leax    m_click,pcr
                stx     otherPressVec
                leax    m_key,pcr
                stx     keyVector
                leax    m_tick,pcr
                stx     appMain
                rts

;----------------------------------------------------------------------
; the game
;----------------------------------------------------------------------
; a new game: every square closed, no mines yet (laid at the first click)
g_new           leax    st_tab,pcr
                ldb     #NCELL*3        ; st_tab, mn_tab, cn_tab
gn_l            clr     ,x+
                decb
                bne     gn_l
                clr     g_run,pcr
                clr     g_over,pcr
                clr     g_laid,pcr
                clr     g_open,pcr
                clr     g_flags,pcr
                ldd     #0
                std     g_secs,pcr
                rts

; A = the first square opened: the mines laid away from it and its
; neighbours, then each square's count of mines around it
g_lay           pshs    a
                ldb     #S_AVOID        ; the square and its neighbours kept
                leax    st_tab,pcr      ;   clear
                stb     a,x
                leau    gl_av,pcr
                lbsr    forn
                ldd     <k_ticks        ; the seed stirred by the time taken
                eora    random          ;   to the first click
                eorb    random+1
                std     random
                lda     #NMINE
                sta     g_t,pcr
gl_m            jsr     GetRandom       ; a square at random: 0-80
gl_mod          cmpa    #NCELL
                blo     gl_m1
                suba    #NCELL
                bra     gl_mod
gl_m1           leax    st_tab,pcr
                ldb     a,x
                cmpb    #S_AVOID
                beq     gl_m
                leax    mn_tab,pcr
                tst     a,x
                bne     gl_m
                inc     a,x
                dec     g_t,pcr
                bne     gl_m
                leax    st_tab,pcr      ; the kept squares closed again
                ldb     #NCELL
gl_c            lda     ,x
                cmpa    #S_AVOID
                bne     gl_c1
                clr     ,x
gl_c1           leax    1,x
                decb
                bne     gl_c
                clra                    ; the counts
gl_n            sta     g_i,pcr
                clr     g_t,pcr
                leau    gl_cnt,pcr
                lbsr    forn
                lda     g_i,pcr
                ldb     g_t,pcr
                leax    cn_tab,pcr
                stb     a,x
                inca
                cmpa    #NCELL
                blo     gl_n
                inc     g_laid,pcr
                inc     g_run,pcr       ; the clock starts
                lda     seconds
                sta     g_last,pcr
                puls    a,pc
gl_av           leax    st_tab,pcr
                ldb     #S_AVOID
                stb     a,x
                rts
gl_cnt          leax    mn_tab,pcr
                tst     a,x
                beq     glc_x
                inc     g_t,pcr
glc_x           rts

; A = a square clicked (closed, no flag): opened; a mine ends the game
g_click         tst     g_laid,pcr
                bne     gc_1
                lbsr    g_lay
gc_1            leax    mn_tab,pcr
                tst     a,x
                lbne    g_lose
                lbsr    flood
                lbra    g_wincheck

; A = a square: it and, while they have no mines around them, its
; neighbours opened (a queue in q_tab; a queued square is marked so it is
; queued once)
flood           leax    st_tab,pcr
                ldb     a,x
                cmpb    #S_HID
                bne     fl_x
                ldb     #S_Q
                stb     a,x
                leax    q_tab,pcr
                sta     ,x
                lda     #1
                sta     q_end,pcr
                clr     q_pos,pcr
fl_l            lda     q_pos,pcr
                cmpa    q_end,pcr
                bhs     fl_x
                inc     q_pos,pcr
                leax    q_tab,pcr
                lda     a,x             ; the next square
                leax    st_tab,pcr
                ldb     #S_OPEN
                stb     a,x
                inc     g_open,pcr
                pshs    a
                lbsr    c_draw
                puls    a
                leax    cn_tab,pcr
                tst     a,x
                bne     fl_l
                leau    fl_add,pcr      ; none around: its closed neighbours
                lbsr    forn            ;   queued
                bra     fl_l
fl_x            rts
fl_add          leax    st_tab,pcr
                ldb     a,x
                cmpb    #S_HID
                bne     fla_x
                ldb     #S_Q
                stb     a,x
                ldb     q_end,pcr
                leax    q_tab,pcr
                sta     b,x
                inc     q_end,pcr
fla_x           rts

; A = an opened square with a number: if as many flags are around it, the
; other closed squares around it opened (a mine among them ends the game)
g_chord         sta     g_i,pcr
                leax    cn_tab,pcr
                ldb     a,x
                beq     gch_x
                stb     g_t2,pcr
                clr     g_t,pcr
                leau    gch_cf,pcr      ; the flags around it
                lbsr    forn
                lda     g_t,pcr
                cmpa    g_t2,pcr
                bne     gch_x
                clr     g_t,pcr         ; the closed ones, listed first (the
                lda     g_i,pcr         ;   flood uses forn too)
                leau    gch_ls,pcr
                lbsr    forn
                clr     g_t2,pcr
gch_l           lda     g_t2,pcr
                cmpa    g_t,pcr
                bhs     gch_w
                inc     g_t2,pcr
                leax    ch_tab,pcr
                lda     a,x
                leax    mn_tab,pcr
                tst     a,x
                lbne    g_lose
                lbsr    flood
                bra     gch_l
gch_w           lbra    g_wincheck
gch_x           rts
gch_cf          leax    st_tab,pcr
                ldb     a,x
                cmpb    #S_FLAG
                bne     gcf_x
                inc     g_t,pcr
gcf_x           rts
gch_ls          leax    st_tab,pcr
                ldb     a,x
                cmpb    #S_HID
                bne     gls_x
                ldb     g_t,pcr
                leax    ch_tab,pcr
                sta     b,x
                inc     g_t,pcr
gls_x           rts

; A = a closed square: a flag put on it, or taken off
g_flag          leax    st_tab,pcr
                ldb     a,x
                cmpb    #S_HID
                beq     gf_on
                cmpb    #S_FLAG
                bne     gf_x
                clr     a,x
                dec     g_flags,pcr
                bra     gf_d
gf_on           ldb     #S_FLAG
                stb     a,x
                inc     g_flags,pcr
gf_d            lbsr    c_draw
                lbra    s_count
gf_x            rts

; A = the mine opened: it shown struck, every other mine shown, the clock
; stopped, the face sad
g_lose          leax    st_tab,pcr
                ldb     #S_BOOM
                stb     a,x
                lbsr    c_draw
                clra
glo_l           leax    mn_tab,pcr
                tst     a,x
                beq     glo_n
                leax    st_tab,pcr
                ldb     a,x
                cmpb    #S_HID          ; (flags stay as they are)
                bne     glo_n
                ldb     #S_OPEN
                stb     a,x
                pshs    a
                lbsr    c_draw
                puls    a
glo_n           inca
                cmpa    #NCELL
                blo     glo_l
                clr     g_run,pcr
                lda     #1
                sta     g_over,pcr
                lbra    s_face

; all but the mines open: won: the mines flagged, the face in sunglasses
g_wincheck      lda     g_open,pcr
                cmpa    #NCELL-NMINE
                bne     gw_x
                clra
gw_l            leax    mn_tab,pcr
                tst     a,x
                beq     gw_n
                leax    st_tab,pcr
                ldb     a,x
                cmpb    #S_FLAG
                beq     gw_n
                ldb     #S_FLAG
                stb     a,x
                inc     g_flags,pcr
                pshs    a
                lbsr    c_draw
                puls    a
gw_n            inca
                cmpa    #NCELL
                blo     gw_l
                clr     g_run,pcr
                lda     #2
                sta     g_over,pcr
                lbsr    s_count
                lbra    s_face
gw_x            rts

; A = a square, U = a routine: U called with A = each neighbour on the
; field (not reentrant: no forn inside U)
forn            lbsr    c_rc            ; A = column, B = row
                sta     fn_c,pcr
                stb     fn_r,pcr
                lda     #-1
                sta     fn_dr,pcr
fn_lr           lda     #-1
                sta     fn_dc,pcr
fn_lc           lda     fn_dr,pcr
                ora     fn_dc,pcr
                beq     fn_nx           ; (not the square itself)
                lda     fn_r,pcr
                adda    fn_dr,pcr
                bmi     fn_nx
                cmpa    #NR
                bhs     fn_nx
                ldb     #NC
                mul
                stb     fn_t,pcr
                lda     fn_c,pcr
                adda    fn_dc,pcr
                bmi     fn_nx
                cmpa    #NC
                bhs     fn_nx
                adda    fn_t,pcr
                pshs    u
                jsr     ,u
                puls    u
fn_nx           inc     fn_dc,pcr
                lda     fn_dc,pcr
                cmpa    #1
                ble     fn_lc
                inc     fn_dr,pcr
                lda     fn_dr,pcr
                cmpa    #1
                ble     fn_lr
                rts

; A = a square -> A = its column, B = its row
c_rc            clrb
crc_l           cmpa    #NC
                blo     crc_x
                suba    #NC
                incb
                bra     crc_l
crc_x           rts

;----------------------------------------------------------------------
; drawing
;----------------------------------------------------------------------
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
                lbsr    s_draw
                lbsr    h_row
; the field: black, then each square inside its lines
f_draw          lda     #1
                jsr     SetPattern
                lda     #GY0
                sta     <r2L
                lda     #GY1
                sta     <r2H
                ldd     #GX0
                std     <r3
                ldd     #GX1
                std     <r4
                jsr     Rectangle
                clra
fd_l            pshs    a
                bsr     c_draw
                puls    a
                inca
                cmpa    #NCELL
                blo     fd_l
                rts

; A = a square: its place (cx_x, cx_y: its top left line) and its inside
; in r2-r4
c_rect          pshs    a
                lbsr    c_rc
                pshs    b
                ldb     #CS
                mul
                addb    #GX0
                stb     cx_x,pcr
                puls    b
                lda     #CS
                mul
                addb    #GY0
                stb     cx_y,pcr
                incb
                stb     <r2L
                addb    #CS-2
                stb     <r2H
                clra
                ldb     cx_x,pcr
                incb
                std     <r3
                addd    #CS-2
                std     <r4
                puls    a,pc

; A = a square drawn as its state says
c_draw          pshs    a
                bsr     c_rect
                leax    st_tab,pcr
                ldb     a,x
                lda     #2              ; closed: grey
                cmpb    #S_HID
                beq     cd_fill
                cmpb    #S_Q
                beq     cd_fill
                clra                    ; else white, then what is on it
cd_fill         pshs    b
                jsr     SetPattern
                jsr     Rectangle
                puls    b
                cmpb    #S_FLAG
                beq     cd_flag
                cmpb    #S_BOOM
                beq     cd_boom
                cmpb    #S_OPEN
                bne     cd_x
                lda     ,s
                leax    mn_tab,pcr
                tst     a,x
                bne     cd_mine
                leax    cn_tab,pcr
                lda     a,x
                beq     cd_x
                adda    #'0             ; the count
                pshs    a
                clra
                ldb     cx_x,pcr
                addb    #3
                std     <r11
                ldb     cx_y,pcr
                addb    #8
                stb     <r1H
                puls    a
                jsr     PutChar
cd_x            puls    a,pc
cd_boom         bsr     g_mine
                lda     ,s
                lbsr    c_rect
                jsr     InvertRectangle
                puls    a,pc
cd_mine         bsr     g_mine
                puls    a,pc
cd_flag         bsr     g_flagd
                puls    a,pc

; a mine at cx_x, cx_y: two black boxes crossed, a round blot
g_mine          lda     #1
                jsr     SetPattern
                ldb     cx_y,pcr
                addb    #4
                stb     <r2L
                addb    #3
                stb     <r2H
                lda     #3
                ldb     #8
                bsr     g_xs
                jsr     Rectangle
                ldb     cx_y,pcr
                addb    #3
                stb     <r2L
                addb    #5
                stb     <r2H
                lda     #4
                ldb     #7
                bsr     g_xs
                jmp     Rectangle
; r3 = cx_x + A, r4 = cx_x + B
g_xs            pshs    b
                adda    cx_x,pcr
                tfr     a,b
                clra
                std     <r3
                puls    b
                addb    cx_x,pcr
                clra
                std     <r4
                rts

; a flag at cx_x, cx_y: a pennant, its pole, its foot
g_flagd         lda     #1
                jsr     SetPattern
                ldb     cx_y,pcr        ; the pennant
                addb    #2
                stb     <r2L
                addb    #3
                stb     <r2H
                lda     #3
                ldb     #6
                bsr     g_xs
                jsr     Rectangle
                ldb     cx_y,pcr        ; the pole
                addb    #2
                stb     <r2L
                addb    #6
                stb     <r2H
                lda     #6
                ldb     #6
                bsr     g_xs
                jsr     Rectangle
                ldb     cx_y,pcr        ; the foot
                addb    #8
                stb     <r2L
                incb
                stb     <r2H
                lda     #3
                ldb     #8
                bsr     g_xs
                jmp     Rectangle

;----------------------------------------------------------------------
; the Help button and its hint, under the field
h_row           bsr     h_rect
                UI      UI_BTN
                leax    s_help,pcr
                stx     <r0
                ldd     #HX0+6
                std     <r11
                lda     #HY1-3
                sta     <r1H
                jsr     PutString
                leax    s_hint,pcr
                stx     <r0
                ldd     #HX1+6
                std     <r11
                lda     #HY1-3
                sta     <r1H
                jmp     PutString
h_rect          lda     #HY0
                sta     <r2L
                lda     #HY1
                sta     <r2H
                ldd     #HX0
                std     <r3
                ldd     #HX1
                std     <r4
                rts
; the rules in the field's place, the clock paused
h_show          lda     #1
                sta     g_help,pcr
                lda     g_run,pcr
                sta     g_hrun,pcr
                clr     g_run,pcr
                clra
                jsr     SetPattern
                lda     #GY0
                sta     <r2L
                lda     #GY1
                sta     <r2H
                ldd     #GX0
                std     <r3
                ldd     #GX1
                std     <r4
                jsr     Rectangle
                lda     #1
                jsr     SetPattern
                jsr     FrameRectangle
                leax    s_rules,pcr
                lda     #GY0+10
hs_l            stx     <r0
                sta     <r1H
                pshs    a,x
                ldd     #GX0+4
                std     <r11
                jsr     PutString
                puls    a,x
hs_n            tst     ,x+             ; (past the line's 0)
                bne     hs_n
                adda    #10
                tst     ,x
                bne     hs_l
                rts
; the field back, the clock on again
h_hide          clr     g_help,pcr
                lda     g_hrun,pcr
                sta     g_run,pcr
                lbra    f_draw

; the row above the field: the counter, the face, the clock
s_draw          bsr     s_count
                bsr     s_clock
s_face          clra                    ; (0.665, the user: "you don't have to
                jsr     SetPattern      ;   put the face inside of a button
                bsr     f_rect          ;   box": the face alone, on white;
                jsr     Rectangle       ;   pressed, it shows inverted)
                lda     g_over,pcr      ; smiling playing, sad lost, sunglasses
                leax    fc_smile,pcr    ;   won (16 x 11, 23 bytes each)
                ldb     #23
                mul
                leax    d,x
                stx     <r0
                lda     #(FX0+8)/8
                sta     <r1L
                lda     #SY0+2
                sta     <r1H
                ldd     #11*256+2       ; (r2H the height, r2L the width)
                std     <r2
                jmp     BitmapUp
f_rect          lda     #SY0
                sta     <r2L
                lda     #SY1
                sta     <r2H
                ldd     #FX0
                std     <r3
                ldd     #FX1
                std     <r4
                rts
; mines less flags, at the left
s_count         lda     #NMINE
                suba    g_flags,pcr
                tfr     a,b
                sex
                ldx     #WX0+8
                bra     s_num
; the seconds, at the right
s_clock         ldd     g_secs,pcr
                ldx     #WX1-26
; D = a number (-99..999), X = its left: three digits (or -nn) in a white
; box
s_num           pshs    d,x
                clra
                jsr     SetPattern
                lda     #SY0+1
                sta     <r2L
                lda     #SY1-1
                sta     <r2H
                ldd     2,s
                subd    #1
                std     <r3
                addd    #20
                std     <r4
                jsr     Rectangle
                lda     #1
                jsr     SetPattern
                jsr     FrameRectangle
                leax    s_nb,pcr        ; the text: a sign, then digits
                ldd     ,s
                bpl     sn_p
                lda     #'-
                sta     ,x+
                ldd     #0
                subd    ,s
                bra     sn_2            ; (two digits after it)
sn_p            clr     s_dig,pcr       ; hundreds
sn_h            cmpd    #100
                blo     sn_h1
                subd    #100
                inc     s_dig,pcr
                bra     sn_h
sn_h1           pshs    b
                lda     s_dig,pcr
                adda    #'0
                sta     ,x+
                puls    b
sn_2            clr     s_dig,pcr       ; tens, ones (B < 100)
sn_tl           cmpb    #10
                blo     sn_t1
                subb    #10
                inc     s_dig,pcr
                bra     sn_tl
sn_t1           lda     s_dig,pcr
                adda    #'0
                sta     ,x+
                addb    #'0
                stb     ,x+
                clr     ,x
                clr     s_dig,pcr
                leax    s_nb,pcr
                stx     <r0
                ldd     2,s
                addd    #2
                std     <r11
                lda     #SY1-3
                sta     <r1H
                jsr     PutString
                puls    d,x,pc

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
m_click         tst     <mouseData      ; presses only
                lbmi    mc_x
                UI      UI_INCLOSE      ; the close box
                bcc     mc_1
                jmp     RstrAppl
mc_1            tst     g_help,pcr      ; the rules showing: any click puts
                beq     mc_h0           ;   the field back
                lbsr    h_hide
                lbra    mc_w
mc_h0           lbsr    h_rect          ; the Help button
                ldd     <mouseXPos
                cmpd    <r3
                blo     mc_f
                cmpd    <r4
                bhi     mc_f
                lda     <mouseYPos
                cmpa    <r2L
                blo     mc_f
                cmpa    <r2H
                bhi     mc_f
                UI      UI_INV
mc_hu           tst     <mouseData
                bpl     mc_hu
                lbsr    h_rect
                UI      UI_INV
                lbra    h_show
mc_f            lbsr    f_rect          ; the face: a new game
                ldd     <mouseXPos
                cmpd    <r3
                blo     mc_g
                cmpd    <r4
                bhi     mc_g
                lda     <mouseYPos
                cmpa    <r2L
                blo     mc_g
                cmpa    <r2H
                bhi     mc_g
                UI      UI_INV          ; shown pressed until let go
mc_up           tst     <mouseData
                bpl     mc_up
                lbra    m_new
mc_g            tst     g_over,pcr      ; the field
                bne     mc_x
                ldd     <mouseXPos
                subd    #GX0+1
                bcs     mc_x
                cmpd    #NC*CS-1
                bhs     mc_x
                tfr     b,a
                clrb
mc_cx           cmpa    #CS
                blo     mc_cy
                suba    #CS
                incb
                bra     mc_cx
mc_cy           stb     g_t,pcr         ; the column
                lda     <mouseYPos
                suba    #GY0+1
                bcs     mc_x
                cmpa    #NR*CS-1
                bhs     mc_x
                clrb
mc_ry           cmpa    #CS
                blo     mc_rx
                suba    #CS
                incb
                bra     mc_ry
mc_rx           lda     #NC             ; the square: row * 9 + column
                mul
                addb    g_t,pcr
                stb     g_cur,pcr
                leax    st_tab,pcr
                lda     b,x
                cmpa    #S_OPEN
                bne     mc_h
                lda     g_cur,pcr       ; an opened square: the chord
                lbsr    g_chord
mc_w            tst     <mouseData
                bpl     mc_w
mc_x            rts
mc_h            ldd     <k_ticks        ; closed: held for a flag, or a click
                std     g_t0,pcr
mc_hl           tst     <mouseData
                bmi     mc_rel
                ldd     <k_ticks
                subd    g_t0,pcr
                cmpd    #HOLD
                blo     mc_hl
                lda     g_cur,pcr       ; held: the flag, at once
                lbsr    g_flag
                bra     mc_w
mc_rel          lda     g_cur,pcr       ; a click: opened (not under a flag)
                leax    st_tab,pcr
                ldb     a,x
                cmpb    #S_FLAG
                beq     mc_x
                lbra    g_click

m_key           lda     keyData
                cmpa    #22             ; BREAK: close
                beq     mk_1_q
                cmpa    #27             ; (0.687) ESC too
                bne     mk_1
mk_1_q          jmp     RstrAppl
mk_1            tst     g_help,pcr      ; the rules showing: any key puts
                lbne    h_hide          ;   the field back
                cmpa    #'?             ; ? or H: the rules
                lbeq    h_show
                anda    #$DF            ; N: a new game
                cmpa    #'H
                lbeq    h_show
                cmpa    #'N
                bne     mk_x
m_new           lbsr    g_new
                lbsr    f_draw
                lbra    s_draw
mk_x            rts

; appMain: the clock, each new second while a game is on
m_tick          tst     g_run,pcr
                beq     mt_x
                lda     seconds
                cmpa    g_last,pcr
                beq     mt_x
                sta     g_last,pcr
                ldd     g_secs,pcr
                cmpd    #999
                bhs     mt_x
                addd    #1
                std     g_secs,pcr
                lbra    s_clock
mt_x            rts

;----------------------------------------------------------------------
s_title         fcn     "Minesweeper"
fc_smile        fcb     $96
                fcb     $07,$E0,$18,$18,$20,$04,$4C,$32,$4C,$32,$40,$02,$50,$0A,$48,$12,$27,$E4,$18,$18,$07,$E0
fc_sad          fcb     $96
                fcb     $07,$E0,$18,$18,$20,$04,$4C,$32,$4C,$32,$40,$02,$40,$02,$47,$E2,$28,$14,$18,$18,$07,$E0
fc_cool         fcb     $96
                fcb     $07,$E0,$18,$18,$20,$04,$7F,$FE,$5E,$7A,$4C,$32,$50,$0A,$48,$12,$27,$E4,$18,$18,$07,$E0
s_help          fcn     "Help"
s_hint          fcn     "Hold: flag"
s_rules         fcn     "Find the 10 mines."
                fcn     "Click: open a square."
                fcn     "The number: mines"
                fcn     "  touching it."
                fcn     "Hold the button:"
                fcn     "  put a flag on/off."
                fcn     "Click a number with"
                fcn     "  its flags: open"
                fcn     "  the rest around."
                fcb     0
g_help          fcb     0
g_hrun          fcb     0
s_nb            zmb     5
s_dig           fcb     0
g_run           fcb     0               ; the clock running
g_over          fcb     0               ; 0 playing, 1 lost, 2 won
g_laid          fcb     0               ; the mines laid
g_open          fcb     0               ; squares opened
g_flags         fcb     0
g_secs          fdb     0
g_last          fcb     0               ; the second last seen
g_cur           fcb     0
g_i             fcb     0
g_t             fcb     0
g_t2            fcb     0
g_t0            fdb     0
cx_x            fcb     0
cx_y            fcb     0
fn_r            fcb     0
fn_c            fcb     0
fn_dr           fcb     0
fn_dc           fcb     0
fn_t            fcb     0
q_pos           fcb     0
q_end           fcb     0
st_tab          zmb     NCELL           ; each square's state (S_)
mn_tab          zmb     NCELL           ; 1: a mine
cn_tab          zmb     NCELL           ; mines around it
q_tab           zmb     NCELL           ; the flood's queue
ch_tab          zmb     8               ; the chord's squares
ui_rec          zmb     UR_SIZE         ; the UI Library's record
mod_end         equ     *
