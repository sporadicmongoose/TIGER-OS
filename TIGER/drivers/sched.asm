; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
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
;            (SL_*): B = the task's number; carry set: no free slot, or
;            no page for its stack (a page of the pool's top, while it runs)
;   1 Yield  the next task runs; back here on the next pass
;   2 Exit   the task ends (as returning from its entry)
;   3 Sleep  B = ticks (60 a second): not run before they have passed
;   4 List   X = the task table, B = its entries, A = an entry's size
;   5 Kill   B = a task's number: it ends
; Yield, Exit and Sleep from the program (no task running) return at once.
; U is not kept by Sched.
;
; (2026-12-28) Programs with code in banks (apps/farcall.asm): a task may call
; into segments, and wait (Yield, Sleep) or end inside one. The Scheduler keeps
; the segment each task runs in, and says to the far calls who runs (fc_ctx), so
; that a segment stays at its place until the last that waits in it, program or
; task, has returned. A task's entry is resident code; what it mapped (VMMap) it
; unmaps before it gives the processor back.
;
; A task's entry in the table (the part every Scheduler shares, so the Task
; Manager reads any of them; the rest is this one's own):
;   TR_STATE 0 free, 1 ready, 2 asleep;  TR_LEVEL its SL_ level;
;   TR_NAME  its name;  TR_CPU ticks it has run (counted while it runs)
; Each task's stack is a page of the pool's top, taken when it starts and
; given back when it ends, so the Scheduler itself stays in three pages.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "module.inc"
                include "scsyms.inc"
                include "memmap.inc"
                include "vmcommon.inc"

k_ticks         equ     $40             ; (kernal/kvars.inc) +1 a tick

SC_MAX          equ     4               ; tasks
TR_STATE        equ     0
TR_LEVEL        equ     1
TR_NAME         equ     2
TR_CPU          equ     4
TR_WAKE         equ     6               ; (this Scheduler's own from here)
TR_SP           equ     8
TR_HND          equ     10              ; its stack's page: a handle
TR_SEG          equ     11              ; the segment it runs in ($FF: none)
TR_BIT          equ     12              ; its bit in fc_ctx and FC_WT
TR_SIZE         equ     13
SC_MAIN         equ     $80             ; the program's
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
sc_fn           cmpa    #7
                lbeq    sc_all
                cmpa    #SC_NFN
                bhs     sc_bad
                leau    sc_tab,pcr
                lsla
                pshs    b
                ldd     a,u
                leau    d,u
                puls    b
                jmp     ,u
sc_tab          fdb     sc_spawn-sc_tab,sc_yield-sc_tab,sc_exit-sc_tab
                fdb     sc_sleep-sc_tab,sc_list-sc_tab,sc_kill-sc_tab
sc_bad          ldx     #$00FF
                orcc    #CC_C
                rts

; Spawn: X = the entry, Y = the name, B = the level
sc_spawn        leau    sc_t,pcr
                clra
sps_f           tst     TR_STATE,u
                beq     sps_ok
                leau    TR_SIZE,u
                inca
                cmpa    #SC_MAX
                blo     sps_f
                bra     sc_bad
sps_ok          pshs    a,b,x,y,u       ; its number, the level, entry, name
                ldb     #1              ; a page for its stack
                jsr     mm_newtop
                ldu     6,s
                bcs     sps_no
                sta     TR_HND,u
                lda     mm_start        ; its top: the page's end; its first
                inca                    ;   frame: CC, A, B, DP, X, Y, U as
                clrb                    ;   zeros, PC = the entry, and under
                tfr     d,x             ;   it Exit, for its return
                leay    -14,x
                sty     TR_SP,u
                ldb     #10
sps_z           clr     ,y+
                decb
                bne     sps_z
                lda     ,s              ; its bit: $40 down
                ldb     #SC_MAIN/2
                tsta
                beq     sps_bs
sps_b           lsrb
                deca
                bne     sps_b
sps_bs          stb     TR_BIT,u
                lda     #$FF
                sta     TR_SEG,u
                ldd     2,s             ; (the entry)
                std     -4,x
                leay    sc_exit,pcr
                sty     -2,x
                ldd     4,s             ; (the name)
                std     TR_NAME,u
                lda     1,s             ; (the level)
                sta     TR_LEVEL,u
                clr     TR_CPU,u
                clr     TR_CPU+1,u
                inc     TR_STATE,u      ; (1: ready)
                puls    a,b,x,y,u
                tfr     a,b             ; B = its number
                andcc   #~CC_C
                rts
sps_no          puls    a,b,x,y,u
                bra     sc_bad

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
                lda     fc_cur
                sta     TR_SEG,u
                lds     sc_msp,pcr      ; the main loop's stack again
                lda     #1              ; (its time is idle again: the
                sta     ml_idle         ;   CPU samples)
                lda     #SC_MAIN        ; the segment the program is in
                puls    b
                bsr     sc_seg
                puls    cc,a,b,dp,x,y,u,pc
sc_ret          andcc   #~CC_C
                rts

; sc_seg: A = who runs now (its bit), B = the segment it goes on in ($FF:
; none): there again, if far calls are in use (three bytes before their
; fc_give: apps/farcall.asm back). It may read the disk: on the main loop's
; stack
sc_seg          sta     fc_ctx
                stb     fc_cur
                lda     fc_desc         ; (MD_H: loaded?)
                inca
                beq     sc_ret
                ldx     fc_desc+4       ; (MD_VEC)
                jmp     -6,x

; Exit (and a task's entry returning): its stack's page given back (it
; runs on it until it is switched out, which takes no page)
sc_exit         ldu     sc_cur,pcr
                beq     sc_ret
                bsr     sc_end
                bra     sc_out
; sc_end: U = a task: ended, its page given back
sc_end          clr     TR_STATE,u
                pshs    u
                ldb     TR_BIT,u        ; it waits in no segment any more
                ldx     #FC_WT
sce_l           lda     ,x
                beq     sce_x           ; (no gaps: the last)
                bitb    1,x
                beq     sce_n
                pshs    b
                eorb    1,x
                stb     1,x
                cmpb    #VM_FRAMES
                puls    b
                bhs     sce_n           ; (others do)
                lda     1,x             ; nobody: its home given up, its page
                ldu     #fc_cnt         ;   free to move
                dec     a,u
                pshs    b,x
                ldb     ,x
                lslb                    ; (bit 7 goes)
                ldx     #VM_PT
                abx
                lda     ,x
                anda    #~VP_MAP
                sta     ,x
                ldx     1,s
sce_g           ldu     2,x
                cmpx    #FC_WT+32-2
                bhs     sce_h
                stu     ,x++
                bra     sce_g
sce_h           clr     ,x
                puls    b,x
                bra     sce_c
sce_n           leax    2,x
sce_c           cmpx    #FC_WT+32
                blo     sce_l
sce_x           puls    u
                lda     TR_HND,u
                jmp     mm_dispose

; End (2026-12-27; the Kernal's, at EnterDeskTop): every task ended, just
; before the Scheduler's own pages go
sc_all          lda     #SC_MAIN
                sta     fc_ctx
                leau    sc_t,pcr
                ldb     #SC_MAX
sca_l           tst     TR_STATE,u
                beq     sca_n
                pshs    b,u
                bsr     sc_end
                puls    b,u
sca_n           leau    TR_SIZE,u
                decb
                bne     sca_l
                rts

; List
sc_list         leax    sc_t,pcr
                ldb     #SC_MAX
                lda     #TR_SIZE
                bra     sck_ok

; Kill: B = a task's number
sc_kill         cmpb    #SC_MAX
                lbhs    sc_bad
                lda     #TR_SIZE
                mul
                leau    sc_t,pcr
                leau    d,u
                tst     TR_STATE,u
                beq     sck_ok
                cmpu    sc_cur,pcr      ; itself: as Exit
                lbeq    sc_exit
                lbsr    sc_end
sck_ok          andcc   #~CC_C
                rts

; the main loop's pass (sc_lpv): each ready task, and each asleep whose time
; has come, runs until it gives the processor back
sc_run          ldx     sc_cur,pcr      ; (a task's own dialog box runs a main
                bne     scr_x           ;   loop: no tasks from inside it)
                bsr     scr_due         ; any to run? (else nothing is saved)
                bne     scr_go
scr_x           rts
scr_go          leas    -32,s           ; the program's r0-r15 kept
                ldx     #r0
                tfr     s,y
                bsr     sc_cp
                leau    sc_t,pcr
                ldb     #SC_MAX
scr_l           pshs    b
                bsr     scr_one
                beq     scr_n
                lda     #1
                sta     TR_STATE,u
                bsr     sc_in
scr_n           puls    b
                leau    TR_SIZE,u
                decb
                bne     scr_l
                clr     sc_cur,pcr
                clr     sc_cur+1,pcr
                tfr     s,x             ; the program's r0-r15 back
                ldy     #r0
                bsr     sc_cp
                leas    32,s
                rts
; sc_cp: 32 bytes from X to Y
sc_cp           ldb     #32
scc_l           lda     ,x+
                sta     ,y+
                decb
                bne     scc_l
                rts
; scr_due: is any task due? (Z clear: yes)
scr_due         leau    sc_t,pcr
                ldb     #SC_MAX
scd_l           pshs    b
                bsr     scr_one
                puls    b
                bne     scd_x
                leau    TR_SIZE,u
                decb
                bne     scd_l
scd_x           rts
; scr_one: U = a task: due to run? (Z clear: yes: ready, or asleep with its
; time past; the difference's sign, as the tick count may wrap)
scr_one         lda     TR_STATE,u
                beq     sco_x
                cmpa    #1
                beq     sco_y
                ldd     <k_ticks
                subd    TR_WAKE,u
                bmi     sco_n
sco_y           lda     #1
                rts
sco_n           clra
sco_x           rts

; sc_in: U = a task: it runs, until it gives the processor back (sc_out
; comes back here, every register as it was)
sc_in           pshs    u,y,x,dp,b,a,cc
                stu     sc_cur,pcr
                lda     fc_cur          ; the segment the program waits in
                pshs    a
                lda     TR_BIT,u        ; the one the task is in
                ldb     TR_SEG,u
                lbsr    sc_seg
                ldu     sc_cur,pcr
                sts     sc_msp,pcr
                ldd     <k_ticks
                std     sc_t0,pcr
                clr     ml_idle         ; (the CPU samples: busy)
                lds     TR_SP,u
                puls    cc,a,b,dp,x,y,u,pc

sc_cur          fdb     0               ; the task running (0: none)
sc_msp          fdb     0               ; the main loop's stack while it runs
sc_t0           fdb     0               ; the tick it started at
sc_t            zmb     SC_MAX*TR_SIZE
mod_end         equ     *
