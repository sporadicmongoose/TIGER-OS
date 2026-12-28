; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sound3.asm - "GIME Sound": the Color Computer 3's sound in the background
; (2026-12-20). The Sound Library's driver for a Color Computer 3's own
; sound (apps/snd_c3.asm) loads it into pool pages when the device opens
; and lets it go when it closes. It makes the three square voices on the
; DAC from the GIME timer's FIRQ, so notes and songs sound while the
; program runs (SNF_BACKGND): nothing waits for them.
;
; The timer counts the GIME's 3.58 MHz clock (INIT1's TINS set) and raises
; a FIRQ every E_SLOW counts, 4986 samples a second, or every E_FAST, 8860
; (the old rate) while the library itself plays (SN_RUN, SN_PLAY: the
; program waits then anyway; e_firq makes each sample as it is due). With
; no voice sounding and no song, the timer is stopped: no cost at all.
;
; (2026-12-27) At 4986 a second the samples are made ahead, a 60th's worth
; at a time, into a ring of 256 (e_ring), and the FIRQ (e_play) only puts
; the next on the DAC. It was 155 cycles a sample, 43% of a processor at
; 1.79 MHz; tools/test_sound3.py measures what it is now.
; - A sample's bit 0 (the DAC takes bits 7-2) marks the first of a part:
;   there e_play calls the library's step routine, which moves a
;   background song on (SN_BGPLAY) and hands the steps back here, and
;   e_mix makes the part after the one that starts. So a change is heard
;   one to two 60ths later, or at once when nothing sounded, and a song's
;   time is the samples' own, whatever holds the IRQ.
; - e_mix: each voice's square wave as its changes only (+$40, -$40 at the
;   samples where it turns: the turns are kept in 256ths of a sample), then
;   one pass adds them up.
; - All that runs on a stack of this module's own, with the FIRQ on again
;   (the samples go on meanwhile) and the IRQ held. The library is in its
;   own block, seen through the paging window ($2000-$3FFF): the block is
;   put in as win3 for the call and win3 put back after. Not while the
;   library is in a call of its own (e_busy): then 8 samples later again.
;
; While the timer runs: FIRQ's secondary vector ($010F) is this module's
; (the one before is kept; another source's FIRQ goes on to it); INIT0 has
; its FIRQ enable set (gimeNat); the GIME's FIRQ sources are the timer
; alone; the CoCo's sound is on. All put back when it stops. A program
; under an A map runs with the FIRQ held (apps/vmatask.asm): the sound
; waits for it. A floppy's sector transfers hold it too: the library
; doesn't load this module on a system without a hard drive
; (apps/snd_c3.asm).
;
; Exports (for the Sound Library alone):
;   0 e_init   A = the library's block (0: it is in the pool), X = its step
;              routine: X = the byte that says the library is in a call
;   1 e_steps  X = the three voices' steps (words, at 8860 a second), B:
;              bit 0 a song plays (keep going though silent), bit 1 the
;              library's own loop (8860 a second, the steps as they are)
;   2 e_stop   quiet, the timer and the vector as they were
;----------------------------------------------------------------------
                include "hw.inc"
                include "memmap.inc"
                include "module.inc"

GIME_INIT1      equ     $FF91           ; bit 5 TINS: the timer's clock 3.58 MHz
GIME_FIRQEN     equ     $FF93           ; FIRQ sources (bit 5 the timer); a read
                                        ;   answers (clears) them
GIME_TMRH       equ     $FF94           ; the timer (12 bits; the MSB's write
GIME_TMRL       equ     $FF95           ;   starts it)
GIME_TMR        equ     $20
GIME_FEN        equ     $10             ; INIT0's FIRQ enable
E_SLOW          equ     717             ; 3579545 / 718 = 4986 a second
E_FAST          equ     403             ; 3579545 / 404 = 8860
E_KH            equ     $48             ; 128 x 256 x 256 x 4986 / 8860 / 2: a
E_KL            equ     $083C           ;   voice's half wave in 256ths of a
                                        ;   sample is this / its step at 8860
E_HMAX          equ     150*256         ; the longest (16 Hz)
E_N60           equ     83              ; samples a 60th, and a 50th
E_N50           equ     100
CC_FI           equ     $40             ; (the FIRQ mask)
CC_IR           equ     $10

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     e_exports
                fdb     e_ring+256-mod_end ; the stack, the ring
mod_name        fcs     "GIME Sound"
e_exports       fdb     e_init,e_steps,e_stop

e_busy          fcb     0               ; the library is in a call
e_tick          fcb     0               ; a 60th's step runs
e_blk           fcb     0               ; the library's block (0: the pool)
e_step          fdb     0               ; its step routine
e_ssp           fdb     0               ; the stack the step came from
e_mode          fcb     0               ; the timer's: 0 off, 1 slow, 2 fast
e_chn           fdb     0               ; the FIRQ's handler before
e_on            fcb     0               ; the timer runs
; e_firq's: U's block, then the handler (8860 a second)
e_v             zmb     12              ; phase, step (at 8860): voices 0, 1, 2
E_S             equ     12              ; a sample's sum
                fcb     0
e_firq          pshs    d,u
                lda     GIME_FIRQEN     ; answered; the timer?
                bita    #GIME_TMR
                beq     ef_oth
                leau    e_v,pcr
                ldd     ,u              ; voice 0
                addd    2,u
                std     ,u
                anda    #$80
                lsra
                sta     E_S,u
                ldd     4,u             ; voice 1
                addd    6,u
                std     4,u
                anda    #$80
                lsra
                adda    E_S,u
                sta     E_S,u
                ldd     8,u             ; voice 2
                addd    10,u
                std     8,u
                anda    #$80
                lsra
                adda    E_S,u
                sta     $FF20
ef_x            puls    d,u
                rti
ef_oth          puls    d,u             ; another source: as before
                jmp     [e_chn,pcr]

; e_play (4986 a second): the ring's next sample. Some 60 cycles with the
; vectors' two JMPs
e_play          sta     ep_a+1,pcr
                lda     GIME_FIRQEN     ; answered; the timer?
                bita    #GIME_TMR
                beq     ep_oth
ep_p            lda     >$0000          ; (the ring's page and the place)
                sta     $FF20
                inc     ep_p+2,pcr
                lsra                    ; a part's first?
                bcs     ep_mk
ep_a            lda     #0
                rti
ep_oth          lda     ep_a+1,pcr      ; another source: as before
                jmp     [e_chn,pcr]
ep_mk           lda     ep_a+1,pcr
                pshs    d,x,y,u,dp
                tst     e_busy,pcr      ; the library busy, or a part being
                bne     ep_lt           ;   made: 8 samples on, again
                tst     e_tick,pcr
                bne     ep_lt
                inc     e_tick,pcr
                sts     e_ssp,pcr       ; our own stack
                leas    e_stk,pcr
                andcc   #~CC_FI         ; the samples go on (the IRQ held)
                clra
                tfr     a,dp
                lda     #$20            ; (TINS again: an A map's return
                sta     GIME_INIT1      ;   writes INIT1 0)
                lda     e_blk,pcr
                beq     ep_np
                ldb     >win3           ; the library's block in, as win3
                pshs    b
                sta     >win3
                sta     >WIN_TR
                jsr     [e_step,pcr]
                puls    b
                stb     >win3
                stb     >WIN_TR
                bra     ep_m
ep_np           jsr     [e_step,pcr]
ep_m            lda     e_mode,pcr      ; (stopped by the step, or fast now:
                deca                    ;   nothing to make)
                bne     ep_d
                bsr     e_mix
ep_d            orcc    #CC_FI
                lds     e_ssp,pcr
                clr     e_tick,pcr
                puls    d,x,y,u,dp
                rti
ep_lt           ldb     ep_p+2,pcr
                addb    #7
                ldx     ep_p+1,pcr      ; (the ring's page)
                exg     d,x
                clrb
                exg     d,x
                abx
                lda     ,x
                ora     #1
                sta     ,x
                puls    d,x,y,u,dp
                rti

; e_mix: the next part (e_pn samples) into the ring at e_wr, its first
; marked. Every register lost
e_mix           ldb     e_wr,pcr
                leau    e_ring,pcr
                exg     u,x
                abx
                exg     u,x
                pshs    u               ; (its first sample)
                lda     e_pn,pcr
em_l            sta     e_left,pcr
                ldb     e_wr,pcr        ; to the ring's end at most
                negb
                beq     em_1            ; (at its start: all of it)
                cmpb    e_left,pcr
                bls     em_2
em_1            ldb     e_left,pcr
em_2            pshs    b
                bsr     e_part
                puls    b
                leau    e_ring,pcr      ; (what is left: from the start)
                addb    e_wr,pcr
                lda     e_wr,pcr
                stb     e_wr,pcr
                pshs    a               ; (B = how many: again)
                subb    ,s+
                lda     e_left,pcr
                pshs    b
                suba    ,s+
                bne     em_l
                puls    u
                lda     ,u
                ora     #1
                sta     ,u
                rts

; e_part: B samples (1-100) at U: the voices' turns, then their sum
e_part          stb     ev_n0+1,pcr
                stb     ev_n1+1,pcr
                stb     ev_n2+1,pcr
                pshs    b
                tfr     u,x             ; nothing at first
                ldy     #0
                lsrb
                lsrb
                lsrb
                beq     ec_r
ec_l            sty     ,x
                sty     2,x
                sty     4,x
                sty     6,x
                leax    8,x
                decb
                bne     ec_l
ec_r            ldb     ,s
                andb    #7
                beq     ec_x
ec_1            clr     ,x+
                decb
                bne     ec_1
ec_x            leay    e_w,pcr         ; each voice
                lda     #3
                pshs    a
ev_l            ldd     W_S,y
                bne     ev_go
                tst     W_ON,y          ; silent now: down, if it was up
                beq     ev_nx
                lda     ,u
                suba    #$40
                sta     ,u
                clr     W_ON,y
                clra
                clrb
                std     W_P,y
                bra     ev_nx
ev_go           ldd     W_H,y
                std     ev_h0+1,pcr
                std     ev_h1+1,pcr
                cmpd    W_P,y           ; (its next turn no further than a half
                blo     ev_c            ;   wave off: the note has changed)
                ldd     W_P,y
ev_c            tst     W_ON,y
                bne     ev_n1
ev_n0           cmpa    #0              ; down: up at sample A
                bhs     ev_e0
                stb     ev_b0+1,pcr
                ldb     a,u
                addb    #$40
                stb     a,u
ev_b0           ldb     #0
ev_h0           addd    #$0000
ev_n1           cmpa    #0              ; up: down at sample A
                bhs     ev_e1
                stb     ev_b1+1,pcr
                ldb     a,u
                subb    #$40
                stb     a,u
ev_b1           ldb     #0
ev_h1           addd    #$0000
                bra     ev_n0
ev_e0           clr     W_ON,y
                bra     ev_n2
ev_e1           clr     W_ON,y
                inc     W_ON,y
ev_n2           suba    #0              ; (from the next part's start)
                std     W_P,y
ev_nx           leay    W_SIZE,y
                dec     ,s
                bne     ev_l
                leas    1,s
                ldb     ,s              ; the sum
                lsrb
                lsrb
                lsrb
                lda     e_lev,pcr
                tstb
                beq     ea_r
ea_l            adda    ,u
                sta     ,u+
                adda    ,u
                sta     ,u+
                adda    ,u
                sta     ,u+
                adda    ,u
                sta     ,u+
                adda    ,u
                sta     ,u+
                adda    ,u
                sta     ,u+
                adda    ,u
                sta     ,u+
                adda    ,u
                sta     ,u+
                decb
                bne     ea_l
ea_r            puls    b
                andb    #7
                beq     ea_x
ea_1            adda    ,u
                sta     ,u+
                decb
                bne     ea_1
ea_x            sta     e_lev,pcr
                rts

; e_half: X = a voice's record: its half wave from its step (some 700
; cycles, only when the step has changed)
e_half          ldd     W_S,x
                cmpd    #E_KH*2         ; (under 20 Hz: the longest)
                bhi     eh_1
                ldd     #E_HMAX
                bra     eh_x
eh_1            ldd     #E_KL
                std     e_q,pcr
                lda     #16
                sta     e_n2,pcr
                ldd     #E_KH
eh_l            lsl     e_q+1,pcr
                rol     e_q,pcr
                rolb
                rola
                cmpd    W_S,x
                blo     eh_n
                subd    W_S,x
                inc     e_q+1,pcr
eh_n            dec     e_n2,pcr
                bne     eh_l
                ldd     e_q,pcr
                cmpd    #E_HMAX
                bls     eh_2
                ldd     #E_HMAX
eh_2            tsta                    ; (a sample at least)
                bne     eh_x
                ldd     #$0100
eh_x            std     W_H,x
                rts

; a voice in the ring's parts
W_S             equ     0               ; its step at 8860 (0: silent)
W_H             equ     2               ; its half wave, 256ths of a sample
W_P             equ     4               ; to its next turn, the same
W_ON            equ     6               ; 1: up
W_SIZE          equ     7
e_w             zmb     3*W_SIZE
e_lev           fcb     0               ; the sum where the last part ended
e_wr            fcb     0               ; the next part's place in the ring
e_pn            fcb     E_N60           ; a part's samples
e_left          fcb     0
e_q             fdb     0
e_n2            fcb     0

;----------------------------------------------------------------------
; e_init: A = the library's block, X = its step routine -> X = e_busy (set:
; the library is in the call that loaded this)
e_init          sta     e_blk,pcr
                stx     e_step,pcr
                leax    e_v,pcr
                ldb     #12
ei_z            clr     ,x+
                decb
                bne     ei_z
                bsr     e_zero
                clr     e_tick,pcr
                clr     e_on,pcr
                clr     e_mode,pcr
                lda     #1
                sta     e_busy,pcr
                leax    e_busy,pcr
                andcc   #$FE
                rts
e_zero          leax    e_w,pcr         ; the parts from nothing
                ldb     #3*W_SIZE+2     ; (e_lev, e_wr)
ez_1            clr     ,x+
                decb
                bne     ez_1
                rts

; e_steps: X = three steps (8860 a second), B = flags (bit 0 a song, bit
; 1 fast). The steps in (a silent voice's phase 0 too); the timer started,
; its rate changed, or stopped (nothing sounds, no song)
e_steps         pshs    d,x,y,u
                stb     e_flg,pcr
                leau    e_v,pcr
                leay    e_w,pcr
                lda     #3
                sta     e_n,pcr
                clr     e_any,pcr
es_l            ldd     ,x++
                beq     es_h
                inc     e_any,pcr
es_h            cmpd    W_S,y           ; (another note: its half wave)
                beq     es_s
                std     W_S,y
                beq     es_s
                pshs    d,x
                tfr     y,x
                lbsr    e_half
                puls    d,x
es_s            leay    W_SIZE,y
                cmpd    #0
es_z            pshs    cc
                orcc    #CC_FI|CC_IR
                std     2,u
                bne     es_n
                std     ,u              ; (silent: its phase 0)
es_n            puls    cc
                leau    4,u
                dec     e_n,pcr
                bne     es_l
                ldb     e_flg,pcr
                tst     e_any,pcr
                bne     es_on
                bitb    #1
                bne     es_on
                lbsr    e_stop          ; nothing to sound
                bra     es_x
es_on           lda     #1              ; the rate wanted
                bitb    #2
                beq     es_r
                inca
es_r            cmpa    e_mode,pcr
                beq     es_x
                bsr     e_start
es_x            puls    d,x,y,u
                andcc   #$FE
                rts
e_flg           fcb     0
e_n             fcb     0
e_any           fcb     0

; e_start: A = 1 slow, 2 fast: the timer at that rate, the FIRQ this
; module's
e_start         pshs    cc,d,x
                orcc    #CC_FI|CC_IR
                sta     e_mode,pcr
                tst     e_on,pcr
                bne     est_r
                lda     PIA1_CB         ; the CoCo's sound on
                ora     #$08
                sta     PIA1_CB
                ldx     SV_FIRQ+1       ; the vector: ours (the one there was
                stx     e_chn,pcr       ;   kept)
                lda     #$20            ; the timer on the 3.58 MHz clock
                sta     GIME_INIT1      ;   (task 0)
                lda     #GIME_TMR       ; its FIRQ, the only one
                sta     GIME_FIRQEN
                lda     gimeNat         ; (2026-12-27: the screen's mode kept)
                ora     #GIME_FEN
                sta     gimeNat
                eora    #GIME_INIT0
                sta     MOOH_INIT0
                inc     e_on,pcr
est_r           lda     e_mode,pcr      ; the rate, and its handler
                cmpa    #2
                bne     est_s
                leax    e_firq,pcr
                stx     SV_FIRQ+1
                ldd     #E_FAST
                bra     est_w
est_s           pshs    y,u             ; the ring: its first part made now
                lda     #E_N60
                ldb     >tickRate
                cmpb    #55
                bhs     est_6
                lda     #E_N50
est_6           sta     e_pn,pcr
                clr     e_wr,pcr
                leax    e_ring,pcr
                stx     ep_p+1,pcr
                lbsr    e_mix
                puls    y,u
                leax    e_play,pcr
                stx     SV_FIRQ+1
                ldd     #E_SLOW
est_w           stb     GIME_TMRL
                sta     GIME_TMRH
                lda     GIME_FIRQEN
                puls    cc,d,x,pc

; e_stop: quiet; the timer stopped, everything as it was
e_stop          pshs    cc,d,x,y
                orcc    #CC_FI|CC_IR
                tst     e_on,pcr
                beq     esp_x
                ldd     #0
                stb     GIME_TMRL
                sta     GIME_TMRH
                clr     GIME_FIRQEN
                lda     gimeNat
                anda    #~GIME_FEN
                sta     gimeNat
                eora    #GIME_INIT0
                sta     MOOH_INIT0
                clr     GIME_INIT1
                lda     GIME_FIRQEN
                ldx     SV_FIRQ+1       ; the vector back, if it is still ours
                leay    e_firq,pcr
                pshs    y
                cmpx    ,s++
                beq     esp_b
                leay    e_play,pcr
                pshs    y
                cmpx    ,s++
                bne     esp_v
esp_b
                ldx     e_chn,pcr
                stx     SV_FIRQ+1
esp_v           clr     e_on,pcr
                clr     e_mode,pcr
                clr     e_lev,pcr
                clr     e_w+W_ON,pcr
                clr     e_w+W_SIZE+W_ON,pcr
                clr     e_w+2*W_SIZE+W_ON,pcr
                clr     $FF20
                lda     PIA1_CB         ; the CoCo's sound off
                anda    #$F7
                sta     PIA1_CB
esp_x           puls    cc,d,x,y
                andcc   #$FE
                rts

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
e_stk           equ     mod_end+256
e_ring          equ     (mod_end+256+255)&$FF00
