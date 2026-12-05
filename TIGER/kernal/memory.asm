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
; user 2026-11-02: "give it to the IO manager ... marked off limits by
; the memory manager").
mm_init         ldx     #ALLOC_MAP
                ldd     #$FFFF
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
; Swap files (docs/virtual-memory.md, step 1; the user, 2026-11-02).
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

sw_ent          ldb     curDrive        ; X -> this drive's pool entry
                andb    #3
                lda     #SW_ENT
                mul
                ldx     #sw_tab
                abx
                rts

k_SwapScan      pshs    u
                bsr     sw_ent
                lda     SW_DRV,x        ; this disk seen already: nothing to do
                cmpa    #$FF
                beq     sws_go
                ldd     SW_DSK,x
                cmpd    curDirHead+RBF_DD_DSK
                lbeq    sws_x
sws_go          lda     #$FE            ; looked at, none (until found)
                sta     SW_DRV,x
                                        ; (0.574; coding rule 13, the user,
                                        ;   2026-11-11: with extended RAM a
                                        ;   swap file is the overflow past
                                        ;   it; before, it was not looked at)
                ldb     swOnly          ; a hard drive: its swap file only
                bmi     sws_ok          ;   (0.545; the user, 2026-11-09)
                cmpb    curDrive
                beq     sws_ok
sws_no          lbra    sws_x
sws_ok
                ldd     curDirHead+RBF_DD_DSK
                std     SW_DSK,x
                ldd     rbf_dir         ; (the folder now, kept)
                pshs    d
                lbsr    cd_ent          ; look in the root: this drive's
                ldd     2,x             ;   folder entry says root for the
                pshs    d               ;   FindFile (its mount takes it)
                clr     2,x
                clr     3,x
                ldx     #sw_name
                stx     <r6
                lbsr    k_FindFile
                pshs    cc
                lbsr    cd_ent
                ldd     1,s
                std     2,x
                ldd     3,s
                std     rbf_dir
                puls    cc
                leas    4,s
                bcs     sws_x           ; no swap file: fine
                ldd     f_cur_fd        ; its descriptor: one segment?
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     sws_x
                ldd     rbf_scratch+RBF_FD_SEG+5+3 ; a second segment: not
                bne     sws_x                      ;   usable as swap
                ldd     rbf_scratch+RBF_FD_SEG+3   ; its length (sectors)
                pshs    d
                ldd     rbf_scratch+RBF_FD_SEG+1   ; the header
                pshs    d
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                puls    d,u             ; D header LSN, U length
                bcs     sws_x
                ldx     #rbf_scratch    ; "TIGERSWP", version 1
                ldy     #sw_magic
                pshs    d
                ldb     #9
sws_m           lda     ,x+
                cmpa    ,y+
                bne     sws_bad
                decb
                bne     sws_m
                puls    d
                pshs    d               ; slots: at most 255, and as many as
                lda     rbf_scratch+9   ;   its length holds (32 sectors each)
                beq     sws_lo
                lda     #$FF
                bra     sws_s
sws_lo          lda     rbf_scratch+10
sws_s           pshs    a
                tfr     u,d             ; (length - 1) / 32
                subd    #1
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                tsta
                bne     sws_c           ; 256 or more: the header's count
                cmpb    ,s
                bhs     sws_c
                stb     ,s
sws_c           lbsr    sw_ent
                puls    a
                sta     SW_SLOTS,x
                puls    d
                addd    #1              ; slot 0 follows the header
                std     SW_LSN,x        ; (its disk ID: stored at sws_go)
                ldd     f_cur_fd
                std     SW_FD,x
                lda     curDrive
                sta     SW_DRV,x
sws_x           andcc   #~CC_C
                puls    u,pc
sws_bad         puls    d
                bra     sws_x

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

sw_name         fcc     ".swap"
                fcb     0
sw_magic        fcc     "TIGERSWP"
                fcb     1
sw_tab          zmb     4*SW_ENT
s_gsmod         fcn     "Text Box"      ; (0.656) the GetString module's name
                                        ;   (here: the memory manager's room)
