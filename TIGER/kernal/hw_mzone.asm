; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_mzone.asm: the joystick comparator (from kernal/mouse.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
; m_zone: A = mux address (bit 0 -> CA2, bit 1 -> CB2) -> B = -1, 0 or 1
m_zone          ldb     PIA0_CA         ; (A shifted out)
                andb    #$F7
                lsra
                bcc     mz_a
                orb     #8
mz_a            stb     PIA0_CA
                ldb     PIA0_CB
                andb    #$F7
                lsra
                bcc     mz_b
                orb     #8
mz_b            stb     PIA0_CB
                pshs    cc              ; (0.966) no FIRQ between the DAC set
                orcc    #CC_F           ;   and the comparator read: a CoCo 3's
                ldb     PIA1_DA         ;   sound puts its samples in the DAC
                andb    #3              ;   (the pointer jittered)
                orb     #JOY_LO*4       ; DAC = low threshold (keep bits 1-0)
                stb     PIA1_DA
                nop
                nop
                ldb     PIA0_DA
                bpl     mz_neg          ; stick below the low threshold
                ldb     PIA1_DA
                andb    #3
                orb     #JOY_HI*4
                stb     PIA1_DA
                nop
                nop
                ldb     PIA0_DA
                bmi     mz_pos          ; stick at or above the high threshold
                clrb
                puls    cc,pc
mz_neg          ldb     #-1
                puls    cc,pc
mz_pos          ldb     #1
                puls    cc,pc
