; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; conlib.inc - the Console: a text window for any program (2026-12-22;
; docs/console.md). TigerSHELL first; TigerBASIC's immediate mode, the
; Z-machine player and the recovery disk's shell next.
;
; A console is a record (CN_SIZE bytes) in the caller's memory: U points
; at it for every call, so a program may have several. The caller fills
; the CN_TOP to CN_SBUF fields and calls CN_OPEN. Text is the TIGER 4
; font, 4 dots by 8: on the 256-dot screen 64 columns (other text modes,
; 32 and 40 columns: CN_MODE). It is drawn with
; the Kernal's text calls and scrolled as a view (scroll.inc): no screen
; memory is touched.
;
; Output goes through CN_OUTV when it is set (a character in A, U the
; record; the routine keeps every register): a shell points it at a file
; or a device to redirect a command's output, and the command never
; knows. 0: the window.
;
; Calls (the CN macro: "CN CN_PUTS"). Every register not returned is
; kept; carry clear unless said:
;   CN_OPEN    the window cleared, the cursor at the top left
;   CN_CLOSE   the cursor taken off (the window's area is the caller's)
;   CN_CLS     cleared, the cursor at the top left
;   CN_PUTC    A = a character: printable 32-126; CR (13) or LF (10) a
;              new line (none just after a full row wrapped); 8 back
;              one; 9 to the next column of 8; 12 clear
;   CN_PUTS    X = a 0-ended string
;   CN_PUTN    D = a number, written in decimal (unsigned)
;   CN_PUTHEX  A = a byte, written as two hex digits
;   CN_GOTO    A = a column, B = a row
;   CN_NL      a new line (scrolls at the bottom)
;   CN_TAB     A = a column: spaces up to it (none if past it)
;   CN_EDIT    an input line starts at the cursor (the prompt is already
;              written): the line empty, the cursor shown
;   CN_KEY     A = a key (keyData) for the input line -> A = 0 taken,
;              1 the line is done (ENTER: X = it, 0-ended; it went into
;              the history), 2 TAB (completion: CN_INSERT what fits),
;              3 cancelled (BREAK; X = an empty line), 4 a key the line
;              does not use (A was not changed in that case: it is in B)
;   CN_INSERT  X = a 0-ended string put into the input line at its cursor
;   CN_CURSOR  A = 0 hidden, 1 shown
;   CN_SETLINE X = a 0-ended string: the input line replaced by it
;   CN_MODE    A = columns (32, 40, 64 ...), B = rows (0: as many as fit
;              below CN_TOP): the cell width (8, 6 or 4 dots) and the
;              font chosen, the window centred, CN_ROWS and CN_COLS set,
;              the old window cleared (where it was, even if the caller
;              has changed CN_TOP or CN_LH for the new one) and the new
;              one opened (an open input line is closed; the history
;              stays). Carry: too many columns for the screen (nothing
;              changed)
;   CN_FIT     (2026-12-30) the same columns in another place: A = its top,
;              X = a row's height (8 or more), B = rows (0: as many as
;              fit). The caller does not change the record itself. The
;              text kept (CN_SBUF, which must hold that many rows) is drawn
;              again, an open input line and the cursor with it; with fewer
;              rows the oldest go. Carry: no text is kept, so the window is
;              empty and the input line closed
;   CN_FLUSH   output still waiting drawn. A row's text is drawn in one go
;              (fast): when the row ends, at a control character, at
;              CN_GOTO, CN_EDIT, CN_KEY, CN_CURSOR and CN_CLOSE, or here;
;              a program that writes and then waits for something else
;              than a CN_KEY line calls CN_FLUSH
;
; Keys in the input line: printable keys type; LEFT (the backspace)
; deletes before the cursor; CLEAR+LEFT and RIGHT move; CLEAR+RIGHT to
; the end, HOME (CLEAR+UP) to the start; UP and DOWN go through the
; history; CLEAR (alone) empties the line; ENTER; BREAK cancels.
;----------------------------------------------------------------------
CN_OPEN         equ     0
CN_CLOSE        equ     3
CN_CLS          equ     6
CN_PUTC         equ     9
CN_PUTS         equ     12
CN_PUTN         equ     15
CN_PUTHEX       equ     18
CN_GOTO         equ     21
CN_NL           equ     24
CN_TAB          equ     27
CN_EDIT         equ     30
CN_KEY          equ     33
CN_INSERT       equ     36
CN_CURSOR       equ     39
CN_SETLINE      equ     42
CN_FLUSH        equ     45
CN_MODE         equ     48
CN_FIT          equ     51
CN_LAST         equ     51

; CN_KEY's answers
CNK_TAKEN       equ     0
CNK_LINE        equ     1
CNK_TAB         equ     2
CNK_CANCEL      equ     3
CNK_OTHER       equ     4

; the record: the caller fills CN_TOP .. CN_SBUF, then CN_OPEN (or
; CN_MODE, which works out the window's place and size)
CN_TOP          equ     0               ; the window's top line (dots)
CN_ROWS         equ     1               ; rows of text
CN_LEFT         equ     2               ; (2) its left dot: a multiple of 8
CN_COLS         equ     4               ; columns: COLS * CW whole bytes
CN_LH           equ     5               ; a row's height in dots (8 or more)
CN_LBUF         equ     6               ; (2) the input line's buffer
CN_LMAX         equ     8               ;   and its size (characters; +1 byte)
CN_HBUF         equ     9               ; (2) the history's buffer (0: none)
CN_HSIZE        equ     11              ; (2) and its size
CN_OUTV         equ     13              ; (2) where output goes; 0 the window
CN_SCRL         equ     15              ; rows scrolled at once at the bottom:
                                        ;   0 or 1 one, more: fewer and faster
                                        ;   scrolls
CN_CW           equ     16              ; a cell's width in dots: 4, 6 or 8
                                        ;   (0: 4)
CN_FONT         equ     17              ; (2) a fixed-width GEOS font of CW
                                        ;   dots; 0: TIGER 4 in 4-dot cells,
                                        ;   the system font (centred) in 6
                                        ;   and 8
CN_SBUF         equ     19              ; (2) the window's text (ROWS * COLS
                                        ;   bytes), 0: none. With it the
                                        ;   window can be drawn again where
                                        ;   the Display Manager can't be had;
                                        ;   with no extended memory always
; the console's own
CN_X            equ     21              ; the cursor's column
CN_Y            equ     22              ;   and row
CN_FLAGS        equ     23              ; CNF_ below
CN_LLEN         equ     24              ; the input line: its length,
CN_LPOS         equ     25              ;   the cursor in it,
CN_PCOL         equ     26              ;   where it starts (column, row)
CN_PROW         equ     27
CN_HUSED        equ     28              ; (2) the history's bytes in use
CN_HPOS         equ     30              ; (2) the line shown from it; $FFFF none
CN_TMP          equ     32              ; (2)
CN_WT           equ     34              ; the window as last opened: its top
CN_WB           equ     35              ;   and bottom lines,
CN_WL           equ     36              ;   (2) its left
CN_WR           equ     38              ;   (2) and right dots (CN_MODE
                                        ;   clears it, whatever the caller
                                        ;   changed in the record)
CN_PX           equ     40              ; the row's text still to draw: from
CN_PLEN         equ     41              ;   this column, so many characters,
CN_TBUF         equ     42              ;   (CN_MAXC + 2) these
CN_VIEW       equ     CN_TBUF+CN_MAXC+2 ; (SCRL_SIZE) the window as a view
                                        ;   (scroll.inc, to include first)
CN_SIZE       equ     CN_VIEW+SCRL_SIZE
CN_MAXC         equ     80              ; the most columns (80: a 640-dot
                                        ;   screen's 8-dot cells)

; the text modes (CN_MODE's A): columns, and the cell they use
;   32: 8 dots (the system font, centred)      256 dots
;   40: 6 dots (the system font, centred)      240 dots
;   64: 4 dots (TIGER 4)                        256 dots
;   on wider screens more: 80 x 8 on 640 dots, 80 x 4 on 320
; other numbers work too: the widest cell that fits the screen, the
; columns rounded down to whole bytes

CNF_CURON       equ     $01             ; the cursor is drawn
CNF_EDIT        equ     $02             ; an input line is open
CNF_WANT        equ     $04             ; the cursor is wanted (CN_CURSOR)
CNF_OPEN        equ     $08             ; open (CN_OPEN to CN_CLOSE)
CNF_WRAP        equ     $10             ; the last row filled and wrapped:
                                        ;   a CR or LF next makes no new row

; for now the console is in the program (apps/conlib.asm, included);
; as a system module this becomes JSR to its entry
CN              macro
                lbsr    cn_call
                fcb     \1
                endm
