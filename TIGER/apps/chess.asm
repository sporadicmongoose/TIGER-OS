; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; chess.asm - Chess for TIGER (2026-12-22)
;
; Full-screen application in black and white at the screen's full
; resolution (no artifact colour; the art from tools/chesspcs.py), drawn
; only through the Kernal's graphics and the Display manager's calls.
;   - Two views: a 2D board (24 x 21 squares, a status column) and a 3D
;     board seen in perspective from behind the near rank.
;   - You against the computer (White or Black: the board turns round
;     for Black) at three levels, or two players.
;   - Click a piece, then where it goes; a pawn on the last rank asks
;     which piece. Castling, en passant, check, checkmate, stalemate.
;   - Take back a move (vs the computer: your move and its reply).
;   - Colour: on a Color Computer 3 when TIGER's colour screen is there.
;   - Menu: TIGER logo (About / How to Play), game (New Game / Take Back /
;     Play White / Play Black / Two Players / Quit), view (2D / 3D /
;     Colour), level (Easy / Medium / Hard).
;   - Keys: N new, U take back, V 2D or 3D, 1-3 level, Esc, Q quit.
; The rules and the computer's play: apps/chesseng.asm.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"
                include "iolib.inc"
                include "displib.inc"

MB_H            equ     13
SQ_W            equ     24              ; the 2D board: squares 24 x 21
SQ_H            equ     21
B2_X            equ     8
B2_Y            equ     15
ST_X            equ     206             ; the 2D status column
ST3_Y           equ     44              ; the 3D status: lines 14 to this
NOSQ            equ     $FF

ST_PLAY         equ     0               ; states
ST_PROMO        equ     1
ST_OVER         equ     2

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     ch_start
                fdb     ws_end-mod_end
mod_name        fcs     "Chess"

;----------------------------------------------------------------------
; Start
;----------------------------------------------------------------------
ch_start        jsr     UseSystemFont
                lda     #$C0
                sta     <dispBufferOn
                andcc   #$FE            ; (2026-12-23) the Display manager
                DM      DM_VSYNC        ;   draws the board and pieces: if it
                bcc     chs_dm          ;   can't be loaded (no room beside
                                        ;   Chess), say so and go back to the
                                        ;   deskTop. DM_VSYNC needs no video
                                        ;   driver: DM_MODES does, and failed
                                        ;   when only that did not fit
                leax    s_nomem1,pcr
                leay    s_nomem2,pcr
                lbsr    msg_box
                jmp     EnterDeskTop
chs_dm
                leax    ws_start,pcr
                ldd     #ws_ui_end-ws_start
chs_clr         clr     ,x+
                subd    #1
                bne     chs_clr
                lda     #2
                sta     level,pcr       ; Medium
                leax    ch_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu
                leax    ch_click,pcr
                stx     otherPressVec
                leax    ch_key,pcr
                stx     keyVector
                leax    redraw_all,pcr  ; (2026-12-27: after a desk accessory)
                stx     recoverVector
                lbsr    new_game
                jmp     MainLoop

;----------------------------------------------------------------------
; Menus
;----------------------------------------------------------------------
ch_menu         fcb     0,12
                fdb     0,110
                fcb     HORIZONTAL|4
                fdb     mt_tiger
                fcb     SUB_MENU
                fdb     m_tiger
                fdb     mt_game
                fcb     SUB_MENU
                fdb     m_game
                fdb     mt_view
                fcb     SUB_MENU
                fdb     m_view
                fdb     mt_level
                fcb     SUB_MENU
                fdb     m_level

m_tiger         fcb     12,34
                fdb     0,80
                fcb     VERTICAL|2
                fdb     mi_about
                fcb     MENU_ACTION
                fdb     act_about
                fdb     mi_help
                fcb     MENU_ACTION
                fdb     act_help

m_game          fcb     12,78
                fdb     14,88
                fcb     VERTICAL|6
                fdb     mi_new
                fcb     MENU_ACTION
                fdb     act_new
                fdb     mi_back
                fcb     MENU_ACTION
                fdb     act_back
                fdb     mi_white
                fcb     MENU_ACTION
                fdb     act_white
                fdb     mi_black
                fcb     MENU_ACTION
                fdb     act_black
                fdb     mi_two
                fcb     MENU_ACTION
                fdb     act_two
                fdb     mi_quit
                fcb     MENU_ACTION
                fdb     act_quit

m_view          fcb     12,45
                fdb     42,112
                fcb     VERTICAL|3
                fdb     mi_2d
                fcb     MENU_ACTION
                fdb     act_2d
                fdb     mi_3d
                fcb     MENU_ACTION
                fdb     act_3d
                fdb     mi_col
                fcb     MENU_ACTION
                fdb     act_col

m_level         fcb     12,45
                fdb     70,120
                fcb     VERTICAL|3
                fdb     mi_easy
                fcb     MENU_ACTION
                fdb     act_easy
                fdb     mi_med
                fcb     MENU_ACTION
                fdb     act_med
                fdb     mi_hard
                fcb     MENU_ACTION
                fdb     act_hard

mt_tiger        fcb     127,0           ; TIGER's logo glyph ($7F)
mt_game         fcn     "game"
mt_view         fcn     "view"
mt_level        fcn     "level"
mi_about        fcn     "About Chess"
mi_help         fcn     "How to Play"
mi_new          fcn     "New Game"
mi_back         fcn     "Take Back"
mi_white        fcn     "Play White"
mi_black        fcn     "Play Black"
mi_two          fcn     "Two Players"
mi_quit         fcn     "Quit"
mi_2d           fcn     "2D Board"
mi_3d           fcn     "3D Board"
mi_col          fcn     "Colour"
mi_easy         fcn     "Easy"
mi_med          fcn     "Medium"
mi_hard         fcn     "Hard"

act_about       leax    s_about1,pcr
                leay    s_about2,pcr
                bra     act_box
act_help        leax    s_help1,pcr
                leay    s_help2,pcr
act_box         pshs    x,y
                jsr     GotoFirstMenu
                puls    x,y
; a box with the lines at X and Y, and OK
msg_box         stx     <r5
                sty     <r6
                leax    dlg_two,pcr
                stx     <r0
                jmp     DoDlgBox

act_new         jsr     GotoFirstMenu
                lbra    new_game
act_back        jsr     GotoFirstMenu
                lbra    take_back
act_white       clra
                bra     act_side
act_black       lda     #8
act_side        sta     human,pcr
                clr     two_pl,pcr
                jsr     GotoFirstMenu
                lbra    new_game
act_two         lda     #1
                sta     two_pl,pcr
                clr     human,pcr
                jsr     GotoFirstMenu
                lbra    new_game
act_quit        jsr     GotoFirstMenu
                jmp     EnterDeskTop
act_2d          clra
                bra     act_view
act_3d          lda     #1
act_view        pshs    a
                jsr     GotoFirstMenu
                puls    a
                lbra    set_view
act_col         jsr     GotoFirstMenu
                leax    s_col1,pcr      ; no GIME: a Color Computer 2
                leay    s_col2,pcr
                lda     platCaps
                bita    #PC_GIME_VIDEO
                beq     msg_box
                leax    s_col3,pcr      ; a Color Computer 3: still to come
                leay    s_col4,pcr
                bra     msg_box
act_easy        lda     #1
                bra     act_lev
act_med         lda     #2
                bra     act_lev
act_hard        lda     #3
act_lev         pshs    a
                jsr     GotoFirstMenu
                puls    a
                lbra    set_level

s_nomem1        fcn     "Not enough memory to draw"
s_nomem2        fcn     "the board on this machine."
dlg_two         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,24,r5
                fcb     DBVARSTR,12,40,r6
                fcb     OK,2,72
                fcb     0

;----------------------------------------------------------------------
; Keys
;----------------------------------------------------------------------
ch_key          lda     keyData
                cmpa    #'a'
                blo     ky_up
                cmpa    #'z'
                bhi     ky_up
                suba    #32
ky_up           cmpa    #'N'
                lbeq    new_game
                cmpa    #'U'
                lbeq    take_back
                cmpa    #'Q'
                beq     ky_quit
                cmpa    #'V'
                beq     ky_view
                cmpa    #'1'
                blo     ky_esc
                cmpa    #'3'
                bhi     ky_esc
                suba    #'0'
                lbra    set_level
ky_quit         jmp     EnterDeskTop
ky_view         lda     view,pcr
                eora    #1
                lbra    set_view
ky_esc          cmpa    #$1B
                bne     ky_x
                lda     state,pcr
                cmpa    #ST_PROMO
                bne     ky_e2
                clr     state,pcr       ; the promotion box closed
                lbra    redraw_all
ky_e2           lda     sel,pcr
                cmpa    #NOSQ
                beq     ky_x
                lda     #NOSQ
                sta     sel,pcr
                lbra    draw_board
ky_x            rts

;----------------------------------------------------------------------
; Settings
;----------------------------------------------------------------------
set_view        anda    #1
                cmpa    view,pcr
                beq     sv_x
                sta     view,pcr
                lbra    redraw_all
sv_x            rts

set_level       sta     level,pcr
                lbra    draw_status

;----------------------------------------------------------------------
; The game
;----------------------------------------------------------------------
new_game        lbsr    ce_newgame
                lda     #NOSQ
                sta     sel,pcr
                clr     state,pcr
                clr     thinking,pcr
                clr     flip,pcr        ; Black's view when you play Black
                tst     two_pl,pcr
                bne     ng_draw
                lda     human,pcr
                beq     ng_draw
                lda     #1
                sta     flip,pcr
ng_draw         lbsr    redraw_all
                lbra    maybe_cpu

; after any move: the board, the status, the end, the computer's turn
after_move      lda     #NOSQ
                sta     sel,pcr
                lbsr    draw_board
                lbsr    ce_state
                sta     gstate,pcr
                lbsr    draw_status
                lda     gstate,pcr
                cmpa    #2
                blo     maybe_cpu
                lda     #ST_OVER        ; the end: say so
                sta     state,pcr
                lda     gstate,pcr
                cmpa    #2
                bne     am_draw
                leax    s_mate,pcr      ; the side to move is mated
                leay    s_bwins,pcr
                lda     ce_side,pcr
                beq     am_box          ; White mated: Black wins
                leay    s_wwins,pcr
                bra     am_box
am_draw         leax    s_stale,pcr
                cmpa    #3
                beq     am_d2
                leax    s_limit,pcr
am_d2           leay    s_drawn,pcr
am_box          lbra    msg_box

; the computer's move, if it is its turn
maybe_cpu       tst     two_pl,pcr
                bne     mc_x
                lda     state,pcr
                cmpa    #ST_OVER
                beq     mc_x
                lda     ce_side,pcr
                cmpa    human,pcr
                beq     mc_x
                lda     #1
                sta     thinking,pcr
                lbsr    draw_status
                lda     level,pcr
                lbsr    ce_think
                clr     thinking,pcr
                cmpd    #0
                beq     mc_x
                lbsr    ce_play
                lbra    after_move
mc_x            rts

take_back       lda     state,pcr
                cmpa    #ST_PROMO
                beq     tb_x
                lbsr    ce_back
                bcs     tb_x
                tst     two_pl,pcr      ; vs the computer: back to your turn
                bne     tb_done
                lda     ce_side,pcr
                cmpa    human,pcr
                beq     tb_done
                lbsr    ce_back
tb_done         clr     state,pcr
                lda     #NOSQ
                sta     sel,pcr
                lbsr    draw_board
                lbsr    ce_state
                sta     gstate,pcr
                lbsr    draw_status
                lbra    maybe_cpu       ; (Black at the start: it moves again)
tb_x            rts

;----------------------------------------------------------------------
; Clicks
;----------------------------------------------------------------------
ch_click        tst     <mouseData
                lbmi     kl_x            ; a release
                tst     thinking,pcr
                lbne     kl_x
                lda     state,pcr
                cmpa    #ST_PROMO
                lbeq    promo_click
                cmpa    #ST_OVER
                beq     kl_x
                tst     two_pl,pcr      ; not your turn
                bne     kl_turn
                lda     ce_side,pcr
                cmpa    human,pcr
                bne     kl_x
kl_turn         lbsr    hit_square      ; B = the square, or carry
                bcs     kl_x
                lda     sel,pcr
                cmpa    #NOSQ
                beq     kl_pick
                cmpb    sel,pcr         ; the same square: let go
                beq     kl_drop
                stb     to_sq,pcr       ; a move from sel to B?
                leax    ce_board,pcr
                lda     sel,pcr
                lda     a,x
                anda    #7
                cmpa    #1
                bne     kl_try
                tfr     b,a             ; a pawn to the last rank: which?
                anda    #$70
                beq     kl_pro
                cmpa    #$70
                bne     kl_try
kl_pro          lbra    promo_open
kl_try          lda     sel,pcr
                ldb     to_sq,pcr
                lbsr    ce_try
                lbcc    after_move
                ldb     to_sq,pcr       ; not legal: another piece of ours?
kl_pick         leax    ce_board,pcr
                lda     b,x
                beq     kl_x
                eora    ce_side,pcr
                bita    #8
                bne     kl_x
                stb     sel,pcr
                lbra    draw_board
kl_drop         lda     #NOSQ
                sta     sel,pcr
                lbra    draw_board
kl_x            rts

; the square under the pointer -> B (carry set: none)
hit_square      tst     view,pcr
                lbne    hit3
                ldd     <mouseXPos      ; 2D
                subd    #B2_X
                bcs     hs_no
                cmpd    #8*SQ_W
                bhs     hs_no
                clra                    ; B = x in the board: the column
hs_c            cmpb    #SQ_W
                blo     hs_cd
                subb    #SQ_W
                inca
                bra     hs_c
hs_cd           sta     t_f,pcr
                lda     <mouseYPos
                suba    #B2_Y
                bcs     hs_no
                cmpa    #8*SQ_H
                bhs     hs_no
                clrb
hs_r            cmpa    #SQ_H
                blo     hs_rd
                suba    #SQ_H
                incb
                bra     hs_r
hs_rd           lda     #7
                pshs    b
                suba    ,s+             ; the row from the top: rank 7 - it
                ldb     t_f,pcr
                lbsr    disp_sq
                andcc   #~1
                rts
hs_no           orcc    #1
                rts

; 3D: the rank by the line, the file by the line's ends
hit3            lda     <mouseYPos
                cmpa    #B3_TOP
                blo     hs_no
                cmpa    #B3_BOT
                bhi     hs_no
                leax    b3_ry,pcr
                clrb
h3_r            cmpa    1,x             ; at or below the rank's far line
                bhs     h3_rk
                leax    1,x
                incb
                cmpb    #7
                blo     h3_r
h3_rk           stb     t_k,pcr
                suba    #B3_TOP         ; the line's ends
                ldb     #2
                mul
                leax    b3_line,pcr
                leax    d,x
                ldd     ,x
                sta     t_left,pcr
                stb     t_wid,pcr
                ldd     <mouseXPos
                tsta
                bne     hs_no
                cmpb    t_left,pcr
                blo     hs_no
                lda     #1              ; the file: the first edge past x
h3_f            pshs    a,b
                lbsr    edge3           ; B = the edge f's x
                cmpb    1,s
                puls    a,b
                bhi     h3_fd
                inca
                cmpa    #8
                bls     h3_f
                bra     hs_no
h3_fd           deca
                tfr     a,b
                lda     t_k,pcr
                lbsr    disp_sq
                andcc   #~1
                rts

; A = the display rank (0 the near), B = the display file -> B = the
; square (turned round when flip)
disp_sq         tst     flip,pcr
                beq     ds_n
                eora    #7
                eorb    #7
ds_n            lsla
                lsla
                lsla
                lsla
                pshs    a
                orb     ,s+
                rts

; B = the square -> A = the display rank, B = the display file
sq_disp         tfr     b,a
                lsra
                lsra
                lsra
                lsra
                andb    #7
                tst     flip,pcr
                beq     sd_x
                eora    #7
                eorb    #7
sd_x            rts

; edge3: A = a file edge 0-8 -> B = its x on the line t_left, t_wid
edge3           pshs    a
                ldb     t_wid,pcr
                mul
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                addb    t_left,pcr
                puls    a,pc

;----------------------------------------------------------------------
; Promotion: a box of the four pieces
;----------------------------------------------------------------------
PR_X            equ     80
PR_Y            equ     82
promo_open      jsr     TempHideMouse
                lda     #ST_PROMO
                sta     state,pcr
                clra                    ; the box
                jsr     SetPattern
                lda     #PR_Y-3
                sta     <r2L
                lda     #PR_Y+SQ_H+2
                sta     <r2H
                ldd     #PR_X-4
                std     <r3
                ldd     #PR_X+4*SQ_W+3
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                clr     t_f,pcr         ; the pieces: Q R B N
po_l            ldb     t_f,pcr
                leax    pr_type,pcr
                lda     b,x
                ora     ce_side,pcr
                sta     pb_p,pcr
                clr     pb_s,pcr
                lda     #SQ_W
                mul
                addd    #PR_X+SQ_W/2
                std     pb_x,pcr
                lda     #PR_Y+SQ_H
                sta     pb_y,pcr
                lbsr    put_piece
                inc     t_f,pcr
                lda     t_f,pcr
                cmpa    #4
                blo     po_l
                rts

promo_click     ldd     <mouseXPos
                subd    #PR_X
                bcs     pc_x
                cmpd    #4*SQ_W
                bhs     pc_x
                lda     <mouseYPos
                cmpa    #PR_Y
                blo     pc_x
                cmpa    #PR_Y+SQ_H
                bhs     pc_x
                clra
pc_c            cmpb    #SQ_W
                blo     pc_cd
                subb    #SQ_W
                inca
                bra     pc_c
pc_cd           leax    pr_bits,pcr
                ldb     a,x
                orb     to_sq,pcr
                clr     state,pcr
                lda     sel,pcr
                lbsr    ce_try
                bcs     pc_bad
                lbsr    clear_board     ; (the box gone)
                lbra    after_move
pc_bad          lbra    redraw_all
pc_x            rts
pr_type         fcb     5,4,3,2
pr_bits         fcb     $00,$08,$80,$88

;----------------------------------------------------------------------
; Drawing
;----------------------------------------------------------------------
redraw_all      jsr     TempHideMouse   ; (the pointer's save-under would
                jsr     UseSystemFont   ;   put old dots back over new ones)
                clra                    ; the whole screen white (the
                jsr     SetPattern      ;   deskTop's menu bar too)
                clr     <r2L
                lda     scrHeight
                deca
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jsr     Rectangle
                lda     #1              ; the menu bar's line
                jsr     SetPattern
                lda     #MB_H-1
                sta     <r2L
                sta     <r2H
                jsr     Rectangle
                jsr     ReDoMenu
                lbsr    clear_board
                tst     view,pcr
                bne     ra_3
                lbsr    draw_coords
ra_3            lbsr    draw_board
                lbsr    ce_state
                sta     gstate,pcr
                lbra    draw_status

; forget what the 2D board shows: every square drawn next time
clear_board     leax    shadow,pcr
                ldb     #64
                lda     #$FF
cb_l            sta     ,x+
                decb
                bne     cb_l
                rts

draw_board      jsr     TempHideMouse
                tst     view,pcr
                lbne    draw3d
; 2D: each square whose piece or selection changed
                clr     t_k,pcr         ; the square, 0-63
db_l            lda     t_k,pcr
                tfr     a,b             ; the 0x88 square
                anda    #$38
                lsla
                andb    #7
                pshs    a
                orb     ,s+
                stb     t_sq,pcr
                leax    ce_board,pcr
                lda     b,x
                cmpb    sel,pcr
                bne     db_ns
                ora     #$80
db_ns           leax    shadow,pcr
                ldb     t_k,pcr
                cmpa    b,x
                beq     db_n
                sta     b,x
                lbsr    draw_sq2
db_n            inc     t_k,pcr
                lda     t_k,pcr
                cmpa    #64
                blo     db_l
                rts

; the 2D square t_sq
draw_sq2        ldb     t_sq,pcr
                lbsr    sq_disp         ; A = rank, B = file (on screen)
                sta     t_k2,pcr
                pshs    b
                lda     #SQ_W
                mul
                addd    #B2_X
                std     <r3             ; left
                addd    #SQ_W-1
                std     <r4
                lda     #7
                suba    t_k2,pcr
                ldb     #SQ_H
                mul
                addb    #B2_Y
                stb     <r2L            ; top
                addb    #SQ_H-1
                stb     <r2H
                puls    b
                addb    t_k2,pcr        ; dark when rank + file is even
                bitb    #1
                bne     dq_lt
                leax    pat_dark,pcr
                DM      DM_FILL
                bra     dq_pc
dq_lt           clra
                jsr     SetPattern
                jsr     Rectangle
dq_pc           ldb     t_sq,pcr        ; the chosen square: black under its
                cmpb    sel,pcr         ;   piece (an inverted dark square
                bne     dq_pc2          ;   would look the same)
                lda     #1
                jsr     SetPattern
                jsr     Rectangle
dq_pc2          ldb     t_sq,pcr        ; the piece
                leax    ce_board,pcr
                lda     b,x
                beq     dq_x
                sta     pb_p,pcr
                clr     pb_s,pcr
                ldd     <r3
                addd    #SQ_W/2
                std     pb_x,pcr
                lda     <r2H
                inca
                sta     pb_y,pcr
                lbra    put_piece
dq_x            rts

; the files' letters and ranks' numbers round the 2D board
draw_coords     clr     t_k,pcr
dc_l            lda     t_k,pcr         ; a file: under the board
                tst     flip,pcr
                beq     dc_f
                eora    #7
dc_f            adda    #'a'
                sta     t_txt,pcr
                clr     t_txt+1,pcr
                lda     t_k,pcr
                ldb     #SQ_W
                mul
                addd    #B2_X+9
                std     <r11
                lda     #B2_Y+8*SQ_H+7
                sta     <r1H
                leax    t_txt,pcr
                stx     <r0
                jsr     PutString
                lda     t_k,pcr         ; a rank: left of the board
                tst     flip,pcr
                bne     dc_r
                eora    #7
dc_r            adda    #'1'
                sta     t_txt,pcr
                ldd     #1
                std     <r11
                lda     t_k,pcr
                ldb     #SQ_H
                mul
                addb    #B2_Y+14
                stb     <r1H
                leax    t_txt,pcr
                stx     <r0
                jsr     PutString
                inc     t_k,pcr
                lda     t_k,pcr
                cmpa    #8
                blo     dc_l
                rts

; 3D: the whole board, far to near
draw3d          clra                    ; white from under the status
                jsr     SetPattern
                lda     #ST3_Y+1
                sta     <r2L
                lda     scrHeight
                deca
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jsr     Rectangle
                lda     #B3_TOP         ; the squares, a line at a time
                sta     t_y,pcr
d3_line         lda     t_y,pcr
                leax    b3_ry,pcr       ; this line's rank
                clrb
d3_rk           cmpa    1,x
                bhs     d3_rd
                leax    1,x
                incb
                cmpb    #7
                blo     d3_rk
d3_rd           stb     t_k,pcr
                suba    #B3_TOP
                ldb     #2
                mul
                leax    b3_line,pcr
                leax    d,x
                ldd     ,x
                sta     t_left,pcr
                stb     t_wid,pcr
                lda     t_y,pcr
                sta     <r2L
                sta     <r2H
                clr     t_f,pcr
d3_f            lda     t_f,pcr         ; dark squares: rank + file even
                adda    t_k,pcr
                bita    #1
                bne     d3_fn
                lda     t_f,pcr
                lbsr    edge3
                clra
                std     <r3
                lda     t_f,pcr
                inca
                lbsr    edge3
                clra
                subd    #1
                std     <r4
                leax    pat_dark,pcr
                DM      DM_FILL
d3_fn           inc     t_f,pcr
                lda     t_f,pcr
                cmpa    #8
                blo     d3_f
                lda     #1              ; the board's two sides
                jsr     SetPattern
                clra
                ldb     t_left,pcr
                std     <r3
                std     <r4
                jsr     Rectangle
                clra
                lda     #8
                lbsr    edge3
                clra
                std     <r3
                std     <r4
                jsr     Rectangle
                lda     t_y,pcr
                inca
                sta     t_y,pcr
                cmpa    #B3_BOT+1
                lblo    d3_line
                lda     sel,pcr         ; the chosen square, black
                cmpa    #NOSQ
                beq     d3_pcs
                ldb     sel,pcr
                lbsr    sq_disp
                sta     t_k,pcr
                stb     t_f,pcr
                leax    b3_ry,pcr
                lda     a,x
                sta     t_y,pcr         ; its near line
d3_sl           lda     t_y,pcr
                suba    #B3_TOP
                ldb     #2
                mul
                leax    b3_line,pcr
                leax    d,x
                ldd     ,x
                sta     t_left,pcr
                stb     t_wid,pcr
                lda     t_y,pcr
                sta     <r2L
                sta     <r2H
                lda     t_f,pcr
                lbsr    edge3
                clra
                std     <r3
                lda     t_f,pcr
                inca
                lbsr    edge3
                clra
                subd    #1
                std     <r4
                lda     #1              ; black (see draw_sq2)
                jsr     SetPattern
                jsr     Rectangle
                dec     t_y,pcr
                lda     t_k,pcr
                inca
                leax    b3_ry,pcr
                lda     a,x
                cmpa    t_y,pcr
                blo     d3_sl
d3_pcs          lda     #7              ; the pieces: the far rank first
                sta     t_k,pcr
d3_pk           clr     t_f,pcr
d3_pf           lda     t_k,pcr
                ldb     t_f,pcr
                lbsr    disp_sq
                leax    ce_board,pcr
                lda     b,x
                beq     d3_pn
                sta     pb_p,pcr
                leax    cp_size3,pcr
                ldb     t_k,pcr
                lda     b,x
                sta     pb_s,pcr
                lda     t_k,pcr         ; where it stands
                lsla
                lsla
                lsla
                adda    t_f,pcr
                lsla
                leax    b3_pos,pcr
                ldd     a,x
                sta     pb_x+1,pcr
                clr     pb_x,pcr
                stb     pb_y,pcr
                lbsr    put_piece
d3_pn           inc     t_f,pcr
                lda     t_f,pcr
                cmpa    #8
                blo     d3_pf
                dec     t_k,pcr
                bpl     d3_pk
                rts

; the piece pb_p in size pb_s, centred on pb_x, its base on pb_y: through
; its mask (a white halo round it), White's or Black's art
put_piece       lda     pb_p,pcr        ; the type (1-6), the colour off
                anda    #7
                pshs    a
                lda     pb_s,pcr
                ldb     #6
                mul
                addb    ,s+
                decb
                lslb
                leax    cp_tab,pcr
                ldd     b,x
                leax    cp_tab,pcr
                leax    d,x             ; X: width in bytes, height, rows
                ldd     ,x++
                sta     <r1L
                stb     <r1H
                pshs    a
                mul                     ; D = a bitmap's size
                tfr     x,u             ; U = the mask
                leax    d,x             ; X = White's
                tst     pb_p,pcr        ; (bit 3: Black; the type is 1-6)
                pshs    d
                ldb     pb_p,pcr
                bitb    #8
                puls    d
                beq     pp_w
                leax    d,x             ; Black's
pp_w            lda     ,s+             ; x = the middle - width * 4
                lsla
                lsla
                ldb     #0
                pshs    a
                ldd     pb_x,pcr
                subb    ,s+
                sbca    #0
                std     <r3
                lda     pb_y,pcr
                suba    <r1H
                sta     <r2L
                ldd     #0
                std     <r5
                ldb     #2
                DM      DM_BLIT
                rts

; the status: whose turn, check or the end, the last move, the level
draw_status     jsr     TempHideMouse
                jsr     UseSystemFont
                clra
                jsr     SetPattern
                lda     #MB_H
                sta     <r2L
                tst     view,pcr
                bne     ds_c3
                lda     scrHeight       ; 2D: the column on the right
                deca
                sta     <r2H
                ldd     #ST_X-2
                std     <r3
                bra     ds_c
ds_c3           lda     #ST3_Y          ; 3D: the lines over the board
                sta     <r2H
                ldd     #0
                std     <r3
ds_c            ldd     scrWidth
                subd    #1
                std     <r4
                jsr     Rectangle
                leax    s_white,pcr     ; 0: the side to move
                lda     ce_side,pcr
                beq     ds_0
                leax    s_black,pcr
ds_0            clra
                lbsr    st_put
                leax    s_tomove,pcr    ; 1: to move, or thinking
                tst     thinking,pcr
                beq     ds_1
                leax    s_thinks,pcr
ds_1            lda     gstate,pcr
                cmpa    #2
                blo     ds_1b
                leax    s_none,pcr
ds_1b           lda     #1
                lbsr    st_put
                lda     gstate,pcr      ; 2: check, checkmate, a draw
                lsla
                leax    s_st_tab,pcr
                ldd     a,x
                leax    s_st_tab,pcr
                leax    d,x
                lda     #2
                lbsr    st_put
                lbsr    last_text       ; 3: the last move
                leax    t_mv,pcr
                lda     #3
                lbsr    st_put
                leax    s_two,pcr       ; 4: the level, or two players
                tst     two_pl,pcr
                bne     ds_4
                lda     level,pcr
                deca
                lsla
                leax    s_lv_tab,pcr
                ldd     a,x
                leax    s_lv_tab,pcr
                leax    d,x
ds_4            lda     #4
; string X as status item A, at the view's place for it
st_put          stx     <r0
                tst     view,pcr
                beq     sp_2
                adda    #5
sp_2            ldb     #3
                mul
                leax    st_pos,pcr
                leax    d,x
                ldd     ,x
                std     <r11
                lda     2,x
                sta     <r1H
                jmp     PutString
st_pos          fdb     ST_X            ; 2D: a column
                fcb     26
                fdb     ST_X
                fcb     36
                fdb     ST_X
                fcb     52
                fdb     ST_X
                fcb     70
                fdb     ST_X
                fcb     90
                fdb     8               ; 3D: two lines on top
                fcb     25
                fdb     46
                fcb     25
                fdb     112
                fcb     25
                fdb     8
                fcb     38
                fdb     196
                fcb     25

; the last move as text in t_mv ("e2-e4", "e7-e8=Q"; "" none)
last_text       leay    t_mv,pcr
                clr     ,y
                tst     ce_gply,pcr
                beq     lt_x
                ldx     ce_hp,pcr
                ldb     -CE_UNDO,x      ; from
                bsr     lt_sq
                lda     #'-'
                ldb     -CE_UNDO+2,x    ; a capture: "x"
                beq     lt_dash
                lda     #'x'
lt_dash         sta     ,y+
                ldb     -CE_UNDO+1,x    ; to
                bsr     lt_sq
                lda     -CE_UNDO+7,x    ; a pawn to the last rank: "=Q"
                anda    #7
                cmpa    #1
                bne     lt_end
                lda     -CE_UNDO+1,x
                anda    #$70
                beq     lt_pro
                cmpa    #$70
                bne     lt_end
lt_pro          lda     #'='
                sta     ,y+
                ldb     -CE_UNDO+1,x
                andb    #$88
                lda     #'Q'
                tstb
                beq     lt_p
                lda     #'R'
                cmpb    #$08
                beq     lt_p
                lda     #'B'
                cmpb    #$80
                beq     lt_p
                lda     #'N'
lt_p            sta     ,y+
lt_end          clr     ,y
lt_x            rts
lt_sq           tfr     b,a
                anda    #7
                adda    #'a'
                sta     ,y+
                tfr     b,a
                lsra
                lsra
                lsra
                lsra
                anda    #7
                adda    #'1'
                sta     ,y+
                rts

;----------------------------------------------------------------------
; Text and patterns
;----------------------------------------------------------------------
pat_dark        fcb     $CC,$CC,$33,$33,$CC,$CC,$33,$33

s_white         fcn     "White"
s_black         fcn     "Black"
s_tomove        fcn     "to move"
s_thinks        fcn     "thinks..."
s_none          fcb     0
s_st_tab        fdb     s_none-s_st_tab,s_check-s_st_tab,s_mated-s_st_tab
                fdb     s_stale2-s_st_tab,s_draw2-s_st_tab
s_check         fcn     "Check!"
s_mated         fcn     "Checkmate"
s_stale2        fcn     "Stalemate"
s_draw2         fcn     "Draw"
s_lv_tab        fdb     s_easy-s_lv_tab,s_med-s_lv_tab,s_hard-s_lv_tab
s_easy          fcn     "Easy"
s_med           fcn     "Medium"
s_hard          fcn     "Hard"
s_two           fcn     "2 players"

s_about1        fcn     "Chess, in 2D or 3D"
s_about2        fcn     "For the Color Computer."
s_help1         fcn     "Click a piece, then its square."
s_help2         fcn     "U takes back, V turns the view."
s_col1          fcn     "Colour needs a"
s_col2          fcn     "Color Computer 3."
s_col3          fcn     "Colour comes with TIGER's"
s_col4          fcn     "Color Computer 3 screen."
s_mate          fcn     "Checkmate."
s_wwins         fcn     "White wins."
s_bwins         fcn     "Black wins."
s_stale         fcn     "Stalemate."
s_limit         fcn     "The move limit is reached."
s_drawn         fcn     "The game is a draw."

                include "chesseng.asm"
                include "chesspcs.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace (after the module)
;----------------------------------------------------------------------
ws_start        equ     mod_end
view            equ     ws_start        ; 0 2D, 1 3D
level           equ     view+1          ; 1-3: the search's depth
human           equ     level+1         ; your colour (0 / 8)
two_pl          equ     human+1
flip            equ     two_pl+1        ; Black at the bottom
sel             equ     flip+1          ; the chosen square, NOSQ none
to_sq           equ     sel+1
state           equ     to_sq+1
gstate          equ     state+1         ; ce_state's answer
thinking        equ     gstate+1
t_k             equ     thinking+1
t_k2            equ     t_k+1
t_f             equ     t_k2+1
t_sq            equ     t_f+1
t_y             equ     t_sq+1
t_left          equ     t_y+1
t_wid           equ     t_left+1
pb_p            equ     t_wid+1         ; put_piece: the piece, its size,
pb_s            equ     pb_p+1          ;   x (2), its base
pb_x            equ     pb_s+1
pb_y            equ     pb_x+2
t_txt           equ     pb_y+1          ; 2
t_mv            equ     t_txt+2         ; 10
shadow          equ     t_mv+10         ; 64: what each 2D square shows
ws_ui_end       equ     shadow+64
ce_ws           equ     ws_ui_end
ws_end          equ     ce_ws+CE_WS
