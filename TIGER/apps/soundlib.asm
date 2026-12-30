; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; soundlib.asm - TIGER's Sound Library, the sound manager (0.599; the
; manager since 0.605, 2026-11-12). An as-needed library
; answering to the Kernal (IOCall $C0 up, kernal/files.asm sn_desc);
; include/soundlib.inc: the calls.
;
; A program plays notes by voice and piano key, or a whole song; a driver
; makes them on its device. Each driver is a module of its own (2026-12-28:
; "Sound SSC", "Sound O90", "Sound GMC"; apps/snddrv.inc), loaded when its
; device is the one in use, with a table (DV_ offsets below): how many
; voices, what it can do, then its routines. So every program and every
; song plays on whichever is there.
;
; The computer's own sound (2026-12-28, the owner: as OS-9 has it) is no
; music device: it makes a tone (SN_TONE: a pitch, a length, a volume; the
; program waits) and the beep nobody waits for
; (SN_BEEP), on every machine. Voices, songs and speech need a sound device.
; SN_OPEN's flags and SN_CAPS tell a program which it has.
;
; A driver's DV_RUN calls sm_tick every 60th of a second (counted in its
; own way: the VSYNC count, or samples made) until sm_tick answers carry
; set; sm_tick checks the keyboard and the buttons itself (straight from
; the PIA, so it works with interrupts off too) and steps the song.
;
; Songs: Tandy DeskMate's (.SNG; docs/deskmate-sng.md). The score's own
; section gives each bar's length (in 96ths of a whole note), so the
; repeats, the first and second endings and the tempo changes are placed
; in time; a plan of segments is made from them first (sp_plan), then the
; voices are played through it, each placed by time at a jump (a repeat
; goes back to where a snapshot was taken: no searching from the start).
; Times are in 192nds of a whole note (48 to a quarter).
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "soundlib.inc"
                include "devtab.inc"
                include "aksyms.inc"            ; (0.701) am_set

; a driver's table
DV_VOICES       equ     0               ; fcb: its voices
DV_FLAGS        equ     1               ; fcb: SNF_ bits
DV_FIND         equ     2               ; there? carry set if not
DV_OPEN         equ     5               ; the CoCo's sound switched to it
DV_CLOSE        equ     8               ; quiet, the CoCo's sound as it was
DV_NOTE         equ     11              ; A = voice, B = key (0 off); A = voice
                                        ;   + 8: the key it sounds next (a
                                        ;   driver may ignore it)
DV_QUIET        equ     14
DV_RUN          equ     17              ; sm_tick each 60th until carry set
DV_SAY          equ     20              ; r0 = text
DV_STAT         equ     23              ; A: bit 0 speaking
DV_REG          equ     26              ; A = register, B = value
DV_VOICE        equ     29              ; (0.679) A = voice, B = VS_, X = value
                                        ;   (SNF_SYNTH drivers only)
MD_NAME         equ     2               ; (a module's descriptor: its name,
MD_VEC          equ     4               ;   its export: the table's address)
DV_VOL          equ     35              ; (2026-12-30) the master volume changed:
                                        ;   what sounds now follows (a driver's
                                        ;   notes ask for it by themselves)
DV_BG           equ     32              ; (2026-12-20) the song set up: played
                                        ;   in the background from now
                                        ;   (SNF_BGSONG drivers only)

MOUSE_BIT       equ     %00100000       ; pressFlag: the button changed

; the song player
MAXSEC          equ     6               ; sections looked at
MAXM            equ     48              ; marks (repeats, endings): 3 bytes
MAXT            equ     16              ; tempos: 3 bytes (time, bpm)
MAXS            equ     32              ; segments: 4 bytes (from, to)
NV              equ     3               ; voices a song has at most
M_RS            equ     1               ; a repeat's start
M_RE            equ     2               ;   its end
M_E1            equ     3               ; the first ending
M_E2            equ     4               ; the second
; a voice
V_PTR           equ     0               ; its next word (0: done)
V_TEND          equ     2               ; when its next note starts
V_PCUR          equ     4               ; the note now: where, when
V_TCUR          equ     6
V_TOFF          equ     8               ; when the note now is let go
V_ON            equ     10              ; sounding
V_IX            equ     11              ; the voice's number
V_SNP           equ     12              ; a snapshot (where, when), taken at
V_SNT           equ     14              ;   each segment's start
V_BEG           equ     16              ; its first word
VSZ             equ     18

SND_INC         equ     1               ; (snd_tab.inc: the tone's steps)
BUILTIN         equ     4               ; the computer's own sound

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     sn_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Sound Library"
sn_exports      fdb     sn_main

; sn_main: to the call's LBRA in sn_tab, every register as it came
sn_main
                leas    -2,s
                pshs    d,x
                leax    sn_tab,pcr
                ldb     tkIx
                abx
                stx     4,s
                puls    d,x,pc

sn_tab          lbra    sm_open         ; 0  SN_OPEN
                lbra    sm_close        ; 3  SN_CLOSE
                lbra    sm_say          ; 6  SN_SAY
                lbra    sm_note         ; 9  SN_NOTE
                lbra    sm_quiet        ; 12 SN_QUIET
                lbra    sm_stat         ; 15 SN_STAT
                lbra    sm_run          ; 18 SN_RUN
                lbra    sm_song         ; 21 SN_SONG
                lbra    sm_play         ; 24 SN_PLAY
                lbra    sm_reg          ; 27 SN_REG
                lbra    sm_prep         ; 30 SN_PREP (0.619)
                lbra    sm_voice        ; 33 SN_VOICE (0.679)
                lbra    sm_amb          ; 36 SN_AMBIENT (0.701)
                lbra    sm_bgplay       ; 39 SN_BGPLAY (2026-12-20)
                lbra    sm_tone         ; 42 SN_TONE (2026-12-28)
                lbra    sm_beep         ; 45 SN_BEEP
                lbra    sm_caps         ; 48 SN_CAPS
                lbra    sm_volume       ; 51 SN_VOLUME (2026-12-30)

; the drivers, numbered as Settings > Sound names them (sndCfg): 1 the
; Speech/Sound Cartridge, 2 the Orchestra-90, 3 the Games Master Cartridge;
; 4 the computer's own sound, here. Each: its module's name, what it is for
; SN_CAPS (SC_CHIP, SC_BOARD), its lowest key, its name
drvinf          fdb     di_1-drvinf,di_2-drvinf,di_3-drvinf,di_4-drvinf
di_1            fcb     SC_CHIP,1
                fcn     "Speech/Sound Pak"
                fcn     "Sound SSC"
di_2            fcb     SC_BOARD,1
                fcn     "Orchestra-90"
                fcn     "Sound O90"
di_3            fcb     SC_CHIP,27
                fcn     "Games Master"
                fcn     "Sound GMC"
di_4            fcb     SC_BUILTIN,1
                fcn     "built in"
bi_drv          fcb     0               ; (its table: no voices, a tone)
                fcb     SNF_TONE

;----------------------------------------------------------------------
; the calls
;----------------------------------------------------------------------
; U = the open driver's table (Z set: none)
sm_drv          ldb     sm_dx,pcr
                beq     smd_x
                leau    bi_drv,pcr
                cmpb    #BUILTIN
                beq     smd_o
                ldu     d_ed+MD_VEC,pcr
smd_o           andcc   #~5             ; (Z, carry clear)
smd_x           rts
; Y = device B's drvinf entry (B 1-4)
sm_inf          pshs    d
                leay    drvinf,pcr
                decb
                lslb
                ldd     b,y
                leay    d,y
                puls    d,pc

; sm_mus: as sm_need, and the device makes music (its voices are asked
; for). Carry set, X = NO_SOUND_DEV: the computer's own sound
sm_mus          lbsr    sm_need
                bcs     smm_x
                lda     DV_FLAGS,u
                bita    #SNF_MUSIC
                bne     smm_x           ; (carry clear)
sm_cant         ldx     #NO_SOUND_DEV
                orcc    #1
smm_x           rts

; a device open, if none is (the library may have been read again since)
sm_need         bsr     sm_drv
                bne     smn_x
                bsr     sm_open
                bcs     smn_x
                bsr     sm_drv
smn_x           rts                     ; (carry clear, U, if open)

sm_open         lbsr    sm_drv
                bne     smo_i
                lda     sndCfg          ; the one chosen in Settings > Sound
                beq     smo_a
                cmpa    #BUILTIN
                bhs     smo_b
                bsr     smo_try
                bcc     smo_i
smo_a           lda     #1              ; found by TIGER, or the one chosen is
                bsr     smo_try         ;   not there: the one that answers
                bcc     smo_i
smo_b           lda     #BUILTIN        ; else the computer's own
                sta     sm_dx,pcr
smo_i           lbsr    sm_drv
                ldd     ,u              ; A = voices, B = flags
                andcc   #$FE
                rts
sm_none         ldx     #DEV_NOT_FOUND
                orcc    #1
                rts
; smo_try: device A (1-3) tried: its driver loaded, there, opened (carry
; clear), or not (set). The Speech/Sound Cartridge is asked before its
; driver is read from the disk: most machines have none
smo_try         sta     sm_dx,pcr
                cmpa    #1
                bne     smt_l
                lbsr    smt_ssc
                bcs     smt_no
smt_l           bsr     smt_load
                bcs     smt_no
                lbsr    sm_drv
                jsr     DV_FIND,u
                bcs     smt_nf
                lbsr    sm_drv
                jsr     DV_OPEN,u
                andcc   #$FE
                rts
smt_nf          bsr     smt_free
smt_no          clr     sm_dx,pcr       ; (CLR clears the carry: set again)
                orcc    #1
                rts
; device sm_dx's module read into the pool (r0-r15 the caller's: kept)
smt_load        ldb     sm_dx,pcr
                lbsr    sm_inf
                leay    2,y
smt_n           tst     ,y+             ; (its name, then the module's)
                bne     smt_n
                leax    d_ed,pcr
                sty     MD_NAME,x
                ldy     #r0
                ldb     #16
smt_s           ldu     ,y++
                pshs    u
                decb
                bne     smt_s
                stx     mdl_d
                jsr     md_load
                ldy     #r0+32
                ldb     #16
smt_r           puls    u
                stu     ,--y
                decb
                bne     smt_r
                rts                     ; (the carry: md_load's)
smt_free        leax    d_ed,pcr
                jmp     md_free

sm_close        lbsr    sm_drv
                beq     smc_x
                ldb     sm_dx,pcr
                cmpb    #BUILTIN
                beq     smc_b
                jsr     DV_CLOSE,u
                bsr     smt_free
smc_b           clr     sm_dx,pcr
smc_x           andcc   #$FE
                rts

; SN_TONE (2026-12-28), as OS-9's SS.Tone: A = the pitch, a piano key (1-88),
; B = the volume (0-63), X = 60ths (up to 255): the tone played, then back.
; On the computer's own sound the processor makes it, interrupts off (the
; clock is put right after it; the pointer and the tasks rest); on a sound device its
; first voice does, at the device's volume
sm_tone         tsta
                beq     tn_iv
                cmpa    #88
                bls     tn_k
tn_iv          ldx     #INV_PARAM
                orcc    #1
                rts
tn_k           cmpx    #255
                bls     tn_c
                ldx     #255
tn_c           pshs    d,x
                lbsr    sm_need
                lda     DV_FLAGS,u
                bita    #SNF_MUSIC
                beq     tn_dac
                ldb     ,s              ; the device's voice 0
                clra
                jsr     DV_NOTE,u
                ldd     2,s
                beq     tn_h
                std     sm_cnt,pcr
                clr     sm_mode,pcr
                lbsr    sm_drv
                lbsr    sm_go
tn_h            lbsr    sm_drv
                ldd     #0
                jsr     DV_NOTE,u
tn_x            andcc   #$FE
                puls    d,x,pc
                include "../drivers/dactone.inc"

; SN_BEEP (2026-12-28): the beep nobody waits for: the frame's interrupt
; makes it (kernal/hw_beep.asm), 2 of each 16 milliseconds, a tenth of a
; second long. Any device, any machine
sm_beep         lbsr    mv_step         ; (muted, or volume 0: none)
                beq     smb_x
                lda     #BP_LEN
                sta     bp_n
smb_x           andcc   #$FE
                rts

; SN_CAPS (2026-12-28): X = SC_SIZE bytes: what the device in use is and can
; do (SC_, include/soundlib.inc)
sm_caps         pshs    x
                lbsr    sm_need
                ldx     ,s
                lda     sm_dx,pcr
                sta     SC_DEV,x
                tfr     a,b
                lbsr    sm_inf
                ldd     ,y++            ; its kind, its lowest key
                sta     SC_KIND,x
                stb     SC_LOW,x
                lda     mmuKind
                cmpa    #2
                bne     smk_1
                lda     #13
                sta     SC_LOW,x
smk_1
                lda     #88
                sta     SC_HIGH,x
                ldd     ,u
                std     SC_VOICES,x     ; (and SC_FLAGS)
                leax    SC_NAME,x
                ldb     #SC_SIZE-SC_NAME
smk_l           lda     ,y+
                sta     ,x+
                beq     smk_z
                decb
                bne     smk_l
                clr     ,-x
smk_z           ldx     ,s
                lda     #16
                ldb     SC_DEV,x
                cmpb    #1
                bne     smk_v
                lda     #11             ; (the pak's chip: steps of 3 dB)
smk_v           sta     SC_VOL,x
                andcc   #$FE
                puls    x,pc

; SN_VOLUME (2026-12-30): the master volume, 0-63, and mute (SNV_)
sm_volume       cmpa    #SNV_ASK
                beq     svl_a
                ldb     sndCfg+2
                cmpa    #63
                bhi     svl_m
                nega                    ; the volume: 63 less it, in bits 2-7
                adda    #63
                lsla
                lsla
                ldb     sndCfg+3
                andb    #3
                pshs    b
                ora     ,s+
                sta     sndCfg+3
                bra     svl_d
svl_m           suba    #SNV_MUTE
                bne     svl_1
                orb     #$80
                bra     svl_s
svl_1           deca
                bne     svl_2
                andb    #$7F
                bra     svl_s
svl_2           deca
                bne     svl_no
                eorb    #$80
svl_s           stb     sndCfg+2
svl_d           lbsr    mv_step         ; silent: the ambient sound ends too
                bne     svl_v
                ldx     #0
                jsr     am_set
svl_v           lbsr    sm_drv          ; the device in use, if there is one
                beq     svl_a
                lda     sm_dx,pcr
                cmpa    #BUILTIN
                beq     svl_a
                jsr     DV_VOL,u
svl_a           lda     sndCfg+3
                coma
                lsra
                lsra
                clrb
                tst     sndCfg+2
                bpl     svl_x
                incb
svl_x           andcc   #$FE
                rts
svl_no          ldx     #INV_PARAM
                orcc    #1
                rts

sm_say          lbsr    sm_mus
                bcs     smy_x
                lda     DV_FLAGS,u
                bita    #SNF_SPEECH
                lbeq    sm_cant
                lbsr    mv_step         ; (muted: not spoken)
                beq     smy_q
                jmp     DV_SAY,u
smy_q           andcc   #$FE
smy_x           rts

; SN_PREP (0.619; 2026-11-14): a device whose speech is TIGER's own
; voice has the Speech Library read and ready now, not at the first SN_SAY
sm_prep         lbsr    sm_mus
                bcs     smy_x
                lda     DV_FLAGS,u
                anda    #SNF_SPEECH|SNF_SOFT
                cmpa    #SNF_SPEECH|SNF_SOFT
                bne     smpr_x
                jsr     UICall
                fcb     $E1
                rts                     ; (carry set: it could not be read)
smpr_x          andcc   #$FE
                rts

sm_note         pshs    d
                lbsr    sm_mus
                puls    d
                bcs     smy_x
                cmpa    DV_VOICES,u     ; (a voice it has not: nothing)
                blo     smn_ok
                cmpa    #3              ; (0.679) voice 3: the synth's noise
                bne     smq_x
                pshs    a
                lda     DV_FLAGS,u
                bita    #SNF_SYNTH
                puls    a
                beq     smq_x
smn_ok          jmp     DV_NOTE,u

sm_quiet        lbsr    sm_mus
                bcs     smq_x           ; (the computer's own: always quiet)
                clr     sm_bg,pcr       ; (a background song stops too)
                jmp     DV_QUIET,u
smq_x           andcc   #$FE
                rts

sm_stat         clra
                lbsr    sm_mus
                bcs     smst_0
                jsr     DV_STAT,u
                tst     sm_bg,pcr       ; (bit 1: a background song plays)
                beq     sms_x
                ora     #2
sms_x           andcc   #$FE
                rts
smst_0          clra
                rts

; SN_VOICE (0.679): A = voice, B = the setting, X = its value (a device
; with SNF_SYNTH: the CoCo's own sound, the Orchestra-90)
; SN_AMBIENT (0.701): the Kernal keeps the pattern and plays it (am_set)
sm_amb          lbsr    mv_step         ; (silent: none begins)
                bne     sma_1
                ldx     #0
sma_1           jsr     am_set
                andcc   #$FE
                rts
sm_voice        pshs    d,x
                lbsr    sm_mus
                bcc     smv_1
                leas    4,s
                rts
smv_1           puls    d,x
                pshs    a
                lda     DV_FLAGS,u
                bita    #SNF_SYNTH
                puls    a
                lbeq    sm_cant
                jmp     DV_VOICE,u

sm_reg          pshs    d
                lbsr    sm_mus
                puls    d
                lbcs    smy_x
                jmp     DV_REG,u

; SN_RUN: D = 60ths
sm_run          std     sm_cnt,pcr
                beq     smq_x
                lbsr    sm_mus
                lbcs    smy_x
                clr     sm_mode,pcr
sm_go           clr     sm_arm,pcr
                clr     sm_why,pcr
                leax    sm_tick,pcr
                jsr     DV_RUN,u
                lda     sm_why,pcr      ; carry: a press ended it
                lsra
                rts

; SN_SONG: X = song, D = length
sm_song         lbsr    sg_parse
                lbcs    sm_none
                lda     sg_bpm,pcr
                ldb     sg_nv,pcr
                ldx     sg_tit,pcr
                ldy     sg_com,pcr
                andcc   #$FE
                rts

; SN_BGPLAY (2026-12-20): as SN_PLAY, but it returns at once and the song
; plays in the background (SNF_BGSONG devices; else carry set, X =
; DEV_NOT_FOUND) until it ends or SN_QUIET; SN_STAT's bit 1 meanwhile. The
; song stays where it is: its memory is the program's to keep till then.
sm_bgplay       sty     sm_fac,pcr
                lbsr    sg_parse
                lbcs    sm_none
                lbsr    sm_mus
                lbcs    smy_x
                lda     DV_FLAGS,u
                bita    #SNF_BGSONG
                lbeq    sm_cant
                clr     sm_bg,pcr
                jsr     DV_QUIET,u
                lbsr    sm_drv
                lda     DV_VOICES,u
                sta     sm_nv,pcr
                lbsr    sp_plan
                lbsr    sp_start
                lda     #1
                sta     sm_mode,pcr
                lbsr    sm_drv
                jmp     DV_BG,u

; SN_PLAY: X = song, D = length, Y = the tempo (64ths of the song's)
sm_play         sty     sm_fac,pcr
                lbsr    sg_parse
                lbcs    sm_none
                lbsr    sm_mus
                lbcs    smy_x
                clr     sm_bg,pcr       ; (a background song gives way)
                lda     DV_VOICES,u
                sta     sm_nv,pcr
                lbsr    sp_plan
                lbsr    sp_start
                lda     #1
                sta     sm_mode,pcr
                lbsr    sm_drv
                lbsr    sm_go
                pshs    cc
                lbsr    sm_drv
                jsr     DV_QUIET,u
                puls    cc
                bcc     smp_x
                lbsr    sm_drain        ; the press that stopped it: used up
                orcc    #1
smp_x           rts

;----------------------------------------------------------------------
; sm_tick (a driver's, each 60th): carry set to stop
;----------------------------------------------------------------------
sm_tick         bsr     sm_press
                bcs     smt_k
                tst     sm_mode,pcr
                lbne    sp_tick
                ldd     sm_cnt,pcr      ; SN_RUN: counted down
                subd    #1
                std     sm_cnt,pcr
                bne     smt_c
                orcc    #1
                rts
smt_c           andcc   #$FE
                rts
smt_k           inc     sm_why,pcr
                rts

; sm_poll: Z set if no key and no button is down (all the keyboard's
; columns low at once: any key, or a joystick's button, pulls a row low)
sm_poll         pshs    cc
                orcc    #CC_I|CC_F
                clr     PIA0_DB
                lda     PIA0_DA
                ldb     #$FF
                stb     PIA0_DB         ; (the keyboard scan's idle state)
                puls    cc
                anda    #$7F
                cmpa    #$7F
                rts

; sm_press: carry set on a press that was not already down at the start
sm_press        bsr     sm_poll
                bne     smp_d
                lda     #1              ; all up: a press from now on counts
                sta     sm_arm,pcr
smp_n           andcc   #$FE
                rts
smp_d           tst     sm_arm,pcr
                beq     smp_n
                orcc    #1
                rts

; sm_drain: wait while it is held, then what it left behind dropped (the
; button's change, the keys typed)
sm_drain        bsr     sm_poll
                bne     sm_drain
                lda     <pressFlag
                anda    #~MOUSE_BIT
                sta     <pressFlag
smd_k           jsr     GetNextChar
                tsta
                bne     smd_k
                rts

;----------------------------------------------------------------------
; sg_parse: X = a song, D = its length: checked; its title, composer,
; sections, voices and first tempo found. Carry set: not a song
;----------------------------------------------------------------------
sg_parse        stx     sg_beg,pcr
                leay    d,x
                sty     sg_lim,pcr
                ldd     ,x
                cmpd    #$0C53          ; $0C,"S"
                lbne    sgp_no
                ldd     2,x
                cmpd    #$4E47          ; "NG"
                lbne    sgp_no
                ldd     $16,x           ; (low byte first)
                exg     a,b
                addd    #$16
                addd    sg_beg,pcr
                lbcs    sgp_no
                cmpd    sg_lim,pcr
                lbhi    sgp_no
                std     s_end,pcr
                leau    $18,x
                stu     sg_tit,pcr
                lbsr    sg_str
                lbcs    sgp_no
                stu     sg_com,pcr
                lbsr    sg_str
                lbcs    sgp_no
                tfr     u,d             ; to an even offset in the file
                subd    sg_beg,pcr
                lsrb
                bcc     sgp_a
                leau    1,u
sgp_a           clr     sg_ns,pcr       ; the sections' starts
sgp_s           cmpu    s_end,pcr
                bhs     sgp_e
                ldd     ,u++
                cmpd    #$FE7F
                bne     sgp_s
                lda     sg_ns,pcr
                cmpa    #MAXSEC
                bhs     sgp_e
                lsla
                leax    sg_sec,pcr
                stu     a,x
                inc     sg_ns,pcr
sgp_k           cmpu    s_end,pcr       ; to its end
                bhs     sgp_e
                ldd     ,u++
                cmpd    #$FF7F
                bne     sgp_k
                bra     sgp_s
sgp_e           lda     sg_ns,pcr       ; the last: the score's own
                lbeq    sgp_no
                deca
                sta     sg_ns,pcr
                lsla
                leax    sg_sec,pcr
                ldd     a,x
                std     sg_scr,pcr
                clr     sg_nv,pcr       ; the voices: those before it with
                clr     sg_i,pcr        ;   a note
sgp_v           lda     sg_i,pcr
                cmpa    sg_ns,pcr
                bhs     sgp_t
                inc     sg_i,pcr
                lsla
                leax    sg_sec,pcr
                ldy     a,x
                bsr     sg_note
                bcc     sgp_v
                lda     sg_i,pcr        ; (its start again)
                deca
                lsla
                leay    sg_sec,pcr
                ldy     a,y
                lda     sg_nv,pcr
                cmpa    #NV
                bhs     sgp_t
                lsla
                leax    sg_voc,pcr
                sty     a,x
                inc     sg_nv,pcr
                bra     sgp_v
sgp_t           tst     sg_nv,pcr
                beq     sgp_no
                lda     #120            ; the first tempo: a word $11nn in
                sta     sg_bpm,pcr      ;   the score's section, else 120
                ldx     sg_scr,pcr
sgp_tl          cmpx    s_end,pcr
                bhs     sgp_ok
                ldd     ,x++
                cmpd    #$FF7F
                beq     sgp_ok
                cmpb    #$11
                bne     sgp_tl
                tsta
                beq     sgp_ok
                sta     sg_bpm,pcr
sgp_ok          andcc   #$FE
                rts
sgp_no          orcc    #1
                rts

; sg_str: U = a string: U after its 0; carry set if none before the end
sg_str          cmpu    s_end,pcr
                bhs     sgs_no
                lda     ,u+
                bne     sg_str
                andcc   #$FE
                rts
sgs_no          orcc    #1
                rts

; sg_note: Y = a section: carry set if it has a note
sg_note         cmpy    s_end,pcr
                bhs     sgn_no
                ldd     ,y++
                cmpd    #$FF7F
                beq     sgn_no
                tstb
                bpl     sg_note
                orcc    #1
                rts
sgn_no          andcc   #$FE
                rts

;----------------------------------------------------------------------
; sp_plan: the score's marks placed in time, then the plan: the segments
; played in turn, repeats and endings followed
;----------------------------------------------------------------------
sp_plan         clr     sp_nm,pcr
                lda     #1              ; tempo 0: the first, from the start
                sta     sp_nt,pcr
                ldd     #0
                std     sp_tt,pcr
                lda     sg_bpm,pcr
                sta     sp_tt+2,pcr
                ldd     #0
                std     sp_t,pcr
                ldx     sg_scr,pcr
spl_l           cmpx    s_end,pcr
                lbhs    spl_e
                ldd     ,x++
                cmpd    #$FF7F
                lbeq    spl_e
                pshs    b
                andb    #$F0
                cmpb    #$20
                puls    b
                bne     spl_1
                andb    #$0F            ; $2nnn: a bar's length, 96ths
                exg     a,b
                lslb
                rola
                addd    sp_t,pcr
                std     sp_t,pcr
                bra     spl_l
spl_1           cmpb    #$11            ; $11nn: a tempo
                bne     spl_2
                tsta
                beq     spl_l
                ldb     sp_nt,pcr
                cmpb    #MAXT
                bhs     spl_l
                pshs    a
                lda     #3
                mul
                leay    sp_tt,pcr
                leay    d,y
                ldd     sp_t,pcr
                std     ,y
                puls    a
                sta     2,y
                inc     sp_nt,pcr
                bra     spl_l
spl_2           lda     #M_RS           ; $3002, $50FF, $4001, $4002
                cmpb    #$30
                beq     spl_m
                lda     #M_RE
                cmpb    #$50
                beq     spl_m
                cmpb    #$40
                bne     spl_l
                lda     -2,x            ; (1 or 2)
                cmpa    #2
                lda     #M_E1
                blo     spl_m
                lda     #M_E2
spl_m           ldb     sp_nm,pcr
                cmpb    #MAXM
                bhs     spl_l
                pshs    a
                lda     #3
                mul
                leay    sp_mk,pcr
                leay    d,y
                puls    a
                sta     ,y
                ldd     sp_t,pcr
                std     1,y
                inc     sp_nm,pcr
                lbra    spl_l
spl_e           ldd     sp_t,pcr        ; the end (no bars: until the voices
                bne     spl_s           ;   end)
                ldd     #$7FFF
spl_s           std     sp_end,pcr
; the plan: a pass through the marks, as a player reads the score
                clr     sp_ns,pcr
                clr     pl_i,pcr
                clr     pl_rsi,pcr
                ldd     #0
                std     pl_rst,pcr
                std     pl_cur,pcr
                lda     #1
                sta     pl_pass,pcr
                lda     #250
                sta     pl_g,pcr
pl_l            dec     pl_g,pcr
                lbeq    pl_end
                lda     pl_i,pcr
                cmpa    sp_nm,pcr
                lbhs    pl_end
                inc     pl_i,pcr
                lbsr    pl_mark         ; A = its kind, Y = its time
                cmpa    #M_RS
                beq     pl_rs
                cmpa    #M_RE
                beq     pl_re
                cmpa    #M_E1
                beq     pl_e1
; the second ending reached (first time through: the first ending ends
; here): back to the repeat's start
                lda     pl_pass,pcr
                cmpa    #1
                bne     pl_l
pl_back         tfr     y,d
                lbsr    pl_emit
                ldd     pl_rst,pcr
                std     pl_cur,pcr
                lda     pl_rsi,pcr
                sta     pl_i,pcr
                lda     #2
                sta     pl_pass,pcr
                bra     pl_l
; a repeat's start: a segment begins here (its snapshot is taken)
pl_rs           lda     pl_pass,pcr
                cmpa    #2
                beq     pl_l
                sty     pl_rst,pcr
                lda     pl_i,pcr
                sta     pl_rsi,pcr
                lda     #1
                sta     pl_pass,pcr
                tfr     y,d
                lbsr    pl_emit
                sty     pl_cur,pcr
                bra     pl_l
; a repeat's end: back the first time (not if it is where the repeat
; starts); the second, on (a repeat's end with no start after it repeats
; from here)
pl_re           lda     pl_pass,pcr
                cmpa    #1
                bne     pl_re2
                cmpy    pl_rst,pcr
                lbeq    pl_l
                bra     pl_back
pl_re2          lda     #1
                sta     pl_pass,pcr
                sty     pl_rst,pcr
                lda     pl_i,pcr
                sta     pl_rsi,pcr
                lbra    pl_l
; the first ending, the second time through: on to the second ending, or
; past the repeat's end
pl_e1           lda     pl_pass,pcr
                cmpa    #2
                lbne    pl_l
                tfr     y,d
                lbsr    pl_emit
                lda     pl_i,pcr
pl_f            cmpa    sp_nm,pcr
                bhs     pl_fx           ; (none: the song ends here)
                pshs    a
                lbsr    pl_mk
                puls    a
                inca
                cmpb    #M_E2
                beq     pl_fe
                cmpb    #M_RE
                bne     pl_f
                sta     pl_i,pcr        ; past the repeat's end
                sta     pl_rsi,pcr
                sty     pl_rst,pcr
                sty     pl_cur,pcr
                lda     #1
                sta     pl_pass,pcr
                lbra    pl_l
pl_fe           sta     pl_i,pcr        ; the second ending
                sty     pl_cur,pcr
                lda     #3
                sta     pl_pass,pcr
                lbra    pl_l
pl_fx           ldd     sp_end,pcr
                std     pl_cur,pcr
pl_end          ldd     sp_end,pcr
; pl_emit: D = a segment's end: (pl_cur, D) added, if it is not empty
pl_emit         cmpd    pl_cur,pcr
                bls     ple_x
                pshs    d
                ldb     sp_ns,pcr
                cmpb    #MAXS
                bhs     ple_f
                lslb
                lslb
                leax    sp_seg,pcr
                abx
                ldd     pl_cur,pcr
                std     ,x
                ldd     ,s
                std     2,x
                inc     sp_ns,pcr
ple_f           puls    d
ple_x           rts

; pl_mark: mark pl_i-1 -> A = its kind, Y = its time
pl_mark         lda     pl_i,pcr
                deca
                bsr     pl_mk
                tfr     b,a
                rts
; pl_mk: mark A -> B = its kind, Y = its time
pl_mk           ldb     #3
                mul
                leax    sp_mk,pcr
                leax    d,x
                ldb     ,x
                ldy     1,x
                rts

;----------------------------------------------------------------------
; sp_start: the voices placed at the first segment's start
;----------------------------------------------------------------------
sp_start        clr     sp_si,pcr
                ldd     #0
                std     sp_t,pcr
                tst     sp_ns,pcr       ; (no segment: nothing to play)
                beq     sps_v
                ldd     sp_seg,pcr
sps_v           std     sp_t,pcr
                std     sk_j,pcr
                clr     sp_tf,pcr
                leau    sp_v,pcr
                leax    sg_voc,pcr
                clra
sps_l           sta     V_IX,u
                ldy     #0
                cmpa    sg_nv,pcr
                bhs     sps_n
                ldy     ,x
sps_n           sty     V_BEG,u
                sty     V_PTR,u
                ldy     #0
                sty     V_SNP,u
                sty     V_PCUR,u
                clr     V_ON,u
                pshs    a,x
                ldd     V_BEG,u
                beq     sps_0
                lbsr    sk
sps_0           puls    a,x
                leax    2,x
                leau    VSZ,u
                inca
                cmpa    #NV
                blo     sps_l
                lbsr    sp_snap
; sp_tfind: the tempo at sp_t
sp_tfind        clr     sp_ti,pcr
                leax    sp_tt+3,pcr
                ldb     #1
spf_l           cmpb    sp_nt,pcr
                bhs     spf_x
                ldy     ,x
                cmpy    sp_t,pcr
                bhi     spf_n
                stb     sp_ti,pcr
spf_n           leax    3,x
                incb
                bra     spf_l
spf_x           lda     sp_ti,pcr
                ldb     #3
                mul
                leax    sp_tt,pcr
                leax    d,x
                lda     2,x
; sp_bpm: A = quarter notes a minute: the step each 60th (sp_inc, 8.8
; in 192nds) and the gap before a note's end (sp_gap)
sp_bpm          ldb     sm_fac+1,pcr    ; x the factor (64ths)
                pshs    a
                mul
                std     sp_w,pcr
                puls    a
                ldb     sm_fac,pcr
                mul
                addb    sp_w,pcr
                stb     sp_w,pcr
                ldd     sp_w,pcr
                lsra                    ; /64
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                std     ma,pcr          ; x 0.8 / ticks a second (x 256):
                lda     tickRate        ;   874 at 60, 1049 at 50
                cmpa    #50
                beq     spb_p
                ldd     #874
                bra     spb_k
spb_p           ldd     #1049
spb_k           std     mb,pcr
                lbsr    mul16
                ldd     mr+1,pcr
                bne     spb_1
                ldd     #1              ; (some step)
spb_1           std     sp_inc,pcr
                tfr     a,b             ; the gap: a 60th's worth, 1 at least
                clra
                tstb
                bne     spb_g
                incb
spb_g           std     sp_gap,pcr
                rts

; sp_snap: each voice's snapshot: where it is now
sp_snap         leau    sp_v,pcr
                ldb     #NV
sn_l            ldx     V_PCUR,u
                stx     V_SNP,u
                ldx     V_TCUR,u
                stx     V_SNT,u
                leau    VSZ,u
                decb
                bne     sn_l
                rts

;----------------------------------------------------------------------
; sp_tick: the song a 60th on. Carry set: it has ended
;----------------------------------------------------------------------
sp_tick         lda     sp_tf,pcr
                adda    sp_inc+1,pcr
                sta     sp_tf,pcr
                ldb     sp_inc,pcr
                adcb    #0
                clra
                addd    sp_t,pcr
                std     sp_t,pcr
spt_t           ldb     sp_ti,pcr       ; a tempo change reached?
                incb
                cmpb    sp_nt,pcr
                bhs     spt_s
                lda     #3
                mul
                leax    sp_tt,pcr
                leax    d,x
                ldd     ,x
                cmpd    sp_t,pcr
                bhi     spt_s
                inc     sp_ti,pcr
                lda     2,x
                lbsr    sp_bpm
                bra     spt_t
spt_s           ldb     sp_si,pcr       ; the segment's end reached?
                cmpb    sp_ns,pcr
                bhs     spt_end
                lslb
                lslb
                leax    sp_seg,pcr
                abx
                ldd     2,x
                cmpd    sp_t,pcr
                bhi     spt_v
                inc     sp_si,pcr
                lda     sp_si,pcr
                cmpa    sp_ns,pcr
                bhs     spt_end
                ldd     4,x             ; the next: straight on, or a jump
                cmpd    2,x
                beq     spt_c
                std     sp_t,pcr
                std     sk_j,pcr
                clr     sp_tf,pcr
                lbsr    sp_quiet
                leau    sp_v,pcr
                ldb     #NV
spt_j           pshs    b
                ldd     V_BEG,u
                beq     spt_j1
                lbsr    sk
spt_j1          leau    VSZ,u
                puls    b
                decb
                bne     spt_j
                lbsr    sp_tfind
spt_c           lbsr    sp_snap
spt_v           clr     sp_al,pcr
                leau    sp_v,pcr
                ldb     #NV
spt_vl          pshs    b
                bsr     spv
                leau    VSZ,u
                puls    b
                decb
                bne     spt_vl
                tst     sp_al,pcr
                beq     spt_end
                andcc   #$FE
                rts
spt_end         orcc    #1
                rts

; spv: U = a voice: its note let go at its off time; the next ones begun
; when their time has come
spv             ldx     V_PTR,u
                lbeq    spv_x
                inc     sp_al,pcr
                tst     V_ON,u
                beq     spv_n
                ldd     sp_t,pcr
                cmpd    V_TOFF,u
                blo     spv_n
                clr     V_ON,u
                lbsr    vo_off
                bsr     vo_next         ; (what comes after the gap)
spv_n           ldd     sp_t,pcr
                cmpd    V_TEND,u
                blo     spv_x
                ldx     V_PTR,u
spv_w           cmpx    s_end,pcr
                bhs     spv_end
                ldd     ,x++
                cmpd    #$FF7F
                beq     spv_end
                tstb
                bpl     spv_w           ; (the score's own words: skipped)
                stx     V_PTR,u
                leax    -2,x
                stx     V_PCUR,u
                pshs    a               ; (its pitch)
                lbsr    dur
                pshs    d
                ldd     V_TEND,u
                std     V_TCUR,u
                addd    ,s
                std     V_TEND,u
                std     V_TOFF,u
                ldd     sp_gap,pcr      ; let go a 60th before its end (a
                lslb                    ;   note repeated is heard twice),
                rola                    ;   if it is longer than two
                cmpd    ,s++
                bhs     spv_k
                ldd     V_TOFF,u
                subd    sp_gap,pcr
                std     V_TOFF,u
spv_k           puls    b               ; the key: bits 0-5, an octave up
                andb    #$3F            ;   (DeskMate's 28 is middle C; the
                beq     spv_r           ;   piano's 40); 0 a rest
                addb    #12
                cmpb    #88
                bhi     spv_r
                lbsr    vo_on
                lda     #1
                sta     V_ON,u
                bra     spv_n
spv_r           clr     V_ON,u
                lbsr    vo_off
                bra     spv_n
spv_end         ldd     #0
                std     V_PTR,u
                clr     V_ON,u
                lbra    vo_off
spv_x           rts

; vo_next (2026-12-28): U = a voice just let go: the key it sounds next told
; to the driver (DV_NOTE, A = the voice + 8), which may set its pitch in the
; gap between. The Speech/Sound Cartridge takes 4.5 ms a register: a chord's
; second voice was heard up to 18 ms after its first
vo_next         ldx     V_PTR,u
von_w           cmpx    s_end,pcr
                bhs     vo_x
                ldd     ,x++
                cmpd    #$FF7F
                beq     vo_x
                tstb
                bpl     von_w           ; (the score's own words)
                anda    #$3F
                beq     vo_x            ; a rest
                adda    #12
                cmpa    #88
                bhi     vo_x
                tfr     a,b
                lda     V_IX,u
                cmpa    sm_nv,pcr
                bhs     vo_x
                adda    #8
                bra     vo_do

; vo_on: U = a voice, B = a key: sounded (if the device has the voice);
; vo_off: let go
vo_off          clrb
vo_on           lda     V_IX,u
                cmpa    sm_nv,pcr
                bhs     vo_x
vo_do           pshs    u
                pshs    d
                lbsr    sm_drv
                puls    d
                jsr     DV_NOTE,u
                puls    u
vo_x            rts

sp_quiet        pshs    u
                lbsr    sm_drv
                jsr     DV_QUIET,u
                leau    sp_v,pcr
                clr     V_ON,u
                clr     V_ON+VSZ,u
                clr     V_ON+2*VSZ,u
                puls    u,pc

; sk: U = a voice, sk_j = a time: the voice placed there, from the
; nearest place known before it (its start, its snapshot, where it is)
sk              ldd     V_BEG,u
                std     sk_p,pcr
                ldd     #0
                std     sk_t,pcr
                ldd     V_SNP,u
                beq     sk_1
                ldd     V_SNT,u
                cmpd    sk_j,pcr
                bhi     sk_1
                std     sk_t,pcr
                ldd     V_SNP,u
                std     sk_p,pcr
sk_1            ldd     V_PCUR,u
                beq     sk_2
                ldd     V_TCUR,u
                cmpd    sk_j,pcr
                bhi     sk_2
                cmpd    sk_t,pcr
                blo     sk_2
                std     sk_t,pcr
                ldd     V_PCUR,u
                std     sk_p,pcr
sk_2            clr     V_ON,u
                ldx     sk_p,pcr
sk_l            cmpx    s_end,pcr
                bhs     sk_dn
                ldd     ,x
                cmpd    #$FF7F
                beq     sk_dn
                tstb
                bmi     sk_n
                leax    2,x
                bra     sk_l
sk_n            bsr     dur
                addd    sk_t,pcr
                cmpd    sk_j,pcr
                bhi     sk_in
                std     sk_t,pcr
                leax    2,x
                bra     sk_l
sk_in           std     V_TEND,u        ; the note under the time: its end,
                stx     V_PCUR,u        ;   and it, its start
                ldd     sk_t,pcr
                std     V_TCUR,u
                cmpd    sk_j,pcr
                beq     sk_at
                leax    2,x             ; inside it: silent to its end
                stx     V_PTR,u
                ldd     V_TEND,u
                std     V_TOFF,u
                rts
sk_at           stx     V_PTR,u         ; at its start: it is the next
                std     V_TEND,u
                std     V_TOFF,u
                rts
sk_dn           ldd     #0
                std     V_PTR,u
                rts

; dur: B = a note's length byte -> D = 192nds (X kept)
dur             andb    #31
                lslb
                pshs    x
                leax    durw,pcr
                ldd     b,x
                puls    x,pc

; mul16: mr (32 bits) = ma x mb
mul16           lda     ma+1,pcr
                ldb     mb+1,pcr
                mul
                std     mr+2,pcr
                lda     ma,pcr
                ldb     mb,pcr
                mul
                std     mr,pcr
                lda     ma+1,pcr
                ldb     mb,pcr
                mul
                addd    mr+1,pcr
                std     mr+1,pcr
                bcc     mu_1
                inc     mr,pcr
mu_1            lda     ma,pcr
                ldb     mb+1,pcr
                mul
                addd    mr+1,pcr
                std     mr+1,pcr
                bcc     mu_2
                inc     mr,pcr
mu_2            rts

; lengths 0-31 (a length byte's bits 0-4), 192nds of a whole note:
; 2 a whole, 6 a half, 10 a quarter ... 4 to a halving; 2 less is dotted;
; 4n+1 the triplet's (two thirds of 4n+2's), 4n+3 double-dotted; worked
; out from the bars' lengths of 22 DeskMate songs (2026-11-12)
durw            fdb     288,288,192,168,144,128,96,84
                fdb     72,64,48,42,36,32,24,21
                fdb     18,16,12,10,9,8,6,4
                fdb     4,2,3,2,2,1,1,1

;----------------------------------------------------------------------
; for the drivers
;----------------------------------------------------------------------
                include "../drivers/sndmux.inc"
                include "../drivers/sndvol.inc"
snd_tab         equ     *
                include "snd_tab.inc"

;----------------------------------------------------------------------
sm_dx           fcb     0               ; the open driver (1 up; 0: none)
d_ed            fcb     $FF,1           ; the driver's module (kernal/modstub.asm)
                fdb     0
                fdb     0
sm_nv           fcb     0               ; its voices
sm_mode         fcb     0               ; 0 SN_RUN, 1 SN_PLAY
sm_arm          fcb     0               ; all keys were up (a press counts)
sm_why          fcb     0               ; 1: a press stopped it
sm_cnt          fdb     0               ; SN_RUN's 60ths left
sm_fac          fdb     64              ; SN_PLAY's tempo, 64ths
sm_bg           fcb     0               ; (2026-12-20) a background song plays
sg_beg          fdb     0               ; the song
sg_lim          fdb     0
s_end           fdb     0
sg_tit          fdb     0
sg_com          fdb     0
sg_scr          fdb     0               ; the score's section
sg_ns           fcb     0
sg_nv           fcb     0
sg_i            fcb     0
sg_bpm          fcb     0
sg_sec          rmb     2*MAXSEC
sg_voc          rmb     2*NV
sp_nm           fcb     0               ; marks
sp_nt           fcb     0               ; tempos
sp_ns           fcb     0               ; segments
sp_si           fcb     0               ; the segment playing
sp_ti           fcb     0               ; the tempo in force
sp_al           fcb     0               ; voices still playing
sp_t            fdb     0               ; the song's time (192nds) and
sp_tf           fcb     0               ;   its fraction
sp_inc          fdb     0
sp_gap          fdb     0
sp_end          fdb     0
sp_w            fdb     0
pl_i            fcb     0
pl_rsi          fcb     0
pl_pass         fcb     0
pl_g            fcb     0
pl_rst          fdb     0
pl_cur          fdb     0
sk_j            fdb     0
sk_p            fdb     0
sk_t            fdb     0
ma              fdb     0
mb              fdb     0
mr              fdb     0,0
sp_mk           rmb     3*MAXM
sp_tt           rmb     3*MAXT
sp_seg          rmb     4*MAXS
sp_v            rmb     VSZ*NV

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
