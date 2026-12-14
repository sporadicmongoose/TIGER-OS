; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; uitabs.inc: a row of tabs under a window's title bar, for the Panels
; module and System Info (2026-11-14: pages as tabs, as OS/2's
; notebooks; meant for the UI Library once it has room - TODO). The
; includer has ui_rec (UR_PGT: the title bar's bottom line; UR_L, UR_R).
;
; 0.628 (2026-11-14, with a picture of OS/2 Warp's notebook:
; "ok integrate it"; ideas only, TIGER's own drawing): each tab has
; slanted sides, two rows up for each pixel in, and overlaps the next by
; its slant; those behind are drawn right to left, so each covers the
; one on its right, and the front one last, on top, open at its foot.
; When they do not all fit, two arrows at the row's right end turn to
; the tab before or after the front one, and the row starts far enough
; along that the front one shows.
;
; p_tabs: A = the tab in front, B = how many (up to TB_MAX), X = their
; names (each ending in 0, one after another). Rows UR_PGT+2..UR_PGT+13
; (the foot line across the window at UR_PGT+13). A program's page is
; drawn below, inside the tab, as before.
; p_tabhit: (after p_tabs) A = the tab the pointer asks for, or $FF
; (negative): none. B and X as p_tabs, kept for the callers' sake.
;----------------------------------------------------------------------
TB_MAX          equ     8
TB_SL           equ     5               ; the slant: pixels in, top to foot
TB_AW           equ     24              ; the arrows' room at the right
p_tabs          sta     tb_f,pcr
                stb     tb_n,pcr
                cmpb    #TB_MAX
                bls     tb_n8
                ldb     #TB_MAX
                stb     tb_n,pcr
tb_n8           lbsr    tb_lay          ; where each one goes
                clra                    ; the row cleared
                jsr     SetPattern
                lda     ui_rec+UR_PGT,pcr
                inca
                sta     <r2L
                adda    #12
                sta     <r2H
                ldd     ui_rec+UR_L,pcr
                addd    #1
                std     <r3
                ldd     ui_rec+UR_R,pcr
                subd    #1
                std     <r4
                jsr     Rectangle
                lda     ui_rec+UR_PGT,pcr      ; its foot: a line across
                adda    #13
                sta     <r11L
                lda     #$FF
                jsr     HorizontalLine
                lda     tb_e,pcr        ; those behind, right to left
tb_bk           deca
                bmi     tb_fr
                cmpa    tb_s,pcr
                blo     tb_fr
                cmpa    tb_f,pcr
                beq     tb_bk
                sta     tb_i,pcr
                lbsr    tb_one
                lda     tb_i,pcr
                bra     tb_bk
tb_fr           lda     tb_f,pcr        ; the front one, on top
                sta     tb_i,pcr
                lbsr    tb_one
                tst     tb_ar,pcr
                lbne    tb_arw
                rts

p_tabhit        lda     <mouseYPos      ; on the row at all?
                suba    ui_rec+UR_PGT,pcr
                bls     tbh_no
                cmpa    #13
                bhi     tbh_no
                tst     tb_ar,pcr       ; the arrows?
                beq     tbh_t
                ldd     ui_rec+UR_R,pcr
                subd    #TB_AW
                cmpd    <mouseXPos
                bhi     tbh_t
                addd    #TB_AW/2
                cmpd    <mouseXPos
                bhi     tbh_l
                lda     tb_f,pcr        ; right: the one after
                inca
                cmpa    tb_n,pcr
                bhs     tbh_no
                rts
tbh_l           lda     tb_f,pcr        ; left: the one before
                beq     tbh_no
                deca
                rts
tbh_t           lda     tb_f,pcr        ; the front one first: it is on top
                bsr     tbh_in
                bcs     tbh_y
                lda     tb_s,pcr        ; then left to right, as they cover
tbh_lp          cmpa    tb_e,pcr
                bhs     tbh_no
                bsr     tbh_in
                bcs     tbh_y
                inca
                bra     tbh_lp
tbh_y           rts
tbh_no          lda     #$FF
                rts
; A = a shown tab: C set if the pointer is across it (A kept)
tbh_in          pshs    a
                cmpa    tb_s,pcr
                blo     tbi_n
                cmpa    tb_e,pcr
                bhs     tbi_n
                lbsr    tb_get
                ldd     <mouseXPos
                cmpd    tb_xs,pcr
                blo     tbi_n
                cmpd    tb_xe,pcr
                bhi     tbi_n
                orcc    #1
                puls    a,pc
tbi_n           andcc   #$FE
                puls    a,pc

; the names found and measured; tb_s..tb_e the tabs shown, tb_x their
; left ends; tb_ar set when they do not all fit
tb_lay          stx     tb_p,pcr
                clr     tb_i,pcr
tbl_nm          lda     tb_i,pcr        ; each name: where, how wide
                cmpa    tb_n,pcr
                bhs     tbl_go
                ldx     tb_p,pcr
                leay    tb_nm,pcr
                lsla
                stx     a,y
                lbsr    tb_w
                lda     tb_i,pcr
                leay    tb_wd,pcr
                stb     a,y
                ldx     tb_p,pcr
tbl_sk          tst     ,x+
                bne     tbl_sk
                stx     tb_p,pcr
                inc     tb_i,pcr
                bra     tbl_nm
tbl_go          clr     tb_ar,pcr       ; all of them, from the first?
                clr     tb_s,pcr
                ldd     ui_rec+UR_R,pcr
                subd    #2
                std     tb_lm,pcr
                bsr     tbl_one
                lda     tb_e,pcr
                cmpa    tb_n,pcr
                bhs     tbl_x
                inc     tb_ar,pcr       ; no: arrows, and the row starts so
                ldd     ui_rec+UR_R,pcr ;   the front one shows
                subd    #TB_AW+2
                std     tb_lm,pcr
tbl_ag          bsr     tbl_one
                lda     tb_f,pcr
                cmpa    tb_e,pcr
                blo     tbl_x
                inc     tb_s,pcr
                bra     tbl_ag
tbl_x           rts
; laid out from tb_s: tb_e = the first one past tb_lm
tbl_one         ldd     ui_rec+UR_L,pcr
                addd    #4
                std     tb_xs,pcr
                lda     tb_s,pcr
                sta     tb_i,pcr
tbo_lp          lda     tb_i,pcr
                sta     tb_e,pcr
                cmpa    tb_n,pcr
                bhs     tbo_x
                leay    tb_x,pcr
                lsla
                ldx     tb_xs,pcr
                stx     a,y
                lda     tb_i,pcr
                lbsr    tb_get          ; (its right end)
                ldd     tb_xe,pcr
                cmpd    tb_lm,pcr
                bhi     tbo_x
                subd    #TB_SL          ; the next, overlapping it
                std     tb_xs,pcr
                inc     tb_i,pcr
                bra     tbo_lp
tbo_x           rts
; A = a tab: tb_xs, tb_xe its ends, tb_pn its name
tb_get          leay    tb_x,pcr
                pshs    a
                lsla
                ldx     a,y
                stx     tb_xs,pcr
                leay    tb_nm,pcr
                ldx     a,y
                stx     tb_pn,pcr
                puls    a
                leay    tb_wd,pcr
                ldb     a,y
                clra
                addd    #2*TB_SL+8
                addd    tb_xs,pcr
                std     tb_xe,pcr
                rts

; one tab, tb_i: white inside, slanted sides, its top, its name; behind,
; closed at its foot; in front, open
tb_one          lda     tb_i,pcr
                bsr     tb_get
                lda     ui_rec+UR_PGT,pcr
                adda    #3
                sta     tb_y,pcr
tb1_r           lda     ui_rec+UR_PGT,pcr      ; a row: how far in its sides
                adda    #13
                suba    tb_y,pcr
                lsra
                clrb
                exg     a,b
                std     tb_o,pcr
                lda     tb_y,pcr
                sta     <r11L
                ldd     tb_xs,pcr       ; inside: cleared
                addd    tb_o,pcr
                addd    #1
                std     <r3
                ldd     tb_xe,pcr
                subd    tb_o,pcr
                subd    #1
                std     <r4
                clra
                jsr     HorizontalLine
                lda     tb_y,pcr        ; its sides
                sta     <r11L
                ldd     tb_xs,pcr
                addd    tb_o,pcr
                lbsr    tb_pt
                lda     tb_y,pcr
                sta     <r11L
                ldd     tb_xe,pcr
                subd    tb_o,pcr
                lbsr    tb_pt
                inc     tb_y,pcr
                lda     tb_y,pcr
                suba    ui_rec+UR_PGT,pcr
                cmpa    #13
                blo     tb1_r
                lda     ui_rec+UR_PGT,pcr      ; its top
                adda    #2
                sta     <r11L
                ldd     tb_xs,pcr
                addd    #TB_SL
                std     <r3
                ldd     tb_xe,pcr
                subd    #TB_SL
                std     <r4
                lda     #$FF
                jsr     HorizontalLine
                clr     <currentMode    ; its name
                ldd     tb_xs,pcr
                addd    #TB_SL+4
                std     <r11
                lda     ui_rec+UR_PGT,pcr
                adda    #10
                sta     <r1H
                ldx     tb_pn,pcr
                stx     <r0
                jsr     PutString
                lda     ui_rec+UR_PGT,pcr      ; its foot
                adda    #13
                sta     <r11L
                ldd     tb_xs,pcr
                std     <r3
                ldd     tb_xe,pcr
                std     <r4
                lda     tb_i,pcr
                cmpa    tb_f,pcr
                bne     tb1_b
                ldd     tb_xs,pcr       ; in front: open, its sides kept
                addd    #1
                std     <r3
                ldd     tb_xe,pcr
                subd    #1
                std     <r4
                clra
                jmp     HorizontalLine
tb1_b           lda     #$FF            ; behind: closed
                jmp     HorizontalLine
; D = x, r11L = the row: a point drawn
tb_pt           std     <r3
                andcc   #$F6
                orcc    #$01
                jmp     DrawPoint

; the arrows at the row's right end: two boxes, a triangle in each
tb_arw          ldd     ui_rec+UR_R,pcr
                subd    #TB_AW
                std     tb_xs,pcr
                lbsr    tba_box
                ldd     tb_xs,pcr       ; left: points left
                addd    #3
                std     tb_xe,pcr
                lda     #1
                sta     tb_o,pcr
tba_l           lbsr    tba_col
                ldd     tb_xe,pcr
                addd    #1
                std     tb_xe,pcr
                inc     tb_o,pcr
                lda     tb_o,pcr
                cmpa    #4
                bls     tba_l
                ldd     ui_rec+UR_R,pcr
                subd    #TB_AW/2
                std     tb_xs,pcr
                lbsr    tba_box
                ldd     tb_xs,pcr       ; right: points right
                addd    #7
                std     tb_xe,pcr
                lda     #1
                sta     tb_o,pcr
tba_r           lbsr    tba_col
                ldd     tb_xe,pcr
                subd    #1
                std     tb_xe,pcr
                inc     tb_o,pcr
                lda     tb_o,pcr
                cmpa    #4
                bls     tba_r
                rts
; a box, tb_xs..tb_xs+10, rows UR_PGT+3..UR_PGT+12, white inside
tba_box         clra
                jsr     SetPattern
                bsr     tba_rc
                jsr     Rectangle
                bsr     tba_rc
                lda     #$FF
                jmp     FrameRectangle
tba_rc          lda     ui_rec+UR_PGT,pcr
                adda    #3
                sta     <r2L
                adda    #9
                sta     <r2H
                ldd     tb_xs,pcr
                std     <r3
                addd    #10
                std     <r4
                rts
; a column of the triangle at tb_xe, tb_o rows tall each way of the middle
tba_col         lda     ui_rec+UR_PGT,pcr
                adda    #8
                tfr     a,b
                suba    tb_o,pcr
                inca
                addb    tb_o,pcr
                decb
                exg     a,b             ; (A bottom, B top, as the bar's)
                std     <r3
                ldd     tb_xe,pcr
                std     <r4
                lda     #$FF
                jmp     VerticalLine

tb_f            fcb     0               ; the front one
tb_n            fcb     0               ; how many
tb_i            fcb     0
tb_s            fcb     0               ; the first shown
tb_e            fcb     0               ; past the last shown
tb_ar           fcb     0               ; arrows shown
tb_y            fcb     0
tb_o            fdb     0
tb_p            fdb     0
tb_pn           fdb     0
tb_xs           fdb     0
tb_xe           fdb     0
tb_lm           fdb     0
tb_nm           rmb     2*TB_MAX
tb_x            rmb     2*TB_MAX
tb_wd           rmb     TB_MAX
; X = a string -> D = its width (X kept)
tb_w            pshs    x
                ldd     #0
                pshs    d
tbw_l           lda     ,x+
                beq     tbw_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     tbw_l
tbw_x           puls    d,x,pc
