; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; cut -c list [file ...]: columns of each line; cut -f list [-d c] [-s]
; [file ...]: its fields. A list: 1,3-5,7-
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
; its variables: a0-a15 are a command's (include/shellcmd.inc)
argc            equ     $20
how             equ     $21
sup             equ     $22
sep             equ     $23
nr              equ     $24
n               equ     $25
any             equ     $26
                org     0
                SHCMD
                stb     <argc
                ldd     #0
                std     <how            ; (how, sup)
                sta     <nr
                lda     #9
                sta     <sep
                leay    2,y
                clra
o               inca
                cmpa    <argc
                lbhs    go
                ldx     ,y
                ldb     ,x
                cmpb    #'-'
                lbne    go
                leay    2,y
                ldb     1,x
                leax    2,x
                cmpb    #'s'
                bne     o1
                stb     <sup
                bra     o
o1              tst     ,x              ; its value: the rest, or the next one
                bne     o2
                inca
                cmpa    <argc
                bhs     use
                ldx     ,y++
o2              cmpb    #'d'
                bne     o3
                ldb     ,x
                stb     <sep
                bra     o
o3              cmpb    #'c'
                beq     o4
                cmpb    #'f'
                bne     use
o4              stb     <how
                pshs    a,y
                bsr     list
                puls    a,y
                bra     o
use             leax    s_use,pcr
                SH      SH_ERRX
; X = a list: pairs, from and to
list            leay    rng,pcr
                clr     <nr
li1             ldb     ,x
                cmpb    #'-'            ; (-5: from 1)
                bne     li2
                lda     #1
                bra     li3
li2             bsr     num
li3             sta     ,y+
                sta     ,y+
                ldb     ,x
                cmpb    #'-'
                bne     li5
                leax    1,x
                lda     #255            ; (5-: to the end)
                ldb     ,x
                beq     li4
                cmpb    #','
                beq     li4
                bsr     num
li4             sta     -1,y
                ldb     ,x
li5             inc     <nr
                lda     <nr
                tstb
                beq     li_x
                cmpb    #','
                bne     use
                leax    1,x
                cmpa    #MR
                blo     li1
                bra     use
li_x            rts
; X = digits -> A (1-255), X past them
num             clra
                ldb     ,x
                subb    #'0'
                cmpb    #9
                bhi     use
nu1             ldb     ,x
                subb    #'0'
                cmpb    #9
                bhi     nu2
                leax    1,x
                pshs    b
                cmpa    #25
                bhi     use
                ldb     #10
                mul
                addb    ,s+
                bcs     use
                tfr     b,a
                bra     nu1
nu2             tsta
                beq     use
                rts
go              tst     <how
                beq     use
                SH      SH_ARGF
                lda     <how
                cmpa    #'f'
                beq     fl
; -c: as they come
cl              clr     <n
c1              SH      SH_GETCHAR
                bcs     c_e
                cmpa    #13
                beq     c_n
                bsr     next
                bne     c1
                SH      SH_PUTCHAR
                bra     c1
c_n             SH      SH_NL
                bra     cl
c_e             tst     <n              ; (a last line with no end)
                beq     c_x
                SH      SH_NL
c_x             rts
; one more, n (255 at most): in the list? Z set. A kept
next            inc     <n
                bne     nx1
                dec     <n
nx1             ldb     <nr
                leay    rng,pcr
                pshs    a,b
                lda     <n
nx2             cmpa    ,y++
                blo     nx3
                cmpa    -1,y
                bls     nx_y
nx3             dec     1,s
                bne     nx2
                lda     #1
                bra     nx_x
nx_y            clra
nx_x            puls    a,b,pc          ; (PULS keeps Z)
f_l             bsr     f2
; -f: a line whole first: one with no separator is written as it is
fl              leax    buf,pcr
                clrb
                clr     <n              ; (a separator seen)
f1              SH      SH_GETCHAR
                bcs     f_e
                cmpa    #13
                beq     f_l
                cmpa    <sep
                bne     f1a
                inc     <n
f1a             cmpb    #LL
                bhs     f1
                sta     ,x+
                incb
                bra     f1
f_e             tstb
                beq     c_x
f2              clr     ,x
                tst     <n
                bne     f3
                tst     <sup
                bne     fl_n
                leax    buf,pcr
                SH      SH_PUTS
                bra     f_nl
f3              leax    buf,pcr
                clr     <n
                clr     <any
f4              bsr     next            ; a field
                bne     f6
                lda     <sep
                tst     <any
                beq     f5
                SH      SH_PUTCHAR
f5              inc     <any
f5l             lda     ,x+
                beq     f_nl
                cmpa    <sep
                beq     f4
                SH      SH_PUTCHAR
                bra     f5l
f6              lda     ,x+
                beq     f_nl
                cmpa    <sep
                beq     f4
                bra     f6
f_nl            SH      SH_NL
fl_n            rts
s_use           fcn     "cut -c list | -f list [-d char] [-s] [file ...]"
MR              equ     16
LL              equ     200
rng             zmb     2*MR
buf             zmb     LL+1
