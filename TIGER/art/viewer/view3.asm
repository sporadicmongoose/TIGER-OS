; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; view3.asm - (2026-12-27) shows one picture on a Color Computer 3, from RS-DOS:
; LOADM"NAME":EXEC. Built by art/viewer/mkview.py, which puts the picture into
; blocks $30 up (it loads through the window at $4000) and gives VRES.
        org     $2000
start   orcc    #$50
        lda     #$4C            ; GIME modes, MMU on, vectors, SCS
        sta     $FF90
        ldd     #$8000+VRES     ; graphics, 60 Hz, one line a row
        std     $FF98
        clr     $FF9A           ; border: black
        clr     $FF9C
        ldd     #FIRST*$400     ; its first block, * $2000 / 8
        std     $FF9D
        clr     $FF9F
        ldx     #pal
        ldy     #$FFB0
        ldb     #16
p@      lda     ,x+
        sta     ,y+
        decb
        bne     p@
here    bra     here
pal     includebin "pal.bin"
        end     start
