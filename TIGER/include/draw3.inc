; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; draw3.inc - drivers/draw3.asm's layout, for "GIME Screen" (drivers/full3.asm)
DR_BASE         equ     $0400           ; where it runs
DR_TAIL         equ     $1400           ; what only DR_ON, DR_OFF, DR_REGS need
DR_ON           equ     DR_BASE
DR_OFF          equ     DR_BASE+3
DR_REGS         equ     DR_BASE+6
DR_B0           equ     DR_BASE+9
DR_BS           equ     DR_BASE+10
DR_SN           equ     DR_BASE+11
DR_STAB         equ     DR_BASE+12
; its own calls, for a system library that drew in the 1-bit screen itself: only
; while scrWidth isn't 256 (then a screen's driver is on, and this is it)
DR_GREY         equ     DR_BASE+14      ; r2-r4: black there made light grey
; (2026-12-28) for the Display Manager: a piece of row A (inside the screen),
; from its group of 8 dots B, X groups long (1 up). A bit a dot, 1 = black.
; Every register kept
DR_PUT          equ     DR_BASE+17      ; Y = the dots, U = which of them to draw
DR_GET          equ     DR_BASE+20      ; Y = where they go
DR_COPY         equ     DR_BASE+23      ; Y = the row it comes from, in its colours
DR_FILL         equ     DR_BASE+26      ; r2-r4 (as Rectangle) in colour A, 0-15
DR_TEXT         equ     DR_BASE+29      ; the text's colour A, what is behind it B (bit 7: nothing)
DR_OR           equ     DR_BASE+32      ; r2-r4 OR colour A: black there made A, white left. A
                                        ;   tint (white made C, black left): InvertRectangle,
                                        ;   DR_OR with A = 15 - C, InvertRectangle
