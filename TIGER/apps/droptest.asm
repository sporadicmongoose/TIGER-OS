; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; droptest.asm - "Drop Test" (2026-12-30): the UI Library's drop-down lists
; (UI_DROP, UI_DHIT, UI_DKEY). Three: a long one with a scroll bar, a short
; one, and one at the window's foot that opens upward. The keys go to the
; one used last. On the test disk only.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "Drop Test"

app_start       leax    redraw,pcr      ; (what an open list covered is lost:
                stx     recoverVector   ;   all again)
                leax    d_size,pcr      ; the records' tables: addresses
                leay    t_size,pcr
                bsr     setup
                leax    d_look,pcr
                leay    t_look,pcr
                bsr     setup
                leax    d_foot,pcr
                leay    t_size,pcr
                bsr     setup
                leax    d_size,pcr
                stx     cur,pcr
                leax    press,pcr
                stx     otherPressVec
                leax    key,pcr
                stx     keyVector
                bsr     redraw
                rts
setup           sty     UL_TAB,x
                rts

redraw          lda     #9
                jsr     SetPattern
                clr     <r2L
                lda     scrHeight
                deca
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jsr     Rectangle
                lda     #30
                sta     <r2L
                lda     #176
                sta     <r2H
                ldd     #32
                std     <r3
                ldd     #223
                std     <r4
                leax    s_title,pcr
                UI      UI_WIN
                leax    s_size,pcr
                lda     #60
                bsr     label
                leax    s_look,pcr
                lda     #84
                bsr     label
                leax    s_foot,pcr
                lda     #166
                bsr     label
                UID     d_size,UI_DROP
                UID     d_look,UI_DROP
                UID     d_foot,UI_DROP
                rts
label           stx     <r0
                sta     <r1H
                ldd     #42
                std     <r11
                clr     <currentMode
                jmp     PutString

press           ldu     cur,pcr         ; an open one first
                lda     UL_FLG,u
                bita    #UD_OPEN
                bne     pr_1
                leau    d_size,pcr
                bsr     hit
                bne     pr_x
                leau    d_look,pcr
                bsr     hit
                bne     pr_x
                leau    d_foot,pcr
                bsr     hit
                bne     pr_x
                tst     <mouseData
                bmi     pr_x
                UI      UI_INCLOSE
                bcc     pr_x
                jmp     EnterDeskTop
pr_1            bsr     hit
pr_x            rts
hit             pshs    u
                jsr     UICall
                fcb     UI_DHIT
                puls    u
                tsta
                beq     hit_x
                stu     cur,pcr
                tsta                    ; (STU set Z)
hit_x           rts

key             ldu     cur,pcr
                lda     keyData
                jsr     UICall
                fcb     UI_DKEY
                rts

cur             fdb     0
ui_rec          zmb     UR_SIZE
d_size          fdb     104             ; UL_X
                fcb     51,100,6,12     ; its top, width, rows open, a row
                fdb     0               ; UL_TAB
                fcb     10,12,0,2,0,0,0 ; an entry's size, how many, 0, chosen
d_look          fdb     104
                fcb     75,100,6,12
                fdb     0
                fcb     10,3,0,0,0,0,0
d_foot          fdb     104
                fcb     157,100,5,12
                fdb     0
                fcb     10,12,0,$FF,0,0,0
t_size          fcc     "9 point"
                fcb     0,0,0
                fcc     "10 point"
                fcb     0,0
                fcc     "12 point"
                fcb     0,0
                fcc     "14 point"
                fcb     0,0
                fcc     "18 point"
                fcb     0,0
                fcc     "24 point"
                fcb     0,0
                fcc     "30 point"
                fcb     0,0
                fcc     "36 point"
                fcb     0,0
                fcc     "48 point"
                fcb     0,0
                fcc     "60 point"
                fcb     0,0
                fcc     "72 point"
                fcb     0,0
                fcc     "96 point"
                fcb     0,0
t_look          fcc     "Plain"
                fcb     0,0,0,0,0
                fcc     "Bold"
                fcb     0,0,0,0,0,0
                fcc     "Outline"
                fcb     0,0,0
s_title         fcn     "Drop-down lists"
s_size          fcn     "Size:"
s_look          fcn     "Style:"
s_foot          fcn     "At the foot:"

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
