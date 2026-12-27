; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; iomgr.asm - "I/O Manager" (0.726): the block layer's first part out of
; the Kernal (step 1 of the manager plan: docs/TIGER-Design-Document.md,
; "Managers and scheduling"). Loaded by the Kernal at every start-up
; (disk.asm dv_start), before the drivers' module, into pages of its own
; at the pool's top; its start sets the Kernal's bk_vec to the routines
; here. Position-independent: the Kernal is reached by JSR to its fixed
; addresses (imsyms.inc, tools/ksyms.py), never by a relative branch.
;
; Here: the disk cache (3 sectors at DC_DATA: the sectors read most
; recently, per drive; LSN 0 always from the disk, its ID telling whether
; the drive's disk changed), the extended-RAM cache's glue (the "Disk
; Cache" module on a MOOH or CoCo 3), ReadLSN and WriteLSN through them,
; the check after a written sector (read back and compared, five rounds),
; and GEOS's WriteBlock, VerWriteBlock and PutBlock. The Kernal keeps the
; plain transfers (rrl_1, rwl_1), the LSN arithmetic and the GEOS reads,
; which loading a module needs.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "drvif.inc"
                include "geosvars.inc"
                include "imsyms.inc"

MD_VEC          equ     4               ; (kernal/modstub.asm's descriptor)
DC_N            equ     3
DK_VTRIES       equ     5               ; VerWriteBlock rounds (1-314)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     im_exports
                fdb     0
mod_name        fcs     "I/O Manager"
im_exports      fdb     im_start

; its start: the Kernal's vectors to the routines here, the cache emptied
im_start        leax    m_rd,pcr
                stx     bv_rd
                leax    m_wr,pcr
                stx     bv_wr
                leax    m_ver,pcr
                stx     bv_ver
                leax    m_dcinv,pcr
                stx     bv_dcin
                leax    m_xcinv,pcr
                stx     bv_xcin
                leax    m_wdk,pcr
                stx     bv_wdk
                leax    m_dcinit,pcr
                stx     bv_dci
                leax    m_wb,pcr
                stx     bv_wb
                leax    m_vwb,pcr
                stx     bv_vwb
                leax    m_pb,pcr
                stx     bv_pb
                bra     m_dcinit

;----------------------------------------------------------------------
; the disk cache (2026-11-02; the spare RAM at DC_DATA)
;----------------------------------------------------------------------
m_dcinit        ldx     #DC_TAG         ; nothing cached, no IDs seen (the
dci_l           clr     ,x+             ;   tags and the IDs only: the
                cmpx    #DC_TAG+12      ;   window registers' state lies
                blo     dci_l           ;   between them, 2026-11-03)
                ldx     #DC_ID
dci_i           clr     ,x+
                cmpx    #DC_CLK+1
                blo     dci_i
                ldx     #DC_TAG
                ldb     #DC_N
dci_t           lda     #$FF
                sta     ,x
                leax    4,x
                decb
                bne     dci_t
                rts

; forget the current drive's sectors
m_dcinv         pshs    d,x
                lda     curDrive
                anda    #3
                ldx     #DC_TAG
                ldb     dc_n,pcr
dcv_l           cmpa    ,x
                bne     dcv_n
                clr     1,x             ; (and its drive below)
                pshs    a
                lda     #$FF
                sta     ,x
                puls    a
dcv_n           leax    4,x
                decb
                bne     dcv_l
                puls    d,x,pc

; D = LSN -> U = its tag, Y = its sector, carry clear; carry set: none
dc_find         std     dc_lsn,pcr
                lda     curDrive
                anda    #3
                ldu     #DC_TAG
                ldy     #DC_DATA
                ldb     dc_n,pcr
dcf_l           cmpa    ,u
                bne     dcf_n
                pshs    d
                ldd     1,u
                cmpd    dc_lsn,pcr
                puls    d
                beq     dcf_y
dcf_n           leau    4,u
                leay    256,y
                decb
                bne     dcf_l
                orcc    #CC_C
                rts
dcf_y           andcc   #~CC_C
                rts

; -> U = a tag to fill (an empty one, else the one used longest ago), Y
; its sector
dc_slot         ldu     #DC_TAG
                ldy     #DC_DATA
                clr     dc_best,pcr
                ldb     dc_n,pcr
dcs_l           lda     ,u
                cmpa    #$FF
                beq     dcs_x
                lda     DC_CLK          ; age = now - when
                suba    3,u
                cmpa    dc_best,pcr
                blo     dcs_n
                sta     dc_best,pcr
                stu     dc_bu,pcr
                sty     dc_by,pcr
dcs_n           leau    4,u
                leay    256,y
                decb
                bne     dcs_l
                ldu     dc_bu,pcr
                ldy     dc_by,pcr
dcs_x           rts

; copy 256 bytes from Y to X
dc_copy         ldb     #128
dcc_l           ldu     ,y++
                stu     ,x++
                decb
                bne     dcc_l
                rts

;----------------------------------------------------------------------
; ReadLSN: D = a logical sector of curDrive's disk, X = a 256-byte buffer.
; Carry set, X = the error. Y and U kept.
;----------------------------------------------------------------------
dc_n            fcb     DC_N            ; (2026-12-27) the cache's sectors: 1 once
                                        ;   the Drivers module has a driver in
                                        ;   the others' place (at bv_rd's
                                        ;   routine less one: apps/drivers.asm)
m_rd            pshs    y,u
                ldu     bv_fs           ; (2026-12-20) the HyFS module first,
                beq     mrd_p           ;   if loaded: it reads through rrl_c
                leay    rrl_c,pcr       ;   (drivers/hyfsview.asm)
                jsr     ,u
                puls    y,u,pc
mrd_p           bsr     rrl_c
                puls    y,u,pc
rrl_c           cmpd    #0
                beq     rrl_0
                tst     xc_on           ; (0.683) the extended-RAM cache runs:
                lbne    m_xcrrl         ;   it is the cache
                pshs    d,x
                lbsr    dc_find
                bcs     rrc_miss
                ldx     2,s             ; cached: a copy, no disk
                pshs    u
                bsr     dc_copy
                puls    u
                inc     DC_CLK
                lda     DC_CLK
                sta     3,u
                puls    d,x
                ldx     #0
                andcc   #~CC_C
                rts
rrc_miss        ldd     ,s
                ldx     2,s
                lbsr    m_xcrrl
                bcs     rrc_err
                lbsr    dc_slot         ; kept for next time
                ldd     ,s
                std     1,u
                lda     curDrive
                anda    #3
                sta     ,u
                inc     DC_CLK
                lda     DC_CLK
                sta     3,u
                tfr     y,x             ; buffer -> the cache
                ldy     2,s
                bsr     dc_copy
                puls    d,x
                ldx     #0
                andcc   #~CC_C
                rts
rrc_err         leas    4,s
                rts
rrl_0           pshs    x               ; LSN 0: from the disk, and its ID
                jsr     rrl_1           ;   tells whether the drive's disk
                puls    y               ;   is the one cached
                bcs     rr0_x
                lda     curDrive
                anda    #3
                lsla
                ldx     #DC_ID
                leax    a,x
                ldd     RBF_DD_DSK,y
                cmpd    ,x
                beq     rr0_ok
                std     ,x
                lbsr    m_xcinv
rr0_ok          ldx     #0
                andcc   #~CC_C
rr0_x           rts

;----------------------------------------------------------------------
; WriteLSN: the same for a write (both caches kept up to date)
;----------------------------------------------------------------------
m_wr            clr     gde_ok          ; (0.573: a folder may change)
                pshs    y,u
                ldu     bv_fs           ; (2026-12-20) the HyFS module first
                beq     mwr_p
                leay    m_xcrwl,pcr
                jsr     3,u
                puls    y,u,pc
mwr_p           bsr     m_xcrwl
                puls    y,u,pc

;----------------------------------------------------------------------
; the extended-RAM cache's glue (0.519; kernal/xcstub.asm starts it)
;----------------------------------------------------------------------
; m_xcrrl (a read not in the disk cache): D = LSN, X = buffer
m_xcrrl         pshs    d,x
                tst     xc_on
                beq     xr_d
                jsr     [xc_desc+MD_VEC+2]
                bcc     xr_ok
xr_d            ldd     ,s
                ldx     2,s
                jsr     rrl_1
                bcs     xr_e
xr_put          tst     xc_on
                beq     xr_ok
                ldd     ,s
                ldx     2,s
                jsr     [xc_desc+MD_VEC+4]
xr_ok           ldx     #0
                andcc   #~CC_C
xr_e            leas    4,s
                rts
; m_xcrwl (WriteLSN): the same for a write
m_xcrwl         pshs    d,x
                inc     xc_wl
                jsr     rwl_1
                pshs    cc              ; (0.676: CLR clears the carry: a
                clr     xc_wl           ;   failed write was reported as
                puls    cc              ;   done)
                bcs     xr_e
                bra     xr_put
; m_wdk (any write to a disk, the drivers' xc_wdk): the disk cache's
; sectors of the drive go; the extended RAM's too unless it is WriteLSN's
; (kept after it)
m_wdk           tst     xc_wl
                lbne    m_dcinv
; m_xcinv (another disk, WriteTrack: xc_inval): both caches forget it
m_xcinv         lbsr    m_dcinv
                tst     xc_on
                beq     xi_x
                pshs    d,x,y,u
                jsr     [xc_desc+MD_VEC+6]
                puls    d,x,y,u
xi_x            rts

;----------------------------------------------------------------------
; GEOS's writes (1-313, 1-314, 1-311): r1L track, r1H sector (GEOS's
; numbering, the LSN), r4 the buffer; r1 kept
;----------------------------------------------------------------------
m_wb            ldd     <r1
                pshs    d
                jsr     geos_to_phys
                bcs     kwb_err
                lda     #1
                sta     dk_wr
                jsr     dk_rw
                puls    d
                std     <r1
                rts
kwb_err         puls    d
                std     <r1
                orcc    #CC_C
                rts

; VerWriteBlock: read back, compared; written again if it differs
m_vwb           ldd     <r1
                pshs    d
                jsr     geos_to_phys
                bcs     kvwb_err
                bsr     m_ver
                puls    d
                std     <r1
                rts
kvwb_err        puls    d
                std     <r1
                orcc    #CC_C
                rts

; PutBlock: the drive set up, written, checked
m_pb            jsr     k_EnterTurbo
                bcs     dkpb_x
                ldd     <r1
                pshs    d
                jsr     geos_to_phys
                bcs     dkpb_err
                lda     #1
                sta     dk_wr
                jsr     dk_rw
                bcs     dkpb_err2
                bsr     m_ver
                puls    d
                std     <r1
                rts
dkpb_err2       puls    d
                std     <r1
                rts
dkpb_err        puls    d
                std     <r1
                orcc    #CC_C
dkpb_x          rts

; m_ver: the sector just written (r1 its place as the driver takes it, r4
; the buffer) read back and compared; written again if it differs, five
; rounds, then WR_VER_ERR. Nothing to do for a driver that checks its own
; transfers (DVF_RBACK clear: DriveWire's sum)
m_ver           jsr     dv_flags
                bita    #DVF_RBACK
                bne     dkv_go
                ldx     #0
                andcc   #~CC_C
                rts
dkv_go          pshs    u
                lda     #DK_VTRIES
                sta     dk_vtry,pcr
dkv_round       clr     dk_wr
                ldu     <r4             ; the caller's buffer
                ldx     #diskBlkBuf
                stx     <r4
                jsr     dk_rw
                stu     <r4             ; r4 back as GEOS leaves it
                bcs     dkv_again
                ldx     #diskBlkBuf
                ldy     #256
dkv_cmp         lda     ,x+
                cmpa    ,u+
                bne     dkv_again
                leay    -1,y
                bne     dkv_cmp
                puls    u
                ldx     #0
                andcc   #~CC_C
                rts
dkv_again       ldu     <r4             ; restore caller's buffer pointer
                lda     #1              ; it differs, or would not read:
                sta     dk_wr           ;   put it back out and look again
                jsr     dk_rw
                bcs     dkv_out
                dec     dk_vtry,pcr
                bne     dkv_round
                ldx     #WR_VER_ERR
dkv_out         puls    u
                orcc    #CC_C
                rts

dc_lsn          fdb     0
dc_best         fcb     0
dc_bu           fdb     0
dc_by           fdb     0
dk_vtry         fcb     0

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
