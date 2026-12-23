; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_amset.asm: ambient sound on and off (from kernal/util.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
am_set          pshs    cc,d,x,u
                orcc    #CC_I           ; (not while the interrupt reads it)
                clr     am_on
                lda     PIA1_DB         ; the bit low: no click left over
                anda    #$FD
                sta     PIA1_DB
                cmpx    #0
                beq     ams_x
                ldu     #am_pat
                ldb     #AM_N
ams_l           lda     ,x+
                sta     ,u+
                beq     ams_e
                decb
                bne     ams_l
                clr     ,u              ; (8 counts: the 0 after them)
ams_e           lda     am_pat
                beq     ams_x
                sta     am_c
                clr     am_i
                inc     am_on
ams_x           puls    cc,d,x,u,pc
