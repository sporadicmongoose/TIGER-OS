; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; errtest.asm - Error Test (0.745, the test disk only): ErrorBox with a
; GEOS code, a TIGER code, a program's own and an unknown one, then
; ErrorText's line in a box.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "Error Test"

app_start       ldx     #DEV_NOT_FOUND
                leay    s_fd1,pcr
                jsr     ErrorBox
                ldx     #NO_MEMORY
                leay    s_np,pcr
                jsr     ErrorBox
                ldx     #$85            ; a program's own
                ldy     #0
                jsr     ErrorBox
                ldx     #$37            ; none
                ldy     #0
                jsr     ErrorBox
                ldx     #NO_BLOCKS
                leau    buf,pcr
                jsr     ErrorText
                leax    buf,pcr
                stx     <r5
                leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

dlg             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,24
                fdb     s_et
                fcb     DBVARSTR,8,40,r5
                fcb     OK,2,72
                fcb     0
s_fd1           fcn     "FD1:"
s_np            fcn     "Notepad"
s_et            fcn     "ErrorText 1:"
buf             zmb     80
                fcb     0,0,0
mod_end         equ     *
