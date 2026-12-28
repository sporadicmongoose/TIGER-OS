; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sndmux.inc - the computer's sound switches, for the Sound Library and its
; drivers (2026-12-28; out of soundlib.asm and snd_soft.asm)
;----------------------------------------------------------------------
; sm_mux: the CoCo's sound from the DAC (A = 0) or the cartridge (A = 8):
; PIA0's mux bits (CA2, CB2) and PIA1's sound enable (CB2); the bits as
; they were kept the first time, for sm_unmux
sm_mux          pshs    a
                tst     mx_on,pcr
                bne     smx_1
                lda     PIA0_CA
                sta     mx_ca,pcr
                lda     PIA0_CB
                sta     mx_cb,pcr
                lda     PIA1_CB
                sta     mx_sb,pcr
                inc     mx_on,pcr
smx_1           lda     PIA0_CA
                anda    #$F7
                sta     PIA0_CA
                lda     PIA0_CB
                anda    #$F7
                ora     ,s+
                sta     PIA0_CB
                lda     PIA1_CB
                ora     #$08
                sta     PIA1_CB
                rts
; sm_unmux: the mux and enable bits as they were (the others are the
; interrupts')
sm_unmux        tst     mx_on,pcr
                beq     smu_x
                lda     PIA0_CA
                anda    #$F7
                ldb     mx_ca,pcr
                andb    #$08
                pshs    b
                ora     ,s+
                sta     PIA0_CA
                lda     PIA0_CB
                anda    #$F7
                ldb     mx_cb,pcr
                andb    #$08
                pshs    b
                ora     ,s+
                sta     PIA0_CB
                lda     PIA1_CB
                anda    #$F7
                ldb     mx_sb,pcr
                andb    #$08
                pshs    b
                ora     ,s+
                sta     PIA1_CB
                clr     mx_on,pcr
smu_x           andcc   #$FE
                rts

; (0.617; 2026-11-14: a buzz while Music or Say & Play is open,
; not while it plays) the CoCo's sound is switched on (PIA1 CB2, $FF23
; bit 3) only while a note, a song or speech plays: open, the mux is set
; but the sound is off, so the joystick reads the mouse makes on the DAC
; each 60th are not heard
snd_on          pshs    a
                lda     PIA1_CB
                ora     #$08
                sta     PIA1_CB
                puls    a,pc
snd_off         pshs    a
                lda     PIA1_CB
                anda    #$F7
                sta     PIA1_CB
                puls    a,pc

mx_on           fcb     0               ; the mux bits kept:
mx_ca           fcb     0
mx_cb           fcb     0
mx_sb           fcb     0
