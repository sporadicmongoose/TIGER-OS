; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; ttyld.inc - one terminal's line discipline (apps/ttyld.asm): its record.
; Needs tty.inc first. (2026-12-29)
;----------------------------------------------------------------------
TL_TIO          equ     0               ; (TIO_SIZE) the termios record
TL_ECHOV        equ     TIO_SIZE        ; (2) where bytes to the device go: A =
                                        ;   the byte, U the record; keeps all
TL_RD           equ     TIO_SIZE+2      ; the ring: next to read,
TL_WR           equ     TL_RD+1         ;   next free,
TL_LS           equ     TL_RD+2         ;   the open line's start (ICANON)
TL_NL           equ     TL_RD+3         ; lines finished and not read
TL_FLAGS        equ     TL_RD+4         ; TLF_
TL_COL          equ     TL_RD+5         ; the device's column
TL_LCOL         equ     TL_RD+6         ;   and where the open line began
TL_LEN          equ     TL_RD+7         ; (TL_LINES) the finished lines' lengths
TL_LINES        equ     8
TL_RING         equ     TL_LEN+TL_LINES ; (256)
TL_SIZE         equ     TL_RING+256
TL_MAX          equ     255             ; the most bytes held

TLF_STOP        equ     $01             ; output stopped (VSTOP)
TLF_LNEXT       equ     $02             ; the next byte is taken as it is
TLF_CR          equ     $04             ; ONEWLINE: a CR just went out

TL_VOFF         equ     $FF             ; a c_cc with no key
