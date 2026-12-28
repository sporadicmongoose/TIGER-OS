; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; drawspd.asm - "Draw Speed" (2026-12-28; on the test disk only): how long the
; Kernal's drawing takes on whatever screen the GUI has, in ticks (60 or 50 a
; second), a line each. A key: the deskTop.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"

TICKS           equ     $40             ; (the Kernal's, 16 bits)
                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "Draw Speed"

app_start       clr     s_n,pcr
ss_l            lda     s_n,pcr
                ldb     #4
                mul
                leay    s_tab,pcr
                leay    d,y
                ldd     ,y              ; its routine; how many times
                leax    mod_start,pcr
                leax    d,x
                stx     s_go,pcr
                ldd     2,y
                std     s_c,pcr
                ldd     TICKS
ss_w            cmpd    TICKS           ; (from a tick's start)
                beq     ss_w
                ldd     TICKS
                std     s_t0,pcr
ss_r            jsr     [s_go,pcr]
                ldx     s_c,pcr
                leax    -1,x
                stx     s_c,pcr
                bne     ss_r
                ldd     TICKS
                subd    s_t0,pcr
                pshs    d
                lda     s_n,pcr
                lsla
                leax    s_res,pcr
                leax    a,x
                puls    d
                std     ,x
                inc     s_n,pcr
                lda     s_n,pcr
                cmpa    #S_N
                blo     ss_l
; the results
                lda     #0
                jsr     SetPattern
                ldd     #191
                stb     <r2H
                clr     <r2L
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                clr     s_n,pcr
                leay    s_names,pcr
sp_l            lda     s_n,pcr
                ldb     #13
                mul
                addb    #14
                stb     s_y,pcr
                stb     <r1H
                ldd     #60
                std     <r11
                sty     <r0
                pshs    y
                jsr     PutString
                puls    y
sp_e            lda     ,y+
                bne     sp_e
                pshs    y
                lda     s_y,pcr
                sta     <r1H
                ldd     #10
                std     <r11
                lda     s_n,pcr
                lsla
                leax    s_res,pcr
                ldd     a,x
                std     <r0
                lda     #SET_LEFTJUST|SET_SUPRESS
                jsr     PutDecimal
                puls    y
                inc     s_n,pcr
                lda     s_n,pcr
                cmpa    #S_N
                blo     sp_l
sp_k            jsr     GetNextChar
                tsta
                beq     sp_k
                jmp     EnterDeskTop

box             macro
                ldd     #\1*256+\2
                stb     <r2H
                sta     <r2L
                ldd     #\3
                std     <r3
                ldd     #\4
                std     <r4
                endm
t_big           lda     #2
                jsr     SetPattern
                box     0,191,0,255
                jmp     Rectangle
t_small         box     20,49,13,101
                jmp     Rectangle
t_inv           box     20,31,8,151
                jmp     InvertRectangle
t_text          ldd     #9
                std     <r11
                lda     #80
                sta     <r1H
                leax    s_text,pcr
                stx     <r0
                jmp     PutString
t_hline         ldd     #8
                std     <r3
                ldd     #247
                std     <r4
                lda     #100
                sta     <r11L
                lda     #$FF
                jmp     HorizontalLine
t_vline         ldd     #$6E0A          ; rows 10-110
                sta     <r3H
                stb     <r3L
                ldd     #33
                std     <r4
                lda     #$FF
                jmp     VerticalLine
t_frame         box     20,120,17,230
                lda     #$FF
                jmp     FrameRectangle
t_bmp           leax    s_bmp,pcr
                stx     <r0
                lda     #4
                sta     <r1L
                lda     #60
                sta     <r1H
                lda     #3
                sta     <r2L
                lda     #21
                sta     <r2H
                jmp     BitmapUp
t_save          box     30,109,41,170
                jsr     ImprintRectangle
                box     30,109,41,170
                jmp     RecoverRectangle

s_tab           fdb     t_big-mod_start,10
                fdb     t_small-mod_start,50
                fdb     t_inv-mod_start,50
                fdb     t_text-mod_start,10
                fdb     t_hline-mod_start,100
                fdb     t_vline-mod_start,20
                fdb     t_frame-mod_start,20
                fdb     t_bmp-mod_start,20
                fdb     t_save-mod_start,5
S_N             equ     9
s_names         fcn     "256 x 192 filled, 10 times"
                fcn     "89 x 30 filled, 50"
                fcn     "144 x 12 inverted, 50"
                fcn     "A line of 40 letters, 10"
                fcn     "A line across, 100"
                fcn     "A line down, 20"
                fcn     "A frame, 20"
                fcn     "An icon, 20"
                fcn     "130 x 80 kept and put back, 5"
s_text          fcn     "The quick brown fox jumps over lazy dogs"
s_bmp           equ     *
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
                fcb     $83,$55,$AA,$F0
s_n             fcb     0
s_y             fcb     0
s_go            fdb     0
s_c             fdb     0
s_t0            fdb     0
s_res           zmb     S_N*2
                fcb     0,0,0
mod_end         equ     *
