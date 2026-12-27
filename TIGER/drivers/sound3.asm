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
; a FIRQ every E_SLOW counts (4986 samples a second: about 155 cycles of
; the 359 at 1.79 MHz, some 43% of the processor while a note sounds), or
; every E_FAST counts (8860, the old rate) while the library itself plays
; (SN_RUN, SN_PLAY: the program waits then anyway). The steps the library
; gives are at 8860 a second; at 4986 they are taken x 1.777. With no
; voice sounding and no song, the timer is stopped: no cost at all.
;
; Every 60th (the Kernal's tick count moved on) the FIRQ also calls the
; library's step routine, which moves a background song on (SN_BGPLAY) and
; hands the steps back here. The library is in its own block, seen through
; the paging window ($2000-$3FFF): the block is put in as win3 for the call
; and win3 put back after (the rule every user of the window keeps), on a
; stack of this module's own (the page after it), with the FIRQ on again
; (the samples go on meanwhile) and the IRQ held. Not while the library is
; in a call of its own (e_busy): then the next sample looks again.
;
; While the timer runs: FIRQ's secondary vector ($010F) is this module's
; (the one before is kept; another source's FIRQ goes on to it); INIT0 has
; its FIRQ enable set; the GIME's FIRQ sources are the timer alone; the
; CoCo's sound is on. All put back when it stops. A program under an A map
; runs with the FIRQ held (apps/vmatask.asm): the sound waits for it.
;
; The Scheduler (drivers/sched3.asm) uses the same timer to end a task's
; time slice. While this module has the timer, the Scheduler finds it here
; (the bytes before the handler, a fixed layout: -10 e_chn, -8 "SND3",
; -4 e_slv, -2 e_slc, -1 e_on) and
; asks for its slices in samples instead: e_slc counted down a sample at a
; time, and at 0 the FIRQ goes on to e_slv with its frame as the GIME's
; timer would have given it.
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
E_K             equ     199             ; 8860 / 4986 = 1 + 199/256
k_ticks         equ     $40             ; (kernal/kvars.inc) +1 a tick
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
                fdb     256             ; the 60th's stack
mod_name        fcs     "GIME Sound"
e_exports       fdb     e_init,e_steps,e_stop

e_busy          fcb     0               ; the library is in a call
e_tick          fcb     0               ; a 60th's step runs
e_blk           fcb     0               ; the library's block (0: the pool)
e_step          fdb     0               ; its step routine
e_ssp           fdb     0               ; the stack the step came from
e_mode          fcb     0               ; the timer's: 0 off, 1 slow, 2 fast
; U's block in the handler (its offsets below), then the handler itself
e_v             zmb     12              ; phase, step: voices 0, 1, 2
E_S             equ     12              ; a sample's sum
E_LAST          equ     13              ; the tick last seen (k_ticks's low byte)
E_SLC           equ     22
                fcb     0
                fcb     0
e_chn           fdb     0               ; the FIRQ's handler before (the
                                        ;   Scheduler may set it: below)
e_mag           fcc     "SND3"          ; (the Scheduler looks for these)
e_slv           fdb     0               ; its slice's end (0: none)
e_slc           fcb     0               ; samples left of its slice (0: none)
e_on            fcb     0               ; the timer runs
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
                lda     E_SLC,u         ; the Scheduler's slice
                beq     ef_t
                deca
                sta     E_SLC,u
                beq     ef_sl
ef_t            lda     >k_ticks+1      ; a 60th gone?
                cmpa    E_LAST,u
                bne     ef_tick
ef_x            puls    d,u
                rti
ef_oth          puls    d,u             ; another source: as before
                jmp     [e_chn,pcr]
ef_sl           tst     e_tick,pcr      ; (not inside a step: a sample later)
                bne     ef_sl1
                puls    d,u
                jmp     [e_slv,pcr]
ef_sl1          inc     E_SLC,u
                bra     ef_x
ef_tick         tst     e_busy,pcr      ; the library busy, or a step running:
                bne     ef_x            ;   looked at again next sample
                tst     e_tick,pcr
                bne     ef_x
                sta     E_LAST,u
                inc     e_tick,pcr
                pshs    x,y,dp
                sts     e_ssp,pcr       ; our own stack
                leas    e_stk,pcr
                andcc   #~CC_FI         ; the samples go on (the IRQ held)
                clra
                tfr     a,dp
                lda     #$20            ; (TINS again: an A map's return
                sta     GIME_INIT1      ;   writes INIT1 0)
                lda     e_blk,pcr
                beq     ef_np
                ldb     >win3           ; the library's block in, as win3
                pshs    b
                sta     >win3
                sta     >WIN_TR
                jsr     [e_step,pcr]
                puls    b
                stb     >win3
                stb     >WIN_TR
                bra     ef_d
ef_np           jsr     [e_step,pcr]
ef_d            orcc    #CC_FI
                lds     e_ssp,pcr
                clr     e_tick,pcr
                puls    x,y,dp
                bra     ef_x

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
                clr     e_tick,pcr
                clr     e_on,pcr
                clr     e_mode,pcr
                clr     e_slc,pcr
                ldd     #0
                std     e_slv,pcr
                lda     #1
                sta     e_busy,pcr
                leax    e_busy,pcr
                andcc   #$FE
                rts

; e_steps: X = three steps (8860 a second), B = flags (bit 0 a song, bit
; 1 fast). The steps in (a silent voice's phase 0 too); the timer started,
; its rate changed, or stopped (nothing sounds, no song)
e_steps         pshs    d,x,y,u
                stb     e_flg,pcr
                leau    e_v,pcr
                lda     #3
                sta     e_n,pcr
                clr     e_any,pcr
es_l            ldd     ,x++
                beq     es_z
                inc     e_any,pcr
                lda     e_flg,pcr       ; (bit 1: fast, the step as it is)
                bita    #2
                bne     es_f
                ldd     -2,x            ; slow: step + step x 199 / 256
                std     e_w,pcr
                lda     e_w+1,pcr
                ldb     #E_K
                mul
                sta     e_w2+1,pcr
                clr     e_w2,pcr
                lda     e_w,pcr
                ldb     #E_K
                mul
                addd    e_w2,pcr
                addd    e_w,pcr
                bra     es_z
es_f            ldd     -2,x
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
                bsr     e_stop          ; nothing to sound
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
e_w             fdb     0
e_w2            fdb     0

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
                leax    e_firq,pcr
                stx     SV_FIRQ+1
                lda     >k_ticks+1
                sta     e_v+E_LAST,pcr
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
est_r           lda     e_mode,pcr
                cmpa    #2
                bne     est_s
                ldd     #E_FAST
                bra     est_w
est_s           ldd     #E_SLOW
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
                bne     esp_v
                ldx     e_chn,pcr
                stx     SV_FIRQ+1
esp_v           clr     e_on,pcr
                clr     e_mode,pcr
                clr     e_slc,pcr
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
