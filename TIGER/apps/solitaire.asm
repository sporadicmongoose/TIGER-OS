; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; solitaire.asm - Klondike Solitaire for TIGER
;
; Full-screen application with both PMODE 4 artifact-color and B/W decks.
;   - Top row: Stock, Waste, 4 Foundations (Ace -> King)
;   - Bottom: 7 Tableau columns (descending, alternating Red/Black)
;   - Click to select card/stack, click destination to move;
;     click a selected top card again to auto-move to Foundation.
;   - Menu: TIGER logo (About / How to Play), game (New / Draw 1 /
;     Draw 3 / Quit), deck (Artifact Deck / B/W Deck / Swap Phase).
;   - Keys: N = New, Space/D = Draw, A/B = Artifact/B&W, P = Swap Phase,
;     Esc = Deselect, Q = Quit.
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
TAB_Y           equ     60
FD_STEP         equ     6               ; face-down vertical step
FU_STEP         equ     10              ; face-up vertical step
FU_TIGHT        equ     7               ; tight step when column is tall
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
                clr     deck_mode,pcr   ; default Artifact Deck (0=Artifact, 1=B/W)
                clr     art_phase,pcr   ; default phase 0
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
                fcb     HORIZONTAL|3
                fdb     mt_tiger
                fcb     SUB_MENU
                fdb     m_tiger
                fdb     mt_game
                fcb     SUB_MENU
                fdb     m_game
                fdb     mt_deck
                fcb     SUB_MENU
                fdb     m_deck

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

m_deck          fcb     12,45
                fdb     44,108
                fcb     VERTICAL|3
                fdb     mi_art
                fcb     MENU_ACTION
                fdb     act_art
                fdb     mi_bw
                fcb     MENU_ACTION
                fdb     act_bw
                fdb     mi_phase
                fcb     MENU_ACTION
                fdb     act_phase

mt_tiger        fcb     127,0           ; TIGER OS logo glyph ($7F)
mt_game         fcn     "game"
mt_deck         fcn     "deck"
mi_about        fcn     "About Solitaire"
mi_help         fcn     "How to Play"
mi_new          fcn     "New Game"
mi_draw1        fcn     "Draw 1"
mi_draw3        fcn     "Draw 3"
mi_quit         fcn     "Quit"
mi_art          fcn     "Color Deck"
mi_bw           fcn     "B/W Deck"
mi_phase        fcn     "Swap Phase"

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

act_art         jsr     GotoFirstMenu
                clr     deck_mode,pcr
                lbsr    draw_board
                rts

act_bw          jsr     GotoFirstMenu
                lda     #1
                sta     deck_mode,pcr
                lbsr    draw_board
                rts

act_phase       jsr     GotoFirstMenu
                lda     art_phase,pcr
                eora    #1
                sta     art_phase,pcr
                lbsr    draw_board
                rts

act_quit        jsr     GotoFirstMenu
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

new_game        clr     sel_src,pcr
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
sol_key         lda     keyData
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
                cmpa    #'A'
                beq     sk_art
                cmpa    #'B'
                beq     sk_bw
                cmpa    #'P'
                beq     sk_phase
                cmpa    #'Q'
                lbeq    act_quit
                cmpa    #$1B
                beq     sk_esc
                rts
sk_art          clr     deck_mode,pcr
                lbra    draw_board
sk_bw           lda     #1
                sta     deck_mode,pcr
                lbra    draw_board
sk_phase        lda     art_phase,pcr
                eora    #1
                sta     art_phase,pcr
                lbra    draw_board
sk_esc          tst     sel_src,pcr
                beq     sk_x
                lbsr    clear_sel_redraw
sk_x            rts

;----------------------------------------------------------------------
; Mouse Click & Drag Handler
;----------------------------------------------------------------------
sol_click       tst     <mouseData
                lbmi    sol_release     ; button released -> check drag drop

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

sr_toprow       cmpb    #1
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
                cmpb    #1
                lbeq    click_waste
                cmpb    #3
                lblo    sc_desel
                subb    #3              ; B = foundation 0..3
                lbra    click_found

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
                lbsr    col_step        ; A = face-up step for col B
                sta     tmp_step,pcr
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
fth_fd          adda    #FD_STEP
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
                leax    s_win1,pcr
                stx     <r5
                leax    s_win2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
cw_x            rts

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

draw_waste      ldb     #1
                lbsr    col_x_d
                std     cur_cx,pcr
                lda     #TOP_Y
                sta     cur_cy,pcr
                lda     waste_cnt,pcr
                beq     dw_emp
                deca
                leax    waste_buf,pcr
                lda     a,x
                clr     cur_sel,pcr
                ldb     sel_src,pcr
                cmpb    #SEL_WASTE
                bne     dw_dr
                inc     cur_sel,pcr
dw_dr           lbra    draw_card_face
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
                lbsr    col_step        ; A = face-up step for col B
                sta     tmp_step,pcr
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
dtc_dr          lda     cur_cy,pcr
                sta     last_cy,pcr
                lbsr    draw_card_face
                lda     cur_cy,pcr
                adda    tmp_step,pcr
                sta     cur_cy,pcr
                bra     dtc_nx
dtc_fd          lda     cur_cy,pcr
                sta     last_cy,pcr
                lbsr    draw_card_back
                lda     cur_cy,pcr
                adda    #FD_STEP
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

; Return A = face-up vertical step for tableau col B (FU_STEP or FU_TIGHT)
col_step        pshs    b,x
                leax    tab_cnt,pcr
                lda     b,x
                cmpa    #11
                bhs     cs_tight
                lda     #FU_STEP
                puls    b,x,pc
cs_tight        lda     #FU_TIGHT
                puls    b,x,pc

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

                ; Deck & Draw label
                lda     #9
                sta     <r1H
                ldd     #148
                std     <r11
                leax    s_st_bw,pcr
                tst     deck_mode,pcr
                bne     dst_dk
                leax    s_st_art,pcr
dst_dk          stx     <r0
                jsr     PutString

                ldd     #178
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
draw_empty_slot clra
                jsr     SetPattern
                bsr     card_rect_regs
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                rts

card_rect_regs  lda     cur_cy,pcr
                sta     <r2L
                adda    #CARD_H-1
                sta     <r2H
                ldd     cur_cx,pcr
                std     <r3
                addd    #CARD_W-1
                std     <r4
                rts

draw_card_back  clra
                jsr     SetPattern
                bsr     card_rect_regs
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                tst     deck_mode,pcr
                bne     dcb_bw

                ; Artifact Card Back: Blue ($55) / Orange ($AA) checkerboard
                ldd     cur_cx,pcr      ; byte-aligned (multiple of 8)
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; B = byte col (cur_cx / 8)
                lda     cur_cy,pcr
                adda    #2              ; start 2 rows inside
                pshs    b
                ldb     #32
                mul
                addd    #SCREEN
                tfr     d,x
                ldb     ,s+
                abx                     ; X = SCREEN + (cy+2)*32 + cx/8
                lda     #34             ; 34 interior rows
                sta     tmp_cnt2,pcr
                bsr     art_black_byte  ; B = Blue ($55 or $AA)
                tfr     b,a
                eora    #$FF            ; Orange ($AA or $55)
                sta     tmp_a,pcr
                stb     tmp_b,pcr
dcb_art_l       lda     tmp_cnt2,pcr
                lsra
                bcs     dcb_odd
                lda     tmp_b,pcr
                bra     dcb_row
dcb_odd         lda     tmp_a,pcr
dcb_row         ; Keep 1px black border + 1px white inner margin on left/right:
                ; byte 0: %01xxxxxx -> keep top 2 bits as %01, fill low 6 bits
                ; bytes 1..2: full pattern
                ; byte 3: top 4 bits pattern, bits 2..3 = %10 (white + border)
                pshs    a
                anda    #$3F
                ora     #$40            ; bit7=0(black border), bit6=1(white)
                sta     ,x
                lda     ,s
                sta     1,x
                sta     2,x
                puls    a
                anda    #$F0
                ora     #$08            ; bit3=1(white), bit2=0(black border)
                sta     3,x
                leax    32,x
                dec     tmp_cnt2,pcr
                bne     dcb_art_l
                rts

dcb_bw          lda     #2              ; 50% crosshatch pattern
                jsr     SetPattern
                lda     cur_cy,pcr
                adda    #2
                sta     <r2L
                adda    #CARD_H-5
                sta     <r2H
                ldd     cur_cx,pcr
                addd    #2
                std     <r3
                addd    #CARD_W-5
                std     <r4
                jmp     Rectangle

; Return B = artifact byte for Red ($AA normal, $55 swapped)
art_red_byte    ldb     #$AA
                tst     art_phase,pcr
                beq     arb_x
                ldb     #$55
arb_x           rts

; Return B = artifact byte for Black/Blue ($55 normal, $AA swapped)
art_black_byte  ldb     #$55
                tst     art_phase,pcr
                beq     abb_x
                ldb     #$AA
abb_x           rts

; Draw face-up card A at (cur_cx, cur_cy)
draw_card_face  pshs    a
                clra
                jsr     SetPattern
                lbsr    card_rect_regs
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle

                tst     cur_sel,pcr
                beq     dcf_nosel
                ; Selection highlight: inner frame at +1
                lda     cur_cy,pcr
                inca
                sta     <r2L
                adda    #CARD_H-3
                sta     <r2H
                ldd     cur_cx,pcr
                addd    #1
                std     <r3
                addd    #CARD_W-3
                std     <r4
                lda     #$FF
                jsr     FrameRectangle

dcf_nosel       lda     ,s
                lbsr    card_split      ; A = suit (0..3), B = rank (0..12)
                sta     tmp_suit,pcr
                stb     tmp_rank,pcr

                tst     deck_mode,pcr
                lbne    dcf_bw

                ; --- Artifact Color Card Face ---
                ; Choose artifact color byte: Red vs Blue
                lda     tmp_suit,pcr
                lbsr    card_is_red
                bcc     dcfa_blk
                lbsr    art_red_byte
                bra     dcfa_col
dcfa_blk        lbsr    art_black_byte
dcfa_col        stb     tmp_colpat,pcr

                ; Rank at (cur_cx+2, cur_cy+2)
                lda     tmp_rank,pcr
                cmpa    #9              ; 10?
                beq     dcfa_10
                ldb     #5
                mul
                leax    art_ranks,pcr
                leax    d,x
                ldd     cur_cx,pcr
                addd    #2
                lda     cur_cy,pcr
                adda    #2
                lbsr    draw_art_4x5
                bra     dcfa_pips

dcfa_10         ; Draw '1' at cx+2, '0' at cx+8 (compact 10 in artifact mode)
                leax    art_rank_1,pcr
                ldd     cur_cx,pcr
                addd    #2
                lda     cur_cy,pcr
                adda    #2
                lbsr    draw_art_4x5
                leax    art_rank_0,pcr
                ldd     cur_cx,pcr
                addd    #8
                lda     cur_cy,pcr
                adda    #2
                lbsr    draw_art_4x5

dcfa_pips       ; Small 5x5 suit pip at top-right (cx+18, cy+2) & 7x7 center (cx+8, cy+16)
                lda     tmp_suit,pcr
                ldb     #5
                mul
                leax    suit_bmps_sm,pcr
                leax    d,x
                ldd     cur_cx,pcr
                addd    #18
                lda     cur_cy,pcr
                adda    #2
                lbsr    draw_art_5x5

                lda     tmp_suit,pcr
                ldb     #7
                mul
                leax    suit_bmps,pcr
                leax    d,x
                ldd     cur_cx,pcr
                addd    #8
                lda     cur_cy,pcr
                adda    #16
                lbsr    draw_art_7x7
                puls    a,pc

dcf_bw          ; --- B/W Card Face ---
                jsr     UseSystemFont
                ldd     cur_cx,pcr
                addd    #2
                std     <r11
                lda     cur_cy,pcr
                adda    #8
                sta     <r1H
                lda     tmp_rank,pcr
                lsla
                lsla                    ; * 4 (each rank string padded to 4 bytes)
                leax    bw_ranks,pcr
                leax    a,x
                stx     <r0
                jsr     PutString

                ; 1-bit suit pip at (cx+20, cy+2) and center (cx+11, cy+16)
                ; Hearts/Diamonds use outlined B/W pips so Red vs Black is clear
                lda     tmp_suit,pcr
                ldb     #7
                mul
                leax    suit_bmps_bw,pcr
                leax    d,x
                pshs    x
                ldd     cur_cx,pcr
                addd    #20
                lda     cur_cy,pcr
                adda    #2
                lbsr    draw_bw_7x7
                puls    x
                ldd     cur_cx,pcr
                addd    #11
                lda     cur_cy,pcr
                adda    #16
                lbsr    draw_bw_7x7
                puls    a,pc

;----------------------------------------------------------------------
; Glyph Plotters:
;   draw_art_4x5 / draw_art_5x5 / draw_art_7x7:
;   B = x_px, A = y_px, X = row bytes; uses tmp_colpat ($AA or $55).
;----------------------------------------------------------------------
draw_art_4x5    pshs    a,b,x,y,u
                lda     #5
                sta     tmp_rows,pcr
                lda     #4
                sta     tmp_cols,pcr
                bra     da_go
draw_art_5x5    pshs    a,b,x,y,u
                lda     #5
                sta     tmp_rows,pcr
                lda     #5
                sta     tmp_cols,pcr
                bra     da_go
draw_art_7x7    pshs    a,b,x,y,u
                lda     #7
                sta     tmp_rows,pcr
                lda     #7
                sta     tmp_cols,pcr
da_go           lda     ,s              ; y_px
                ldb     #32
                mul
                addd    #SCREEN
                tfr     d,y             ; Y = row start on SCREEN
                ldx     2,s             ; X = glyph ptr
da_row          lda     ,x+             ; glyph bits (MSB = col 0)
                sta     tmp_gbyte,pcr
                ldb     1,s             ; x_px
                lda     tmp_cols,pcr
                sta     tmp_cleft,pcr
da_col          lsl     tmp_gbyte,pcr
                bcc     da_skip
                ; Plot 2-bit artifact pixel at (Y, x=B)
                pshs    b
                lda     ,s
                anda    #6              ; bit pair offset (0, 2, 4, 6)
                ; Compute mask = $C0 >> (x & 6)
                pshs    x
                leax    art_masks,pcr
                lsra                    ; 0..3
                ldb     a,x             ; mask ($C0, $30, $0C, $03)
                puls    x
                lda     ,s              ; x_px
                lsra
                lsra
                lsra                    ; byte offset
                pshs    b               ; save mask
                ldb     a,y             ; current screen byte
                orb     ,s              ; Wait: clear those 2 bits first
                eorb    ,s
                lda     tmp_colpat,pcr
                anda    ,s+
                pshs    a
                orb     ,s+
                pshs    b
                lda     1,s             ; x_px
                lsra
                lsra
                lsra
                puls    b
                stb     a,y
                puls    b
                bra     da_nxcol
da_skip         ; advance x_px by 2
da_nxcol        addb    #2
                dec     tmp_cleft,pcr
                bne     da_col
                leay    32,y
                dec     tmp_rows,pcr
                bne     da_row
                puls    a,b,x,y,u,pc

art_masks       fcb     $C0,$30,$0C,$03

; Plot 1-bit 7x7 glyph (B = x_px, A = y_px, X = 7 bytes, bits 7..1)
draw_bw_7x7     pshs    a,b,x,y
                ldb     #32
                mul
                addd    #SCREEN
                tfr     d,y             ; Y = row start
                lda     #7
                sta     tmp_rows,pcr
dbw_row         lda     ,x+
                sta     tmp_gbyte,pcr
                ldb     1,s             ; x_px
                lda     #7
                sta     tmp_cleft,pcr
dbw_col         lsl     tmp_gbyte,pcr
                bcc     dbw_skip
                pshs    b
                tfr     b,a
                lsra
                lsra
                lsra                    ; byte offset
                andb    #7
                pshs    x
                leax    bw_masks,pcr
                ldb     b,x             ; bit mask
                puls    x
                comb                    ; clear bit (0 = black)
                andb    a,y
                stb     a,y
                puls    b
dbw_skip        incb
                dec     tmp_cleft,pcr
                bne     dbw_col
                leay    32,y
                dec     tmp_rows,pcr
                bne     dbw_row
                puls    a,b,x,y,pc

bw_masks        fcb     $80,$40,$20,$10,$08,$04,$02,$01

;----------------------------------------------------------------------
; Static Tables & Font Bitmaps
;----------------------------------------------------------------------
col_x_tab       fcb     16,48,80,112,144,176,208

bw_ranks        fcc     "A"
                fcb     0,0,0
                fcc     "2"
                fcb     0,0,0
                fcc     "3"
                fcb     0,0,0
                fcc     "4"
                fcb     0,0,0
                fcc     "5"
                fcb     0,0,0
                fcc     "6"
                fcb     0,0,0
                fcc     "7"
                fcb     0,0,0
                fcc     "8"
                fcb     0,0,0
                fcc     "9"
                fcb     0,0,0
                fcc     "10"
                fcb     0,0
                fcc     "J"
                fcb     0,0,0
                fcc     "Q"
                fcb     0,0,0
                fcc     "K"
                fcb     0,0,0

; 4x5 rank glyphs (bits 7..4) for artifact mode
art_ranks       ; A
                fcb     $60,$90,$F0,$90,$90
                ; 2
                fcb     $E0,$10,$60,$80,$F0
                ; 3
                fcb     $E0,$10,$60,$10,$E0
                ; 4
                fcb     $90,$90,$F0,$10,$10
                ; 5
                fcb     $F0,$80,$E0,$10,$E0
                ; 6
                fcb     $60,$80,$E0,$90,$60
                ; 7
                fcb     $F0,$10,$20,$40,$40
                ; 8
                fcb     $60,$90,$60,$90,$60
                ; 9
                fcb     $60,$90,$70,$10,$60
                ; 10 placeholder (unused directly)
                fcb     $00,$00,$00,$00,$00
                ; J
                fcb     $70,$20,$20,$A0,$40
                ; Q
                fcb     $60,$90,$90,$B0,$70
                ; K
                fcb     $90,$A0,$C0,$A0,$90

art_rank_1      fcb     $40,$C0,$40,$40,$E0
art_rank_0      fcb     $60,$90,$90,$90,$60

; 5x5 small corner suit bitmaps (bits 7..3) for Color mode
suit_bmps_sm    ; 0: Hearts
                fcb     $50,$F8,$F8,$70,$20
                ; 1: Diamonds
                fcb     $20,$70,$F8,$70,$20
                ; 2: Clubs
                fcb     $20,$70,$F8,$20,$70
                ; 3: Spades
                fcb     $20,$70,$F8,$F8,$20

; 7x7 solid suit bitmaps (bits 7..1) for Color center pips
suit_bmps       ; 0: Hearts
                fcb     $6C,$FE,$FE,$FE,$7C,$38,$10
                ; 1: Diamonds
                fcb     $10,$38,$7C,$FE,$7C,$38,$10
                ; 2: Clubs
                fcb     $38,$38,$FE,$FE,$D6,$10,$38
                ; 3: Spades
                fcb     $10,$38,$7C,$FE,$FE,$D6,$38

; 7x7 B/W suit bitmaps (bits 7..1): hollow Hearts/Diamonds, solid Clubs/Spades
suit_bmps_bw    ; 0: Hearts (outlined)
                fcb     $6C,$92,$82,$82,$44,$28,$10
                ; 1: Diamonds (outlined)
                fcb     $10,$28,$44,$82,$44,$28,$10
                ; 2: Clubs (solid)
                fcb     $38,$38,$FE,$FE,$D6,$10,$38
                ; 3: Spades (solid)
                fcb     $10,$38,$7C,$FE,$FE,$D6,$38

s_about1        fcn     "TigerOS Klondike Solitaire"
s_about2        fcn     "Color & B/W Decks"
s_help1         fcn     "Drag or click card to move."
s_help2         fcn     "2x-click top card -> Foundation"
s_win1          fcn     "YOU WIN! All 52 cards home."
s_win2          fcn     "Click game > New Game to replay."
s_st_art        fcn     "CLR"
s_st_bw         fcn     "B/W"
s_st_d1         fcn     "D1"
s_st_d3         fcn     "D3"
s_st_52         fcn     "/52"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace (allocated in RAM after mod_end via header M_MEM)
;----------------------------------------------------------------------
ws_start        equ     mod_end
rng_state       equ     ws_start+0
draw_cnt        equ     rng_state+2
deck_mode       equ     draw_cnt+1
art_phase       equ     deck_mode+1
sel_src         equ     art_phase+1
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
tmp_cnt         equ     tmp_step+1
tmp_cnt2        equ     tmp_cnt+1
tmp_up          equ     tmp_cnt2+1
tmp_y           equ     tmp_up+1
tmp_colpat      equ     tmp_y+1
tmp_rows        equ     tmp_colpat+1
tmp_cols        equ     tmp_rows+1
tmp_gbyte       equ     tmp_cols+1
tmp_cleft       equ     tmp_gbyte+1
tmp_ptr         equ     tmp_cleft+1     ; 2 bytes
tmp_x           equ     tmp_ptr+2       ; 2 bytes
dragging        equ     tmp_x+2         ; 1 byte
last_cy         equ     dragging+1      ; 1 byte
tmp_dcol        equ     last_cy+1       ; 1 byte
deck_buf        equ     tmp_dcol+1      ; 52 bytes
stock_buf       equ     deck_buf+52     ; 24 bytes
waste_buf       equ     stock_buf+24    ; 24 bytes
tab_cards       equ     waste_buf+24    ; 7 * 20 = 140 bytes
tab_ys          equ     tab_cards+(7*MAX_COL_CARDS) ; 20 bytes
ws_end          equ     tab_ys+MAX_COL_CARDS
