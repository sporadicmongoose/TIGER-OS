; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; displib.inc - the Display manager's calls for programs (2026-12-19).
; Programs never read or write screen memory (the design document, "No
; direct screen access"): they draw with the Kernal's graphics routines
; and these. For now in the I/O Library module (apps/iodisp.asm), reached
; through IOCall:   DM  DM_BLIT    (the macro: JSR IOCall / FCB n)
; Buffers: 1 bit a dot, rows in order, each r1L bytes; bit 7 the left dot,
; a set bit black. Every register is kept; carry clear.
;   DM_BLIT    X = the buffer, r1L = its width in bytes, r1H = its height,
;              r3 = x (dots, any), r2L = y, B = the mode: 0 copy (white
;              where clear), 1 black where set (the rest untouched), 2
;              through the mask at U (as the buffer: where it is set the
;              buffer's dot, elsewhere the screen kept). r5 = a clip box:
;              4 bytes, top and bottom lines, left and right byte columns
;              (dots / 8); 0: the whole screen.
;   DM_READ    X = the buffer, r1L, r1H, r3, r2L as DM_BLIT: that part of
;              the screen copied into it (outside the screen: white).
;   DM_SCROLL  r2L/r2H = the top and bottom lines, r3/r4 = the left and
;              right dots (whole bytes: r3 & 7 = 0, r4 & 7 = 7), A = rows
;              (+ up, - down): moved; the rows left filled with the
;              current pattern (SetPattern).
;   DM_FILL    r2L/r2H, r3/r4 = the rectangle (as Rectangle), X = 8
;              bytes: the program's own 8 x 8 pattern (as GEOS patterns:
;              aligned to the screen).
;----------------------------------------------------------------------
DM_BLIT         equ     96
DM_READ         equ     99
DM_SCROLL       equ     102
DM_FILL         equ     105

DM              macro
                jsr     IOCall
                fcb     \1
                endm
