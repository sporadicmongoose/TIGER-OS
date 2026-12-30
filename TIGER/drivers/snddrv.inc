; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; snddrv.inc - a sound driver's module (2026-12-28): what every driver has
; besides its device. The including file sets its name and its table
; (exported): fcb voices, SNF_ flags, then the DV_ routines
; (offsets: apps/soundlib.asm; docs/drivers.md). The Sound
; Library loads the module for the device chosen and gives DV_RUN the
; address of its tick in X: called each 60th until it answers carry set.
; A driver never calls the library any other way, and never the reverse
; once DV_CLOSE has run.
;----------------------------------------------------------------------
; hw_run: DV_RUN (X = the library's tick) for a device that keeps sounding by itself: sm_tick at
; each VSYNC (counted by the Kernal: interrupts stay on, the pointer
; moves) until it answers carry set
hw_run          stx     sm_tk,pcr       ; (2026-12-28; the owner heard it: the
                inc     sm_hold,pcr     ;   sound on for the whole song. It went
                lbsr    snd_on          ;   off at every rest of all the voices,
                bsr     hwr_go          ;   between two notes too: a pop)
                pshs    cc
                clr     sm_hold,pcr
                tst     sm_vm,pcr
                bne     hwr_y
                lbsr    snd_off
hwr_y           puls    cc,pc
hwr_go
                tst     joyPort         ; (0.660: the left port's reads are
                bne     hwr_s           ;   not heard: the pointer stays live)
                jsr     MouseOff        ; (0.642: no joystick reads meanwhile:
hwr_s           ldd     k_ticks         ;   they are heard on the cartridge's
                std     hw_t,pcr        ;   sound; sm_tick reads the buttons)
hwr_l           ldd     k_ticks
                cmpd    hw_t,pcr
                beq     hwr_l
                ldd     hw_t,pcr
                addd    #1
                std     hw_t,pcr
                jsr     [sm_tk,pcr]
                bcc     hwr_l
                tst     joyPort         ; (TST keeps the carry)
                bne     hwr_r
                jmp     MouseUp         ; (the carry kept)
hwr_r           rts

; (0.660; 2026-11-17: a buzz after Say & Play's Tune) a
; cartridge's note: A = voice, B = key (0: off). The CoCo's sound on while
; any voice sounds and off when the last stops (its "note off" left it on,
; and the mouse's joystick reads were heard after the tune). A, B kept.
snd_nv          cmpa    #3
                bhs     snv_x
                pshs    d,x
                leax    snv_bit,pcr
                lda     a,x             ; this voice's bit
                tstb
                beq     snv_of
                ora     sm_vm,pcr
                sta     sm_vm,pcr
                lbsr    snd_on
                puls    d,x,pc
snv_of          coma
                anda    sm_vm,pcr
                sta     sm_vm,pcr
                bne     snv_k
                tst     sm_hold,pcr     ; (a song playing: it stays on)
                bne     snv_k
                lbsr    snd_off
snv_k           puls    d,x
snv_x           rts
snv_bit         fcb     1,2,4
sm_hold         fcb     0               ; hw_run runs
sm_vm           fcb     0               ; the voices sounding

soft_none       ldx     #DEV_NOT_FOUND
                orcc    #1
                rts
soft_stat       clra
soft_ok         andcc   #$FE
                rts

                include "../drivers/sndmux.inc"
                include "../drivers/sndvol.inc"
hw_t            fdb     0
sm_tk           fdb     0               ; the library's tick
