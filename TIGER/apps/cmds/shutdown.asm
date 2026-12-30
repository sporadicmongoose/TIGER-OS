; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; shutdown [-y]: TIGER ended, to RS-DOS, as options > shut down does; -y does
; not ask (a script, or the output in a file)
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                cmpb    #1
                beq     ask
                cmpb    #2
                bne     use
                ldx     2,y
                ldd     ,x
                orb     #$20
                cmpd    #'-*256+'y
                bne     use
                tst     2,x
                bne     use
go              jsr     DoneWithIO      ; (the drive in use: finished with)
                jmp     ToBasic
ask             SH      SH_ISATTY       ; nobody would see the question
                tsta
                beq     use
                leax    s_ask,pcr
                SH      SH_PUTS
                SH      SH_KEY
                pshs    a
                SH      SH_NL
                puls    a
                ora     #$20
                cmpa    #'y
                beq     go
                lda     #1              ; (not done: its status says so)
                SH      SH_EXIT
use             leax    s_use,pcr
                SH      SH_ERRX
s_ask           fcn     "Shut down TIGER, to RS-DOS? (y/n) "
s_use           fcn     "shutdown [-y] (-y: does not ask)"
