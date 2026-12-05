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
k_TigerDraw     stb     td_fl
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
tdr_l           bsr     td_r4
                bcs     tdr_n
                jsr     k_Rectangle
tdr_n           dec     rb_n
                bne     tdr_l
tdr_x           rts

; TD_FRAME a rectangle, a line byte: its frame ($AA dotted)
td_frame        bsr     td_r4
                ldx     <r0
                lda     ,x+
                stx     <r0
                bcs     tdr_x
                jmp     k_FrameRectangle

; TD_GREY a rectangle: every other pixel in it made white (a 50% grey
; over what is there: a dimmed item; the screen's 1 is white)
td_grey         bsr     td_r4
                bcs     tdr_x
                lbsr    g_setbuf        ; (the screen drawn on)
                lda     <r2L            ; the pointer off those rows, held
                sta     <r11L           ;   until the main loop is idle
                ldb     <r2H
                lbsr    m_hide
tdg_row         lbsr    g_hsetup        ; X = the first byte, the edge masks
                lda     <r11L
                lsra
                lda     #$55
                bcc     tdg_1
                lda     #$AA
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
                include "tdkernal.inc"  ; the Kernal's own scripts (tools/mkroundbox.py)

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
