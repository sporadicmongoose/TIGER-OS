; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; draw3.asm - the Color Computer 3's own screen, 320 x 225 x 16: the part
; that draws (2026-12-28). "GIME Screen" (drivers/full3.asm) puts it on.
;
; The screen is 36000 bytes in five 8K blocks of VM's. Nothing is drawn in
; the 1-bit screen any more, so its 6K at $0400 holds this code; the last 2K
; of it ($1400) is where the Kernal shapes a character, a bit a dot, before
; it is put on the screen in colours (d_putc).
;
; It takes the drawing over by a JMP over the first bytes of each routine
; in d_hooks: the drawing entries of the jump table (docs/drivers.md, "The
; drawing entries"), and six places in the Kernal that aren't entries: the
; pointer, a point, the save-under area's copies and the dragged icon.
;
; A piece of a row (d_put) is drawn with its 8K block at $C000, over the
; Kernal there, IRQs held; then the Kernal is back and they are let in. The
; paging window at $2000 isn't touched: a program in far memory may draw
; what it holds there.
;
; What a menu, a dialog box or a window covers is kept in colours in the
; save-under area's blocks of extended RAM (sv_blk; 4 with 512K, 1 with
; 128K), one after another (d_stab); what doesn't fit is redrawn by its
; program (recoverVector), as on every machine.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "d3k.inc"
                include "draw3.inc"

DB_SEG          equ     $C000           ; where a block is seen
DB_TR           equ     MOOH_TR0+6
DB_OWN          equ     GIME_OWN+6
D_BPR           equ     160             ; bytes a row
D_H             equ     225
W6_SHAPE        equ     W6_PG-61        ; drivers/wide640.asm, from d_stab on
W6_ROW          equ     W6_SHAPE+3
W6_TEXT         equ     W6_SHAPE+6      ; d_text
W6_TOS          equ     W6_SHAPE+9     ; the row in d_line: colours to dots
W6_TOC          equ     W6_SHAPE+12    ;   and dots to colours
W6_CT2          equ     W6_SHAPE+15    ; d_ct for an odd row
D_INK           equ     $00             ; black, white: a byte of them
; PAIR (2026-12-30; drivers/draw4.asm): 640 x 225 x 4, two of its dots to one place of 320: the 16 colours' code,
; a half byte a place, its two dots' inks (0 black, 1 cyan, 2 orange, 3 white:
; the other way round is the opposite); a colour's by the row, from D3_TABS
D_W             equ     320
D_PAPER         equ     $FF
S_BYTES         equ     13
S_LOW           equ     1
; A = groups of 8 dots -> A = their bytes
GRPBY           macro
                lsla
                lsla
                endm
; D = a dot -> D = its byte in the row
DOTBY           macro
                lsra
                rorb
                endm
S_ROW           equ     128             ; the characters' rows in the old screen
S_ROWS          equ     64

DX_BASE         equ     $1E00           ; the second piece, to d_line

                org     D3_BASE
                jmp     d_on            ; D3_ON
                jmp     d_off           ; D3_OFF
                jmp     d_regs          ; D3_REGS: its registers and colours
d_b0            fcb     0               ; D3_B0: its first block
d_bs            fcb     0               ; D3_BS: the save-under's
d_sn            fcb     0               ; D3_SN: how many
d_stab          fdb     0               ; D3_STAB: -> 8 words in the part that
                                        ;   stays: where each entry starts
                jmp     d_grey          ; D3_GREY: for TigerDraw
                jmp     d_cput          ; D3_PUT, D3_GET, D3_COPY: for the
                jmp     d_cget          ;   Display Manager (include/draw3.inc)
                jmp     d_copy
                jmp     d_cfil          ; D3_FILL: a colour
                jmp     d_text          ; D3_TEXT: the text's
                jmp     d_or4           ; D3_OR: a tint
                jmp     d_cg            ; D3_CGET, D3_CPUT: dots in their
                jmp     d_cp            ;   colours, from any dot on

;----------------------------------------------------------------------
; d_bw: bitmaps, the dragged icon: black and white. d_text (D3_TEXT): A = the
; text's colour, B = what is behind it (bit 7: nothing), for PutChar
d_bw            ldx     #d_tab
                ldd     #0
dbw_1           stx     d_tp
                std     d_iw
                rts
                ifdef   PAIR
d_text          ldx     d_stab
                jmp     W6_TEXT,x
                else
d_text          clr     d_tr
                tstb
                bpl     dtx_1
                inc     d_tr
dtx_1           pshs    b
                ldb     #$11
                mul
                stb     d_ic
                stb     d_ic+1
                puls    a
                anda    #15
                ldb     #$11
                mul
                stb     d_t
                ldx     #d_tab
                ldy     #d_ct
dtx_2           ldb     ,x              ; (its 1 dots the paper, 0 the ink)
                andb    d_t
                lda     ,x+
                coma
                anda    d_ic
                pshs    a
                orb     ,s+
                stb     ,y+
                cmpx    #d_tab+32
                blo     dtx_2
                rts
                endc

;----------------------------------------------------------------------
; Before and after a routine draws on rows d_y..d_y1, dots d_l..d_r: the
; pointer held still, and off the screen if it is in there; the protected
; box's edges (d_ol, d_or) and where the rows under it are kept (d_uk).
; d_out: every register and CC kept
d_in            pshs    cc
                orcc    #CC_I
                lda     <m_hold
                sta     d_hs
                ldd     #0              ; (d_rest: the same source each row)
                std     d_st
                sta     d_fp
                clr     d_ny
                lda     #1
                sta     <m_hold
                tst     <m_drawn
                beq     din_n
                lda     <m_top
                cmpa    d_y1
                bhi     din_n
                adda    <m_rows
                deca
                cmpa    d_y
                blo     din_n
                ldd     p_x
                cmpd    d_r
                bgt     din_n
                addd    #15
                cmpd    d_l
                blt     din_n
                jsr     p_rest
                clr     <m_drawn
                                        ; (the Kernal's m_irq draws it again at
                                        ;   the next frame, not each call here)
din_n           puls    cc
                lda     ov_on
                sta     d_ovon
                beq     din_x
                lda     ov_c0           ; the box's first dot
                ldb     #8
                mul
                std     d_ol
                lda     ov_lm
din_1           tsta
                bmi     din_2
                beq     din_2
                inc     d_ol+1          ; (from a multiple of 8: no carry)
                lsla
                bra     din_1
din_2           lda     ov_c1           ; its last
                ldb     #8
                mul
                addb    #7
                std     d_or
                lda     ov_rm
                beq     din_u
din_3           lsra
                bcs     din_u
                dec     d_or+1
                bra     din_3
din_u           clr     d_uk            ; what lies under it: the top entry
                tst     sv_drop
                bne     din_x
                jsr     sv_peek
                bcs     din_x
                bsr     d_ent
                bne     din_x
                inc     d_uk
din_x           rts

d_out           pshs    cc,a
                lda     d_hs
                sta     <m_hold
                puls    cc,a,pc

; d_ent: the entry in sv_f*: not equal if it isn't in extended RAM; else its
; place: d_ub start, d_ut top row, d_uw bytes a row, d_uc its first byte
d_ent           lda     sv_fk
                anda    #3
                cmpa    #1
                bne     den_x
                ldb     sv_fk
                lsrb
                lsrb
                andb    #7
                lslb
                ldx     d_stab
                ldd     b,x
                std     d_ub
                lda     sv_ft
                sta     d_ut
                lda     sv_fw
                GRPBY
                sta     d_uw
                lda     sv_fc
                GRPBY
                sta     d_uc
                clra
den_x           rts

;----------------------------------------------------------------------
; d_row: row d_y, dots d_l..d_r, by the routine d_op: on the screen, but
; for the part the protected box covers, which goes to what is kept
; under it (or nowhere)
; (2026-12-28) The row under the last one of the same dots: its place is
; 160 bytes on (d_ny), with nothing else to work out
d_row           tst     d_ovon
                bne     dro_ov
                lda     d_y
                coma
                cmpa    d_ny
                lbne    dro_w
                deca
                sta     d_ny
                ldd     d_rp
                addd    #D_BPR
                cmpd    #$2000
                blo     dro_n
                subd    #$2000
                inc     d_rb
dro_n           std     d_rp
                tfr     d,x
                addb    d_rl
                adca    #0
                ldb     d_rb
                stb     d_mb
                cmpa    #$20
                bhs     dro_c
                ldu     d_op2
                lbra    d_gou
dro_c           stx     d_t2            ; (across a block's end)
                lbsr     sg_lb
                stb     d_t
                lbra    dpu_2
dro_ov          clr     d_ny
                lda     d_y
                cmpa    ov_top
                blo     dro_w
                cmpa    ov_bot
                bhi     dro_w
                ldd     d_r
                cmpd    d_ol
                blt     dro_w
                ldd     d_l
                cmpd    d_or
                bgt     dro_w
                cmpd    d_ol            ; left of it
                bge     dro_1
                std     sg_l
                ldd     d_ol
                subd    #1
                std     sg_r
                bsr     d_scr
dro_1           ldd     d_r             ; right of it
                cmpd    d_or
                ble     dro_2
                std     sg_r
                ldd     d_or
                addd    #1
                std     sg_l
                bsr     d_scr
dro_2           tst     d_uk            ; under it
                beq     dro_x
                ldd     d_l
                cmpd    d_ol
                bge     dro_3
                ldd     d_ol
dro_3           std     sg_l
                ldd     d_r
                cmpd    d_or
                ble     dro_4
                ldd     d_or
dro_4           std     sg_r
                bra     d_und
dro_x           rts
dro_w           lda     d_y
                coma
                deca
                sta     d_ny
                ldd     d_l
                std     sg_l
                ldd     d_r
                std     sg_r
; d_scr: dots sg_l..sg_r of row d_y on the screen
d_scr           lda     d_b0
                sta     d_bb
                lda     d_y
                ldb     #D_BPR
                mul
                std     d_t
                ldd     sg_l
                DOTBY
                addd    d_t
                bra     d_put
; d_und: the same dots of row d_y in the entry d_ent found
d_und           clr     d_ny
                lda     d_bs
                sta     d_bb
                lda     d_y
                suba    d_ut
                ldb     d_uw
                mul
                addd    d_ub
                std     d_t
                ldd     sg_l
                DOTBY
                subb    d_uc
                clra
                addd    d_t
; d_put: D = the byte that holds dot sg_l, from block d_bb on: d_op for
; sg_l..sg_r, X = that byte; in two goes across a block's end (always at a
; multiple of 8 dots)
d_put           pshs    a
                lsra
                lsra
                lsra
                lsra
                lsra
                adda    d_bb
                sta     d_mb
                sta     d_rb
                puls    a
                anda    #$1F
                tfr     d,x             ; its place in the block
                ldd     sg_l
                DOTBY
                stb     d_t
                ldd     sg_r
                DOTBY
                subb    d_t             ; the bytes, less one
                stb     d_rl
                stx     d_rp
                stx     d_t2
                ldu     d_op
                stu     d_op2
                abx
                cmpx    #$2000
                bhs     dpu_2
                ldx     d_t2
; d_go: X = the place in block d_mb
d_go            ldu     d_op
d_gou           leax    DB_SEG,x
                pshs    cc
                orcc    #CC_I
                lda     d_mb
                sta     >DB_TR
                jsr     ,u
                lda     #DB_OWN
                sta     >DB_TR
                puls    cc,pc
dpu_2           clr     d_ny
                ldd     sg_r
                pshs    d
                ldd     sg_l
                pshs    d
                ldd     #$2000          ; the bytes up to the block's end
                subd    d_t2
                addb    d_t
                clra                    ; (the byte across: 0-159)
                lslb
                rola                    ; the first dot past it
                pshs    d
                subd    #1
                std     sg_r
                ldx     d_t2
                bsr     d_go
                puls    d
                std     sg_l
                ldd     2,s
                std     sg_r
                inc     d_mb
                ldx     #0
                bsr     d_go
                puls    d
                std     sg_l
                leas    2,s
                rts

; d_rest: after a d_row: more rows of the same (d_st on in the source each),
; the block mapped once for 8 at most; d_y = the last one drawn
d_rest          tst     d_ovon
                bne     drs_x
                lda     d_ny
                beq     drs_x           ; (its place isn't known)
                pshs    cc
                orcc    #CC_I
                lda     d_rb
                sta     >DB_TR
                lda     #8
                sta     d_rn
drs_l           lda     d_y
                cmpa    d_y1
                bhs     drs_e
                ldd     d_rp
                addd    #D_BPR
                tfr     d,x
                addb    d_rl
                adca    #0
                cmpa    #$20
                bhs     drs_e           ; (not wholly in this block)
                stx     d_rp
                leax    DB_SEG,x
                ldd     d_src
                addd    d_st
                std     d_src
                inc     d_y
                jsr     [d_op2]
                dec     d_rn
                bne     drs_l
drs_e           lda     #DB_OWN
                sta     >DB_TR
                lda     d_y
                coma
                deca
                sta     d_ny
                puls    cc
drs_x           rts

;----------------------------------------------------------------------
; The routines d_op: X = the byte that holds dot sg_l, on to dot sg_r. The
; high nibble is the left dot. A, B, X, Y, U may change.
; op_n: B = the whole bytes from X once a first half byte is done: the
; first byte's mask in A if it is half ($0F), else 0
; op_fill: d_pt, 4 bytes for dots 0-7 of each 8 (twice); d_fp set: from
; Rectangle's pattern for the row. op_fl2: the rows after the first
op_fill         lbsr    op_n
                stb     d_fn
                ldb     #0
                rolb
                stb     d_fl
                ldb     sg_l+1
                lsrb
                andb    #3
                ldy     #d_pt
                leay    b,y
                sty     d_fy
                ldd     #op_fl2
                std     d_op2
op_fl2          tst     d_fp
                beq     opf_0
                ifdef   PAIR
                bpl     opf_p
                jsr     op_rowc
                bra     opf_0
opf_p           equ     *
                endc
                stx     d_ue
                ldb     d_y
                andb    #7
                ldy     #d_pp
                lda     b,y
                coma
                jsr     d_pat
                ldx     d_ue
opf_0           ldy     d_fy
                ldb     d_fn
                tst     d_fl
                beq     opf_1
                lda     ,x              ; the first byte's right dot
                anda    #$F0
                sta     d_t
                lda     ,y+
                anda    #$0F
                ora     d_t
                sta     ,x+
opf_1           stb     d_t
                lsrb
                lsrb                    ; 4 bytes at a time, pushed from the
                beq     opf_3           ;   end down
                stb     d_q
                lda     #4
                mul
                leau    d,x
                stu     d_ue
                ldd     ,y
                ldx     2,y
                lsr     d_q
                bcc     opf_2
                pshu    d,x
opf_2           lsr     d_q
                bcc     opf_2a
                pshu    d,x
                pshu    d,x
opf_2a          tst     d_q
                beq     opf_2z
                sts     d_sp            ; 16 at a time, S one of the registers:
                sty     d_yy            ;   no interrupt may come (d_go puts
                orcc    #$50            ;   CC back)
                tfr     d,y
                tfr     x,s
opf_2b          pshu    d,x,y,s
                pshu    d,x,y,s
                dec     d_q
                bne     opf_2b
                lds     d_sp
                ldy     d_yy
opf_2z          ldx     d_ue
opf_3           ldb     d_t
                andb    #3
                beq     opf_5
opf_4           lda     ,y+
                sta     ,x+
                decb
                bne     opf_4
opf_5           tst     d_t3
                beq     opf_x
                lda     ,x              ; the last byte's left dot
                anda    #$0F
                sta     d_t
                lda     ,y
                anda    #$F0
                ora     d_t
                sta     ,x
opf_x           rts

; op_n: carry set if the first byte is only its right dot; B = the whole
; bytes after that; d_t3 = 1 if a left dot follows them. X, Y kept
op_n            clr     d_t3
                ldd     sg_r
                addd    #1
                lsra
                rorb                    ; (carry: sg_r is a left dot)
                rol     d_t3
                stb     d_t2
                ldd     sg_l
                addd    #1
                lsra
                rorb
                negb                    ; bytes: from (l+1)/2 to (r+1)/2
                addb    d_t2
                lda     sg_l+1
                lsra
                rts

; op_inv: every dot the other colour (0 and 15, 1 and 14...)
op_inv          bsr     op_n
                bcc     opi_1
                lda     ,x
                eora    #$0F
                sta     ,x+
opi_1           lsrb
                bcc     opi_2
                com     ,x+
opi_2           lsrb
                bcc     opi_3
                com     ,x+
                com     ,x+
opi_3           tstb
                beq     opi_4
                stb     d_t
opi_3a          ldd     ,x
                coma
                comb
                std     ,x++
                ldd     ,x
                coma
                comb
                std     ,x++
                dec     d_t
                bne     opi_3a
opi_4           tst     d_t3
                beq     opf_x
                lda     ,x
                eora    #$F0
                sta     ,x
                rts

; op_or: black made the colour in d_pt, white left (0 OR 7, 15 OR 7)
op_or           equ     *
                ifdef   PAIR
                jsr     op_rowc
                endc
                lbsr    op_n
                bcc     opr_1
                lda     #$0F
                bsr     opr_3
opr_1           tstb
                beq     opr_4
opr_2           lda     #$FF
                bsr     opr_3
                decb
                bne     opr_2
opr_4           tst     d_t3
                beq     opr_x
                lda     #$F0
opr_3           anda    d_pt
                ora     ,x
                sta     ,x+
opr_x           rts

; sg_lb, sg_rb: D = the byte of that dot
sg_rb           ldd     sg_r
                bra     sgb_1
sg_lb           ldd     sg_l
sgb_1           DOTBY
                rts
; op_out: the dots' bytes to d_line; op_in: from there, half bytes kept
op_ly           bsr     sg_lb
                ldy     #d_line
                clra
                leay    d,y
                rts
; cp_n: B bytes from U to Y, both moved on
cp_n            stb     d_q
                lsrb
                lsrb
                lsrb
                beq     cpn_2
                stb     d_t
cpn_1           pulu    d,x
                std     ,y
                stx     2,y
                pulu    d,x
                std     4,y
                stx     6,y
                leay    8,y
                dec     d_t
                bne     cpn_1
cpn_2           ldb     d_q
                andb    #7
                beq     cpn_x
cpn_3           lda     ,u+
                sta     ,y+
                decb
                bne     cpn_3
cpn_x           rts
op_out          bsr     op_ly
                tfr     x,u
                bsr     sg_rb
                pshs    b
                bsr     sg_lb
                negb
                addb    ,s+
                incb
                bra     cp_n
op_in           bsr     op_ly
op_in2          equ     *
                lbsr    op_n
                bcc     opn_1
                lda     ,x
                anda    #$F0
                sta     d_t
                lda     ,y+
                anda    #$0F
                ora     d_t
                sta     ,x+
opn_1           tfr     y,u
                tfr     x,y
                bsr     cp_n
                tst     d_t3
                beq     cpn_x
                lda     ,y
                anda    #$0F
                sta     d_t
                lda     ,u
                anda    #$F0
                ora     d_t
                sta     ,y
                rts

; op_blit: a bit a dot from d_src + (dot / 8), 1 = paper, to colours; with
; d_ink set only the ink. The first row works out what the ones under it use
; as it is (op_bl2)
op_blit         ldb     sg_l+1          ; X = the byte of the first dot: its
                andb    #2              ;   group of 4 starts there or one less
                lsrb
                negb
                stb     d_bx
                ldd     sg_l
                lsra
                rorb
                lsrb
                stb     d_g
                clra
                lsrb                    ; (carry: a right half of its byte)
                std     d_so
                sbca    #0
                sta     d_bh
                ldd     sg_r
                lsra
                rorb
                lsrb
                subb    d_g
                decb
                stb     d_gc            ; groups, less two
                ldb     sg_l+1
                andb    #3
                lslb
                ldu     #d_lms
                ldd     b,u
                std     d_ma
                ldb     sg_r+1
                andb    #3
                lslb
                leau    8,u
                ldd     b,u
                std     d_mz
                tst     d_gc
                bpl     opb_1
                anda    d_ma            ; (one group: both edges)
                andb    d_ma+1
                std     d_ma
opb_1           ldd     #op_bl2
                std     d_op2
op_bl2          ldd     d_src
                addd    d_so
                tfr     d,y
                ldu     d_tp
                ifdef   PAIR
                jsr     op_ctp
                endc
                lda     d_bh
                sta     d_hf
                ldb     d_bx
                leax    b,x
                ldd     d_ma
                bsr     bl_nm
                ldb     d_gc
                beq     bl_l
                bmi     bl_x
                stb     d_t
                tst     d_ink
                beq     bl_f
bl_k            ldd     #$FFFF          ; only the ink: every group by a mask
                bsr     bl_nm
                dec     d_t
                bne     bl_k
bl_l            ldd     d_mz            ; the last
; bl_nm: the next group, the dots D has set
bl_nm           std     d_m
                bsr     bl_n
                tst     d_ink
                bne     bl_i
                ldd     b,u
bl_m            eora    ,x
                eorb    1,x
                anda    d_m
                andb    d_m+1
                eora    ,x
                eorb    1,x
                std     ,x++
bl_x            rts
bl_i            ldu     #d_msk          ; (its paper out of the mask)
                ldd     b,u
                coma
                comb
                anda    d_m
                andb    d_m+1
                std     d_m
                ldd     d_iw
                bra     bl_m
; bl_n: B = the next half byte of the source, twice
bl_n            com     d_hf
                bpl     bl_n1
                ldb     ,y
                lsrb
                lsrb
                lsrb
                andb    #$1E
                rts
bl_n1           ldb     ,y+
                andb    #15
                lslb
                rts
; the groups between, whole
bl_f            tst     d_hf
                beq     bl_p
bl_s            bsr     bl_n            ; one, to a byte's start or at the end
                ldd     b,u
                std     ,x++
                dec     d_t
                beq     bl_l
bl_p            lsr     d_t             ; bytes: two groups each
                pshs    cc
                beq     bl_p2
bl_p1           ldb     ,y
                lsrb
                lsrb
                lsrb
                andb    #$1E
                ldd     b,u
                std     ,x++
                ldb     ,y+
                andb    #15
                lslb
                ldd     b,u
                std     ,x++
                dec     d_t
                bne     bl_p1
bl_p2           puls    cc
                bcc     bl_l
                inc     d_t
                bra     bl_s
d_lms           fdb     $FFFF,$0FFF,$00FF,$000F
d_rms           fdb     $F000,$FF00,$FFF0,$FFFF
; 4 dots, a bit each -> their two bytes: 0 the ink, 1 the paper
d_tab           fdb     $0000,$000F,$00F0,$00FF,$0F00,$0F0F,$0FF0,$0FFF
                fdb     $F000,$F00F,$F0F0,$F0FF,$FF00,$FF0F,$FFF0,$FFFF
d_msk           equ     d_tab           ; (and as masks: the same while the
                                        ;   ink is 0 and the paper 15)

; op_test: d_v's low bit = the dot sg_l is a dark one
op_test         lda     ,x
                ldb     sg_l+1
                lsrb
                lbcs    ogt_n
                lsra
                lsra
                lsra
                lsra
                lbra    ogt_n

;----------------------------------------------------------------------
; d_pat: A = 8 dots, 1 = paper -> d_pt (their 4 bytes, twice)
d_pat           pshs    a
                ldx     #d_tab
                tfr     a,b
                lsrb
                lsrb
                lsrb
                lsrb
                lslb
                ldd     b,x
                std     d_pt
                std     d_pt+4
                puls    b
                andb    #15
                lslb
                ldd     b,x
                std     d_pt+2
                std     d_pt+6
                rts

; d_box: r2-r4 -> d_y, d_y1, d_l, d_r, cut to the screen; carry set: nothing
d_box           ldd     <r2H
                bsr     d_rows
                bcs     dbx_no
d_cols          ldd     <r3             ; (r3, r4 only)
                bpl     dbx_2
                ldd     #0
dbx_2           std     d_l
                ldd     <r4
                bmi     dbx_no
                cmpd    #D_W-1
                ble     dbx_3
                ldd     #D_W-1
dbx_3           std     d_r
                cmpd    d_l
                blt     dbx_no
                andcc   #$FE
                rts
dbx_no          orcc    #$01
                rts
; A = the last row, B = the first; carry set: none on the screen
d_rows          stb     d_y
                cmpa    <scrYMax        ; (2026-12-30: 225 rows or 200)
                bls     dbx_1
                lda     <scrYMax
dbx_1           sta     d_y1
                cmpa    d_y
                rts

; Rectangle
d_rect          bsr     d_box
                bcs     dre_x
                pshs    u
                lbsr    d_in
                ldx     <curPattern     ; (a copy: a block may lie over it)
                ldu     #d_pp
dre_l           ldd     ,x++
                std     ,u++
                cmpu    #d_pp+8
                blo     dre_l
                inc     d_fp
                ldd     #op_fill
                std     d_op
                bra     dir_l
dre_o           lbsr    d_out
                puls    u
dre_x           rts

; InvertRectangle
d_irect         bsr     d_box
                bcs     dre_x
                pshs    u
                lbsr    d_in
                ldd     #op_inv
                std     d_op
dir_l           lbsr    d_row
                lbsr     d_rest
                lda     d_y
                inc     d_y
                cmpa    d_y1
                blo     dir_l
                bra     dre_o

; D3_GREY: r2-r4: what is black there made light grey, white left (an
; unavailable item: TigerDraw's TD_GREY, in dots on a screen without greys)
                ifdef   PAIR
d_grey          pshs    u               ; (dots: one in four let go)
                ifdef   PAIR
                ldd     #$3003
                else
                ldd     #$2002
                endc
                ldx     #op_or
                bra     dcf_1
d_or4           ldx     #op_or
                bra     dcf_0
d_cfil          ldx     #op_fill
                pshs    d
                ldd     <r2H            ; (r2H, r2L) one row, or one dot across:
                pshs    b               ;   a line: an ink, or every other dot
                cmpa    ,s+
                beq     dcf_l
                ldd     <r3
                cmpd    <r4
                beq     dcf_l
                puls    d
dcf_0           pshs    u
                ldu     #d_mix
                anda    #15
                leau    a,u
                lda     ,u
                ldb     SCR_BPR,u
                bra     dcf_1
dcf_l           puls    d
                pshs    u
                ldu     #d_sol
                anda    #15
                ldb     a,u
                bne     dcf_s           ; (an ink of its own)
                cmpa    #7
                blo     dcf_s
                cmpa    #8
                bhi     dcf_s
                ifdef   PAIR
                ldd     #$33CC
                else
                ldd     #$2288
                endc
                bra     dcf_1
dcf_s           tfr     b,a
dcf_1           std     d_cr
                stx     d_op
                lbsr    d_box
                bcs     dcf_x
                lbsr    d_in
                lda     #$80
                sta     d_fp
                bra     dir_l
dcf_x           puls    u,pc
                else
d_grey          lda     #7
d_or4           ldx     #op_or          ; (0 OR 7, 15 OR 7)
                bra     dcf_1
; D3_FILL: r2-r4 in colour A (0-15)
d_cfil          ldx     #op_fill
dcf_1           ldb     #$11
                mul
                pshs    b,x
                lbsr    d_box
                puls    b,x
                bcs     dre_x
                stx     d_op
                tfr     b,a
                ldx     #d_pt
dcf_2           std     ,x++
                cmpx    #d_pt+8
                blo     dcf_2
                pshs    u
                lbsr    d_in
                bra     dir_l

                endc
; HorizontalLine: A = the pattern; InvertLine: r3, r4, row r11L
d_hline         coma
                pshs    a
                bsr     d_line1
                puls    a
                lbcs    dre_x
                pshs    u
                lbsr     d_pat
                ldx     #op_fill
dhl_1           stx     d_op
                lbsr    d_in
                lbsr    d_row
                lbra    dre_o
d_iline         bsr     d_line1
                lbcs    dre_x
                pshs    u
                ldx     #op_inv
                bra     dhl_1
d_line1         lda     <r11L
                sta     d_y
                sta     d_y1
                cmpa    <scrYMax
                lbls     d_cols
                lbra     dbx_no

; VerticalLine: A = the pattern, r3L-r3H the rows, r4 the column
d_vline         sta     <g_pat
                ldd     <r3H
                lbsr    d_rows
                lbcs    dre_x
                ldd     <r4
                lbmi    dre_x
                cmpd    #D_W
                lbge    dre_x
                std     d_l
                std     d_r
                pshs    u
                lbsr    d_in
                ldd     #op_fill
                std     d_op
                ldb     d_y             ; the pattern turned so that this
                andb    #7              ;   row's bit is the first
                lda     <g_pat
                bra     dvl_3
dvl_2           lsla
                bcc     dvl_4
                inca
dvl_4           decb
dvl_3           tstb
                bne     dvl_2
                sta     <g_pat
                inca                    ; solid black: the same on every row
                bne     dvl_l
                ldx     #d_pt
                clrb
dvl_k           std     ,x++
                cmpx    #d_pt+8
                blo     dvl_k
                lbra    dir_l
dvl_l           lda     #D_PAPER
                lsl     <g_pat
                bcc     dvl_w
                inc     <g_pat
                lda     #D_INK
dvl_w           tfr     a,b
                std     d_pt
                std     d_pt+2
                std     d_pt+4
                lbsr    d_row
                lda     d_y
                inc     d_y
                cmpa    d_y1
                blo     dvl_l
                lbra    dre_o

; g_plot: the point g_x0, g_y0+1: black if g_col, else white (DrawPoint,
; DrawLine)
d_plot          pshs    u
                ldd     <g_x0
                bmi     dpl_x
                cmpd    #D_W
                bge     dpl_x
                std     d_l
                std     d_r
                lda     <g_y0+1
                cmpa    <scrYMax
                bhi     dpl_x
                sta     d_y
                sta     d_y1
                ldd     #D_PAPER*256+D_PAPER
                tst     <g_col
                beq     dpl_1
                ldd     #D_INK*256+D_INK
dpl_1           std     d_pt
                std     d_pt+2
                ldx     #op_fill
                lbra    dhl_1
dpl_x           puls    u,pc

; TestPoint: r3, row r11L -> carry set: black
d_test          ldd     <r3
                bmi     dte_w
                cmpd    #D_W
                bge     dte_w
                std     d_l
                std     d_r
                lda     <r11L
                cmpa    <scrYMax
                bhi     dte_w
                sta     d_y
                sta     d_y1
                bsr     dte_1
                lda     d_v
                lsra                    ; (a dark one: carry set)
                rts
dte_1           pshs    u
                clr     d_v             ; (covered, with nothing kept: white)
                ldx     #op_test
                lbra    dhl_1
dte_w           andcc   #$FE
                rts

; GetScanLine: a program may not write to this screen itself: a row that
; isn't shown
d_scanl         ldd     #SCREEN+(S_ROW+S_ROWS-1)*SCR_BPR
                std     <r5
                std     <r6
                rts

;----------------------------------------------------------------------
; PutChar: the Kernal draws the character, a bit a dot, at the top of the
; strip at $1400, with its styles; then it goes to the screen in colours
d_putc          ldx     textTo          ; (2026-12-29) not to the screen: the
                bne     dpc_old         ;   Kernal's own way
                cmpa    #32
                blo     dpc_old         ; (control codes: nothing drawn)
                sta     d_ch
                pshs    u
                jsr     GetRealSize     ; A = above the baseline, Y = width,
                sty     d_pw            ;   X = height
                beq     dpc_x
                sta     d_pb
                tfr     x,d
                stb     d_ph
                ldd     <r11            ; past the right margin: the fault
                addd    d_pw
                subd    #1
                cmpd    <rightMargin
                ble     dpc_1
                puls    u
                lda     d_ch
                ldx     StringFaultVec
                beq     dpc_n
                jmp     ,x
dpc_n           orcc    #$01
                rts
dpc_x           puls    u,pc
dpc_old         jmp     d_old           ; (its own JMP, as it was)
dpc_1           std     d_r
                lda     <currentMode
                ldb     d_ph
                bita    #SET_OUTLINE
                beq     dpc_2
                inc     d_pb            ; (a row above and one below)
dpc_2           cmpb    #S_ROWS-2
                bls     dpc_3
                ldb     #S_ROWS-2
                stb     d_ph
dpc_3           ldb     d_tr            ; (nothing behind it: only the ink)
                stb     d_ink
                bita    #SET_ITALIC     ; italic: only its ink, which leans
                beq     dpc_4           ;   over the next character
                inc     d_ink
                ldb     d_pb
                lsrb
                clra
                addd    d_r
                std     d_r
dpc_4           ldd     <r11
                std     d_l
                bmi     dpc_skip
                cmpd    #D_W
                bge     dpc_skip
                ldd     d_r
                cmpd    #D_W-1
                ble     dpc_5
                ldd     #D_W-1
                std     d_r
dpc_5           lda     <r1H
                suba    d_pb
                sta     d_y
                bcs     dpc_skip        ; (above the screen)
                adda    d_ph
                bcs     dpc_skip
                deca
                cmpa    <windowBottom
                bls     dpc_6
                lda     <windowBottom
dpc_6           cmpa    <scrYMax
                bls     dpc_7
                lda     <scrYMax
dpc_7           sta     d_y1
                lda     #S_ROW          ; the strip's row for d_y
                sta     d_sy
                lda     <windowTop
                suba    d_y
                bls     dpc_8
                adda    d_sy
                sta     d_sy
                lda     <windowTop
                sta     d_y
dpc_8           lda     d_y
                cmpa    d_y1
                bhi     dpc_skip
                clr     d_pn
                bra     dpc_9
dpc_skip        lda     #1              ; (not on the screen: only x moved)
                sta     d_pn
                clr     d_y
                clr     d_y1
dpc_9           lbsr    d_in
                bsr     d_shape
                tst     d_pn
                bne     dpc_o
                ldx     #d_ct
                ldd     d_ic
                lbsr    dbw_1
                ldd     #op_blit
                ifdef   PAIR
                tst     d_wd            ; (2026-12-30: the 640 screen's own letters)
                beq     dpc_w
                ldd     d_stab
                addd    #W6_ROW
dpc_w           equ     *
                endc
                std     d_op
                lda     d_sy            ; the strip's row, less the
                ldb     #SCR_BPR        ;   character's column
                mul
                addd    #SCREEN
                std     d_src
                ldd     d_l
                lsra
                rorb
                lsra
                rorb
                ifdef   PAIR
                tst     d_wd            ; (8 dots: 4 places)
                bne     dpc_w2
                endc
                lsra
                rorb
dpc_w2          std     d_t
                ldd     d_src
                subd    d_t
                std     d_src
                ldd     #SCR_BPR
                std     d_st
dpc_l           lbsr    d_row
                lbsr     d_rest
                ldd     d_src
                addd    #SCR_BPR
                std     d_src
                lda     d_y
                inc     d_y
                cmpa    d_y1
                blo     dpc_l
dpc_o           lbsr    d_out
                clr     d_ink
                lbsr    d_bw
                puls    u
                andcc   #$FE
                rts

; d_shape: the Kernal's PutChar at (r11 AND 7) in the strip; r11 moved on
d_shape         tst     d_ink           ; (only the ink: from white)
                beq     dsh_1
                ldx     #SCREEN+S_ROW*SCR_BPR
                ldd     #$FFFF
dsh_c           std     ,x
                std     2,x
                std     4,x
                std     6,x
                leax    SCR_BPR,x
                cmpx    #SCREEN+(S_ROW+S_ROWS)*SCR_BPR
                blo     dsh_c
dsh_1           equ     *
                ifdef   PAIR
                ldx     d_stab          ; (2026-12-30) the system font on 640 dots:
                jmp     W6_SHAPE,x      ;   drivers/wide640.asm
d_wd            fcb     0               ; the letter in the strip is 640 wide
                endc
dsh_n           ldd     <r11
                pshs    d
                clra
                andb    #7
                std     <r11
                pshs    d
                lda     <r1H
                ldb     <windowTop
                pshs    d
                lda     <windowBottom
                ldb     <m_drawn
                pshs    d
                lda     ov_on
                pshs    a
                clr     ov_on
                clr     <m_drawn        ; (held still by d_in)
                lda     #S_ROW
                sta     <windowTop
                lda     #S_ROW+S_ROWS-1
                sta     <windowBottom
                lda     #S_ROW
                adda    d_pb
                sta     <r1H
                lda     d_ch
                jsr     d_old
                puls    a
                sta     ov_on
                puls    d
                sta     <windowBottom
                stb     <m_drawn
                puls    d
                sta     <r1H
                stb     <windowTop
                ldd     <r11            ; how far it moved
                subd    ,s++
                addd    ,s++
                std     <r11
                rts

;----------------------------------------------------------------------
; BitmapUp, BitmapClip, BitOtherClip: a row at a time through d_line
d_bmoth         clr     <bm_other
                ldd     <r13
                beq     dbm_c
                inc     <bm_other
                bra     dbm_c
d_bmclip        clr     <bm_other
dbm_c           lbsr     dbm_set
                lbcs     dbm_x
dbc_t           ldd     <r12            ; rows skipped at the top
                beq     dbm_go
                subd    #1
                std     <r12
                lda     <r11L
                jsr     bm_skip_a
                lda     <r2L
                jsr     bm_skip_a
                lda     <r11H
                jsr     bm_skip_a
                bra     dbc_t
d_bmup          clr     <bm_other
                lbsr     dbm_set
                lbcs     dbm_x
                lda     #1
                sta     d_bup
dbm_go          pshs    u
dbm_r           tst     d_bup
                bne     dbm_1
                lda     <r11L
                jsr     bm_skip_a
dbm_1           lda     <r2L
                sta     <bm_w
                ldx     #d_line
dbm_b           pshs    x
                tst     <bm_other
                bne     dbm_f
                jsr     bm_next
dbm_g           puls    x
                coma
                cmpx    #d_line+D_W/8
                bhs     dbm_n
                sta     ,x+
dbm_n           dec     <bm_w
                bne     dbm_b
                tst     d_bup
                bne     dbm_2
                lda     <r11H
                jsr     bm_skip_a
dbm_2           lda     d_by            ; the row
                cmpa    <scrYMax
                bhi     dbm_e
                sta     d_y
                sta     d_y1
                lda     <r1L
                ldb     #8
                mul
                cmpd    #D_W
                bhs     dbm_e
                std     d_l
                lda     <r1L
                adda    <r2L
                bcs     dbm_w
                cmpa    #D_W/8
                bls     dbm_3
dbm_w           lda     #D_W/8
dbm_3           ldb     #8
                mul
                subd    #1
                std     d_r
                ldd     #d_line
                subb    <r1L
                sbca    #0
                std     d_src
                ldd     #op_blit
                std     d_op
                clr     d_ink
                lbsr    d_in
                lbsr    d_row
                lbsr    d_out
dbm_e           inc     d_by
                dec     <bm_h
                lbne     dbm_r
                puls    u
dbm_x           rts
dbm_f           pshs    y,u             ; the program's own bytes
                jsr     [r13]
                puls    y,u
                bra     dbm_g
; the start: carry set: no rows or no columns
dbm_set         ldx     <r0
                stx     <bm_ptr
                clr     <bm_left
                clr     <bm_reps
                clr     d_bup
                lda     <r1H
                sta     d_by
                lda     <r2L
                beq     dbs_no
                lda     <r2H
                sta     <bm_h
                beq     dbs_no
                andcc   #$FE
                rts
dbs_no          orcc    #$01
                rts

;----------------------------------------------------------------------
; sv_push: r2L-r2H, r3-r4 kept (kernal/saveunder.asm): A = the kind's bit 7
; (an Imprint). In extended RAM after the entries there, else lost
x_push          pshs    a,u
                tsta
                bpl     xpu_1
                jsr     sv_peek         ; an Imprint takes another's place
                bcs     xpu_1
                tst     sv_fk
                bpl     xpu_1
                jsr     sv_drop1
xpu_1           jsr     sv_size
                ldd     sv_sp
                addd    #5
                cmpd    #d_old          ; (its area's end here)
                bls     xpu_2
                inc     sv_drop
                puls    a,u,pc
xpu_2           ldb     #2              ; (lost)
                lda     sv_xon
                cmpa    #7
                bhs     xpu_tr
                lsla
                ldx     d_stab
                leax    a,x             ; where it starts, and ends
                ldd     sv_nb
                cmpd    #$3FFF
                bhi     xpu_l
                lslb
                rola
                lslb
                rola
                addd    ,x
                bcs     xpu_l
                pshs    d
                lda     d_sn            ; (its room: d_sn blocks)
                lsla
                lsla
                lsla
                lsla
                lsla
                clrb
                cmpd    ,s
                puls    d
                blo     xpu_l
                std     2,x
                ldd     ,x
                std     d_ub
                bsr     x_save
                ldb     sv_xon
                inc     sv_xon
                lslb
                lslb
                orb     #1
                bra     xpu_tr
xpu_l           ldb     #2
xpu_tr          lda     ,s              ; its trailer
                anda    #$80
                pshs    a
                orb     ,s+
                ldx     sv_sp
                lda     <r2L
                sta     ,x+
                lda     <r2H
                sta     ,x+
                lda     sv_nc
                sta     ,x+
                lda     sv_nw
                sta     ,x+
                stb     ,x+
                stx     sv_sp
                puls    a,u,pc
; its rows, whole bytes of 8 dots
x_save          lda     <r2L
                sta     d_ut
                sta     d_y
                lda     <r2H
                sta     d_y1
                lda     sv_nw
                GRPBY
                sta     d_uw
                lda     sv_nc
                GRPBY
                sta     d_uc
                lda     sv_nc
                ldb     #8
                mul
                std     d_l
                lda     sv_nw
                ldb     #8
                mul
                addd    d_l
                subd    #1
                std     d_r
                ldd     d_ub            ; (d_in may look the box's entry up)
                pshs    d
                lda     ov_on
                pshs    a
                clr     ov_on           ; (the box as it shows)
                lbsr    d_in
                puls    a
                sta     ov_on
                puls    d
                std     d_ub
xsv_l           ldd     #op_out
                std     d_op
                lbsr    dro_w
                ldd     #op_in
                std     d_op
                lbsr    d_und
                lda     d_y
                inc     d_y
                cmpa    d_y1
                blo     xsv_l
                lbra    d_out

; sv_rest: r2-r4 put back from the entry in sv_f*
x_rest          lda     sv_fk
                anda    #3
                cmpa    #1
                lbne    sv_lost
                lbsr    d_box
                bcs     xrs_x
                pshs    u
                lda     sv_fk           ; (d_in may look at the top entry)
                pshs    a
                ldd     sv_ft
                pshs    d
                ldd     sv_fc
                pshs    d
                lbsr    d_in
                puls    d
                std     sv_fc
                puls    d
                std     sv_ft
                puls    a
                sta     sv_fk
                clr     d_uk
                lbsr    d_ent
xrs_l           ldd     d_l
                std     sg_l
                ldd     d_r
                std     sg_r
                ldd     #op_out
                std     d_op
                lbsr    d_und
                ldd     #op_in
                std     d_op
                lbsr    d_row
                lda     d_y
                inc     d_y
                cmpa    d_y1
                blo     xrs_l
                lbra    dre_o
xrs_x           rts

;----------------------------------------------------------------------
; D3_PUT, D3_GET, D3_COPY (2026-12-28; include/draw3.inc): what the Display
; Manager draws with. A piece of a row in whole groups of 8 dots, a bit a dot
; (1 = black): no program and no library knows this screen's own bytes
d_cget          pshs    d,x,y,u
                ldx     #op_get
                bra     dcg_1
d_cput          pshs    d,x,y,u
                ldx     #op_mput
dcg_1           stx     d_op
                bsr     d_span
                ldb     1,s             ; (the buffers less the first group)
                negb
                sex
                leay    d,y
                sty     d_src
                leau    d,u
                stu     d_mk
                lbsr    d_in
                lbsr    d_row
dcg_o           lbsr    d_out
                puls    d,x,y,u,pc
d_copy          pshs    d,x,y,u
                bsr     d_span
                lda     5,s             ; (the pointer off both rows)
                cmpa    d_y
                bhs     dcy_1
                sta     d_y
                bra     dcy_2
dcy_1           sta     d_y1
dcy_2           lbsr    d_in
                lda     5,s
                ldx     #op_out
                bsr     dcy_3
                lda     ,s
                ldx     #op_in
                bsr     dcy_3
                bra     dcg_o
dcy_3           clr     d_ny
                sta     d_y
                stx     d_op
                lbra    d_row
; A = the row, B = the first group, the saved X = how many
d_span          sta     d_y
                sta     d_y1
                lda     #8
                mul
                std     d_l
                ldb     5,s
                lda     #8
                mul
                addd    d_l
                subd    #1
                std     d_r
                rts
; op_grp: X = the first group's bytes, d_g its number, d_gn how many less one
op_grp          ldb     sg_l+1
                andb    #7
                ldu     #d_edge
                lda     b,u
                sta     d_m
                lsrb
                negb
                leax    b,x
                ldd     sg_l
                bsr     ogr_8
                stb     d_g
                ldd     sg_r
                bsr     ogr_8
                subb    d_g
                stb     d_gn
                rts
ogr_8           lsra
                rorb
                lsrb
                lsrb
                rts
d_edge          fcb     $FF,$7F,$3F,$1F,$0F,$07,$03,$01
; op_msk: A = which of this group's dots are in the piece
op_msk          lda     d_m
                ldb     #$FF
                stb     d_m
                tst     d_gn
                bne     oms_x
                ldb     sg_r+1
                andb    #7
                ldu     #d_edge
                ldb     b,u
                lsrb
                comb
                pshs    b
                anda    ,s+
oms_x           ldb     d_g
                rts
; op_mput: the dots d_mk has set, from d_src
op_mput         bsr     op_grp
omp_l           bsr     op_msk
                ldu     d_mk
                anda    b,u
                ldu     d_src
                ldb     b,u
                comb
                pshs    d
                bsr     omp_n
                puls    d
                lsla
                lsla
                lsla
                lsla
                lslb
                lslb
                lslb
                lslb
                bsr     omp_n
                inc     d_g
                dec     d_gn
                bpl     omp_l
                rts
omp_n           ldu     #d_tab          ; 4 dots: A's high half which, B's what
                lsrb
                lsrb
                lsrb
                andb    #$1E
                pshs    b
                tfr     a,b
                lsrb
                lsrb
                lsrb
                andb    #$1E
                ldd     b,u
                std     d_v
                puls    b
                ldd     b,u
                eora    ,x
                eorb    1,x
                anda    d_v
                andb    d_v+1
                eora    ,x
                eorb    1,x
                std     ,x++
                rts
; ogt_n: A's low half: a dark one (0-6, 8)? 1 into d_v's low end, else 0
                ifdef   PAIR
ogt_n           anda    #$0F            ; (light: either of the two white)
                cmpa    #$0C
                bhs     ogn_1
                anda    #3
                cmpa    #3
                else
ogt_n           anda    #$0F
                cmpa    #7              ; (light grey: carry clear)
                beq     ogn_1
                cmpa    #9
                endc
ogn_1           rol     d_v
                rts
; op_get: the piece's dots to d_src, a bit each (1: a dark one)
op_get          lbsr    op_grp
ogt_l           ldb     #4
ogt_b           lda     ,x
                lsra
                lsra
                lsra
                lsra
                bsr     ogt_n
                lda     ,x+
                bsr     ogt_n
                decb
                bne     ogt_b
                lbsr    op_msk
                ldu     d_src
                leau    b,u
                coma                    ; (the others kept)
                pshs    a
                lda     ,u
                eora    d_v
                anda    ,s+
                eora    d_v
                sta     ,u
                inc     d_g
                dec     d_gn
                bpl     ogt_l
                rts

;----------------------------------------------------------------------
; The pointer (from the IRQ too: nothing here is used by the rest). m_draw:
; the Kernal's picture for the shift (8 x 10 rows: 16 dots of halo, 16 of
; arrow), in two halves of 8 dots, 4 bytes a row
p_draw          ldd     <mouseXPos
                subd    #1
                bpl     pdr_0
                ldd     #0
pdr_0           pshs    b
                andb    #$F8
                std     p_x
                puls    b
                andb    #7
                lda     #40
                mul
                addd    #m_image
                std     p_img
                ldb     <mouseYPos
                beq     pdr_1
                decb
pdr_1           stb     <m_top
                negb                    ; rows: 10, or to the screen's end
                addb    scrHeight
                cmpb    #10
                bls     pdr_2
                ldb     #10
pdr_2           stb     <m_rows
                ldu     #p_save
                ldy     p_img
                ldd     p_x
                lbsr    p_half
                clr     p_two
                ldd     p_x
                addd    #8
                cmpd    #D_W
                bhs     pdr_x
                inc     p_two
                ldu     #p_save+40
                ldy     p_img
                leay    1,y
                bsr     p_half
pdr_x           rts
; p_at: D = the first dot -> X = its byte on row m_top, block p_b mapped
p_at            DOTBY
                std     p_t
                lda     <m_top
                ldb     #D_BPR
                mul
                addd    p_t
p_map           pshs    a               ; D = the byte: X, and its block
                lsra
                lsra
                lsra
                lsra
                lsra
                adda    d_b0
                sta     p_b
                sta     >DB_TR
                puls    a
                anda    #$1F
                adda    #DB_SEG/256
                tfr     d,x
                rts
; p_down: X to the next row, the next block if need be
p_down          leax    D_BPR,x
                cmpx    #DB_SEG+$2000
                blo     pdn_x
                leax    -$2000,x
                inc     p_b
                lda     p_b
                sta     >DB_TR
pdn_x           rts
p_half          pshs    cc
                orcc    #CC_I
                bsr     p_at
                lda     <m_rows
                sta     p_n
pha_l           ldd     ,x              ; kept
                std     ,u
                ldd     2,x
                std     2,u
                leau    4,u
                pshs    u
                ldu     #d_tab
                ldb     ,y              ; the halo white, the arrow black
                lsrb
                lsrb
                lsrb
                lsrb
                lslb
                ldd     b,u
                ora     ,x
                orb     1,x
                std     p_t
                ldb     2,y
                lsrb
                lsrb
                lsrb
                lsrb
                lslb
                ldd     b,u
                coma
                comb
                anda    p_t
                andb    p_t+1
                std     ,x
                ldb     ,y
                andb    #15
                lslb
                ldd     b,u
                ora     2,x
                orb     3,x
                std     p_t
                ldb     2,y
                andb    #15
                lslb
                ldd     b,u
                coma
                comb
                anda    p_t
                andb    p_t+1
                std     2,x
                puls    u
                leay    4,y
                bsr     p_down
                dec     p_n
                bne     pha_l
                lda     #DB_OWN
                sta     >DB_TR
                puls    cc,pc
; m_restore: what it covered
p_rest          ldu     #p_save
                ldd     p_x
                bsr     p_back
                tst     p_two
                beq     pdn_x
                ldu     #p_save+40
                ldd     p_x
                addd    #8
p_back          pshs    cc
                orcc    #CC_I
                lbsr     p_at
                lda     <m_rows
                sta     p_n
pba_l           pulu    d,y
                std     ,x
                sty     2,x
                lbsr     p_down
                dec     p_n
                bne     pba_l
                lda     #DB_OWN
                sta     >DB_TR
                puls    cc,pc

;----------------------------------------------------------------------
; The dragged icon (sprite 1; kernal/mouse.asm calls these with the pointer
; off): 24 x 21 dots, black or left as it is; what it covers in s_save, 13
; bytes a row (from an even dot): right of the characters in their strip
s_draw          clr     s_rows
                ldd     spr_pos+3
                lbmi    sdr_x
                cmpd    #D_W
                lbhs    sdr_x
                std     s_x
                addd    #23
                cmpd    #D_W-1
                bls     sdr_1
                ldd     #D_W-1
sdr_1           std     s_xr
                lda     scrHeight
                suba    spr_pos+5
                lbls    sdr_x
                cmpa    #21
                bls     sdr_2
                lda     #21
sdr_2           sta     s_rows
                lda     spr_pos+5
                sta     s_y
                lbsr    s_set
                ldy     #spr_data
sdr_l           ldd     #op_out         ; kept
                std     d_op
                pshs    y,u
                lbsr    s_wide
                lbsr    dro_w
                puls    y,u
                lbsr    s_line
                ldb     #S_BYTES
sdr_k           lda     ,x+
                sta     ,u+
                decb
                bne     sdr_k
                leau    SCR_BPR-S_BYTES,u
                ldd     ,y++            ; its dots, shifted to dot AND 7, a
                std     s_m             ;   clear one for each black
                lda     ,y+
                clrb
                std     s_m+2
                ldb     s_x+1
                andb    #7
                beq     sdr_4
sdr_3           lsr     s_m
                ror     s_m+1
                ror     s_m+2
                ror     s_m+3
                decb
                bne     sdr_3
sdr_4           com     s_m
                com     s_m+1
                com     s_m+2
                com     s_m+3
                ldd     s_x
                std     d_l
                lsra
                rorb
                lsrb
                lsrb
                pshs    b
                ldd     #s_m
                subb    ,s+
                sbca    #0
                std     d_src
                ldd     s_xr
                std     d_r
                ldd     #op_blit
                std     d_op
                inc     d_ink
                pshs    y,u
                lbsr    dro_w
                puls    y,u
                clr     d_ink
                inc     d_y
                dec     s_n
                lbne    sdr_l
sdr_x           rts

;----------------------------------------------------------------------
                ifdef   PAIR            ; wide640.asm's: what has no room there
d_x2            fcb     $00,$03,$0C,$0F,$30,$33,$3C,$3F ; four dots as dots of two bits
                fcb     $C0,$C3,$CC,$CF,$F0,$F3,$FC,$FF
                endc
dr_main         equ     *
;----------------------------------------------------------------------
; What only putting the screen on and off needs (2026-12-28): it lies in the
; characters' strip, which writes over it. The part that stays (full3.asm)
; copies it here again before each use
                zmb     D3_TAIL-*
                fcb     D_H             ; D3_ROWS
                ifdef   PAIR
d4_src          equ     *
                include "inks4.inc"
; D3_TABS: inks4.inc's 48 bytes above, or a theme's put there: d_sol, d_mix, with inks 2 and 3
; changed over; then d_inv: dots to a colour, d_near's if its dots are these
; in this row, else one whose dots are
d_tabs          ldx     #d4_src
                ldu     #d_sol
                ldb     #3
                pshs    b
wtb_1           ldb     #16
wtb_2           lda     ,x+
                pshs    a
                lsra
                anda    #$55
                eora    ,s+
                sta     ,u+
                decb
                bne     wtb_2
                leau    16,u
                dec     ,s
                bne     wtb_1
                puls    b
                ldu     #d_mix
                bsr     wtb_3
                leau    32,u
; U = a row's d_mix: its d_inv, 64 on
wtb_3           ldx     #d_near
                leay    64,u
                ldb     #16
wtb_4           lda     ,x+
                sta     ,y+
                decb
                bne     wtb_4
                leay    -16,y
                ldb     #15
wtb_5           lda     b,u             ; colour B's dots
                pshs    a
                anda    #15
                leax    a,y
                lda     ,x              ; the colour they are now: these dots?
                lda     a,u
                cmpa    ,s+
                beq     wtb_6
                stb     ,x
wtb_6           decb
                bpl     wtb_5
                rts
d_near         fcb     0,1,4,8,1,3,5,11,4,5,6,12,8,11,12,15
                endc
; d_on: IRQs held, the pointer off: takes the drawing over
d_on            ldd     #D_W
                std     scrWidth
                subd    #1
                std     <scrXMax
                std     <rightMargin
                ldb     D3_ROWS
                stb     scrHeight
                decb
                stb     <scrYMax
                stb     <windowBottom
                ldy     #d_hooks
                ldu     #d_old
dho_l           ldx     ,y++
                beq     dho_x
                lda     ,x              ; (what was there)
                sta     ,u+
                ldd     1,x
                std     ,u++
                lda     #$7E
                sta     ,x
                ldd     ,y++
                std     1,x
                bra     dho_l
dho_x           ldx     #dx_src         ; the part that runs at $1E00
                ldu     #DX_BASE
dho_m           ldd     ,x++
                std     ,u++
                cmpu    #dx_end
                blo     dho_m
                ifdef   PAIR
                jsr     d_tabs
                endc
                ldd     #15             ; text black on white
                jsr     d_text
                jsr     d_bw
                bra     d_regs
                                        ; (the picture as it was left: 2026-12-28)

; d_off: everything as it was
d_off           ldy     #d_hooks
                ldu     #d_old
dhf_l           ldx     ,y
                beq     dhf_x
                leay    4,y
                lda     ,u+
                sta     ,x
                ldd     ,u++
                std     1,x
                bra     dhf_l
dhf_x           ldd     #SCR_BPR*8
                std     scrWidth
                subd    #1
                std     <scrXMax
                std     <rightMargin
                cmpd    <mouseXPos
                bhs     dhf_1
                std     <mouseXPos
dhf_1           ldb     #SCR_HEIGHT
                stb     scrHeight
                decb
                stb     <scrYMax
                stb     <windowBottom
                cmpb    <mouseYPos
                bhs     dhf_2
                stb     <mouseYPos
dhf_2           lda     gimeNat         ; the Color Computer 2 mode
                anda    #$7F
                sta     gimeNat
                eora    #GIME_INIT0
                sta     $FF90
                clr     $FF98
                clr     $FF99
                ldd     #$E000
                std     $FF9D
                rts

; d_regs: the GIME on this screen, its colours
d_regs          lda     gimeNat
                ora     #$80
                sta     gimeNat
                eora    #GIME_INIT0
                sta     $FF90
                lda     #$80            ; graphics (50 Hz where the ticks are)
                ldb     tickRate
                cmpb    #55
                bhs     drg_6
                ora     #$08
                ifdef   PAIR
drg_6           ldb     #$3D            ; two dots of 640 to one here
                else
drg_6           ldb     #$3E            ; 200 lines, 160 bytes, 16 colours
                endc
                pshs    a
                lda     D3_ROWS
                cmpa    #200
                puls    a
                beq     drg_7
                orb     #$40            ; 225 lines
drg_7           std     $FF98
                clr     $FF9A
                clr     $FF9C
                clr     $FF9F
                lda     d_b0
                lsla
                lsla
                clrb
                std     $FF9D
d_rts           rts

                ifdef   PAIR
D4_TAB          equ     D3_INKS
d_sol           equ     D4_TAB
d_mix           equ     D4_TAB+SCR_BPR  ; (an odd row's: SCR_BPR on)
d_inv           equ     D4_TAB+3*SCR_BPR ; dots to a colour, the same way
d_cr            equ     d_mz            ; (2) a colour's dots: an even row's, an odd's
                endc
d_hooks         fdb     PutChar,d_putc  ; (first: d_putc goes on to it, d_old)
                fdb     Rectangle,d_rect
                fdb     InvertRectangle,d_irect
                fdb     HorizontalLine,d_hline
                fdb     VerticalLine,d_vline
                fdb     InvertLine,d_iline
                fdb     BitmapUp,d_bmup
                fdb     BitmapClip,d_bmclip
                fdb     BitOtherClip,d_bmoth
                fdb     TestPoint,d_test
                fdb     GetScanLine,d_scanl
                fdb     g_plot,d_plot
                fdb     m_draw,p_draw
                fdb     m_restore,p_rest
                fdb     sv_push,x_push
                fdb     sv_rest,x_rest
                fdb     spr_draw,s_draw
                fdb     spr_restore,s_rest
                fdb     0

; (2026-12-29) A second piece that stays, at $1E00 between the variables:
; d_on puts it there
dx_src          equ     *
                org     DX_BASE
; D3_CGET, D3_CPUT (include/draw3.inc): dots of row A in their colours, half
; a byte each, the first in a high half whatever its place on the screen
d_cg            pshs    d,x,y,u
                bsr     dcr_set
                pshs    x
                ldx     #op_cg
                bsr     dcr_row
                ifdef   PAIR
                ldx     d_stab
                jsr     W6_TOC,x
                endc
                puls    u
                ldy     4,s
                ldb     1,s
                lsrb
                incb
                bsr     dcr_mv
dcr_x           puls    d,x,y,u,pc
d_cp            pshs    d,x,y,u
                bsr     dcr_set
                ldb     1,s
                lsrb
                incb
                ldu     4,s
                lda     d_l+1
                lsra
                bcc     dcp_1
                leau    -1,u            ; (half a byte on)
                incb
dcp_1           tfr     x,y
                bsr     dcr_mv
                ifdef   PAIR
                ldx     d_stab
                jsr     W6_TOS,x
                endc
                ldx     #op_in
                bsr     dcr_row
                bra     dcr_x
; the row and the dots from the registers saved; X = the first one's byte in
; d_line
dcr_set         sta     d_y
                sta     d_y1
                stx     d_l
                abx
                stx     d_r
                ldd     d_l
                lsra
                rorb
                ldx     #d_line
                abx
                rts
dcr_row         stx     d_op
                jsr     d_in
                jsr     d_row
                jmp     d_out
; B bytes from U to Y; from an odd dot, half a byte to the left
dcr_mv          lda     d_l+1
                lsra
                lbcc    cp_n
dcm_1           pshs    b
                ldd     ,u+
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                sta     ,y+
                puls    b
                decb
                bne     dcm_1
                rts
; op_in the other way round: the dots' halves to d_line, the others there kept
op_cg           lbsr    op_ly
                exg     x,y
                lbra    op_in2
s_rest          tst     s_rows
                beq     srs_x
                bsr     s_set
srs_l           bsr     s_wide
                bsr     s_line
                ldb     #S_BYTES
srs_k           lda     ,u+
                sta     ,x+
                decb
                bne     srs_k
                leau    SCR_BPR-S_BYTES,u
                ldd     #op_in
                std     d_op
                pshs    u
                lbsr    dro_w
                puls    u
                inc     d_y
                dec     s_n
                bne     srs_l
srs_x           rts
s_set           lda     s_rows
                sta     s_n
                lda     s_y
                sta     d_y
                ldu     #s_save
                rts
; whole bytes round it; X = the first in d_line
s_wide          ldd     s_x
                andb    #~S_LOW
                std     d_l
                ldd     s_xr
                orb     #S_LOW
                std     d_r
                rts
s_line          ldd     s_x
                DOTBY
                ldx     #d_line
                abx
                rts
                ifdef   PAIR
; the row's half of a colour (two inks to a place): d_pt. X kept
op_rowc         ldb     d_y
                andb    #1
                ldy     #d_cr
                lda     b,y
                tfr     a,b
                std     d_pt
                std     d_pt+2
                std     d_pt+4
                std     d_pt+6
                rts
; the text's table for this row in U, if U is one
op_ctp          cmpu    #d_ct
                bne     opt_p
                lda     d_y
                lsra
                bcc     opt_p
                ldu     d_stab
                leau    W6_CT2,u
opt_p           rts
                endc
                ifdef   PAIR            ; wide640.asm's
w6_p            fcb     0               ; the paper's dots, in this row
w6_z            fcb     0               ; the ink's let go
w6_t            fdb     0
                endc
dx_end          equ     *
                org     dx_src+(dx_end-DX_BASE)
dr_end          equ     *               ; (what is copied ends here)
d_old           equ     $1D00           ; what the hooks lie over, 3 bytes each
d_v0            equ     d_old+18*3
d_op            equ     d_v0            ; (2) the row's routine
d_y             equ     d_v0+2          ; rows
d_y1            equ     d_v0+3
d_l             equ     d_v0+4          ; dots
d_r             equ     d_v0+6
sg_l            equ     d_v0+8          ; a piece's
sg_r            equ     d_v0+10
d_bb            equ     d_v0+12
d_mb            equ     d_v0+13
d_t             equ     d_v0+14
d_t2            equ     d_v0+16
d_t3            equ     d_v0+18
d_g             equ     d_v0+19
d_gn            equ     d_v0+20
d_m             equ     d_v0+21
d_v             equ     d_v0+23
d_src           equ     d_v0+25
d_ink           equ     d_v0+27
d_tv            equ     d_v0+28
d_pt            equ     d_v0+29         ; (8)
d_hs            equ     d_v0+38
d_ovon          equ     d_v0+39
d_ol            equ     d_v0+40
d_or            equ     d_v0+42
d_uk            equ     d_v0+44
d_ub            equ     d_v0+45
d_ut            equ     d_v0+47
d_uw            equ     d_v0+48
d_uc            equ     d_v0+49
d_ch            equ     d_v0+50
d_pw            equ     d_v0+51
d_ph            equ     d_v0+53
d_pb            equ     d_v0+54
d_pn            equ     d_v0+55
d_sy            equ     d_v0+56
d_bup           equ     d_v0+57
d_by            equ     d_v0+58
p_x             equ     d_v0+59
p_img           equ     d_v0+61
p_t             equ     d_v0+63
p_b             equ     d_v0+65
p_n             equ     d_v0+66
p_two           equ     d_v0+67
p_save          equ     d_v0+68         ; (80)
d_gm            equ     p_save+80
; (in the save-under area, whose entries are only their 5-byte trailers here)
s_save          equ     SCREEN+(S_ROW+16)*SCR_BPR+16 ; (21 x 13, a row of the strip each)
d_line          equ     $1F20           ; (160 + 13)
s_x             equ     d_gm+2
s_xr            equ     d_gm+4
s_y             equ     d_gm+6
s_rows          equ     d_gm+7
s_n             equ     d_gm+8
s_m             equ     d_gm+9          ; (4)
d_tp            equ     d_gm+15         ; (2) op_blit's dots: d_tab, or d_ct for text
d_iw            equ     d_gm+17         ; (2) its ink
d_ic            equ     d_gm+19         ; (2) the text's
d_tr            equ     d_gm+21         ; nothing behind the text
d_ct            equ     $1FD0           ; (32) d_tab in the text's colours
d_pp            equ     d_gm+33         ; (8) Rectangle's pattern
d_fp            equ     d_gm+41         ;   in use
d_fn            equ     d_gm+42         ; op_fill: its whole bytes
d_fl            equ     d_gm+43         ;   a half byte before them
d_fy            equ     d_gm+44         ; (2) its first dots in d_pt
d_so            equ     $1FF0           ; (2) op_blit: the source's first byte
d_bx            equ     $1FF2           ;   0 or -1: where the first group is
d_bh            equ     $1FF3           ;   $FF: it starts in a right half
d_hf            equ     $1FF4
d_gc            equ     $1FF5           ;   groups, less two
d_q             equ     $1FF6           ; op_fill
d_ue            equ     $1FF7           ; (2)
d_sp            equ     $1FF9           ; (2)
d_yy            equ     $1FFB           ; (2)
d_st            equ     $1FFD           ; (2) d_rest
d_rn            equ     $1FFF
d_mk            equ     d_gm+13
d_ny            equ     d_gm+22         ; NOT the row d_row can step on to, or 0
d_rp            equ     d_gm+23         ; (2) the last row's place, its block,
d_rb            equ     d_gm+25         ;   its bytes less one
d_rl            equ     d_gm+26
d_op2           equ     d_gm+27         ; (2) d_op for the rows after the first
d_ma            equ     d_gm+29         ; (2) op_blit: the first group's dots,
d_mz            equ     d_gm+31         ; (2)   the last's
                ifgt    d_fy+2-DX_BASE
                error   "draw3: past what it keeps"
                endc
                ifgt    dx_end-d_line
                error   "draw3: the second piece is too long"
                endc
                ifgt    dr_end-D3_TAIL-$0300
                error   "draw3: past its copy's block"
                endc
                ifgt    dr_main-D3_TAIL
                error   "draw3: past the characters' strip"
                endc
