; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; conlib.asm - the Console (2026-12-22): the calls in include/conlib.inc,
; docs/console.md. Included by a program for now (it needs "tiger4.inc"
; and "displib.inc"); the system makes it a module of its own later.
; Position independent; all state in the caller's record at U.
;----------------------------------------------------------------------

; CN n: the call's number follows the LBSR
cn_call         pshs    d,x,y
                ldx     6,s             ; the return address: the number
                ldb     ,x+
                stx     6,s             ; back past it
                leax    cn_tab,pcr
                abx
                stx     CN_TMP,u
                puls    d,x,y
                jmp     [CN_TMP,u]
cn_tab          lbra    cn_open
                lbra    cn_close
                lbra    cn_cls
                lbra    cn_putc
                lbra    cn_puts
                lbra    cn_putn
                lbra    cn_puthex
                lbra    cn_goto
                lbra    cn_nl
                lbra    cn_tab_to
                lbra    cn_edit
                lbra    cn_key
                lbra    cn_insert
                lbra    cn_cursor
                lbra    cn_setline
                lbra    cn_flushc
                lbra    cn_mode
                lbra    cn_fit

;----------------------------------------------------------------------
; Opening, the cursor
;----------------------------------------------------------------------
cn_open         pshs    d,x
                clr     CN_FLAGS,u
                clr     CN_VIEW+SCRL_FLAGS,u
                clr     CN_PLEN,u
                ldd     #$FFFF
                std     CN_HPOS,u
                ldd     #0
                std     CN_HUSED,u
                lda     CN_LH,u
                cmpa    #8
                bhs     co_lh
                lda     #9
                sta     CN_LH,u
co_lh           lda     CN_CW,u         ; (no cell width: TIGER 4's)
                bne     co_cw
                lda     #4
                sta     CN_CW,u
co_cw           lda     #CNF_OPEN
                sta     CN_FLAGS,u
                puls    d,x
cn_cls          pshs    d,x,y
                lbsr    cn_begin
                clr     CN_PLEN,u
                lbsr    cs_cls
                bsr     cn_blank
                clr     CN_X,u
                clr     CN_Y,u
                lda     CN_FLAGS,u
                anda    #~CNF_WRAP
                sta     CN_FLAGS,u
                lbsr    cn_end
                puls    d,x,y,pc

; the window white, and where it is, for CN_MODE and CN_FIT
cn_blank        clra
                jsr     SetPattern
                lbsr    cn_area
                lda     <r2L
                sta     CN_WT,u
                lda     <r2H
                sta     CN_WB,u
                ldd     <r3
                std     CN_WL,u
                ldd     <r4
                std     CN_WR,u
                jsr     Rectangle
                rts

cn_close        pshs    d,x,y
                lbsr    cn_begin
                lbsr    cn_flush0
                lda     CN_FLAGS,u
                anda    #~(CNF_EDIT|CNF_WANT|CNF_OPEN)
                sta     CN_FLAGS,u
                puls    d,x,y,pc

cn_cursor       pshs    d,x,y
                lbsr    cn_begin
                lbsr    cn_flush0
                lda     ,s
                ldb     CN_FLAGS,u
                andb    #~CNF_WANT
                tsta
                beq     ccu_s
                orb     #CNF_WANT
ccu_s           stb     CN_FLAGS,u
                lbsr    cn_end
                puls    d,x,y,pc

; before drawing: the pointer and the cursor off
cn_begin        jsr     TempHideMouse
cn_curoff       lda     CN_FLAGS,u
                bita    #CNF_CURON
                beq     cb_x
                anda    #~CNF_CURON
                sta     CN_FLAGS,u
                bra     cn_curinv
cb_x            rts
; after: the cursor back if it is wanted
cn_end          lda     CN_FLAGS,u
                bita    #CNF_WANT
                beq     cb_x
                bita    #CNF_CURON
                bne     cb_x
                ora     #CNF_CURON
                sta     CN_FLAGS,u
; the cursor's cell inverted (in the input line, or at the output's place)
cn_curinv       lda     CN_FLAGS,u
                bita    #CNF_EDIT
                beq     cci_o
                lda     CN_PCOL,u
                adda    CN_LPOS,u
                ldb     CN_PROW,u
                bra     cci_d
cci_o           lda     CN_X,u
                ldb     CN_Y,u
cci_d           cmpa    CN_COLS,u       ; (past the last column: the last)
                blo     cci_c
                lda     CN_COLS,u
                deca
cci_c           lbsr    cn_cell         ; r2, r3, r4: the cell
                jmp     InvertRectangle

; A = a column, B = a row -> r2L/r2H, r3/r4: that cell; D = its x
cn_cell         pshs    a
                lda     CN_LH,u
                mul
                addb    CN_TOP,u
                stb     <r2L
                addb    CN_LH,u
                decb
                stb     <r2H
                puls    a
                bsr     cn_colx
                std     <r3
                addb    CN_CW,u         ; r4 = x + CW - 1
                adca    #0
                subd    #1
                std     <r4
                ldd     <r3
                rts

; A = a column -> D = its x
cn_colx         ldb     CN_CW,u
                mul
                addd    CN_LEFT,u
                rts

; r2L/r2H, r3/r4: the whole window
cn_area         lda     CN_TOP,u
                sta     <r2L
                lda     CN_ROWS,u
                ldb     CN_LH,u
                mul
                addb    CN_TOP,u
                decb
                stb     <r2H
                ldd     CN_LEFT,u
                std     <r3
                lda     CN_COLS,u
                bsr     cn_colx
                subd    #1
                std     <r4
                rts

;----------------------------------------------------------------------
; Output
;----------------------------------------------------------------------
cn_goto         pshs    d,x,y
                lbsr    cn_begin
                lbsr    cn_flush0
                ldd     ,s
                cmpa    CN_COLS,u
                blo     cg_a
                lda     CN_COLS,u
                deca
cg_a            cmpb    CN_ROWS,u
                blo     cg_b
                ldb     CN_ROWS,u
                decb
cg_b            sta     CN_X,u
                stb     CN_Y,u
                lda     CN_FLAGS,u
                anda    #~CNF_WRAP
                sta     CN_FLAGS,u
                lbsr    cn_end
                puls    d,x,y,pc

cn_nl           pshs    a
                lda     #CR
                bsr     cn_putc
                puls    a,pc
cn_putc         pshs    x
                ldx     CN_OUTV,u       ; redirected
                beq     cpc_s
                jsr     ,x
                puls    x,pc
cpc_s           puls    x
                pshs    d,x,y
                lbsr    cn_begin
                lda     ,s
                bsr     cn_put1
                lbsr    cn_end
                puls    d,x,y,pc

; one character on the screen (the cursor already off). Printable ones
; wait in CN_TBUF until the row is drawn in one go (cn_flush0): at a new
; line, a control character, input, CN_FLUSH
cn_put1         cmpa    #' '
                blo     cp1_ctl
                cmpa    #126
                bhi     cp1_x
                ldb     CN_FLAGS,u      ; (a character: a wrap is behind it)
                andb    #~CNF_WRAP
                stb     CN_FLAGS,u
                ldb     CN_PLEN,u
                bne     cp1_ap
                ldb     CN_X,u          ; a new run starts here
                stb     CN_PX,u
                clrb
cp1_ap          leax    CN_TBUF,u
                sta     b,x
                incb
                stb     CN_PLEN,u
                inc     CN_X,u
                lda     CN_X,u
                cmpa    CN_COLS,u
                blo     cp1_x
                lbsr    cn_flush0
                lbsr    cn_newl        ; the row is full: the next one,
                lda     CN_FLAGS,u      ;   and a CR straight after it adds
                ora     #CNF_WRAP       ;   no empty row
                sta     CN_FLAGS,u
cp1_x           rts
cp1_ctl         pshs    a
                bsr     cn_flush0
                lda     CN_FLAGS,u      ; (just after a wrap: CR and LF done)
                bita    #CNF_WRAP
                beq     cp1_nw0
                anda    #~CNF_WRAP
                sta     CN_FLAGS,u
                puls    a
                cmpa    #CR
                beq     cp1_x
                cmpa    #10
                beq     cp1_x
                bra     cp1_nw
cp1_nw0         puls    a
cp1_nw          cmpa    #CR
                beq     cn_newl
                cmpa    #10
                beq     cn_newl
                cmpa    #12
                beq     cp1_cls
                cmpa    #8
                beq     cp1_bs
                cmpa    #9
                bne     cp1_x
cp1_tab         lda     #' '
                bsr     cn_put1
                lda     CN_X,u
                beq     cp1_x           ; (it wrapped)
                bita    #7
                bne     cp1_tab
                rts
cp1_bs          lda     CN_X,u          ; back one, that cell cleared
                beq     cp1_x
                deca
                sta     CN_X,u
                ldb     CN_Y,u
                lbsr    cs_at
                beq     cp1_b1
                pshs    a
                lda     #' '
                sta     ,x
                puls    a
cp1_b1          lbsr    cn_cell
                clra
                jsr     SetPattern
                jmp     Rectangle
cp1_cls         lbsr    cs_cls
                lbsr    cn_area
                clra
                jsr     SetPattern
                jsr     Rectangle
                clr     CN_X,u
                clr     CN_Y,u
                rts

; the waiting run drawn
cn_flush0       pshs    d,x
                ldb     CN_PLEN,u
                beq     cf0_x
                leax    CN_TBUF,u
                clr     b,x
                clr     CN_PLEN,u
                lda     CN_PX,u
                ldb     CN_Y,u
                lbsr    cn_draw
cf0_x           puls    d,x,pc

; CN_FLUSH
cn_flushc       pshs    d,x,y
                lbsr    cn_begin
                bsr     cn_flush0
                lbsr    cn_end
                puls    d,x,y,pc

; a new line: the window scrolls up a row at the bottom
cn_newl         clr     CN_X,u
                lda     CN_Y,u
                inca
                cmpa    CN_ROWS,u
                bhs     cnl_scr
                sta     CN_Y,u
                rts
cnl_scr         ldb     CN_SCRL,u       ; rows at a time (at least 1)
                bne     cnl_s1
                incb
cnl_s1          cmpb    CN_ROWS,u
                blo     cnl_s2
                ldb     CN_ROWS,u
                decb
cnl_s2          pshs    b
                lbsr    cs_up           ; the text kept first, then the
                lbsr    cn_view         ;   window (include/scroll.inc)
                clra                    ; X = the rows 0 to the last
                ldb     CN_ROWS,u
                decb
                tfr     d,x
                lda     ,s
                pshs    u
                leau    CN_VIEW,u
                SCRL    SCRL_ROLL
                puls    u
cnl_up          lda     CN_ROWS,u       ; the cursor that many rows up
                suba    ,s
                sta     CN_Y,u
                lda     CN_FLAGS,u      ; an input line moves up with it
                bita    #CNF_EDIT
                beq     cnl_x
                lda     CN_PROW,u
                suba    ,s
                sta     CN_PROW,u
cnl_x           leas    1,s
                rts

;----------------------------------------------------------------------
; The window's text (CN_SBUF)
;----------------------------------------------------------------------
; A = a column, B = a row -> X its place, the Z flag set if none is kept
; (D kept)
cs_at           pshs    d
                ldx     CN_SBUF,u
                beq     csa_x
                lda     CN_COLS,u
                mul
                leax    d,x
                ldb     ,s
                abx
                leax    ,x              ; (Z clear)
csa_x           puls    d,pc
; X = a place, B = how many: spaces
cs_sp           pshs    d,x
                lda     #' '
css_l           sta     ,x+
                decb
                bne     css_l
                puls    d,x,pc
; all of it spaces
cs_cls          pshs    d,x
                clra
                clrb
csc_l           bsr     cs_at
                beq     csc_x
                pshs    b
                ldb     CN_COLS,u
                bsr     cs_sp
                puls    b
                incb
                cmpb    CN_ROWS,u
                blo     csc_l
csc_x           puls    d,x,pc
; B rows up, spaces at its foot
cs_up           pshs    d,x,y
                clra
                bsr     cs_at
                beq     csu_x
                tfr     x,y             ; from the B-th row
                clrb
                bsr     cs_at           ; to the first
                lda     CN_ROWS,u
                suba    1,s
                ldb     CN_COLS,u
                mul
                pshs    d
csu_l           ldd     ,y++            ; (the columns are even)
                std     ,x++
                ldd     ,s
                subd    #2
                std     ,s
                bne     csu_l
                leas    2,s
                ldb     CN_ROWS,u
                subb    1,s
csu_c           clra
                bsr     cs_at
                pshs    b
                ldb     CN_COLS,u
                bsr     cs_sp
                puls    b
                incb
                cmpb    CN_ROWS,u
                blo     csu_c
csu_x           puls    d,x,y,pc
; the window as a view (SCRL_T ... in the record's CN_VIEW), from where it is
cn_view         lbsr    cn_area
                leax    CN_VIEW,u
                lda     CN_TOP,u
                ldb     CN_LH,u
                std     SCRL_T,x    ; (SCRL_T, SCRL_LH)
                lda     CN_ROWS,u
                sta     SCRL_ROWS,x
                ldd     <r3
                std     SCRL_L,x
                ldd     <r4
                std     SCRL_R,x
                clr     SCRL_ORG,x
                clr     SCRL_ORG+1,x
                clr     SCRL_ORG+2,x
                stu     SCRL_USER,x
                leay    cs_draw,pcr
                sty     SCRL_DRAW,x
                lda     SCRL_FLAGS,x    ; its text kept and no extended
                anda    #~SCRLF_DRAW    ;   memory: always drawn, the Display
                ldy     CN_SBUF,u       ;   Manager stays out
                beq     cv_x
                tst     mmuKind
                bne     cv_x
                ora     #SCRLF_DRAW
cv_x            sta     SCRL_FLAGS,x
                rts
; SCRL_DRAW: the rows A.. SCRL_E from the text kept (Y = the console)
cs_draw         ldb     SCRL_E,u
                tfr     y,u
; the rows A..B of the console U
cs_rows         ldx     CN_SBUF,u
                beq     csr_x           ; (none: they stay white)
                pshs    b               ; the last
                tfr     a,b
csr_r           clra
                lbsr    cs_at
                pshs    b
                ldb     CN_COLS,u       ; without the spaces at its end
csr_e           decb
                bmi     csr_n
                lda     b,x
                cmpa    #' '
                beq     csr_e
                incb
                leay    CN_TBUF,u       ; (as the waiting text: 0-ended)
                clra
                sta     b,y
csr_c           decb
                bmi     csr_d
                lda     b,x
                sta     b,y
                bra     csr_c
csr_d           tfr     y,x
                clra
                ldb     ,s
                lbsr    cn_draw
csr_n           puls    b
                incb
                cmpb    ,s
                bls     csr_r
                leas    1,s
csr_x           rts

; X = a 0-ended string of printable characters, A = column, B = row:
; drawn there, its cells cleared first
cn_draw         pshs    d,x
                tfr     x,y             ; its length
                clrb
cd_len          tst     ,y+
                beq     cd_l2
                incb
                bra     cd_len
cd_l2           tstb
                lbeq    cd_x
                pshs    b               ; kept in the window's text
                ldd     1,s
                lbsr    cs_at
                beq     cd_ns
                ldy     3,s
cd_sv           lda     ,y+
                beq     cd_ns
                sta     ,x+
                bra     cd_sv
cd_ns           puls    b
                pshs    b
                lda     1,s
                ldb     2,s
                lbsr    cn_cell         ; the first cell
                lda     ,s+             ; r4 = x + CW * length - 1
                ldb     CN_CW,u
                mul
                addd    <r3
                subd    #1
                std     <r4
                clra
                jsr     SetPattern
                jsr     Rectangle
                ldx     CN_FONT,u       ; the caller's font: as TIGER 4
                bne     cd_str
                lda     CN_CW,u         ; 6- and 8-dot cells: the system
                cmpa    #6              ;   font, each character centred
                bhs     cd_sys
                leax    tiger4_rec,pcr
cd_str          stx     <r0
                jsr     LoadCharSet
                ldx     2,s
                stx     <r0
                ldd     <r3
                std     <r11
                lda     <r2L            ; (TIGER 4: 5 rows over the baseline,
                adda    CN_LH,u         ;   2 under it: all in the cell)
                suba    #3
                sta     <r1H
                jsr     PutString
                jsr     UseSystemFont
cd_x            puls    d,x,pc
; the system font (always in memory; no font of the Console's own) a
; character at a time, each in the middle of its cell
cd_sys          jsr     UseSystemFont
                lda     <r2L            ; (its top row at the cell's top:
                adda    <baselineOffset ;   descenders inside an 8-dot row)
                ldb     CN_CW,u
                pshs    d               ; 2,s the baseline, 3,s the cell
                ldd     <r3
                pshs    d               ; ,s the cell's x (6,s the string)
cds_l           ldx     6,s
                lda     ,x+
                beq     cds_x
                stx     6,s
                pshs    a
                jsr     GetCharWidth    ; (the glyph and its gap)
                nega
                adda    4,s             ; (cell - width + 1) / 2 in
                bpl     cds_w
                clra
cds_w           inca
                lsra
                tfr     a,b
                clra
                addd    1,s
                std     <r11
                lda     3,s
                sta     <r1H
                puls    a
                jsr     PutChar
                ldb     3,s             ; the next cell
                clra
                addd    ,s
                std     ,s
                bra     cds_l
cds_x           leas    4,s
                bra     cd_x

;----------------------------------------------------------------------
; CN_MODE: A = columns, B = rows (0: as many as fit) -> the text mode
;----------------------------------------------------------------------
cn_mode         pshs    d,x,y
                stb     CN_TMP,u        ; the rows wanted
                tsta
                lbeq    cmd_no
                cmpa    #CN_MAXC
                lbhi    cmd_no
                lda     CN_LH,u         ; (a row 8 dots at least)
                cmpa    #8
                bhs     cmd_lh
                lda     #9
                sta     CN_LH,u
cmd_lh          leax    cmd_cells,pcr   ; the widest cell that fits
cmd_c           ldb     ,x+
                lbeq    cmd_no
                lda     ,s
                mul
                cmpd    scrWidth
                bhi     cmd_c
                ldb     -1,x            ; B = the cell
                lda     ,s              ; the columns to whole bytes: 6-dot
                cmpb    #6              ;   cells 4 at a time, 4-dot ones 2
                bne     cmd_4
                anda    #~3
cmd_4           cmpb    #4
                bne     cmd_8
                anda    #~1
cmd_8           tsta
                lbeq    cmd_no
                std     ,s              ; ,s the columns, 1,s the cell
                lda     CN_FLAGS,u      ; open: the old window cleared
                bita    #CNF_OPEN
                beq     cmd_set
                lbsr    cn_begin
                lbsr    cn_flush0
                lbsr    cn_wipe
                lda     CN_FLAGS,u      ; (an input line closed)
                anda    #~(CNF_EDIT|CNF_WANT)
                sta     CN_FLAGS,u
cmd_set         ldd     ,s
                sta     CN_COLS,u
                stb     CN_CW,u
                mul                     ; the window's width
                pshs    d
                ldd     scrWidth        ; centred, on a whole byte
                subd    ,s++
                lsra
                rorb
                andb    #$F8
                std     CN_LEFT,u
                ldd     #0
                std     CN_FONT,u
                bsr     cn_rows
                stb     CN_ROWS,u
                lda     CN_FLAGS,u
                bita    #CNF_OPEN
                bne     cmd_cls
                lbsr    cn_open
                bra     cmd_ok
cmd_cls         lbsr    cn_cls
cmd_ok          puls    d,x,y
                andcc   #~1
                rts
cmd_no          puls    d,x,y
                orcc    #1
                rts
cmd_cells       fcb     8,6,4,0
; the window white where it was drawn last
cn_wipe         clra
                jsr     SetPattern
                lda     CN_WT,u         ; the window where it was drawn
                sta     <r2L
                lda     CN_WB,u
                sta     <r2H
                ldd     CN_WL,u
                std     <r3
                ldd     CN_WR,u
                std     <r4
                jsr     Rectangle
                rts
; B = the rows that fit below CN_TOP, or CN_TMP if that is fewer and not 0
cn_rows         ldb     scrHeight
                subb    CN_TOP,u
                clra
cmd_r           cmpb    CN_LH,u
                blo     cmd_r2
                subb    CN_LH,u
                inca
                bra     cmd_r
cmd_r2          ldb     CN_TMP,u        ; fewer if asked
                beq     cmd_r3
                pshs    a
                cmpb    ,s+
                bls     cmd_r4
cmd_r3          tfr     a,b
cmd_r4          rts

;----------------------------------------------------------------------
; CN_FIT (2026-12-30): A = the window's new top, X = a row's height, B = its
; rows (0: as many as fit), its text and its input line with it. The record
; changes only once the cursor is off: taken off by the new place it would be
; drawn below the screen, in somebody's memory
;----------------------------------------------------------------------
cn_fit          pshs    d,x,y
                lbsr    cn_begin
                lbsr    cn_flush0
                ldb     1,s
                stb     CN_TMP,u
                bsr     cn_wipe
                lda     ,s
                sta     CN_TOP,u
                lda     3,s
                sta     CN_LH,u
                bsr     cn_rows
                ldx     CN_SBUF,u
                beq     cf_none
                pshs    b
                cmpb    CN_ROWS,u
                bhs     cf_more
                lda     CN_Y,u          ; fewer: the last row in use must stay
                ldb     CN_FLAGS,u
                bitb    #CNF_EDIT
                beq     cf_1
                lda     CN_PROW,u
cf_1            inca
                suba    ,s
                bls     cf_set
                tfr     a,b
                lbsr    cs_up
                pshs    b
                lda     CN_Y,u
                suba    ,s
                bcc     cf_2
                clra
cf_2            sta     CN_Y,u
                lda     CN_PROW,u
                suba    ,s+
                sta     CN_PROW,u
                bra     cf_set
cf_more         ldb     CN_ROWS,u       ; more: empty ones below
                lda     ,s
                sta     CN_ROWS,u
cf_l            cmpb    ,s
                bhs     cf_set
                clra
                lbsr    cs_at
                pshs    b
                ldb     CN_COLS,u
                lbsr    cs_sp
                puls    b
                incb
                bra     cf_l
cf_set          puls    b
                stb     CN_ROWS,u
                lbsr    cn_blank
                clra
                ldb     CN_ROWS,u
                decb
                lbsr    cs_rows
                lbsr    cn_end
                andcc   #~1
                puls    d,x,y,pc
cf_none         stb     CN_ROWS,u
                lda     CN_FLAGS,u
                anda    #~(CNF_EDIT|CNF_WANT)
                sta     CN_FLAGS,u
                lbsr    cn_cls
                orcc    #1
                puls    d,x,y,pc

cn_puts         pshs    d,x,y
                ldy     CN_OUTV,u       ; redirected: a character at a time
                beq     cps_scr
cps_v           lda     ,x+
                beq     cps_x
                jsr     ,y
                bra     cps_v
cps_x           puls    d,x,y,pc
cps_scr         lbsr    cn_begin
                ldx     2,s
cps_l           lda     ,x+
                beq     cps_end
                pshs    x
                lbsr    cn_put1
                puls    x
                bra     cps_l
cps_end         lbsr    cn_end
                puls    d,x,y,pc

; D = a number: decimal
cn_putn         pshs    d,x,y
                pshs    d               ; ,s: what is left to write
                leax    cn_p10,pcr
                clr     CN_TMP,u        ; a digit written yet
cpn_d           ldy     ,x++            ; this power of ten
                beq     cpn_x
                lda     #'0'
                sta     CN_TMP+1,u
                ldd     ,s
cpn_s           pshs    y               ; while D >= it: D -= it
                cmpd    ,s++
                blo     cpn_w
                pshs    y
                subd    ,s++
                inc     CN_TMP+1,u
                bra     cpn_s
cpn_w           std     ,s
                lda     CN_TMP+1,u
                cmpy    #1
                beq     cpn_o           ; (the last digit always)
                cmpa    #'0'
                bne     cpn_o
                tst     CN_TMP,u
                beq     cpn_d
cpn_o           inc     CN_TMP,u
                lbsr    cn_putc
                bra     cpn_d
cpn_x           leas    2,s
                puls    d,x,y,pc
cn_p10          fdb     10000,1000,100,10,1,0

cn_puthex       pshs    d
                lsra
                lsra
                lsra
                lsra
                bsr     cph_d
                lda     ,s
                anda    #15
                bsr     cph_d
                puls    d,pc
cph_d           adda    #'0'
                cmpa    #'9'
                bls     cph_p
                adda    #7
cph_p           lbra    cn_putc

cn_tab_to       pshs    d
ctt_l           lda     CN_X,u
                cmpa    ,s
                bhs     ctt_x
                lda     #' '
                lbsr    cn_putc
                bra     ctt_l
ctt_x           puls    d,pc

;----------------------------------------------------------------------
; The input line
;----------------------------------------------------------------------
cn_edit         pshs    d,x,y
                lbsr    cn_begin
                lbsr    cn_flush0
                clr     CN_LLEN,u
                clr     CN_LPOS,u
                ldd     CN_X,u          ; (CN_X, CN_Y)
                std     CN_PCOL,u
                ldd     #$FFFF
                std     CN_HPOS,u
                ldx     CN_LBUF,u
                clr     ,x
                lda     CN_FLAGS,u
                ora     #CNF_EDIT|CNF_WANT
                sta     CN_FLAGS,u
                lbsr    cn_end
                puls    d,x,y,pc

; the line's most characters: LMAX, or what fits on the row
cn_lmax         lda     CN_COLS,u
                suba    CN_PCOL,u
                deca
                cmpa    CN_LMAX,u
                bls     clm_x
                lda     CN_LMAX,u
clm_x           rts

; the line redrawn from position B to its end (and the rest of the row
; cleared)
cn_redraw       pshs    d,x
                lda     CN_PCOL,u       ; clear from there to the row's end
                pshs    b
                adda    ,s+
                pshs    a
                ldb     CN_PROW,u
                lbsr    cn_cell
                lda     CN_COLS,u
                lbsr    cn_colx
                subd    #1
                std     <r4
                clra
                jsr     SetPattern
                jsr     Rectangle
                lda     ,s              ; (its text too)
                ldb     CN_PROW,u
                lbsr    cs_at
                beq     crd_1
                pshs    a
                ldb     CN_COLS,u
                subb    ,s+
                lbsr    cs_sp
crd_1           ldx     CN_LBUF,u
                ldb     2,s             ; (,s the column, 1,s A, 2,s B)
                abx
                tst     ,x
                beq     crd_x
                puls    a
                ldb     CN_PROW,u
                lbsr    cn_draw
                puls    d,x,pc
crd_x           puls    a
                puls    d,x,pc

cn_key          pshs    x,y
                pshs    a               ; (cn_begin changes the registers)
                lbsr    cn_begin
                lbsr    cn_flush0
                puls    a
                cmpa    #CR
                lbeq    ck_enter
                cmpa    #KEY_STOP
                lbeq    ck_cancel
                cmpa    #KEY_ESC
                lbeq    ck_cancel
                cmpa    #KEY_TAB
                lbeq    ck_tab
                cmpa    #KEY_LEFT
                beq     ck_bs
                cmpa    #$80+KEY_LEFT
                beq     ck_left
                cmpa    #KEY_RIGHT
                beq     ck_right
                cmpa    #$80+KEY_RIGHT
                beq     ck_end
                cmpa    #KEY_HOME
                beq     ck_home
                cmpa    #$80+KEY_UP
                beq     ck_home
                cmpa    #KEY_DELETE
                beq     ck_del
                cmpa    #KEY_UP
                lbeq    ck_hup
                cmpa    #KEY_DOWN
                lbeq    ck_hdown
                cmpa    #KEY_CLEAR
                beq     ck_clr
                cmpa    #' '
                blo     ck_other
                cmpa    #126
                bhi     ck_other
                bsr     cn_ins1
ck_taken        lbsr    cn_end
                clra
                puls    x,y,pc
ck_other        tfr     a,b
                lbsr    cn_end
                lda     #CNK_OTHER
                puls    x,y,pc
ck_bs           ldb     CN_LPOS,u       ; delete before the cursor
                beq     ck_taken
                decb
                stb     CN_LPOS,u
                bsr     cn_del1
                bra     ck_taken
ck_del          ldb     CN_LPOS,u       ; delete at the cursor
                cmpb    CN_LLEN,u
                bhs     ck_taken
                bsr     cn_del1
                bra     ck_taken
ck_left         tst     CN_LPOS,u
                beq     ck_taken
                dec     CN_LPOS,u
                bra     ck_taken
ck_right        lda     CN_LPOS,u
                cmpa    CN_LLEN,u
                bhs     ck_taken
                inc     CN_LPOS,u
                bra     ck_taken
ck_end          lda     CN_LLEN,u
                sta     CN_LPOS,u
                bra     ck_taken
ck_home         clr     CN_LPOS,u
                bra     ck_taken
ck_clr          ldx     CN_LBUF,u
                clr     ,x
                clr     CN_LLEN,u
                clr     CN_LPOS,u
                clrb
                lbsr    cn_redraw
                bra     ck_taken

; A = a character typed at the cursor (if there is room)
cn_ins1         pshs    d,x
                lbsr    cn_lmax
                cmpa    CN_LLEN,u
                bls     ci1_x
                ldx     CN_LBUF,u       ; make room: from the 0 down to LPOS
                ldb     CN_LLEN,u
                abx
ci1_m           lda     ,x
                sta     1,x
                tfr     x,d
                subd    CN_LBUF,u
                cmpb    CN_LPOS,u
                beq     ci1_p
                leax    -1,x
                bra     ci1_m
ci1_p           lda     ,s
                sta     ,x
                inc     CN_LLEN,u
                ldb     CN_LPOS,u
                lbsr    cn_redraw
                inc     CN_LPOS,u
ci1_x           puls    d,x,pc

; the character at position B taken out
cn_del1         pshs    d,x
                ldx     CN_LBUF,u
                abx
cd1_m           lda     1,x
                sta     ,x+
                bne     cd1_m
                dec     CN_LLEN,u
                ldb     1,s
                lbsr    cn_redraw
                puls    d,x,pc

ck_tab          lbsr    cn_end
                lda     #CNK_TAB
                puls    x,y,pc

ck_enter        bsr     ck_close        ; the line ends: into the history
                lbsr    cn_hadd
                ldx     CN_LBUF,u
                lda     #CNK_LINE
                leas    2,s             ; (X is returned)
                puls    y,pc
ck_cancel       ldx     CN_LBUF,u       ; BREAK: the line dropped
                clr     ,x
                clr     CN_LLEN,u
                bsr     ck_close
                ldx     CN_LBUF,u
                lda     #CNK_CANCEL
                leas    2,s
                puls    y,pc
; the input line closed: the output carries on after it, on a new line
ck_close        lda     CN_PCOL,u
                adda    CN_LLEN,u
                sta     CN_X,u
                lda     CN_PROW,u
                sta     CN_Y,u
                lda     CN_FLAGS,u
                anda    #~(CNF_EDIT|CNF_WANT)
                sta     CN_FLAGS,u
                lbsr    cn_newl
                lbra    cn_end

; X = a string put in at the cursor
cn_insert       pshs    d,x,y
                lbsr    cn_begin
                ldx     2,s
cin_l           lda     ,x+
                beq     cin_x
                lbsr    cn_ins1
                bra     cin_l
cin_x           lbsr    cn_end
                puls    d,x,y,pc

; X = a string: the line becomes it
cn_setline      pshs    d,x,y
                lbsr    cn_begin
                ldx     2,s
                bsr     cn_set1
                lbsr    cn_end
                puls    d,x,y,pc
cn_set1         pshs    x
                lbsr    cn_lmax
                sta     CN_TMP,u
                ldy     CN_LBUF,u
                clrb
cs1_l           cmpb    CN_TMP,u
                bhs     cs1_e
                lda     ,x+
                beq     cs1_e
                sta     ,y+
                incb
                bra     cs1_l
cs1_e           clr     ,y
                stb     CN_LLEN,u
                stb     CN_LPOS,u
                clrb
                lbsr    cn_redraw
                puls    x,pc

;----------------------------------------------------------------------
; The history: lines kept one after another, each 0-ended, the oldest
; first; the oldest go when there is no room
;----------------------------------------------------------------------
cn_hadd         ldy     CN_HBUF,u
                beq     cha_x
                ldb     CN_LLEN,u
                beq     cha_x
                clra
                addd    #1
                std     CN_TMP,u        ; the room it needs
                cmpd    CN_HSIZE,u
                bhi     cha_x
cha_fit         ldd     CN_HUSED,u      ; while it does not fit: the oldest
                addd    CN_TMP,u        ;   goes
                cmpd    CN_HSIZE,u
                bls     cha_put
                ldx     CN_HBUF,u
cha_f0          tst     ,x+
                bne     cha_f0
                tfr     x,d             ; D = the oldest's length (with 0)
                subd    CN_HBUF,u
                pshs    d
                ldd     CN_HUSED,u
                subd    ,s
                std     CN_HUSED,u      ; what is left: moved down
                puls    d
                ldy     CN_HBUF,u
                ldd     CN_HUSED,u
                beq     cha_fit
cha_mv          pshs    d
                lda     ,x+
                sta     ,y+
                puls    d
                subd    #1
                bne     cha_mv
                bra     cha_fit
cha_put         ldy     CN_HBUF,u       ; copied in at the end
                ldd     CN_HUSED,u
                leay    d,y
                ldx     CN_LBUF,u
cha_c           lda     ,x+
                sta     ,y+
                bne     cha_c
                ldd     CN_HUSED,u
                addd    CN_TMP,u
                std     CN_HUSED,u
cha_x           ldd     #$FFFF
                std     CN_HPOS,u
                rts

; UP: the line before the one shown (the last, the first time)
ck_hup          ldd     CN_HUSED,u
                lbeq    ck_taken
                ldd     CN_HPOS,u
                cmpd    #$FFFF
                bne     chu_p
                ldd     CN_HUSED,u
chu_p           cmpd    #0
                lbeq    ck_taken        ; (the oldest already)
                subd    #1              ; its 0's place: back to the start
chu_b           cmpd    #0
                beq     chu_f
                ldx     CN_HBUF,u
                leax    d,x
                tst     -1,x
                beq     chu_f
                subd    #1
                bra     chu_b
chu_f           std     CN_HPOS,u
                ldx     CN_HBUF,u
                leax    d,x
                lbsr    cn_set1
                lbra    ck_taken
; DOWN: the line after it (past the newest: an empty line)
ck_hdown        ldd     CN_HPOS,u
                cmpd    #$FFFF
                lbeq    ck_taken
                ldx     CN_HBUF,u
                leax    d,x
chd_s           tst     ,x+
                bne     chd_s
                tfr     x,d
                subd    CN_HBUF,u
                cmpd    CN_HUSED,u
                bhs     chd_e
                std     CN_HPOS,u
                lbsr    cn_set1
                lbra    ck_taken
chd_e           ldd     #$FFFF
                std     CN_HPOS,u
                leax    cn_empty,pcr
                lbsr    cn_set1
                lbra    ck_taken
cn_empty        fcb     0

                include "scrlib.asm"
