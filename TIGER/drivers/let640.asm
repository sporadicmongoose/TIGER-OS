; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; let640.asm - "GIME Letters" (2026-12-30): what "GIME Screen 640" keeps in the
; pool besides its page, the text's part (wide640.asm), and its own letters, which
; go into the fonts' block. A module by itself, so that a start from a hard drive
; doesn't want all of it at once. Start-up loads it first, calls it, lets it go
; and hands the pages to START (full3.asm).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "hw.inc"
                include "d3k.inc"
                include "draw3.inc"
                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_DRIVR|ML_6809
                fcb     $81
                fcb     0
                fdb     l_exports
                fdb     0
                fcb     MC_VIDEO
                fcb     0
mod_name        fcs     "GIME Letters"
l_exports       fdb     l_go
; -> A = the handle of the pages, their first left free. Carry set, X = the
; error: no room, or no fonts' block
l_go            tst     sf_inb
                beq     l_no
                ldb     #(W6_PG+l_size+255)/256
                jsr     mm_newtop
                bcs     l_no
                pshs    a
                jsr     mm_lock
                leax    W6_PG,x
                leay    l_wide,pcr
                ldu     #l_size
l_c             lda     ,y+
                sta     ,x+
                leau    -1,u
                cmpu    #0
                bne     l_c
                pshs    cc              ; the letters into the fonts' block (wide640.asm)
                orcc    #CC_I|CC_F
                lda     fx_b0
                adda    moohB0
                sta     >WIN_TR
                leay    l_font,pcr
                ldx     #WIN_ADDR+$1800
l_f             lda     ,y+
                sta     ,x+
                cmpx    #WIN_ADDR+$1800+l_fsz
                blo     l_f
                lda     win3
                sta     >WIN_TR
                puls    cc
                andcc   #$FE
                puls    a,pc
l_no            ldx     #INSUFF_SPACE
                rts
l_wide          includebin "wide640.bin"
l_size          equ     *-l_wide
l_font          includebin "tiger640p.bin"
l_fsz           equ     *-l_font
                ifgt    l_fsz-$0500
                error   "let640: the letters' place"
                endc
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
