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
;   - else into the pool, the one that isn't in the frame: a system started from
;     a floppy, for recovery.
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
                beq     kp_pool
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
                bsr     kp_io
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
                bsr     kp_io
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

kp_pool         leax    KP_PIECE,x      ; (the one that isn't in the frame)
                pshs    x
                ldb     #KP_PIECE/256
                jsr     mm_newtop
                puls    x
                lbcs    kp_x
                clr     k2_blk
                lda     mm_start
                clrb
                tfr     d,u
                pshs    d
                ldy     #KP_PIECE/2
                bsr     kp_c
                puls    d
kp_mem          std     k2_adr
                lda     #2
                sta     k2_src
                rts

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

kp_data         includebin "kpart2.bin"
KP_SIZE         equ     *-kp_data
KP_PIECE        equ     2048
                ifne    KP_SIZE-2*KP_PIECE
                error   "kpart2: the pool's way is made for two pieces"
                endc

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
