; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; joyin.inc (2026-12-22): the input drivers' code (the Hi-Res Joystick
; Interface, the analog mouse, the CoCo Max module), run from the frame
; interrupt. Moved here from apps/startup.asm unchanged: the code that
; names the joystick port's PIA registers belongs with the drivers
; (tools/hwcheck.py). Included by apps/startup.asm where it was.
;----------------------------------------------------------------------
; hr_code: position-independent, copied to its page; run from the frame
; interrupt (IRQ masked), FIRQ masked too while it times. The Tandy Hi-Res
; Joystick Interface (26-3028; CoCo Max's is alike): a falling edge on
; the DAC's top bit (PIA1 PA7) starts a timer for each axis, its length
; the stick's position, 0.5 to 6.4 ms; the comparator (PIA0 PA7) reads low
; until it runs out. One axis a frame (X, then Y: 30 times a second each,
; at most 6.4 ms of a 16.7 ms frame). A count every 24 cycles (a CoCo 2:
; 26.8 us) or 49 (a CoCo 3 at double speed: 27.4 us): about 20 counts at
; the left or top, 236 at the right or bottom.
HR_MOVED        equ     m_moved         ; (the Kernal's: tools/ksyms.py)
hr_code         pshs    cc
                orcc    #CC_I|CC_F
                lda     PIA0_CA         ; the mux and DAC kept (the sound's
                ldb     PIA0_CB         ;   source too)
                pshs    d
                lda     PIA1_DA
                pshs    a
                com     hr_ax,pcr       ; the other axis this frame ($FF: Y)
                ldb     PIA0_CA         ; CA2: the axis
                andb    #$F7
                tst     hr_ax,pcr
                beq     hr_1
                orb     #8
hr_1            stb     PIA0_CA
                ldb     PIA0_CB         ; CB2: the port (0 right, 1 left)
                andb    #$F7
                lda     joyPort
                lsra
                bcc     hr_2
                orb     #8
hr_2            stb     PIA0_CB
                leax    hr_par,pcr      ; (2026-12-19) the kind's figures:
                tst     hr_kind,pcr     ;   4 bytes a machine, 8 a kind
                beq     hr_t
                leax    8,x
                ldb     #4              ; the CoCo Max 3 adapter: its strobe
                lda     joyPort         ;   PIA0 PA2 (right) or PA3 (left),
                lsra                    ;   an output for the moment: high,
                bcc     hr_c1           ;   then low (the timers start)
                ldb     #8
hr_c1           lda     PIA0_CA
                anda    #$FB            ; (the direction register)
                sta     PIA0_CA
                stb     PIA0_DA
                ora     #4
                sta     PIA0_CA
                stb     PIA0_DA
                clr     PIA0_DA
                bra     hr_t1
hr_t            lda     ,s              ; the Tandy interface: the DAC's top
                ora     #$80            ;   bit up, then down (the timers
                sta     PIA1_DA         ;   start)
                anda    #$03
                sta     PIA1_DA
hr_t1           lda     mmuKind         ; the pace: a CoCo 3 at double speed
                cmpa    #2              ;   (mmuKind 2) waits longer
                bne     hr_3
                leax    4,x
hr_3            clrb
                tst     ,x              ; (no rounds: the tight count)
                beq     hr_q
hr_l            lda     PIA0_DA         ; 5  the timer still running?
                bmi     hr_d            ; 3
                incb                    ; 2
                beq     hr_ov           ; 3
                nop                     ; 2
                lda     ,x              ; 4
hr_w            deca                    ; 2
                bne     hr_w            ; 3  19 + 5 a round
                bra     hr_l            ; (3: 24 with 1 round, 49 with 6)
hr_q            lda     PIA0_DA         ; 5  (13 cycles a count)
                bmi     hr_d            ; 3
                incb                    ; 2
                bne     hr_q            ; 3
hr_ov           decb                    ; (never ran out: 255)
hr_d            tst     hr_kind,pcr     ; the CoCo Max 3's strobe line an
                beq     hr_d1           ;   input again
                lda     PIA0_CA
                anda    #$FB
                sta     PIA0_CA
                clr     PIA0_DA
                ora     #4
                sta     PIA0_CA
hr_d1           pshs    b
                lda     1,s             ; the DAC and mux back
                sta     PIA1_DA
                ldd     2,s
                sta     PIA0_CA
                stb     PIA0_CB
                puls    b
                leas    3,s
                puls    cc
                subb    1,x             ; the counts before position 0
                bcc     hr_4
                clrb
hr_4            tst     hr_ax,pcr
                bne     hr_y
                pshs    b               ; X: x 256/216 (B + B*47/256; the
                lda     2,x             ;   kind's figure)
                mul
                adda    ,s+
                bcc     hr_5
                lda     #SCR_WIDTH-1
hr_5            bne     hr_6
                inca                    ; (1 at least, as the Kernal keeps it)
hr_6            tfr     a,b
                clra
                cmpd    <mouseXPos
                beq     hr_x
                std     <mouseXPos
                bra     hr_mv
hr_y            lda     3,x             ; Y: x 192/216 (228/256)
                mul
                cmpa    #SCR_HEIGHT-1
                bls     hr_7
                lda     #SCR_HEIGHT-1
hr_7            tsta
                bne     hr_8
                inca
hr_8            cmpa    <mouseYPos
                beq     hr_x
                sta     <mouseYPos
hr_mv           lda     #1
                sta     <HR_MOVED
hr_x            rts
hr_ax           fcb     0
hr_kind         fcb     0               ; 0 Tandy's, 1 the CoCo Max 3's
; (2026-12-19) a kind's figures, for a CoCo 2 then a CoCo 3 at double
; speed: the wait's rounds (0: the tight count), the counts before 0, and
; X's and Y's scale (B + B*n/256; B*n/256). The Tandy interface's pulse
; is 0.5 to 6.4 ms, the CoCo Max 3 adapter's 0.4 to 3.3 ms (MAME's figures).
hr_par          fcb     1,20,47,228     ; Tandy: 24 cycles a count (20..236)
                fcb     6,20,47,228     ;   49 at double speed
                fcb     0,26,73,247     ; CoCo Max 3: 13 cycles (26..225)
                fcb     1,28,48,229     ;   24 at double speed (28..243)
hr_end          equ     *

; am_code (2026-12-15): a mouse that reports where it is through the
; joystick port, the stick's position the pointer's: Tandy's Color Mouse,
; and the TTGO VGA32 board, whose PS/2 mouse moves its emulated right
; stick and leaves it there. "Push to move" sent the pointer on while the
; mouse stayed off centre. Each axis read to the DAC's 6 bits each frame
; (the ROM's JOYIN does the same): 64 places, x 4 pixels across and 3
; down. Run from the frame interrupt, as hr_code.
am_code         pshs    cc
                orcc    #CC_I|CC_F      ; (the DAC is the sound's too)
                lda     PIA0_CA         ; the mux and DAC kept
                ldb     PIA0_CB
                pshs    d
                lda     PIA1_DA
                pshs    a
                ldb     PIA0_CB         ; CB2: the port (0 right, 1 left)
                andb    #$F7
                lda     joyPort
                lsra
                bcc     am_1
                orb     #8
am_1            stb     PIA0_CB
                ldb     PIA0_CA         ; CA2 low: X
                andb    #$F7
                stb     PIA0_CA
                bsr     am_rd
                sta     am_x,pcr
                ldb     PIA0_CA         ; CA2 high: Y
                orb     #8
                stb     PIA0_CA
                bsr     am_rd
                ldb     #192            ; 0-252 -> 0-189
                mul
                pshs    a
                lda     1,s             ; the DAC and mux back
                sta     PIA1_DA
                ldd     2,s
                sta     PIA0_CA
                stb     PIA0_CB
                puls    a
                leas    3,s
                puls    cc
                tsta                    ; (1 at least, as the Kernal keeps it)
                bne     am_2
                inca
am_2            cmpa    <mouseYPos
                beq     am_3
                sta     <mouseYPos
                ldb     #1
                stb     <HR_MOVED
am_3            ldb     am_x,pcr        ; X: 0-252 as pixels, 2 in
                addb    #2
                clra
                cmpd    <mouseXPos
                beq     am_x0
                std     <mouseXPos
                lda     #1
                sta     <HR_MOVED
am_x0           rts
; am_rd: the selected axis -> A = its place in the DAC's bits 7-2
am_rd           clr     am_r,pcr
                lda     #$80
                sta     am_b,pcr
am_l            lda     am_r,pcr        ; the result so far and this bit
                ora     am_b,pcr
                ldb     PIA1_DA         ; (bits 1-0: the printer's, kept)
                andb    #3
                pshs    b
                ora     ,s+
                sta     PIA1_DA
                nop
                nop
                ldb     PIA0_DA         ; the stick at or above it: kept
                bpl     am_n
                lda     am_r,pcr
                ora     am_b,pcr
                sta     am_r,pcr
am_n            lsr     am_b,pcr        ; (6 bits: $80 down to $04;
                lda     am_b,pcr        ;   bits 1-0 are the printer's)
                cmpa    #4
                bhs     am_l
                lda     am_r,pcr
                rts
am_x            fcb     0
am_r            fcb     0
am_b            fcb     0
am_end          equ     *

; pk_code (2026-12-19): Colorware's CoCo Max Hi-Res Input Module, a
; cartridge with an 8-bit A/D converter, the joystick or mouse plugged into
; it: at $FF90 on a Color Computer 1 or 2, $FF60 on a Color Computer 3 (the
; documented change: $FF90 is the GIME's there). A read returns the last
; conversion and starts the next: +0 Y, +1 X, +2 the button, +3 the second
; button ($00 down). The button is the cartridge's, not the joystick
; port's: m_read's is put right here (the keyboard mouse's kept).
pk_code         pshs    cc
                orcc    #CC_I|CC_F
                ldx     #$FF90
                lda     mmuKind
                cmpa    #2
                bne     pk_0
                ldx     #$FF60
pk_0            lda     ,x              ; Y starts
                bsr     pk_w
                lda     1,x             ; X starts; A = Y
                sta     pk_y,pcr
                bsr     pk_w
                lda     2,x             ; the button starts; A = X
                sta     pk_x,pcr
                bsr     pk_w
                lda     3,x             ; A = the button ($00 down)
                puls    cc
                beq     pk_1            ; down: bit 7 clear (as mouseData)
                lda     #$80
pk_1            ldb     <mouseData      ; m_read's: news this frame if it
                pshs    b               ;   differs from what was left
                anda    ,s              ; (down if the keyboard mouse's is)
                cmpa    pk_b,pcr
                beq     pk_2
                sta     pk_b,pcr        ; changed: news
                sta     <mouseData
                lda     <pressFlag
                ora     #%00100000      ;   (MOUSE_BIT)
                sta     <pressFlag
                puls    b
                bra     pk_3
pk_2            sta     <mouseData      ; unchanged: if m_read made news of
                puls    b               ;   the joystick port's button this
                cmpb    pk_b,pcr        ;   frame (not this device's), none
                beq     pk_3            ;   (news from before is kept, for
                lda     <pressFlag      ;   the main loop to see)
                anda    #%11011111
                sta     <pressFlag
pk_3            ldb     pk_x,pcr        ; X: 0-255 as pixels (1 at least)
                bne     pk_4
                incb
pk_4            clra
                cmpd    <mouseXPos
                beq     pk_5
                std     <mouseXPos
                lda     #1
                sta     <HR_MOVED
pk_5            lda     pk_y,pcr        ; Y: x 192/256
                ldb     #192
                mul
                tsta
                bne     pk_6
                inca
pk_6            cmpa    <mouseYPos
                beq     pk_x0
                sta     <mouseYPos
                lda     #1
                sta     <HR_MOVED
pk_x0           rts
pk_w            ldb     #60             ; a conversion's time (about 0.2 ms)
pk_wl           decb
                bne     pk_wl
                rts
pk_x            fcb     0
pk_y            fcb     0
pk_b            fcb     $80
pk_end          equ     *
