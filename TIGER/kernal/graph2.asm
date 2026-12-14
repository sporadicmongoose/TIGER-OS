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
                lbra    k_Rectangle

k_i_RecoverRectangle
                ldx     ,s
                bsr     gi_rect
                stx     ,s
                lbra    k_RecoverRectangle

k_i_ImprintRectangle
                ldx     ,s
                bsr     gi_rect
                stx     ,s
                lbra    k_ImprintRectangle

k_i_FrameRectangle
                ldx     ,s
                bsr     gi_rect
                lda     ,x+
                stx     ,s
                lbra    k_FrameRectangle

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
                lbra    k_BitmapUp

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
                bsr     k_GraphicsString
                jmp     [r0]

;----------------------------------------------------------------------
; GraphicsString: r0 = command stream; r0 is left after the final 0.
;   1 MOVEPENTO x(w) y(b)    2 LINETO x y      3 RECTANGLETO x y
;   5 NEWPATTERN p           6 ESC_PUTSTRING x(w) y(b) string 0
;   7 FRAME_RECTO x y        8 PEN_X_DELTA dx(w)
;   9 PEN_Y_DELTA dy(w)      10 PEN_XY_DELTA dx(w) dy(w)       0 end
;   (0.713) TigerDraw's, for scripts run by TigerDraw (kernal/uidraw.asm,
;   docs/tigerdraw.md): 11 TD_RECTS  12 TD_FRAME  13 TD_GREY  14 TD_IF
;   15 TD_CALL  (0.714) 16 TD_INVERT  17 TD_BITMAP  18 TD_BOX
;----------------------------------------------------------------------
k_GraphicsString
gs_loop         ldx     <r0
                lda     ,x+
                stx     <r0
                tsta
                beq     gs_done
                cmpa    #TD_LAST        ; (0.713: TigerDraw's from 11)
                bhi     gs_loop         ; unknown: ignore
                deca
                lsla
                leay    gs_table,pcr
                ldd     a,y
                jsr     d,y             ; offsets are relative to gs_table
                bra     gs_loop
gs_done         rts

gs_table        fdb     gs_move-gs_table,gs_line-gs_table,gs_rect-gs_table
                fdb     gs_none-gs_table,gs_pat-gs_table,gs_str-gs_table
                fdb     gs_frame-gs_table,gs_dx-gs_table,gs_dy-gs_table
                fdb     gs_dxy-gs_table
                fdb     td_rects-gs_table,td_frame-gs_table,td_grey-gs_table
                fdb     td_if-gs_table,td_call-gs_table
                fdb     td_inv-gs_table,td_bitmap-gs_table,td_box-gs_table

; read x (word) and y (byte) from the stream: D = x, gs_ny = y
gs_coord        ldx     <r0
                ldd     ,x++
                pshs    a
                lda     ,x+
                sta     gs_ny
                puls    a
                stx     <r0
                rts

gs_move         bsr     gs_coord
                std     GraphPenX
                lda     gs_ny
                sta     GraphPenY
gs_none         rts

gs_line         ldd     GraphPenX       ; from the pen ...
                std     <r3
                lda     GraphPenY
                sta     <r11L
                bsr     gs_move         ; ... to the new point, which becomes the pen
                ldd     GraphPenX
                std     <r4
                lda     GraphPenY
                sta     <r11H
                andcc   #~CC_N
                orcc    #CC_C           ; draw
                lbra    k_DrawLine

; r2/r3/r4 = the box between the pen and the point read (sorted)
gs_box          bsr     gs_coord
                cmpd    GraphPenX
                bhs     gb_x
                std     <r3
                ldd     GraphPenX
                std     <r4
                bra     gb_y
gb_x            std     <r4
                ldd     GraphPenX
                std     <r3
gb_y            lda     gs_ny
                cmpa    GraphPenY
                bhs     gb_y2
                sta     <r2L
                lda     GraphPenY
                sta     <r2H
                rts
gb_y2           sta     <r2H
                lda     GraphPenY
                sta     <r2L
                rts

gs_rect         bsr     gs_box
                lbra    k_Rectangle

gs_frame        bsr     gs_box
                lda     #$FF
                lbra    k_FrameRectangle

gs_pat          ldx     <r0
                lda     ,x+
                stx     <r0
                lbra    k_SetPattern

gs_str          bsr     gs_coord
                std     <r11
                lda     gs_ny
                sta     <r1H
                lbra    k_PutString     ; r0 points at the string

gs_dx           ldx     <r0
                ldd     ,x++
                stx     <r0
                addd    GraphPenX
                std     GraphPenX
                rts

gs_dy           ldx     <r0             ; signed word; only the low byte counts
                ldd     ,x++
                stx     <r0
                addb    GraphPenY
                stb     GraphPenY
                rts

gs_dxy          bsr     gs_dx
                bra     gs_dy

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
