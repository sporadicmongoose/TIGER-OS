; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; tr [-d] [-s] set1 [set2]: characters put in others' place, taken out, or
; one kept of many. Reads a pipe or <. \n is the end of a line
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
; its variables: a0-a15 are a command's (include/shellcmd.inc)
argc            equ     $20
av              equ     $21
fd              equ     $23
fs              equ     $24
was             equ     $25
lst             equ     $26
i_1             equ     $27
i_2             equ     $2B
                org     0
                SHCMD
                stb     <argc
                sty     <av
                ldd     #0
                std     <fd             ; (fd, fs)
                leax    map,pcr         ; each character itself
                clra
i1              sta     ,x+
                inca
                bne     i1
                ldb     #64             ; no marks
i2              clr     ,x+
                decb
                bne     i2
                leay    2,y
                lda     #1
o               cmpa    <argc
                bhs     use
                ldx     ,y++
                inca
                ldb     ,x
                cmpb    #'-'
                bne     set
                tst     1,x             ; ("-" alone is a set)
                beq     set
                leax    1,x
o1              ldb     ,x+
                beq     o
                cmpb    #'d'
                bne     o2
                inc     <fd
                bra     o1
o2              cmpb    #'s'
                bne     use
                inc     <fs
                bra     o1
use             leax    s_use,pcr
                SH      SH_ERRX
set             stx     <i_1
                ldx     #$FF00          ; (no range going on)
                stx     <i_1+2
                stx     <i_2+2
                ldx     #0
                cmpa    <argc
                bhs     s1
                ldx     ,y
                inca
                cmpa    <argc
                blo     use
s1              stx     <i_2
                bne     s2
                lda     <fd             ; one set: -d or -s
                ora     <fs
                beq     use
s2              tst     <fd
                beq     s3
                ldy     #i_1            ; -d: set1's marked to go
                leax    del,pcr
                lbsr    mark
                bra     s5
s3              ldx     <i_2
                beq     s5
                tst     ,x
                beq     use
s4              ldy     #i_1            ; set1's in set2's place, one by one;
                lbsr    nx              ;   set2's last for those left over
                bcs     s5
                pshs    a
                ldy     #i_2
                lbsr    nx
                bcs     s4a
                sta     <lst
s4a             puls    a
                leax    map,pcr
                tfr     a,b
                abx
                lda     <lst
                sta     ,x
                bra     s4
s5              tst     <fs             ; -s: of set2 (set1, if alone)
                beq     go
                ldy     #i_2
                ldx     #$FF00
                stx     2,y
                ldb     <argc
                decb
                lslb
                ldx     <av
                abx
                ldx     ,x
                stx     ,y
                leax    sq,pcr
                bsr     mark
go              lda     <argc           ; (no files: what is piped)
                SH      SH_ARGF
                clr     <was
l               SH      SH_GETCHAR
                bcs     x
                leax    del,pcr
                bsr     is
                bne     l
                leax    map,pcr
                tfr     a,b
                abx
                lda     ,x
                tst     <was            ; the same again, and to be squeezed?
                beq     l2
                cmpa    <lst
                bne     l2
                leax    sq,pcr
                bsr     is
                bne     l
l2              sta     <lst
                clr     <was
                inc     <was
                SH      SH_PUTCHAR
                bra     l
x               rts
; A in the marks at X? (Z clear: yes)
is              bsr     bit
                bitb    ,x
                rts
; A -> B its bit, X its byte in the marks at X
bit             pshs    a
                tfr     a,b
                lsrb
                lsrb
                lsrb
                abx
                anda    #7
                ldb     #$80
b1              deca
                bmi     b2
                lsrb
                bra     b1
b2              puls    a,pc
; the set Y marked in X
mark            pshs    x
m1              bsr     nx
                bcs     m2
                ldx     ,s
                bsr     bit
                orb     ,x
                stb     ,x
                bra     m1
m2              puls    x,pc
; Y = a set being read: where, the character now, the range's last -> A the
; next; carry set at its end
nx              lda     2,y
                cmpa    3,y
                bhs     n1
                inca
                sta     2,y
                andcc   #~1
                rts
n1              ldx     ,y
                bsr     ch
                bcs     n_x
                sta     2,y
                sta     3,y
                ldb     ,x
                cmpb    #'-'
                bne     n2
                tst     1,x
                beq     n2
                leax    1,x
                pshs    a
                bsr     ch
                sta     3,y
                cmpa    ,s+
                lblo    use
                lda     2,y
n2              stx     ,y
                andcc   #~1
n_x             rts
ch              lda     ,x+
                bne     h1
                leax    -1,x
                orcc    #1
                rts
h1              cmpa    #$5C
                bne     h_x
                lda     ,x
                beq     h2              ; (a \ at the end: itself)
                leax    1,x
                cmpa    #'n'
                bne     h3
                lda     #13
                bra     h_x
h3              cmpa    #'t'
                bne     h_x
                lda     #9
                bra     h_x
h2              lda     #$5C
h_x             andcc   #~1
                rts
s_use           fcn     "tr [-d] [-s] set1 [set2]"
map             zmb     256
del             zmb     32
sq              zmb     32
