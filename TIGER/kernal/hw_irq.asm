; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_irq.asm: the frame interrupt (from kernal/kernal.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
k_irq           lda     PIA0_CB         ; VSYNC flag?
                bpl     ki_other
                lda     PIA0_DB         ; acknowledge
                ldd     <k_ticks
                addd    #1
                std     <k_ticks
                ldd     10,s            ; (0.729) a CPU sample: mainloop.asm
                lbsr    cpu_smp
                tst     dk_live         ; the disk driver waiting for a sector
                bne     ki_dk           ;   with interrupts on: only the clock
                lbsr    kb_scan
                lbsr    clk_tick        ; the software clock
                bsr     k_InterruptMain ; dispatch frame interrupt
                lbsr    p_tick
                lbsr    ic_tick
                lbsr    sl_tick
                lbsr    am_tick         ; (0.701) ambient sound
                lbsr    bp_tick         ; (2026-12-28) the beep
                tst     vidQuit         ; CLEAR+BREAK in full-screen mode:
                beq     k_rti           ;   return to vid_exit (the GUI and
                ldx     #vid_exit       ;   the deskTop), not the program
                stx     10,s
k_rti           rti
ki_dk           lbsr    clk_tick        ; (as short as can be: the first byte
                rti                     ;   must be taken within 28 cycles)
ki_other        lda     PIA0_DA         ; clear any HSYNC flag
                rti
