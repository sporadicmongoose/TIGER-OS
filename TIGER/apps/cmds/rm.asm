; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; rm file ...: files deleted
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
                SH      SH_STAT
                bcs     no
                cmpa    #FOLDER
                beq     use
                stx     <r0
                pshs    y,u
                jsr     DeleteFile
                puls    y,u
                SH      SH_CHK
                SH      SH_BACK
                dec     n,pcr
                bne     l
                rts
no              ldx     #FILE_NOT_FOUND
                SH      SH_PERROR
use             leax    s_use,pcr
                SH      SH_ERRX
s_use           fcn     "rm file ... (folders: rmdir)"
n               fcb     0
