; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; scroll.inc - scrolling text on graphics screens, for any program
; (2026-12-28; docs/scrolling.md): a terminal, a word processor, a list.
;
; The model is GenView of the later GEOS: a view shows part of a document.
; The program says how long the document is; the view keeps the place
; (the first line showing), its limits, and moves what is on the screen.
; The program only draws the rows it is asked for, so the document may be
; anywhere: near or far memory, the swap file, a file.
;
; A place in the document is 24 bits, B:X as in linear memory (docs/linear-
; memory.md): B = bits 16-23, X = bits 0-15; lines 0 to $7FFFFF.
;
; A view is a record (SCRL_SIZE bytes) in the caller's memory: U points at it
; for every call. The caller fills SCRL_T to SCRL_USER, then calls SCRL_OPEN.
;
;   SCRL_DRAW is the program's routine (MSG_META_EXPOSED there): called with
;   A = the first row of the view to draw, B:X = the document's line in it,
;   SCRL_E,u = the last row to draw, Y = SCRL_USER, U = the view. The rows are
;   white. It may change every register but U and S.
;
; Calls (the SCRL macro: "SCRL SCRL_TO"). B, X, Y and U are kept, and A but where
; it is returned; r2-r4 are changed; carry clear.
;   SCRL_OPEN    the place limited to the document, all of it drawn
;   SCRL_ALL     all of it drawn again
;   SCRL_TO      B:X = a line: it is the first one showing (limited)
;   SCRL_BY      B:X = lines (signed, + towards the end): scrolled so far
;   SCRL_DO      A = an action (SCA_ below)
;   SCRL_SHOW    B:X = a line: scrolled only as far as needed to show it
;   SCRL_DOCLEN  B:X = the document's new length: the place limited again
;              (what changed in the document is the program's to draw)
;     These five -> A = 0: the place is as it was, 1: it moved (then the
;     scroll bar is out of date)
;   SCRL_ROLL    A = rows (+ up, - down), X = the first row (high byte) and
;              the last (low): those rows of the view moved, the place not
;              changed: a terminal's scroll region, a line put in or taken
;              out. The rows left free are asked for by SCRL_DRAW, so the
;              program changes its text first
;   SCRL_REDRAW  X = the first row and the last: asked for again
;   SCRL_BAR     -> A = the position, B = the last: what UI_PAGER takes
;   SCRL_HIT     A = UI_PGHIT's answer: scrolled there (negative: nothing)
;              -> A = 0 or 1, as above
;
; How it moves: the Display Manager's DM_SCROLL. Where that can't be had
; (no room for it) or can't do it (a view not on whole bytes, more than 127
; dots) the view is drawn again by SCRL_DRAW, so it is right everywhere.
;----------------------------------------------------------------------
SCRL_OPEN       equ     0
SCRL_ALL        equ     3
SCRL_TO         equ     6
SCRL_BY         equ     9
SCRL_DO         equ     12
SCRL_SHOW       equ     15
SCRL_DOCLEN     equ     18
SCRL_ROLL       equ     21
SCRL_REDRAW     equ     24
SCRL_BAR        equ     27
SCRL_HIT        equ     30

; SCRL_DO's actions
SCRLA_UP        equ     0               ; a line towards the start
SCRLA_DOWN      equ     1               ;   the end
SCRLA_PGUP      equ     2               ; a page: the rows showing but one
SCRLA_PGDN      equ     3
SCRLA_TOP       equ     4               ; the start
SCRLA_BOTTOM    equ     5               ; the end

; the record: the caller fills SCRL_T .. SCRL_USER
SCRL_T          equ     0               ; the view's top line (dots)
SCRL_LH         equ     1               ; a row's height in dots (1 for a
                                        ;   document measured in dots)
SCRL_ROWS       equ     2               ; rows showing (ROWS * LH: up to 255)
SCRL_FLAGS      equ     3               ; SCF_ below
SCRL_L          equ     4               ; (2) its left dot (a multiple of 8)
SCRL_R          equ     6               ; (2) and right dot (the last of a byte)
SCRL_DOC        equ     8               ; (3) the document's lines, to $7FFFFF
SCRL_ORG        equ     11              ; (3) the first line showing
SCRL_DRAW       equ     14              ; (2) the program's drawing routine
SCRL_USER       equ     16              ; (2) its own: comes back in Y
; the view's own
SCRL_F          equ     18              ; the rows being moved or drawn: first,
SCRL_E          equ     19              ;   last,
SCRL_N          equ     20              ;   how many,
SCRL_ND         equ     21              ;   and in dots
SCRL_TMP        equ     22              ; (3)
SCRL_P          equ     25              ; (3) the place wanted
SCRL_Q          equ     28              ; (3) the last place there is
SCRL_SIZE       equ     31

SCRLF_DRAW      equ     $01             ; never move, always draw again (a
                                        ;   program that wants the Display
                                        ;   Manager to stay out of memory)
SCRLF_NODM      equ     $80             ; (the view's: DM_SCROLL failed here,
                                        ;   not tried again until SCRL_OPEN)

; for now in the program (apps/scrlib.asm, included); as a system module
; this becomes JSR to its entry
SCRL            macro
                lbsr    sc_call
                fcb     \1
                endm
