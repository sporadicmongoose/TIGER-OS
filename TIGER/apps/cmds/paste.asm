; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; paste: the text on the clipboard (paste > file, paste | wc)
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                include "clip.inc"
BUFN            equ     320
                org     0
                SHCMD
p_l             ldd     #BUFN
                std     rec+CR_CNT,pcr
                leax    buf,pcr
                stx     rec+CR_BUF,pcr
                leax    rec,pcr
                CLIP    CB_GET
                bcs     none
                cmpd    #0
                beq     p_x
                tfr     d,y
                leax    buf,pcr
p_c             lda     ,x+
                SH      SH_PUTCHAR
                leay    -1,y
                bne     p_c
                sta     last,pcr
                bra     p_l
p_x             equ     *
                SH      SH_ISATTY       ; on the screen: its last line ended
                tsta
                beq     p_y
                lda     last,pcr
                cmpa    #13
                beq     p_y
                SH      SH_NL
p_y             rts
last            fcb     0
none            leax    s_none,pcr
                SH      SH_ERRX
s_none          fcc     "no text on the clipboard"
                fcb     0
rec             fcb     CR_SIZE,CBK_TEXT
                zmb     CR_SIZE-2       ; (from its beginning)
buf             zmb     BUFN
