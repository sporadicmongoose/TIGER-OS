; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_amtick.asm: the ambient sound tick (from kernal/util.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
am_tick         tst     am_on
                beq     amt_x
                dec     am_c
                bne     amt_x
                lda     PIA1_DB         ; a click
                eora    #2
                sta     PIA1_DB
                ldx     #am_pat         ; the next count (back to the first
                ldb     am_i            ;   after the last)
                incb
                lda     b,x
                bne     amt_n
                clrb
                lda     ,x
amt_n           stb     am_i
                sta     am_c
amt_x           rts
