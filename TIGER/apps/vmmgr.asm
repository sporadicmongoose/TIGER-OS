; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vmmgr.asm - the VM Manager: virtual memory, step 2 (docs/virtual-memory.md;
; 2026-11-02): 8K pages a program owns beyond its 64K, kept in RAM frames
; or in the swap files' slots, and mapped on request (the 6809 has no page
; faults, so the program asks).
;
; VMAlloc (TIGER): A = pages (1-64) -> A = a VM handle, carry clear.
; VMFree  (TIGER): A = handle: its pages, frames and slots go.
; VMMap   (TIGER): A = handle, B = page -> Y = where it is (8K), carry
;   clear; the page stays there until VMUnmap. CoCo 2: no copy when the
;   page is in a RAM frame already (the frame is the window); from swap it
;   is read straight into a frame; a page never written comes zeroed.
; VMUnmap (TIGER): A = handle, B = page, X = 0 unchanged / else changed.
;   An unmapped page may be moved out when a frame is wanted (the one used
;   longest ago); a changed one is written to a swap slot first.
; Errors (carry set, X): INSUFF_SPACE (no frame or no free slot),
; DEV_NOT_FOUND (the disk holding the slot is not in its drive),
; INV_RECORD (no such handle or page).
;
; Tables in the spare 6K above the GEOS buffers (memmap.inc, VM_*).
;----------------------------------------------------------------------
;
; A module on the system disk ("VM Manager"), out of the Kernal (
; 2026-11-02): the Kernal loads it the first time a program calls one of
; the four VM calls and lets it go when the program ends (EnterDeskTop).
; Position-independent; its variables are at VM_VARS (fixed RAM) and the
; Kernal routines it uses come from tools/ksyms.py.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "ksyms.inc"
                include "geosapi.inc"
                include "devtab.inc"    ; (0.740) sname.inc

vm_n            equ     VM_VARS+0
vm_n2           equ     VM_VARS+1
vm_h            equ     VM_VARS+2
vm_vp           equ     VM_VARS+3
vm_ovp          equ     VM_VARS+4
vm_fr           equ     VM_VARS+5
vm_best         equ     VM_VARS+6
vm_bage         equ     VM_VARS+7
vm_wr           equ     VM_VARS+8
vm_odrv         equ     VM_VARS+9
vm_tmp          equ     VM_VARS+10
vm_pp           equ     VM_VARS+12
vm_op           equ     VM_VARS+14
vm_slot         equ     VM_VARS+16
vm_mem          equ     VM_VARS+18
vm_lsn          equ     VM_VARS+20
vm_swe          equ     VM_VARS+22

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     vm_exports      ; (the "entry": the export table)
                fdb     PV_DATA         ; (0.561) the streams' piece buffers
mod_name        fcs     "VM Manager"
; offsets the Kernal adds the module's base to (vmstub.asm, VM_X_*)
vm_exports      fdb     k_VMAlloc,k_VMFree,k_VMMap,k_VMUnmap,vm_reset
                fdb     vs_get,vs_put,vs_read,vs_write,vs_flush
                fdb     vw_sync,vw_page
                fdb     vm_lvlir,vm_block       ; (0.684) in-memory VLIR
                fdb     sw_open,sw_read,sw_ins,sw_del ; (0.689) sliding text
                fdb     sw_pack,sw_load ; (0.697)
                fdb     vm_back,k_VMFlush ; (2026-12-26)
                fdb     k_VMAllocW,k_VMMapW,k_VMUnmapW ; (2026-12-26) big handles

VM_PAGES        equ     128             ; virtual pages in all (1MB)
VM_OBJS         equ     16
VM_FRAMES       equ     4
VM_FPG          equ     32              ; a frame: 32 pool pages (8K)
VM_SPG          equ     8               ; (2026-12-26) a small page's: 2K

VP_USED         equ     $80             ; page table entry: flags, location
VP_RAM          equ     $40             ;   in frame (location)
VP_SWAP         equ     $20             ;   a swap copy in slot (location +
VP_CHG          equ     $10             ;   bits 0-1 of flags: the high part)
VP_MAP          equ     $08             ;   mapped now: not to be moved
VP_HI           equ     $03             ;   changed since its swap copy

FR_PG           equ     0               ; frame entry: its first page (0 none)
FR_VP           equ     1               ;   the page in it ($FF none)
FR_AGE          equ     2               ;   when last mapped
FR_SZ           equ     3               ;   its pool pages: VM_FPG or VM_SPG
FR_ENT          equ     4

; (2026-12-23: backed pages) a handle's pages can live in a list of runs of
; sectors instead of swap slots (docs/virtual-memory.md). Such a page's
; "slot" is BK_SLOT + its page number; no bit in VM_SB is used.
BK_SLOT         equ     $0380
BK_N            equ     4               ; handles backed at once
BK_RUNS         equ     16              ; runs each
BK_H            equ     0               ; its handle ($FF free)
BK_DRV          equ     1
BK_NR           equ     2
BK_R            equ     3               ; (first sector 2, sectors 2)
BK_ENT          equ     BK_R+BK_RUNS*4

; A = handle -> X its object entry (first page, count); carry set if none
vm_obj          cmpa    #VM_OBJS
                bhs     vmo_bad
                ldx     #VM_OBJ
                lsla
                leax    a,x
                lsra
                tst     1,x
                beq     vmo_bad
                andcc   #~CC_C
                rts
vmo_bad         ldx     #INV_RECORD
                orcc    #CC_C
                rts

; A = handle, B = page -> X its page table entry, vm_vp the page's number
vm_pte          pshs    b
                bsr     vm_obj
                bcs     vmp_x
                pshs    a               ; (2026-12-26) a big handle has no
                lda     ,x              ;   page byte: VMMapW's
                cmpa    #$FE
                puls    a
                beq     vmp_bad
                cmpb    1,x
                bhs     vmp_bad
                addb    ,x
                stb     vm_vp
                ldx     #VM_PT
                abx
                abx
                andcc   #~CC_C
vmp_x           puls    b,pc
vmp_bad         ldx     #INV_RECORD
                orcc    #CC_C
                puls    b,pc

;----------------------------------------------------------------------
k_VMAlloc       pshs    u
                tsta
                lbeq    vma_bad         ; (2026-12-26: 0 pages is an error)
                tfr     a,b             ; bit 7: pages of 2K each, for linear
                clr     pv_af,pcr       ;   memory (a handle of its own kind;
                tstb                    ;   VMMap and the others as with any)
                bpl     vma_nm
                inc     pv_af,pcr
                anda    #$7F
                beq     vma_bad
vma_nm          cmpa    #64
                bhi     vma_bad
                sta     vm_n
                ldx     #VM_OBJ         ; a free object
                clrb
vma_o           tst     1,x
                beq     vma_og
                leax    2,x
                incb
                cmpb    #VM_OBJS
                blo     vma_o
                bra     vma_bad
vma_og          stb     vm_h
                stx     vm_tmp
                clrb                    ; a run of free pages
vma_r           stb     vm_vp
                lda     vm_n
vma_rc          cmpb    #VM_PAGES       ; off the end: no room
                bhs     vma_bad
                pshs    b
                ldx     #VM_PT
                abx
                abx
                puls    b
                tst     ,x
                bne     vma_rn
                incb
                deca
                bne     vma_rc
                ldx     vm_tmp          ; got it: the object, its pages
                lda     vm_vp
                sta     ,x
                lda     vm_n
                sta     1,x
                ldb     vm_vp
                ldx     #VM_PT
                abx
                abx
vma_m           ldd     #VP_USED*256
                std     ,x++
                dec     vm_n
                bne     vma_m
                ldb     vm_h            ; its size noted
                leax    pv_sm,pcr
                lda     pv_af,pcr
                sta     b,x
                lda     vm_h
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
vma_rn          incb                    ; past the used one
                cmpb    #VM_PAGES
                blo     vma_r
vma_bad         ldx     #INSUFF_SPACE
                orcc    #CC_C
                puls    u,pc

;----------------------------------------------------------------------
k_VMFree        pshs    u
                pshs    a               ; (2026-12-26) a big handle
                lbsr    bg_obj
                bcs     vmf_n1
                cmpb    #$FF
                lbne    vmf_big
vmf_n1          puls    a
                ldu     #VM_SS          ; a stream on it: its page forgotten
                lbsr    vmf_ss
                ldu     #VM_SS+SS_ENT
                lbsr    vmf_ss
                sta     vm_h
                lbsr    vm_obj
                bcs     vmf_x
                pshs    x
                lda     vm_h
                lbsr    bk_drop         ; its backing forgotten
                ldb     vm_h            ; small pages' slots are not 8K
                leax    pv_sm,pcr
                lda     b,x
                sta     pv_af,pcr
                clr     b,x
                puls    x
                lda     ,x
                sta     vm_vp
                lda     1,x
                sta     vm_n
                clr     1,x
vmf_l           ldb     vm_vp
                ldx     #VM_PT
                abx
                abx
                lda     ,x
                bita    #VP_RAM         ; its frame back to the pool
                beq     vmf_s
                ldb     1,x
                bsr     vm_frel
                ldb     vm_vp
                ldx     #VM_PT
                abx
                abx
                lda     ,x
vmf_s           bita    #VP_SWAP        ; its slot free again
                beq     vmf_c
                anda    #VP_HI
                ldb     1,x
                tfr     d,y
                tst     pv_af,pcr
                bne     vmf_sm
                lbsr    vm_sfree
                bra     vmf_c
vmf_sm          lbsr    vm_sfree_s
vmf_c           ldb     vm_vp
                ldx     #VM_PT
                abx
                abx
                clr     ,x
                clr     1,x
                inc     vm_vp
                dec     vm_n
                bne     vmf_l
                ldx     #0
                andcc   #~CC_C
vmf_x           puls    u,pc

vmf_big         stx     bg_e,pcr        ; its entry free, its frames let go
                clr     BG_NP,x
                clr     BG_NP+1,x
                tfr     b,a
                inca
                lbsr    bg_free
                puls    a
                lbsr    vm_obj
                clr     ,x
                clr     1,x
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

vmf_ss          cmpa    SS_H,u
                bne     vfs_x
                ldb     #$FF
                stb     SS_P,u
vfs_x           rts

; B = frame: its memory back to the pool, the entry empty
vm_frel         lda     #FR_ENT
                mul
                ldu     #VM_FR
                leau    d,u
                lda     FR_PG,u
                clrb
                tfr     d,x
                ldb     FR_SZ,u
                jsr     mm_rel
                clr     FR_PG,u
                lda     #$FF
                sta     FR_VP,u
                rts

;----------------------------------------------------------------------
k_VMUnmap       pshs    u
                pshs    x
                lbsr    vm_pte
                puls    y
                bcs     vmu_x
                lda     ,x
                anda    #~VP_MAP
                cmpy    #0
                beq     vmu_c
                ora     #VP_CHG
vmu_c           sta     ,x
                ldx     #0
                andcc   #~CC_C
vmu_x           puls    u,pc

;----------------------------------------------------------------------
k_VMMap         pshs    u
                sta     pv_mh,pcr
                lbsr    vm_pte
                lbcs    vmm_x
vmm_g           stx     vm_pp
                inc     VM_AGE
                lda     ,x
                bita    #VP_RAM
                beq     vmm_get
                ldb     1,x             ; in a frame: there it is
                lbsr    vm_fent
                lbra    vmm_on
vmm_get         ldb     pv_mh,pcr       ; its handle's size of page
                leax    pv_sm,pcr
                lda     #VM_FPG
                tst     b,x
                beq     vmm_fs
                lda     #VM_SPG
vmm_fs          lbsr    vm_frame        ; a frame for it (U its entry)
                lbcs    vmm_x
                ldx     vm_pp
                lda     ,x
                bita    #VP_SWAP
                beq     vmm_z
                anda    #VP_HI          ; from its swap slot
                ldb     1,x
                tfr     d,y
                lda     FR_PG,u
                clrb
                tfr     d,x
                clr     vm_wr
                pshs    u,y
                lbsr    vm_pio
                puls    u,y
                bcs     vmm_fail
                cmpy    #BK_SLOT        ; backed: unchanged until the
                blo     vmm_sl          ;   program says otherwise
                ldx     vm_pp
                lda     ,x
                anda    #~(VP_SWAP|VP_HI|VP_CHG)
                sta     ,x
                bra     vmm_in
vmm_sl          lbsr    vm_sfreef       ; its slot let go: the entry's second
                ldx     vm_pp           ;   byte will hold the frame, not the
                lda     ,x              ;   slot (2026-11-03: a page dropped
                anda    #~(VP_SWAP|VP_HI) ;   unchanged was read back from
                ora     #VP_CHG         ;   slot 0); written out again when
                sta     ,x              ;   it next leaves its frame
                bra     vmm_in
vmm_z           lda     FR_PG,u         ; never written: zeroed
                clrb
                tfr     d,x
                lda     FR_SZ,u
                clrb
                leay    d,x
                ldd     #0
vmm_zl          std     ,x++
                pshs    y
                cmpx    ,s++
                blo     vmm_zl
vmm_in          ldx     vm_pp           ; in its frame now
                lda     ,x
                ora     #VP_RAM
                sta     ,x
                lda     vm_fr
                sta     1,x
                lda     vm_vp
                sta     FR_VP,u
vmm_on          ldx     vm_pp           ; mapped there
                lda     ,x
                ora     #VP_MAP
                sta     ,x
                lda     VM_AGE
                sta     FR_AGE,u
                lda     FR_PG,u
                clrb
                tfr     d,y
                ldx     #0
                andcc   #~CC_C
vmm_x           puls    u,pc
vmm_fail        pshs    x               ; the frame stays free
                lda     #$FF
                sta     FR_VP,u
                puls    x
                orcc    #CC_C
                puls    u,pc

; B = frame -> U its entry, vm_fr = B
vm_fent         stb     vm_fr
                lda     #FR_ENT
                mul
                ldu     #VM_FR
                leau    d,u
                rts

;----------------------------------------------------------------------
; vm_frame: a free frame -> U its entry, vm_fr its number, carry clear.
; An empty entry with 8K from the pool (the resident deskTop goes if it
; must), else the frame whose page was mapped longest ago, its page moved
; out (written to a slot when changed or never saved).
;----------------------------------------------------------------------
vm_frame        sta     pv_fs,pcr       ; A = its size (2026-12-26)
vm_frame2       clrb                    ; a frame holding nothing
vf_e            bsr     vm_fent
                tst     FR_PG,u
                beq     vf_n
                lda     FR_VP,u
                cmpa    #$FF
                bne     vf_n
                lda     FR_SZ,u         ; of its size? else it goes back
                cmpa    pv_fs,pcr       ;   to the pool
                beq     vf_ok
                pshs    b
                lbsr    vm_frel
                puls    b
vf_n            incb
                cmpb    #VM_FRAMES
                blo     vf_e
                clrb                    ; an empty entry: 8K from the pool
vf_p            bsr     vm_fent
                tst     FR_PG,u
                beq     vf_new
                incb
                cmpb    #VM_FRAMES
                blo     vf_p
                bra     vf_old
vf_new          ldb     pv_fs,pcr
                jsr     mm_alloc
                bcc     vf_got
                tst     ft_busy         ; (2026-12-26) no room: File Tools, then
                bne     vf_e2           ;   TigerDraw, idle in the pool, go
                ldx     #ft_desc        ;   (a MOOH's pool is 16K: a big page's
                jsr     md_free         ;   frame found none beside a HyFS
                ldb     pv_fs,pcr       ;   drive's driver)
                jsr     mm_alloc
                bcc     vf_got
vf_e2           jsr     td_evict
                bcs     vf_e3
                ldb     pv_fs,pcr
                jsr     mm_alloc
                bcc     vf_got
vf_e3
                lda     dt_h            ; the resident deskTop's room (not
                cmpa    app_h           ;   while it is the one running)
                beq     vf_old
                jsr     dt_evict
                bcs     vf_old
                ldb     pv_fs,pcr
                jsr     mm_alloc
                bcs     vf_old
vf_got          tfr     x,d
                pshs    a
                ldb     vm_fr
                lbsr    vm_fent
                puls    a
                sta     FR_PG,u
                lda     pv_fs,pcr
                sta     FR_SZ,u
                lda     #$FF
                sta     FR_VP,u
vf_ok           andcc   #~CC_C
                rts
vf_old          lda     #$FF            ; the oldest frame not mapped
                sta     vm_best
                clr     vm_bage
                clrb
vf_o            lbsr    vm_fent
                tst     FR_PG,u
                beq     vf_on
                ldb     FR_VP,u
                cmpb    #FR_BIG         ; (2026-12-26) a big page: mapped
                bne     vf_rg           ;   by its record's flag
                lbsr    bg_bfe
                tst     BF_MM,y
                bne     vf_on
                bra     vf_ag
vf_rg           ldx     #VM_PT
                abx
                abx
                lda     ,x
                bita    #VP_MAP
                bne     vf_on
vf_ag           lda     VM_AGE          ; age = now - when
                suba    FR_AGE,u
                cmpa    vm_bage
                blo     vf_on
                sta     vm_bage
                lda     vm_fr
                sta     vm_best
vf_on           ldb     vm_fr
                incb
                cmpb    #VM_FRAMES
                blo     vf_o
                ldb     vm_best
                cmpb    #$FF
                lbeq    vf_none
                lbsr    vm_fent         ; move its page out
                ldb     FR_VP,u
                stb     vm_ovp
                cmpb    #FR_BIG         ; (2026-12-26) a big page: out to
                bne     vf_nbg          ;   its extent
                lbsr    bg_out
                lbcs    vf_err
                lbra    vf_free
vf_nbg          ldx     #VM_PT
                abx
                abx
                stx     vm_op
                lda     ,x
                bita    #VP_SWAP
                beq     vf_w            ; no copy yet: write
                bita    #VP_CHG
                beq     vf_drop         ; unchanged since its copy: drop
                anda    #VP_HI
                ldb     1,x
                tfr     d,y
                bra     vf_wr
vf_w            ldb     vm_ovp          ; backed: its place is fixed
                pshs    u               ; (the frame's entry kept)
                lbsr    bk_find
                puls    u
                bcs     vf_sw
                ldb     vm_ovp
                clra
                addd    #BK_SLOT
                tfr     d,y
                ldx     vm_op
                lda     ,x
                bita    #VP_CHG
                bne     vf_wr
                sty     vm_slot         ; unchanged: nothing to write
                ldd     vm_slot
                ora     #VP_USED|VP_SWAP
                std     ,x
                bra     vf_free
vf_sw           lbsr    vm_sallocf      ; a slot for it
                bcs     vf_full
vf_wr           sty     vm_slot
                lda     FR_PG,u
                clrb
                tfr     d,x
                lda     #1
                sta     vm_wr
                pshs    u
                lbsr    vm_pio
                puls    u
                bcs     vf_err
                ldx     vm_op           ; its copy is in the slot
                ldd     vm_slot
                anda    #VP_HI
                ora     #VP_USED|VP_SWAP
                sta     ,x
                stb     1,x
                bra     vf_free
vf_drop         anda    #~(VP_RAM|VP_MAP|VP_CHG)
                sta     ,x
vf_free         lda     #$FF
                sta     FR_VP,u
                lda     FR_SZ,u         ; (2026-12-26) of another size than
                cmpa    pv_fs,pcr       ;   wanted: it goes to the pool and
                beq     vf_fok          ;   the search starts again
                tfr     u,d
                subd    #VM_FR
                lsrb
                lsrb
                lbsr    vm_frel
                lbra    vm_frame2
vf_fok          andcc   #~CC_C
                rts
vf_full         ldx     #INSUFF_SPACE
                bra     vf_err
vf_none         ldx     #INSUFF_SPACE
vf_err          orcc    #CC_C
                rts

;----------------------------------------------------------------------
; Swap slots: numbered across the pool (sw_tab, in drive order), one bit
; each in VM_SB (1 = in use).
; vm_salloc -> Y = a free slot, taken; carry set if none
; vm_sfree: Y = a slot, free again
;----------------------------------------------------------------------
vm_salloc       jsr     k_VMInfo        ; r2 = slots in all
                ldy     #0
vsa_l           cmpy    <r2
                bhs     vsa_no
                cmpy    #BK_SLOT        ; (those are backed pages')
                bhs     vsa_no
                bsr     vm_sbit
                anda    ,x
                beq     vsa_got
                leay    1,y
                bra     vsa_l
vsa_got         bsr     vm_sbit
                ora     ,x
                sta     ,x
                andcc   #~CC_C
                rts
vsa_no          orcc    #CC_C
                rts
vm_sfree        cmpy    #BK_SLOT
                bhs     vsf_x
                bsr     vm_sbit
                coma
                anda    ,x
                sta     ,x
vsf_x           rts
; Y = a slot -> X its byte in VM_SB, A its bit
vm_sbit         tfr     y,d
                pshs    b
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                ldx     #VM_SB
                abx
                puls    b
                andb    #7
                lda     #$80
vsb_l           tstb
                beq     vsb_x
                lsra
                decb
                bra     vsb_l
vsb_x           rts

;----------------------------------------------------------------------
; Small pages' slots (2026-12-26): a small page (2K) takes a quarter of a
; swap slot. Its slot number is 4 x the swap slot ("carrier") + which
; quarter (0-3); the carrier is taken in VM_SB as any slot, and pv_su holds
; the quarters in use, a bit each, for the first 128 carriers (1MB of swap).
; vm_salloc_s -> Y = a free small slot, taken; carry set if none
; vm_sfree_s: Y = a small slot, free again (the carrier too, when empty)
; vm_sallocf, vm_sfreef: as vm_salloc, vm_sfree, by the frame's (U) size
; vm_pio: vm_slot_io for the frame's (U) page, Y = its slot
;----------------------------------------------------------------------
vm_sallocf      lda     FR_SZ,u
                cmpa    #VM_FPG
                lbeq    vm_salloc
vm_salloc_s     pshs    u
                leau    pv_su,pcr
                clrb
vss_l           lda     b,u
                beq     vss_n           ; (empty: a carrier of its own later)
                cmpa    #$0F
                bne     vss_c           ; a quarter free in it
vss_n           incb
                cmpb    #128
                blo     vss_l
                lbsr    vm_salloc       ; a new carrier
                bcs     vss_x
                cmpy    #128
                blo     vss_new
                lbsr    vm_sfree        ; (past the table: not that one)
                orcc    #CC_C
                bra     vss_x
vss_new         tfr     y,d             ; B = the carrier
                leau    pv_su,pcr
                clra
vss_c           pshs    b               ; the carrier, A its quarters used
                ldy     #0
                ldb     #1
vss_k           pshs    b
                bita    ,s+
                beq     vss_f
                lslb
                leay    1,y
                bra     vss_k
vss_f           pshs    b
                ora     ,s+
                ldb     ,s
                sta     b,u
                clra
                lslb
                rola
                lslb
                rola
                pshs    y
                addd    ,s++
                tfr     d,y
                leas    1,s
                andcc   #~CC_C
vss_x           puls    u,pc

vm_sfreef       lda     FR_SZ,u
                cmpa    #VM_FPG
                lbeq    vm_sfree
vm_sfree_s      cmpy    #BK_SLOT
                bhs     vsfs_x
                pshs    d,u
                tfr     y,d
                lsra
                rorb
                lsra
                rorb
                pshs    b               ; the carrier
                lda     #1              ; the quarter's bit
                tfr     y,d
                andb    #3
vsfs_k          tstb
                beq     vsfs_b
                lsla
                decb
                bra     vsfs_k
vsfs_b          coma
                ldb     ,s
                leau    pv_su,pcr
                anda    b,u
                sta     b,u
                bne     vsfs_d
                clra                    ; empty: the carrier free again
                tfr     d,y
                lbsr    vm_sfree
vsfs_d          leas    1,s
                puls    d,u
vsfs_x          rts

; U = the frame's entry
vm_pio          lda     FR_SZ,u
                cmpa    #VM_FPG
                lbeq    vm_slot_io
                sta     pv_sz,pcr       ; a small page: 8 sectors
                cmpy    #BK_SLOT
                bhs     vpi_b
                tfr     y,d             ; at its quarter of the carrier
                andb    #3
                lslb
                lslb
                lslb
                stb     pv_pc,pcr
                tfr     y,d
                lsra
                rorb
                lsra
                rorb
                tfr     d,y
                bra     vpi_g
vpi_b           clr     pv_pc,pcr
vpi_g           lda     #VM_SPG
                sta     pv_np,pcr
                lbsr    vm_sio
                pshs    cc,x
                clr     pv_sz,pcr
                puls    cc,x,pc

;----------------------------------------------------------------------
; Backed pages (2026-12-23). VMBack (2026-12-26: a call of its own, for the
; system only - a wrong run list writes over files): A = the handle (pages
; not used yet), r0 -> a request:
;   +0 the drive (0 = A), +1 the runs,
;   +2 each run: first sector (3), sectors (3), in order.
; Page p of the handle is then sectors 32p .. 32p+31 of the runs: read from
; there when mapped, written back there when changed. A run may end inside
; a page. Carry set, X = INV_RECORD (handle, pages in use, runs too short
; or past 16 bits) or INSUFF_SPACE (no entry free, or too many runs).
;----------------------------------------------------------------------
vm_back         pshs    u
                sta     vm_h
                ldu     <r0
                leau    -1,u            ; (1,u the drive, 2,u the runs)
                lbsr    vm_obj          ; X = first page, pages
                lbcs    bkb_x
                lda     ,x              ; (a big handle is not backed so)
                cmpa    #$FE
                lbeq    bkb_bad
                ldd     ,x
                sta     vm_vp
                stb     vm_n
                lda     vm_h
                lbsr    bk_drop
                ldb     vm_vp           ; every page fresh
                lda     vm_n
                sta     vm_n2
                ldx     #VM_PT
                abx
                abx
bkb_f           ldd     ,x++
                cmpa    #VP_USED
                lbne    bkb_bad
                dec     vm_n2
                bne     bkb_f
                lda     2,u             ; its runs
                lbeq    bkb_bad
                cmpa    #BK_RUNS
                lbhi    bkb_full
                leax    bk_tab,pcr      ; a free entry
                ldb     #BK_N
bkb_e           lda     BK_H,x
                cmpa    #$FF
                beq     bkb_got
                leax    BK_ENT,x
                decb
                bne     bkb_e
bkb_full        ldx     #INSUFF_SPACE
                bra     bkb_err
bkb_got         lda     1,u
                sta     BK_DRV,x
                ldb     2,u
                stb     BK_NR,x
                pshs    x               ; the entry, kept
                leax    BK_R,x
                leay    3,u
                clr     vm_tmp          ; sectors in all
                clr     vm_tmp+1
bkb_r           pshs    b
                lda     ,y              ; the high bytes: none yet
                ora     3,y
                bne     bkb_rb
                ldd     1,y
                std     ,x++
                ldd     4,y
                std     ,x++
                addd    vm_tmp
                std     vm_tmp
                bcs     bkb_rb
                leay    6,y
                puls    b
                decb
                bne     bkb_r
                ldb     vm_h            ; long enough? 32 a page, 8 if small
                leax    pv_sm,pcr
                lda     b,x
                ldb     #32
                tsta
                beq     bkb_sz
                ldb     #8
bkb_sz          lda     vm_n
                mul
                cmpd    vm_tmp
                puls    x
                bhi     bkb_bad
                lda     vm_h
                sta     BK_H,x
                ldb     vm_vp           ; each page: in its place already
                ldx     #VM_PT
                abx
                abx
                addb    #BK_SLOT&255    ; the slot's low byte
bkb_p           lda     #VP_USED|VP_SWAP|(BK_SLOT/256)
                std     ,x++
                incb
                dec     vm_n
                bne     bkb_p
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
bkb_rb          leas    3,s             ; (B and the entry)
bkb_bad         ldx     #INV_RECORD
bkb_err         orcc    #CC_C
bkb_x           puls    u,pc

; VMFlush (TIGER, 2026-12-26): A = handle: its changed pages that are in
; frames written to their runs; they stay where they are, now unchanged. A
; page still mapped counts only for what an earlier VMUnmap told. Memory
; with no backing: nothing to do. Carry set, X = the error (the pages not
; written stay changed).
k_VMFlush       pshs    u
                pshs    a               ; (2026-12-26) a big handle
                lbsr    bg_obj
                bcs     vfl_n1
                cmpb    #$FF
                beq     vfl_n1
                leas    1,s
                lbsr    bg_flush
                puls    u,pc
vfl_n1          puls    a
                sta     vm_h
                lbsr    vm_obj
                bcs     vfl_x
                ldd     ,x
                sta     vm_vp
                stb     vm_n
vfl_l           ldb     vm_vp
                lbsr    bk_find
                bcs     vfl_n
                ldx     #VM_PT
                abx
                abx
                lda     ,x
                anda    #VP_RAM|VP_CHG
                cmpa    #VP_RAM|VP_CHG
                bne     vfl_n
                stx     vm_op
                ldb     1,x             ; its frame
                lbsr    vm_fent
                ldb     vm_vp
                clra
                addd    #BK_SLOT
                tfr     d,y
                lda     FR_PG,u
                clrb
                tfr     d,x
                lda     #1
                sta     vm_wr
                lbsr    vm_pio
                bcs     vfl_x
                ldx     vm_op
                lda     ,x
                anda    #~VP_CHG
                sta     ,x
vfl_n           inc     vm_vp
                dec     vm_n
                bne     vfl_l
                ldx     #0
                andcc   #~CC_C
vfl_x           puls    u,pc

; A = a handle: its backing entry freed (all kept but X)
bk_drop         leax    bk_tab,pcr
                ldb     #BK_N
bkd_l           cmpa    BK_H,x
                bne     bkd_n
                pshs    a
                lda     #$FF
                sta     BK_H,x
                puls    a
bkd_n           leax    BK_ENT,x
                decb
                bne     bkd_l
                rts

; B = a virtual page -> carry clear, U = its handle's backing entry, A = the
; page's number in the handle; carry set if it is not backed. B kept.
bk_find         pshs    b,x
                leau    bk_tab,pcr
                lda     #BK_N
                sta     bk_c,pcr
bkf_l           lda     BK_H,u
                cmpa    #$FF
                beq     bkf_n
                lbsr    vm_obj
                bcs     bkf_n
                lda     ,s
                suba    ,x
                blo     bkf_n
                cmpa    1,x
                bhs     bkf_n
                andcc   #~CC_C
                puls    b,x,pc
bkf_n           leau    BK_ENT,u
                dec     bk_c,pcr
                bne     bkf_l
                orcc    #CC_C
                puls    b,x,pc

; D = a sector of the backing (bk_e's) -> D = its sector on the drive;
; carry set, X the error, past the runs. Y, U kept.
bk_lsn          pshs    y,u
                ldu     bk_e,pcr
                pshs    d
                lda     BK_NR,u
                sta     bk_c,pcr
                leau    BK_R,u
                puls    d
bkl_l           cmpd    2,u
                blo     bkl_in
                subd    2,u
                leau    4,u
                dec     bk_c,pcr
                bne     bkl_l
                ldx     #INV_RECORD
                orcc    #CC_C
                puls    y,u,pc
bkl_in          addd    ,u
                andcc   #~CC_C
                puls    y,u,pc

; vm_sio's backed side: Y = BK_SLOT + the page. No disk ID is checked (the
; file's owner holds it open); a floppy is mounted as the swap's is.
bk_io           pshs    y,u
                tfr     y,d
                subd    #BK_SLOT
                lbsr    bk_find
                bcs     bki_no
                stu     bk_e,pcr
                ldb     pv_sz,pcr       ; a page's sectors: 32, 8 if small
                bne     bki_p
                ldb     #32
bki_p           mul
                addb    pv_pc,pcr
                adca    #0
                std     vm_lsn
                lda     curDrive
                sta     vm_odrv
                lda     BK_DRV,u
                clr     pv_fix,pcr
                ldy     #driveType
                ldb     a,y
                andb    #$70
                beq     bki_dv
                inc     pv_fix,pcr
bki_dv          adda    #8
                jsr     k_SetDevice
                inc     bk_on,pcr
                puls    y,u
                tst     pv_fix,pcr
                lbne    vsi_ok
                jsr     rbf_mount
                lbcs    vsi_gone
                lbra    vsi_ok
bki_no          puls    y,u
                ldx     #INV_RECORD
                orcc    #CC_C
                rts
bk_on           fcb     0
bk_c            fcb     0
bk_e            fdb     0
bk_tab          fcb     $FF
                zmb     BK_ENT-1
                fcb     $FF
                zmb     BK_ENT-1
                fcb     $FF
                zmb     BK_ENT-1
                fcb     $FF
                zmb     BK_ENT-1

;----------------------------------------------------------------------
; vm_slot_io: Y = a slot, X = 8K of memory, vm_wr = 0 read / 1 write.
; Finds the swap file holding the slot, switches to its drive (its disk
; must be the one the pool saw: same ID), moves 32 sectors, and switches
; back. Carry set, X = the error.
;----------------------------------------------------------------------
vm_slot_io      clr     pv_pc,pcr       ; (0.561) the whole page: pieces 0-31
                lda     #32
                sta     pv_np,pcr
vm_sio          stx     vm_mem          ; (pv_pc, pv_np: the pieces)
                clr     bk_on,pcr
                cmpy    #BK_SLOT
                lbhs    bk_io
                ldb     moohN           ; the MOOH's blocks come first
                beq     vsi_sw
                clra
                pshs    d
                cmpy    ,s++
                bhs     vsi_ms
                lda     pv_np,pcr       ; a block: whole, or one piece
                cmpa    #32
                lbeq    vm_mooh_io
                cmpa    #VM_SPG
                beq     vm_ms
                lbra    vm_piece_mx
vm_ms           pshs    y               ; a small page: 8 pieces from
                lda     #VM_SPG         ;   pv_pc, one by one
                pshs    a
vms_l           ldy     1,s
                lbsr    vm_piece_mx
                bcs     vms_x
                ldd     vm_mem
                inca
                std     vm_mem
                inc     pv_pc,pcr
                dec     ,s
                bne     vms_l
                ldx     #0
                andcc   #~CC_C
vms_x           leas    3,s
                rts
vsi_ms          tfr     y,d             ; past them: the swap files' slots
                subb    moohN
                sbca    #0
                tfr     d,y
vsi_sw          ldx     #sw_tab         ; which file: slots in drive order
                ldb     #4
vsi_f           lda     SW_DRV,x
                bmi     vsi_n
                pshs    b
                clra
                ldb     SW_SLOTS,x
                pshs    d
                cmpy    ,s++
                puls    b
                blo     vsi_got
                pshs    b
                clra
                ldb     SW_SLOTS,x
                pshs    d
                tfr     y,d
                subd    ,s++
                tfr     d,y
                puls    b
vsi_n           leax    SW_ENT,x
                decb
                bne     vsi_f
                ldx     #INSUFF_SPACE
                orcc    #CC_C
                rts
vsi_got         stx     vm_swe          ; its first LSN: + 32 x slot
                tfr     y,d
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                addd    SW_LSN,x
                addb    pv_pc,pcr       ; (0.561) from its first piece
                adca    #0
                std     vm_lsn
vsi_go2         lda     curDrive        ; to its drive
                sta     vm_odrv
                lda     SW_DRV,x
                clr     pv_fix,pcr      ; (0.567) not a floppy (a hard drive,
                pshs    a               ;   DriveWire): its disk cannot have
                ldy     #driveType      ;   left, so neither drive is mounted
                ldb     a,y             ;   again, there or back (a floppy's
                andb    #$70            ;   LSN 0 read again meant a seek to
                puls    a               ;   track 0 at every piece: Disk Copy
                beq     vsi_dv          ;   at half speed)
                inc     pv_fix,pcr
vsi_dv          adda    #8
                jsr     k_SetDevice
                tst     pv_fix,pcr
                bne     vsi_ok
vsi_chk         jsr     rbf_mount       ; its disk still? If not (another
                bcs     vsi_ask         ;   disk, none, unreadable): asked
                ldx     vm_swe          ;   for (2026-11-02)
                ldd     curDirHead+RBF_DD_DSK
                cmpd    SW_DSK,x
                bne     vsi_ask
vsi_ok          lda     pv_np,pcr
                sta     vm_n2
vsi_l           ldd     vm_lsn
                tst     bk_on,pcr       ; backed: vm_lsn is the sector in
                beq     vsi_at          ;   the backing, found in its runs
                lbsr    bk_lsn
                bcs     vsi_d
vsi_at          ldx     vm_mem
                tst     vm_wr
                bne     vsi_w
                jsr     rbf_read_lsn
                bra     vsi_d
vsi_w           jsr     rbf_write_lsn
vsi_d           bcs     vsi_back
                ldd     vm_lsn
                addd    #1
                std     vm_lsn
                ldd     vm_mem
                inca
                std     vm_mem
                dec     vm_n2
                bne     vsi_l
                ldx     #0
                andcc   #~CC_C
                bra     vsi_back
vsi_ask         ldx     vm_swe          ; "Put back the disk that was in
                lda     SW_DRV,x        ;   drive B: it holds swapped
                leax    s_sw1,pcr       ;   memory." OK: look again;
                leay    s_sw1a,pcr      ;   Cancel: the call fails (0.740:
                leau    s_nul,pcr       ;   the drive by its device's name)
                lbsr    sn_msg
                leax    s_sw1,pcr
                stx     <a2
                leax    s_sw2,pcr
                stx     <a3
                leax    dlg_sw,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OK
                lbeq    vsi_chk
vsi_gone        ldx     #DEV_NOT_FOUND
                orcc    #CC_C
vsi_back        pshs    cc,x            ; back to the drive it was
                lda     vm_odrv
                adda    #8
                jsr     k_SetDevice
                tst     pv_fix,pcr
                bne     vsi_bx
                jsr     rbf_mount
vsi_bx          puls    cc,x,pc
dlg_sw          fcb     DEF_DB_POS|1    ; (registers a2, a3: no addresses in
                fcb     DBVARSTR,16,22  ;   it, so it works wherever the
                fcb     a2              ;   module is loaded)
                fcb     DBVARSTR,16,36
                fcb     a3
                fcb     OK,4,70
                fcb     CANCEL,16,70
                fcb     0
s_sw1           zmb     36              ; (0.740: built, sn_msg)
s_sw1a          fcn     "Put back the disk from "
s_nul           fcb     0
                include "sname.inc"
s_sw2           fcn     "it holds swapped memory."

; vm_reset: every frame back to the pool, everything empty (EnterDeskTop:
; the program that owned the pages has ended)
;----------------------------------------------------------------------
; vm_block (0.684, VMBlock): A = handle, B = page -> A = the block that
; holds it, as the window's register wants it (moohB0 added). A page
; never written is given one now (vm_salloc: a MOOH's or CoCo 3's blocks
; are the first slots). Carry set, X the error: the page is in a RAM frame
; (mapped by VMMap: use that), or its slot is a swap file's, or there is
; no block left. The Kernal's far calls map such a page straight into the
; paging window ($2000) instead of copying it to a frame.
;----------------------------------------------------------------------
vm_block        pshs    u
                lbsr    vm_pte          ; X = its entry
                bcs     vbk_x
                lda     ,x
                bita    #VP_RAM
                bne     vbk_no
                bita    #VP_SWAP
                bne     vbk_s
                pshs    x               ; never written: a slot for it
                lbsr    vm_salloc
                puls    x
                bcs     vbk_no
                tfr     y,d
                ora     ,x
                ora     #VP_SWAP
                sta     ,x
                stb     1,x
                tsta                    ; (a slot past the blocks: let go)
                anda    #VP_HI
                bne     vbk_f
                cmpb    moohN
                blo     vbk_ok
vbk_f           lda     ,x
                anda    #~(VP_SWAP|VP_HI)
                sta     ,x
                lbsr    vm_sfree
                bra     vbk_no
vbk_s           anda    #VP_HI          ; its slot: one of the blocks?
                bne     vbk_no
                ldb     1,x
                cmpb    moohN
                bhs     vbk_no
vbk_ok          tfr     b,a
                adda    moohB0
                andcc   #~CC_C
                puls    u,pc
vbk_no          ldx     #INSUFF_SPACE
                orcc    #CC_C
vbk_x           puls    u,pc

;----------------------------------------------------------------------
; vm_lvlir (0.684, VMLoadVLIR; 2026-11-21): r0 = a VLIR file's name, r1 = a table for its records' lengths
; (2 bytes a record, high first; 0: none) -> A = a handle, B = its pages:
; page i holds record i (up to 8K: a longer one is cut there), each read
; once from the disk: straight into its block through the paging window on
; a MOOH or CoCo 3 (vm_block), else through a RAM frame into its swap slot.
; Then code records are called by the far call (vmCode = the handle:
; swi3 / fcb record / fdb offset), data records read through the window or
; stream registers. Carry set, X the error (no handle kept).
;----------------------------------------------------------------------
vm_lvlir        pshs    u
                ldd     <r1
                std     vl_tab,pcr
                jsr     OpenRecordFile
                lbcs    vl_x
                lda     usedRecords
                lbeq    vl_bad
                cmpa    #64
                bls     vl_n1
                lda     #64
vl_n1           sta     vl_n,pcr
                lbsr    k_VMAlloc       ; A = the handle
                lbcs    vl_cl
                sta     vl_h,pcr
                clr     vl_i,pcr
vl_l            lda     vl_i,pcr
                jsr     PointRecord
                lbcs    vl_err
                lda     vl_h,pcr
                ldb     vl_i,pcr
                lbsr    vm_block
                bcs     vl_fr
                lbsr    vl_blk          ; (0.688) into its block, a sector at
                lbcs    vl_err          ;   a time (this module may be in the
                lbra    vl_len          ;   window: never mapped over itself)
vl_fr           lda     vl_h,pcr        ; through a frame
                ldb     vl_i,pcr
                lbsr    k_VMMap
                lbcs    vl_err
                tfr     y,x
                lbsr    vl_rd
                pshs    cc,x
                lda     vl_h,pcr
                ldb     vl_i,pcr
                ldx     #1              ; (changed: to its slot)
                lbsr    k_VMUnmap
                puls    cc,x
                lbcs    vl_err
vl_len          ldx     vl_tab,pcr      ; its length
                beq     vl_nx
                ldd     <r7
                subd    vl_base,pcr
                pshs    d
                ldb     vl_i,pcr
                lslb
                abx
                puls    d
                std     ,x
vl_nx           inc     vl_i,pcr
                lda     vl_i,pcr
                cmpa    vl_n,pcr
                lblo    vl_l
                jsr     CloseRecordFile
                lda     vl_h,pcr
                ldb     vl_n,pcr
                andcc   #~CC_C
                puls    u,pc
; vl_blk (0.688; the applications' note: the VM Manager beside a big program):
; A = the block (absolute) for the record PointRecord chose: its sectors read
; into diskBlkBuf and copied in by vm_piece_mx (piece by piece), the
; Kernal's VLIR entry for where they are (consecutive sectors, as
; ReadRecord reads them). Then <r7 - vl_base = its length (up to 8K).
vl_blk          suba    moohB0
                sta     vl_bk,pcr
                clr     vl_base,pcr
                clr     vl_base+1,pcr
                ldd     #0
                std     vl_got,pcr
                jsr     vr_ent
                bcs     vlb_x
                ldd     vr_rel
                beq     vlb_ok          ; (an empty record)
                jsr     vr_map
                bcs     vlb_x
                std     vl_lsn,pcr
                ldd     vr_len
                cmpd    #$2000
                bls     vlb_l0
                ldd     #$2000
vlb_l0          std     vl_got,pcr      ; (kept here: the reads use r7)
                std     vl_left,pcr
                clr     pv_pc,pcr
vlb_l           ldd     vl_left,pcr
                beq     vlb_ok
                ldd     vl_lsn,pcr
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                bcs     vlb_x
                ldd     vl_lsn,pcr
                addd    #1
                std     vl_lsn,pcr
                ldd     #diskBlkBuf
                std     vm_mem
                lda     #1
                sta     vm_wr
                clra
                ldb     vl_bk,pcr
                tfr     d,y
                lbsr    vm_piece_mx
                bcs     vlb_x
                inc     pv_pc,pcr
                ldd     vl_left,pcr
                subd    #256
                bhs     vlb_s
                ldd     #0
vlb_s           std     vl_left,pcr
                bra     vlb_l
vlb_ok          ldd     vl_got,pcr
                std     <r7
                andcc   #~CC_C
vlb_x           rts
vl_got          fdb     0
vl_bk           fcb     0
vl_lsn          fdb     0
vl_left         fdb     0

vl_rd           stx     <r7             ; X = where: the record read there
                stx     vl_base,pcr
                ldd     #$2000
                std     <r2
                jmp     ReadRecord
vl_bad          ldx     #INV_RECORD
vl_cl           pshs    x
                jsr     CloseRecordFile
                puls    x
vl_x            pshs    x
; (0.710) it failed and no handle is held (a stock 64K without a swap file:
; TigerWRITE 0.045 asks at start): this module lets itself go, so it does
; not sit in the pool beside the program (23 pages: the File Selector then
; had no room). Read again when next called. Its code runs on to the
; return: nothing is allocated before it. (In a block: md_free keeps it.)
                ldx     #VM_OBJ
vnv_l           tst     1,x
                bne     vnv_x
                leax    2,x
                cmpx    #VM_OBJ+VM_OBJS*2
                blo     vnv_l
                lbsr    vm_reset
                ldx     #vm_desc
                jsr     md_free
vnv_x           puls    x
                orcc    #CC_C
                puls    u,pc
vl_err          pshs    x
                jsr     CloseRecordFile
                lda     vl_h,pcr
                lbsr    k_VMFree
                puls    x
                bra     vl_x
vl_tab          fdb     0
vl_base         fdb     0
vl_n            fcb     0
vl_h            fcb     0
vl_i            fcb     0
vl_w3           fcb     0

vm_reset        leax    bk_tab,pcr      ; nothing backed
                ldb     #BK_N
                lda     #$FF
vmr_bk          sta     BK_H,x
                leax    BK_ENT,x
                decb
                bne     vmr_bk
                clrb
vmr_l           pshs    b
                lbsr    vm_fent
                tst     FR_PG,u
                beq     vmr_n
                ldb     ,s
                lbsr    vm_frel
vmr_n           puls    b
                incb
                cmpb    #VM_FRAMES
                blo     vmr_l
vm_clr          leax    pv_sm,pcr       ; (2026-12-26) no small handles
                ldb     #16+128+32+24+4+1 ;   or quarters, 8K slots; (2026-12-26)
                                        ;   no big handles
vmi_s           clr     ,x+
                decb
                bne     vmi_s
                clr     pv_sz,pcr
                ldx     #VM_PT          ; everything empty
vmi_c           clr     ,x+
                cmpx    #VM_END
                blo     vmi_c
                ldx     #VM_FR          ; frames: no page in them
                ldb     #VM_FRAMES
vmi_f           lda     #$FF
                sta     FR_VP,x
                leax    FR_ENT,x
                decb
                bne     vmi_f
                sta     VM_SS+SS_P      ; the streams: nothing mapped
                sta     VM_SS+SS_ENT+SS_P
                ldx     #VM_WC          ; the windows: nothing
                ldb     #4
vmi_w           sta     ,x+
                decb
                bne     vmi_w
                rts

;----------------------------------------------------------------------
; The stream registers (docs/virtual-memory.md section 10): v0 and v1 in
; the direct page, each a VM handle and a 24-bit byte position. The page
; the position falls in is mapped and stays mapped (VM_SS: which, where,
; written to) until the position leaves it or VFlush; then it is unmapped,
; marked changed if written. Two streams on the same page share it.
;
; VGetByte (TIGER): X = v0 or v1 -> A = the byte, the position + 1
; VPutByte (TIGER): X = v0 or v1, A = a byte: stored, the position + 1
; VRead    (TIGER): X = v0 or v1, r0 = where to, r1 = count: copied out
;                   (r0 past them, r1 0, the position + count)
; VWrite   (TIGER): the same into the stream from r0
; VFlush   (TIGER): X = v0 or v1: its page unmapped (before VMFree is not
;                   needed; before the program ends, EnterDeskTop does it)
; Carry set, X = the error: INV_RECORD past the handle's pages or no such
; handle, INV_PARAM X not a stream register; VMMap's errors.
; r0-r4 may change (a page from swap is read with the disk calls).
;----------------------------------------------------------------------
SS_H            equ     0               ; a stream's state: the handle,
SS_P            equ     1               ;   the page mapped ($FF none),
SS_A            equ     2               ;   its address,
SS_D            equ     4               ;   written to
SS_ENT          equ     5

vs_get          pshs    b,y,u
                lbsr    vs_st
                bcs     vg_x
                lbsr    vs_at
                bcs     vg_x
                lda     ,y
                pshs    a
                ldd     #1
                lbsr    vs_adv
                puls    a
                andcc   #~CC_C
vg_x            puls    b,y,u,pc

vs_put          pshs    d,y,u
                lbsr    vs_st
                bcs     vp_x
                lbsr    vs_at
                bcs     vp_x
                lda     ,s
                sta     ,y
                lda     SS_D,u          ; (written: bit 0; 0.561)
                ora     #1
                sta     SS_D,u
                ldd     #1
                lbsr    vs_adv
                andcc   #~CC_C
vp_x            puls    d,y,u,pc

vs_read         pshs    d,y,u
                clra
                bra     vs_blk
vs_write        pshs    d,y,u
                lda     #1
vs_blk          pshs    a               ; (0 read, 1 write)
                lbsr    vs_st
                bcs     vb_e
                ldd     <r0             ; the place and count on the stack:
                pshs    d               ;   mapping a page from swap uses
                ldd     <r1             ;   the disk calls, which use r0-r4
                pshs    d               ; count 0, place 2, mode 4
vb_l            ldd     ,s
                beq     vb_ok
                lbsr    vs_at           ; Y = the place, D = left in its page
                bcs     vb_e2
                cmpd    ,s
                bls     vb_n
                ldd     ,s
vb_n            pshs    d               ; this much now
                pshs    x,u             ; X 0, U 2, n 4, count 6, place 8,
                ldx     8,s             ;   mode 10
                ldu     4,s
                tst     10,s
                bne     vb_w
vb_r            lda     ,y+
                sta     ,x+
                leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     vb_r
                bra     vb_d
vb_w            lda     ,x+
                sta     ,y+
                leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     vb_w
vb_d            stx     8,s
                puls    x,u
                lda     6,s             ; written: the page changed
                beq     vb_c
                ora     SS_D,u
                sta     SS_D,u
vb_c            ldd     2,s
                subd    ,s
                std     2,s
                puls    d
                bsr     vs_adv
                bra     vb_l
vb_ok           ldd     2,s
                std     <r0
                ldd     #0
                std     <r1
                leas    5,s
                andcc   #~CC_C
                puls    d,y,u,pc
vb_e2           ldd     2,s             ; (r0, r1: how far it got)
                std     <r0
                ldd     ,s
                std     <r1
                leas    4,s
vb_e            leas    1,s
                orcc    #CC_C
                puls    d,y,u,pc

vs_flush        pshs    d,y,u
                bsr     vs_st
                bcs     vf_x
                lbsr    vs_drop
                andcc   #~CC_C
vf_x            puls    d,y,u,pc

; X = a stream register -> U its state; carry set if X is not one
vs_st           ldu     #VM_SS
                cmpx    #v0
                beq     vst_ok
                leau    SS_ENT,u
                cmpx    #v1
                beq     vst_ok
                ldx     #INV_PARAM
                orcc    #CC_C
                rts
vst_ok          andcc   #~CC_C
                rts

; X, U = a stream: D bytes on
vs_adv          addd    2,x
                std     2,x
                bcc     vsa_x
                inc     1,x
vsa_x           rts

; X, U = a stream: its position's page mapped -> Y = the byte there, D =
; the bytes from there to the page's end; carry set, X = the error
vs_at           lda     1,x             ; the page: position / 8K
                ldb     2,x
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
                lbne    vat_bad
                pshs    b
                cmpb    SS_P,u
                bne     vat_map
                lda     ,x
                cmpa    SS_H,u
                bne     vat_map
                tst     SS_D,u
                bpl     vat_got         ; in a frame
                lda     2,x             ; (0.561) a piece: the same one?
                anda    #$1F
                lsla
                pshs    a
                lda     SS_D,u
                anda    #$3E
                cmpa    ,s+
                beq     vat_pg
                bsr     vs_drop         ; another piece of the same page:
                bra     vat_pc          ;   still no frame to try
vat_map         bsr     vs_drop
                tst     sw_nf,pcr       ; (0.697) the sliding text: pieces
                bne     vat_pc          ;   only, no frame taken from the pool
                pshs    x,u
                lda     ,x
                ldb     4,s
                lbsr    k_VMMap
                bcs     vat_nf
                puls    x,u
                sty     SS_A,u
                lda     ,x
                sta     SS_H,u
                lda     ,s
                sta     SS_P,u
                clr     SS_D,u
vat_got         leas    1,s
                lda     2,x             ; the offset in it
                anda    #$1F
                ldb     3,x
                ldy     SS_A,u
                leay    d,y
                pshs    d
                ldd     #$2000
                subd    ,s++
                andcc   #~CC_C
                rts
vat_nf          cmpx    #INSUFF_SPACE   ; (0.561) no frame free: the page a
                bne     vat_e           ;   piece at a time instead
                puls    x,u
vat_pc          bsr     vs_piece
                bcs     vat_e1
vat_pg          leas    1,s             ; Y = the byte in its piece, D = to
                clra                    ;   the piece's end
                ldb     3,x
                ldy     SS_A,u
                leay    d,y
                pshs    d
                ldd     #256
                subd    ,s++
                andcc   #~CC_C
                rts
vat_e1          leas    1,s
                orcc    #CC_C
                rts
vat_e           leas    5,s
                orcc    #CC_C
                rts
vat_bad         ldx     #INV_RECORD
                orcc    #CC_C
                rts

; U = a stream: its page unmapped (changed if written), unless the other
; stream is on the same page (it takes the written flag); X kept
vs_drop         lda     SS_P,u
                cmpa    #$FF
                beq     vsd_x
                tst     SS_D,u          ; (0.561) a piece: written back if
                bmi     vsd_pc          ;   it was written to
                pshs    x
                ldy     #VM_SS
                cmpu    #VM_SS
                bne     vsd_o
                leay    SS_ENT,y
vsd_o           cmpa    SS_P,y
                bne     vsd_u
                ldb     SS_H,u
                cmpb    SS_H,y
                bne     vsd_u
                lda     SS_D,u
                ora     SS_D,y
                sta     SS_D,y
                bra     vsd_n
vsd_u           ldb     SS_D,u
                clra
                tfr     d,x
                lda     SS_H,u
                ldb     SS_P,u
                pshs    u
                lbsr    k_VMUnmap
                puls    u
vsd_n           lda     #$FF
                sta     SS_P,u
                puls    x
vsd_x           rts

vsd_pc          pshs    x,y
                lda     SS_D,u
                bita    #1
                beq     vsd_pn
                pshs    u
                lbsr    vs_wpiece
                puls    u
vsd_pn          lda     #$FF
                sta     SS_P,u
                puls    x,y,pc

;----------------------------------------------------------------------
; (0.561) Streams without a frame (2026-11-10: every program VM
; and swap compliant). Beside the deskTop on a CoCo 2 no 8K is free for a
; frame, so VMMap fails; the stream then holds one 256-byte piece of the
; page in its own buffer (PV_BUF: v0's, then v1's) instead, read from the
; page's MOOH block or swap slot (zeros if it was never written), and
; written back when the stream leaves it or VFlush. SS_D in this mode:
; bit 7 set, bits 1-5 the piece, bit 0 written. VMMap on a page a stream
; holds a piece of, at the same time, sees the slot as it was.
;----------------------------------------------------------------------
; vs_piece: X = a stream, U its state, the page at 2,s (vs_at's): its
; piece in the stream's buffer; carry set, X the error
vs_piece        pshs    x,u             ; (the page now at 6,s)
                ldy     #VM_SS          ; the other stream on a piece of the
                cmpu    #VM_SS          ;   same page: written back first
                bne     vsp_o
                leay    SS_ENT,y
vsp_o           tst     SS_D,y
                bpl     vsp_b
                lda     SS_P,y
                cmpa    6,s
                bne     vsp_b
                lda     SS_H,y
                cmpa    ,x
                bne     vsp_b
                tfr     y,u
                bsr     vs_drop
                ldu     2,s
                ldx     ,s
vsp_b           leay    PV_BUF,pcr      ; its buffer
                cmpu    #VM_SS
                beq     vsp_y
                leay    256,y
vsp_y           sty     SS_A,u
                lda     ,x
                sta     SS_H,u
                lda     6,s
                sta     SS_P,u
                lda     2,x             ; the piece: position / 256 in the page
                anda    #$1F
                sta     pv_pc,pcr
                lsla
                ora     #$80
                sta     SS_D,u
                lda     ,x              ; where the page is
                ldb     6,s
                lbsr    vm_pte
                bcs     vsp_e
                lda     ,x
                bita    #VP_SWAP
                beq     vsp_z
                anda    #VP_HI          ; in a slot: the piece read
                ldb     1,x
                tfr     d,y
                ldx     SS_A,u
                clr     vm_wr
                lda     #1
                sta     pv_np,pcr
                lbsr    vm_sio
                bcs     vsp_e
                bra     vsp_ok
vsp_z           ldx     SS_A,u          ; never written: zeros
                clrb
vsp_zl          clr     ,x+
                decb
                bne     vsp_zl
vsp_ok          andcc   #~CC_C
                puls    x,u,pc
vsp_e           ldu     2,s             ; (the stream holds nothing)
                lda     #$FF
                sta     SS_P,u
                stx     ,s
                orcc    #CC_C
                puls    x,u,pc

; vs_wpiece: U = a stream holding a written piece: it into the page's slot.
; A page never written gets a slot first, its other 31 pieces zeros.
vs_wpiece       lda     SS_D,u
                anda    #$3E
                lsra
                sta     pv_pc,pcr
                sta     pv_wp,pcr
                lda     #1
                sta     pv_np,pcr
                lda     SS_H,u
                ldb     SS_P,u
                lbsr    vm_pte
                bcs     vpw_x
                stx     vm_pp
                lda     ,x
                bita    #VP_SWAP
                beq     vpw_new
                anda    #VP_HI          ; its slot: the piece written there
                ldb     1,x
                tfr     d,y
                bra     vpw_io
vpw_new         pshs    u               ; a new slot
                lbsr    vm_salloc
                puls    u
                bcs     vpw_full
                sty     vm_slot
                bsr     vpw_io          ; this piece, then zeros (this one's
                bcs     vpw_free        ;   buffer, written already) to the
                ldx     SS_A,u          ;   others
                clrb
vpw_zb          clr     ,x+
                decb
                bne     vpw_zb
                clr     pv_pc,pcr
vpw_zl          lda     pv_pc,pcr
                cmpa    pv_wp,pcr
                beq     vpw_zn
                ldy     vm_slot
                bsr     vpw_io
                bcs     vpw_free
vpw_zn          inc     pv_pc,pcr
                lda     pv_pc,pcr
                cmpa    #32
                blo     vpw_zl
                ldx     vm_pp           ; the page is in the slot now
                ldd     vm_slot
                anda    #VP_HI
                ora     #VP_USED|VP_SWAP
                sta     ,x
                stb     1,x
                andcc   #~CC_C
vpw_x           rts
vpw_full        ldx     #INSUFF_SPACE
                orcc    #CC_C
                rts
vpw_free        pshs    x
                ldy     vm_slot
                lbsr    vm_sfree
                puls    x
                orcc    #CC_C
                rts
; Y = a slot, U = the stream: its buffer to piece pv_pc
vpw_io          ldx     SS_A,u
                lda     #1
                sta     vm_wr
                pshs    u
                lbsr    vm_sio
                puls    u
                rts

;----------------------------------------------------------------------
; Sliding text (0.689; 2026-11-22 Sliding" memory windows taken care of so that programs dont need so much
; ram"). A program's data - a document, a BASIC program's text, a story
; file - kept in a VM handle's 8K pages, the program holding only a small
; window of its own (what it reads with SWRead). The text is chunks in page
; order of the record's table: each chunk one page with 0-8K used; an
; insert shifts only its chunk's bytes (a full one split into a free page),
; a delete likewise (an emptied chunk's page freed). On a MOOH or CoCo 3
; the pages are blocks; on a stock 64K, swap (VM's own rules).
;
; The record (the program's, SW_TAB + 3 x pages bytes):
SW_H            equ     0               ;   the VM handle
SW_NP           equ     1               ;   its pages
SW_NC           equ     2               ;   chunks in use (1 up)
SW_POS          equ     3               ;   the position (3 bytes, high first)
SW_LEN          equ     6               ;   the length (3 bytes)
SW_TAB          equ     9               ;   NC chunks (page, used: 2 bytes),
                                        ;   then the NP - NC free pages
; SWOpen   X = a record, A = pages (1-64): an empty text, position 0
; SWRead   X = a record, r0 = where to, r1 = how many: copied from the
;          position on (r0 past them, the position + n; r1 = what was not
;          there: past the end)
; SWInsert X = a record, r0 = the bytes, r1 = how many: put in at the
;          position, the position past them
; SWDelete X = a record, r1 = how many: taken out at the position
; SWPack   X = a record (0.697): neighbouring chunks that fit in one page
;          merged, the pages freed (the text and the position as they were)
; SWLoad   X = a record (0.697): the open record file's current record
;          (PointRecord's) put in at the position, the position past it;
;          r1 = its length. Saving the other way: WriteRecord with r7 =
;          $FFFF (File Tools: r2 bytes from the position of the sliding
;          text at r6, through a 256-byte buffer of the program's at r5)
; Carry set, X = the error (INSUFF_SPACE: no page free). r0-r4 may change.
; The program's own stream register v1 is kept (borrowed inside).
;----------------------------------------------------------------------
sw_open         stx     sw_rec,pcr
                pshs    a
                lbsr    k_VMAlloc       ; A = the handle
                puls    b
                bcs     swo_x
                ldu     sw_rec,pcr
                sta     SW_H,u
                stb     SW_NP,u
                lda     #1
                sta     SW_NC,u
                clra
                clrb
                std     SW_POS,u
                std     SW_POS+2,u      ; (POS 3, LEN 3: 6 bytes)
                std     SW_LEN+1,u
                ldb     SW_NP,u
                leax    SW_TAB,u        ; each page: (page, 0)
swo_l           sta     ,x+
                clr     ,x+
                clr     ,x+
                inca
                decb
                bne     swo_l
                andcc   #~CC_C
swo_x           rts

; the entry and exit of the others: the program's v1 kept
sw_in           stx     sw_rec,pcr
                ldd     v1
                std     sw_v1,pcr
                ldd     v1+2
                std     sw_v1+2,pcr
                ldd     <r0
                std     sw_buf,pcr
                ldd     <r1
                std     sw_cnt,pcr
                rts
sw_out          pshs    cc,x
                ldx     #v1
                lbsr    vs_flush        ; (its page written back)
                ldd     sw_v1,pcr
                std     v1
                ldd     sw_v1+2,pcr
                std     v1+2
                ldd     sw_buf,pcr
                std     <r0
                ldd     sw_cnt,pcr
                std     <r1
                puls    cc,x,pc

; SWRead
sw_read         bsr     sw_in
srd_l           ldd     sw_cnt,pcr
                beq     srd_ok
                lbsr    sw_loc
                bcs     srd_ok
                ldd     sw_u,pcr        ; this chunk's from the position
                subd    sw_o,pcr
                beq     srd_ok          ; (the end)
                cmpd    sw_cnt,pcr
                bls     srd_n
                ldd     sw_cnt,pcr
srd_n           std     sw_k,pcr
                clr     sw_wr,pcr
                ldd     sw_o,pcr
                ldx     sw_buf,pcr
                ldy     sw_k,pcr
                lbsr    sw_io
                bcs     srd_e
                ldd     sw_k,pcr
                lbsr    sw_step
                bra     srd_l
srd_ok          andcc   #~CC_C
srd_e           bra     sw_out
; sw_step: D bytes done: the buffer, the count, the position
sw_step         pshs    d
                addd    sw_buf,pcr
                std     sw_buf,pcr
                ldd     sw_cnt,pcr
                subd    ,s
                std     sw_cnt,pcr
                puls    d
sw_padd         ldu     sw_rec,pcr      ; the position + D
                addd    SW_POS+1,u
                std     SW_POS+1,u
                bcc     spa_x
                inc     SW_POS,u
spa_x           rts
; the length + D (sw_ladd) or - D (sw_lsub)
sw_ladd         ldu     sw_rec,pcr
                addd    SW_LEN+1,u
                std     SW_LEN+1,u
                bcc     sla_x
                inc     SW_LEN,u
sla_x           rts
sw_lsub         ldu     sw_rec,pcr
                pshs    d
                ldd     SW_LEN+1,u
                subd    ,s++
                std     SW_LEN+1,u
                bcc     sls_x
                dec     SW_LEN,u
sls_x           rts

; SWInsert
sw_ins          lbsr    sw_in
sin_l           ldd     sw_cnt,pcr      ; 256 at most a step
                beq     sin_ok
                cmpd    #256
                bls     sin_1
                ldd     #256
sin_1           std     sw_n,pcr
                lbsr    sw_loc
                bcs     sin_e
                ldd     sw_u,pcr        ; room in its chunk?
                addd    sw_n,pcr
                cmpd    #$2000
                bhi     sin_sp
sin_put         lbsr    sw_shup         ; [o,u) up by n, the bytes at o
                bcs     sin_e
                lda     #1
                sta     sw_wr,pcr
                ldd     sw_o,pcr
                ldx     sw_buf,pcr
                ldy     sw_n,pcr
                lbsr    sw_io
                bcs     sin_e
                ldy     sw_ent,pcr      ; its chunk the longer
                ldd     1,y
                addd    sw_n,pcr
                std     1,y
                ldd     sw_n,pcr
                lbsr    sw_ladd
                ldd     sw_n,pcr
                lbsr    sw_step
                bra     sin_l
sin_ok          andcc   #~CC_C
sin_e           lbra    sw_out
sin_sp          ldu     sw_rec,pcr      ; full: a free page
                lda     SW_NC,u
                cmpa    SW_NP,u
                lbhs    sin_full
                ldd     sw_o,pcr
                bne     sin_s2
                ldb     sw_c,pcr        ; at its start: a new empty chunk
                ldy     #0              ;   before it, the bytes there
                lbsr    sw_tins
                stb     sw_p,pcr
                stx     sw_ent,pcr      ; (the new chunk is the one)
                ldd     #0
                std     sw_u,pcr
                lbra    sin_put
sin_s2          ldb     sw_c,pcr        ; else split at o: [o,u) into a new
                incb                    ;   chunk after it
                ldy     sw_u,pcr
                pshs    y
                ldd     ,s
                subd    sw_o,pcr
                tfr     d,y
                ldb     sw_c,pcr
                incb
                lbsr    sw_tins         ; B = the new page
                stb     sw_f,pcr
                puls    y
                lbsr    sw_mvout        ; (p, [o,u)) -> (f, 0)
                bcs     sin_e
                ldy     sw_ent,pcr      ; the old chunk ends at o (sw_tins
                ldd     sw_o,pcr        ;   left it in place)
                std     1,y
                std     sw_u,pcr
                addd    sw_n,pcr        ; the bytes: at its end if they fit,
                cmpd    #$2000          ;   else at the new one's start
                lbls    sin_put
                leay    3,y
                sty     sw_ent,pcr
                lda     sw_f,pcr
                sta     sw_p,pcr
                ldd     1,y
                std     sw_u,pcr
                ldd     #0
                std     sw_o,pcr
                lbra    sin_put
sin_full        ldx     #INSUFF_SPACE
                orcc    #CC_C
                lbra    sw_out

; SWDelete
sw_del          lbsr    sw_in
sdl_l           ldd     sw_cnt,pcr
                beq     sdl_ok
                lbsr    sw_loc
                bcs     sdl_ok
                ldd     sw_u,pcr
                subd    sw_o,pcr
                beq     sdl_ok          ; (the end)
                cmpd    sw_cnt,pcr
                bls     sdl_1
                ldd     sw_cnt,pcr
sdl_1           std     sw_k,pcr
                lbsr    sw_shdn         ; [o+k,u) down to o
                bcs     sdl_e
                ldy     sw_ent,pcr
                ldd     1,y
                subd    sw_k,pcr
                std     1,y
                bne     sdl_n
                ldu     sw_rec,pcr      ; emptied: its page free (not the
                lda     SW_NC,u         ;   last chunk)
                cmpa    #1
                beq     sdl_n
                ldb     sw_c,pcr
                lbsr    sw_tdel
sdl_n           ldd     sw_k,pcr
                lbsr    sw_lsub
                ldd     sw_cnt,pcr
                subd    sw_k,pcr
                std     sw_cnt,pcr
                bra     sdl_l
sdl_ok          andcc   #~CC_C
sdl_e           lbra    sw_out

; SWPack (0.697)
sw_pack         lbsr    sw_in
                clr     sw_c,pcr
spk_l           ldu     sw_rec,pcr
                lda     sw_c,pcr
                inca
                cmpa    SW_NC,u
                lbhs    spk_ok
                ldb     sw_c,pcr        ; chunks c and c+1
                lda     #3
                mul
                leay    SW_TAB,u
                leay    d,y
                sty     sw_ent,pcr
                ldd     1,y
                std     sw_o,pcr        ; (where c+1's bytes go)
                addd    4,y
                cmpd    #$2000
                bhi     spk_n
                ldd     4,y
                std     sw_t,pcr
                ldd     #0
                std     sw_e,pcr
spk_m           ldd     sw_t,pcr        ; 256 at most a step
                subd    sw_e,pcr
                beq     spk_d
                cmpd    #256
                bls     spk_1
                ldd     #256
spk_1           std     sw_m,pcr
                ldy     sw_ent,pcr
                lda     3,y             ; from c+1
                sta     sw_p,pcr
                ldd     sw_e,pcr
                lbsr    sw_tread
                bcs     spk_x
                ldy     sw_ent,pcr
                lda     ,y              ; to c, after its bytes
                sta     sw_p,pcr
                ldd     sw_o,pcr
                addd    sw_e,pcr
                lbsr    sw_twrite
                bcs     spk_x
                ldd     sw_e,pcr
                addd    sw_m,pcr
                std     sw_e,pcr
                bra     spk_m
spk_d           ldy     sw_ent,pcr      ; c the longer, c+1 gone
                ldd     1,y
                addd    4,y
                std     1,y
                ldb     sw_c,pcr
                incb
                lbsr    sw_tdel
                lbra    spk_l           ; (c again: the next may fit too)
spk_n           inc     sw_c,pcr
                lbra    spk_l
spk_ok          andcc   #~CC_C
spk_x           lbra    sw_out

; SWLoad (0.697): the record's sectors read into sw_ld, each put in by
; SWInsert (its own v1 and r0-r1 kept, so ours are set each time)
sw_load         stx     sw_lr,pcr
                ldd     <r0
                std     sw_l0,pcr
                ldd     #0
                std     sw_ln,pcr
                tst     f_vlir_open
                beq     sld_no
                jsr     vr_ent
                bcs     sld_x
                ldd     vr_rel
                beq     sld_ok          ; (an empty record)
                jsr     vr_map
                bcs     sld_x
                std     sw_ll,pcr
                ldd     vr_len
                std     sw_lt,pcr
sld_l           ldd     sw_lt,pcr
                beq     sld_ok
                ldd     sw_ll,pcr
                leax    sw_ld,pcr
                jsr     rbf_read_lsn
                bcs     sld_x
                ldd     sw_ll,pcr
                addd    #1
                std     sw_ll,pcr
                ldd     sw_lt,pcr       ; this sector's bytes
                cmpd    #256
                bls     sld_1
                ldd     #256
sld_1           std     <r1
                pshs    d
                ldd     sw_lt,pcr
                subd    ,s
                std     sw_lt,pcr
                ldd     sw_ln,pcr
                addd    ,s++
                std     sw_ln,pcr
                leax    sw_ld,pcr
                stx     <r0
                ldx     sw_lr,pcr
                lbsr    sw_ins
                bcc     sld_l
                bra     sld_x
sld_no          ldx     #UNOPENED_VLIR
                orcc    #CC_C
                bra     sld_x
sld_ok          andcc   #~CC_C
sld_x           pshs    cc
                ldd     sw_l0,pcr
                std     <r0
                ldd     sw_ln,pcr
                std     <r1
                puls    cc,pc
sw_lr           fdb     0
sw_l0           fdb     0
sw_ln           fdb     0
sw_ll           fdb     0
sw_lt           fdb     0

; sw_loc: the position -> sw_c its chunk, sw_ent its entry, sw_p its page,
; sw_o the offset in it, sw_u its bytes. At the length: the last chunk's
; end. Carry set past it.
sw_loc          ldu     sw_rec,pcr
                lda     SW_POS,u
                sta     sw_rh,pcr
                ldd     SW_POS+1,u
                std     sw_rl,pcr
                clr     sw_c,pcr
                leay    SW_TAB,u
slc_l           lda     sw_c,pcr
                cmpa    SW_NC,u
                bhs     slc_e
                tst     sw_rh,pcr
                bne     slc_s
                ldd     sw_rl,pcr
                cmpd    1,y
                blo     slc_f
slc_s           ldd     sw_rl,pcr
                subd    1,y
                std     sw_rl,pcr
                bcc     slc_n
                dec     sw_rh,pcr
slc_n           leay    3,y
                inc     sw_c,pcr
                bra     slc_l
slc_e           tst     sw_rh,pcr       ; all passed: at the end exactly?
                bne     slc_b
                ldd     sw_rl,pcr
                bne     slc_b
                dec     sw_c,pcr
                leay    -3,y
                ldd     1,y
                std     sw_rl,pcr
slc_f           ldd     sw_rl,pcr
                std     sw_o,pcr
                lda     ,y
                sta     sw_p,pcr
                ldd     1,y
                std     sw_u,pcr
                sty     sw_ent,pcr
                andcc   #~CC_C
                rts
slc_b           ldx     #INV_PARAM
                orcc    #CC_C
                rts

; sw_tins: B = an index, Y = the bytes used -> a free page (the first after
; the chunks) made the chunk at B, those from B on moved up; B = its page.
; sw_ent re-pointed if it moved.
sw_tins         ldu     sw_rec,pcr
                pshs    b,y
                lda     SW_NC,u         ; the free page's entry: NC
                ldb     #3
                mul
                leax    SW_TAB,u
                leax    d,x
                lda     ,x              ; (its page)
                pshs    a
sti_l           ldb     1,s             ; entries NC-1 .. B up by 3
                lda     #3
                mul
                leay    SW_TAB,u
                leay    d,y
                pshs    y
                cmpx    ,s++
                bls     sti_d
                ldd     -3,x
                std     ,x
                lda     -1,x
                sta     2,x
                leax    -3,x
                bra     sti_l
sti_d           puls    a               ; there: (page, used)
                sta     ,x
                ldd     1,s
                std     1,x
                inc     SW_NC,u
                ldb     ,s              ; (the old entry moved up by one if
                cmpb    sw_c,pcr        ;   it was at B or past it)
                bhi     sti_x
                ldy     sw_ent,pcr
                leay    3,y
                sty     sw_ent,pcr
sti_x           lda     ,x
                leas    3,s
                tfr     a,b
                rts
; sw_tdel: B = a chunk's index: its entry out, its page to the free ones
sw_tdel         ldu     sw_rec,pcr
                lda     #3
                mul
                leax    SW_TAB,u
                leax    d,x
                lda     ,x              ; (its page)
                pshs    a
                lda     SW_NC,u
                ldb     #3
                mul
                leay    SW_TAB,u
                leay    d,y             ; Y = the end of the chunks
std_l           leax    3,x
                pshs    x
                cmpy    ,s++
                bls     std_d
                ldd     ,x
                std     -3,x
                lda     2,x
                sta     -1,x
                bra     std_l
std_d           puls    a               ; the last chunk's place: its page,
                sta     -3,y            ;   free now
                dec     SW_NC,u
                rts

; sw_shup: in chunk sw_p, [sw_o, sw_u) up by sw_n (from its end down)
sw_shup         ldd     sw_u,pcr
                std     sw_e,pcr
ssu_l           ldd     sw_e,pcr
                subd    sw_o,pcr
                beq     ssu_ok
                cmpd    #256
                bls     ssu_1
                ldd     #256
ssu_1           std     sw_m,pcr
                ldd     sw_e,pcr
                subd    sw_m,pcr
                std     sw_e,pcr
                lbsr    sw_tread        ; (p, e) -> tmp
                bcs     ssu_x
                ldd     sw_e,pcr
                addd    sw_n,pcr
                lbsr    sw_twrite       ; tmp -> (p, e + n)
                bcs     ssu_x
                bra     ssu_l
ssu_ok          andcc   #~CC_C
ssu_x           rts
; sw_shdn: in chunk sw_p, [sw_o + sw_k, sw_u) down to sw_o
sw_shdn         ldd     sw_o,pcr
                addd    sw_k,pcr
                std     sw_e,pcr
ssd_l           ldd     sw_u,pcr
                subd    sw_e,pcr
                beq     ssu_ok
                cmpd    #256
                bls     ssd_1
                ldd     #256
ssd_1           std     sw_m,pcr
                ldd     sw_e,pcr
                lbsr    sw_tread
                bcs     ssu_x
                ldd     sw_e,pcr
                subd    sw_k,pcr
                lbsr    sw_twrite
                bcs     ssu_x
                ldd     sw_e,pcr
                addd    sw_m,pcr
                std     sw_e,pcr
                bra     ssd_l
; sw_mvout: (sw_p, [sw_o, Y)) to (sw_f, 0)
sw_mvout        sty     sw_t,pcr
                ldd     sw_o,pcr
                std     sw_e,pcr
smo_l           ldd     sw_t,pcr
                subd    sw_e,pcr
                beq     ssu_ok
                cmpd    #256
                bls     smo_1
                ldd     #256
smo_1           std     sw_m,pcr
                ldd     sw_e,pcr
                bsr     sw_tread
                bcs     ssu_x
                lda     sw_p,pcr        ; (the new page for the write)
                pshs    a
                lda     sw_f,pcr
                sta     sw_p,pcr
                ldd     sw_e,pcr
                subd    sw_o,pcr
                bsr     sw_twrite
                puls    a
                sta     sw_p,pcr
                lbcs    ssu_x
                ldd     sw_e,pcr
                addd    sw_m,pcr
                std     sw_e,pcr
                bra     smo_l
; sw_tread / sw_twrite: D = an offset in page sw_p: sw_m bytes to / from
; sw_tmp
sw_tread        clr     sw_wr,pcr
                bra     swt_g
sw_twrite       pshs    a
                lda     #1
                sta     sw_wr,pcr
                puls    a
swt_g           leax    sw_tmp,pcr
                ldy     sw_m,pcr
; sw_io: page sw_p, offset D, X = the buffer, Y = how many, sw_wr 0 read /
; 1 write: through v1 (the stream registers)
sw_io           pshs    d
                ldu     sw_rec,pcr
                lda     SW_H,u
                sta     v1H
                lda     sw_p,pcr        ; position = page x 8K + offset
                lsra
                lsra
                lsra
                sta     v1P
                lda     sw_p,pcr
                anda    #7
                lsla
                lsla
                lsla
                lsla
                lsla
                ora     ,s+
                sta     v1P+1
                puls    b
                stb     v1P+2
                stx     <r0
                sty     <r1
                ldx     #v1
                inc     sw_nf,pcr       ; (0.697: no frames for it: on a 64K
                tst     sw_wr,pcr       ;   CoCo 2 they took the pool from
                bne     swi_w           ;   File Tools when saving)
                lbsr    vs_read
                bra     swi_x
swi_w           lbsr    vs_write
swi_x           pshs    cc
                clr     sw_nf,pcr
                puls    cc,pc

sw_rec          fdb     0
sw_v1           fdb     0,0
sw_buf          fdb     0
sw_cnt          fdb     0
sw_n            fdb     0
sw_k            fdb     0
sw_m            fdb     0
sw_e            fdb     0
sw_t            fdb     0
sw_o            fdb     0
sw_u            fdb     0
sw_rl           fdb     0
sw_ent          fdb     0
sw_rh           fcb     0
sw_c            fcb     0
sw_p            fcb     0
sw_f            fcb     0
sw_wr           fcb     0
sw_nf           fcb     0

;----------------------------------------------------------------------
; vm_piece_mx: Y = a MOOH block, vm_mem = 256 bytes, piece pv_pc, vm_wr =
; 0 read / 1 write: through a window segment (1-3) that holds neither
; this module nor its buffers, so it runs here (mooh_xfer moves whole 8K),
; interrupts off. Writes 8 at a time, the CoCo's own bytes under the
; window kept and put back (a CoCo 2's SAM writes its own RAM too).
;----------------------------------------------------------------------
vm_piece_mx     tfr     y,d
                addb    moohB0
                stb     pv_blk,pcr
                leax    mod_start,pcr   ; the module's segments: lo-hi
                tfr     x,d
                lsra
                lsra
                lsra
                lsra
                lsra
                sta     pv_lo,pcr
                leax    PV_END,pcr
                tfr     x,d
                lsra
                lsra
                lsra
                lsra
                lsra
                sta     pv_hi,pcr
                lda     #1
pmx_s           cmpa    pv_lo,pcr
                blo     pmx_m
                cmpa    pv_hi,pcr
                bls     pmx_n
pmx_m           pshs    a               ; (0.688) nor the bytes' segment (with
                lda     vm_mem          ;   this module in the window at $2000
                lsra                    ;   it picks one of the program's: not
                lsra                    ;   the one holding them)
                lsra
                lsra
                lsra
                cmpa    ,s
                puls    a               ; (PULS leaves the flags)
                bne     pmx_ok
pmx_n           inca
                cmpa    #4
                blo     pmx_s
                ldx     #INV_PARAM      ; (cannot happen: the module is 3K)
                orcc    #CC_C
                rts
pmx_ok          ldu     #MOOH_TR0       ; U = its register
                leau    a,u
                tfr     a,b             ; the segment's own block (a CoCo 3:
                addb    #MOOH_SYS       ;   $38 + the segment, a MOOH $37 +)
                pshs    a
                lda     mmuKind
                cmpa    #2
                puls    a
                bne     pmx_o
                incb
pmx_o           cmpa    #WIN_SEG        ; (0.680: the window: what it showed)
                bne     pmx_3
                ldb     win3
pmx_3           stb     pv_own,pcr
                lsla                    ; Y = the segment + the piece
                lsla
                lsla
                lsla
                lsla
                adda    pv_pc,pcr
                clrb
                tfr     d,y
                ldx     vm_mem
                tst     vm_wr
                bne     pmx_w
                pshs    cc
                orcc    #CC_I|CC_F
                lda     pv_blk,pcr
                sta     ,u
                clrb
pmx_r           lda     ,y+
                sta     ,x+
                decb
                bne     pmx_r
                lda     pv_own,pcr
                sta     ,u
                puls    cc
                bra     pmx_x
pmx_w           lda     #32
                sta     pv_n,pcr
pmx_wl          pshs    cc
                orcc    #CC_I|CC_F
                ldd     6,y             ; the CoCo's own 8 bytes kept
                pshs    d
                ldd     4,y
                pshs    d
                ldd     2,y
                pshs    d
                ldd     ,y
                pshs    d
                lda     pv_blk,pcr      ; the block in, 8 written
                sta     ,u
                ldd     ,x++
                std     ,y
                ldd     ,x++
                std     2,y
                ldd     ,x++
                std     4,y
                ldd     ,x++
                std     6,y
                lda     pv_own,pcr      ; the CoCo's own back, its bytes too
                sta     ,u
                puls    d
                std     ,y
                puls    d
                std     2,y
                puls    d
                std     4,y
                puls    d
                std     6,y
                leay    8,y
                puls    cc
                dec     pv_n,pcr
                bne     pmx_wl
pmx_x           ldx     #0
                andcc   #~CC_C
                rts


;----------------------------------------------------------------------
; The window registers (docs/virtual-memory.md section 10): w0-w3 in the
; direct page, each a virtual page's number ($FF: none), as the CoCo 3
; MMU's registers hold block numbers. VMPage gives a handle's page its
; number; VMSync makes the windows hold what the registers say.
;
; VMPage (TIGER): A = handle, B = page -> A = its number, carry clear
; VMSync (TIGER): every window whose register changed: its old page let go
;   (as changed: a window is memory the program may have written), the new
;   one mapped; wAddr+2n = where window n's page is. Carry set: X the
;   error, A the window (the windows before it are done).
;----------------------------------------------------------------------
vw_page         pshs    x
                lbsr    vm_pte
                bcs     vwp_x
                lda     vm_vp
                andcc   #~CC_C
                puls    x,pc
vwp_x           leas    2,s
                rts

vw_sync         pshs    b,y,u
                clra
vws_l           pshs    a
                ldx     #VM_WC
                ldb     a,x             ; held now
                ldx     #w0
                cmpb    a,x
                beq     vws_n
                cmpb    #$FF
                beq     vws_m
                bsr     vw_other        ; another window on it: kept mapped
                beq     vws_c
                ldx     #VM_PT          ; let go, changed
                abx
                abx
                lda     ,x
                anda    #~VP_MAP
                ora     #VP_CHG
                sta     ,x
vws_c           lda     ,s
                ldx     #VM_WC
                ldb     #$FF
                stb     a,x
vws_m           lda     ,s              ; the new one
                ldx     #w0
                ldb     a,x
                cmpb    #$FF
                beq     vws_n
                bsr     vm_mapg
                bcs     vws_e
                lda     ,s
                ldx     #w0
                ldb     a,x
                ldx     #VM_WC
                stb     a,x
                lsla
                ldx     #wAddr
                sty     a,x
vws_n           puls    a
                inca
                cmpa    #4
                blo     vws_l
                ldx     #0
                andcc   #~CC_C
                puls    b,y,u,pc
vws_e           puls    a
                orcc    #CC_C
                puls    b,y,u,pc
; B = a page, (,s+2) = this window: Z set if another window holds it
vw_other        clra
vwo_l           cmpa    2,s
                beq     vwo_n
                ldx     #VM_WC
                cmpb    a,x
                beq     vwo_x
vwo_n           inca
                cmpa    #4
                blo     vwo_l
                andcc   #~CC_Z
vwo_x           rts

; B = a page's number: mapped (as VMMap) -> Y; carry set, X the error
vm_mapg         pshs    u
                stb     vm_vp
                ldx     #VM_PT
                abx
                abx
                tst     ,x
                lbmi    vmm_g
                ldx     #INV_RECORD
                orcc    #CC_C
                puls    u,pc

;----------------------------------------------------------------------
; vm_mooh_io: Y = a MOOH block, vm_mem = 8K of RAM, vm_wr = 0 read / 1
; write: copied through a window (an 8K segment of $2000-$7FFF the RAM
; does not touch) by the Kernal's mooh_xfer, 256 bytes at a time with
; interrupts off.
;----------------------------------------------------------------------
vm_mooh_io      tfr     y,d
                pshs    b               ; the block
                ldx     #MOOH_TR0+1     ; a window in segments 1-3 clear of
                ldb     #$20            ;   the RAM: B = its high byte W,
vmo_w           lda     vm_mem          ;   h = the RAM's
                adda    #$20            ; h + $20 <= W: below it
                pshs    b
                cmpa    ,s+
                bls     vmo_ok
                lda     vm_mem          ; h >= W + $20: above it
                pshs    b
                addb    #$20
                pshs    b
                cmpa    ,s+
                puls    b
                bhs     vmo_ok
                leax    1,x
                addb    #$20
                cmpb    #$80
                blo     vmo_w
                leas    1,s             ; (cannot happen: 8K from $3400 up)
                ldx     #INV_PARAM
                orcc    #CC_C
                rts
vmo_ok          tfr     b,a             ; Y = the window
                clrb
                tfr     d,y
                tfr     x,u             ; U = its register
                puls    a               ; A = the block
                ldb     vm_wr
                ldx     vm_mem
                jsr     mooh_xfer       ; (the Kernal's: the window may hide
                ldx     #0              ;   this module)
                andcc   #~CC_C
                rts


;----------------------------------------------------------------------
; Big handles (2026-12-26: 24-bit memory). A handle of up to 8191 pages of
; 2K (16MB), for linear memory (apps/linmem.asm): the page table has no room
; for that many, so a big page's place is not in VM_PT but computed: an
; extent of sectors in the part of a swap file past its pool's slots
; (SwapScan holds the first 255 slots as the pool; a bigger file's rest is
; the big region). The extent is a bitmap of the pages ever written (a bit
; each, 1-4 sectors) and then the pages, 8 sectors each. A page never
; written reads as zeros. The frames hold which big page is in them
; (FR_VP = FR_BIG; pv_bf: handle, page, flags) and are moved out as any.
; The object entry of a big handle is $FE, its entry's number + 1: the
; calls with a page byte (VMMap, VMUnmap) refuse it.
;   VMAllocW: X = pages (1-8191) -> A = handle. Up to 64 pages: a handle of
;     small pages in the pool if there is room, else big.
;   VMMapW: A = handle, X = page -> Y = the address (as VMMap)
;   VMUnmapW: A = handle, X = page, Y = 0 clean / 1 changed (as VMUnmap)
;   VMFree, VMFlush: as for any handle.
; An extent is on a drive's disk as one run; the disk must be the swap's.
;----------------------------------------------------------------------
BG_N            equ     4               ; big handles at once
BG_SW           equ     0               ; entry: its swap pool entry
BG_LSN          equ     1               ;   first sector (word)
BG_NP           equ     3               ;   pages (word; 0: free)
BG_BM           equ     5               ;   sectors of bitmap
BGE             equ     8
BG_MAXP         equ     32752           ; pages of 512 a handle (16MB - 16K)
BG_PP           equ     2               ; a big page's pool pages (512 bytes)
BF_H            equ     0               ; a frame's big page: entry + 1 (0 none)
BF_PH           equ     1               ;   its first page (word)
BF_N            equ     3               ;   its pages: a span of 1-BG_SPMAX
BF_MM           equ     4               ;   mapped now: a bit a page
BF_CM           equ     5               ;   changed: a bit a page
BFE             equ     6
BG_SPMAX        equ     4               ; pages in a frame at most (2K)
BG_RSV          equ     8               ; pool pages a span leaves free (2K)
FR_BIG          equ     $FD

; X = pages -> A = handle
k_VMAllocW      pshs    u
                cmpx    #0
                lbeq    vmaw_bad
                cmpx    #BG_MAXP
                lbhi    vmaw_bad
                cmpx    #256            ; (pages of 512)
                bhi     vmaw_big
                pshs    x               ; small enough: the pool's, if it can
                tfr     x,d
                addd    #3              ; pages of 2K = (X + 3) / 4
                lsra
                rorb
                lsra
                rorb
                tfr     b,a
                ora     #$80
                lbsr    k_VMAlloc
                bcc     vmaw_p
                puls    x
                bra     vmaw_big
vmaw_p          leas    2,s
                puls    u,pc
vmaw_big        stx     bg_np,pcr
                ldx     #VM_OBJ         ; a free object
                clrb
vmaw_o          tst     1,x
                beq     vmaw_og
                leax    2,x
                incb
                cmpb    #VM_OBJS
                blo     vmaw_o
                bra     vmaw_bad
vmaw_og         stx     bg_ob,pcr
                stb     bg_h,pcr
                leax    bg_tab,pcr      ; a free big entry
                clrb
vmaw_b          ldd     BG_NP,x
                beq     vmaw_bg
                leax    BGE,x
                incb
                cmpb    #BG_N
                blo     vmaw_b
vmaw_bad        ldx     #INSUFF_SPACE
                orcc    #CC_C
                puls    u,pc
vmaw_bg         stb     bg_i,pcr
                stx     bg_e,pcr
                ldd     bg_np,pcr       ; sectors of bitmap: 2048 pages each
                addd    #2047
                lsra
                lsra
                lsra
                clrb
                exg     a,b
                std     bg_bmn,pcr
                ldd     bg_np,pcr       ; and 2 a page
                lslb
                rola
                addd    bg_bmn,pcr
                std     bg_need,pcr
                lbsr    bg_ext          ; its place: BG_SW, BG_LSN
                bcs     vmaw_x
                ldx     bg_e,pcr
                ldd     bg_bmn,pcr
                stb     BG_BM,x
                leax    pv_bmc,pcr      ; the bitmap: no page written
                ldb     #128
                ldy     #0
vmaw_c          sty     ,x++
                decb
                bne     vmaw_c
                clr     bg_tag,pcr
                clr     bg_c2,pcr
vmaw_w          ldx     bg_e,pcr
                ldb     bg_c2,pcr
                clra
                addd    BG_LSN,x
                std     vm_lsn
                leax    pv_bmc,pcr
                stx     vm_mem
                lda     #1
                sta     pv_np,pcr
                sta     vm_wr
                lbsr    bg_rw
                bcs     vmaw_x
                inc     bg_c2,pcr
                lda     bg_c2,pcr
                ldx     bg_e,pcr
                cmpa    BG_BM,x
                blo     vmaw_w
                ldd     bg_np,pcr       ; it is a handle now
                std     BG_NP,x
                ldx     bg_ob,pcr
                lda     #$FE
                sta     ,x
                lda     bg_i,pcr
                inca
                sta     1,x
                lda     bg_h,pcr
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
vmaw_x          puls    u,pc            ; (carry set, X = the error)

; bg_ext: bg_need sectors for the entry bg_e: the first swap file whose big
; region has them free -> its BG_SW, BG_LSN. Carry set, X = error: none.
bg_ext          clr     bg_sw,pcr
bge_l           ldb     bg_sw,pcr
                lda     #SW_ENT
                mul
                ldx     #sw_tab
                leax    d,x
                lda     SW_DRV,x
                lbmi    bge_n           ; none ($FE, $FF)
                stx     vm_swe
                ldd     SW_FD,x         ; its descriptor: the file's length
                std     vm_lsn
                leax    pv_bmc,pcr
                stx     vm_mem
                lda     #1
                sta     pv_np,pcr
                clr     vm_wr
                lbsr    bg_rws
                lbcs    bge_n
                clr     bg_tag,pcr
                ldx     vm_swe
                clra                    ; the region starts past the pool
                ldb     SW_SLOTS,x
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                addd    SW_LSN,x
                std     bg_cand,pcr
                leay    pv_bmc,pcr      ; and ends where the file does
                ldd     RBF_FD_SEG+3,y
                addd    SW_LSN,x
                bcs     bge_cap
                subd    #1
                bra     bge_e
bge_cap         ldd     #$FFFF
bge_e           std     bg_end,pcr
bge_re          leax    bg_tab,pcr      ; clear of the extents there are
                ldb     #BG_N
bge_x           stb     bg_c2,pcr
                ldd     BG_NP,x
                beq     bge_nx
                lda     BG_SW,x
                cmpa    bg_sw,pcr
                bne     bge_nx
                ldd     BG_NP,x
                lslb
                rola
                lslb
                rola
                lslb
                rola
                pshs    d
                clra
                ldb     BG_BM,x
                addd    ,s++
                addd    BG_LSN,x
                pshs    d               ; its end
                ldd     bg_cand,pcr
                cmpd    ,s
                bhs     bge_no          ; it is past it
                addd    bg_need,pcr
                bcs     bge_ov
                cmpd    BG_LSN,x
                bls     bge_no          ; or ends before it
bge_ov          ldd     ,s              ; over it: from its end
                std     bg_cand,pcr
                leas    2,s
                bra     bge_re
bge_no          leas    2,s
bge_nx          leax    BGE,x
                ldb     bg_c2,pcr
                decb
                bne     bge_x
                ldd     bg_cand,pcr     ; fits in the region?
                addd    bg_need,pcr
                bcs     bge_n
                cmpd    bg_end,pcr
                bhi     bge_n
                ldx     bg_e,pcr
                lda     bg_sw,pcr
                sta     BG_SW,x
                ldd     bg_cand,pcr
                std     BG_LSN,x
                andcc   #~CC_C
                rts
bge_n           inc     bg_sw,pcr
                lda     bg_sw,pcr
                cmpa    #4
                lblo    bge_l
                ldx     #INSUFF_SPACE
                orcc    #CC_C
                rts

; A = handle -> carry set: not a handle (X the error). Else B = $FF for an
; ordinary one, or B = its big entry's number, X = the entry
bg_obj          pshs    a
                lbsr    vm_obj
                bcs     bgo_e
                ldb     #$FF
                lda     ,x
                cmpa    #$FE
                bne     bgo_o
                ldb     1,x
                decb
                pshs    b
                lda     #BGE
                mul
                leax    bg_tab,pcr
                abx
                puls    b
bgo_o           andcc   #~CC_C
bgo_e           puls    a,pc

; the I/O Manager's part for a big page: bg_e's swap file, vm_lsn, vm_mem,
; pv_np sectors, vm_wr (bg_rws: vm_swe set already)
bg_rw           ldx     bg_e,pcr
                ldb     BG_SW,x
                lda     #SW_ENT
                mul
                ldx     #sw_tab
                leax    d,x
                stx     vm_swe
bg_rws          clr     bk_on,pcr
                ldx     vm_swe
                lbra    vsi_go2

; X = a big entry, D = a page -> D = its first sector
bg_pl           lslb
                rola
                addd    BG_LSN,x
                pshs    d
                clra
                ldb     BG_BM,x
                addd    ,s++
                rts

; Y = the frame vm_fr's big page record
bg_bfe          lda     #BFE
                ldb     vm_fr
                mul
                leay    pv_bf,pcr
                leay    d,y
                rts

; B = a number -> A = 1 shifted left that many times
bg_bit          lda     #1
bgb_s           tstb
                beq     bgb_x
                lsla
                decb
                bra     bgb_s
bgb_x           rts

; U = a frame, bg_k: the address of its k-th page of 512
bg_da           lda     FR_PG,u
                ldb     bg_k,pcr
                lslb
                pshs    b
                adda    ,s+
                clrb
                rts

; bg_i, bg_pg -> U the frame holding it, Y its record, bg_k its place in the
; span; carry set: none
bg_find         clr     bg_f,pcr
bgf_l           ldb     bg_f,pcr
                lbsr    vm_fent
                tst     FR_PG,u
                beq     bgf_n
                lda     FR_VP,u
                cmpa    #FR_BIG
                bne     bgf_n
                lbsr    bg_bfe
                lda     bg_i,pcr
                inca
                cmpa    BF_H,y
                bne     bgf_n
                ldd     bg_pg,pcr
                subd    BF_PH,y
                tsta
                bne     bgf_n
                cmpb    BF_N,y
                bhs     bgf_n
                stb     bg_k,pcr
                andcc   #~CC_C
                rts
bgf_n           inc     bg_f,pcr
                lda     bg_f,pcr
                cmpa    #VM_FRAMES
                blo     bgf_l
                orcc    #CC_C
                rts

; bg_i, bg_s, bg_n: carry set if a span of that handle is over [s, s + n)
bg_ovl          clr     bg_f,pcr
bgo_l           ldb     bg_f,pcr
                lbsr    vm_fent
                tst     FR_PG,u
                beq     bgo_n
                lda     FR_VP,u
                cmpa    #FR_BIG
                bne     bgo_n
                lbsr    bg_bfe
                lda     bg_i,pcr
                inca
                cmpa    BF_H,y
                bne     bgo_n
                ldd     bg_s,pcr
                addb    bg_n,pcr
                adca    #0
                cmpd    BF_PH,y
                bls     bgo_n           ; it ends before that one
                ldd     BF_PH,y
                addb    BF_N,y
                adca    #0
                cmpd    bg_s,pcr
                bls     bgo_n           ; or begins after it
                orcc    #CC_C
                rts
bgo_n           inc     bg_f,pcr
                lda     bg_f,pcr
                cmpa    #VM_FRAMES
                blo     bgo_l
                andcc   #~CC_C
                rts

; A = pool pages -> U a frame of that size without anyone moved out, vm_fr
; its number, carry clear; carry set: none (the pool keeps BG_RSV pages
; free beside it, for the HyFS driver's buffers)
vq_get          sta     pv_fs,pcr
                clrb
vq_e            lbsr    vm_fent
                tst     FR_PG,u
                beq     vq_n
                lda     FR_VP,u
                cmpa    #$FF
                bne     vq_n
                lda     FR_SZ,u
                cmpa    pv_fs,pcr
                beq     vq_ok
                pshs    b               ; free, of another size: to the pool
                lbsr    vm_frel
                puls    b
vq_n            incb
                cmpb    #VM_FRAMES
                blo     vq_e
                jsr     mm_free_pages
                subd    #BG_RSV
                bcs     vq_no
                tsta
                bne     vq_a
                cmpb    pv_fs,pcr
                blo     vq_no
vq_a            clrb                    ; an empty entry gets it
vq_f            lbsr    vm_fent
                tst     FR_PG,u
                beq     vq_g
                incb
                cmpb    #VM_FRAMES
                blo     vq_f
vq_no           orcc    #CC_C
                rts
vq_g            ldb     pv_fs,pcr
                jsr     mm_alloc
                bcs     vq_no
                lbra    vf_got
vq_ok           andcc   #~CC_C
                rts

; D = a page: the bitmap's sector holding its bit is in pv_bmc -> X its
; byte, A its mask. Carry set, X = the error.
bg_getbm        pshs    d
                tfr     a,b
                lsrb
                lsrb
                lsrb
                lda     bg_i,pcr
                lsla
                lsla
                lsla
                lsla
                pshs    b
                adda    ,s+
                inca                    ; its tag, never 0
                cmpa    bg_tag,pcr
                beq     bgb_ok
                sta     bg_tg2,pcr
                clr     bg_tag,pcr
                deca
                anda    #15
                tfr     a,b
                clra
                ldx     bg_e,pcr
                addd    BG_LSN,x
                std     vm_lsn
                leax    pv_bmc,pcr
                stx     vm_mem
                lda     #1
                sta     pv_np,pcr
                clr     vm_wr
                lbsr    bg_rw
                bcs     bgb_er
                lda     bg_tg2,pcr
                sta     bg_tag,pcr
bgb_ok          puls    d
                pshs    b
                anda    #7
                lsla
                lsla
                lsla
                lsla
                lsla
                lsrb
                lsrb
                lsrb
                pshs    b
                ora     ,s+
                leax    pv_bmc,pcr
                tfr     a,b
                abx
                puls    b
                andb    #7
                lda     #$80
bgb_m           tstb
                beq     bgb_d
                lsra
                decb
                bra     bgb_m
bgb_d           andcc   #~CC_C
                rts
bgb_er          leas    2,s
                rts

; the cached bitmap sector written back
bg_bmw          lda     bg_tag,pcr
                deca
                anda    #15
                tfr     a,b
                clra
                ldx     bg_e,pcr
                addd    BG_LSN,x
                std     vm_lsn
                leax    pv_bmc,pcr
                stx     vm_mem
                lda     #1
                sta     pv_np,pcr
                sta     vm_wr
                lbra    bg_rw

; U = a frame, Y its record, bg_k: that page written to its place, its bit set
bg_wr           lda     BF_H,y
                deca
                sta     bg_i,pcr
                lda     #BGE
                ldb     bg_i,pcr
                mul
                leax    bg_tab,pcr
                abx
                stx     bg_e,pcr
                ldd     BF_PH,y
                addb    bg_k,pcr
                adca    #0
                std     bg_pg,pcr
                lbsr    bg_pl
                std     vm_lsn
                lbsr    bg_da
                std     vm_mem
                lda     #2
                sta     pv_np,pcr
                lda     #1
                sta     vm_wr
                pshs    u,y
                lbsr    bg_rw
                puls    u,y
                bcs     bgw_x
                ldd     bg_pg,pcr
                pshs    u,y
                lbsr    bg_getbm
                bcs     bgw_e
                pshs    a
                anda    ,x
                puls    a
                bne     bgw_k
                ora     ,x
                sta     ,x
                lbsr    bg_bmw
                bcs     bgw_e
bgw_k           andcc   #~CC_C
bgw_e           puls    u,y
bgw_x           rts

; U = a frame (vm_fr): its changed pages moved out, the entry empty
bg_out          clr     bg_k,pcr
bgt_l           lbsr    bg_bfe
                ldb     bg_k,pcr
                lbsr    bg_bit
                bita    BF_CM,y
                beq     bgt_n
                lbsr    bg_wr
                bcs     bgt_x
bgt_n           inc     bg_k,pcr
                lbsr    bg_bfe
                lda     bg_k,pcr
                cmpa    BF_N,y
                blo     bgt_l
                clr     BF_H,y
                clr     BF_N,y
                clr     BF_MM,y
                clr     BF_CM,y
                andcc   #~CC_C
bgt_x           rts

; U = a free frame, bg_e, bg_s, bg_n: its pages in it (zeros if never written)
bg_in           clr     bg_k,pcr
bgi_l           ldd     bg_s,pcr
                addb    bg_k,pcr
                adca    #0
                std     bg_pg,pcr
                pshs    u
                lbsr    bg_getbm
                bcs     bgi_e
                anda    ,x
                puls    u
                beq     bgi_z
                ldx     bg_e,pcr
                ldd     bg_pg,pcr
                lbsr    bg_pl
                std     vm_lsn
                lbsr    bg_da
                std     vm_mem
                lda     #2
                sta     pv_np,pcr
                clr     vm_wr
                pshs    u
                lbsr    bg_rw
                puls    u
                bcs     bgi_x
                bra     bgi_nx
bgi_z           lbsr    bg_da
                tfr     d,x
                leay    $0200,x
                ldd     #0
bgi_zl          std     ,x++
                pshs    y
                cmpx    ,s++
                blo     bgi_zl
bgi_nx          inc     bg_k,pcr
                lda     bg_k,pcr
                cmpa    bg_n,pcr
                blo     bgi_l
                andcc   #~CC_C
bgi_x           rts
bgi_e           puls    u,pc

;----------------------------------------------------------------------
; VMMapW: A = handle, X = page -> Y = the address
k_VMMapW        pshs    u
                pshs    a,x
                lbsr    bg_obj
                bcs     mw_x
                cmpb    #$FF
                bne     mw_big
                tst     1,s             ; a small handle: its 2K page is
                bne     mw_bad          ;   4 of these
                lda     2,s
                lsra
                lsra
                tfr     a,b
                lda     ,s
                lbsr    vm_pte
                bcs     mw_x
                lda     ,x
                anda    #VP_MAP
                sta     pv_sa,pcr       ; mapped for another of its four?
                ldb     2,s
                lsrb
                lsrb
                lda     ,s
                lbsr    k_VMMap
                bcs     mw_x
                ldx     vm_pp           ; in its frame: which of the four
                ldb     1,x             ;   are mapped is kept there
                leax    pv_sub,pcr
                abx
                tst     pv_sa,pcr
                bne     mw_sk
                clr     ,x
mw_sk           ldb     2,s
                andb    #3
                lbsr    bg_bit
                ora     ,x
                sta     ,x
                lda     2,s
                anda    #3
                lsla                    ; + 512 x the one of four
                pshs    a
                tfr     y,d
                adda    ,s+
                tfr     d,y
                ldx     #0
                andcc   #~CC_C
                leas    3,s
                puls    u,pc
mw_bad          ldx     #INV_RECORD
                orcc    #CC_C
mw_x            leas    3,s
                puls    u,pc
mw_big          stb     bg_i,pcr
                stx     bg_e,pcr
                ldd     1,s
                cmpd    BG_NP,x
                bhs     mw_bad
                std     bg_pg,pcr
                inc     VM_AGE
                lbsr    bg_find
                bcs     mw_new
                ldb     bg_k,pcr        ; there already: mapped again
                lbsr    bg_bit
                ora     BF_MM,y
                sta     BF_MM,y
                lbra    mw_ok
mw_new          lda     #BG_SPMAX       ; a span round the page: as many pages as
                sta     bg_n,pcr        ;   there is room for and are free
mw_try          lda     bg_n,pcr
                deca
                coma
                anda    bg_pg+1,pcr
                sta     bg_s+1,pcr
                lda     bg_pg,pcr
                sta     bg_s,pcr
                ldx     bg_e,pcr
                ldd     bg_s,pcr
                addb    bg_n,pcr
                adca    #0
                cmpd    BG_NP,x
                bhi     mw_less         ; past the handle's end
                lbsr    bg_ovl
                bcs     mw_less         ; over a span there
                lda     bg_n,pcr
                cmpa    #1
                beq     mw_one
                asla                    ; its pool pages
                lbsr    vq_get
                bcc     mw_fr
mw_less         lsr     bg_n,pcr
                bra     mw_try
mw_one          lda     #BG_PP
                lbsr    vm_frame        ; (a page may be moved out for it)
                bcs     mw_x
mw_fr           lda     ,s              ; (the move-out used the variables)
                lbsr    bg_obj
                stb     bg_i,pcr
                stx     bg_e,pcr
                ldd     1,s
                std     bg_pg,pcr
                lbsr    bg_in
                lbcs    mw_x
                lbsr    bg_bfe
                lda     bg_i,pcr
                inca
                sta     BF_H,y
                ldd     bg_s,pcr
                std     BF_PH,y
                lda     bg_n,pcr
                sta     BF_N,y
                clr     BF_CM,y
                ldd     1,s             ; (bg_in left bg_pg at the span's last)
                subd    bg_s,pcr
                stb     bg_k,pcr
                lbsr    bg_bit
                sta     BF_MM,y
                lda     #FR_BIG
                sta     FR_VP,u
mw_ok           lda     VM_AGE
                sta     FR_AGE,u
                lbsr    bg_da
                tfr     d,y
                ldx     #0
                andcc   #~CC_C
                leas    3,s
                puls    u,pc

; VMUnmapW: A = handle, X = page, Y = 0 clean / 1 changed
k_VMUnmapW      pshs    u
                pshs    a,x,y
                lbsr    bg_obj
                bcs     uw_x
                cmpb    #$FF
                bne     uw_big
                tst     1,s             ; a small handle: one of four
                bne     uw_bad
                lda     2,s
                lsra
                lsra
                tfr     a,b
                lda     ,s
                lbsr    vm_pte
                bcs     uw_x
                lda     ,x
                bita    #VP_MAP
                beq     uw_ok           ; (not mapped: nothing to let go)
                ldy     3,s
                beq     uw_nc
                ora     #VP_CHG         ; changed: the page's, kept
                sta     ,x
uw_nc           ldb     1,x             ; its frame
                leay    pv_sub,pcr
                leay    b,y
                ldb     2,s
                andb    #3
                lbsr    bg_bit
                coma
                anda    ,y
                sta     ,y
                bne     uw_ok           ; another of its four still mapped
                lda     ,x
                anda    #~VP_MAP
                sta     ,x
uw_ok           ldx     #0
                andcc   #~CC_C
                leas    5,s
                puls    u,pc
uw_bad          ldx     #INV_RECORD
                orcc    #CC_C
uw_x            leas    5,s
                puls    u,pc
uw_big          stb     bg_i,pcr
                stx     bg_e,pcr
                ldd     1,s
                std     bg_pg,pcr
                lbsr    bg_find
                bcs     uw_bad
                ldx     3,s
                ldb     bg_k,pcr
                lbsr    bg_bit
                cmpx    #0
                beq     uw_c
                tfr     a,b
                orb     BF_CM,y
                stb     BF_CM,y
uw_c            coma
                anda    BF_MM,y
                sta     BF_MM,y
                ldx     #0
                andcc   #~CC_C
                leas    5,s
                puls    u,pc

; a big handle's frames let go (A = its entry number + 1)
bg_free         pshs    a,b
                clr     bg_f,pcr
bgz_l           ldb     bg_f,pcr
                lbsr    vm_fent
                lbsr    bg_bfe
                lda     ,s
                cmpa    BF_H,y
                bne     bgz_n
                clr     BF_H,y
                clr     BF_N,y
                clr     BF_MM,y
                clr     BF_CM,y
                lda     FR_VP,u
                cmpa    #FR_BIG
                bne     bgz_n
                lda     #$FF
                sta     FR_VP,u
bgz_n           inc     bg_f,pcr
                lda     bg_f,pcr
                cmpa    #VM_FRAMES
                blo     bgz_l
                clr     bg_tag,pcr
                puls    a,b,pc

; VMFlush of a big handle: B = its entry's number, X the entry
bg_flush        stb     bg_i,pcr
                stx     bg_e,pcr
                clr     bg_f,pcr
bgl_l           ldb     bg_f,pcr
                lbsr    vm_fent
                tst     FR_PG,u
                beq     bgl_n
                lda     FR_VP,u
                cmpa    #FR_BIG
                bne     bgl_n
                lbsr    bg_bfe
                lda     bg_i,pcr
                inca
                cmpa    BF_H,y
                bne     bgl_n
                clr     bg_k,pcr
bgl_k           lbsr    bg_bfe
                ldb     bg_k,pcr
                lbsr    bg_bit
                bita    BF_CM,y
                beq     bgl_kn
                lbsr    bg_wr
                bcs     bgl_x
                lbsr    bg_bfe
                ldb     bg_k,pcr
                lbsr    bg_bit
                coma
                anda    BF_CM,y
                sta     BF_CM,y
bgl_kn          inc     bg_k,pcr
                lbsr    bg_bfe
                lda     bg_k,pcr
                cmpa    BF_N,y
                blo     bgl_k
bgl_n           inc     bg_f,pcr
                lda     bg_f,pcr
                cmpa    #VM_FRAMES
                blo     bgl_l
                ldx     #0
                andcc   #~CC_C
bgl_x           rts

; (2026-12-26) small pages' state: in the module itself, as the data area
; after it is not cleared when the module loads
pv_sm           zmb     16              ; each handle: 2K pages (1)
pv_su           zmb     128             ; each carrier: quarters in use
bg_tab          zmb     BG_N*BGE        ; (2026-12-26) the big handles (vm_clr)
pv_bf           zmb     VM_FRAMES*BFE   ;   and the big page in each frame
pv_sub          zmb     VM_FRAMES       ;   a small page's mapped fourths
bg_tag          fcb     0               ;   the bitmap sector cached
bg_tg2          fcb     0
bg_k            fcb     0
bg_n            fcb     0
bg_s            fdb     0
bg_i            fcb     0
bg_f            fcb     0
bg_c2           fcb     0
bg_sw           fcb     0
bg_h            fcb     0
bg_e            fdb     0
bg_ob           fdb     0
bg_pg           fdb     0
bg_np           fdb     0
bg_bmn          fdb     0
bg_need         fdb     0
bg_cand         fdb     0
bg_end          fdb     0
pv_sa           fcb     0               ; (VMMapW: was it mapped)
pv_sz           fcb     0               ; a page's sectors if 8 (0: 32)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
; (0.561) its data memory: the streams' piece buffers and their state
PV_BUF          equ     mod_end         ; v0's piece, then v1's
pv_pc           equ     mod_end+512     ; the first piece of an I/O
pv_np           equ     mod_end+513     ;   and how many (32: the page)
pv_wp           equ     mod_end+514     ; the piece being written back
pv_blk          equ     mod_end+515     ; vm_piece_mx: the block,
pv_lo           equ     mod_end+516     ;   the module's segments,
pv_hi           equ     mod_end+517
pv_own          equ     mod_end+518     ;   the window's own block,
pv_n            equ     mod_end+519     ;   8-byte steps left
pv_fix          equ     mod_end+520     ; (0.567) the swap drive is not a floppy
pv_fs           equ     mod_end+521     ; (2026-12-26) the frame wanted: VM_FPG, VM_SPG
pv_mh           equ     mod_end+522     ; VMMap's handle
pv_af           equ     mod_end+523     ; VMAlloc's: small; VMFree's
PV_END          equ     mod_end+524
sw_ld           equ     PV_END+256      ; (0.697) SWLoad's sector
sw_tmp          equ     PV_END          ; (0.689) the sliding text's 256
pv_bmc          equ     PV_END+512      ; (2026-12-26) a big handle's bitmap sector
PV_DATA         equ     524+512+256         ; (0.689: + sw_tmp; 0.697: + sw_ld)
