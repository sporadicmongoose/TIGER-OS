; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hystart.asm (2026-12-27) - TIGER started from a HyFS volume (docs/hyfs.md,
; "Starting from a HyFS volume"). The Kernal reads its first modules, the I/O
; Manager and the Drivers module, from the volume it was started from, and
; those load the HyFS module: so its reader is brought along with the Kernal.
; The loader (boot/boot.asm -DHYBOOT) puts this at HY_STAGE; the Kernal's
; start-up calls it in place of cf_boot (tools/mkhystart.py). It moves to the
; pool's first pages, reads the settings and loads the drivers through its
; own reader, and goes when the Drivers module has loaded the HyFS module.
;----------------------------------------------------------------------
                include "hw.inc"
                include "memmap.inc"
                include "module.inc"
                include "hssyms.inc"

M_ENTRY         equ     9

                org     0
hs_0            ldb     #(hs_end-hs_0+255)/256
                jsr     mm_alloc
                bcs     hs_bad          ; (the pool is empty now: never)
                pshs    x
                leay    hs_0,pcr
                ldu     #hs_end-hs_0
hs_c            lda     ,y+
                sta     ,x+
                leau    -1,u
                cmpu    #0
                bne     hs_c
                puls    x
                jmp     hs_1-hs_0,x
hs_bad          jsr     k_Panic
hs_1            clr     >RSTFLG         ; the reset button: a cold start (a warm
                                        ;   one would read the volume with no
                                        ;   reader)
                leax    hs_mod,pcr
                ldd     M_ENTRY,x       ; its export table: its start
                leay    d,x
                ldd     ,y
                jsr     d,x             ; (bv_fs: its table)
                leax    hs_rd,pcr
                stx     bv_rd
                jsr     cf_boot
                jsr     dv_start
                leax    hs_0,pcr        ; another reader now: these pages back
                pshs    x
                ldd     bv_fs
                subd    ,s++
                cmpd    #hs_end-hs_0
                blo     hs_x
                ldb     #(hs_end-hs_0+255)/256
                jsr     mm_rel
hs_x            ldx     ,s              ; past the Kernal's own call of dv_start
                leax    3,x
                stx     ,s
                rts
; the Kernal's ReadLSN until the I/O Manager is in: D = LSN, X = buffer
hs_rd           pshs    y,u
                ldu     bv_fs
                leay    hs_raw,pcr
                jsr     ,u
                puls    y,u,pc
hs_raw          pshs    y,u
                jsr     rrl_1
                puls    y,u,pc
hs_mod          includebin "hyfs.mod"
hs_end          equ     *
