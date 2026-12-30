; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; farcall.asm - "Far Calls" (2026-12-27; out of the Kernal): code kept in a
; VM handle's pages (vmCode), each page a segment of position-independent
; code (docs/virtual-memory.md).
;
;       swi3
;       fcb     segment         ; a page of vmCode
;       fdb     offset          ; the routine, from the segment's start
;
; The first far call loads this module (kernal/modstub.asm fc_swi3), which
; then takes the SWI3 vector itself, until EnterDeskTop lets it go.
;
; The segment is mapped (read first if it is out), the routine runs with the
; registers as the caller left them, and its RTS comes back through fc_ret.
; The rule for a segment that waits for a call to return:
;   IT COMES BACK AT THE ADDRESS IT LEFT.
; So any address in it stays right: the return of the far call, those of its
; own BSRs, and one the Kernal holds while it calls the program back. Its
; frame is its "home" until its first call has returned (fc_cnt counts them,
; vmcommon.inc). When there is no memory for another frame a segment goes in
; the home used longest ago; one frame is enough. Data may borrow a waiting
; segment's frame too (vmmgr.asm vf_lend), and must have let it go (VMUnmap)
; when that segment goes on.
;   On a MOOH or Color Computer 3 a page in a block is shown in the paging
; window instead: always the same address, no frame and no home.
;
; (2026-12-28) Background tasks wait in segments too, and the program and
; several tasks may wait in one: fc_ctx says who runs (a bit: the program $80,
; a task one of $40-$08; the Scheduler sets it, drivers/sched.asm), and a
; segment's entry in FC_WT keeps, beside its home, the bits of those that wait
; in it. Its home is given up when the last of them has returned.
;
; Two programs can have code in banks: the application and a desk accessory
; over it (`which`). Inside, a segment is its page's number in the VM
; Manager's table (fc_cur too), so the two never mix.
;
; A callee that cannot be mapped: the call is skipped, carry set, X the
; error. A caller that cannot come back (its disk gone and refused, or data
; still mapped in its frame): panic.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "fcsyms.inc"
                include "vmcommon.inc"

NONE            equ     $FF
FC_WN           equ     32              ; FC_WT's bytes

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     fc_exports
                fdb     0
mod_name        fcs     "Far Calls"
fc_exports      fdb     fc_first

                lbra    back            ; (at fc_first-6: the Scheduler, for a task
                                        ;   or the program going on)
                lbra    fc_give         ; (at fc_first-3: kernal/modstub.asm fcg_go)
; from the Kernal's fc_swi3 (its BSR's return on the SWI3's frame)
fc_first        leas    2,s
                leax    <fc_call,pcr
                stx     SV_SWI3+1
                ldd     #0
                std     fc_cnt
                std     fc_cnt+2

; the SWI3's frame: CC A B DP X Y U PC. Six bytes more under it, so that it
; is: the frame (PC the routine), fc_ret, the caller's segment, 1 if this
; call gave the callee its home, the return
fc_call         leas    -6,s
                leax    ,s
                ldb     #5
fcc_m           ldu     6,x
                stu     ,x++
                decb
                bne     fcc_m
                ldx     16,s
                ldb     ,x+             ; the segment
                ldu     ,x++            ; the routine's offset
                stx     16,s            ; back past the three bytes
                stu     10,s
                lda     fc_cur
                sta     14,s
                lbsr    which           ; A = the handle of the code it is in
                bpl     fcc_1           ; (2026-12-27) 8K pages of four pieces
                pshs    a               ;   (CD_PCS): the piece's page, and
                tfr     b,a             ;   where it is in it
                lsrb
                lsrb
                anda    #3
                lsla
                lsla
                lsla
                adda    11,s
                sta     11,s
                puls    a
                anda    #~CD_PCS
fcc_1           cmpa    #VM_OBJS        ; the page's own number, from here on
                bhs     fcc_b
                ldx     #VM_OBJ
                lsla
                leax    a,x
                cmpb    1,x
                bhs     fcc_b
                addb    ,x              ; (128 up: place refuses it)
                lbsr    place
                bcs     fcc_e
                sta     15,s
                stb     fc_cur
                sty     fc_base
                tfr     y,d
                addd    10,s
                std     10,s
                leax    <fc_ret,pcr
                stx     12,s
                rti
fcc_b           ldx     #INV_RECORD
fcc_e           stx     4,s             ; skipped: carry set, X the error
                lda     ,s
                ora     #CC_C
                sta     ,s
                ldb     14,s
                lbsr    back
                leax    10,s            ; the frame where it was
                ldb     #5
fce_m           ldu     ,--x
                stu     6,x
                decb
                bne     fce_m
                leas    6,s
                rti

; the callee's RTS: its home given up if it was this call's, the caller back
; (its segment at 10, the home at 11, the return at 12)
fc_ret          pshs    u,y,x,dp,b,a,cc
                ifne    fc_ret-fc_call-FC_RETO
                error   "FC_RETO (vmcommon.inc) is not fc_ret's distance from fc_call"
                endc
                tst     11,s
                beq     fcr_1
                ldb     fc_cur
                lbsr    hget
                bne     fcr_1
                ldb     1,x             ; not this one's any more
                eorb    fc_ctx
                stb     1,x
                cmpb    #VM_FRAMES
                bhs     fcr_1           ; (others wait in it)
fcr_g           ldu     2,x             ; out of the list: no gaps. (The word
                cmpx    #FC_WT+FC_WN-2  ;   past it is VM_FR's first, not one)
                beq     fcr_e
                stu     ,x++
                bmi     fcr_g           ; (a free one moved: that was the last)
fcr_e           clr     ,x
                ldu     #fc_cnt
                dec     b,u             ; (its page may move, also if another
                ldb     fc_cur          ;   waits for that frame)
                lbsr    pte
                bcs     fcr_1           ; (the program freed its code)
                lda     ,x
                anda    #~VP_MAP
                sta     ,x
fcr_1           ldb     10,s
                lbsr    back
                puls    cc,a,b,dp,x,y,u
                leas    2,s
                rts

; X = past a far call's bytes: A = the handle of the code it calls into (bit 7
; as vmCode's, N as A), B kept. The application's (vmCode); with a desk
; accessory in banks (cd_d) the one the call is made from: by its place in the
; accessory's or the application's resident part, else by the piece running
which           lda     cd_d
                bne     wh_two
wh_app          lda     vmCode
                rts
wh_two          pshs    b,x
                lda     fc_cur
                inca
                beq     wh_res
                lda     1,s             ; (A the call's page)
                suba    fc_base         ; in the running piece's frame? First,
                cmpa    #VM_SPG         ;   for that may be where an accessory
                blo     wh_pc           ;   that has ended was
wh_res          lda     1,s
                ldx     da_base
                suba    da_base
                cmpa    2,x             ; (M_SIZE)
                bls     wh_da
                lda     1,s
                ldx     da_sv_base      ; (2026-12-28) 0: no application waits
                beq     wh_run          ;   under it (Set Up, at start-up). 0 was
                suba    da_sv_base      ;   taken for one's place, its size the
                                        ;   byte at $0002: with a large one there
                                        ;   the accessory's calls went to nobody
                cmpa    2,x
                bls     wh_a
wh_run          lda     fc_cur
                inca
                beq     wh_a
wh_pc           lda     fc_cur
                bsr     da_obj
                suba    ,x
                cmpa    1,x
                blo     wh_da
wh_a            puls    b,x
                bra     wh_app
wh_da           ldx     <sv_ret,pcr      ; its first call: RstrAppl will go
                bne     wh_h            ;   through fc_out
                ldx     da_sp
                ldd     ,x
                std     <sv_ret,pcr
                lda     fc_cur
                sta     <sv_seg,pcr
                lda     #NONE           ; (2026-12-28) that one waits until then:
                sta     19,s            ;   this call goes back to none (fc_call's
                                        ;   14,s). It was brought in again after
                                        ;   every call of the accessory's: the
                                        ;   disk ran all the time on a stock 64K
                leau    <fc_out,pcr
                stu     ,x
wh_h            puls    b,x
                lda     cd_d
                deca
                rts
; -> X = the accessory's object entry; A kept
da_obj          pshs    a
                lda     cd_d
                deca
                lsla                    ; (bit 7 goes)
                ldx     #VM_OBJ
                leax    a,x
                puls    a,pc
sv_ret          fdb     0               ; where LdDeskAcc returns to, 0: not taken
sv_seg          fcb     0               ;   the segment that ran then

; the desk accessory has ended (RstrAppl's return to LdDeskAcc's caller):
; "VM Bank" (r0 = 0, A bit 7: apps/vmbank.asm vb_end) forgets the calls it had
; not returned from, frees its pages and lets go what only it needed, maybe
; this module: it runs on to its return. The segment that ran before it is
; there again
fc_out          leas    -2,s
                pshs    cc,x
                ldd     sv_ret,pcr
                std     3,s
                ldd     <r0
                pshs    d
                ldd     #0
                std     sv_ret,pcr
                std     <r0
                lda     #$80
                jsr     k_VMLoadVLIR
                clr     cd_d            ; (whatever became of it)
                puls    d
                std     <r0
                ldb     sv_seg,pcr
                bsr     back
                puls    cc,x,pc

; B = the segment to go on in, or none: there again
back            stb     fc_cur
                cmpb    #NONE
                beq     win_off
                bsr     place
                bcs     bk_no
                tsta                    ; (a new place for one that waits:
                bne     bk_no           ;   cannot be)
                sty     fc_base
                rts
bk_no           jsr     k_Panic

; the window as resident code sees it
win_off         tst     mmuKind
                beq     wo_x
                lda     wl_own
                sta     win3
                sta     WIN_TR
wo_x            rts

;----------------------------------------------------------------------
; place: B = a segment -> Y = where, A = 1 if it was given a home now; B
; kept. Carry set: X the error.
;----------------------------------------------------------------------
place           cmpb    #VM_PAGES
                lbhs    pt_no
                pshs    b
                lbsr    hget
                lbeq    pl_home
                tst     mmuKind         ; in the MOOH's or Color Computer 3's
                beq     pl_ram          ;   block: through the window. Read from
                ldb     ,s              ;   the tables (0.688: a far call must
                lbsr    pte             ;   not need the VM Manager's own room);
                bcs     pl_ram          ;   else asked
                lda     ,x
                anda    #VP_RAM|VP_SWAP|VP_HI
                cmpa    #VP_SWAP
                bne     pl_ask
                lda     1,x
                adda    moohB0
                ldb     1,x
                cmpb    moohN
                blo     pl_win
pl_ask          ldb     ,s
                lbsr    hdl
                jsr     k_VMBlock
                bcs     pl_ram
pl_win          equ     *
                sta     win3
                sta     WIN_TR
                ldy     #WIN_ADDR
                clra                    ; (carry clear)
                puls    b,pc

pl_ram          bsr     win_off
                ldb     ,s
                lbsr    pte
                bcs     pl_err
                lda     ,x
                bita    #VP_RAM
                bne     pl_in           ; in a frame: no need to ask
                ldb     ,s
                com     m_bhold         ; (the button as it was for the program
                lbsr    hdl             ;   that waits for its code)
                jsr     k_VMMap
                lda     #3
                sta     m_bhold
                bcc     pl_new
                lbsr    oldest          ; A = that frame
                                        ;   (no room: a home then; X kept)
                bcs     pl_err          ; none
                ldb     ,s
                lbsr    swap
                bcs     pl_err
pl_new          ldb     ,s
                lbsr    pte
pl_in           ldb     1,x             ; its frame is its home now
                pshs    b,x
                clrb
                bsr     hfre
                bne     pl_full
                lda     3,s
                ora     #$80
                ldb     ,s
                orb     fc_ctx
                std     ,x
                ldb     ,s
                ldx     #fc_cnt
                inc     b,x
                puls    b,x
                bsr     touch
                lda     #1
                andcc   #~CC_C
                puls    b,pc
pl_full         leas    3,s             ; (16 wait already)
                ldx     #INSUFF_SPACE
pl_err          orcc    #CC_C
                puls    b,pc
; B = a page's number -> Z set: it waits (or runs), X = its place in FC_WT.
; hfre with B = 0: a free place. A kept
hget            orb     #$80
hfre            ldx     #FC_WT
hg_l            cmpb    ,x
                beq     hg_x
                tst     ,x              ; (the last in goes first: no gaps, so
                beq     hg_n            ;   none after a free one)
                leax    2,x
                cmpx    #FC_WT+FC_WN
                blo     hg_l
hg_n            andcc   #~CC_Z
hg_x            rts

pl_home         lda     1,x
                pshs    a
                lbsr    win_off         ; (A changed)
                ldb     1,s
                lbsr    pte             ; there still?
                puls    a
                anda    #VM_FRAMES-1
                ldb     ,x
                bitb    #VP_RAM
                bne     plh_in
                ldb     ,s
                lbsr    swap
                bcs     pl_err
                ldb     ,s
                lbsr    pte
plh_in          bsr     touch
                ldb     ,s
                bsr     hget
                lda     1,x             ; does this one wait in it yet?
                bita    fc_ctx
                bne     plh_w
                ora     fc_ctx
                sta     1,x
                lda     #1              ; no: now it does
                fcb     $21             ; (brn: over the clra; the carry is
plh_w           clra                    ;   clear since hget)
                puls    b,pc

; X = the page's table entry: mapped, used now; Y = where
touch           lda     ,x
                ora     #VP_MAP
                sta     ,x
                lda     1,x
                lbsr    frame
                inc     VM_AGE
                lda     VM_AGE
                sta     FR_AGE,u
                lda     FR_PG,u
                clrb
                tfr     d,y
                rts

; -> A = the home used longest ago (not one lent to data that is mapped),
; carry set if there is none
oldest          ldd     #NONE*256
                pshs    d,x,u           ; (A the best, B its age)
                clrb
ol_l            ldx     #fc_cnt
                tst     b,x
                beq     ol_n
                tfr     b,a
                lbsr    frame
                bsr     lent
                bcs     ol_n
                bsr     older
ol_n            incb
                cmpb    #VM_FRAMES
                blo     ol_l
                puls    d,x,u
                adda    #1              ; (NONE: carry set)
                deca
                rts

; B = a frame, U its entry: the best so far (the caller's first two bytes on
; the stack: it, its age) if it was used longer ago
older           lda     VM_AGE
                suba    FR_AGE,u
                cmpa    3,s
                blo     od_x
                sta     3,s
                stb     2,s
od_x            rts

; U = a frame: carry set if data is mapped there (a big page: taken so): a
; page mapped that has no home
lent            pshs    d,x
                ldb     FR_VP,u
                cmpb    #NONE
                beq     le_ok
                lbsr    pte
                bcs     le_no
                lda     ,x
                bita    #VP_MAP
                beq     le_ok
                lbsr    hget
                bne     le_no
le_ok           andcc   #~CC_C
                puls    d,x,pc
le_no           orcc    #CC_C
                puls    d,x,pc

; fc_give (2026-12-27; the Kernal's, when the pool has no room): the frame
; used longest ago with a page of a program's own code (VP_COD) that neither
; runs nor waits: let go, for the file has it. Carry set: there is none
fc_give         ldd     #NONE*256
                pshs    d               ; (0 the best, 1 its age)
                clrb
fg_l            ldx     #fc_cnt
                tst     b,x
                bne     fg_n
                tfr     b,a
                lbsr    frame
                tst     FR_PG,u
                beq     fg_n
                bsr     fg_pte
                bcs     fg_n
                lda     ,x
                bita    #VP_MAP|VP_CHG
                bne     fg_n
                bsr     older
fg_n            incb
                cmpb    #VM_FRAMES
                blo     fg_l
                puls    d
                cmpa    #NONE
                beq     fg_no
                lbsr    frame
                bsr     fg_pte
                lda     #VP_USED|VP_SWAP|(BK_SLOT/256)
                ldb     FR_VP,u
                addb    #BK_SLOT&255
                std     ,x
                lda     #NONE
                sta     FR_VP,u
                lda     FR_PG,u
                clr     FR_PG,u
                clrb
                tfr     d,x
                ldb     FR_SZ,u
                jsr     mm_rel
                andcc   #~CC_C
                rts
fg_no           orcc    #CC_C
                rts
; U = a frame: X the table entry of the page in it, carry set if that is not
; a program's own code. B kept
fg_pte          pshs    b
                ldb     FR_VP,u
                bsr     pte
                bcs     fgp_x
                ldb     ,x              ; (the carry clear)
                bitb    #VP_COD
                bne     fgp_x
                orcc    #CC_C
fgp_x           puls    b,pc

; A = a frame, B = a segment: put in it, what is there moved out. If it
; cannot be read, what was there is brought back: it waits there
swap            pshs    d
                bsr     frame
                ldb     FR_VP,u
                pshs    b
                ldd     1,s
                bsr     mapat
                bcc     sw_x
                pshs    x
                ldb     2,s
                bsr     pte             ; (did it leave?)
                bcs     sw_no
                lda     ,x
                bita    #VP_RAM
                bne     sw_no
                lda     3,s
                bsr     mapat
sw_no           puls    x
                orcc    #CC_C
sw_x            leas    3,s
                rts
; the VM Manager's vm_mapat: X = the frame
mapat           pshs    a
                bsr     hdl             ; A = the handle, B = the page in it
                pshs    d
                ldb     2,s
                clra
                tfr     d,x
                puls    d
                leas    1,s
                pshs    d,x,y,u
                ldb     #26*2
                ldx     #vm_desc
                jmp     md_go
; B = a page's number -> A = its handle, B = the page in it (X lost)
hdl             ldx     #VM_OBJ
                clra
hd_l            tst     ,x              ; (a big handle: no pages here)
                bmi     hd_n
                pshs    b
                subb    ,x
                cmpb    1,x
                blo     hd_y
                puls    b
hd_n            leax    2,x
                inca
                cmpa    #VM_OBJS
                blo     hd_l
                rts                     ; (none: a handle the manager refuses)
hd_y            leas    1,s
                rts
; A = a frame -> U its entry; A, B kept
frame           pshs    a
                ldu     #VM_FR
                lsla
                lsla
                leau    a,u
                puls    a,pc

; B = a segment -> X its page's table entry; carry set if it has none
pte             cmpb    #VM_PAGES
                bhs     pt_no
                ldx     #VM_PT
                abx
                abx
                tst     ,x              ; (VP_USED)
                bpl     pt_no
                andcc   #~CC_C
                rts
pt_no           ldx     #INV_RECORD
                orcc    #CC_C
                rts

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
