; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; graph2.asm - inline variants, GraphicsString, TestPoint (high part)
;
; Inline data follows the JSR, as in GEOS, in 6809 byte order (words high
; byte first, like everything in memory on TIGER):
;   i_Rectangle, i_RecoverRectangle, i_ImprintRectangle:
;       fcb top,bottom  fdb left,right
;   i_FrameRectangle: the same, then fcb pattern
;   i_BitmapUp: fdb data  fcb column,row,width,height
;   i_PutString: fdb x  fcb y  then the string and a 0
;   i_GraphicsString: the command stream (ends with 0)
;----------------------------------------------------------------------

; X = inline data -> r2L, r2H, r3, r4
gi_rect         lda     ,x+
                sta     <r2L
                lda     ,x+
                sta     <r2H
                ldd     ,x++
                std     <r3
                ldd     ,x++
                std     <r4
                rts

k_i_Rectangle   ldx     ,s
                bsr     gi_rect
                stx     ,s              ; return past the data
                jmp     Rectangle

k_i_RecoverRectangle
                ldx     ,s
                bsr     gi_rect
                stx     ,s
                jmp     RecoverRectangle

k_i_ImprintRectangle
                ldx     ,s
                bsr     gi_rect
                stx     ,s
                jmp     ImprintRectangle

k_i_FrameRectangle
                ldx     ,s
                bsr     gi_rect
                lda     ,x+
                stx     ,s
                jmp     FrameRectangle

k_i_BitmapUp    ldx     ,s
                ldd     ,x++
                std     <r0
                lda     ,x+
                sta     <r1L
                lda     ,x+
                sta     <r1H
                lda     ,x+
                sta     <r2L
                lda     ,x+
                sta     <r2H
                stx     ,s
                jmp     BitmapUp

k_i_PutString   puls    x               ; the data; we return after the string
                ldd     ,x++
                std     <r11
                lda     ,x+
                sta     <r1H
                stx     <r0
                lbsr    k_PutString     ; leaves r0 after the terminator
                jmp     [r0]

k_i_GraphicsString
                puls    x
                stx     <r0
                lbsr    k_GraphicsString
                jmp     [r0]

;----------------------------------------------------------------------
; TestPoint: r3 = x, r11L = row -> C = pixel (set = black), without
; the pointer
;----------------------------------------------------------------------
k_TestPoint     ldd     #SCREEN
                std     <g_base
                ldb     <r11L
                lbsr    m_rb            ; the row as it is under the pointer
                lbsr    g_row
                bsr     tp_bit
                pshs    cc
                lbsr    m_re
                puls    cc,pc
; X = row: C = GEOS pixel at r3 (screen bit 0 = black)
tp_bit          ldd     <r3
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                abx
                ldb     <r3L
                andb    #7
                leay    g_bit,pcr
                lda     b,y
                anda    ,x
                bne     tp_white
                orcc    #CC_C
                rts
tp_white        andcc   #~CC_C
                rts
