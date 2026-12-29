; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; clip [file ...]: what comes in, or the files, onto the clipboard
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                include "clip.inc"
BUFN            equ     224
                org     0
                SHCMD
                stu     sh,pcr
                clr     n,pcr           ; how many: the first time through
                clr     n+1,pcr
                clr     n+2,pcr
                lda     #1
                SH      SH_ARGF
c_l             SH      SH_GETCHAR
                bcs     c_n
                inc     n+2,pcr
                bne     c_l
                inc     n+1,pcr
                bne     c_l
                inc     n,pcr
                bra     c_l
c_n             ldb     n,pcr
                stb     rec+CR_LEN,pcr
                ldx     n+1,pcr
                stx     rec+CR_LEN+1,pcr
                CLIP    CB_CLEAR
                bcs     bad
                lda     #1              ; and again, into it
                SH      SH_ARGF
b_l             clr     got,pcr
b_c             SH      SH_GETCHAR
                bcs     b_end
                leax    buf,pcr
                ldb     got,pcr         ; (over 127 too: not b,x)
                abx
                sta     ,x
                incb
                stb     got,pcr
                cmpb    #BUFN
                blo     b_c
                bsr     out
                bra     b_l
b_end           tst     got,pcr         ; (nothing at all: empty, an empty
                bne     b_e1            ;   text)
                ldd     n+1,pcr
                bne     b_e2
b_e1            bsr     out
b_e2            rts
out             clra
                ldb     got,pcr
                std     rec+CR_CNT,pcr
                leax    buf,pcr
                stx     rec+CR_BUF,pcr
                leax    rec,pcr
                CLIP    CB_PUT
                bcs     bad1
                rts
bad1            leas    2,s
bad             ldu     sh,pcr
                SH      SH_PERROR
n               zmb     3
got             fcb     0
sh              fdb     0
rec             fcb     CR_SIZE,CBK_TEXT
                zmb     CR_SIZE-2
buf             zmb     BUFN
