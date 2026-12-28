; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; sort [-r] [file ...]: the lines in order; so many as fit here
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                clr     rev,pcr
                lda     #1
                cmpb    #2
                blo     s_1
                ldx     2,y
                ldx     ,x
                cmpx    #'-'*256+'r'
                bne     s_1
                inc     rev,pcr
                inca
s_1             SH      SH_ARGF
                leay    buf,pcr         ; a line: $FF once written, its text, 0
                clr     ,y+
                clrb                    ; (characters in the line)
r_l             SH      SH_GETCHAR
                bcs     r_e
                cmpa    #10
                beq     r_l
                incb
                cmpa    #13
                bne     r_1
                clra
                bsr     put
                clrb                    ; (the next one's mark: 0 too)
                bsr     put
                bra     r_l
r_1             bsr     put
                bra     r_l
put             leax    SH_MAX-2,pcr
                pshs    x
                cmpy    ,s++
                bhs     big
                sta     ,y+
                rts
big             leax    s_big,pcr
                SH      SH_ERRX
r_e             tstb
                bne     r_3
                leay    -1,y            ; (no line after that mark)
                bra     r_2
r_3             clra
                bsr     put
r_2             sty     end,pcr
next            ldx     #0              ; the least one left, written, marked
                stx     best,pcr
                leay    buf,pcr
n_l             cmpy    end,pcr
                bhs     n_e
                lda     ,y+             ; (Y: its text)
                bne     n_s
                ldx     best,pcr
                beq     n_t
                pshs    y
c_l             lda     ,y+             ; the line at Y against the best
                cmpa    ,x+
                bne     c_d
                tsta
                bne     c_l
c_d             puls    y
                beq     n_s
                bhi     c_h
                tst     rev,pcr
                bne     n_s
                bra     n_t
c_h             tst     rev,pcr
                beq     n_s
n_t             sty     best,pcr
n_s             tst     ,y+
                bne     n_s
                bra     n_l
n_e             ldx     best,pcr
                beq     x
                SH      SH_PUTS
                SH      SH_NL
                com     -1,x
                bra     next
x               rts
s_big           fcn     "too much to sort"
rev             fcb     0
end             fdb     0
best            fdb     0
buf             equ     *
