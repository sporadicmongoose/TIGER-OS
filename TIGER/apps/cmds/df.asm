; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; df [drive]: its size and room, in K
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                cmpb    #2              ; (another drive: into it)
                blo     here
                ldx     2,y
                SH      SH_CHDIR
here
                pshs    u
                ldx     #dirEntryBuf
                stx     <r5
                jsr     CalcBlksFree
                puls    u
                ldx     <r3
                ldd     <r4
                stx     t,pcr
                std     f,pcr
                leax    s_1,pcr
                SH      SH_PUTS
                ldd     t,pcr
                bsr     k
                SH      SH_PUTN
                lda     #8
                SH      SH_TAB
                ldd     t,pcr
                subd    f,pcr
                bsr     k
                SH      SH_PUTN
                lda     #16
                SH      SH_TAB
                ldd     f,pcr
                bsr     k
                SH      SH_PUTN
                SH      SH_NL
                rts
k               lsra
                rorb
                lsra
                rorb
                rts
t               fdb     0
f               fdb     0
s_1             fcc     "Size K  Used K  Free K"
                fcb     13,0
