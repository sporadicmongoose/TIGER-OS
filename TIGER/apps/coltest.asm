; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; coltest.asm - "Color Test" (2026-12-28; on the test disk only): DM_COLOR on
; whatever screen the GUI has: the 16 colours as areas, 8 to a row; under each
; a line across and one down; then the roles: a selected, an ordinary and an
; unavailable item, and a box with its shadow. A key: the deskTop.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "iolib.inc"
                include "displib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "Color Test"

; r2L, r2H, r3, r4, colour or role, kind: rectangles one after another
app_start       leay    c_list,pcr
ct_l            lda     ,y
                cmpa    #$FF
                beq     ct_c
                bsr     ct_box
                bra     ct_l
ct_box          lda     ,y+
                sta     <r2L
                lda     ,y+
                sta     <r2H
                ldd     ,y++
                std     <r3
                ldd     ,y++
                std     <r4
                ldd     ,y++
                DM      DM_COLOR
                rts
ct_c            leay    c_text,pcr      ; the words: ink, behind it, x, baseline
ct_t            lda     ,y
                cmpa    #$FF
                beq     ct_c1
                ldx     1,y
                ldb     #2
                DM      DM_COLOR
                ldd     3,y
                std     <r11
                lda     5,y
                sta     <r1H
                leax    6,y
                stx     <r0
                pshs    y
                jsr     PutString
                puls    y
                leay    6,y
ct_t1           lda     ,y+
                bne     ct_t1
                bra     ct_t
ct_c1           clra                    ; as it was
                ldx     #15
                ldb     #2
                DM      DM_COLOR
                clr     c_n,pcr         ; the 16, from the number
ct_n            lda     c_n,pcr
                ldb     #16             ; the rows: 14 on, 58 on
                bita    #8
                beq     ct_1
                ldb     #60
ct_1            stb     <r2L
                addb    #25
                stb     <r2H
                anda    #7
                ldb     #30
                mul
                addd    #8
                std     <r3
                addd    #25
                std     <r4
                lda     c_n,pcr
                clrb
                DM      DM_COLOR
                lda     <r2H            ; a line across
                adda    #4
                sta     <r2L
                sta     <r2H
                lda     c_n,pcr
                ldb     #1
                DM      DM_COLOR
                adda    #0
                lda     <r2L            ; and one down
                adda    #2
                sta     <r2L
                adda    #8
                sta     <r2H
                ldd     <r3
                std     <r4
                lda     c_n,pcr
                ldb     #1
                DM      DM_COLOR
                inc     c_n,pcr
                lda     c_n,pcr
                cmpa    #16
                blo     ct_n
ct_w            jsr     GetNextChar
                tsta
                beq     ct_w
                jmp     EnterDeskTop
c_n             fcb     0
c_list          fcb     8,105           ; paper
                fdb     0,255
                fcb     15,0
                fcb     106,191         ; the desk
                fdb     0,255
                fcb     3,0
                fcb     118,167         ; a box, its shadow under it
                fdb     14,111
                fcb     DMC_SHADOW,0
                fcb     116,165
                fdb     12,109
                fcb     15,0
                fcb     122,131         ; selected, separator, unavailable
                fdb     16,105
                fcb     DMC_SELECT,0
                fcb     137,137
                fdb     16,105
                fcb     7,1
                fcb     143,152
                fdb     16,105
                fcb     15,0
                fcb     118,165         ; a chart
                fdb     140,155
                fcb     1,0
                fcb     130,165
                fdb     160,175
                fcb     4,0
                fcb     124,165
                fdb     180,195
                fcb     2,0
                fcb     140,165
                fdb     200,215
                fcb     14,0
                fcb     $FF
c_text          fcb     DMC_SELTEXT
                fdb     DMC_SELECT,20
                fcb     129
                fcn     "Selected"
                fcb     0
                fdb     15,20
                fcb     150
                fcn     "Ordinary"
                fcb     DMC_UNAVAIL
                fdb     15,64
                fcb     150
                fcn     "Unavailable"
                fcb     4
                fdb     $FFFF,20
                fcb     161
                fcn     "Red, nothing behind"
                fcb     0
                fdb     $FFFF,16
                fcb     180
                fcn     "Black on the desk"
                fcb     15
                fdb     $FFFF,130
                fcb     180
                fcn     "White on the desk"
                fcb     $FF
                fcb     0,0,0
mod_end         equ     *
