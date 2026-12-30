; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; cmp [-l] [-s] file1 file2: where they first differ (-l: every place; -s:
; only the status, 0 the same, 1 not)
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
; its variables: a0-a15 are a command's (include/shellcmd.inc)
argc            equ     $20
fl              equ     $21
fs              equ     $22
diff            equ     $23
lead            equ     $24
b2              equ     $25
n               equ     $26
ln              equ     $2A
av              equ     $2C
                org     0
                SHCMD
                stb     <argc
                ldd     #0
                std     <fl             ; (fl, fs)
                std     <n
                std     <n+2
                sta     <diff
                ldd     #1
                std     <ln
                leay    2,y
o               dec     <argc
                beq     use
                ldx     ,y
                ldd     ,x
                cmpa    #'-'
                bne     go
                leay    2,y
                cmpb    #'l'
                bne     o1
                inc     <fl
                bra     o
o1              cmpb    #'s'
                bne     use
                inc     <fs
                bra     o
use             leax    s_use,pcr
                SH      SH_ERRX
go              lda     <argc
                cmpa    #2
                bne     use
                sty     <av
                ldx     2,y
                leay    rb,pcr
                ldd     #fileTrScTab
                std     FR_BUF,y
                lbsr    fr_open
                ldx     [av]
                leay    ra,pcr
                ldd     #fileHeader
                std     FR_BUF,y
                lbsr    fr_open
l               ldx     <n+2
                leax    1,x
                stx     <n+2
                bne     l1
                inc     <n+1
l1              leay    ra,pcr
                lbsr    fr_getc
                bcs     e1
                pshs    a
                leay    rb,pcr
                lbsr    fr_getc
                bcs     e2
                cmpa    ,s
                bne     d
                puls    a
                cmpa    #13
                bne     l
                ldx     <ln
                leax    1,x
                stx     <ln
                bra     l
d               sta     <b2
                inc     <diff
                tst     <fs
                bne     no
                tst     <fl
                bne     d_l
                bsr     nam             ; "a b differ: char 5, line 1"
                leax    s_dif,pcr
                SH      SH_PUTS
                lbsr    putn
                leax    s_lin,pcr
                SH      SH_PUTS
                ldd     <ln
                SH      SH_PUTN
                SH      SH_NL
no              lda     #1
                SH      SH_EXIT
d_l             bsr     putn
                puls    a
                bsr     oct
                lda     <b2
                bsr     oct
                SH      SH_NL
                clr     ra+FR_OK,pcr    ; (what was written may have used them)
                clr     rb+FR_OK,pcr
                bra     l
; one is at its end: the other too?
e1              leay    rb,pcr
                lbsr    fr_getc
                bcs     e_x
                ldx     #0
                bra     e3
e2              ldx     #2
e3              tst     <fs
                bne     no
                pshs    x
                leax    s_eof,pcr
                SH      SH_PUTS
                puls    d
                ldy     <av
                ldx     d,y
                SH      SH_PUTS
                SH      SH_NL
                bra     no
e_x             tst     <diff
                bne     no
                rts
nam             ldy     <av
                ldx     ,y
                SH      SH_PUTS
                lda     #' '
                SH      SH_PUTCHAR
                ldx     2,y
                SH      SH_PUTS
                rts
; a space, A in octal
oct             pshs    a
                lda     #' '
                SH      SH_PUTCHAR
                ldb     ,s
                clra
                lslb
                rola
                lslb
                rola
                bsr     oc
                ldb     ,s
                lsrb
                lsrb
                lsrb
                tfr     b,a
                bsr     oc
                puls    a
oc              anda    #7
                adda    #'0'
                SH      SH_PUTCHAR
                rts
; n (24 bits) in decimal
putn            ldd     <n+2
                ldx     <n
                pshs    d,x
                bsr     pn0
                puls    d,x
                std     <n+2
                stx     <n
                rts
pn0             ldb     #7
                pshs    b
                leax    tens,pcr
                clr     <lead
pn1             lda     #'0'
pn2             ldb     <n+3            ; (n less this power, while it goes)
                subb    2,x
                pshs    b
                ldb     <n+2
                sbcb    1,x
                pshs    b
                ldb     <n+1
                sbcb    ,x
                bcs     pn3
                stb     <n+1
                puls    b
                stb     <n+2
                puls    b
                stb     <n+3
                inca
                bra     pn2
pn3             leas    2,s
                leax    3,x
                cmpa    #'0'
                bne     pn4
                tst     <lead
                beq     pn5
pn4             inc     <lead
                SH      SH_PUTCHAR
pn5             dec     ,s
                bne     pn1
                puls    b,pc
tens            fcb     $0F,$42,$40,$01,$86,$A0,$00,$27,$10,$00,$03,$E8
                fcb     0,0,100,0,0,10,0,0,1
s_dif           fcn     " differ: char "
s_lin           fcn     ", line "
s_eof           fcn     "cmp: EOF on "
s_use           fcn     "cmp [-l] [-s] file1 file2"
                include "cmds/twofile.inc"
ra              zmb     FR_SIZE
rb              zmb     FR_SIZE
