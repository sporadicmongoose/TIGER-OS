; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tasknear.inc - what of the task bar must be near (2026-12-30): in the Window
; Manager (winmgr.asm), so it is in memory just when the bar shows, and the
; deskTop's pool stays whole (a stock 64K has not a page to spare: one more, and
; the UI Library found no room). It only looks whether there is something to
; do; what draws and what a click does is taskfar.asm, the first of the
; system's own pieces (SysPiece, docs/kernal-parts.md).
;
; The bar: the emblem (the start menu) and a button for each window. Black: the
; front one; no outline: minimized. A click: to the front, back from minimized,
; or minimized if it is in front (WF_MIN).
;
; tb_bar: A = 0: once a pass; 1: the button. Carry set: it was the bar's
;----------------------------------------------------------------------
tb_bar          tst     barRows         ; (none: a floppy's stock 64K)
                beq     tb_x
                tsta
                bne     tb_btn
                lda     <k_ticks+1      ; four times a second is enough
                suba    b_vars+V_LAST,pcr
                cmpa    #15
                blo     tb_x
                lda     <k_ticks+1
                sta     b_vars+V_LAST,pcr
                bsr     b_hid
                bcc     tb_1
                clr     b_vars+V_DRAWN,pcr ; (drawn anew when it shows again)
                bra     tb_x
tb_1            bsr     b_sum           ; D = a sum over all that shows
                cmpd    b_vars+V_SUM,pcr
                bne     tb_2
                tst     b_vars+V_DRAWN,pcr
                bne     tb_x
tb_2            std     b_vars+V_SUM,pcr
                ldb     #1
                stb     b_vars+V_DRAWN,pcr
                ldb     #TF_DRAW
                bsr     tb_far
tb_x            andcc   #$FE
                rts

tb_btn          tst     <mouseData
                bpl     tb_prs
                lda     b_vars+V_TOOK,pcr ; let go: ours if the press was
                beq     tb_x
                clr     b_vars+V_TOOK,pcr
                bra     tb_mine
tb_prs          clr     b_vars+V_TOOK,pcr
                ldb     scrHeight
                subb    #ROWS
                cmpb    <mouseYPos
                bhi     tb_x
                bsr     b_hid
                bcs     tb_x
                inc     b_vars+V_TOOK,pcr
                ldb     #TF_CLICK
                bsr     tb_far
tb_mine         orcc    #1
                rts

; the far part's routine B, X = the variables
tb_far          leax    b_vars,pcr
                lda     #TB_PIECE
                jmp     SysPiece

; carry set: the bar doesn't show now: no windows, or something lies over the
; screen that will put back what was under it
b_hid           lda     da_h
                inca
                bne     bh_y
                lda     db_on
                ora     menuNumber
                bne     bh_y
                andcc   #$FE
                rts
bh_y            orcc    #1
                rts

; D = a sum over what the bar shows: the front window, every window's state,
; flags and title
b_sum           lbsr    z_front
                bcc     bs_0
                ldy     #0
bs_0            tfr     y,x
                leay    mod_end+V_WIN,pcr
                lda     #MAXW
                pshs    a
bs_1            ldd     W_STATE,y       ; (and W_FLAGS)
                leax    d,x
                leau    W_TITLE,y
                ldb     #17
                pshs    b
bs_2            tfr     x,d
                aslb
                rola
                adcb    #0
                eorb    ,u+
                tfr     d,x
                dec     ,s
                bne     bs_2
                leas    1,s
                leay    W_LEN,y
                dec     ,s
                bne     bs_1
                leas    1,s
                tfr     x,d
                eorb    minutes         ; (its clock)
                rts

b_vars          zmb     V_SIZE
