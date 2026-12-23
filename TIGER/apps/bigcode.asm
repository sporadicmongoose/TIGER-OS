; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; bigcode.asm - "Big Code": a program with more code than the CPU's map
; (2026-12-22). "Big Code Data" (tools/mkbigcode.py) holds ten segments,
; 80,000 bytes, in extended memory; they run by the far calls (SWI3,
; docs/virtual-memory.md), each calling the next, so the returns bring back
; segments that were pushed out. Each adds its own bytes to a sum.
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

                include "bigcode.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "Big Code"

app_start       leax    s_file,pcr
                stx     <r0
                ldd     #0
                std     <r1             ; (the records' lengths: not wanted)
                jsr     VMLoadVLIR
                bcs     e_load
                sta     h,pcr
                cmpb    #BIG_N
                bne     e_load
                lda     vmCode
                sta     old,pcr
                lda     h,pcr
                sta     vmCode
                clra                    ; segments run, and their sum
                ldy     #0
                andcc   #$FE
                swi3                    ; segment 0, offset 0
                fcb     0
                fdb     0
                pshs    cc,a,y
                lda     old,pcr
                sta     vmCode
                lda     h,pcr
                jsr     VMFree
                puls    cc,a,y
                bcs     e_call
                cmpa    #BIG_N
                bne     e_sum
                cmpy    #BIG_SUM
                bne     e_sum
                leax    s_ok,pcr
                bra     show
e_load          leax    s_load,pcr
                bra     show
e_call          leax    s_call,pcr
                bra     show
e_sum           leax    s_sum,pcr
show            stx     <a3
                leax    s_title,pcr
                stx     <a2
                leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

dlg             fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,20
                fcb     a2
                fcb     DBVARSTR,16,36
                fcb     a3
                fcb     OK,16,70
                fcb     0
s_file          fcn     "Big Code Data"
s_title         fcn     "80,000 bytes of code:"
s_ok            fcn     "all ten parts ran right."
s_load          fcn     "It could not be loaded."
s_call          fcn     "A far call failed."
s_sum           fcn     "The sum came out wrong!"
h               fcb     0
old             fcb     0

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
