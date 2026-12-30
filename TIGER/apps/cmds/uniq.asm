; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; uniq [-c] [-d] [-u] [file]: of equal lines one after another, one
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
; its variables: a0-a15 are a command's (include/shellcmd.inc)
argc            equ     $20
flg             equ     $21
eof             equ     $22
cnt             equ     $23
cur             equ     $25
nxt             equ     $27
                org     0
                SHCMD
                stb     <argc
                clr     <flg
                clr     <eof
                ldx     #0
                stx     <cnt
                leay    2,y
                lda     #1
o               cmpa    <argc
                bhs     go
                ldx     ,y
                ldb     ,x+
                cmpb    #'-'
                bne     o_f
                leay    2,y
                inca
o1              ldb     ,x+
                beq     o
                pshs    a
                lda     #1
                cmpb    #'c'
                beq     o2
                lsla
                cmpb    #'d'
                beq     o2
                lsla
                cmpb    #'u'
                bne     use
o2              ora     <flg
                sta     <flg
                puls    a
                bra     o1
use             leax    s_use,pcr
                SH      SH_ERRX
o_f             ora     #$80            ; (that file only)
go              SH      SH_ARGF
                leax    b1,pcr
                stx     <cur
                leax    b2,pcr
                stx     <nxt
l               bsr     read
                bcs     last
                ldd     <cnt
                beq     take            ; (the first)
                ldx     <cur
                ldy     <nxt
c               lda     ,x+
                cmpa    ,y+
                bne     c_d
                tsta
                bne     c
                ldx     <cnt
                leax    1,x
                stx     <cnt
                bra     l
c_d             bsr     out
take            ldx     <cur
                ldy     <nxt
                sty     <cur
                stx     <nxt
                ldd     #1
                std     <cnt
                bra     l
last            ldd     <cnt
                beq     x
; the line held, if it is one that is asked for
out             ldd     <cnt
                cmpd    #1
                beq     out_1
                lda     <flg            ; more than one: not with -u
                anda    #4
                bne     x
                bra     out_2
out_1           lda     <flg            ; only one: not with -d
                anda    #2
                bne     x
out_2           lda     <flg
                lsra
                bcc     out_3
                ldd     <cnt            ; the count, to the right of 4 places
                ldx     #1000
                bsr     pad
                ldx     #100
                bsr     pad
                ldx     #10
                bsr     pad
                SH      SH_PUTN
                lda     #' '
                SH      SH_PUTCHAR
out_3           ldx     <cur
                SH      SH_PUTS
                SH      SH_NL
x               rts
pad             pshs    d,x
                cmpd    2,s
                bhs     pad_x
                lda     #' '
                SH      SH_PUTCHAR
pad_x           puls    d,x,pc
; the next line into nxt; carry set: there is none
read            ldy     <nxt
                clrb
                tst     <eof
                bne     r_no
r_l             SH      SH_GETCHAR
                bcs     r_e
                cmpa    #13
                beq     r_x
                cmpa    #10
                beq     r_l
                cmpb    #LL             ; (a longer line: its first 200)
                bhs     r_l
                sta     b,y
                incb
                bra     r_l
r_e             inc     <eof
                tstb
                beq     r_no
r_x             clr     b,y
                andcc   #~1
                rts
r_no            orcc    #1
                rts
s_use           fcn     "uniq [-c] [-d] [-u] [file]"
LL              equ     200
b1              zmb     LL+1
b2              zmb     LL+1
