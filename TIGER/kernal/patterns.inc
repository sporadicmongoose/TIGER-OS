; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; patterns.inc - TIGER's fill patterns (2026-12-14: TIGER's own; GEOS 2.0's
; are not in TIGER. The numbers keep GEOS's meanings where they are plain
; geometry - white, black, greys, lines, diagonals, grids - so a GEOS program's
; choice looks as expected; the pictures are TIGER's own drawings).
; 8 bytes each, GEOS polarity (1 = black); row y uses byte y AND 7
g_patterns
                fcb     $00,$00,$00,$00,$00,$00,$00,$00   ; 0 white
                fcb     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF   ; 1 black
                fcb     $AA,$55,$AA,$55,$AA,$55,$AA,$55   ; 2 50% grey, the checkerboard
                fcb     $81,$42,$24,$18,$18,$24,$42,$81   ; 3 crosses
                fcb     $FE,$FF,$EF,$FF,$FE,$FF,$EF,$FF   ; 4 dark grey: sparse white points
                fcb     $88,$22,$88,$22,$88,$22,$88,$22   ; 5 25% grey
                fcb     $77,$DD,$77,$DD,$77,$DD,$77,$DD   ; 6 75% grey
                fcb     $88,$00,$22,$00,$88,$00,$22,$00   ; 7 12% grey
                fcb     $77,$FF,$DD,$FF,$77,$FF,$DD,$FF   ; 8 88% grey
                fcb     $FF,$00,$FF,$00,$FF,$00,$FF,$00   ; 9 horizontal lines
                fcb     $55,$55,$55,$55,$55,$55,$55,$55   ; 10 vertical lines
                fcb     $01,$02,$04,$08,$10,$20,$40,$80   ; 11 diagonal, rising
                fcb     $80,$40,$20,$10,$08,$04,$02,$01   ; 12 diagonal, falling
                fcb     $FE,$FD,$FB,$F7,$EF,$DF,$BF,$7F   ; 13 diagonal, rising, reversed
                fcb     $7F,$BF,$DF,$EF,$F7,$FB,$FD,$FE   ; 14 diagonal, falling, reversed
                fcb     $FF,$88,$88,$88,$FF,$88,$88,$88   ; 15 small grid
                fcb     $FF,$80,$80,$80,$80,$80,$80,$80   ; 16 large grid
                fcb     $FF,$01,$01,$01,$FF,$10,$10,$10   ; 17 bricks
                fcb     $18,$24,$42,$81,$81,$42,$24,$18   ; 18 diamonds
                fcb     $00,$66,$66,$00,$00,$66,$66,$00   ; 19 square dots
                fcb     $C0,$C0,$00,$00,$0C,$0C,$00,$00   ; 20 staggered blocks
                fcb     $10,$38,$10,$00,$01,$83,$01,$00   ; 21 plus signs
                fcb     $FF,$81,$81,$99,$99,$81,$81,$FF   ; 22 framed squares
                fcb     $11,$22,$44,$88,$11,$22,$44,$88   ; 23 fine diagonal, rising
                fcb     $F0,$F0,$F0,$F0,$0F,$0F,$0F,$0F   ; 24 large checkerboard
                fcb     $00,$7E,$42,$5A,$5A,$42,$7E,$00   ; 25 nested squares
                fcb     $88,$44,$22,$11,$88,$44,$22,$11   ; 26 fine diagonal, falling
                fcb     $0F,$1E,$3C,$78,$F0,$E1,$C3,$87   ; 27 broad diagonal
                fcb     $AA,$00,$AA,$00,$AA,$00,$AA,$00   ; 28 dot grid
                fcb     $EE,$EE,$EE,$00,$EE,$EE,$EE,$00   ; 29 tiles
                fcb     $3C,$42,$81,$81,$81,$81,$42,$3C   ; 30 rings
                fcb     $08,$1C,$3E,$7F,$3E,$1C,$08,$00   ; 31 filled diamonds
                fcb     $81,$42,$24,$18,$81,$42,$24,$18   ; 32 chevrons
                fcb     $40,$04,$80,$08,$02,$20,$01,$10   ; 33 scattered points
                fcb     $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA   ; 34 vertical lines, the other phase (artifact colour)
