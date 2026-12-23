; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; matest.asm - "Math Test" (2026-12-23): the Math Library through MACall,
; as a program calls it: the square root of 2, and 355 / 113, as text in a
; box. On the test disk only.
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "mathlib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     0
mod_name        fcs     "Math Test"

app_start       ldd     #2              ; the square root of 2
                leax    n1,pcr
                MA      MA_FROMW
                lbcs    fail
                leax    n1,pcr
                MA      MA_SQR
                lbcs    fail
                leax    n1,pcr
                leay    t1,pcr
                MA      MA_TOTXT
                lbcs    fail
                ldd     #355            ; 355 / 113
                leax    n1,pcr
                MA      MA_FROMW
                ldd     #113
                leax    n2,pcr
                MA      MA_FROMW
                leax    n1,pcr
                leay    n2,pcr
                MA      MA_DIV
                lbcs    fail
                leax    n1,pcr
                leay    t2,pcr
                MA      MA_TOTXT
                lbcs    fail
                leax    t1,pcr
                stx     <a2
                leax    t2,pcr
                stx     <a3
                leax    box,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop
fail            ldy     #0
                jsr     ErrorBox
                jmp     EnterDeskTop

box             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,16
                fdb     s_t
                fcb     DBVARSTR,16,32
                fcb     a2
                fcb     DBVARSTR,16,48
                fcb     a3
                fcb     OK,16,70
                fcb     0
s_t             fcn     "The Math Library:"
n1              zmb     MA_LEN
n2              zmb     MA_LEN
t1              zmb     16
t2              zmb     16

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
