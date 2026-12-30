; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; panels.inc - a settings panel's table and window (0.541): what a panel
; module (Display, Keyboard Mouse, Joystick) shares with the Panels module
; (apps/panels.asm, the engine that draws and runs it: apps/panel.inc).
;
; A panel module gives its window ("TW", WX0-WX1, WY0-WY1), then calls
;     X = its table (0: none could be had), U = its PN_PAR block
;     JSR UICall / FCB PE_RUN
; and returns: the Panels module draws it, takes the clicks and keys, puts
; each setting into effect through the panel's routine (A = the setting's
; index), saves TIGER Prefs on OK, and ends it with RstrAppl.
; The PN_PAR block: four offsets from itself (FDB x-block): the routine,
; the title, and two lines said when there is no table; a routine asked before
; OK (0: none); (2026-12-28) the pages' names, 0-ended, one after another (0:
; "Page 1"...): one for each page there can be.
;----------------------------------------------------------------------
; (2026-12-30) A driver's page: with "DR" in the two bytes before the block,
; the word before them is the offset of a routine that asks the driver: A =
; DRX_INFO or DRX_STATUS, X = a buffer of 256 bytes, its answer there; carry
; set: none. The page then says who the driver is (icon, name, status) over the
; settings, and has a last page, About (docs/driver-standard.md, 6). The byte
; before that routine is the panel's word to the engine: nonzero after a
; setting was put into effect, the driver is another now (or its status):
; asked again and all drawn again. The engine clears it.
PE_RUN          equ     $80
ST_ONOFF        equ     1
ST_CHOICE       equ     2
ST_SWATCH       equ     5               ; a pattern box, then choices
ST_SCALE        equ     3               ; a row of levels on the label's line:
                                        ;   count (value: the level)
ST_KEYS         equ     4               ; key boxes: count, names (values:
                                        ;   matrix indexes, one byte each)
ST_CAPTION      equ     7               ; words over the scales (of 5 levels, and
                                        ;   the index more): left (as the
                                        ;   label), right
ST_TILES        equ     6               ; a row of pattern tiles: count,
                                        ;   the GEOS pattern numbers
ST_PICTURE      equ     8               ; (0.653) a picture and its name, < > to
                                        ;   step: the file prefix (value n: the
                                        ;   prefix and the digit n; 0 none),
                                        ;   count, names. One a panel.
ST_BUTTON       equ     9               ; (2026-12-28; the control panel's, not
                                        ;   the engine's yet) a button: the
                                        ;   index is DRX_ACTION's number
ST_DROP         equ     10              ; (2026-12-30) ST_CHOICE's table, shown as
                                        ;   a drop-down list on the label's line:
                                        ;   names of 23 at most, 12 of them. One
                                        ;   a page
ST_NEXT         equ     $40             ; + kind: used from the next start
ST_IF           equ     $80             ; + kind: shown only if setting
                                        ;   (fcb index) = (fcb value)

; (2026-12-30) Settings > Sound's copy of sndCfg, for the sound devices' full parts
; (drivers/sndfull.asm; the page is apps/sndset.asm): each setting a byte
SNP_DEV         equ     0               ; the device chosen (0: found by TIGER)
SNP_SLOT        equ     1               ; the Games Master's slot (0: none)
SNP_VOICE       equ     4               ; TIGER's voice, its speed
SNP_SPEED       equ     5
SNP_LEVEL       equ     6               ; the volume's button (0: off)

; (2026-12-26) a panel is a page of Settings' window (apps/setframe.inc: the
; engine draws it), the settings from WX0+8 to WX1, WY0+18 to its foot
WX0             equ     72
WX1             equ     247
WY0             equ     32
WY1             equ     198
