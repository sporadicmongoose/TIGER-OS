;----------------------------------------------------------------------
; sched.asm - "Scheduler" (0.733): the Color Computer 2's (and the
; Dragon's) cooperative scheduler, step 1 of the manager plan
; (docs/TIGER-Design-Document.md, "The scheduler"). The Kernal loads it at
; every start-up (disk.asm dv_start), after the I/O Manager, into pages of
; its own at the pool's top; its start sets the Kernal's two scheduler
; vectors. A machine with other needs (the Color Computer 3: a memory map
; a task) has a Scheduler of its own with the same calls; the Kernal is the
; same for both. Without one, Sched returns carry set and no task runs.
;
; Tasks run beside the program, each with a stack of its own, until they
; give the processor back (Yield, Sleep, Exit, or returning from their
; entry). The main loop runs every ready task once a pass (sc_lpv). While
; a task runs the GEOS registers r0-r15 are the program's, saved and put
; back around the pass; a task's own r0-r15 are not kept across a Yield.
;
; Sched (TIGER's jump table), A = the function:
;   0 Spawn  X = the entry, Y = the name (zero-terminated), B = the level
;            (SL_*): B = the task's number; carry set: no free slot
;   1 Yield  the next task runs; back here on the next pass
;   2 Exit   the task ends (as returning from its entry)
;   3 Sleep  B = ticks (60 a second): not run before they have passed
;   4 List   X = the task table, B = its entries, A = an entry's size
;   5 Kill   B = a task's number: it ends
; Yield, Exit and Sleep from the program (no task running) return at once.
;
; A task's entry in the table (the part every Scheduler shares, so the Task
; Manager reads any of them; the rest is this one's own):
;   TR_STATE 0 free, 1 ready, 2 asleep;  TR_LEVEL its SL_ level;
;   TR_NAME  its name;  TR_CPU ticks it has run (counted while it runs)
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "module.inc"
                include "scsyms.inc"

k_ticks         equ     $40             ; (kernal/kvars.inc) +1 a tick

SC_MAX          equ     4               ; tasks
SC_STK          equ     96              ; a task's stack
TR_STATE        equ     0
TR_LEVEL        equ     1
TR_NAME         equ     2
TR_CPU          equ     4
TR_WAKE         equ     6               ; (this Scheduler's own from here)
TR_SP           equ     8
TR_SIZE         equ     10
SC_NFN          equ     6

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
                rts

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

; Spawn: X = the entry, Y = the name, B = the level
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
                inca                    ; its stack's top: sc_stk + (n+1) x SC_STK
                ldb     #SC_STK
                mul
                leax    sc_stk,pcr
                leax    d,x
                leay    -14,x           ; its first frame: CC, A, B, DP, X, Y,
                sty     TR_SP,u         ;   U as zeros, PC = the entry, and
                ldb     #10             ;   under it Exit, for its return
sps_z           clr     ,y+
                decb
                bne     sps_z
                ldd     2,s             ; (the entry)
                std     -4,x
                leay    sc_exit,pcr
                sty     -2,x
                ldd     4,s             ; (the name)
                std     TR_NAME,u
                lda     1,s             ; (the level)
                sta     TR_LEVEL,u
                ldd     #0
                std     TR_CPU,u
                lda     #1
                sta     TR_STATE,u
                puls    b               ; B = its number
                leas    1,s
                puls    x,y
                andcc   #~CC_C
                rts

; Sleep: B = ticks
sc_sleep        ldu     sc_cur,pcr
                beq     sc_ret
                pshs    b
                clra
                addd    <k_ticks
                std     TR_WAKE,u
                lda     #2
                sta     TR_STATE,u
                puls    b
; Yield: back to the main loop's pass, which goes on to the next task
sc_yield        ldu     sc_cur,pcr
                beq     sc_ret
sc_out          pshs    u,y,x,dp,b,a,cc ; the task's frame (its PC: the call's
                ldu     sc_cur,pcr      ;   return, already there)
                sts     TR_SP,u
                ldd     <k_ticks        ; the ticks it ran
                subd    sc_t0,pcr
                addd    TR_CPU,u
                std     TR_CPU,u
                lds     sc_msp,pcr      ; the main loop's stack again
                lda     #1              ; (its time is idle again: the
                sta     ml_idle         ;   CPU samples)
                puls    cc,a,b,dp,x,y,u,pc
sc_ret          andcc   #~CC_C
                rts

; Exit (and a task's entry returning)
sc_exit         ldu     sc_cur,pcr
                beq     sc_ret
                clr     TR_STATE,u
                bra     sc_out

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
                bra     sc_ret

; the main loop's pass (sc_lpv): each ready task, and each asleep whose time
; has come, runs until it gives the processor back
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
                leax    sc_rsv,pcr      ; the program's r0-r15 back
                ldy     #r0
                ldb     #32
scr_b           lda     ,x+
                sta     ,y+
                decb
                bne     scr_b
                rts

; sc_in: U = a task: it runs, until it gives the processor back (sc_out
; comes back here, every register as it was)
sc_in           pshs    u,y,x,dp,b,a,cc
                stu     sc_cur,pcr
                sts     sc_msp,pcr
                ldd     <k_ticks
                std     sc_t0,pcr
                clr     ml_idle         ; (the CPU samples: busy)
                lds     TR_SP,u
                puls    cc,a,b,dp,x,y,u,pc

sc_jmp          fdb     0
sc_n            fcb     0
sc_cur          fdb     0               ; the task running (0: none)
sc_msp          fdb     0               ; the main loop's stack while it runs
sc_t0           fdb     0               ; the tick it started at
sc_rsv          zmb     32              ; the program's r0-r15
sc_t            zmb     SC_MAX*TR_SIZE
sc_stk          zmb     SC_MAX*SC_STK
mod_end         equ     *
