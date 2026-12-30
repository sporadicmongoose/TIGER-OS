; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; taskbar.inc - what the task bar's near page (apps/taskbar.asm) and its far
; part (apps/taskfar.asm) both know (2026-12-30)
;----------------------------------------------------------------------
ROWS            equ     13              ; the bar's rows, its line with them
FIRST           equ     14              ; the first button
WIDEST          equ     70

; the variables, in the near page: the far part gets their address in X
V_LAST          equ     0               ; k_ticks when it was looked at last
V_DRAWN         equ     1               ; it is on the screen
V_TOOK          equ     2               ; the press was the bar's: the release too
V_N             equ     3               ; buttons
V_SUM           equ     4               ; (2) over all that shows
V_WIDE          equ     6               ; (2) from one button to the next
V_HND           equ     8               ; (17) their windows, 0-ended
V_MENU          equ     25              ; the emblem was pressed: the start menu
V_SIZE          equ     26

; the far part's routines, in its table's order
TF_DRAW         equ     0
TF_CLICK        equ     1
TF_HERE         equ     2               ; only says that it is there
TF_DESK         equ     3               ; the deskTop's bar. X = its windows: how
                                        ;   many (2 at most), then for each 1 for
                                        ;   the front one and (2) its title
TF_CLOCK        equ     4               ; the clock alone, on the deskTop's
CLKW            equ     48              ; its room at the right
BTN             equ     WIDEST-3        ; a button's last dot, from its first
TB_PIECE        equ     3               ; the far part: the first of SYSPIECES
