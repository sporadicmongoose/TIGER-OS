; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vmupper.asm - the upper area (TIGER 0.704; docs/separate-maps.md, way B;
; 2026-11-28). Part of the VM Manager.
;
; On a MOOH or a CoCo 3 the two maps (task 0, task 1) are the same from
; $0000 to $BFFF; in task 1, $C000-$FEFF is the program's own: two VM
; pages, the "upper area" (63 pages more). Task 0 keeps the Kernal's high
; part there. The program runs in task 0 as always; its upper code runs in
; task 1, entered through the gate's ucall:
;
;       jsr     [u_call,pcr]    ; (X from UpperMap, kept by the program)
;       fdb     routine         ; in $C000-$FEFF: run in task 1
;
; and a Kernal call made from there (a JSR to the jump table) passes the
; gate: task 0 for the call, task 1 again after it. The rules (the note
; for the applications side,: what the
; Kernal is given (strings, tables, buffers, names, routines to call back)
; lies below $C000; from upper code no inline calls (the i_ calls, far
; calls by SWI3) other than UICall and IOCall (their one byte is copied);
; Kernal calls by JSR, not JMP.
;
; UpperMap (the 21st VM Manager call): A = a VM handle, B = a page: $C000-
; $DFFF of task 1 is that page, $E000-$FEFF the next (both kept in their
; blocks: VMBlock). The first call puts the gate in: 5 pool pages for its
; code, the table of the jump table's targets and its stack; the jump table
; entries ($9810 to UpperMap's) patched to JSR the gate, the IRQ and FIRQ
; vectors to its entries. -> X = the gate's ucall. Carry set, X = the
; error (no MMU: DEV_NOT_FOUND; the pages not in blocks; no pool pages).
; Called again: other pages mapped (overlays). vm_reset (EnterDeskTop)
; takes the gate out and gives its pages back.
;
; Not yet: the CoCo 3's timer sound (INIT1's TINS) while the gate runs
; (the gate writes $FF91 with the task alone).
;----------------------------------------------------------------------
UG_PG           equ     5               ; the gate's pool pages
UG_JT0          equ     GEOS_JT         ; the first entry patched ($9810)
UG_TR1          equ     MOOH_TR0+8      ; task 1's registers

vm_umap         pshs    u
                ldx     #DEV_NOT_FOUND
                tst     mmuKind         ; (a MOOH 1, a CoCo 3 2)
                lbeq    vu_err
                std     vu_hp,pcr
                lbsr    vm_block        ; the two pages' blocks
                lbcs    vu_err
                sta     vu_b6,pcr
                ldd     vu_hp,pcr
                incb
                lbsr    vm_block
                lbcs    vu_err
                sta     vu_b7,pcr
                lbsr    vu_gate         ; the gate in already?
                lbne    vu_map
                ldb     #UG_PG          ; its pages
                jsr     mm_alloc
                lbcs    vu_err
                stx     vu_g,pcr
                leau    ug_beg,pcr      ; its code and variables
                ldd     #ug_end-ug_beg
vu_cp           pshs    d
                lda     ,u+
                sta     ,x+
                puls    d
                subd    #1
                bne     vu_cp
                ldx     vu_g,pcr        ; the table: each entry's target and
                leau    ug_tab-ug_beg,x ;   kind
                ldy     #UG_JT0
vu_t            lda     ,y
                cmpa    #$7E            ; JMP
                beq     vu_tj
                cmpa    #$BD            ; JSR (the Toolkit's: tk_go)
                bne     vu_t2           ; (else a pad byte: the next)
                lda     #$80
                bra     vu_tk
vu_tj           clra
                cmpy    #UICall
                beq     vu_t1
                cmpy    #IOCall
                bne     vu_tk
vu_t1           lda     #1              ; one inline byte
vu_tk           sta     2,u
                ldd     1,y
                std     ,u
                leau    3,u
                leay    3,y
                bra     vu_tn
vu_t2           leau    1,u             ; (the table goes by the entries'
                leay    1,y             ;   addresses: two pad bytes before
vu_tn           cmpy    #ARun+3     ;   the TIGER part, $9A0E)
                blo     vu_t
                ldx     vu_g,pcr        ; the gate's stack empty
                leay    u_stk-ug_beg,x
                sty     u_sp-ug_beg,x
                clr     u_dep-ug_beg,x
                clr     u_task-ug_beg,x
                ldd     SV_IRQ+1        ; the vectors: the old ones kept
                std     u_irq-ug_beg,x
                ldd     SV_FIRQ+1
                std     u_firq-ug_beg,x
                orcc    #CC_I|CC_F      ; (no interrupt meanwhile)
                leay    ki_ent-ug_beg,x
                sty     SV_IRQ+1
                leay    kf_ent-ug_beg,x
                sty     SV_FIRQ+1
                leay    ug_ent-ug_beg,x ; the jump table: JSR the gate
                ldu     #UG_JT0
vu_p            lda     ,u
                cmpa    #$7E
                beq     vu_pp
                cmpa    #$BD
                bne     vu_pn
vu_pp           lda     #$BD
                sta     ,u
                sty     1,u
                leau    3,u
                bra     vu_pc
vu_pn           leau    1,u
vu_pc           cmpu    #ARun+3
                blo     vu_p
                andcc   #~(CC_I|CC_F)
vu_map          lbsr    vu_gate         ; task 1: the program's two blocks
                lda     vu_b6,pcr
                sta     u_b6-ug_beg,x
                sta     UG_TR1+6
                lda     vu_b7,pcr
                sta     u_b7-ug_beg,x
                sta     UG_TR1+7
                leax    uc_ent-ug_beg,x
                andcc   #~CC_C
                puls    u,pc
vu_err          orcc    #CC_C
                puls    u,pc

; vu_out (vm_reset): the gate out, its pages back; task 0
vu_out          bsr     vu_gate
                beq     vuo_x
                orcc    #CC_I|CC_F
                clr     MOOH_TASK
                ldd     u_irq-ug_beg,x  ; the vectors as they were
                std     SV_IRQ+1
                ldd     u_firq-ug_beg,x
                std     SV_FIRQ+1
                leau    ug_tab-ug_beg,x ; the jump table as it was
                ldy     #UG_JT0
vuo_l           lda     ,y
                cmpa    #$7E            ; (an entry left as it was)
                beq     vuo_n
                cmpa    #$BD
                bne     vuo_1
                ldd     1,y             ; (patched: the gate's)
                pshs    x
                subd    ,s
                puls    x
                cmpd    #ug_ent-ug_beg
                bne     vuo_n
                lda     #$7E
                tst     2,u
                bpl     vuo_o
                lda     #$BD
vuo_o           sta     ,y
                ldd     ,u
                std     1,y
vuo_n           leau    3,u
                leay    3,y
                bra     vuo_c
vuo_1           leau    1,u             ; (a pad byte)
                leay    1,y
vuo_c           cmpy    #ARun+3
                blo     vuo_l
                andcc   #~(CC_I|CC_F)
                ldb     #UG_PG
                jsr     mm_rel
vuo_x           rts

; vu_gate: X = the gate's pages (0, Z set: not in). Read from the jump
; table (EnterDeskTop's entry JSRs ug_ent, the gate's first byte), not
; kept here: the VM Manager may be read again from the disk meanwhile
vu_gate         ldx     #0
                lda     EnterDeskTop
                cmpa    #$BD
                bne     vgt_x
                ldx     EnterDeskTop+1
vgt_x           cmpx    #0
                rts

vu_g            fdb     0               ; (while UpperMap puts it in)
vu_hp           fdb     0
vu_b6           fcb     0
vu_b7           fcb     0

;----------------------------------------------------------------------
; The gate: copied into pool pages (below $C000: the same in both maps),
; position-independent, its variables within it.
;----------------------------------------------------------------------
ug_beg
; a jump table entry, patched: JSR here (S: its return, then the caller's)
ug_ent          tst     u_task,pcr
                bne     ug_1
                leas    -2,s            ; task 0: straight on, the stack as
                pshs    cc,d,x          ;   if the caller had called the
                ldd     7,s             ;   target ([cc][d][x][T][jt][R])
                subd    #UG_JT0+3
                leax    ug_tab,pcr
                leax    d,x
                ldd     ,x
                std     5,s
                tst     2,x             ; a JSR entry (tk_go reads which):
                bmi     ug_0j           ;   its return stays
                ldd     5,s             ; else in its place
                std     7,s
                puls    cc,d,x
                leas    2,s
                rts
ug_0j           puls    cc,d,x,pc
; task 1: the caller's return kept on the gate's stack, the gate's own
; given instead; task 0 for the call
ug_1            leas    -2,s
                pshs    cc,d,x,y        ; [cc][d][x][y][T][jt][R]
                ldd     9,s
                subd    #UG_JT0+3
                leax    ug_tab,pcr
                leax    d,x
                ldd     ,x
                std     7,s
                ldy     u_sp,pcr        ; R (and its kind) kept
                ldd     11,s
                std     ,y++
                lda     2,x
                anda    #1
                sta     ,y+
                sty     u_sp,pcr
                tsta
                beq     ug_p
                pshs    x               ; its inline byte: into a slot
                ldx     13,s            ;   ([byte] LBRA ug_back) of this
                lda     ,x              ;   depth, whose address the call
                ldb     u_dep,pcr       ;   is given as its return
                lslb
                lslb
                leax    u_slot,pcr
                abx
                sta     ,x
                stx     13,s
                puls    x
                bra     ug_sw
ug_p            leay    ug_back,pcr
                sty     11,s
ug_sw           inc     u_dep,pcr
                tst     2,x             ; a JSR entry: the target gets [jt]
                bmi     ug_sj
                ldd     7,s
                std     9,s
                orcc    #CC_I|CC_F      ; task 0
                clr     u_task,pcr
                clr     MOOH_TASK
                puls    cc,d,x,y
                leas    2,s
                rts
ug_sj           orcc    #CC_I|CC_F
                clr     u_task,pcr
                clr     MOOH_TASK
                puls    cc,d,x,y,pc
; back from the call (task 0): task 1, and on to the caller's return
ug_back         leas    -2,s
                pshs    cc,d,x          ; [cc][d][x][R]
                dec     u_dep,pcr
                ldx     u_sp,pcr
                leax    -3,x
                stx     u_sp,pcr
                ldd     ,x
                tst     2,x             ; (an inline byte: past it)
                beq     ugb_1
                addd    #1
ugb_1           std     5,s
                bsr     ug_t1
                puls    cc,d,x,pc
; ug_t1: task 1 (its segments 0-5 as task 0's now: the window, ...)
ug_t1           orcc    #CC_I|CC_F
                pshs    a,x
                ldx     #MOOH_TR0
ut_l            lda     ,x+
                anda    #$3F
                sta     7,x
                cmpx    #MOOH_TR0+6
                blo     ut_l
                lda     #1
                sta     u_task,pcr
                sta     MOOH_TASK
                puls    a,x,pc

; ucall: JSR, then FDB a routine in the upper area: run in task 1; back
; in the task the caller was in
uc_ent          leas    -2,s
                pshs    cc,d,x,y        ; [cc][d][x][y][T][R]
                ldx     9,s
                ldd     ,x++
                std     7,s
                ldy     u_sp,pcr
                stx     ,y++            ; R + 2, and the task it was
                lda     u_task,pcr
                ora     #$80
                sta     ,y+
                sty     u_sp,pcr
                inc     u_dep,pcr
                leax    uc_back,pcr
                stx     9,s
                bsr     ug_t1
                puls    cc,d,x,y,pc
uc_back         leas    -2,s
                pshs    cc,d,x
                dec     u_dep,pcr
                ldx     u_sp,pcr
                leax    -3,x
                stx     u_sp,pcr
                ldd     ,x
                std     5,s
                lda     2,x
                anda    #1
                bne     ucb_1
                orcc    #CC_I|CC_F      ; (it was task 0)
                clr     u_task,pcr
                clr     MOOH_TASK
ucb_1           puls    cc,d,x,pc

; the IRQ: in task 1, task 0 for the Kernal's handler, which returns
; (RTI) to ki_back through a frame made here, and the first frame's RTI
ki_ent          tst     u_task,pcr
                bne     ki_1
                jmp     [u_irq,pcr]
ki_1            clr     u_task,pcr
                clr     MOOH_TASK
                leax    ki_back,pcr     ; (its registers: what the first
                pshs    x               ;   frame holds is put back)
                pshs    u,y,x,dp,b,a
                tfr     cc,a
                ora     #CC_E
                pshs    a
                jmp     [u_irq,pcr]
ki_back         lbsr    ug_t1
                rti
; the FIRQ: the same with a short frame (no register changed)
kf_ent          tst     u_task,pcr
                bne     kf_1
                jmp     [u_firq,pcr]
kf_1            leas    -2,s
                pshs    cc
                pshs    x
                leax    kf_back,pcr
                stx     3,s
                clr     u_task,pcr
                clr     MOOH_TASK
                puls    x
                jmp     [u_firq,pcr]
kf_back         pshs    a,x
                lbsr    ug_t1
                puls    a,x
                rti

u_task          fcb     0               ; the task running: 0, 1
u_b6            fcb     0               ; task 1's upper blocks
u_b7            fcb     0
u_irq           fdb     0               ; the vectors' handlers before
u_firq          fdb     0
u_sp            fdb     0               ; (set at the first use)
u_dep           fcb     0               ; frames on the gate's stack
u_stk           zmb     3*9             ; the gate's stack: return, kind
u_slot          fcb     0               ; the inline bytes' slots
                lbra    ug_back
                fcb     0
                lbra    ug_back
                fcb     0
                lbra    ug_back
                fcb     0
                lbra    ug_back
                fcb     0
                lbra    ug_back
                fcb     0
                lbra    ug_back
                fcb     0
                lbra    ug_back
                fcb     0
                lbra    ug_back
ug_tab          equ     *               ; (3 bytes an entry, at its
                                        ;   address less $9810: target, kind)
ug_end          equ     *
