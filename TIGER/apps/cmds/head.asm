; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; head [-n lines] [file ...]: the first lines (10)
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                stb     argc,pcr
                bsr     opt
                SH      SH_ARGF
l               ldd     num,pcr
                beq     x
                SH      SH_GETCHAR
                bcs     x
                SH      SH_PUTCHAR
                cmpa    #13
                bne     l
                ldd     num,pcr
                subd    #1
                std     num,pcr
                bra     l
x               rts
s_use           fcn     "head [-n lines] [file ...]"

; the option -N (N lines) at Y+2, A = the first file's number: num
opt             ldd     #10
                std     num,pcr
                lda     #1
                cmpb    #0
                pshs    a
                ldb     argc,pcr
                cmpb    #2
                blo     op_x
                ldx     2,y
                ldb     ,x+
                cmpb    #'-'
                bne     op_x
                inc     ,s
                ldb     ,x
                cmpb    #'n'            ; -n N, or -N
                bne     op_n
                leax    1,x
                tst     ,x
                bne     op_n
                ldb     argc,pcr
                cmpb    #3
                blo     op_bad
                ldx     4,y
                inc     ,s
op_n            ldd     #0
                std     num,pcr
op_l            ldb     ,x+
                beq     op_x
                subb    #'0'
                blo     op_bad
                cmpb    #9
                bhi     op_bad
                pshs    b
                ldd     num,pcr         ; x 10
                lslb
                rola
                pshs    d
                lslb
                rola
                lslb
                rola
                addd    ,s++
                addb    ,s+
                adca    #0
                std     num,pcr
                bra     op_l
op_x            puls    a,pc
op_bad          leax    s_use,pcr
                SH      SH_ERRX
num             fdb     0
argc            fcb     0
