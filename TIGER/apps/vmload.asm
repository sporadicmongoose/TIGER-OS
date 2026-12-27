; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vmload.asm - "VM Load": VMLoadVLIR and VMBack, split from the VM Manager
; (2026-12-27): work a program asks for once, as it starts. The manager's
; trampolines read it in for a call and let it go after it. It
; reaches the manager through the Kernal's stubs and the manager's
; descriptor (vm_piece_mx, bk_set): the manager's own data cannot be seen
; from here when it is in a window block (MOOH, Color Computer 3).
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "ksyms.inc"
                include "vnsyms.inc"
                include "geosapi.inc"
                include "vmcommon.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     vn_exports
                fdb     0
mod_name        fcs     "VM Load"
vn_exports      fdb     vm_lvlir,vm_back

; the manager's routines, through its descriptor: a call as it was there
vm_piece_mx     pshs    d,x,y,u
                ldb     #24*2
                bra     vnc_go
bk_set          pshs    d,x,y,u
                ldb     #25*2
vnc_go          ldx     #vm_desc
                jmp     md_go

;----------------------------------------------------------------------
; VMBack (the system's only): A = the handle, r0 -> the request, as
; vmmgr.asm's "Backed pages" says. The entry is made on the stack.
;----------------------------------------------------------------------
vm_back         pshs    u
                leas    -BK_ENT,s
                sta     vm_h
                ldu     <r0             ; (0,u the drive, 1,u the runs)
                cmpa    #VM_OBJS
                lbhs    bkb_bad
                tfr     a,b
                ldx     #VM_OBJ
                abx
                abx
                ldd     ,x              ; first page, pages
                tstb
                lbeq    bkb_bad
                cmpa    #$FE            ; (a big handle is not backed so)
                lbeq    bkb_bad
                sta     vm_vp
                stb     vm_n
                stb     vm_n2
                ldx     #VM_PT          ; every page fresh
                tfr     a,b
                abx
                abx
bkb_f           ldd     ,x++
                cmpa    #VP_USED
                bne     bkb_bad
                dec     vm_n2
                bne     bkb_f
                ldb     1,u             ; its runs
                beq     bkb_bad
                cmpb    #BK_RUNS
                bhi     bkb_full
                lda     ,u
                sta     BK_DRV,s
                stb     BK_NR,s
                leax    BK_R,s
                leay    2,u
                clr     vm_tmp          ; sectors in all
                clr     vm_tmp+1
                stb     vm_n2
bkb_r           lda     ,y              ; the high bytes: none yet
                ora     3,y
                bne     bkb_bad
                ldd     1,y
                std     ,x++
                ldd     4,y
                std     ,x++
                addd    vm_tmp
                std     vm_tmp
                bcs     bkb_bad
                leay    6,y
                dec     vm_n2
                bne     bkb_r
                lda     vm_h
                leax    ,s
                lbsr    bk_set
                bcs     bkb_err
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
                bra     bkb_x
bkb_full        ldx     #INSUFF_SPACE
                bra     bkb_err
bkb_bad         ldx     #INV_RECORD
bkb_err         orcc    #CC_C
bkb_x           leas    BK_ENT,s
                puls    u,pc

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
                jsr     k_VMAlloc       ; A = the handle
                lbcs    vl_cl
                sta     vl_h,pcr
                clr     vl_i,pcr
vl_l            lda     vl_i,pcr
                jsr     PointRecord
                lbcs    vl_err
                lda     vl_h,pcr
                ldb     vl_i,pcr
                jsr     k_VMBlock
                bcs     vl_fr
                lbsr    vl_blk          ; (0.688) into its block, a sector at
                lbcs    vl_err          ;   a time (this module may be in the
                lbra    vl_len          ;   window: never mapped over itself)
vl_fr           lda     vl_h,pcr        ; through a frame
                ldb     vl_i,pcr
                jsr     k_VMMap
                lbcs    vl_err
                tfr     y,x
                lbsr    vl_rd
                pshs    cc,x
                lda     vl_h,pcr
                ldb     vl_i,pcr
                ldx     #1              ; (changed: to its slot)
                jsr     k_VMUnmap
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
                clr     pv_pc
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
                inc     pv_pc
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
; TigerWRITE 0.045 asks at start): the manager is let go, so it does
; not sit in the pool beside the program (23 pages: the File Selector then
; had no room). Read again when next called. Its code runs on to the
; return: nothing is allocated before it. (In a block: md_free keeps it.)
                ldx     #VM_OBJ
vnv_l           tst     1,x
                bne     vnv_x
                leax    2,x
                cmpx    #VM_OBJ+VM_OBJS*2
                blo     vnv_l
                jsr     k_vmrst
                ldx     #vm_desc
                jsr     md_free
vnv_x           puls    x
                orcc    #CC_C
                puls    u,pc
vl_err          pshs    x
                jsr     CloseRecordFile
                lda     vl_h,pcr
                jsr     k_VMFree
                puls    x
                bra     vl_x
vl_tab          fdb     0
vl_base         fdb     0
vl_n            fcb     0
vl_h            fcb     0
vl_i            fcb     0


                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
