; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; cal [[month] year]: a month; a year, three months wide (one, in a narrow
; window or a file). From 1753 on
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
; its variables: a0-a15 are a command's (include/shellcmd.inc)
argc            equ     $20
yr              equ     $21
mo              equ     $23
k               equ     $24
i               equ     $25
r               equ     $26
c               equ     $27
at              equ     $28
t               equ     $2A
first           equ     $2C
len             equ     $2D
                org     0
                SHCMD
                stb     <argc
                lda     month
                sta     <mo
                ldb     year            ; (0-99: 1980 to 2079)
                clra
                cmpb    #80
                bhs     d1
                addb    #100
d1              addd    #1900
                std     <yr
                lda     #1              ; months side by side
                sta     <k
                ldb     <argc
                decb
                beq     one
                decb
                beq     all
                decb
                bne     use
                ldx     2,y
                bsr     num
                tsta
                bne     use
                decb
                cmpb    #12
                bhs     use
                incb
                stb     <mo
                leay    2,y
                bsr     anno
one             bra     group
use             leax    s_use,pcr
                SH      SH_ERRX
anno            ldx     2,y
                bsr     num
                std     <yr
                cmpd    #1753
                blo     use
                rts
; X = digits -> D (9999 at most)
num             ldd     #0
                pshs    d
                tst     ,x
                beq     use
n1              ldb     ,x+
                beq     n2
                subb    #'0'
                cmpb    #9
                bhi     use
                pshs    b
                ldd     1,s
                cmpd    #1000
                bhs     use
                lslb
                rola
                std     1,s
                lslb
                rola
                lslb
                rola
                addd    1,s
                addb    ,s+
                adca    #0
                std     ,s
                bra     n1
n2              puls    d,pc
all             bsr     anno
                clr     <mo
                inc     <mo
                SH      SH_ISATTY
                ldb     #8
                cmpa    #63
                blo     al1
                lda     #3
                sta     <k
                ldb     #29
al1              tfr     b,a            ; the year over it
                SH      SH_TAB
                ldd     <yr
                SH      SH_PUTN
                SH      SH_NL
al2              SH      SH_NL
                bsr     group
                lda     <mo
                adda    <k
                sta     <mo
                cmpa    #13
                blo     al2
                rts
; the k months from mo on, side by side
group           clr     <i              ; their names
g1              lda     <mo
                adda    <i
                leax    names,pcr
g2              deca
                beq     g4
g3              tst     ,x+
                bne     g3
                bra     g2
g4              pshs    x
                ldb     #21             ; (in the middle of 20)
g5              decb
                tst     ,x+
                bne     g5
                lda     <argc
                cmpa    #2
                beq     g6
                subb    #5              ; (its year beside it)
g6              lsrb
                lbsr    col
                puls    x
                SH      SH_PUTS
                lda     <argc
                cmpa    #2
                beq     g7
                lda     #' '
                SH      SH_PUTCHAR
                ldd     <yr
                SH      SH_PUTN
g7              bsr     each
                bne     g1
g8              clrb                    ; the days' names; each month's start
                bsr     col
                leax    s_days,pcr
                SH      SH_PUTS
                bsr     start
                ldb     <i
                leax    fl,pcr
                lslb
                abx
                ldd     <first
                std     ,x
                bsr     each
                bne     g8
                clr     <r              ; the weeks
g9              leax    fl,pcr
                ldb     <i
                lslb
                abx
                stx     <at
                clr     <c
g10             lda     <r              ; r x 7 + c - the first's + 1
                ldb     #7
                mul
                addb    <c
                subb    [at]
                blo     g12
                incb
                ldx     <at
                cmpb    1,x
                bhi     g12
                pshs    b
                ldb     <c
                lda     #3
                mul
                bsr     col
                ldb     ,s
                cmpb    #10
                bhs     g11
                lda     #' '
                SH      SH_PUTCHAR
g11             puls    b
                clra
                SH      SH_PUTN
g12             inc     <c
                lda     <c
                cmpa    #7
                blo     g10
                bsr     each
                bne     g9
                inc     <r
                lda     <r
                cmpa    #6
                blo     g9
                rts
; the next month beside this one: Z set after the last, on a new line
each            inc     <i
                lda     <i
                cmpa    <k
                blo     e1
                SH      SH_NL
                clr     <i
e1              rts
; to column B of month i's
col             pshs    b
                lda     <i
                ldb     #21
                mul
                addb    ,s+
                tfr     b,a
                SH      SH_TAB
                rts
; month mo + i: first = the weekday of its 1st (0 Sunday), len
start           lda     <mo
                adda    <i
                pshs    a
                ldy     <yr             ; the leap days up to then: the year
                cmpa    #3              ;   before, for January and February
                bhs     s1
                leay    -1,y
s1              ldx     #0              ; y / 100
                tfr     y,d
s2              subd    #100
                blo     s3
                leax    1,x
                bra     s2
s3              stx     <t
                tfr     y,d
                lsra
                rorb
                lsra
                rorb
                leay    d,y             ; y + y/4 - y/100 + y/400
                ldd     <t
                negb
                sex
                leay    d,y
                ldb     <t+1
                lsrb
                lsrb
                clra
                leay    d,y
                ldb     ,s              ; + the month's
                leax    tab-1,pcr
                abx
                ldb     ,x
                leay    d,y
                tfr     y,d
s4              subd    #700
                bhs     s4
                addd    #700
s5              subd    #7
                bhs     s5
                addb    #7
                stb     <first
                puls    b               ; its days
                leax    days-1,pcr
                abx
                lda     ,x
                cmpb    #2
                bne     s7
                ldx     <yr             ; February: a leap year?
                tfr     x,d
                andb    #3
                bne     s6
                tfr     x,d
s8              subd    #400            ; (every 400th is)
                beq     s9
                bhs     s8
                tfr     x,d
s10             subd    #100            ; (every 100th isn't)
                beq     s6
                bhs     s10
s9              lda     #29
                bra     s7
s6              lda     #28
s7              sta     <len
                rts
tab             fcb     1,4,3,6,1,4,6,2,5,0,3,5
days            fcb     31,28,31,30,31,30,31,31,30,31,30,31
s_days          fcn     "Su Mo Tu We Th Fr Sa"
names           fcn     "January"
                fcn     "February"
                fcn     "March"
                fcn     "April"
                fcn     "May"
                fcn     "June"
                fcn     "July"
                fcn     "August"
                fcn     "September"
                fcn     "October"
                fcn     "November"
                fcn     "December"
s_use           fcn     "cal [[month] year]"
fl              zmb     6
