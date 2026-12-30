; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; cardtest.asm - "Card Test" (2026-12-30; on the test disk only): a graphics
; card that isn't there. It leaves a page behind with a card's table
; (include/tigergl.inc) and starts Boing Ball 3, which knows nothing of it:
;   DM_BLIT     counted, and done by TIGER's software
;   DM_PALETTE  the card's own: red and blue the other way round
;   the rest    "not mine"
; So a blue ball is a program using a card it was not made for.
; tools/check_card.py. The card stays until TIGER starts again.
;----------------------------------------------------------------------
                include "config.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "memmap.inc"
                include "displib.inc"
                include "tigergl.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     0
mod_name        fcs     "Card Test"

app_start       tst     glPage          ; (it is there already)
                bne     as_go
                ldb     #1
                jsr     mm_alloc
                bcs     as_no
                tfr     x,d
                sta     as_pg,pcr
                leay    card,pcr
                ldb     #card_end-card
as_1            lda     ,y+
                sta     ,x+
                decb
                bne     as_1
                lda     as_pg,pcr       ; its addresses: this page's
                clrb
                tfr     d,x
                sta     GL_ENT+1,x
                sta     GL_ENT+3*6+1,x
                sta     glPage
as_go           lda     glPage          ; (the name in the page that stays)
                ldb     #c_name-card
                std     <r6
                clr     <r0L
                jsr     GetFile
as_no           jsr     ErrorBox
                jmp     EnterDeskTop
as_pg           fcb     0

; the page: position-independent, its own data by page
card            fcc     "GL"
                fcb     1
                fcb     3*8             ; (up to DM_FLIP)
                fdb     0               ; +4 how many DM_BLITs
                fcb     0,0
                GL_MINE c_blit-card     ; 96 DM_BLIT
                GL_NOT                  ; 99
                GL_NOT                  ; 102
                GL_NOT                  ; 105
                GL_NOT                  ; 108
                GL_NOT                  ; 111
                GL_MINE c_pal-card      ; 114 DM_PALETTE
                GL_NOT                  ; 117 DM_FLIP

c_blit          pshs    d
                ldd     card+4,pcr
                addd    #1
                std     card+4,pcr
                puls    d
                pshs    a
                lda     glPage
                sta     c_pg,pcr
                clr     glPage
                puls    a
                DM      DM_BLIT
                bra     c_back
c_pal           pshs    b,x             ; one color, or 16 at X
                cmpa    #$FF
                beq     cp_all
                bsr     c_swap
                bra     cp_do
cp_all          pshs    y
                leay    c_buf,pcr
                lda     #16
cp_1            ldb     ,x+
                bsr     c_swap
                stb     ,y+
                deca
                bne     cp_1
                puls    y
                leax    c_buf,pcr
                lda     #$FF
cp_do           pshs    a
                lda     glPage
                sta     c_pg,pcr
                clr     glPage
                puls    a
                DM      DM_PALETTE
                bcs     cp_e
                puls    b,x
                andcc   #$FE
                bra     c_back
cp_e            leas    3,s             ; (X = the error)
                orcc    #1
c_back          pshs    cc,a
                lda     c_pg,pcr
                sta     glPage
                puls    cc,a,pc
; B = R1 G1 B1 R0 G0 B0: red and blue changed over
c_swap          pshs    a,b
                andb    #%00010010      ; green stays
                lda     1,s
                bita    #%00100000
                beq     cs_1
                orb     #%00001000
cs_1            bita    #%00001000
                beq     cs_2
                orb     #%00100000
cs_2            bita    #%00000100
                beq     cs_3
                orb     #%00000001
cs_3            bita    #%00000001
                beq     cs_4
                orb     #%00000100
cs_4            puls    a
                leas    1,s
                rts
c_pg            fcb     0
c_buf           zmb     16
c_name          fcn     "Boing Ball 3"
card_end        equ     *
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
