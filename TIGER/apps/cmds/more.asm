; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; more [file ...]: a window at a time: a key goes on, q ends it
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
                SH      SH_ISATTY
                sta     tty,pcr
                clr     n,pcr
                clr     c,pcr
l               SH      SH_GETCHAR
                bcs     x
                cmpa    #10
                beq     l
                SH      SH_PUTCHAR
                tst     tty,pcr
                beq     l
                cmpa    #13
                beq     nl
                inc     c,pcr
                lda     c,pcr
                cmpa    tty,pcr
                blo     l
nl              clr     c,pcr
                inc     n,pcr
                lda     n,pcr
                cmpa    #17
                blo     l
                leax    s_m,pcr
                SH      SH_PUTS
                SH      SH_KEY
                pshs    a
                SH      SH_NL
                puls    a
                clr     n,pcr
                ora     #$20
                cmpa    #'q'
                bne     l
x               rts
s_m             fcn     "-- more --"
tty             fcb     0
n               fcb     0
c               fcb     0
