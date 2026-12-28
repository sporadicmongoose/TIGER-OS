; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; scrlib.asm - scrolling views (2026-12-28): the calls in
; include/scroll.inc, docs/scrolling.md. Included by a program for now (it
; needs "displib.inc"). Position independent; all state in the caller's
; record at U; no screen memory is touched.
;----------------------------------------------------------------------

; SC n: the call's number follows the LBSR
sc_call         pshs    d,x,y
                ldx     6,s
                ldb     ,x+
                stx     6,s             ; back past it
                leax    sc_tab,pcr
                abx
                stx     SC_TMP,u
                puls    d,x,y
                jmp     [SC_TMP,u]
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
                lda     SC_FLAGS,u
                anda    #~SCF_NODM
                sta     SC_FLAGS,u
                ldb     SC_ORG,u
                ldx     SC_ORG+1,u
                lbsr    sc_limit
                stb     SC_ORG,u
                stx     SC_ORG+1,u
                bra     sal_1
sc_all          pshs    d,x,y
sal_1           lbsr    sc_whole
                lbsr    sc_white
                andcc   #$FE
                puls    d,x,y,pc

sc_redraw       pshs    d,x,y
                stx     SC_F,u          ; (SC_F, SC_E)
                lbsr    sc_white
                andcc   #$FE
                puls    d,x,y,pc

; -> SC_Q = the last place there is: the lines less the rows, 0 at least
sc_last         ldd     SC_DOC+1,u
                subb    SC_ROWS,u
                sbca    #0
                std     SC_Q+1,u
                lda     SC_DOC,u
                sbca    #0
                sta     SC_Q,u
                bpl     scl_x
                clr     SC_Q,u
                clr     SC_Q+1,u
                clr     SC_Q+2,u
scl_x           rts
; B:X = a line (signed) -> B:X limited to 0 .. the last place
sc_limit        pshs    b
                bsr     sc_last
                puls    b
                tstb
                bpl     sli_1
                clrb
                ldx     #0
sli_1           stb     SC_P,u
                stx     SC_P+1,u
                ldd     SC_Q+1,u        ; (the carry goes through the loads)
                subd    SC_P+1,u
                lda     SC_Q,u
                sbca    SC_P,u
                bhs     sli_2
                ldb     SC_Q,u          ; past it
                ldx     SC_Q+1,u
                rts
sli_2           ldb     SC_P,u
                rts

sc_doclen       pshs    d,x,y
                stb     SC_DOC,u
                stx     SC_DOC+1,u
                ldb     SC_ORG,u
                ldx     SC_ORG+1,u
                bra     sct_1
sc_by           pshs    d,x,y
                ldd     SC_ORG+1,u
                addd    2,s
                tfr     d,x
                lda     SC_ORG,u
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
                stb     SC_P,u
                stx     SC_P+1,u
                ldd     SC_P+1,u        ; how far
                subd    SC_ORG+1,u
                std     SC_TMP+1,u
                lda     SC_P,u
                sbca    SC_ORG,u
                sta     SC_TMP,u
                ora     SC_TMP+1,u
                ora     SC_TMP+2,u
                beq     sct_x           ; (A = 0: as it was)
                ldb     SC_P,u
                stb     SC_ORG,u
                stx     SC_ORG+1,u
                bsr     sc_whole
                ldd     SC_TMP,u        ; -128 to 127: moved (a page or more
                beq     sct_2           ;   is drawn there too)
                addd    #1
                bne     sct_a
                ldb     SC_TMP+2,u
                bmi     sct_m
                bra     sct_a
sct_2           ldb     SC_TMP+2,u
                bpl     sct_m
sct_a           lbsr    sc_white
                bra     sct_y
sct_m           lbsr    sc_move
sct_y           lda     #1
sct_x           sta     ,s              ; (in the D kept)
                andcc   #$FE
                puls    d,x,y,pc

; every row of it
sc_whole        clr     SC_F,u
                pshs    a
                lda     SC_ROWS,u
                deca
                sta     SC_E,u
                puls    a,pc

; A = the action
sc_do           pshs    d,x,y
                cmpa    #SCA_TOP
                blo     sdo_l
                bne     sct_end
                clrb
                ldx     #0
                bra     sct_1
sdo_l           ldb     #1              ; a line, or the rows but one
                bita    #2
                beq     sdo_1
                ldb     SC_ROWS,u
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
                stb     SC_P,u
                stx     SC_P+1,u
                ldd     SC_P+1,u
                subd    SC_ORG+1,u
                std     SC_TMP+1,u
                lda     SC_P,u
                sbca    SC_ORG,u
                blo     ssh_t           ; above: it is the first
                bne     ssh_b
                ldd     SC_TMP+1,u
                tsta
                bne     ssh_b
                cmpb    SC_ROWS,u
                blo     ssh_0           ; showing
ssh_b           ldd     SC_P+1,u        ; below: it is the last
                subb    SC_ROWS,u
                sbca    #0
                pshs    cc
                addd    #1
                tfr     d,x
                ldb     SC_P,u
                bcc     ssh_c
                incb
ssh_c           lda     ,s+             ; (the borrow)
                bita    #1
                beq     ssh_t2
                decb
                bra     ssh_t2
ssh_t           ldb     SC_P,u
                ldx     SC_P+1,u
ssh_t2          lbsr    sc_to
                bra     ssh_y
ssh_0           clra
ssh_y           sta     ,s
                andcc   #$FE
                puls    d,x,y,pc

; for the scroll bar: both halved until they fit in a byte
sc_bar          pshs    x
                ldb     SC_ORG,u
                ldx     SC_ORG+1,u
                stb     SC_P,u
                stx     SC_P+1,u
                lbsr    sc_last
scb_1           ldd     SC_Q,u
                beq     scb_x
                leax    SC_P,u
                bsr     sc_half
                bsr     sch_q
                bra     scb_1
scb_x           lda     SC_P+2,u
                ldb     SC_Q+2,u
                andcc   #$FE
                puls    x,pc
sch_q           leax    SC_Q,u
sc_half         lsr     ,x
                ror     1,x
                ror     2,x
                rts
sc_hit          pshs    d,x,y
                cmpa    #$FF
                beq     ssh_0
                lbsr    sc_last         ; the last halved as sc_bar did, the
                clr     SC_TMP,u        ;   position doubled as often
sch_1           ldd     SC_Q,u
                beq     sch_2
                bsr     sch_q
                inc     SC_TMP,u
                bra     sch_1
sch_2           lda     ,s
                cmpa    SC_Q+2,u        ; the bar's end: the very last
                lbhs    sct_end
                clr     SC_P,u
                clr     SC_P+1,u
                sta     SC_P+2,u
sch_3           dec     SC_TMP,u
                bmi     sch_4
                lsl     SC_P+2,u
                rol     SC_P+1,u
                rol     SC_P,u
                bra     sch_3
sch_4           ldb     SC_P,u
                ldx     SC_P+1,u
                lbra    sct_1

; A = rows (+ up), X = the first row and the last
sc_roll         pshs    d,x,y
                stx     SC_F,u
                tfr     a,b
                sex
                bsr     sc_move
                andcc   #$FE
                puls    d,x,y,pc

;----------------------------------------------------------------------
; B = rows (signed, + up): the rows SC_F..SC_E moved, those left free drawn
;----------------------------------------------------------------------
sc_move         stb     SC_N,u
                lbeq    scm_x
                bpl     scm_1
                negb
scm_1           stb     SC_TMP,u        ; how many rows
                lda     SC_E,u
                suba    SC_F,u
                cmpa    SC_TMP,u        ; none would stay
                blo     sc_white
                lda     SC_FLAGS,u
                bita    #SCF_DRAW|SCF_NODM
                bne     sc_white
                lda     SC_LH,u         ; 127 dots at most
                mul
                tsta
                bne     sc_white
                tstb
                bmi     sc_white
                tst     SC_N,u
                bpl     scm_2
                negb
scm_2           stb     SC_ND,u
                lda     SC_L+1,u        ; whole bytes
                bita    #7
                bne     sc_white
                lda     SC_R+1,u
                coma
                bita    #7
                bne     sc_white
                jsr     TempHideMouse
                ldd     SC_F,u
                bsr     sc_area
                clra
                jsr     SetPattern
                lda     SC_ND,u
                DM      DM_SCROLL
                bcs     scm_no
                lda     SC_F,u          ; the rows left free: at the end
                ldb     SC_E,u          ;   (up) or the start (down)
                tst     SC_N,u
                bmi     scm_dn
                tfr     b,a
                suba    SC_TMP,u
                inca
                bra     sc_ask
scm_dn          tfr     a,b
                addb    SC_TMP,u
                decb
                bra     sc_ask
scm_no          lda     SC_FLAGS,u      ; not to be had: not asked for again
                ora     #SCF_NODM       ;   (it would be a disk's time each)
                sta     SC_FLAGS,u
; the rows SC_F..SC_E white, and drawn
sc_white        jsr     TempHideMouse
                ldd     SC_F,u
                bsr     sc_area
                clra
                jsr     SetPattern
                jsr     Rectangle
                ldd     SC_F,u
; A..B: the program's routine
sc_ask          std     SC_F,u          ; (SC_F, SC_E)
                pshs    a
                tfr     a,b
                clra
                addd    SC_ORG+1,u
                tfr     d,x
                ldb     SC_ORG,u
                adcb    #0
                ldy     SC_USER,u
                puls    a
                pshs    u
                jsr     [SC_DRAW,u]
                puls    u
scm_x           rts

; A..B = rows -> r2L/r2H, r3/r4: their part of the view
sc_area         pshs    b
                ldb     SC_LH,u
                mul
                addb    SC_T,u
                stb     <r2L
                puls    a
                inca
                ldb     SC_LH,u
                mul
                addb    SC_T,u
                decb
                stb     <r2H
                ldd     SC_L,u
                std     <r3
                ldd     SC_R,u
                std     <r4
                rts
