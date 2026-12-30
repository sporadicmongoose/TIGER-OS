; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; diff file1 file2: the lines to change to make the first the second, as
; Unix's diff says it. The status: 0 the same, 1 not.
; Each line is known by its length and a sum of 16 bits. The two are gone
; through W lines at a time: from the first pair that differs, the nearest
; place where two lines in a row are the same again. A stretch of more than W
; changed lines comes out in parts.
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
W               equ     34
S_LN            equ     FR_SIZE         ; (2) the line it is at
; in SH_SECT, the 256 bytes before it:
h1              equ     -SH_SECT        ; the lines' sums
h2              equ     h1+3*W
fa              equ     h2+3*W          ; the files
fb              equ     fa+FR_SIZE+2
sv              equ     fb+FR_SIZE+2
; its variables: a0-a15 are a command's (include/shellcmd.inc)
av              equ     $20
diff            equ     $22
s               equ     $23
na              equ     $24
nb              equ     $25
n1              equ     $26
n2              equ     $27
mark            equ     $28
sum             equ     $29
len             equ     $2B
                org     0
                SHCMD
                cmpb    #3
                bne     use
                sty     <av
                clr     <diff
                ldx     2,y
                leay    fa,pcr
                ldd     #fileHeader
                bsr     op
                ldy     <av
                ldx     4,y
                leay    fb,pcr
                ldd     #fileTrScTab
                bsr     op
win             leay    fa,pcr          ; W lines of each from here on
                leax    h1,pcr
                lbsr    fill
                stb     <n1
                leay    fb,pcr
                leax    h2,pcr
                lbsr    fill
                stb     <n2
                orb     <n1
                beq     end
                clra                    ; so many are the same
e1              cmpa    <n1
                bhs     e2
                cmpa    <n2
                bhs     e2
                tfr     a,b
                lbsr    same
                bne     e2
                inca
                bra     e1
e2              tsta
                beq     hunk
                sta     <na
                sta     <nb
                lbra    h_g
end             lda     <diff
                SH      SH_EXIT
use             leax    s_use,pcr
                SH      SH_ERRX
op              std     FR_BUF,y
                ldd     #1
                std     S_LN,y
                lbra    fr_open
; the first lines differ: a of file 1 and b of file 2 (a + b as few as may
; be) to the next two that are the same, or to the end of both
hunk            clr     <s
h_s             inc     <s
                clra                    ; A: of file 1, B: the rest of file 2
h_a             cmpa    <n1
                bhi     h_s
                ldb     <s
                pshs    a
                subb    ,s+
                blo     h_s
                cmpb    <n2
                bhi     h_n
                cmpa    <n1
                beq     h_end
                cmpb    <n2
                beq     h_n
                bsr     same
                bne     h_n
                inca                    ; and the next two (or an end)
                incb
                cmpa    <n1
                beq     h_y
                cmpb    <n2
                beq     h_y
                bsr     same
                beq     h_y
                deca
                decb
h_n             inca
                bra     h_a
h_end           cmpb    <n2
                bne     h_n
                bra     h_z
h_y             deca
                decb
h_z             std     <na
                lda     #1
                sta     <diff
                bsr     ya              ; "3,4c3"
                lbsr    range
                lda     #'a'
                tst     <na
                beq     h_c
                lda     #'d'
                tst     <nb
                beq     h_c
                lda     #'c'
h_c             SH      SH_PUTCHAR
                bsr     yb
                lbsr    range
                SH      SH_NL
                lda     #'<'
                bsr     ya
                lbsr    print
                tst     <na
                beq     h_p
                tst     <nb
                beq     h_p
                leax    s_sep,pcr
                SH      SH_PUTS
h_p             lda     #'>'
                bsr     yb
                lbsr    print
h_g             bsr     go
                lbra    win
ya              leay    fa,pcr
                ldb     <na
                rts
yb              leay    fb,pcr
                ldb     <nb
                rts
; line A of file 1 and B of file 2 the same? Z set. A, B kept
same            pshs    d
                ldb     #3
                mul
                leax    h1,pcr
                abx
                ldb     1,s
                lda     #3
                mul
                leay    h2,pcr
                leay    d,y
                ldd     ,x
                cmpd    ,y
                bne     sa_x
                lda     2,x
                cmpa    2,y
sa_x            puls    d,pc
; past a lines of file 1, b of file 2
go              bsr     ya
                bsr     skip
                bsr     yb
skip            clra
                pshs    b
                addd    S_LN,y
                std     S_LN,y
                puls    b
sk1             decb
                bmi     sk_x
                bsr     line
                bra     sk1
sk_x            rts
; Y = a file, X = where its lines' sums go -> B so many (W at most); the file
; stays where it was
fill            bsr     keep
                clrb
fi1             bsr     line
                bcs     back
                pshs    b
                ldd     <sum
                std     ,x++
                lda     <len
                sta     ,x+
                puls    b
                incb
                cmpb    #W
                blo     fi1
back            pshs    b,x,y           ; the file Y as keep had it
                leax    sv,pcr
                bsr     ba1
                clr     ,y              ; (FR_OK)
                puls    b,x,y,pc
keep            pshs    b,x,y
                leax    sv,pcr
                exg     x,y
                bsr     ba1
                puls    b,x,y,pc
ba1             ldb     #FR_OK
ba2             lda     ,x+
                sta     ,y+
                decb
                bne     ba2
                rts
; a line of Y: sum, len; carry set: there is none. B, X kept
line            pshs    b
                ldd     #0
                std     <sum
                sta     <len
                lbsr    fr_getc
                bcs     li_x
li1             cmpa    #13
                beq     li_y
                inc     <len
                pshs    a               ; the sum, 2 bits round, and it
                ldd     <sum
                lslb
                rola
                adcb    #0
                lslb
                rola
                adcb    #0
                eorb    ,s
                adda    ,s+
                std     <sum
                lbsr    fr_getc
                bcc     li1
li_y            andcc   #~1
li_x            puls    b,pc
; B lines of Y with A before each; the file stays where it was
print           sta     <mark
                clr     FR_OK,y
                tstb
                beq     sk_x
                bsr     keep
pr1             lda     <mark
                SH      SH_PUTCHAR
                lda     #' '
                SH      SH_PUTCHAR
pr2             pshs    b
                leax    h1,pcr          ; (the sums are done with)
                ldb     #6*W-1
pr3             lbsr    fr_getc
                bcs     pr4
                cmpa    #13
                beq     pr4
                sta     ,x+
                decb
                bne     pr3
pr4             clr     ,x
                leax    h1,pcr
                SH      SH_PUTS
                clr     FR_OK,y         ; (writing may have used its buffer)
                tstb                    ; (a line longer than that)
                puls    b
                beq     pr2
                SH      SH_NL
                decb
                bne     pr1
                lbra    back
; Y = a file, B = so many lines: "5,7", "5"; none: the one before
range           ldx     S_LN,y
                tstb
                bne     ra1
                leax    -1,x
ra1             pshs    b,x
                tfr     x,d
                SH      SH_PUTN
                puls    b,x
                decb
                ble     ra_x
                lda     #','
                SH      SH_PUTCHAR
                abx
                tfr     x,d
                SH      SH_PUTN
ra_x            rts
s_sep           fcb     '-,'-,'-,13,0
s_use           fcn     "diff file1 file2"
                include "cmds/twofile.inc"
