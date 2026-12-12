;----------------------------------------------------------------------
; graph.asm - GEOS drawing core, Level 1 (PMODE 4, 256x192, 1 bit/pixel)
;
; Calls take GEOS inputs (GEOS Programmer's Reference / geotech.txt) in
; the pseudo-registers. Pixel values are GEOS polarity everywhere (1 =
; black); the VDG shows 1 as buff (white), so bytes are inverted only as
; they are written to screen memory.
;
; Back screen (dispBufferOn bit 6, RecoverLine, the N-flag "copy" modes)
; is not implemented yet: everything draws to the front screen.
; Registers: A, B, X, Y may be changed; U and the pseudo-registers
; used as inputs are preserved.
;----------------------------------------------------------------------

; B = row -> X = address of column 0 on that row
g_row           lda     #SCR_BPR
                mul
                addd    <g_base
                tfr     d,x
                rts

; choose the screen(s) from dispBufferOn: bit 7 front, bit 6 back.
; Front (with or without back): draw on the front; with both, each row
; written is then copied to the back by m_re. Back only: draw on the back.
g_setbuf        pshs    d
                clr     <g_mir
                lda     <dispBufferOn
                bita    #$80
                beq     gsb_back
                anda    #$40
                sta     <g_mir
                ldd     #SCREEN
                std     <g_base
                puls    d,pc
gsb_back        ldd     #BACKBUF
                std     <g_base
                puls    d,pc

; GetScanLine: X = row -> r5 = r6 = address of the row (front screen)
; GetScanLine: X = row -> r5 = destination row, r6 = source row
; (both on: r5 front, r6 back; one on: both point at it)
k_GetScanLine   tfr     x,d
                lda     #SCR_BPR
                mul
                tfr     d,x
                lda     <dispBufferOn
                bita    #$80
                beq     gsl_b
                leau    SCREEN,x
                stu     <r5
                bita    #$40
                beq     gsl_f
                leau    BACKBUF,x
gsl_f           stu     <r6
                rts
gsl_b           leau    BACKBUF,x
                stu     <r5
                stu     <r6
                rts

; From r3 (left x), r4 (right x), r11L (row): X = first byte,
; g_cnt = bytes - 1, g_lm / g_rm = edge masks (combined in g_lm if one byte)
g_hsetup        ldb     <r11L
                bsr     g_row
                ldd     <r3
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     <g_tmp
                abx
                ldd     <r4
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                subb    <g_tmp
                stb     <g_cnt
                ldb     <r3L
                andb    #7
                leay    g_lmask,pcr
                lda     b,y
                sta     <g_lm
                ldb     <r4L
                andb    #7
                leay    g_rmask,pcr
                lda     b,y
                sta     <g_rm
                tst     <g_cnt
                bne     ghs_done
                anda    <g_lm
                sta     <g_lm
ghs_done        stx     <g_span         ; bytes this row (for the back screen)
                ldb     <g_cnt
                incb
                stb     <g_spn
                rts

;----------------------------------------------------------------------
; HorizontalLine: A = pattern byte, r3 = left, r4 = right, r11L = row
;----------------------------------------------------------------------
k_HorizontalLine
                ldb     <r11L
                lbsr    m_row
                coma                    ; to screen polarity
                sta     <g_pat
                bsr     g_hsetup
hl_fill         ldb     <g_cnt          ; (X = first byte, g_pat set)
                beq     hl_one
                lda     <g_lm           ; first byte
                bsr     g_merge
                ldb     <g_cnt
                decb
                beq     hl_right
                lda     <g_pat          ; middle bytes: 1, 2, then 4 at a time
                lsrb
                bcc     hl_e1
                sta     ,x+
hl_e1           lsrb
                pshs    b
                tfr     a,b
                bcc     hl_e2
                std     ,x++
hl_e2           tst     ,s
                beq     hl_e3
hl_mid          std     ,x++
                std     ,x++
                dec     ,s
                bne     hl_mid
hl_e3           leas    1,s
hl_right        lda     <g_rm
                bra     g_merge
hl_one          lda     <g_lm
; ,x+ = (,x AND NOT mask) OR (g_pat AND mask); A = mask
g_merge         sta     <g_tmp
                coma
                anda    ,x
                sta     <g_tmp+1
                lda     <g_pat
                anda    <g_tmp
                ora     <g_tmp+1
                sta     ,x+
                rts

;----------------------------------------------------------------------
; InvertLine: r3 = left, r4 = right, r11L = row
;----------------------------------------------------------------------
k_InvertLine    ldb     <r11L
                lbsr    m_row
                lbsr    g_hsetup
il_fill         ldb     <g_cnt          ; (X = first byte)
                beq     il_one
                lda     <g_lm
                eora    ,x
                sta     ,x+
                ldb     <g_cnt
                decb
                beq     il_right
il_mid          com     ,x+
                decb
                bne     il_mid
il_right        lda     <g_rm
                bra     il_last
il_one          lda     <g_lm
il_last         eora    ,x
                sta     ,x
                rts

;----------------------------------------------------------------------
; Rectangle: r2L = top, r2H = bottom, r3 = left, r4 = right; curPattern
; InvertRectangle: same box, inverted
;----------------------------------------------------------------------
k_Rectangle     leax    rc_dir,pcr
                stx     g_fd
                leax    rc_slow,pcr
                stx     g_fs
                lbra    g_rowdrv
rc_dir          bsr     rc_pat
                lbra    hl_fill
rc_slow         bsr     rc_pat
                coma                    ; (HorizontalLine takes GEOS polarity)
                lbra    k_HorizontalLine
rc_pat          ldb     <r11L           ; this row's pattern byte, screen
                andb    #7              ;   polarity, in A and g_pat
                ldy     <curPattern
                lda     b,y
                coma
                sta     <g_pat
                rts

k_InvertRectangle
                leax    il_fill,pcr
                stx     g_fd
                leax    k_InvertLine,pcr
                stx     g_fs
                lbra    g_rowdrv

;----------------------------------------------------------------------
; g_rowdrv: run a routine over rows r2L..r2H (columns r3..r4), in chunks
; of up to 16 rows. A chunk whose rows hold neither the pointer nor a
; protected box (or that is on the back screen only) is done directly,
; with IRQs held: g_fd per row, X = the row's first byte (span from
; g_hsetup), r11L = row; the bytes are then mirrored to the back screen
; if both screens are on. Other chunks go row by row through g_fs
; (r11L = row), which keeps the pointer's priority itself.
; g_rowdrv2: the same, with g_base/g_mir already chosen by the caller.
;----------------------------------------------------------------------
g_rowdrv        lbsr    g_setbuf
g_rowdrv2       pshs    u
                lda     <r2L
                sta     <r11L
grd_ch          lda     <r11L
                adda    #15
                bcs     grd_c1
                cmpa    <r2H
                bls     grd_c2
grd_c1          lda     <r2H
grd_c2          tfr     a,b
                lda     <r11L
                lbsr    g_dirchk
                beq     grd_slow
                lbsr    g_hsetup
grd_d           pshs    x
                jsr     [g_fd]
                puls    x
                tst     <g_mir
                beq     grd_dn
                pshs    x
                leau    BACKBUF-SCREEN,x
                ldb     <g_cnt
                incb
grd_m           lda     ,x+
                sta     ,u+
                decb
                bne     grd_m
                puls    x
grd_dn          leax    SCR_BPR,x
                lda     <r11L
                cmpa    <g_d1
                bhs     grd_ce
                inca
                sta     <r11L
                bra     grd_d
grd_ce          lbsr    g_dirend
grd_nx          lda     <r11L
                cmpa    <r2H
                bhs     grd_x
                inca
                sta     <r11L
                bra     grd_ch
grd_slow        jsr     [g_fs]
                lda     <r11L
                cmpa    <g_d1
                bhs     grd_nx
                inca
                sta     <r11L
                bra     grd_slow
grd_x           puls    u,pc

; g_dirchk: A = first row, B = last row. IRQs held; A = 1 (Z clear) if
; those rows hold neither the pointer nor a protected box (or drawing is
; on the back screen only). Else IRQs as before and A = 0 (Z set).
; g_dirend: let IRQs in again after a direct chunk.
g_dirchk        sta     <g_d0
                stb     <g_d1
                tfr     cc,a
                sta     g_dcc
                orcc    #CC_I
                ldx     <g_base
                cmpx    #SCREEN
                bne     gdc_ok
                tst     <m_drawn        ; the pointer's rows
                beq     gdc_2
                lda     <m_top
                tfr     a,b
                addb    <m_rows
                decb
                bsr     gdc_iv
                bcs     gdc_no
gdc_2           tst     ov_on           ; the protected box's rows
                beq     gdc_ok
                lda     ov_top
                ldb     ov_bot
                bsr     gdc_iv
                bcs     gdc_no
gdc_ok          lda     #1
                rts
; rows A..B against the chunk g_d0..g_d1: C set if the chunk starts inside
; them (row by row up to their end); else the chunk is cut before them
gdc_iv          cmpa    <g_d1
                bhi     gdi_out
                cmpb    <g_d0
                blo     gdi_out
                cmpa    <g_d0
                bls     gdi_in
                deca                    ; they start later: stop before
                sta     <g_d1
gdi_out         andcc   #~CC_C
                rts
gdi_in          cmpb    <g_d1
                bhs     gdi_c
                stb     <g_d1
gdi_c           orcc    #CC_C
                rts
gdc_no          lda     g_dcc
                tfr     a,cc
                clra
                rts
g_dirend        pshs    a
                lda     g_dcc
                tfr     a,cc
                puls    a,pc

g_fd            fdb     0               ; g_rowdrv: direct row routine
g_fs            fdb     0               ;   and the row-by-row one

;----------------------------------------------------------------------
; VerticalLine: A = pattern byte, r3L = top, r3H = bottom, r4 = x.
; Row y is black if bit (7 - (y AND 7)) of the pattern is set (as GEOS).
;----------------------------------------------------------------------
k_VerticalLine  sta     <g_pat          ; through the row driver: one byte
                ldd     <r2             ;   wide, rows r3L..r3H
                pshs    d
                ldd     <r3
                pshs    d
                lda     <r11L
                pshs    a
                lda     <r3L
                sta     <r2L
                lda     <r3H
                sta     <r2H
                ldd     <r4
                std     <r3
                leax    vl_op,pcr
                stx     g_fd
                leax    vl_slow,pcr
                stx     g_fs
                lbsr    g_rowdrv
                puls    a
                sta     <r11L
                puls    d
                std     <r3
                puls    d
                std     <r2
                rts
; one row: X = the byte, g_lm = the bit; black if the pattern says so
vl_op           ldb     <r11L
                andb    #7
                leay    g_bit,pcr
                lda     b,y
                anda    <g_pat
                bne     vl_black
                lda     <g_lm           ; white: set the VDG bit
                ora     ,x
                sta     ,x
                rts
vl_black        lda     <g_lm
                coma
                anda    ,x
                sta     ,x
                rts
vl_slow         lbsr    g_hsetup
                stx     <g_span
                lda     #1
                sta     <g_spn
                ldb     <r11L
                lbsr    m_rb
                bsr     vl_op
                lbra    m_re

;----------------------------------------------------------------------
; FrameRectangle: A = pattern byte; r2L/r2H = top/bottom, r3/r4 = left/right
;----------------------------------------------------------------------
k_FrameRectangle
                sta     <g_fpat
                lda     <r2L            ; top edge
                sta     <r11L
                lda     <g_fpat
                lbsr    k_HorizontalLine
                lda     <r2H            ; bottom edge
                sta     <r11L
                lda     <g_fpat
                lbsr    k_HorizontalLine
                ldd     <r3             ; save r3, r4
                pshs    d
                ldd     <r4
                pshs    d
                lda     <r2L            ; r3L = top, r3H = bottom
                sta     <r3L
                lda     <r2H
                sta     <r3H
                ldd     2,s             ; left edge at the old r3
                std     <r4
                lda     <g_fpat
                lbsr    k_VerticalLine
                ldd     ,s              ; right edge at the old r4
                std     <r4
                lda     <g_fpat
                lbsr    k_VerticalLine
                puls    d
                std     <r4
                puls    d
                std     <r3
                rts

;----------------------------------------------------------------------
; DrawPoint: r3 = x, r11L = row; C set = draw, C clear = erase.
; N set ("copy from the back screen") is ignored until the back screen exists.
;----------------------------------------------------------------------
k_DrawPoint     bmi     dp_done
                tfr     cc,a
                anda    #CC_C
                sta     <g_col
                ldd     <r3
                std     <g_x0
                ldb     <r11L
                stb     <g_y0+1
                bra     g_plot
dp_done         rts

; plot (g_x0, g_y0+1): black if g_col nonzero, else white
g_plot          ldb     <g_y0+1
                lbsr    m_row
                ldb     <g_y0+1
                lbsr    g_row
                ldd     <g_x0
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                abx
                stx     <g_span
                ldb     #1
                stb     <g_spn
                ldb     <g_x0+1
                andb    #7
                leay    g_bit,pcr
                lda     b,y
                tst     <g_col
                bne     gp_black
                ora     ,x
                sta     ,x
                rts
gp_black        coma
                anda    ,x
                sta     ,x
                rts

;----------------------------------------------------------------------
; DrawLine: r3 = x1, r11L = y1, r4 = x2, r11H = y2; C set draw / clear erase
; (Bresenham; N set "copy" ignored for now)
;----------------------------------------------------------------------
k_DrawLine      lbmi    dl_done
                tfr     cc,a
                anda    #CC_C
                sta     <g_col
                ldd     <r3
                std     <g_x0
                ldd     <r4
                std     <g_x1
                clra
                ldb     <r11L
                std     <g_y0
                ldb     <r11H
                std     <g_y1
                ldd     <g_x1           ; dx = |x1 - x0|, sx = sign
                subd    <g_x0
                bge     dl_xp
                coma
                comb
                addd    #1
                std     <g_dx
                ldd     #-1
                bra     dl_xs
dl_xp           std     <g_dx
                ldd     #1
dl_xs           std     <g_sx
                ldd     <g_y1           ; dy = -|y1 - y0|, sy = sign
                subd    <g_y0
                bge     dl_yp
                std     <g_dy
                ldd     #-1
                bra     dl_ys
dl_yp           coma
                comb
                addd    #1
                std     <g_dy
                ldd     #1
dl_ys           std     <g_sy
                ldd     <g_dx
                addd    <g_dy
                std     <g_err
dl_loop         lbsr    g_plot
                ldd     <g_x0
                cmpd    <g_x1
                bne     dl_step
                ldd     <g_y0
                cmpd    <g_y1
                beq     dl_done
dl_step         ldd     <g_err
                lslb
                rola
                std     <g_e2
                cmpd    <g_dy           ; e2 >= dy: step x
                blt     dl_noX
                ldd     <g_err
                addd    <g_dy
                std     <g_err
                ldd     <g_x0
                addd    <g_sx
                std     <g_x0
dl_noX          ldd     <g_e2           ; e2 <= dx: step y
                cmpd    <g_dx
                bgt     dl_loop
                ldd     <g_err
                addd    <g_dx
                std     <g_err
                ldd     <g_y0
                addd    <g_sy
                std     <g_y0
                bra     dl_loop
dl_done         rts

;----------------------------------------------------------------------
; SetPattern: A = pattern number (0-33)
;----------------------------------------------------------------------
k_SetPattern    ldb     #8
                mul
                leay    g_patterns,pcr
                leay    d,y
                sty     <curPattern
                rts

;----------------------------------------------------------------------
; BitmapUp: r0 = coded bitmap, r1L = column (bytes), r1H = top row,
; r2L = width in bytes, r2H = height in rows. Codes: 0-127 repeat the
; next byte; 128-219 that many minus 128 literal bytes; 220-255 a
; BIGCOUNT: next byte = passes, then (code - 220) stream bytes replayed.
;----------------------------------------------------------------------
k_BitmapUp      lbsr    g_setbuf        ; front/back per dispBufferOn
                ldx     <r0
                stx     <bm_ptr
                clr     <bm_left
                clr     <bm_reps
                lda     <r1H
                sta     <g_y
                lda     <r2H
                beq     bu_done
                sta     <bm_h
bu_row          ldb     <g_y
                lbsr    g_row
                ldb     <r1L
                abx
                stx     <g_span
                lda     <r2L
                sta     <g_spn
                ldb     <g_y
                lbsr    m_rb
                sta     <bm_w
bu_col          pshs    x
                bsr     bm_next
                puls    x
                coma                    ; to screen polarity
                sta     ,x+
                dec     <bm_w
                bne     bu_col
                lbsr    m_re
                inc     <g_y
                dec     <bm_h
                bne     bu_row
bu_done         rts

; A = next decoded byte (port of GEOS BitmapDecodeX)
bm_next         lda     <bm_left
                anda    #$7F
                beq     bm_code
                lda     <bm_left
                bpl     bm_rep
                dec     <bm_left        ; literal run
                bra     bm_byte
bm_rep          dec     <bm_left        ; repeat run
                lda     <bm_val
                rts
bm_code         bsr     bm_byte
                sta     <bm_left
                cmpa    #$DC
                blo     bm_c2
                suba    #$DC            ; BIGCOUNT
                sta     <bm_plen
                sta     <bm_pcnt
                bsr     bm_byte
                deca
                sta     <bm_reps
                ldx     <bm_ptr
                stx     <bm_save
                bra     bm_code
bm_c2           cmpa    #$80
                bhs     bm_next
                bsr     bm_byte
                sta     <bm_val
                bra     bm_next

; A = next raw byte from the stream, replaying a BIGCOUNT pattern as needed
bm_byte         ldx     <bm_ptr
                lda     ,x+
                stx     <bm_ptr
                tst     <bm_reps
                beq     bb_done
                dec     <bm_pcnt
                bne     bb_done
                ldx     <bm_save
                stx     <bm_ptr
                ldb     <bm_plen
                stb     <bm_pcnt
                dec     <bm_reps
bb_done         rts

;----------------------------------------------------------------------
; BitOtherClip ($C2C5): Coded bitmap with user byte-fetch vector [r13]
;----------------------------------------------------------------------
k_BitOtherClip  clr     <bm_other
                ldd     <r13
                beq     bc_start
                inc     <bm_other
                bra     bc_start

;----------------------------------------------------------------------
; BitmapClip ($C2AA): Coded bitmap with clipping window
;----------------------------------------------------------------------
k_BitmapClip    clr     <bm_other
bc_start        lbsr    g_setbuf
                ldx     <r0
                stx     <bm_ptr
                clr     <bm_left
                clr     <bm_reps
                lda     <r1H
                sta     <g_y
                lda     <r2H
                lbeq    bc_done
                sta     <bm_h

                ; Skip r12 scanlines from top
bc_sk_top       ldd     <r12
                beq     bc_row
                subd    #1
                std     <r12
                lda     <r11L
                bsr     bm_skip_a
                lda     <r2L
                bsr     bm_skip_a
                lda     <r11H
                bsr     bm_skip_a
                bra     bc_sk_top

bc_row          ldb     <g_y
                lbsr    g_row
                ldb     <r1L
                abx
                stx     <g_span
                lda     <r2L
                sta     <g_spn
                ldb     <g_y
                lbsr    m_rb
                sta     <bm_w

                ; Skip left r11L bytes
                lda     <r11L
                bsr     bm_skip_a

bc_draw_col     pshs    x
                bsr     bm_get_byte
                puls    x
                coma                    ; to screen polarity
                sta     ,x+
                dec     <bm_w
                bne     bc_draw_col

                ; Skip right r11H bytes
                lda     <r11H
                bsr     bm_skip_a

                lbsr    m_re
                inc     <g_y
                dec     <bm_h
                bne     bc_row
bc_done         rts

bm_skip_a       tsta
                beq     bms_done
                pshs    a
bms_lp          bsr     bm_get_byte
                dec     ,s
                bne     bms_lp
                puls    a
bms_done        rts

bm_get_byte     tst     <bm_other
                lbeq    bm_next
                ; Call user routine via r13
                pshs    y,u
                ldx     <r13
                jsr     ,x
                puls    y,u,pc

;----------------------------------------------------------------------
; Back screen: RecoverLine/RecoverRectangle copy back -> front,
; ImprintRectangle copies front -> back (r2L/r2H rows, r3/r4 columns,
; r11L row for RecoverLine). The pointer keeps priority throughout.
;----------------------------------------------------------------------
k_RecoverLine   ldd     #SCREEN         ; front, no mirroring
                std     <g_base
                clr     <g_mir
                lbsr    g_hsetup        ; (span first, then m_rb)
                ldb     <r11L
                lbsr    m_rb
                leau    BACKBUF-SCREEN,x
                bsr     g_copy          ; front <- back
                lbra    m_re

k_RecoverRectangle
                ldd     #SCREEN         ; front, no mirroring
                std     <g_base
                clr     <g_mir
                leax    rr_dir,pcr
                stx     g_fd
                leax    k_RecoverLine,pcr
                stx     g_fs
                lbra    g_rowdrv2
rr_dir          leau    BACKBUF-SCREEN,x
                bra     g_copy

k_ImprintRectangle
                ldd     #SCREEN
                std     <g_base
                clr     <g_mir
                leax    im_dir,pcr
                stx     g_fd
                leax    im_row,pcr
                stx     g_fs
                lbra    g_rowdrv2
im_dir          tfr     x,u             ; back <- front
                leax    BACKBUF-SCREEN,x
                bra     g_copy
im_row          lbsr    g_hsetup
                ldb     <r11L
                lbsr    m_rb            ; row without the pointer
                pshs    u
                tfr     x,u
                leax    BACKBUF-SCREEN,x
                bsr     g_copy
                puls    u
                lbra    m_re

; copy the masked span set up by g_hsetup from ,U to ,X
g_copy          ldb     <g_cnt
                beq     gc_one
                lda     <g_lm
                bsr     gc_merge
                ldb     <g_cnt
                decb
                beq     gc_right
                lsrb                    ; middle bytes: 1, 2, then 4 at a time
                bcc     gc_e1
                lda     ,u+
                sta     ,x+
gc_e1           lsrb
                bcc     gc_e2
                pshs    b
                ldd     ,u++
                std     ,x++
                puls    b
gc_e2           tstb
                beq     gc_right
                stb     <g_tmp
gc_mid          ldd     ,u++
                std     ,x++
                ldd     ,u++
                std     ,x++
                dec     <g_tmp
                bne     gc_mid
gc_right        lda     <g_rm
                bra     gc_merge
gc_one          lda     <g_lm
gc_merge        sta     <g_tmp          ; ,x = (,x AND NOT m) OR (,u AND m)
                coma
                anda    ,x
                sta     <g_tmp+1
                lda     ,u+
                anda    <g_tmp
                ora     <g_tmp+1
                sta     ,x+
                rts

;----------------------------------------------------------------------
; Tables
;----------------------------------------------------------------------
g_lmask         fcb     $FF,$7F,$3F,$1F,$0F,$07,$03,$01
g_rmask         fcb     $80,$C0,$E0,$F0,$F8,$FC,$FE,$FF
g_bit           fcb     $80,$40,$20,$10,$08,$04,$02,$01
                include "patterns.inc"
