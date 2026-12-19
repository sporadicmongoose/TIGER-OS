; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; gimetest.asm - GIME Test (2026-12-19, the test disk only): every GIME
; graphics mode of the Color Computer 3's video driver (drivers/video3.asm)
; in turn, about two seconds each: colour bars across the screen (as many
; as the mode has colours), a frame of colour 1 round the edge (so the
; width and the lines can be checked), at 225 lines; then 640 x 192 x 4,
; 320 x 200 x 16 and 256 x 192 x 2. A key goes to the next mode at once;
; CLEAR+BREAK ends it. Back to the deskTop at the end. Without the GIME
; (the driver refuses), it says so in a box.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"

k_ticks         equ     $40
HOLD            equ     120             ; ticks a mode is shown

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
                beq     gt_end
                ldb     1,u
                leau    2,u
                stu     t_at,pcr
                jsr     VidFull
                bcs     gt_none
                stx     t_rec,pcr
                lbsr    t_draw
                lbsr    t_wait
                jsr     VidGUI
                tst     vidQuit
                beq     gt_l
gt_end          jmp     EnterDeskTop
gt_none         leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

; the modes: number, lines (0 192, 1 200, 2 225); 0 ends
t_list          fcb     $10,2,$11,2,$12,2,$13,2,$14,2,$15,2
                fcb     $16,2,$17,2,$18,2,$19,2,$1A,2,$1B,2,$1C,2,$1D,2
                fcb     $1E,2,$1F,2,$20,2,$21,2,$22,2,$23,2,$24,2
                fcb     $1D,0,$24,1,$12,0
                fcb     0

; t_wait: HOLD ticks, or a key, or CLEAR+BREAK
t_wait          ldd     <k_ticks
                addd    #HOLD
                std     t_end,pcr
tw_l            tst     vidQuit
                bne     tw_x
                jsr     GetNextChar
                tsta
                bne     tw_x
                ldd     <k_ticks
                subd    t_end,pcr
                bmi     tw_l
tw_x            rts

; t_draw: the bars and the frame, a row at a time from a row made in t_row
t_draw          ldx     t_rec,pcr
                ldb     7,x             ; bytes a row (< 256)
                stb     t_bpr,pcr
                lda     5,x             ; colours: a byte of colour c
                ldb     #$FF            ;   is c x $FF (2), c x $55 (4) or
                cmpa    #2              ;   c x $11 (16)
                beq     td_m
                ldb     #$55
                cmpa    #4
                beq     td_m
                ldb     #$11
td_m            stb     t_mul,pcr
                sta     t_cols,pcr
                lda     #1              ; colour 1's byte
                mul
                stb     t_one,pcr
                leay    t_bar,pcr       ; the bars' row: byte i is colour
                clr     t_i,pcr         ;   i x colours / bytes a row
td_b            lda     t_i,pcr
                ldb     t_cols,pcr
                mul
                pshs    d
                ldb     t_bpr,pcr       ; D / bytes a row
                clra
                std     t_div,pcr
                puls    d
                lbsr    t_divd          ; A = the colour
                ldb     t_mul,pcr
                mul
                stb     ,y+
                inc     t_i,pcr
                lda     t_i,pcr
                cmpa    t_bpr,pcr
                blo     td_b
                lda     t_one,pcr       ; the frame's sides
                leax    t_bar,pcr
                sta     ,x
                ldb     t_bpr,pcr       ; (B unsigned: ABX, not B,X)
                decb
                abx
                sta     ,x
                leay    t_top,pcr       ; the frame's top and bottom row
                ldb     t_bpr,pcr
td_t            sta     ,y+
                decb
                bne     td_t
                ldd     #0              ; every line
                std     t_off,pcr
                std     t_y,pcr
td_y            ldx     t_rec,pcr
                ldd     t_y,pcr
                leay    t_top,pcr
                cmpd    #0
                beq     td_r
                addd    #1
                cmpd    3,x
                beq     td_r
                leay    t_bar,pcr
td_r            lbsr    t_put
                ldd     t_off,pcr
                addb    t_bpr,pcr
                adca    #0
                std     t_off,pcr
                ldd     t_y,pcr
                addd    #1
                std     t_y,pcr
                ldx     t_rec,pcr
                cmpd    3,x
                blo     td_y
                rts

; t_put: Y = a row: to the screen at t_off (VidMap, past an 8K's end too)
t_put           sty     t_src,pcr
                lda     t_bpr,pcr
                sta     t_left,pcr
                ldd     t_off,pcr
tp_m            pshs    d               ; (the place: VidMap changes D)
                ldx     t_rec,pcr
                jsr     [12,x]          ; VidMap: Y there, X bytes in this 8K
                cmpx    #256
                bhs     tp_all
                tfr     x,d
                cmpb    t_left,pcr
                bhs     tp_all
                stb     t_n,pcr         ; this 8K's part, then the rest
                bra     tp_c
tp_all          lda     t_left,pcr
                sta     t_n,pcr
tp_c            ldx     t_src,pcr
                ldb     t_n,pcr
tp_l            lda     ,x+
                sta     ,y+
                decb
                bne     tp_l
                stx     t_src,pcr
                puls    d
                addb    t_n,pcr
                adca    #0
                pshs    a
                lda     t_left,pcr
                suba    t_n,pcr
                sta     t_left,pcr
                puls    a
                tst     t_left,pcr
                bne     tp_m
                rts

; t_divd: D / t_div (16-bit, small) -> A
t_divd          clr     t_q,pcr
tdv_l           cmpd    t_div,pcr
                blo     tdv_x
                subd    t_div,pcr
                inc     t_q,pcr
                bra     tdv_l
tdv_x           lda     t_q,pcr
                rts

dlg             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,24
                fdb     s_no
                fcb     OK,2,72
                fcb     0
s_no            fcn     "GIME Test needs a Color Computer 3."

t_at            fdb     0
t_rec           fdb     0
t_end           fdb     0
t_off           fdb     0
t_y             fdb     0
t_src           fdb     0
t_div           fdb     0
t_bpr           fcb     0
t_mul           fcb     0
t_cols          fcb     0
t_one           fcb     0
t_i             fcb     0
t_q             fcb     0
t_n             fcb     0
t_left          fcb     0
t_bar           zmb     160
t_top           zmb     160
                fcb     0,0,0
mod_end         equ     *
