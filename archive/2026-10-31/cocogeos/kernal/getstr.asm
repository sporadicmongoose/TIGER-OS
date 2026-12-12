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
                lda     <dispBufferOn
                pshs    a
                lda     #$80
                sta     <dispBufferOn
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
                sta     <dispBufferOn
                puls    a
                sta     ov_on
                puls    d
                std     <r4
                puls    d
                std     <r3
                puls    d
                std     <r2
                rts

;----------------------------------------------------------------------
; GetString
;----------------------------------------------------------------------
k_GetString     ldd     <r0
                std     gs_buf
                lda     <r1L
                sta     gs_flag
                lda     <r1H
                sta     gs_y
                lda     <r2L
                sta     gs_max
                lda     <r1H            ; show the text already there
                pshs    a
                adda    <baselineOffset
                sta     <r1H
                jsr     PutString
                puls    a
                sta     <r1H
                ldd     <r0             ; r0 is past the 0
                subd    gs_buf
                decb
                cmpb    gs_max
                bls     gs_l
                ldb     gs_max
gs_l            stb     gs_len
                ldd     <r11
                std     gs_x
                ldd     keyVector       ; RETURN goes there later
                std     gs_ret
                ldd     #gs_key
                std     keyVector
                ldd     #gs_fault
                std     StringFaultVec
                tst     gs_flag
                bpl     gs_p
                ldd     <r4
                std     StringFaultVec
gs_p            lda     <curHeight
                jsr     InitTextPrompt
                jmp     PromptOn

; the line is full (from PutChar): take no more characters
gs_fault        lda     gs_len
                sta     gs_max
                dec     gs_len
                rts

; keyVector while a string is typed
gs_key          jsr     PromptOff
                ldd     gs_x
                std     <r11
                lda     gs_y
                sta     <r1H
                lda     keyData
                bmi     gk_on
                cmpa    #CR
                lbeq    gk_cr
                cmpa    #BACKSPACE
                beq     gk_bs
                cmpa    #' '
                blo     gk_on
                ldb     gs_len
                cmpb    gs_max
                bhs     gk_on
                ldx     gs_buf          ; store it, then draw it
                abx
                sta     ,x
                pshs    a
                lbsr    gs_begin
                lda     <r1H
                adda    <baselineOffset
                sta     <r1H
                puls    a
                jsr     PutChar
                lbsr    gs_end
                inc     gs_len
                ldd     <r11
                std     gs_x
                ldx     gs_buf          ; keep it terminated
                ldb     gs_len
                abx
                clr     ,x
gk_on           jmp     PromptOn

gk_bs           ldb     gs_len          ; BACKSPACE: clear the last one
                beq     gk_on
                decb
                stb     gs_len
                ldx     gs_buf
                abx
                lda     ,x
                clr     ,x
                jsr     GetCharWidth
                ldb     <currentMode
                bitb    #SET_BOLD
                beq     gkb_w
                inca
gkb_w           tfr     a,b
                clra
                std     <r4             ; (width for now)
                ldd     gs_x
                subd    <r4
                std     gs_x
                std     <r3
                addd    <r4
                subd    #1
                std     <r4
                lda     gs_y
                sta     <r2L
                adda    <curHeight
                deca
                sta     <r2H
                bsr     gs_begin
                ldd     <curPattern
                pshs    d
                clra
                jsr     SetPattern
                jsr     Rectangle
                puls    d
                std     <curPattern
                bsr     gs_end
                bra     gk_on

gk_cr           ldd     #0              ; RETURN: done
                std     keyVector
                std     StringFaultVec
                ldx     gs_ret
                ldb     gs_len
                cmpx    #0
                beq     gkc_x
                jmp     ,x
gkc_x           rts

; draw as GEOS GetString does: ST_WRGS_FORE ($20) means front only; in a
; dialog, draw inside its protected box
gs_begin        lda     <dispBufferOn
                sta     gs_svdbo
                bita    #$20
                beq     gsb_1
                lda     #$A0
                sta     <dispBufferOn
gsb_1           lda     ov_on
                sta     gs_svov
                tst     db_on
                beq     gsb_x
                clr     ov_on
gsb_x           rts
gs_end          lda     gs_svdbo
                sta     <dispBufferOn
                lda     gs_svov
                sta     ov_on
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

; from MainLoop: wake those whose time is up
sl_run          ldu     #sl_tab
slr_lp          ldx     2,u
                beq     slr_nx
                ldd     ,u
                bne     slr_nx
                std     2,u             ; (D = 0) slot free again
                pshs    u
                jsr     ,x
                puls    u
slr_nx          leau    4,u
                cmpu    #sl_tab+SL_MAX*4
                blo     slr_lp
                rts

; state
pr_en           fcb     0
pr_vis          fcb     0
pr_h            fcb     8
pr_next         fdb     0
gs_buf          fdb     0
gs_x            fdb     0
gs_y            fcb     0
gs_len          fcb     0
gs_max          fcb     0
gs_flag         fcb     0
gs_ret         fdb     0
gs_svdbo        fcb     0
gs_svov         fcb     0
sl_tab          zmb     SL_MAX*4
