; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; inks4.inc - what the 16 colours are on a screen of 4 (2026-12-30): the one
; place that says so (docs/driver-standard.md, 5); a driver only draws by it.
; Inks: 0 black, 1 cyan, 2 white, 3 orange. An area's colour is a cell of 2 x 2
; dots, here top left, bottom right, top right, bottom left (test_draw4.py
; reads these lines):
;  0: 0000    1: 0001    2: 0011    3: 1111
;  4: 0003    5: 1133    6: 3333    7: 1123
;  8: 0013    9: 1113   10: 1112   11: 1222
; 12: 1333   13: 2233   14: 1122   15: 2222
; 16 bytes each. The ink for text and lines, four dots of it
                fcb     $00,$00,$00,$55,$00,$00,$FF,$00
                fcb     $00,$55,$AA,$AA,$FF,$AA,$AA,$AA
; an area's four dots in an even row
                fcb     $00,$00,$11,$55,$00,$77,$FF,$66
                fcb     $11,$55,$55,$66,$77,$BB,$66,$AA
; and in an odd one
                fcb     $00,$44,$44,$55,$CC,$DD,$FF,$DD
                fcb     $CC,$DD,$99,$AA,$FF,$EE,$99,$AA
