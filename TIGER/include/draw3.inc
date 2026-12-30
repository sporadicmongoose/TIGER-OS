; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; draw3.inc - drivers/draw3.asm's layout, for "GIME Screen" (drivers/full3.asm)
D3_BASE         equ     $0400           ; where it runs
D3_TAIL         equ     $1400           ; what only D3_ON, D3_OFF, D3_REGS need
W6_PG           equ     211             ; 640: wide640.asm in the pages that stay, behind
                                        ;   the driver's own (full3.asm, ds_end)
D3_ROWS         equ     D3_TAIL         ; (1) rows on the screen, 225 or 200: set by START
D3_SRC4         equ     D3_TAIL+1       ; with four inks: its tables, as loaded
D3_TABS         equ     D3_SRC4+48      ; two dots to a place: they are put to use
D3_ON           equ     D3_BASE
D3_OFF          equ     D3_BASE+3
D3_REGS         equ     D3_BASE+6
D3_B0           equ     D3_BASE+9
D3_BS           equ     D3_BASE+10
D3_SN           equ     D3_BASE+11
D3_STAB         equ     D3_BASE+12
; its own calls, for a system library that drew in the 1-bit screen itself: only
; while scrWidth isn't 256 (then a screen's driver is on, and this is it)
D3_GREY         equ     D3_BASE+14      ; r2-r4: black there made light grey
; (2026-12-28) for the Display Manager: a piece of row A (inside the screen),
; from its group of 8 dots B, X groups long (1 up). A bit a dot, 1 = black.
; Every register kept
D3_PUT          equ     D3_BASE+17      ; Y = the dots, U = which of them to draw
D3_GET          equ     D3_BASE+20      ; Y = where they go
D3_COPY         equ     D3_BASE+23      ; Y = the row it comes from, in its colours
D3_FILL         equ     D3_BASE+26      ; r2-r4 (as Rectangle) in colour A, 0-15
D3_TEXT         equ     D3_BASE+29      ; the text's colour A, what is behind it B (bit 7: nothing)
D3_OR           equ     D3_BASE+32      ; r2-r4 OR colour A: black there made A, white left. A
                                        ;   tint (white made C, black left): InvertRectangle,
                                        ;   D3_OR with A = 15 - C, InvertRectangle
; (2026-12-29) dots of row A in their colours, from any dot on, for copies of
; the screen: X = the first dot, B = how many less one (all inside the
; screen), Y = a buffer, half a byte a dot, the first in its first byte's high
; half. Every register kept
D3_CGET         equ     D3_BASE+35      ; from the screen (an odd count: the last
                                        ;   byte's low half is anything)
D3_CPUT         equ     D3_BASE+38      ; to the screen, the dots beside them kept
; (2026-12-30) for THEME (full3.asm), four inks only: where what inks4.inc
; says is used, 16 bytes a row of 32: the ink for text, an even row's dots,
; an odd one's. In the drawing part as loaded they are at D3_SRC4, 48 bytes
D3_INKS         equ     $1910
