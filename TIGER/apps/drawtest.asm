; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; drawtest.asm - "Draw Test" (2026-12-29; on the test disk only): the Draw
; Library's calls, a picture; then a second one through a clip box with its
; own origin, as a window has. A key: on, then the deskTop.
;----------------------------------------------------------------------
                include "config.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "displib.inc"
                include "draw.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     0
mod_name        fcs     "Draw Test"

at              macro                   ; a list's address, how many
                leax    \1,pcr
                ldb     #\2
                endm

app_start       leau    dc,pcr
                DRAW    DR_INIT
                lbcs    fail
                bsr     paper
                bsr     picture
                bsr     key
                leau    dc,pcr          ; again, smaller: the clip box a window
                bsr     paper           ;   would set, everything moved
                lda     #3              ; (cyan all round it)
                sta     GC_FG,u
                at      l_all,1
                DRAW    DR_FILL
                ldd     #44
                std     GC_L,u
                ldd     #200
                std     GC_R,u
                ldd     #30
                std     GC_T,u
                ldd     #140
                std     GC_B,u
                ldd     #20
                std     GC_X,u
                ldd     #14
                std     GC_Y,u
                lda     #15
                sta     GC_BG,u
                at      l_all0,1
                DRAW    DR_CLEAR
                lda     #$FF
                sta     GC_BG,u
                bsr     picture
                leax    t_3,pcr         ; letters cut at both sides
                clrb
                leay    p_4,pcr
                DRAW    DR_TEXT
                bsr     key
                jmp     EnterDeskTop
key             jsr     GetNextChar
                tsta
                beq     key
                rts
paper           lda     #15
                sta     GC_BG,u
                at      l_all,1
                DRAW    DR_CLEAR
                lda     #$FF
                sta     GC_BG,u
                rts

picture         clr     GC_FG,u
                lda     #1
                sta     GC_LW,u
                at      l_frames,2
                DRAW    DR_RECTS
                at      l_fan,7
                DRAW    DR_SEGS
                at      l_star,5
                DRAW    DR_POLY
                lda     #4              ; red
                sta     GC_FG,u
                at      l_disc,1
                DRAW    DR_FARCS
                clr     GC_FG,u
                lda     #3
                sta     GC_LW,u
                at      l_ring,1
                DRAW    DR_ARCS
                at      l_zig,5
                DRAW    DR_LINES
                lda     #1
                sta     GC_LW,u
                lda     #2              ; green
                sta     GC_FG,u
                at      l_pie,1
                DRAW    DR_FARCS
                clr     GC_FG,u
                at      l_bow,3
                DRAW    DR_ARCS
                leax    t_1,pcr
                clrb
                leay    p_1,pcr
                DRAW    DR_TEXT
                lda     #SET_BOLD
                sta     GC_STYLE,u
                leax    t_2,pcr
                ldb     #4
                leay    p_2,pcr
                DRAW    DR_TEXT
                clr     GC_STYLE,u
                ldx     #1984
                ldb     #SET_SUPRESS|40
                leay    p_3,pcr
                DRAW    DR_NUMBER
                lda     #GXF_INVERT
                sta     GC_FUNC,u
                at      l_inv,1
                DRAW    DR_FILL
                lda     #GXF_COPY
                sta     GC_FUNC,u
                lda     #1              ; a picture of its own: blue, then
                sta     GC_FG,u         ;   white on black
                leax    l_im,pcr
                leay    b_im,pcr
                sty     IM_DATA,x
                DRAW    DR_IMAGE
                ldd     #15*256+0
                std     GC_FG,u
                ldd     #152
                std     IM_X,x
                ldd     #146
                std     IM_Y,x
                DRAW    DR_IMAGE
                ldd     #0*256+$FF
                std     GC_FG,u
                leax    l_cp,pcr        ; the star, copied beside it
                DRAW    DR_COPY
                rts
fail            jsr     ErrorBox
                jmp     EnterDeskTop

l_all           fdb     0,0,1000,1000
l_frames        fdb     2,2,252,188
                fdb     5,5,246,182
l_fan           fdb     12,12,100,12,12,12,100,24,12,12,100,38,12,12,100,56
                fdb     12,12,72,60,12,12,40,60,12,12,12,60
l_star          fdb     40,70,60,124,12,90,68,90,20,124
l_disc          fdb     84,72,48,48
                fcb     0,0
l_ring          fdb     140,68,100,56
                fcb     0,0
l_pie           fdb     160,78,60,36
                fcb     32,160
l_bow           fdb     112,12,120,60
                fcb     0,127
                fdb     124,22,96,60
                fcb     0,127
                fdb     136,32,72,60
                fcb     16,96
l_zig           fdb     12,150,40,132,68,150,96,132,124,150
l_inv           fdb     30,140,110,40
l_im            fdb     0,2,152,128,16,16
b_im            fdb     $07E0,$1FF8,$3FFC,$7FFE,$799E,$F99F,$FFFF,$FFFF
                fdb     $FFFF,$EFF7,$E7E7,$73CE,$381C,$1FF8,$0FF0,$03C0
l_cp            fcb     0
                fdb     12,70,57,55,185,122
t_1             fcn     "Lines, shapes and text by one record."
p_1             fdb     14,166
t_2             fcc     "Bold, cut short"
l_all0          fdb     -100,-100,1000,1000
t_3             fcn     "MWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMW"
p_4             fdb     1,120
p_2             fdb     14,178
p_3             fdb     60,178
dc              zmb     GC_SIZE
                fcb     0,0,0
mod_end         equ     *
