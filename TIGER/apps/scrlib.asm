; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; scrlib.asm - scrolling views (2026-12-28): the calls in
; include/scroll.inc, docs/scrolling.md. Included by a program for now (it
; needs "displib.inc"). Position independent; all state in the caller's
; record at U; no screen memory is touched.
;----------------------------------------------------------------------

; SCRL n: the call's number follows the LBSR
sc_call         pshs    d,x,y
                ldx     6,s
                ldb     ,x+
                stx     6,s             ; back past it
                leax    sc_tab,pcr
                abx
                stx     SCRL_TMP,u
                puls    d,x,y
                jmp     [SCRL_TMP,u]
sc_tab          lbra    sc_open
                lbra    sc_all
                lbra    sc_to
                lbra    sc_by
                lbra    sc_do
                lbra    sc_show
                lbra    sc_doclen
                lbra    sc_roll
                lbra    sc_redraw
                lbra    sc_bar
                lbra    sc_hit

sc_open         pshs    d,x,y
                lda     SCRL_FLAGS,u
                anda    #~SCRLF_NODM
                sta     SCRL_FLAGS,u
                ldb     SCRL_ORG,u
                ldx     SCRL_ORG+1,u
                lbsr    sc_limit
                stb     SCRL_ORG,u
                stx     SCRL_ORG+1,u
                bra     sal_1
sc_all          pshs    d,x,y
sal_1           lbsr    sc_whole
                lbsr    sc_white
                andcc   #$FE
                puls    d,x,y,pc

sc_redraw       pshs    d,x,y
                stx     SCRL_F,u    ; (SCRL_F, SCRL_E)
                lbsr    sc_white
                andcc   #$FE
                puls    d,x,y,pc

; -> SCRL_Q = the last place there is: the lines less the rows, 0 at least
sc_last         ldd     SCRL_DOC+1,u
                subb    SCRL_ROWS,u
                sbca    #0
                std     SCRL_Q+1,u
                lda     SCRL_DOC,u
                sbca    #0
                sta     SCRL_Q,u
                bpl     scl_x
                clr     SCRL_Q,u
                clr     SCRL_Q+1,u
                clr     SCRL_Q+2,u
scl_x           rts
; B:X = a line (signed) -> B:X limited to 0 .. the last place
sc_limit        pshs    b
                bsr     sc_last
                puls    b
                tstb
                bpl     sli_1
                clrb
                ldx     #0
sli_1           stb     SCRL_P,u
                stx     SCRL_P+1,u
                ldd     SCRL_Q+1,u      ; (the carry goes through the loads)
                subd    SCRL_P+1,u
                lda     SCRL_Q,u
                sbca    SCRL_P,u
                bhs     sli_2
                ldb     SCRL_Q,u        ; past it
                ldx     SCRL_Q+1,u
                rts
sli_2           ldb     SCRL_P,u
                rts

sc_doclen       pshs    d,x,y
                stb     SCRL_DOC,u
                stx     SCRL_DOC+1,u
                ldb     SCRL_ORG,u
                ldx     SCRL_ORG+1,u
                bra     sct_1
sc_by           pshs    d,x,y
                ldd     SCRL_ORG+1,u
                addd    2,s
                tfr     d,x
                lda     SCRL_ORG,u
                adca    1,s
                bvs     sct_end         ; (past the most there can be)
                tfr     a,b
                bra     sct_1
sct_end         ldb     #$7F
                ldx     #$FFFF
                bra     sct_1
sc_to           pshs    d,x,y
; B:X = the place wanted; the caller's D, X, Y on the stack
sct_1           bsr     sc_limit
                stb     SCRL_P,u
                stx     SCRL_P+1,u
                ldd     SCRL_P+1,u      ; how far
                subd    SCRL_ORG+1,u
                std     SCRL_TMP+1,u
                lda     SCRL_P,u
                sbca    SCRL_ORG,u
                sta     SCRL_TMP,u
                ora     SCRL_TMP+1,u
                ora     SCRL_TMP+2,u
                beq     sct_x           ; (A = 0: as it was)
                ldb     SCRL_P,u
                stb     SCRL_ORG,u
                stx     SCRL_ORG+1,u
                bsr     sc_whole
                ldd     SCRL_TMP,u      ; -128 to 127: moved (a page or more
                beq     sct_2           ;   is drawn there too)
                addd    #1
                bne     sct_a
                ldb     SCRL_TMP+2,u
                bmi     sct_m
                bra     sct_a
sct_2           ldb     SCRL_TMP+2,u
                bpl     sct_m
sct_a           lbsr    sc_white
                bra     sct_y
sct_m           lbsr    sc_move
sct_y           lda     #1
sct_x           sta     ,s              ; (in the D kept)
                andcc   #$FE
                puls    d,x,y,pc

; every row of it
sc_whole        clr     SCRL_F,u
                pshs    a
                lda     SCRL_ROWS,u
                deca
                sta     SCRL_E,u
                puls    a,pc

; A = the action
sc_do           pshs    d,x,y
                cmpa    #SCRLA_TOP
                blo     sdo_l
                bne     sct_end
                clrb
                ldx     #0
                bra     sct_1
sdo_l           ldb     #1              ; a line, or the rows but one
                bita    #2
                beq     sdo_1
                ldb     SCRL_ROWS,u
                decb
                bne     sdo_1
                incb
sdo_1           bita    #1
                bne     sdo_2
                negb                    ; back: -n (n is 255 at most)
                lda     #$FF
                tfr     d,x
                tfr     a,b
                bra     sdo_g
sdo_2           clra
                tfr     d,x
                clrb
sdo_g           lbsr    sc_by           ; (A its answer)
                bra     ssh_y

; B:X = a line
sc_show         pshs    d,x,y
                stb     SCRL_P,u
                stx     SCRL_P+1,u
                ldd     SCRL_P+1,u
                subd    SCRL_ORG+1,u
                std     SCRL_TMP+1,u
                lda     SCRL_P,u
                sbca    SCRL_ORG,u
                blo     ssh_t           ; above: it is the first
                bne     ssh_b
                ldd     SCRL_TMP+1,u
                tsta
                bne     ssh_b
                cmpb    SCRL_ROWS,u
                blo     ssh_0           ; showing
ssh_b           ldd     SCRL_P+1,u      ; below: it is the last
                subb    SCRL_ROWS,u
                sbca    #0
                pshs    cc
                addd    #1
                tfr     d,x
                ldb     SCRL_P,u
                bcc     ssh_c
                incb
ssh_c           lda     ,s+             ; (the borrow)
                bita    #1
                beq     ssh_t2
                decb
                bra     ssh_t2
ssh_t           ldb     SCRL_P,u
                ldx     SCRL_P+1,u
ssh_t2          lbsr    sc_to
                bra     ssh_y
ssh_0           clra
ssh_y           sta     ,s
                andcc   #$FE
                puls    d,x,y,pc

; for the scroll bar: both halved until they fit in a byte
sc_bar          pshs    x
                ldb     SCRL_ORG,u
                ldx     SCRL_ORG+1,u
                stb     SCRL_P,u
                stx     SCRL_P+1,u
                lbsr    sc_last
scb_1           ldd     SCRL_Q,u
                beq     scb_x
                leax    SCRL_P,u
                bsr     sc_half
                bsr     sch_q
                bra     scb_1
scb_x           lda     SCRL_P+2,u
                ldb     SCRL_Q+2,u
                andcc   #$FE
                puls    x,pc
sch_q           leax    SCRL_Q,u
sc_half         lsr     ,x
                ror     1,x
                ror     2,x
                rts
sc_hit          pshs    d,x,y
                cmpa    #$FF
                beq     ssh_0
                lbsr    sc_last         ; the last halved as sc_bar did, the
                clr     SCRL_TMP,u      ;   position doubled as often
sch_1           ldd     SCRL_Q,u
                beq     sch_2
                bsr     sch_q
                inc     SCRL_TMP,u
                bra     sch_1
sch_2           lda     ,s
                cmpa    SCRL_Q+2,u      ; the bar's end: the very last
                lbhs    sct_end
                clr     SCRL_P,u
                clr     SCRL_P+1,u
                sta     SCRL_P+2,u
sch_3           dec     SCRL_TMP,u
                bmi     sch_4
                lsl     SCRL_P+2,u
                rol     SCRL_P+1,u
                rol     SCRL_P,u
                bra     sch_3
sch_4           ldb     SCRL_P,u
                ldx     SCRL_P+1,u
                lbra    sct_1

; A = rows (+ up), X = the first row and the last
sc_roll         pshs    d,x,y
                stx     SCRL_F,u
                tfr     a,b
                sex
                bsr     sc_move
                andcc   #$FE
                puls    d,x,y,pc

;----------------------------------------------------------------------
; B = rows (signed, + up): the rows SCRL_F..SCRL_E moved, those left free drawn
;----------------------------------------------------------------------
sc_move         stb     SCRL_N,u
                lbeq    scm_x
                bpl     scm_1
                negb
scm_1           stb     SCRL_TMP,u      ; how many rows
                lda     SCRL_E,u
                suba    SCRL_F,u
                cmpa    SCRL_TMP,u      ; none would stay
                blo     sc_white
                lda     SCRL_FLAGS,u
                bita    #SCRLF_DRAW|SCRLF_NODM
                bne     sc_white
                lda     SCRL_LH,u       ; 127 dots at most
                mul
                tsta
                bne     sc_white
                tstb
                bmi     sc_white
                tst     SCRL_N,u
                bpl     scm_2
                negb
scm_2           stb     SCRL_ND,u
                lda     SCRL_L+1,u      ; whole bytes
                bita    #7
                bne     sc_white
                lda     SCRL_R+1,u
                coma
                bita    #7
                bne     sc_white
                jsr     TempHideMouse
                ldd     SCRL_F,u
                bsr     sc_area
                clra
                jsr     SetPattern
                lda     SCRL_ND,u
                DM      DM_SCROLL
                bcs     scm_no
                lda     SCRL_F,u        ; the rows left free: at the end
                ldb     SCRL_E,u        ;   (up) or the start (down)
                tst     SCRL_N,u
                bmi     scm_dn
                tfr     b,a
                suba    SCRL_TMP,u
                inca
                bra     sc_ask
scm_dn          tfr     a,b
                addb    SCRL_TMP,u
                decb
                bra     sc_ask
scm_no          lda     SCRL_FLAGS,u    ; not to be had: not asked for again
                ora     #SCRLF_NODM     ;   (it would be a disk's time each)
                sta     SCRL_FLAGS,u
; the rows SCRL_F..SCRL_E white, and drawn
sc_white        jsr     TempHideMouse
                ldd     SCRL_F,u
                bsr     sc_area
                clra
                jsr     SetPattern
                jsr     Rectangle
                ldd     SCRL_F,u
; A..B: the program's routine
sc_ask          std     SCRL_F,u    ; (SCRL_F, SCRL_E)
                pshs    a
                tfr     a,b
                clra
                addd    SCRL_ORG+1,u
                tfr     d,x
                ldb     SCRL_ORG,u
                adcb    #0
                ldy     SCRL_USER,u
                puls    a
                pshs    u
                jsr     [SCRL_DRAW,u]
                puls    u
scm_x           rts

; A..B = rows -> r2L/r2H, r3/r4: their part of the view
sc_area         pshs    b
                ldb     SCRL_LH,u
                mul
                addb    SCRL_T,u
                stb     <r2L
                puls    a
                inca
                ldb     SCRL_LH,u
                mul
                addb    SCRL_T,u
                decb
                stb     <r2H
                ldd     SCRL_L,u
                std     <r3
                ldd     SCRL_R,u
                std     <r4
                rts
