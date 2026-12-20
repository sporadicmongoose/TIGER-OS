; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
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
m_init          lbsr    m_mkimg         ; the arrow's 8 shifts
                lda     #$80            ; GEOS default: icons flash when clicked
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
; m_on is GEOS's mouseOn: only bit 7 is the pointer's (bits 6 and 5 say
; the menus and icons are on: a store of $80 here once switched the menus
; off whenever the deskTop drew its drive icons)
k_MouseUp       lda     <m_on
                ora     #SET_MSE_ON
                sta     <m_on
                rts
k_MouseOff      lbsr    m_hide
                lda     <m_on
                anda    #~SET_MSE_ON
                sta     <m_on
                rts

; ClearMouseMode: reset mouse mode (hide pointer and turn tracking off)
k_ClearMouseMode
                lda     <m_on
                anda    #~SET_MSE_ON
                sta     <m_on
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
                lda     <m_on
                ora     #SET_MSE_ON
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
                tfr     b,a             ; (2026-12-20: the row to the video
                jsr     g_dirty         ;   driver's DvDirty, IRQs held)
                clr     <m_ron
                                        ; g_spn/g_span: the bytes the caller
                                        ;   will write, if it knows (else 0)
                tst     <m_drawn
                beq     rb_ov
                subb    <m_top
                blo     rb_ov
                cmpb    <m_rows
                bhs     rb_ov
                stb     <m_ri
                inc     <m_ron
                lbsr    m_rowxu
                lda     ,u
                sta     ,x
                tst     <m_cols
                beq     rb_ov
                lda     1,u
                sta     1,x
rb_ov           clr     ov_row          ; protected rectangle (an open dialog)
                tst     ov_on
                beq     rb_x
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
                ldb     1,s
                lbsr    ov_ubase        ; (where the row lies under the box)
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

; g_dirty (2026-12-20: DvDirty hook): A = first row, B = last row of the
; 1-bit screen written, called with IRQs held so the driver's 60 Hz work
; can't convert a row half written. An RTS until a video driver that
; shows the 1-bit screen another way (the GIME's 256 x 192 x 4) writes a
; JMP over it ($7E and the address); it puts the RTS ($39) back when it
; stops. The routine keeps every register and CC.
g_dirty         rts
                fdb     0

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
re_ptr          tst     ov_row          ; protected bytes: what was written
                beq     re_ptr2         ;   there goes under the box,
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

; before a row write: put the pixels under the box (its save-under
; entry; none kept: the box's own) into the protected bits of the row's
; bytes (the box's own pixels are in OV_BUF)
ov_under        pshs    d,x,y
                ldy     ov_ux
                beq     ovu_x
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
                lda     ,y+
                anda    ov_mask
                ora     ov_tmp
                sta     ,x+
                inc     ov_i
                ldb     ov_i
                cmpb    ov_e1
                bls     ovu_loop
ovu_x           puls    d,x,y,pc

; after a row write: protected bytes that the caller wrote go under the
; box (its entry; none kept: they are lost); then the box's own pixels
; are put back
ov_fix          ldx     ov_rowx
                ldy     ov_ux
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
                cmpy    #0
                beq     ovf_rest
                coma                    ; under = (under AND NOT m) OR (front AND m)
                anda    ,y
                sta     ov_tmp
                lda     ,x
                anda    ov_mask
                ora     ov_tmp
                sta     ,y+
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

; TempHideMouse (GEOS 128, $C2D7; 2026-11-07): the pointer and
; the dragged icon (sprite 1) off the screen before a program draws there
; itself; the pointer comes back when the main loop is idle (m_release),
; the icon when it next moves. Keeps A, B, X (GEOS: destroys a, x).
; HideOnlyMouse (GEOS 128, Apple II GEOS; 0.522): the pointer alone off
; the screen until the main loop is idle (TempHideMouse also takes off
; a dragged icon)
k_HideOnlyMouse pshs    cc,d,x,y,u
                clra
                ldb     #SCR_HEIGHT-1
                bsr     m_hide
                puls    cc,d,x,y,u,pc
k_TempHideMouse pshs    cc,d,x,y,u
                clra
                ldb     #SCR_HEIGHT-1
                bsr     m_hide
                orcc    #CC_I
                tst     spr_drawn,pcr
                beq     thm_x
                lbsr    spr_restore
                clr     spr_drawn,pcr
thm_x           puls    cc,d,x,y,u,pc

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

; m_dty: the pointer's rows to g_dirty (keeps D)
m_dty           pshs    d
                lda     <m_top
                tfr     a,b
                addb    <m_rows
                decb
                lbsr    g_dirty
                puls    d,pc

; put back what the pointer covered
m_restore       bsr     m_dty           ; (2026-12-20: DvDirty)
                ldx     <m_addr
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
                tst     joyPort         ; (the left joystick: PA1, 0.6)
                beq     mr_rb
                lsra
mr_rb           lsra                    ; PA0 (low = right button down) -> C
                lda     #0              ; (LDA keeps C; CLRA would clear it)
                rora                    ; -> bit 7 set = button up
                tst     kmsOn           ; the keyboard mouse's button too
                beq     mr_b
                pshs    a
                lda     kmsKeys+4
                bsr     m_kh
                puls    a
                beq     mr_b
                clra
mr_b            cmpa    <mouseData
                beq     mr_axes
                sta     <mouseData
                lda     <pressFlag
                ora     #MOUSE_BIT
                sta     <pressFlag
mr_axes         ldx     msDrvV          ; (0.717) a reader of its own (the
                beq     mr_ax0          ;   hi-res interface: Start-up's); it
                jmp     ,x              ;   places the pointer, sets m_moved
mr_ax0          lda     PIA0_CA         ; (0.602) the mux lines kept: they are
                ldb     PIA0_CB         ;   the sound's source too (the Speech/
                pshs    d               ;   Sound Cartridge's: Sound Library)
                lda     joyPort         ; X: mux 0 (right), 2 (left); Y: 1, 3
                anda    #1
                lsla
                pshs    a
                lbsr    m_zone
                stb     <m_dx
                lda     ,s+
                inca
                lbsr    m_zone
                stb     <m_dy
                puls    d
                sta     PIA0_CA
                stb     PIA0_CB
                lda     <m_dx           ; the joystick moved it: its speeds;
                ora     <m_dy           ;   else the keyboard mouse's (the
                sta     m_joy           ;   user, 2026-11-02: each its own)
                tst     kmsOn           ; the keyboard mouse (CLEAR+@)
                beq     mr_nk
                ldx     #kmsKeys
                lda     ,x              ; up
                bsr     m_kh
                beq     mr_k1
                dec     <m_dy
mr_k1           lda     1,x             ; down
                bsr     m_kh
                beq     mr_k2
                inc     <m_dy
mr_k2           lda     2,x             ; left
                bsr     m_kh
                beq     mr_k3
                dec     <m_dx
mr_k3           lda     3,x             ; right
                bsr     m_kh
                beq     mr_nk
                inc     <m_dx
mr_nk           lda     <m_dx
                ora     <m_dy
                bne     mr_push
                clr     <m_speed        ; released: stop
                clr     <m_fx
                clr     <m_fy
                rts
m_kh            lbra    kms_held        ; (near: for BSR)
mr_push         ldx     #m_min          ; start, acceleration, top: the
                tst     m_joy           ;   joystick's (its driver will set
                bne     mr_ps           ;   them) or the keyboard mouse's
                ldx     #kmsSpd         ;   (Keyboard Mouse panel)
mr_ps           lda     <m_speed        ; accelerate
                bne     mr_acc
                lda     ,x
                bra     mr_spd
mr_acc          adda    1,x
                bcs     mr_cap
                cmpa    2,x
                bls     mr_spd
mr_cap          lda     2,x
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
m_zone          ldb     PIA0_CA         ; (A shifted out)
                andb    #$F7
                lsra
                bcc     mz_a
                orb     #8
mz_a            stb     PIA0_CA
                ldb     PIA0_CB
                andb    #$F7
                lsra
                bcc     mz_b
                orb     #8
mz_b            stb     PIA0_CB
                pshs    cc              ; (0.966) no FIRQ between the DAC set
                orcc    #CC_F           ;   and the comparator read: a CoCo 3's
                ldb     PIA1_DA         ;   sound puts its samples in the DAC
                andb    #3              ;   (the pointer jittered)
                orb     #JOY_LO*4       ; DAC = low threshold (keep bits 1-0)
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
                puls    cc,pc
mz_neg          ldb     #-1
                puls    cc,pc
mz_pos          ldb     #1
                puls    cc,pc

; draw the pointer at (mouseXPos, mouseYPos), saving what it covers
m_draw          ldd     <mouseXPos      ; origin = hot spot - 1
                subd    #1
                pshs    b
                andb    #7              ; shift -> image (40 bytes per shift)
                lda     #40
                mul
                ldy     #m_image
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
                lbsr    m_dty           ; (2026-12-20: DvDirty)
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

; the arrow (shift 0: 10 rows of halo word, arrow word); m_init makes the
; other 7 shifts in m_image (0.525: room in the Kernal for the save-under
; area; the 8 shifts were 320 bytes here)
m_arrow
                fdb     $FE00,$0000
                fdb     $FE00,$7C00
                fdb     $FE00,$7800
                fdb     $FC00,$7000
                fdb     $FE00,$7800
                fdb     $FF00,$6C00
                fdb     $FF80,$4E00
                fdb     $FF80,$0700
                fdb     $0F80,$0300
                fdb     $0780,$0000
m_mkimg         ldx     #m_arrow
                ldu     #m_image
                ldb     #40
mki_c           lda     ,x+
                sta     ,u+
                decb
                bne     mki_c
                ldx     #m_image        ; each shift: the one before, one
mki_s           ldd     ,x++            ;   pixel further right
                lsra
                rorb
                std     ,u++
                cmpu    #m_image+320
                blo     mki_s
                rts

;----------------------------------------------------------------------
; GEOS Sprite compatibility routines (sprites 0-7)
;----------------------------------------------------------------------
; Sprite 1 is drawn (2026-11-01: the deskTop drags a copy of an
; icon with the pointer, as GEOS's does with sprite 1): a 24 x 21 image,
; GEOS's format (63 bytes, 3 a row, 1 = black, 0 = see-through), at any x.
; What it covers is saved and put back when it moves or goes; the pointer
; stays on top. The others keep their settings only, for now. Caveat:
; drawing under a shown sprite is put back over when it moves (the CoCo has
; no hardware sprites): show it only while nothing else draws there.
k_DrawSprite    ldb     <r3L            ; (0.604) only sprite 1 is drawn,
                andb    #7              ;   so only its picture is kept (the
                pshs    b               ;   others' 448 bytes freed for the
                cmpb    #1              ;   sound manager)
                bne     spr_chk
                leax    spr_data,pcr
                ldy     <r4
                ldb     #63
ds_lp           lda     ,y+
                sta     ,x+
                decb
                bne     ds_lp
                bra     spr_chk

k_PosSprite     ldb     <r3L
                andb    #7
                pshs    b
                lda     #3
                mul
                leax    spr_pos,pcr
                leax    d,x
                ldd     <r4
                std     ,x
                lda     <r5L
                sta     2,x
                bra     spr_chk

k_EnablSprite   ldb     <r3L
                andb    #7
                pshs    b
                bsr     spr_bit
                ora     spr_enab,pcr
                sta     spr_enab,pcr
                bra     spr_chk

k_DisablSprite  ldb     <r3L
                andb    #7
                pshs    b
                bsr     spr_bit
                coma
                anda    spr_enab,pcr
                sta     spr_enab,pcr
spr_chk         puls    b               ; sprite 1: show the change
                cmpb    #1
                bne     spr_x
                bsr     spr_upd
spr_x           rts

spr_bit         lda     #1              ; B = sprite -> A = its bit
sb_l            tstb
                beq     sb_x
                asla
                decb
                bra     sb_l
sb_x            rts

; take the pointer and sprite 1 off, draw sprite 1 again if enabled, then
; the pointer on top
spr_upd         pshs    cc,d,x,y,u
                lda     ,s              ; interrupts on: wait for the next
                bita    #CC_I           ;   field, so the icon is put back
                bne     su_0            ;   and drawn while the beam is above
                ldd     <k_ticks        ;   it, not across it (the drag
su_w            cmpd    <k_ticks        ;   flicker, 0.6)
                beq     su_w
su_0            orcc    #CC_I
                tst     <m_drawn
                beq     su_1
                lbsr    m_restore
                clr     <m_drawn
su_1            tst     spr_drawn,pcr
                beq     su_2
                bsr     spr_restore
                clr     spr_drawn,pcr
su_2            lda     spr_enab,pcr
                bita    #2
                beq     su_3
                bsr     spr_draw
                inc     spr_drawn,pcr
su_3            tst     <m_on
                bpl     su_x
                lbsr    m_draw
                lda     #1
                sta     <m_drawn
su_x            puls    cc,d,x,y,u,pc

spr_restore     bsr     s_dty           ; (2026-12-20: DvDirty)
                ldx     spr_sa,pcr      ; put back what sprite 1 covered
                leau    spr_save,pcr
                ldb     spr_rows,pcr
                stb     spr_rc,pcr
srs_r           ldb     spr_cols,pcr
                pshs    x,u
srs_c           lda     ,u+
                sta     ,x+
                decb
                bne     srs_c
                puls    x,u
                leax    SCR_BPR,x
                leau    4,u
                dec     spr_rc,pcr
                bne     srs_r
                rts

; s_dty: sprite 1's rows (from spr_sa, spr_rows) to g_dirty (keeps D)
s_dty           pshs    d
                ldb     spr_rows,pcr    ; (none on the screen: nothing)
                beq     sdy_x
                ldd     spr_sa,pcr
                subd    #SCREEN
                lslb
                rola
                lslb
                rola
                lslb
                rola                    ; A = the top row (32 bytes a row)
                tfr     a,b
                addb    spr_rows,pcr
                decb
                lbsr    g_dirty
sdy_x           puls    d,pc

spr_draw        ldd     spr_pos+3,pcr   ; sprite 1's x
                andb    #7
                stb     spr_sh,pcr
                ldd     spr_pos+3,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; B = byte column
                cmpb    #SCR_BPR
                lbhs    sd_none
                pshs    b
                lda     #SCR_BPR        ; columns on the screen: up to 4
                suba    ,s
                cmpa    #4
                bls     sd_c
                lda     #4
sd_c            sta     spr_cols,pcr
                lda     #SCR_HEIGHT     ; rows on the screen: up to 21
                suba    spr_pos+5,pcr
                lbls    sd_none1
                cmpa    #21
                bls     sd_rw
                lda     #21
sd_rw           sta     spr_rows,pcr
                lda     spr_pos+5,pcr
                ldb     #SCR_BPR
                mul
                addd    #SCREEN
                addb    ,s+
                adca    #0
                tfr     d,x
                stx     spr_sa,pcr
                lbsr    s_dty           ; (2026-12-20: DvDirty)
                leau    spr_save,pcr
                leay    spr_data,pcr
                lda     spr_rows,pcr
                sta     spr_rc,pcr
sd_row          lda     ,y+             ; the row's 24 pixels, shifted into 4
                sta     spr_m,pcr       ;   bytes for the x within its byte
                lda     ,y+
                sta     spr_m+1,pcr
                lda     ,y+
                sta     spr_m+2,pcr
                clr     spr_m+3,pcr
                ldb     spr_sh,pcr
                beq     sd_put
sd_sh           lsr     spr_m,pcr
                ror     spr_m+1,pcr
                ror     spr_m+2,pcr
                ror     spr_m+3,pcr
                decb
                bne     sd_sh
sd_put          pshs    x,y,u
                leay    spr_m,pcr
                ldb     spr_cols,pcr
sd_col          lda     ,x              ; save, then black where the image is
                sta     ,u+
                pshs    b
                ldb     ,y+
                comb
                pshs    b
                anda    ,s+
                sta     ,x+
                puls    b
                decb
                bne     sd_col
                puls    x,y,u
                leax    SCR_BPR,x
                leau    4,u
                dec     spr_rc,pcr
                bne     sd_row
                rts
sd_none1        leas    1,s
sd_none         clr     spr_rows,pcr    ; off the screen: nothing drawn
                lda     #1
                sta     spr_cols,pcr
                rts

spr_drawn       fcb     0
spr_sa          fdb     0
spr_rows        fcb     0
spr_cols        fcb     1
spr_rc          fcb     0
spr_sh          fcb     0
spr_m           zmb     4
spr_save        zmb     4*21
spr_enab        fcb     0
spr_pos         zmb     24              ; 8 sprites * 3 bytes (X word, Y byte)
spr_data        zmb     64              ; sprite 1's picture (0.604)

m_joy           fcb     0               ; this frame's movement: the joystick's
