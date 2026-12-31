; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; uilib.asm - "UI Library" (0.536): TIGER's window parts in one shared
; module, outside the Kernal (2026-11-09: the OS draws the UI,
; programs only describe it, so they are smaller and every one follows the
; look). It was include/uiwin.inc, assembled into every program.
;
; Calling it: U = the program's UI record (include/uilib.inc, UR_SIZE
; bytes, kept by the program), then JSR UICall / FCB the routine (UI_WIN
; ...); the UI macro does both. A, B, X, Y and r0-r15 go in as the routine
; wants them. The Kernal's UICall loads this module the first time
; (kernal/files.asm, ui_desc) and EnterDeskTop lets it go, as the Toolkit.
;
; Re-entrant in the OS-9 way: the library keeps nothing between calls. A
; call copies the caller's record into ui_w, runs, and copies it back, so
; the deskTop, a desk accessory and a dialog can each have windows. The
; routines and their arguments are those of uiwin.inc (include/uilib.inc).
;
; Two files (2026-12-31): this whole one is "UI Drop-down"; "UI Library" is
; assembled with NODROP, without the drop-down lists, 3 pages less, for a stock
; 64K: with them the library found no room beside the deskTop's code (a window
; came back bare) nor the File Selector's list beside it. The Kernal's UICall
; takes the whole one with extended RAM, or once a drop-down list is called for.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "uilib.inc"
                include "theme.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     ui_exports      ; (the "entry": the export table)
                fdb     0
        ifdef   NODROP
mod_name        fcs     "UI Library"
        else
mod_name        fcs     "UI Drop-down"
        endc
ui_exports      fdb     ui_main

; ui_main: the record in, the routine (tkIx = 3 x its number), the record
; back; A, B, X, Y and CC as the routine left them, U the record
ui_main         pshs    u               ; the record
                pshs    d,x,y
                leay    uw_ttl,pcr      ; (a window's record, or a list's:
                ldb     #UR_SIZE        ;   UI_LIST and after)
                lda     tkIx
                cmpa    #UI_LIST
                blo     uim_s
        ifndef  NODROP
                cmpa    #UI_DROP        ; (2026-12-30: a drop-down list's, one
                bhs     uim_d           ;   byte more)
        endc
                cmpa    #UI_RADIO       ; (0.541: the parts after the list's
                bhs     uim_s           ;   take a window's record again)
uim_d           leay    ul_x,pcr
                ldb     #UL_SIZE
        ifndef  NODROP
                cmpa    #UI_DROP
                blo     uim_s
                incb
        endc
uim_s           sty     ui_ar,pcr
                stb     ui_sz,pcr
uim_i           lda     ,u+
                sta     ,y+
                decb
                bne     uim_i
                leax    ui_tab,pcr
                ldb     tkIx
                abx
                stx     ui_jmp,pcr
                puls    d,x,y
                jsr     [ui_jmp,pcr]
                pshs    cc,d,x,y
                ldu     7,s
                ldy     ui_ar,pcr
                ldb     ui_sz,pcr
uim_o           lda     ,y+
                sta     ,u+
                decb
                bne     uim_o
                puls    cc,d,x,y
                puls    u,pc

ui_tab          lbra    uw_win          ; UI_WIN      0
                lbra    uw_inclose      ; UI_INCLOSE  3
                lbra    uw_inrect       ; UI_INRECT   6
                lbra    uw_button       ; UI_BUTTON   9
                lbra    uw_pair         ; UI_PAIR    12
                lbra    uw_pairhit      ; UI_PAIRHIT 15
                lbra    uw_btn          ; UI_BTN     18
                lbra    uw_inv          ; UI_INV     21
                lbra    uw_status       ; UI_STATUS  24
                lbra    uw_stclr        ; UI_STCLR   27
                lbra    uw_pager        ; UI_PAGER   30
                lbra    uw_pghit        ; UI_PGHIT   33
                lbra    uw_frame        ; UI_FRAME   36
                lbra    uw_title        ; UI_TITLE   39
                lbra    uw_pbox         ; UI_PBOX    42
                lbra    uw_pbar         ; UI_PBAR    45
                lbra    ul_list         ; UI_LIST    48 (a list's record)
                lbra    ul_lrows         ; UI_LROWS   51
                lbra    ul_rowi         ; UI_LROW    54
                lbra    ul_lsel          ; UI_LSEL    57
                lbra    ul_hit          ; UI_LHIT    60
                lbra    ul_scroll       ; UI_LSCROLL 63
                lbra    uw_radio        ; UI_RADIO   66
                lbra    uw_spin         ; UI_SPIN    69
                lbra    uw_lbtn         ; UI_LBTN    72
                lbra    uw_path         ; UI_PATH    75
                lbra    uw_clock        ; UI_CLOCK   78
        ifndef  NODROP
                lbra    ud_draw         ; UI_DROP    81 (a drop-down list's)
                lbra    ud_hit          ; UI_DHIT    84
                lbra    ud_key          ; UI_DKEY    87
        endc

uw_win          pshs    x
                bsr     uw_frame
                puls    x
                bra     uw_title
; UI_FRAME: the window alone (rounded, shadowed, white), its rectangle kept
uw_frame        ldd     <r2
                std     uw_hl,pcr       ; r2H, r2L
                ldd     <r3
                std     uw_l,pcr
                ldd     <r4
                std     uw_r,pcr
                std     uw_pgr,pcr      ; (the scroll bar: at the right, from
                lda     uw_b,pcr        ;   the title bar to the status
                suba    #11             ;   line's rule, unless the program
                sta     uw_pgb,pcr      ;   moves it; 0.551)
                lda     uw_t,pcr
                adda    #10
                sta     uw_pgt,pcr
                clr     uw_pgd,pcr
                ldb     #TH_WIN
                lbra    uw_rbx
; UI_TITLE: X = the title: the title bar and the close box (again)
uw_title        stx     uw_ttl,pcr
                stx     <r0             ; the title bar
                lda     uw_t,pcr
                inca
                sta     <r2L
                adda    #9
                sta     <r2H
                ldd     uw_l,pcr
                addd    #1
                std     <r3
                ldd     uw_r,pcr
                subd    #1
                std     <r4
                jsr     TitleBar
; (2026-12-28) the Look Book's stripes: five, white, slanting down to the
; right, between the title and the close box; none if the title needs the room
                lda     <r2L            ; their left at the top row: r - 66 to
                anda    #7              ;   r - 52, where the pattern's stripe
                pshs    a               ;   starts on that row
                ldd     uw_r,pcr
                subd    #66
                andb    #$F8
                orb     ,s+
                std     <r3
                subd    <r11            ; (where the title ended)
                ble     uwt_x
                leax    uw_sp,pcr
                stx     <curPattern
                lda     #10
                pshs    a
uwt_l           lda     <r2L
                sta     <r2H
                ldx     <r3
                leax    34,x
                stx     <r4
                jsr     Rectangle
                inc     <r2L
                ldx     <r3
                leax    1,x
                stx     <r3
                dec     ,s
                bne     uwt_l
                leas    1,s
uwt_x           clra                    ; the close box: a white X on the bar, no
                jsr     SetPattern      ;   box round it (2026-12-30; a press
                                        ;   anywhere in its 9 x 9 counts)
                leax    uw_xm,pcr
uwx_l           ldd     ,x++
                cmpa    #$FF
                beq     uwx_x
                pshs    x
                pshs    b
                adda    uw_t,pcr
                sta     <r2L
                sta     <r2H
                ldd     uw_r,pcr
                subd    #13
                addb    ,s+
                adca    #0
                std     <r3
                std     <r4
                jsr     Rectangle
                puls    x
                bra     uwx_l
uwx_x           rts
; the X's points: row (from the window's top), column (from the box's left)
uw_xm           fcb     2,1,3,2,4,3,5,4,6,5,7,6,8,7
                fcb     2,7,3,6,4,5,6,3,7,2,8,1
                fcb     $FF,0

uw_sp           fcb     $1F,$8F,$C7,$E3,$F1,$F8,$7C,$3E ; a stripe 3 wide in 8

; the close box's rectangle into r2-r4 (5 dots in from the window's right:
; clear of its round corner)
uw_cbox         lda     uw_t,pcr
                inca
                sta     <r2L
                adda    #8
                sta     <r2H
                ldd     uw_r,pcr
                subd    #13
                std     <r3
                addd    #8
                std     <r4
                rts

uw_inclose      lbsr    uw_cbox
; C set if the pointer is in r2-r4
uw_inrect       lda     <mouseYPos
                cmpa    <r2L
                blo     uwi_n
                cmpa    <r2H
                bhi     uwi_n
                ldd     <mouseXPos
                cmpd    <r3
                blo     uwi_n
                cmpd    <r4
                bhi     uwi_n
                orcc    #1
                rts
uwi_n           andcc   #$FE
                rts

uw_button       pshs    a,b,x,y
                tfr     x,d             ; its column
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     <r1L
                lda     ,s
                sta     <r1H
                lda     #6
                sta     <r2L
                lda     #16
                sta     <r2H
                leax    uw_bm,pcr
                tst     1,s
                beq     ub_p
                leax    uw_bm2,pcr
ub_p            stx     <r0
                jsr     BitmapUp
                clr     <currentMode    ; the label: centred in the 48
                ldd     #0              ;   pixels, as the Kernal's
                pshs    d
                ldx     6,s
ub_w            lda     ,x+
                beq     ub_c
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     ub_w
ub_c            ldd     #49
                subd    ,s++
                lsra
                rorb
                addd    2,s
                std     <r11
                lda     ,s
                adda    #9
                sta     <r1H
                ldx     4,s
                stx     <r0
                jsr     PutString
                puls    a,b,x,y,pc

                include "uibtn.inc"

uw_pair         sta     uw_by,pcr
                pshs    x,y
                ldd     uw_l,pcr        ; left: the window's first whole
                addd    #7+8            ;   column, plus one
                andb    #$F8
                std     uw_bl,pcr
                ldd     uw_r,pcr        ; right: its last whole column, less 7
                addd    #1
                andb    #$F8
                subd    #7*8+8
                addd    #8
                std     uw_br,pcr
                ldx     uw_bl,pcr
                lda     uw_by,pcr
                ldy     ,s
                clrb
                lbsr    uw_button
                ldx     uw_br,pcr
                lda     uw_by,pcr
                ldy     2,s
                clrb
                lbsr    uw_button
                puls    x,y,pc

uw_pairhit      lda     <mouseYPos
                suba    uw_by,pcr
                cmpa    #14
                bhs     uph_n
                ldd     <mouseXPos
                subd    uw_bl,pcr
                cmpd    #48
                blo     uph_l
                ldd     <mouseXPos
                subd    uw_br,pcr
                cmpd    #48
                blo     uph_r
uph_n           clra
                rts
uph_l           lda     #1
                rts
uph_r           lda     #2
                rts

uw_btn          ldb     #TH_BTN
                lbra    uw_rbx
uw_inv          ldd     <r3
                addd    #3
                std     <r3
                ldd     <r4
                subd    #3
                std     <r4
                inc     <r2L
                dec     <r2H
                jmp     InvertRectangle

uw_status       lda     #1              ; the rule
                jsr     SetPattern
                lda     uw_b,pcr
                suba    #11
                sta     <r2L
                sta     <r2H
                ldd     uw_l,pcr
                addd    #1
                std     <r3
                ldd     uw_r,pcr
                subd    #1
                std     <r4
                jsr     Rectangle
uw_stclr        clra                    ; the line, white (0.632;
                jsr     SetPattern      ;   2026-11-14: the windows' bottom
                lda     uw_b,pcr        ;   corners were square: 3 in from each
                suba    #10             ;   side, clear of RoundBox's curves;
                sta     <r2L            ;   the text starts 4 in)
                adda    #9
                sta     <r2H
                ldd     uw_l,pcr
                addd    #3
                std     <r3
                ldd     uw_r,pcr
                subd    #3
                std     <r4
                jmp     Rectangle

SB_W            equ     8               ; (2026-12-22, the Look Book) a scroll
SB_A            equ     7               ;   bar's width, its line included, and
                                        ;   its arrow boxes' rows below/above
                                        ;   the ends (their rule on the 8th)
; UI_PAGER (0.551: a scroll bar, no longer "< 1/8 >"; 2026-11-09):
; A = the position (a page, or the first row showing), B = the last: the
; bar down the right of the window's content: its line at UR_PGR-7 (SB_W 8; 12 before 2026-12-22), rows
; UR_PGT..UR_PGB (the lines there: the title bar's or a rule), an arrow at
; each end, a grey track and a thumb, its size the view's share (one of
; last+1) and its place the position's
uw_pager        std     uw_pg,pcr
                tstb                    ; (0.624; 2026-11-14: as a
                bne     uwp_1           ;   modern UI, no bar when all of it
                clra                    ;   shows, not even an empty one: the
                jsr     SetPattern      ;   strip cleared, its line too)
                lda     uw_pgt,pcr
                inca
                ldb     uw_pgb,pcr
                decb
                lbsr    sb_rect
                ldd     <r3
                subd    #1
                std     <r3
                jmp     Rectangle
uwp_1           lbsr    sb_thumb        ; (2026-12-22) the theme's scroll bar
                pshs    d               ;   (TDS_VSCROLL): the box the bar,
                suba    uw_pgt,pcr      ;   P0 the thumb's top below the
                sta     <r5L            ;   bar's top, P1 its bottom above
                lda     uw_pgb,pcr      ;   the bar's bottom
                suba    1,s
                sta     <r5H
                leas    2,s
                lda     uw_pgt,pcr
                sta     <r2L
                lda     uw_pgb,pcr
                sta     <r2H
                lbsr    sb_x
                std     <r3
                ldd     uw_pgr,pcr
                std     <r4
                lda     #TDS_VSCROLL
                clrb
sb_draw         jsr     TigerDraw       ; (0.788: carry set, not drawn: no
                bcc     sbp_x           ;   room for TigerDraw just now)
; sb_plain (2026-12-22): the bar drawn plainly when TigerDraw can't come:
; white, framed, the thumb black (no arrows: kept small for 64K). The box
; as TigerDraw's (r2L top, r2H bottom, r3 left, r4 right), r5L P0, r5H P1.
sb_plain        clra
                jsr     SetPattern
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                lda     <r2L            ; the thumb: P0 below the top to P1
                adda    <r5L            ;   above the bottom, inside the frame
                ldb     <r2H
                subb    <r5H
                exg     a,b             ; (r2H is the first byte: the
                std     <r2             ;   bottom to r2H, the top to r2L)
                ldd     <r3
                addd    #1
                std     <r3
                ldd     <r4
                subd    #1
                std     <r4
                lda     #1
                jsr     SetPattern
                jmp     Rectangle
sbp_x           rts
; D = the bar's line's x
sb_x            ldd     uw_pgr,pcr
                subd    #SB_W-1
                rts
; a line across the bar at row A
sb_hl           sta     <r11L
                bsr     sb_x
                std     <r3
                ldd     uw_pgr,pcr
                std     <r4
                lda     #$FF
                jmp     HorizontalLine
; A = the track's first row, B = its last
sb_trk          lda     uw_pgt,pcr
                adda    #SB_A+1
                ldb     uw_pgb,pcr
                subb    #SB_A+1
                rts
; A = top, B = bottom -> r2, r3/r4 the bar's inside
sb_rect         sta     <r2L
                stb     <r2H
                bsr     sb_x
                addd    #1
                std     <r3
                ldd     uw_pgr,pcr
                subd    #1
                std     <r4
                rts
; the thumb: A = its top row, B = its bottom; uw_th its height, uw_tr the
; track's spare rows (height - the thumb's)
sb_thumb        lda     uw_pgb,pcr      ; the track's height
                suba    uw_pgt,pcr
                suba    #2*SB_A+1
                sta     uw_tr,pcr
                ldb     uw_pg+1,pcr     ; / (last + 1): the thumb, 10 at least
                incb
                bsr     sb_dv8
                cmpb    #10
                bhs     sbt_1
                ldb     #10
sbt_1           cmpb    uw_tr,pcr
                bls     sbt_2
                ldb     uw_tr,pcr
sbt_2           stb     uw_th,pcr
                lda     uw_tr,pcr
                suba    uw_th,pcr
                sta     uw_tr,pcr
                ldb     uw_pg,pcr       ; spare x position / last
                mul
                pshs    d
                ldb     uw_pg+1,pcr
                clra
                std     uw_dv,pcr
                puls    d
                bsr     sb_div
                lda     uw_pgt,pcr
                adda    #SB_A+1
                pshs    b
                adda    ,s+
                tfr     a,b
                addb    uw_th,pcr
                decb
                rts
; A / B -> B (8 bits)
sb_dv8          stb     uw_dv+1,pcr
                clr     uw_dv,pcr
                tfr     a,b
                clra
; D / uw_dv -> B (the quotient, 8 bits)
sb_div          clr     uw_q,pcr
sbd_l           subd    uw_dv,pcr
                bcs     sbd_x
                inc     uw_q,pcr
                bra     sbd_l
sbd_x           ldb     uw_q,pcr
                rts
; the thumb inverted inside its line (held, or let go)
sb_inv          bsr     sb_thumb
                inca
                decb
                lbsr    sb_rect
                ldd     <r3
                addd    #1
                std     <r3
                ldd     <r4
                subd    #1
                std     <r4
                jmp     InvertRectangle

; UI_PGHIT: a press or a release: A = the position it asks for (limited to
; 0..last; it may be the one showing), or $FF: nothing. The arrows move
; one; the track above or below the thumb moves UR_PGD's step (0: one);
; the thumb is held (inverted) and, where the button is let go, the
; position there is the answer
uw_pghit        tst     uw_pg+1,pcr     ; (0.624: no bar, one page: nothing
                bne     uwh_go          ;   there to hit)
                lda     #$FF
                rts
uwh_go          lda     uw_pgd,pcr
                tst     <mouseData
                bpl     uwh_p
                tsta                    ; a release: the thumb let go?
                lbpl    uwh_n
                anda    #$7F
                sta     uw_pgd,pcr
                bsr     sb_inv
                ldb     uw_th,pcr       ; the position there: (y - the
                lsrb                    ;   track's top - half the thumb)
                addb    #SB_A+1         ;   x last / the spare rows
                addb    uw_pgt,pcr
                lda     <mouseYPos
                pshs    b
                suba    ,s+
                bcc     uwh_r1
                clra
uwh_r1          cmpa    uw_tr,pcr
                bls     uwh_r2
                lda     uw_tr,pcr
uwh_r2          ldb     uw_tr,pcr
                beq     uwh_0
                clr     uw_dv,pcr
                stb     uw_dv+1,pcr
                ldb     uw_pg+1,pcr
                mul
                pshs    d
                ldb     uw_tr,pcr       ; (rounded)
                lsrb
                clra
                addd    ,s++
                lbsr    sb_div
                tfr     b,a
                bra     uwh_lim
uwh_0           clra
                rts
uwh_p           anda    #$7F            ; a press
                sta     uw_pgd,pcr
                lbsr    sb_x
                pshs    d
                ldd     <mouseXPos
                subd    ,s++
                bcs     uwh_n
                cmpd    #SB_W
                bhs     uwh_n
                lda     <mouseYPos
                cmpa    uw_pgt,pcr
                bls     uwh_n
                cmpa    uw_pgb,pcr
                bhs     uwh_n
                ldb     uw_pgt,pcr      ; the arrows
                addb    #SB_A
                pshs    b
                cmpa    ,s+
                bls     uwh_up
                ldb     uw_pgb,pcr
                subb    #SB_A
                pshs    b
                cmpa    ,s+
                bhs     uwh_dn
                tst     uw_pg+1,pcr     ; the track
                beq     uwh_n
                lbsr    sb_thumb
                cmpa    <mouseYPos
                bhi     uwh_tu
                cmpb    <mouseYPos
                blo     uwh_td
                lda     uw_pgd,pcr      ; the thumb: held
                ora     #$80
                sta     uw_pgd,pcr
                lbsr    sb_inv
uwh_n           lda     #$FF
                rts
uwh_tu          bsr     uwh_st
                nega
                bra     uwh_mv
uwh_td          bsr     uwh_st
                bra     uwh_mv
uwh_up          lda     #-1
                bra     uwh_mv
uwh_dn          lda     #1
uwh_mv          adda    uw_pg,pcr
                bpl     uwh_lim
                clra
uwh_lim         cmpa    uw_pg+1,pcr
                bls     uwh_x
                lda     uw_pg+1,pcr
uwh_x           rts
uwh_st          lda     uw_pgd,pcr      ; the track's step
                anda    #$7F
                bne     uws_x
                inca
uws_x           rts


; UI_PBOX: X = a line, Y = a second line (0: none): the standard progress
; box (0.536: Disk Copy's, File Copy's and Format's, the UI placing it):
; x 40-215, y 70-121, rounded and shadowed, the lines at its left, the
; bar's frame below them (rows top+28..top+39)
uw_pbox         stx     uw_ttl,pcr
                sty     uw_l2,pcr
                ldd     #121*256+70
                std     uw_hl,pcr
                std     <r2
                ldd     #40
                std     uw_l,pcr
                std     <r3
                ldd     #215
                std     uw_r,pcr
                std     <r4
                ldb     #TH_WIN
                lbsr    uw_rbx
                ldx     uw_ttl,pcr
                lda     #12
                bsr     upb_ln
                ldx     uw_l2,pcr
                beq     upb_f
                lda     #23
                bsr     upb_ln
upb_f           lda     uw_t,pcr        ; the bar's frame
                adda    #28
                sta     <r2L
                adda    #11
                sta     <r2H
                ldd     uw_l,pcr
                addd    #10
                std     <r3
                ldd     uw_r,pcr
                subd    #10
                std     <r4
                lda     #$FF
                jmp     FrameRectangle
; X = a line, A = its baseline below the top
upb_ln          adda    uw_t,pcr
                sta     <r1H
                stx     <r0
                ldd     uw_l,pcr
                addd    #10
                std     <r11
                jmp     PutString

; UI_PBAR: X = done, Y = the total, A = the pattern (1 black, 9 grey):
; the bar filled to done/total of its 154 pixels
uw_pbar         sta     uw_pat,pcr
                sty     uw_tt,pcr
                tfr     x,d             ; done x 154, 24 bits
                pshs    a
                lda     #154
                mul
                std     uw_p+1,pcr
                clr     uw_p,pcr
                puls    b
                lda     #154
                mul
                addd    uw_p,pcr
                std     uw_p,pcr
                ldd     #0              ; / the total (shift and subtract)
                std     uw_rm,pcr
                lda     #24
                sta     uw_cn,pcr
upr_l           lsl     uw_p+2,pcr
                rol     uw_p+1,pcr
                rol     uw_p,pcr
                rol     uw_rm+1,pcr
                rol     uw_rm,pcr
                ldd     uw_rm,pcr
                subd    uw_tt,pcr
                blo     upr_n
                std     uw_rm,pcr
                inc     uw_p+2,pcr
upr_n           dec     uw_cn,pcr
                bne     upr_l
                ldb     uw_p+2,pcr      ; the pixels (at most 154)
                tst     uw_p+1,pcr
                bne     upr_m
                cmpb    #154
                bls     upr_w
upr_m           ldb     #154
upr_w           tstb
                beq     upr_x
                clra
                addd    uw_l,pcr
                addd    #10
                std     <r4
                ldd     uw_l,pcr
                addd    #11
                std     <r3
                lda     uw_t,pcr
                adda    #29
                sta     <r2L
                adda    #9
                sta     <r2H
                lda     uw_pat,pcr
                jsr     SetPattern
                jmp     Rectangle
upr_x           rts

;----------------------------------------------------------------------
; The list box (0.537; the file selector's, first): a framed list of
; entries, ROWS of them showing, a scroll bar at its right (arrows, a grey
; track and a rounded thumb). Entries are UL_ESZ bytes each from UL_TAB, a
; name (zero-ended, or as long as the entry); with UL_FLG bit 0, bit 7 of
; an entry's first byte marks a folder, drawn with the folder glyph. All
; positions are from the list's corner (UL_X, UL_Y: the frame's top left).
;----------------------------------------------------------------------
UL_SBX          equ     SB_W            ; the scroll bar: this far in from
                                        ;   the right edge
; UI_LIST: the frame, the scroll bar, the rows, the thumb
ul_list         lda     ul_rh,pcr       ; the frame: rounded, white
                ldb     ul_rows,pcr
                mul
                incb
                pshs    b               ; (its bottom row)
                ldx     #0
                clra
                ldb     ul_w,pcr
                decb
                tfr     d,u
                clra
                ldb     ,s
                lbsr    ul_white
                ldb     #TH_PART
                lbsr    uw_rbx
                leas    1,s             ; (2026-12-22: the bar is the theme's,
                                        ;   drawn whole by ul_thumb)
                ; (falls into UI_LROWS)
; UI_LROWS: every row showing, and the thumb
ul_lrows         clra
ulr_l           pshs    a
                adda    ul_top,pcr
                lbsr    ul_rowi
                puls    a
                inca
                cmpa    ul_rows,pcr
                blo     ulr_l
                lbra    ul_thumb
; D = the scroll bar's x (from the corner)
ul_sbx
        ifndef  NODROP
                bsr     ud_nobar        ; (a short drop-down list: no bar)
                bcc     ulx_b
                clra
                ldb     ul_w,pcr
                subb    #3
                rts
        endc
ulx_b           clra
                ldb     ul_w,pcr
                subb    #UL_SBX
                rts
        ifndef  NODROP
; carry set: an open drop-down list that needs no scroll bar
ud_nobar        ldb     ul_flg,pcr
                bitb    #UD_OPEN
                beq     udn_x
                ldb     ul_rows,pcr
                cmpb    ul_cnt,pcr
                blo     udn_x
                orcc    #1
                rts
udn_x           andcc   #~1
                rts
        endc

; A = top, B = bottom (rows from the corner), X = left, U = right (from
; the corner) -> r2L, r2H, r3, r4
ul_box          adda    ul_y,pcr
                addb    ul_y,pcr
                sta     <r2L
                stb     <r2H
                tfr     x,d
                addd    ul_x,pcr
                std     <r3
                tfr     u,d
                addd    ul_x,pcr
                std     <r4
                rts
ul_white        pshs    d
                clra
                jsr     SetPattern
                puls    d
                bsr     ul_box
                jmp     Rectangle

; a glyph: Y = its lines (row, from, to; $FF ends), A = x, B = row (from
; the corner)
ul_glyph        sta     ul_gx,pcr
                stb     ul_gy,pcr
ulg_l           lda     ,y+
                cmpa    #$FF
                beq     ulg_x
                adda    ul_gy,pcr
                adda    ul_y,pcr
                sta     <r11L
                ldb     ,y+
                addb    ul_gx,pcr
                clra
                addd    ul_x,pcr
                std     <r3
                ldb     ,y+
                addb    ul_gx,pcr
                clra
                addd    ul_x,pcr
                std     <r4
                lda     #$FF
                pshs    y
                jsr     HorizontalLine
                puls    y
                bra     ulg_l
ulg_x           rts
ug_fold         fcb     0,0,3,1,0,8,2,0,0,2,8,8,3,0,0,3,8,8
                fcb     4,0,0,4,8,8,5,0,0,5,8,8,6,0,8,$FF

; UI_LROW: A = an entry: its row drawn again, if it shows (selected:
; inverted)
ul_rowi         tsta
                lbmi    ulw_x
                suba    ul_top,pcr
                lbcs    ulw_x
                cmpa    ul_rows,pcr
                lbhs    ulw_x
                sta     ul_ri,pcr       ; (its place)
                ldb     ul_rh,pcr
                mul
                incb
                stb     ul_ry,pcr
                lbsr    ul_rowr         ; cleared
                lbsr    ul_white
                lda     ul_ri,pcr
                adda    ul_top,pcr
                sta     ul_ri,pcr
                cmpa    ul_cnt,pcr
                lbhs    ulw_x
                ldb     ul_esz,pcr      ; the entry
                mul
                addd    ul_tab,pcr
                tfr     d,x
                lda     #4              ; (the name's x: after a folder's
                sta     ul_gx,pcr       ;   glyph, if folders are shown)
                lda     ul_flg,pcr
                bita    #1
                beq     ulw_n
                lda     #15
                sta     ul_gx,pcr
                tst     ,x
                bpl     ulw_n
                pshs    x
                leay    ug_fold,pcr
                lda     #3
                ldb     ul_ry,pcr
                addb    #3
                lbsr    ul_glyph
                puls    x
                lda     #15
                sta     ul_gx,pcr
ulw_n           bsr     ul_name
                lda     ul_ri,pcr       ; selected: inverted
                cmpa    ul_sel,pcr
                bne     ulw_x
                bsr     ul_rowr
                lbsr    ul_box
                jmp     InvertRectangle
ulw_x           rts
; X = an entry: its name at ul_gx, in the row at ul_ry
ul_name         leau    ul_tmp,pcr      ; the name, ended
                ldb     ul_esz,pcr
                cmpb    #32
                bls     ulw_c
                ldb     #32
ulw_c           lda     ,x+
                anda    #$7F
                sta     ,u+
                beq     ulw_t
                decb
                bne     ulw_c
                clr     ,u
ulw_t           leax    ul_tmp,pcr
                stx     <r0
                ldb     ul_gx,pcr
                clra
                addd    ul_x,pcr
                std     <r11
                lda     ul_ry,pcr
                adda    ul_rh,pcr
                suba    #3
                adda    ul_y,pcr
                sta     <r1H
                ldd     <rightMargin
                pshs    d
                lbsr    ul_sbx
                subd    #2
                addd    ul_x,pcr
                std     <rightMargin
                clr     <currentMode
                jsr     PutString
                puls    d
                std     <rightMargin
                rts
; the row at ul_ry: A, B, X, U for ul_box (inside the corners, left of
; the scroll bar)
ul_rowr         lbsr    ul_sbx
                subd    #1
                tfr     d,u
                ldx     #3
                lda     ul_ry,pcr
                tfr     a,b
                addb    ul_rh,pcr
                decb
                rts

; the track's first row and its height (B)
ul_trk          lda     ul_rh,pcr
                ldb     ul_rows,pcr
                mul
                subb    #2*SB_A+1
                lda     #SB_A+1
                rts
; the scroll bar's track and thumb
ul_thumb
        ifndef  NODROP
                lbsr    ud_nobar
                lbcs    ult_x
        endc
                lda     #SB_A+1         ; (2026-12-22) the theme's bar
                sta     ul_thy,pcr      ;   (TDS_VSCROLL), its thumb 10 rows
                lda     ul_cnt,pcr      ;   at top * travel / (count - rows)
                cmpa    ul_rows,pcr
                bls     ult_dr
                suba    ul_rows,pcr
                sta     ul_tmp,pcr
                clr     ul_tmp+1,pcr
                bsr     ul_trk
                subb    #10
                lda     ul_top,pcr
                mul
ultd_l          subb    ul_tmp,pcr
                sbca    #0
                bcs     ultd_x
                inc     ul_tmp+1,pcr
                bra     ultd_l
ultd_x          ldb     ul_tmp+1,pcr
                addb    #SB_A+1
                stb     ul_thy,pcr
ult_dr          lda     ul_thy,pcr      ; P0: the thumb's top row
                sta     <r5L
                lda     ul_rh,pcr       ; P1: the frame's bottom row less
                ldb     ul_rows,pcr     ;   the thumb's last
                mul
                incb                    ; (the frame's bottom, as ul_list's)
                pshs    b
                subb    ul_thy,pcr
                subb    #9
                stb     <r5H
                lbsr    ul_sbx
                tfr     d,x
                ldb     ul_w,pcr
                decb
                clra
                tfr     d,u
                clra
                puls    b
                lbsr    ul_box
                lda     #TDS_VSCROLL
                clrb
                lbsr    sb_draw         ; (plainly if TigerDraw can't come)
                lda     ul_cnt,pcr      ; a short list: no thumb (the track
                cmpa    ul_rows,pcr     ;   white again)
                bhi     ult_x
                lbsr    ul_trk
                bsr     ult_rect
                lbra    ul_white
ult_x           rts
; A = the track's top, B = its height -> A, B, X, U for ul_box
ult_rect        pshs    a
                addb    ,s+
                decb
                pshs    d
                lbsr    ul_sbx
                addd    #1
                tfr     d,x
                ldb     ul_w,pcr
                subb    #2
                clra
                tfr     d,u
                puls    d,pc

; UI_LSCROLL: A = the new first row (limited to the list): the rows and
; the thumb again if it moved
ul_scroll       tsta
                bpl     uls_1
                clra
uls_1           ldb     ul_cnt,pcr
                subb    ul_rows,pcr
                bcc     uls_2
                clrb
uls_2           pshs    b
                cmpa    ,s+
                bls     uls_3
                tfr     b,a
uls_3           cmpa    ul_top,pcr
                beq     uls_x
                sta     ul_top,pcr
                lbra    ul_lrows
uls_x           rts

; UI_LSEL: A = the entry to select ($FF: none): the two rows that change,
; or the list scrolled to show it
ul_lsel          ldb     ul_sel,pcr
                stb     ul_osel,pcr
                sta     ul_sel,pcr
                tsta
                bmi     ulsl_r
                cmpa    ul_top,pcr
                blo     ulsl_s
                ldb     ul_rows,pcr
                decb
                pshs    b
                suba    ,s+
                bls     ulsl_r
                cmpa    ul_top,pcr
                bls     ulsl_r
                bra     ul_scroll
ulsl_s          lda     ul_sel,pcr
                bra     ul_scroll
ulsl_r          lda     ul_osel,pcr
                lbsr    ul_rowi
                lda     ul_sel,pcr
                lbra    ul_rowi

; UI_LHIT: a press: A = 0 not on the list's entries, 1 an entry (B =
; which), 2 the scroll bar (done here: the list scrolled)
ul_hit          tst     <mouseData      ; (0.551) a release: the thumb let
                bpl     ulh_pr          ;   go, the list scrolled to where
                tst     ul_flg,pcr      ;   it is
                lbpl    ulh_n
                lda     ul_flg,pcr
                anda    #$7F
                sta     ul_flg,pcr
                lbsr    ul_tinv
                lbsr    ul_trk          ; (B: the track's height)
                subb    #10             ; the thumb's travel
                lbeq    ulh_2
                stb     ul_tmp,pcr
                lda     <mouseYPos      ; y - the corner - 12 - half the thumb
                suba    ul_y,pcr
                suba    #17
                bcc     ulr_1
                clra
ulr_1           cmpa    ul_tmp,pcr
                bls     ulr_2
                lda     ul_tmp,pcr
ulr_2           ldb     ul_cnt,pcr      ; x (count - rows) / travel
                subb    ul_rows,pcr
                mul
                clr     ul_tmp+1,pcr
ulr_d           subb    ul_tmp,pcr
                sbca    #0
                bcs     ulr_x
                inc     ul_tmp+1,pcr
                bra     ulr_d
ulr_x           lda     ul_tmp+1,pcr
                lbsr    ul_scroll
                lbra    ulh_2
ulh_pr          ldd     <mouseXPos
                subd    ul_x,pcr
                bcs     ulh_n
                pshs    d
                clra
                ldb     ul_w,pcr
                cmpd    ,s
                puls    d
                bls     ulh_n
                stb     ul_gx,pcr       ; (x from the corner)
                lda     <mouseYPos
                suba    ul_y,pcr
                bcs     ulh_n
                deca                    ; (from the first row)
                bmi     ulh_n
                sta     ul_gy,pcr
                ldb     ul_rh,pcr
                lda     ul_rows,pcr
                mul
                cmpb    ul_gy,pcr
                bls     ulh_n
                lbsr    ul_sbx
                cmpb    ul_gx,pcr
                bls     ulh_sb
                lda     ul_gy,pcr       ; an entry
                ldb     #$FF
ulh_d           incb
                suba    ul_rh,pcr
                bcc     ulh_d
                addb    ul_top,pcr
                cmpb    ul_cnt,pcr
                bhs     ulh_n
                lda     #1
                rts
ulh_n           clra
                rts
ulh_sb          lda     ul_gy,pcr       ; the scroll bar: the arrows (rows
                cmpa    #SB_A+1         ;   0-7 and the last 8), else the
                blo     ulh_up          ;   track: a page
                ldb     ul_rh,pcr
                lda     ul_rows,pcr
                mul
                subb    #SB_A+1
                cmpb    ul_gy,pcr
                bls     ulh_dn
                lda     ul_cnt,pcr
                cmpa    ul_rows,pcr
                bls     ulh_2
                lda     ul_gy,pcr
                inca
                cmpa    ul_thy,pcr
                blo     ulh_pu
                suba    #10             ; (0.551) on the thumb: held
                cmpa    ul_thy,pcr
                bhs     ulh_pd
                lda     ul_flg,pcr
                ora     #$80
                sta     ul_flg,pcr
                bsr     ul_tinv
                bra     ulh_2
ulh_pd          lda     ul_top,pcr
                adda    ul_rows,pcr
                bra     ulh_go
ulh_pu          lda     ul_top,pcr
                suba    ul_rows,pcr
                bra     ulh_go
ulh_up          lda     ul_top,pcr
                deca
                bra     ulh_go
ulh_dn          lda     ul_top,pcr
                inca
ulh_go          lbsr    ul_scroll
ulh_2           lda     #2
                rts
; the thumb inverted inside its line (held, or let go)
ul_tinv         lbsr    ul_sbx
                addd    #2
                tfr     d,x
                ldb     ul_w,pcr
                subb    #3
                clra
                tfr     d,u
                lda     ul_thy,pcr
                inca
                tfr     a,b
                addb    #7
                lbsr    ul_box
                jmp     InvertRectangle

        ifndef  NODROP
;----------------------------------------------------------------------
; a drop-down list (2026-12-30; the owner: "Dropdown selectors should be an
; option for programs"): a list that shows only its chosen entry until it is
; pressed. What it covers is kept by ImprintRectangle; lost for want of room,
; the program's recoverVector draws it again.
;----------------------------------------------------------------------
; UI_DROP: the closed box, 13 rows: the theme's pop-up (TDS_POPUP) and the
; chosen entry's name
ud_draw         bsr     ud_box
                lda     #TDS_POPUP
                clrb
                jsr     TigerDraw
                bcc     udd_1
                ldb     #TH_PART        ; (no room for TigerDraw: plain)
                lbsr    uw_rbx
udd_1           lda     ul_sel,pcr
                cmpa    ul_cnt,pcr
                bhs     udd_x           ; ($FF: nothing chosen)
                ldb     ul_esz,pcr
                mul
                addd    ul_tab,pcr
                tfr     d,x
                ldd     #5*256
                sta     ul_gx,pcr
                stb     ul_ry,pcr
                lbra    ul_name
udd_x           rts
; its box -> r2-r4
ud_box          ldd     #12
ud_box2         pshs    d               ; (A, B: rows from UL_Y)
                clra
                ldb     ul_w,pcr
                decb
                tfr     d,u
                ldx     #0
                puls    d
                lbra    ul_box
; the open list's place: UL_ROWS and UL_Y changed for it (ud_back: again as
; they were), r2-r4 its box
ud_geo          ldd     ul_y,pcr        ; (A = UL_Y)
                sta     ud_y,pcr
                ldb     ul_rows,pcr
                stb     ud_r,pcr
                cmpb    ul_cnt,pcr
                bls     udg_1
                ldb     ul_cnt,pcr
                stb     ul_rows,pcr
udg_1           lda     ul_rh,pcr
                mul                     ; B = its height less 2
                incb
                pshs    b
                lda     ud_y,pcr
                adda    #13
                bcs     udg_u
                adda    ,s
                bcs     udg_u
                cmpa    scrHeight
                bhs     udg_u
                suba    ,s              ; below the box
                bra     udg_2
udg_u           lda     ud_y,pcr        ; no room there: above it
                suba    ,s
                deca
udg_2           sta     ul_y,pcr
                clra
                puls    b
                bra     ud_box2
ud_back         pshs    a
                lda     ud_y,pcr
                sta     ul_y,pcr
                lda     ud_r,pcr
                sta     ul_rows,pcr
                puls    a,pc
; opened: what was chosen kept, the list scrolled to show it
ud_open         lda     ul_cnt,pcr
                beq     ud_0            ; (nothing in it)
                lda     ul_flg,pcr
                ora     #UD_OPEN
                sta     ul_flg,pcr
                bsr     ud_geo
                jsr     ImprintRectangle
                lda     ul_sel,pcr
                sta     ud_was,pcr
                bmi     udo_2
                cmpa    ul_top,pcr
                blo     udo_1
                suba    ul_top,pcr
                cmpa    ul_rows,pcr
                blo     udo_2
                lda     ul_sel,pcr
udo_1           ldb     ul_cnt,pcr      ; (not past the last full page)
                subb    ul_rows,pcr
                stb     ul_top,pcr
                cmpa    ul_top,pcr
                bhs     udo_2
                sta     ul_top,pcr
udo_2           lbsr    ul_list
ud_2            bsr     ud_back
                lda     #2
                rts
ud_0            clra
                rts
; closed: what was under it back, the box again. A = the answer (kept, and B)
ud_shut         pshs    d
                lda     ul_flg,pcr
                anda    #~(UD_OPEN|$80)
                sta     ul_flg,pcr
                bsr     ud_back
                lbsr    ud_geo
                leax    ui_ar,pcr       ; (the program's own redrawing may
                ldb     #UD_KEEP        ;   call the library: ours kept)
uds_1           lda     ,x+
                pshs    a
                decb
                bne     uds_1
                jsr     RecoverRectangle
                leax    ui_ar+UD_KEEP,pcr
                ldb     #UD_KEEP
uds_2           puls    a
                sta     ,-x
                decb
                bne     uds_2
                lbsr    ud_back
                lbsr    ud_draw
                puls    d,pc
; UI_DHIT
ud_hit          lda     ul_flg,pcr
                bita    #UD_OPEN
                bne     udh_o
                tst     <mouseData      ; closed: a press in the box opens it
                bmi     ud_0
                lbsr    ud_box
                lbsr    uw_inrect
                lbcs    ud_open
                bra     ud_0
udh_o           lbsr    ud_geo
                lbsr    ul_hit
                tsta
                beq     udh_n
                deca
                bne     ud_2            ; (the scroll bar)
ud_take         stb     ul_sel,pcr
                lda     #1
                bra     ud_shut
udh_n           tst     <mouseData      ; a release: it stays
                bmi     ud_2
udh_c           lda     #2              ; a press beside it: closed
                bra     ud_shut
; UI_DKEY
ud_key          tfr     a,b
                lda     ul_flg,pcr
                anda    #UD_OPEN
                pshs    a
                cmpb    #KEY_DOWN
                beq     udk_d
                cmpb    #KEY_UP
                beq     udk_u
                cmpb    #CR
                beq     udk_r
                cmpb    #KEY_STOP
                bne     udk_n
                tst     ,s+
                lbeq    ud_0
                lbsr    ud_geo
                lda     ud_was,pcr      ; BREAK: as it was
                sta     ul_sel,pcr
                bra     udh_c
udk_n           puls    a               ; another key: its own only while open
                lsra
                lsra
                lsra
                lsra
                lsra
                rts
udk_r           puls    a
                tsta
                lbeq    ud_open
                lbsr    ud_geo
                ldb     ul_sel,pcr
                bmi     udh_c
                bra     ud_take
udk_d           lda     ul_sel,pcr
                inca
                bra     udk_m
udk_u           lda     ul_sel,pcr
                bmi     udk_e
                deca
udk_m           cmpa    ul_cnt,pcr
                bhs     udk_e           ; (past an end)
                tst     ,s+
                bne     udk_l
                sta     ul_sel,pcr      ; closed: chosen at once
                lbsr    ud_draw
                ldb     ul_sel,pcr
                lda     #1
                rts
udk_l           pshs    a
                lbsr    ud_geo
                puls    a
                lbsr    ul_lsel
                lbra    ud_2
udk_e           leas    1,s
                lda     #2
                rts
        endc

; UI_RADIO (0.541): A = the top row, X = the x (a multiple of 8), B = 0 off,
; else on: a radio button, 7 x 7 (the panels', the Clock's)
uw_radio        leay    urb_off,pcr
                tstb
                beq     uw_bm8
                leay    urb_on,pcr
                bra     uw_bm8
urb_off         fcb     128+7
                fcb     $38,$44,$82,$82,$82,$44,$38
urb_on          fcb     128+7
                fcb     $38,$44,$BA,$BA,$BA,$44,$38

; UI_SPIN (0.541): A = the top row, X = the x (a multiple of 8): a spinner's
; up and down arrows, 8 x 14 (the Clock's; beside a number's field)
uw_spin         leay    usp_bm,pcr
                bra     uw_bm8
; UI_RADIO's and UI_SPIN's: A = top, X = x, Y = the bitmap (one byte wide)
uw_bm8          sta     <r1H
                tfr     x,d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     <r1L
                lda     ,y              ; (its rows, from the bitmap's count)
                anda    #$7F
                ldb     #1
                std     <r2             ; (r2H the rows, r2L 1 byte)
                sty     <r0
                jmp     BitmapUp
usp_bm          fcb     128+14
                fcb     $FF,$81,$99,$BD,$81,$81,$FF
                fcb     $81,$81,$BD,$99,$81,$81,$FF

; UI_LBTN (0.541): r2L/r2H, r3/r4 = a small button, X = its label, B: bit 0
; chosen (inverted inside its corners), bit 1 not to be had (a dotted
; frame): rounded, no shadow, the label centred, its baseline 3 above the
; bottom (Drives' choices, Swap Files' - and +)
uw_lbtn         pshs    b,x
                ldd     <r2             ; (kept for the inversion)
                std     ulb_r,pcr
                ldd     <r3
                std     ulb_r+2,pcr
                ldd     <r4
                std     ulb_r+4,pcr
                lda     ,s
                bita    #2
                bne     ulb_dm
                ldb     #TH_PART
                lbsr    uw_rbx
                bra     ulb_l
ulb_dm          clra
                jsr     SetPattern
                jsr     Rectangle
                lda     #$AA
                jsr     FrameRectangle
ulb_l           clr     <currentMode
                ldx     1,s             ; the label's width
                ldd     #0
                pshs    d
ulb_w           lda     ,x+
                beq     ulb_c
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     ulb_w
ulb_c           puls    d
                lsra
                rorb
                pshs    d
                ldd     ulb_r+2,pcr
                addd    ulb_r+4,pcr
                addd    #1
                lsra
                rorb
                subd    ,s++
                std     <r11
                lda     ulb_r,pcr       ; (r2H: the bottom)
                suba    #3
                sta     <r1H
                ldx     1,s
                stx     <r0
                jsr     PutString
                lda     ,s
                bita    #1
                beq     ulb_x
                ldd     ulb_r,pcr
                std     <r2
                ldd     ulb_r+2,pcr
                std     <r3
                ldd     ulb_r+4,pcr
                std     <r4
                lbsr    uw_inv
ulb_x           puls    b,x,pc
ulb_r           zmb     6

; UI_CLOCK (0.580; 2026-11-11: the deskTop's clock for every
; program): D = the column the clock's room starts at, in the menu bar's
; row (to the screen's right edge): the date and the time there, centred;
; the time alone if both do not fit. Out of the deskTop as it was.
uw_clock        std     uc_l,pcr
                ldx     thmPtr          ; (2026-12-20) a theme without the
                beq     ucl_on          ;   clock: none drawn (the deskTop
                lda     TH_CLOCK,x      ;   gives the bar the room)
                bita    #1
                beq     ucl_on
                rts
ucl_on
                lda     <dispBufferOn   ; front and back, so a dialog closing
                pshs    a               ;   later does not bring back the old
                cmpa    #$80            ;   time (except while the caller
                beq     ucdcd_hid       ;   draws out of sight: screen only)
                lda     #$C0
                sta     <dispBufferOn
ucdcd_hid
                clra                    ; clear inside the box: x 185..254,
                jsr     SetPattern       ;   y 1..11
                lda     #1
                sta     <r2L
                lda     #11
                sta     <r2H
                ldd     uc_l,pcr
                addd    #1
                std     <r3
                ldd     scrWidth
                subd    #2
                std     <r4
                jsr     Rectangle
                lbsr    uc_full         ; (2026-12-20) the full clock first:
                jsr     UseSystemFont   ;   the date, the time and AM or PM
                clr     <currentMode
                ldd     scrWidth        ; the room inside the box
                subd    #2
                subd    uc_l,pcr
                subd    #3
                std     uc_w,pcr
                leax    uc_buf,pcr ; all of it, if it fits
                lbsr    uc_strw
                cmpd    uc_w,pcr
                bls     ucdcd_fit
                lbsr    uc_full         ; no: without AM or PM
                lbsr    uc_noampm
                leax    uc_buf,pcr
                lbsr    uc_strw
                cmpd    uc_w,pcr
                bls     ucdcd_fit
                leax    uc_buf,pcr ; no: the time alone
                lbsr    uc_fmt_hm
                leax    uc_buf,pcr
                lbsr    uc_strw
ucdcd_fit         std     <r11            ; centred in the box
                ldd     uc_w,pcr
                addd    #3
                subd    <r11
                lsra
                rorb
                addd    uc_l,pcr
                addd    #1
                std     <r11
                leax    uc_buf,pcr
                stx     <r0
                lda     #2              ; (0.581: on the menus' own line: the
                adda    <baselineOffset ;   menu bar puts its titles at its top
                sta     <r1H            ;   + 2 + the font's baseline; it was 9)
                jsr     PutString
                puls    a
                sta     <dispBufferOn
                rts

; X = buffer -> "hh:MM" (12-hour, two-digit hour as C64 GEOS; or 00-23
; with the 24-hour clock); X at its end
; (2026-12-20) uc_buf = "MM/DD/YY hh:MM AM" (the date as the Clock panel
; says; " AM"/" PM" only on a 12-hour clock); uc_noampm takes it off
uc_full         leax    uc_buf,pcr
                lbsr    uc_fmt_date
                lda     #$20
                sta     -1,x
                lbsr    uc_fmt_hm
                ldb     clkFmt
                bitb    #CLK_24H
                bne     ucf_x
                lda     #$20            ; " AM" / " PM"
                sta     ,x+
                lda     #'A
                ldb     hour
                cmpb    #12
                blo     ucf_a
                lda     #'P
ucf_a           sta     ,x+
                lda     #'M
                sta     ,x+
                clr     ,x
ucf_x           rts
uc_noampm       leax    uc_buf,pcr      ; the end, less " AM"
ucn_l           tst     ,x+
                bne     ucn_l
                leax    -1,x
                lda     -1,x
                cmpa    #'M
                bne     ucn_x
                clr     -3,x
ucn_x           rts
uc_fmt_hm       ldb     clkFmt
                lda     hour
                bitb    #CLK_24H        ; (after the LDA: it sets Z)
                bne     ucdfh_1
                cmpa    #12
                blo     ucdfh_0
                suba    #12
ucdfh_0           tsta                    ; 0 -> 12
                bne     ucdfh_1
                lda     #12
ucdfh_1           lbsr    uc_dec2
                lda     #':
                sta     ,x+
                lda     minutes
                lbsr    uc_dec2
                clr     ,x
                rts

; X = buffer -> "MM/DD/YY", "DD/MM/YY" or "YY-MM-DD" (Clock panel),
; zero-terminated
uc_fmt_date     ldb     clkFmt
                lda     month           ; the order: three of month, day,
                pshs    a               ;   year, and the separator
                lda     day
                pshs    a
                lda     year
                pshs    a               ; 0,s year 1,s day 2,s month
                lda     #'/
                bitb    #CLK_YMD
                bne     ucdfd_ymd
                bitb    #CLK_DMY
                bne     ucdfd_dmy
                ldb     2,s             ; MM/DD/YY
                lbsr    ucdfd_put
                ldb     1,s
                bra     ucdfd_y
ucdfd_dmy         ldb     1,s             ; DD/MM/YY
                lbsr    ucdfd_put
                ldb     2,s
ucdfd_y           lbsr    ucdfd_put
                lda     ,s
                lbsr    uc_dec2
                bra     ucdfd_x
ucdfd_ymd         lda     #'-             ; YY-MM-DD
                ldb     ,s
                bsr     ucdfd_put
                ldb     2,s
                bsr     ucdfd_put
                lda     1,s
                lbsr    uc_dec2
ucdfd_x           clr     ,x+             ; X past the terminator
                leas    3,s
                rts
ucdfd_put         pshs    a               ; B: two digits, then A
                tfr     b,a
                lbsr    uc_dec2
                puls    a
                sta     ,x+
                rts

; A = 0-99 -> two ASCII digits at X+
uc_dec2         ldb     #'0-1
ucdd2_l           incb
                suba    #10
                bcc     ucdd2_l
                adda    #10+'0
                stb     ,x+
                sta     ,x+
                rts

uc_strw         ldd     #0
                pshs    d
ucs_l           lda     ,x+
                beq     ucs_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     ucs_l
ucs_x           puls    d,pc
uc_l            fdb     0
uc_w            fdb     0
uc_buf          zmb     20              ; (2026-12-20: "MM/DD/YY hh:MM AM")

; UI_PATH (0.542): r2L/r2H = the rows, r3/r4 = the x, X = the path, Y = the
; box's label (0: an up arrow): the "where am I" line of the deskTop's
; window and the file selector: a small rounded box at the left (the up
; button, or the drive), the folder glyph, the path after it (clipped at
; the right)
uw_path         stx     upa_t,pcr
                sty     upa_l,pcr
                ldd     <r2
                std     upa_r,pcr       ; r2H, r2L
                ldd     <r3
                std     upa_r+2,pcr
                ldd     <r4
                std     upa_r+4,pcr
                clra                    ; the line, white
                jsr     SetPattern
                jsr     Rectangle
                clr     <currentMode
                ldd     #10             ; the box: 10 wide for the arrow, or
                ldx     upa_l,pcr       ;   its label's width + 5
                beq     upa_bw
                lbsr    upa_w           ; (0.551: a label has no outline, the
                addd    #2              ;   user, 2026-11-09: at this height
                bra     upa_nb          ;   the rounded box was a circle, and
upa_bw          addd    upa_r+2,pcr     ;   the label sat on its bottom edge)
                std     upa_bx,pcr
                std     <r4
                ldd     upa_r,pcr
                std     <r2
                ldd     upa_r+2,pcr
                std     <r3
                ldb     #TH_PART        ; (the up arrow's button keeps it)
                lbsr    uw_rbx
                bra     upa_c
upa_nb          addd    upa_r+2,pcr
                std     upa_bx,pcr
upa_c
                ldd     upa_r+2,pcr     ; its contents
                std     upa_gx,pcr
                lda     upa_r+1,pcr     ; (r2L: the top)
                sta     upa_gy,pcr
                ldx     upa_l,pcr
                bne     upa_lb
                leay    upa_up,pcr      ; the arrow
                lbsr    upa_gl
                bra     upa_f
upa_lb          ldd     upa_r+2,pcr     ; the label, at the left
                std     <r11
                lbsr    upa_base
                stx     <r0
                jsr     PutString
upa_f           ldd     upa_bx,pcr      ; the folder glyph, 4 after the box
                addd    #4
                std     upa_gx,pcr
                lda     upa_r,pcr       ; (centred: rows (height - 7) / 2 in)
                suba    upa_r+1,pcr
                suba    #6
                lsra
                adda    upa_r+1,pcr
                sta     upa_gy,pcr
                leay    ug_fold,pcr
                bsr     upa_gl
                ldd     upa_bx,pcr      ; the path, after it
                addd    #16
                std     <r11
                lbsr    upa_base
                ldd     <rightMargin
                pshs    d
                ldd     upa_r+4,pcr
                subd    #2
                std     <rightMargin
                ldx     upa_t,pcr
                stx     <r0
                jsr     PutString
                puls    d
                std     <rightMargin
                rts
; r1H = the baseline: 2 above the bottom
upa_base        lda     upa_r,pcr
                suba    #2
                sta     <r1H
                rts
; a glyph: Y = its lines (row, from, to; $FF ends) at upa_gx, upa_gy
upa_gl          lda     ,y+
                cmpa    #$FF
                beq     upg_x
                adda    upa_gy,pcr
                sta     <r11L
                ldb     ,y+
                clra
                addd    upa_gx,pcr
                std     <r3
                ldb     ,y+
                clra
                addd    upa_gx,pcr
                std     <r4
                lda     #$FF
                pshs    y
                jsr     HorizontalLine
                puls    y
                bra     upa_gl
upg_x           rts
; X = a string -> D = its width (X kept)
upa_w           pshs    x
                ldd     #0
                pshs    d
upw_l           lda     ,x+
                beq     upw_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     upw_l
upw_x           puls    d,x,pc
upa_up          fcb     2,5,5,3,4,6,4,3,7,5,4,6,6,4,6,$FF
upa_t           fdb     0
upa_l           fdb     0
upa_r           zmb     6               ; r2H r2L, r3, r4
upa_bx          fdb     0               ; the box's right
upa_gx          fdb     0
upa_gy          fcb     0

; the theme (0.542; 0.713: the theme record, include/theme.inc, which
; Start-up loads from "TIGER Theme" and thmPtr points to). B = a field
; (TH_WIN, TH_BTN, TH_PART): RoundBox with that theme's shadow (1 the
; 1-pixel shadow, 0 none)
TH_WIN          equ     0               ; windows, the progress box
TH_BTN          equ     1               ; buttons (the calculator's keys)
TH_PART         equ     2               ; small parts: the close box, lists,
                                        ;   thumbs, small buttons, the path box
uw_rbx          ldx     thmPtr          ; (0.713) the theme record's
                beq     urx_0           ;   shadows (TH_SWIN, TH_SBTN,
                incb                    ;   TH_SPART: B + 1)
                lda     b,x
                jmp     RoundBox
urx_0           clra                    ; no theme loaded: windows and
                cmpb    #TH_PART        ;   buttons with their shadow, small
                bhs     urx_1           ;   parts without (as TIGER's)
                inca
urx_1           jmp     RoundBox


; the caller's record while a call runs (UR_ order: include/uilib.inc)
uw_ttl          fdb     0               ; UR_TTL

uw_hl                                   ; the window: r2H then r2L
uw_b            fcb     0               ; UR_B
uw_t            fcb     0               ; UR_T
uw_l            fdb     0               ; UR_L
uw_r            fdb     0               ; UR_R
uw_pg           fdb     0               ; UR_PG
uw_pgt          fcb     0               ; UR_PGT: the scroll bar's top row
uw_pgd          fcb     0               ; UR_PGD: the track's step; bit 7 held
uw_pgr          fdb     0               ; UR_PGR: its right (the frame's x)
uw_pgb          fcb     0               ; UR_PGB:   and bottom row
uw_by           fcb     0               ; UR_BY
uw_bl           fdb     0               ; UR_BL
uw_br           fdb     0               ; UR_BR
                ifne    *-uw_ttl-UR_SIZE
                error   "the record and include/uilib.inc differ"
                endc
ui_jmp          fdb     0
ui_ar           fdb     0               ; (the record's copy: where, its size)
ui_sz           fcb     0
; a list's record while a call runs (UL_ order: include/uilib.inc)
ul_x            fdb     0               ; UL_X: the frame's left
ul_y            fcb     0               ; UL_Y:   and top
ul_w            fcb     0               ; UL_W: its width
ul_rows         fcb     0               ; UL_ROWS: rows showing
ul_rh           fcb     0               ; UL_RH: a row's height
ul_tab          fdb     0               ; UL_TAB: the entries
ul_esz          fcb     0               ; UL_ESZ: an entry's size
ul_cnt          fcb     0               ; UL_CNT: how many
ul_top          fcb     0               ; UL_TOP: the first showing
ul_sel          fcb     $FF             ; UL_SEL: the selected ($FF none)
ul_flg          fcb     0               ; UL_FLG: bit 0 folders shown
ul_thy          fcb     0               ; UL_THY: the thumb's row
                ifne    *-ul_x-UL_SIZE
                error   "the list record and include/uilib.inc differ"
                endc
ud_was          fcb     0               ; UD_WAS (a drop-down list's record)
UD_KEEP         equ     *-ui_ar         ; (kept while the program draws)
ud_y            fcb     0               ; (its UL_Y and UL_ROWS meanwhile)
ud_r            fcb     0
ul_osel         fcb     0               ; (working space)
ul_ri           fcb     0
ul_ry           fcb     0
ul_gx           fcb     0
ul_gy           fcb     0
ul_tmp          zmb     34
uw_l2           fdb     0               ; (UI_PBOX, UI_PBAR: working space)
uw_pat          fcb     0
uw_tt           fdb     0
uw_p            zmb     3
uw_rm           fdb     0
uw_cn           fcb     0
uw_th           fcb     0               ; (the scroll bar: working space)
uw_tr           fcb     0
uw_q            fcb     0
uw_dv           fdb     0

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end
