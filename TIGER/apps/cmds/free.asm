; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; free: the memory, in K
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                pshs    u
                jsr     VMInfo          ; r0 the pool's free pages, r1 all,
                ldd     <r0             ;   r2 extended memory's 8K blocks,
                ldx     <r1             ;   r3 those free
                ldy     <r2
                ldu     <r3
                std     pf,pcr
                stx     pt,pcr
                sty     et,pcr
                stu     ef,pcr
                puls    u
                leax    s_1,pcr
                SH      SH_PUTS
                ldd     pt,pcr
                bsr     q
                ldd     pf,pcr
                bsr     q2
                leax    s_2,pcr
                SH      SH_PUTS
                ldd     et,pcr
                bsr     e
                ldd     ef,pcr
                bsr     e2
                rts
q               lsra
                rorb
                lsra
                rorb
                bra     p1
q2              lsra
                rorb
                lsra
                rorb
                bra     p2
e               bsr     x8
p1              pshs    d
                lda     #10
                SH      SH_TAB
                puls    d
                SH      SH_PUTN
                rts
e2              bsr     x8
p2              pshs    d
                lda     #18
                SH      SH_TAB
                puls    d
                SH      SH_PUTN
                SH      SH_NL
                rts
x8              lslb
                rola
                lslb
                rola
                lslb
                rola
                rts
s_1             fcc     "          Size K  Free K"
                fcb     13
                fcn     "64K"
s_2             fcn     "24-bit"
pf              fdb     0
pt              fdb     0
ef              fdb     0
et              fdb     0
