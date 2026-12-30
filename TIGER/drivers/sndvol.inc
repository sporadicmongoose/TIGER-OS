; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sndvol.inc - the master volume (2026-12-30; SN_VOLUME), for the Sound
; Library and its drivers. It lies in the sound setting's free bits, so it is
; kept with it (TIGER Prefs, the registry), and 0, what an older system has
; there, is full and not muted:
;   sndCfg+2  bit 7: muted (bit 0: TIGER's voice)
;   sndCfg+3  bits 2-7: 63 less the volume (bits 0-1: the voice's speed)
; Every device goes by the same 16 steps of 2 dB, so a level is about as loud
; on each: a chip by its own attenuation, a DAC by mv_gain.
;----------------------------------------------------------------------
; mv_step: A = 0 silent (muted, or volume 0), else 1-16 (16 full). Z by A.
; The others kept
mv_step         clra
                tst     sndCfg+2
                bmi     mvs_x
                lda     sndCfg+3
                coma
                lsra
                lsra                    ; (the volume, 0-63)
                beq     mvs_x
                lsra
                lsra
                inca
mvs_x           tsta
                rts
; mv_gain: A = an amplitude (0-255): A at the master volume (full: as it
; was). The others kept
mv_gain         pshs    b,x
                pshs    a
                bsr     mv_step
                cmpa    #16
                beq     mvg_f
                leax    mv_tab,pcr
                ldb     a,x
                puls    a
                mul
                puls    b,x,pc
mvg_f           puls    a
                puls    b,x,pc
mv_tab          fcb     0,8,10,13,16,20,26,32,41,51,64,81,102,128,161,203
