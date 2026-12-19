; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; iodisp.asm - the Display manager's calls for programs (2026-12-19; part
; of the I/O Library module for now: IOCall $60 and up, include/displib.inc).
; No program touches screen memory (the design document, "No direct screen
; access"): these copy a program's own 1-bit pictures to the screen and
; back, scroll and fill. This is the Color Computer 2's screen (256 x 192,
; 1 bit, at SCREEN); on a GIME screen they will go to the video driver's
; primitives. Buffers are in GEOS polarity (a set bit is black); the screen
; holds the VDG's (inverted), so bytes are inverted on the way.
; Every register is kept; carry clear.
;----------------------------------------------------------------------

; the clip box from r5 (top, bottom, left byte column, right byte column;
; r5 = 0: the whole screen), kept within the screen
dm_clip         clr     dc_top,pcr
                lda     #SCR_HEIGHT-1
                sta     dc_bot,pcr
                clr     dc_lc,pcr
                lda     #SCR_BPR-1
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

; B = row, A = byte column -> X = its address on the screen
dm_addr         pshs    a
                lda     #SCR_BPR
                mul
                addd    #SCREEN
                addb    ,s+
                adca    #0
                tfr     d,x
                rts

;----------------------------------------------------------------------
; DM_BLIT: X = the buffer, r1L = its width in bytes, r1H = its height,
; r3 = x (dots), r2L = y, B = the mode (0 copy, 1 black where set, 2
; through the mask at U), r5 = the clip box (0: the whole screen)
;----------------------------------------------------------------------
dm_blit         pshs    cc,d,x,y,u
                stx     db_src,pcr
                stu     db_msk,pcr
                stb     db_mode,pcr
                lbsr    dm_clip
                tst     <r3             ; (right of the screen: nothing)
                lbne    dm_ret
                lda     <r3L
                anda    #7
                sta     db_sh,pcr
                lda     <r3L
                lsra
                lsra
                lsra
                sta     db_c0,pcr
                lda     <r2L
                sta     db_y,pcr
                lda     <r1H
                sta     db_n,pcr
                lbeq    dm_ret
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

; one row: each byte of the buffer, shifted into the two screen bytes it
; covers; M = the bits written, D = their values (GEOS polarity)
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
dbr_m1          lda     db_d,pcr        ; 1: black where set
                bra     dbr_m
dbr_m0          lda     #$FF            ; 0: all of it
dbr_m           sta     db_m,pcr
                lda     db_c0,pcr       ; its first screen byte
                adda    db_i,pcr
                bcs     dbr_x
                sta     db_c,pcr
                lda     db_m,pcr        ; M and D shifted right by x & 7:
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
                bsr     db_put
                tst     db_sh,pcr       ; the second, if shifted
                beq     dbr_n
                lda     db_c,pcr
                inca
                beq     dbr_n
                ldb     db_mm+1,pcr
                stb     db_wm,pcr
                ldb     db_dd+1,pcr
                bsr     db_put
dbr_n           inc     db_i,pcr
                lbra    dbr_l
dbr_x           rts
; D (A:B) shifted right by db_sh
db_shr          pshs    x
                ldx     #0
                pshs    d
                lda     db_sh,pcr
                beq     dsh_x
dsh_l           lsr     ,s
                ror     1,s
                deca
                bne     dsh_l
dsh_x           puls    d,x,pc
; A = byte column, B = the values, db_wm = the bits: written if inside the
; box (the screen keeps the VDG's polarity: a black bit is 0)
db_put          cmpa    dc_lc,pcr
                blo     dmp_x
                cmpa    dc_rc,pcr
                bhi     dmp_x
                pshs    b
                ldb     db_y,pcr
                lbsr    dm_addr
                puls    b
                comb                    ; the values as the screen holds them
                andb    db_wm,pcr
                stb     db_t,pcr
                lda     db_wm,pcr
                coma
                anda    ,x
                ora     db_t,pcr
                sta     ,x
dmp_x            rts

;----------------------------------------------------------------------
; DM_READ: X = the buffer, r1L = its width in bytes, r1H = its height,
; r3 = x (dots), r2L = y: that part of the screen copied into it (GEOS
; polarity; outside the screen: white)
;----------------------------------------------------------------------
dm_read         pshs    cc,d,x,y,u
                stx     db_src,pcr
                lda     <r3L
                anda    #7
                sta     db_sh,pcr
                lda     <r3L
                lsra
                lsra
                lsra
                sta     db_c0,pcr
                lda     <r2L
                sta     db_y,pcr
                lda     <r1H
                sta     db_n,pcr
                lbeq    dm_ret
drd_row         clr     db_i,pcr
drd_l           lda     db_i,pcr
                cmpa    <r1L
                bhs     drd_nr
                lda     db_c0,pcr
                adda    db_i,pcr
                bsr     dr_get          ; the two screen bytes
                pshs    a
                lda     db_c0,pcr
                adda    db_i,pcr
                inca
                bsr     dr_get
                tfr     a,b
                puls    a
                pshs    a               ; shifted left by x & 7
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
                bne     drd_row
                lbra    dm_ret
; A = byte column on row db_y -> A = its byte, GEOS polarity (outside: 0)
dr_get          cmpa    #SCR_BPR
                bhs     drg_0
                ldb     db_y,pcr
                cmpb    #SCR_HEIGHT
                bhs     drg_0
                pshs    x
                lbsr    dm_addr
                lda     ,x
                coma
                puls    x,pc
drg_0           clra
                rts

;----------------------------------------------------------------------
; DM_SCROLL: r2L/r2H = the top and bottom lines, r3/r4 = the left and right
; dots (whole bytes), A = rows (+ up, - down): moved; the rows left are
; filled with the current pattern (Rectangle)
;----------------------------------------------------------------------
dm_scroll       pshs    cc,d,x,y,u
                sta     ds_n,pcr
                lda     <r3L            ; the byte columns
                lsra
                lsra
                lsra
                sta     db_c0,pcr
                lda     <r4L
                lsra
                lsra
                lsra
                suba    db_c0,pcr
                inca
                sta     ds_w,pcr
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
                lda     <r2L            ; up: rows top+n .. bottom to top ..
                sta     db_y,pcr
                ldb     ds_h,pcr
                subb    ds_a,pcr
                stb     db_n,pcr
dsu_l           ldb     db_y,pcr        ; to
                lda     db_c0,pcr
                lbsr    dm_addr
                tfr     x,y
                ldb     db_y,pcr        ; from
                addb    ds_a,pcr
                lda     db_c0,pcr
                lbsr    dm_addr
                bsr     ds_copy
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
                lda     db_c0,pcr
                lbsr    dm_addr
                tfr     x,y
                ldb     db_y,pcr
                subb    ds_a,pcr
                lda     db_c0,pcr
                lbsr    dm_addr
                bsr     ds_copy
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
; A..B = the lines to fill with the current pattern
dss_fill        pshs    d               ; (r2 kept for the caller)
                ldd     <r2
                std     ds_r2,pcr
                puls    d
                sta     <r2L
                stb     <r2H
                jsr     Rectangle
                ldd     ds_r2,pcr
                std     <r2
                lbra    dm_ret
; ds_w bytes from X to Y
ds_copy         ldb     ds_w,pcr
dsc_l           lda     ,x+
                sta     ,y+
                decb
                bne     dsc_l
                rts

;----------------------------------------------------------------------
; DM_FILL: r2L/r2H, r3/r4 = the rectangle (as Rectangle), X = 8 bytes:
; the program's own 8 x 8 pattern
;----------------------------------------------------------------------
dm_fill         pshs    cc,d,x,y,u
                ldd     <curPattern     ; the pattern in use for the moment
                pshs    d
                stx     <curPattern
                jsr     Rectangle
                puls    d
                std     <curPattern
                lbra    dm_ret

dc_top          fcb     0               ; the clip box
dc_bot          fcb     0
dc_lc           fcb     0
dc_rc           fcb     0
db_src          fdb     0               ; the buffer's row
db_msk          fdb     0               ; the mask's row
db_mode         fcb     0
db_sh           fcb     0               ; x & 7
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
ds_r2           fdb     0
