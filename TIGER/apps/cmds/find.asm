; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; find [folder] [-name PATTERN] [-type f|d]: all in it, or what fits
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
; its variables: a0-a15 are a command's (include/shellcmd.inc)
WK_PE           equ     $20
pat             equ     $22
kind            equ     $24
argc            equ     $25
                org     0
                SHCMD
                stb     <argc
                ldd     #0
                std     <pat
                sta     <kind
                leax    s_dot,pcr       ; (no folder named: this one)
                leay    2,y
                pshs    x
o               dec     <argc
                beq     go
                ldx     ,y++
                ldd     ,x
                cmpa    #'-'
                beq     o1
                stx     ,s
                bra     o
o1              dec     <argc
                beq     use
                ldx     ,y++
                cmpb    #'n'
                bne     o2
                stx     <pat
                bra     o
o2              cmpb    #'t'
                bne     use
                lda     ,x
                sta     <kind
                cmpa    #'d'
                beq     o
                cmpa    #'f'
                beq     o
use             leax    s_use,pcr
                SH      SH_ERRX
go              puls    x
                lbsr    wk_start
                pshs    a
                leax    path,pcr        ; its own name: after the last /
                tfr     x,y
g1              ldb     ,y+
                beq     g2
                cmpb    #'/'
                bne     g1
                tst     ,y
                beq     g1
                tfr     y,x
                bra     g1
g2              bsr     see
                puls    a
                cmpa    #FOLDER
                lbeq    wk
                rts
; X = a name, A = its type: written, if it fits
see             ldb     <kind
                beq     s1
                cmpa    #FOLDER
                beq     s0
                cmpb    #'d'
                beq     s_n
                bra     s1
s0              cmpb    #'f'
                beq     s_n
s1              ldy     <pat
                beq     s2
                bsr     fit
                bne     s_n
s2              leax    path,pcr
                SH      SH_PUTS
                SH      SH_NL
s_n             rts
; X = a name, Y = a pattern (*, ?): Z set: it fits. Capitals as small letters
fit             lda     ,y+
                beq     ft_e
                cmpa    #'*'
                beq     ft_s
                ldb     ,x+
                beq     ft_n
                cmpa    #'?'
                beq     fit
                bsr     low
                exg     a,b
                bsr     low
                pshs    b
                cmpa    ,s+
                beq     fit
                rts
ft_s            pshs    x,y             ; (as much of it as fits the rest)
                bsr     fit
                puls    x,y
                beq     ft_x
                tst     ,x+
                bne     ft_s
ft_n            andcc   #~4
                rts
ft_e            tst     ,x
ft_x            rts
low             cmpa    #'A'
                blo     lo_x
                cmpa    #'Z'
                bhi     lo_x
                ora     #$20
lo_x            rts
s_dot           fcn     "."
s_use           fcn     "find [folder] [-name pattern] [-type f|d]"
                include "cmds/walk.inc"
path            zmb     PLEN+1
