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
; back screen and came back when the box closed: the user, 2026-11-01).
ml_call         cmpx    #0
                beq     mlc_x
                tst     db_on
                beq     mlc_j
                lda     ov_on
                pshs    a
                clr     ov_on
                jsr     ,x
                puls    a
                sta     ov_on
mlc_x           rts
mlc_j           jmp     ,x

k_MainLoop
ml_loop         lbsr    m_release       ; (pointer bookkeeping)
                lda     <pressFlag      ; mouse button changed?
                bita    #MOUSE_BIT
                beq     ml_key
                anda    #~MOUSE_BIT
                sta     <pressFlag
                tst     mn_kbd          ; the mouse takes the menus back
                beq     ml_m1
                lda     #$80+KEY_STOP
                lbsr    mn_key
ml_m1           ldx     mouseVector
                bsr     ml_call
ml_key          lbsr    mn_fault        ; pointer left a submenu?
                lbsr    kb_get          ; a key?
                beq     ml_proc
                sta     keyData
                lbsr    mn_key          ; CLEAR+0: the menus from the keys
                bcs     ml_proc
                ldx     keyVector
                bsr     ml_call
ml_proc         lbsr    k_ExecuteProcesses
                lbsr    sl_run          ; sleepers whose time is up
                lbsr    pr_tick         ; blink the text prompt
                ldx     appMain
                bsr     ml_call
                bra     ml_loop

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
                bra     ml_call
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
