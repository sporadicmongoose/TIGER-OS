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
mm_init         ldx     #ALLOC_MAP
                ldd     #$FFFF
mmi_fill        std     ,x++
                cmpx    #ALLOC_MAP+32
                blo     mmi_fill

                ldb     #MM_FREE_PG
mmi_free        bsr     mm_pg_free
                incb
                cmpb    #MM_END_PG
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
                lda     #MM_FREE_PG
                sta     mm_start

mma_try         lda     mm_start
                adda    mm_want
                cmpa    #MM_END_PG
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
                lbsr    mm_ent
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
                ldb     #MM_FREE_PG
mmf_lp          pshs    b
                lbsr    mm_pg_test
                bne     mmf_next
                leax    1,x
mmf_next        puls    b
                incb
                cmpb    #MM_END_PG
                blo     mmf_lp
                tfr     x,d
                puls    x,pc

mm_want         fcb     0
mm_cnt          fcb     0
mm_start        fcb     0
mm_hnd          fcb     0
mm_entp         fdb     0
