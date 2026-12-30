; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; wide640.asm - (2026-12-30) GIME Screen 640's own letters: the system font is
; measured by an 80-column font's widths (fonts/tiger320s.txt) and drawn with
; twice the dots across (fonts/tiger640p.txt). Behind the page that stays, in the
; pool; position-independent. draw4.asm's names: wide640.inc
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosvars.inc"
                include "memmap.inc"
S_ROW           equ     128             ; (draw3.asm's)
S_ROWS          equ     64
                include "wide640.inc"
                org     0
                lbra    w6_shape
                lbra    op_wide
                lbra    w6_text
                lbra    w6_tos
                lbra    w6_toc
w6_ct2          zmb     32              ; d_ct for an odd row (W6_CT2)
w6_pe           fcb     $FF             ; behind the text: an even row's dots, an
w6_po           fcb     $FF             ;   odd one's
w6_ink          fcb     0               ; the text's ink
w6_dz           fcb     0               ; the text in dots
w6_p            fcb     0               ; now, in this row
w6_z            fcb     0
w6_n            jmp     dsh_n
; d_shape's: the character in the strip
w6_shape        equ     *
                clr     d_wd            ; the system font: its letters for 640 dots,
                ldd     <curIndexTable  ;   twice as wide as its widths say
                cmpd    sf_ix
                lbne    w6_n
                inc     d_wd
                pshs    d
                lda     <currentMode    ; bold, outline: a dot short of twice as
                bita    #SET_BOLD|SET_OUTLINE ; wide, so nothing old behind it
                beq     w6_1
                ldx     #SCREEN+S_ROW*SCR_BPR
                ldy     #$FFFF
                bita    #SET_REVERSE
                beq     w6_0
                leay    1,y
w6_0            sty     ,x
                sty     2,x
                sty     4,x
                leax    SCR_BPR,x
                cmpx    #SCREEN+(S_ROW+S_ROWS)*SCR_BPR
                blo     w6_0
w6_1            equ     *
                ldd     <cardDataPntr
                pshs    d
                ldd     <curSetWidth
                pshs    d
                leax    w6_font,pcr
                ldd     1,x
                exg     a,b
                std     <curSetWidth
                leay    8,x
                sty     <curIndexTable
                sty     sf_ix
                ldd     6,x
                exg     a,b
                leay    d,x
                sty     <cardDataPntr
                ldd     <r11
                pshs    d
                lslb                    ; (its dot in the strip)
                clra
                std     <r11
                jsr     dsh_n
                puls    d
                addd    d_pw
                std     <r11
                puls    d
                std     <curSetWidth
                puls    d
                std     <cardDataPntr
                puls    d
                std     <curIndexTable
                std     sf_ix
                rts
; op_wide: letters a bit a dot, two dots to a place
op_wide         leay    op_wide,pcr
                sty     d_op2
                lda     w6_pe,pcr
                ldb     #$44            ; (in dots: one in four let go)
                pshs    b
                ldb     d_y
                lsrb
                puls    b
                bcc     opw_0
                lda     w6_po,pcr
                ldb     #$11
opw_0           sta     w6_p,pcr
                andb    w6_dz,pcr
                stb     w6_z,pcr
                ldd     sg_l
                lsra
                rorb
                pshs    b
                lsra
                rorb
                addd    d_src
                tfr     d,y
                ldb     sg_r+1
                lda     sg_r
                lsra
                rorb
                lda     #$F0
                bcc     opw_1
                lda     #$FF
opw_1           sta     d_mz            ; the last byte's mask
                subb    ,s
                stb     d_gc            ; bytes less one
                puls    b
                andb    #1
                stb     d_hf            ; a right half first?
                lda     #$FF
                ldb     sg_l+1
                lsrb
                bcc     opw_2
                lda     #$0F
opw_2           sta     d_m
opw_l           ldb     d_gc
                bne     opw_3
                lda     d_m
                anda    d_mz
                sta     d_m
opw_3           ldb     ,y
                orb     w6_z,pcr
                com     d_hf
                lsr     d_hf            ; (carry: it was a left half)
                bcs     opw_4
                clr     d_hf
                leay    1,y
                bra     opw_5
opw_4           lsrb
                lsrb
                lsrb
                lsrb
                lda     #1
                sta     d_hf
opw_5           andb    #15
                leau    d_x2,pcr
                lda     b,u             ; 1: paper
                tst     d_ink
                beq     opw_6
                tfr     a,b
                comb
                andb    d_m
                stb     d_m
opw_6           tfr     a,b
                coma
                anda    w6_ink,pcr
                andb    w6_p,pcr        ; the paper
                pshs    b
                ora     ,s+
                eora    ,x
                anda    d_m
                eora    ,x
                sta     ,x+
                lda     #$FF
                sta     d_m
                dec     d_gc
                bpl     opw_l
                rts
; d_text (D3_TEXT) on this screen: A = the text's colour, B = what is behind it
; (bit 7: nothing). d_ct for an even row, w6_ct2 for an odd one
w6_text         clr     d_tr
                clr     w6_dz,pcr
                tstb
                bpl     wtx_1
                inc     d_tr
wtx_1           pshs    a
                andb    #15
                ldx     #d_mix
                abx
                lda     ,x
                ldb     32,x
                std     w6_pe,pcr
                puls    a
                anda    #15
                ldx     #d_sol
                ldb     a,x
                stb     w6_ink,pcr
                tstb
                bne     wtx_2
                cmpa    #7              ; light grey: unavailable, in dots; a font
                bne     wtx_2           ;   of a program's own, every other place
                com     w6_dz,pcr
                ldd     #$33CC          ;   half white
                bra     wtx_3
wtx_2           tfr     b,a
wtx_3           std     w6_t,pcr
                sta     d_ic
                sta     d_ic+1
                ldy     #d_ct
                ldb     w6_pe,pcr
                bsr     wtx_4
                leay    w6_ct2,pcr
                lda     w6_t+1,pcr
                ldb     w6_po,pcr
; A = the ink's dots, B = the paper's: a table to Y (d_tab's 1 dots the paper)
wtx_4           pshs    d
                ldx     #d_tab
wtx_5           ldb     ,x+
                tfr     b,a
                coma
                anda    ,s
                andb    1,s
                pshs    b
                ora     ,s+
                sta     ,y+
                cmpx    #d_tab+32
                blo     wtx_5
                puls    d,pc
w6_t            fdb     0
; the row in d_line (d_l to d_r): colours to dots, and back
w6_tos          ldu     #d_mix
                bra     wto_1
w6_toc          ldu     #d_inv
wto_1           lda     d_y
                lsra
                bcc     wto_2
                leau    32,u
wto_2           ldd     d_l
                lsra
                rorb
                ldx     #d_line
                abx
                pshs    b
                ldd     d_r
                lsra
                rorb
                subb    ,s+
                incb
                stb     w6_t,pcr
wto_3           lda     ,x
                lsra
                lsra
                lsra
                lsra
                lda     a,u
                lsla
                lsla
                lsla
                lsla
                pshs    a
                lda     ,x
                anda    #15
                lda     a,u
                anda    #15
                ora     ,s+
                sta     ,x+
                dec     w6_t,pcr
                bne     wto_3
                rts
d_x2            fcb     $00,$03,$0C,$0F,$30,$33,$3C,$3F
                fcb     $C0,$C3,$CC,$CF,$F0,$F3,$FC,$FF
w6_font         includebin "tiger640p.bin"
