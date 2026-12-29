; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; clip.inc - the clipboard, for cut, copy and paste in a program and
; between programs (2026-12-29; docs/clipboard.md).
;
; A copy may be there in several kinds at once: the program that copies
; puts each, the richest first and plain text last; the one that pastes asks
; which there are and takes the best it knows. The clipboard keeps the data
; itself: it stays when the program ends, not when the computer is started
; again. Lengths and places are 24 bits, high byte first; what fits is the
; file's size, 32K less 256 bytes for now.
;
; The code is a system library, "Clip Library", reached through IOCall (58-61)
; and loaded when it is first called: on a MOOH and a Color Computer 3 into a
; block of its own; on a stock machine into the pool, for the call only. A
; program has nothing to let go of.
;
; For one kind, all of it in near memory, these are enough (lbsr);
; "clipstub.asm" has them, to be included once:
;   clip_put   A = the kind, X = the bytes, Y = how many: they are the
;              clipboard now. Carry set: X = the error
;   clip_get   A = the kind, X = a buffer, Y = its size -> D = the bytes put
;              there (0: there is none of that kind). Carry set: X = the error
;
; The calls (CLIP n):
; CB_CLEAR   a new copy begins.
;            B:X = the bytes needed for all its kinds together (0: not known)
;            Carry set, X = INSUFF_SPACE: no room; the copy before is still
;            there. Otherwise it is gone. (B:X = 0 and nothing put after it:
;            just empty)
; CB_PUT     X = a record: CR_CNT bytes from CR_BUF are added to CR_KIND.
;            CR_LEN = the whole length of that kind; the kind can be had once
;            that many are in, so there is no call to end with. One kind after
;            the other. Carry set: that kind is not there, those before it are
; CB_KINDS   X = a buffer, A = how many bytes it holds
;            -> the kinds, a byte each, in the order they were put
;               A = how many there are (0: empty)
;               Y = a number, another after every change: a menu looks at the
;               kinds again only when it changed (cbSeq, memmap.inc: the same
;               number without a call; 0: nothing was copied yet)
; CB_GET     X = a record: up to CR_CNT bytes of CR_KIND, from the place
;            CR_POS, to CR_BUF -> D = how many; CR_POS is past them; CR_LEN =
;            the whole length. 0: the end. CR_CNT = 0: only CR_LEN asked for.
;            Carry set: that kind is not there
; Registers not returned are kept but for the flags; diskBlkBuf changes.
; Carry set: X = the error. Buffers and records are in near memory, not in a
; mapped page; data in far memory goes through one, piece by piece.
;----------------------------------------------------------------------
CB_CLEAR        equ     0
CB_PUT          equ     3
CB_KINDS        equ     6
CB_GET          equ     9

CB_MAXK         equ     8               ; kinds in one copy, at most

; the kinds; 128 and up: a program's own, for itself
CBK_TEXT        equ     1               ; characters 32-126, 13 a new line
CBK_TSCRAP      equ     2               ; GEOS's text scrap, without its length
CBK_PSCRAP      equ     3               ; GEOS's photo scrap
CBK_FILES       equ     4               ; files to copy or move (File Manager)
CBK_CELLS       equ     5               ; a sheet's cells: kept free
CBK_COLOR       equ     6               ; a picture in colors: kept free

; the record: its size first, so that it can grow
CR_RSIZE        equ     0               ; (1) = CR_SIZE
CR_KIND         equ     1               ; (1)
CR_LEN          equ     2               ; (3) the kind's whole length
CR_POS          equ     5               ; (3) CB_GET: from where
CR_CNT          equ     8               ; (2) bytes in this piece
CR_BUF          equ     10              ; (2) their address in near memory
CR_SIZE         equ     12

CLIP            macro
                jsr     IOCall
                fcb     58+(\1)/3
                endm
