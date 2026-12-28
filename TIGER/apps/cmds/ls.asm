; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; ls [-l] [-a] [name ...]: a folder's files
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                clr     long,pcr
                clr     all,pcr
                clr     n,pcr
                clr     col,pcr
                stb     argc,pcr
                sty     argv,pcr
                leay    2,y
o               dec     argc,pcr
                beq     here
                ldx     ,y++
                lda     ,x+
                cmpa    #'-'
                bne     nm
o1              lda     ,x+
                beq     o
                cmpa    #'l'
                bne     o2
                inc     long,pcr
                bra     o1
o2              cmpa    #'a'
                bne     bad
                inc     all,pcr
                bra     o1
bad             leax    s_use,pcr
                SH      SH_ERRX
nm              inc     n,pcr           ; a name: a folder's files, or itself
                leax    -1,x
                pshs    y
                SH      SH_AT
                tst     ,x
                beq     nm_d
                SH      SH_STAT
                bcs     nm_no
                cmpa    #FOLDER
                bne     nm_f
                SH      SH_CHDIR
nm_d            bsr     dir
                bra     nm_x
nm_f            bsr     one
nm_x            SH      SH_BACK
                puls    y
                bra     o
nm_no           ldx     #FILE_NOT_FOUND
                SH      SH_PERROR
here            tst     n,pcr
                bne     x
                bsr     dir
x               ldb     col,pcr
                beq     x1
                SH      SH_NL
x1              rts
dir             clra
d_l             SH      SH_READDIR
                bcs     d_x
                lda     ,x
                cmpa    #'.'
                bne     d_1
                tst     all,pcr
                beq     d_n
d_1             bsr     one
d_n             lda     #1
                bra     d_l
d_x             rts
; X = a name, its entry in dirEntryBuf
one             pshs    x
                tst     long,pcr
                bne     o_l
                lda     col,pcr
                beq     o_s
                SH      SH_TAB
o_s             ldx     ,s
                SH      SH_PUTS
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     o_w
                lda     #'/'
                SH      SH_PUTCHAR
o_w             SH      SH_ISATTY
                tsta
                beq     o_n
                ldb     col,pcr
                addb    #32             ; (room for one more?)
                pshs    b
                cmpa    ,s+
                blo     o_n
                subb    #16
                stb     col,pcr
                puls    x,pc
o_n             clr     col,pcr
                SH      SH_NL
                puls    x,pc
; -l: its kind, sectors, date, name
o_l             lda     dirEntryBuf+OFF_GFILE_TYPE
                leax    kinds,pcr
k_l             ldb     ,x+
                cmpb    #$FF
                beq     k_y
                cmpa    -1,x
                beq     k_y
k_s             tst     ,x+
                bne     k_s
                bra     k_l
k_y             SH      SH_PUTS
                ldd     dirEntryBuf+OFF_SIZE
                ldb     #11             ; (to the right of 5 places)
                pshs    b
                ldx     #10000
o_p             cmpx    dirEntryBuf+OFF_SIZE
                bls     o_p1
                inc     ,s
                exg     d,x
                bsr     ten
                exg     d,x
                cmpx    #1
                bhi     o_p
o_p1            puls    a
                SH      SH_TAB
                ldd     dirEntryBuf+OFF_SIZE
                SH      SH_PUTN
                lda     #17
                SH      SH_TAB
                lda     dirEntryBuf+OFF_YEAR
                ldx     #2000
                cmpa    #80
                blo     o_y
                ldx     #1900
o_y             tfr     x,d
                addb    dirEntryBuf+OFF_YEAR
                adca    #0
                SH      SH_PUTN
                lda     #'-'
                ldb     dirEntryBuf+OFF_MONTH
                bsr     two
                ldb     dirEntryBuf+OFF_DAY
                bsr     two
                lda     #' '
                ldb     dirEntryBuf+OFF_HOUR
                bsr     two
                lda     #':'
                ldb     dirEntryBuf+OFF_MINUTE
                bsr     two
                lda     #' '
                SH      SH_PUTCHAR
                SH      SH_PUTCHAR
                ldx     ,s
                SH      SH_PUTS
                SH      SH_NL
                puls    x,pc
; D / 10 (D 10000 to 10)
ten             pshs    x
                ldx     #0
t_l             subd    #10
                blo     t_x
                leax    1,x
                bra     t_l
t_x             tfr     x,d
                puls    x,pc
; A, then B as two digits
two             pshs    a,b
                SH      SH_PUTCHAR
                ldb     1,s
                lda     #'0'-1
w_l             inca
                subb    #10
                bhs     w_l
                addb    #10+'0'
                SH      SH_PUTCHAR
                tfr     b,a
                SH      SH_PUTCHAR
                puls    a,b,pc
kinds           fcb     FOLDER
                fcn     "folder"
                fcb     NOT_GEOS
                fcn     "file"
                fcb     APPLICATION
                fcn     "program"
                fcb     DESK_ACC
                fcn     "accessory"
                fcb     SYSTEM
                fcn     "system"
                fcb     APPL_DATA
                fcn     "document"
                fcb     DATA
                fcn     "text"
                fcb     FONT
                fcn     "font"
                fcb     $FF
                fcn     "other"
s_use           fcn     "ls [-l] [-a] [name ...]"
long            fcb     0
all             fcb     0
n               fcb     0
col             fcb     0
argc            fcb     0
argv            fdb     0
