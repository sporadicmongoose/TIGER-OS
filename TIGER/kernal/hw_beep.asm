; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_beep.asm: the beep nobody waits for (2026-12-28). bp_n = 60ths left
; (Bell, SN_BEEP: BP_LEN). Each frame's interrupt gives it four half waves of
; 1000 Hz on the single-bit sound (2 ms of a frame's 16), not the DAC, so the
; joystick's reads don't clash with it. A frame in which the disk driver
; waits for a sector goes without.
bp_tick         tst     bp_n
                beq     bpt_x
                dec     bp_n
                ldb     #4
bpt_h           lda     PIA1_DB
                eora    #2
                sta     PIA1_DB
                ldx     #53             ; 8 cycles a turn: 500 us at 0.894 MHz
                lda     mmuKind
                cmpa    #2
                bne     bpt_w
                ldx     #108            ; (a Color Computer 3: double speed)
bpt_w           leax    -1,x
                bne     bpt_w
                decb
                bne     bpt_h
bpt_x           rts
bp_n            fcb     0
