; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; iodisp.asm - the Display manager's calls for programs (2026-12-19; in
; the Display Manager module since 2026-12-22, apps/tdraw.asm: IOCall 96-128,
; include/displib.inc).
; No program touches screen memory (the design document, "No direct screen
; access"): these draw a program's own pictures, read them back, scroll and
; fill, take the whole screen in a mode of the program's choosing and give
; it back, set its colours and wait for the frame (DirectX's DirectDraw is
; the model: surfaces in the program's memory, blits, exclusive full
; screen, palettes, the vertical blank; GEOS had none of these).
;
; The screen drawn on: the GUI's, whatever its size and colours (buffers a
; bit a dot, a set bit black), or the full-screen mode on (its own packing,
; 1, 2 or 4 bits a dot, bytes as the screen holds them).
; (2026-12-28) Nothing here knows where a screen is or how it holds its dots:
; the size is scrWidth and scrHeight or the mode's record, and a piece of a
; row is written, read or copied by the driver's row calls (D3_PUT, D3_GET,
; D3_COPY of a larger screen; else drivers/rows.inc). Every register is kept
; unless a call returns one; carry clear (set: the call cannot be done here).
;----------------------------------------------------------------------

; Its variables while it draws: the direct page's bytes of DrawLine and
; BitmapUp, which it doesn't call (kernal/kvars.inc)
db_src          equ     $8C
db_msk          equ     $8E
db_mode         equ     $90
db_sh           equ     $91
db_hi           equ     $92
db_c0           equ     $93
db_mul          equ     $94
db_ml2          equ     $95
db_f            equ     $96
db_w            equ     $97
db_c            equ     $98
db_l            equ     $99
db_y            equ     $9A
db_n            equ     $9B
db_i            equ     $9C
db_cd           equ     $9D
db_cm           equ     $9E
rw_c            equ     $9F
rw_k            equ     $A0
rw_n            equ     $A1
db_up           equ     $A2
db_i0           equ     $A3
dc_top          equ     $A4
dc_bot          equ     $A5
dc_lc           equ     $A6
dc_rc           equ     $A7
ds_n            equ     $A8
ds_a            equ     $A9
ds_w            equ     $AA
ds_h            equ     $AB
ds_c0           equ     $AC
db_hc           equ     db_hi           ; x's byte column, 16 bits (db_hi $FF: left of 0)
db_t            equ     ds_n

; the screen's shape: the GUI's (before each call, dispcalls.asm: the screen
; may be another by then), or DM_FULL's mode
dm_gui_set      pshs    d
                ldd     scrWidth
                lsra
                rorb
                lsra
                rorb
                lsrb
                clra
                std     dm_bpr,pcr
                lda     scrHeight
                sta     dm_rows,pcr
                lda     #1
                sta     dm_bpp,pcr
                lda     #$FF            ; (GEOS polarity)
                sta     dm_inv,pcr
                clr     dm_gime,pcr
                clr     dm_fs,pcr
                puls    d,pc

; the clip box from r5 (top, bottom, left byte column, right byte column;
; r5 = 0: the whole screen), kept within the screen
dm_clip         clr     <dc_top
                lda     dm_rows,pcr
                deca
                sta     <dc_bot
                clr     <dc_lc
                lda     dm_bpr+1,pcr
                deca
                sta     <dc_rc
                ldx     <r5
                beq     dcl_x
                lda     ,x              ; (only narrower than the screen)
                cmpa    <dc_top
                bls     dcl_1
                sta     <dc_top
dcl_1           lda     1,x
                cmpa    <dc_bot
                bhs     dcl_2
                sta     <dc_bot
dcl_2           lda     2,x
                cmpa    <dc_lc
                bls     dcl_3
                sta     <dc_lc
dcl_3           lda     3,x
                cmpa    <dc_rc
                bhs     dcl_x
                sta     <dc_rc
dcl_x           rts

; x (r3, dots of the mode) -> db_c0 its byte column, db_sh the bits before
; it in that byte; carry set: past 255 byte columns, or left of 0 (db_hi $FF)
dm_xcol         ldb     dm_bpp,pcr      ; x times the bits a dot (1, 2, 4), a
                pshs    b               ;   byte of 8 of them: the column, and
                ldd     <r3             ;   the bits left over
dx_1            lsr     ,s
                beq     dx_2
                lslb
                rola
                bvc     dx_1
                lda     #$20            ; (far off the screen)
dx_2            stb     ,s
                asra
                rorb
                asra
                rorb
                asra
                rorb
                std     <db_hc          ; (db_hi: 0, or $FF: left of the screen)
                puls    b
                andb    #7
                stb     <db_sh          ; the shift as multipliers, 2^sh and
                lda     #1              ;   2^(8-sh): one MUL gives both halves
                sta     <db_mul
                sta     <db_ml2
dx_ml           decb
                bmi     dx_m
                lsl     <db_ml2
                lsr     <db_mul
                bcc     dx_ml
                lda     #$80
                sta     <db_mul
                bra     dx_ml
dx_m            lda     <db_hi
                nega                    ; (carry set: not 0)
                rts
; for DM_BLIT and DM_READ: as dm_xcol, but x may be left of the screen
; (db_hi = $FF, db_c0 the column - 256); carry set: right of it, or so far
; left that none of it shows
dm_sxcol        bsr     dm_xcol
                bcc     dsx_x
                lda     <db_hi
                inca
                nega                    ; (carry clear: it was $FF)
dsx_x           rts

;----------------------------------------------------------------------
; DM_BLIT: X = the buffer, r1L = its width in bytes, r1H = its height,
; r3 = x (dots, signed: columns left of 0 are not drawn), r2L = y, B = the
; mode (0 copy, 1 set bits only, 2 through the mask at U; + $80: r2L is
; signed, -128..127, and rows above line 0 are not drawn), r5 = the clip box
; (0: the whole screen)
;----------------------------------------------------------------------
dm_blit         pshs    cc,d,x,y,u
                stx     <db_src
                stu     <db_msk
                stb     <db_mode
                andb    #$7F
                stb     <db_mode
                tst     dm_gime,pcr     ; (2026-12-29) a GIME mode, a plain copy
                beq     dbl_1           ;   at a whole byte: the driver's own
                lbsr    dm_quick
                beq     dm_ret
dbl_1           lbsr    dm_clip
                lbsr    dm_sxcol
                bcs     dm_ret
                lda     <r2L
                sta     <db_y
                lda     <r1H
                sta     <db_n
                beq     dm_ret
                tst     2,s             ; (the saved B: the signed-y flag)
                bpl     dbl_row
                tst     <r2L
                bpl     dbl_row
                clr     <db_y        ; y < 0: skip -y rows of the buffer
                lda     <r2L
                nega
                cmpa    <r1H
                bhs     dm_ret          ; (none of it is on the screen)
                sta     <db_t
                suba    <db_n        ; the rows left: height - skipped
                nega
                sta     <db_n
dbl_sk          bsr     db_next
                dec     <db_t
                bne     dbl_sk
dbl_row         bsr     db_cols         ; (the same columns on every row)
                bcs     dm_ret
dbl_l           lda     <db_y        ; this row inside the box?
                cmpa    <dc_top
                blo     dbl_nr
                cmpa    <dc_bot
                bhi     dm_ret
                bsr     db_row
dbl_nr          bsr     db_next         ; the next row
                inc     <db_y
                beq     dm_ret          ; (past line 255)
                dec     <db_n
                bne     dbl_l
dm_ret          puls    cc,d,x,y,u
                andcc   #$FE
                rts
dm_bad          ldx     #INV_PARAM      ; (2026-12-28) carry set, X = why
dm_nox          stx     3,s
dm_no           puls    cc,d,x,y,u      ; (not here: carry set)
                orcc    #1
                rts
; db_src and db_msk to the next row of the buffer
db_next         ldb     <r1L
                clra
                addd    <db_msk
                std     <db_msk
db_nexs         ldb     <r1L
                clra
                addd    <db_src
                std     <db_src
                rts

; the columns to draw: db_f the first, db_w how many, db_i0 the buffer's byte
; the first one is; carry set: none in the box
db_cols         ldb     <r1L            ; the last: x's + width - 1 (+ 1 if
                clra                    ;   shifted)
                tst     <db_sh
                bne     dbc_1
                subd    #1
dbc_1           addd    <db_hc
                bmi     dbc_no
                tsta
                bne     dbc_2
                cmpb    <dc_rc
                bls     dbc_3
dbc_2           ldb     <dc_rc
dbc_3           stb     <db_w
                ldb     <dc_lc       ; the first
                clra
                subd    <db_hc
                bpl     dbc_4
                clrb                    ; (x is right of the box's left)
dbc_4           stb     <db_i0
                addb    <db_c0
                stb     <db_f
                ldb     <db_w
                incb
                subb    <db_f
                bls     dbc_no
                stb     <db_w
                andcc   #$FE
                rts
dbc_no          orcc    #1
                rts

; one row: the buffer's bytes shifted into the screen's, RB_N at a time, and
; to the driver
db_row          lda     <db_f
                sta     <db_c
                lda     <db_w
                sta     <db_l
                lda     <db_i0       ; what the byte before the first puts
                sta     <db_i        ;   in it
                beq     dbr_c
                dec     <db_i
                bsr     db_one
                bra     dbr_p
dbr_c           clr     <db_cd
                clr     <db_cm
dbr_p           leax    rb_d,pcr
dbr_l           bsr     db_one
                stb     RB_N,x
                sta     ,x+
                dec     <db_l
                beq     dbr_o
                leau    rb_m,pcr
                pshs    u
                cmpx    ,s++
                blo     dbr_l
                bsr     dbr_o
                bra     dbr_p
dbr_o           leay    rb_d,pcr
                pshs    y
                tfr     x,d
                subd    ,s++
                tfr     d,x             ; how many
                leau    rb_m,pcr
                pshs    b
                ldb     <db_c
                lda     <db_y
                lbsr    row_put
                addb    ,s+
                stb     <db_c
                rts
; the buffer's byte db_i, shifted, with what was left of the one before: A =
; the dots, B = which to draw; db_i moved on. X kept
db_one          pshs    x
                lda     <db_i
                inc     <db_i
                cmpa    <r1L
                bne     dbo_1
                clra                    ; (past the buffer: only what is left)
                clrb
                bra     dbo_4
dbo_1           tfr     a,b
                clra
                tfr     d,y
                ldx     <db_src
                lda     d,x
                ldb     <db_mode
                beq     dbo_0
                decb
                beq     dbo_s
                ldx     <db_msk      ; 2: the mask's byte
                pshs    a
                tfr     y,d
                ldb     d,x
                puls    a
                bra     dbo_4
dbo_s           tfr     a,b             ; 1: set bits only
                bra     dbo_4
dbo_0           ldb     #$FF            ; 0: all of it
dbo_4           tst     <db_sh
                beq     dbo_x
                pshs    b
                ldb     <db_mul
                mul
                ora     <db_cd
                stb     <db_cd
                ldb     ,s
                sta     ,s
                lda     <db_mul
                mul
                ora     <db_cm
                stb     <db_cm
                tfr     a,b
                puls    a
dbo_x           puls    x,pc

;----------------------------------------------------------------------
; DM_READ: X = the buffer, r1L = its width in bytes, r1H = its height,
; r3 = x (dots, signed), r2L = y, B bit 7 = r2L is signed (-128..127): that
; part of the screen copied into the buffer (outside the screen: 0, white
; on the GUI's)
;----------------------------------------------------------------------
dm_read         pshs    cc,d,x,y,u
                stx     <db_src
                clr     <db_up
                lbsr    dm_sxcol
                lbcs    dm_ret
                lda     <r2L
                sta     <db_y
                lda     <r1H
                sta     <db_n
                lbeq    dm_ret
                tst     2,s             ; (the saved B: the signed-y flag)
                bpl     drd_row
                tst     <r2L
                bpl     drd_row
                clr     <db_y        ; y < 0: that many rows read as 0
                lda     <r2L
                nega
                cmpa    <db_n
                blo     drd_u
                lda     <db_n
drd_u           sta     <db_up
drd_row         tst     <db_up
                beq     drd_go
                dec     <db_up       ; (above the screen: a row of 0)
                clr     <db_i
                ldx     <db_src
drd_z           lda     <db_i
                cmpa    <r1L
                bhs     drd_nz
                clr     ,x+
                inc     <db_i
                bra     drd_z
drd_nz          lbsr    db_nexs
                dec     <db_n
                bne     drd_row
                lbra    dm_ret
drd_go          clr     <db_i
drd_l           ldb     <r1L            ; so many now: one more is read, for the
                subb    <db_i        ;   shift
                beq     drd_nr
                cmpb    #RB_N-1
                bls     drd_1
                ldb     #RB_N-1
drd_1           stb     <db_l
                leau    rb_d,pcr        ; (outside the screen: 0)
                incb
drd_c           decb
                clr     b,u
                tstb
                bne     drd_c
                bsr     dr_piece
                ldb     <db_i
                clra
                addd    <db_src
                tfr     d,x
                leau    rb_d,pcr
drd_s           lda     1,u             ; two bytes shifted left by db_sh
                ldb     <db_ml2
                mul
                pshs    a
                lda     ,u+
                ldb     <db_ml2
                mul
                orb     ,s+
                stb     ,x+
                inc     <db_i
                dec     <db_l
                bne     drd_s
                bra     drd_l
drd_nr          lbsr    db_nexs
                inc     <db_y
                dec     <db_n
                bne     drd_row
                lbra    dm_ret
; the screen's bytes for buffer bytes db_i on, db_l + 1 of them, to rb_d
dr_piece        lda     <db_y
                cmpa    dm_rows,pcr
                bhs     dpi_x
                ldb     <db_i
                clra
                addd    <db_hc       ; D = the first's column
                leay    rb_d,pcr
                ldx     #1
                pshs    a
                lda     <db_l
                leax    a,x
                puls    a
dpi_l           tsta                    ; (left of the screen: over them)
                bpl     dpi_1
                leay    1,y
                addd    #1
                leax    -1,x
                bne     dpi_l
dpi_x           rts
dpi_1           bne     dpi_x
                lda     dm_bpr+1,pcr    ; how many are on it
                pshs    b
                suba    ,s
                bls     dpi_o
                pshs    a
                tfr     x,d
                cmpb    ,s+
                bls     dpi_2
                lda     dm_bpr+1,pcr
                suba    ,s
                tfr     a,b
                clra
                tfr     d,x
dpi_2           puls    b
                lda     <db_y
                lbra    row_get
dpi_o           puls    b,pc

;----------------------------------------------------------------------
; DM_SCROLL: r2L/r2H = the top and bottom lines, r3/r4 = the left and right
; dots (whole bytes), A = rows (+ up, - down): moved; the rows left filled
; with the current pattern (Rectangle) on the GUI's screen, with 0 (colour
; 0) in a full-screen mode
;----------------------------------------------------------------------
dm_scroll       pshs    cc,d,x,y,u
                sta     <ds_n
                lbsr    dm_cols         ; the byte columns
                lbcs    dm_ret
                lda     <r2H            ; the height
                suba    <r2L
                inca
                sta     <ds_h
                lda     <ds_n        ; |n| at least the height: all filled
                bpl     dss_p
                nega
dss_p           sta     <ds_a
                lbeq    dm_ret
                cmpa    <ds_h
                bhs     dss_f
                tst     <ds_n
                bmi     dss_dn
                lda     <r2L            ; up: row y + n to row y
                sta     <db_y
                ldb     <ds_h
                subb    <ds_a
                stb     <db_n
dsu_l           ldb     <db_y
                addb    <ds_a
                lbsr    ds_row
                inc     <db_y
                dec     <db_n
                bne     dsu_l
                lda     <r2H            ; the rows left: the bottom n
                suba    <ds_a
                inca
                ldb     <r2H
                bra     dss_fill
dss_dn          lda     <r2H            ; down: from the bottom up
                sta     <db_y
                ldb     <ds_h
                subb    <ds_a
                stb     <db_n
dsd_l           ldb     <db_y
                subb    <ds_a
                lbsr    ds_row
                dec     <db_y
                dec     <db_n
                bne     dsd_l
                lda     <r2L            ; the rows left: the top n
                ldb     <r2L
                addb    <ds_a
                decb
                bra     dss_fill
dss_f           lda     <r2L            ; all of it
                ldb     <r2H
; A..B = the lines to fill
dss_fill        tst     dm_fs,pcr       ; a full-screen mode: 0 bytes
                bne     dss_z
                pshs    d               ; the GUI's: the pattern (r2 kept
                ldd     <r2             ;   for the caller)
                std     ds_r2,pcr
                puls    d
                sta     <r2L
                stb     <r2H
                jsr     Rectangle
                ldd     ds_r2,pcr
                std     <r2
                lbra    dm_ret
dss_z           sta     <db_y
                stb     <db_n
                clr     <db_t
                clr     <db_src
                clr     <db_src+1
                bsr     dm_rows_fill
                lbra    dm_ret
; r3/r4 -> ds_c0, ds_w: the byte columns from r3's to r4's; carry set: off
dm_cols         lbsr    dm_xcol
                bcs     dco_x
                lda     <db_c0
                sta     <ds_c0
                ldd     <r3
                pshs    d
                ldd     <r4
                std     <r3
                lbsr    dm_xcol         ; (past the right: the last column)
                puls    d
                std     <r3
                lda     <db_c0
                bcs     dco_r
                cmpa    dm_bpr+1,pcr
                blo     dco_w
dco_r           lda     dm_bpr+1,pcr
                deca
dco_w           suba    <ds_c0
                bcs     dco_x           ; (right of left: none)
                inca
                sta     <ds_w
                lda     <ds_c0       ; (the left past the screen: none)
                cmpa    dm_bpr+1,pcr
                bhs     dco_n
                andcc   #$FE
dco_x           rts
dco_n           orcc    #1
                rts
; rows db_y .. db_n, columns ds_c0 + ds_w: each byte db_t (db_src: an 8-
; byte pattern, row & 7, when db_src is not 0)
dm_rows_fill    lda     <db_y
                ldx     <db_src
                beq     drf_c
                anda    #7
                lda     a,x
                sta     <db_t
drf_c           lda     <db_t        ; (RB_N bytes of it, all drawn)
                leay    rb_d,pcr
                leau    rb_m,pcr
                ldb     #RB_N
drf_f           decb
                sta     b,y
                pshs    a
                lda     #$FF
                sta     b,u
                puls    a
                tstb
                bne     drf_f
                lda     <ds_w
                ldb     <ds_c0
drf_l           pshs    d               ; A = how many are left, B = the column
                clra
                ldb     ,s
                cmpb    #RB_N
                bls     drf_k
                ldb     #RB_N
drf_k           tfr     d,x
                lda     <db_y
                ldb     1,s
                lbsr    row_put
                tfr     x,d
                pshs    b
                addb    2,s
                stb     2,s
                ldb     1,s
                subb    ,s+
                stb     ,s
                puls    d
                tsta
                bne     drf_l
                lda     <db_y
                inc     <db_y
                cmpa    <db_n
                blo     dm_rows_fill
                rts
; B = the row copied from, to row db_y: ds_w bytes from column ds_c0
ds_row          clra
                tfr     d,y
                ldb     <ds_w
                tfr     d,x
                lda     <db_y
                ldb     <ds_c0
                lbra    row_copy

;----------------------------------------------------------------------
; DM_FILL: r2L/r2H, r3/r4 = the rectangle (as Rectangle), X = 8 bytes: the
; program's own 8 x 8 pattern (aligned to the screen). In a full-screen
; mode: whole bytes, the pattern's byte for each row as the screen holds it
;----------------------------------------------------------------------
dm_fill         pshs    cc,d,x,y,u
                tst     dm_fs,pcr
                bne     dmf_f
dmf_g           ldd     <curPattern     ; the GUI's: Rectangle, the pattern
                pshs    d               ;   in use for the moment
                stx     <curPattern
                jsr     Rectangle
                puls    d
                std     <curPattern
                lbra    dm_ret
dmf_f           stx     <db_src      ; a full-screen mode: byte by byte
                lbsr    dm_cols
                lbcs    dm_ret
                lda     <r2L
                sta     <db_y
                lda     <r2H
                sta     <db_n
                lbsr    dm_rows_fill
                lbra    dm_ret

;----------------------------------------------------------------------
; DM_COLOR (2026-12-28; include/displib.inc): r2-r4 in a colour or a role (A),
; B = 0 an area, 1 a line, 2 the text from now on. A screen with 16 colours: its driver; with 2: dots,
; dmc_tab. Carry set: a full-screen mode is on (its colours are the program's), or B isn't one of these
;----------------------------------------------------------------------
dm_color        pshs    cc,d,x,y,u
                tst     dm_fs,pcr
                lbne    dm_bad
                bsr     dmc_n
                cmpb    #2
                beq     dmc_t
                lbhi    dm_bad          ; (3 up: not yet, 4 will be RRRGGGBB)
                lbsr    rw_big
                beq     dmc_2
                jsr     D3_FILL
                bra     dmc_t5
; B = 2: the text's colour A, behind it X (its low byte; $FFFF: nothing)
dmc_t           exg     d,x             ; (X = the ink, B = what is behind it)
                stb     <db_t
                tfr     b,a
                bsr     dmc_n
                ldb     <db_t
                incb                    ; ($FF: kept)
                bne     dmc_t1
                lda     #$FF
dmc_t1          exg     d,x
                pshs    a
                tfr     x,d
                tfr     a,b
                puls    a               ; A = the ink, B = behind it
                lbsr    rw_big
                beq     dmc_t2
                jsr     D3_TEXT
                bra     dmc_t5
dmc_t2          tstb                    ; 2 colours: black on white, or white on
                bpl     dmc_t3          ;   black where it is dark behind it (or
                tfr     a,b             ;   where not known, for a light ink)
                eorb    #15
dmc_t3          lda     <currentMode
                anda    #~SET_REVERSE
                cmpb    #7
                beq     dmc_t4
                cmpb    #9
                bhs     dmc_t4
                ora     #SET_REVERSE
dmc_t4          sta     <currentMode
dmc_t5          equ     *
                lbra    dm_ret
; A = a colour or a role: its colour on this screen
dmc_n           tsta
                bpl     dmn_2
                pshs    x
                leax    dmc_rol,pcr
                anda    #3
                lbsr    rw_big
                bne     dmn_1
                leax    4,x
dmn_1           lda     a,x
                puls    x
dmn_2           anda    #15
                rts
dmc_2           tstb                    ; a line: black, every other dot, white
                beq     dmc_3
                cmpa    #15
                beq     dmc_3
                cmpa    #7
                lda     #3
                bhs     dmc_3
                clra
dmc_3           leax    dmc_tab,pcr     ; half a byte a row, 1 = black
                ldb     #4
                pshs    a
                mul
                abx
                leau    rb_d,pcr
                ldy     #4
dmc_4           lda     ,x
                lsra
                lsra
                lsra
                lsra
                ldb     #$11
                mul
                stb     ,u+
                lda     ,x+
                anda    #15
                ldb     #$11
                mul
                stb     ,u+
                leay    -1,y
                bne     dmc_4
                puls    a
                ldx     #$7F7F          ; (rows that aren't half a byte twice:
                cmpa    #8              ;   dark grey's bricks)
                bne     dmc_6
                stx     -7,u
                stx     -6,u
                ldx     #$F7F7
                stx     -3,u
                stx     -2,u
dmc_6           cmpa    #14             ; (yellow: two dots in 64)
                bne     dmc_5
                lda     #$80
                sta     -3,u
                lda     #$08
                sta     -1,u
dmc_5           leax    rb_d,pcr
                lbra    dmf_g
dmc_rol         fcb     6,0,7,8         ; selection, its text, unavailable, shadow
                fcb     0,15,7,0
dmc_tab         fcb     $FF,$FF,$FF,$FF ; 0
                fcb     $7F,$DF,$7F,$DF ; 1
                fcb     $A5,$E5,$A5,$B5 ; 2
                fcb     $5A,$5A,$5A,$5A ; 3
                fcb     $7B,$DE,$7B,$DE ; 4
                fcb     $0F,$FF,$0F,$FF ; 5
                fcb     $C3,$C3,$C3,$C3 ; 6
                fcb     $82,$82,$82,$82 ; 7
                fcb     $07,$77,$07,$77 ; 8
                fcb     $66,$66,$66,$66 ; 9
                fcb     $84,$21,$84,$21 ; 10
                fcb     $02,$08,$02,$08 ; 11
                fcb     $C9,$36,$C9,$36 ; 12
                fcb     $0F,$0F,$0F,$0F ; 13
                fcb     $00,$00,$00,$00 ; 14
                fcb     $00,$00,$00,$00 ; 15

;----------------------------------------------------------------------
; DM_FULL: A = the mode (0-3 PMODE; $10-$24 a GIME mode), B = the lines for
; a GIME mode (0 192, 1 200, 2 225; + $80: two screens, not yet): the whole
; screen in that mode, the GUI hidden. X = the mode's record (DMR_*: no
; addresses). Carry set: not here (X = the driver's error)
;----------------------------------------------------------------------
DMR_MODE        equ     0
DMR_WIDTH       equ     1               ; (2) dots
DMR_LINES       equ     3               ; (2)
DMR_COLS        equ     5               ; 2, 4 or 16
DMR_BPR         equ     6               ; (2) bytes a row
DMR_BYTES       equ     8               ; (2)
dm_full         pshs    cc,d,x,y,u
                tstb                    ; two screens: only in a GIME mode
                bpl     dmu_1           ;   (2026-12-30)
                cmpa    #$10
                lblo    dm_bad
dmu_1
                                        ; (2026-12-22: on a MOOH or Color
                                        ;   Computer 3 too, now that this is
                                        ;   the Display Manager's, in the
                                        ;   pool, not the paging window)
                sta     dm_rec+DMR_MODE,pcr
                tst     vidFull         ; the GUI's screen kept first (its
                bne     dmu_v           ;   whole screen: VidGUI puts it back
                pshs    a,b             ;   with RecoverRectangle; where it
                clr     <r2L            ;   goes is the save-under's choice)
                lda     scrHeight
                deca
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jsr     ImprintRectangle
                puls    a,b
dmu_v           inc     td_busy         ; (2026-12-26: not let go while
                jsr     VidFull         ;   Video and GIME Video are read in:
                dec     td_busy         ;   they were loaded over this code)
                bcc     dmu_ok
                lbra    dm_nox          ; (the error in X)
dmu_ok          leay    1,x             ; the driver's record, its addresses
                leax    dm_rec+DMR_WIDTH,pcr ; left behind
                ldb     #DMR_BYTES+2-1
dmu_gc          lda     ,y+
                sta     ,x+
                decb
                bne     dmu_gc
                clr     dm_gime,pcr     ; (0-3: the VDG's, no blocks)
                lda     dm_rec+DMR_MODE,pcr
                cmpa    #$10
                blo     dmu_s
                inc     dm_gime,pcr
dmu_s           ldd     dm_rec+DMR_BPR,pcr
                std     dm_bpr,pcr
                lda     dm_rec+DMR_LINES+1,pcr
                sta     dm_rows,pcr
                lda     dm_rec+DMR_COLS,pcr ; bits a dot: 2 -> 1, 4 -> 2, 16 -> 4
                ldb     #1
                cmpa    #2
                beq     dmu_b
                incb
                cmpa    #4
                beq     dmu_b
                ldb     #4
dmu_b           stb     dm_bpp,pcr
                clr     dm_inv,pcr      ; (the mode's own bytes)
                lda     #1
                sta     dm_fs,pcr
                leax    dm_rec,pcr
                stx     3,s             ; X = the record
                lbra    dm_ret
;----------------------------------------------------------------------
; DM_GUI: back to the GUI (the screen, the palette, the pointer and menus)
;----------------------------------------------------------------------
dm_guicall      pshs    cc,d,x,y,u
                tst     vidFull         ; (none on: nothing to do)
                lbeq    dm_ret
                jsr     VidGUI
                lbsr    dm_gui_set
                lbra    dm_ret

;----------------------------------------------------------------------
; DM_PALETTE: as VidPalette (A = 0-15 and B = an RGB code; A = $FF and X =
; 16 codes): a full-screen GIME mode's colours. Carry set: no palette here
;----------------------------------------------------------------------
dm_palette      tst     dm_gime,pcr
                beq     dmpa_no
                pshs    d,x,y,u         ; the driver's export 6 (md_go: its
                ldb     #6*2            ;   RTS returns to our caller)
                ldx     #vid_desc
                jmp     md_go
dmpa_no         orcc    #1
                rts
; dm_quick (2026-12-29): DM_BLIT by the driver's DvBlit, all rows in one call:
; Z set: done. Not for a mode or a clip box, an x between two bytes or left
; of the screen, or a buffer in the paging window (the driver has the screen
; there). r0-r5 are kept
dm_quick        ldb     4,s             ; (the return, cc, a, then B: the mode)
                bne     dmq_x
                ldd     <r5
                bne     dmq_x
                lda     #8              ; dots a byte
                ldb     dm_bpp,pcr
dmq_1           lsra
                lsrb
                bcc     dmq_1
                lsla
                deca
                bita    <r3+1
                bne     dmq_x
                tst     <r3
                bmi     dmq_x
                lda     <db_src
                cmpa    #WIN_ADDR/256+$20
                blo     dmq_x
                ldu     #r0+12
                ldy     ,--u
                ldx     ,--u
                ldd     ,--u
                pshs    d,x,y
                ldy     ,--u
                ldx     ,--u
                ldd     ,--u
                pshs    d,x,y
                ldd     <r3
                std     <r4
                clra
                ldb     <r2L
                std     <r5
                ldb     <r1H
                stb     <r3+1
                sta     <r3
                sta     <r1H
                ldb     <r1L
                lda     dm_bpp,pcr      ; the width in dots
                pshs    a
                lda     #8
dmq_3           lsr     ,s
                bcs     dmq_4
                lsra
                bra     dmq_3
dmq_4           leas    1,s
                mul
                std     <r2
                ldd     <db_src
                std     <r0
                clra
                bsr     dm_dblit
                ldu     #r0
                puls    d,x,y
                std     ,u++
                stx     ,u++
                sty     ,u++
                puls    d,x,y
                std     ,u++
                stx     ,u++
                sty     ,u++
                clra                    ; Z
                rts
dmq_x           lda     #1
                rts
dm_dblit        pshs    d,x,y,u
                ldb     #9*2
                ldx     #vid_desc
                jmp     md_go
; Y = 0: D = a byte's place in the GIME screen, X = how many wanted -> Y =
; the driver's buffer with them, X = how many it took; Y = 1: that piece
; back onto the screen (the driver's export 7, VidMap)
dm_vmap         pshs    d,x,y,u
                ldb     #7*2
                ldx     #vid_desc
                jmp     md_go

;----------------------------------------------------------------------
; DM_FLIP (2026-12-30): two screens (DM_FULL with B + $80): the one drawn on
; is shown from the next frame, and drawing goes to the other. Carry set, X =
; INV_PARAM: not on, or one screen only
;----------------------------------------------------------------------
dm_flip         pshs    d,x,y,u
                tst     dm_gime,pcr
                beq     dfl_no
                ldb     #12*2           ; the driver's DvFlip
                ldx     #vid_desc
                jmp     md_go
dfl_no          ldx     #INV_PARAM
                stx     2,s
                orcc    #1
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; DM_MODES: X = a buffer, D = its size -> the mode list in it (VidModes)
;----------------------------------------------------------------------
dm_modes        jmp     VidModes

;----------------------------------------------------------------------
; DM_VSYNC: wait for the next frame (DirectDraw's WaitForVerticalBlank):
; draw then, for movement without tearing
;----------------------------------------------------------------------
dm_vsync        pshs    cc,d,x,y,u
                andcc   #$EF            ; (the frame interrupt on)
                lda     <k_ticks+1
dmv_l           cmpa    <k_ticks+1
                beq     dmv_l
                lbra    dm_ret

                include "../drivers/rows.inc"
dm_bpr          fdb     0               ; the screen's shape (dm_gui_set)
dm_rows         fcb     0
dm_bpp          fcb     1
dm_inv          fcb     $FF
dm_gime         fcb     0               ; a GIME mode, in 8K blocks
dm_fs           fcb     0               ; a full-screen mode of a program's
dm_rec          zmb     10
ds_r2           fdb     0
RB_N            equ     32
rb_d            zmb     RB_N            ; a piece of a row: its dots
rb_m            zmb     RB_N            ;   and which are drawn
