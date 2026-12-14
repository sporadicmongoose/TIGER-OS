; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; fontlib.inc - calling TIGER's Font Library (apps/fontlib.asm; 0.596, the
; user, 2026-11-12: the fonts are every program's, so their manager is a
; library of the system's, not a part of TigerWRITE). It answers to the
; Kernal: loaded the first time a program calls it, its memory the pool's,
; let go - with the fonts it holds - at EnterDeskTop (tk_unload).
;
;   FONT FN_USE        (the macro: JSR IOCall / FCB $80+n)
;
; A font is named as GEOS names it: an ID word, the font's number x 64 +
; its point size (Roma 18: 11 x 64 + 18). The fonts are the GEOS font
; files in System, or System/Fonts, on the current drive. The calls:
;
;   FN_USE   D = a font's ID word: that font made the current one (as
;            LoadCharSet does). The library reads it from its file the
;            first time and keeps it, with the others asked for, in pool
;            pages (FN_PMAX at most, what the pool can spare less FN_KEEP;
;            none if under FN_PMIN); the one unused longest goes when
;            another needs its room. Carry set: it cannot be had (no such
;            font or size on the disk, or no room) - the system font is
;            the current one then. NOTE: reading a font opens its record
;            file, and only one is open at a time: a record file the
;            program had open is closed (f_vlir_open tells).
;   FN_DROP  the fonts held given back to the pool (before a program
;            needs the room); the system font made current. Asked again,
;            they are read again.
;   FN_FIND  r0 = a font's name (its file's, zero-terminated): D = its
;            ID word for size 0 (add the point size). Carry set: none.
;   FN_LIST  the fonts on the disk: A = how many (FN_F at most); X = the
;            program's room for their names (FN_F x 17 bytes), U = for their
;            ID words (size 0; FN_F x 2 bytes): copied there (0.600: the
;            library may run from the window, out of the program's sight)
;   FN_SIZES D = a font's ID word (any size), X = 16 bytes of the
;            program's: the point sizes its file holds, a byte each, a 0
;            after the last; A = how many. Carry set: no such font. (Its
;            header is read: fileHeader and dirEntryBuf are used, and a
;            record file the program had open is closed, as by FN_USE.)
;
; A call that reads the disk (FN_USE the first time for a font, FN_LIST
; and FN_FIND the first time, FN_SIZES always) does not keep r0-r15, as
; the Kernal's file calls do not.
;
; If the library cannot be loaded, a call returns with the carry set and
; X = the error. fn_buf, fn_pg (the Kernal's; aksyms.inc): the pages held
; (0: none) and how many - a program that only wants them gone should
; look there first and not load the library to drop nothing.
;----------------------------------------------------------------------
FN_USE          equ     $80
FN_DROP         equ     $83
FN_FIND         equ     $86
FN_LIST         equ     $89
FN_SIZES        equ     $8C
FN_HAVE         equ     $8F             ; (0.634) D = a font: carry clear if held

FN_N            equ     8               ; fonts held at once
FN_F            equ     8               ; font files known
FN_PMAX         equ     16              ; the fonts' pages: at most,
FN_PMIN         equ     6               ;   at least,
FN_KEEP         equ     3               ;   left free in the pool

FONT            macro
                jsr     IOCall
                fcb     \1
                endm
