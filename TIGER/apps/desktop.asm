; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; desktop.asm - the TIGER deskTop, an application module (the file
; "DESK TOP" on the system disk).
;
; Until 2026-10-31 the deskTop was part of the Kernal. It is now an
; ordinary OS-9 program module like any other app (coding rule 9):
; position-independent (rule 7, its own data reached PC-relative), with
; offset-based menu, icon and dialog tables (rule 8). The Kernal loads it
; at start-up and whenever an app calls EnterDeskTop; the Kernal space it
; used is free for drivers.
;
; It uses only the public API: the GEOS and TIGER jump tables
; (geosapi.inc), the GEOS variables (geosvars.inc) and the memory map.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "version.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "clip.inc"
                include "theme.inc"
                include "taskbar.inc"
                include "devtab.inc"    ; (0.740) the devices' names
                include "geosvars.inc"
                include "aksyms.inc"    ; (0.572) pool pages for the sort

                org     0
mod_start       fdb     M_SYNC          ; module header
                fdb     mod_end         ;   size, CRC included
                fdb     mod_name        ;   name (offset)
                fcb     MT_PRGRM|ML_6809
                fcb     $81             ;   reentrant, revision 1
                fcb     0               ;   parity: tools/mkmod.py
                fdb     dt_entry        ;   entry (offset)
                fdb     DT_XDATA        ;   data it needs (0.551: the
                                        ;   view's tables after it)
mod_name        fcs     "DESK TOP"

                include "desktop/dialogs.asm"
                include "desktop/desktop.asm"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
