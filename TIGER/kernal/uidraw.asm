;----------------------------------------------------------------------
; uidraw.asm - TIGER's UI (0.525; docs/ui-design.md): the shapes every
; box is drawn with.
;
; RoundBox (TIGER): r2L/r2H rows, r3/r4 columns: a white box with a black
; frame and 3-pixel rounded corners; A bit 0 set: a 1-pixel shadow of the
; same shape, right and below. Outside the curves nothing is drawn, so
; what lies under shows. r2-r4 and the pattern are kept. The shape is a
; table of rectangles (tools/mkroundbox.py).
;----------------------------------------------------------------------
k_RoundBox      pshs    a
                ldd     <r3
                std     rb_l
                ldd     <r4
                std     rb_r
                ldd     <r2             ; (r2H, r2L)
                std     rb_b
                ldd     <curPattern
                pshs    d
                clra                    ; inside: white
                jsr     k_SetPattern
                leax    rb_fill,pcr
                ldb     #1
                bsr     rb_run
                lda     #1              ; the frame and the shadow: black
                jsr     k_SetPattern
                leax    rb_frame,pcr
                ldb     #RB_NFRAME
                bsr     rb_run
                lda     2,s
                bita    #1
                beq     rb_x0
                leax    rb_shad,pcr
                ldb     #RB_NSHAD
                bsr     rb_run
rb_x0           puls    d
                std     <curPattern
                ldd     rb_l
                std     <r3
                ldd     rb_r
                std     <r4
                ldd     rb_b
                std     <r2
                puls    a,pc

; X = rectangles, B = how many: each drawn (cut off at the screen's edge)
rb_run          stb     rb_n
rbr_l           ldb     2,x
                bsr     rb_cx
                cmpd    #SCR_WIDTH-1
                bhi     rbr_n
                std     <r4
                ldb     ,x
                bsr     rb_cx
                std     <r3
                ldb     3,x
                bsr     rb_cy
                cmpb    #SCR_HEIGHT-1
                bhi     rbr_n
                stb     <r2H
                ldb     1,x
                bsr     rb_cy
                stb     <r2L
                pshs    x
                jsr     k_Rectangle
                puls    x
rbr_n           leax    4,x
                dec     rb_n
                bne     rbr_l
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
                include "roundbox.inc"

; db_shrink (0.533; the user, 2026-11-08: no wasted space in a dialog box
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
