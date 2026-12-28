; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; cat [file ...]: the files, or the input, one after another
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                lda     #1
                SH      SH_ARGF
                clr     last,pcr
l               SH      SH_GETCHAR
                bcs     x
                cmpa    #10             ; CR LF: one new line; LF: one
                bne     l1
                ldb     last,pcr
                sta     last,pcr
                cmpb    #13
                beq     l
                lda     #13
                bra     l2
l1              sta     last,pcr
l2              SH      SH_PUTCHAR
                bra     l
x               rts
last            fcb     0
