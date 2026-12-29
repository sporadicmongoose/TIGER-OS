; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; pictest.asm - "Picture Test" (2026-12-29; on the test disk only): the Draw
; Library's pictures in far memory: one drawn with nothing on the screen, then
; copied there nine times; a piece of the screen kept in a second one and put
; back elsewhere; how long the nine copies took, in ticks. No room (a stock
; 64K): the error's number. A key: the deskTop.
;----------------------------------------------------------------------
                include "config.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "displib.inc"
                include "draw.inc"

TICKS           equ     $40             ; (the Kernal's, 16 bits)
                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     0
mod_name        fcs     "Picture Test"

app_start       leau    dc,pcr
                DRAW    DR_INIT
                lbcs    fail
                lda     #15
                sta     GC_BG,u
                leax    l_all,pcr
                ldb     #1
                DRAW    DR_CLEAR
                ldx     #61             ; the first picture
                ldy     #45
                clrb
                DRAW    DR_NEWPIC
                lbcs    fail
                sta     p_1,pcr
                sta     GC_PIC,u
                lda     #$FF
                sta     GC_BG,u
                leax    l_box,pcr
                ldb     #1
                DRAW    DR_RECTS
                lda     #6
                sta     GC_FG,u
                leax    l_disc,pcr
                ldb     #1
                DRAW    DR_FARCS
                lda     #1
                sta     GC_FG,u
                leax    l_star,pcr
                ldb     #5
                DRAW    DR_POLY
                lbcs    fail
                clr     GC_FG,u
                leax    l_x,pcr
                ldb     #2
                DRAW    DR_SEGS
                leax    s_txt,pcr       ; text and a number in it
                leay    p_s,pcr
                clrb
                DRAW    DR_TEXT
                lbcs    fail
                lda     #15             ; (on a box of their own)
                sta     GC_BG,u
                ldx     #6809
                leay    p_n,pcr
                ldb     #SET_SUPRESS|SET_LEFTJUST
                DRAW    DR_NUMBER
                lbcs    fail
                clr     GC_PIC,u        ; to the screen, once before the time is
                lda     p_1,pcr         ;   taken: Display Calls is loaded then
                sta     cp+CP_FROM,pcr
                leax    cp,pcr
                DRAW    DR_COPY
                lbcs    fail
                ldd     TICKS
                std     t_0,pcr
                lda     #9
                sta     n,pcr
                leay    l_at,pcr
cl              ldd     ,y++
                std     cp+CP_X,pcr
                ldd     ,y++
                std     cp+CP_Y,pcr
                leax    cp,pcr
                DRAW    DR_COPY
                lbcs    fail
                dec     n,pcr
                bne     cl
                ldd     TICKS
                subd    t_0,pcr
                std     t_0,pcr
                ldx     #100            ; a piece of the screen kept
                ldy     #50
                clrb
                DRAW    DR_NEWPIC
                lbcs    fail
                sta     p_2,pcr
                sta     GC_PIC,u
                leax    cp2,pcr
                DRAW    DR_COPY
                clr     GC_PIC,u
                lda     p_2,pcr
                sta     cp3+CP_FROM,pcr
                leax    cp3,pcr
                DRAW    DR_COPY
                lbcs    fail
                lda     p_1,pcr
                DRAW    DR_FREEPIC
                lbcs    fail
                lda     p_2,pcr
                DRAW    DR_FREEPIC
                lbcs    fail
                ldx     t_0,pcr
                bra     say
fail            leau    dc,pcr          ; the error, with a frame
                clr     GC_PIC,u
                clr     GC_FG,u
                pshs    x
                leax    l_box,pcr
                ldb     #1
                DRAW    DR_RECTS
                puls    x
say             lda     #$FF
                sta     GC_BG,u
                leay    p_t,pcr
                ldb     #SET_SUPRESS|SET_LEFTJUST
                DRAW    DR_NUMBER
key             jsr     GetNextChar
                tsta
                beq     key
                jmp     EnterDeskTop

l_all           fdb     0,0,1000,1000
l_box           fdb     0,0,61,45
l_disc          fdb     3,3,38,38
                fcb     0,0
l_star          fdb     40,6,52,40,27,18,55,18,30,40
l_x             fdb     0,0,60,44,60,0,0,44
l_at            fdb     3,3,70,3,137,5,4,52,71,52,138,55,-20,100,71,101,230,20
cp              fcb     0
                fdb     0,0,61,45,3,3
cp2             fcb     0
                fdb     45,20,100,50,0,0
cp3             fcb     0
                fdb     0,0,100,50,141,120
s_txt           fcn     "Tiger"
p_s             fdb     4,11
p_n             fdb     30,41
p_t             fdb     10,170
p_1             fcb     0
p_2             fcb     0
n               fcb     0
t_0             fdb     0
dc              zmb     GC_SIZE
                fcb     0,0,0
mod_end         equ     *
