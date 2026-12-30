; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; uilib.inc - calling TIGER's UI Library (apps/uilib.asm; 0.536).
;
; A program keeps one record (ui_rec, UR_SIZE bytes, zeroed or not) and
; calls:   UI  UI_WIN    (the macro: LEAU ui_rec,PCR / JSR UICall / FCB n)
; so U is used by every call. Results come back in A and the carry, as
; below. The routines:
;
;   UI_WIN     r2L/r2H, r3/r4 = the window, X = its title: the rounded
;              window with its 1-pixel shadow, the black title bar (rows
;              top+1..top+10, the title reversed) and the close box (an X)
;              at the right. The record keeps the rectangle for the calls
;              below; the pager goes to its bottom right unless UR_PGR and
;              UR_PGB are set after.
;   UI_FRAME   r2L/r2H, r3/r4 = the window: UI_WIN without its title bar
;   UI_TITLE   X = the title: UI_WIN's title bar and close box, drawn again
;              (the window as UI_FRAME or UI_WIN left it in the record)
;   UI_PBOX    X = a line, Y = a second line (0: none): the standard
;              progress box, placed by the UI (x 40-215, y 70-121), the
;              lines at its left and the bar's frame below them
;   UI_PBAR    X = done, Y = the total, A = the pattern (1 black, 9 grey):
;              the progress box's bar filled to done/total
;   UI_LIST    (U = a list's record, as the UI_L calls) the list box: its
;              rounded frame, ROWS rows of entries, the scroll bar (arrows,
;              track, thumb); UL_TOP, UL_SEL as the record says
;   UI_LROWS   the rows and the thumb again (after UL_CNT, UL_TOP changed)
;   UI_LROW    A = an entry: its row again, if it shows
;   UI_LSEL    A = the entry to select: UL_SEL, its row and the old one,
;              or the list scrolled to show it
;   UI_LHIT    a press: A = 0 not on an entry, 1 an entry (B = which),
;              2 the scroll bar (the list scrolled here)
;   UI_LSCROLL A = the first row to show (limited): the rows again
;   UI_DROP    (2026-12-30; U = a drop-down list's record, UD_SIZE bytes: a
;              list's, UL_Y its closed box's top, UL_ROWS the most rows it
;              shows when open, UL_FLG and UL_TOP 0 at first; macro UID) the
;              closed box, 13 rows, with the chosen entry. While it is open
;              (UL_FLG bit 6) give it every press, release and key first
;   UI_DHIT    a press or a release: A = 0 not its own, 1 chosen (B = the
;              entry, UL_SEL too), 2 its own: opened, scrolled, or closed
;              with nothing chosen. It opens upward if there is no room below
;   UI_DKEY    A = a key: as UI_DHIT. Up and down choose (open: move), ENTER
;              opens and takes, BREAK closes with what was chosen before
;   UI_RADIO   A = the top row, X = the x (a multiple of 8), B = 0 off, else
;              on: a radio button (7 x 7)
;   UI_SPIN    A = the top row, X = the x (a multiple of 8): a spinner's up
;              and down arrows (8 x 14), beside a number's field
;   UI_LBTN    r2L/r2H, r3/r4 = a small labelled button, X = the label, B:
;              bit 0 chosen (inverted), bit 1 not to be had (dotted): rounded,
;              no shadow, the label centred 3 above the bottom
;   UI_PATH    r2L/r2H, r3/r4 = the line, X = the path, Y = the box's label
;              (0: an up arrow): the "where am I" line: a small rounded box
;              at the left (10 wide for the arrow, else the label + 5), the
;              folder glyph 4 after it, the path 16 after it, clipped
;   UI_INCLOSE C set if the pointer is on the close box
;   UI_INRECT  C set if the pointer is in r2-r4
;   UI_BUTTON  X = a 48 x 16 button space's left (a multiple of 8), A =
;              its top, Y = the label, B = 1 for the default: the Kernal's
;              own dialog button, the label centred as the Kernal centres it
;   UI_PAIR    A = the top, X = the left button's label (Cancel), Y = the
;              right one's (OK): placed by the UI's rule, as the Kernal
;              places a dialog box's: 1 column in from the window's left, as
;              far in from its right
;   UI_PAIRHIT on a click: A = 1 the left button, 2 the right, 0 neither
;   UI_BTN     r2L/r2H, r3/r4 = a button: rounded, 1-pixel shadow
;   UI_INV     r2L/r2H, r3/r4 = a rounded button: inverted inside its
;              corners (3 in from each side, 1 from top and bottom)
;   UI_STATUS  the status line along the window's bottom (rows
;              bottom-10..bottom-1, a rule above it), white
;   UI_STCLR   the status line cleared (white), no rule
;   UI_PAGER   A = the position (a page, or the first row), B = the last:
;              the scroll bar (0.551): its line at UR_PGR-7 (8 wide; 12 before 2026-12-22), rows UR_PGT..
;              UR_PGB (UI_WIN/UI_FRAME set them: under the title bar to the
;              status line's rule), arrows, the grey track, the thumb
;   UI_PGHIT   on a press or a release: A = the position asked for (0..
;              last; maybe the one showing), or $FF (negative): nothing. The
;              arrows move 1, the track UR_PGD's step; the thumb is held and
;              let go where the position is wanted
;
; If the library cannot be loaded, a call returns with the carry set and
; X = the error, having drawn nothing.
;----------------------------------------------------------------------
UR_TTL          equ     0               ; the title
UR_B            equ     2               ; the window: bottom, top, left, right
UR_T            equ     3
UR_L            equ     4
UR_R            equ     6
UR_PG           equ     8               ; the pager: page, last
UR_PGT          equ     10              ; the scroll bar: its top row (a line)
UR_PGD          equ     11              ;   the track's step (0: 1); bit 7 held
UR_PGR          equ     12              ;   its right (the window frame's x)
UR_PGB          equ     14              ;   its bottom row (a line)
UR_BY           equ     15              ; the button pair: top
UR_BL           equ     16              ;   left one's x, right one's x
UR_BR           equ     18
UR_SIZE         equ     20

UI_WIN          equ     0
UI_INCLOSE      equ     3
UI_INRECT       equ     6
UI_BUTTON       equ     9
UI_PAIR         equ     12
UI_PAIRHIT      equ     15
UI_BTN          equ     18
UI_INV          equ     21
UI_STATUS       equ     24
UI_STCLR        equ     27
UI_PAGER        equ     30
UI_PGHIT        equ     33
UI_FRAME        equ     36
UI_TITLE        equ     39
UI_PBOX         equ     42
UI_PBAR         equ     45
UI_LIST         equ     48              ; (these take a list's record)
UI_LROWS        equ     51
UI_LROW         equ     54
UI_LSEL         equ     57
UI_LHIT         equ     60
UI_LSCROLL      equ     63
UI_RADIO        equ     66              ; (a window's record again)
UI_SPIN         equ     69
UI_LBTN         equ     72
UI_PATH         equ     75
UI_CLOCK        equ     78              ; D = the clock's left column (0.580)
UI_DROP         equ     81              ; (a drop-down list's record)
UI_DHIT         equ     84
UI_DKEY         equ     87

; a list's record (UI_LIST ...: U = it, UL_SIZE bytes, kept by the program)
UL_X            equ     0               ; the frame's left (screen x)
UL_Y            equ     2               ;   and top (screen row)
UL_W            equ     3               ; its width (the scroll bar inside)
UL_ROWS         equ     4               ; rows showing
UL_RH           equ     5               ; a row's height (12)
UL_TAB          equ     6               ; the entries (an address)
UL_ESZ          equ     8               ; an entry's size (the name, up to 32)
UL_CNT          equ     9               ; how many entries
UL_TOP          equ     10              ; the first showing
UL_SEL          equ     11              ; the selected one ($FF: none)
UL_FLG          equ     12              ; bit 0: bit 7 of an entry's first
                                        ;   byte marks a folder
UL_THY          equ     13              ; (the library's: the thumb's row)
UL_SIZE         equ     14
; a drop-down list's: a list's, and
UD_OPEN         equ     $40             ; (UL_FLG bit 6: it is open)
UD_WAS          equ     14              ; (the library's: what was chosen when
                                        ;   it was opened)
UD_SIZE         equ     15

UI              macro
                leau    ui_rec,pcr
                jsr     UICall
                fcb     \1
                endm
UIL             macro                   ; (a list's: U = ui_lst)
                leau    ui_lst,pcr
                jsr     UICall
                fcb     \1
                endm
UID             macro                   ; (a drop-down list's: U = its record)
                leau    \1,pcr
                jsr     UICall
                fcb     \2
                endm
