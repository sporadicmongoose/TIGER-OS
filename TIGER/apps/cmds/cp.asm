; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; cp from to: a file copied; to a folder: under its own name
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                sty     argv,pcr
                cmpb    #3
                lbne    use
                ldx     4,y             ; a folder?
                SH      SH_AT
                tst     ,x
                beq     dir
                SH      SH_STAT
                bcs     same
                cmpa    #FOLDER
                bne     same
                SH      SH_BACK
                leay    dst,pcr         ; folder/name
                ldx     4,y
                ldy     argv,pcr
                ldx     4,y
                leay    dst,pcr
                lbsr    cat
                lda     -1,y
                cmpa    #'/'
                beq     d_n
                lda     #'/'
                sta     ,y+
                bra     d_n
dir             SH      SH_BACK
                ldy     argv,pcr
                ldx     4,y
                leay    dst,pcr
                lbsr    cat
                lda     -1,y
                cmpa    #'/'
                beq     d_n
                cmpa    #':'
                beq     d_n
                lda     #'/'
                sta     ,y+
d_n             pshs    y
                ldy     argv,pcr
                ldx     2,y
                SH      SH_AT
                puls    y
                lbsr    cat
                SH      SH_BACK
                bra     go
same            SH      SH_BACK
                ldy     argv,pcr
                ldx     4,y
                leay    dst,pcr
                lbsr    cat
go              ldy     argv,pcr        ; what it is
                ldx     2,y
                SH      SH_AT
                SH      SH_STAT
                bcs     none
                cmpa    #NOT_GEOS
                beq     text
                cmpa    #DATA
                beq     text
                cmpa    #FOLDER
                beq     prg
                pshs    x               ; a program or a document: whole, in
                leax    dst,pcr         ;   its own folder (DupFile)
d_l             lda     ,x+
                beq     dup
                cmpa    #'/'
                beq     prg
                cmpa    #':'
                bne     d_l
prg             leax    s_prg,pcr
                SH      SH_ERRX
dup             puls    x
                stx     <r6
                leax    dst,pcr
                stx     <r7
                pshs    u
                jsr     DupFile
                puls    u
                SH      SH_CHK
                rts
text            SH      SH_BACK
                lda     #$81            ; (that file only)
                ldy     argv,pcr
                SH      SH_ARGF
                leax    dst,pcr
                SH      SH_CREAT
t_l             cmpa    #0
                SH      SH_GETCHAR
                bcs     x
                SH      SH_PUTCHAR
                bra     t_l
x               rts
none            ldx     #FILE_NOT_FOUND
                SH      SH_PERROR
use             leax    s_use,pcr
                SH      SH_ERRX
cat             lda     ,x+
                sta     ,y+
                bne     cat
                leay    -1,y
                rts
s_use           fcn     "cp from to"
s_prg           fcn     "only text files go to another folder; for the rest: mv, or the File Manager"
argv            fdb     0
dst             zmb     100
