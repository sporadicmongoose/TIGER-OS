; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; dmtest.asm - "DM Test" (2026-12-19; the test disk only): the Display
; manager's calls (include/displib.inc) drawn once, for a look:
;  - top left: DM_FILL with a pattern of its own;
;  - top right: stripes, then DM_SCROLL up 6 rows (the gap: the pattern);
;  - middle: an arrow by DM_BLIT at an odd x in each mode (copy, black
;    only, through a mask), over a grey band;
;  - right of them: the first arrow read back (DM_READ) and drawn again;
;    a black square at the far right if the read matched the arrow;
;  - bottom: the arrow clipped to byte columns 5-6 (r5).
; Then EnterDeskTop after a while or a key.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "iolib.inc"
                include "displib.inc"

k_ticks         equ     $40
HOLD            equ     600

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "DM Test"

app_start       lda     #2              ; a grey band behind the arrows
                jsr     SetPattern
                lda     #64
                sta     <r2L
                lda     #111
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                lda     #20             ; DM_FILL: its own pattern
                sta     <r2L
                lda     #59
                sta     <r2H
                ldd     #8
                std     <r3
                ldd     #119
                std     <r4
                leax    my_pat,pcr
                DM      DM_FILL
                lda     #1              ; stripes, then scrolled up 6
                jsr     SetPattern
                lda     #20
                sta     <r2L
                lda     #59
                sta     <r2H
                ldd     #136
                std     <r3
                ldd     #247
                std     <r4
                leax    stripes,pcr
                DM      DM_FILL
                lda     #0              ; (the gap: white)
                jsr     SetPattern
                lda     #6
                DM      DM_SCROLL
                ldd     #0              ; the whole screen
                std     <r5
                lda     #3              ; the arrow: 3 bytes x 16 rows
                sta     <r1L
                lda     #16
                sta     <r1H
                lda     #72
                sta     <r2L
                ldd     #13             ; copy
                std     <r3
                leax    arrow,pcr
                clrb
                DM      DM_BLIT
                ldd     #45             ; black only
                std     <r3
                leax    arrow,pcr
                ldb     #1
                DM      DM_BLIT
                ldd     #77             ; through the mask
                std     <r3
                leax    arrow,pcr
                leau    amask,pcr
                ldb     #2
                DM      DM_BLIT
                ldd     #13             ; the first read back
                std     <r3
                leax    rbuf,pcr
                DM      DM_READ
                ldd     #141            ;   and drawn again
                std     <r3
                leax    rbuf,pcr
                clrb
                DM      DM_BLIT
                leax    rbuf,pcr        ; did it match? (the copy's white
                leay    arrow,pcr       ;   where clear: equal byte for byte)
                ldb     #48
dt_cmp          lda     ,x+
                cmpa    ,y+
                bne     dt_bad
                decb
                bne     dt_cmp
                lda     #1              ; yes: a black square
                jsr     SetPattern
                lda     #72
                sta     <r2L
                lda     #87
                sta     <r2H
                ldd     #232
                std     <r3
                ldd     #247
                std     <r4
                jsr     Rectangle
dt_bad          leax    clip,pcr        ; clipped to byte columns 5-6
                stx     <r5
                lda     #140
                sta     <r2L
                ldd     #36
                std     <r3
                leax    arrow,pcr
                clrb
                DM      DM_BLIT
                ldd     #0
                std     <r5
                ldd     <k_ticks        ; a while, or a key
                addd    #HOLD
                std     t_end,pcr
dt_w            jsr     GetNextChar
                tsta
                bne     dt_x
                ldd     <k_ticks
                subd    t_end,pcr
                bmi     dt_w
dt_x            jmp     EnterDeskTop

t_end           fdb     0
my_pat          fcb     $81,$42,$24,$18,$18,$24,$42,$81   ; crosses
stripes         fcb     $FF,$00,$FF,$00,$00,$FF,$00,$00
clip            fcb     0,191,5,6
arrow           fcb     $FF,$FF,$00,$C0,$00,$00,$A0,$00,$00,$90,$00,$00
                fcb     $88,$00,$00,$84,$00,$00,$82,$00,$00,$81,$FF,$FF
                fcb     $81,$FF,$FF,$82,$00,$00,$84,$00,$00,$88,$00,$00
                fcb     $90,$00,$00,$A0,$00,$00,$C0,$00,$00,$FF,$FF,$00
amask           fcb     $FF,$FF,$00,$FF,$00,$00,$FF,$80,$00,$FF,$C0,$00
                fcb     $FF,$E0,$00,$FF,$F0,$00,$FF,$F8,$00,$FF,$FF,$FF
                fcb     $FF,$FF,$FF,$FF,$F8,$00,$FF,$F0,$00,$FF,$E0,$00
                fcb     $FF,$C0,$00,$FF,$80,$00,$FF,$00,$00,$FF,$FF,$00
rbuf            zmb     48
mod_end         equ     *
