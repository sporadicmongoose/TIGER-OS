; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; od [-b | -c | -x] [-v] [file ...]: the bytes in numbers: words in octal, or
; bytes in octal, characters, words in hexadecimal. Lines like the one before
; are left out: "*" (-v: all)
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
all             equ     $22
star            equ     $23
any             equ     $24
w               equ     $25
n               equ     $26
adr             equ     $27
t               equ     $2A
                org     0
                SHCMD
                stb     <argc
                ldd     #0
                std     <how            ; (how, all)
                std     <adr+1
                sta     <adr
                sta     <star
                sta     <any
                leay    2,y
                clra
o               inca
                cmpa    <argc
                bhs     go
                ldx     ,y++
                ldb     ,x+
                cmpb    #'-'
                bne     go
o1              ldb     ,x+
                beq     o
                cmpb    #'v'
                bne     o2
                stb     <all
                bra     o1
o2              cmpb    #'o'            ; (words in octal: as without it)
                beq     o1
                cmpb    #'b'
                beq     o3
                cmpb    #'c'
                beq     o3
                cmpb    #'x'
                bne     use
o3              stb     <how
                bra     o1
use             leax    s_use,pcr
                SH      SH_ERRX
go              SH      SH_ARGF
                ldb     #16             ; 16 to a line, 8 where they don't fit
                SH      SH_ISATTY
                tsta
                beq     g1
                cmpa    #64
                blo     g0
                cmpa    #72             ; (bytes take 71 columns)
                bhs     g1
                lda     <how
                cmpa    #'b'
                blo     g1
                cmpa    #'c'
                bhi     g1
g0              ldb     #8
g1              stb     <w
line            leay    buf,pcr
                clrb
                clr     buf+15,pcr
l1              SH      SH_GETCHAR
                bcs     l2
                sta     b,y
                incb
                cmpb    <w
                blo     l1
l2              stb     <n
                tstb
                beq     end
                cmpb    <w              ; a short one ends it
                blo     show
                tst     <all
                bne     show
                tst     <any
                beq     show
                leax    prev,pcr
l3              decb
                bmi     same
                lda     b,x
                cmpa    b,y
                beq     l3
                bra     show
same            tst     <star
                bne     adv
                inc     <star
                lda     #'*'
                SH      SH_PUTCHAR
                SH      SH_NL
                bra     adv
show            clr     <star
                inc     <any
                bsr     addr
                bsr     put
                SH      SH_NL
                leax    prev,pcr
                ldb     <w
l4              decb
                bmi     adv
                lda     b,y
                sta     b,x
                bra     l4
adv             ldb     <n
                clra
                addd    <adr+1
                std     <adr+1
                bcc     ad1
                inc     <adr
ad1              ldb     <n
                cmpb    <w
                bhs     line
end             bsr     addr
                SH      SH_NL
                rts
; the place: 7 octal digits (its top 3 bits left out: 2M)
addr            lda     <adr
                ldx     <adr+1
                stx     <t+1
                sta     <t
                lsl     <t+2
                rol     <t+1
                rol     <t
                lsl     <t+2
                rol     <t+1
                rol     <t
                lsl     <t+2
                rol     <t+1
                rol     <t
                ldb     #7
                bra     digs
; B octal digits from the top of t (24 bits)
digs            pshs    b
dg1             clra
                bsr     sh1
                bsr     sh1
                bsr     sh1
                adda    #'0'
                SH      SH_PUTCHAR
                dec     ,s
                bne     dg1
                puls    b,pc
sh1             lsl     <t+2
                rol     <t+1
                rol     <t
                rola
                rts
put             clrb
p1              cmpb    <n
                bhs     p_x
                lda     <how
                beq     pw
                cmpa    #'x'
                beq     ph
                cmpa    #'c'
                beq     pch
                bsr     sp              ; a byte: 3 octal digits
                lda     b,y
                bsr     oct
                bra     p1
sp              lda     #' '
                SH      SH_PUTCHAR
p_x             rts
; A in octal (3), B on
oct             incb
                pshs    b
                clr     <t              ; (9 bits at the top)
                lsra
                ror     <t
                ldb     <t
                std     <t
                ldb     #3
                bsr     digs
                puls    b,pc
pw              bsr     sp              ; a word: 6 octal digits
                bsr     word
                pshs    b
                clr     <t+2            ; (18 bits: 2 zeros first)
                lsr     <t
                ror     <t+1
                ror     <t+2
                lsr     <t
                ror     <t+1
                ror     <t+2
                ldb     #6
                bsr     digs
                puls    b
                bra     p1
; the two bytes at B into t, a 0 after the last; B on
word            lda     b,y
                sta     <t
                incb
                clr     <t+1
                cmpb    <n
                bhs     wd1
                lda     b,y
                sta     <t+1
wd1              incb
                rts
ph              bsr     sp
                bsr     word
                lda     <t
                bsr     hex
                lda     <t+1
                bsr     hex
                bra     p1
hex             pshs    a
                lsra
                lsra
                lsra
                lsra
                bsr     hx
                puls    a
                anda    #15
hx              adda    #'0'
                cmpa    #'9'
                bls     hx1
                adda    #'a'-'9'-1
hx1             SH      SH_PUTCHAR
                rts
pch             bsr     sp              ; a character: itself, \n, or octal
                lda     b,y
                leax    esc,pcr
pc1             tst     1,x
                beq     pc2
                cmpa    ,x++
                bne     pc1
                incb
                bsr     sp
                lda     #$5C
                SH      SH_PUTCHAR
                lda     -1,x
pc_c            SH      SH_PUTCHAR
                lbra    p1
pc2             cmpa    #' '
                blo     pc3
                cmpa    #$7F
                bhs     pc3
                incb
                pshs    a
                lbsr    sp
                lbsr    sp
                puls    a
                bra     pc_c
pc3             lbsr    oct
                lbra    p1
esc             fcb     0,'0,7,'a,8,'b,9,'t,10,'n,11,'v,12,'f,13,'r,0,0
s_use           fcn     "od [-b | -c | -x] [-v] [file ...]"
buf             zmb     16
prev            zmb     16
