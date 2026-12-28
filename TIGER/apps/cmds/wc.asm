; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; wc [file ...]: lines, words, characters
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                ldd     #0
                std     nl,pcr
                std     nw,pcr
                std     nc,pcr
                sta     inw,pcr
                lda     #1
                SH      SH_ARGF
l               SH      SH_GETCHAR
                bcs     x
                ldx     nc,pcr
                leax    1,x
                stx     nc,pcr
                cmpa    #13
                bne     l1
                ldx     nl,pcr
                leax    1,x
                stx     nl,pcr
l1              cmpa    #' '
                bhi     l2
                clr     inw,pcr
                bra     l
l2              tst     inw,pcr
                bne     l
                inc     inw,pcr
                ldx     nw,pcr
                leax    1,x
                stx     nw,pcr
                bra     l
x               ldd     nl,pcr
                SH      SH_PUTN
                lda     #7
                SH      SH_TAB
                ldd     nw,pcr
                SH      SH_PUTN
                lda     #14
                SH      SH_TAB
                ldd     nc,pcr
                SH      SH_PUTN
                SH      SH_NL
                rts
nl              fdb     0
nw              fdb     0
nc              fdb     0
inw             fcb     0
