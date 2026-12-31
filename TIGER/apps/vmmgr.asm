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

                include "vmcommon.inc"
                include "gimedesk.inc"

; VMCORE (2026-12-27): "VM Core", the same source built small for a machine
; without an MMU: only a program's own code from its own file (VMLoadVLIR,
; r0 = 0, A bit 1), read into frames for the far calls. No memory for data
; (VMAlloc and the others say INSUFF_SPACE), so no swap, no big handles, no
; streams; and nothing for blocks. The Kernal picks it (modstub.asm k_VMLdV).

TD_PGS          equ     9               ; the Display Manager's pages (8), one more
UI_PGS          equ     15              ; the UI Library's

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     vm_exports      ; (the "entry": the export table)
                fdb     PV_DATA         ; (0.561) the streams' piece buffers
                ifndef  VMCORE
mod_name        fcs     "VM Manager"
                else
mod_name        fcs     "VM Core"
                endc
; offsets the Kernal adds the module's base to (vmstub.asm, VM_X_*)
                ifndef  VMCORE
vm_exports      fdb     k_VMAlloc,k_VMFree,k_VMMap,k_VMUnmap,vm_reset
                fdb     vs_get,vs_put,vs_read,vs_write,vs_flush
                fdb     vw_sync,vw_page
                fdb     vm_lvlir,vm_block       ; (0.684) in-memory VLIR
                fdb     vm_back,k_VMFlush ; (2026-12-26)
                fdb     k_VMAllocW,k_VMMapW,k_VMUnmapW ; (2026-12-26) big handles
                fdb     vm_nfio ; (2026-12-26) for the sliding text (vmsw.asm)
                fdb     vm_pte,vm_sallocs,vm_sfree,vm_sio ; (2026-12-27) the streams
                                        ;   module's calls back (vmstream.asm)
                fdb     vm_piece_mx,bk_set ; (2026-12-27) and "VM Load"'s (vmload.asm)
                fdb     vm_mapat ; (2026-12-27) and the far calls' (farcall.asm)
                fdb     vm_give ; (2026-12-27) the Kernal's, when they find no room

                else
vm_exports      fdb     k_VMAlloc,k_VMFree,k_VMMap,k_VMUnmap,vm_reset
                fdb     vm_none,vm_none,vm_none,vm_none,vm_none
                fdb     vm_none,vm_none
                fdb     vm_lvlir,vm_none
                fdb     vm_none,vm_ok
                fdb     vma_upw,vm_none,vm_none
                fdb     vm_none
                fdb     vm_pte,vm_none,vm_none,vm_none
                fdb     vm_none,bk_set
                fdb     vm_mapat,vm_none
vm_none         ldx     #INSUFF_SPACE
                orcc    #CC_C
                rts
vm_ok           ldx     #0
                andcc   #~CC_C
                rts
                endc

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
                ifdef   VMCORE
                ldb     cd_h            ; (only for the code's own pages)
                incb
                lbne    vma_up
                endc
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
                ifndef  VMCORE
                lbsr    hy_prep         ; (2026-12-27) its room on HyFS, if
                lda     vm_h            ;   it may need it
                else
                tfr     b,a             ; the handle
                endc
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
vma_rn          incb                    ; past the used one
                cmpb    #VM_PAGES
                blo     vma_r
vma_bad         ldx     #INSUFF_SPACE
                orcc    #CC_C
                puls    u,pc
                ifdef   VMCORE
; asked for memory: by an accessory over the deskTop, whose code this one
; brings in? The deskTop goes (it is read again after the accessory, as when
; there is no room for one), this with it, and the whole VM Manager comes
vma_up          bsr     vm_up
                bcs     vma_bad
                puls    u
                jmp     VMAlloc
vma_upw         bsr     vm_up
                lbcs    vm_none
                jmp     VMAllocW
vm_up           pshs    d,x,y,u
                ldb     da_h
                incb
                beq     vmu_no
                ldb     dt_h
                cmpb    app_h
                bne     vmu_no
                tst     cd_d
                bne     vmu_no
                inc     da_evdt
                jsr     dt_evict        ; (carry set: there was none)
                puls    d,x,y,u,pc
vmu_no          orcc    #CC_C
                puls    d,x,y,u,pc
                endc

;----------------------------------------------------------------------
k_VMFree        pshs    u
                ifndef  VMCORE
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
                endc
                sta     vm_h
                lbsr    vm_obj
                bcs     vmf_x
                pshs    x
                lda     vm_h
                lbsr    bk_drop         ; its backing forgotten
                inca
                cmpa    cd_h
                bne     vmf_nc
                clr     cd_h
vmf_nc          ldb     vm_h            ; small pages' slots are not 8K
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
                ifndef  VMCORE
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
                else
vmf_s           ldb     vm_vp
                endc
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

                ifndef  VMCORE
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
                lbsr    bg_idle         ; the last one: no file left
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

vmf_ss          cmpa    SS_H,u
                bne     vfs_x
                ldb     #$FF
                stb     SS_P,u
vfs_x           rts

                endc
; B = frame: its memory back to the pool, the entry empty
vm_frel         lda     #FR_ENT
                mul
                ldu     #VM_FR
                leau    d,u
                lsrb                    ; (a waiting segment's: it stays)
                lsrb
                ldx     #fc_cnt
                tst     b,x
                bne     vfr_k
                lda     FR_PG,u
                clrb
                tfr     d,x
                ldb     FR_SZ,u
                jsr     mm_rel
                clr     FR_PG,u
vfr_k           lda     #$FF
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
vmm_ld          ldx     vm_pp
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
                ifndef  VMCORE
                cmpy    #BK_SLOT        ; backed: unchanged until the
                blo     vmm_sl          ;   program says otherwise
                endc
                ldx     vm_pp
                lda     ,x
                anda    #~(VP_SWAP|VP_HI|VP_CHG)
                sta     ,x
                lbsr    cd_fix          ; (a program's code: its addresses)
                bra     vmm_in
                ifndef  VMCORE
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
                clra
                clrb
vmm_zl          std     ,x++
                pshs    y
                cmpx    ,s++
                blo     vmm_zl
                else
vmm_z
                endc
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

                ifndef  VMCORE
; vm_give (the Kernal's, modstub.asm fc_swi3): an idle 8K frame moved out, its
; memory back to the pool. Carry set: there is none (or there are 2K ones)
vm_give         pshs    u
                clrb
vgi_l           lbsr    vm_fent
                tst     FR_PG,u
                beq     vgi_n
                lda     FR_SZ,u
                cmpa    #VM_FPG
                bne     vgi_no
vgi_n           incb
                cmpb    #VM_FRAMES
                blo     vgi_l
                lda     #VM_FPG
                sta     pv_fs,pcr
                lbsr    vf_old
                bcs     vgi_no
                ldb     vm_fr
                lbsr    vm_frel
                andcc   #~CC_C
                puls    u,pc
vgi_no          ldx     #INSUFF_SPACE
                orcc    #CC_C
                puls    u,pc

; U = a frame: carry clear if the page in it is one of vmCode's
vf_code         ldb     FR_VP,u         ; (2026-12-27) or of a program's own code
                cmpb    #VM_PAGES
                bhs     vfc_no
                ldx     #VM_PT
                abx
                abx
                ldb     ,x
                bitb    #VP_COD
                bne     vfc_y
                ldb     vmCode
                andb    #~CD_PCS
                cmpb    #VM_OBJS
                bhs     vfc_no
                ldx     #VM_OBJ
                lslb
                abx
                ldb     FR_VP,u
                subb    ,x
                bcs     vfc_x
                cmpb    1,x
                bhs     vfc_no
vfc_y           andcc   #~CC_C
vfc_x           rts
vfc_no          orcc    #CC_C
                rts

                endc
; vm_mapat (the far calls' only): VMMap into the frame X (0-3), the page in
; it moved out: code, mapped or not, or data that is not mapped (else
; INSUFF_SPACE). The page itself is in no frame.
vm_mapat        pshs    u
                sta     pv_mh,pcr
                pshs    x
                lbsr    vm_pte
                puls    y
                bcs     vmm_x
                stx     vm_pp
                inc     VM_AGE
                tfr     y,d
                bsr     vm_fent
                lda     FR_SZ,u         ; (it keeps its size)
                sta     pv_fs,pcr
                lda     FR_VP,u
                cmpa    #$FF
                lbeq    vmm_ld
                ifndef  VMCORE
                bsr     vf_code
                bcc     vma_o2
                cmpa    #FR_BIG         ; data: is it mapped?
                bne     vma_d
                ldb     vm_fr
                lbsr    bg_bfe
                tst     BF_MM,y
                bra     vma_m2
vma_d           tfr     a,b
                ldx     #VM_PT
                abx
                abx
                lda     ,x
                bita    #VP_MAP
vma_m2          bne     vma_no2
                endc
vma_o2          lbsr    vf_out
                lbcs    vmm_x
                lbra    vmm_ld
                ifndef  VMCORE
vma_no2         ldx     #INSUFF_SPACE
                orcc    #CC_C
                puls    u,pc

                endc
; B = frame -> U its entry, vm_fr = B; B kept
vm_fent         stb     vm_fr
                lda     #FR_ENT
                mul
                ldu     #VM_FR
                leau    d,u
                ldb     vm_fr           ; (2026-12-27: B kept, as the searches
                rts                     ;   count with it: it came back x 4, so
                                        ;   only two frames were ever used)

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
                inca
                bne     vf_n
                lda     FR_SZ,u         ; of its size? else it goes back
                cmpa    pv_fs,pcr       ;   to the pool
                lbeq    vf_ok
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
                lbra    vf_old
                ifndef  VMCORE
vf_new          ldb     pv_fs,pcr
                jsr     mm_alloc
                bcc     vf_got
                else
; The core's rule: the first frame at any price; another one only if the
; Display Manager is loaded or can still be (its pages in one piece). Else the
; code gets along with the frames it has: a module pushed out for code would
; be read again at the next box, and one that finds no room draws nothing
vf_new          ldx     #VM_FR
                clra
                ldb     #VM_FRAMES
vfw_c           tst     ,x              ; (FR_PG)
                beq     vfw_z
                inca
vfw_z           leax    FR_ENT,x
                decb
                bne     vfw_c
                sta     vm_best         ; how many
                bne     vfw_e1
                pshs    x               ; (2026-12-31) the first: the Display Manager,
                jsr     td_evict        ;   idle, goes out from under it, or the
                puls    x               ;   frames stay in the pool's middle and the
vfw_e1                                  ;   UI Library finds no 15 pages in a row
                ldb     pv_fs,pcr
                jsr     mm_alloc
                bcs     vfw_no
                lda     vm_best
                beq     vf_got
                deca                    ; (2026-12-28) the deskTop has a second:
                bne     vfw_3           ;   the UI Library just fits beside two,
                lda     app_h           ;   and it does without the other
                cmpa    dt_h
                bne     vfw_d
                lda     da_h
                inca
                beq     vf_got
vfw_d           ldb     #TD_PGS
                lda     td_desc
                inca
                bne     vf_got
                bra     vfw_e
vfw_3           ldb     #TD_PGS+UI_PGS  ; (2026-12-28) a third or fourth: only
                                        ;   with room for the UI Library too, or
                                        ;   it never came back after a file was
                                        ;   moved on a stock 64K
vfw_e           pshs    b,x
                jsr     mm_alloc
                puls    b
                bcs     vfw_r
                jsr     mm_rel
                puls    x
                bra     vf_got
vfw_r           puls    x
                ldb     pv_fs,pcr
                jsr     mm_rel
                bra     vf_old
vfw_no          tst     vm_best
                bne     vf_old
                endc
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
                ifndef  VMCORE
                beq     vf_old
                else
                bne     vf_e4           ; (2026-12-27: it only waits while an
                ldb     da_h            ;   accessory runs: read again when that
                incb                    ;   ends, as the Kernal's mdl_dt)
                beq     vf_old
                inc     da_evdt
vf_e4
                endc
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
                cmpb    #$FF            ; (kept for a segment, of another size)
                beq     vf_on
                ifndef  VMCORE
                cmpb    #FR_BIG         ; (2026-12-26) a big page: mapped
                bne     vf_rg           ;   by its record's flag
                lbsr    bg_bfe
                tst     BF_MM,y
                bne     vf_on
                bra     vf_ag
                endc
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
                ifndef  VMCORE
                lbeq    vf_lend
                else
                beq     vf_none
                endc
vf_oo           lbsr    vm_fent         ; move its page out
vf_out          ldb     FR_VP,u
                stb     vm_ovp
                ifndef  VMCORE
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
                bcs     vf_wn
                lda     BK_DRV,u        ; a program's code: never written
                bpl     vf_wy
                ldx     vm_op
                lda     ,x
                anda    #~VP_CHG
                sta     ,x
vf_wy           andcc   #~CC_C
vf_wn           puls    u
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
                bcc     vf_wr
                ldb     vm_ovp          ; none: its place on HyFS
                lda     FR_SZ,u
                lbsr    hy_slot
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
                lbcs    vf_err
                ldx     vm_op           ; its copy is in the slot
                ldd     vm_slot
                anda    #VP_HI
                ora     #VP_USED|VP_SWAP
                sta     ,x
                stb     1,x
                bra     vf_free
vf_drop         anda    #~(VP_RAM|VP_MAP|VP_CHG)
                sta     ,x
                else
                ldx     #VM_PT          ; (its file has it)
                abx
                abx
                addb    #BK_SLOT&255
                lda     #VP_USED|VP_SWAP|(BK_SLOT/256)
                std     ,x
                endc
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
                ifndef  VMCORE
vf_full         ldx     #INSUFF_SPACE
                bra     vf_err
; every frame is mapped: one of the size wanted that is kept for a waiting
; code segment is lent, the one used longest ago (apps/farcall.asm brings
; the segment back to it); never the running segment's
vf_lend         clrb
vfl_f           lbsr    vm_fent
                ldx     #fc_cnt
                tst     b,x
                beq     vfl_no
                lda     FR_SZ,u
                cmpa    pv_fs,pcr
                bne     vfl_no
                lda     FR_PG,u
                cmpa    fc_base
                bne     vfl_c
                lda     fc_cur
                inca
                bne     vfl_no
vfl_c           lbsr    vf_code         ; (lent already, to data: no)
                bcs     vfl_no
                lda     VM_AGE
                suba    FR_AGE,u
                cmpa    vm_bage
                blo     vfl_no
                sta     vm_bage
                lda     vm_fr
                sta     vm_best
vfl_no          ldb     vm_fr
                incb
                cmpb    #VM_FRAMES
                blo     vfl_f
                ldb     vm_best
                cmpb    #$FF
                lbne    vf_oo
                endc
vf_none         ldx     #INSUFF_SPACE
vf_err          orcc    #CC_C
                rts

;----------------------------------------------------------------------
                ifndef  VMCORE
; Swap slots: numbered across the pool (sw_tab, in drive order), one bit
; each in VM_SB (1 = in use).
; vm_salloc -> Y = a free slot, taken; carry set if none
; vm_sfree: Y = a slot, free again
;----------------------------------------------------------------------
vm_salloc       ldd     <r3             ; (2026-12-27: VMInfo's registers kept:
                pshs    d               ;   a far call may come here, and the
                ldd     <r2             ;   program's r0-r3 were lost)
                ldx     <r1
                ldy     <r0
                pshs    d,x,y
                jsr     k_VMInfo        ; r2 = slots in all
                ldd     <r2
                std     vsa_n,pcr
                puls    d,x,y
                std     <r2
                stx     <r1
                sty     <r0
                puls    d
                std     <r3
                ldy     #0
vsa_l           cmpy    vsa_n,pcr
                bhs     vsa_no
                cmpy    #HY_SLOT        ; (those are HyFS's and backed pages')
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
vm_sfree        cmpy    #HY_SLOT
                bhs     vsf_x
                bsr     vm_sbit
                coma
                anda    ,x
                sta     ,x
vsf_x           rts
vsa_n           fdb     0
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
                beq     vm_salloc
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
                bsr     vm_sfree        ; (past the table: not that one)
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
vm_sfree_s      cmpy    #HY_SLOT
                bhs     vsfs_x
                pshs    d,u
                tfr     y,d
                lsra
                rorb
                lsra
                rorb
                pshs    b               ; the carrier
                tfr     y,d             ; the quarter's bit (2026-12-27: A was
                lda     #1              ;   set before the TFR, which cleared it:
                andb    #3              ;   no quarter was ever given back)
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

                endc
; U = the frame's entry
vm_pio          lda     FR_SZ,u
                cmpa    #VM_FPG
                lbeq    vm_slot_io
                sta     pv_sz,pcr       ; a small page: 8 sectors
                ifndef  VMCORE
                cmpy    #HY_SLOT
                bhs     vpi_b
                tfr     y,d             ; at its quarter of the carrier
                andb    #3
                lslb
                lslb
                lslb
                stb     pv_pc
                tfr     y,d
                lsra
                rorb
                lsra
                rorb
                tfr     d,y
                bra     vpi_g
                endc
vpi_b           clr     pv_pc
vpi_g           lda     #VM_SPG
                sta     pv_np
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
; (2026-12-27) VMBack's work and VMLoadVLIR are the module "VM Load"
; (apps/vmload.asm), read in for the call and let go after it. Its descriptor
; and name are on the stack: the Kernal has no room for them, and this
; module's own bytes may not be seen while it is read.
vm_lvlir
                ifdef   VMCORE
                bita    #$82            ; (2026-12-28: one that needs memory too)
                bne     vlv_1
                lbsr    vm_up
                bcs     vlv_1
                jmp     VMLoadVLIR
vlv_1
                endc
                pshs    d,x,y,u
                clrb                    ; (routine 0)
                bra     vn_go
                ifndef  VMCORE
vm_back         pshs    d,x,y,u
                ldb     #1*2
                endc
vn_go           leas    -16,s           ; descriptor 0, name 8, registers 16
                stb     4,s
                ldd     #$FF02
                std     ,s
                leay    8,s
                sty     2,s
                leax    s_vb,pcr        ; (r0 = 0: the program's own banks)
                ifndef  VMCORE
                tst     4,s
                bne     vn_ld
                ldy     <r0
                beq     vn_bk
vn_ld           leax    s_vn,pcr
vn_bk           leay    8,s
                endc
                ldb     #8
vn_n            lda     ,x+
                sta     ,y+
                decb
                bne     vn_n
                ldb     4,s
                leax    ,s
                bsr     vn_c
                pshs    cc,d,x          ; (what it gives back)
                leax    5,s
                jsr     md_free
                puls    cc,d,x
                leas    20,s            ; (D and X are the routine's)
                puls    y,u,pc
vn_c            ldy     24,s            ; the caller's registers again, U to D,
                pshs    y               ;   as md_go takes them
                ldy     24,s
                pshs    y
                ldy     24,s
                pshs    y
                ldy     24,s
                pshs    y
                jmp     md_go
                ifndef  VMCORE
s_vn            fcn     "VM Load"
                endc
s_vb            fcn     "VM Bank"

; bk_set (for it): A = a handle, X -> its entry (BK_ENT bytes; in the pool or
; on the stack), vm_tmp the sectors in its runs, vm_n its pages: an entry it
; had goes, this one is kept. Carry set, X = INV_RECORD (the runs too short
; for the pages) or INSUFF_SPACE (no entry free).
bk_set          pshs    u
                sta     BK_H,x
                pshs    a,x             ; the handle, the entry 1
                lbsr    bk_drop
                ldb     ,s              ; long enough? 32 a page, 8 if small
                leax    pv_sm,pcr
                lda     b,x
                ldb     #32
                tsta
                beq     bks_z
                ldb     #8
bks_z           lda     vm_n
                mul
                cmpd    vm_tmp
                bhi     bks_bad
                leau    bk_tab,pcr      ; a free one
                ldb     #BK_N
bks_f           lda     BK_H,u
                inca
                beq     bks_c
                leau    BK_ENT,u
                decb
                bne     bks_f
                ldx     #INSUFF_SPACE
                bra     bks_x
bks_c           ldx     1,s
                ldb     #BK_ENT
bks_l           lda     ,x+
                sta     ,u+
                decb
                bne     bks_l
                ldx     #0
                leas    3,s
                andcc   #~CC_C
                puls    u,pc
bks_bad         ldx     #INV_RECORD
bks_x           leas    3,s
                orcc    #CC_C
                puls    u,pc

                ifndef  VMCORE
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
                bsr     bk_find
                bcs     vfl_n
                tst     BK_DRV,u        ; (a program's code: never)
                bmi     vfl_n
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

                endc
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
                bsr     bk_find
                bcs     bki_no
                stu     bk_e,pcr
                ldb     pv_sz,pcr       ; a page's sectors: 32, 8 if small
                bne     bki_p
                ldb     #32
bki_p           mul
                addb    pv_pc
                adca    #0
                std     vm_lsn
                lda     curDrive
                sta     vm_odrv
                lda     BK_DRV,u
                anda    #$7F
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
                ifndef  VMCORE
                fcb     $FF
                zmb     BK_ENT-1
                fcb     $FF
                zmb     BK_ENT-1

                endc
;----------------------------------------------------------------------
; vm_slot_io: Y = a slot, X = 8K of memory, vm_wr = 0 read / 1 write.
; Finds the swap file holding the slot, switches to its drive (its disk
; must be the one the pool saw: same ID), moves 32 sectors, and switches
; back. Carry set, X = the error.
;----------------------------------------------------------------------
                ifndef  VMCORE
vm_slot_io      clr     pv_pc       ; (0.561) the whole page: pieces 0-31
                lda     #32
                sta     pv_np
vm_sio          stx     vm_mem          ; (pv_pc, pv_np: the pieces)
                clr     bk_on,pcr
                cmpy    #BK_SLOT
                lbhs    bk_io
                cmpy    #HY_SLOT
                lbhs    hy_io
                ldb     moohN           ; the MOOH's blocks come first
                beq     vsi_sw
                clra
                pshs    d
                cmpy    ,s++
                bhs     vsi_ms
                lda     pv_np       ; a block: whole, or one piece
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
                inc     pv_pc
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
                addb    pv_pc       ; (0.561) from its first piece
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
                else
vm_slot_io      clr     pv_pc
                lda     #32
                sta     pv_np
vm_sio          stx     vm_mem
                clr     bk_on,pcr       ; (bk_io counts it up)
                lbra    bk_io
                endc
vsi_ok          lda     pv_np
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
                ifndef  VMCORE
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
                endc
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
                ifndef  VMCORE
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
                endc

;----------------------------------------------------------------------
; A program's code in its own file (2026-12-27; apps/vmbank.asm,
; docs/virtual-memory.md). A unit is 2K or 8K, whole in itself. Its last
; two bytes are where in it a list begins (0: none) of the addresses of
; the program's resident part in it: each byte the distance to the next
; address's high byte (from -1), 255 only a step of 255, 0 the end. The
; resident part begins on a page, so its page is added to that byte.
;
; cd_fix: U = the frame a page was read into (bk_e its entry). U kept.
;----------------------------------------------------------------------
cd_fix          ldx     bk_e,pcr
                tst     BK_DRV,x
                bpl     cdf_x
                pshs    u
                ldd     BK_BS,x
                std     cd_bs,pcr       ; (and the unit's sectors)
                lda     FR_PG,u
                ldb     FR_SZ,u
                stb     cd_n,pcr
                clrb
                tfr     d,x             ; X = the unit
cdf_u           lda     cd_un,pcr
                clrb
                leau    d,x             ; its end
                ldd     -2,u
                beq     cdf_n
                leay    d,x
                pshs    x,u
                leax    -1,x
cdf_l           ldb     ,y+
                beq     cdf_e
                abx
                cmpb    #255
                beq     cdf_l
                lda     ,x
                adda    cd_bs,pcr
                sta     ,x
                bra     cdf_l
cdf_e           puls    x,u
cdf_n           tfr     u,x
                lda     cd_n,pcr
                suba    cd_un,pcr
                sta     cd_n,pcr
                bhi     cdf_u
                ldx     vm_pp           ; its flags say so while it is in
                lda     ,x
                ora     #VP_COD
                sta     ,x
                puls    u
cdf_x           rts

cd_bs           fcb     0               ; the page to add,
cd_un           fcb     0               ;   a unit's sectors
cd_n            fcb     0

; vm_reset: every frame back to the pool, everything empty (EnterDeskTop:
; the program that owned the pages has ended)
;----------------------------------------------------------------------
                ifndef  VMCORE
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
                bne     vbk_cd          ;   (backed: a program's code only)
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
vbk_cd          bsr     ci_in
                bcc     vbk_ok
                bra     vbk_no

; ci_in (2026-12-30): X = the entry of vm_vp, a page still in its file: if it is a
; program's code (vmbank.asm) it is read into a block now, B = the block; carry
; set: it stays there. With no block free, one with code that nobody waits in is
; taken, for that can be read again. (A 128K Color Computer 3: the deskTop's code
; took all three blocks, and no accessory in banks could start.)
ci_in           stx     ci_x,pcr
                ldb     vm_vp
                lbsr    ci_code
                bcs     ci_r
                stu     ci_e,pcr
                lbsr    vm_salloc       ; Y = a free slot: a block?
                bcs     ci_st
                tfr     y,d
                tsta
                bne     ci_sf
                cmpb    moohN
                blo     ci_go
ci_sf           lbsr    vm_sfree        ; (the swap file's: slower than this)
ci_st           ldb     ci_ck,pcr       ; the next one round that may go
                lda     #VM_PAGES
                sta     ci_n,pcr
ci_l            incb
                andb    #VM_PAGES-1
                ldx     #VM_PT
                abx
                abx
                lda     ,x
                anda    #VP_USED|VP_RAM|VP_SWAP|VP_HI
                cmpa    #VP_USED|VP_SWAP
                bne     ci_nx
                lda     1,x
                cmpa    moohN
                bhs     ci_nx
                bsr     ci_code
                bcs     ci_nx
                bsr     ci_wait
                bne     ci_tk
ci_nx           dec     ci_n,pcr
                bne     ci_l
ci_no           orcc    #CC_C
ci_r            rts
ci_tk           stb     ci_ck,pcr
                lda     1,x             ; its block; it is in its file again
                pshs    a
                lda     #VP_USED|VP_SWAP|(BK_SLOT/256)
                addb    #BK_SLOT&255
                std     ,x
                puls    b
ci_go           stb     ci_b,pcr
                com     m_bhold         ; (as farcall.asm's: the button as it was)
                ldb     #1              ; a page of the pool to read through
                jsr     mm_alloc
                stx     ci_bf,pcr
                bcs     ci_nb
                lbsr    ci_read
                pshs    cc
                ldx     ci_bf,pcr
                ldb     #1
                jsr     mm_rel
                puls    cc
ci_nb           lda     #3              ; (the carry kept)
                sta     m_bhold
                ldb     ci_b,pcr
                bcs     ci_bad
                lda     #VP_USED|VP_SWAP
                std     [ci_x,pcr]
                rts                     ; (the carry clear)
ci_bad          clra
                tfr     d,y
                lbsr    vm_sfree
                bra     ci_no

; B = a page: a program's code? Carry clear, U = its handle's entry. B, X kept
ci_code         lbsr    bk_find
                bcs     ci_cx
                tst     BK_DRV,u
                bmi     ci_cx           ; (the carry clear)
                orcc    #CC_C
ci_cx           rts

; B = a page: Z set if it runs, or a far call on the stack goes back to it (a
; library's call in between may have noted its block). The stack: fc_ret's
; address, the segment (farcall.asm; fc_ret is found from the vector). B, X kept
ci_wait         stb     ci_v,pcr
                cmpb    fc_cur
                beq     ci_wx
                cmpb    vm_vp
                beq     ci_wx
                pshs    x
                ldx     SV_SWI3+1
                leax    FC_RETO,x
                stx     ci_fr,pcr
                leax    ,s
                cmpx    #STACK_BASE     ; (a task's own stack: not looked into)
                blo     ci_wy
ci_wl           cmpx    #STACK_TOP-3
                bhs     ci_wn
                ldd     ,x+
                cmpd    ci_fr,pcr
                bne     ci_wl
                lda     1,x
                cmpa    ci_v,pcr
                bne     ci_wl
ci_wy           clra
                fcb     $8C             ; (cmpx: over the lda)
ci_wn           lda     #1
                puls    x
                ldb     ci_v,pcr
                tsta
ci_wx           rts

; the page's 32 sectors into the block, then its addresses put right in it (as
; cd_fix does in a frame)
ci_read         clr     pv_sz,pcr
                clr     bg_tag,pcr      ; (pv_bmc is used)
                clr     ci_p,pcr
ci_rl           ldd     #1              ; (vm_wr 0, one sector)
                sta     vm_wr
                stb     pv_np
                lda     ci_p,pcr
                sta     pv_pc
                clra
                ldb     vm_vp
                addd    #BK_SLOT
                tfr     d,y
                ldx     ci_bf,pcr
                lbsr    vm_sio
                lbcs    ci_rx
                lda     ci_p,pcr
                ldb     #1
                lbsr    ci_io
                inc     ci_p,pcr
                lda     ci_p,pcr
                cmpa    #32
                blo     ci_rl
                clr     ci_p,pcr        ; the unit's first sector in the page
                lda     #$FF
                sta     ci_lt,pcr
                sta     ci_dp,pcr
ci_u            ldu     ci_e,pcr
                lda     ci_p,pcr
                adda    BK_UN,u
                deca
                lbsr    ci_lst
                ldd     254,x
                beq     ci_un
                std     ci_lp,pcr
                ldd     #$FFFF
                std     ci_ad,pcr
ci_f            lda     ci_lp,pcr       ; the list's next byte
                adda    ci_p,pcr
                lbsr    ci_lst
                ldb     ci_lp+1,pcr
                abx
                ldb     ,x
                beq     ci_un
                ldx     ci_lp,pcr
                leax    1,x
                stx     ci_lp,pcr
                pshs    b
                clra
                addd    ci_ad,pcr
                std     ci_ad,pcr
                puls    b
                incb
                beq     ci_f
                lda     ci_ad,pcr       ; that sector into the buffer, the one
                adda    ci_p,pcr        ;   back first
                cmpa    ci_dp,pcr
                beq     ci_fs
                pshs    a
                bsr     ci_put
                puls    a
                sta     ci_dp,pcr
                clrb
                bsr     ci_io
ci_fs           ldx     ci_bf,pcr
                ldb     ci_ad+1,pcr
                abx
                ldu     ci_e,pcr
                lda     ,x
                adda    BK_BS,u
                sta     ,x
                bra     ci_f
ci_un           ldu     ci_e,pcr
                lda     ci_p,pcr
                adda    BK_UN,u
                sta     ci_p,pcr
                cmpa    #32
                lblo    ci_u
                bsr     ci_put
                andcc   #~CC_C
ci_rx           rts
; the buffer's sector back into the block, if it holds one
ci_put          lda     ci_dp,pcr
                bmi     ci_rx
                ldb     #1
; A = a sector of the page: between the buffer and the block, B = 1 into it
ci_io           ldx     ci_bf,pcr
ci_ix           sta     pv_pc
                stb     vm_wr
                stx     vm_mem
                clra
                ldb     ci_b,pcr
                tfr     d,y
                lbra    vm_piece_mx
; A = a sector of the page: X = pv_bmc, holding it
ci_lst          leax    pv_bmc,pcr
                cmpa    ci_lt,pcr
                beq     ci_rx
                sta     ci_lt,pcr
                clrb
                pshs    x
                bsr     ci_ix
                puls    x,pc

ci_x            fdb     0               ; the page's entry,
ci_e            fdb     0               ;   its handle's in bk_tab,
ci_b            fcb     0               ;   its block
ci_ck           fcb     0               ; the page that gave a block last
ci_n            fcb     0
ci_v            fcb     0
ci_fr           fdb     0
ci_p            fcb     0
ci_lt           fcb     0               ; the sector in pv_bmc,
ci_dp           fcb     0               ;   in the buffer,
ci_bf           fdb     0               ;   its page
ci_lp           fdb     0               ; the list: its next byte,
ci_ad           fdb     0               ;   the last address

                endc
vm_reset        clra                    ; no frame kept for code
                clrb
                std     fc_cnt
                std     fc_cnt+2
                std     cd_h            ; (and cd_d)
                leax    bk_tab,pcr      ; nothing backed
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
                ifndef  VMCORE
                lbsr    bg_gone         ; the temporary file (after the frames:
                                        ;   it needs their room)
                endc
vm_clr          leax    pv_sm,pcr       ; (2026-12-26) no small handles
                ifndef  VMCORE
                ldy     #16+128+(BG_N+2)*BGE+24+4+1 ;   or quarters, 8K slots;
                                        ;   (2026-12-26) no big handles
                else
                ldy     #16
                endc
vmi_s           clr     ,x+
                leay    -1,y
                bne     vmi_s
                clr     pv_sz,pcr
                ldx     #VM_PT          ; everything empty
vmi_c           clr     ,x+
                cmpx    #VM_END
                blo     vmi_c
                ifndef  VMCORE
; (2026-12-28) a Color Computer 3's desk that stays on (drivers/desk3.asm) has
; its blocks from the top down, and they are still its: a full-screen mode took
; them after a program's end, and the desk's interrupt ran into the picture
                ldx     g_dirty+1       ; ("DS" of "DSK3" before the JMP's
                ldd     DK_MAG-DK_MARK,x ;  address: as Video finds it)
                cmpd    #$4453
                bne     vmi_nd
                ldb     DK_B0-DK_MARK,x
                subb    moohB0
vmi_d           cmpb    moohN
                bhs     vmi_nd
                pshs    b
                clra
                tfr     d,y
                lbsr    vm_sbit
                ora     ,x
                sta     ,x
                puls    b
                incb
                bra     vmi_d
vmi_nd          equ     *
                endc
                ldx     #VM_FR          ; frames: no page in them
                ldb     #VM_FRAMES
vmi_f           lda     #$FF
                sta     FR_VP,x
                leax    FR_ENT,x
                decb
                bne     vmi_f
                sta     VM_SS+SS_P      ; the streams: nothing mapped
                sta     VM_SS+SS_ENT+SS_P
                tfr     a,b
                std     VM_WC           ; the windows: nothing
                std     VM_WC+2
                rts

                ifndef  VMCORE
; The stream registers (docs/virtual-memory.md section 10; their code is the
; module "VM Streams", apps/vmstream.asm, loaded at the first stream call:
; here a call is a trampoline into it, the registers as the caller left
; them). VGetByte, VPutByte, VRead, VWrite, VFlush, and vm_nfio (the sliding
; text's, k_VMNfIO).
vs_get          pshs    d,x,y,u
                ldb     #0*2
                bra     vx_go
vs_put          pshs    d,x,y,u
                ldb     #1*2
                bra     vx_go
vs_read         pshs    d,x,y,u
                ldb     #2*2
                bra     vx_go
vs_write        pshs    d,x,y,u
                ldb     #3*2
                bra     vx_go
vs_flush        pshs    d,x,y,u
                ldb     #4*2
                bra     vx_go
vm_nfio         pshs    d,x,y,u
                ldb     #5*2
vx_go           ldx     #vx_desc
                jmp     md_go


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
                adda    pv_pc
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
BG_NR           equ     0               ; entry: runs of its record held
BG_NP           equ     3               ;   pages (word; 0: free)
BG_BM           equ     5               ;   sectors of bitmap
BG_RUN          equ     8               ;   its record's runs (HyRuns' 6
BG_RN           equ     6               ;   bytes each; room for this many)
BGE             equ     BG_RUN+6*BG_RN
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
                beq     vmaw_bad
                cmpx    #BG_MAXP
                bhi     vmaw_bad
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
                bsr     bg_ext          ; its place: its record's runs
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
                std     vm_lsn
                leax    pv_bmc,pcr
                stx     vm_mem
                lda     #1
                sta     pv_np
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

; bg_ext: bg_need sectors for the entry bg_e (number bg_i): the program's
; HyFS temporary file (made at the first), its record bg_i grown to hold
; them, the record's runs in the entry. Carry set, X = error: none.
bg_ext          tst     bg_fok,pcr
                bne     bge_t
                lbsr    bg_open
                bcs     bge_f
bge_t           bsr     bg_runs
                bcc     bge_h
                clr     bg_have,pcr             ; (no such record yet)
                clr     bg_have+1,pcr
bge_h           ldd     bg_have,pcr
                cmpd    bg_need,pcr
                bhs     bge_ok
                ldd     bg_need,pcr             ; short: the rest, unwritten
                subd    bg_have,pcr
                tfr     d,y
                lda     #5
                sta     bg_cn,pcr
                lda     bg_i,pcr
                ldb     bg_file,pcr
                ldx     bg_file+1,pcr
                lbsr    bg_hy
                bcs     bge_f
                bsr     bg_runs
                bcs     bge_f
                ldd     bg_have,pcr
                cmpd    bg_need,pcr
                blo     bge_n
bge_ok          andcc   #~CC_C
                rts
bge_n           ldx     #INSUFF_SPACE
bge_f           orcc    #CC_C
                rts

; the record bg_i's runs into the entry bg_e: BG_NR; bg_have its sectors
; (saturated at 65535). Carry set: none, or more than BG_RN.
bg_runs         lda     #6
                sta     bg_cn,pcr
                ldy     #diskBlkBuf     ; (outside the MOOH's window: the
                ldu     #BG_RN          ;   writer would fill what is mapped
                lda     bg_i,pcr        ;   at $2000 as it runs)
                ldb     bg_file,pcr
                ldx     bg_file+1,pcr
                lbsr    bg_hy
                bcs     bgr_x
                cmpu    #BG_RN
                bhi     bgr_no                  ; (too scattered)
                ldx     bg_e,pcr
                tfr     u,d
                stb     BG_NR,x
                leax    BG_RUN,x
                ldy     #diskBlkBuf
                clra
                clrb
                std     bg_have,pcr
bgr_s           cmpu    #0
                beq     bgr_d
                ldb     #6              ; a run into the entry
bgr_m           lda     ,y+
                sta     ,x+
                decb
                bne     bgr_m
                lda     -3,x            ; its sectors (bit 23: unwritten,
                anda    #$7F            ;   still room)
                bne     bgr_sat
                ldd     bg_have,pcr
                addd    -2,x
                bcs     bgr_sat
                std     bg_have,pcr
                leau    -1,u
                bra     bgr_s
bgr_sat         ldd     #$FFFF
                std     bg_have,pcr
bgr_d           andcc   #~CC_C
                rts
bgr_no          ldx     #INSUFF_SPACE
                orcc    #CC_C
bgr_x           rts

; where the program's memory goes: the first hard drive with a memory pool
; behind its volume (2026-12-29: "Memory Pool", drivers/hypool.asm; bg_nm 0),
; else the first that takes a HyFS temporary file ("HyFS Memory"; bg_nm 1). The
; two answer the same calls. bg_drv, bg_file: which drive, the program's number
bg_open         ldx     bv_fs           ; (no HyFS module: no such drive)
                bne     bgp_a
                ldx     #INSUFF_SPACE
                orcc    #CC_C
                rts
bgp_a           clr     bg_nm,pcr
bgp_2           clr     bg_drv,pcr
bgp_l           ldb     bg_drv,pcr
                cmpb    numDrives
                bhs     bgp_no
                ldx     #driveType
                lda     b,x
                bita    #DRV_KIND
                beq     bgp_n
                lda     #4
                sta     bg_cn,pcr
                bsr     bg_hy
                bcc     bgp_ok
                stx     bg_er,pcr
bgp_n           inc     bg_drv,pcr
                bra     bgp_l
bgp_no          tst     bg_nm,pcr       ; no pool on any: a file, then
                bne     bgp_nn
                inc     bg_nm,pcr
                bra     bgp_2
bgp_nn          ldx     bg_er,pcr       ; the last drive's error
                orcc    #CC_C
                rts
bgp_ok          stb     bg_file,pcr
                stx     bg_file+1,pcr
                lda     #1
                sta     bg_fok,pcr
                andcc   #~CC_C
                rts

; HyFS's own call bg_cn (4 HyTemp, 5 HyGrow, 6 HyRuns, 7 HyDel) on drive
; bg_drv, the registers as the call takes them (docs/hyfs.md). (2026-12-27)
; Straight to the HyFS module (its +17) with "HyFS Memory" loaded for the call,
; as File Tools does it, but without File Tools: beside a program on a stock
; 64K there is no room for both. The descriptor and the name are on the stack:
; this module's own bytes are not to be seen while the window shows another
; block. The current drive and folder are put back.
bg_hy           pshs    d,x,y,u
                clrb                    ; the frames holding nothing go back to
bgh_i           pshs    b               ;   the pool first: the module needs
                lbsr    vm_fent         ;   the room (18 pages)
                tst     FR_PG,u
                beq     bgh_j
                lda     FR_VP,u
                inca
                bne     bgh_j
                ldb     ,s
                lbsr    vm_frel
bgh_j           puls    b
                incb
                cmpb    #VM_FRAMES
                blo     bgh_i
                ldb     curDrive
                stb     bg_sd,pcr
                ldx     rbf_dir
                pshs    x
                leas    -18,s           ; descriptor 0, name 6, folder 18,
                ldd     #$FF01          ;   the registers 20
                std     ,s
                leay    6,s
                sty     2,s
                leax    s_mp,pcr
                tst     bg_nm,pcr
                beq     bgh_nm
                leax    s_hm,pcr
bgh_nm          equ     *
                ldb     #12
bgh_n           lda     ,x+
                sta     ,y+
                decb
                bne     bgh_n
                leax    ,s              ; loaded, its routine with A = 0
                clra
                bsr     bgh_go
                bcs     bgh_e
                lda     bg_drv,pcr
                adda    #8
                jsr     k_SetDevice
                bcs     bgh_f
                ldu     bv_fs           ; given to the HyFS module, called,
                leay    ,s              ;   taken back
                sty     9,u
                leax    20,s
                lda     bg_cn,pcr
                jsr     17,u
bgh_f           pshs    cc,x
                ldu     bv_fs
                ldx     #0
                stx     9,u
                leax    3,s
                jsr     md_free
                puls    cc,x
bgh_e           bcc     bgh_k
                stx     22,s            ; (the error)
bgh_k           pshs    cc
                lda     bg_sd,pcr
                adda    #8
                jsr     k_SetDevice
                ldx     19,s
                stx     rbf_dir
                puls    cc
                leas    20,s
                puls    d,x,y,u,pc
bgh_go          pshs    d,x,y,u
                clrb
                jmp     md_go
s_mp            fcn     "Memory Pool"   ; (as long as the other)
s_hm            fcn     "HyFS Memory"

;----------------------------------------------------------------------
; Ordinary handles on HyFS (2026-12-27). A machine whose drive is HyFS has no
; swap file: a page with no MOOH block or swap slot for it goes to the
; program's temporary file, record 4 (8K pages) or 5 (2K pages). There are
; 128 virtual pages in all, so each has a place of its own there, page x 32
; or x 8 sectors in: no slots to give out or take back. Its "slot" is
; HY_SLOT + the page. The entries (hy_ent) are as a big handle's, BG_BM the
; pages the record has room for.
;
; hy_slot: B = a virtual page, A = its size (VM_FPG or VM_SPG) -> Y = its
; slot; carry set: no room was made for it. X, U kept.
hy_slot         pshs    x
                leax    hy_ent,pcr
                cmpa    #VM_SPG
                bne     hys_1
                leax    BGE,x
hys_1           cmpb    BG_BM,x
                bhs     hys_no
                lda     #HY_SLOT/256
                tfr     d,y
                andcc   #~CC_C
                puls    x,pc
hys_no          orcc    #CC_C
                puls    x,pc

; the streams module's vm_salloc: for the page vm_pte found (vm_vp)
vm_sallocs      lbsr    vm_salloc
                bcc     hys_x
                ldb     vm_vp
                lda     #VM_FPG
                bra     hy_slot
hys_x           rts

; vm_sio's side of it: Y = HY_SLOT + the page, pv_pc its first piece
hy_io           pshs    u
                ldd     bg_e,pcr        ; (a big handle's work may have asked
                pshs    d               ;   for the frame)
                leax    hy_ent,pcr
                tfr     y,d
                lda     #32
                tst     pv_sz,pcr
                beq     hyi_1
                leax    BGE,x
                lda     #8
hyi_1           stx     bg_e,pcr
                mul
                addb    pv_pc
                adca    #0
                std     vm_lsn
                lbsr    bg_rw
                puls    d
                std     bg_e,pcr        ; (the carry kept)
                bcs     hyi_x
                ldx     #0
hyi_x           puls    u,pc

; hy_prep: a handle was made (vm_vp its first page, vm_h, pv_af: small). If
; every page promised so far fits the MOOH's blocks and the swap files,
; nothing. Else the record is grown to hold its pages now, before frames
; take the pool the HyFS calls need. No HyFS drive, or no room: as before
; (a page with nowhere to go fails when it must leave its frame). r0-r15 kept.
hy_prep         lda     cd_h            ; (code in its own file: no place)
                inca
                lbeq    hyp_x
                ldx     #VM_OBJ         ; promised, in 2K
                clrb
                pshs    b
                clra
                pshs    d               ; sum 0, handle 2
hyp_l           lda     1,x
                beq     hyp_n
                lda     2,s             ; (code in its own file: none)
                inca
                cmpa    cd_h
                beq     hyp_n
                eora    cd_d            ; (an accessory's; bit 7 apart)
                lsla
                beq     hyp_n
                lda     1,x
                ldb     ,x
                cmpb    #$FE            ; (a big one: its own record)
                beq     hyp_n
                leay    pv_sm,pcr
                ldb     2,s
                tst     b,y
                bne     hyp_s
                ldb     #4
                bra     hyp_m
hyp_s           ldb     #1
hyp_m           mul
                addd    ,s
                std     ,s
hyp_n           leax    2,x
                inc     2,s
                ldb     2,s
                cmpb    #VM_OBJS
                blo     hyp_l
                ldb     moohN           ; the room there is, in 2K
                clra
                pshs    d
                ldx     #sw_tab
                ldy     #4
hyp_w           tst     SW_DRV,x
                bmi     hyp_wn
                ldb     SW_SLOTS,x
                clra
                addd    ,s
                std     ,s
hyp_wn          leax    SW_ENT,x
                leay    -1,y
                bne     hyp_w
                puls    d
                lslb
                rola
                lslb
                rola
                cmpd    ,s
                leas    3,s
                bhs     hyp_x           ; it all fits
                ldb     vm_h            ; the pages the record must hold
                ldx     #VM_OBJ
                abx
                abx
                lda     1,x
                adda    ,x
                leax    hy_ent,pcr
                ldb     #BG_N
                tst     pv_af,pcr
                beq     hyp_e
                leax    BGE,x
                incb
hyp_e           cmpa    BG_BM,x
                bls     hyp_x           ; it does
                stx     bg_e,pcr
                stb     bg_i,pcr
                sta     hy_n,pcr
                ldb     #32
                tst     pv_af,pcr
                beq     hyp_z
                ldb     #8
hyp_z           mul
                std     bg_need,pcr
                ldx     #r0             ; r0-r15 over the disk calls
                ldb     #16
hyp_sv          ldy     ,x++
                pshs    y
                decb
                bne     hyp_sv
                lbsr    bg_ext
                bcs     hyp_no
                ldx     bg_e,pcr
                lda     hy_n,pcr
                sta     BG_BM,x
hyp_no          ldx     #r0+32
                ldb     #16
hyp_rs          puls    y
                sty     ,--x
                decb
                bne     hyp_rs
hyp_x           rts
hy_n            fcb     0

; no handle left at all: the temporary file goes (the next makes it again)
bg_idle         ldx     #VM_OBJ
                ldb     #VM_OBJS
bgk_l           tst     1,x
                bne     bgk_x
                leax    2,x
                decb
                bne     bgk_l
                bra     bg_gone
bgk_x           rts

; the program's temporary file deleted (its records with it)
bg_gone         tst     bg_fok,pcr
                beq     bgg_x
                clr     bg_fok,pcr
                clr     hy_ent+BG_BM,pcr ; (the small handles' records too)
                clr     hy_ent+BGE+BG_BM,pcr
                lda     #7
                sta     bg_cn,pcr
                ldb     bg_file,pcr
                ldx     bg_file+1,pcr
                lbsr    bg_hy
bgg_x           rts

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

; the I/O Manager's part for a big page: sector vm_lsn of bg_e's data (the
; record's runs, 24 bits on the disk), vm_mem, pv_np sectors, vm_wr: HyFS's
; raw sectors, one run at a time
bg_rw           clr     bk_on,pcr
                ldd     vm_lsn
                std     bgr_ix,pcr
                ldd     bv_fs
                tst     vm_wr
                beq     bgq_r
                addd    #14
                bra     bgq_s
bgq_r           addd    #11
bgq_s           std     bgr_a,pcr
                lda     pv_np
                sta     bgr_n,pcr
bgq_l           ldx     bg_e,pcr
                lda     BG_NR,x
                leax    BG_RUN,x
                sta     bgr_c,pcr
                ldd     bgr_ix,pcr
bgq_f           tst     bgr_c,pcr
                lbeq    bgq_no
                pshs    d
                lda     3,x
                anda    #$7F
                bne     bgq_h           ; (past 64K sectors: it holds it)
                ldd     4,x
                cmpd    ,s
                bhi     bgq_h
                ldd     ,s
                subd    4,x
                std     ,s
                puls    d
                leax    6,x
                dec     bgr_c,pcr
                bra     bgq_f
bgq_h           puls    d               ; D = the sector in this run
                std     bgr_ofs,pcr
                lda     3,x             ; the sectors it has left: capped
                anda    #$7F            ;   at what is wanted
                bne     bgq_c
                ldd     4,x
                subd    bgr_ofs,pcr
                tsta
                bne     bgq_c
                cmpb    bgr_n,pcr
                bhs     bgq_c
                tfr     b,a
                bra     bgq_g
bgq_c           lda     bgr_n,pcr
bgq_g           sta     bgr_k,pcr
                ldd     1,x             ; its LSN + the sector
                addd    bgr_ofs,pcr
                tfr     d,y
                lda     ,x
                adca    #0
                tfr     a,b
                tfr     y,x
                ldy     vm_mem
                clra
                pshs    b
                lda     bgr_k,pcr
                tfr     a,b
                clra
                tfr     d,u
                puls    b
                lda     bg_drv,pcr
                jsr     [bgr_a,pcr]
                bcs     bgq_x
                ldb     bgr_k,pcr       ; on: that many sectors further
                clra
                addd    bgr_ix,pcr
                std     bgr_ix,pcr
                ldd     vm_mem
                adda    bgr_k,pcr
                adda    bgr_k,pcr       ; (256 bytes each)
                std     vm_mem
                lda     bgr_n,pcr
                suba    bgr_k,pcr
                sta     bgr_n,pcr
                lbne    bgq_l
                andcc   #~CC_C
                rts
bgq_no          ldx     #INSUFF_SPACE
                orcc    #CC_C
bgq_x           rts

; X = a big entry, D = a page -> D = its first sector
bg_pl           lslb
                rola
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
                bsr     bg_bfe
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
                bsr     bg_bfe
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
                inca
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
                std     vm_lsn
                leax    pv_bmc,pcr
                stx     vm_mem
                lda     #1
                sta     pv_np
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
                std     vm_lsn
                leax    pv_bmc,pcr
                stx     vm_mem
                lda     #1
                sta     pv_np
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
                sta     pv_np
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
                bsr     bg_bmw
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
                bsr     bg_wr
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
bgj_l           ldd     bg_s,pcr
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
                sta     pv_np
                clr     vm_wr
                pshs    u
                lbsr    bg_rw
                puls    u
                bcs     bgj_x
                bra     bgi_nx
bgi_z           lbsr    bg_da
                tfr     d,x
                leay    $0200,x
                clra
                clrb
bgi_zl          std     ,x++
                pshs    y
                cmpx    ,s++
                blo     bgi_zl
bgi_nx          inc     bg_k,pcr
                lda     bg_k,pcr
                cmpa    bg_n,pcr
                blo     bgj_l
                andcc   #~CC_C
bgj_x           rts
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

                endc
; (2026-12-26) small pages' state: in the module itself, as the data area
; after it is not cleared when the module loads
pv_sm           zmb     16              ; each handle: 2K pages (1)
                ifndef  VMCORE
pv_su           zmb     128             ; each carrier: quarters in use
bg_tab          zmb     BG_N*BGE        ; (2026-12-26) the big handles (vm_clr)
hy_ent          zmb     2*BGE           ; (2026-12-27) records 4 and 5: 8K, 2K pages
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
bg_have         fdb     0               ; the record's sectors
bgr_ix          fdb     0               ; bg_rw: the sector, relative
bgr_ofs         fdb     0
bgr_a           fdb     0               ;   the raw call
bgr_n           fcb     0               ;   sectors left
bgr_k           fcb     0               ;   in this piece
bgr_c           fcb     0               ;   runs left to look in
bg_cn           fcb     0               ; a HyFS call's number
bg_sd           fcb     0               ;   the drive to put back
bg_file         fcb     0,0,0           ; the program's temporary file
bg_drv          fcb     0               ;   its drive
bg_fok          fcb     0               ;   1: made
bg_nm           fcb     0               ; 0: in a memory pool, 1: a temporary file
bg_er           fdb     INSUFF_SPACE    ; why no drive took one
pv_sa           fcb     0               ; (VMMapW: was it mapped)
                endc
pv_sz           fcb     0               ; a page's sectors if 8 (0: 32)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
; its data memory (the streams' piece buffers are the streams module's now)
pv_blk          equ     mod_end+0       ; vm_piece_mx: the block,
pv_lo           equ     mod_end+1       ;   the module's segments,
pv_hi           equ     mod_end+2
pv_own          equ     mod_end+3       ;   the window's own block,
pv_n            equ     mod_end+4       ;   8-byte steps left
pv_fix          equ     mod_end+5       ; (0.567) the swap drive is not a floppy
pv_fs           equ     mod_end+6       ; (2026-12-26) the frame wanted: VM_FPG, VM_SPG
pv_mh           equ     mod_end+7       ; VMMap's handle
pv_af           equ     mod_end+8       ; VMAlloc's: small; VMFree's
PV_END          equ     mod_end+9
                ifndef  VMCORE
pv_bmc          equ     PV_END          ; (2026-12-26) a big handle's bitmap sector
                endc
                ifndef  VMCORE
PV_DATA         equ     9+256         ; (the sliding text's 512, sw_tmp and sw_ld, are in vmsw.asm now)
                else
PV_DATA         equ     9
                endc
