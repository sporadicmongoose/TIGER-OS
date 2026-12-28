; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; tail [-n lines] [file ...]: the last lines (10): read twice, the lines counted first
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
                sta     fa,pcr
                SH      SH_ARGF
                ldx     #0
c               SH      SH_GETCHAR
                bcs     c_e
                sta     last,pcr
                cmpa    #13
                bne     c
                leax    1,x
                bra     c
c_e             lda     last,pcr        ; (a last line with no CR)
                cmpa    #13
                beq     c_1
                leax    1,x
c_1             tfr     x,d
                subd    num,pcr
                bhs     c_2
                ldd     #0
c_2             tfr     d,x             ; so many to pass over
                lda     fa,pcr
                SH      SH_ARGF
s               cmpx    #0
                beq     p
                SH      SH_GETCHAR
                bcs     x
                cmpa    #13
                bne     s
                leax    -1,x
                bra     s
p               SH      SH_GETCHAR
                bcs     x
                SH      SH_PUTCHAR
                bra     p
x               rts
s_use           fcn     "tail [-n lines] [file ...]"
fa              fcb     0
last            fcb     13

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
