; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: CC0-1.0
;----------------------------------------------------------------------
; today.asm - a desk accessory: it opens over any program and gives the
; screen back when it closes. The one difference from an application is
; its end: RstrAppl, not EnterDeskTop.
;----------------------------------------------------------------------
                include "tiger.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     start
                fdb     0
mod_name        fcs     "Today"

                fcc     "TW"            ; just before the entry: this accessory
                fcb     191,191         ;   draws only in dialog boxes, so TIGER
                fdb     0,7             ;   keeps no copy of the whole screen
start           leax    box,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     RstrAppl

box             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_today
                fcb     DB_USR_ROUTINE  ; the date, drawn by us
                fdb     draw_date
                fcb     OK,2,72
                fcb     0

draw_date       ldd     #DEF_DB_LEFT+16
                std     <r11
                lda     #DEF_DB_TOP+42
                sta     <r1H
                lda     month
                bsr     number
                lda     #'/'
                jsr     PutChar
                lda     day
                bsr     number
                lda     #'/'
                jsr     PutChar
                ldb     year            ; since 2000
                clra
                addd    #2000
                bra     num16
number          tfr     a,b
                clra
num16           std     <r0
                lda     #SET_LEFTJUST|SET_SUPRESS
                jmp     PutDecimal

s_today         fcb     BOLDON
                fcc     "Today"
                fcb     PLAINTEXT,0

                fcb     0,0,0
mod_end         equ     *
