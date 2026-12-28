; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; dactone.inc - the computer's own sound: one tone on the 6-bit DAC
; (2026-12-28; SN_TONE, apps/soundlib.asm). On the stack: the pitch (a piano
; key), the volume, the 60ths (2), as SN_TONE pushed them.
;----------------------------------------------------------------------
tn_dac          ldd     2,s
                lbeq    tn_x
                lda     ,s              ; its step (at 101 cycles a sample)
                deca
                lsla
                leay    snd_inc,pcr
                leay    a,y
                lda     mmuKind         ; a Color Computer 3: double speed,
                cmpa    #2              ;   half the step
                beq     tn_2
                ldd     ,y
                bra     tn_3
tn_2            ldd     ,y
                lsra
                rorb
tn_3            leau    tn_b,pcr
                std     2,u
                ldb     1,s
                andb    #63
                lslb
                lslb
                stb     4,u
                jsr     MouseOff        ; (the joystick's reads use the DAC)
                clr     PIA1_DA
                clra
                lbsr    sm_mux
                lda     3,s             ; the 60ths
                sta     5,u
                sta     6,u
                pshs    cc              ; (the interrupts off: the frame's cut
                orcc    #CC_I|CC_F      ;   a 2 ms hole in the tone each time, a
                lda     PIA0_DB         ;   buzz; its flag is counted here)
tn_l            ldd     ,u              ; 101 cycles a turn: the phase on by
                addd    2,u             ;   its step, its top bit the wave
                std     ,u
                asla
                lda     #0
                sbca    #0
                anda    4,u
                sta     PIA1_DA         ; (bit 1, the RS-232 line: 0)
                ldb     #8
tn_w            decb
                bne     tn_w
                brn     tn_l
                brn     tn_l
                brn     tn_l
                brn     tn_l
                nop
                nop
                nop
                lda     PIA0_CB         ; a frame gone by?
                bpl     tn_l
                lda     PIA0_DB
                dec     5,u
                bne     tn_l
                puls    cc
                clra                    ; the clock put right
                ldb     6,u
                jsr     AddTicks
                clr     PIA1_DA
                lbsr    sm_unmux
                jsr     MouseUp
                lbra    tn_x
tn_b            zmb     7               ; phase, step, level, the 60ths left, all

; the cartridge reset, then its status' bit 7 within about a
; second, half that on a Color Computer 3 (no cartridge: the bus floats, bit 7 clear)
smt_ssc         lda     mmuKind         ; (a Color Computer 3: at the pak's
                cmpa    #2              ;   speed, apps/snd_ssc.asm)
                bne     smt_0
                sta     $FFD8
                bsr     smt_0
                sta     $FFD9
                rts
smt_0           lda     #1
                sta     $FF7D
                ldx     #200
smt_1           leax    -1,x
                bne     smt_1
                clr     $FF7D
                ldx     #0
smt_2           lda     $FF7E
                bmi     smt_y
                leax    -1,x
                bne     smt_2
                orcc    #1
                rts
smt_y           andcc   #$FE
                rts
