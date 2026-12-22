; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; getstr.asm - GEOS text input and timing (high part): GetString,
; InitTextPrompt, PromptOn, PromptOff, GetNextChar, Sleep.
;
; GetString: r0 = buffer (its text is shown first and can be edited;
; room for r2L characters plus the 0), r11 = x, r1H = top of the text
; (GEOS: "1 above the underline" minus the baseline), r2L = maximum
; length, r1L bit 7: r4 = routine for a full line (else the line just
; stops taking characters). keyVector = routine for RETURN; it is called
; with B = length and keyVector cleared. Typing and BACKSPACE (the left
; arrow) are handled through keyVector meanwhile; the buffer always stays
; zero-terminated.
;
; The text prompt is a blinking 1-pixel bar (an XOR on the front screen;
; on the C64 it is sprite 1), height from InitTextPrompt, at the input
; position. It blinks from MainLoop, every PR_RATE frames.
;
; Sleep: r0 = frames. The rest of the calling routine runs that much
; later from MainLoop; Sleep itself returns to the caller's caller (as on
; the C64). Up to SL_MAX sleepers.
;----------------------------------------------------------------------

PR_RATE         equ     30
SL_MAX          equ     8

; start-up state of the high-part variables
hi_init         ldx     #sl_tab
hii_lp          clr     ,x+
                cmpx    #sl_tab+SL_MAX*4
                blo     hii_lp
                clr     sl_any
                clr     sl_any+1
                clr     pr_en
                clr     pr_vis
                lda     #8
                sta     pr_h
                clr     db_on
                rts

;----------------------------------------------------------------------
; The prompt
;----------------------------------------------------------------------
k_InitTextPrompt
                inca                    ; A = height - 1
                sta     pr_h
                rts

k_PromptOn      tst     pr_vis
                bne     pon_t
                bsr     pr_draw
                lda     #1
                sta     pr_vis
pon_t           lda     #$80
                sta     pr_en
                ldd     <k_ticks
                addd    #PR_RATE
                std     pr_next
                rts

k_PromptOff     clr     pr_en
                tst     pr_vis
                beq     pof_x
                clr     pr_vis
                bra     pr_draw
pof_x           rts

; from MainLoop: blink
pr_tick         tst     pr_en
                bpl     prt_x
                ldd     <k_ticks
                subd    pr_next
                bmi     prt_x
                ldd     pr_next
                addd    #PR_RATE
                std     pr_next
                lda     pr_vis
                eora    #1
                sta     pr_vis
                bra     pr_draw
prt_x           rts

; XOR the bar at (gs_x, gs_y) on the front screen (also inside a
; protected box: it is the box's own cursor). Keeps r2-r4.
pr_draw         ldd     <r2
                pshs    d
                ldd     <r3
                pshs    d
                ldd     <r4
                pshs    d
                lda     ov_on
                pshs    a
                clr     ov_on
                lda     gs_y
                sta     <r2L
                adda    pr_h
                bcs     prd_cap
                deca
                cmpa    #SCR_HEIGHT-1
                bls     prd_y
prd_cap         lda     #SCR_HEIGHT-1
prd_y           sta     <r2H
                ldd     gs_x
                std     <r3
                std     <r4
                jsr     InvertRectangle
                puls    a
                sta     ov_on
                puls    d
                std     <r4
                puls    d
                std     <r3
                puls    d
                std     <r2
                rts

; GetNextChar: A = next key from the buffer, 0 if none
k_GetNextChar   lbsr    kb_get
                bne     gnc_x
                clra
gnc_x           rts

;----------------------------------------------------------------------
; Sleep
;----------------------------------------------------------------------
k_Sleep         puls    x               ; where to carry on
                ldu     #sl_tab
ksl_f           ldd     2,u
                beq     ksl_put
                leau    4,u
                cmpu    #sl_tab+SL_MAX*4
                blo     ksl_f
                rts                     ; no room: dropped
ksl_put         pshs    cc
                orcc    #CC_I
                ldd     <r0
                std     ,u
                stx     2,u
                stx     sl_any          ; (2026-12-22) a sleeper to look for
                puls    cc
                rts                     ; to the caller's caller

; from the 60 Hz interrupt: count the sleepers down
sl_tick         ldu     #sl_tab
slt_lp          ldd     2,u
                beq     slt_nx
                ldd     ,u
                beq     slt_nx
                subd    #1
                std     ,u
slt_nx          leau    4,u
                cmpu    #sl_tab+SL_MAX*4
                blo     slt_lp
                rts

; from MainLoop: wake those whose time is up. (2026-12-22) With no one
; asleep the table is not walked: the walk was about a quarter of an idle
; MainLoop's time. sl_any is set by Sleep, and here by each one still asleep.
sl_run          ldx     sl_any
                beq     slr_x
                ldx     #0
                stx     sl_any
                ldu     #sl_tab
slr_lp          ldx     2,u
                beq     slr_nx
                ldd     ,u
                beq     slr_due
                stx     sl_any          ; still asleep
                bra     slr_nx
slr_due         std     2,u             ; (D = 0) slot free again
                pshs    u
                jsr     ,x
                puls    u
slr_nx          leau    4,u
                cmpu    #sl_tab+SL_MAX*4
                blo     slr_lp
slr_x           rts

; state
pr_en           fcb     0
pr_vis          fcb     0
pr_h            fcb     8
pr_next         fdb     0
sl_tab          zmb     SL_MAX*4
sl_any          fdb     0               ; not 0: someone may be asleep
gs_x            fdb     0               ; where the text cursor is (GetString
gs_y            fcb     0               ;   sets it; the Toolkit since 0.522)
