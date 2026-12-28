; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; uname [-a]: the system's name; its version and the machine
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                include "version.inc"
                org     0
                SHCMD
                pshs    b
                leax    s_t,pcr
                SH      SH_PUTS
                puls    b
                cmpb    #2
                blo     x
                leax    s_v,pcr
                SH      SH_PUTS
                leax    s_2,pcr
                lda     mmuKind
                cmpa    #2
                bne     m
                leax    s_3,pcr
m               SH      SH_PUTS
x               SH      SH_NL
                rts
s_t             fcn     "TIGER"
s_v             fcc     " "
                VER_TIGER
                fcb     0
s_2             fcn     " Color Computer 2"
s_3             fcn     " Color Computer 3"
