;----------------------------------------------------------------------
; mouse.asm - pointer and the default input driver (Level 1)
;
; Input driver: right joystick, "push to move". Each frame the stick is
; read with two comparisons per axis (left/centre/right, up/centre/down).
; While it is pushed the pointer starts at m_min and speeds up by m_acc
; per frame to m_max (speeds in 1/16 pixel per frame), so a tap moves one
; pixel. Button: right fire button.
;
; Pointer: Classic arrow with halo, 8 pre-shifted images (pointer.inc),
; drawn from the 60 Hz interrupt with a save-under. Kernal drawing calls
; first hide it (m_hide) and hold it hidden; the main loop releases it
; (m_release) when idle, and the next frame draws it again.
;
; GEOS variables: mouseXPos (word), mouseYPos, mouseData (bit 7 set =
; button up), pressFlag (MOUSE_BIT set when the button changes).
;----------------------------------------------------------------------

JOY_LO          equ     20              ; zone thresholds on the 0-63 scale
JOY_HI          equ     44
MOUSE_BIT       equ     %00100000       ; pressFlag: button changed

; start-up: pointer in the middle, enabled, default speeds
m_init          lda     #$80            ; GEOS default: icons flash when clicked
                sta     iconSelFlag
                ldd     #128
                std     <mouseXPos
                lda     #96
                sta     <mouseYPos
                lda     #$80
                sta     <mouseData
                sta     <m_on
                clr     <pressFlag
                clr     <m_drawn
                clr     <m_hold
                clr     <m_speed
                clr     <m_fx
                clr     <m_fy
                lda     #16             ; 1 pixel per frame
                sta     <m_min
                lda     #2
                sta     <m_acc
                lda     #96             ; 6 pixels per frame
                sta     <m_max
                rts

; MouseUp: show the pointer; MouseOff: hide it and stop tracking
k_MouseUp       lda     #$80
                sta     <m_on
                rts
k_MouseOff      lbsr    m_hide
                clr     <m_on
                rts

; ClearMouseMode: reset mouse mode (hide pointer and turn tracking off)
k_ClearMouseMode
                clr     <m_on
                lbra    m_hide

; StartMouseMode: C set = place the pointer at r11 (x), Y register low byte (y)
k_StartMouseMode
                bcc     smm_on
                ldd     <r11
                std     <mouseXPos
                tfr     y,d
                stb     <mouseYPos
smm_on          ldx     #ml_click       ; GEOS: mouseVector = CheckClickPos
                stx     mouseVector
                clr     <pressFlag
                lda     #$80
                sta     <m_on
                rts

;----------------------------------------------------------------------
; Pointer priority: Kernal drawing never takes the pointer off the screen.
; Around each screen row it writes, a routine calls m_rb (B = row) before
; and m_re after. If the pointer covers that row, m_rb puts back that
; row's background bytes and m_re saves the new background and redraws
; the pointer's row at once, so the pointer is missing from one line for
; a few microseconds at most. IRQs are masked between m_rb and m_re.
; Both keep all registers; m_re restores the CC saved by m_rb.
;----------------------------------------------------------------------
m_rb            pshs    d,x,u
                tfr     cc,a
                sta     <m_cc
                orcc    #CC_I
                clr     <m_ron
                                        ; g_spn/g_span: the bytes the caller
                                        ;   will write, if it knows (else 0)
                tst     <m_drawn
                beq     rb_ov
                ldx     <g_base         ; drawing on the back screen only:
                cmpx    #SCREEN         ;   the pointer is not involved
                bne     rb_ov
                subb    <m_top
                blo     rb_ov
                cmpb    <m_rows
                bhs     rb_ov
                stb     <m_ri
                inc     <m_ron
                bsr     m_rowxu
                lda     ,u
                sta     ,x
                tst     <m_cols
                beq     rb_ov
                lda     1,u
                sta     1,x
rb_ov           clr     ov_row          ; protected rectangle (an open dialog)
                tst     ov_on
                beq     rb_x
                ldx     <g_base
                cmpx    #SCREEN
                bne     rb_x
                ldb     1,s             ; the row
                cmpb    ov_top
                blo     rb_x
                cmpb    ov_bot
                bhi     rb_x
                lda     ov_c0           ; columns to look after: the protected
                sta     ov_e0           ;   ones, cut to the caller's span
                lda     ov_c1
                sta     ov_e1
                lda     <g_spn
                beq     rb_ove
                lda     <g_span+1       ; first column of the span
                anda    #SCR_BPR-1
                cmpa    ov_e0
                bls     rb_o1
                sta     ov_e0
rb_o1           adda    <g_spn          ; last column of the span
                deca
                cmpa    ov_e1
                bhs     rb_o2
                sta     ov_e1
rb_o2           lda     ov_e0
                cmpa    ov_e1
                bhi     rb_x            ; no overlap: nothing to do
rb_ove          inc     ov_row
                lda     #SCR_BPR        ; save the protected bytes of this row
                mul
                addd    #SCREEN
                addb    ov_e0
                adca    #0
                tfr     d,x
                stx     ov_rowx
                ldu     #OV_BUF
                ldb     ov_e1
                subb    ov_e0
                incb
rb_ovc          lda     ,x+
                sta     ,u+
                decb
                bne     rb_ovc
                lbsr    ov_under        ; and show what lies underneath, so
                                        ;   read-modify-write drawing works
rb_x            puls    d,x,u,pc

; X = screen address and U = save-under address of pointer row m_ri
m_rowxu         ldb     <m_ri
                lda     #SCR_BPR
                mul
                addd    <m_addr
                tfr     d,x
                ldb     <m_ri
                lslb
                ldu     #M_SAVE
                leau    b,u
                rts

m_re            pshs    d,x,y,u
                ldb     <g_spn          ; front and back: copy this row's
                beq     re_ptr          ;   new bytes to the back screen
                tst     <g_mir          ;   (pointer not yet redrawn)
                beq     re_ptr
                ldx     <g_span
                leau    BACKBUF-SCREEN,x
re_cp           lda     ,x+
                sta     ,u+
                decb
                bne     re_cp
re_ptr          tst     ov_row          ; protected bytes: what was written
                beq     re_ptr2         ;   there goes to the back screen,
                clr     ov_row          ;   the dialog's pixels come back
                lbsr    ov_fix
re_ptr2         tst     <m_ron
                beq     re_x
                bsr     m_rowxu
                ldb     <m_ri
                lslb
                lslb
                ldy     <m_img
                leay    b,y
                lda     ,x              ; new background, then halo and arrow
                sta     ,u
                ora     ,y
                ldb     2,y
                comb
                pshs    b
                anda    ,s+
                sta     ,x
                tst     <m_cols
                beq     re_x
                lda     1,x
                sta     1,u
                ora     1,y
                ldb     3,y
                comb
                pshs    b
                anda    ,s+
                sta     1,x
re_x            clr     <g_spn          ; (spans are per row)
                puls    d,x,y,u
                pshs    a
                lda     <m_cc
                tfr     a,cc
                puls    a,pc

;----------------------------------------------------------------------
; Protected rectangle: while a dialog is open its pixels on the front
; screen cannot be drawn over. ov_set: r2L/r2H rows, r3/r4 columns;
; ov_clear before recovering the area.
;----------------------------------------------------------------------
ov_set          pshs    d,y
                lda     <r2L
                sta     ov_top
                lda     <r2H
                sta     ov_bot
                ldd     <r3
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     ov_c0
                ldd     <r4
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     ov_c1
                ldb     <r3L
                andb    #7
                leay    g_lmask,pcr
                lda     b,y
                sta     ov_lm
                ldb     <r4L
                andb    #7
                leay    g_rmask,pcr
                lda     b,y
                sta     ov_rm
                ldb     ov_c0
                cmpb    ov_c1
                bne     ovs_on
                anda    ov_lm           ; one byte wide: both masks
                sta     ov_lm
                sta     ov_rm
ovs_on          lda     #1
                sta     ov_on
                puls    d,y,pc

ov_clear        clr     ov_on
                rts

; before a row write: put the back screen's pixels into the protected
; bits of the row's front bytes (the dialog's own pixels are in OV_BUF)
ov_under        pshs    d,x
                ldx     ov_rowx
                ldb     ov_e0
                stb     ov_i
ovu_loop        lda     #$FF
                ldb     ov_i
                cmpb    ov_c1
                bne     ovu_l
                anda    ov_rm
ovu_l           cmpb    ov_c0
                bne     ovu_m
                anda    ov_lm
ovu_m           sta     ov_mask         ; front = (front AND NOT m) OR (back AND m)
                coma
                anda    ,x
                sta     ov_tmp
                lda     BACKBUF-SCREEN,x
                anda    ov_mask
                ora     ov_tmp
                sta     ,x+
                inc     ov_i
                ldb     ov_i
                cmpb    ov_e1
                bls     ovu_loop
                puls    d,x,pc

; after a row write: protected bytes that the caller wrote go to the back
; screen; then the saved dialog pixels are put back on the front
ov_fix          ldx     ov_rowx
                ldu     #OV_BUF
                ldb     ov_e0
                stb     ov_i
ovf_loop        lda     #$FF            ; mask of protected bits in this byte
                ldb     ov_i
                cmpb    ov_c1
                bne     ovf_l
                anda    ov_rm
ovf_l           cmpb    ov_c0
                bne     ovf_m
                anda    ov_lm
ovf_m           sta     ov_mask
                coma                    ; back = (back AND NOT m) OR (front AND m)
                anda    BACKBUF-SCREEN,x
                sta     ov_tmp
                lda     ,x
                anda    ov_mask
                ora     ov_tmp
                sta     BACKBUF-SCREEN,x
ovf_rest        lda     ov_mask         ; front = (front AND NOT m) OR (saved AND m)
                coma
                anda    ,x
                sta     ov_tmp
                lda     ,u+
                anda    ov_mask
                ora     ov_tmp
                sta     ,x+
                inc     ov_i
                ldb     ov_i
                cmpb    ov_e1
                bls     ovf_loop
                rts

; m_row: B = row. For routines that write a single row: call it before
; anything is pushed; it does m_rb and makes the routine's final RTS
; pass through m_re on the way back to its caller.
m_row           lbsr    g_setbuf
                lbsr    m_rb
                pshs    d
                ldd     2,s             ; where to continue in the routine
                std     <m_jmp
                ldd     #m_ret
                std     2,s             ; the routine will return to m_ret
                puls    d
                jmp     [m_jmp]
m_ret           lbsr    m_re
                rts

; m_hide: A = first row, B = last row the caller is about to draw on.
; Holds the pointer still until m_release, and takes it off the screen
; only if it covers one of those rows, so drawing elsewhere never makes
; it flicker.
m_hide          pshs    cc,d,x,u
                orcc    #CC_I
                lda     #1
                sta     <m_hold
                tst     <m_drawn
                beq     mh_x
                lda     <m_top          ; overlap if first <= ptr bottom
                adda    <m_rows         ;   and last >= ptr top
                deca
                cmpa    1,s
                blo     mh_x
                lda     2,s
                cmpa    <m_top
                blo     mh_x
                bsr     m_restore
                clr     <m_drawn
mh_x            puls    cc,d,x,u,pc

; m_release: called by the main loop when idle
; If the pointer was taken off, it is drawn again straight away rather
; than at the next frame, so it is gone only while the caller drew.
m_release       pshs    cc,d,x,y,u
                orcc    #CC_I
                clr     <m_hold
                tst     <m_on
                bpl     mrl_x
                tst     <m_drawn
                bne     mrl_x
                lbsr    m_draw
                lda     #1
                sta     <m_drawn
mrl_x           puls    cc,d,x,y,u,pc

; put back what the pointer covered
m_restore       ldx     <m_addr
                ldu     #M_SAVE
                ldb     <m_rows
mr_loop         lda     ,u+
                sta     ,x
                lda     ,u+
                tst     <m_cols
                beq     mr_one
                sta     1,x
mr_one          leax    SCR_BPR,x
                decb
                bne     mr_loop
                rts

;----------------------------------------------------------------------
; m_irq: called every frame from the VSYNC interrupt
;----------------------------------------------------------------------
m_irq           tst     <m_on
                bpl     mi_x
                bsr     m_read
                tst     <m_hold
                bne     mi_x
                lda     <m_moved
                ora     <m_drawn
                beq     mi_draw         ; not drawn yet
                tst     <m_moved
                beq     mi_x            ; drawn and still: nothing to do
                tst     <m_drawn
                beq     mi_draw
                bsr     m_restore
mi_draw         lbsr    m_draw
                lda     #1
                sta     <m_drawn
mi_x            rts

; read the stick and button, move the pointer; m_moved set if it moved
m_read          clr     <m_moved
                lda     #$FF            ; button: no keyboard column selected
                sta     PIA0_DB
                lda     PIA0_DA
                lsra                    ; PA0 (low = right button down) -> C
                lda     #0              ; (LDA keeps C; CLRA would clear it)
                rora                    ; -> bit 7 set = button up
                cmpa    <mouseData
                beq     mr_axes
                sta     <mouseData
                lda     <pressFlag
                ora     #MOUSE_BIT
                sta     <pressFlag
mr_axes         clra                    ; right X: mux 0
                lbsr    m_zone
                stb     <m_dx
                lda     #1              ; right Y: mux 1
                lbsr    m_zone
                stb     <m_dy
                lda     <m_dx
                ora     <m_dy
                bne     mr_push
                clr     <m_speed        ; released: stop
                clr     <m_fx
                clr     <m_fy
                rts
mr_push         lda     <m_speed        ; accelerate
                bne     mr_acc
                lda     <m_min
                bra     mr_spd
mr_acc          adda    <m_acc
                bcs     mr_cap
                cmpa    <m_max
                bls     mr_spd
mr_cap          lda     <m_max
mr_spd          sta     <m_speed
                ldb     <m_dx           ; x
                beq     mr_y
                lda     <m_fx
                adda    <m_speed
                tfr     a,b
                anda    #15
                sta     <m_fx
                lsrb
                lsrb
                lsrb
                lsrb                    ; whole pixels this frame
                beq     mr_y
                stb     <m_tmp
                lda     #1
                sta     <m_moved
                tst     <m_dx
                bmi     mr_left
                clra
                addd    <mouseXPos      ; B = pixels, A = 0
                cmpd    #SCR_WIDTH-1
                bls     mr_sx
                ldd     #SCR_WIDTH-1
                bra     mr_sx
mr_left         ldd     <mouseXPos
                subb    <m_tmp
                sbca    #0
                bmi     mr_l1
                cmpd    #1
                bge     mr_sx
mr_l1           ldd     #1
mr_sx           std     <mouseXPos
mr_y            ldb     <m_dy           ; y
                beq     mr_done
                lda     <m_fy
                adda    <m_speed
                tfr     a,b
                anda    #15
                sta     <m_fy
                lsrb
                lsrb
                lsrb
                lsrb
                beq     mr_done
                lda     #1
                sta     <m_moved
                lda     <mouseYPos
                tst     <m_dy
                bmi     mr_up
                pshs    b
                adda    ,s+
                bcs     mr_ybot
                cmpa    #SCR_HEIGHT-1
                bls     mr_sy
mr_ybot         lda     #SCR_HEIGHT-1
                bra     mr_sy
mr_up           pshs    b
                suba    ,s+
                bcs     mr_ytop
                cmpa    #1
                bhs     mr_sy
mr_ytop         lda     #1
mr_sy           sta     <mouseYPos
mr_done         rts

; m_zone: A = mux address (bit 0 -> CA2, bit 1 -> CB2) -> B = -1, 0 or 1
m_zone          ldb     PIA0_CA
                andb    #$F7
                bita    #1
                beq     mz_a
                orb     #8
mz_a            stb     PIA0_CA
                ldb     PIA0_CB
                andb    #$F7
                bita    #2
                beq     mz_b
                orb     #8
mz_b            stb     PIA0_CB
                ldb     PIA1_DA         ; DAC = low threshold (keep bits 1-0)
                andb    #3
                orb     #JOY_LO*4
                stb     PIA1_DA
                nop
                nop
                ldb     PIA0_DA
                bpl     mz_neg          ; stick below the low threshold
                ldb     PIA1_DA
                andb    #3
                orb     #JOY_HI*4
                stb     PIA1_DA
                nop
                nop
                ldb     PIA0_DA
                bmi     mz_pos          ; stick at or above the high threshold
                clrb
                rts
mz_neg          ldb     #-1
                rts
mz_pos          ldb     #1
                rts

; draw the pointer at (mouseXPos, mouseYPos), saving what it covers
m_draw          ldd     <mouseXPos      ; origin = hot spot - 1
                subd    #1
                pshs    b
                andb    #7              ; shift -> image (40 bytes per shift)
                lda     #40
                mul
                leay    m_image,pcr
                leay    d,y
                sty     <m_img
                puls    b
                lsrb
                lsrb
                lsrb                    ; byte column 0-31
                clr     <m_cols
                cmpb    #SCR_BPR-1
                beq     md_one
                inc     <m_cols         ; two columns unless at the right edge
md_one          pshs    b
                ldb     <mouseYPos
                decb
                stb     <m_tmp
                stb     <m_top
                lda     #SCR_HEIGHT     ; rows that fit: min(10, 192 - top)
                suba    <m_tmp
                cmpa    #10
                bls     md_rows
                lda     #10
md_rows         sta     <m_rows
                lda     #SCR_BPR
                mul                     ; B = top row
                addd    #SCREEN
                addb    ,s+
                adca    #0
                tfr     d,x
                stx     <m_addr
                ldu     #M_SAVE
                lda     <m_rows
                sta     <m_tmp
md_loop         lda     ,x              ; save, then halo white and arrow black
                sta     ,u+
                ora     ,y
                ldb     2,y
                comb
                pshs    b
                anda    ,s+
                sta     ,x
                lda     1,x
                sta     ,u+
                tst     <m_cols
                beq     md_next
                ora     1,y
                ldb     3,y
                comb
                pshs    b
                anda    ,s+
                sta     1,x
md_next         leax    SCR_BPR,x
                leay    4,y
                dec     <m_tmp
                bne     md_loop
                rts

                include "pointer.inc"

;----------------------------------------------------------------------
; GEOS Sprite compatibility routines (sprites 0-7)
;----------------------------------------------------------------------
k_DrawSprite    ldb     <r3L
                andb    #7
                lslb
                lslb
                lslb
                lslb
                lslb
                lslb                    ; B = sprite * 64
                clra
                leax    spr_data,pcr
                leax    d,x
                ldy     <r4
                ldb     #63
ds_lp           lda     ,y+
                sta     ,x+
                decb
                bne     ds_lp
                rts

k_PosSprite     ldb     <r3L
                andb    #7
                aslb
                addb    <r3L            ; B = sprite * 3
                clra
                leax    spr_pos,pcr
                leax    d,x
                ldd     <r4
                std     ,x
                lda     <r5L
                sta     2,x
                rts

k_EnablSprite   ldb     <r3L
                andb    #7
                lda     #1
es_shift        tstb
                beq     es_set
                asla
                decb
                bra     es_shift
es_set          ora     spr_enab,pcr
                sta     spr_enab,pcr
                rts

k_DisablSprite  ldb     <r3L
                andb    #7
                lda     #1
ds_shift        tstb
                beq     ds_clr
                asla
                decb
                bra     ds_shift
ds_clr          coma
                anda    spr_enab,pcr
                sta     spr_enab,pcr
                rts

spr_enab        fcb     0
spr_pos         zmb     24              ; 8 sprites * 3 bytes (X word, Y byte)
spr_data        zmb     512             ; 8 sprites * 64 bytes
