; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; icon.asm - GEOS icons (high part): DoIcons, and the click handling
; MainLoop uses after the menus.
;
; Icon table (6809 byte order):
;   fcb count  fdb mouse_x  fcb mouse_y      (mouse_x = 0: leave the pointer)
;   per icon: fdb picture  fcb column,row,width,height  fdb routine
;     picture = compacted bitmap for BitmapUp (0 = inactive, not drawn,
;     not clickable); column and width in bytes, row and height in pixels.
; A click flashes the icon (iconSelFlag: ST_FLASH $80 flash, ST_INVERT
; $40 leave it inverted, 0 nothing) and calls its routine with r0L = icon
; number and r0H = $FF for the second click of a double click, else 0.
;----------------------------------------------------------------------

IC_HEAD         equ     4
IC_SIZE         equ     8
ST_FLASH        equ     $80
ST_INVERT       equ     $40

k_DoIcons       ldx     <r0
                stx     iconTab
                lda     ,x
                sta     ic_n
                leax    IC_HEAD,x
                stx     ic_p
                clr     ic_i
di_loop         lda     ic_i
                cmpa    ic_n
                bhs     di_mouse
                ldx     ic_p
                ldd     ,x              ; picture (offset from the app base;
                beq     di_next         ;   0 = inactive icon)
                lbsr    t_rel
                std     <r0
                lda     2,x
                sta     <r1L
                lda     3,x
                sta     <r1H
                lda     4,x
                sta     <r2L
                lda     5,x
                sta     <r2H
                jsr     BitmapUp
di_next         ldx     ic_p
                leax    IC_SIZE,x
                stx     ic_p
                inc     ic_i
                bra     di_loop
di_mouse        ldx     iconTab         ; place the pointer if asked
                ldd     1,x
                beq     di_on
                std     <r11
                ldb     3,x
                clra
                tfr     d,y
                orcc    #CC_C
                jsr     StartMouseMode
di_on           lda     <mouseOn
                ora     #SET_ICONSON
                sta     <mouseOn
                rts

; the box of the icon at X -> r2L/r2H/r3/r4
ic_box          lda     3,x
                sta     <r2L
                adda    5,x
                deca
                sta     <r2H
                ldb     2,x             ; column * 8
                clra
                lslb
                rola
                lslb
                rola
                lslb
                rola
                std     <r3
                ldb     4,x             ; + width * 8 - 1
                clra
                lslb
                rola
                lslb
                rola
                lslb
                rola
                addd    <r3
                subd    #1
                std     <r4
                rts

; ic_click: a press with icons on. C set if it hit an icon.
ic_click        ldx     iconTab
                lda     ,x
                sta     ic_n
                leax    IC_HEAD,x
                stx     ic_p
                clr     ic_i
icc_loop        lda     ic_i
                cmpa    ic_n
                bhs     icc_no
                ldx     ic_p
                ldd     ,x
                beq     icc_next        ; inactive
                bsr     ic_box
                jsr     IsMseInRegion
                tsta
                bne     icc_hit
icc_next        ldx     ic_p
                leax    IC_SIZE,x
                stx     ic_p
                inc     ic_i
                bra     icc_loop
icc_no          andcc   #~CC_C
                rts
icc_hit         lda     iconSelFlag     ; flash or invert
                bita    #ST_FLASH|ST_INVERT
                beq     icc_call
                lda     ov_on
                pshs    a
                tst     db_on           ; a dialog's icons are inside its
                beq     icc_inv         ;   own protected box
                clr     ov_on
icc_inv         jsr     InvertRectangle
                lda     iconSelFlag
                bita    #ST_FLASH
                beq     icc_ov
                lda     #4              ; a few frames, then back
                bsr     k_wait
                ldx     ic_p
                lbsr    ic_box
                jsr     InvertRectangle
icc_ov          puls    a
                sta     ov_on
icc_call        lda     ic_i
                sta     <r0L
                clr     <r0H
                tst     dblClickCount   ; second click in time: double
                beq     icc_first
                lda     #$FF
                sta     <r0H
                clr     dblClickCount
                bra     icc_go
icc_first       lda     dblClkTime      ; (Input panel: double-click speed)
                sta     dblClickCount
icc_go          ldx     ic_p
                ldd     6,x             ; routine (offset from the app base)
                lbsr    t_rel
                tfr     d,x
                jsr     ,x
                orcc    #CC_C
                rts

; wait A frames (interrupts on)
k_wait          adda    <k_ticks+1
wt_loop         cmpa    <k_ticks+1
                bne     wt_loop
                rts

; from the 60 Hz interrupt
ic_tick         tst     dblClickCount
                beq     ict_x
                dec     dblClickCount
                bne     ict_x
                inc     ic_out          ; (it ran out: kernal/mainloop.asm)
ict_x           rts
