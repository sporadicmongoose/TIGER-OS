; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; ctxsw.inc - Scheduler 3's: a task's record, and preemption by the
; frame's IRQ (2026-12-27; the Color Computer 3). Nothing of it is in the
; Kernal. The Color Computer 2's Scheduler is drivers/sched.asm.
;
; The clock is the 50/60 Hz frame IRQ. While the main loop's pass runs the
; tasks, s3_irq stands in front of the IRQ's handler (SV_IRQ):
; - The handler there was (GIME Desk's, the Kernal's) runs first, all of
;   it, on the main loop's stack below sc_msp: a task's own stack holds
;   only the 12 bytes the processor puts there. It returns to s3_post.
; - s3_post: when the tick has gone on (the frame is over), a preemptible
;   task goes back to the main loop: the program and the GUI have the
;   start of each frame, the tasks the rest of it.
; - Never inside the Kernal, which can't be entered twice. s3_find looks
;   on the task's stack for the outermost return into its own code that a
;   jump-table call will take. One found: the task is in that call (or in
;   its own routine called back from it, or in an interrupt): the return
;   is replaced by s3_ret's (the trap), and the task goes when the call
;   returns. None found: it goes at once if its PC is in its own code;
;   otherwise the next frame looks again.
; - Its own code running and nothing of another's deeper on the stack: not
;   called back, whatever old return lies there (s3_deep).
; - What s3_find takes for such a return may be an old one in a routine's
;   unused stack space. A trap that has not been taken in CX_AGE frames
;   is put back as it was and the next one inwards is tried, round again.
;   A task is never forced out while one is found.
; - Calls with bytes after the JSR: UICall, IOCall, MACall, TTYCall put their
;   return past the byte before they work, and only that is trapped; the
;   i_ calls never are.
; - A task's code may be in 24-bit memory (2026-12-28; docs/virtual-
;   memory.md, "Programs in banks"): each task has its own running piece
;   (fc_cur, fc_base) beside its window. While one runs, its own code is
;   its resident part and that piece, seen in the window: s3_find maps it
;   to look at what stands before a return. Another piece of it may have
;   made a call that is not seen so, so a return into other code above the
;   one found, or anywhere when none is, means: not now. The Far Calls
;   module and the VM Manager are other code, as the Kernal is.
; - Not while the disk driver waits for a byte (dk_live): only the
;   Kernal's shortest path then.
;
; Needs from the module: sc_cur, sc_msp, sc_t0, sc_sw, SC_STK; k_ticks;
; dk_live. A 6309 stays in emulation mode (12-byte IRQ frames).
;----------------------------------------------------------------------
TR_STATE        equ     0               ; 0 free, 1 ready, 2 asleep
TR_LEVEL        equ     1
TR_NAME         equ     2
TR_CPU          equ     4               ; the ticks it ran
TR_WAKE         equ     6
TR_SP           equ     8
TR_REGS         equ     10              ; its r0-r15
TR_WIN          equ     42              ; its paging window's block
                                        ; (from here: this machine's own)
TR_FLG          equ     43              ; bit 0 preemptible
TR_NPRE         equ     44              ; times preempted (stops at 255)
TR_TOP          equ     45              ; its stack's top
TR_LO           equ     47              ; its code: the module its entry is in
TR_HI           equ     49
TR_RET          equ     51              ; the return a trap took (0: none)
TR_PTR          equ     53              ;   where it was
TR_AGE          equ     55              ;   the frames it has waited
TR_SKP          equ     56              ;   returns to pass over (s3_find)
TR_W            equ     57              ; its W, on a 6309
TR_FCC          equ     59              ; its fc_cur, fc_base
TR_SIZE         equ     62
TF_PRE          equ     1
CX_AGE          equ     8

; the frame IRQ's: S = the processor's 12 bytes on whatever stack it was
s3_irq          tst     >dk_live
                bne     s3i_x
                ldu     sc_cur,pcr      ; a task running, on its own stack?
                beq     s3i_x           ;   (not after the Kernal has put S
                sts     s3_isp,pcr      ;   back: a program ended in a task)
                ldd     TR_TOP,u
                subd    s3_isp,pcr
                bcs     s3i_x
                cmpd    #SC_STK
                bhi     s3i_x
                lda     ,s              ; its CC, IRQs held
                ora     #CC_E|CC_I
                lds     sc_msp,pcr
                leax    s3_post,pcr     ; as if s3_post had been interrupted
                pshs    x
                leas    -9,s
                pshs    a
                clr     3,s             ; (DP)
s3i_x           jmp     [s3_oirq,pcr]

; the handler's RTI comes here, IRQs held, on the main loop's stack
s3_post         ldd     <k_ticks        ; the frame over? (another IRQ: no)
                cmpd    sc_t0,pcr
                beq     s3p_x
                ldu     sc_cur,pcr
                lda     TR_FLG,u
                bita    #TF_PRE
                beq     s3p_x
                ldd     TR_RET,u        ; a trap already set
                bne     s3p_t
                lbsr    s3_piece        ; (its piece in the window to look at)
                bsr     s3_find
                pshs    cc
                lda     s3_bk,pcr       ; (the window as it was)
                bmi     s3p_w
                lda     s3_win,pcr
                sta     win3
                sta     WIN_TR
s3p_w           puls    cc
                bcc     s3p_x
                bne     s3p_x           ; (one passed over: never forced)
                ldx     s3_isp,pcr      ; not in a call: its own code?
                ldy     10,x
                lbsr    s3_pc
                bcs     s3p_x
                lds     s3_isp,pcr      ; it goes: its frame is where it is
                lbra    s3_out
s3p_x           lds     s3_isp,pcr
                rti
s3p_t           inc     TR_AGE,u        ; not taken for long: put back, and the
                lda     TR_AGE,u        ;   next one tried next time (not while
                cmpa    #CX_AGE         ;   it is just being taken)
                blo     s3p_x
                ldx     s3_isp,pcr
                ldd     10,x
                leay    s3_ret,pcr
                pshs    y
                subd    ,s++
                cmpd    #s3_rete-s3_ret
                blo     s3p_x
                ldx     TR_PTR,u
                cmpy    ,x
                bne     s3p_n
                ldd     TR_RET,u
                std     ,x
                tst     fc_cur          ; (in a piece: the same one again)
                bpl     s3p_n
                inc     TR_SKP,u
s3p_n           clra
                clrb
                std     TR_RET,u
                bra     s3p_x

; s3_find: U = the task, its S in s3_isp: the outermost return into its own
; code (TR_LO..TR_HI) that comes just after a jump-table JSR, TR_SKP of them
; passed over. Found: the trap set, carry clear. None: carry set, Z set if
; none was passed over either (else TR_SKP starts again)
s3_find         lda     TR_SKP,u
                sta     s3_k,pcr
                ldx     s3_isp,pcr
                leax    12,x            ; (above the frame)
                pshs    x
                ldx     TR_TOP,u
                leax    -1,x
s3f_l           leax    -1,x
                cmpx    ,s
                blo     s3f_n
                ldy     ,x
                lbsr    s3_own
                bcc     s3f_o
                lda     s3_bk,pcr       ; (a piece running, and a return into
                bmi     s3f_l           ;   other code above any of its own)
                bsr     s3_call
                bcs     s3f_l
                puls    x
                lda     #1
                orcc    #CC_C
                rts
s3f_o           lbsr    s3_jt
                bcs     s3f_l
                bsr     s3_deep         ; (its own code running: called back?)
                bcs     s3f_l
                tst     s3_k,pcr
                beq     s3f_y
                dec     s3_k,pcr
                bra     s3f_l
s3f_y           puls    d
                sty     TR_RET,u
                stx     TR_PTR,u
                clr     TR_AGE,u
                leay    s3_ret,pcr
                sty     ,x
                andcc   #~CC_C
                rts
s3f_n           puls    x
                lda     TR_SKP,u
                clr     TR_SKP,u
                tsta
                orcc    #CC_C
                rts
; s3_deep: X = where such a return is: carry clear if it can be a call's
; still going on: the PC is not in the task's own code, or it is (called
; back) and deeper on the stack there is a return into code not its own.
; Else it is an old one, left in the task's own stack space (X, Y, U kept)
s3_deep         pshs    x,y
                ldx     s3_isp,pcr
                ldy     10,x
                lbsr    s3_pc
                bcs     s3e_y
                leax    12,x
s3e_l           cmpx    ,s
                bhs     s3e_n
                ldy     ,x+             ; (each byte)
                lbsr    s3_own          ; (its own: no)
                bcc     s3e_l
                bsr     s3_call
                bcs     s3e_l
s3e_y           andcc   #~CC_C
                puls    x,y,pc
s3e_n           orcc    #CC_C
                puls    x,y,pc
; s3_call: Y = a word: carry clear if it can be a return into code: it
; stands after a call (X, Y, U kept)
s3_call         cmpy    #$2000
                blo     s3c_n
                cmpy    #$4000          ; (a library's, its window perhaps not
                blo     s3c_y           ;   mapped now: taken as one)
                cmpy    #$FE00
                bhs     s3c_n
                lda     -2,y            ; after JSR n,r; JSR <n; BSR?
                anda    #$CF
                cmpa    #$8D
                beq     s3c_y
                lda     -3,y            ; JSR n; JSR n,r; LBSR?
                cmpa    #$BD
                beq     s3c_y
                cmpa    #$AD
                beq     s3c_y
                cmpa    #$17
                beq     s3c_y
                lda     -4,y
                cmpa    #$AD
                bne     s3c_n
s3c_y           andcc   #~CC_C
                rts
s3c_n           orcc    #CC_C
                rts
; s3_own: Y = an address: carry clear if in the task's own code: its
; resident part, or the piece it runs. s3_pc: the same for its PC: the
; piece only if the window was showing it (a library's, else)
s3_pc           cmpy    #WIN_ADDR+$2000
                bhs     s3_own
                lda     s3_win,pcr
                cmpa    s3_bk,pcr
                bne     s3w_r
s3_own          lda     s3_bk,pcr
                bmi     s3w_r
                cmpy    #WIN_ADDR+$2000
                bhs     s3w_r
                cmpy    #WIN_ADDR
                blo     s3w_n
s3w_y           andcc   #~CC_C
                rts
s3w_r           cmpy    TR_LO,u
                blo     s3w_n
                cmpy    TR_HI,u
                blo     s3w_y
s3w_n           orcc    #CC_C
                rts
; s3_piece: s3_win = the window as it is; s3_bk = the block of the piece
; that runs, and it in the window (win3 first: GIME Sound's FIRQ puts win3
; back), or $FF: none runs, or it is not in a block
s3_piece        lda     win3
                sta     s3_win,pcr
                lda     #$FF
                sta     s3_bk,pcr
                ldb     fc_cur
                bmi     s3b_x
                ldx     #VM_PT          ; (as apps/farcall.asm, block)
                abx
                abx
                ldd     ,x
                anda    #VP_USED|VP_RAM|VP_SWAP|VP_HI
                cmpa    #VP_USED|VP_SWAP
                bne     s3b_x
                cmpb    moohN
                bhs     s3b_x
                addb    moohB0
                stb     s3_bk,pcr
                stb     win3
                stb     WIN_TR
s3b_x           rts
; s3_jt: Y = a return: carry clear if it comes after a JSR into the jump
; table that has read all it reads after the JSR (X, Y, U kept)
s3_jt           lda     -3,y
                cmpa    #$BD
                bne     s3j_i
                ldd     -2,y
                cmpd    #JT_LO
                blo     s3j_i
                cmpd    #JT_HI
                bhi     s3j_i
                cmpd    #JT_ILO         ; i_Rectangle .. i_MoveData
                blo     s3j_1
                cmpd    #JT_IHI
                bls     s3j_n
s3j_1           cmpd    #JT_IMP         ; i_ImprintRectangle
                beq     s3j_n
                bsr     s3_inl
                beq     s3j_n
                andcc   #~CC_C
                rts
s3j_i           lda     -4,y            ; one of the four, past its byte
                cmpa    #$BD
                bne     s3j_n
                ldd     -3,y
                bsr     s3_inl
                bne     s3j_n
                andcc   #~CC_C
                rts
s3j_n           orcc    #CC_C
                rts
s3_inl          cmpd    #JT_UIC
                beq     s3l_x
                cmpd    #JT_IOC
                beq     s3l_x
                cmpd    #JT_MAC
                beq     s3l_x
                cmpd    #JT_TTY
s3l_x           rts

; s3_ret: a trapped call returns here, in the task, every register and CC
; as the call left them
s3_ret          leas    -2,s            ; (room for the PC; LEAS keeps CC)
                pshs    u,y,x,dp,b,a,cc
                orcc    #CC_I
                ldu     sc_cur,pcr
                ldd     TR_RET,u
                std     10,s
s3_rete         clra
                clrb
                std     TR_RET,u
; s3_out: S = the task's whole frame, IRQs held: out, the frame over
s3_out          clr     TR_SKP,u
                inc     s3_over,pcr
                lda     TR_NPRE,u
                inca
                beq     s3o_s
                sta     TR_NPRE,u
s3o_s           lbra    sc_sw
s3_oirq         fdb     0               ; the IRQ's handler before the pass
s3_isp          fdb     0               ; the interrupted task's S
s3_over         fcb     0               ; 1: a task was stopped by the frame
s3_k            fcb     0
s3_win          fcb     0               ; the window the task was stopped with
s3_bk           fcb     0               ; the block of the piece it runs ($FF)
VP_USED         equ     $80             ; (apps/vmcommon.inc)
VP_RAM          equ     $40
VP_SWAP         equ     $20
VP_HI           equ     $03
