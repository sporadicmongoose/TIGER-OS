; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; progcat.inc - what kind of program a program is (2026-12-30; the owner:
; "If the program is labeled correctly inside their own vlir, then the ...
; program manager can automatically tuck them in their respective
; categories"). docs/program-categories.md.
;
; The label: three bytes of the information block, the GEOS header, which an
; application doesn't use: "CT", then the number. tools/mkdsk.py writes it
; (its table CATEGORY; it reads the numbers here). No label: 0.
;----------------------------------------------------------------------
O_GHCAT         equ     $9D             ; "CT", the number
PCAT_NONE       equ     0
PCAT_UTIL       equ     1
PCAT_GAMES      equ     2
PCAT_OFFICE     equ     3
PCAT_GRAPH      equ     4
PCAT_SOUND      equ     5
PCAT_SYSTEM     equ     6
PCAT_PROG       equ     7
PCAT_DEMOS      equ     8
PCAT_N          equ     8               ; (to 15 kept for more)

; the names, 1 to PCAT_N: PCAT_NAMES where a program wants them (each 16 at
; most: a folder of one of these names is that category too)
PCAT_NAMES      macro
                fcn     "Utilities"
                fcn     "Games"
                fcn     "Office"
                fcn     "Graphics"
                fcn     "Sound and Music"
                fcn     "System"
                fcn     "Programming"
                fcn     "Demos"
                endm
