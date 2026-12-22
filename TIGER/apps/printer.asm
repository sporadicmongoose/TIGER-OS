; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; printer.asm - "Print Library" (2026-12-22): the printing calls PR_OPEN to
; PR_DIMS (include/iolib.inc, docs/printing.md), out of the I/O Library
; into a module of their own. In the I/O Library they needed it whole
; (26 pages with its data) beside the program printing: TigerWRITE's
; Print found no room (error 3) on a 64K Color Computer 2, nor in block
; A beside File Tools and the Font Library on a MOOH. The Kernal's
; IOCall (kernal/files.asm, k_IOCall) sends numbers 42-57 here, loaded
; the first time into the pool, let go at EnterDeskTop. The code is the
; I/O Library's (apps/iolprn.asm), unchanged.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "devtab.inc"

PR_LEFT         equ     6*80            ; a Tandy printer's lines kept for
                                        ;   its next pass
IO_DATA         equ     PR_LEFT         ; (iolprn.asm's name: its lines at
                                        ;   mod_end + IO_DATA - PR_LEFT)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     pr_exports      ; (the "entry": the export table)
                fdb     IO_DATA
mod_name        fcs     "Print Library"
pr_exports      fdb     pr_main

; pr_main: tkIx = (the call - PR_OPEN) x 3 (k_IOCall): to its LBRA,
; every register as it came
pr_main         leas    -2,s
                pshs    d,x
                leax    pr_tab,pcr
                ldb     tkIx
                abx
                stx     4,s
                puls    d,x,pc

pr_tab          lbra    io_propen       ; 42 PR_OPEN
                lbra    io_prclose      ; 45 PR_CLOSE
                lbra    io_prpage       ; 48 PR_PAGE
                lbra    io_prtext       ; 51 PR_TEXT
                lbra    io_prgfx        ; 54 PR_GFX
                lbra    io_prdims       ; 57 PR_DIMS

                include "iolprn.asm"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
