; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; date: the date and the time
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                lda     year
                ldx     #2000
                cmpa    #80
                blo     y
                ldx     #1900
y               tfr     x,d
                addb    year
                adca    #0
                SH      SH_PUTN
                lda     #'-'
                ldb     month
                bsr     two
                ldb     day
                bsr     two
                lda     #' '
                ldb     hour
                bsr     two
                lda     #':'
                ldb     minutes
                bsr     two
                SH      SH_NL
                rts
two             pshs    a,b
                SH      SH_PUTCHAR
                ldb     1,s
                lda     #'0'-1
w_l             inca
                subb    #10
                bhs     w_l
                addb    #10+'0'
                SH      SH_PUTCHAR
                tfr     b,a
                SH      SH_PUTCHAR
                puls    a,b,pc
