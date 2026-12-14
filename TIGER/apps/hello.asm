; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hello.asm - TIGER's first application: the smallest app that proves the
; chain "load, run, return" (brief step 27).
;
; An OS-9 program module (coding rule 9), position-independent (rule 7),
; with an offset-based dialog table (rule 8): assembled at org 0, so every
; label is an offset from the module start, and the Kernal adds the module
; base (appBase) when it follows a pointer in the table. Code reaches its
; own data PC-relative and the Kernal through the fixed jump table.
;
; It shows a dialog box whose text strings and user routine are table
; offsets; the routine draws one more line, which only appears if the
; Kernal relocated it. OK returns to the deskTop through EnterDeskTop,
; which gives the app's pages back.
;
; Built by the Makefile: lwasm --raw, then tools/mkmod.py fills in the
; header parity and the CRC.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"

                org     0
mod_start       fdb     M_SYNC          ; module header
                fdb     mod_end         ;   size, CRC included
                fdb     mod_name        ;   name (offset)
                fcb     MT_PRGRM|ML_6809
                fcb     $81             ;   reentrant, revision 1
                fcb     0               ;   parity: tools/mkmod.py
                fdb     app_start       ;   entry (offset)
                fdb     256             ;   stack/data it needs
mod_name        fcs     "Hello"

app_start       leax    app_dlg,pcr     ; r0 = the table's address; the
                stx     <r0             ;   pointers inside it are offsets
                jsr     DoDlgBox
                jmp     EnterDeskTop    ; frees our pages, back to the deskTop

; dialog: offsets from the module start (labels at org 0)
app_dlg         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_title
                fcb     DBTXTSTR,16,34
                fdb     s_line1
                fcb     DB_USR_ROUTINE
                fdb     app_usr
                fcb     OK,2,72
                fcb     0

; the dialog's user routine: runs only if its offset was relocated
app_usr         leax    s_line2,pcr
                stx     <r0
                ldd     #32+16          ; x: the default box is at 32
                std     <r11
                lda     #32+48          ; y: 48 below the box top
                sta     <r1H
                jmp     PutString

s_title         fcb     BOLDON
                fcc     "Hello from an app"
                fcb     PLAINTEXT,0
s_line1         fcn     "Loaded as a module, anywhere."
s_line2         fcn     "Relocated routine ran."

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
