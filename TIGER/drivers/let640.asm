; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; let640.asm - "GIME Letters" (2026-12-30): what "GIME Screen 640" keeps in the
; pool besides its page: its own letters and the text's part (wide640.asm). A
; module by itself, as both at once are more than the pool has in one piece
; at a start from a hard drive. Start-up loads it first, calls it, lets it go
; and hands the pages to START (full3.asm).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "d3k.inc"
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
; error: no room
l_go            ldb     #(256+l_size+255)/256
                jsr     mm_newtop
                bcs     l_no
                pshs    a
                jsr     mm_lock
                leax    256,x
                leay    l_wide,pcr
                ldu     #l_size
l_c             lda     ,y+
                sta     ,x+
                leau    -1,u
                cmpu    #0
                bne     l_c
                andcc   #$FE
                puls    a,pc
l_no            ldx     #INSUFF_SPACE
                rts
l_wide          includebin "wide640.bin"
l_size          equ     *-l_wide
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
