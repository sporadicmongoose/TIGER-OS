; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vmbank.asm - "VM Bank" (2026-12-27): VMLoadVLIR with r0 = 0, called by an
; application as it starts: its own file's code (tools/mkprog.py), which
; follows its module there from the next whole sector: banks of 8K.
; A bit 0: each is four pieces of 2K, whole in themselves; clear: it is one.
; Bit 1: the program uses no other VM call (on a stock 64K the Kernal loads
; "VM Core" then). vmCode is set for the far calls, which count pieces of 2K
; (CD_PCS: in pages of 8K). -> A = the handle, B = its pages. Carry set, X =
; the error.
;   The pages are backed by the file: with no MMU nothing is read now, the
; manager brings a page in when it is called, its addresses corrected
; (vmmgr.asm cd_fix). With blocks (MOOH, Color Computer 3) they are filled
; here, once (vb_fill), as far as there are blocks.
;   A unit is 2K or 8K. Its last two bytes are where in it a list begins (0:
; none) of the addresses of the program's resident part in it: each byte the
; distance to the next address's high byte (from -1), 255 only a step of
; 255, 0 the end. The resident part begins on a page, so its page is added
; to that byte.
;   The manager's trampoline reads this module in for the call and lets it go
; after it, as "VM Load". The file: la_r1, the descriptor LdApplic loaded,
; on the current drive.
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
                fdb     vb_exports
                fdb     256             ; (vb_buf)
mod_name        fcs     "VM Bank"
vb_exports      fdb     vb_own

; the manager's routines, through its descriptor: a call as it was there
vm_piece_mx     pshs    d,x,y,u
                ldb     #24*2
                bra     vnc_go
bk_set          pshs    d,x,y,u
                ldb     #25*2
vnc_go          ldx     #vm_desc
                jmp     md_go

; A bit 7: the desk accessory over the application has ended (farcall.asm
; fc_out): its pieces no longer wait, its pages are freed. If no handle is
; left the VM Manager goes (it may be VM Core: the application would get no
; memory from that), and with no code of the application's the far calls too
vb_end          pshs    u
                ldb     cd_d
                lslb
                beq     vbe_x
                ldx     #VM_OBJ-2
                abx
                ldd     ,x              ; first page, pages
                ldx     #FC_WT
                pshs    d
vbe_l           lda     ,x
                beq     vbe_n
                anda    #$7F
                suba    ,s
                cmpa    1,s
                bhs     vbe_n
                ldb     1,x             ; (its home; the rest: who waits there)
                andb    #VM_FRAMES-1
                ldu     #fc_cnt
                dec     b,u
                pshs    x               ; out of the list: no gaps (far calls'
vbe_g           ldu     2,x             ;   hget stops at the first free one)
                cmpx    #FC_WT+32-2
                bhs     vbe_h
                stu     ,x++
                bra     vbe_g
vbe_h           clr     ,x
                puls    x
                bra     vbe_c
vbe_n           leax    2,x
vbe_c           equ     *
                cmpx    #FC_WT+32
                blo     vbe_l
                leas    2,s
                lda     cd_d
                deca
                anda    #~CD_PCS
                clr     cd_d
                jsr     k_VMFree
                ldx     #VM_OBJ
                ldb     #VM_OBJS
vbe_o           tst     1,x
                bne     vbe_x
                leax    2,x
                decb
                bne     vbe_o
                jsr     k_vmrst
                ldd     #s_vmmod
                std     vm_desc+2       ; (MD_NAME)
                ldx     #vm_desc
                jsr     md_free
                lda     vmCode
                inca
                bne     vbe_x
                ldx     #fc_swi3
                stx     SV_SWI3+1
                ldx     #fc_desc
                jsr     md_free
vbe_x           andcc   #~CC_C
                puls    u,pc

vb_own          tsta
                lbmi    vb_end
                pshs    u
                leas    -BK_ENT,s
                anda    #1              ; (bit 1 is the Kernal's: VM Core)
                sta     vo_k,pcr
                lbsr    vo_fd
                lbcs    bkb_err
                ldx     appBase         ; the module's sectors, and the two
                ldd     2,x             ;   before it (M_SIZE)
                addd    #255
                tfr     a,b
                clra
                addd    #2
                std     vo_1,pcr
                ldd     rbf_scratch+FD_SZ256
                subd    vo_1,pcr
                lbls    bkb_bad
                std     vo_n,pcr
                ldx     #8*256+32       ; a unit's sectors, a page's
                tst     vo_k,pcr
                bne     vo_1a
                ldx     #32*256+32
vo_1a           stx     vo_u,pcr
                clr     vo_k,pcr        ; (now: VMAlloc's small bit)
                cmpx    #8*256+32
                bne     vo_pg
                tst     moohN           ; blocks: pages of 8K all the same
                bne     vo_pg
                lda     #8
                sta     vo_u+1,pcr
                lda     #$80
                sta     vo_k,pcr
vo_pg           ldd     vo_n,pcr        ; pages
                ldx     #0
vo_pl           leax    1,x
                subb    vo_u+1,pcr
                sbca    #0
                bcs     vo_pd
                bne     vo_pl
                tstb
                bne     vo_pl
vo_pd           cmpx    #64
                lbhi    bkb_full
                tfr     x,d
                stb     vm_n
                orb     vo_k,pcr
                tfr     b,a
                ldb     cd_h            ; (an application's, under an accessory)
                stb     vo_ch,pcr
                ldb     #$FF
                stb     cd_h
                jsr     k_VMAlloc
                pshs    cc,a
                lda     vo_ch,pcr
                sta     cd_h
                puls    cc,a
                lbcs    bkb_err
                sta     vo_h,pcr
                lbsr    vo_fd           ; (again: that may have read)
                lbcs    vo_err
                clr     BK_NR,s         ; the runs
                leay    BK_R-4,s
                ldd     #0
                std     vm_tmp
vo_l            ldd     vo_1,pcr
                addd    vm_tmp
                pshs    y
                jsr     vr_map          ; D = where it is (X, U lost)
                puls    y
                lbcs    vo_err
                tst     BK_NR,s
                beq     vo_nr
                std     vo_t,pcr        ; next to the one before?
                ldd     ,y
                addd    2,y
                cmpd    vo_t,pcr
                beq     vo_x1
                ldd     vo_t,pcr
vo_nr           leay    4,y
                std     ,y
                ldd     #0
                std     2,y
                inc     BK_NR,s
                lda     BK_NR,s
                cmpa    #BK_RUNS
                bls     vo_x1
                ldx     #INSUFF_SPACE   ; (in too many places)
                lbra    vo_err
vo_x1           ldd     2,y
                addd    #1
                std     2,y
                ldd     vm_tmp
                addd    #1
                std     vm_tmp
                cmpd    vo_n,pcr
                blo     vo_l
                lda     curDrive
                ora     #$80
                sta     BK_DRV,s
                lda     appBase
                ldb     vo_u,pcr
                std     BK_BS,s
                lda     vo_h,pcr
                sta     vm_h
                ldb     vm_h
                ldx     #VM_OBJ
                abx
                abx
                ldd     ,x
                sta     vm_vp
                stb     vm_n
                stb     vo_n,pcr
                lbsr    bkb_set1
                lbcs    vo_err
                tst     moohN
                beq     vo_nb
                leax    ,s
                lbsr    vb_fill
                lbcs    vo_err
vo_nb           lda     vo_h,pcr
                sta     vm_h
                ldb     vo_k,pcr
                bne     vo_sm
                ora     #CD_PCS
vo_sm           ldb     da_h            ; a desk accessory's: the far calls find
                incb                    ;   it by where they are made (farcall.asm
                beq     vo_ap           ;   which)
                ldx     da_base
                cmpx    appBase
                bne     vo_ap
                inca
                sta     cd_d
                bra     vo_ok
vo_ap           sta     vmCode
                anda    #~CD_PCS
                inca
                sta     cd_h
vo_ok           lda     vo_h,pcr
                ldb     vo_n,pcr
                andcc   #~CC_C
                lbra    bkb_x
vo_err          pshs    x
                lda     vo_h,pcr
                jsr     k_VMFree
                puls    x
                lbra    bkb_err
; the program's file descriptor into rbf_scratch
vo_fd           lda     la_r1+1
                ldb     la_r1
                jsr     f_geos_to_lsn
                ldx     #rbf_scratch
                jmp     rbf_read_lsn
FD_SZ256        equ     9+1             ; its size / 256 (RBF's FD.SIZ)
vo_k            fcb     0
vo_h            fcb     0
vo_ch           fcb     0
vo_1            fdb     0
vo_n            fdb     0
vo_u            fdb     0
vo_t            fdb     0
bkb_full        ldx     #INSUFF_SPACE
                bra     bkb_err
bkb_bad         ldx     #INV_RECORD
bkb_err         orcc    #CC_C
bkb_x           leas    BK_ENT,s
                puls    u,pc

; X = the entry: kept by the manager, its pages in their places
bkb_set1        leax    2,s
                lda     vm_h
                lbsr    bk_set
                bcs     bks_x
                ldb     vm_vp           ; each page: in its place already
                stb     vb_vp,pcr
                ldx     #VM_PT
                abx
                abx
                addb    #BK_SLOT&255    ; the slot's low byte
bkb_p           lda     #VP_USED|VP_SWAP|(BK_SLOT/256)
                std     ,x++
                incb
                dec     vm_n
                bne     bkb_p
                andcc   #~CC_C
bks_x           rts

;----------------------------------------------------------------------
; vb_fill: X = the entry: its pages into blocks, in order, while there are
; any; the others stay in the file. Each sector is read once, corrected in
; diskBlkBuf and copied in. Carry set, X = the error: a sector not read.
;----------------------------------------------------------------------
vb_fill         stx     vb_e,pcr
                clr     vb_p,pcr
vbf_p           lbsr    vb_pte          ; a fresh page to VMBlock
                ldd     ,x
                std     vb_was,pcr
                ldd     #VP_USED*256
                std     ,x
                lda     vo_h,pcr
                ldb     vb_p,pcr
                jsr     k_VMBlock
                bcc     vbf_b
                lbsr    vb_pte          ; no block: the file's from here on
                ldd     vb_was,pcr
                std     ,x
                andcc   #~CC_C
                rts
vbf_b           suba    moohB0
                sta     vb_b,pcr
                clr     vb_u,pcr        ; the unit's first sector in the page
vbf_u           ldb     vb_u,pcr        ; its last sector: the list's place
                addb    vo_u,pcr
                decb
                lbsr    vb_tab
                lbcs    vbf_x
                ldd     254,x
                std     vb_t,pcr
                bne     vbf_l
                ldd     #$FFFF
                bra     vbf_a
vbf_l           ldd     #$FFFF
                std     vb_a,pcr
                lbsr    vb_next
                lbcs    vbf_x
vbf_a           std     vb_na,pcr
                clr     vb_s,pcr
vbf_s           ldb     vb_s,pcr
                addb    vb_u,pcr
                ldx     #diskBlkBuf
                lbsr    vb_read
                bcs     vbf_x
vbf_c           ldd     vb_na,pcr       ; its addresses
                cmpa    vb_s,pcr
                bne     vbf_w
                ldx     #diskBlkBuf
                abx
                ldy     vb_e,pcr
                lda     ,x
                adda    BK_BS,y
                sta     ,x
                lbsr    vb_next
                bcs     vbf_x
                std     vb_na,pcr
                bra     vbf_c
vbf_w           ldd     #diskBlkBuf
                std     vm_mem
                lda     #1
                sta     vm_wr
                lda     vb_s,pcr
                adda    vb_u,pcr
                sta     pv_pc
                clra
                ldb     vb_b,pcr
                tfr     d,y
                lbsr    vm_piece_mx
                bcs     vbf_x
                inc     vb_s,pcr
                lda     vb_s,pcr
                cmpa    vo_u,pcr
                blo     vbf_s
                lda     vb_u,pcr
                adda    vo_u,pcr
                sta     vb_u,pcr
                cmpa    #32
                lblo    vbf_u
                inc     vb_p,pcr
                lda     vb_p,pcr
                cmpa    vo_n,pcr
                lblo    vbf_p
                andcc   #~CC_C
vbf_x           rts

; -> X = the page's entry in the page table
vb_pte          ldb     vb_vp,pcr
                addb    vb_p,pcr
                ldx     #VM_PT
                abx
                abx
                rts

; the list's next address (in the unit) -> D, $FFFF: no more
vb_next         ldd     vb_t,pcr
                tfr     a,b
                addb    vb_u,pcr
                bsr     vb_tab
                bcs     vbn_x
                ldb     vb_t+1,pcr
                abx
                ldb     ,x
                beq     vbn_e
                ldx     vb_t,pcr
                leax    1,x
                stx     vb_t,pcr
                pshs    b
                clra
                addd    vb_a,pcr
                std     vb_a,pcr
                puls    b
                cmpb    #255
                beq     vb_next
                ldd     vb_a,pcr
                andcc   #~CC_C
vbn_x           rts
vbn_e           ldd     #$FFFF
                andcc   #~CC_C
                rts

; B = a sector of the page -> X = vb_buf, holding it
vb_tab          leax    vb_buf,pcr
                lda     vb_p,pcr
                cmpd    vb_tg,pcr
                beq     vbt_x           ; (carry clear)
                std     vb_tg,pcr
                bsr     vb_read
                bcs     vbt_x           ; (X the error)
                leax    vb_buf,pcr
vbt_x           rts

; B = a sector of the page, X = where: read. Carry set, X = the error
vb_read         pshs    x
                lda     vb_p,pcr        ; the page x 32 + it
                pshs    b
                ldb     #32
                mul
                addb    ,s+
                adca    #0
                ldu     vb_e,pcr        ; in the runs
                leau    BK_R,u
vbr_l           cmpd    2,u
                blo     vbr_in
                subd    2,u
                leau    4,u
                bra     vbr_l
vbr_in          addd    ,u
                puls    x
                jmp     rbf_read_lsn
vb_e            fdb     0               ; the entry
vb_vp           fcb     0               ; its first virtual page
vb_p            fcb     0               ; the page,
vb_b            fcb     0               ;   its block,
vb_u            fcb     0               ;   the unit's first sector in it,
vb_s            fcb     0               ;   the sector in the unit
vb_was          fdb     0
vb_t            fdb     0               ; the list: its next byte,
vb_a            fdb     0               ;   the last address,
vb_na           fdb     0               ;   the next one
vb_tg           fdb     $FFFF           ; (page, sector) in vb_buf

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
vb_buf          equ     mod_end
