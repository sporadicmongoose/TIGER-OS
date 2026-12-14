; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; sprites.inc - calling the Sprites module (apps/sprites.asm; 0.541).
; A program keeps one record per sprite (SP_SIZE bytes, zeroed before the
; first call) and calls, U = the record:
;     JSR UICall / FCB SP_DRAW     X = x, A = y, Y = the frame
;     JSR UICall / FCB SP_ERASE
; (the SPR macro: SPR rec,n). The record's first bytes may be read: where
; the sprite was drawn and whether it is showing.
;----------------------------------------------------------------------
SP_DRAW         equ     $C0             ; (UICall: $C0 and up, the Sprites
SP_ERASE        equ     $C3             ;   module's routines)

SP_OX           equ     0               ; where it was drawn (x, word)
SP_OY           equ     2               ;   (y)
SP_DRAWN        equ     5               ; nonzero: showing
SP_KEEP         equ     8               ; (the part a call copies)
SP_FMT          equ     8               ; its frames' format: 0 (the CoCo 2's)
SP_SAVE         equ     9               ; what it covers (5 x 32)
SP_NBACK        equ     SP_SAVE+160     ; (working: the new place's
SP_NBUF         equ     SP_NBACK+160    ;   background, the picture)
SP_SIZE         equ     SP_NBUF+160

SPR             macro                   ; SPR record,routine
                leau    \1,pcr
                jsr     UICall
                fcb     \2
                endm
