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
                ldd     SC_ORG,u
                lbsr    sc_limit
                std     SC_ORG,u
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

; -> D = the last place there is
sc_last         ldd     SC_DOC,u
                subb    SC_ROWS,u
                sbca    #0
                bpl     scl_x
                clra
                clrb
scl_x           rts
; D = a line (signed) -> limited to 0 .. the last place
sc_limit        tsta
                bpl     sli_1
                clra
                clrb
sli_1           pshs    d
                bsr     sc_last
                cmpd    ,s
                blo     sli_2
                ldd     ,s
sli_2           leas    2,s
                rts

sc_doclen       std     SC_DOC,u
                pshs    d
                ldd     SC_ORG,u
                bra     sct_1
sc_by           pshs    d               ; (D kept but for A)
                addd    SC_ORG,u
                bvc     sct_1           ; (past 32767: the end)
                ldd     #$7FFF
                bra     sct_1
sc_to           pshs    d
sct_1           pshs    x,y
                bsr     sc_limit
                tfr     d,x
                subd    SC_ORG,u        ; how far
                beq     sct_x           ; (A = 0: as it was)
                stx     SC_ORG,u
                bsr     sc_whole
                tsta                    ; -128 to 127: moved (a page or
                beq     sct_2           ;   more is drawn there too)
                inca
                bne     sct_a
                tstb
                bmi     sct_m
                bra     sct_a
sct_2           tstb
                bpl     sct_m
sct_a           lbsr    sc_white
                bra     sct_y
sct_m           lbsr    sc_move
sct_y           lda     #1
sct_x           sta     4,s             ; (in the D kept)
                andcc   #$FE
                puls    x,y
                puls    d,pc

; every row of it
sc_whole        clr     SC_F,u
                pshs    a
                lda     SC_ROWS,u
                deca
                sta     SC_E,u
                puls    a,pc

; A = the action
sc_do           pshs    d
                cmpa    #SCA_TOP
                bhs     sdo_e
                ldb     #1              ; a line, or the rows but one
                bita    #2
                beq     sdo_1
                ldb     SC_ROWS,u
                decb
                bne     sdo_1
                incb
sdo_1           bita    #1
                bne     sdo_dn
                clra
                nega
                negb
                sbca    #0
                bra     sdo_go
sdo_dn          clra
sdo_go          bsr     sc_by
                bra     sdo_x
sdo_e           beq     sdo_t
                ldd     #$7FFF
                bra     sdo_to
sdo_t           clra
                clrb
sdo_to          bsr     sc_to
sdo_x           sta     ,s
                puls    d,pc

; D = a line
sc_show         pshs    d
                cmpd    SC_ORG,u
                blo     ssh_to          ; above: it is the first
                subd    SC_ORG,u
                subb    SC_ROWS,u
                sbca    #0
                blo     ssh_0           ; showing
                addd    SC_ORG,u        ; below: it is the last
                addd    #1
ssh_to          lbsr    sc_to
                bra     sdo_x
ssh_0           clr     ,s
                andcc   #$FE
                puls    d,pc

; for the scroll bar: both halved until they fit in a byte
sc_bar          pshs    x
                ldd     SC_ORG,u
                std     SC_TMP,u
                lbsr    sc_last
scb_1           tsta
                beq     scb_x
                lsra
                rorb
                lsr     SC_TMP,u
                ror     SC_TMP+1,u
                bra     scb_1
scb_x           lda     SC_TMP+1,u
                andcc   #$FE
                puls    x,pc
sc_hit          pshs    d
                cmpa    #$FF
                beq     ssh_0
                lbsr    sc_last         ; the last halved as sc_bar did, the
                pshs    d               ;   position doubled as often
                clr     ,-s             ; (0,s, 1,s the last; 0,s: times)
sch_1           lda     1,s
                beq     sch_2
                lsr     1,s
                ror     2,s
                inc     ,s
                bra     sch_1
sch_2           lda     3,s
                cmpa    2,s             ; the bar's end: the very last
                bhs     sch_e
                tfr     a,b
                clra
sch_3           dec     ,s
                bmi     sch_4
                lslb
                rola
                bra     sch_3
sch_e           ldd     #$7FFF
sch_4           leas    3,s
                bra     ssh_to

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
sc_ask          pshs    d
                tfr     a,b
                clra
                addd    SC_ORG,u
                tfr     d,x
                ldy     SC_USER,u
                puls    d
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
