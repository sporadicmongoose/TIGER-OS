; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; du [-s] [folder ...]: what each folder in it takes, all in it counted, in K
; (-s: only the folder itself)
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
; its variables: a0-a15 are a command's (include/shellcmd.inc)
WK_PE           equ     $20
tot             equ     $22             ; (3) sectors so far
sum_            equ     $25
argc            equ     $26
WK_LV           equ     1
                org     0
                SHCMD
                stb     <argc
                clr     <sum_
                leay    2,y
                dec     <argc
                beq     here
                ldx     ,y
                ldd     ,x
                cmpd    #$2D73          ; "-s"
                bne     o
                stb     <sum_
                leay    2,y
                dec     <argc
                bne     o
here            leax    s_dot,pcr
                bra     one
o               ldx     ,y++
                pshs    y
                bsr     one
                puls    y
                SH      SH_BACK
                dec     <argc
                bne     o
                rts
one             ldd     #0
                std     <tot+1
                sta     <tot
                bsr     wk_start
                cmpa    #FOLDER
                beq     one1
                bsr     add             ; (a file)
                bra     say
one1            lbsr    wk
                bra     say
; a thing: a folder's own sectors count with it
see             equ     *
add             ldd     <tot+1
                addd    dirEntryBuf+OFF_SIZE
                std     <tot+1
                bcc     s_x
                inc     <tot
s_x             rts
; a folder is done with
leave_          tst     <sum_
                bne     s_x
                bra     sa1
say             clra
                ldx     #0
; tot less A and X, in K, and path
sa1             pshs    a,x
                ldd     <tot+1
                subd    1,s
                std     1,s
                lda     <tot
                sbca    ,s
                sta     ,s
                ldd     1,s             ; (sectors: a quarter, up)
                addd    #3
                std     1,s
                bcc     sa2
                inc     ,s
sa2             ldb     #2
                lda     ,s
                cmpa    #4              ; (over 65535K: in M)
                blo     sa3
                ldb     #12
sa3             pshs    b
sa4             lsr     1,s
                ror     2,s
                ror     3,s
                decb
                bne     sa4
                ldd     2,s
                SH      SH_PUTN
                lda     ,s
                cmpa    #2
                beq     sa5
                lda     #'M'
                SH      SH_PUTCHAR
sa5             lda     #7
                SH      SH_TAB
                lda     #' '
                SH      SH_PUTCHAR
                leax    path,pcr
                SH      SH_PUTS
                SH      SH_NL
                leas    4,s
                rts
s_dot           fcn     "."
                include "cmds/walk.inc"
path            zmb     PLEN+1
