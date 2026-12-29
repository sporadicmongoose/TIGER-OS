; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; draw.inc - the Draw Library's calls (2026-12-29; apps/drawlib.asm)
;
;   DRAW DR_FILL       (the macro at the end: JSR IOCall / FCB n)
;
; X11's idea: one record (GC_*) says how, a call says only what and where.
; U = the record, for every call. Places are dots, signed 16 bits, from the
; record's origin; nothing is drawn outside its clip box or the screen.
; Lists: X = the shapes one after the other, B = how many (0: nothing).
; An outline lies inside its box. A polygon has 34 points at most; an ellipse
; is 1023 wide and 255 high at most.
; Every register is kept but where one is returned. Carry set: X = the error.
; (2026-12-29) Not yet: GXF_XOR; DR_COPY and DR_IMAGE take GXF_COPY (DR_IMAGE GXF_INVERT too).
; GEOS's own calls (Rectangle, PutString...) stay as they are and don't use
; the record; DM_FULL's modes are not drawn in by these.
; Records, lists and text are in near memory, not in a page mapped with VMMap
; (the library may take its place). Not from a background task.
;
; What has a call today and gets none here: DM_SCROLL, the SCRL_ calls,
; TigerDraw's scripts, SetPattern, RoundBox.
;----------------------------------------------------------------------
;               in                              X11             built on
DR_INIT         equ     0       ; U: the record filled: the whole screen, black
                                ;   on white, copy, 1 dot   CreateGC
DR_LINES        equ     3       ; X = points, B: joined     PolyLine        DrawLine
DR_SEGS         equ     6       ; X = pairs of points, B    PolySegment     DrawLine
DR_RECTS        equ     9       ; X = boxes, B: outlines    PolyRectangle   FrameRectangle
DR_FILL         equ     12      ; X = boxes, B: filled      PolyFillRectangle  Rectangle, DM_COLOR
DR_POLY         equ     15      ; X = points, B: filled     FillPoly        new
DR_ARCS         equ     18      ; X = arcs, B: the line     PolyArc         new
DR_FARCS        equ     21      ; X = arcs, B: filled       PolyFillArc     new
DR_TEXT         equ     24      ; X = text, B = its length (0: to a 0 byte);
                                ;   Y = a point: its left end
                                ;   on the base line. GC_BG not $FF: with what is
                                ;   behind it                 ImageText8, PolyText8  PutString
DR_WIDTH        equ     27      ; X = text, B = its length (0: to a 0) -> D = its dots  QueryTextExtents  GetCharWidth
DR_COPY         equ     30      ; X = a CP_ record: a part of the screen or a
                                ;   picture put elsewhere     CopyArea        DM_READ, DM_BLIT
DR_IMAGE        equ     33      ; X = an IM_ record: bytes of the caller's  PutImage  DM_BLIT
DR_CLEAR        equ     36      ; X = boxes, B: in GC_BG    ClearArea       DM_COLOR
DR_NEWPIC       equ     39      ; X = width, Y = height, B = bits a dot (0: the
                                ;   screen's) -> A = a picture in far memory,
                                ;   white. Below              CreatePixmap
DR_FREEPIC      equ     42      ; A = it                    FreePixmap
DR_NUMBER       equ     45      ; X = a number, Y = a point, B = PutDecimal's
                                ;   SET_ bits and width                     PutDecimal

; Pictures (2026-12-29): 1 to 1023 dots wide, 1 to 255 high, 1 bit a dot or 4
; (16 colours), whatever the screen has. X = the error: INV_PARAM, or
; INSUFF_SPACE (more than 126K, or the virtual memory is full). GC_PIC draws
; into one: every call that draws. Text there needs some pages of the pool while
; it is drawn (2 for the system font): NO_MEMORY if they aren't there. SET_REVERSE
; colours the letters' boxes and leaves the letters; with a GC_BG they are in it.
; DR_INIT's clip box is the screen's: for a larger picture set GC_R and GC_B.
; With 1 bit a colour is dots, as on a screen of 2 colours; copied to 4 bits
; it is black and white, and 4 bits copied to 1 the dark colours are black.
; On a stock 64K there are none: DR_NEWPIC answers NO_MEMORY (the library is
; smaller there, for the windows' sake). A program has to be ready for that.
; EnterDeskTop frees them all.

; the record. GC_LEN first, so it can grow: DR_INIT sets it, a call reads no
; further than it says
GC_LEN          equ     0
GC_FUNC         equ     1               ; GXF_
GC_FG           equ     2               ; colors: 0-15 or a role, DMC_ (displib.inc)
GC_BG           equ     3               ;   $FF: none, what is there stays
                                        ;   (text on 2 colors: slower than with
                                        ;   a GC_BG that is what is there already)
GC_LW           equ     4               ; a line's width in dots, 1-15
GC_PIC          equ     5               ; where: 0 the screen, or a picture
GC_X            equ     6               ; (2) the origin
GC_Y            equ     8               ; (2)
GC_L            equ     10              ; (2) the clip box, screen (or picture) dots,
GC_R            equ     12              ; (2)   the last ones in it
GC_T            equ     14              ; (2)
GC_B            equ     16              ; (2)
GC_FONT         equ     18              ; (2) a font in memory; 0: the one in use
                                        ;   (UseSystemFont, LoadCharSet)
GC_STYLE        equ     20              ; text: SET_BOLD, SET_ITALIC, SET_OUTLINE,
                                        ;   SET_UNDERLINE
GC_SPARE        equ     21              ; 0
GC_SIZE         equ     22

; X11's own numbers for these three (GXcopy, GXxor, GXinvert)
GXF_COPY        equ     3
GXF_XOR         equ     6               ; not in the first version: carry set
GXF_INVERT      equ     10

; a point: PT_; a box: BX_ (X11's rectangle); an arc: a box and two angles
PT_X            equ     0               ; (2)
PT_Y            equ     2               ; (2)
PT_SIZE         equ     4
BX_X            equ     0               ; (2)
BX_Y            equ     2               ; (2)
BX_W            equ     4               ; (2) 0: nothing
BX_H            equ     6               ; (2)
BX_SIZE         equ     8
AR_FROM         equ     8               ; where it starts, 0-255: 256 a full turn,
AR_LEN          equ     9               ;   0 at the right, + against the clock
AR_SIZE         equ     10              ;   (AR_LEN 0: all of it)

; DR_COPY
CP_FROM         equ     0               ; 0 the screen, or a picture
CP_SX           equ     1               ; (2) its part: the corner (no origin added),
CP_SY           equ     3               ; (2)
CP_W            equ     5               ; (2)   the size
CP_H            equ     7               ; (2)
CP_X            equ     9               ; (2) to where, in the record's GC_PIC
CP_Y            equ     11              ; (2)
CP_SIZE         equ     13

; DR_IMAGE: 1 bit a dot, a set bit GC_FG, a clear one GC_BG
IM_DATA         equ     0               ; (2) its bytes, rows in order
IM_BPR          equ     2               ; (2) bytes a row
IM_X            equ     4               ; (2)
IM_Y            equ     6               ; (2)
IM_W            equ     8               ; (2) dots
IM_H            equ     10              ; (2)
IM_SIZE         equ     12

DRAW            macro
                jsr     IOCall
                fcb     64+(\1)/3
                endm
