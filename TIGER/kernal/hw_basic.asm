; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_basic.asm: back to Color BASIC (from kernal/kernal.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
k_ToBasic       orcc    #CC_I|CC_F      ; disable interrupts
                lda     PIA1_DB
                anda    #^VDG_MASK
                sta     PIA1_DB
                sta     SAM_V0C
                sta     SAM_V1C
                sta     SAM_V2C
                sta     SAM_F0C
                sta     SAM_F1S
                sta     SAM_F2C
                sta     SAM_F3C
                sta     SAM_F4C
                sta     SAM_F5C
                sta     SAM_F6C
                sta     SAM_TYC         ; map type 0: BASIC ROM
                jmp     BASIC_RESET
