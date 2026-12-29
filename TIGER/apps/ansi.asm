; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; ansi.asm - a screen's ANSI/VT100 sequences (2026-12-29). Position
; independent; keeps no text and draws nothing: it says what is to happen on
; the screen through AN_OUTV (include/ansi.inc). U = the record. Every
; register is kept.
;   an_init    AN_OUTV, AN_ROWS, AN_COLS set: reset (the screen not cleared)
;   an_putc    A = a byte a program wrote
;----------------------------------------------------------------------
AS_ESC          equ     1
AS_CSI          equ     2
AS_SET          equ     3               ; ESC (
AS_SKIP         equ     4               ; ESC ) and the like: one byte more

an_init         pshs    d,x
                leax    AN_CY,u
                ldb     #AN_SIZE-AN_CY
ani_1           clr     ,x+
                decb
                bne     ani_1
                lda     #ATT_DEF
                sta     AN_ATT,u
                sta     AN_SAVE+2,u
                lda     AN_ROWS,u
                deca
                sta     AN_BOT,u
                lda     #$01            ; a stop every 8th column
                leax    AN_TABS,u
                ldb     #10
ani_2           sta     ,x+
                decb
                bne     ani_2
                puls    d,x,pc

an_out          jmp     [AN_OUTV,u]

an_putc         pshs    d,x,y
                cmpa    #24             ; CAN, SUB: the sequence dropped
                beq     anc_can
                cmpa    #26
                beq     anc_can
                cmpa    #27
                bne     anp_1
                ldb     #AS_ESC
                stb     AN_STATE,u
                bra     anp_x
anc_can         clr     AN_STATE,u
                bra     anp_x
anp_1           cmpa    #32             ; controls act inside a sequence too
                blo     anp_ctl
                ldb     AN_STATE,u
                beq     anp_chr
                decb
               lbeq     anp_esc
                decb
                lbeq    anp_csi
                decb
                lbeq    anp_set
                clr     AN_STATE,u
                bra     anp_x
anp_chr         bsr     an_glyph
                bra     anp_x
anp_ctl         cmpa    #7
                bne     anp_2
                lda     #ANO_BEL
                bsr     an_out
                bra     anp_x
anp_2           cmpa    #8
                bne     anp_3
                lbsr    an_left1
                bra     anp_x
anp_3           cmpa    #9
                bne     anp_4
                lbsr    an_tab
                bra     anp_x
anp_4           cmpa    #10             ; (LF, VT: down only)
                beq     anp_lf
                cmpa    #11
                bne     anp_5
anp_lf          lbsr    an_index
                bra     anp_x
anp_5           cmpa    #12
                bne     anp_6
                lbsr    an_cls
                bra     anp_x
anp_6           cmpa    #13
                bne     anp_x
                lbsr    an_cr
anp_x           puls    d,x,y,pc

; a character: A (32-255)
an_glyph        ldb     AN_MODE,u
                bitb    #ANM_PEND
                beq     ang_1
                pshs    a
                lbsr    an_cr
                lbsr    an_index
                puls    a
ang_1           ldb     AN_MODE,u
                bitb    #ANM_LINES
                beq     ang_2
                cmpa    #$60
                blo     ang_2
                cmpa    #$7E
                bhi     ang_2
                leax    an_lines-$60,pcr
                tfr     a,b
                abx
                lda     ,x
ang_2           tfr     a,b
                lda     #ANO_PUT
                lbsr    an_out
                lda     AN_CX,u
                inca
                cmpa    AN_COLS,u
                bhs     ang_3
                sta     AN_CX,u
                rts
ang_3           lda     AN_MODE,u       ; at the last column it stays
                bita    #ANM_NOWRAP
                bne     ang_x
                ora     #ANM_PEND
                sta     AN_MODE,u
ang_x           rts
; VT100's line drawing, $60-$7E, in code page 437
an_lines        fcb     $04,$B1,$09,$0C,$0D,$0A,$F8,$F1,$0A,$0B
                fcb     $D9,$BF,$DA,$C0,$C5,$C4,$C4,$C4,$C4,$C4
                fcb     $C3,$B4,$C1,$C2,$B3,$F3,$F2,$E3,$D8,$9C,$FA

; ----- the cursor ----------------------------------------------------
an_nopend       pshs    a
                lda     AN_MODE,u
                anda    #~ANM_PEND
                sta     AN_MODE,u
                puls    a,pc
an_cr           clr     AN_CX,u
                bra     an_nopend
an_left1        tst     AN_CX,u
                beq     an_nopend
                dec     AN_CX,u
                bra     an_nopend
; down a line; at the region's bottom the region moves up
an_index        bsr     an_nopend
                lda     AN_CY,u
                cmpa    AN_BOT,u
                beq     anx_up
                inca
                cmpa    AN_ROWS,u
                bhs     anx_x
                sta     AN_CY,u
                rts
anx_up          lda     #ANO_UP
                ldb     AN_TOP,u
                lbsr    an_out
anx_x           rts
an_rindex       bsr     an_nopend
                lda     AN_CY,u
                cmpa    AN_TOP,u
                beq     anr_dn
                tsta
                beq     anr_x
                dec     AN_CY,u
anr_x           rts
anr_dn          lda     #ANO_DOWN
                ldb     AN_TOP,u
                lbra    an_out
an_tab          bsr     an_nopend
                lda     AN_CX,u
ant_1           inca
                cmpa    AN_COLS,u
                bhs     ant_end
                bsr     an_tabat
                beq     ant_1
                sta     AN_CX,u
                rts
ant_end         deca
                sta     AN_CX,u
                rts
; column A's stop: X = its byte, B = its bit; Z: not set
an_tabat        pshs    a
                leax    AN_TABS,u
                tfr     a,b
                lsrb
                lsrb
                lsrb
                abx
                ldb     #1
                anda    #7
                beq     ata_2
ata_1           lslb
                deca
                bne     ata_1
ata_2           bitb    ,x
                puls    a,pc
; A = row, B = column, both clipped
an_move         cmpa    AN_ROWS,u
                blo     anm_1
                lda     AN_ROWS,u
                deca
anm_1           cmpb    AN_COLS,u
                blo     anm_2
                ldb     AN_COLS,u
                decb
anm_2           std     AN_CY,u
               lbra     an_nopend

; ----- erasing -------------------------------------------------------
; X = first row, column; Y = last
an_erase        lda     #ANO_ERASE
                lbra    an_out
an_cls          lbsr    an_nopend
                ldx     #0
                bsr     an_end
                bsr     an_erase
                lda     AN_MODE,u
                bita    #ANM_VT100
                bne     ancl_x
                clr     AN_CY,u
                clr     AN_CX,u
ancl_x          rts
; Y = the screen's last row, column
an_end          ldd     AN_ROWS,u
                deca
                decb
                tfr     d,y
                rts

; ----- ESC -----------------------------------------------------------
anp_esc         clr     AN_STATE,u
                cmpa    #'[
                bne     ane_1
                leax    AN_NP,u
                ldb     #AN_PRIV-AN_NP+1
ane_c           clr     ,x+
                decb
                bne     ane_c
                lda     #AS_CSI
                sta     AN_STATE,u
               lbra     ane_x
ane_1           cmpa    #'(
                bne     ane_2
                lda     #AS_SET
                sta     AN_STATE,u
               lbra     ane_x
ane_2           cmpa    #')
                beq     ane_skip
                cmpa    #'#
                bne     ane_3
ane_skip        lda     #AS_SKIP
                sta     AN_STATE,u
                bra     ane_x
ane_3           cmpa    #'D
                bne     ane_4
                lbsr    an_index
                bra     ane_x
ane_4           cmpa    #'M
                bne     ane_5
                lbsr    an_rindex
                bra     ane_x
ane_5           cmpa    #'E
                bne     ane_6
                lbsr    an_cr
                lbsr    an_index
                bra     ane_x
ane_6           cmpa    #'7
                bne     ane_7
                ldd     AN_CY,u
                std     AN_SAVE,u
                ldd     AN_ATT,u
                std     AN_SAVE+2,u
                bra     ane_x
ane_7           cmpa    #'8
                bne     ane_8
                ldd     AN_SAVE+2,u
                std     AN_ATT,u
                ldd     AN_SAVE,u
                lbsr    an_move
                bra     ane_x
ane_8           cmpa    #'H
                bne     ane_9
                lda     AN_CX,u
                lbsr    an_tabat
                orb     ,x
                stb     ,x
                bra     ane_x
ane_9           cmpa    #'=
                bne     ane_10
                lda     AN_MODE,u
                ora     #ANM_APPKEY
                sta     AN_MODE,u
                bra     ane_x
ane_10          cmpa    #'>
                bne     ane_11
                lda     AN_MODE,u
                anda    #~ANM_APPKEY
                sta     AN_MODE,u
                bra     ane_x
ane_11          cmpa    #'c
                bne     ane_x
                ldb     AN_MODE,u       ; (TERM stays)
                andb    #ANM_VT100
                lbsr    an_init
                stb     AN_MODE,u
                ldx     #0
                lbsr    an_end
                lbsr    an_erase
ane_x           lbra    anp_x

anp_set         clr     AN_STATE,u
                ldb     AN_MODE,u
                andb    #~ANM_LINES
                cmpa    #'0
                bne     ans_1
                orb     #ANM_LINES
ans_1           stb     AN_MODE,u
                lbra    anp_x

; ----- ESC [ ---------------------------------------------------------
anp_csi         cmpa    #'0
                blo     acs_1
                cmpa    #'9
                bhi     acs_1
                ldb     AN_NP,u         ; a digit: the parameter, 255 at most
                cmpb    #AN_PMAX
                lbhs    anp_x
                leax    AN_P,u
                abx
                suba    #'0
                pshs    a
                ldb     ,x
                lda     #10
                mul
                addb    ,s+
                adca    #0
                beq     acs_d
                ldb     #255
acs_d           stb     ,x
                lbra    anp_x
acs_1           cmpa    #';
                bne     acs_2
                ldb     AN_NP,u
                cmpb    #AN_PMAX
                lbhs    anp_x
                inc     AN_NP,u
                lbra    anp_x
acs_2           cmpa    #'?
                bne     acs_3
                sta     AN_PRIV,u
                lbra    anp_x
acs_3           cmpa    #'@             ; the last byte: 64-126
                lblo    anp_x
                clr     AN_STATE,u
                leax    csi_tab,pcr
acs_f           ldb     ,x
                lbeq    anp_x
                cmpa    ,x
                beq     acs_go
                leax    3,x
                bra     acs_f
acs_go          ldb     AN_PRIV,u       ; '?' goes with h and l only
                beq     acs_g1
                cmpa    #'h
                beq     acs_g1
                cmpa    #'l
                lbne    anp_x
acs_g1          ldd     1,x
                leax    csi_tab,pcr
                leax    d,x
                ldb     AN_P,u          ; B = the first parameter
                jsr     ,x
                lbra    anp_x

csi             macro
                fcb     \1
                fdb     \2-csi_tab
                endm
csi_tab         csi     'A,c_up
                csi     'B,c_down
                csi     'C,c_right
                csi     'D,c_left
                csi     'H,c_pos
                csi     'f,c_pos
                csi     'J,c_ed
                csi     'K,c_el
                csi     'm,c_sgr
                csi     's,c_save
                csi     'u,c_rest
                csi     'r,c_region
                csi     'n,c_report
                csi     'c,c_what
                csi     'g,c_tabclr
                csi     'h,c_set
                csi     'l,c_reset
                fcb     0

; B = a count: 0 is 1
c_count         tstb
                bne     cct_x
                incb
cct_x           rts
; up and down stop at the region's edge when they start inside it
c_up            bsr     c_count
                lbsr    an_nopend
                pshs    b
                clrb
                lda     AN_CY,u
                cmpa    AN_TOP,u
                blo     cup_1
                ldb     AN_TOP,u
cup_1           suba    ,s+
                bcs     cup_2
                pshs    b
                cmpa    ,s+
                bhs     cup_3
cup_2           tfr     b,a
cup_3           sta     AN_CY,u
                rts
c_down          bsr     c_count
                lbsr    an_nopend
                pshs    b
                ldb     AN_ROWS,u
                decb
                lda     AN_CY,u
                cmpa    AN_BOT,u
                bhi     cdn_1
                ldb     AN_BOT,u
cdn_1           adda    ,s+
                bcs     cdn_2
                pshs    b
                cmpa    ,s+
                bls     cup_3
cdn_2           tfr     b,a
                bra     cup_3
c_right         bsr     c_count
                addb    AN_CX,u
                bcc     crt_1
                ldb     #255
crt_1           lda     AN_CY,u
                lbra    an_move
c_left          bsr     c_count
                lda     AN_CX,u
                pshs    b
                suba    ,s+
                bcc     clf_1
                clra
clf_1           tfr     a,b
                lda     AN_CY,u
                lbra    an_move
c_pos           bsr     c_count
                tfr     b,a
                deca
                ldb     AN_P+1,u
                bsr     c_count
                decb
                lbra    an_move

c_ed            lbsr    an_nopend
                cmpb    #2
                lbeq    an_cls
                cmpb    #1
                beq     ced_1
                tstb
                bne     ced_x
                ldx     AN_CY,u         ; from here to the end of the row,
                                        ;   then the rows below
                lda     AN_CY,u
                ldb     AN_COLS,u
                decb
                tfr     d,y
                lbsr    an_erase
                lda     AN_CY,u
                inca
                cmpa    AN_ROWS,u
                bhs     ced_x
                clrb
                tfr     d,x
                lbsr    an_end
                lbra    an_erase
ced_1           tst     AN_CY,u         ; the rows above, then to here
                beq     ced_2
                ldx     #0
                lda     AN_CY,u
                deca
                ldb     AN_COLS,u
                decb
                tfr     d,y
                lbsr    an_erase
ced_2           lda     AN_CY,u
                clrb
                tfr     d,x
                ldy     AN_CY,u
                lbra    an_erase
ced_x           rts

c_el            lbsr    an_nopend
                cmpb    #2
                bhi     ced_x
                pshs    b
                lda     AN_CY,u
                ldb     AN_CX,u
                tfr     d,x             ; 0: from here
                tfr     d,y             ; 1: to here
                tst     ,s
                beq     cel_end
                clrb
                tfr     d,x             ; from the start
                ldb     ,s
                cmpb    #1
                beq     cel_go
cel_end         ldb     AN_COLS,u
                decb
                tfr     d,y
cel_go          leas    1,s
                lbra    an_erase

; every parameter in turn
c_sgr           leax    AN_P,u
                ldb     AN_NP,u
                cmpb    #AN_PMAX
                blo     sgr_0
                ldb     #AN_PMAX-1
sgr_0           incb
                pshs    b
sgr_l           lda     ,x+
                ldd     AN_ATT,u        ; A = ATT, B = ATT2
                pshs    d
                lda     -1,x
                bne     sgr_1
                ldd     #ATT_DEF*256
                std     ,s
                bra     sgr_n
sgr_1           cmpa    #1
                bne     sgr_2
                ldb     ,s
                orb     #ATT_BOLD
                stb     ,s
                bra     sgr_n
sgr_2           cmpa    #4
                bne     sgr_3
                ldb     #AT2_UNDER
                bra     sgr_or2
sgr_3           cmpa    #5
                bne     sgr_4
                ldb     #AT2_BLINK
                bra     sgr_or2
sgr_4           cmpa    #8
                bne     sgr_5
                ldb     #AT2_HIDDEN
sgr_or2         orb     1,s
                stb     1,s
                bra     sgr_n
sgr_5           cmpa    #7
                bne     sgr_6
                ldb     ,s
                orb     #ATT_REV
                stb     ,s
                bra     sgr_n
sgr_6           cmpa    #30
                blo     sgr_n
                cmpa    #37
                bhi     sgr_7
                suba    #30
                ldb     ,s
                andb    #~ATT_FG
                pshs    a
                orb     ,s+
                stb     ,s
                bra     sgr_n
sgr_7           cmpa    #39
                bne     sgr_8
                ldb     ,s
                orb     #ATT_FG         ; (7)
                stb     ,s
                bra     sgr_n
sgr_8           cmpa    #49
                bne     sgr_9
                ldb     ,s
                andb    #~ATT_BG
                stb     ,s
                bra     sgr_n
sgr_9           cmpa    #40
                blo     sgr_n
                cmpa    #47
                bhi     sgr_n
                suba    #40
                lsla
                lsla
                lsla
                ldb     ,s
                andb    #~ATT_BG
                pshs    a
                orb     ,s+
                stb     ,s
sgr_n           puls    d
                std     AN_ATT,u
                dec     ,s
               lbne     sgr_l
                puls    b,pc

c_save          ldd     AN_CY,u
                std     AN_SAVEP,u
                rts
c_rest          ldd     AN_SAVEP,u
                lbra    an_move

; ESC [ top;bottom r: at least two rows, else nothing
c_region        bsr     c_cnt2
                decb
                pshs    b               ; the top
                ldb     AN_P+1,u
                beq     crg_all
                cmpb    AN_ROWS,u
                bls     crg_1
crg_all         ldb     AN_ROWS,u
crg_1           decb
                cmpb    ,s
                bls     crg_no
                stb     AN_BOT,u
                puls    b
                stb     AN_TOP,u
                clra
                clrb
                lbra    an_move
crg_no          puls    b,pc
c_cnt2          lbra    c_count

c_report        cmpb    #6
                bne     crp_x
                ldb     #27
                bsr     c_send
                ldb     #'[
                bsr     c_send
                ldb     AN_CY,u
                incb
                bsr     c_num
                ldb     #';
                bsr     c_send
                ldb     AN_CX,u
                incb
                bsr     c_num
                ldb     #'R
c_send          lda     #ANO_SEND
                lbra    an_out
crp_x           rts
; B = 1-128 in decimal
c_num           lda     #'0-1
                cmpb    #100
                blo     cnm_t
                subb    #100
                pshs    b
                ldb     #'1
                bsr     c_send
                puls    b
                cmpb    #10
                bhs     cnm_t
                pshs    b
                ldb     #'0
                bsr     c_send
                puls    b
                bra     cnm_u
cnm_t           cmpb    #10
                blo     cnm_u
                lda     #'0-1
cnm_1           inca
                subb    #10
                bcc     cnm_1
                addb    #10
                pshs    b
                tfr     a,b
                bsr     c_send
                puls    b
cnm_u           addb    #'0
                bra     c_send

c_what          tstb                    ; "a VT100 with no options"
                bne     crp_x
                leax    an_iam,pcr
cwh_1           ldb     ,x+
                beq     crp_x
                bsr     c_send
                bra     cwh_1
an_iam          fcb     27
                fcc     "[?1;0c"
                fcb     0

c_tabclr        cmpb    #3
                beq     ctc_all
                tstb
                bne     crp_x
                lda     AN_CX,u
                lbsr    an_tabat
                comb
                andb    ,x
                stb     ,x
                rts
ctc_all         leax    AN_TABS,u
                ldb     #10
ctc_1           clr     ,x+
                decb
                bne     ctc_1
                rts

; ?1 and ?7
c_set           tst     AN_PRIV,u
                beq     cst_x
                lda     AN_MODE,u
                cmpb    #7
                bne     cst_1
                anda    #~ANM_NOWRAP
cst_1           cmpb    #1
                bne     cst_2
                ora     #ANM_APPCUR
cst_2           sta     AN_MODE,u
cst_x           rts
c_reset         tst     AN_PRIV,u
                beq     cst_x
                lda     AN_MODE,u
                cmpb    #7
                bne     crs_1
                anda    #~ANM_PEND
                ora     #ANM_NOWRAP
crs_1           cmpb    #1
                bne     cst_2
                anda    #~ANM_APPCUR
                bra     cst_2
