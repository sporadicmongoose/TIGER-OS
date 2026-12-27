; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; gimedesk.inc - the Color Computer 3's four-colour desk (2026-12-22): the
; layout of its resident pages (drivers/video3.asm's dk_beg, copied into
; DK_PGW pool pages by GIME Desk, drivers/desk3.asm). Video (drivers/video.asm)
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
DK_MAP          equ     16              ; (32) a bit a row: to convert
DK_MAG          equ     48              ; "DSK3"
DK_HND          equ     52              ; its pages' handle (mm_newtop)
DK_KIND         equ     53              ; (2026-12-22) 1 four-colour 256 x 192;
                                        ;   2 640 x 225 x 2, 3 320 x 225 x 2
                                        ;   (the 1-bit screen dot for dot, 2
                                        ;   or 1 wide, in the middle; 2026-12-27:
                                        ;   they were x 4 and x 16); 4 and 5
                                        ;   640 x 4, 320 x 16, full resolution
                                        ;   (a 640 or 320 x 225 1-bit screen
                                        ;   in 4 VM blocks, 128-byte rows)
DK_NB           equ     54              ; the GIME screen's blocks (2, 3 or 5)
DK_VR           equ     55              ; VRES for it
DK_LR           equ     56              ; the last row (191, or 224)
DK_MB           equ     57              ; DK_MAP's bytes in use (24 or 29)
DK_S0           equ     58              ; kinds 4, 5: the 1-bit screen's first
                                        ;   block (DK_B0 + 5; 0 for 1-3)
DK_SB           equ     59              ; its bytes a row (32, 80 or 40)
DK_MARK         equ     60              ; g_dirty's routine
DK_PGW          equ     1               ; its pages (2026-12-27: the work itself is
                                        ;   in the GIME screen's last block; all
                                        ;   of it was here before, 4 to 7 pages)
