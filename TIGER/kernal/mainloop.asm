; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; mainloop.asm - GEOS MainLoop, event vectors and processes (high part)
;
; MainLoop, forever: mouse button change -> mouseVector (default
; CheckClickPos: menus and icons, later, else otherPressVec); key in the
; buffer -> keyData, keyVector; run the processes whose timers ran out;
; call appMain. A vector of 0 is skipped. Vectors are 16-bit pointers in
; 6809 order.
;
; Processes (InitProcesses: r0 = table of fdb routine, fdb timer; A = how
; many, at most PROC_MAX): all start frozen; RestartProcess (X = number)
; starts one. The 60 Hz interrupt counts the timers down (p_tick) and
; marks a process runnable when its timer reaches 0, reloading it.
;----------------------------------------------------------------------

PROC_MAX        equ     14              ; (0.706: 16 -> 14; $0270-$027F the
                                        ;   A programs' shared stubs, A_STUB)
P_RTN           equ     0               ; table entry: routine (2), reload (2),
P_RELOAD        equ     2               ;   counter (2), flags (1), spare (1)
P_COUNT         equ     4
P_FLAGS         equ     6
P_SIZE          equ     8

; call the routine at X unless X = 0 (tail call: it returns to our caller)
; While a dialog is up, every vector is the dialog's own (DoDlgBox clears
; the application's), so it draws as the dialog, not under it: the box's
; protection is off for the call (a clock window's second hand went to the
; back screen and came back when the box closed: 2026-11-01).
ml_call         cmpx    #0
                beq     mlc_x
                clr     ml_idle         ; (0.729) a program's routine runs
                tst     db_on
                beq     mlc_j
                lda     ov_on
                pshs    a
                clr     ov_on
                jsr     ,x
                puls    a
                sta     ov_on
                bra     mlc_i
mlc_j           jsr     ,x              ; (0.729: called, not jumped to, so
mlc_i           lda     #1              ;   the main loop is idle again after
                sta     ml_idle         ;   it: the CPU samples)
mlc_x           rts

m_prs           fcb     0               ; the button was pressed,
m_prt           fdb     0               ;   the tick it was,
m_prt0          fdb     $8000           ;   and that of the press before it
ic_out          fcb     0               ; dblClickCount ran out (ic_tick)
m_bhold         fcb     0               ; ticks mouseData stands still
m_raw           fcb     $80             ; the button itself

k_MainLoop
ml_loop         lda     #1              ; (0.729) waiting: the CPU samples
                sta     ml_idle         ;   count this as idle (kernal.asm)
                lbsr    m_release       ; (pointer bookkeeping)
                lda     <pressFlag      ; mouse button changed?
                bita    #MOUSE_BIT
                beq     ml_key
                anda    #~MOUSE_BIT
                sta     <pressFlag
                orcc    #CC_I
                lda     m_prs           ; (2026-12-28) a click made while a
                beq     ml_m00          ;   program was busy, the button up
                clr     m_prs           ;   again: the press first, if it is
                pshs    a               ;   not older than 1.5 s, the release
                ldd     <k_ticks        ;   after it from the interrupt (the
                subd    m_prt           ;   second of a double click was lost)
                tsta
                puls    a
                bne     ml_m00
                cmpb    #90
                bhs     ml_m00
                ldx     m_prt           ; (2026-12-29) the second of a double
                ldb     dblClkTime      ;   click, by when they were made:
                negb                    ;   (X = the first one's tick + its time
                leax    b,x             ;   from there on)
                cmpx    m_prt0
                bhi     ml_one
                deca
                beq     ml_two
                lda     #1              ; both while the program was busy: one
                sta     m_prs           ;   now, the other in the next pass
                lda     <pressFlag
                ora     #MOUSE_BIT
                sta     <pressFlag
                bra     ml_one
ml_two          tst     ic_out          ; the first one's work took longer than
                beq     ml_one          ;   the double-click time: that counts
                lda     #10             ;   again
                sta     dblClickCount
ml_one          clr     ic_out
                tst     <mouseData
                bpl     ml_m00
                clr     <mouseData
                lda     #15
                sta     m_bhold
ml_m00          andcc   #~CC_I
                tst     mn_kbd          ; the mouse takes the menus back
                beq     ml_m1
                lda     #$80+KEY_STOP
                lbsr    mn_key
ml_m1           lda     menuNumber      ; (2026-12-29) the task bar's, if there is
                ora     db_on           ;   one (barVec): the button first, but not
                bne     ml_m2           ;   an open menu's or a dialog box's. Carry
                inca                    ;   set: it was the bar's
                bsr     ml_bar
                bcs     ml_key
ml_m2           ldx     mouseVector
                lbsr    ml_call
ml_key          lbsr    mn_fault        ; pointer left a submenu?
                lbsr    kb_get          ; a key?
                beq     ml_proc
                sta     keyData
                lbsr    mn_key          ; CLEAR+0: the menus from the keys
                bcs     ml_proc
                ldx     keyVector
                lbsr    ml_call
ml_proc         lbsr    k_ExecuteProcesses
                lbsr    sl_run          ; sleepers whose time is up
                jsr     [sc_lpv]        ; (0.733) the Scheduler's tasks
                lbsr    pr_tick         ; blink the text prompt
                tst     tmReq           ; (0.729) SHIFT+CLEAR+BREAK once: the
                beq     ml_am           ;   Task Manager, now the main loop
                clr     tmReq           ;   is free (kbd.asm)
                lbsr    tm_open
ml_am           clra                    ; the task bar, once a pass
                bsr     ml_bar
                ldx     appMain
                lbsr    ml_call
                lbra    ml_loop
; the bar's routine with A (0 a pass, 1 the button); none: carry clear
ml_bar          ldx     barVec
                beq     ml_br
                jmp     ,x
ml_br           andcc   #~CC_C
                rts

; default mouseVector (GEOS CheckClickPos): a press goes to the menus
; first (icons later); everything else to otherPressVec
ml_click        tst     <mouseData
                bmi     mlc_app         ; release
                lda     <mouseOn
                bita    #SET_MENUON
                beq     mlc_icons
                lbsr    mn_click
                bcs     mlc_used
mlc_icons       lda     <mouseOn
                bita    #SET_ICONSON
                beq     mlc_app
                lbsr    ic_click
                bcs     mlc_used
mlc_app         ldx     otherPressVec
                lbra    ml_call
mlc_used        rts

;----------------------------------------------------------------------
; Processes
;----------------------------------------------------------------------
k_InitProcesses cmpa    #PROC_MAX
                bls     ip_n
                lda     #PROC_MAX
ip_n            sta     NumTimers
                beq     ip_x
                pshs    a,u             ; count (LDD below uses A); keep U
                ldx     <r0
                ldu     #PROC_TAB
ip_loop         ldd     ,x++            ; routine (offset from the app base)
                lbsr    t_rel
                std     P_RTN,u
                ldd     ,x++            ; timer
                std     P_RELOAD,u
                std     P_COUNT,u
                ldb     #SET_FROZEN
                stb     P_FLAGS,u
                leau    P_SIZE,u
                dec     ,s
                bne     ip_loop
                puls    a,u
ip_x            rts

; X = process number -> U = its entry
p_entry         tfr     x,d
                lda     #P_SIZE
                mul
                ldu     #PROC_TAB
                leau    d,u
                rts

k_RestartProcess
                bsr     p_entry
                pshs    cc
                orcc    #CC_I
                ldd     P_RELOAD,u
                std     P_COUNT,u
                lda     P_FLAGS,u
                anda    #~(SET_BLOCKED|SET_FROZEN)
                sta     P_FLAGS,u
                puls    cc,pc

k_EnableProcess ldb     #SET_RUNABLE
                bra     p_set
k_BlockProcess  ldb     #SET_BLOCKED
                bra     p_set
k_FreezeProcess ldb     #SET_FROZEN
p_set           pshs    b
                bsr     p_entry
                puls    b
                orb     P_FLAGS,u
                stb     P_FLAGS,u
                rts
k_UnblockProcess
                ldb     #~SET_BLOCKED
                bra     p_clr
k_UnfreezeProcess
                ldb     #~SET_FROZEN
p_clr           pshs    b
                bsr     p_entry
                puls    b
                andb    P_FLAGS,u
                stb     P_FLAGS,u
                rts

; run every runnable process that is not blocked
k_ExecuteProcesses
                lda     NumTimers
                beq     ep_x
                ldu     #PROC_TAB
ep_loop         ldb     P_FLAGS,u
                bpl     ep_next         ; not runnable
                bitb    #SET_BLOCKED
                bne     ep_next
                andb    #~SET_RUNABLE
                stb     P_FLAGS,u
                pshs    a,u
                ldx     P_RTN,u
                jsr     ,x
                puls    a,u
ep_next         leau    P_SIZE,u
                deca
                bne     ep_loop
ep_x            rts

; from the 60 Hz interrupt: count the timers of processes that run
p_tick          lda     NumTimers
                beq     pt_x
                ldu     #PROC_TAB
pt_loop         ldb     P_FLAGS,u
                bitb    #SET_FROZEN|SET_NOTIMER
                bne     pt_next
                ldx     P_COUNT,u
                leax    -1,x
                stx     P_COUNT,u
                bne     pt_next
                orb     #SET_RUNABLE    ; ran out: runnable, timer reloaded
                stb     P_FLAGS,u
                ldx     P_RELOAD,u
                stx     P_COUNT,u
pt_next         leau    P_SIZE,u
                deca
                bne     pt_loop
pt_x            rts

;----------------------------------------------------------------------
; IsMseInRegion: r2L/r2H top/bottom, r3/r4 left/right -> A = $FF if
; the pointer is inside (edges included), else 0
;----------------------------------------------------------------------
k_IsMseInRegion lda     <mouseYPos
                cmpa    <r2L
                blo     imr_no
                cmpa    <r2H
                bhi     imr_no
                ldd     <mouseXPos
                cmpd    <r3
                blo     imr_no
                cmpd    <r4
                bhi     imr_no
                lda     #$FF
                rts
imr_no          clra
                rts

;----------------------------------------------------------------------
; tm_open (0.729): the Task Manager over whatever runs (SHIFT+CLEAR+BREAK
; pressed once), from the system drive, as the deskTop's TIGER menu opens
; it (a SYSTEM accessory); not while an accessory is already open
;----------------------------------------------------------------------
tm_open         lda     da_h
                cmpa    #$FF
                bne     tmo_x
                lda     curDrive
                pshs    a
                lda     sysDrv
                lbsr    k_SetDevice
                ldx     #s_tmgr
                stx     <r6
                lbsr    k_FindFile
                bcs     tmo_r
                ldx     #dirEntryBuf
                stx     <r9
                lbsr    k_LdDeskAcc     ; (back when it closes)
tmo_r           puls    a
                lbsr    k_SetDevice
tmo_x           rts
s_tmgr          fcn     "Task Manager"
; cpu_smp (0.729, k_irq at each 60 Hz tick): D = where the CPU was
; interrupted: counted as idle (the main loop waiting), the Kernal's code,
; or a program's, for the Task Manager's CPU graph
cpu_smp         ldx     #cpu_s
                tst     ml_idle
                bne     cps_c
                leax    2,x
                cmpd    #MM_BASE
                bhs     cps_c
                leax    2,x
cps_c           inc     1,x
                bne     cps_x
                inc     ,x
cps_x           rts
ml_idle         fcb     0               ; the main loop waiting
cpu_s           fdb     0,0,0           ; CPU samples (kernal.asm's k_irq):
                                        ;   idle, Kernal, programs (the Task
                                        ;   Manager reads and clears them)
tmReq           fcb     0               ; SHIFT+CLEAR+BREAK asks for it
