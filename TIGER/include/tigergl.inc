; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; tigergl.inc - a graphics card's table (TigerGL, first step, 2026-12-30;
; docs/drivers.md). For a driver, not for programs: they call DM_ as always, and
; what the card does better goes to it, with no change to them.
;
; The table is at the start of a page of near memory that stays, its number in
; glPage (memmap.inc; 0: no card):
;   GL_ID      "GL"
;   GL_VER     1
;   GL_LEN     the bytes of the entries (3 each: an older driver's are fewer)
;   GL_ENT     an entry a call, in DM_'s order from DM_BLIT (96) on: GL_MINE's
;              JMP, or three 0 bytes, "not mine": TIGER's software does it
; An entry gets every register as the program gave it and keeps what DM_ says
; is kept; carry and X as DM_'s. To have the software do a part (GL_SOFT):
; glPage 0, the call, glPage back.
;----------------------------------------------------------------------
GL_ID           equ     0
GL_VER          equ     2
GL_LEN          equ     3
GL_ENT          equ     8

GL_MINE         macro                   ; an entry: the routine's near address
                fcb     $7E
                fdb     \1
                endm
GL_NOT          macro
                fcb     0,0,0
                endm
