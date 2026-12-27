; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; halo.inc (2026-12-27): a list's heads: bold names on a grey strip, each
; with a halo: a dot of white all round its letters, not a white box
; behind it. The Kernal's text replaces a character's whole cell, so the
; strip is made here a row at a time and drawn with BitmapUp. The letters
; are the system font's, copied when TIGER is built (halofont:
; tools/mkhalofont.py): a program can't read the font itself where it is
; kept in extended RAM.
;
; halo: X = the heads (x, name, 0; ...; 0), A = the strip's top row. Its
; rows are HL_ROWS, the names' baseline 8 below the top, its width HL_W
; bytes from the screen's left; the first dot is the window's frame
; (black), the last white. The names' letters must be in halofont.
;----------------------------------------------------------------------
HL_ROWS         equ     11
HL_W            equ     31
halo            stx     hl_c,pcr
                sta     hl_y,pcr
                leax    hl_1,pcr
                ldb     #96
hl_z            clr     ,x+
                decb
                bne     hl_z
                lda     #HF_BASE-8      ; the font's row on the strip's first
                sta     hl_k,pcr
                lda     #HL_ROWS+1      ; (one more: a row's halo needs the
                sta     hl_n,pcr        ;   row below it)
hl_l            leax    hl_1,pcr        ; hl_1, hl_2, hl_3: the ink of the
                ldb     #64             ;   rows above, at and below
hl_cp           lda     32,x
                sta     ,x+
                decb
                bne     hl_cp
                ldb     #32
hl_z3           clr     ,x+
                decb
                bne     hl_z3
                lda     hl_k,pcr
                inc     hl_k,pcr
                cmpa    #HF_ROWS        ; (above the font, or below: none)
                bhs     hl_nr
                bsr     hl_ink
hl_nr           lda     hl_n,pcr
                cmpa    #HL_ROWS+1
                beq     hl_nx
                lbsr    hl_row
                inc     hl_y,pcr
hl_nx           dec     hl_n,pcr
                bne     hl_l
                rts

; hl_ink: A = the font's row: the names' dots in it, bold, into hl_3
hl_ink          adda    #2
                sta     hl_b,pcr
                ldx     hl_c,pcr
hi_c            ldb     ,x+             ; a name: its x
                beq     hi_b
                stb     hl_x,pcr
hi_ch           lda     ,x+             ; a letter
                beq     hi_c
                pshs    x
                leau    halofont,pcr
hi_f            tst     ,u              ; (not there: left out)
                beq     hi_e
                cmpa    ,u
                beq     hi_g
                leau    HF_ROWS+2,u
                bra     hi_f
hi_g            ldb     hl_x,pcr        ; where its row goes
                pshs    b
                lsrb
                lsrb
                lsrb
                leax    hl_3,pcr
                abx
                lda     hl_b,pcr        ; its row, moved to its x
                lda     a,u
                clrb
                std     hl_d,pcr
                puls    a
                anda    #7
                beq     hi_o
hi_s            lsr     hl_d,pcr
                ror     hl_d+1,pcr
                deca
                bne     hi_s
hi_o            ldd     hl_d,pcr
                ora     ,x
                orb     1,x
                std     ,x
                lda     1,u
                inca                    ; (bold: a dot wider)
                adda    hl_x,pcr
                sta     hl_x,pcr
hi_e            puls    x
                bra     hi_ch
hi_b            leax    hl_3,pcr        ; bold: each dot and the next
                ldb     #32
                andcc   #~CC_C
hi_bl           lda     ,x
                rora
                ora     ,x
                sta     ,x+
                decb
                bne     hi_bl
                rts

; hl_row: the strip's row hl_y: grey, the halo cut out, the ink
hl_row          leax    hl_1,pcr        ; the three rows as one
                leau    hl_m,pcr
                ldb     #32
hr_1            lda     ,x
                ora     32,x
                ora     64,x
                leax    1,x
                sta     ,u+
                decb
                bne     hr_1
                leax    hl_m,pcr        ; and a dot to the right,
                leau    hl_o+1,pcr
                ldb     #32
                andcc   #~CC_C
hr_2            lda     ,x+
                rora
                ora     -1,x
                sta     ,u+
                decb
                bne     hr_2
                ldb     #32             ;   a dot to the left: the halo
                andcc   #~CC_C
hr_3            lda     ,-x
                rola
                ora     ,-u
                sta     ,u
                decb
                bne     hr_3
                lda     #$AA            ; the grey (pattern 2) round it
                ldb     hl_y,pcr
                lsrb
                bcc     hr_e
                coma
hr_e            sta     hl_g,pcr
                leax    hl_2,pcr
                ldb     #HL_W
hr_4            lda     ,u
                coma
                anda    hl_g,pcr
                ora     ,x+
                sta     ,u+
                decb
                bne     hr_4
                lda     -1,u
                anda    #$FE
                sta     -1,u
                leax    hl_o,pcr
                stx     <r0
                lda     #128+HL_W       ; (that many bytes as they are)
                sta     ,x
                lda     1,x
                ora     #$80
                sta     1,x
                clr     <r1L
                lda     hl_y,pcr
                sta     <r1H
                lda     #HL_W
                sta     <r2L
                lda     #1
                sta     <r2H
                jmp     BitmapUp
hl_c            fdb     0
hl_d            fdb     0
hl_b            fcb     0
hl_y            fcb     0
hl_k            fcb     0
hl_n            fcb     0
hl_x            fcb     0
hl_g            fcb     0
hl_1            zmb     32
hl_2            zmb     32
hl_3            zmb     32
hl_m            zmb     32
hl_o            zmb     33
