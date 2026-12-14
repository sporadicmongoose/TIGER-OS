; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; atest_img.asm (0.708) - the image of "A Test", an A program: it runs at
; $2000 in a map of its own (56K, $2000-$FEFF) and calls the Kernal by
; swi2. It fills $2400-$FDFF with a pattern and reads it back (the whole
; of its own memory, where the pool and the Kernal are in the system's
; map), then shows the result on the screen for about 3 s and ends.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosapi.inc"
                org     $2000
start           ldx     #$2400          ; its memory: a byte of the address
fl              tfr     x,d
                eorb    ,s              ; (anything: A ^ B ^ the stack's top)
                stb     ,x+
                cmpx    #$FE00
                blo     fl
                ldu     #0
                ldx     #$2400
ck              tfr     x,d
                eorb    ,s
                cmpb    ,x+
                beq     ck1
                leau    1,u
ck1             cmpx    #$FE00
                blo     ck
                stu     bad
                lda     #0              ; a white box
                swi2
                fdb     SetPattern
                lda     #60
                sta     <r2L
                lda     #100
                sta     <r2H
                ldd     #40
                std     <r3
                ldd     #212
                std     <r4
                swi2
                fdb     Rectangle
                lda     #$FF            ; (its line pattern: solid)
                swi2
                fdb     FrameRectangle
                ldd     #48
                std     <r11
                lda     #76
                sta     <r1H
                ldd     #s1
                std     <r0
                swi2
                fdb     PutString
                ldd     #48
                std     <r11
                lda     #90
                sta     <r1H
                ldd     #s_ok
                ldx     bad
                beq     sh
                ldd     #s_bad
sh              std     <r0
                swi2
                fdb     PutString
                ldy     #12             ; about 3 s
wt1              ldx     #0
wt2              leax    -1,x
                bne     wt2
                leay    -1,y
                bne     wt1
                ldd     bad
                swi2
                fdb     0
bad             fdb     0
s1              fcn     "A program: 56K of its own"
s_ok            fcn     "every byte right"
s_bad           fcn     "BAD bytes"
