; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
; drvcard.inc - a driver's card (the driver standard, draft 3): 16 bytes at the
; start of its low part, then its entries, an LBRA each
DRC_ID          equ     0               ; (2) "DR"
DRC_STD         equ     2               ; the standard's version
DRC_CLASS       equ     3               ; MC_*
DRC_KIND        equ     4               ; Settings' and TIGER Prefs' number for it
DRC_MACH        equ     5               ; DRM_*: the machines it is for
DRC_FLAGS       equ     6
DRC_N           equ     7               ; how many entries
DRC_NAME        equ     8               ; (2) its name's place from the card
DRC_FULL        equ     10              ; (2) the full part (0: none)
DRC_FIND        equ     16              ; the entries every driver has
DRC_START       equ     19
DRC_STOP        equ     22
DRM_CC2         equ     1
DRM_CC3         equ     2
DRM_DRAGON      equ     4
DRM_MOOH        equ     8
; a video driver's INFO
DRV_WIDTH       equ     0               ; (2) dots across
DRV_ROWS        equ     2               ; (2)
DRV_COLS        equ     4               ; (2) colours
DRV_BPR         equ     6               ; (2) bytes a row
DRV_BITS        equ     8               ; bits a dot
DRV_NB          equ     9               ; 8K blocks it takes
DRV_B0          equ     10              ; the first (0: not on)
DRV_FLIP        equ     11              ; nonzero: two screens
