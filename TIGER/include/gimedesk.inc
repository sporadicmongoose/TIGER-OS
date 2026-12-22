; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; gimedesk.inc - the Color Computer 3's four-colour desk (2026-12-22): the
; layout of its resident pages (drivers/video3.asm's dk_beg, copied into
; DK_PG pool pages by GIME Video's export 11). Video (drivers/video.asm)
; finds them from the Kernal's g_dirty hook: a JMP to DK_MARK, with
; "DSK3" at DK_MAG.
;----------------------------------------------------------------------
DK_SHOW         equ     0               ; (lbra) the desk's screen shown: its
                                        ;   registers, colours, every row again
DK_HIDE         equ     3               ; (lbra) the GIME back to the Color
                                        ;   Computer 2 mode; no converting
DK_OIRQ         equ     6               ; (2) the IRQ's handler before
DK_B0           equ     8               ; the first of its two blocks
DK_ON           equ     9               ; converting
DK_PAL          equ     10              ; (4) its colours, as written
DK_ANY          equ     14              ; rows marked
DK_LAST         equ     15              ; (dk_mark's)
DK_MAP          equ     16              ; (24) a bit a row: to convert
DK_MAG          equ     40              ; "DSK3"
DK_HND          equ     44              ; its pages' handle (mm_newtop)
DK_KIND         equ     45              ; (2026-12-22) 1 four-colour 256 x 192;
                                        ;   2 640 x 225 x 4, 3 320 x 225 x 16
                                        ;   (the 1-bit screen dot for dot, 2
                                        ;   or 1 wide, in the middle)
DK_NB           equ     46              ; its blocks (2 or 5)
DK_VR           equ     47              ; VRES for it
DK_MARK         equ     48              ; g_dirty's routine
DK_PGW          equ     4               ; pages for kinds 2 and 3 (the code,
                                        ;   then 32 bytes of table)
DK_PG           equ     6               ; pages (the code, then 512 bytes of table)
