; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; scroll.inc - scrolling text on graphics screens, for any program
; (2026-12-28; docs/scrolling.md): a terminal, a word processor, a list.
;
; The model is GenView of the later GEOS: a view shows part of a document.
; The program says how long the document is; the view keeps the place
; (the first line showing), its limits, and moves what is on the screen.
; The program only draws the rows it is asked for.
;
; A view is a record (SC_SIZE bytes) in the caller's memory: U points at it
; for every call. The caller fills SC_T to SC_USER, then calls SC_OPEN.
;
;   SC_DRAW is the program's routine (MSG_META_EXPOSED there): called with
;   A = the first row of the view to draw, B = the last, X = the document's
;   line in the first, Y = SC_USER, U = the view. The rows are white. It may
;   change every register but U and S. Text drawn is the Kernal's.
;
; Calls (the SC macro: "SC SC_TO"). B, X, Y and U are kept, and A but where
; it is returned; r2-r4 are changed; carry clear.
;   SC_OPEN    the place limited to the document, all of it drawn
;   SC_ALL     all of it drawn again
;   SC_TO      D = a line: it is the first one showing (limited)
;   SC_BY      D = lines (signed, + towards the end): scrolled so far
;   SC_DO      A = an action (SCA_ below)
;   SC_SHOW    D = a line: scrolled only as far as needed to show it
;   SC_DOCLEN  D = the document's new length: the place limited again
;              (what changed in the document is the program's to draw)
;     These five -> A = 0: the place is as it was, 1: it moved (then the
;     scroll bar is out of date)
;   SC_ROLL    A = rows (+ up, - down), X = the first row (high byte) and
;              the last (low): those rows of the view moved, the place not
;              changed: a terminal's scroll region, a line put in or taken
;              out. The rows left free are asked for by SC_DRAW, so the
;              program changes its text first
;   SC_REDRAW  X = the first row and the last: asked for again
;   SC_BAR     -> A = the position, B = the last: what UI_PAGER takes
;   SC_HIT     A = UI_PGHIT's answer: scrolled there (negative: nothing)
;              -> A = 0 or 1, as above
;
; How it moves: the Display Manager's DM_SCROLL. Where that can't be had
; (no room for it) or can't do it (a view not on whole bytes, more than 127
; dots) the view is drawn again by SC_DRAW, so it is right everywhere.
;----------------------------------------------------------------------
SC_OPEN         equ     0
SC_ALL          equ     3
SC_TO           equ     6
SC_BY           equ     9
SC_DO           equ     12
SC_SHOW         equ     15
SC_DOCLEN       equ     18
SC_ROLL         equ     21
SC_REDRAW       equ     24
SC_BAR          equ     27
SC_HIT          equ     30

; SC_DO's actions
SCA_UP          equ     0               ; a line towards the start
SCA_DOWN        equ     1               ;   the end
SCA_PGUP        equ     2               ; a page: the rows showing but one
SCA_PGDN        equ     3
SCA_TOP         equ     4               ; the start
SCA_BOTTOM      equ     5               ; the end

; the record: the caller fills SC_T .. SC_USER
SC_T            equ     0               ; the view's top line (dots)
SC_LH           equ     1               ; a row's height in dots (1 for a
                                        ;   document measured in dots)
SC_ROWS         equ     2               ; rows showing (ROWS * LH: up to 255)
SC_FLAGS        equ     3               ; SCF_ below
SC_L            equ     4               ; (2) its left dot (a multiple of 8)
SC_R            equ     6               ; (2) and right dot (the last of a byte)
SC_DOC          equ     8               ; (2) the document's lines, to 32767
SC_ORG          equ     10              ; (2) the first line showing
SC_DRAW         equ     12              ; (2) the program's drawing routine
SC_USER         equ     14              ; (2) its own: comes back in Y
; the view's own
SC_F            equ     16              ; the rows being moved: first,
SC_E            equ     17              ;   last,
SC_N            equ     18              ;   how many,
SC_ND           equ     19              ;   and in dots
SC_TMP          equ     20              ; (2)
SC_SIZE         equ     22

SCF_DRAW        equ     $01             ; never move, always draw again (a
                                        ;   program that wants the Display
                                        ;   Manager to stay out of memory)
SCF_NODM        equ     $80             ; (the view's: DM_SCROLL failed here,
                                        ;   not tried again until SC_OPEN)

; for now in the program (apps/scrlib.asm, included); as a system module
; this becomes JSR to its entry
SC              macro
                lbsr    sc_call
                fcb     \1
                endm
