; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; winlib.inc - the window manager's calls (2026-12-29; apps/winmgr.asm;
; context/api-windows-draft.md and draft 3)
;
;   WM WM_OPEN         (the macro at the end: JSR IOCall / FCB n)
;
; Carry set: X = the error. Every register is kept but those a call answers
; in. A window is known by its handle, 1 to 8. Its inside is drawn with the
; Draw Library only (draw.inc), by the record that WE_DRAW and WM_BEGIN lend.
; "(-)": not built yet, carry set and NOT_AVAILABLE.
;----------------------------------------------------------------------
WM_OPEN         equ     0       ; X = a WN_ record -> A = the handle, in front
WM_CLOSE        equ     3       ; A: closed, without asking. The last one gone:
                                ;   the program ends
WM_DIRTY        equ     6       ; A, B = 0 all, 1 the part in r2L, r2H, r3, r4 (in
                                ;   the window's dots): WE_DRAW will come
WM_BEGIN        equ     9       ; A -> X = a drawing record. Carry set, X =
                                ;   WIN_COVERED: use WM_DIRTY
WM_END          equ     12
WM_GET          equ     15      ; A, X = a WS_ record, filled
WM_SET          equ     18      ; A, B = a WSET_ field, X = the value
WM_NEXT         equ     21      ; A = 0 the front one, else the next one back
                                ;   -> A (0: no more)
WM_AREA         equ     24      ; -> r2-r4 the room for windows, A = WC_ bits
WM_POPUP        equ     27      ; (-) X = a menu table
WM_METRICS      equ     30      ; X = a WT_ record, filled
WM_FULL         equ     33      ; A = a window, B = 1 the whole screen, 0 its
                                ;   window, 2 the other one. Carry set: it
                                ;   can't (no WEM_FULL), or WE_FULL said no

; a window's description. Addresses are offsets in the program, as in menu
; tables. Read once, at WM_OPEN
WN_SIZE         equ     0               ; WN_LEN
WN_FLAGS        equ     1               ; WF_
WN_X            equ     2               ; (2) the inside's left; WN_AUTO: anywhere
WN_Y            equ     4               ;   and top row
WN_H            equ     5               ; the inside's rows
WN_W            equ     6               ; (2) and dots across
WN_MINW         equ     8               ; (2) not smaller than this (WF_SIZE)
WN_MINH         equ     10
WN_OWNER        equ     11              ; the window it belongs to, and closes with; 0 none
WN_TITLE        equ     12              ; (2) 0-ended; 0 none
WN_MENU         equ     14              ; (2) DoMenu's table; 0 none
WN_EVENT        equ     16              ; (2) the event routine
WN_USER         equ     18              ; (2) comes back with every event, in Y
WN_LABEL        equ     20              ; (2) (-) a short name for the task bar
WN_EVENTS       equ     22              ; (2) WEM_ bits: what this window wants
WN_LEN          equ     24              ; (22: a shorter one, all but WE_MOVE)
; (2026-12-30) a longer one, WN_SIZE = WN_LEN2: its largest size too. With
; WN_MINW, WN_MINH that is a window's range, for the pointer and for maximizing
; (WM_SET is the program's own affair). 0: as large as the screen
WN_MAXW         equ     24              ; (2)
WN_MAXH         equ     26              ; (and a 0 byte)
WN_LEN2         equ     28
WN_AUTO         equ     $8000

WF_MIN          equ     $01             ; it can be minimized
WF_SIZE         equ     $02             ; it can be sized and maximized. The system
                                        ;   draws a grip over its inside, WIN_GRIP
                                        ;   dots each way in the lower right corner
WF_MAX          equ     $04             ; open it maximized
WF_PANEL        equ     $08             ; no title; a click outside closes it
WF_STAY         equ     $20             ; with WF_PANEL: it stays open
WF_NOTASK       equ     $40             ; (-) no task bar button
WF_MODAL        equ     $80             ; while in front, the button works in it only

WEM_PRESS       equ     $0001           ; WE_PRESS, WE_RELEASE
WEM_MENU        equ     $0002           ; (-) WE_MENU
WEM_KEY         equ     $0004           ; WE_KEY
WEM_MOVE        equ     $0008           ; WE_MOVE
WEM_FRONT       equ     $0010           ; WE_FRONT, WE_BACK
WEM_SHOWN       equ     $0020           ; WE_HIDDEN, WE_SHOWN
WEM_DROP        equ     $0040           ; (-) WE_DROP
WEM_AREA        equ     $0080           ; (-) WE_AREA
WEM_THEME       equ     $0100           ; (-) WE_THEME
WEM_FULL        equ     $0200           ; WE_FULL: this window can have the whole screen

; an event: the routine is called with A = the kind, X = this record, Y =
; WN_USER, from the main loop, one at a time
WE_KIND         equ     0
WE_WIN          equ     1               ; the window's handle
WE_B            equ     2               ; what it is about: see the kinds
WE_MODS         equ     3               ; (-) keys held
WE_X            equ     4               ; (2) the pointer, in the window's dots,
WE_Y            equ     6               ; (2)   signed: it may be outside
WE_T            equ     8               ; WE_DRAW: the part to draw: top,
WE_BOT          equ     9               ;   bottom,
WE_L            equ     10              ;   (2) left,
WE_R            equ     12              ;   (2) right
WE_DC           equ     14              ; (2) WE_DRAW: the drawing record: origin
                                        ;   and clip box set, black on white
WE_LEN          equ     16

WE_DRAW         equ     1               ; draw that part (it is white)
WE_RESIZE       equ     2               ; a new size: WE_R, WE_BOT the last dots
WE_PRESS        equ     3               ; the button; B = 1: a double click
WE_RELEASE      equ     4               ;   let go, wherever the pointer is
WE_MENU         equ     5
WE_KEY          equ     6               ; B = the key
WE_CLOSE        equ     7               ; may it close? Carry clear yes, set no
WE_FRONT        equ     8
WE_BACK         equ     9
WE_HIDDEN       equ     10
WE_SHOWN        equ     11
WE_MOVE         equ     12
WE_DROP         equ     13
WE_TRAY         equ     14
WE_AREA         equ     15
WE_BUBBLE       equ     16
WE_THEME        equ     17
; (2026-12-30) only with WEM_FULL. B = 1: take the whole screen (DM DM_FULL, a
; mode this machine has) and draw it; carry set: it can't, X = the error, and
; it stays a window. B = 0: the GUI is back already (don't DM_GUI yourself);
; WE_DRAW follows. In between: WE_KEY as ever, no WE_DRAW, WM_BEGIN says
; WIN_COVERED, the menus and icons are off, the button is otherPressVec's
WE_FULL         equ     18
KEY_FULL        equ     $8D             ; CTRL+ENTER on a Color Computer 3,
                                        ;   CLEAR+ENTER on all: the Window Manager
                                        ;   does it; without windows: yours

; WM_GET
WS_SIZE         equ     0               ; in: WS_LEN
WS_FLAGS        equ     1
WS_STATE        equ     2               ; WSS_
WS_Y            equ     3               ; the inside on the screen: top row,
WS_X            equ     4               ;   (2) left (signed),
WS_W            equ     6               ;   (2) width,
WS_H            equ     8               ;   height
WS_TASK         equ     9               ; 0
WS_TITLE        equ     10              ; (17)
WS_LEN          equ     27
WSS_FRONT       equ     $01
WSS_MIN         equ     $02
WSS_MAX         equ     $04
WSS_COVERED     equ     $08             ; a part of its inside can't be seen
WSS_ATTN        equ     $10

; WM_SET
WSET_TITLE      equ     0
WSET_MENU       equ     1
WSET_USER       equ     2
WSET_W          equ     3
WSET_H          equ     4
WSET_X          equ     5
WSET_Y          equ     6
WSET_STATE      equ     7               ; WSV_
WSET_LABEL      equ     8               ; (-)
WSET_ATTN       equ     9               ; (-)
WSET_EVENTS     equ     10
WSV_NORMAL      equ     0
WSV_MIN         equ     1
WSV_MAX         equ     2
WSV_FRONT       equ     3

WC_MOVE         equ     $01             ; windows can be moved and overlap
WC_MENUWIN      equ     $02
WC_BAR          equ     $04
WC_TRAY         equ     $08
WC_LIVE         equ     $10

WT_SIZE         equ     0               ; in: WT_LEN
WT_TITLE        equ     1
WT_MENU         equ     2
WT_ITEM         equ     3
WT_SCROLL       equ     4
WT_LEN          equ     5

WIN_GRIP        equ     8

WIN_BAD         equ     $68             ; no such window
WIN_FULL        equ     $69             ; no more windows can be open
WIN_COVERED     equ     $6A

WM              macro
                jsr     IOCall
                fcb     80+(\1)/3
                endm
