; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; snd_gmc.asm - the Sound Library's driver for the Games Master Cartridge
; (0.606): a Texas Instruments SN76489 at $FF41 on a 4 MHz clock (three
; square tones and noise; the Tandy 1000's own chip is its cousin, so
; DeskMate's songs map one to one). Write-only: it cannot be found, so it
; is chosen in Settings > Sound, with its Multi-Pak slot (it answers in the
; SCS range, $FF40-$FF5F, as the floppy controller does: its slot is
; selected for each write and the old one put back; no slot: no Multi-Pak).
; A tone: the latch byte 1 cc 0 llll (cc the channel, llll the period's low
; 4 bits), then 0 0 hhhhhh (its high 6); a volume: 1 cc 1 aaaa (attenuation,
; 0 loud, 15 off). The chip needs 32 of its clocks (8 us) between writes.
; Its lowest tone is 122 Hz: lower notes are played an octave (or two) up
; (tools/mksndtab.py).
;----------------------------------------------------------------------
GMC_PSG         equ     $FF41
MPI_SEL         equ     $FF7F           ; the Multi-Pak: CTS bits 4-5, SCS 0-1

gmc_drv         fcb     3
                fcb     SNF_MUSIC|SNF_TONE|SNF_NOISE|SNF_BACKGND
                lbra    gmc_find        ; (chosen in Settings > Sound)
                lbra    gmc_opn         ; (0.642: the sound on only while a
                lbra    gmc_close       ;   note is set: snd_ssc.asm)
                lbra    gmc_nt
                lbra    gmc_qt
                lbra    hw_run
                lbra    soft_none
                lbra    soft_stat
                lbra    soft_none
                lbra    soft_none       ; (DV_VOICE, DV_BG: none)
                lbra    soft_none
                lbra    gmc_vol

; gmc_put: A to the chip (its Multi-Pak slot selected meanwhile)
gmc_put         pshs    a,b,cc
                orcc    #CC_I|CC_F
                ldb     sndCfg+1        ; the slot: 1-4 (0: no Multi-Pak)
                beq     gmp_w
                lda     MPI_SEL
                sta     gmc_sel,pcr
                anda    #$FC
                decb
                andb    #3
                pshs    b
                ora     ,s+
                sta     MPI_SEL
gmp_w           lda     1,s             ; (CC, A, B on the stack)
                sta     GMC_PSG
                nop                     ; (8 us before the next write: the
                nop                     ;   rest of this and the caller's
                nop                     ;   next call take that)
                ldb     sndCfg+1
                beq     gmp_x
                lda     gmc_sel,pcr
                sta     MPI_SEL
gmp_x           puls    a,b,cc,pc

; (0.611) not where the floppy controller is: its WD1793's track register
; written and read back in the slot chosen (or, with no Multi-Pak chosen,
; whichever the Multi-Pak has on). There, $FF41 is the controller's own
; latch: a byte for the chip would turn on its HALT and stop the computer
; (2026-11-13). Carry set: the controller is there.
gmc_fdc         pshs    cc
                orcc    #CC_I|CC_F
                ldb     sndCfg+1
                beq     gmf_1
                lda     MPI_SEL
                sta     gmc_sel,pcr
                anda    #$FC
                decb
                andb    #3
                pshs    b
                ora     ,s+
                sta     MPI_SEL
gmf_1           lda     $FF49
                pshs    a
                lda     #$5A
                sta     $FF49
                ldb     $FF49
                puls    a
                cmpb    #$5A
                bne     gmf_2
                sta     $FF49           ; (put back)
gmf_2           pshs    b
                ldb     sndCfg+1
                beq     gmf_3
                lda     gmc_sel,pcr
                sta     MPI_SEL
gmf_3           puls    b
                puls    cc
                cmpb    #$5A
                beq     gmf_y
                andcc   #$FE
                rts
gmf_y           orcc    #1
                rts

; DV_FIND: there unless the floppy controller is (the CoCo's own sound then)
gmc_find        bsr     gmc_fdc
                bcc     gmd_x
                ldx     #DEV_NOT_FOUND
gmd_x           rts

gmc_open        lda     #$FF            ; silent first (it starts with any
                lbsr    gmc_put         ;   tones), the noise off too
                bsr     gmc_quiet
                lda     #$08            ; then the mux on the cartridge
                lbsr    sm_mux
                andcc   #$FE
                rts
gmc_opn         lbsr    gmc_open
                lbra    snd_off
gmc_nt          lbsr    snd_nv          ; (0.660: on while a voice sounds)
                lbra    gmc_note
gmc_qt          clr     sm_vm,pcr
                lbsr    snd_off
                lbra    gmc_quiet
gmc_quiet       lda     #$9F            ; the three tones' volumes off
                lbsr    gmc_put
                lda     #$BF
                lbsr    gmc_put
                lda     #$DF
                lbsr    gmc_put
                andcc   #$FE
                rts
gmc_close       bsr     gmc_quiet
                lda     #$FF
                lbsr    gmc_put
                lbra    sm_unmux

; DV_NOTE: A = voice (0-2), B = key (0 off)
gmc_note        cmpa    #3
                bhs     gmn_x
                lsla                    ; (the channel in bits 5-6)
                lsla
                lsla
                lsla
                lsla
                ora     #$80
                pshs    a
                tstb
                beq     gmn_off
                decb
                lslb
                clra
                leax    snd_gmc,pcr
                leax    d,x
                ldd     ,x              ; the period
                pshs    d
                andb    #$0F            ; the latch byte, its low 4 bits
                orb     2,s
                tfr     b,a
                lbsr    gmc_put
                puls    d               ; then its high 6
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                andb    #$3F
                tfr     b,a
                lbsr    gmc_put
                puls    a               ; its volume
                bsr     gmc_att
gmn_x           andcc   #$FE
                rts
gmn_off         puls    a
                ora     #$1F            ; off
                lbsr    gmc_put
                andcc   #$FE
                rts

; A = a voice's latch byte ($80, $A0, $C0): its attenuation as the master
; volume has it (2 dB a step; 15 off)
gmc_att         pshs    a
                lbsr    mv_step
                nega
                adda    #16             ; 0 full .. 15, 16 silent
                cmpa    #15
                beq     gma_l           ; (the lowest is still heard)
                blo     gma_1
                lda     #15
                bra     gma_1
gma_l           deca
gma_1           ora     #$10
                ora     ,s+
                lbra    gmc_put
; DV_VOL: the voices that sound, at the new volume
gmc_vol         lda     #$80
                ldb     sm_vm,pcr
gmv_l           lsrb
                bcc     gmv_n
                pshs    d
                bsr     gmc_att
                puls    d
gmv_n           adda    #$20
                cmpa    #$E0
                blo     gmv_l
                andcc   #$FE
                rts

gmc_sel         fcb     0
