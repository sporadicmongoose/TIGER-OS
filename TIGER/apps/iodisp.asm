; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; iodisp.asm - the Display manager's calls for programs (2026-12-19; in
; the Display Manager module since 2026-12-22, apps/tdraw.asm: IOCall 96-125,
; include/displib.inc).
; No program touches screen memory (the design document, "No direct screen
; access"): these draw a program's own pictures, read them back, scroll and
; fill, take the whole screen in a mode of the program's choosing and give
; it back, set its colours and wait for the frame (DirectX's DirectDraw is
; the model: surfaces in the program's memory, blits, exclusive full
; screen, palettes, the vertical blank; GEOS had none of these).
;
; The screen drawn on: the GUI's (256 x 192, 1 bit, at SCREEN; buffers in
; GEOS polarity, a set bit black, inverted on the way as the VDG shows 1
; as white), or the full-screen mode on (its own packing, 1, 2 or 4 bits a
; dot, bytes as the screen holds them). A GIME mode's screen is in 8K
; blocks: reached through the video driver's own VidMap (export 7; the
; Display manager is the system, the only one that may), a byte at a time
; for now. Every register is kept unless a call returns one; carry clear
; (set: the call cannot be done here).
;----------------------------------------------------------------------

; the screen's shape: the GUI's, or DM_FULL's mode
dm_gui_set      ldd     #SCR_BPR
                std     dm_bpr,pcr
                lda     #SCR_HEIGHT
                sta     dm_rows,pcr
                lda     #1
                sta     dm_bpp,pcr
                lda     #$FF            ; (GEOS polarity)
                sta     dm_inv,pcr
                clr     dm_gime,pcr
                rts

; the clip box from r5 (top, bottom, left byte column, right byte column;
; r5 = 0: the whole screen), kept within the screen
dm_clip         clr     dc_top,pcr
                lda     dm_rows,pcr
                deca
                sta     dc_bot,pcr
                clr     dc_lc,pcr
                lda     dm_bpr+1,pcr
                deca
                sta     dc_rc,pcr
                ldx     <r5
                beq     dcl_x
                lda     ,x              ; (only narrower than the screen)
                cmpa    dc_top,pcr
                bls     dcl_1
                sta     dc_top,pcr
dcl_1           lda     1,x
                cmpa    dc_bot,pcr
                bhs     dcl_2
                sta     dc_bot,pcr
dcl_2           lda     2,x
                cmpa    dc_lc,pcr
                bls     dcl_3
                sta     dc_lc,pcr
dcl_3           lda     3,x
                cmpa    dc_rc,pcr
                bhs     dcl_x
                sta     dc_rc,pcr
dcl_x           rts

; B = row, A = byte column -> X = its address now (a GIME screen's block
; mapped in by VidMap); Y kept. (Bytes a row are 160 at most: one byte.)
dm_addr         pshs    a,y
                lda     dm_bpr+1,pcr    ; row x bytes a row
                mul
                addb    ,s              ; + the column
                adca    #0
                tst     dm_gime,pcr
                bne     dad_g
                addd    #SCREEN
                tfr     d,x
                puls    a,y,pc
dad_g           lbsr    dm_vmap         ; Y = where it is
                tfr     y,x
                puls    a,y,pc

; x (r3, dots of the mode) -> db_c0 its byte column, db_sh the bits before
; it in that byte; carry set: past 255 byte columns, or left of 0 (db_hi $FF)
dm_xcol         ldd     <r3
                pshs    d
                lda     dm_bpp,pcr      ; dots a byte: 8, 4 or 2
                cmpa    #2
                beq     dx_2
                bhi     dx_4
                ldb     1,s             ; 1 bit: x & 7, x / 8
                andb    #7
                stb     db_sh,pcr
                puls    d
                asra
                rorb
                asra
                rorb
                asra
                rorb
                bra     dx_c
dx_2            ldb     1,s             ; 2 bits: (x & 3) x 2, x / 4
                andb    #3
                lslb
                stb     db_sh,pcr
                puls    d
                asra
                rorb
                asra
                rorb
                bra     dx_c
dx_4            ldb     1,s             ; 4 bits: (x & 1) x 4, x / 2
                andb    #1
                lslb
                lslb
                stb     db_sh,pcr
                puls    d
                asra
                rorb
dx_c            stb     db_c0,pcr
                sta     db_hi,pcr       ; (0, or $FF: left of the screen)
                ldb     db_sh,pcr       ; the shift as a multiplier: 2^(8-sh)
                lda     #1              ;   (db_shr: one MUL gives both halves)
                tstb
                beq     dx_m
                lda     #$80
dx_ml           decb
                beq     dx_m
                lsra
                bra     dx_ml
dx_m            sta     db_mul,pcr
                tst     db_hi,pcr
                beq     dx_ok
                orcc    #1
                rts
dx_ok           andcc   #$FE
                rts
; for DM_BLIT and DM_READ: as dm_xcol, but x may be left of the screen
; (db_hi = $FF, db_c0 the column - 256); carry set: right of it, or so far
; left that none of it shows
dm_sxcol        lbsr    dm_xcol
                bcc     dsx_x
                lda     db_hi,pcr
                inca
                beq     dsx_l
                orcc    #1
                rts
dsx_l           andcc   #$FE
dsx_x           rts

;----------------------------------------------------------------------
; DM_BLIT: X = the buffer, r1L = its width in bytes, r1H = its height,
; r3 = x (dots, signed: columns left of 0 are not drawn), r2L = y, B = the
; mode (0 copy, 1 set bits only, 2 through the mask at U; + $80: r2L is
; signed, -128..127, and rows above line 0 are not drawn), r5 = the clip box
; (0: the whole screen)
;----------------------------------------------------------------------
dm_blit         pshs    cc,d,x,y,u
                stx     db_src,pcr
                stu     db_msk,pcr
                stb     db_mode,pcr
                andb    #$7F
                stb     db_mode,pcr
                lbsr    dm_clip
                lbsr    dm_sxcol
                lbcs    dm_ret
                lda     <r2L
                sta     db_y,pcr
                lda     <r1H
                sta     db_n,pcr
                lbeq    dm_ret
                tst     2,s             ; (the saved B: the signed-y flag)
                bpl     dbl_row
                tst     <r2L
                bpl     dbl_row
                clr     db_y,pcr        ; y < 0: skip -y rows of the buffer
                lda     <r2L
                nega
                cmpa    <r1H
                lbhs    dm_ret          ; (none of it is on the screen)
                sta     db_t,pcr
                suba    db_n,pcr        ; the rows left: height - skipped
                nega
                sta     db_n,pcr
dbl_sk          ldd     db_src,pcr
                addb    <r1L
                adca    #0
                std     db_src,pcr
                ldd     db_msk,pcr
                addb    <r1L
                adca    #0
                std     db_msk,pcr
                dec     db_t,pcr
                bne     dbl_sk
dbl_row         lda     db_y,pcr        ; this row inside the box?
                cmpa    dc_top,pcr
                blo     dbl_nr
                cmpa    dc_bot,pcr
                bhi     dbl_nr
                lbsr    db_row
dbl_nr          ldd     db_src,pcr      ; the next row
                addb    <r1L
                adca    #0
                std     db_src,pcr
                ldd     db_msk,pcr
                addb    <r1L
                adca    #0
                std     db_msk,pcr
                inc     db_y,pcr
                beq     dm_ret          ; (past line 255)
                dec     db_n,pcr
                bne     dbl_row
dm_ret          puls    cc,d,x,y,u
                andcc   #$FE
                rts
dm_no           puls    cc,d,x,y,u      ; (not here: carry set)
                orcc    #1
                rts

; one row: each byte of the buffer, shifted into the two screen bytes it
; covers; M = the bits written, D = their values
db_row          clr     db_i,pcr
dbr_l           lda     db_i,pcr
                cmpa    <r1L
                lbhs    dbr_x
                ldx     db_src,pcr
                ldb     a,x             ; D
                stb     db_d,pcr
                lda     db_mode,pcr
                beq     dbr_m0
                deca
                beq     dbr_m1
                ldx     db_msk,pcr      ; 2: the mask's byte
                lda     db_i,pcr
                lda     a,x
                bra     dbr_m
dbr_m1          lda     db_d,pcr        ; 1: set bits only
                bra     dbr_m
dbr_m0          lda     #$FF            ; 0: all of it
dbr_m           sta     db_m,pcr
                lda     db_c0,pcr       ; its first screen byte
                adda    db_i,pcr
                bcc     dbr_nc
                tst     db_hi,pcr
                lbeq    dbr_x           ; (right of x's 255th byte)
                clr     db_neg,pcr      ; (left of 0 before: on the screen now)
                bra     dbr_cs
dbr_nc          clr     db_neg,pcr
                tst     db_hi,pcr
                beq     dbr_cs
                inc     db_neg,pcr      ; still left of the screen: only the
                cmpa    #$FF            ;   byte before column 0 reaches it
                lbne    dbr_n
dbr_cs          sta     db_c,pcr
                lda     db_m,pcr        ; M and D shifted right by db_sh:
                clrb                    ;   the first byte's part in A, the
                bsr     db_shr          ;   second's in B
                std     db_mm,pcr
                lda     db_d,pcr
                clrb
                bsr     db_shr
                std     db_dd,pcr
                lda     db_c,pcr        ; the first byte
                ldb     db_mm,pcr
                stb     db_wm,pcr
                ldb     db_dd,pcr
                tst     db_neg,pcr      ; (not left of the screen)
                bne     dbr_f
                bsr     db_put
dbr_f           tst     db_sh,pcr       ; the second, if shifted
                beq     dbr_n
                lda     db_c,pcr
                tst     db_neg,pcr
                beq     dbr_s1
                clra                    ; (the byte before 0: column 0)
                bra     dbr_s2
dbr_s1          inca
                beq     dbr_n
dbr_s2          ldb     db_mm+1,pcr
                stb     db_wm,pcr
                ldb     db_dd+1,pcr
                bsr     db_put
dbr_n           inc     db_i,pcr
                lbra    dbr_l
dbr_x           rts
; A:0 shifted right by db_sh -> D (the first byte's part in A, the
; second's in B): one MUL by 2^(8-sh) (db_mul), none when db_sh = 0
db_shr          tst     db_sh,pcr
                beq     dsh_x
                ldb     db_mul,pcr
                mul
dsh_x           rts
; A = byte column, B = the values, db_wm = the bits: written if inside the
; box (the GUI's screen inverted: a black bit is 0 there)
db_put          cmpa    dc_lc,pcr
                blo     dmp_x
                cmpa    dc_rc,pcr
                bhi     dmp_x
                pshs    b
                ldb     db_y,pcr
                lbsr    dm_addr
                puls    b
                eorb    dm_inv,pcr      ; the values as the screen holds them
                andb    db_wm,pcr
                stb     db_t,pcr
                lda     db_wm,pcr
                coma
                anda    ,x
                ora     db_t,pcr
                sta     ,x
                lbra    dm_dty
dmp_x           rts

; dm_dty: row db_y of the GUI's 1-bit screen written: to DvDirty, after
; the write (2026-12-20)
dm_dty          tst     dm_gime,pcr
                bne     ddt_x
                lda     db_y,pcr
                tfr     a,b
                jsr     g_dirty
ddt_x           rts

;----------------------------------------------------------------------
; DM_READ: X = the buffer, r1L = its width in bytes, r1H = its height,
; r3 = x (dots, signed), r2L = y, B bit 7 = r2L is signed (-128..127): that
; part of the screen copied into the buffer (outside the screen: 0, white
; on the GUI's)
;----------------------------------------------------------------------
dm_read         pshs    cc,d,x,y,u
                stx     db_src,pcr
                clr     db_up,pcr
                lbsr    dm_sxcol
                lbcs    dm_ret
                lda     <r2L
                sta     db_y,pcr
                lda     <r1H
                sta     db_n,pcr
                lbeq    dm_ret
                tst     2,s             ; (the saved B: the signed-y flag)
                bpl     drd_row
                tst     <r2L
                bpl     drd_row
                clr     db_y,pcr        ; y < 0: that many rows read as 0
                lda     <r2L
                nega
                cmpa    db_n,pcr
                blo     drd_u
                lda     db_n,pcr
drd_u           sta     db_up,pcr
drd_row         tst     db_up,pcr
                beq     drd_go
                dec     db_up,pcr       ; (above the screen: a row of 0)
                clr     db_i,pcr
                ldx     db_src,pcr
drd_z           lda     db_i,pcr
                cmpa    <r1L
                bhs     drd_nz
                clr     a,x
                inc     db_i,pcr
                bra     drd_z
drd_nz          ldd     db_src,pcr
                addb    <r1L
                adca    #0
                std     db_src,pcr
                dec     db_n,pcr
                bne     drd_row
                lbra    dm_ret
drd_go          clr     db_i,pcr
drd_l           lda     db_i,pcr
                cmpa    <r1L
                bhs     drd_nr
                bsr     dr_col          ; the two screen bytes
                bsr     dr_get
                pshs    a
                bsr     dr_col
                addd    #1
                bsr     dr_get
                tfr     a,b
                puls    a
                pshs    a               ; shifted left by db_sh
                lda     db_sh,pcr
                beq     drd_s
drd_sl          aslb
                rol     ,s
                deca
                bne     drd_sl
drd_s           puls    a
                ldx     db_src,pcr
                ldb     db_i,pcr
                sta     b,x
                inc     db_i,pcr
                bra     drd_l
drd_nr          ldd     db_src,pcr
                addb    <r1L
                adca    #0
                std     db_src,pcr
                inc     db_y,pcr
                dec     db_n,pcr
                lbne    drd_row
                lbra    dm_ret
; D = the screen column of buffer byte db_i (16 bits: negative left of 0)
dr_col          ldb     db_c0,pcr
                addb    db_i,pcr
                lda     db_hi,pcr
                adca    #0
                rts
; D = a byte column on row db_y -> A = its byte, the buffer's polarity
; (outside the screen: 0)
dr_get          tsta
                bne     drg_0
                cmpb    dm_bpr+1,pcr
                bhs     drg_0
                tfr     b,a
                ldb     db_y,pcr
                cmpb    dm_rows,pcr
                bhs     drg_0
                pshs    x
                lbsr    dm_addr
                lda     ,x
                eora    dm_inv,pcr
                puls    x,pc
drg_0           clra
                rts

;----------------------------------------------------------------------
; DM_SCROLL: r2L/r2H = the top and bottom lines, r3/r4 = the left and right
; dots (whole bytes), A = rows (+ up, - down): moved; the rows left filled
; with the current pattern (Rectangle) on the GUI's screen, with 0 (colour
; 0) in a full-screen mode
;----------------------------------------------------------------------
dm_scroll       pshs    cc,d,x,y,u
                sta     ds_n,pcr
                lbsr    dm_cols         ; the byte columns
                lbcs    dm_ret
                lda     <r2H            ; the height
                suba    <r2L
                inca
                sta     ds_h,pcr
                lda     ds_n,pcr        ; |n| at least the height: all filled
                bpl     dss_p
                nega
dss_p           sta     ds_a,pcr
                lbeq    dm_ret
                cmpa    ds_h,pcr
                lbhs    dss_f
                tst     ds_n,pcr
                bmi     dss_dn
                lda     <r2L            ; up: row y + n to row y
                sta     db_y,pcr
                ldb     ds_h,pcr
                subb    ds_a,pcr
                stb     db_n,pcr
dsu_l           ldb     db_y,pcr
                addb    ds_a,pcr
                lbsr    ds_row
                inc     db_y,pcr
                dec     db_n,pcr
                bne     dsu_l
                lda     <r2H            ; the rows left: the bottom n
                suba    ds_a,pcr
                inca
                ldb     <r2H
                bra     dss_fill
dss_dn          lda     <r2H            ; down: from the bottom up
                sta     db_y,pcr
                ldb     ds_h,pcr
                subb    ds_a,pcr
                stb     db_n,pcr
dsd_l           ldb     db_y,pcr
                subb    ds_a,pcr
                lbsr    ds_row
                dec     db_y,pcr
                dec     db_n,pcr
                bne     dsd_l
                lda     <r2L            ; the rows left: the top n
                ldb     <r2L
                addb    ds_a,pcr
                decb
                bra     dss_fill
dss_f           lda     <r2L            ; all of it
                ldb     <r2H
; A..B = the lines to fill
dss_fill        tst     dm_inv,pcr      ; a full-screen mode: 0 bytes
                beq     dss_z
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
dss_z           sta     db_y,pcr
                stb     db_n,pcr
                clr     db_t,pcr
                lbsr    dm_rows_fill
                lbra    dm_ret
; r3/r4 -> ds_c0, ds_w: the byte columns from r3's to r4's; carry set: off
dm_cols         lbsr    dm_xcol
                bcs     dco_x
                lda     db_c0,pcr
                sta     ds_c0,pcr
                ldd     <r3
                pshs    d
                ldd     <r4
                std     <r3
                lbsr    dm_xcol         ; (past the right: the last column)
                puls    d
                std     <r3
                lda     db_c0,pcr
                bcs     dco_r
                cmpa    dm_bpr+1,pcr
                blo     dco_w
dco_r           lda     dm_bpr+1,pcr
                deca
dco_w           suba    ds_c0,pcr
                bcs     dco_x           ; (right of left: none)
                inca
                sta     ds_w,pcr
                lda     ds_c0,pcr       ; (the left past the screen: none)
                cmpa    dm_bpr+1,pcr
                bhs     dco_n
                andcc   #$FE
dco_x           rts
dco_n           orcc    #1
                rts
; rows db_y .. db_n, columns ds_c0 + ds_w: each byte db_t (db_src: an 8-
; byte pattern, row & 7, when db_src is not 0)
dm_rows_fill    lda     db_y,pcr
                ldx     db_src,pcr
                beq     drf_c
                anda    #7
                lda     a,x
                sta     db_t,pcr
drf_c           clr     db_i,pcr
drf_b           lda     ds_c0,pcr
                adda    db_i,pcr
                ldb     db_y,pcr
                lbsr    dm_addr
                lda     db_t,pcr
                sta     ,x
                inc     db_i,pcr
                lda     db_i,pcr
                cmpa    ds_w,pcr
                blo     drf_b
                lbsr    dm_dty          ; (2026-12-20: DvDirty)
                lda     db_y,pcr
                inc     db_y,pcr
                cmpa    db_n,pcr
                blo     dm_rows_fill
                rts
; B = the row copied from, to row db_y: ds_w bytes from column ds_c0 (a
; byte at a time: on a GIME screen the two rows may be in other blocks)
ds_row          stb     ds_from,pcr
                clr     db_i,pcr
dsr_l           lda     ds_c0,pcr
                adda    db_i,pcr
                ldb     ds_from,pcr
                lbsr    dm_addr
                lda     ,x
                sta     db_t,pcr
                lda     ds_c0,pcr
                adda    db_i,pcr
                ldb     db_y,pcr
                lbsr    dm_addr
                lda     db_t,pcr
                sta     ,x
                inc     db_i,pcr
                lda     db_i,pcr
                cmpa    ds_w,pcr
                blo     dsr_l
                lbra    dm_dty          ; (2026-12-20: DvDirty)

;----------------------------------------------------------------------
; DM_FILL: r2L/r2H, r3/r4 = the rectangle (as Rectangle), X = 8 bytes: the
; program's own 8 x 8 pattern (aligned to the screen). In a full-screen
; mode: whole bytes, the pattern's byte for each row as the screen holds it
;----------------------------------------------------------------------
dm_fill         pshs    cc,d,x,y,u
                tst     dm_inv,pcr
                beq     dmf_f
                ldd     <curPattern     ; the GUI's: Rectangle, the pattern
                pshs    d               ;   in use for the moment
                stx     <curPattern
                jsr     Rectangle
                puls    d
                std     <curPattern
                lbra    dm_ret
dmf_f           stx     db_src,pcr      ; a full-screen mode: byte by byte
                lbsr    dm_cols
                lbcs    dm_ret
                lda     <r2L
                sta     db_y,pcr
                lda     <r2H
                sta     db_n,pcr
                lbsr    dm_rows_fill
                lbra    dm_ret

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
                tstb                    ; (two screens: not yet)
                lbmi    dm_no
                                        ; (2026-12-22: on a MOOH or Color
                                        ;   Computer 3 too, now that this is
                                        ;   the Display Manager's, in the
                                        ;   pool, not the paging window)
                sta     dm_rec+DMR_MODE,pcr
                tst     vidFull         ; the GUI's screen kept first (its
                bne     dmu_v           ;   whole screen: VidGUI puts it back
                pshs    a,b             ;   with RecoverRectangle; where it
                clr     <r2L            ;   goes is the save-under's choice)
                lda     #SCR_HEIGHT-1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_WIDTH-1
                std     <r4
                jsr     ImprintRectangle
                puls    a,b
dmu_v           inc     td_busy         ; (2026-12-26: not let go while
                jsr     VidFull         ;   Video and GIME Video are read in:
                dec     td_busy         ;   they were loaded over this code)
                bcc     dmu_ok
                stx     3,s             ; (the error in X)
                lbra    dm_no
dmu_ok          lda     dm_rec+DMR_MODE,pcr
                cmpa    #$10
                bhs     dmu_g
                ldb     #DM_PSZ         ; PMODE 0-3: from the table
                mul
                leay    dm_pm,pcr
                leay    d,y
                leax    dm_rec+DMR_WIDTH,pcr
                ldb     #DM_PSZ
dmu_c           lda     ,y+
                sta     ,x+
                decb
                bne     dmu_c
                clr     dm_gime,pcr
                bra     dmu_s
dmu_g           leay    1,x             ; a GIME mode: the driver's record,
                leax    dm_rec+DMR_WIDTH,pcr ; its addresses left behind
                ldb     #DMR_BYTES+2-1
dmu_gc          lda     ,y+
                sta     ,x+
                decb
                bne     dmu_gc
                lda     #1
                sta     dm_gime,pcr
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
                leax    dm_rec,pcr
                stx     3,s             ; X = the record
                lbra    dm_ret
; PMODE 0-3: width, lines, colours, bytes a row, size (the screen at
; SCREEN, the GUI's own memory)
DM_PSZ          equ     9
dm_pm           fdb     128,96
                fcb     2
                fdb     16,1536
                fdb     128,96
                fcb     4
                fdb     32,3072
                fdb     128,192
                fcb     2
                fdb     16,3072
                fdb     128,192
                fcb     4
                fdb     32,6144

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
; D = a byte's place in the GIME screen -> Y = where it is now, X = how
; many bytes from there are in the same 8K (the driver's export 7, VidMap)
dm_vmap         pshs    d,x,y,u
                ldb     #7*2
                ldx     #vid_desc
                jmp     md_go

;----------------------------------------------------------------------
; DM_FLIP: two screens (not yet: carry set)
;----------------------------------------------------------------------
dm_flip         orcc    #1
                rts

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

dm_bpr          fdb     SCR_BPR         ; the screen's shape (dm_gui_set)
dm_rows         fcb     SCR_HEIGHT
dm_bpp          fcb     1
dm_inv          fcb     $FF
dm_gime         fcb     0
dm_rec          zmb     DMR_BYTES+2
dc_top          fcb     0               ; the clip box
dc_bot          fcb     0
dc_lc           fcb     0
dc_rc           fcb     0
db_src          fdb     0               ; the buffer's row
db_msk          fdb     0               ; the mask's row
db_mode         fcb     0
db_sh           fcb     0               ; the bits before x in its byte
db_hi           fcb     0               ; $FF: x is left of the screen
db_mul          fcb     0               ; 2^(8-db_sh)
db_neg          fcb     0               ; this byte column is left of 0
db_up           fcb     0               ; DM_READ: rows above line 0 left
db_c0           fcb     0               ; x's byte column
db_c            fcb     0
db_y            fcb     0
db_n            fcb     0
db_i            fcb     0
db_d            fcb     0
db_m            fcb     0
db_mm           fdb     0
db_dd           fdb     0
db_wm           fcb     0
db_t            fcb     0
ds_n            fcb     0
ds_a            fcb     0
ds_w            fcb     0
ds_h            fcb     0
ds_c0           fcb     0
ds_from         fcb     0
ds_r2           fdb     0
