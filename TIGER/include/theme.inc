; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; theme.inc - the theme record (0.713; docs/ui-design.md "Themes";
; docs/themes.md). The look's parts in one record, so a theme is data,
; not code. thmPtr ($84B0, include/memmap.inc) points to the record in use;
; 0 means none: the Kernal's own RoundBox shape and the defaults below.
;
; Start-up loads the theme file "TIGER Theme" (System; tools/mktheme.py)
; into a pool page at every start and sets thmPtr. A
; program reads a field with
;       ldx     thmPtr
;       beq     use_default
;       lda     TH_xxx,x
; and never writes the record. The UI side fills in the values and adds
; fields at the end of the header (TH_VER says which fields a record has).
;----------------------------------------------------------------------
TH_VER          equ     0               ; the record's version (1)
TH_SWIN         equ     1               ; shadow under windows, progress box (0/1)
TH_SBTN         equ     2               ; shadow under buttons (0/1)
TH_SPART        equ     3               ; shadow under small parts: close box,
                                        ;   lists, thumbs, small buttons (0/1)
TH_DESK         equ     4               ; the desk's pattern ($FF: Display's)
TH_TITLEL       equ     5               ; (0.731) the title's text: its box's left edge, from the bar's
TH_STRIPW       equ     6               ; (0.731) and the dots kept at the bar's right (the stripes)
TH_FOCUS        equ     7               ; the focus outline's line ($AA: dotted)
TH_BARH         equ     8               ; a title bar's height in rows
TH_ITEMH        equ     9               ; a menu item's height in rows
TH_BORDER       equ     10              ; a frame's width in pixels
TH_ACCENT       equ     11              ; the accent (a Color Computer 3
                                        ;   palette slot; 0 on a Color Computer 2 screen)
TH_SEL          equ     12              ; selection: 0 inverted
TH_TITLEA       equ     13              ; (0.732) the title: 0 centred in its box, 1 at its left
TH_CLOCK        equ     14              ; (2026-12-20) the menu bar's clock: bit 0
                                        ;   set, none (a theme may leave it out);
                                        ;   0, shown at the bar's right, as wide as
                                        ;   the screen lets it (desktop dt_layout,
                                        ;   the UI Library's UI_CLOCK)
TH_MENUS        equ     15              ; (2026-12-20) where a program's menus are:
                                        ;   0 one bar across the top of the screen
                                        ;   (Apple's and GEOS's: today's); bit 0 set,
                                        ;   each program's window has its own bar
                                        ;   under its title (Windows, KDE, OS/2), if
                                        ;   memory permits (else the top bar). Not
                                        ;   yet acted on: the design document,
                                        ;   "Menu bars"
TH_RES          equ     16              ; (none left in the header: a new field
                                        ;   needs TH_VER 4 and the scripts moved)
TH_SCR          equ     16              ; (2; words from 4) TigerDraw's scripts: TD_NS words,
                                        ;   script n's offset in the record (0 =
                                        ;   none: the Kernal's own), then the
                                        ;   scripts (docs/tigerdraw.md)
TH_VERSION      equ     4               ; (1 had RoundBox's rectangles at 16; 2 a TD_GREY with no masks;
                                        ;   3 a byte table, 256 bytes; 4 a word table, 512 bytes)
TH_SIZE         equ     512             ; (4) the record's largest size
TH_VEREXT       equ     5               ; (2026-12-30) 5 or more in the record in use: the
                                        ;   second record, the extras, is TH_SIZE behind
                                        ;   it (Start-up sets it: from "Theme Extras", in
                                        ;   System, on machines with extended RAM)
; the extras (tools/mkextras.py): offsets from their start, words high byte first;
; an offset of 0: the theme hasn't it
XT_VER          equ     0               ; 1
XT_SIZE         equ     1               ; (2) its bytes, XT_MAX at most
XT_FONTS        equ     3               ; (8) font, size: title, menu, button, icon's name
XT_PAL16        equ     11              ; (2) 16 GIME codes for RGB, then 16 for composite
XT_PAL4         equ     13              ; (2) the four inks of a 4-color screen, RGB, composite
XT_ROLES        equ     15              ; (2) a color's number each: XR_*, for 16 colors,
                                        ;   then the same for 4
XT_NAST         equ     17              ; how many pictures (TD_ASSET)
XT_ASSETS       equ     18              ; (2) a word each: where its picture is: w, h, rows
XT_MIX4         equ     20              ; (2) 16 bytes: a color's 2 x 2 dots of the four inks
XT_SCR          equ     24              ; (2 x 20) the scripts 12-31
XT_MAX          equ     1024
XR_DESK         equ     0
XR_TITLE        equ     1
XR_ACCENT       equ     2
XR_SELECT       equ     3
XR_PAPER        equ     4
XR_TEXT         equ     5
XR_SHADOW       equ     6
XR_N            equ     7

; TigerDraw (0.713; kernal/uidraw.asm, docs/tigerdraw.md): the scripts
TD_NS           equ     16              ; the record's own table (8 before TH_VER 4)
TD_NSX          equ     32              ; (2026-12-30) with the extras: 12-31 are theirs
TD_XT           equ     12              ;   the first of them
TDS_BOX         equ     0               ; a box (RoundBox); flag 1: its shadow
TDS_GREY        equ     1               ; a dimmed menu item (the box: the item)
TDS_FOCUS       equ     2               ; the focus (the box: the control)
TDS_TITLE       equ     3               ; (2026-12-12) a title bar (the box: the bar)
TDS_BUTTON      equ     4               ; (2026-12-21) a push button; flag 1: the default
TDS_CHECK       equ     5               ; a check box (flag 1) or radio button (2);
                                        ;   4 checked, 8 chosen
TDS_VSCROLL     equ     6               ; a vertical scroll bar: P0 the thumb's top
                                        ;   below the bar's top, P1 its bottom above
                                        ;   the bar's bottom
TDS_HSCROLL     equ     7               ; (2026-12-22) a horizontal scroll bar: P0 the
                                        ;   thumb's left from the bar's left, P1 its
                                        ;   right from the bar's right
TDS_SLIDER      equ     8               ; a slider: P0 the knob's left (it uses P1, P2)
TDS_TAB         equ     9               ; a tab; flag 1: the chosen one
TDS_GRIP        equ     10              ; the resize grip (the box: the window's corner)
TDS_POPUP       equ     11              ; a pop-up (the caller draws its text)
; the extras' (tools/mkextras.py says what the caller's flags mean)
TDS_MENUBAR     equ     12              ; the menu bar across the top
TDS_MENULINE    equ     13              ; a window's own menu line
TDS_DROP        equ     14              ; an open menu's box
TDS_MENUHI      equ     15              ; its item under the pointer
TDS_MARK        equ     16              ; a menu mark, 9 x 9: 1 tick, 2 radio, 4 arrow
TDS_CONTEXT     equ     17              ; a context menu's box
TDS_TASKBAR     equ     18              ; the task bar
TDS_START       equ     19              ; its start button, 8 x 8
TDS_TASKBTN     equ     20              ; a program's button: 1 active, 2 grouped, 4 attention
TDS_TRAY        equ     21
TDS_CLOCK       equ     22
TDS_PANEL       equ     23              ; a tray pop-up: 1 it stays open
TDS_BUBBLE      equ     24              ; a message
TDS_MARKER      equ     25              ; an icon's marker, 9 x 9: 1 chosen
TDS_BAND        equ     26              ; the selection's band
TDS_OUTLINE     equ     27              ; what is dragged: 1 a window
TDS_CELL        equ     28              ; a day or a list's cell: 1 chosen
; (0.730) TigerDraw's flags: bits 0-4 the caller's, bits 5-7 the screen's
; (set by TigerDraw; exactly one): TD_IF can pick a picture for each
TDF_CALLER      equ     $1F             ; the caller's bits
TDF_ORB         equ     $20             ; artifact colour: the $55 dots (odd columns) orange
TDF_ORA         equ     $40             ; artifact colour: the $AA dots (even columns) orange
TDF_BW          equ     $80             ; black and white (Green, or the box not answered)
; the commands, after GraphicsString's 1-10 (rectangles: x0, y0, x1, y1,
; each from an edge of the box: bit 7 the right or bottom, bits 0-6 a
; signed offset)
TD_RECTS        equ     11              ; n, n rectangles: filled, the pattern
TD_FRAME        equ     12              ; a rectangle, a line byte: its frame
TD_GREY         equ     13              ; a rectangle, 2 masks: grey over it
TD_IF           equ     14              ; mask, skip: skip bytes unless a flag
TD_CALL         equ     15              ; n: script n, then on
TD_INVERT       equ     16              ; (0.714) a rectangle: inverted
TD_BITMAP       equ     17              ; (0.714) x, y, w, h, bytes: a picture
TD_BOX          equ     18              ; (0.714) a rectangle, radius, fill,
                                        ;   frame: a rounded box, one pass
TD_LINE         equ     19              ; (vector chrome) x0, y0, x1, y1, ink: a line
TD_PSET         equ     20              ; x, y, ink: a dot
TD_POLY         equ     21              ; n, ink, n points: lines joining them
TD_CIRCLE       equ     22              ; x, y, d, fill, frame: a circle (d <= 31)
TD_TRI          equ     23              ; x, y, s, dir, ink: a filled triangle
TD_TEXT         equ     24              ; x0, y, x1, mode, string, 0: text placed
TD_MEASURE      equ     25              ; (2026-12-20) n, pad, string, 0: Pn = its width + 2 x pad
TD_PARAM        equ     26              ; n, value: Pn = value
TD_PADD         equ     27              ; n, m: Pn = Pn + Pm (at most 255)
TD_IFP          equ     28              ; n, skip: skip bytes unless Pn is not 0
TD_P0           equ     $40             ; in a coordinate: P0-P3 from the
TD_P1           equ     $41             ;   left or top edge (OR $80: in
TD_P2           equ     $42             ;   from the right or bottom)
TD_P3           equ     $43
TD_ASSET        equ     29              ; (2026-12-30) n, x, y, ink ($FF black, 0 white): the
                                        ;   theme's picture n (art/gui_assets.py's order)
TD_LAST         equ     29
