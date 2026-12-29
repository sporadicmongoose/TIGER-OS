; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vmstream.asm - "VM Streams": the stream registers' code, split from the VM
; Manager (2026-12-27) so the manager's resident part is the smaller: it
; loads at the first stream call and goes at EnterDeskTop. The manager's
; calls (vm_pte, vm_salloc, vm_sfree, vm_sio) come back through its own
; descriptor, so it works with the manager in a window block (MOOH, Color
; Computer 3) as in the pool. The pieces' state shared with it is in fixed
; RAM (vmcommon.inc: pv_pc, pv_np).
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "vxsyms.inc"
                include "geosapi.inc"
                include "devtab.inc"
                include "vmcommon.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     vx_exports
                fdb     PV_BUF+512-mod_end ; pv_wp, the streams' two pieces
mod_name        fcs     "VM Streams"
vx_exports      fdb     vs_get,vs_put,vs_read,vs_write,vs_flush,vm_nfio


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
                jsr     k_VMMap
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
                jsr     k_VMUnmap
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
                sta     pv_pc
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
                sta     pv_np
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
                sta     pv_pc
                sta     pv_wp,pcr
                lda     #1
                sta     pv_np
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
                clr     pv_pc
vpw_zl          lda     pv_pc
                cmpa    pv_wp,pcr
                beq     vpw_zn
                ldy     vm_slot
                bsr     vpw_io
                bcs     vpw_free
vpw_zn          inc     pv_pc
                lda     pv_pc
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

sw_nf           fcb     0

; vm_nfio (2026-12-26; the sliding text's, in apps/vmsw.asm, through
; k_VMNfIO): A = 0 read / 1 write, r0, r1 and the stream register v1 set:
; VRead or VWrite on v1, with no frame taken from the pool (pieces only)
vm_nfio         pshs    a
                ldx     #v1
                inc     sw_nf,pcr
                tst     ,s+
                bne     nfi_w
                lbsr    vs_read
                bra     nfi_x
nfi_w           lbsr    vs_write
nfi_x           pshs    cc
                clr     sw_nf,pcr
                puls    cc,pc

; the manager's routines this module calls, through its descriptor: a call
; as it was in the manager (registers and carry as the routine leaves them)
vm_pte          pshs    d,x,y,u
                ldb     #20*2
                bra     vmc_go
vm_salloc       pshs    d,x,y,u
                ldb     #21*2
                bra     vmc_go
vm_sfree        pshs    d,x,y,u
                ldb     #22*2
                bra     vmc_go
vm_sio          pshs    d,x,y,u
                ldb     #23*2
vmc_go          ldx     #vm_desc
                jmp     md_go


                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
pv_wp           equ     mod_end         ; the piece being written back
; (2026-12-29) v0's piece, then v1's: each on a page (a module is loaded at
; one), so that none lies across two 8K segments. The manager moves a piece
; to and from a block through a segment that does not hold its first byte;
; one across $6000 had its end under that window and lost it.
PV_BUF          equ     (mod_end+1+255)&$FF00
