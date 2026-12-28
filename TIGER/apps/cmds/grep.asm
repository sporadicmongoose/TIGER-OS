; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; grep [-i] [-v] [-n] [-c] text [file ...]: the lines with the text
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
                sty     argv,pcr
                ldd     #0
                std     fi,pcr
                std     fn,pcr
                std     cnt,pcr
                std     ln,pcr
                lda     #1
a_l             cmpa    argc,pcr
                bhs     use
                sta     k,pcr
                lsla
                ldy     argv,pcr
                ldx     a,y
                lda     ,x
                cmpa    #'-'
                bne     a_t
a_o             leax    1,x
                lda     ,x
                beq     a_n
                cmpa    #'i'
                bne     a_1
                inc     fi,pcr
                bra     a_o
a_1             cmpa    #'v'
                bne     a_2
                inc     fv,pcr
                bra     a_o
a_2             cmpa    #'n'
                bne     a_3
                inc     fn,pcr
                bra     a_o
a_3             cmpa    #'c'
                bne     use
                inc     fc,pcr
                bra     a_o
a_n             lda     k,pcr
                inca
                bra     a_l
use             leax    s_use,pcr
                SH      SH_ERRX
a_t             stx     pat,pcr
                lda     k,pcr
                inca
                SH      SH_ARGF
line            leay    buf,pcr
                clrb
                ldx     ln,pcr
                leax    1,x
                stx     ln,pcr
r_l             SH      SH_GETCHAR
                bcs     r_eof
                cmpa    #13
                beq     r_e
                cmpa    #10
                beq     r_l
                cmpb    #200            ; (a longer line: its first 200)
                bhs     r_l
                sta     b,y
                incb
                bra     r_l
r_eof           tstb
                beq     done
                inc     eof,pcr
r_e             clr     b,y
                bsr     find            ; Z clear: it is there
                pshs    cc
                clra
                puls    cc
                beq     r_1
                inca
r_1             eora    fv,pcr
                anda    #1
                beq     r_n
                ldx     cnt,pcr
                leax    1,x
                stx     cnt,pcr
                tst     fc,pcr
                bne     r_n
                tst     fn,pcr
                beq     r_2
                ldd     ln,pcr
                SH      SH_PUTN
                lda     #':'
                SH      SH_PUTCHAR
r_2             leax    buf,pcr
                SH      SH_PUTS
                SH      SH_NL
r_n             tst     eof,pcr
                beq     line
done            tst     fc,pcr
                beq     d_1
                ldd     cnt,pcr
                SH      SH_PUTN
                SH      SH_NL
d_1             clr     eof,pcr
                ldx     cnt,pcr         ; the status: 1 if there was none
                bne     d_x
                lda     #1
                SH      SH_EXIT
d_x             rts
find            leay    buf,pcr
f_l             ldx     pat,pcr
                pshs    y
f_c             lda     ,x+
                beq     f_y
                ldb     ,y+
                beq     f_no
                tst     fi,pcr
                beq     f_1
                bsr     up
                exg     a,b
                bsr     up
f_1             pshs    a
                cmpb    ,s+
                beq     f_c
                puls    y
                leay    1,y
                bra     f_l
f_no            puls    y
                clra
                rts
f_y             puls    y
                lda     #1
                rts
up              cmpa    #'a'
                blo     u_x
                cmpa    #'z'
                bhi     u_x
                suba    #32
u_x             rts
s_use           fcn     "grep [-i] [-v] [-n] [-c] text [file ...]"
fi              fcb     0
fv              fcb     0
fn              fcb     0
fc              fcb     0
eof             fcb     0
cnt             fdb     0
ln              fdb     0
pat             fdb     0
k               fcb     0
argc            fcb     0
argv            fdb     0
buf             zmb     202
