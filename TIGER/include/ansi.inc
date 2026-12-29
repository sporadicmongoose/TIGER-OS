; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; ansi.inc - one screen's ANSI/VT100 state (apps/ansi.asm). (2026-12-29)
;----------------------------------------------------------------------
; the record. The caller sets AN_OUTV, AN_ROWS, AN_COLS, then an_init
AN_OUTV         equ     0               ; (2) the screen's routine (below)
AN_ROWS         equ     2               ; 1-127
AN_COLS         equ     3               ; 1-80
AN_CY           equ     4               ; the cursor, from 0
AN_CX           equ     5
AN_ATT          equ     6               ; ATT_
AN_ATT2         equ     7               ; AT2_
AN_MODE         equ     8               ; ANM_
AN_TOP          equ     9               ; the scroll region, from 0
AN_BOT          equ     10
AN_STATE        equ     11
AN_NP           equ     12              ; parameters begun, less one
AN_P            equ     13              ; (AN_PMAX) they
AN_PMAX         equ     8
AN_PRIV         equ     21              ; the '?' of ESC [ ?
AN_SAVE         equ     22              ; (4) ESC 7: row, column, ATT, ATT2
AN_SAVEP        equ     26              ; (2) ESC [ s: row, column
AN_TABS         equ     28              ; (10) tab stops, a bit a column
AN_SIZE         equ     38

ATT_FG          equ     $07             ; ANSI colour 0-7
ATT_BG          equ     $38             ;   and the background's, times 8
ATT_BOLD        equ     $40
ATT_REV         equ     $80
ATT_DEF         equ     7
AT2_UNDER       equ     $01
AT2_BLINK       equ     $02
AT2_HIDDEN      equ     $04

ANM_NOWRAP      equ     $01             ; ESC [ ?7l
ANM_PEND        equ     $02             ; the last column written: the next
                                        ;   character wraps first
ANM_LINES       equ     $04             ; ESC ( 0: line drawing
ANM_APPCUR      equ     $08             ; ESC [ ?1h
ANM_APPKEY      equ     $10             ; ESC =
ANM_VT100       equ     $20             ; TERM=vt100: 2J leaves the cursor

; the screen's routine: A = what, U the record; keeps every register
ANO_PUT         equ     0               ; B = the glyph (code page 437), at
                                        ;   AN_CY, AN_CX, as AN_ATT, AN_ATT2
ANO_ERASE       equ     1               ; X = first row, column; Y = last row,
                                        ;   column (a box, both ends in it)
ANO_UP          equ     2               ; rows B to AN_BOT move up one, the
                                        ;   last left blank
ANO_DOWN        equ     3               ; the same down, row B left blank
ANO_BEL         equ     4
ANO_SEND        equ     5               ; B = a byte to the program's input
