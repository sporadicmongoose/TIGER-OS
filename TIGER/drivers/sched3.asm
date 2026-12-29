; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sched3.asm - "Scheduler" for the Color Computer 3 (TIGER/3): the same
; calls and task table as drivers/sched.asm, but a background task can't
; hold the processor (docs/TIGER-Design-Document.md, "The scheduler").
;
; (2026-12-27) The clock is the frame's IRQ, not the GIME's timer any more
; (drivers/ctxsw.inc has the switch and its rules); the timer is left to
; GIME Sound and raster effects. On any machine but a Color Computer 3 it
; works as sched.asm does, cooperatively.
;
; - The program and the GUI come first: the main loop makes its pass, then
;   the tasks have what is left of the frame. When the frame ends the task
;   running gives way, and the next pass starts with the one after it. Two
;   tasks that never stop take the frames in turn.
; - A task that gives the processor back (Yield, Sleep) hands the rest of
;   the frame to the next.
; - When a task was stopped by the frame and the main loop's own pass then
;   took two frames or more, the tasks wait, S3_HOLD passes at most: busy
;   tasks don't halve the speed of a busy program.
; - A task whose entry is in no module, or spawned with bit 7 of B set, is
;   cooperative only.
; - Each task keeps its own piece of 24-bit code, r0-r15, its paging window (segment 1, WIN_TR)
;   and, on a 6309, its W.
;
; Sched (TIGER's jump table), A = the function:
;   0 Spawn  X = the entry, Y = the name, B = the level (SL_*; +$80: never
;            preempted): B = the task's number; carry set: no free slot
;   1 Yield  2 Exit  3 Sleep (B ticks)  4 List  5 Kill (B)  as sched.asm
;   6 Caps   A = flags (bit 0 preemptive, bit 1 a window map a task),
;            B = the slice in frames (0: none); sched.asm has no function
;            6 (carry set), which tells a program it is cooperative only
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

S3_HOLD         equ     3
JT_LO           equ     $9800           ; the jump table, and its calls with
JT_HI           equ     $9B00           ;   bytes after the JSR (fixed places)
JT_ILO          equ     $98AF
JT_IHI          equ     $98C7
JT_IMP          equ     $9963
JT_UIC          equ     $9AB5
JT_IOC          equ     $9AB8
JT_MAC          equ     $9AF1
JT_TTY          equ     $9B00

SC_MAX          equ     6               ; tasks
SC_STK          equ     160             ; a task's stack (an IRQ's 12 bytes and
                                        ;   GIME Sound's FIRQ may sit on it)
SC_NFN          equ     8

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

sc_start        clr     s3_63,pcr       ; (2026-12-22) a 6309? COMD on it, COMA
                clrb                    ;   on a 6809 (which ignores the $10):
                fcb     $10,$43         ;   then each task's W is its own (a
                tstb                    ;   TFM stopped in one task must find
                beq     scs_6           ;   its count again)
                inc     s3_63,pcr
scs_6           leax    sc_fn,pcr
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
                fdb     sc_caps-sc_tab,sc_all-sc_tab

; End (2026-12-27; the Kernal's, at EnterDeskTop): the tasks go with this
; module's own pages, so only the IRQ and the window need putting back,
; and only if a task itself ended the program (mid-pass)
sc_all          ldx     sc_cur,pcr
                lbeq    s3o_x
                tst     s3_on,pcr
                lbeq    s3o_x
                lda     sc_mwin,pcr
                sta     win3
                sta     WIN_TR
                lbra    s3_off

; Caps: what this Scheduler does
sc_caps         clra
                clrb
                tst     s3_on,pcr
                beq     sc_ret
                lda     #3
                ldb     #1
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
                stx     TR_TOP,u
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
                tst     fc_cur          ; (spawned from a piece of 24-bit code:
                bmi     sps_w           ;   resident code's: the entry is in
                lda     #GIME_OWN+1     ;   the program's resident part)
sps_w           sta     TR_WIN,u
                com     TR_FCC,u        ; ($FF: no piece)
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
                orcc    #CC_I           ;   return, already there)
; sc_sw: a task's whole frame is on its own stack (from Yield, Exit or
; ctxsw.inc), IRQs held: back to the main loop's pass
sc_sw           ldu     sc_cur,pcr
                sts     TR_SP,u
                tst     s3_63,pcr       ; (a 6309: its W kept)
                beq     sw_w
                fcb     $10,$A7,$C8,TR_W ; STW TR_W,U
sw_w
                ldd     <k_ticks        ; the ticks it ran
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
sw_m            lda     fc_cur          ; the piece of 24-bit code it runs kept,
                ldx     fc_base         ;   the main loop's again (2026-12-28)
                sta     TR_FCC,u
                stx     TR_FCC+1,u
                lda     sc_mfc,pcr
                ldx     sc_mfc+1,pcr
                sta     fc_cur
                stx     fc_base
                ldd     #0              ; (no task: the IRQ goes straight on)
                std     sc_cur,pcr
                lds     sc_msp,pcr      ; the main loop's stack again
                lda     #1              ; (its time is idle again: the
                sta     ml_idle         ;   CPU samples)
                tst     s3_63,pcr       ; (a 6309: the main loop's W back)
                beq     sw_x
                fcb     $10,$39         ; PULSW
sw_x            puls    cc,a,b,dp,x,y,u,pc

; Exit (and a task's entry returning)
sc_exit         ldu     sc_cur,pcr
                lbeq    sc_ret
                clr     TR_STATE,u
                pshs    u,y,x,dp,b,a,cc
                orcc    #CC_I
                lbra    sc_sw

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

                include "ctxsw.inc"

; the main loop's pass (sc_lpv): the ready tasks, and those asleep whose
; time has come, from the one after the last stopped, each until it gives
; the processor back; until the frame ends (a Color Computer 3)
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
scr_go          tst     s3_over,pcr     ; the last pass stopped a task, and the
                beq     scr_g1          ;   main loop has needed two frames or
                ldd     <k_ticks        ;   more since: it goes on, for now
                subd    s3_lt,pcr
                cmpd    #2
                blo     scr_g1
                lda     s3_hold,pcr
                cmpa    #S3_HOLD
                bhs     scr_g1
                inc     s3_hold,pcr
                bra     scr_e
scr_g1          clr     s3_hold,pcr
                clr     s3_over,pcr
                ldx     #r0             ; the program's r0-r15 kept
                leay    sc_rsv,pcr
                ldb     #32
scr_s           lda     ,x+
                sta     ,y+
                decb
                bne     scr_s
                lbsr    s3_arm
                ldb     #SC_MAX
scr_l           pshs    b
                lda     sc_nx,pcr       ; the next in turn
                ldb     #TR_SIZE
                mul
                leau    sc_t,pcr
                leau    d,u
                lda     sc_nx,pcr
                inca
                cmpa    #SC_MAX
                blo     scr_i
                clra
scr_i           sta     sc_nx,pcr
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
                tst     s3_over,pcr     ; (the frame over: the main loop's)
                bne     scr_d
                decb
                bne     scr_l
scr_d           lbsr    s3_off
                leax    sc_rsv,pcr      ; the program's r0-r15 back
                ldy     #r0
                ldb     #32
scr_b           lda     ,x+
                sta     ,y+
                decb
                bne     scr_b
scr_e           ldd     <k_ticks
                std     s3_lt,pcr
                rts

; sc_in: U = a task: it runs, until it gives the processor back or its
; frame does (sc_sw comes back here, every register as it was)
sc_in           pshs    u,y,x,dp,b,a,cc
                tst     s3_63,pcr       ; (a 6309: the main loop's W kept)
                beq     si_w
                fcb     $10,$38         ; PSHSW
si_w            orcc    #CC_I           ; (until its own CC)
                sts     sc_msp,pcr
                stu     sc_cur,pcr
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
si_go           lda     fc_cur          ; its piece of 24-bit code
                ldx     fc_base
                sta     sc_mfc,pcr
                stx     sc_mfc+1,pcr
                lda     TR_FCC,u
                ldx     TR_FCC+1,u
                sta     fc_cur
                stx     fc_base
                tst     s3_63,pcr       ; (a 6309: its own W)
                beq     si_g2
                fcb     $10,$A6,$C8,TR_W ; LDW TR_W,U
si_g2           lds     TR_SP,u
                puls    cc,a,b,dp,x,y,u,pc

; s3_arm: the frame's IRQ ours for the pass. s3_off: as it was, unless
; another has put itself in front meanwhile
s3_arm          tst     s3_on,pcr
                beq     s3o_x
                lda     WIN_TR          ; the main loop's window
                anda    #$3F
                sta     sc_mwin,pcr
                leay    s3_irq,pcr
                pshs    cc
                orcc    #CC_I
                ldx     SV_IRQ+1
                stx     s3_oirq,pcr
                sty     SV_IRQ+1
                puls    cc,pc
s3_off          tst     s3_on,pcr
                beq     s3o_x
                leay    s3_irq,pcr
                pshs    cc
                orcc    #CC_I
                cmpy    SV_IRQ+1
                bne     s3o_n
                ldx     s3_oirq,pcr
                stx     SV_IRQ+1
s3o_n           puls    cc
s3o_x           rts

s3_lt           fdb     0               ; k_ticks when the last pass ended
s3_hold         fcb     0               ; passes the tasks have waited
sc_nx           fcb     0               ; the task whose turn is next
s3_63           fcb     0               ; 1: a 6309 (W kept for each task)
s3_on           fcb     0               ; 1: a Color Computer 3: tasks preempted
sc_mwin         fcb     0               ; the main loop's window block
sc_mfc          fcb     $FF,0,0         ;   and its fc_cur, fc_base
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
