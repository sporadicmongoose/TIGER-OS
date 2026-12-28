; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; touch file ...: made empty, if it is not there
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                cmpb    #2
                bne     use
                ldx     2,y
                SH      SH_AT
                SH      SH_STAT
                bcc     x
                SH      SH_BACK
                ldx     2,y
                SH      SH_CREAT
x               rts
use             leax    s_use,pcr
                SH      SH_ERRX
s_use           fcn     "touch file"
