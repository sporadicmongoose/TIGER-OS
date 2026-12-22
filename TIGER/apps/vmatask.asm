; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vmatask.asm - A programs, a map of their own: stage 1 (TIGER 0.706;
; docs/separate-maps.md section 9; 2026-11-28).
; Part of the VM Manager.
;
; On a MOOH or a CoCo 3, an A program runs in task 1 with only segment 0
; ($0000-$1FFF: the direct page and r0-r15, the stack, the vectors, the
; screen) shared with the system; $2000-$FEFF (56K) is its own, seven 8K
; blocks. The Kernal is not in its map at all, so it calls the Kernal as
; OS-9 programs do, by SWI2 and the call after it:
;
;       swi2
;       fdb     FillRam         ; the jump table entry's address: the call
;
; (fdb 0: the program ends; D is handed back). The SWI2 vector (and the
; IRQ's) go to stubs in A_STUB ($0270-$027F, the same in every map), which
; switch to task 0 and jump to the dispatcher here (copied into pool
; pages). The dispatcher reads the call from the program's memory (its
; blocks through the paging window), finds it in a table that says which
; of its registers are pointers and to what (a string, a fixed size, a
; count in an r register), copies what they point at into its own buffers
; and back, makes the call with the program's registers, and returns its
; results (CC, A, B, X, Y) to the program, in task 1 again. Pointers below
; $2000 (the direct page, the screen) are used as they are. A call not in
; the table is refused (carry set, X = $FF). An IRQ in task 1 is handled
; in task 0 and returns to the program; FIRQs are held while it runs.
;
; ATask (the VM Manager's 22nd call): B = 0: set the map (X = seven block
;   numbers for $2000-$FFFF, as VMBlock gives them), the stubs and the
;   dispatcher in (8 pool pages); B = 1: run (X = the entry, in task 1):
;   returns when the program ends, D its D; B = 2: out (also at
;   EnterDeskTop, vm_reset). Carry set, X = the error.
; Stage 2 is the loader (LdApplic for A programs); stage 3 the callbacks
; and the Kernal's variables.
;----------------------------------------------------------------------
AT_PG           equ     8               ; the dispatcher's pool pages
AT_B0           equ     $400            ; its buffers: 2 x 512
AT_B1           equ     $600
AT_BN           equ     512
AS_SWI          equ     A_STUB          ; clr task / jmp disp
AS_IRQ          equ     A_STUB+6        ; clr task / jmp irqh
AS_BACK         equ     A_STUB+12       ; sta task (A = 1) / rti
AT_TR1          equ     MOOH_TR0+8      ; task 1's registers

vm_atask        tstb
                beq     va_set
                decb
                lbeq    va_run
                decb
                lbeq    va_out
                ldx     #DEV_NOT_FOUND
                orcc    #CC_C
                rts

; 0: the map, the stubs, the dispatcher
va_set          stx     va_x,pcr
                ldx     #DEV_NOT_FOUND
                tst     mmuKind
                lbeq    va_e
                lbsr    va_dsp          ; in already: the map only
                bne     va_map
                ldb     #AT_PG
                jsr     mm_alloc
                lbcs    va_e
                stx     va_g,pcr
                leau    at_beg,pcr      ; its code and variables
                ldd     #at_end-at_beg
va_cp           pshs    d
                lda     ,u+
                sta     ,x+
                puls    d
                subd    #1
                bne     va_cp
                ldx     va_g,pcr
                orcc    #CC_I|CC_F
                ldd     SV_SWI2+1       ; the vectors' handlers kept
                std     a_oswi-at_beg,x
                ldd     SV_IRQ+1
                std     a_oirq-at_beg,x
                clr     a_in1-at_beg,x
                ldu     #A_STUB         ; the stubs: clr task / jmp disp,
                lda     #$7F            ;   clr task / jmp irqh, sta task /
                sta     ,u              ;   rti
                sta     6,u
                ldd     #MOOH_TASK
                std     1,u
                std     7,u
                std     13,u
                lda     #$7E
                sta     3,u
                sta     9,u
                leay    disp-at_beg,x
                sty     4,u
                leay    irqh-at_beg,x
                sty     10,u
                lda     #$B7
                sta     12,u
                lda     #$3B
                sta     15,u
                ldd     #AS_SWI
                std     SV_SWI2+1
                ldd     #AS_IRQ
                std     SV_IRQ+1
                andcc   #~(CC_I|CC_F)
va_map          ldx     va_x,pcr        ; task 1: segment 0 as task 0's,
                ldy     #AT_TR1         ;   then the program's seven
                lda     MOOH_TR0
                anda    #$3F
                sta     ,y+
                ldb     #7
va_m            lda     ,x+
                sta     ,y+
                decb
                bne     va_m
                lbsr    va_dsp          ; (the blocks for the dispatcher's
                ldx     va_x,pcr        ;   copies)
                leay    a_blk-at_beg,u
                ldb     #7
va_m2           lda     ,x+
                sta     ,y+
                decb
                bne     va_m2
                andcc   #~CC_C
                rts
va_e            orcc    #CC_C
                rts

; va_dsp: U = the dispatcher's pages (Z set: not in). Found from the SWI2
; vector and the stub's jmp (the VM Manager may be read again meanwhile)
va_dsp          ldu     #0
                ldd     SV_SWI2+1
                cmpd    #AS_SWI
                bne     vd_x
                ldd     A_STUB+4        ; disp
                subd    #disp-at_beg
                tfr     d,u
vd_x            cmpu    #0
                rts

; 1: run the program at X in task 1, until it ends
va_run          pshs    cc,dp,y,u
                stx     va_x,pcr
                lbsr    va_dsp
                bne     vr_go
                puls    cc,dp,y,u
                ldx     #DEV_NOT_FOUND
                orcc    #CC_C
                rts
vr_go           orcc    #CC_I|CC_F
                sts     a_sp-at_beg,u   ; (ad_exit comes back here)
                leay    vr_back,pcr     ; (back into this, the VM Manager:
                sty     a_ret-at_beg,u  ;   the window as it is now)
                ldx     va_x,pcr        ; the entry frame: PC, U Y X DP B A,
                pshs    x               ;   CC (E; FIRQ held)
                ldd     #0
                pshs    d
                pshs    d
                pshs    d
                pshs    a               ; DP
                pshs    d               ; B A
                lda     #CC_E|CC_F
                pshs    a
                lda     #1
                sta     a_in1-at_beg,u
                jmp     AS_BACK         ; sta task / rti: into the program
vr_back         puls    cc,dp,y,u       ; (D: its D)
                andcc   #~CC_C
                rts

; 2: out: the vectors back, the pages freed
va_out          lbsr    va_dsp
                beq     vo_x
                orcc    #CC_I|CC_F
                clr     MOOH_TASK
                ldd     a_oswi-at_beg,u
                std     SV_SWI2+1
                ldd     a_oirq-at_beg,u
                std     SV_IRQ+1
                andcc   #~(CC_I|CC_F)
                tfr     u,x
                ldb     #AT_PG
                jsr     mm_rel
vo_x            andcc   #~CC_C
                rts

va_x            fdb     0
va_g            fdb     0

;----------------------------------------------------------------------
; The dispatcher: copied into pool pages (task 0), position-independent.
;----------------------------------------------------------------------
at_beg
; SWI2 from task 1 (the stub has switched): S = its frame (E: CC A B DP X
; Y U PC at 0 1 2 3 4 6 8 10)
disp            clr     a_in1,pcr
                sts     a_fr,pcr
                ldd     10,s            ; the call: two bytes at the PC
                std     a_t1,pcr
                addd    #2
                std     10,s
                leax    a_cw,pcr
                stx     a_t0,pcr
                ldd     #2
                std     a_n,pcr
                clr     a_dir,pcr
                lbsr    t1_cp
                ldd     a_cw,pcr
                lbeq    ad_exit
                leau    a_desc,pcr      ; in the table?
ad_f            ldd     ,u
                beq     ad_no
                cmpd    a_cw,pcr
                beq     ad_got
                lda     2,u
                ldb     #3
                mul
                addd    #3
                leau    d,u
                bra     ad_f
ad_no           ldx     #$FF            ; not a call an A program may make
                stx     4,s
                lda     ,s
                ora     #CC_C
                sta     ,s
                lbra    ad_ret
ad_got          ldd     ,u
                std     a_tgt,pcr
                lda     2,u
                sta     a_np,pcr
                leau    3,u
                stu     a_pp,pcr
                clr     a_i,pcr         ; its pointers: into the buffers
ad_pl           lda     a_i,pcr
                cmpa    a_np,pcr
                lbhs    ad_call
                lbsr    ad_pre
                lbcs    ad_ret          ; (too long: carry, X set)
                inc     a_i,pcr
                bra     ad_pl
ad_call         ldx     4,s             ; the program's registers
                ldy     6,s
                ldu     8,s
                lda     ,s
                anda    #~(CC_I|CC_F)   ; (interrupts on for the call)
                pshs    a
                ldd     2,s
                puls    cc
                jsr     [a_tgt,pcr]
                pshs    cc,a,b,x,y      ; the results into its frame
                lda     ,s
                ora     #CC_E
                sta     7,s
                ldd     1,s
                std     8,s
                ldd     3,s
                std     11,s
                ldd     5,s
                std     13,s
                leas    7,s
                clr     a_i,pcr         ; its pointers: back, out
ad_ql           lda     a_i,pcr
                cmpa    a_np,pcr
                bhs     ad_ret
                lbsr    ad_post
                inc     a_i,pcr
                bra     ad_ql
ad_ret          orcc    #CC_I|CC_F      ; into the program again
                lda     #1
                sta     a_in1,pcr
                jmp     AS_BACK
; fdb 0: the program ends (D: its D); back to ATask's caller, task 0
ad_exit         ldd     1,s
                lds     a_sp,pcr
                jmp     [a_ret,pcr]

; ad_pre: pointer a_i (its 3 bytes at a_pp + 3 x a_i: where, kind, aux):
; what it points at into buffer a_i, the pointer changed to the buffer.
; Carry set (X in the frame: INSUFF_SPACE) if more than 512 bytes
ad_pre          lbsr    ad_slot         ; Y: its slot, X: the word's place
                ldd     ,x
                std     ,y              ; (the program's pointer)
                clr     2,y             ; (none copied yet: 0 bytes)
                clr     3,y
                cmpd    #$2000          ; shared memory: as it is
                blo     ap_x
                ldu     a_pp,pcr
                lda     a_i,pcr
                ldb     #3
                mul
                leau    d,u             ; U: where, kind, aux
                ldb     1,u
                bitb    #$80            ; a count in an r register
                beq     ap_fix
                ldb     2,u
                clra
                tfr     d,x
                ldd     ,x
                bra     ap_n
ap_fix          bitb    #$04            ; a string: 256 (to $FF00 at most)
                beq     ap_f2
                ldd     #$FF00
                subd    ,y
                cmpd    #256
                bls     ap_n
                ldd     #256
                bra     ap_n
ap_f2           clra
                ldb     2,u             ; a fixed size (0: 256)
                bne     ap_n
                inca
ap_n            cmpd    #AT_BN
                bls     ap_ok
                ldx     a_fr,pcr        ; too long
                ldd     #INSUFF_SPACE
                std     4,x
                lda     ,x
                ora     #CC_C
                sta     ,x
                orcc    #CC_C
                rts
ap_ok           std     2,y             ; its size
                lbsr    ad_buf          ; D: buffer a_i
                std     4,y
                lbsr    ad_slot         ; the pointer: the buffer
                ldd     4,y
                std     ,x
                lda     1,u             ; in: copied there
                bita    #$01
                beq     ap_x
                ldd     ,y
                std     a_t1,pcr
                ldd     4,y
                std     a_t0,pcr
                ldd     2,y
                std     a_n,pcr
                clr     a_dir,pcr
                lbsr    t1_cp
ap_x            andcc   #~CC_C
                rts

; ad_post: pointer a_i after the call: out (copied back), and the pointer
; (and X, Y) put back where they point into the buffer
ad_post         lbsr    ad_slot
                ldd     2,y             ; (nothing copied: nothing to do)
                beq     aq_x
                ldu     a_pp,pcr
                lda     a_i,pcr
                ldb     #3
                mul
                leau    d,u
                lda     1,u
                bita    #$02
                beq     aq_t
                ldd     ,y
                std     a_t1,pcr
                ldd     4,y
                std     a_t0,pcr
                ldd     2,y
                std     a_n,pcr
                lda     #1
                sta     a_dir,pcr
                lbsr    t1_cp
aq_t            lbsr    ad_slot         ; the word, and the frame's X and Y
                bsr     aq_one
                ldx     a_fr,pcr
                leax    4,x
                bsr     aq_one
                leax    2,x
                bsr     aq_one
aq_x            rts
aq_one          ldd     ,x              ; in [buffer, buffer + size]: back
                subd    4,y             ;   to the program's address
                blo     aqo_x
                cmpd    2,y
                bhi     aqo_x
                addd    ,y
                std     ,x
aqo_x           rts

; ad_slot: Y = pointer a_i's slot (6 bytes: its value, size, buffer), X =
; the place of the word it is in (the frame's X/Y/U, or an r register)
ad_slot         lda     a_i,pcr
                ldb     #6
                mul
                leay    a_slot,pcr
                leay    d,y
                ldu     a_pp,pcr
                lda     a_i,pcr
                ldb     #3
                mul
                leau    d,u
                ldb     ,u
                bmi     as_dp
                lslb                    ; X Y U: the frame's 4 6 8
                addb    #4
                ldx     a_fr,pcr
                abx
                rts
as_dp           andb    #$7F            ; an r register: its direct page
                clra                    ;   address
                tfr     d,x
                rts
; ad_buf: D = buffer a_i's address
ad_buf          leax    at_beg,pcr
                tfr     x,d
                tst     a_i,pcr
                bne     ab_1
                addd    #AT_B0
                rts
ab_1            addd    #AT_B1
                rts

; t1_cp: a_n bytes between the program's a_t1 and the system's a_t0
; (a_dir 0: from the program, 1: to it), through the paging window
t1_cp           pshs    cc
                orcc    #CC_I|CC_F
tc_l            ldd     a_n,pcr
                beq     tc_x
                ldd     a_t1,pcr
                cmpa    #$20            ; segment 0: the same memory
                blo     tc_d
                pshs    a
                lsra
                lsra
                lsra
                lsra
                lsra
                deca
                leax    a_blk,pcr
                lda     a,x
                sta     WIN_TR
                puls    a
                anda    #$1F
                ora     #WIN_ADDR/256   ; (2026-12-22: "/256": lwtools 4.24 takes it, not ">>")
tc_d            tfr     d,x
                ldy     a_t0,pcr
                tst     a_dir,pcr
                bne     tc_w
                lda     ,x
                sta     ,y
                bra     tc_n
tc_w            lda     ,y
                sta     ,x
tc_n            ldd     a_t1,pcr
                addd    #1
                std     a_t1,pcr
                ldd     a_t0,pcr
                addd    #1
                std     a_t0,pcr
                ldd     a_n,pcr
                subd    #1
                std     a_n,pcr
                bra     tc_l
tc_x            lda     win3            ; the window as it was
                sta     WIN_TR
                puls    cc,pc

; the IRQ (every IRQ while the stubs are in comes here, task 0 now): in
; the program (task 1, its code at $2000 or above) the Kernal's handler
; runs and returns (RTI) to ih_back through a frame made here, which goes
; back to the program; else the handler as before
irqh            tst     a_in1,pcr
                beq     ih_old
                ldd     10,s            ; (interrupted in the stubs, below
                cmpd    #$2000          ;   $2000: they run alike in either
                blo     ih_old          ;   map)
                leax    disp,pcr        ; (0.711) or on disp's first
                cmpx    10,s            ;   instruction: the stub has
                beq     ih_old          ;   switched to task 0 already, and
                clr     a_in1,pcr       ;   a_in1 is not cleared yet
                leax    ih_back,pcr
                pshs    x
                pshs    u,y,x,dp,b,a
                tfr     cc,a
                ora     #CC_E
                pshs    a
ih_old          jmp     [a_oirq,pcr]
ih_back         lda     #1              ; (the frame's registers: what the
                sta     a_in1,pcr       ;   first frame holds is put back)
                jmp     AS_BACK

a_in1           fcb     0               ; the program (task 1) is running
a_sp            fdb     0               ; ATask's stack, its return
a_ret           fdb     0
a_fr            fdb     0               ; the call's frame
a_oswi          fdb     0               ; the vectors' handlers before
a_oirq          fdb     0
a_blk           zmb     7               ; the program's blocks
a_cw            fdb     0               ; the call
a_tgt           fdb     0
a_np            fcb     0               ; its pointers: how many, their
a_pp            fdb     0               ;   descriptions, which
a_i             fcb     0
a_slot          zmb     12              ; per pointer: value, size, buffer
a_t1            fdb     0               ; t1_cp's
a_t0            fdb     0
a_n             fdb     0
a_dir           fcb     0

; The calls an A program may make (stage 1): the entry's address, how
; many pointers, then each: where (0 X, 1 Y, 2 U, $80 + an r register's
; address), kind (1 in, 2 out, 3 both; 4: a string; $80: its size in the
; r register at aux, else aux bytes, 0 = 256), aux
K_IN            equ     $01
K_OUT           equ     $02
K_STR           equ     $05
K_CNT           equ     $80
a_desc          fdb     FillRam         ; r0 bytes at r1
                fcb     1,$80+r1,K_OUT+K_CNT,r0
                fdb     ClearRam
                fcb     1,$80+r1,K_OUT+K_CNT,r0
                fdb     MoveData        ; r2 bytes from r0 to r1
                fcb     2,$80+r0,K_IN+K_CNT,r2,$80+r1,K_OUT+K_CNT,r2
                fdb     PutString       ; r0: a string
                fcb     1,$80+r0,K_STR,0
                fdb     FindFile        ; r6: a name
                fcb     1,$80+r6,K_STR,0
                fdb     ReadLSN         ; X: 256 bytes
                fcb     1,0,K_OUT,0
                fdb     WriteLSN
                fcb     1,0,K_IN,0
                fdb     Rectangle       ; no pointers
                fcb     0
                fdb     FrameRectangle
                fcb     0
                fdb     InvertRectangle
                fcb     0
                fdb     SetPattern
                fcb     0
                fdb     HorizontalLine
                fcb     0
                fdb     VerticalLine
                fcb     0
                fdb     PutChar
                fcb     0
                fdb     PutDecimal
                fcb     0
                fdb     UseSystemFont
                fcb     0
                fdb     GetRandom
                fcb     0
                fdb     SetDevice
                fcb     0
                fdb     OpenDisk
                fcb     0
                fdb     0
at_end
