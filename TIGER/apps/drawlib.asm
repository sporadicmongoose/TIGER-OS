; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; drawlib.asm - TIGER's Draw Library (2026-12-29): drawing after X11's model,
; one record that says how, calls that say what and where; include/draw.inc.
; Called through IOCall (64-95; tkIx = the call's number / 3), every register
; as the caller left it.
;
; Everything is made of boxes: a line of runs, a polygon and an ellipse of a
; run a row. dl_box cuts one to the clip box and hands it to the Kernal's
; Rectangle (black, white), InvertRectangle, or DM_COLOR (the other colours),
; so it draws on every screen TIGER has, and black and white need no other
; module. The program's r0-r15 and the text's settings are put back.
; Into a picture (GC_PIC) dl_box goes to op_pic, a copy to dc_go: see "Pictures
; in far memory".
; Built twice from this file (2026-12-29): with PICTURES it is "Draw Library";
; without, "Draw 64K", which a machine with no extended RAM loads in its place
; (apps/startup.asm), 7 pool pages smaller: DR_NEWPIC answers NO_MEMORY.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "displib.inc"
                include "draw3.inc"
                include "draw.inc"

                ifndef  NOPICS          ; (apps/draw64.asm: without them)
PICTURES        equ     1
                endc

BANDH           equ     4               ; rows at a time,
BANDW           equ     40              ;   bytes a row (320 dots)
OLDN            equ     80              ; a letter's bytes, at most
MAXV            equ     34              ; a polygon's points
; an edge
E_Y0            equ     0
E_Y1            equ     2
E_X             equ     4               ; X now, rounded up,
E_F             equ     6               ;   less E_F / E_DY
E_Q             equ     8               ; a row's step: E_Q + E_R / E_DY
E_R             equ     10
E_SIZE          equ     12              ; (DY: E_Y1 - E_Y0)

; after the module: its memory. Polygons need the first three; copies, images
; and text the others, never at the same time: the same place
DL_EDGE         equ     0
DL_CROSS        equ     DL_EDGE+MAXV*E_SIZE
DL_PTS          equ     DL_CROSS+MAXV*2
DL_DATA         equ     DL_PTS+MAXV*PT_SIZE
DL_BAND         equ     0               ; a band of a picture and which of its
DL_MASK         equ     DL_BAND+BANDH*BANDW ;   dots are drawn; a cut letter's sides
DL_OLD          equ     DL_MASK+BANDH*BANDW ; what was behind a letter, and
                ifgt    DL_OLD+2*OLDN-DL_DATA ; the same turned round
                error   "drawlib: DL_DATA"
                endc


; What the inner loops work with, in page zero: r0, r1, r5-r10, r12-r15 are the
; program's, kept in dl_keep while a call runs (r2-r4, r11 are the Kernal's
; drawing calls'). Text and numbers use r0 as well, lines and ellipses never at
; the same time
bx_l            equ     r12
bx_r            equ     r13
bx_t            equ     r14
bx_b            equ     r15
ln_a0           equ     r5
ln_rs           equ     r6
ln_b0           equ     r7
ln_da           equ     r8
ln_db           equ     r9
ln_sa           equ     r10
ln_sb           equ     r0
ln_p0           equ     r1
sq_n            equ     r5
sq_r            equ     r5+2
sq_q            equ     r5+5
sq_t            equ     r5+7
ar_hh           equ     r5+10
ar_ww           equ     r0
ml              equ     r5+2

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     dl_exports      ; (the "entry": the export table)
                fdb     DL_DATA
                ifdef   PICTURES
mod_name        fcs     "Draw Library"
                else
mod_name        fcs     "Draw 64K"
                endc
dl_exports      fdb     dl_main

dl_main         pshs    d,x,y,u         ; 0 A, 1 B, 2 X, 4 Y, 6 U
                sts     dl_sp,pcr
                stu     dl_gc,pcr
                leau    dl_keep,pcr     ; r0-r15
                ldx     #r0
                lbsr    mv_32
                ldd     curPattern
                std     ,u++
                ldd     windowTop       ; and windowBottom
                std     ,u++
                ldd     leftMargin
                std     ,u++
                ldd     rightMargin
                std     ,u++
                lda     currentMode
                sta     ,u
                ifdef   PICTURES
                ldd     #PM_NONE
                std     pm_cur,pcr
                endc
                ldb     tkIx
                cmpb    #DL_N
                bhs     dl_none
                tstb
                beq     dlm_2           ; (DR_INIT: the record isn't there yet)
                cmpb    #DR_NEWPIC/3
                beq     dlm_2
                cmpb    #DR_FREEPIC/3
                beq     dlm_2
                lbsr     dl_clip
                ldb     tkIx
dlm_2           lda     #3
                mul
                leau    dl_tab,pcr
                leau    b,u
                stu     dl_op,pcr       ; (for the jump alone)
                ldd     ,s
                ldx     2,s
                ldy     4,s
                ldu     dl_gc,pcr
                jsr     [dl_op,pcr]
                bra     dl_ok
dl_none         ldx     #NOT_AVAILABLE
; dl_err: X = the error, from any depth
dl_err          lds     dl_sp,pcr
                stx     2,s
                bsr     dl_back
                puls    d,x,y,u
                orcc    #1
                rts
dl_ok           bsr     dl_back
                puls    d,x,y,u
                andcc   #$FE
                rts
dl_inv          ldx     #INV_PARAM
                bra     dl_err

dl_back         equ     *
                ifdef   PICTURES
                lbsr    pm_un           ; (a picture's page let go,
                lbsr    tp_end          ;   text's strip)
                endc
                leax    dl_keep,pcr
                ldu     #r0
                bsr     mv_32
                ldd     ,x++
                std     curPattern
                ldd     ,x++
                std     windowTop
                ldd     ,x++
                std     leftMargin
                ldd     ,x++
                std     rightMargin
                lda     ,x
                sta     currentMode
                rts
; 32 bytes from X to U, both after them
mv_32           ldb     #16
                pshs    b
mv_1            ldd     ,x++
                std     ,u++
                dec     ,s
                bne     mv_1
                puls    b,pc

dl_tab          lbra    d_init
                lbra    d_lines
                lbra    d_segs
                lbra    d_rects
                lbra    d_fill
                lbra    d_poly
                lbra    d_arcs
                lbra    d_farcs
                lbra    d_text
                lbra    d_width
                lbra    d_copy
                lbra    d_image
                lbra    d_clear
                lbra    d_new
                lbra    d_free
                lbra    d_num
DL_N            equ     (*-dl_tab)/3

; dl_clip: U = the record: the clip box cut to the screen, the origin
dl_clip         ldu     dl_gc,pcr
                ldd     GC_X,u
                std     dl_ox,pcr
                ldd     GC_Y,u
                std     dl_oy,pcr
                ldd     GC_L,u
                bpl     dlc_1
                ldd     #0
dlc_1           std     dl_cl,pcr
                lda     GC_PIC,u
                ifndef  PICTURES
                bne     dl_inv          ; (there are none)
                else
                sta     dl_pic,pcr
                beq     dlc_s
                pshs    u
                leau    pq,pcr
                lbsr    pm_open
                puls    u
                ldd     pq+PX_W,pcr
                bra     dlc_w
                endc
dlc_s           ldd     scrWidth
dlc_w           subd    #1
                cmpd    GC_R,u
                ble     dlc_2
                ldd     GC_R,u
dlc_2           std     dl_cr,pcr
                ldd     GC_T,u
                bpl     dlc_3
                ldd     #0
dlc_3           std     dl_ct,pcr
                ldb     scrHeight
                clra
                ifdef   PICTURES
                tst     dl_pic,pcr
                beq     dlc_h
                ldd     pq+PX_HT,pcr
                endc
dlc_h           subd    #1
                cmpd    GC_B,u
                ble     dlc_4
                ldd     GC_B,u
dlc_4           std     dl_cb,pcr
                rts

; dl_how: what the shapes are drawn with, by the record. Every register kept
dl_how          pshs    d,x,y,u
                ldu     dl_gc,pcr
                lda     GC_FUNC,u
                cmpa    #GXF_INVERT
                bne     dlh_1
                leax    op_inv,pcr
                ifdef   PICTURES
                sta     px_i,pcr
                tst     dl_pic,pcr
                beq     dlh_x
                leax    op_pic,pcr
                endc
                bra     dlh_x
dlh_1           cmpa    #GXF_COPY
                lbne     dl_inv
                lda     GC_FG,u
dlh_c           sta     dl_col,pcr      ; (A = a colour)
                ifdef   PICTURES
                tst     dl_pic,pcr
                lbne    px_col
                endc
                leax    op_rect,pcr
                ldb     #1              ; black: GEOS's pattern 1; white: 0
                tsta
                beq     dlh_p
                clrb
                cmpa    #15
                beq     dlh_p
                leax    op_col,pcr
                bra     dlh_x
dlh_p           pshs    x
                tfr     b,a
                jsr     SetPattern
                puls    x
dlh_x           stx     dl_op,pcr
                puls    d,x,y,u,pc
; the same for the background (DR_CLEAR)
                ifdef   PICTURES
dl_howf         pshs    d,x,y,u         ; (GC_FG, whatever GC_FUNC)
                ldu     dl_gc,pcr
                lda     GC_FG,u
                bra     dlh_c
                endc
dl_howb         pshs    d,x,y,u
                ldu     dl_gc,pcr
                lda     GC_BG,u
                cmpa    #$FF
                bne     dlh_c
                lda     #15
                bra     dlh_c

; r2-r4 = a box on the screen: every register may go
op_rect         jmp     Rectangle
op_inv          jmp     InvertRectangle
op_col          lda     dl_col,pcr
                clrb
                DM      DM_COLOR
                bcc     opc_x
                lbra    dl_err
opc_x           rts

;----------------------------------------------------------------------
; dl_box: bx_l, bx_r, bx_t, bx_b (screen dots, signed, the last ones in it)
; cut and drawn. Registers go.
;----------------------------------------------------------------------
dl_box          ldd     <bx_l
                cmpd    dl_cl,pcr
                bge     dbx_1
                ldd     dl_cl,pcr
dbx_1           std     <r3
                ldd     <bx_r
                cmpd    dl_cr,pcr
                ble     dbx_2
                ldd     dl_cr,pcr
dbx_2           std     <r4
                cmpd    <r3
                blt     dbx_x
                ldx     <bx_t
                cmpx    dl_ct,pcr
                bge     dbx_3
                ldx     dl_ct,pcr
dbx_3           ldd     <bx_b
                cmpd    dl_cb,pcr
                ble     dbx_4
                ldd     dl_cb,pcr
dbx_4           pshs    x
                cmpd    ,s++
                blt     dbx_x
                stb     <r2H
                tfr     x,d
                stb     <r2L
                jmp     [dl_op,pcr]
dbx_x           rts

; dl_get: X = a box of the caller's: bx_* from it. Carry set: nothing in it
dl_get          leay    dl_ox,pcr
                ldu     #bx_l
                bsr     dlg_1
                bcs     dlg_x
                leax    2,x
                leay    dl_oy,pcr
                ldu     #bx_t
                bsr     dlg_1
                leax    -2,x
dlg_x           rts
; ,x the corner, 4,x the size, ,y the origin -> ,u the first, 2,u the last
dlg_1           ldd     ,x
                addd    ,y
                std     ,u
                ldd     4,x
                beq     dlg_n
                subd    #1
                bpl     dlg_2
                ldd     #$7FFF
dlg_2           addd    ,u
                bvc     dlg_3
                ldd     #$7FFF
dlg_3           std     2,u
                andcc   #$FE
                rts
dlg_n           orcc    #1
                rts

;----------------------------------------------------------------------
; DR_INIT
;----------------------------------------------------------------------
d_init          pshs    u
                ldb     #GC_SIZE
di_1            clr     ,u+
                decb
                bne     di_1
                puls    u
                ldd     #GC_SIZE*256+GXF_COPY
                std     GC_LEN,u
                ldd     #0*256+$FF      ; black, nothing behind it
                std     GC_FG,u
                lda     #1
                sta     GC_LW,u
                ldd     scrWidth
                subd    #1
                std     GC_R,u
                ldb     scrHeight
                decb
                clra
                std     GC_B,u
                rts

;----------------------------------------------------------------------
; DR_FILL, DR_CLEAR, DR_RECTS: X = boxes, B = how many
;----------------------------------------------------------------------
d_clear         lbsr     dl_howb
                bra     df_0
d_fill          lbsr    dl_how
df_0            tstb
                beq     df_x
df_l            pshs    b,x
                bsr     dl_get
                bcs     df_n
                lbsr    dl_box
df_n            puls    b,x
                leax    BX_SIZE,x
                decb
                bne     df_l
df_x            rts

d_rects         lbsr    dl_how
                tstb
                beq     df_x
dr_l            pshs    b,x
                lbsr    dl_get
                lbcs     dr_n
                ldu     dl_gc,pcr
                ldb     GC_LW,u
                bne     dr_1
                incb
dr_1            clra
                std     dl_t1,pcr       ; the line's width
                lslb
                rola
                std     dl_t2,pcr
                ldd     <bx_b        ; no room between the lines: filled
                subd    <bx_t
                cmpd    dl_t2,pcr
                blt     dr_f
                ldd     <bx_r
                subd    <bx_l
                cmpd    dl_t2,pcr
                blt     dr_f
                ldd     <bx_t
                ldx     <bx_b
                pshs    d,x
                addd    dl_t1,pcr       ; the top one
                subd    #1
                std     <bx_b
                lbsr    dl_box
                ldd     2,s             ; the bottom one
                std     <bx_b
                subd    dl_t1,pcr
                addd    #1
                std     <bx_t
                lbsr    dl_box
                puls    d,x             ; the sides between them
                addd    dl_t1,pcr
                std     <bx_t
                tfr     x,d
                subd    dl_t1,pcr
                std     <bx_b
                ldd     <bx_l
                ldx     <bx_r
                pshs    x
                addd    dl_t1,pcr
                subd    #1
                std     <bx_r
                lbsr    dl_box
                puls    d
                std     <bx_r
                subd    dl_t1,pcr
                addd    #1
                std     <bx_l
dr_f            lbsr    dl_box
dr_n            puls    b,x
                leax    BX_SIZE,x
                decb
                lbne     dr_l
                rts

;----------------------------------------------------------------------
; DR_LINES: X = points, B = how many, joined; DR_SEGS: B pairs of them
;----------------------------------------------------------------------
d_lines         lbsr    dl_how
dln_0           tstb
                beq     dln_x
                decb
                bne     dln_l
                incb                    ; (one point: a dot)
                bsr     ln_a
                bsr     ln_b
                bra     ln_go
dln_l           pshs    b,x
                bsr     ln_a
                leax    PT_SIZE,x
                bsr     ln_b
                bsr     ln_go
                puls    b,x
                leax    PT_SIZE,x
                decb
                beq     dln_x
                ldu     dl_gc,pcr       ; (inverted: the joint was twice)
                lda     GC_FUNC,u
                cmpa    #GXF_INVERT
                bne     dln_l
                pshs    b,x
                bsr     ln_a
                bsr     ln_b
                bsr     ln_go
                puls    b,x
                bra     dln_l
dln_x           rts
d_segs          lbsr    dl_how
                tstb
                beq     dln_x
dsg_l           pshs    b,x
                bsr     ln_a
                leax    PT_SIZE,x
                bsr     ln_b
                bsr     ln_go
                puls    b,x
                leax    2*PT_SIZE,x
                decb
                bne     dsg_l
                rts
; the point at X: the line's first (last) end
ln_a            leau    ln_x0,pcr
                bra     lna_1
ln_b            leau    ln_x1,pcr
lna_1           ldd     PT_X,x
                addd    dl_ox,pcr
                std     ,u
                ldd     PT_Y,x
                addd    dl_oy,pcr
                std     2,u
                rts

; ln_go: the line, in runs of dots of a row, or of a column if it is steep.
; ln_a0 the place along it, ln_b0 across; ln_da, ln_db how far; ln_sa, ln_sb
; + or - 1
ln_go           ldu     dl_gc,pcr
                ldb     GC_LW,u         ; the pen: ln_p0 before the dot, ln_p1
                bne     lng_1           ;   after it
                incb
lng_1           clra
                lsrb
                std     <ln_p0
                ldb     GC_LW,u
                bne     lng_2
                incb
lng_2           decb
                subd    <ln_p0
                std     ln_p1,pcr
                ldd     ln_x1,pcr       ; across and down, and their signs
                subd    ln_x0,pcr
                lbsr     ln_sgn
                stx     ln_t0,pcr
                std     ln_t1,pcr
                ldd     ln_y1,pcr
                subd    ln_y0,pcr
                lbsr     ln_sgn
                cmpd    ln_t1,pcr
                bhi     lng_st
                clr     ln_st,pcr       ; flat
                std     <ln_db
                stx     <ln_sb
                ldd     ln_t1,pcr
                std     <ln_da
                ldx     ln_t0,pcr
                stx     <ln_sa
                ldd     ln_x0,pcr
                ldx     ln_y0,pcr
                bra     lng_3
lng_st          std     <ln_da       ; steep
                stx     <ln_sa
                ldd     ln_t1,pcr
                std     <ln_db
                ldx     ln_t0,pcr
                stx     <ln_sb
                lda     #1
                sta     ln_st,pcr
                ldd     ln_y0,pcr
                ldx     ln_x0,pcr
lng_3           std     <ln_a0
                std     <ln_rs
                stx     <ln_b0
                ldd     <ln_db
                bne     lng_4
                ldd     <ln_da       ; straight: one run
                tst     <ln_sa
                bpl     lng_s
                coma
                comb
                addd    #1
lng_s           addd    <ln_a0
                std     <ln_a0
                bra     ln_run
lng_4           ldd     <ln_da       ; how many dots more, the error
                std     ln_n,pcr
                lsra
                rorb
                tfr     d,y             ; Y = the error
                ldx     ln_n,pcr
ln_l            tfr     y,d
                subd    <ln_db
                bpl     lnl_1
                addd    <ln_da
                tfr     d,y
                pshs    x,y
                bsr     ln_run
                puls    x,y
                ldd     <ln_b0
                addd    <ln_sb
                std     <ln_b0
                ldd     <ln_a0
                addd    <ln_sa
                std     <ln_rs
                bra     lnl_2
lnl_1           tfr     d,y
                ldd     <ln_a0
                addd    <ln_sa
lnl_2           std     <ln_a0
                leax    -1,x
                bne     ln_l
; the run from ln_rs to ln_a0
ln_run          ldd     <ln_rs
                ldx     <ln_a0
                cmpd    <ln_a0
                ble     lnr_1
                exg     d,x
lnr_1           ldu     #bx_l
                ldy     #bx_t
                tst     ln_st,pcr
                beq     lnr_2
                exg     u,y
lnr_2           subd    <ln_p0
                std     ,u
                tfr     x,d
                addd    ln_p1,pcr
                std     2,u
                ldd     <ln_b0
                subd    <ln_p0
                std     ,y
                ldd     <ln_b0
                addd    ln_p1,pcr
                std     2,y
                lbra    dl_box
; D signed -> D without its sign, X = + or - 1
ln_sgn          ldx     #1
                tsta
                bpl     lns_x
                leax    -2,x
                coma
                comb
                addd    #1
lns_x           rts

;----------------------------------------------------------------------
; DR_POLY: X = points, B = how many: filled, a dot on its left or top edge
; in it, one on its right or bottom edge not (X11's rule); where it covers
; itself twice, not (X11's EvenOddRule)
;----------------------------------------------------------------------
d_poly          lbsr    dl_how
dp_0            cmpb    #MAXV
                lbhi    dl_inv
                cmpb    #3
                blo     dp_x
                stb     dp_n,pcr
                stx     dp_p,pcr
                clr     dp_ne,pcr
                ldd     #$7FFF
                std     dp_top,pcr
                ldd     #$8000
                std     dp_bot,pcr
                leay    mod_end+DL_EDGE,pcr
                ldb     dp_n,pcr
dp_e            decb                    ; from the point X to the next one,
                pshs    b               ;   from the last to the first
                lbsr     ln_a
                leax    PT_SIZE,x
                tst     ,s
                bne     dp_e1
                ldx     dp_p,pcr
dp_e1           lbsr     ln_b
                pshs    x
                bsr     dp_edge
                puls    x
                puls    b
                tstb
                bne     dp_e
                tst     dp_ne,pcr
                beq     dp_x
                ldd     dp_top,pcr
                cmpd    dl_ct,pcr
                bge     dp_r0
                ldd     dl_ct,pcr
dp_r0           std     dp_y,pcr
dp_row          ldd     dp_y,pcr
                cmpd    dp_bot,pcr
                bge     dp_x
                cmpd    dl_cb,pcr
                bgt     dp_x
                lbsr     dp_do
                ldd     dp_y,pcr
                addd    #1
                std     dp_y,pcr
                bra     dp_row
dp_x            rts

; an edge from ln_x0, ln_y0 to ln_x1, ln_y1 at Y (level: none)
dp_edge         ldd     ln_y1,pcr
                subd    ln_y0,pcr
                beq     dp_x
                bpl     dpe_1
                ldd     ln_x0,pcr       ; downwards
                ldx     ln_x1,pcr
                std     ln_x1,pcr
                stx     ln_x0,pcr
                ldd     ln_y0,pcr
                ldx     ln_y1,pcr
                std     ln_y1,pcr
                stx     ln_y0,pcr
                subd    ln_y0,pcr
dpe_1           std     dl_t2,pcr       ; DY
                ldd     ln_y0,pcr
                std     E_Y0,y
                cmpd    dp_top,pcr
                bge     dpe_2
                std     dp_top,pcr
dpe_2           ldd     ln_y1,pcr
                std     E_Y1,y
                cmpd    dp_bot,pcr
                ble     dpe_3
                std     dp_bot,pcr
dpe_3           ldd     ln_x0,pcr
                std     E_X,y
                ldd     #0
                std     E_F,y
                ldd     ln_x1,pcr       ; the step: its whole part, rounded down,
                subd    ln_x0,pcr       ;   and what is left
                pshs    a
                bpl     dpe_4
                coma
                comb
                addd    #1
dpe_4           ldx     #0
                stx     E_R,y
                ldx     #16
                std     E_Q,y
dpe_d           lsl     E_Q+1,y
                rol     E_Q,y
                rol     E_R+1,y
                rol     E_R,y
                ldd     E_R,y
                subd    dl_t2,pcr
                blo     dpe_5
                std     E_R,y
                inc     E_Q+1,y
dpe_5           leax    -1,x
                bne     dpe_d
                tst     ,s+
                bpl     dpe_6
                ldd     #0              ; to the left
                subd    E_Q,y
                std     E_Q,y
                ldd     E_R,y
                beq     dpe_6
                ldd     dl_t2,pcr
                subd    E_R,y
                std     E_R,y
                ldd     E_Q,y
                subd    #1
                std     E_Q,y
dpe_6           ldd     dl_ct,pcr       ; what is above the clip box: stepped over
                subd    E_Y0,y
                ble     dpe_8
                cmpd    dl_t2,pcr
                blo     dpe_7
                rts                     ; (all of it)
dpe_7           tfr     d,x
dpe_7l          bsr     dp_step
                leax    -1,x
                bne     dpe_7l
dpe_8           leay    E_SIZE,y
                inc     dp_ne,pcr
                rts
; the edge at Y a row down
dp_step         ldd     E_X,y
                addd    E_Q,y
                std     E_X,y
                ldd     E_F,y
                subd    E_R,y
                bpl     dps_1
                addd    E_Y1,y
                subd    E_Y0,y
                std     E_F,y
                ldd     E_X,y
                addd    #1
                std     E_X,y
                rts
dps_1           std     E_F,y
                rts

; the row dp_y
dp_do           leau    mod_end+DL_CROSS,pcr ; where the edges cross it, in order
                leay    mod_end+DL_EDGE,pcr
                lda     dp_ne,pcr
dpd_l           pshs    a
                ldd     dp_y,pcr
                cmpd    E_Y0,y
                blt     dpd_n
                cmpd    E_Y1,y
                bge     dpd_n
                ldd     E_X,y
                pshs    d,y
                leay    mod_end+DL_CROSS,pcr
                pshs    y
                tfr     u,x             ; put in its place from the end
dpd_s           cmpx    ,s
                beq     dpd_p
                ldd     -2,x
                cmpd    2,s
                ble     dpd_p
                std     ,x
                leax    -2,x
                bra     dpd_s
dpd_p           ldd     2,s
                std     ,x
                leau    2,u
                leas    4,s
                puls    y
                bsr     dp_step
dpd_n           leay    E_SIZE,y
                puls    a
                deca
                bne     dpd_l
                clr     ,u              ; (the end: two and two)
                ldd     dp_y,pcr
                std     <bx_t
                std     <bx_b
                leax    mod_end+DL_CROSS,pcr
                pshs    u
dpd_o           leay    2,x
                cmpy    ,s
                bhs     dpd_x
                ldd     ,x++
                std     <bx_l
                ldd     ,x++
                subd    #1
                std     <bx_r
                cmpd    <bx_l
                blt     dpd_o
                pshs    x
                lbsr    dl_box
                puls    x
                bra     dpd_o
dpd_x           puls    u,pc

;----------------------------------------------------------------------
; DR_FARCS, DR_ARCS: X = arcs, B = how many: ellipses, or parts of them
;----------------------------------------------------------------------
d_farcs         clr     ar_ln,pcr
                bra     da_0
d_arcs          lda     #1
                sta     ar_ln,pcr
da_0            lbsr    dl_how
                tstb
                beq     da_x
da_l            pshs    b,x
                bsr     da_one
                puls    b,x
                leax    AR_SIZE,x
                decb
                bne     da_l
da_x            rts
da_one          ldd     BX_W,x
                beq     da_x
                cmpd    #1023
                lbhi    dl_inv
                std     ar_w,pcr
                ldd     BX_H,x
                beq     da_x
                tsta
                lbne    dl_inv
                stb     ar_h,pcr
                tst     AR_LEN,x
                lbne    da_part
                ldd     BX_X,x
                addd    dl_ox,pcr
                std     ar_x,pcr
                ldd     BX_Y,x
                addd    dl_oy,pcr
                std     ar_y,pcr
                clrb                    ; row by row, two at once
da_row          stb     ar_v,pcr
                clra
                addd    ar_y,pcr
                std     <bx_t
                std     <bx_b
                bsr     da_run
                ldb     ar_h,pcr
                decb
                subb    ar_v,pcr
                cmpb    ar_v,pcr
                beq     da_n
                clra
                addd    ar_y,pcr
                std     <bx_t
                std     <bx_b
                lbsr     da_put
da_n            ldb     ar_v,pcr
                incb
                lda     ar_h,pcr
                inca                    ; (a height of 255: 128 rows)
                beq     da_128
                lsra
da_c            pshs    a
                cmpb    ,s+
                blo     da_row
                rts
da_128          lda     #128
                bra     da_c

; ar_v's row: where it starts and, for a line, where the inside does
da_run          ldd     ar_w,pcr
                std     <ar_ww
                lda     ar_h,pcr
                sta     <ar_hh
                lda     ar_v,pcr
                lbsr    ar_lo
                std     ar_o,pcr
                tst     ar_ln,pcr
                beq     da_put
                ldu     dl_gc,pcr
                lda     GC_LW,u
                bne     dau_1
                inca
dau_1           sta     dl_t1,pcr
                ldd     #$7FFF          ; (no inside in this row)
                std     ar_i,pcr
                lda     ar_v,pcr
                suba    dl_t1,pcr
                bcs     da_put
                sta     dl_t1+1,pcr
                lda     ar_h,pcr
                suba    dl_t1,pcr
                bls     da_put
                suba    dl_t1,pcr
                bls     da_put
                sta     <ar_hh
                ldb     dl_t1,pcr
                lslb
                clra
                std     dl_t2,pcr
                ldd     ar_w,pcr
                subd    dl_t2,pcr
                ble     da_put
                std     <ar_ww
                lda     dl_t1+1,pcr
                bsr     ar_lo
                addb    dl_t1,pcr
                adca    #0
                std     ar_i,pcr
; the row bx_t: all of it, or its two ends
da_put          ldd     ar_o,pcr
                addd    ar_x,pcr
                std     <bx_l
                ldd     ar_x,pcr
                addd    ar_w,pcr
                subd    #1
                subd    ar_o,pcr
                std     <bx_r
                tst     ar_ln,pcr
                beq     dat_1
                ldd     ar_i,pcr
                cmpd    #$7FFF
                bne     dat_2
dat_1           lbra    dl_box
dat_2           subd    #1              ; the inside's first, less one: the left
                cmpd    ar_o,pcr        ;   end's last, one dot at least
                bge     dat_3
                ldd     ar_o,pcr
dat_3           pshs    d
                ldd     <bx_r
                pshs    d
                ldd     2,s
                addd    ar_x,pcr
                std     <bx_r
                lbsr    dl_box
                puls    d
                std     <bx_r
                ldd     ar_x,pcr
                addd    ar_w,pcr
                subd    #1
                subd    ,s++
                std     <bx_l
                lbra    dl_box

; ar_lo: the ellipse ar_ww wide, ar_hh high, its row A -> D = its first dot
; there. A dot's middle is in it if (2x+1-w)^2 h^2 + (2y+1-h)^2 w^2 <= w^2 h^2:
; |2x+1-w| <= w sqrt(h^2-c^2)/h, c = |2y+1-h|
ar_lo           tfr     a,b
                clra
                lslb
                rola
                addd    #1
                subb    <ar_hh
                sbca    #0
                bpl     arl_1
                negb
arl_1           stb     dl_t2,pcr       ; c
                lda     <ar_hh       ; h^2 - c^2 = (h-c)(h+c)
                suba    dl_t2,pcr
                ldb     <ar_hh
                addb    dl_t2,pcr       ; (h + c < 511: its carry apart)
                pshs    cc
                sta     dl_t2,pcr
                mul
                puls    cc
                bcc     arl_2
                adda    dl_t2,pcr
arl_2           std     <sq_n        ; its root, 8.8 bits: 16 steps
                clr     <sq_r
                clr     <sq_r+1
                clr     <sq_r+2
                ldd     #0
                std     <sq_q
                ldx     #8              ; the whole part: 16 bits are enough
sq_a            equ     *               ; two bits more
                lsl     <sq_n+1
                rol     <sq_n
                rol     <sq_r+2
                rol     <sq_r+1
                lsl     <sq_n+1
                rol     <sq_n
                rol     <sq_r+2
                rol     <sq_r+1
                ldd     <sq_q           ; 4q + 1
                lslb
                rola
                lslb
                rola
                incb
                std     <sq_t+1
                ldd     <sq_r+1
                subd    <sq_t+1
                bcs     sq_an
                std     <sq_r+1
                ldd     <sq_q           ; it goes: a 1
                lslb
                rola
                incb
                bra     sq_as
sq_an           ldd     <sq_q
                lslb
                rola
sq_as           std     <sq_q
                leax    -1,x
                bne     sq_a
                ldx     #8              ; the part after the point
sq_l            equ     *
                lsl     <sq_r+2
                rol     <sq_r+1
                rol     <sq_r
                lsl     <sq_r+2
                rol     <sq_r+1
                rol     <sq_r
                clr     <sq_t
                ldd     <sq_q
                lslb
                rola
                rol     <sq_t
                lslb
                rola
                rol     <sq_t
                incb
                std     <sq_t+1
                ldd     <sq_r+1
                subd    <sq_t+1
                tfr     d,y
                lda     <sq_r
                sbca    <sq_t
                bcs     sq_no
                sta     <sq_r
                sty     <sq_r+1
                ldd     <sq_q
                lslb
                rola
                incb
                bra     sq_s
sq_no           ldd     <sq_q
                lslb
                rola
sq_s            std     <sq_q
                leax    -1,x
                bne     sq_l
; w times it, 24 bits and the last 8 away, over h
                ldd     <sq_q        ; (its low byte times w's low)
                lda     <ar_ww+1
                mul
                sta     <ml+2        ; the product's bits 8-15
                clr     <ml
                clr     <ml+1
                lda     <sq_q
                ldb     <ar_ww+1
                mul
                addd    <ml+1
                std     <ml+1
                rol     <ml
                lda     <sq_q+1
                ldb     <ar_ww
                mul
                addd    <ml+1
                std     <ml+1
                bcc     arl_3
                inc     <ml
arl_3           lda     <sq_q
                ldb     <ar_ww
                mul
                addd    <ml
                std     <ml
                tst     <ar_ww          ; / h. Less than 256 wide: it is less than
                bne     arl_w           ;   256 h, 8 steps do
                ldd     <ml+1
                ldx     #8
arl_e           lslb
                rola
                bcs     arl_e1
                cmpa    <ar_hh
                blo     arl_e2
arl_e1          suba    <ar_hh
                incb
arl_e2          leax    -1,x
                bne     arl_e
                clra
                std     <ml+1
                bra     arl_q
arl_w           clra
                ldx     #24
arl_d           lsl     <ml+2
                rol     <ml+1
                rol     <ml
                rola
                bcs     arl_4
                cmpa    <ar_hh
                blo     arl_5
arl_4           suba    <ar_hh
                inc     <ml+2
arl_5           leax    -1,x
                bne     arl_d
arl_q           equ     *
                ldd     <ar_ww       ; (w - 1 - it) / 2, rounded up
                subd    <ml+1
                bgt     arl_6
                ldd     #0
arl_6           lsra
                rorb
                rts

; a part of an ellipse: points on it every 1/32 turn, joined, or a polygon
; with its middle
da_part         ldd     BX_X,x
                std     ar_x,pcr
                ldd     BX_Y,x
                std     ar_y,pcr
                lda     AR_FROM,x
                ldb     AR_LEN,x
                bpl     dpa_1
                pshs    b               ; (with the clock: from its other end)
                adda    ,s+
                negb
dpa_1           sta     ar_a,pcr
                stb     ar_l,pcr
                clr     dp_n,pcr
                leau    mod_end+DL_PTS,pcr
dpa_l           lda     ar_a,pcr
                bsr     dpa_pt
                inc     dp_n,pcr
                ldb     ar_l,pcr
                beq     dpa_e
                subb    #8
                bcs     dpa_s
                stb     ar_l,pcr
                lda     ar_a,pcr
                adda    #8
                sta     ar_a,pcr
                bra     dpa_l
dpa_s           lda     ar_a,pcr        ; (the last step, shorter)
                adda    ar_l,pcr
                sta     ar_a,pcr
                clr     ar_l,pcr
                bra     dpa_l
dpa_e           leax    mod_end+DL_PTS,pcr
                ldb     dp_n,pcr
                tst     ar_ln,pcr
                lbne    dln_0
                ldd     ar_w,pcr        ; the middle
                lsra
                rorb
                addd    ar_x,pcr
                std     ,u++
                ldb     ar_h,pcr
                lsrb
                clra
                addd    ar_y,pcr
                std     ,u
                ldb     dp_n,pcr
                incb
                lbra    dp_0
; the point at the angle A to ,u++
dpa_pt          pshs    a
                adda    #64             ; its cosine
                bsr     ar_sin
                ldx     ar_w,pcr
                bsr     ar_scl
                addd    ar_x,pcr
                std     ,u++
                puls    a
                bsr     ar_sin
                pshs    d               ; (down: 512 - it)
                ldd     #512
                subd    ,s++
                pshs    d
                ldb     ar_h,pcr
                clra
                tfr     d,x
                puls    d
                bsr     ar_scl
                addd    ar_y,pcr
                std     ,u++
                rts
; A = an angle -> D = 256 + 256 times its sine
ar_sin          leay    ar_tab,pcr
                pshs    a
                anda    #$7F
                cmpa    #64
                bls     ars_1
                nega
                adda    #128
ars_1           ldb     a,y
                clra
                cmpb    #255            ; (the table's 255: 256)
                bne     ars_2
                incb
                inca
ars_2           tst     ,s+
                bmi     ars_3
                adda    #1              ; 256 + it
                rts
ars_3           pshs    d
                ldd     #256
                subd    ,s++
                rts
; D = 0-512, X = a size -> D = (X - 1) D / 512
ar_scl          leax    -1,x
                pshs    d,x             ; 0 D, 2 X
                lda     1,s
                ldb     3,s
                mul
                sta     <ml+2
                clr     <ml+1
                lda     ,s
                ldb     3,s
                mul
                addd    <ml+1
                std     <ml+1
                lda     1,s
                ldb     2,s
                mul
                addd    <ml+1
                std     <ml+1
                lda     ,s
                ldb     2,s
                mul
                addb    <ml+1
                stb     <ml+1
                ldd     <ml+1
                lsra
                rorb
                leas    4,s
                rts
                include "drawsin.inc"

;----------------------------------------------------------------------
; DR_TEXT: X = text, B = its length (0: to a 0 byte), Y = a point; DR_WIDTH
; (a letter cut at the clip box's sides: tx_cut)
;----------------------------------------------------------------------
d_text          equ     *
                ldd     PT_X,y
                addd    dl_ox,pcr
                std     tx_x,pcr
                ldd     PT_Y,y
                addd    dl_oy,pcr
                std     tx_y,pcr
                ldb     1+2,s           ; (B: under this call's return)
tx_go           stb     tx_n,pcr
                stx     tx_p,pcr
                clr     sd_b,pcr
                clr     old_b,pcr
                ifdef   PICTURES
                tst     dl_pic,pcr
                lbne    tp_go
                endc
                tst     tx_y,pcr        ; (its base line off the screen)
                lbne     tx_xx
                ldd     dl_ct,pcr
                cmpd    dl_cb,pcr
                lbgt     tx_xx
                stb     windowTop
                ldb     dl_cb+1,pcr
                stb     windowBottom
                ldd     #0
                std     leftMargin
                ldd     #$7FFF
                std     rightMargin
                lbsr     tx_font
                clr     tx_c,pcr
                clr     tx_tr,pcr
                lbsr    dl_big
                ldu     dl_gc,pcr
                ldb     GC_BG,u         ; nothing behind it: PutChar covers what is
                incb                    ;   there, but on a screen with colours
                bne     tx_g1
                tst     cp_big,pcr
                bne     tx_col
                inc     tx_tr,pcr
                clrb
                bra     tx_g2
tx_g1           subb    #16
tx_g2           orb     GC_FG,u         ; black on white, or on nothing: as it is
                beq     tx_l
tx_col          ldb     GC_BG,u
                clra
                cmpb    #$FF
                bne     tx_c1
                coma
tx_c1           tfr     d,x
                lda     GC_FG,u
                ldb     #2
                DM      DM_COLOR
                lbcs    tx_err
                inc     tx_c,pcr
tx_l            lbsr     tx_next
                beq     tx_end
                ldd     tx_x,pcr
                cmpd    dl_cr,pcr
                bgt     tx_end
                lda     tx_ch,pcr
                lbsr     tx_w
                pshs    d               ; its width
                ldd     tx_x,pcr
                cmpd    dl_cl,pcr
                lblt     tx_cut
                addd    ,s
                subd    #1
                cmpd    dl_cr,pcr
                lbgt     tx_cut
tx_put          tst     tx_tr,pcr
                beq     tx_pu
                ldd     ,s
                bsr     old_rd
tx_pu           ldd     tx_x,pcr
                std     <r11
                ldb     tx_y+1,pcr
                stb     <r1H
                lda     tx_ch,pcr
                jsr     PutChar
                tst     old_b,pcr
                beq     tx_pn
                bsr     old_wr
tx_pn           tst     sd_b,pcr
                beq     tx_s
                clra                    ; the sides put back
                lbsr    sd_do
tx_s            puls    d
                addd    tx_x,pcr
                std     tx_x,pcr
                bra     tx_l
tx_end          tst     tx_c,pcr        ; the text's colours as they were
                beq     tx_e1
                ldd     #0*256+2
                ldx     #15
                DM      DM_COLOR
tx_e1           lbra    tx_fback
tx_xx           rts
tx_err          lbsr    tx_fback
                lbra    dl_err

; text with nothing behind it, 2 colours: what is there is read before the
; letter (D = its width) and drawn over it again: its black dots, or with a
; white letter (SET_REVERSE) its white ones. Too large a letter covers it
old_rd          clr     old_b,pcr
                addd    #7
                lsrb
                lsrb
                lsrb
                beq     old_x
                stb     old_b,pcr
                lda     curHeight
                adda    #3
                sta     sd_h,pcr
                mul
                cmpd    #OLDN
                bls     old_1
                clr     old_b,pcr
old_x           rts
old_1           stb     old_n,pcr
                bsr     old_at
                DM      DM_READ
                ldb     old_n,pcr
                leau    OLDN,x
old_2           lda     ,x+
                coma
                sta     ,u+
                decb
                bne     old_2
                rts
old_wr          bsr     old_at
                leau    OLDN,x
                incb
                lda     currentMode
                bita    #SET_REVERSE
                beq     old_3
                incb
old_3           DM      DM_BLIT
                clr     old_b,pcr
                rts
; the letter's place for DM_READ and DM_BLIT; X = the room, B = the sign bit
old_at          lda     old_b,pcr
                sta     <r1L
                lda     sd_h,pcr
                sta     <r1H
                ldd     tx_x,pcr
                std     <r3
                ldd     #0
                std     <r5
                lda     tx_y+1,pcr
                deca
                suba    baselineOffset
                sta     <r2L
                clrb
                cmpa    #$E0            ; (above the screen's top)
                blo     old_a
                ldb     #$80
old_a           leax    mod_end+DL_OLD,pcr
                rts

; a letter partly outside the clip box: what is beside the box there is read
; before and put back after (DL_BAND the left side, DL_MASK the right). Left
; out: past the screen's own edge, or too large for the room
tx_cut          ldd     tx_x,pcr
                lblt     tx_s
                addd    ,s
                cmpd    dl_cl,pcr       ; (none of it inside)
                lble     tx_s
                cmpd    scrWidth
                lbgt     tx_s
                lbsr    dl_big
                lda     curHeight
                adda    #3              ; (outline: a row more on each side)
                cmpa    #BANDH*BANDW/4
                lbhi     tx_s
                sta     sd_h,pcr
                ldb     tx_y+1,pcr
                decb
                subb    baselineOffset
                stb     sd_y,pcr
                ldd     dl_cl,pcr       ; the left side: whole bytes up to the box
                subd    tx_x,pcr
                bsr     sd_n
                lbcs     tx_s
                sta     sd_l,pcr
                ldd     tx_x,pcr
                addd    ,s
                subd    #1
                subd    dl_cr,pcr
                bsr     sd_n
                lbcs     tx_s
                sta     sd_r,pcr
                lda     #1
                sta     sd_b,pcr
                bsr     sd_do
                lbra     tx_put
; D = dots -> A = bytes, 0 if none; carry set: more than 4
sd_n            subd    #0
                ble     sdn_0
                cmpd    #32
                bhi     sdn_c
                tst     cp_big,pcr
                bne     sdn_b
                addb    #7
                lsrb
                lsrb
                lsrb
                tfr     b,a
                andcc   #$FE
                rts
sdn_b           pshs    b               ; (with colours: the dots, half a byte
                incb                    ;   each)
                lsrb
                lda     sd_h,pcr
                mul
                subd    #BANDH*BANDW+1
                puls    a
                bcc     sdn_c
                andcc   #$FE
                rts
sdn_0           clra
                rts
sdn_c           orcc    #1
                rts
; A = 1: the sides read, 0: put back
sd_do           sta     sd_b,pcr
                ldb     sd_l,pcr
                beq     sdd_1
                lda     #8
                tst     cp_big,pcr
                beq     sdd_0
                lda     #1
sdd_0           mul
                pshs    d
                ldd     dl_cl,pcr
                subd    ,s++
                std     <r3
                lda     sd_l,pcr
                leax    mod_end+DL_BAND,pcr
                bsr     sdd_2
sdd_1           lda     sd_r,pcr
                beq     sdd_x
                ldx     dl_cr,pcr
                leax    1,x
                stx     <r3
                leax    mod_end+DL_MASK,pcr
sdd_2           tst     cp_big,pcr
                bne     sdd_c
                sta     <r1L
                lda     sd_h,pcr
                sta     <r1H
                ldb     sd_y,pcr
                stb     <r2L
                ldd     #0
                std     <r5
                ldb     sd_y,pcr        ; (above the screen's top: signed)
                cmpb    #$E0
                ldb     #0
                blo     sdd_3
                ldb     #$80
sdd_3           tst     sd_b,pcr
                beq     sdd_w
                DM      DM_READ
sdd_x           rts
sdd_w           DM      DM_BLIT
                rts
; the same with colours: A = dots a row, X = the room
sdd_c           tfr     x,y
                leau    cr_put,pcr
                tst     sd_b,pcr
                beq     sdc_1
                leau    cr_get,pcr
sdc_1           tfr     a,b
                decb
                pshs    b
                lda     sd_h,pcr
                pshs    a
                lda     sd_y,pcr
                ldx     <r3
sdc_l           cmpa    scrHeight       ; (above the screen: 225 and up)
                bhs     sdc_n
                ldb     1,s
                jsr     ,u
sdc_n           ldb     1,s
                lsrb
                incb
                leay    b,y
                inca
                dec     ,s
                bne     sdc_l
                puls    d,pc

; the next letter: A, tx_ch; Z set: no more
tx_next         ldx     tx_p,pcr
                tst     tx_n,pcr
                beq     txn_0
                dec     tx_n,pcr
                bne     txn_1
                lda     ,x              ; (the last one: a 0 after it)
                leax    tx_z,pcr
                bra     txn_2
txn_0
txn_1           lda     ,x+
txn_2           stx     tx_p,pcr
                sta     tx_ch,pcr
                beq     txn_x
                cmpa    #32             ; (no control codes)
                blo     tx_next
                tsta
txn_x           rts
tx_z            fcb     0

; A = a letter -> D = its width, bold and outline as well
tx_w            jsr     GetCharWidth
                tfr     a,b
                clra
                tstb
                beq     txw_x
                lda     currentMode
                bita    #SET_BOLD
                beq     txw_1
                incb
txw_1           bita    #SET_OUTLINE
                beq     txw_2
                addb    #2
txw_2           clra
txw_x           rts

; the record's font and style in use, and back
tx_font         ldu     dl_gc,pcr
                lda     GC_STYLE,u
                sta     currentMode
                ldd     GC_FONT,u
                std     tx_fn,pcr
                beq     txf_x
                std     <r0
                leau    tx_fk,pcr
                ldx     #baselineOffset
txf_1           lda     ,x+
                sta     ,u+
                cmpx    #cardDataPntr+2
                blo     txf_1
                lda     t_fblk
                sta     ,u
                jsr     LoadCharSet
txf_x           rts
tx_fback        ldd     tx_fn,pcr
                beq     txf_x
                leau    tx_fk,pcr
                ldx     #baselineOffset
txf_2           lda     ,u+
                sta     ,x+
                cmpx    #cardDataPntr+2
                blo     txf_2
                lda     ,u
                sta     t_fblk
                rts

d_width         ldb     1+2,s
                stb     tx_n,pcr
                stx     tx_p,pcr
                bsr     tx_font
                bsr     tx_sum
                bsr     tx_fback
                ldx     dl_sp,pcr
                ldd     tx_x,pcr
                std     ,x              ; (the caller's D)
                rts
tx_sum          ldd     #0
                std     tx_x,pcr
txs_l           lbsr    tx_next
                beq     txf_x
                lbsr     tx_w
                addd    tx_x,pcr
                std     tx_x,pcr
                bra     txs_l

;----------------------------------------------------------------------
; DR_COPY: X = a CP_ record: a part of the screen put elsewhere on it (it may
; lie over itself). What is outside the screen there is not drawn here
; DR_IMAGE: X = an IM_ record: the caller's own dots
; Both go in bands of BANDH rows: DL_BAND the dots, DL_MASK which to draw.
; By DM_READ and DM_BLIT; a copy on a screen with colours a row at a time, by
; its driver's own row calls (include/draw3.inc).
;----------------------------------------------------------------------
; cp_big: not 0: the screen has a driver with row calls; cp_bh a band's rows
dl_big          pshs    d
                clr     cp_big,pcr
                lda     #BANDH
                sta     cp_bh,pcr
                ldd     scrWidth
                cmpd    #256
                beq     dbg_x
                lda     #1
                sta     cp_big,pcr
                sta     cp_bh,pcr
dbg_x           puls    d,pc

d_copy          ldu     dl_gc,pcr
                lda     GC_FUNC,u
                cmpa    #GXF_COPY
                lbne    dl_inv
                bsr     dl_big
                ldd     scrWidth        ; where it comes from: how large it is
                std     cp_sw,pcr
                ldb     scrHeight
                clra
                std     cp_sh,pcr
                lda     CP_FROM,x
                ifndef  PICTURES
                lbne    dl_inv
                else
                sta     cp_from,pcr
                beq     cpy_s
                leau    ps,pcr
                pshs    x
                lbsr    pm_open
                puls    x
                ldd     ps+PX_W,pcr
                std     cp_sw,pcr
                ldd     ps+PX_HT,pcr
                std     cp_sh,pcr
                endc
cpy_s           equ     *
                ldd     CP_SX,x
                std     cp_sx,pcr
                ldd     CP_SY,x
                std     cp_sy,pcr
                ldd     CP_W,x
                std     cp_w,pcr
                ldd     CP_H,x
                std     cp_h,pcr
                ldd     CP_X,x
                addd    dl_ox,pcr
                std     cp_x,pcr
                ldd     CP_Y,x
                addd    dl_oy,pcr
                std     cp_y,pcr
                ldd     #0              ; what of it is on the screen
                std     cp_lo,pcr
                ldd     cp_sw,pcr
                std     cp_hi,pcr
                leax    cp_sx,pcr
                leay    cp_x,pcr
                lbsr    cp_cut
                ldd     cp_sh,pcr
                std     cp_hi,pcr
                leax    cp_sy,pcr
                leay    cp_y,pcr
                lbsr    cp_cut
                lbsr    cp_dest
                bcs     cpy_x
                ifdef   PICTURES
                lda     dl_pic,pcr
                ora     cp_from,pcr
                lbne    dc_go
                endc
                lbsr    cp_ones
                ldd     cp_y,pcr        ; downwards: from its last rows, so that
                cmpd    cp_sy,pcr       ;   none is written before it is read
                bgt     cpy_up
cpy_l           lbsr    cp_n
                beq     cpy_x
                bsr     cpy_1
                ldb     cp_nn,pcr
                clra
                addd    cp_sy,pcr
                std     cp_sy,pcr
                ldb     cp_nn,pcr
                clra
                addd    cp_y,pcr
                std     cp_y,pcr
                bra     cpy_l
cpy_x           rts
cpy_up          ldd     cp_sy,pcr       ; (both: past the last row)
                addd    cp_h,pcr
                std     cp_sy,pcr
                ldd     cp_y,pcr
                addd    cp_h,pcr
                std     cp_y,pcr
cpy_ul          lbsr    cp_n
                beq     cpy_x
                ldb     cp_nn,pcr
                clra
                std     dl_t1,pcr
                ldd     cp_sy,pcr
                subd    dl_t1,pcr
                std     cp_sy,pcr
                ldd     cp_y,pcr
                subd    dl_t1,pcr
                std     cp_y,pcr
                bsr     cpy_1
                bra     cpy_ul
cpy_1           tst     cp_big,pcr      ; one band
                bne     cpy_c
                ldd     cp_sx,pcr
                std     <r3
                ldb     cp_sy+1,pcr
                stb     <r2L
                bsr     cp_shape
                clrb
                DM      DM_READ
                bra     cp_put
cpy_c           lda     cp_sy+1,pcr     ; a row in its colours
                ldx     cp_sx,pcr
                leau    cr_get,pcr
                bsr     cpy_c1
                lda     cp_y+1,pcr
                ldx     cp_x,pcr
                leau    cr_put,pcr
cpy_c1          leay    mod_end+DL_BAND,pcr
                pshs    a
                ldd     cp_w,pcr        ; (256 dots at most in a call)
cpy_c2          pshs    d
                subd    #256
                ble     cpy_c3
                lda     2,s
                ldb     #255
                jsr     ,u
                leax    256,x
                leay    128,y
                puls    d
                subd    #256
                bra     cpy_c2
cpy_c3          puls    d
                decb
                puls    a
                jmp     ,u
cr_get          jmp     D3_CGET
cr_put          jmp     D3_CPUT
; the band to cp_x, cp_y: through the mask, or whole
cp_put          ldd     cp_x,pcr
                std     <r3
                ldb     cp_y+1,pcr
                stb     <r2L
                bsr     cp_shape
                leau    mod_end+DL_MASK,pcr
                ldb     cp_md,pcr
                DM      DM_BLIT
                rts
cp_shape        lda     cp_bw,pcr
                sta     <r1L
                lda     cp_nn,pcr
                sta     <r1H
                ldd     #0
                std     <r5
                leax    mod_end+DL_BAND,pcr
                rts

; the next band's rows: cp_nn, cp_h less them; Z set: none
cp_n            ldd     cp_h,pcr
                beq     cpn_x
                subb    cp_bh,pcr
                sbca    #0
                bpl     cpn_1
                ldb     cp_h+1,pcr
                stb     cp_nn,pcr
                ldd     #0
                bra     cpn_2
cpn_1           pshs    b
                ldb     cp_bh,pcr
                stb     cp_nn,pcr
                puls    b
cpn_2           std     cp_h,pcr
                andcc   #$FB
cpn_x           rts

; cp_cut: ,x = a place, 4,x = its size (cp_w after cp_sx, cp_h after cp_sy),
; ,y the other place that goes with it: kept inside cp_lo to cp_hi - 1.
; Nothing left: the size 0
cp_cut          ldd     cp_lo,pcr
                subd    ,x
                ble     cpc_1
                pshs    d
                addd    ,x
                std     ,x
                ldd     ,y
                addd    ,s
                std     ,y
                ldd     4,x
                subd    ,s++
                bcs     cpc_0
                std     4,x
cpc_1           ldd     cp_hi,pcr
                subd    ,x
                ble     cpc_0
                cmpd    4,x             ; (sizes: no sign)
                bhs     cpc_x
                std     4,x
cpc_x           rts
cpc_0           ldd     #0
                std     4,x
                rts

; cp_dest: the same for the clip box; cp_bw. Carry set: nothing left
cp_dest         ldd     dl_cl,pcr
                std     cp_lo,pcr
                ldd     dl_cr,pcr
                addd    #1
                std     cp_hi,pcr
                leay    cp_sx,pcr
                leax    cp_x,pcr
                ldd     cp_w,pcr        ; (cp_cut finds the size at 4,x)
                std     4,x
                bsr     cp_cut
                ldd     4,x
                std     cp_w,pcr
                beq     cpd_n
                ldd     dl_ct,pcr
                std     cp_lo,pcr
                ldd     dl_cb,pcr
                addd    #1
                std     cp_hi,pcr
                leay    cp_sy,pcr
                leax    cp_y,pcr
                ldd     cp_h,pcr
                std     4,x
                bsr     cp_cut
                ldd     4,x
                std     cp_h,pcr
                beq     cpd_n
                ldd     cp_w,pcr
                addd    #7
                lsra
                rorb
                lsrb
                lsrb
                stb     cp_bw,pcr
                andcc   #$FE
                rts
cpd_n           orcc    #1
                rts

; cp_ones: the mask: all of the band's dots. cp_md: with it, or without (whole
; bytes: 0, faster)
cp_ones         clr     cp_md,pcr
                ldb     cp_w+1,pcr
                andb    #7
                beq     cpo_x
                lda     #2
                sta     cp_md,pcr
                leax    mod_end+DL_MASK,pcr
                bsr     cp_tail
                lda     #BANDH
cpo_r           ldb     cp_bw,pcr
                pshs    a
                lda     #$FF
cpo_b           sta     ,x+
                decb
                bne     cpo_b
                lda     cp_tm,pcr
                sta     -1,x
                puls    a
                deca
                bne     cpo_r
cpo_x           rts
; cp_tm: the dots of a row's last byte
cp_tail         ldb     cp_w+1,pcr
                andb    #7
                lda     #$FF
                tstb
                beq     cpt_x
                clra
cpt_l           lsra
                ora     #$80
                decb
                bne     cpt_l
cpt_x           sta     cp_tm,pcr
                rts

d_image         ldu     dl_gc,pcr
                lda     #BANDH
                sta     cp_bh,pcr
                ldd     IM_DATA,x
                std     im_p,pcr
                ldd     IM_BPR,x
                std     im_bp,pcr
                ldd     IM_W,x
                std     cp_w,pcr
                ldd     IM_H,x
                std     cp_h,pcr
                ldd     IM_X,x
                addd    dl_ox,pcr
                std     cp_x,pcr
                ldd     IM_Y,x
                addd    dl_oy,pcr
                std     cp_y,pcr
                lbsr    im_set
                bcs     cpt_x2
                lda     GC_FUNC,u
                cmpa    #GXF_INVERT
                beq     im_runs         ; (inverted where a bit is set)
                cmpa    #GXF_COPY
                lbne    dl_inv
                ldb     GC_FG,u
                lda     GC_BG,u
                cmpa    #$FF
                beq     im_2
                cmpd    #15*256+0       ; black on white: at once
                ifdef   PICTURES
                bne     im_3
                tst     dl_pic,pcr
                endc
                beq     im_op
im_3            equ     *
                lbsr    dl_howb         ; the background first
                lbsr    im_box
                ldu     dl_gc,pcr
                ldb     GC_FG,u
im_2            equ     *
                ifdef   PICTURES
                orb     dl_pic,pcr      ; (into a picture: by runs)
                else
                tstb
                endc
                bne     im_runs
                lda     #1              ; black where set
                sta     cp_md,pcr
                bra     im_l
cpt_x2          rts
im_op           lbsr    cp_ones
im_l            lbsr    cp_n
                beq     cpt_x2
                lbsr     im_band
                lbsr    cp_put
                bsr     im_down
                bra     im_l
im_down         ldb     cp_nn,pcr
                clra
                addd    cp_y,pcr
                std     cp_y,pcr
                rts
; any other colour: a row's set dots, run by run
im_runs         lbsr    dl_how
im_rl           lbsr    cp_n
                beq     cpt_x2
                lbsr     im_band
                leax    mod_end+DL_BAND,pcr
                ldd     cp_y,pcr
im_rr           std     <bx_t
                std     <bx_b
                bsr     im_row
                ldd     <bx_t
                addd    #1
                dec     cp_nn,pcr
                bne     im_rr
                std     cp_y,pcr
                bra     im_rl
; the row at X, X after it
im_row          ldd     cp_x,pcr
                std     <bx_r        ; (the dot now)
                clr     im_in,pcr
                ldb     cp_bw,pcr
imr_b           pshs    b
                lda     ,x+
                ldb     im_in,pcr       ; a byte that is all as the last dot:
                pshs    b               ;   stepped over
                cmpa    ,s+
                beq     imr_8
                ldb     #8
imr_t           pshs    b
                lsla
                pshs    a
                ldb     #0
                sbcb    #0
                cmpb    im_in,pcr
                beq     imr_n
                stb     im_in,pcr
                tstb
                beq     imr_e
                ldd     <bx_r
                std     <bx_l
                bra     imr_n
imr_e           bsr     imr_go
imr_n           ldd     <bx_r
                addd    #1
                std     <bx_r
                puls    a
                puls    b
                decb
                bne     imr_t
                bra     imr_z
imr_8           ldd     <bx_r
                addd    #8
                std     <bx_r
imr_z           puls    b
                decb
                bne     imr_b
                tst     im_in,pcr
                beq     imr_x
imr_go          ldd     <bx_r        ; from bx_l to the dot before this
                pshs    d,x
                subd    #1
                std     <bx_r
                lbsr    dl_box
                puls    d,x
                std     <bx_r
imr_x           rts

; the box cp_x, cp_y, cp_w, cp_h
im_box          equ     *
                ldd     cp_x,pcr
                std     <bx_l
                addd    cp_w,pcr
                subd    #1
                std     <bx_r
                ldd     cp_y,pcr
                std     <bx_t
                addd    cp_h,pcr
                subd    #1
                std     <bx_b
                lbra    dl_box

; im_p, im_bp, cp_x, cp_y, cp_w, cp_h: cut to the clip box; carry set: nothing left
im_set          equ     *
                ldd     #0
                std     cp_sx,pcr
                std     cp_sy,pcr
                lbsr     cp_dest
                bcs     ims_x
                lbsr    cp_tail
                ldb     cp_sx+1,pcr     ; the first dot's place in its byte,
                andb    #7
                stb     im_sh,pcr
                ldd     cp_sx,pcr       ;   the first row's first byte
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                addd    im_p,pcr
                std     im_p,pcr
                ldx     cp_sy,pcr
                beq     ims_0
im_s            ldd     im_p,pcr
                addd    im_bp,pcr
                std     im_p,pcr
                leax    -1,x
                bne     im_s
ims_0           andcc   #$FE
ims_x           rts

; cp_nn rows of the caller's dots into DL_BAND, from the dot cp_sx, what is
; past the last one clear
im_band         leau    mod_end+DL_BAND,pcr
                ldb     cp_nn,pcr
imb_r           pshs    b
                ldy     im_p,pcr
                ldb     cp_bw,pcr
imb_b           pshs    b
                ldb     im_sh,pcr
                beq     imb_0
                lda     #1              ; shifted: 2^sh, the two bytes' product
imb_s           lsla
                decb
                bne     imb_s
                pshs    a
                ldb     1,s             ; (the last one: is there a byte after
                decb                    ;   it? only if dots of it are wanted)
                bne     imb_2
                ldb     cp_w+1,pcr
                decb
                andb    #7
                addb    im_sh,pcr
                cmpb    #8
                bhs     imb_2
                clrb
                bra     imb_3
imb_2           ldb     1,y
                lda     ,s
                mul
                tfr     a,b
imb_3           lda     ,s
                stb     ,s
                ldb     ,y+
                mul
                orb     ,s+
                bra     imb_4
imb_0           ldb     ,y+
imb_4           stb     ,u+
                puls    b
                decb
                bne     imb_b
                lda     -1,u
                anda    cp_tm,pcr
                sta     -1,u
                ldd     im_p,pcr
                addd    im_bp,pcr
                std     im_p,pcr
                puls    b
                decb
                bne     imb_r
                rts

                ifdef   PICTURES
;----------------------------------------------------------------------
; Pictures in far memory (2026-12-29). A picture's number is its VM handle + 1.
; Its pages are 2K; the first PX_HEAD bytes of each are not dots, in page 0
; they say what it is, so nothing about it is kept here. A row never crosses
; a page. 1 bit a dot (1: black) or 4 (a colour), whatever the screen has.
; A page is in the pool while it is mapped, never in the window this library
; may run in; one is mapped at a time, and let go when the call ends (pm_un).
;----------------------------------------------------------------------
PX_HEAD         equ     16
PX_H            equ     0               ; its handle
PX_BITS         equ     1               ; 1 or 4: from here on as in page 0,
PX_W            equ     2               ; (2)   after "TP"
PX_HT           equ     4               ; (2) 255 at most
PX_BPR          equ     6               ; (2)
PX_RPP          equ     8               ; rows a page
PX_SIZE         equ     9
PM_NONE         equ     $FFFF
PX_WMAX         equ     1023

; A = handle, B = page -> Y = where; carry set, X = the error. The one before
; let go. U kept, r0-r15 too
pm_map          cmpd    pm_cur,pcr
                bne     pmm_1
                ldy     pm_ad,pcr
                andcc   #$FE
                rts
pmm_1           bsr     pm_un
                pshs    d,u
                bsr     pm_r0
                jsr     VMMap
                bsr     pm_r1
                puls    d,u             ; (PULS keeps the carry)
                bcs     pmm_x
                std     pm_cur,pcr
                sty     pm_ad,pcr
                ldd     #0
                std     pm_ch,pcr
                andcc   #$FE
pmm_x           rts
; the page let go. Every register kept
pm_un           pshs    cc,d,x,y,u
                ldd     pm_cur,pcr
                cmpd    #PM_NONE
                beq     pmu_x
                bsr     pm_r0
                ldx     pm_ch,pcr
                jsr     VMUnmap
                bsr     pm_r1
                ldd     #PM_NONE
                std     pm_cur,pcr
pmu_x           puls    cc,d,x,y,u,pc
; r0-r15 (the shapes' working values) kept over a VM call, and back; every
; register and the flags kept
pm_r0           pshs    cc,d,x,u
                ldx     #r0
                leau    pm_rk,pcr
                lbsr    mv_32
                puls    cc,d,x,u,pc
pm_r1           pshs    cc,d,x,u
                leax    pm_rk,pcr
                ldu     #r0
                lbsr    mv_32
                puls    cc,d,x,u,pc

; A = a picture's number, U = a PX_ record: filled
pm_open         deca
                sta     PX_H,u
                clrb
                bsr     pm_map
                bcs     pmo_bad
                ldd     ,y++
                cmpd    #$5450          ; "TP"
                bne     pmo_bad
                leax    PX_BITS,u
                ldb     #PX_SIZE-1
pmo_1           lda     ,y+
                sta     ,x+
                decb
                bne     pmo_1
                rts
pmo_bad         lbra    dl_inv
; U = a PX_ record, B = a row -> X = its first byte, mapped
pm_row          clra                    ; / rows a page
                ldx     #8
pmw_1           lslb
                rola
                bcs     pmw_2
                cmpa    PX_RPP,u
                blo     pmw_3
pmw_2           suba    PX_RPP,u
                incb
pmw_3           leax    -1,x
                bne     pmw_1
                pshs    a
                lda     PX_H,u
                lbsr    pm_map
                lbcs    dl_err
                lda     ,s
                ldb     PX_BPR+1,u
                mul
                leax    PX_HEAD,y
                leax    d,x
                puls    a
                ldb     PX_BPR,u
                beq     pmw_x
                mul
                tfr     b,a
                clrb
                leax    d,x
pmw_x           rts

; DR_NEWPIC: X = width, Y = height, B = bits a dot (0: the screen's) -> A
d_new           leau    ps,pcr
                cmpx    #0
                lbeq    dn_bad
                cmpx    #PX_WMAX
                lbhi    dn_bad
                cmpy    #0
                lbeq    dn_bad
                cmpy    #255
                lbhi    dn_bad
                stx     PX_W,u
                sty     PX_HT,u
                tstb
                bne     dn_1
                lbsr    dl_big
                incb
                tst     cp_big,pcr
                beq     dn_1
                ldb     #4
dn_1            stb     PX_BITS,u
                ldd     PX_W,u
                pshs    d
                lda     PX_BITS,u
                cmpa    #4
                beq     dn_4
                cmpa    #1
                lbne    dn_bad2
                puls    d
                addd    #7
                lsra
                rorb
                lsra
                rorb
                bra     dn_2
dn_4            puls    d
                addd    #1
dn_2            lsra
                rorb
                std     PX_BPR,u
                ldd     #2048-PX_HEAD   ; how many rows go in a page
                clr     PX_RPP,u
dn_3            subd    PX_BPR,u
                bcs     dn_5
                inc     PX_RPP,u
                pshs    a
                lda     PX_RPP,u
                inca
                puls    a
                bne     dn_3
dn_5            ldb     PX_HT+1,u  ; the pages
                clra
dn_6            inca
                subb    PX_RPP,u
                bhi     dn_6
                cmpa    #63
                bhi     dn_full
                sta     px_np,pcr
                ora     #$80
                pshs    u
                jsr     VMAlloc
                puls    u
                bcs     dn_err
                sta     PX_H,u
                clrb                    ; all white, what it is in page 0
dn_7            stb     px_y,pcr
                lda     PX_H,u
                lbsr    pm_map
                bcs     dn_free
                ldd     #0
                tst     px_y,pcr
                bne     dn_8
                ldd     #$5450
dn_8            std     ,y++
                leax    PX_BITS,u
                ldb     #PX_HEAD-2      ; (what follows PX_SIZE: anything)
dn_9            lda     ,x+
                sta     ,y+
                decb
                bne     dn_9
                ldx     #(2048-PX_HEAD)/2
                ldd     #0
                ldb     PX_BITS,u
                decb
                beq     dn_10
                ldd     #$FFFF
dn_10           std     ,y++
                leax    -1,x
                bne     dn_10
                inc     pm_ch+1,pcr
                ldb     px_y,pcr
                incb
                cmpb    px_np,pcr
                blo     dn_7
                lda     PX_H,u
                inca
                ldx     dl_sp,pcr
                sta     ,x              ; (the caller's A)
                rts
dn_bad2         leas    2,s
dn_bad          lbra    dl_inv
dn_full         ldx     #INSUFF_SPACE
dn_err          lbra    dl_err
dn_free         pshs    x
                lda     PX_H,u
                jsr     VMFree
                puls    x
                bra     dn_err
; DR_FREEPIC: A = its number
d_free          leau    ps,pcr
                lbsr    pm_open
                lbsr    pm_un
                lda     ps+PX_H,pcr
                jsr     VMFree
                bcs     dn_err
                rts

; dl_how's end for a picture: A = a colour or a role: px_b, 8 rows of a byte.
; On 1 bit a dot the same dots as DM_COLOR's
px_col          pshs    y
                tsta
                bpl     pxc_1
                anda    #3
                leax    px_rol,pcr
                ldb     pq+PX_BITS,pcr
                cmpb    #1
                bne     pxc_0
                leax    4,x
pxc_0           lda     a,x
pxc_1           anda    #15
                leay    px_b,pcr
                ldb     pq+PX_BITS,pcr
                cmpb    #1
                beq     pxc_3
                ldb     #$11
                mul
                lda     #8
pxc_2           stb     ,y+
                deca
                bne     pxc_2
                bra     pxc_5
pxc_3           ldb     #8
                mul
                leax    px_tab,pcr
                leax    d,x
                ldb     #8
pxc_4           lda     ,x+
                sta     ,y+
                decb
                bne     pxc_4
pxc_5           puls    y
                clr     px_i,pcr
                leax    op_pic,pcr
                lbra    dlh_x
px_rol          fcb     6,0,7,8         ; (as apps/iodisp.asm's dmc_rol)
                fcb     0,15,7,0
px_tab          equ     *
                fcb     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
                fcb     $77,$FF,$DD,$FF,$77,$FF,$DD,$FF
                fcb     $AA,$55,$EE,$55,$AA,$55,$BB,$55
                fcb     $55,$AA,$55,$AA,$55,$AA,$55,$AA
                fcb     $77,$BB,$DD,$EE,$77,$BB,$DD,$EE
                fcb     $00,$FF,$FF,$FF,$00,$FF,$FF,$FF
                fcb     $CC,$33,$CC,$33,$CC,$33,$CC,$33
                fcb     $88,$22,$88,$22,$88,$22,$88,$22
                fcb     $00,$7F,$7F,$7F,$00,$F7,$F7,$F7
                fcb     $66,$66,$66,$66,$66,$66,$66,$66
                fcb     $88,$44,$22,$11,$88,$44,$22,$11
                fcb     $00,$22,$00,$88,$00,$22,$00,$88
                fcb     $CC,$99,$33,$66,$CC,$99,$33,$66
                fcb     $00,$FF,$00,$FF,$00,$FF,$00,$FF
                fcb     $00,$00,$00,$00,$00,$80,$00,$08
                fcb     $00,$00,$00,$00,$00,$00,$00,$00
; px_span: X = the first dot, D = the last, U = the PX_ record: px_o the first
; byte, px_n how many more, px_l, px_r which dots of the first and last
px_span         std     px_t,pcr
                lda     PX_BITS,u
                cmpa    #1
                beq     pxs_1
                tfr     x,d
                lsra
                rorb
                std     px_o,pcr        ; (LDA, STD keep the carry)
                lda     #$FF
                bcc     pxs_a
                lda     #$0F
pxs_a           sta     px_l,pcr
                ldd     px_t,pcr
                lsra
                rorb
                tfr     d,y
                lda     #$F0
                bcc     pxs_b
                lda     #$FF
pxs_b           sta     px_r,pcr
                tfr     y,d
                bra     pxs_e
pxs_1           tfr     x,d
                bsr     pxs_8
                std     px_o,pcr
                tfr     y,d
                leax    px_ml,pcr
                lda     b,x
                sta     px_l,pcr
                ldd     px_t,pcr
                bsr     pxs_8
                pshs    d
                tfr     y,d
                leax    px_mr,pcr
                lda     b,x
                sta     px_r,pcr
                puls    d
pxs_e           subd    px_o,pcr
                std     px_n,pcr
                rts
pxs_8           pshs    d               ; D / 8, Y = the rest
                clra
                andb    #7
                tfr     d,y
                puls    d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                rts
px_ml           fcb     $FF,$7F,$3F,$1F,$0F,$07,$03,$01
px_mr           fcb     $80,$C0,$E0,$F0,$F8,$FC,$FE,$FF

; dl_box's end for a picture: r2-r4 filled with px_b, or inverted (px_i)
op_pic          leau    pq,pcr
                ldx     <r3
                ldd     <r4
                lbsr    px_span
                ldb     <r2L
opp_l           stb     px_y,pcr
                lbsr    pm_row
                lda     #1
                sta     pm_ch+1,pcr
                ldd     px_o,pcr
                leax    d,x
                leay    px_b,pcr
                ldb     px_y,pcr
                andb    #7
                lda     b,y
                sta     px_f,pcr
                ldb     px_l,pcr
                ldy     px_n,pcr
                bne     opp_2
                andb    px_r,pcr
                bra     opp_e
opp_2           bsr     px_m
                leay    -1,y
                beq     opp_r
                lda     px_f,pcr
                tst     px_i,pcr
                bne     opp_i
opp_3           sta     ,x+
                leay    -1,y
                bne     opp_3
                bra     opp_r
opp_i           com     ,x+
                leay    -1,y
                bne     opp_i
opp_r           ldb     px_r,pcr
opp_e           bsr     px_m
                ldb     px_y,pcr
                cmpb    <r2H
                bhs     opp_x
                incb
                bra     opp_l
opp_x           rts
; the dots B of the byte at X, X on; Y, U kept
px_m            tst     px_i,pcr
                bne     pxm_i
                lda     px_f,pcr
pxm_a           pshs    b               ; (A the new dots)
                anda    ,s
                comb
                andb    ,x
                stb     ,s
                ora     ,s+
                sta     ,x+
                rts
pxm_i           eorb    ,x
                stb     ,x+
                rts

;----------------------------------------------------------------------
; dc_go: DR_COPY with a picture at one end or both: a row at a time through
; DL_BAND, in upright strips of 256 dots; the screen's end by DM_READ and
; DM_BLIT, or its driver's row calls. cp_* as cp_cut and cp_dest left them
;----------------------------------------------------------------------
dc_go           ldb     #1              ; bits a dot at both ends
                tst     cp_big,pcr
                beq     dcg_1
                ldb     #4
dcg_1           stb     dc_sb,pcr
                stb     dc_db,pcr
                tst     cp_from,pcr
                beq     dcg_2
                lda     ps+PX_BITS,pcr
                sta     dc_sb,pcr
dcg_2           tst     dl_pic,pcr
                beq     dcg_3
                lda     pq+PX_BITS,pcr
                sta     dc_db,pcr
dcg_3           ldd     cp_w,pcr
                std     dc_w,pcr
                ldd     cp_sx,pcr
                std     dc_sx,pcr
                ldd     cp_x,pcr
                std     dc_dx,pcr
dcg_s           ldd     dc_w,pcr
                lbeq    dcg_x
                cmpd    #256
                bls     dcg_4
                ldd     #256
dcg_4           std     cp_w,pcr
                addd    #7
                lsra
                rorb
                lsrb
                lsrb
                stb     cp_bw,pcr
                ldd     dc_dx,pcr       ; to the right: the last strip first
                cmpd    dc_sx,pcr
                ble     dcg_5
                ldd     dc_w,pcr
                subd    cp_w,pcr
                pshs    d
                addd    dc_sx,pcr
                std     cp_sx,pcr
                puls    d
                addd    dc_dx,pcr
                std     cp_x,pcr
                bra     dcg_6
dcg_5           ldd     dc_dx,pcr
                std     cp_x,pcr
                addd    cp_w,pcr
                std     dc_dx,pcr
                ldd     dc_sx,pcr
                std     cp_sx,pcr
                addd    cp_w,pcr
                std     dc_sx,pcr
dcg_6           ldd     dc_w,pcr
                subd    cp_w,pcr
                std     dc_w,pcr
                lda     dl_pic,pcr      ; the mask for a screen of 2 colours
                ora     cp_big,pcr
                bne     dcg_7
                lbsr    cp_ones
dcg_7           ldb     cp_h+1,pcr
                stb     dc_n,pcr
                leax    mod_end+DL_BAND,pcr
                stx     dc_bp,pcr
                lda     cp_sy+1,pcr
                ldb     cp_y+1,pcr
                pshs    d
                std     dc_y,pcr
                lda     dc_sb,pcr       ; a screen of 2 colours at one end, a bit a
                anda    dc_db,pcr       ;   dot at both: four rows at a time (such
                deca
                bne     dcg_o           ;   an end costs the most by the call)
                lda     cp_big,pcr
                bne     dcg_o
                lda     dl_pic,pcr
                beq     dcg_b
                lda     cp_from,pcr
                beq     dcg_b
dcg_o           equ     *
                clr     dc_up,pcr
                cmpb    ,s              ; downwards: the last row first
                bls     dcg_r
                inc     dc_up,pcr
                lda     dc_n,pcr
                deca
                tfr     a,b
                adda    ,s
                addb    1,s
                std     dc_y,pcr
dcg_r           lbsr    dc_get
                lbsr    dc_conv
                lbsr    dc_put
                ldd     dc_y,pcr
                tst     dc_up,pcr
                bne     dcg_8
                inca
                incb
                bra     dcg_9
dcg_8           deca
                decb
dcg_9           std     dc_y,pcr
                dec     dc_n,pcr
                bne     dcg_r
dcg_e           puls    d
                sta     cp_sy+1,pcr
                stb     cp_y+1,pcr
                lbra    dcg_s
; the same by fours: dc_n rows from dc_y
dcg_b           ldb     #BANDH
                cmpb    dc_n,pcr
                bls     dcb_1
                ldb     dc_n,pcr
dcb_1           stb     cp_nn,pcr
                tst     cp_from,pcr
                bne     dcb_p
                ldd     cp_sx,pcr       ; from the screen
                std     <r3
                lda     dc_y,pcr
                sta     <r2L
                lbsr    cp_shape
                clrb
                DM      DM_READ
                bra     dcb_l
dcb_p           ldb     dc_y+1,pcr      ; to it: where the four go
                stb     cp_y+1,pcr
dcb_l           ldb     cp_nn,pcr
                pshs    b
dcb_2           tst     cp_from,pcr
                bne     dcb_3
                lbsr    dc_put
                bra     dcb_4
dcb_3           bsr     dc_get
dcb_4           ldd     dc_y,pcr
                inca
                incb
                std     dc_y,pcr
                ldx     dc_bp,pcr
                ldb     cp_bw,pcr
                abx
                stx     dc_bp,pcr
                dec     dc_n,pcr
                dec     ,s
                bne     dcb_2
                leas    1,s
                tst     cp_from,pcr
                beq     dcb_5
                lbsr    cp_put
dcb_5           leax    mod_end+DL_BAND,pcr
                stx     dc_bp,pcr
                tst     dc_n,pcr
                bne     dcg_b
                lbra    dcg_e
dcg_x           rts

; the row dc_y, cp_w dots from cp_sx, to DL_BAND, the first at its top bit
dc_get          tst     cp_from,pcr
                bne     dcr_p
                tst     cp_big,pcr
                bne     dcr_c
                ldd     cp_sx,pcr
                std     <r3
                ldb     dc_y,pcr
                stb     <r2L
                ldb     #1
                stb     cp_nn,pcr
                lbsr    cp_shape
                clrb
                DM      DM_READ
                rts
dcr_c           lda     dc_y,pcr
                ldb     cp_w+1,pcr
                decb
                ldx     cp_sx,pcr
                leay    mod_end+DL_BAND,pcr
                jmp     D3_CGET
dcr_p           leau    ps,pcr
                ldb     dc_y,pcr
                lbsr    pm_row
                ldd     cp_sx,pcr
                bsr     px_at
                leax    d,x
                ldu     dc_bp,pcr
                ldb     cp_bw,pcr       ; the bytes
                lda     dc_sb,pcr
                cmpa    #1
                beq     dcr_1
                ldd     cp_w,pcr
                addd    #1
                lsra
                rorb
dcr_1           lda     px_sh,pcr
                beq     px_cpy
                pshs    b
                bsr     px_2n           ; its first dots: the byte's low part
                ldb     ,x+
                mul
                stb     px_p,pcr
                puls    b
; B bytes from X to U, moved left by px_sh dots (px_2: 2 to the power of it),
; px_p in front
px_shf          pshs    b
                lda     px_2,pcr
                ldb     ,x+
                mul
                ora     px_p,pcr
                sta     ,u+
                stb     px_p,pcr
                puls    b
                decb
                bne     px_shf
                rts
px_cpy          lda     ,x+
                sta     ,u+
                decb
                bne     px_cpy
                rts
; A -> A = px_2 = 2 to the power of A
px_2n           tfr     a,b
                lda     #1
px2_1           lsla
                decb
                bne     px2_1
                sta     px_2,pcr
                rts
; U = a PX_ record, D = a dot -> D = its byte, px_sh its place there in bits
px_at           pshs    x
                pshs    a
                lda     PX_BITS,u
                cmpa    #1
                puls    a
                beq     pxa_1
                lsra
                rorb
                pshs    d
                lda     #0
                bcc     pxa_0
                lda     #4
pxa_0           sta     px_sh,pcr
                puls    d
                puls    x,pc
pxa_1           lbsr    pxs_8
                pshs    d
                tfr     y,d
                stb     px_sh,pcr
                puls    d
                puls    x,pc

; DL_BAND from dc_sb bits a dot to dc_db
dc_conv         lda     dc_sb,pcr
                cmpa    dc_db,pcr
                beq     dcv_x
                leax    mod_end+DL_BAND,pcr
                leau    mod_end+DL_BAND,pcr
                ldb     cp_bw,pcr
                cmpa    #1
                bne     dcv_4
                leay    px_41,pcr       ; 1 to 4: from its end
                clra
                leax    d,x
                lslb
                rola
                lslb
                rola
                leau    d,u
                ldb     cp_bw,pcr
dcv_1           pshs    b
                lda     ,-x
                ldb     #4
                pshs    b
dcv_2           tfr     a,b
                andb    #3
                ldb     b,y
                stb     ,-u
                lsra
                lsra
                dec     ,s
                bne     dcv_2
                leas    1,s
                puls    b
                decb
                bne     dcv_1
dcv_x           rts
dcv_4           leay    px_14,pcr       ; 4 to 1: the dark ones black
dcv_5           pshs    b
                ldb     #4
                pshs    b
                clr     ,-s
dcv_6           lda     ,x
                lsra
                lsra
                lsra
                lsra
                ldb     a,y
                lsrb
                rol     ,s
                lda     ,x+
                anda    #15
                ldb     a,y
                lsrb
                rol     ,s
                dec     1,s
                bne     dcv_6
                puls    a
                sta     ,u+
                leas    1,s
                puls    b
                decb
                bne     dcv_5
                rts
px_41           fcb     $FF,$F0,$0F,$00
px_14           fcb     1,1,1,1,1,1,1,0,1,0,0,0,0,0,0,0

; DL_BAND to the row dc_y+1, cp_w dots from cp_x
dc_put          tst     dl_pic,pcr
                bne     dcp_p
                ldb     dc_y+1,pcr
                tst     cp_big,pcr
                bne     dcp_c
                stb     cp_y+1,pcr
                ldb     #1
                stb     cp_nn,pcr
                lbra    cp_put
dcp_c           tfr     b,a
                ldb     cp_w+1,pcr
                decb
                ldx     cp_x,pcr
                leay    mod_end+DL_BAND,pcr
                jmp     D3_CPUT
dcp_p           leau    pq,pcr
                ldx     cp_x,pcr
                tfr     x,d
                addd    cp_w,pcr
                subd    #1
                lbsr    px_span
                ldd     cp_x,pcr
                lbsr    px_at
                ldx     dc_bp,pcr
                lda     px_sh,pcr
                beq     dcp_1
                nega                    ; moved right: left by the rest of 8,
                adda    #8              ;   nothing in front
                lbsr    px_2n
                clr     px_p,pcr
                leau    mod_end+DL_MASK,pcr
                ldb     px_n+1,pcr
                incb
                lbsr    px_shf
                leax    mod_end+DL_MASK,pcr
dcp_1           pshs    x
                leau    pq,pcr
                ldb     dc_y+1,pcr
                lbsr    pm_row
                lda     #1
                sta     pm_ch+1,pcr
                ldd     px_o,pcr
                leax    d,x
                puls    y
                ldb     px_l,pcr
                lda     px_n+1,pcr
                bne     dcp_2
                andb    px_r,pcr
                bra     dcp_e
dcp_2           pshs    a
                lda     ,y+
                lbsr    pxm_a
                dec     ,s
                beq     dcp_4
dcp_3           lda     ,y+
                sta     ,x+
                dec     ,s
                bne     dcp_3
dcp_4           leas    1,s
                ldb     px_r,pcr
dcp_e           lda     ,y+
                lbra    pxm_a


; text into a picture (tx_go has its place and its letters): PutChar draws them
; into a strip of 256 dots in the pool (textTo: it can't lie in the window), and
; the strip goes to the picture as an image does, in runs, as often as it is full
TP_BPR          equ     32
tp_go           lbsr    tx_font
                ldb     curHeight       ; (outline: a row more on each side)
                addb    #3
                lda     #TP_BPR
                mul
                addd    #3+255
                tfr     a,b
                pshs    b
                jsr     mm_alloc
                puls    b               ; (keeps the carry)
                bcc     tp_1
                ldx     #NO_MEMORY
                lbra    tx_err
tp_1            stb     tp_pg,pcr       ; (from here dl_back lets it go)
                stx     tp_b,pcr
                leau    3,x
                stu     ,x
                lda     #TP_BPR
                sta     2,x
                bsr     tp_clr
tp_l            lbsr    tx_next
                lbeq    tp_fl
tp_2            lda     tx_ch,pcr
                lbsr    tx_w
                addd    tp_w,pcr
                std     tp_r,pcr
                ldb     curHeight       ; (italic leans over)
                lsrb
                clra
                addd    tp_r,pcr
                cmpd    #TP_BPR*8-2
                bls     tp_3
                ldd     tp_w,pcr
                beq     tp_3            ; (alone in it: the margin cuts it)
                bsr     tp_fl
                bra     tp_2
tp_3            ldd     #0              ; (its margins: the strip's)
                std     leftMargin
                sta     windowTop
                ldd     #TP_BPR*8-1
                std     rightMargin
                stb     windowBottom
                ldx     tp_b,pcr
                stx     textTo
                ldd     tp_w,pcr
                std     <r11
                ldb     baselineOffset
                incb
                stb     <r1H
                lda     tx_ch,pcr
                jsr     PutChar
                ldd     #0
                std     textTo
                ldd     tp_r,pcr
                std     tp_w,pcr
                bra     tp_l
; the strip empty: white
tp_clr          bsr     tp_n
                lda     #$FF
tpc_1           sta     ,x+
                leay    -1,y
                bne     tpc_1
                ldd     #0
                std     tp_w,pcr
tpc_x           rts
; X = the strip's dots, Y = how many bytes, B = its rows
tp_n            ldb     curHeight
                addb    #3
                pshs    b
                lda     #TP_BPR
                mul
                tfr     d,y
                ldx     tp_b,pcr
                leax    3,x
                puls    b,pc
; the strip into the picture, tx_x after it, empty again
tp_fl           ldd     tp_w,pcr
                beq     tpc_x
                std     cp_w,pcr
                ldd     tx_x,pcr
                std     cp_x,pcr
                ldb     baselineOffset  ; the strip's first row
                incb
                negb
                sex
                addd    tx_y,pcr
                pshs    d
                ldu     dl_gc,pcr
                lda     GC_BG,u
                inca
                beq     tpf_1
                lbsr    dl_howb         ; what is behind it: the letters' boxes
                ldx     ,s
                ldb     curHeight
                lda     currentMode
                bita    #SET_OUTLINE
                bne     tpf_0
                leax    1,x
                subb    #2
tpf_0           addb    #2
                clra
                stx     cp_y,pcr
                std     cp_h,pcr
                lbsr    im_box
tpf_1           bsr     tp_n
                clra
                std     cp_h,pcr
                stx     im_p,pcr
                puls    d
                std     cp_y,pcr
tpf_2           com     ,x+             ; (an image's dots: 1 is drawn)
                leay    -1,y
                bne     tpf_2
                ldd     #TP_BPR
                std     im_bp,pcr
                ldd     #TP_BPR*8
                std     cp_w,pcr
                ldd     tx_x,pcr
                addd    tp_w,pcr
                std     tx_x,pcr
                lda     #BANDH
                sta     cp_bh,pcr
                lbsr    im_set
                bcs     tpf_3
                lbsr    dl_howf
                lbsr    im_rl
tpf_3           lbra    tp_clr
; dl_back's: the strip let go, the font as it was. Registers go
tp_end          ldb     tp_pg,pcr
                beq     tpe_x
                clr     tp_pg,pcr
                ldx     tp_b,pcr
                jsr     mm_rel
                lbra    tx_fback
tpe_x           rts

                else
d_new           ldx     #NO_MEMORY      ; (no extended RAM: no room for one)
                lbra    dl_err
d_free          equ     dl_inv
                endc

;----------------------------------------------------------------------
; DR_NUMBER: X = a number, Y = a point, B = PutDecimal's flags
;----------------------------------------------------------------------
d_num           equ     *
                pshs    y
                ldb     1+4,s
                stb     nu_f,pcr
                tfr     x,d
                std     nu_v,pcr
                leau    nu_b,pcr
                leay    nu_p10,pcr
nu_1            clra
                sta     nu_d,pcr
nu_2            ldd     nu_v,pcr
                subd    ,y
                blo     nu_3
                std     nu_v,pcr
                inc     nu_d,pcr
                bra     nu_2
nu_3            lda     nu_d,pcr
                bne     nu_4
                ldb     nu_f,pcr        ; a 0 in front: left out if asked for,
                bitb    #SET_SUPRESS    ;   the last digit never
                beq     nu_4
                ldx     ,y
                leax    -1,x
                bne     nu_5
nu_4            ldb     nu_f,pcr
                andb    #~SET_SUPRESS
                stb     nu_f,pcr
                adda    #'0
                sta     ,u+
nu_5            leay    2,y
                ldd     ,y
                bne     nu_1
                clr     ,u
                puls    y
                ldd     PT_Y,y
                addd    dl_oy,pcr
                std     tx_y,pcr
                ldd     PT_X,y
                addd    dl_ox,pcr
                pshs    d
                ldb     nu_f,pcr        ; at the right of its field
                bmi     nu_6
                andb    #$3F
                pshs    b
                leax    nu_b,pcr
                stx     tx_p,pcr
                clr     tx_n,pcr
                lbsr    tx_font
                lbsr     tx_sum
                lbsr    tx_fback
                puls    b
                clra
                subd    tx_x,pcr
                bmi     nu_6
                addd    ,s
                std     ,s
nu_6            puls    d
                std     tx_x,pcr
                leax    nu_b,pcr
                clrb
                lbra    tx_go
nu_p10          fdb     10000,1000,100,10,1,0

; its state
dl_sp           fdb     0
dl_gc           fdb     0
dl_keep         zmb     32+2+2+2+2+1
dl_op           fdb     0
dl_col          fcb     0
dl_ox           fdb     0
dl_oy           fdb     0
dl_cl           fdb     0
dl_cr           fdb     0
dl_ct           fdb     0
dl_cb           fdb     0
dl_t1           fdb     0
dl_t2           fdb     0
ln_x0           fdb     0
ln_y0           fdb     0
ln_x1           fdb     0
ln_y1           fdb     0
ln_p1           fdb     0
ln_t0           fdb     0
ln_t1           fdb     0
ln_n            fdb     0
ln_st           fcb     0
dp_n            fcb     0
dp_ne           fcb     0
dp_p            fdb     0
dp_top          fdb     0
dp_bot          fdb     0
dp_y            fdb     0
ar_ln           fcb     0
                ifdef   PICTURES
dl_pic          fcb     0               ; GC_PIC
pm_cur          fdb     PM_NONE         ; the picture's page mapped: handle, page,
pm_ad           fdb     0               ;   where,
pm_ch           fdb     0               ;   written to
pm_rk           zmb     32
pq              zmb     PX_SIZE         ; the picture drawn in,
px_y            fcb     0
px_i            fcb     0
px_b            zmb     8
px_f            fcb     0
px_t            fdb     0
px_o            fdb     0
px_n            fdb     0
px_l            fcb     0
px_r            fcb     0
tp_pg           fcb     0               ; the strip's pages, 0: none
                endc
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
; (2026-12-29) what only copies, images and text need: in the polygons' memory
; too, after DL_OLD, so nothing is 0 there to begin with
DL_ST           equ     mod_end+DL_OLD+2*OLDN
tx_x            equ     DL_ST+0
tx_y            equ     DL_ST+2
tx_n            equ     DL_ST+4
tx_p            equ     DL_ST+5
tx_ch           equ     DL_ST+7
tx_c            equ     DL_ST+8
tx_fn           equ     DL_ST+9
tx_fk           equ     DL_ST+11
nu_f            equ     DL_ST+23
nu_v            equ     DL_ST+24
nu_d            equ     DL_ST+26
nu_b            equ     DL_ST+27
cp_sx           equ     DL_ST+33        ; (cp_cut: a place, and its size 4 after it)
cp_sy           equ     DL_ST+35
cp_w            equ     DL_ST+37
cp_h            equ     DL_ST+39
cp_x            equ     DL_ST+41
cp_y            equ     DL_ST+43
cp_lo           equ     DL_ST+49
cp_hi           equ     DL_ST+51
cp_nn           equ     DL_ST+53
cp_bh           equ     DL_ST+54
cp_big          equ     DL_ST+55
cp_bw           equ     DL_ST+56
cp_md           equ     DL_ST+57
cp_tm           equ     DL_ST+58
im_p            equ     DL_ST+59
im_bp           equ     DL_ST+61
im_sh           equ     DL_ST+63
im_in           equ     DL_ST+64
sd_b            equ     DL_ST+65
tx_tr           equ     DL_ST+66
old_b           equ     DL_ST+67
old_n           equ     DL_ST+68
sd_l            equ     DL_ST+69
sd_r            equ     DL_ST+70
sd_h            equ     DL_ST+71
sd_y            equ     DL_ST+72
cp_from         equ     DL_ST+73
dc_sb           equ     DL_ST+74
dc_db           equ     DL_ST+75
dc_w            equ     DL_ST+76
dc_sx           equ     DL_ST+78
dc_dx           equ     DL_ST+80
dc_n            equ     DL_ST+82
dc_y            equ     DL_ST+83        ; (the row from, the row to)
dc_up           equ     DL_ST+85
dc_bp           equ     DL_ST+86        ; the row's place in DL_BAND
cp_sw           equ     DL_ST+88
cp_sh           equ     DL_ST+90
tp_b            equ     DL_ST+92        ; text into a picture: its strip in the pool,
tp_w            equ     DL_ST+94        ;   the dots in it so far,
tp_r            equ     DL_ST+96        ;   and with the next letter,
ps              equ     DL_ST+98       ; (PX_SIZE) the picture copied from, or new
px_np           equ     DL_ST+107
px_sh           equ     DL_ST+108
px_2            equ     DL_ST+109
px_p            equ     DL_ST+110
; an ellipse's: done with before its polygon begins
ar_w            equ     mod_end+DL_EDGE+0
ar_h            equ     mod_end+DL_EDGE+2
ar_x            equ     mod_end+DL_EDGE+3
ar_y            equ     mod_end+DL_EDGE+5
ar_v            equ     mod_end+DL_EDGE+7
ar_o            equ     mod_end+DL_EDGE+8
ar_i            equ     mod_end+DL_EDGE+10
ar_a            equ     mod_end+DL_EDGE+12
ar_l            equ     mod_end+DL_EDGE+13
                ifgt    DL_OLD+2*OLDN+111-DL_DATA
                error   "drawlib: DL_ST"
                endc
; (2026-12-29) it has to fit in one 8K block of extended RAM
                ifgt    mod_end-mod_start+DL_DATA-$2000
                error   "drawlib: more than a block"
                endc
; and without pictures in 25 pool pages: a stock 64K has no more for it beside
; the window manager
                ifndef  PICTURES
                ifgt    mod_end-mod_start+DL_DATA-25*256
                error   "drawlib: more than 25 pages on a stock 64K"
                endc
                endc
