; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; mathlib.inc - calling TIGER's Math Library (apps/mathlib.asm; 2026-12-22):
; one set of calls, done the fastest way the machine has.
;
;   MA  MA_MUL      (the macro: JSR MACall / FCB n)
;
; - Carry clear: done. Every register is kept but those a call answers in.
; - Carry set: it failed, X = the code (MATH_OVF, MATH_DIV0, MATH_TEXT,
;   INV_PARAM, or NOT_AVAILABLE for a call not there yet), and the numbers
;   are as they were.
; - r0-r15 and a0-a9 are kept, but for the calls that answer in r0 and r1.
; - A number (or text, or list) X or Y points at must not be in a0-a9, nor
;   in $2000-$3FFF on a machine with more than 64K: libraries run there.
; - (*): not there yet.
;----------------------------------------------------------------------
MA              macro
                jsr     MACall
                fcb     \1
                endm

; (*) Whole numbers. "Long" is 4 bytes, high byte first
MA_UMUL         equ     0               ; X * Y -> r0 (high word), r1 (low)
MA_SMUL         equ     3               ;   the same, signed
MA_UDIV         equ     6               ; r0:r1 / X -> r0:r1, the rest in Y
MA_SDIV         equ     9               ;   signed (the rest has r0:r1's sign)
MA_USQRT        equ     12              ; r0:r1 -> X = the root, rounded down

; (*) For graphics: an angle is a byte, 256 to a full turn, 0 to the right,
; 64 straight down. A fraction is 2 bytes, $4000 = 1
MA_SINCOS       equ     15              ; A = the angle -> X the sine, Y the
                                        ;   cosine, as fractions
MA_ANGLE        equ     18              ; X = dx, Y = dy (signed) -> A the angle
MA_DIST         equ     21              ; X = dx, Y = dy -> X = the distance
MA_SCALE        equ     24              ; X * Y / $4000 -> X (signed, rounded)

; Real numbers: 5 bytes, Microsoft BASIC's form, about 9 digits. X = the
; first and the answer's place, Y = the second
MA_LEN          equ     5
MA_ADD          equ     30              ; X's = X's + Y's
MA_SUB          equ     33
MA_MUL          equ     36
MA_DIV          equ     39
MA_CMP          equ     42              ; A = $FF, 0, 1: X's less, equal, more
MA_INT          equ     45              ; X's = the whole number not above it
MA_SQR          equ     48
MA_LOG          equ     51              ; natural
MA_EXP          equ     54
MA_SIN          equ     57              ; radians
MA_COS          equ     60
MA_TAN          equ     63
MA_ATN          equ     66
MA_POW          equ     69              ; X's = X's to the power Y's

; To and from real numbers
MA_FROMW        equ     72              ; D (signed) -> the number at X
MA_TOW          equ     75              ; the number at X -> D, toward 0
MA_FROMTXT      equ     78              ; the text at Y -> X's; Y past it
MA_TOTXT        equ     81              ; X's -> the text at Y (16 bytes)

; Whole lists in one call ((*) but MA_POLY)
MA_POLY         equ     84              ; X's = a polynomial of it; Y = a count
                                        ;   byte, then the numbers, highest first
MA_SUM          equ     87              ; X = the answer, Y = numbers, D = how
                                        ;   many: their sum
MA_DOT          equ     90              ; X = an ML_ record: the sum of products
MA_TURN         equ     93              ; X = an ML_ record: points (2 words each)
                                        ;   turned and scaled

; A list's record
ML_COUNT        equ     0               ; (2) how many
ML_FROM         equ     2               ; (2) the first list
ML_WITH         equ     4               ; (2) MA_DOT: the second; MA_TURN: 4
                                        ;   fractions, a b c d: x = ax+by, y = cx+dy
ML_TO           equ     6               ; (2) where the answer goes
ML_SIZE         equ     8

; What is doing the work
MA_WHO          equ     96              ; X = 16 bytes for the engine's name (0:
                                        ;   not wanted) -> A = MAE_ bits (0: 6809)
MAE_6309        equ     $01
MAE_COPRO       equ     $02
