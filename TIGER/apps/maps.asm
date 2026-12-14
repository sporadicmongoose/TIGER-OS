; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; maps.asm - "Maps" (TIGER 0.706): the second MMU map for programs, on a
; MOOH or a CoCo 3 (docs/separate-maps.md). Out of the VM Manager (0.704
; had UpperMap there), so a stock 64K's VM Manager, in its pool, stays the
; size it was. Its routines, through the Kernal's module stubs:
;   0 UpperMap  the upper area of a B program (vmupper.asm)
;   1 ATask     an A program's own map (vmatask.asm)
;   2 (mp_out)  both taken out: EnterDeskTop (md_unload_all) calls it when
;               the jump table or the SWI2 vector shows them in
;   3 ARun      (0.708) an A program's file loaded into its map and run
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "ksyms.inc"
                include "geosapi.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     mp_exports      ; (the "entry": the export table)
                fdb     256             ; (0.708) ar_run's sector buffer
mod_name        fcs     "Maps"
mp_exports      fdb     vm_umap,vm_atask,mp_out,ar_run

mp_out          lbsr    vu_out
                lbra    va_out

; vm_block: A = a handle, B = a page -> A = its block (VMBlock's)
vm_block        jmp     VMBlock

;----------------------------------------------------------------------
; ARun (0.708; separate-maps.md section 9, A step 2: the loader): X = the
; name of a file in the current folder (0: U = the LSN of its descriptor; a starter
; passes f_cur_fd as LdApplic left it, read before this library loads), B = the sector of it where an A
; program's image starts (assembled for $2000; its first byte the entry):
; seven VM pages taken (56K, $2000-$FFFF), the image read into them a
; sector at a time (through this library's buffer and the paging window),
; the map set (ATask 0) and the program run (ATask 1) until it ends, then
; the map taken out and the pages given back. -> D = the program's D.
; Carry set, X = the error (DEV_NOT_FOUND: no MMU; FILE_NOT_FOUND;
; INSUFF_SPACE: no 7 pages, or an image over 56K).
;
; An A program's file (tools/mkaprog.py) is a small ordinary program, the
; starter (apps/astart.inc), that LdApplic loads into the pool as any
; other, followed by the image from the next whole sector. The starter
; calls ARun with its own name and sector, then EnterDeskTop: no change to
; LdApplic or the Kernal's loading.
;----------------------------------------------------------------------
ar_run          pshs    u,y
                stb     ar_s0,pcr
                stx     <r6
                stu     ar_fd,pcr       ; (X = 0: U = the file's descriptor)
                ldx     #DEV_NOT_FOUND  ; (a MOOH: the system's segments 1-6
                tst     mmuKind         ;   are blocks since 0.709, so the
                lbeq    ar_e            ;   SAM's write to the CoCo's own RAM
                ldx     <r6             ;   under a program's map is harmless)
                beq     ar_fdk
                jsr     FindFile
                lbcs    ar_e
                ldd     f_cur_fd        ; its descriptor
                std     ar_fd,pcr
ar_fdk          ldd     ar_fd,pcr
                leax    ar_fdc,pcr
                jsr     ReadLSN
                lbcs    ar_e
                ldd     ar_fdc+$11,pcr  ; (a TIGER file with GEOS's two header
                leax    mod_end,pcr     ;   sectors first, "GEO": the module
                jsr     ReadLSN         ;   starts at its third)
                lbcs    ar_e
                ldd     mod_end,pcr
                cmpd    #$4745
                bne     ar_ng
                lda     mod_end+2,pcr
                cmpa    #'O
                bne     ar_ng
                lda     ar_s0,pcr
                adda    #2
                sta     ar_s0,pcr
ar_ng           lda     #7              ; its map: seven pages, their blocks
                jsr     VMAlloc
                lbcs    ar_e
                sta     ar_h,pcr
                clr     ar_i,pcr
ar_bl           lda     ar_h,pcr
                ldb     ar_i,pcr
                jsr     VMBlock
                lbcs    ar_ef
                leax    ar_bk,pcr
                ldb     ar_i,pcr
                sta     b,x
                inc     ar_i,pcr
                lda     ar_i,pcr
                cmpa    #7
                blo     ar_bl
                ldd     #0              ; its sectors: n, the file's count;
                std     ar_n,pcr        ;   past ar_s0, into the map
                lda     #$10            ;   ($2000 + 256 x (n - ar_s0))
                sta     ar_sg,pcr
ar_sg0          leax    ar_fdc,pcr      ; (the descriptor kept: mod_end is
                ldb     ar_sg,pcr       ;   the sectors' buffer)
                abx
                cmpb    #$F0
                lbhs    ar_go
                ldd     3,x
                lbeq    ar_go
                std     ar_c,pcr
                ldd     1,x
                std     ar_l,pcr
ar_sec          ldd     ar_n,pcr        ; this one in the image? D = its
                subb    ar_s0,pcr       ;   place there (pages)
                sbca    #0
                lbcs    ar_nx
                cmpd    #$DF            ; ($2000 + $DF00: $FEFF at most)
                lbhi    ar_big
                std     ar_p,pcr
                ldd     ar_l,pcr
                leax    mod_end,pcr
                jsr     ReadLSN
                lbcs    ar_ef
                ldd     ar_p,pcr        ; its block: page / 32
                tfr     b,a
                lsra
                lsra
                lsra
                lsra
                lsra
                leax    ar_bk,pcr
                lda     a,x
                pshs    cc
                orcc    #$50
                sta     WIN_TR
                lda     ar_p+1,pcr
                anda    #$1F
                clrb
                addd    #WIN_ADDR
                tfr     d,y
                leax    mod_end,pcr
                clrb
ar_cp           lda     ,x+
                sta     ,y+
                decb
                bne     ar_cp
                lda     win3
                sta     WIN_TR
                puls    cc
ar_nx           ldd     ar_n,pcr
                addd    #1
                std     ar_n,pcr
                ldd     ar_l,pcr
                addd    #1
                std     ar_l,pcr
                ldd     ar_c,pcr
                subd    #1
                std     ar_c,pcr
                lbne    ar_sec
                lda     ar_sg,pcr
                adda    #5
                sta     ar_sg,pcr
                lbra    ar_sg0
ar_go           leax    ar_bk,pcr       ; its map, run
                lbsr    va_set
                bcs     ar_ef
                ldx     #$2000
                lbsr    va_run
                std     ar_d,pcr
                lbsr    va_out
                lda     ar_h,pcr
                jsr     VMFree
                ldd     ar_d,pcr
                andcc   #$FE
                puls    u,y,pc
ar_big          ldx     #INSUFF_SPACE
ar_ef           pshs    x
                lda     ar_h,pcr
                jsr     VMFree
                puls    x
ar_e            orcc    #$01
                puls    u,y,pc
ar_s0           fcb     0
ar_fd           fdb     0
ar_h            fcb     0
ar_i            fcb     0
ar_bk           zmb     7
ar_n            fdb     0
ar_c            fdb     0
ar_l            fdb     0
ar_p            fdb     0
ar_d            fdb     0
ar_sg           fcb     0
ar_fdc          zmb     256             ; the file's descriptor

                include "vmupper.asm"
                include "vmatask.asm"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
