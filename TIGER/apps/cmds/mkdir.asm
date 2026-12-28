; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; mkdir name ...: folders made
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                stb     n,pcr
                leay    2,y
                dec     n,pcr
                beq     use
l               ldx     ,y++
                SH      SH_AT
                tst     ,x
                beq     use
                stx     <r0
                pshs    y,u
                jsr     MakeDir
                puls    y,u
                SH      SH_CHK
                SH      SH_BACK
                dec     n,pcr
                bne     l
                rts
use             leax    s_use,pcr
                SH      SH_ERRX
s_use           fcn     "mkdir name ..."
n               fcb     0
