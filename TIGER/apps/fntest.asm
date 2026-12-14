; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fntest.asm - "Font Test" (0.597): the Font Library's calls shown at
; work, as VM Test and FS Test show theirs: FN_LIST (each font file's
; name and number), FN_SIZES (its point sizes), FN_FIND (the first font's
; number from its name) and FN_USE (a line in each font's first size).
; A test program: on the test disk only (make build/coco2/fntest.dsk).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"
                include "fontlib.inc"

BT              equ     18
BL              equ     4

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "Font Test"

app_start       jsr     dt_evict        ; (the deskTop's room, for the fonts:
                jsr     tk_unload       ;   as TigerWRITE)
                clra                    ; (drawn on the screen itself: a box
                jsr     SetPattern      ;   this big is more than the area
                lda     #14             ;   kept under a dialog box)
                sta     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                bsr     draw
                leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

dlg             fcb     1
                fcb     170,190
                fdb     184,247
                fcb     OK,1,4
                fcb     0

draw            lda     #BT+10
                sta     row,pcr
                leax    names,pcr
                stx     nm,pcr
                leau    idw,pcr
                stu     ids,pcr
                FONT    FN_LIST
                lbcs    d_nolib
                sta     n,pcr
                clr     i,pcr
d_l             lda     i,pcr
                cmpa    n,pcr
                lbhs    d_x
                lda     i,pcr           ; (the calls first: one that reads the
                ldb     #17             ;   disk does not keep r0-r15)
                mul
                addd    nm,pcr
                std     cur,pcr
                std     <r0             ; FN_FIND: its ID word from its name
                FONT    FN_FIND
                bcc     d_f
                ldd     #0
d_f             std     fid,pcr
                leax    sizes,pcr       ; FN_SIZES
                FONT    FN_SIZES
                lbsr    d_at
                ldd     cur,pcr         ; its name, "#" its number
                std     <r0
                jsr     PutString
                leax    s_num,pcr
                stx     <r0
                jsr     PutString
                ldx     ids,pcr         ; (FN_LIST's ID word)
                ldb     i,pcr
                lslb
                ldd     b,x
                std     <r0
                lda     #SET_LEFTJUST|SET_SUPRESS
                jsr     PutDecimal
                leax    s_find,pcr
                stx     <r0
                jsr     PutString
                ldd     fid,pcr
                std     <r0
                lda     #SET_LEFTJUST|SET_SUPRESS
                jsr     PutDecimal
                leax    s_sz,pcr
                stx     <r0
                jsr     PutString
                leay    sizes,pcr
d_s             ldb     ,y+
                beq     d_u
                clra
                std     <r0
                pshs    y
                lda     #SET_LEFTJUST|SET_SUPRESS
                jsr     PutDecimal
                lda     #$20
                jsr     PutChar
                puls    y
                bra     d_s
d_u             lda     row,pcr         ; FN_USE: a line in its first size
                adda    #3
                sta     row,pcr
                ldd     fid,pcr
                orb     sizes,pcr
                FONT    FN_USE
                lda     row,pcr
                adda    <baselineOffset
                sta     <r1H
                ldd     #BL+12
                std     <r11
                leax    s_sample,pcr
                stx     <r0
                jsr     PutString
                lda     row,pcr
                adda    <curHeight
                adda    #10
                sta     row,pcr
                jsr     UseSystemFont
                inc     i,pcr
                lbra    d_l
d_nolib         bsr     d_at
                leax    s_nolib,pcr
                stx     <r0
                jsr     PutString
d_x             rts
d_at            ldd     #BL+8
                std     <r11
                lda     row,pcr
                sta     <r1H
                rts

s_num           fcn     "  list "
s_find          fcn     "  find "
s_sz            fcn     "  sizes "
s_sample        fcn     "Sphinx of black quartz 123"
s_nolib         fcn     "No Font Library on this disk."
row             fcb     0
n               fcb     0
i               fcb     0
nm              fdb     0
ids             fdb     0
cur             fdb     0
fid             fdb     0
sizes           zmb     16
names           zmb     FN_F*17
idw             zmb     FN_F*2

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
