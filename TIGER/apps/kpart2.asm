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
;
; Built a second time with SYSP defined it is "System Pieces" (2026-12-30): the
; system's own pieces, for SysPiece (the task bar), numbered on from the
; Kernal's. Run right after the first, it puts them behind those, wherever they
; are: but in the 64K, where there is no room for them. A file of its own, as
; "Kernal Part 2" has to fit one of the Kernal's banks, 8K; this one isn't in
; the banks, but in the System folder: the drives are known by then.
;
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
                include "drvif.inc"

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
                ifdef   SYSP
mod_name        fcs     "System Pieces"
                else
mod_name        fcs     "Kernal Part 2"
                endc
                ifdef   SYSP
kp_exports      fdb     kp_start
                else
kp_exports      fdb     kp_all

; (2026-12-30) then, on a stock 64K whose pieces are on its drive, the whole pages
; between the driver behind the Kernal and $FE00 are given to mm_high. (A driver is
; at most DRV_MAX bytes: include/drvif.inc, tools/mkkimg.py, tools/test_stem.py)
KP_HI           equ     (DRV_AREA+DRV_MAX+255)/256
kp_all          bsr     kp_start
                tst     mmuKind
                bne     kph_x
                lda     k2_src
                deca
                bne     kph_x
                ldx     #KP_HI*256
                ldb     #$FE-KP_HI
                jsr     mm_rel
kph_x           rts
                endc

                ifdef   SYSP
kp_start        ldb     k2_src
                beq     kp_x            ; (the Kernal's aren't there either)
                decb
                lbeq    kp_disk
                lda     k2_blk
                beq     kp_x            ; (in the 64K)
                leax    kp_data,pcr
                cmpx    #WIN_ADDR+$2000 ; (not from under the window itself)
                blo     kp_x
                ldb     win3
                pshs    b
                ldu     #WIN_ADDR+(KP_FIRST%4)*KP_PIECE ; behind the Kernal's in their
                ldb     #KP_FIRST+KP_N  ;   block,
                cmpb    #4
                bls     kp_b1
                lbsr    kp_bk
                ldy     #(4-KP_FIRST%4)*KP_PIECE/2
                lbsr    kp_c
                lda     moohN           ;   and the rest in the block before it
                cmpa    #K2_MINB
                blo     kp_b0
                deca
                adda    moohB0
                inca
                cmpa    k2_blk
                bne     kp_b0
                dec     moohN
                deca
                ldu     #WIN_ADDR
                ldy     #$2000/2        ; (past the last piece: any)
                bra     kp_b2
kp_b0           lda     #4              ; (no block: what went into the first)
                bra     kp_b3
kp_b1           ldy     #KP_SIZE/2
kp_b2           lbsr    kp_bk
                lbsr    kp_c
                lda     #KP_FIRST+KP_N
kp_b3           sta     k2_n
                ldd     k2_adr
                std     k2_ad2
                puls    a
                lbra    kp_bk
kp_x            rts
                else
kp_start        clr     k2_src
                lda     #KP_FIRST+KP_N
                sta     k2_n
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
                lbsr    kp_bk
                ldu     #WIN_ADDR
                ldy     #KP_SIZE/2
                lbsr    kp_c
                puls    a
                lbsr    kp_bk
                ldd     #WIN_ADDR
                lbra    kp_mem
                endc

kp_disk         ldu     bv_fs
                lbeq    kp_rbf
                lda     sysDrv
                jsr     20,u            ; -> B:X = the area's first sector, Y =
                bcs     kp_nohy         ;   how many. Carry set: not HyFS
                tstb
                bne     kp_nohy         ; (the Kernal's sectors are 16 bits)
                leax    1+KP_FIRST*KP_PIECE/256,x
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
                bra     kp_dok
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
; read from the drive, from sector kp_lsn on
kp_dok          ldd     kp_lsn,pcr
                ifdef   SYSP
                subd    #KP_FIRST*KP_PIECE/256
                std     k2_ad2          ; (as if piece 0 were there)
                lda     #KP_FIRST+KP_N
                sta     k2_n
                else
                std     k2_adr
                lda     #1
                sta     k2_src
                endc
                rts
kp_rno          leas    1,s
                bsr     kp_rdr
                leax    kp_data,pcr
                bra     kp_pool
kp_rdr          puls    y               ; the drive as it was
                puls    a,x
                pshs    y
                jmp     k_SetDevice

                ifdef   SYSP
kp_pool         rts
                else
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
                endc

; the window shows block A
kp_bk           sta     win3
                sta     WIN_TR
                rts

; Y words from X to U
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
                ifdef   SYSP
kp_data         includebin "syspcs.bin" ; (tools/syspiece.py: SYSPIECES in the Makefile)
KP_FIRST        equ     3               ; (how many the Kernal has)
                else
kp_data         includebin "kpart2.bin"
KP_FIRST        equ     0
                endc
KP_SIZE         equ     *-kp_data
KP_PIECE        equ     2048
KP_N            equ     KP_SIZE/KP_PIECE
                ifgt    KP_N-3
                error   "kpart2: more than three pieces: the module has to fit in 8K"
                endc

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
