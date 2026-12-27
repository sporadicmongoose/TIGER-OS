; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; memory.asm - the Kernal's memory manager (design document, layer 3:
; "memory manager (page allocator, handles, swap layer, RAM cache)").
;
; Memory is handed out in 256-byte pages tracked by a bitmap, as in OS-9
; and as the design document specifies: one bit per page, 1 = in use, so
; 32 bytes cover all 64K. The same polarity as the RBF allocation bitmap,
; so the two read alike.
;
; Apps receive HANDLES rather than addresses. A handle is locked to get
; its address and unlocked when finished, which is what will let the swap
; layer move an unlocked block later. Nothing swaps yet, so locking a
; block simply returns where it already is; the API is the part that has
; to exist first, because everything above it is written against it.
;
; Registers: A, B, X, Y may be changed; U is preserved.
;----------------------------------------------------------------------

MM_HANDLES      equ     32                      ; entries in the handle table
MM_FREE_PG      equ     FREE_POOL/256           ; first page of the free pool
MM_END_PG       equ     FREE_POOL_END/256       ; one past its last page

MM_H_PAGE       equ     0                       ; handle entry layout
MM_H_COUNT      equ     1
MM_H_FLAGS      equ     2
MM_F_USED       equ     $80
MM_F_LOCKED     equ     $40

;----------------------------------------------------------------------
; B = page -> X = its byte in the bitmap, A = its bit mask. B is kept.
;----------------------------------------------------------------------
mm_bit          pshs    b
                lsrb
                lsrb
                lsrb                    ; byte = page / 8
                ldx     #ALLOC_MAP
                abx
                puls    b
                pshs    b
                andb    #7              ; bit within that byte
                lda     #$80
                beq     mmb_done
mmb_sh          tstb
                beq     mmb_done
                lsra
                decb
                bra     mmb_sh
mmb_done        puls    b,pc

mm_pg_use       pshs    a,x             ; B = page: mark in use
                bsr     mm_bit
                ora     ,x
                sta     ,x
                puls    a,x,pc

mm_pg_free      pshs    a,x             ; B = page: mark free
                bsr     mm_bit
                coma
                anda    ,x
                sta     ,x
                puls    a,x,pc

mm_pg_test      pshs    a,x             ; B = page: Z set when free
                bsr     mm_bit
                anda    ,x
                puls    a,x,pc

;----------------------------------------------------------------------
; mm_init: every page in use, then release the free pool, then clear the
; handle table. Called from k_start, before anything allocates.
;----------------------------------------------------------------------
; Only the free pool ($3400-$7FFF) is ever handed out. Every other page
; stays marked in use: the screens, the system buffers and tables, the
; Kernal, and the I/O manager's disk cache at $9200-$97FF (DC_DATA, the
; user 2026-11-02).
mm_init         ldx     #ALLOC_MAP
                ldd     #$FFFF
                sta     FM_H            ; (2026-12-27) no File Manager: before the
                                        ;   first deskTop it held anything, and
                                        ;   md_load, short of room, let go what
                                        ;   it named (the I/O Manager, at 1)
mmi_fill        std     ,x++
                cmpx    #ALLOC_MAP+32
                blo     mmi_fill

mmp_1           ldb     #MM_FREE_PG     ; (0.680: $40 on a MOOH, mw_init)
mmi_free        bsr     mm_pg_free
                incb
mme_1           cmpb    #MM_END_PG
                blo     mmi_free

                ldx     #HANDLE_TAB
                ldb     #MM_HANDLES
mmi_h           clr     MM_H_FLAGS,x
                leax    4,x
                decb
                bne     mmi_h
                rts

;----------------------------------------------------------------------
; mm_alloc: B = pages wanted -> X = address, carry clear.
; First fit across the free pool; carry set when it will not fit.
;----------------------------------------------------------------------
mm_alloc        tstb
                beq     mma_fail
                stb     mm_want
mmp_2           lda     #MM_FREE_PG
                sta     mm_start

mma_try         lda     mm_start
                adda    mm_want
mme_2           cmpa    #MM_END_PG
                bhi     mma_fail        ; the run would run off the pool

                lda     mm_start        ; is every page of the run free?
                ldb     mm_want
mma_chk         pshs    a,b
                tfr     a,b
                bsr     mm_pg_test
                puls    a,b
                bne     mma_next        ; one is in use
                inca
                decb
                bne     mma_chk

                lda     mm_start        ; take it
                ldb     mm_want
mma_take        pshs    a,b
                tfr     a,b
                bsr     mm_pg_use
                puls    a,b
                inca
                decb
                bne     mma_take

                lda     mm_start
                clrb
                tfr     d,x             ; X = page * 256
                andcc   #~CC_C
                rts

mma_next        inc     mm_start
                bra     mma_try
mma_fail        orcc    #CC_C
                rts

;----------------------------------------------------------------------
; mm_rel: X = address, B = pages -> release them.
;----------------------------------------------------------------------
mm_rel          pshs    a,b
                tstb
                beq     mmr_out
                stb     mm_cnt          ; keep the count: TFR X,D clobbers B
                tfr     x,d             ; A = first page
mmr_lp          pshs    a
                tfr     a,b
                lbsr    mm_pg_free      ; long: mm_pg_free is far above
                puls    a
                inca
                dec     mm_cnt
                bne     mmr_lp
mmr_out         puls    a,b,pc

;----------------------------------------------------------------------
; A = handle -> U = its entry, carry clear when the handle is in use.
;----------------------------------------------------------------------
mm_ent          pshs    a,b
                cmpa    #MM_HANDLES
                bhs     mme_bad
                ldb     #4
                mul
                ldu     #HANDLE_TAB
                leau    d,u
                lda     MM_H_FLAGS,u
                bita    #MM_F_USED
                beq     mme_bad
                puls    a,b
                andcc   #~CC_C
                rts
mme_bad         puls    a,b
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; mm_new: B = pages -> A = handle, carry clear.
; Carry set when no handle is free or the pages will not fit.
;----------------------------------------------------------------------
mm_new          pshs    u,x
                stb     mm_want
                ldx     #HANDLE_TAB
                clra
mmn_find        ldb     MM_H_FLAGS,x
                bitb    #MM_F_USED
                beq     mmn_got
                leax    4,x
                inca
                cmpa    #MM_HANDLES
                blo     mmn_find
                puls    x,u
                orcc    #CC_C
                rts

mmn_got         sta     mm_hnd
                stx     mm_entp
                ldb     mm_want
                lbsr    mm_alloc
                bcs     mmn_nomem
                ldu     mm_entp
                tfr     x,d             ; A = the page it got
                sta     MM_H_PAGE,u
                ldb     mm_want
                stb     MM_H_COUNT,u
                lda     #MM_F_USED
                sta     MM_H_FLAGS,u
                lda     mm_hnd
                puls    x,u
                andcc   #~CC_C
                rts
mmn_nomem       puls    x,u
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; mm_lock: A = handle -> X = its address, carry clear.
; mm_unlock: A = handle. mm_dispose: A = handle, frees its pages.
;----------------------------------------------------------------------
mm_lock         pshs    b,u
                bsr     mm_ent
                bcs     mml_out
                ldb     MM_H_FLAGS,u
                orb     #MM_F_LOCKED
                stb     MM_H_FLAGS,u
                lda     MM_H_PAGE,u
                clrb
                tfr     d,x
                andcc   #~CC_C
mml_out         puls    b,u,pc

mm_unlock       pshs    b,u
                lbsr    mm_ent
                bcs     mmu_out
                ldb     MM_H_FLAGS,u
                andb    #~MM_F_LOCKED
                stb     MM_H_FLAGS,u
                andcc   #~CC_C
mmu_out         puls    b,u,pc

mm_dispose      pshs    a,b,u
                lbsr    mm_ent
                bcs     mmd_out
                lda     MM_H_PAGE,u
                ldb     MM_H_COUNT,u
mmd_lp          pshs    a,b
                tfr     a,b
                lbsr    mm_pg_free
                puls    a,b
                inca
                decb
                bne     mmd_lp
                clr     MM_H_FLAGS,u
                andcc   #~CC_C
mmd_out         puls    a,b,u,pc

;----------------------------------------------------------------------
; mm_free_pages -> D = how many pages of the pool are free. This is what
; the design document's memory status display is meant to read.
;----------------------------------------------------------------------
mm_free_pages   pshs    x
                ldx     #0
mmp_3           ldb     #MM_FREE_PG
mmf_lp          pshs    b
                lbsr    mm_pg_test
                bne     mmf_next
                leax    1,x
mmf_next        puls    b
                incb
mme_3           cmpb    #MM_END_PG
                blo     mmf_lp
                tfr     x,d
                puls    x,pc

mm_want         fcb     0
mm_cnt          fcb     0
mm_start        fcb     0
mm_hnd          fcb     0
mm_entp         fdb     0

;----------------------------------------------------------------------
; Swap files (docs/virtual-memory.md, step 1; 2026-11-02).
; Every TIGER disk carries ".swap" in its root (hidden: a "." name): one
; contiguous segment, a header sector ("TIGERSWP", version, slots as a
; word) and then 8K slots. The pool is every drive's swap file, each kept
; with its disk's ID (a different disk in the drive is not its swap).
;
; SwapScan (TIGER): the current drive's disk (opened) is looked at for
; .swap; its entry in the pool is set (or cleared). Carry clear.
; VMInfo (TIGER): r0 = free pool pages, r1 = pool pages in all,
; r2 = extended 8K slots in all, r3 = free slots; X = the pool table
; (4 entries of SW_ENT bytes: drive, disk ID, first slot LSN, slots,
; descriptor LSN;
; drive $FF: not looked at yet, $FE: that disk has none).
;----------------------------------------------------------------------
SW_ENT          equ     8
SW_DRV          equ     0               ; $FF: no swap file
SW_DSK          equ     1
SW_LSN          equ     3
SW_SLOTS        equ     5
SW_FD           equ     6               ; its descriptor (for the resizer)


k_SwapScan      leas    -2,s            ; (0.743) File Tools' routine 16 (moved
                pshs    d,x,y,u         ;   there for the Kernal's room: about 220
                ldb     #16*3           ;   bytes of the low part)
                lbra    ftg_ix

; mm_noft (md_load, no room: kernal/modstub.asm): File Tools goes too, then
; as mm_new. It loads no module, so it is never under md_load's call
; (2026-12-15: on 64K with a 3-page drive driver it left the File Manager no
; room, and a window opened with "0 files")
mm_noft         tst     ft_busy         ; (2026-12-15) not while it runs
                bne     mmn_n
                ldx     #ft_desc
                lbsr    md_free
mmn_n           ldb     mdl_pg
                lbra    mm_new

k_VMInfo        lbsr    mm_free_pages
                std     <r0
mmp_4           ldd     #MM_END_PG-MM_FREE_PG
                std     <r1
                ldx     #sw_tab
                ldd     #0
                pshs    d
                ldb     #4
vmi_l           lda     SW_DRV,x
                bmi     vmi_n
                lda     SW_SLOTS,x
                adda    1,s
                sta     1,s
                bcc     vmi_n
                inc     ,s
vmi_n           leax    SW_ENT,x
                decb
                bne     vmi_l
                ldd     ,s              ; and the MOOH's blocks (first in
                addb    moohN           ;   the slot numbers)
                adca    #0
                std     ,s
                puls    d
                std     <r2
                lbsr    vm_used         ; free: less the slots in use
                pshs    d
                ldd     <r2
                subd    ,s++
                std     <r3
vmi_ux          ldx     #sw_tab
                andcc   #~CC_C
                rts

sw_init         ldx     #sw_tab         ; the pool: empty
                ldb     #4
swi_l           lda     #$FF
                sta     SW_DRV,x
                leax    SW_ENT,x
                decb
                bne     swi_l
                sta     swOnly          ; every drive's (until a hard drive)
                rts

sw_tab          zmb     4*SW_ENT
s_gsmod         fcn     "Text Box"      ; (0.656) the GetString module's name
                                        ;   (here: the memory manager's room)
