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
halo            stx     <hl_c
                sta     <hl_y
                ldx     #hl_1
                ldb     #96
hl_z            clr     ,x+
                decb
                bne     hl_z
                lda     #HF_BASE-8      ; the font's row on the strip's first
                sta     <hl_k
                lda     #HL_ROWS+1      ; (one more: a row's halo needs the
                sta     <hl_n        ;   row below it)
hl_l            ldx     #hl_1        ; hl_1, hl_2, hl_3: the ink of the
                ldb     #64             ;   rows above, at and below
hl_cp           lda     32,x
                sta     ,x+
                decb
                bne     hl_cp
                ldb     #32
hl_z3           clr     ,x+
                decb
                bne     hl_z3
                lda     <hl_k
                inc     <hl_k
                cmpa    #HF_ROWS        ; (above the font, or below: none)
                bhs     hl_nr
                bsr     hl_ink
hl_nr           lda     <hl_n
                cmpa    #HL_ROWS+1
                beq     hl_nx
                bsr     hl_row
                inc     <hl_y
hl_nx           dec     <hl_n
                bne     hl_l
                rts

; hl_ink: A = the font's row: the names' dots in it, bold, into hl_3
hl_ink          adda    #2
                sta     <hl_b
                ldx     <hl_c
hi_c            ldb     ,x+             ; a name: its x
                beq     hi_b
                stb     <hl_x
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
hi_g            ldb     <hl_x        ; where its row goes
                pshs    b
                lsrb
                lsrb
                lsrb
                ldx     #hl_3
                abx
                lda     <hl_b        ; its row, moved to its x
                lda     a,u
                clrb
                std     <hl_d
                puls    a
                anda    #7
                beq     hi_o
hi_s            lsr     <hl_d
                ror     <hl_d+1
                deca
                bne     hi_s
hi_o            ldd     <hl_d
                ora     ,x
                orb     1,x
                std     ,x
                lda     1,u
                inca                    ; (bold: a dot wider)
                adda    <hl_x
                sta     <hl_x
hi_e            puls    x
                bra     hi_ch
hi_b            ldx     #hl_3        ; bold: each dot and the next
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
hl_row          ldx     #hl_1        ; the three rows as one
                ldu     #hl_m
                ldb     #32
hr_1            lda     ,x
                ora     32,x
                ora     64,x
                leax    1,x
                sta     ,u+
                decb
                bne     hr_1
                ldx     #hl_m        ; and a dot to the right,
                ldu     #hl_o+1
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
                ldb     <hl_y
                lsrb
                bcc     hr_e
                coma
hr_e            sta     <hl_g
                ldx     #hl_2
                ldb     #HL_W
hr_4            lda     ,u
                coma
                anda    <hl_g
                ora     ,x+
                sta     ,u+
                decb
                bne     hr_4
                lda     -1,u
                anda    #$FE
                sta     -1,u
                ldx     #hl_o
                stx     <r0
                lda     #128+HL_W       ; (that many bytes as they are)
                sta     ,x
                lda     1,x
                ora     #$80
                sta     1,x
                clr     <r1L
                lda     <hl_y
                sta     <r1H
                lda     #HL_W
                sta     <r2L
                lda     #1
                sta     <r2H
                jmp     BitmapUp
; the includer's: halo_zp, 10 bytes of the direct page; halo_buf, 161 bytes
hl_c            equ     halo_zp
hl_d            equ     halo_zp+2
hl_b            equ     halo_zp+4
hl_y            equ     halo_zp+5
hl_k            equ     halo_zp+6
hl_n            equ     halo_zp+7
hl_x            equ     halo_zp+8
hl_g            equ     halo_zp+9
hl_1            equ     halo_buf
hl_2            equ     hl_1+32
hl_3            equ     hl_2+32
hl_m            equ     hl_3+32
hl_o            equ     hl_m+32
