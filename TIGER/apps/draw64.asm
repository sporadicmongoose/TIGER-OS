; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; draw64.asm - "Draw 64K" (2026-12-29): the Draw Library without pictures, for
; a machine with no extended RAM (apps/startup.asm names it to the Kernal)
;----------------------------------------------------------------------
NOPICS          equ     1
                include "drawlib.asm"
