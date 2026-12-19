; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; solitaire.asm - Klondike Solitaire for TIGER
;
; Full-screen application, one black-and-white deck at the screen's full
; resolution (2026-12-19: no artifact colour; hearts and diamonds hollow,
; clubs and spades solid; the art from tools/solcards.py).
;   - Top row: Stock, Waste (fanned three with Draw 3), 4 Foundations
;   - Bottom: 7 Tableau columns (descending, alternating Red/Black); a tall
;     column closes up so it always fits the screen
;   - Click to select card/stack, click destination to move (or drag);
;     click a selected top card again to auto-move to Foundation.
;   - Won: the cards bounce off the foundations, one at a time, leaving
;     their trail; a click or key stops it.
;   - Menu: TIGER logo (About / How to Play), game (New / Draw 1 /
;     Draw 3 / Quit).
;   - Keys: N = New, Space/D = Draw, Esc = Deselect, Q = Quit.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"

SCR_W           equ     256
SCR_H           equ     192
MB_H            equ     13

CARD_W          equ     30              ; 30x38 px cards (byte-aligned cols)
CARD_H          equ     38
TOP_Y           equ     16
TAB_Y           equ     58
TAB_ROOM        equ     SCR_H-TAB_Y     ; rows a column may use
FD_STEP         equ     6               ; face-down vertical step
FD_TIGHT        equ     2               ; ... when the column is too tall
FU_STEP         equ     10              ; face-up vertical step (at most)
FAN_STEP        equ     16              ; Draw 3: the waste's fan
FLOOR           equ     SCR_H-CARD_H    ; the bounce: the card's top at the floor
GRAV            equ     24              ; gravity, 1/128 dot a tick a tick
MAX_COL_CARDS   equ     20

; Selection sources
SEL_NONE        equ     0
SEL_WASTE       equ     1
SEL_FOUND       equ     2
SEL_TAB         equ     3

; Suits: 0=Hearts, 1=Diamonds (Red), 2=Clubs, 3=Spades (Black)
; Card byte: 0..51 => suit = card/13, rank = card%13 (0=A..12=K)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     sol_start
                fdb     ws_end-mod_end
mod_name        fcs     "Solitaire"

;----------------------------------------------------------------------
; Startup & Main Entry
;----------------------------------------------------------------------
sol_start       jsr     UseSystemFont
                lda     #$C0
                sta     <dispBufferOn

                lbsr    ws_init
                lbsr    seed_rng

                ; Clear full screen & draw top menu bar divider line
                clra
                jsr     SetPattern
                clr     <r2L
                lda     #SCR_H-1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     Rectangle
                lda     #1
                jsr     SetPattern
                lda     #MB_H-1
                sta     <r2L
                sta     <r2H
                jsr     Rectangle

                lbsr    new_game

                leax    sol_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu

                leax    sol_click,pcr
                stx     otherPressVec
                leax    sol_key,pcr
                stx     keyVector

                jmp     MainLoop

ws_init         leax    ws_start,pcr
                ldd     #ws_end-ws_start
wsi_l           clr     ,x+
                subd    #1
                bne     wsi_l
                lda     #1
                sta     draw_cnt,pcr    ; default Draw 1
                rts

seed_rng        ldd     random
                eorb    seconds
                eora    minutes
                ora     #$01            ; ensure non-zero LFSR seed
                std     rng_state,pcr
                rts

;----------------------------------------------------------------------
; Menu Tables & Handlers
;----------------------------------------------------------------------
sol_menu        fcb     0,12
                fdb     0,70
                fcb     HORIZONTAL|2
                fdb     mt_tiger
                fcb     SUB_MENU
                fdb     m_tiger
                fdb     mt_game
                fcb     SUB_MENU
                fdb     m_game

m_tiger         fcb     12,34
                fdb     0,72
                fcb     VERTICAL|2
                fdb     mi_about
                fcb     MENU_ACTION
                fdb     act_about
                fdb     mi_help
                fcb     MENU_ACTION
                fdb     act_help

m_game          fcb     12,56
                fdb     16,68
                fcb     VERTICAL|4
                fdb     mi_new
                fcb     MENU_ACTION
                fdb     act_new
                fdb     mi_draw1
                fcb     MENU_ACTION
                fdb     act_draw1
                fdb     mi_draw3
                fcb     MENU_ACTION
                fdb     act_draw3
                fdb     mi_quit
                fcb     MENU_ACTION
                fdb     act_quit

mt_tiger        fcb     127,0           ; TIGER OS logo glyph ($7F)
mt_game         fcn     "game"
mi_about        fcn     "About Solitaire"
mi_help         fcn     "How to Play"
mi_new          fcn     "New Game"
mi_draw1        fcn     "Draw 1"
mi_draw3        fcn     "Draw 3"
mi_quit         fcn     "Quit"

act_about       jsr     GotoFirstMenu
                leax    s_about1,pcr
                stx     <r5
                leax    s_about2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_help        jsr     GotoFirstMenu
                leax    s_help1,pcr
                stx     <r5
                leax    s_help2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_new         jsr     GotoFirstMenu
                lbsr    new_game
                rts

act_draw1       jsr     GotoFirstMenu
                lda     #1
                sta     draw_cnt,pcr
                lbsr    draw_status
                rts

act_draw3       jsr     GotoFirstMenu
                lda     #3
                sta     draw_cnt,pcr
                lbsr    draw_status
                rts

act_quit        jsr     GotoFirstMenu
                lbsr    an_off
                jmp     EnterDeskTop

dlg_two         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,24,r5
                fcb     DBVARSTR,12,40,r6
                fcb     OK,2,72
                fcb     0

;----------------------------------------------------------------------
; PRNG (16-bit Galois LFSR) & New Game Shuffle/Deal
;----------------------------------------------------------------------
next_rnd        ldd     rng_state,pcr
                lsra
                rorb
                bcc     nr_nox
                eora    #$B4
nr_nox          std     rng_state,pcr
                rts

; Return B = random 0..A-1 (A > 0)
rnd_mod         pshs    a
                lbsr    next_rnd
rm_sub          cmpb    ,s
                blo     rm_ok
                subb    ,s
                bra     rm_sub
rm_ok           leas    1,s
                rts

new_game        lbsr    an_off
                clr     sel_src,pcr
                clr     dragging,pcr
                clr     win_shown,pcr
                clr     stock_cnt,pcr
                clr     waste_cnt,pcr
                leax    found_cnt,pcr
                clr     ,x+
                clr     ,x+
                clr     ,x+
                clr     ,x+
                lbsr    clear_playfield

                ; Fill deck 0..51
                leax    deck_buf,pcr
                clra
ng_fill         sta     a,x
                inca
                cmpa    #52
                blo     ng_fill

                ; Fisher-Yates shuffle: i = 51 down to 1
                lda     #51
ng_shuf         pshs    a
                inca                    ; 0..i
                lbsr    rnd_mod         ; B = j in 0..i
                puls    a
                leax    deck_buf,pcr
                pshs    a,b
                lda     a,x             ; deck[i]
                ldb     1,s             ; j
                ldb     b,x             ; deck[j]
                sta     tmp_a,pcr
                lda     ,s              ; i
                stb     a,x             ; deck[i] = deck[j]
                ldb     1,s             ; j
                lda     tmp_a,pcr
                sta     b,x             ; deck[j] = old deck[i]
                puls    a,b
                deca
                bne     ng_shuf

                ; Deal 7 tableau columns: col c gets c+1 cards, top face-up
                leax    deck_buf,pcr
                stx     tmp_ptr,pcr
                clra                    ; col = 0..6
ng_col          sta     tmp_col,pcr
                leay    tab_cards,pcr
                ldb     #MAX_COL_CARDS
                mul                     ; D = col * 20
                leay    d,y             ; Y = &tab_cards[col][0]
                lda     tmp_col,pcr
                inca                    ; cnt = col + 1
                leax    tab_cnt,pcr
                ldb     tmp_col,pcr
                sta     b,x
                deca
                leax    tab_up,pcr
                sta     b,x             ; tab_up[col] = col (only top card face-up)
                inca
                ldx     tmp_ptr,pcr
ng_deal         ldb     ,x+
                stb     ,y+
                deca
                bne     ng_deal
                stx     tmp_ptr,pcr
                lda     tmp_col,pcr
                inca
                cmpa    #7
                blo     ng_col

                ; Remaining 24 cards -> stock_buf (index 0..23)
                leay    stock_buf,pcr
                lda     #24
                sta     stock_cnt,pcr
ng_stk          ldb     ,x+
                stb     ,y+
                deca
                bne     ng_stk

                lbra    draw_board

;----------------------------------------------------------------------
; Card Helpers: A = card (0..51) -> A = suit (0..3), B = rank (0..12)
;----------------------------------------------------------------------
card_split      clrb
cs_loop         cmpa    #13
                blo     cs_done
                suba    #13
                incb
                bra     cs_loop
cs_done         exg     a,b             ; A = suit, B = rank
                rts

; Return Carry set if Red (suit 0 or 1), clear if Black (suit 2 or 3)
card_is_red     cmpa    #2
                blo     cir_yes
                andcc   #~1
                rts
cir_yes         orcc    #1
                rts

;----------------------------------------------------------------------
; Keyboard Handler
;----------------------------------------------------------------------
sol_key         tst     an_on,pcr       ; (the bounce: any key stops it)
                lbne    an_stop
                lda     keyData
                cmpa    #'a'
                blo     sk_up
                cmpa    #'z'
                bhi     sk_up
                suba    #32
sk_up           cmpa    #'N'
                lbeq    new_game
                cmpa    #' '
                lbeq    do_draw
                cmpa    #'D'
                lbeq    do_draw
                cmpa    #'Q'
                lbeq    act_quit
                cmpa    #$1B
                beq     sk_esc
                rts
sk_esc          tst     sel_src,pcr
                beq     sk_x
                lbsr    clear_sel_redraw
sk_x            rts

;----------------------------------------------------------------------
; Mouse Click & Drag Handler
;----------------------------------------------------------------------
sol_click       tst     <mouseData
                lbmi    sol_release     ; button released -> check drag drop
                tst     an_on,pcr       ; (the bounce: a click stops it)
                lbne    an_stop

                clr     dragging,pcr
                lda     <mouseYPos
                cmpa    #TOP_Y
                lblo    sk_x

                ; Map mouseXPos to column 0..6
                ldd     <mouseXPos
                lbsr    hit_col         ; returns B = 0..6, Carry clear if hit
                lbcs    sc_desel

                lda     <mouseYPos
                cmpa    #TOP_Y+CARD_H
                lbls    sc_toprow
                cmpa    #TAB_Y
                lbhs    sc_tableau

sc_desel        tst     sel_src,pcr
                beq     sc_x
                lbra    clear_sel_redraw
sc_x            rts

; Button released: if dragging, drop onto target (or keep selected if same pile)
sol_release     tst     dragging,pcr
                beq     sc_x
                clr     dragging,pcr
                tst     sel_src,pcr
                beq     sc_x

                lda     <mouseYPos
                cmpa    #TOP_Y
                lblo    sr_cancel
                ldd     <mouseXPos
                lbsr    hit_col
                lbcs    sr_cancel

                lda     <mouseYPos
                cmpa    #TOP_Y+CARD_H
                lbls    sr_toprow
                cmpa    #TAB_Y
                bhs     sr_tab
                lbra    sr_cancel

sr_toprow       lbsr    waste_col       ; (col 2: the fan's top card)
                cmpb    #1
                bne     sr_chk_f
                lda     sel_src,pcr
                cmpa    #SEL_WASTE
                beq     sc_x            ; released on Waste itself -> keep selected
                bra     sr_cancel
sr_chk_f        cmpb    #3
                blo     sr_cancel
                subb    #3              ; B = foundation 0..3
                lda     sel_src,pcr
                cmpa    #SEL_FOUND
                bne     sr_drop_f
                cmpb    sel_col,pcr
                beq     sc_x            ; released on same foundation -> keep selected
                bra     sr_cancel
sr_drop_f       stb     tmp_col,pcr
                lbsr    get_sel_single
                bcs     sr_cancel
                ldb     tmp_col,pcr
                lbsr    can_to_found
                bcs     sr_cancel
                lbsr    remove_sel_one
                ldb     tmp_col,pcr
                leax    found_top,pcr
                sta     b,x
                leax    found_cnt,pcr
                inc     b,x
                lbsr    redraw_src_and_clear
                ldb     tmp_col,pcr
                lbsr    draw_found_b
                lbsr    draw_status
                lbra    check_win

sr_tab          ; Released on tableau col B
                lda     sel_src,pcr
                cmpa    #SEL_TAB
                bne     sr_drop_t
                cmpb    sel_col,pcr
                lbeq    sc_x            ; released on same column -> keep selected
sr_drop_t       stb     tmp_col,pcr
                lbsr    get_sel_lead
                ldb     tmp_col,pcr
                lbsr    can_to_tab
                bcs     sr_cancel
                lbsr    move_sel_to_tab
                lbsr    redraw_src_and_clear
                ldb     tmp_col,pcr
                lbra    draw_tab_col

sr_cancel       lbra    clear_sel_redraw

; Top row click: B = col (0=Stock, 1=Waste, 3..6=Foundations)
sc_toprow       cmpb    #0
                beq     do_draw
                lbsr    waste_col       ; (col 2: the fan's top card)
                cmpb    #1
                lbeq    click_waste
                cmpb    #3
                lblo    sc_desel
                subb    #3              ; B = foundation 0..3
                lbra    click_found

; Top row col B: col 2 is the waste's when its fan reaches it (B = 1 then)
waste_col       cmpb    #2
                bne     wc_x
                pshs    b
                lbsr    waste_show
                puls    b
                cmpa    #3
                bne     wc_x
                ldb     #1
wc_x            rts

; A = how many waste cards are shown: 1 (Draw 1), up to 3 (Draw 3)
waste_show      lda     waste_cnt,pcr
                ldb     draw_cnt,pcr
                cmpb    #1
                beq     ws_one
                cmpa    #3
                bls     ws_x
                lda     #3
ws_x            rts
ws_one          tsta
                beq     ws_x
                lda     #1
                rts

; Map D = X to col 0..6 (col_x[i] .. col_x[i]+CARD_W-1)
hit_col         std     tmp_x,pcr
                leax    col_x_tab,pcr
                clrb
hc_l            pshs    b
                ldb     b,x
                clra                    ; D = col_x[col]
                cmpd    tmp_x,pcr
                bhi     hc_next
                addd    #CARD_W-1
                cmpd    tmp_x,pcr
                blo     hc_next
                puls    b
                andcc   #~1
                rts
hc_next         puls    b
                incb
                cmpb    #7
                blo     hc_l
                orcc    #1
                rts

;----------------------------------------------------------------------
; Stock / Waste Actions
;----------------------------------------------------------------------
do_draw         tst     sel_src,pcr
                beq     dd_go
                lbsr    clear_sel_redraw
dd_go           lda     stock_cnt,pcr
                beq     dd_recycle
                ldb     draw_cnt,pcr
dd_lp           lda     stock_cnt,pcr
                beq     dd_done
                deca
                sta     stock_cnt,pcr
                leax    stock_buf,pcr
                lda     a,x             ; pop top of stock
                leay    waste_buf,pcr
                pshs    b
                ldb     waste_cnt,pcr
                sta     b,y
                inc     waste_cnt,pcr
                puls    b
                decb
                bne     dd_lp
dd_done         jsr     TempHideMouse
                lbsr    draw_stock
                lbra    draw_waste

dd_recycle      lda     waste_cnt,pcr
                beq     dd_done
                ; Move waste back to stock in reverse so first drawn is on top again
                leax    waste_buf,pcr
                leay    stock_buf,pcr
                ldb     waste_cnt,pcr
                stb     stock_cnt,pcr
                clr     waste_cnt,pcr
ddr_lp          decb
                lda     b,x
                sta     ,y+
                tstb
                bne     ddr_lp
                bra     dd_done

click_waste     lda     waste_cnt,pcr
                lbeq    sc_desel
                lda     sel_src,pcr
                cmpa    #SEL_WASTE
                beq     cw_auto
                tst     sel_src,pcr
                beq     cw_sel
                lbsr    clear_sel_redraw
cw_sel          lda     #SEL_WASTE
                sta     sel_src,pcr
                lda     #1
                sta     dragging,pcr
                jsr     TempHideMouse
                lbra    draw_waste
cw_auto         ; Second click on Waste: try auto-move to Foundation
                ldb     waste_cnt,pcr
                decb
                leax    waste_buf,pcr
                lda     b,x             ; A = top waste card
                lbsr    try_auto_found  ; B = dest foundation if Carry clear
                bcs     cw_fail
                dec     waste_cnt,pcr
                clr     sel_src,pcr
                pshs    b
                jsr     TempHideMouse
                lbsr    draw_waste
                puls    b
                lbsr    draw_found_b
                lbsr    draw_status
                lbra    check_win
cw_fail         lbra    clear_sel_redraw

;----------------------------------------------------------------------
; Foundation Click
;----------------------------------------------------------------------
click_found     stb     tmp_col,pcr     ; B = foundation index 0..3
                lda     sel_src,pcr
                beq     cf_sel
                cmpa    #SEL_FOUND
                beq     cf_sel          ; can't move foundation to foundation

                ; Get selected single card (must be Waste or top of Tableau)
                lbsr    get_sel_single  ; A = card, Carry set if not single
                bcs     cf_desel
                ldb     tmp_col,pcr
                lbsr    can_to_found    ; Carry clear if legal
                bcs     cf_desel

                ; Move to foundation B
                lbsr    remove_sel_one
                ldb     tmp_col,pcr
                leax    found_top,pcr
                sta     b,x
                leax    found_cnt,pcr
                inc     b,x
                lbsr    redraw_src_and_clear
                ldb     tmp_col,pcr
                lbsr    draw_found_b
                lbsr    draw_status
                lbra    check_win

cf_sel          leax    found_cnt,pcr
                lda     b,x
                beq     cf_desel
                tst     sel_src,pcr
                beq     cf_s2
                pshs    b
                lbsr    clear_sel_redraw
                puls    b
cf_s2           lda     #SEL_FOUND
                sta     sel_src,pcr
                stb     sel_col,pcr
                lda     #1
                sta     dragging,pcr
                jsr     TempHideMouse
                lbra    draw_found_b
cf_desel        lbra    clear_sel_redraw

;----------------------------------------------------------------------
; Tableau Click: B = col (0..6)
;----------------------------------------------------------------------
sc_tableau      stb     tmp_col,pcr
                lda     sel_src,pcr
                bne     st_move

                ; Nothing selected: select clicked face-up card in column B
                leax    tab_cnt,pcr
                lda     b,x
                beq     st_x            ; empty column
                lbsr    find_tab_hit    ; A = card index, Carry set if face-down/miss
                bcs     st_x
                sta     sel_idx,pcr
                lda     #SEL_TAB
                sta     sel_src,pcr
                ldb     tmp_col,pcr
                sta     tmp_a,pcr
                stb     sel_col,pcr
                lda     #1
                sta     dragging,pcr
                jsr     TempHideMouse
                lbra    draw_tab_col
st_x            rts

st_move         ; If clicking same tableau column & same top card, try auto-found
                cmpa    #SEL_TAB
                bne     stm_try
                lda     sel_col,pcr
                cmpa    tmp_col,pcr
                bne     stm_try
                leax    tab_cnt,pcr
                ldb     tmp_col,pcr
                lda     b,x
                deca
                cmpa    sel_idx,pcr
                bne     stm_desel
                ; Auto-move top card to foundation
                lbsr    get_sel_single
                bcs     stm_desel
                lbsr    try_auto_found  ; B = dest foundation if Carry clear
                bcs     stm_desel
                pshs    b
                lbsr    remove_sel_one
                lbsr    redraw_src_and_clear
                puls    b
                lbsr    draw_found_b
                lbsr    draw_status
                lbra    check_win

stm_try         ; Try moving selected card/stack to tableau tmp_col
                lbsr    get_sel_lead    ; A = lead card of selection
                ldb     tmp_col,pcr
                lbsr    can_to_tab      ; Carry clear if legal
                bcs     stm_desel
                lbsr    move_sel_to_tab
                lbsr    redraw_src_and_clear
                ldb     tmp_col,pcr
                lbra    draw_tab_col

stm_desel       lbra    clear_sel_redraw

; Find which card in tableau column B was clicked at <mouseYPos
; Returns A = card index, Carry clear if face-up card hit
find_tab_hit    pshs    b
                lbsr    col_layout      ; tmp_fds, tmp_step for col B
                leax    tab_cnt,pcr
                lda     ,s              ; col
                ldb     a,x             ; cnt
                stb     tmp_cnt,pcr
                leax    tab_up,pcr
                lda     a,x
                sta     tmp_up,pcr
                ; Compute Y of each card 0..cnt-1 and check from bottom up
                lda     #TAB_Y
                sta     tmp_y,pcr
                clrb                    ; idx = 0
                leax    tab_ys,pcr
fth_y           sta     b,x
                cmpb    tmp_up,pcr
                blo     fth_fd
                adda    tmp_step,pcr
                bra     fth_ny
fth_fd          adda    tmp_fds,pcr
fth_ny          incb
                cmpb    tmp_cnt,pcr
                blo     fth_y
                ; Search from cnt-1 down to tmp_up
                ldb     tmp_cnt,pcr
                decb
fth_chk         cmpb    tmp_up,pcr
                blo     fth_miss
                lda     b,x             ; card top Y
                cmpa    <mouseYPos
                bhi     fth_prev
                pshs    a
                lda     #CARD_H-1
                adda    ,s+
                cmpa    <mouseYPos
                blo     fth_prev
                tfr     b,a
                puls    b
                andcc   #~1
                rts
fth_prev        decb
                bpl     fth_chk
fth_miss        puls    b
                orcc    #1
                rts

;----------------------------------------------------------------------
; Move & Legality Helpers
;----------------------------------------------------------------------
; Return A = lead card of current selection
get_sel_lead    lda     sel_src,pcr
                cmpa    #SEL_WASTE
                beq     gsl_w
                cmpa    #SEL_FOUND
                beq     gsl_f
                ; SEL_TAB
                lda     sel_col,pcr
                ldb     #MAX_COL_CARDS
                mul
                leax    tab_cards,pcr
                leax    d,x
                ldb     sel_idx,pcr
                lda     b,x
                rts
gsl_w           ldb     waste_cnt,pcr
                decb
                leax    waste_buf,pcr
                lda     b,x
                rts
gsl_f           ldb     sel_col,pcr
                leax    found_top,pcr
                lda     b,x
                rts

; Return A = single selected card; Carry set if selection is a multi-card stack
get_sel_single  lda     sel_src,pcr
                cmpa    #SEL_TAB
                bne     gss_ok
                ldb     sel_col,pcr
                leax    tab_cnt,pcr
                lda     b,x
                deca
                cmpa    sel_idx,pcr
                beq     gss_ok
                orcc    #1
                rts
gss_ok          bsr     get_sel_lead
                andcc   #~1
                rts

; Check if card A can move to Foundation B (0..3). Carry clear = legal.
can_to_found    pshs    a,b
                lbsr    card_split      ; A = suit, B = rank
                sta     tmp_suit,pcr
                stb     tmp_rank,pcr
                ldb     1,s             ; foundation idx
                leax    found_cnt,pcr
                lda     b,x
                bne     ctf_nonemp
                ; Empty foundation: must be Ace (rank == 0)
                tst     tmp_rank,pcr
                bne     ctf_no
                puls    a,b
                andcc   #~1
                rts
ctf_nonemp      leax    found_top,pcr
                lda     b,x
                lbsr    card_split      ; A = top suit, B = top rank
                cmpa    tmp_suit,pcr
                bne     ctf_no
                incb
                cmpb    tmp_rank,pcr
                bne     ctf_no
                puls    a,b
                andcc   #~1
                rts
ctf_no          puls    a,b
                orcc    #1
                rts

; Try moving card A to any Foundation 0..3. Carry clear if moved.
try_auto_found  clrb
taf_l           lbsr    can_to_found
                bcc     taf_yes
                incb
                cmpb    #4
                blo     taf_l
                orcc    #1
                rts
taf_yes         leax    found_top,pcr
                sta     b,x
                leax    found_cnt,pcr
                inc     b,x
                andcc   #~1
                rts

; Remove 1 card from sel_src (Waste or top of Tableau)
remove_sel_one  pshs    a
                lda     sel_src,pcr
                cmpa    #SEL_WASTE
                bne     rso_tab
                dec     waste_cnt,pcr
                puls    a,pc
rso_tab         ldb     sel_col,pcr
                leax    tab_cnt,pcr
                dec     b,x
                lda     b,x
                beq     rso_x
                leax    tab_up,pcr
                cmpa    b,x
                bhi     rso_x
                deca
                sta     b,x             ; flip newly exposed face-down card
rso_x           puls    a,pc

; Check if lead card A can move to Tableau column B (0..6). Carry clear = legal.
can_to_tab      pshs    a,b
                lbsr    card_split      ; A = src_suit, B = src_rank
                sta     tmp_suit,pcr
                stb     tmp_rank,pcr
                ldb     1,s             ; dst col
                leax    tab_cnt,pcr
                lda     b,x
                bne     ctt_nonemp
                ; Empty column: only King (rank == 12)
                lda     tmp_rank,pcr
                cmpa    #12
                bne     ctt_no
                puls    a,b
                andcc   #~1
                rts
ctt_nonemp      deca                    ; top index
                pshs    a
                lda     #MAX_COL_CARDS
                mul                     ; D = dst_col * 20
                leax    tab_cards,pcr
                leax    d,x
                puls    a
                lda     a,x             ; dst top card
                lbsr    card_split      ; A = dst_suit, B = dst_rank
                decb
                cmpb    tmp_rank,pcr
                bne     ctt_no
                ; Opposite color check
                lbsr    card_is_red
                lda     #0
                adca    #0              ; A = 1 if dst red, 0 if black
                sta     tmp_a,pcr
                lda     tmp_suit,pcr
                lbsr    card_is_red
                lda     #0
                adca    #0              ; A = 1 if src red, 0 if black
                cmpa    tmp_a,pcr
                beq     ctt_no
                puls    a,b
                andcc   #~1
                rts
ctt_no          puls    a,b
                orcc    #1
                rts

; Move current selection to Tableau column tmp_col
move_sel_to_tab lda     sel_src,pcr
                cmpa    #SEL_TAB
                beq     mst_tab
                ; Single card from Waste or Foundation
                lbsr    get_sel_lead
                pshs    a
                lda     tmp_col,pcr
                ldb     #MAX_COL_CARDS
                mul
                leax    tab_cards,pcr
                leax    d,x
                leay    tab_cnt,pcr
                ldb     tmp_col,pcr
                lda     b,y
                inc     b,y
                puls    b
                stb     a,x
                lda     sel_src,pcr
                cmpa    #SEL_WASTE
                bne     mst_f
                dec     waste_cnt,pcr
                rts
mst_f           ldb     sel_col,pcr
                leax    found_cnt,pcr
                dec     b,x
                lda     b,x
                beq     mst_fx
                ; Previous card in foundation is card-1
                leax    found_top,pcr
                dec     b,x
mst_fx          rts

mst_tab         ; Move stack sel_col[sel_idx .. cnt-1] -> tmp_col
                lda     sel_col,pcr
                ldb     #MAX_COL_CARDS
                mul
                leax    tab_cards,pcr
                leax    d,x             ; X = src base
                lda     tmp_col,pcr
                ldb     #MAX_COL_CARDS
                mul
                leay    tab_cards,pcr
                leay    d,y             ; Y = dst base

                pshs    x,y
                leax    tab_cnt,pcr
                ldb     sel_col,pcr
                lda     b,x             ; src_cnt
                sta     tmp_cnt,pcr
                ldb     tmp_col,pcr
                lda     b,x             ; dst_cnt
                sta     tmp_a,pcr
                puls    x,y

                ldb     sel_idx,pcr
mst_cp          lda     b,x
                pshs    b
                ldb     tmp_a,pcr
                sta     b,y
                inc     tmp_a,pcr
                puls    b
                incb
                cmpb    tmp_cnt,pcr
                blo     mst_cp

                ; Update dst_cnt and src_cnt
                leax    tab_cnt,pcr
                ldb     tmp_col,pcr
                lda     tmp_a,pcr
                sta     b,x
                ldb     sel_col,pcr
                lda     sel_idx,pcr
                sta     b,x
                beq     mst_x
                leax    tab_up,pcr
                cmpa    b,x
                bhi     mst_x
                deca
                sta     b,x             ; flip newly exposed card
mst_x           rts

check_win       tst     win_shown,pcr
                bne     cw_x
                leax    found_cnt,pcr
                lda     ,x+
                adda    ,x+
                adda    ,x+
                adda    ,x+
                cmpa    #52
                bne     cw_x
                lda     #1
                sta     win_shown,pcr
                lbra    an_start
cw_x            rts

;----------------------------------------------------------------------
; The win: the cards bounce off the foundations one at a time, kings first,
; each leaving its trail (no erasing). One step a 60 Hz field, from appMain:
; the card drawn at any dot (its captured 30 x 38 image, shifted by MUL),
; gravity, a bounce at the screen's foot losing a quarter, until it leaves
; the screen at the left or right. A click or key stops it; then the table
; is drawn again and "Play again?" asked.
;----------------------------------------------------------------------
an_start        clr     sel_src,pcr
                clr     an_n,pcr
                ldd     appMain         ; (kept, given back at the end)
                std     an_oldm,pcr
                lbsr    an_next
                ldd     <k_ticks
                std     an_last,pcr
                lda     #1
                sta     an_on,pcr
                leax    an_tick,pcr
                stx     appMain
                rts

; The bounce off: nothing more drawn, appMain given back
an_off          tst     an_on,pcr
                beq     ao_x
                clr     an_on,pcr
                ldd     an_oldm,pcr
                std     appMain
ao_x            rts

; Stopped or done: every card home again, the table drawn, a new game?
an_stop         bsr     an_off
                leax    found_cnt,pcr
                leay    found_top,pcr
                lda     #12
as_f            ldb     #13
                stb     ,x+
                sta     ,y+
                adda    #13
                cmpa    #52
                blo     as_f
                lbsr    clear_playfield
                lbsr    draw_board
                leax    s_win1,pcr
                stx     <r5
                leax    s_win2,pcr
                stx     <r6
                leax    dlg_win,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                lbeq    new_game
                rts

; The next card off: foundation an_n & 3 (kings first, then queens ...).
; Its top card drawn clean (the trails may cross it), captured, taken off,
; the foundation drawn again with the card under it. Carry set: all gone.
an_next         lda     an_n,pcr
                cmpa    #52
                blo     ann_go
                orcc    #1
                rts
ann_go          inc     an_n,pcr
                anda    #3
                sta     an_f,pcr
                tfr     a,b
                jsr     TempHideMouse
                lbsr    draw_found_b    ; (cur_cx, cur_cy: the card)
                lbsr    card_addr
                leay    an_card,pcr
                lda     #CARD_H
ann_cap         ldb     ,x
                stb     ,y+
                ldb     1,x
                stb     ,y+
                ldb     2,x
                stb     ,y+
                ldb     3,x
                stb     ,y+
                leax    32,x
                deca
                bne     ann_cap
                ldb     an_f,pcr        ; off the foundation
                leax    found_cnt,pcr
                dec     b,x
                leax    found_top,pcr
                dec     b,x
                lbsr    draw_found_b
                ldd     cur_cx,pcr      ; where it starts
                std     an_x,pcr
                ldd     #TOP_Y*128
                std     an_y,pcr
                lbsr    next_rnd        ; across: 1-3 dots a field, either way
                andb    #3
                bne     ann_vx
                incb
ann_vx          bita    #1
                beq     ann_r
                negb
ann_r           stb     an_vx,pcr
                lbsr    next_rnd        ; up: 0-3 dots a field
                clra
                lslb
                rola                    ; D = 0..510
                coma
                comb
                std     an_vy,pcr       ; (negative: upward)
                andcc   #~1
                rts

; appMain: one step a field
an_tick         tst     an_on,pcr
                beq     at_x
                ldd     <k_ticks
                cmpd    an_last,pcr
                beq     at_x
                std     an_last,pcr
                ldb     an_vx,pcr       ; across
                sex
                addd    an_x,pcr
                std     an_x,pcr
                cmpd    #-CARD_W        ; off the screen: the next card
                ble     at_new
                cmpd    #SCR_W
                bge     at_new
                ldd     an_vy,pcr       ; gravity
                addd    #GRAV
                std     an_vy,pcr
                addd    an_y,pcr
                std     an_y,pcr
                cmpd    #FLOOR*128      ; the foot: bounce, a quarter lost
                blt     at_dr
                ldd     #FLOOR*128
                std     an_y,pcr
                ldd     an_vy,pcr
                bmi     at_dr
                std     tmp_x,pcr       ; vy = -(vy - vy/4)
                lsra
                rorb
                lsra
                rorb
                pshs    d
                ldd     tmp_x,pcr
                subd    ,s++
                coma
                comb
                addd    #1
                std     an_vy,pcr
at_dr           jsr     TempHideMouse
                lbra    an_draw
at_new          lbsr    an_next
                bcc     at_x
                lbra    an_stop         ; (all 52 off)
at_x            rts

; The captured card at (an_x, an_y/128): columns off the screen and rows
; in the menu bar left out; only the card's 30 dots of each row written
an_draw         ldd     an_y,pcr        ; the top row (signed): y / 128
                asra
                rorb
                asra
                rorb
                asra
                rorb
                asra
                rorb
                asra
                rorb
                asra
                rorb
                asra
                rorb
                std     an_row,pcr
                ldb     an_x+1,pcr      ; the shift
                andb    #7
                stb     an_sh,pcr
                ldd     an_x,pcr        ; the byte column (signed: -4..31)
                asra
                rorb
                asra
                rorb
                asra
                rorb
                stb     an_bx,pcr
                leax    an_mask,pcr     ; the 30 dots' mask, shifted alike
                leay    an_m30,pcr
                lbsr    an_shift
                leau    an_card,pcr
                lda     #CARD_H
                sta     an_cnt,pcr
ad_row          ldd     an_row,pcr
                cmpd    #MB_H
                blt     ad_skip         ; (in the menu bar: not drawn)
                cmpd    #SCR_H-1
                bgt     ad_x            ; (past the foot: done)
                leax    an_out,pcr      ; this row, shifted
                tfr     u,y
                bsr     an_shift
                ldd     an_row,pcr      ; Y = the screen row
                lda     #32
                mul
                addd    #SCREEN
                tfr     d,y
                ldb     an_bx,pcr
                clr     an_j,pcr
ad_col          cmpb    #32             ; (unsigned: a negative column too)
                bhs     ad_nc
                pshs    b
                ldb     an_j,pcr
                leax    an_mask,pcr
                lda     b,x
                sta     an_m,pcr
                leax    an_out,pcr
                lda     b,x
                anda    an_m,pcr        ; new & m
                sta     an_t,pcr
                lda     an_m,pcr
                coma
                puls    b
                anda    b,y             ; old & ~m
                ora     an_t,pcr
                sta     b,y
ad_nc           incb
                inc     an_j,pcr
                lda     an_j,pcr
                cmpa    #5
                blo     ad_col
ad_skip         leau    4,u
                ldd     an_row,pcr
                addd    #1
                std     an_row,pcr
                dec     an_cnt,pcr
                bne     ad_row
ad_x            rts

; Four bytes at Y shifted right by an_sh into five at X (X, Y kept)
an_shift        lda     an_sh,pcr
                bne     ash_m
                ldd     ,y              ; (no shift: as they are)
                std     ,x
                ldd     2,y
                std     2,x
                clr     4,x
                rts
ash_m           pshs    x,y,u
                leau    an_ktab,pcr
                ldb     a,u             ; k = 2^(8-shift)
                stb     an_k,pcr
                clr     ,x
                lda     #4
                sta     an_c4,pcr
ash_l           lda     ,y+
                ldb     an_k,pcr
                mul                     ; A = byte >> s, B = its rest << (8-s)
                ora     ,x
                sta     ,x+
                stb     ,x
                dec     an_c4,pcr
                bne     ash_l
                puls    x,y,u,pc

an_ktab         fcb     0,128,64,32,16,8,4,2
an_m30          fcb     $FF,$FF,$FF,$FC ; the card's 30 dots of its 4 bytes

dlg_win         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,24,r5
                fcb     DBVARSTR,12,40,r6
                fcb     YES,2,72
                fcb     NO,16,72
                fcb     0

;----------------------------------------------------------------------
; Board & Card Rendering
;----------------------------------------------------------------------
clear_playfield clra
                jsr     SetPattern
                lda     #MB_H
                sta     <r2L
                lda     #SCR_H-1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jmp     Rectangle

clear_sel_redraw
                lda     sel_src,pcr
                beq     csr_x
                ldb     sel_col,pcr
                clr     sel_src,pcr
                pshs    a,b
                jsr     TempHideMouse
                puls    a,b
                cmpa    #SEL_WASTE
                lbeq    draw_waste
                cmpa    #SEL_FOUND
                lbeq    draw_found_b
                lbra    draw_tab_col
csr_x           rts

redraw_src_and_clear
                lda     sel_src,pcr
                ldb     sel_col,pcr
                clr     sel_src,pcr
                pshs    a,b
                jsr     TempHideMouse
                puls    a,b
                cmpa    #SEL_WASTE
                lbeq    draw_waste
                cmpa    #SEL_FOUND
                bne     rsac_t
                lbsr    draw_found_b
                lbra    draw_status
rsac_t          lbra    draw_tab_col

draw_board      jsr     TempHideMouse
                lbsr    draw_status
                lbsr    draw_stock
                lbsr    draw_waste
                clrb
db_fl           pshs    b
                lbsr    draw_found_b
                puls    b
                incb
                cmpb    #4
                blo     db_fl
                clrb
db_tl           pshs    b
                lbsr    draw_tab_col
                puls    b
                incb
                cmpb    #7
                blo     db_tl
                rts

draw_stock      clrb
                lbsr    col_x_d         ; D = x
                std     cur_cx,pcr
                lda     #TOP_Y
                sta     cur_cy,pcr
                tst     stock_cnt,pcr
                beq     ds_emp
                lbra    draw_card_back
ds_emp          lbra    draw_empty_slot

; the waste: its top card, or with Draw 3 up to three fanned FAN_STEP apart
; (over cols 1-2, which the top row leaves free)
draw_waste      clra                    ; cols 1-2 cleared first
                jsr     SetPattern
                lda     #TOP_Y
                sta     <r2L
                lda     #TOP_Y+CARD_H-1
                sta     <r2H
                ldb     #1
                lbsr    col_x_d
                std     <r3
                addd    #2*FAN_STEP+CARD_W-1
                std     <r4
                jsr     Rectangle
                ldb     #1
                lbsr    col_x_d
                std     cur_cx,pcr
                lda     #TOP_Y
                sta     cur_cy,pcr
                lbsr    waste_show
                sta     dw_n,pcr
                beq     dw_emp
                nega
                adda    waste_cnt,pcr   ; A = the first shown card's index
dw_lp           pshs    a
                leax    waste_buf,pcr
                lda     a,x
                clr     cur_sel,pcr
                ldb     dw_n,pcr
                cmpb    #1
                bne     dw_dr           ; (only the top card is selected)
                ldb     sel_src,pcr
                cmpb    #SEL_WASTE
                bne     dw_dr
                inc     cur_sel,pcr
dw_dr           lbsr    draw_card_face
                ldd     cur_cx,pcr
                addd    #FAN_STEP
                std     cur_cx,pcr
                puls    a
                inca
                dec     dw_n,pcr
                bne     dw_lp
                rts
dw_emp          lbra    draw_empty_slot

; Draw Foundation B (0..3)
draw_found_b    stb     tmp_dcol,pcr
                addb    #3
                lbsr    col_x_d
                std     cur_cx,pcr
                lda     #TOP_Y
                sta     cur_cy,pcr
                ldb     tmp_dcol,pcr
                leax    found_cnt,pcr
                lda     b,x
                beq     df_emp
                leax    found_top,pcr
                lda     b,x
                clr     cur_sel,pcr
                ldb     sel_src,pcr
                cmpb    #SEL_FOUND
                bne     df_dr
                ldb     sel_col,pcr
                cmpb    tmp_dcol,pcr
                bne     df_dr
                inc     cur_sel,pcr
df_dr           lbra    draw_card_face
df_emp          lbra    draw_empty_slot

; Draw Tableau column B (0..6) and clear unused strip below it
draw_tab_col    stb     tmp_dcol,pcr
                lbsr    col_x_d
                std     cur_cx,pcr
                ldb     tmp_dcol,pcr
                lbsr    col_layout      ; tmp_fds, tmp_step for col B
                ldb     tmp_dcol,pcr
                leax    tab_cnt,pcr
                lda     b,x
                bne     dtc_nonemp
                lda     #TAB_Y
                sta     cur_cy,pcr
                sta     last_cy,pcr
                lbsr    draw_empty_slot
                lbra    dtc_clr

dtc_nonemp      sta     tmp_cnt,pcr
                leax    tab_up,pcr
                lda     b,x
                sta     tmp_up,pcr
                lda     #TAB_Y
                sta     cur_cy,pcr
                lda     tmp_dcol,pcr
                ldb     #MAX_COL_CARDS
                mul
                leax    tab_cards,pcr
                leax    d,x             ; X = &tab_cards[col][0]
                clrb                    ; idx = 0
dtc_lp          pshs    b,x
                cmpb    tmp_up,pcr
                blo     dtc_fd
                lda     b,x             ; card
                clr     cur_sel,pcr
                ldb     sel_src,pcr
                cmpb    #SEL_TAB
                bne     dtc_dr
                ldb     sel_col,pcr
                cmpb    tmp_dcol,pcr
                bne     dtc_dr
                ldb     ,s              ; idx
                cmpb    sel_idx,pcr
                blo     dtc_dr
                inc     cur_sel,pcr
dtc_dr          ldb     cur_cy,pcr      ; (A: the card, kept)
                stb     last_cy,pcr
                lbsr    draw_card_face
                lda     cur_cy,pcr
                adda    tmp_step,pcr
                sta     cur_cy,pcr
                bra     dtc_nx
dtc_fd          lda     cur_cy,pcr
                sta     last_cy,pcr
                lbsr    draw_card_back
                lda     cur_cy,pcr
                adda    tmp_fds,pcr
                sta     cur_cy,pcr
dtc_nx          puls    b,x
                incb
                cmpb    tmp_cnt,pcr
                blo     dtc_lp

dtc_clr         lda     last_cy,pcr
                adda    #CARD_H
                cmpa    #SCR_H
                bhs     dtc_x
                sta     <r2L
                lda     #SCR_H-1
                sta     <r2H
                ldd     cur_cx,pcr
                std     <r3
                addd    #CARD_W-1
                std     <r4
                clra
                jsr     SetPattern
                jmp     Rectangle
dtc_x           rts

; Tableau col B's layout: tmp_fds (face-down step), tmp_step (face-up
; step), chosen so the column fits above the screen's foot: the usual
; steps; else the face-down cards closed up; else the face-up step made
; smaller too (19 cards, the most a column can hold, still fit at 7).
col_layout      pshs    a,b,x
                leax    tab_cnt,pcr
                lda     b,x
                sta     tmp_cnt,pcr
                leax    tab_up,pcr
                lda     b,x
                sta     tmp_up,pcr      ; = the face-down cards
                lda     #FD_STEP
                sta     tmp_fds,pcr
                lda     #FU_STEP
                sta     tmp_step,pcr
                tst     tmp_cnt,pcr
                beq     cl_x
                bsr     cl_need
                bls     cl_x
                lda     #FD_TIGHT
                sta     tmp_fds,pcr
                bsr     cl_need
                bls     cl_x
                lda     tmp_up,pcr      ; room for the face-up steps
                ldb     tmp_fds,pcr
                mul
                pshs    b
                ldb     #TAB_ROOM-CARD_H
                subb    ,s+             ; B = rows for (up-1) steps
                lda     tmp_cnt,pcr
                suba    tmp_up,pcr
                deca                    ; A = up-1 (>0 here)
                pshs    a
                clra                    ; A = step: B / (up-1)
cl_div          subb    ,s
                bcs     cl_d
                inca
                bra     cl_div
cl_d            leas    1,s
                cmpa    #FU_STEP
                bls     cl_s
                lda     #FU_STEP
cl_s            sta     tmp_step,pcr
cl_x            puls    a,b,x,pc

; Rows the column needs, compared with TAB_ROOM (BLS: it fits)
cl_need         lda     tmp_up,pcr
                ldb     tmp_fds,pcr
                mul
                stb     tmp_b,pcr       ; face-down rows
                lda     tmp_cnt,pcr
                suba    tmp_up,pcr
                deca                    ; face-up steps
                ldb     tmp_step,pcr
                mul                     ; (at most 18 x 10)
                addb    tmp_b,pcr
                addb    #CARD_H
                cmpb    #TAB_ROOM
                rts

; Return D = col_x_tab[B]
col_x_d         pshs    x
                leax    col_x_tab,pcr
                ldb     b,x
                clra
                puls    x,pc

; Draw status summary on right side of menu bar (x=140..255, y=0..11)
draw_status     jsr     UseSystemFont
                clra
                jsr     SetPattern
                clr     <r2L
                lda     #MB_H-2
                sta     <r2H
                ldd     #140
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     Rectangle

                ; Draw 1 / Draw 3
                lda     #9
                sta     <r1H
                ldd     #150
                std     <r11
                leax    s_st_d1,pcr
                lda     draw_cnt,pcr
                cmpa    #1
                beq     dst_dr
                leax    s_st_d3,pcr
dst_dr          stx     <r0
                jsr     PutString

                ; Foundations total / 52
                ldd     #208
                std     <r11
                leax    found_cnt,pcr
                lda     ,x+
                adda    ,x+
                adda    ,x+
                adda    ,x+
                clrb
                exg     a,b
                std     <r0
                lda     #$C0
                jsr     PutDecimal
                leax    s_st_52,pcr
                stx     <r0
                jsr     PutString
                rts

;----------------------------------------------------------------------
; Card Primitives (cur_cx, cur_cy, A=card, cur_sel)
;----------------------------------------------------------------------
draw_empty_slot lbra    card_blank      ; (an outline)

card_rect_regs  lda     cur_cy,pcr
                sta     <r2L
                adda    #CARD_H-1
                sta     <r2H
                ldd     cur_cx,pcr
                std     <r3
                addd    #CARD_W-1
                std     <r4
                rts

; A white card with its outline and rounded corners at (cur_cx, cur_cy)
card_blank      clra
                jsr     SetPattern
                bsr     card_rect_regs
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                bsr     card_addr
                bsr     cb_corn
                leax    (CARD_H-1)*32,x
cb_corn         lda     ,x              ; (the corner dots white: col 0, col 29)
                ora     #$80
                sta     ,x
                lda     3,x
                ora     #$04
                sta     3,x
                rts

; X = the screen byte of the card's top-left corner (cur_cx is byte-aligned)
card_addr       lda     cur_cy,pcr
                ldb     #32
                mul
                addd    #SCREEN
                tfr     d,x
                ldd     cur_cx,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                abx
                rts

; A card's back: the outline, a white margin, the 8 x 8 tile (sc_back)
draw_card_back  bsr     card_blank
                bsr     card_addr
                leax    64,x            ; row 2
                lda     #2
                sta     tmp_a,pcr       ; the tile's row
                lda     #CARD_H-4
                sta     tmp_cnt2,pcr
dcb_l           leay    sc_back,pcr
                lda     tmp_a,pcr
                anda    #7
                lda     a,y
                coma                    ; (a set bit black: 0 on the screen)
                sta     tmp_b,pcr
                lda     ,x              ; cols 2-7 (keep the outline, margin)
                anda    #$C0
                sta     ,x
                lda     tmp_b,pcr
                anda    #$3F
                ora     ,x
                sta     ,x
                lda     tmp_b,pcr
                sta     1,x
                sta     2,x
                lda     3,x             ; cols 24-27 (keep 28-31)
                anda    #$0F
                sta     3,x
                lda     tmp_b,pcr
                anda    #$F0
                ora     3,x
                sta     3,x
                leax    32,x
                inc     tmp_a,pcr
                dec     tmp_cnt2,pcr
                bne     dcb_l
                rts

; Card A face up at (cur_cx, cur_cy); cur_sel: drawn inverted
draw_card_face  pshs    a
                lbsr    card_blank
                lda     ,s
                lbsr    card_split      ; A = suit (0..3), B = rank (0..12)
                sta     tmp_suit,pcr
                stb     tmp_rank,pcr
                lda     tmp_rank,pcr    ; the rank, top left
                ldb     #9
                mul
                leax    sc_rank,pcr
                leax    d,x
                ldd     #SC_RY*256+SC_RX
                bsr     blt_card
                lda     tmp_suit,pcr    ; the small suit under it, top right
                ldb     #9
                mul
                leax    sc_ssuit,pcr
                leax    d,x
                ldd     #SC_LY*256+SC_LX
                bsr     blt_card
                ldd     #SC_SY*256+SC_SX
                bsr     blt_card
                lda     tmp_rank,pcr
                cmpa    #10
                bhs     dcf_court
                lda     tmp_suit,pcr    ; A-10: the large suit
                ldb     #32
                mul
                leax    sc_bsuit,pcr
                leax    d,x
                ldd     #SC_BY*256+SC_BX
                bsr     blt_card
                bra     dcf_sel
dcf_court       suba    #10             ; J, Q, K: the figure
                ldb     #38
                mul
                leax    sc_court,pcr
                leax    d,x
                ldd     #SC_CY*256+SC_CX
                bsr     blt_card
dcf_sel         tst     cur_sel,pcr
                beq     dcf_x
                bsr     card_invert
dcf_x           puls    a,pc

; The card's inside inverted (rows 1-36, cols 1-28): selected
card_invert     lbsr    card_addr
                leax    32,x
                lda     #CARD_H-2
                sta     tmp_cnt2,pcr
ci_l            lda     ,x
                eora    #$7F
                sta     ,x
                com     1,x
                com     2,x
                lda     3,x
                eora    #$F8
                sta     3,x
                leax    32,x
                dec     tmp_cnt2,pcr
                bne     ci_l
                rts

; Bitmap X at the card's (B, A) dots in from its corner
blt_card        pshs    a
                clra
                addd    cur_cx,pcr
                std     tmp_bx,pcr
                puls    a
                adda    cur_cy,pcr
                ; fall into blt

; Bitmap X (width in bytes, height, rows: a set bit black) at x tmp_bx,
; y A, at any dot; the dots under its clear bits are left as they are
blt             pshs    a,b,x,y
                ldb     #32
                mul
                addd    #SCREEN
                tfr     d,y
                ldd     tmp_bx,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                leay    d,y
                lda     tmp_bx+1,pcr
                anda    #7
                sta     bl_sh,pcr
                ldx     2,s
                ldd     ,x++
                sta     bl_wb,pcr
                stb     bl_h,pcr
bl_row          clr     bl_b1,pcr
                clr     bl_b2,pcr
                lda     ,x+
                sta     bl_b0,pcr
                ldb     bl_wb,pcr
                cmpb    #2
                blo     bl_sh0
                lda     ,x+
                sta     bl_b1,pcr
bl_sh0          ldb     bl_sh,pcr
                beq     bl_put
bl_shl          lsr     bl_b0,pcr
                ror     bl_b1,pcr
                ror     bl_b2,pcr
                decb
                bne     bl_shl
bl_put          lda     bl_b0,pcr
                coma
                anda    ,y
                sta     ,y
                lda     bl_b1,pcr
                coma
                anda    1,y
                sta     1,y
                lda     bl_b2,pcr
                coma
                anda    2,y
                sta     2,y
                leay    32,y
                dec     bl_h,pcr
                bne     bl_row
                puls    a,b,x,y,pc

;----------------------------------------------------------------------
; Static Tables & Font Bitmaps
;----------------------------------------------------------------------
col_x_tab       fcb     16,48,80,112,144,176,208

                include "solcards.inc"

s_about1        fcn     "Klondike Solitaire"
s_about2        fcn     "For the Color Computer."
s_help1         fcn     "Click or drag cards to move."
s_help2         fcn     "Click a top card twice: home."
s_win1          fcn     "You win! All 52 cards home."
s_win2          fcn     "Play again?"
s_st_d1         fcn     "Draw 1"
s_st_d3         fcn     "Draw 3"
s_st_52         fcn     "/52"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace (allocated in RAM after mod_end via header M_MEM)
;----------------------------------------------------------------------
ws_start        equ     mod_end
rng_state       equ     ws_start+0
draw_cnt        equ     rng_state+2
sel_src         equ     draw_cnt+1
sel_col         equ     sel_src+1
sel_idx         equ     sel_col+1
win_shown       equ     sel_idx+1
stock_cnt       equ     win_shown+1
waste_cnt       equ     stock_cnt+1
found_cnt       equ     waste_cnt+1     ; 4 bytes
found_top       equ     found_cnt+4     ; 4 bytes
tab_cnt         equ     found_top+4     ; 7 bytes
tab_up          equ     tab_cnt+7       ; 7 bytes
cur_cx          equ     tab_up+7        ; 2 bytes
cur_cy          equ     cur_cx+2
cur_sel         equ     cur_cy+1
tmp_a           equ     cur_sel+1
tmp_b           equ     tmp_a+1
tmp_col         equ     tmp_b+1
tmp_suit        equ     tmp_col+1
tmp_rank        equ     tmp_suit+1
tmp_step        equ     tmp_rank+1
tmp_fds         equ     tmp_step+1      ; a column's face-down step
tmp_cnt         equ     tmp_fds+1
tmp_cnt2        equ     tmp_cnt+1
tmp_up          equ     tmp_cnt2+1
tmp_y           equ     tmp_up+1
tmp_ptr         equ     tmp_y+1         ; 2 bytes
tmp_x           equ     tmp_ptr+2       ; 2 bytes
tmp_bx          equ     tmp_x+2         ; 2 bytes: blt's x
dragging        equ     tmp_bx+2        ; 1 byte
last_cy         equ     dragging+1      ; 1 byte
tmp_dcol        equ     last_cy+1       ; 1 byte
dw_n            equ     tmp_dcol+1      ; the waste's cards left to draw
bl_sh           equ     dw_n+1          ; blt: shift, width, height, row
bl_wb           equ     bl_sh+1
bl_h            equ     bl_wb+1
bl_b0           equ     bl_h+1
bl_b1           equ     bl_b0+1
bl_b2           equ     bl_b1+1
an_on           equ     bl_b2+1         ; the win's bounce: on
an_n            equ     an_on+1         ; cards sent off
an_f            equ     an_n+1          ; this one's foundation
an_oldm         equ     an_f+1          ; 2: appMain before it
an_last         equ     an_oldm+2       ; 2: the field last stepped
an_x            equ     an_last+2       ; 2: x (signed)
an_y            equ     an_x+2          ; 2: y x 128 (signed)
an_vx           equ     an_y+2          ; dots a field (signed)
an_vy           equ     an_vx+1         ; 2: 1/128 dot a field (signed)
an_row          equ     an_vy+2         ; 2
an_sh           equ     an_row+2
an_bx           equ     an_sh+1
an_cnt          equ     an_bx+1
an_j            equ     an_cnt+1
an_m            equ     an_j+1
an_t            equ     an_m+1
an_k            equ     an_t+1
an_c4           equ     an_k+1
an_mask         equ     an_c4+1         ; 5
an_out          equ     an_mask+5       ; 5
an_card         equ     an_out+5        ; 4 x 38 = 152
deck_buf        equ     an_card+4*CARD_H ; 52 bytes
stock_buf       equ     deck_buf+52     ; 24 bytes
waste_buf       equ     stock_buf+24    ; 24 bytes
tab_cards       equ     waste_buf+24    ; 7 * 20 = 140 bytes
tab_ys          equ     tab_cards+(7*MAX_COL_CARDS) ; 20 bytes
ws_end          equ     tab_ys+MAX_COL_CARDS
