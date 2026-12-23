; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_mbutton.asm: the joystick button (from kernal/mouse.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
m_read          clr     <m_moved
                lda     #$FF            ; button: no keyboard column selected
                sta     PIA0_DB
                lda     PIA0_DA
                tst     joyPort         ; (the left joystick: PA1, 0.6)
                beq     mr_rb
                lsra
mr_rb           lsra                    ; PA0 (low = right button down) -> C
                lda     #0              ; (LDA keeps C; CLRA would clear it)
                rora                    ; -> bit 7 set = button up
