; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; view2.asm - (2026-12-27) shows one 6K picture in RG6, from RS-DOS:
; LOADM"NAME":EXEC. Built by art/viewer/mkview.py. CSS: $08 black and white (and
; the artifact colours), 0 black and green.
        org     $3F00
start   orcc    #$50
        lda     $FF22           ; the VDG: graphics, RG6, CSS
        anda    #$07
        ora     #MODE+CSS
        sta     $FF22
        sta     $FFC0           ; SAM: V = 6
        sta     $FFC3
        sta     $FFC5
        ldx     #$FFC6          ; the picture at $4000: F = $20
        ldb     #$20
        ldy     #7
f@      lsrb
        bcc     z@
        sta     1,x
        bra     n@
z@      sta     ,x
n@      leax    2,x
        leay    -1,y
        bne     f@
here    bra     here
        org     $4000
        includebin "pic.bin"
        end     start
