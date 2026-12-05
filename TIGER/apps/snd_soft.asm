;----------------------------------------------------------------------
; snd_soft.asm - the Sound Library's software synthesis (0.606; the user,
; 2026-11-12: "three voices ... a key stops it"): two drivers, one engine.
;   dac_drv  the CoCo's own 6-bit DAC ($FF20, the sound mux on the DAC)
;   o90_drv  the Orchestra-90/CC: two 8-bit DACs, left $FF7A, right $FF7B
;            (the mux on the cartridge); voice 0 left, 1 right, 2 both
;
; Two loops, picked as DV_RUN starts (0.679; the user, 2026-11-21: "3 voice
; sound and 1 noise ... sawtooth, triangle, rectangle pulse width
; modulation, (white) noise", made the default):
;
; The square loop: three square waves, no volume, exactly 101 cycles a
; sample (8860 a second on a CoCo 2). Each voice is a 16-bit phase stepped
; every sample; its top bit is the square wave. Used while no program has
; asked for more (SN_VOICE, or a note on voice 3): the old sound, unchanged.
;
; The synth loop (sv_rich set): three voices, each a pulse (its width 1-255
; of 256, swept or not), a sawtooth or a triangle, and a fourth, pitched
; noise; each with a volume and an envelope (attack, decay, sustain,
; release). 187 cycles a sample on the DAC (4785 a second), 196 on the
; Orchestra-90 (4566). A voice's phase's top byte, less its offset (the
; pulse's width; 0 for the others), makes the wave: the pulse is the
; borrow of that subtraction (0 or the voice's level, no branch); the
; sawtooth and the triangle are its top 5 bits looked up in a table of 32
; steps at the voice's level (16 levels, made when the device opens). The
; noise is a page of random bytes read at the noise phase's top byte plus
; an offset changed every 60th, masked by its level. A voice's wave is
; changed by copying one of two 10-byte pieces of code (the same cycles)
; into the loop as it starts. Every 60th the envelopes, the sweeps and the
; noise's offset move on (rf_frame).
;
; Both loops count the samples (X) and look at the PIA's VSYNC flag once a
; sample: each time it is set (60 a second) the loop calls the manager's
; sm_tick (the keys, the buttons, the song) between two samples. That
; pause (about a millisecond) would flatten every note, so the phases are
; then moved on by the samples it cost (the samples a 60th should have,
; less those counted), as if the voices had kept sounding. Interrupts are
; off while it plays (an interrupt would hold a sample up 60 times a
; second: a buzz), so the pointer rests; the 60ths counted are given to the
; Kernal afterwards (AddTicks: the clock keeps time). The notes are heard
; only while SN_RUN or SN_PLAY runs (SNF_SOFT).
;
; The loops' state is in the library's own direct page (0.679: the first
; whole page after the module, S_ below), the tables in the pages after it
; (SL_MEM, the module's data memory); the direct page is the Kernal's again
; while sm_tick runs.
;----------------------------------------------------------------------
S_P0            equ     $00             ; the phases and their steps
S_I0            equ     $02
S_P1            equ     $04
S_I1            equ     $06
S_P2            equ     $08
S_I2            equ     $0A
S_AC            equ     $0C             ; a sample's sums
S_AR            equ     $0D
S_T             equ     $0E
S_Z             equ     $0F             ; always 0
S_P3            equ     $10             ; the noise's phase and step
S_I3            equ     $12
S_W0            equ     $14             ; the voices' tables (sawtooth,
S_W1            equ     $16             ;   triangle: at its level)
S_W2            equ     $18
S_O0            equ     $1A             ; the voices' offsets (a pulse's
S_O1            equ     $1B             ;   width, else 0)
S_O2            equ     $1C
S_L0            equ     $1D             ; a pulse's level, 0-63
S_L1            equ     $1E
S_L2            equ     $1F
S_NO            equ     $20             ; the noise's offset, its level
S_NV            equ     $21

; the tables: pages after the direct page
TB_SAW          equ     1               ; 16 levels x 32 steps
TB_TRI          equ     3
TB_NSE          equ     0               ; the noise: the direct page itself,
                                        ;   random bytes (0 or $FF) after the
                                        ;   loops' state ($22 up; the state's
                                        ;   own bytes, ever changing, as well)
SL_MEM          equ     ((mod_end+255)&$FF00)-mod_end+5*256
                                        ; (up to the page, then 5: the
                                        ;   module, its page and tables just
                                        ;   fit the 8K window)

; a voice's settings (vc_blk: each field 4 bytes, one a voice; SV_ST and
; SV_RAW 8, a word a voice)
SV_WAVE         equ     0               ; VW_ below (voice 3: the noise)
SV_WID          equ     4               ; the pulse's width (1-255)
SV_SWP          equ     8               ; its change each 60th (signed)
SV_AD           equ     12              ; attack, decay (nibbles)
SV_SR           equ     16              ; sustain, release
SV_VOL          equ     20              ; the volume x 17 (0-255)
SV_ENV          equ     24              ; the envelope now (0-255)
SV_STG          equ     28              ; 0 released, 1 attack, 2 decay
SV_ST           equ     32              ; the step at the synth's rate
SV_RAW          equ     40              ; the step at the square loop's
SV_SZ           equ     48

; the cycles a sample, as a step's factor: step + step x K / 256
K_DAC           equ     218             ; 187 / 101 = 1 + 218/256
K_O90           equ     241             ; 196 / 101

dac_drv         fcb     3
                fcb     SNF_SOFT|SNF_SPEECH|SNF_NOISE|SNF_SYNTH
                lbra    soft_ok         ; (always there)
                lbra    dac_open
                lbra    soft_close
                lbra    soft_note
                lbra    soft_quiet
                lbra    dac_run
                lbra    dac_say
                lbra    soft_stat
                lbra    soft_none
                lbra    soft_voice

o90_drv         fcb     3
                fcb     SNF_SOFT|SNF_SPEECH|SNF_NOISE|SNF_SYNTH
                lbra    soft_ok         ; (it cannot be found: chosen in
                lbra    o90_open        ;   Settings > Sound)
                lbra    soft_close
                lbra    soft_note
                lbra    soft_quiet
                lbra    o90_run
                lbra    o90_say
                lbra    soft_stat
                lbra    soft_none
                lbra    soft_voice

; DV_SAY (0.612): r0 = the text, spoken by the Speech Library (apps/
; speech.asm, TIGER's own voice: UICall $E0) on the DAC or the Orchestra-90,
; in the voice Settings > Sound sets (sndCfg+2, +3)
dac_say         clra
                bra     sft_say
o90_say         lda     #1
sft_say         ldb     sndCfg+3        ; (0.636: the sound switched on by the
                                        ;   Speech Library, once it speaks)        ; B: bit 0 female, bits 1-2 the speed
                andb    #3
                lslb
                pshs    b
                ldb     sndCfg+2
                andb    #1
                orb     ,s+
                jsr     UICall
                fcb     $E0
                pshs    cc              ; (carry set: it could not be loaded)
                bsr     snd_off
                puls    cc,pc

; (0.617; the user, 2026-11-14: a buzz while Music or Say & Play is open,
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

; (0.660; the user, 2026-11-17: a buzz after Say & Play's Tune) a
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
                bsr     snd_on
                puls    d,x,pc
snv_of          coma
                anda    sm_vm,pcr
                sta     sm_vm,pcr
                bne     snv_k
                bsr     snd_off
snv_k           puls    d,x
snv_x           rts
snv_bit         fcb     1,2,4
sm_vm           fcb     0               ; the voices sounding

soft_none       ldx     #DEV_NOT_FOUND
                orcc    #1
                rts
soft_stat       clra
soft_ok         andcc   #$FE
                rts

dac_open        clr     $FF20           ; (the DAC low before it is heard)
                clra                    ; the mux on the DAC
                lbsr    sm_mux
                lbsr    snd_off         ; (heard only while it plays)
                lda     #K_DAC
                bra     sfo_s
o90_open        clr     $FF7A
                clr     $FF7B
                lda     #$08            ; the mux on the cartridge
                lbsr    sm_mux
                lbsr    snd_off
                lda     #K_O90
sfo_s           sta     vc_k,pcr
                lbsr    sv_reset        ; (0.679) every voice as the old
                lbsr    rf_tabs         ;   square, the tables made
soft_quiet      leax    sf_inc,pcr
                ldb     #6
sfq_l           clr     ,x+
                decb
                bne     sfq_l
                leax    vc_blk+SV_ENV,pcr ; (0.679) the envelopes: silent
                ldb     #8              ;   (SV_ENV, SV_STG)
sfq_e           clr     ,x+
                decb
                bne     sfq_e
                andcc   #$FE
                rts
soft_close      bsr     soft_quiet
                lbra    sm_unmux

; DV_NOTE: A = voice (0-2; 3 the noise), B = key (0 off). The square loop's
; step (0: silent, its phase too when the loop next copies the steps in);
; the synth's: the step at its rate, kept after the note is let go (its
; release still sounds), the envelope started again or released
soft_note       cmpa    #4
                bhs     soft_ok
                pshs    a
                tstb
                beq     sfn_of
                decb
                lslb
                clra
                leay    snd_inc,pcr
                leay    d,y
                ldd     ,y
                pshs    d
                lda     sm_dx,pcr       ; (a CoCo 3's own driver: its FIRQ
                cmpa    #5              ;   keeps the rate: the step as is)
                beq     sfn_p
                lda     mmuKind         ; a CoCo 3: double speed, half the
                cmpa    #2              ;   step
                bne     sfn_p
                puls    d
                lsra
                rorb
                bra     sfn_h
sfn_p           puls    d
sfn_h           std     sv_tw,pcr
                ldb     ,s              ; the voice
                cmpb    #3
                bne     sfn_q
                lda     #1              ; (the noise: only the synth has it)
                sta     sv_rich,pcr
                bra     sfn_r
sfn_q           lslb                    ; the square loop's step
                leax    sf_inc,pcr
                abx
                ldd     sv_tw,pcr
                std     ,x
sfn_r           ldb     ,s              ; the step as given
                lslb
                leax    vc_blk+SV_RAW,pcr
                abx
                ldd     sv_tw,pcr
                std     ,x
                lbsr    sv_scl          ; and at the synth's rate
                pshs    d
                ldb     2,s
                lslb
                leax    vc_blk+SV_ST,pcr
                abx
                puls    d
                std     ,x
                puls    b
                leax    vc_blk+SV_STG,pcr
                lda     #1              ; the attack
                sta     b,x
                andcc   #$FE
                rts
sfn_of          puls    b
                leax    vc_blk+SV_STG,pcr
                clr     b,x             ; released
                cmpb    #3
                bhs     sfn_x
                lslb
                leax    sf_inc,pcr
                abx
                clr     ,x
                clr     1,x
sfn_x           andcc   #$FE
                rts

; sv_scl: D = a step at 101 cycles a sample, made the synth's: D + D x
; vc_k / 256
sv_scl          pshs    d
                lda     1,s
                ldb     vc_k,pcr
                mul
                sta     sv_tb,pcr
                lda     ,s
                ldb     vc_k,pcr
                mul
                addb    sv_tb,pcr
                adca    #0
                addd    ,s++
                rts

; DV_VOICE (0.679, SN_VOICE): A = voice (0-3), B = the setting (VS_), X =
; its value. The synth plays from then on.
soft_voice      cmpa    #4
                bhs     svo_no
                cmpb    #VS_VOL
                bhi     svo_no
                leau    vc_blk,pcr
                leau    a,u
                pshs    x
                lda     #1
                sta     sv_rich,pcr
                lda     1,s             ; (the value's low byte)
                tstb
                bne     svo_1
                cmpa    #VW_TRI         ; VS_WAVE
                bls     svo_w
                clra
svo_w           sta     SV_WAVE,u
                bra     svo_x
svo_1           decb
                bne     svo_2
                tsta                    ; VS_WIDTH (1-255)
                bne     svo_wd
                inca
svo_wd          sta     SV_WID,u
                bra     svo_x
svo_2           decb
                bne     svo_3
                sta     SV_SWP,u        ; VS_SWEEP
                bra     svo_x
svo_3           decb
                bne     svo_4
                ldd     ,s              ; VS_ENV: $ADSR
                sta     SV_AD,u
                stb     SV_SR,u
                bra     svo_x
svo_4           anda    #15             ; VS_VOL
                ldb     #17
                mul
                stb     SV_VOL,u
svo_x           puls    x
                andcc   #$FE
                rts
svo_no          ldx     #DEV_NOT_FOUND
                orcc    #1
                rts

; sv_reset: every voice the old square: a pulse half the period wide, its
; full volume, sounding at once and stopping at once; the square loop
sv_reset        leax    vc_blk,pcr
                ldb     #SV_SZ
svr_l           clr     ,x+
                decb
                bne     svr_l
                leax    vc_blk,pcr
                ldb     #4
svr_v           lda     #128
                sta     SV_WID,x
                lda     #$F0            ; sustain 15, release 0
                sta     SV_SR,x
                lda     #255
                sta     SV_VOL,x
                leax    1,x
                decb
                bne     svr_v
                clr     sv_rich,pcr
                rts

; sf_pg: A = the library's direct page (the first whole page after it)
sf_pg           leax    mod_end,pcr
                tfr     x,d
                tstb
                beq     sfp_x
                inca
sfp_x           rts

; rf_tabs: the sawtooth's and the triangle's 16 levels of 32 steps (step i
; at level L: wave(i) x L x 17 / 256, 0-61), then the noise's page. Once.
rf_tabs         tst     tb_ok,pcr
                bne     rft_x
                bsr     sf_pg
                adda    #TB_SAW
                clrb
                tfr     d,x
                clr     sv_tc,pcr       ; the wave: 0 sawtooth, 1 triangle
rft_w           clr     sv_tb,pcr       ; L x 17
rft_l           clr     sv_tw,pcr       ; i
rft_i           lda     sv_tw,pcr
                tst     sv_tc,pcr
                bne     rft_t
                lsla                    ; the sawtooth: i x 2
                bra     rft_m
rft_t           cmpa    #16             ; the triangle: up 4 a step, then
                blo     rft_u           ;   down (31 - i)
                coma
                adda    #32
rft_u           lsla
                lsla
rft_m           ldb     sv_tb,pcr
                mul
                sta     ,x+
                inc     sv_tw,pcr
                lda     sv_tw,pcr
                cmpa    #32
                blo     rft_i
                lda     sv_tb,pcr
                adda    #17
                sta     sv_tb,pcr
                bcc     rft_l
                inc     sv_tc,pcr
                lda     sv_tc,pcr
                cmpa    #2
                blo     rft_w
                lbsr    sf_pg           ; the noise: a 16-bit LFSR's low bit,
                ldb     #S_NV+1         ;   in the direct page past the state
                tfr     d,x
                stb     sv_tw,pcr
                ldd     #$ACE1
rft_n           lsra
                rorb
                bcc     rft_b
                eora    #$B4
rft_b           pshs    b
                andb    #1
                negb
                stb     ,x+
                puls    b
                inc     sv_tw,pcr
                bne     rft_n
                lda     #1
                sta     tb_ok,pcr
rft_x           rts

; rf_pat: X = a voice's piece of the synth loop, B = the voice: the code
; for its wave copied in (10 bytes, 22 cycles either way)
rf_pat          pshs    b
                leau    vc_blk,pcr
                lda     b,u             ; (SV_WAVE)
                leay    tp_tab,pcr
                tsta
                bne     rfp_c
                leay    tp_pul,pcr
rfp_c           ldb     #10
rfp_l           lda     ,y+
                sta     ,x+
                decb
                bne     rfp_l
                leax    -10,x
                ldb     ,s
                addb    #S_O0
                stb     1,x             ; its offset
                ldb     ,s
                lda     b,u
                bne     rfp_t
                addb    #S_L0           ; a pulse: its level
                bra     rfp_s
rfp_t           lslb                    ; a table: where it is
                addb    #S_W0
rfp_s           stb     7,x
                puls    b,pc
; the two pieces (the operands filled in by rf_pat)
tp_tab          fcb     $90,0           ; suba <S_On   the top byte less
                fcb     $12             ; nop          the offset (0)
                fcb     $44,$44,$44     ; lsra x 3     its top 5 bits
                fcb     $DE,0           ; ldu <S_Wn    at the voice's level
                fcb     $A6,$C6         ; lda a,u
tp_pul          fcb     $90,0           ; suba <S_On   the width: borrow
                fcb     $96,S_Z         ; lda <S_Z     (C kept)
                fcb     $82,0           ; sbca #0      0 or $FF
                fcb     $94,0           ; anda <S_Ln   0 or the level
                fcb     $1E,$88         ; exg a,a      (the same cycles)

; rf_frame: every 60th (the direct page the library's): each voice's
; envelope moved on, its level, its table or pulse, its step; a pulse's
; sweep; the noise's offset
rf_frame        lda     #3
                sta     rv_v,pcr
rff_v           ldb     rv_v,pcr
                leau    vc_blk,pcr
                leau    b,u
                lda     SV_STG,u
                beq     rff_rl
                deca
                bne     rff_dc
                lda     SV_AD,u         ; the attack: up
                lsra
                lsra
                lsra
                lsra
                lbsr    rf_rate
                addb    SV_ENV,u
                bcs     rff_af
                cmpb    #255
                bne     rff_as
rff_af          ldb     #255
                lda     #2
                sta     SV_STG,u
rff_as          stb     SV_ENV,u
                bra     rff_lv
rff_dc          lda     SV_SR,u         ; the decay: down to the sustain
                anda    #$F0            ;   level (S x 17)
                sta     sv_tb,pcr
                lsra
                lsra
                lsra
                lsra
                ora     sv_tb,pcr
                sta     sv_tb,pcr
                lda     SV_ENV,u
                cmpa    sv_tb,pcr
                bls     rff_lv
                lda     SV_AD,u
                anda    #$0F
                lbsr    rf_rate
                stb     sv_tc,pcr
                lda     SV_ENV,u
                suba    sv_tc,pcr
                bcs     rff_ds
                cmpa    sv_tb,pcr
                bhs     rff_dk
rff_ds          lda     sv_tb,pcr
rff_dk          sta     SV_ENV,u
                bra     rff_lv
rff_rl          lda     SV_SR,u         ; released: down to 0
                anda    #$0F
                lbsr    rf_rate
                stb     sv_tc,pcr
                lda     SV_ENV,u
                suba    sv_tc,pcr
                bcc     rff_rk
                clra
rff_rk          sta     SV_ENV,u
rff_lv          lda     SV_ENV,u        ; the level: 0-15
                ldb     SV_VOL,u
                mul
                lsra
                lsra
                lsra
                lsra
                sta     rv_lv,pcr
                ldb     #17             ; a pulse's (the noise's): 0-63
                mul
                lda     #63
                mul
                sta     rv_l,pcr
                ldb     rv_v,pcr        ; the step
                lslb
                leax    vc_blk+SV_ST,pcr
                ldd     b,x
                std     rv_st,pcr
                lda     rv_v,pcr
                cmpa    #3
                beq     rff_pt
                lda     SV_SWP,u        ; a pulse's sweep: the width, back
                beq     rff_w           ;   the other way at 16 and 240
                tfr     a,b
                sex
                addb    SV_WID,u
                adca    #0
                cmpd    #16
                blt     rff_bk
                cmpd    #240
                bgt     rff_bk
                stb     SV_WID,u
                bra     rff_w
rff_bk          neg     SV_SWP,u
rff_w           lda     SV_WAVE,u
                bne     rff_tb
                lda     SV_WID,u        ; a pulse: its width as the offset
                sta     rv_o,pcr
                bra     rff_pt
rff_tb          clr     rv_o,pcr        ; a table: at the level
                ldb     #TB_SAW
                cmpa    #VW_SAW
                beq     rff_tp
                ldb     #TB_TRI
rff_tp          addb    sf_pgv,pcr
                stb     sv_tb,pcr
                lda     rv_lv,pcr
                ldb     #32
                mul
                adda    sv_tb,pcr
                std     rv_w,pcr
rff_pt          ldb     rv_v,pcr        ; into the direct page
                lslb
                lslb
                leay    rf_off,pcr
                leay    b,y
                tfr     dp,a
                ldb     ,y
                tfr     d,x
                ldd     rv_st,pcr
                std     ,x
                tfr     dp,a
                ldb     3,y
                tfr     d,x
                lda     rv_l,pcr
                sta     ,x
                ldb     1,y
                beq     rff_nx          ; (the noise: no table, no offset)
                tfr     dp,a
                tfr     d,x
                ldd     rv_w,pcr
                std     ,x
                tfr     dp,a
                ldb     2,y
                tfr     d,x
                lda     rv_o,pcr
                sta     ,x
rff_nx          dec     rv_v,pcr
                lbpl    rff_v
                ldd     sv_rnd,pcr      ; the noise's offset: the LFSR on
                lsra
                rorb
                bcc     rff_r
                eora    #$B4
rff_r           std     sv_rnd,pcr
                stb     <S_NO
                rts
; each voice's places in the direct page: its step, table, offset, level
rf_off          fcb     S_I0,S_W0,S_O0,S_L0
                fcb     S_I1,S_W1,S_O1,S_L1
                fcb     S_I2,S_W2,S_O2,S_L2
                fcb     S_I3,0,0,S_NV

; rf_rate: A = a rate's nibble: B = the envelope's change a 60th
rf_rate         leax    rt_tab,pcr
                ldb     a,x
                rts
rt_tab          fcb     255,128,64,43,32,21,16,12,8,6,5,4,3,2,1,1

; the steps into the direct page; a silent voice's phase to 0
sf_copy         leax    sf_inc,pcr
                ldd     ,x
                std     <S_I0
                bne     sfc_1
                std     <S_P0
sfc_1           ldd     2,x
                std     <S_I1
                bne     sfc_2
                std     <S_P1
sfc_2           ldd     4,x
                std     <S_I2
                bne     sfc_3
                std     <S_P2
sfc_3           rts

; the run's start (the direct page the library's, interrupts off; A = 0
; the DAC, 1 the Orchestra-90): the phases 0, the steps in; sf_e: the
; samples a 60th (50th) has, twice that on a CoCo 3: the square loop's
; 148 (177 PAL), the synth's on the DAC 80 (96), on the Orchestra-90 76 (91)
sf_begin        sta     sf_drv,pcr
                lbsr    sf_pg
                sta     sf_pgv,pcr
                ldd     #0
                std     <S_P0
                std     <S_P1
                std     <S_P2
                std     <S_P3
                sta     <S_Z
                std     sf_cnt,pcr
                leax    sf_rates,pcr
                tst     sv_rich,pcr
                beq     sfb_0
                leax    2,x
                tst     sf_drv,pcr
                beq     sfb_0
                leax    2,x
sfb_0           ldb     ,x
                lda     tickRate
                cmpa    #50
                bne     sfb_1
                ldb     1,x
sfb_1           clra
                std     sf_e,pcr
                lda     mmuKind
                cmpa    #2
                bne     sfb_2
                ldd     sf_e,pcr
                lslb
                rola
                std     sf_e,pcr
sfb_2           tst     sv_rich,pcr
                beq     sfb_3
                lbsr    rf_frame
                bra     sfb_4
sfb_3           lbsr    sf_copy
sfb_4           lda     PIA0_DB         ; (an old VSYNC flag cleared)
                ldx     #0
                rts
sf_rates        fcb     148,177,80,96,76,91

; a VSYNC: counted; the phases moved on by the samples the last pause
; cost; sm_tick called (in the Kernal's direct page); the steps in again;
; X = 0. Carry set: stop
sf_tick         lda     PIA0_DB         ; (the flag cleared)
                ldd     sf_cnt,pcr
                addd    #1
                std     sf_cnt,pcr
                stx     sf_d,pcr        ; the samples missed: sf_e - X,
                ldd     sf_e,pcr        ;   0-255
                subd    sf_d,pcr
                bpl     sft_1
                ldd     #0
sft_1           tsta
                beq     sft_2
                ldb     #255
sft_2           stb     sf_d,pcr
                beq     sft_t
                lda     <S_I0+1         ; each phase += its step x missed
                mul
                addd    <S_P0
                std     <S_P0
                lda     <S_I0
                ldb     sf_d,pcr
                mul
                addb    <S_P0
                stb     <S_P0
                lda     <S_I1+1
                ldb     sf_d,pcr
                mul
                addd    <S_P1
                std     <S_P1
                lda     <S_I1
                ldb     sf_d,pcr
                mul
                addb    <S_P1
                stb     <S_P1
                lda     <S_I2+1
                ldb     sf_d,pcr
                mul
                addd    <S_P2
                std     <S_P2
                lda     <S_I2
                ldb     sf_d,pcr
                mul
                addb    <S_P2
                stb     <S_P2
sft_t           pshs    dp
                clra
                tfr     a,dp
                lbsr    sm_tick
                puls    dp              ; (the carry kept)
                bcs     sft_x
                tst     sv_rich,pcr
                beq     sft_c
                lbsr    rf_frame
                bra     sft_d
sft_c           lbsr    sf_copy
sft_d           ldx     #0
                andcc   #$FE
sft_x           rts

; DV_RUN (the CoCo's DAC)
dac_run         pshs    cc,dp
                lbsr    sf_pg
                tfr     a,dp
                orcc    #CC_I|CC_F
                clra
                lbsr    sf_begin
                lbsr    snd_on
                tst     sv_rich,pcr
                bne     rl_go
dl              ldd     <S_P0           ; the square loop: 101 cycles a
                addd    <S_I0           ;   sample, always
                std     <S_P0
                anda    #$80
                lsra
                sta     <S_AC
                ldd     <S_P1
                addd    <S_I1
                std     <S_P1
                anda    #$80
                lsra
                adda    <S_AC
                sta     <S_AC
                ldd     <S_P2
                addd    <S_I2
                std     <S_P2
                anda    #$80
                lsra
                adda    <S_AC
                sta     $FF20           ; (bit 1, the RS-232 line: 0)
                leax    1,x             ; (a sample counted)
                nop
                nop
                brn     dl
                lda     PIA0_CB         ; a VSYNC?
                bpl     dl
                lbsr    sf_tick
                bcc     dl
rl_end          clr     $FF20
                lbra    sf_end
rl_go           leax    rs0,pcr         ; the synth: each voice's wave in
                clrb
                lbsr    rf_pat
                leax    rs1,pcr
                ldb     #1
                lbsr    rf_pat
                leax    rs2,pcr
                ldb     #2
                lbsr    rf_pat
rl_y            lda     sf_pgv,pcr      ; Y: the noise's page
                adda    #TB_NSE
                clrb
                tfr     d,y
                ldx     #0
rl              ldd     <S_P0           ; the synth loop: 187 cycles a
                addd    <S_I0           ;   sample, always
                std     <S_P0
rs0             fcb     $90,S_O0,$12,$44,$44,$44,$DE,S_W0,$A6,$C6
                sta     <S_AC
                ldd     <S_P1
                addd    <S_I1
                std     <S_P1
rs1             fcb     $90,S_O1,$12,$44,$44,$44,$DE,S_W1,$A6,$C6
                adda    <S_AC
                sta     <S_AC
                ldd     <S_P2
                addd    <S_I2
                std     <S_P2
rs2             fcb     $90,S_O2,$12,$44,$44,$44,$DE,S_W2,$A6,$C6
                adda    <S_AC
                sta     <S_AC
                ldd     <S_P3           ; the noise
                addd    <S_I3
                std     <S_P3
                adda    <S_NO
                lda     a,y
                anda    <S_NV
                adda    <S_AC
                anda    #$FC
                sta     $FF20
                leax    1,x             ; (a sample counted)
                lda     PIA0_CB         ; a VSYNC?
                bpl     rl
                lbsr    sf_tick
                lbcs    rl_end
                lda     sf_pgv,pcr      ; (Y again: sm_tick may use it)
                adda    #TB_NSE
                clrb
                tfr     d,y
                bra     rl

; DV_RUN (the Orchestra-90)
o90_run         pshs    cc,dp
                lbsr    sf_pg
                tfr     a,dp
                orcc    #CC_I|CC_F
                lda     #1
                lbsr    sf_begin
                lbsr    snd_on
                tst     sv_rich,pcr
                bne     orl_go
ol              ldd     <S_P0           ; the square loop: 101 cycles a
                addd    <S_I0           ;   sample, always
                std     <S_P0
                anda    #$80
                sta     <S_AC
                ldd     <S_P1
                addd    <S_I1
                std     <S_P1
                anda    #$80
                sta     <S_AR
                ldd     <S_P2
                addd    <S_I2
                std     <S_P2
                anda    #$80
                lsra
                tfr     a,b
                adda    <S_AC
                sta     $FF7A
                addb    <S_AR
                stb     $FF7B
                leax    1,x             ; (a sample counted)
                lda     PIA0_CB         ; a VSYNC?
                bpl     ol
                lbsr    sf_tick
                bcc     ol
orl_end         clr     $FF7A
                clr     $FF7B
                lbra    sf_end
orl_go          leax    os0,pcr         ; the synth: each voice's wave in
                clrb
                lbsr    rf_pat
                leax    os1,pcr
                ldb     #1
                lbsr    rf_pat
                leax    os2,pcr
                ldb     #2
                lbsr    rf_pat
                lda     sf_pgv,pcr
                adda    #TB_NSE
                clrb
                tfr     d,y
                ldx     #0
orl             ldd     <S_P0           ; the synth loop: 196 cycles a
                addd    <S_I0           ;   sample, always: voice 0 left,
                std     <S_P0           ;   1 right, 2 and the noise both
os0             fcb     $90,S_O0,$12,$44,$44,$44,$DE,S_W0,$A6,$C6
                sta     <S_AC
                ldd     <S_P1
                addd    <S_I1
                std     <S_P1
os1             fcb     $90,S_O1,$12,$44,$44,$44,$DE,S_W1,$A6,$C6
                sta     <S_AR
                ldd     <S_P2
                addd    <S_I2
                std     <S_P2
os2             fcb     $90,S_O2,$12,$44,$44,$44,$DE,S_W2,$A6,$C6
                sta     <S_T
                ldd     <S_P3           ; the noise
                addd    <S_I3
                std     <S_P3
                adda    <S_NO
                lda     a,y
                anda    <S_NV
                adda    <S_T
                tfr     a,b
                adda    <S_AC
                sta     $FF7A
                addb    <S_AR
                stb     $FF7B
                leax    1,x             ; (a sample counted)
                lda     PIA0_CB         ; a VSYNC?
                bpl     orl
                lbsr    sf_tick
                lbcs    orl_end
                lda     sf_pgv,pcr
                adda    #TB_NSE
                clrb
                tfr     d,y
                bra     orl

; the run's end: the sound off, the 60ths to the Kernal (in its direct
; page), the interrupts and the direct page as they were
sf_end          lbsr    snd_off
                lda     1,s
                tfr     a,dp
                ldd     sf_cnt,pcr
                jsr     AddTicks
                puls    cc,dp,pc

sf_inc          rmb     6               ; each voice's step (square loop)
sf_cnt          fdb     0               ; the 60ths gone by
sf_e            fdb     0               ; the samples a 60th has
sf_d            fdb     0               ; the samples the pause cost
sf_drv          fcb     0               ; 0 the DAC, 1 the Orchestra-90
sf_pgv          fcb     0               ; the direct page
vc_blk          rmb     SV_SZ           ; the voices' settings (SV_)
sv_rich         fcb     0               ; the synth plays (not the square)
vc_k            fcb     0               ; the step's factor (K_)
sv_rnd          fdb     $ACE1           ; the noise offset's LFSR
sv_tw           fdb     0               ; working
sv_tb           fcb     0
sv_tc           fcb     0
tb_ok           fcb     0               ; the tables made
rv_st           fdb     0               ; rf_frame's: a voice's step,
rv_w            fdb     0               ;   table, offset, levels
rv_o            fcb     0
rv_l            fcb     0
rv_lv           fcb     0
rv_v            fcb     0               ; the voice
