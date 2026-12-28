; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; mv from to: a new name, or into another folder of the drive
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                sty     argv,pcr
                cmpb    #3
                bne     use
                ldx     4,y             ; a folder?
                SH      SH_AT
                tst     ,x
                beq     dir
                SH      SH_STAT
                bcs     name
                cmpa    #FOLDER
                bne     name
                SH      SH_CHDIR
dir             lda     curDrive
                pshs    a
                pshs    u
                jsr     GetCurDir
                puls    u
                std     to,pcr
                SH      SH_BACK
                ldy     argv,pcr
                ldx     2,y
                SH      SH_AT
                puls    a
                cmpa    curDrive
                bne     drv
                stx     <r6
                ldd     to,pcr
                pshs    u
                jsr     MoveFile
                puls    u
                SH      SH_CHK
                rts
name            SH      SH_BACK
                ldy     argv,pcr
                ldx     4,y
n_l             lda     ,x+             ; (a new name only)
                beq     n_ok
                cmpa    #'/'
                beq     use
                cmpa    #':'
                bne     n_l
use             leax    s_use,pcr
                SH      SH_ERRX
drv             leax    s_drv,pcr
                SH      SH_ERRX
n_ok            ldx     2,y
                SH      SH_AT
                stx     <r6
                ldx     4,y
                stx     <r0
                pshs    u
                jsr     RenameFile
                puls    u
                SH      SH_CHK
                rts
s_use           fcn     "mv from to (a new name, or a folder)"
s_drv           fcn     "not to another drive: cp, then rm"
argv            fdb     0
to              fdb     0
