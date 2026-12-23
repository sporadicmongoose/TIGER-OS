; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_tick.asm: the frame rate and CPU speed, timed (from kernal/start.asm)
; (2026-12-23: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
; tick_detect (start-up, interrupts off): NTSC or PAL, by timing one frame:
; the CPU cycles between two vertical syncs (the VDG's field sync flag,
; PIA0 CB1; only read, nothing written). 13 cycles a turn: NTSC 60 Hz at
; 0.895 MHz ~1,147 turns, PAL 50 Hz ~1,367; a CoCo 3 still at double speed
; (a warm start) twice that, halved. Unsure: NTSC (2026-11-07:
; NTSC first).
;----------------------------------------------------------------------
tick_detect     lda     PIA0_DB         ; (the flag cleared)
td_w            lda     PIA0_CB         ; a frame's start
                bpl     td_w
                lda     PIA0_DB
                ldx     #0
td_l            leax    1,x             ; 5
                lda     PIA0_CB         ; 5
                bpl     td_l            ; 3
                lda     PIA0_DB
                tfr     x,d
                cmpd    #2000           ; double speed: half
                blo     td_1
                lsra
                rorb
td_1            std     platSpeed       ; (2026-12-23: as at .89 MHz)
                ldx     #60
                cmpd    #1257           ; between NTSC's and PAL's
                blo     td_2
                ldx     #50
td_2            tfr     x,d
                stb     tickRate
                rts
