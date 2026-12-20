; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; gimetest.asm - GIME Test (the test disk only): every GIME graphics mode of
; the video driver (drivers/video3.asm) in turn, about two seconds each,
; drawn only through the driver's own calls (DvFill, DvBlit), as the
; Display manager will use them: colour bars across the screen (as many as
; the mode has colours), a frame of colour 1 round the edge, and a small
; one-bit picture (format 1) in the middle. Then two screens flipped
; (DvFlip), and mode 4 (the VDG's RG6 on the GIME): bands of the four artifact
; pairs 00, 01, 10, 11 (black, blue, orange, white) and a one-bit picture
; with artifact colour. A key goes on at once; CLEAR+BREAK ends it.
;
; A test program: it finds the driver's Dv calls itself (v3syms.inc: the
; Kernal's descriptor for "Video" and the driver's export table), which
; programs never do; they use the Display manager's calls.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "v3syms.inc"

HOLD            equ     120             ; ticks a mode is shown
MD_VEC          equ     4               ; (kernal/modstub.asm: a descriptor's vectors)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "GIME Test"

app_start       clr     vidQuit
                leau    t_list,pcr
                stu     t_at,pcr
gt_l            ldu     t_at,pcr
                lda     ,u
                cmpa    #$FF
                lbeq    gt_end
                ldb     1,u
                andb    #$80
                stb     t_pages,pcr
                ldb     1,u
                leau    2,u
                stu     t_at,pcr
                sta     t_mode,pcr
                jsr     VidFull
                lbcs    gt_none
                stx     t_rec,pcr
                lbsr    t_find
                lda     t_mode,pcr
                cmpa    #4
                beq     gt_m4
                tst     t_pages,pcr     ; two screens: both drawn, flipped
                beq     gt_one
                lbsr    t_draw
                ldx     t_flip,pcr
                jsr     ,x
                lbsr    t_draw2
                lbsr    t_wait
                ldx     t_flip,pcr
                jsr     ,x
                bra     gt_w
gt_m4           lbsr    t_art
                bra     gt_w
gt_one          lbsr    t_draw
gt_w            lbsr    t_wait
                jsr     VidGUI
                tst     vidQuit
                beq     gt_l
gt_end          jmp     EnterDeskTop
gt_none         leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

; the modes: number, lines (0 192, 1 200, 2 225; + $80 two screens); $FF ends
t_list          fcb     $10,2,$11,2,$12,2,$13,2,$14,2,$15,2
                fcb     $16,2,$17,2,$18,2,$19,2,$1A,2,$1B,2,$1C,2,$1D,2
                fcb     $1E,2,$1F,2,$20,2,$21,2,$22,2,$23,2,$24,2
                fcb     $1D,0,$24,1,$12,$80,4,0
                fcb     $FF

; t_find: the driver's calls, from its descriptor (loaded by VidFull)
t_find          ldx     vid_desc+MD_VEC ; VidSettings' address
                leax    -v_settings,x   ; the module's start
                ldd     v_exports+2*10,x ; DvFill
                leay    d,x
                sty     t_fill,pcr
                ldd     v_exports+2*9,x ; DvBlit
                leay    d,x
                sty     t_blit,pcr
                ldd     v_exports+2*12,x ; DvFlip
                leay    d,x
                sty     t_flip,pcr
                rts

; t_wait: HOLD ticks, or a key, or CLEAR+BREAK
t_wait          ldd     <$40
                addd    #HOLD
                std     t_end,pcr
tw_l            tst     vidQuit
                bne     tw_x
                jsr     GetNextChar
                tsta
                bne     tw_x
                ldd     <$40
                subd    t_end,pcr
                bmi     tw_l
tw_x            rts

; t_rect: DvFill of t_x, t_y, t_w, t_h in colour A
t_rect          pshs    a
                ldd     t_w,pcr
                std     <r2
                ldd     t_h,pcr
                std     <r3
                ldd     t_x,pcr
                std     <r4
                ldd     t_y,pcr
                std     <r5
                puls    a
                ldx     #0
                ldy     t_fill,pcr
                jmp     ,y

; t_draw: the bars, the frame, the picture
t_draw          ldx     t_rec,pcr
                ldd     3,x             ; lines
                std     t_h,pcr
                ldd     #0
                std     t_y,pcr
                clr     t_c,pcr         ; bar c: x = c x width / colours
td_b            ldx     t_rec,pcr
                lda     t_c,pcr
                lbsr    t_barx
                std     t_x,pcr
                ldx     t_rec,pcr
                lda     t_c,pcr
                inca
                lbsr    t_barx
                subd    t_x,pcr
                std     t_w,pcr
                beq     td_n
                lda     t_c,pcr
                lbsr    t_rect
td_n            inc     t_c,pcr
                ldx     t_rec,pcr
                lda     t_c,pcr
                cmpa    5,x
                blo     td_b
                ldx     t_rec,pcr       ; the frame: colour 1
                ldd     1,x
                std     t_w,pcr
                ldd     #1
                std     t_h,pcr
                ldd     #0
                std     t_x,pcr
                std     t_y,pcr
                lda     #1
                lbsr    t_rect
                ldx     t_rec,pcr
                ldd     3,x
                subd    #1
                std     t_y,pcr
                lda     #1
                lbsr    t_rect
                ldd     #0
                std     t_y,pcr
                ldx     t_rec,pcr
                ldd     3,x
                std     t_h,pcr
                ldd     #8
                std     t_w,pcr
                lda     #1
                lbsr    t_rect
                ldx     t_rec,pcr
                ldd     1,x
                subd    #8
                std     t_x,pcr
                lda     #1
                lbsr    t_rect
; the picture: 32 x 16, set dots colour 1, clear dots colour 0, centred
                ldx     t_rec,pcr
                ldd     3,x
                subd    #16
                lsra
                rorb
                std     <r5
                ldb     #$10            ; set: colour 1, clear: colour 0
t_pict          ldx     t_rec,pcr
                pshs    b
                ldd     1,x
                subd    #32
                lsra
                rorb
                andb    #$F8
                std     <r4
                ldd     #32
                std     <r2
                ldd     #16
                std     <r3
                ldd     #4
                std     <r1
                leax    t_pic,pcr
                stx     <r0
                puls    b
                lda     #1
                ldy     t_blit,pcr
                jmp     ,y

; t_draw2: the second screen: the same, the picture lower and inverted
t_draw2         lbsr    t_draw
                ldx     t_rec,pcr
                ldd     3,x
                subd    #24
                std     <r5
                ldb     #$01            ; set: colour 0, clear: colour 1
                bra     t_pict

; t_barx: X = the record, A = a bar's number: D = its x (A x width /
; colours)
t_barx          ldb     5,x
                stb     t_div,pcr
                pshs    a
                ldb     2,x             ; A x width (width < 1024)
                mul
                std     t_q,pcr
                lda     ,s
                ldb     1,x
                mul
                tfr     b,a
                clrb
                addd    t_q,pcr
                leas    1,s
                pshs    d               ; / colours (by subtraction)
                ldd     #0
                std     t_q,pcr
tbx_l           ldd     ,s
                subb    t_div,pcr
                sbca    #0
                bcs     tbx_x
                std     ,s
                ldd     t_q,pcr
                addd    #1
                std     t_q,pcr
                bra     tbx_l
tbx_x           leas    2,s
                ldd     t_q,pcr
                rts

; t_art: mode 4: four bands of the pairs (00 01 10 11), then the picture
; drawn in 1-bit form, its pairs coloured
t_art           ldd     #0
                std     t_y,pcr
                clr     t_c,pcr
ta_l            ldb     t_c,pcr         ; a band: 32 bytes of the pair, 48 lines
                leax    t_pairs,pcr
                lda     b,x
                leax    t_row,pcr
                ldb     #32
ta_r            sta     ,x+
                decb
                bne     ta_r
                lda     #48
                sta     t_k,pcr
                ldd     t_y,pcr
                std     <r5
ta_lines        ldd     #0
                std     <r4
                ldd     #256
                std     <r2
                ldd     #1
                std     <r3
                ldd     #32
                std     <r1
                leax    t_row,pcr
                stx     <r0
                clra                    ; format 0: mode 4's own packing
                ldy     t_blit,pcr
                jsr     ,y
                ldd     <r5
                addd    #1
                std     <r5
                dec     t_k,pcr
                bne     ta_lines
                ldd     t_y,pcr
                addd    #48
                std     t_y,pcr
                inc     t_c,pcr
                lda     t_c,pcr
                cmpa    #4
                blo     ta_l
                ldd     #112            ; the picture, its pairs coloured
                std     <r4
                ldd     #88
                std     <r5
                ldd     #32
                std     <r2
                ldd     #16
                std     <r3
                ldd     #4
                std     <r1
                leax    t_pic,pcr
                stx     <r0
                clra
                ldy     t_blit,pcr
                jmp     ,y
t_pairs         fcb     $00,$55,$AA,$FF

; a 32 x 16 picture, 1 bit a dot: TIGER in a box
t_pic           fcb     $FF,$FF,$FF,$FF
                fcb     $80,$00,$00,$01
                fcb     $80,$00,$00,$01
                fcb     $BE,$9E,$FB,$C1
                fcb     $88,$A0,$82,$21
                fcb     $88,$A0,$82,$21
                fcb     $88,$A6,$F3,$C1
                fcb     $88,$A2,$82,$81
                fcb     $88,$A2,$82,$41
                fcb     $88,$9E,$FA,$21
                fcb     $80,$00,$00,$01
                fcb     $80,$00,$00,$01
                fcb     $AA,$AA,$AA,$AB
                fcb     $D5,$55,$55,$55
                fcb     $80,$00,$00,$01
                fcb     $FF,$FF,$FF,$FF

dlg             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,24
                fdb     s_no
                fcb     OK,2,72
                fcb     0
s_no            fcn     "GIME Test needs a Color Computer 3."

t_at            fdb     0
t_rec           fdb     0
t_end           fdb     0
t_fill          fdb     0
t_blit          fdb     0
t_flip          fdb     0
t_x             fdb     0
t_y             fdb     0
t_w             fdb     0
t_h             fdb     0
t_q             fdb     0
t_div           fcb     0
t_c             fcb     0
t_k             fcb     0
t_mode          fcb     0
t_pages         fcb     0
t_row           zmb     32
                fcb     0,0,0
mod_end         equ     *
