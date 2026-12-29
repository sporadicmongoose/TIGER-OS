; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: CC0-1.0
;----------------------------------------------------------------------
; draw.asm - the Draw Library: one record says how, each call only what
; and where. (2026-12-29: the first example of it)
;
; The same routine, "chart", is called twice. Only the record changes: its
; origin moves the second chart, its clip box cuts it off, as a window does.
; C turns the cut on and off; Q goes back to the deskTop.
;----------------------------------------------------------------------
                include "tiger.inc"
                include "draw.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     start
                fdb     0
mod_name        fcs     "Drawing"

start           jsr     UseSystemFont
                lda     #$C0            ; draw on the screen
                sta     <dispBufferOn
                clr     cut,pcr
                leau    dc,pcr
                DRAW    DR_INIT         ; the whole screen, black on white
                bcs     failed          ; (no room for the library: X says)
                bsr     redraw
                leax    redraw,pcr
                stx     recoverVector
                leax    key,pcr
                stx     keyVector
                jmp     MainLoop
failed          ldy     #0              ; X is the code, no name to add
                jsr     ErrorBox
                jmp     EnterDeskTop

key             lda     keyData
                anda    #$DF            ; either case
                cmpa    #'Q'
                lbeq    EnterDeskTop
                cmpa    #'C'
                bne     key_x
                com     cut,pcr
                bra     redraw
key_x           rts

;----------------------------------------------------------------------
; All of the screen. DR_INIT puts the record back as it was, so nothing
; of the last drawing's origin or clip box stays.
;----------------------------------------------------------------------
redraw          leau    dc,pcr
                DRAW    DR_INIT
                lda     #15             ; white paper
                sta     GC_BG,u
                leax    l_all,pcr
                ldb     #1
                DRAW    DR_CLEAR
                lda     #$FF            ; text leaves what is behind it
                sta     GC_BG,u

                ldd     #8              ; the first chart
                std     GC_X,u
                ldd     #20
                std     GC_Y,u
                bsr     chart

                ldd     #132            ; the second: moved by the origin
                std     GC_X,u
                tst     cut,pcr
                beq     whole
                std     GC_L,u          ; the clip box is in screen dots:
                ldd     #196            ;   the origin is not added to it
                std     GC_R,u
whole           bsr     chart

                leau    dc,pcr
                DRAW    DR_INIT
                leax    s_help,pcr
                clrb                    ; up to the 0 byte
                leay    p_help,pcr
                DRAW    DR_TEXT
                rts

; a chart, drawn from 0,0 wherever that is. U = the record
chart           leax    l_frame,pcr
                ldb     #1
                DRAW    DR_RECTS        ; an outline
                leax    l_bars,pcr
                ldb     #4
                DRAW    DR_FILL         ; four bars
                leax    l_line,pcr
                ldb     #4
                DRAW    DR_LINES        ; four points, joined
                leax    s_name,pcr
                clrb
                leay    p_name,pcr
                DRAW    DR_TEXT
                rts

; boxes: x, y, width, height. Points: x, y
l_all           fdb     0,0,2000,1000
l_frame         fdb     0,0,116,120
l_bars          fdb     10,80,16,30
                fdb     36,60,16,50
                fdb     62,70,16,40
                fdb     88,40,16,70
l_line          fdb     18,60,44,40,70,48,96,20
p_name          fdb     8,14            ; text: its left end, on the base line
p_help          fdb     8,170
s_name          fcn     "Sales"
s_help          fcn     "C: cut the second. Q: quit."

cut             fcb     0
dc              zmb     GC_SIZE         ; in near memory, as lists and text

                fcb     0,0,0
mod_end         equ     *
