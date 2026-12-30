; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; snd_ssc.asm - the Sound Library's driver for Tandy's Speech/Sound
; Cartridge (26-3144; 0.599, a driver since 0.605): an AY-3-8913 (three
; tones and noise) and speech (text to speech, an SP0256-AL2).
;
; The cartridge, from its User Guide and Service Manual: $FF7D, 1 then 0:
; reset. $FF7E written: a byte to it; read: its status, bit 7 set when it
; has taken the last byte (none may be sent before), bit 6 clear while it
; speaks, bit 5 clear while it plays a sound of its own. Text (ASCII, bit 7
; clear) is spoken at a carriage return, 64 characters a buffer. $AF: the
; sound generator's registers directly, pairs (register, value) until $FF.
; $00: all sound and speech stopped. The CoCo's sound from the cartridge:
; PIA0's MUX bits (CA2 clear, CB2 set) and PIA1's sound enable (CB2 set).
; It answers in any Multi-Pak slot (its address is not the disk's).
; A note: the tone's period (111860 / Hz), amplitude 13; off: amplitude 0.
; Registers already holding a value are not written again (each byte
; waits on the cartridge).
;----------------------------------------------------------------------
SSC_RST         equ     $FF7D
SSC_DATA        equ     $FF7E
SSC_REGS        equ     $AF             ; the sound generator's registers
SSC_END         equ     $FF             ;   (to the end of the pairs)
SSC_STOP        equ     $00             ; all sound and speech stopped
SAY_CUT         equ     60              ; text sent at most this much at once

ssc_drv         fcb     3
                fcb     SNF_MUSIC|SNF_TONE|SNF_SPEECH|SNF_NOISE|SNF_BACKGND
                lbra    ssc_find
                lbra    ssc_opn         ; (0.642: the sound on only while a
                lbra    ssc_close       ;   note is set or it speaks; no buzz
                lbra    z_ssc_nt          ;   while a program waits with it open)
                lbra    ssc_qt
                lbra    z_hw_run
                lbra    ssc_sy
                lbra    ssc_stat
                lbra    ssc_reg
                lbra    soft_none       ; (DV_VOICE, DV_BG: none)
                lbra    soft_none
                lbra    ssc_vol

; (2026-12-28; the owner: assume it works at 2 MHz) a Color Computer 3 keeps
; its speed. The pak's processor and its sound chip run from the computer's
; clock: there the periods are doubled (ssc_pit), or all is an octave high.
; That takes 12 bits up to key 13, what SN_CAPS says is the lowest; below it
; a key sounds an octave up. The speech chip has a clock of its own.
z_ssc_nt        tst     sm_hold,pcr     ; (a song: kept for the tick's end)
                lbne    ssc_keep
                lbra    ssc_nt
z_hw_run        stx     ssc_tk,pcr      ; (the library's tick, inside ours)
                lbsr    ssc_none
                leax    ssc_tick,pcr
                lbra    hw_run

; ssc_wait: until the cartridge takes a byte (status bit 7 set), then a
; moment more (its User Guide's programs wait so). Carry set: it never did
; (about a second and a half: no cartridge, or it has gone).
ssc_wait        pshs    x
                lda     mmuKind         ; (a Color Computer 3: twice round, the
                pshs    a               ;   same time)
ssw_r           ldx     #0
ssw_l           lda     SSC_DATA
                bmi     ssw_ok
                leax    -1,x
                cmpx    #0
                bne     ssw_l
                lda     ,s
                clr     ,s
                cmpa    #2
                beq     ssw_r
                orcc    #1
                puls    a,x,pc
ssw_ok          ldx     #24
ssw_d           leax    -1,x
                bne     ssw_d
                andcc   #$FE
                puls    a,x,pc

; ssc_put: A sent to the cartridge. Carry set: it did not take it.
ssc_put         pshs    a
                bsr     ssc_wait
                puls    a
                bcs     ssp_x
                sta     SSC_DATA
ssp_x           rts

; DV_FIND: reset, and there? (no cartridge: the bus floats, bit 7 clear:
; it never answers)
ssc_find        lda     #1              ; reset: 1, then 0
                sta     SSC_RST
                ldx     #200
ssf_d           leax    -1,x
                bne     ssf_d
                clr     SSC_RST
                clr     ssc_mode,pcr
                bra     ssc_wait

; DV_OPEN: the CoCo's sound switched to it; the tones on, quiet
ssc_open        lda     #$08            ; the mux on the cartridge
                lbsr    sm_mux
sso_r           leax    ssc_sh,pcr      ; the registers as yet unknown
                ldb     #14
                lda     #$FF
sso_s           sta     ,x+
                decb
                bne     sso_s
                ldd     #7*256+$38      ; the three tones on, no noise
                lbsr    ssc_sreg
                lbra    ssc_quiet

; DV_CLOSE
ssc_close       clr     sm_vm,pcr
                lbsr    ssc_quiet
                bsr     ssc_regend
                lda     #SSC_STOP
                bsr     ssc_put
                lbsr    sm_unmux
ssc_ok          andcc   #$FE
                rts

; out of the register pairs, if in them
ssc_regend      tst     ssc_mode,pcr
                beq     ssc_ok
                clr     ssc_mode,pcr
                lda     #SSC_END
                lbra    ssc_put

; DV_REG: A = register, B = value (written, and kept)
ssc_reg         anda    #15
                pshs    d
                leax    ssc_sh,pcr
                cmpa    #14
                bhs     ssr_w
                stb     a,x
ssr_w           tst     ssc_mode,pcr
                bne     ssr_1
                lda     #SSC_REGS
                lbsr    ssc_put
                bcs     ssr_x
                inc     ssc_mode,pcr
ssr_1           lda     ,s
                lbsr    ssc_put
                bcs     ssr_x
                lda     1,s
                lbsr    ssc_put
ssr_x           puls    d,pc

; ssc_sreg: A = register, B = value, written only if it is not already
ssc_sreg        pshs    x
                leax    ssc_sh,pcr
                cmpb    a,x
                puls    x
                bne     ssc_reg
                rts

; DV_QUIET: the three amplitudes 0
ssc_quiet       ldd     #8*256+0
                bsr     ssc_sreg
                ldd     #9*256+0
                bsr     ssc_sreg
                ldd     #10*256+0
                bsr     ssc_sreg
                andcc   #$FE
                rts

; DV_NOTE: A = voice (0-2), B = key (1-88; 0 off)
ssc_note        cmpa    #3
                bhs     ssc_ok
                tstb
                beq     ssn_a
                lbsr    ssc_pit
                lbsr    ssc_lev
ssn_a           lbsr    ssc_amp
                andcc   #$FE
                rts

; DV_STAT: A bit 0 set while it speaks
ssc_stat        clra
                ldb     SSC_DATA
                bitb    #$40
                bne     sst_x
                inca
sst_x           andcc   #$FE
                rts

; DV_SAY: r0 = text. In parts of up to SAY_CUT characters, cut after a
; space; each part spoken (RETURN) before the next is sent.
ssc_say         lbsr    ssc_regend
                ldx     <r0
sss_part        lda     ,x
                lbeq    sss_x
                stx     ssc_beg,pcr
                tfr     x,u             ; the part's end: SAY_CUT on, or
                ldb     #SAY_CUT        ;   the text's end
sss_e           lda     ,u
                beq     sss_s
                leau    1,u
                decb
                bne     sss_e
                tfr     u,y             ; too long: after its last space
sss_b           leay    -1,y            ;   (none: cut where it is)
                cmpy    ssc_beg,pcr
                bls     sss_s
                lda     ,y
                cmpa    #' '
                bne     sss_b
                leau    1,y
sss_s           stu     ssc_end,pcr
sss_l           cmpx    ssc_end,pcr     ; the part
                bhs     sss_r
                lda     ,x+
                anda    #$7F
                cmpa    #' '            ; (control characters: a space)
                bhs     sss_c
                lda     #' '
sss_c           lbsr    ssc_put
                bcs     sss_x
                bra     sss_l
sss_r           lda     #13             ; spoken
                lbsr    ssc_put
                bcs     sss_x
                lda     ,x              ; more: wait while this part is said
                beq     sss_x
                lbsr    ssc_wait
                bcs     sss_x
                ldd     k_ticks         ; (it starts: bit 6 clear, within a
                addd    #30             ;   half second; then it ends: set
                std     ssc_t,pcr       ;   again, within 15 seconds)
sss_w1          lda     SSC_DATA
                bita    #$40
                beq     sss_w2
                ldd     k_ticks
                cmpd    ssc_t,pcr
                bmi     sss_w1
sss_w2          ldd     k_ticks
                addd    #900
                std     ssc_t,pcr
sss_w3          lda     SSC_DATA
                bita    #$40
                lbne    sss_part
                ldd     k_ticks
                cmpd    ssc_t,pcr
                bmi     sss_w3
                lbra    sss_part
sss_x           andcc   #$FE
                rts

; (0.642; the recording, 2026-11-15: the cartridge's speech under a
; 60 Hz buzz) the CoCo's sound switched on only while a note is set or it
; speaks: the mouse's joystick reads each 60th move the mux off the
; cartridge onto the DAC's thresholds, heard while the sound is on; and
; while it speaks the joystick is not read (MouseOff: a key stops it)
ssc_opn         lbsr    ssc_open
                lbra    snd_off
ssc_nt          lbsr    snd_nv          ; (0.660: on while a voice sounds)
                lbra    ssc_note
ssc_qt          lbsr    ssc_none
                clr     sm_vm,pcr
                lbsr    snd_off
                lbra    ssc_quiet
ssc_sy          tst     joyPort         ; (0.655; a tester on 0.644: the system
                beq     syw_r           ;   paused while the cartridge spoke)
                lbsr    snd_on          ; the mouse on the left port: its reads
                lbra    ssc_say         ;   keep the cartridge's sound line
                                        ;   (mux 2) or silence (3): no buzz, so
                                        ;   the speech goes on in the background
                                        ;   (the sound left on until quiet or
                                        ;   close). The right port's reads put
                                        ;   the DAC on the speaker (the 0.642
                                        ;   buzz): waited for, the pointer held.
syw_r           jsr     MouseOff
                lbsr    snd_on
                lbsr    ssc_say
                pshs    cc
                ldd     k_ticks         ; the last part said: it starts (bit 6
                addd    #30             ;   clear) within a half second, then
                std     ssc_t,pcr       ;   ends (set again) within 15 seconds;
syw_1           lda     SSC_DATA        ;   the sound off after it
                bita    #$40
                beq     syw_2
                ldd     k_ticks
                cmpd    ssc_t,pcr
                bmi     syw_1
                bra     syw_4
syw_2           ldd     k_ticks
                addd    #900
                std     ssc_t,pcr
syw_3           lda     SSC_DATA
                bita    #$40
                bne     syw_4
                ldd     k_ticks
                cmpd    ssc_t,pcr
                bmi     syw_3
syw_4           lbsr    snd_off
                jsr     MouseUp
                puls    cc,pc

; key 1 (A0) .. 88 (C8): the AY-3-8913's period, 111860 / Hz
ssc_per         fdb     4068,3839,3624,3420,3228,3047,2876,2715
                fdb     2562,2419,2283,2155,2034,1920,1812,1710
                fdb     1614,1524,1438,1357,1281,1209,1141,1077
                fdb     1017,960,906,855,807,762,719,679
                fdb     641,605,571,539,508,480,453,428
                fdb     404,381,360,339,320,302,285,269
                fdb     254,240,226,214,202,190,180,170
                fdb     160,151,143,135,127,120,113,107
                fdb     101,95,90,85,80,76,71,67
                fdb     64,60,57,53,50,48,45,42
                fdb     40,38,36,34,32,30,28,27

; A song's tick (2026-12-28; the owner: the music sounds as if it conflicts
; with something, the speech is clear). The pak's own processor hands its
; sound chip a byte each 2.3 ms at 0.89 MHz, a register each 4.5: a chord sent
; voice by voice (pitch, volume, pitch, volume) began 9 to 18 ms apart. So
; the tick's notes are kept and sent together: the voices let go, the pitches
; begun now, their volumes one after another, then the pitches that come next
; (DV_NOTE, A = voice + 8), set while their voice is silent.
ssc_none        ldd     #$FFFF
                std     ssc_pn,pcr
                std     ssc_pn+2,pcr
                std     ssc_pn+4,pcr
                rts
ssc_keep        lbsr    snd_nv          ; (the voices sounding; voice + 8: not)
                leax    ssc_pn,pcr
                bita    #8
                beq     skp_1
                leax    3,x
skp_1           anda    #7
                cmpa    #3
                bhs     skp_x
                stb     a,x
skp_x           andcc   #$FE
                rts
ssc_tick        jsr     [ssc_tk,pcr]
                pshs    cc
                clra                    ; let go: those that sound and change
skt_1           leax    ssc_pn,pcr
                ldb     a,x
                cmpb    #$FF
                beq     skt_1n
                clrb
                bsr     ssc_amp
skt_1n          inca
                cmpa    #3
                bne     skt_1
                clra                    ; the pitches begun now
skt_2           leax    ssc_pn,pcr
                bsr     skt_p
                inca
                cmpa    #3
                bne     skt_2
                clra                    ; their volumes
skt_3           leax    ssc_pn,pcr
                ldb     a,x
                beq     skt_3n
                cmpb    #$FF
                beq     skt_3n
                bsr     ssc_lev
                bsr     ssc_amp
skt_3n          inca
                cmpa    #3
                bne     skt_3
                clra                    ; the pitches to come, if silent
skt_4           leax    ssc_sh+8,pcr
                tst     a,x
                bne     skt_4n
                leax    ssc_pn+3,pcr
                bsr     skt_p
skt_4n          inca
                cmpa    #3
                bne     skt_4
                bsr     ssc_none
                puls    cc,pc
; X = three keys, A = a voice: its pitch, if a key is there. A kept
skt_p           ldb     a,x
                beq     skp_r
                cmpb    #$FF
                bne     ssc_pit
skp_r           rts
; B = a note's amplitude at the master volume (3 dB a step on this chip; 13
; full, as it always was). A kept
ssc_lev         pshs    a,x
                lbsr    mv_step
                leax    ssc_lv,pcr
                ldb     a,x
                puls    a,x,pc
ssc_lv          fcb     0,3,4,4,5,6,6,7,8,8,9,10,10,11,12,12,13
; DV_VOL: the voices that sound, at the new volume
ssc_vol         clra
                ldb     sm_vm,pcr
scv_l           lsrb
                bcc     scv_n
                pshs    b
                bsr     ssc_lev
                bsr     ssc_amp
                puls    b
scv_n           inca
                cmpa    #3
                blo     scv_l
                andcc   #$FE
                rts
; A = a voice, B = its amplitude (A kept)
ssc_amp         pshs    a
                adda    #8
                lbsr    ssc_sreg
                puls    a,pc
; A = a voice, B = a key: its period (A kept)
ssc_pit         pshs    a
                decb
                lslb
                leax    ssc_per,pcr
                abx
                lda     mmuKind
                cmpa    #2
                bne     spt_1
                ldd     ,x              ; a Color Computer 3: twice the clock,
                lslb                    ;   twice the period
                rola
                cmpa    #$10            ; (12 bits)
                blo     spt_2
spt_1           ldd     ,x              ; coarse, fine
spt_2           pshs    a
                lda     1,s
                lsla
                lbsr    ssc_sreg        ; fine
                puls    b
                lda     ,s
                lsla
                inca
                lbsr    ssc_sreg        ; coarse
                puls    a,pc

ssc_tk          fdb     0
ssc_pn          rmb     3               ; the tick's keys ($FF none, 0 let go)
                rmb     3               ; the keys to come
ssc_mode        fcb     0               ; in the register pairs
ssc_end         fdb     0
ssc_beg         fdb     0
ssc_t           fdb     0
ssc_sh          rmb     14              ; the registers as last written
