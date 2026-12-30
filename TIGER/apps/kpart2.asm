; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; kpart2.asm - "Kernal Part 2" (2026-12-28; docs/kernal-parts.md): the pieces
; of the Kernal that are not in the 64K, and what gives them their place at
; start-up. Run once by the Kernal (dv_start), when the drives are known, then
; let go. The pieces go
;   - into a block of extended RAM of their own, if K2_MINB are left;
;   - else, started from a HyFS volume, into its bootstrap area, sectors 1 on
;     (written only if others are there);
;   - else, on an RBF hard drive, they are read where they lie in this file;
;   - else into the 64K, 2K for each but the one in the frame: beside the
;     drive's driver, and in the pool. A system started from a floppy, for
;     recovery.
; Pieces that aren't this Kernal's (their sum) are left alone: then only the
; dialog boxes, which are in the frame from the start, can be called.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosvars.inc"
                include "k2syms.inc"

K2_MINB         equ     8               ; blocks of 8K

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     kp_exports
                fdb     0
mod_name        fcs     "Kernal Part 2"
kp_exports      fdb     kp_start

kp_start        clr     k2_src
                leax    kp_data,pcr     ; this Kernal's?
                ldy     #KP_SIZE
                ldd     #0
kp_s            addb    ,x+
                adca    #0
                leay    -1,y
                bne     kp_s
                cmpd    k2_id
                beq     kp_1
kp_x            rts
kp_1            leax    kp_data,pcr     ; piece 0 in the frame (it may be another
                ldu     #K2_FRAME       ;   after a reset)
                ldy     #KP_PIECE/2
                lbsr    kp_c
                clr     k2_cur
                leax    kp_data,pcr
                tst     mmuKind
                beq     kp_disk
                lda     moohN
                cmpa    #K2_MINB
                blo     kp_disk
                deca                    ; the last block is theirs
                sta     moohN
                adda    moohB0
                sta     k2_blk
                ldb     win3
                pshs    b
                sta     win3
                sta     WIN_TR
                ldu     #WIN_ADDR
                lbsr    kp_copy
                puls    b
                stb     win3
                stb     WIN_TR
                ldd     #WIN_ADDR
                lbra    kp_mem

kp_disk         ldu     bv_fs
                lbeq    kp_rbf
                lda     sysDrv
                jsr     20,u            ; -> B:X = the area's first sector, Y =
                bcs     kp_nohy         ;   how many. Carry set: not HyFS
                tstb
                bne     kp_nohy         ; (the Kernal's sectors are 16 bits)
                leax    1,x
                stx     kp_lsn,pcr
                stx     kp_at,pcr
                leay    kp_data,pcr
                lda     #KP_SIZE/256
kp_d            pshs    a,y
                ldy     #diskBlkBuf
                ldb     #11             ; (the raw read)
                lbsr    kp_io
                bcs     kp_e
                ldy     1,s
                ldx     #diskBlkBuf
                clrb
kp_v            lda     ,y+
                cmpa    ,x+
                bne     kp_w
                decb
                bne     kp_v
                bra     kp_n
kp_w            ldy     1,s
                ldb     #14             ; (the raw write)
                lbsr    kp_io
                bcs     kp_e
kp_n            ldx     kp_at,pcr
                leax    1,x
                stx     kp_at,pcr
                puls    a,y
                leay    256,y
                deca
                bne     kp_d
                ldd     kp_lsn,pcr
                std     k2_adr
                lda     #1
                sta     k2_src
                rts
kp_e            leas    3,s             ; (a drive that can't be written)
kp_nohy         leax    kp_data,pcr

                bra     kp_pool

; an RBF hard drive: the pieces lie one after the other in this file, each at
; the start of a sector. Where, ReadFile has left in fileTrScTab (2 bytes a
; sector of the module: GEOS's track, which is one more, and sector). Read as
; the Kernal will and compared: if not all is there in one run, the pool
kp_rbf          leax    kp_data,pcr
                ldb     sysDrv
                ldu     #driveType
                lda     b,u
                bita    #DRV_KIND
                beq     kp_pool         ; (a floppy: it may be changed)
                ldd     fileTrScTab+(kp_data-mod_start)/256*2
                deca
                std     kp_lsn,pcr
                std     kp_at,pcr
                lda     curDrive
                pshs    a,x
                lda     sysDrv
                jsr     k_SetDevice
                lda     #KP_SIZE/256
kp_r            pshs    a
                ldd     kp_at,pcr
                ldx     #diskBlkBuf
                jsr     rrl_1
                bcs     kp_rno
                ldd     kp_at,pcr
                addd    #1
                std     kp_at,pcr
                ldu     2,s
                ldx     #diskBlkBuf
                clrb
kp_rc           lda     ,x+
                cmpa    ,u+
                bne     kp_rno
                decb
                bne     kp_rc
                stu     2,s
                puls    a
                deca
                bne     kp_r
                bsr     kp_rdr
                ldd     kp_lsn,pcr
                std     k2_adr
                lda     #1
                sta     k2_src
                rts
kp_rno          leas    1,s
                bsr     kp_rdr
                leax    kp_data,pcr
                bra     kp_pool
kp_rdr          puls    y               ; the drive as it was
                puls    a,x
                pshs    y
                jmp     k_SetDevice

kp_pool         clr     k2_blk          ; each piece but 0, which is in the frame,
                leau    KP_PIECE,x      ;   its own 2K: one between the drive's
                ldx     #$FEEE-KP_PIECE ;   driver and $FEEE if there is room (the
                ldy     #KP_PIECE       ;   image is filled with $FF there), the
kp_g            lda     ,x+             ;   others in the pool
                inca
                bne     kp_g2
                leay    -1,y
                bne     kp_g
                ldd     #$FEEE-KP_PIECE
                bra     kp_g3
kp_g2           ldd     #$FEEE-KP_PIECE ; (after a reset: a piece is there)
                cmpd    k2_slt
                beq     kp_g3
                cmpd    k2_slt+2
                beq     kp_g3
                cmpd    k2_slt+4
                beq     kp_g3
                ldd     #0
kp_g3           std     kp_gap,pcr
                ldx     #k2_slt+2
                lda     #KP_SIZE/KP_PIECE-1
kp_pl           pshs    a
                ldd     kp_gap,pcr
                beq     kp_pm
                clr     kp_gap,pcr
                clr     kp_gap+1,pcr
                bra     kp_pc
kp_pm           pshs    x,u
                ldb     #KP_PIECE/256
                jsr     mm_newtop
                puls    x,u
                bcs     kp_pno
                lda     mm_start
                clrb
kp_pc           std     ,x++
                pshs    x
                leax    ,u
                tfr     d,u
                ldy     #KP_PIECE/2
                bsr     kp_c
                leau    ,x              ; (the next piece)
                puls    x
                puls    a
                deca
                bne     kp_pl
kp_mem          std     k2_adr
                lda     #2
                sta     k2_src
                rts
kp_pno          puls    a,pc            ; (no room: k2_src 0, piece 0 alone)
kp_gap          fdb     0

; the pieces from X to U
kp_copy         ldy     #KP_SIZE/2
kp_c            ldd     ,x++
                std     ,u++
                leay    -1,y
                bne     kp_c
                rts

; B = the call in HyFS's table, Y = 256 bytes: sector kp_at
kp_io           ldu     bv_fs
                leau    b,u
                stu     kp_v2,pcr
                ldx     kp_at,pcr
                ldu     #1
                lda     sysDrv
                clrb
                jmp     [kp_v2,pcr]
kp_lsn          fdb     0
kp_at           fdb     0
kp_v2           fdb     0

                align   256             ; (kp_rbf: at the start of a sector)
kp_data         includebin "kpart2.bin"
KP_SIZE         equ     *-kp_data
KP_PIECE        equ     2048
                ifgt    KP_SIZE-4*KP_PIECE
                error   "kpart2: more than one 8K block of pieces"
                endc

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
