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

; TigerDraw (0.713; kernal/uidraw.asm, docs/tigerdraw.md): the scripts
TD_NS           equ     16              ; how many a theme may have (8 before TH_VER 4)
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
TD_LAST         equ     28
