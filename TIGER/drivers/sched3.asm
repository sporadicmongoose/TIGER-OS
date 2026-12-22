; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sched3.asm - "Scheduler" for the Color Computer 3 (TIGER/3): the same
; calls and task table as drivers/sched.asm, with the GIME's timer and
; FIRQ added, so a background task can no longer hold the processor:
; when its time slice is up the timer's FIRQ takes the processor back
; and the main loop goes on. The task carries on where it was stopped on
; the next pass, every register as it was (docs/TIGER-Design-Document.md,
; "The scheduler" and "Scheduling: cooperative, by priority").
;
; On any other machine (a Color Computer 2, a Dragon, a MOOH: no GIME
; timer) it works as sched.asm does, cooperatively.
;
; What the FIRQ changes, and what it does not:
; - Only background tasks are cut short. The program, the GUI and the
;   Kernal are never stopped by it: the FIRQ is unmasked only while a
;   task runs (TIGER keeps it masked everywhere else), and the timer is
;   on only during the main loop's pass over the tasks.
; - A task is stopped only at a safe point: while it runs its own code
;   (the module its entry is in). If the slice ends while the task is in
;   the Kernal, a library, a driver or an interrupt handler, the timer is
;   set to look again shortly (S3_RETRY) and the task is left alone until
;   it is back in its own code, or gives the processor back itself. The
;   Kernal is not re-entrant; this keeps it from being entered twice. The
;   catch is by sampling: a task that is almost always inside Kernal calls
;   is stopped later than one that loops in its own code (the cost of the
;   wait falls on that task alone).
; - A task whose entry is in no module (none found), or spawned with bit
;   7 of B set, is cooperative only, as on the Color Computer 2.
; - Each task keeps its own r0-r15 (they were not kept across a Yield on
;   the Color Computer 2; here they are, as a preempted task needs them)
;   and its own paging window (segment 1, WIN_TR), put back when it runs.
; - The timer counts the GIME's horizontal sync (INIT1's TINS clear, as
;   TIGER keeps it and as the gates write it), so a slice is counted in
;   lines of 63.5 microseconds whatever the CPU speed: S3_SLICE lines.
;
; Sched (TIGER's jump table), A = the function:
;   0 Spawn  X = the entry, Y = the name, B = the level (SL_*; +$80: never
;            preempted): B = the task's number; carry set: no free slot
;   1 Yield  2 Exit  3 Sleep (B ticks)  4 List  5 Kill (B)  as sched.asm
;   6 Caps   A = flags (bit 0 preemptive, bit 1 a window map a task),
;            B = the slice in lines (0: none); sched.asm has no function
;            6 (carry set), which tells a program it is cooperative only
;
; (2026-12-20) Sharing the timer with GIME Sound (drivers/sound3.asm, the
; Color Computer 3's background sound): if, when a pass starts, the FIRQ's
; vector is GIME Sound's handler with its timer running ("SND3" in the 8
; bytes before it), the timer is left to it and each slice is asked for in
; samples instead (E_SLC, S3_SAMP of them); GIME Sound calls s3_slice when
; they are used up. If GIME Sound takes the timer in the middle of a pass,
; that pass's tasks are cooperative only, and nothing of the timer or the
; vector is put back that is not this Scheduler's.
;
; A task's entry: the shared part (TR_STATE, TR_LEVEL, TR_NAME, TR_CPU) at
; the same places as sched.asm's, so the Task Manager reads either.
;----------------------------------------------------------------------
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "module.inc"
                include "scsyms.inc"

k_ticks         equ     $40             ; (kernal/kvars.inc) +1 a tick

GIME_INIT0R     equ     $FF90           ; INIT0 (bit 4 FEN: FIRQs from the GIME)
GIME_FIRQR      equ     $FF93           ; FIRQ sources (bit 5 the timer); a read
                                        ;   answers and clears them
GIME_TMRH       equ     $FF94           ; the timer, 12 bits (the MSB's write
GIME_TMRL       equ     $FF95           ;   starts it; 0 stops it)
GIME_TMR        equ     $20             ; the timer's bit in FIRQR
GIME_FEN        equ     $10             ; INIT0's FIRQ enable

S3_SLICE        equ     63              ; a slice: 63 lines, about 4 ms
S3_SAMP         equ     20              ; the same in GIME Sound's samples (4986
                                        ;   a second; 8860 while the library plays)
E_CHN           equ     -10             ; GIME Sound: before its handler
E_MAG           equ     -8
E_SLV           equ     -4
E_SLC           equ     -2
E_ON            equ     -1
S3_RETRY        equ     2               ; past its slice but not at a safe point:
                                        ;   looked at again every 2 lines, so a
                                        ;   task that spends its time in Kernal
                                        ;   calls is still caught soon after one
                                        ;   returns (the cost, some 70 cycles in
                                        ;   228, falls on that task's own overrun)

SC_MAX          equ     6               ; tasks
SC_STK          equ     160             ; a task's stack (a FIRQ's and an IRQ's
                                        ;   frames may sit on it together)
TR_STATE        equ     0               ; (shared with sched.asm)
TR_LEVEL        equ     1
TR_NAME         equ     2
TR_CPU          equ     4
TR_WAKE         equ     6               ; (this Scheduler's own from here)
TR_SP           equ     8
TR_LO           equ     10              ; its code: the module its entry is in
TR_HI           equ     12              ;   (TR_LO <= PC < TR_HI is a safe point)
TR_FLG          equ     14              ; bit 0 preemptible
TR_NPRE         equ     15              ; times preempted (stops at 255)
TR_WIN          equ     16              ; its paging window's block
TR_REGS         equ     17              ; its r0-r15
TR_SIZE         equ     49
TF_PRE          equ     1
SC_NFN          equ     7

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     sc_exports
                fdb     0
mod_name        fcs     "Scheduler"
sc_exports      fdb     sc_start

sc_start        leax    sc_fn,pcr
                stx     sc_vec
                leax    sc_run,pcr
                stx     sc_lpv
                clr     s3_on,pcr       ; the GIME's timer: a Color Computer 3
                lda     mmuKind         ;   only (2: its own RAM behind the
                cmpa    #2              ;   MMU; a MOOH is 1, and has no timer)
                bne     scs_x
                inc     s3_on,pcr
scs_x           rts

; Sched: A = the function; B, X, Y as the function takes them
sc_fn           cmpa    #SC_NFN
                bhs     sc_bad
                pshs    b,x
                leax    sc_tab,pcr
                lsla
                ldd     a,x
                leax    d,x
                stx     sc_jmp,pcr
                puls    b,x
                jmp     [sc_jmp,pcr]
sc_bad          ldx     #$00FF
                orcc    #CC_C
                rts
sc_tab          fdb     sc_spawn-sc_tab,sc_yield-sc_tab,sc_exit-sc_tab
                fdb     sc_sleep-sc_tab,sc_list-sc_tab,sc_kill-sc_tab
                fdb     sc_caps-sc_tab

; Caps: what this Scheduler does
sc_caps         clra
                clrb
                tst     s3_on,pcr
                beq     sc_ret
                lda     #3
                ldb     #S3_SLICE
sc_ret          andcc   #~CC_C
                rts

; Spawn: X = the entry, Y = the name, B = the level (+$80: never preempted)
sc_spawn        pshs    b,x,y
                leau    sc_t,pcr
                clra
sps_f           tst     TR_STATE,u
                beq     sps_ok
                leau    TR_SIZE,u
                inca
                cmpa    #SC_MAX
                blo     sps_f
                puls    b,x,y
                bra     sc_bad
sps_ok          pshs    a               ; its number
                leax    TR_WAKE,u       ; its own part cleared (r0-r15 zeros)
                ldb     #TR_SIZE-TR_WAKE
sps_c           clr     ,x+
                decb
                bne     sps_c
                lda     ,s
                inca                    ; its stack's top: sc_stk + (n+1) x SC_STK
                ldb     #SC_STK
                mul
                leax    sc_stk,pcr
                leax    d,x
                leay    -14,x           ; its first frame: CC, A, B, DP, X, Y,
                sty     TR_SP,u         ;   U as zeros (interrupts on), PC =
                ldb     #10             ;   the entry, and under it Exit, for
sps_z           clr     ,y+             ;   its return
                decb
                bne     sps_z
                ldd     2,s             ; (the entry)
                std     -4,x
                leay    sc_exit,pcr
                sty     -2,x
                ldd     4,s             ; (the name)
                std     TR_NAME,u
                lda     1,s             ; (the level, without the flag)
                anda    #$7F
                sta     TR_LEVEL,u
                ldd     #0
                std     TR_CPU,u
                lda     WIN_TR          ; its window: the one in use now
                anda    #$3F
                sta     TR_WIN,u
                tst     1,s             ; never preempted: as asked
                bmi     sps_r
                ldx     2,s
                bsr     sc_bounds
                bcs     sps_r           ; (no module: cooperative only)
                stx     TR_LO,u
                sty     TR_HI,u
                lda     #TF_PRE
                sta     TR_FLG,u
sps_r           lda     #1
                sta     TR_STATE,u
                puls    b               ; B = its number
                leas    1,s
                puls    x,y
                andcc   #~CC_C
                rts

; sc_bounds: X = an address: the module it is in, X = its start, Y = its
; end; carry set if none. Modules sit at a page's start (the pool hands
; out whole pages), so the pages below X are looked at, at most 64 (16K).
sc_bounds       pshs    x
                tfr     x,d
                clrb
                tfr     d,y             ; Y = X's page
                lda     #64
                sta     sb_cnt,pcr
sb_l            ldd     ,y
                cmpd    #M_SYNC
                bne     sb_n
                ldd     M_SIZE,y        ; a header: X inside it?
                leax    d,y             ; X = its end
                cmpx    ,s
                bls     sb_n            ; (ends at or before X: not this one)
                cmpy    ,s
                bhi     sb_n
                exg     x,y             ; X = its start, Y = its end
                leas    2,s
                andcc   #~CC_C
                rts
sb_n            cmpy    #$0100          ; (never below page 1)
                bls     sb_no
                leay    -256,y
                dec     sb_cnt,pcr
                bne     sb_l
sb_no           puls    x
                orcc    #CC_C
                rts

sc_rt           andcc   #~CC_C          ; (in reach of the calls below)
                rts

; Sleep: B = ticks
sc_sleep        pshs    b,x
                ldx     sc_cur,pcr
                beq     ssl_r
                clra
                addd    <k_ticks
                std     TR_WAKE,x
                lda     #2
                sta     TR_STATE,x
                puls    b,x
                bra     sc_yield
ssl_r           puls    b,x
                bra     sc_rt
; Yield: back to the main loop's pass, which goes on to the next task (every
; register kept: U too, unlike sched.asm's)
sc_yield        pshs    x
                ldx     sc_cur,pcr
                puls    x               ; (the flags: LDX's)
                beq     sc_rt
                pshs    u,y,x,dp,b,a,cc ; the task's frame (its PC: the call's
                orcc    #CC_F           ;   return, already there)
; sc_sw: a task's frame is on its own stack (from Yield, Exit or the FIRQ),
; the FIRQ masked: back to the main loop's pass
sc_sw           ldu     sc_cur,pcr
                sts     TR_SP,u
                tst     s3_sh,pcr       ; (GIME Sound's: its count stopped, then
                beq     sw_c            ;   its samples go on through the rest:
                lbsr    s3_stop         ;   no gap in the sound for a switch)
                andcc   #~CC_F
sw_c                ldd     <k_ticks        ; the ticks it ran
                subd    sc_t0,pcr
                addd    TR_CPU,u
                std     TR_CPU,u
                ldx     #r0             ; its r0-r15 kept
                leay    TR_REGS,u
                ldb     #32
sw_r            lda     ,x+
                sta     ,y+
                decb
                bne     sw_r
                tst     s3_on,pcr
                beq     sw_m
                lda     WIN_TR          ; its window kept, the main loop's back
                anda    #$3F
                sta     TR_WIN,u
                lda     sc_mwin,pcr
                sta     win3            ; (win3 first: GIME Sound's FIRQ puts
                sta     WIN_TR          ;   win3 back in the window)
                lbsr    s3_stop         ; (the slice stopped until the next)
sw_m            orcc    #CC_F
                lds     sc_msp,pcr      ; the main loop's stack again
                lda     #1              ; (its time is idle again: the
                sta     ml_idle         ;   CPU samples)
                puls    cc,a,b,dp,x,y,u,pc

; Exit (and a task's entry returning)
sc_exit         ldu     sc_cur,pcr
                lbeq    sc_ret
                clr     TR_STATE,u
                pshs    u,y,x,dp,b,a,cc
                orcc    #CC_F
                bra     sc_sw

; List
sc_list         leax    sc_t,pcr
                ldb     #SC_MAX
                lda     #TR_SIZE
                andcc   #~CC_C
                rts

; Kill: B = a task's number
sc_kill         cmpb    #SC_MAX
                lbhs    sc_bad
                lda     #TR_SIZE
                mul
                leau    sc_t,pcr
                leau    d,u
                cmpu    sc_cur,pcr      ; itself: as Exit
                beq     sc_exit
                clr     TR_STATE,u
                lbra    sc_ret

; the GIME's FIRQ (its vector is this while the main loop's pass runs).
; The FIRQ stacked only CC and PC: the rest is stacked here, as an IRQ
; would have, with E set, so RTI puts every register back and the frame is
; the same as Yield's.
s3_firq         sta     s3_ta,pcr       ; (A)
                lda     ,s+             ; CC as stacked
                ora     #CC_E
                pshs    u,y,x,dp,b      ; (above the PC already there)
                ldb     s3_ta,pcr
                pshs    b               ; A
                pshs    a               ; CC, E set: a whole frame
                lda     GIME_FIRQR      ; which source (and answered)
                bita    #GIME_TMR
                beq     s3_other
s3_tmr          ldu     sc_cur,pcr      ; a task running?
                beq     s3_rti
                lda     TR_FLG,u
                bita    #TF_PRE
                beq     s3_rti          ; (cooperative only: left alone)
                ldx     10,s            ; the PC it was stopped at: its own
                cmpx    TR_LO,u         ;   code?
                blo     s3_later
                cmpx    TR_HI,u
                bhs     s3_later
                lda     TR_NPRE,u       ; a safe point: back to the main loop
                inca                    ;   (its frame on its stack, as Yield
                beq     s3_sw           ;   leaves it)
                sta     TR_NPRE,u
s3_sw           lbra    sc_sw
s3_later        tst     s3_sh,pcr       ; in the Kernal or a library: look
                bne     s3_ls           ;   again shortly
                ldd     #S3_RETRY
                stb     GIME_TMRL
                sta     GIME_TMRH
s3_rti          rti
s3_ls           ldx     s3_ex,pcr       ; (GIME Sound's: the next sample)
                lda     #1
                sta     E_SLC,x
                rti
; s3_slice: from GIME Sound, its slice's samples used up (the stack as the
; GIME's FIRQ leaves it: CC, PC)
s3_slice        sta     s3_ta,pcr
                lda     ,s+
                ora     #CC_E
                pshs    u,y,x,dp,b
                ldb     s3_ta,pcr
                pshs    b
                pshs    a
                bra     s3_tmr
s3_other        jmp     [s3_ovec,pcr]   ; another FIRQ (a cartridge's): to the
                                        ;   handler there was (its RTI puts
                                        ;   back the whole frame)

; the main loop's pass (sc_lpv): each ready task, and each asleep whose time
; has come, runs until it gives the processor back, or (on a Color Computer
; 3) until its slice is over at a safe point
sc_run          ldx     sc_cur,pcr      ; (a task's own dialog box runs a main
                bne     scr_x           ;   loop: no tasks from inside it)
                leau    sc_t,pcr        ; any to run? (else nothing is saved)
                lda     #SC_MAX
                sta     sc_n,pcr
scr_a           lda     TR_STATE,u
                cmpa    #1
                beq     scr_go
                cmpa    #2
                bne     scr_an
                ldd     <k_ticks
                subd    TR_WAKE,u
                bpl     scr_go
scr_an          leau    TR_SIZE,u
                dec     sc_n,pcr
                bne     scr_a
scr_x           rts
scr_go          ldx     #r0             ; the program's r0-r15 kept
                leay    sc_rsv,pcr
                ldb     #32
scr_s           lda     ,x+
                sta     ,y+
                decb
                bne     scr_s
                lbsr    s3_arm
                leau    sc_t,pcr
                ldb     #SC_MAX
scr_l           pshs    b
                lda     TR_STATE,u
                beq     scr_n
                cmpa    #2
                bne     scr_r
                ldd     <k_ticks        ; asleep: woken once its time is past
                subd    TR_WAKE,u       ;   (the difference's sign: the tick
                bmi     scr_n           ;   count may wrap)
                lda     #1
                sta     TR_STATE,u
scr_r           bsr     sc_in
scr_n           puls    b
                leau    TR_SIZE,u
                decb
                bne     scr_l
                ldd     #0
                std     sc_cur,pcr
                lbsr    s3_off
                leax    sc_rsv,pcr      ; the program's r0-r15 back
                ldy     #r0
                ldb     #32
scr_b           lda     ,x+
                sta     ,y+
                decb
                bne     scr_b
                rts

; sc_in: U = a task: it runs, until it gives the processor back or its
; slice ends (sc_sw comes back here, every register as it was)
sc_in           pshs    u,y,x,dp,b,a,cc
                stu     sc_cur,pcr
                sts     sc_msp,pcr
                ldd     <k_ticks
                std     sc_t0,pcr
                clr     ml_idle         ; (the CPU samples: busy)
                leax    TR_REGS,u       ; its r0-r15
                ldy     #r0
                ldb     #32
si_r            lda     ,x+
                sta     ,y+
                decb
                bne     si_r
                tst     s3_on,pcr
                beq     si_go
                lda     TR_WIN,u        ; its window (win3 first)
                sta     win3
                sta     WIN_TR
                tst     s3_sh,pcr       ; its slice starts
                bne     si_sh
                ldd     #S3_SLICE
                stb     GIME_TMRL
                sta     GIME_TMRH
                lda     GIME_FIRQR      ; (none left over)
                bra     si_go
si_sh           lbsr    s3_live         ; (GIME Sound's samples, if it still
                bcs     si_go           ;   runs)
                lda     #S3_SAMP
                sta     E_SLC,x
si_go           lds     TR_SP,u         ; (its frame's CC has the FIRQ on)
                puls    cc,a,b,dp,x,y,u,pc

; s3_arm: the timer's FIRQ ours for the pass (the FIRQ stays masked here;
; only a task's own CC unmasks it), or GIME Sound's slices if it has the
; timer. s3_off: everything as it was.
s3_arm          tst     s3_on,pcr
                beq     s3a_x
                lda     WIN_TR          ; the main loop's window
                anda    #$3F
                sta     sc_mwin,pcr
                clr     s3_sh,pcr
                ldx     SV_FIRQ+1       ; GIME Sound's, running?
                stx     s3_ex,pcr
                lbsr    s3_live
                bcs     s3a_n
                inc     s3_sh,pcr       ; yes: its samples count the slices
                leay    s3_slice,pcr
                sty     E_SLV,x
                clr     E_SLC,x
                rts
s3a_n           ldx     SV_FIRQ+1       ; the vector: ours (the one there was
                stx     s3_ovec,pcr     ;   kept, for other sources)
                leax    s3_firq,pcr
                stx     SV_FIRQ+1
                clr     GIME_TMRL       ; (stopped until a task runs)
                clr     GIME_TMRH
                lda     #GIME_TMR       ; the timer's FIRQ, the only one
                sta     GIME_FIRQR
                lda     #GIME_INIT0|GIME_FEN
                sta     GIME_INIT0R
                lda     GIME_FIRQR
s3a_x           rts
s3_off          tst     s3_on,pcr
                beq     s3o_x
                tst     s3_sh,pcr
                beq     s3o_n
                lbsr    s3_live         ; GIME Sound's: no slice, no call
                bcs     s3o_w
                clr     E_SLC,x
                ldd     #0
                std     E_SLV,x
                bra     s3o_w
s3o_n           ldx     SV_FIRQ+1       ; still ours?
                leay    s3_firq,pcr
                pshs    y
                cmpx    ,s++
                bne     s3o_g
                clr     GIME_TMRL
                clr     GIME_TMRH
                clr     GIME_FIRQR
                lda     #GIME_INIT0
                sta     GIME_INIT0R
                lda     GIME_FIRQR
                ldx     s3_ovec,pcr
                stx     SV_FIRQ+1
                bra     s3o_w
s3o_g           stx     s3_ex,pcr       ; (GIME Sound took it during the pass:
                lbsr    s3_live         ;   the timer is its own now; what it
                bcs     s3o_w           ;   passes other FIRQs to was this
                ldd     E_CHN,x         ;   pass's handler: the one before it)
                pshs    y
                cmpd    ,s++
                bne     s3o_w
                ldd     s3_ovec,pcr
                std     E_CHN,x
s3o_w           lda     sc_mwin,pcr
                sta     WIN_TR
s3o_x           rts
; s3_stop: the slice stopped (the timer, or GIME Sound's count)
s3_stop         tst     s3_sh,pcr
                bne     s3s_s
                clr     GIME_TMRL
                clr     GIME_TMRH
                rts
s3s_s           pshs    a,x
                lbsr    s3_live
                bcs     s3s_x
                clr     E_SLC,x
s3s_x           puls    a,x,pc
; s3_live: X = s3_ex: carry clear if it is GIME Sound's handler, its
; timer running
s3_live         ldx     s3_ex,pcr
                pshs    d
                ldd     E_MAG,x
                cmpd    #$534E          ; "SN"
                bne     s3l_n
                ldd     E_MAG+2,x
                cmpd    #$4433          ; "D3"
                bne     s3l_n
                tst     E_ON,x
                beq     s3l_n
                puls    d
                andcc   #~CC_C
                rts
s3l_n           puls    d
                orcc    #CC_C
                rts

s3_sh           fcb     0               ; 1: GIME Sound has the timer this pass
s3_ex           fdb     0               ;   its handler
s3_on           fcb     0               ; 1: a Color Computer 3, the timer used
s3_ta           fcb     0
s3_ovec         fdb     0               ; the FIRQ's handler before the pass
sc_mwin         fcb     0               ; the main loop's window block
sb_cnt          fcb     0
sc_jmp          fdb     0
sc_n            fcb     0
sc_cur          fdb     0               ; the task running (0: none)
sc_msp          fdb     0               ; the main loop's stack while it runs
sc_t0           fdb     0               ; the tick it started at
sc_rsv          zmb     32              ; the program's r0-r15
sc_t            zmb     SC_MAX*TR_SIZE
sc_stk          zmb     SC_MAX*SC_STK
mod_end         equ     *
