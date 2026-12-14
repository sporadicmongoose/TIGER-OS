; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; uidraw.asm - TIGER's UI (0.525; docs/ui-design.md): the shapes every
; box is drawn with. (0.713) TigerDraw (docs/tigerdraw.md): the shapes are
; scripts - GraphicsString with TIGER's commands - in the theme (thmPtr),
; else the Kernal's own (td_k*, plain and square, before Start-up loads
; the theme).
;
; RoundBox (TIGER): r2L/r2H rows, r3/r4 columns: a white box with a black
; frame; A bit 0 set: its shadow, right and below. Script TDS_BOX with
; flags A. r2-r4 and the pattern are kept.
;----------------------------------------------------------------------
k_RoundBox      pshs    a
                tfr     a,b
                lda     #TDS_BOX
                bsr     k_TigerDraw
                puls    a,pc

;----------------------------------------------------------------------
; TigerDraw (TIGER, 0.713): A = a script (TDS_*), B = its flags (what its
; TD_IF commands test), r2L/r2H rows, r3/r4 columns = the box its
; coordinates are measured from. r0, r2-r4 and the pattern are kept.
;----------------------------------------------------------------------
k_TigerDraw     andb    #TDF_CALLER     ; (0.730) the caller's flags, bits 0-4;
                stb     td_fl           ;   bits 5-7 the screen's (TDF_*):
                ldb     #TDF_BW         ;   black and white unless the
                tst     vidCfg          ;   start-up box was answered on the
                bne     tdf_s           ;   artifact-colour screen
                ldb     art_phase       ;   ($FF: not answered)
                bmi     tdf_bw
                bne     tdf_b
                ldb     #TDF_ORA        ; phase 0: the $AA dots orange
                bra     tdf_s
tdf_b           ldb     #TDF_ORB        ; phase 1: the $55 dots orange
                bra     tdf_s
tdf_bw          ldb     #TDF_BW
tdf_s           orb     td_fl
                stb     td_fl
                ldx     <r0
                pshs    x
                ldx     <curPattern
                pshs    x
                ldx     <r3
                stx     rb_l
                ldx     <r4
                stx     rb_r
                ldx     <r2             ; (r2H, r2L)
                stx     rb_b
                bsr     td_run
                ldd     rb_l
                std     <r3
                ldd     rb_r
                std     <r4
                ldd     rb_b
                std     <r2
                puls    x
                stx     <curPattern
                puls    x
                stx     <r0
                rts

; A = a script: run it (as GraphicsString; r0 after it)
td_run          ldx     thmPtr          ; the theme's, if it has that one
                beq     tdr_k
                leax    TH_SCR,x
                cmpa    #TD_NS-1
                bhi     tdr_k
                ldb     a,x
                beq     tdr_k
                ldx     thmPtr
                bra     tdr_go
tdr_k           cmpa    #TDS_FOCUS      ; else the Kernal's (none past these)
                bls     tdr_k1
                lda     #TDS_FOCUS+1
tdr_k1          leax    td_kt,pcr
                ldb     a,x
tdr_go          abx
                stx     <r0
                jmp     k_GraphicsString

; TD_CALL n: script n, then on
td_call         ldx     <r0
                lda     ,x+
                pshs    x
                bsr     td_run
                puls    x
                stx     <r0
                rts

; TD_IF mask, skip: past the next skip bytes unless a flag in mask is set
td_if           ldx     <r0
                ldd     ,x++
                anda    td_fl
                bne     tdi_x
                abx
tdi_x           stx     <r0
                rts

; TD_RECTS n, n rectangles: filled with the pattern
td_rects        ldx     <r0
                ldb     ,x+
                stx     <r0
                stb     rb_n
                beq     tdr_x
tdr_l           lbsr    td_r4
                bcs     tdr_n
                jsr     k_Rectangle
tdr_n           dec     rb_n
                bne     tdr_l
tdr_x           rts

; TD_FRAME a rectangle, a line byte: its frame ($AA dotted)
td_frame        lbsr    td_r4
                ldx     <r0
                lda     ,x+
                stx     <r0
                bcs     tdr_x
                jmp     k_FrameRectangle

; TD_GREY a rectangle, two masks (0.714): the dots of each mask's 1 bits
; made white, the first mask on even rows, the second on odd ($55,$AA: a
; checkerboard): a grey over what is there, a dimmed item (the screen's 1
; is white)
td_grey         lbsr    td_r4
                pshs    cc              ; (0.714) then its two masks: the dots
                ldx     <r0             ;   made white on even rows, on odd
                ldd     ,x++
                std     td_gm
                stx     <r0
                puls    cc
                bcs     tdr_x
                lbsr    g_setbuf        ; (the screen drawn on)
                lda     <r2L            ; the pointer off those rows, held
                sta     <r11L           ;   until the main loop is idle
                ldb     <r2H
                lbsr    m_hide
tdg_row         lbsr    g_hsetup        ; X = the first byte, the edge masks
                lda     <r11L
                lsra
                lda     td_gm
                bcc     tdg_1
                lda     td_gm+1
tdg_1           sta     <g_tmp
                ldb     <g_cnt
                lda     <g_lm
tdg_b           anda    <g_tmp
                ora     ,x
                sta     ,x+
                decb
                bmi     tdg_n
                lda     #$FF
                tstb
                bne     tdg_b
                lda     <g_rm
                bra     tdg_b
tdg_n           lda     <r11L
                inc     <r11L
                cmpa    <r2H
                blo     tdg_row
                rts

; TD_INVERT a rectangle (0.714): inverted (a selection, a solid button)
td_inv          lbsr    td_r4
                bcs     tdi_n
                jmp     k_InvertRectangle
tdi_n           rts

; TD_BITMAP x, y, w, h, w x h bytes (0.714): a 1-bit picture, its top left
; at x, y (from the box's edges), w bytes wide, h rows; a 1 bit is drawn
; black, a 0 bit left as it is
td_bitmap       ldx     <r0
                ldb     ,x+
                lbsr    rb_cx
                std     td_bx
                ldb     ,x+
                lbsr    rb_cy
                stb     <r11L
                ldd     ,x++
                sta     td_bw
                stb     td_bh
tdb_row         lda     td_bw
                sta     td_bc
                ldd     td_bx
                std     <r3
tdb_byte        lda     ,x+
                stx     <r0
                ldb     #8
tdb_bit         lsla
                pshs    d
                bcc     tdb_n
                tst     <r3             ; (on the screen only)
                bne     tdb_n
                lda     <r11L
                cmpa    #SCR_HEIGHT
                bhs     tdb_n
                andcc   #~CC_N
                orcc    #CC_C
                jsr     k_DrawPoint
tdb_n           ldd     <r3
                addd    #1
                std     <r3
                puls    d
                decb
                bne     tdb_bit
                ldx     <r0
                dec     td_bc
                bne     tdb_byte
                inc     <r11L
                dec     td_bh
                bne     tdb_row
                rts

; TD_BOX a rectangle, radius, fill, frame (0.714; the UI side's note
;: a box with rounded
; corners in one pass down its rows. The radius in rows ($FF: half the
; height, a pill; at most 15); the fill a pattern number ($FF none; bit
; 7: its rows lined up with the box's top, not the screen); the frame a line
; byte (0 none). A shadow is a TD_BOX one down and right, filled black,
; drawn first.
td_box          lbsr    td_r4
                pshs    cc
                ldx     <r0
                ldd     ,x++
                sta     td_rad
                stb     td_fil
                lda     ,x+
                sta     td_frm
                stx     <r0
                puls    cc
                lbcs    tbx_x
                ldd     <r3
                std     tx_l
                ldd     <r4
                std     tx_r
                ldd     <r2             ; (r2H, r2L)
                std     tx_b
                suba    tx_t            ; the radius: at most half the
                inca                    ;   height, and 15
                lsra
                cmpa    #15
                bls     tbx_r1
                lda     #15
tbx_r1          cmpa    td_rad
                bhs     tbx_r2
                sta     td_rad
tbx_r2          lda     td_fil
                cmpa    #$FF
                beq     tbx_r3
                anda    #$7F
                jsr     k_SetPattern
tbx_r3          lda     tx_t
                sta     <r11L
tbx_row         lda     <r11L           ; d: the rows to the nearer edge
                suba    tx_t
                ldb     tx_b
                subb    <r11L
                pshs    b
                cmpa    ,s+
                bls     tbx_d
                tfr     b,a
tbx_d           sta     tx_d
                clr     tx_in
                clr     tx_e
                cmpa    td_rad
                bhs     tbx_m
                tfr     a,b
                lbsr    td_inset
                stb     tx_in
                stb     tx_e
tbx_m           ldb     tx_d
                beq     tbx_top         ; the top or bottom row
                cmpb    td_rad          ; the edge's run: from the inset to
                bhi     tbx_side        ;   the row before's inset - 1
                decb
                lbsr    td_inset
                decb
                cmpb    tx_e
                bls     tbx_side
                stb     tx_e
tbx_side        lda     td_frm
                beq     tbx_nf
                ldb     tx_in           ; the left run
                bsr     tbx_lx
                std     <r3
                ldb     tx_e
                bsr     tbx_lx
                bsr     tbx_hl
                ldb     tx_e            ; the right run
                bsr     tbx_rx
                std     <r3
                ldb     tx_in
                bsr     tbx_rx
                bsr     tbx_hl
                ldb     tx_e            ; the fill between
                incb
                bra     tbx_f
tbx_nf          ldb     tx_in
tbx_f           lda     td_fil
                cmpa    #$FF
                beq     tbx_n
                pshs    b
                bsr     tbx_lx
                std     <r3
                puls    b
                bsr     tbx_rx
                std     <r4
                cmpd    <r3
                blt     tbx_n
                bsr     tbx_pat
                jsr     k_HorizontalLine
                bra     tbx_n
tbx_top         ldb     tx_in           ; the whole row: the frame (or the
                bsr     tbx_lx          ;   fill, with none)
                std     <r3
                ldb     tx_in
                bsr     tbx_rx
                std     <r4
                lda     td_frm
                bne     tbx_t1
                lda     td_fil
                cmpa    #$FF
                beq     tbx_n
                bsr     tbx_pat
tbx_t1          jsr     k_HorizontalLine
tbx_n           lda     <r11L
                inc     <r11L
                cmpa    tx_b
                lblo    tbx_row
tbx_x           rts
tbx_hl          std     <r4             ; D = the right end: a frame run
                lda     td_frm
                jmp     k_HorizontalLine
tbx_lx          clra                    ; B -> D = the left + B
                addd    tx_l
                rts
tbx_rx          negb                    ; B -> D = the right - B
                sex
                addd    tx_r
                rts
; A = the fill pattern's byte for row r11L (bit 7 of the fill: its rows
; counted from the box's top; across, the screen's 8-dot columns: the UI
; "the box's left edge rounded to 8 dots")
tbx_pat         ldb     <r11L
                tst     td_fil
                bpl     tbp_s
                subb    tx_t
tbp_s           andb    #7
                ldx     <curPattern
                lda     b,x
                rts
; B = d (under the radius) -> B = the inset: r - the whole square root
; of r^2 - (r - d)^2
td_inset        lda     td_rad
                pshs    a               ; ,s: r
                negb
                addb    ,s              ; r - d
                tfr     b,a
                mul
                pshs    b               ; ,s: (r - d)^2, 1,s: r
                lda     1,s
                tfr     a,b
                mul
                subb    ,s+             ; r^2 - (r - d)^2
                stb     tx_v
                clra                    ; the root, counted up
tdn_l           inca
                pshs    a
                tfr     a,b
                mul                     ; (its square)
                tsta
                puls    a
                bne     tdn_x
                cmpb    tx_v
                bls     tdn_l
tdn_x           deca
                pshs    a
                ldb     1,s             ; r - the root
                subb    ,s+
                leas    1,s
                rts

; the next rectangle in the script (x0, y0, x1, y1, each from an edge of
; the box: bit 7 the right or bottom, bits 0-6 a signed offset) -> r3,
; r2L, r4, r2H; C set when it is past the screen's right or bottom
td_r4           ldx     <r0
                ldd     <r0
                addd    #4
                std     <r0
                ldb     2,x
                bsr     rb_cx
                cmpd    #SCR_WIDTH-1
                bhi     td4_o
                std     <r4
                ldb     ,x
                bsr     rb_cx
                std     <r3
                ldb     3,x
                bsr     rb_cy
                cmpb    #SCR_HEIGHT-1
                bhi     td4_o
                stb     <r2H
                ldb     1,x
                bsr     rb_cy
                stb     <r2L
                andcc   #~CC_C
                rts
td4_o           orcc    #CC_C
                rts

; B = a coded x -> D; a coded y -> B
rb_cx           bsr     rb_off
                bmi     rcx_r
                addd    rb_l
                rts
rcx_r           addd    rb_r
                rts
rb_cy           bsr     rb_off
                bmi     rcy_b
                addb    rb_t
                rts
rcy_b           addb    rb_b
                rts
; B = a code -> D = its offset; N = from the right or bottom
rb_off          pshs    b
                lslb
                asrb
                sex
                tst     ,s+
                rts

rb_l            fdb     0
rb_r            fdb     0
rb_b            fcb     0               ; (r2H, then r2L: as ldd <r2)
rb_t            fcb     0
rb_n            fcb     0
td_fl           fcb     0
td_gm           fdb     0               ; (0.714) TD_GREY's masks
td_rad          fcb     0               ; (0.714) TD_BOX's
td_fil          fcb     0
td_frm          fcb     0
tx_l            fdb     0
tx_r            fdb     0
tx_b            fcb     0               ; (r2H, then r2L: as ldd <r2)
tx_t            fcb     0
tx_d            fcb     0
tx_in           fcb     0
tx_e            fcb     0
tx_v            fcb     0
td_bx           fdb     0               ; (0.714) TD_BITMAP's
td_bw           fcb     0
td_bh           fcb     0
td_bc           fcb     0
                include "tdkernal.inc"  ; the Kernal's own scripts (tools/mkroundbox.py)

; db_shrink (0.533; 2026-11-08: no wasted space in a dialog box
; on the CoCo 2): a default box that fits 160 wide is shrink-wrapped. Its
; system buttons move up to 10 below the last text (db_ysh: how far) and
; the box ends 6 below them (or below the texts, if it has no buttons),
; centred on the screen. A box with anything else (a text field, its own
; icons, a graphics string, a file list, a routine) is left as laid out.
db_shrink       clr     <db_ysh
                tst     db_scl
                lbeq    dsk_r
                ldx     2,s             ; (db_fit's X: the commands)
                ldd     #$FF00          ; ,s the buttons' bottom row, 1,s
                pshs    d               ;   their top, 2,s the texts' bottom
                clr     ,-s
dsk_l           lda     ,x+
                beq     dsk_d
                ldb     1,x             ; (its row)
                cmpa    #DISK
                bls     dsk_i
                cmpa    #DBSYSOPV
                beq     dsk_l
                cmpa    #DBOPVEC
                beq     dsk_2
                cmpa    #DBTXTSTR
                beq     dsk_t
                cmpa    #DBGETSTRING    ; (0.535) a text field: as a text, its
                beq     dsk_g           ;   box 4 below the baseline
                cmpa    #DBUSRICON      ; (0.535) a program's icon: as a
                beq     dsk_u           ;   button
                cmpa    #DBVARSTR
                bne     dsk_no
                leax    -1,x            ; (3 bytes, not 4)
dsk_t           cmpb    #12             ; (the title is not counted)
                bls     dsk_4
                cmpb    2,s
                bls     dsk_4
                stb     2,s
dsk_4           leax    2,x
dsk_2           leax    2,x
                bra     dsk_l
dsk_g           addb    #4
                bra     dsk_t
dsk_u           leax    2,x             ; (4 bytes, not 2)
dsk_i           cmpb    1,s
                bhs     dsk_i2
                stb     1,s
dsk_i2          cmpb    ,s
                bls     dsk_2
                stb     ,s
                bra     dsk_2
dsk_d           ldb     2,s             ; the texts' bottom (descenders)
                addb    #5
                lda     1,s
                inca
                beq     dsk_h           ; no buttons
                lda     2,s             ; the buttons: 10 below the texts
                adda    #10
                pshs    a
                lda     2,s
                suba    ,s+
                bls     dsk_b
                sta     <db_ysh
dsk_b           ldb     ,s
                subb    <db_ysh
                addb    #16
                lda     2,s             ; (not above the texts' bottom: an
                adda    #5              ;   icon may be beside them)
                pshs    a
                cmpb    ,s+
                bhs     dsk_h
                tfr     a,b
dsk_h           addb    #6              ; B = the height: centred
                pshs    b
                lsrb
                negb
                addb    #SCR_HEIGHT/2
                stb     db_top
                addb    ,s+
                decb
                stb     db_bot
dsk_no          leas    3,s
dsk_r           rts

; sv_try (0.719; 2026-12-07: a full 6K box on a stock 64K, as
; GEOS's 6+6K; borrowed, not kept): db_fits, a box bigger than the 3K area
; and no extended RAM block free. Carry clear: it may open - what the area
; cannot hold (its rows that fit go there first) fits in free pages of the
; program pool now (a trial: taken and given back; sv_pool takes them for
; real as the box opens), or the program under it can redraw (recoverVector).
; Carry set: refused.
sv_try          ldd     sv_nb           ; the box's bytes
                subd    #SV_END-9       ;   less what the area has left
                addd    sv_sp
                addd    #255+32         ;   (a page's rounding, a row's slack)
                tfr     a,b             ; B: the pages
                pshs    b               ; (mm_alloc changes B)
                lbsr    mm_alloc
                puls    b               ;   (CC as mm_alloc left it)
                bcs     svt_rv
                lbsr    mm_rel
                andcc   #$FE
                rts
svt_rv          ldx     recoverVector
                bne     svt_ok
                orcc    #1
                rts
svt_ok          andcc   #$FE
                rts

; sv_pool (0.535; saveunder.asm's sv_push): an area too big for the 3K
; area and no extended RAM free: the rows that fit go there, the others
; into pages of the program pool, if they are free (Notepad and the panels
; beside the deskTop on a stock CoCo 2). X = the entry's start -> carry
; clear, B = 3, X = where its trailer goes; carry set: no pages
sv_pool         ldd     #SV_END-9       ; k: the rows that fit here
svp_3           equ     sv_pool         ; (0.680: mw_init)
                pshs    x
                subd    ,s++
                clr     sv_k
svp_k           subb    sv_nw
                sbca    #0
                bcs     svp_n
                inc     sv_k
                bra     svp_k
svp_n           lda     <r2H            ; the others' pages
                suba    <r2L
                inca
                suba    sv_k
                ldb     sv_nw
                mul
                addd    #255
                tfr     a,b
                pshs    b,x
                lbsr    mm_alloc
                bcs     svp_f
                ldu     1,s             ; the entry: the pages' address, count
                stx     ,u
                lda     ,s
                sta     2,u
                lda     <r2H
                pshs    a
                lda     <r2L
                adda    sv_k
                pshs    a               ; ,s the first pool row, 1,s r2H
                tst     sv_k
                beq     svp_p
                deca
                sta     <r2H            ; the first k rows here
                pshs    x
                leax    3,u
                lbsr    sv_rows
                stx     5,s             ; (where k goes)
                puls    x
                bra     svp_q
svp_p           leau    3,u
                stu     3,s
svp_q           lda     ,s              ; the others there
                ldb     <r2L
                pshs    b
                sta     <r2L
                lda     2,s
                sta     <r2H
                lbsr    sv_rows
                puls    b
                stb     <r2L
                puls    d               ; (the first pool row, r2H)
                stb     <r2H
                puls    b,x             ; X: where k goes
                lda     sv_k
                sta     ,x+
                ldb     #3
                andcc   #$FE
                rts
svp_f           puls    b,x,pc
