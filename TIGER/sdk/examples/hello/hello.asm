; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: CC0-1.0
;----------------------------------------------------------------------
; hello.asm - the smallest TIGER program: a dialog box, then back to the
; deskTop. Copy this folder to start a program of your own.
;----------------------------------------------------------------------
                include "tiger.inc"

                org     0               ; labels are offsets from the start
mod_start       fdb     M_SYNC
                fdb     mod_end         ; size
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81             ; reentrant, revision 1
                fcb     0               ; parity (tools/mkmod.py)
                fdb     start
                fdb     0               ; data memory after the module
mod_name        fcs     "Hello"

start           leax    box,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

box             fcb     DEF_DB_POS|1    ; the usual place, with a shadow
                fcb     DBTXTSTR,16,24
                fdb     s_hello         ; tables hold offsets: the Kernal
                fcb     DBTXTSTR,16,40  ;   adds the program's address
                fdb     s_line
                fcb     OK,2,72
                fcb     0

s_hello         fcb     BOLDON
                fcc     "Hello from TIGER"
                fcb     PLAINTEXT,0
s_line          fcn     "Made with the TIGER SDK."

                fcb     0,0,0           ; CRC (tools/mkmod.py)
mod_end         equ     *
