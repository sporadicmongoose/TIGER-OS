; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; tktest.asm - "Leave Test" (2026-12-27): starts two background tasks and,
; once they have run, goes back to the deskTop with both still going: from
; the main loop, or with -DFROMTASK from inside one of them. The deskTop must
; come up, and the tasks must have ended (tools/check_tasks.py).
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     32
mod_name        fcs     "Leave Test"

app_start       leax    t1,pcr
                leay    n1,pcr
                ldb     #1
                clra
                jsr     Sched
                leax    t2,pcr
                leay    n2,pcr
                ldb     #1
                clra
                jsr     Sched
                ifndef  FROMTASK
                leax    leave,pcr
                stx     appMain
                endc
                rts
leave           lda     cnt,pcr
                cmpa    #120            ; (6 seconds)
                blo     lv_x
                jmp     EnterDeskTop
lv_x            rts

t1              inc     cnt,pcr
                ifdef   FROMTASK
                bsr     leave
                endc
                ldb     #3
                lda     #3              ; Sleep
                jsr     Sched
                bra     t1
t2              ldb     #2
                lda     #3
                jsr     Sched
                bra     t2
cnt             fcb     0
n1              fcn     "One"
n2              fcn     "Two"
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
