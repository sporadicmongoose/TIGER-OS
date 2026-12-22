; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; twedit.asm - TigerWRITE's typing (0.017): the cursor, a character put in
; or taken out of the page, the cursor moved by the arrows and by a click.
;
; The cursor (gw_cur) is a place in the page buffer, always past any
; ruler, font or picture code there, so what is typed takes the font in
; force. The page is drawn again after each key (gw_render), which notes
; where the cursor's character came on the screen (ed_mark, from pl_line)
; and, when asked (gw_hit), which character is nearest a point (pl_put):
; that is how a click and the up and down arrows find their place. A page
; that was changed is written when it is left (gw_flush) or by file >
; update.
;----------------------------------------------------------------------
; X = a place in the page: X = the first place at or after it that is not
; a code
ed_norm         lda     ,x
                cmpa    #$11
                bne     en_1
                leax    27,x
                bra     ed_norm
en_1            cmpa    #$17
                bne     en_2
                leax    4,x
                bra     ed_norm
en_2            cmpa    #$10
                bne     en_x
                leax    5,x
                bra     ed_norm
en_x            rts

; X = the page's end code
ed_eot          ldx     gw_buf,pcr
ee_l            bsr     ed_norm
                tst     ,x
                beq     ee_x
                leax    1,x
                bra     ee_l
ee_x            rts

; X = the character before the cursor; carry set: there is none
ed_prev         ldx     gw_buf,pcr
                ldu     #0
ep_l            bsr     ed_norm
                cmpx    gw_cur,pcr
                bhs     ep_e
                tfr     x,u
                leax    1,x
                bra     ep_l
ep_e            cmpu    #0
                beq     ep_n
                tfr     u,x
                andcc   #$FE
                rts
ep_n            orcc    #1
                rts

; the cursor at the page's start (a page just read)
ed_home         clr     pc_n,pcr        ; (0.032: a page read: nothing kept of
                clr     gl_n,pcr        ;   its lines)
                ldx     gw_buf,pcr
                bsr     ed_norm
                stx     gw_cur,pcr
                rts

; from pl_line, drawing: the cursor's character is at gw_x on this line
ed_mark         pshs    x
                ldd     gw_x,pcr
                std     gw_cx,pcr
                lda     gw_y,pcr
                adda    #AR_TOP
                sta     gw_cy0,pcr
                adda    gw_asc,pcr
                adda    gw_dsc,pcr
                deca
                sta     gw_cy1,pcr
                lda     #1
                sta     gw_cs,pcr
                puls    x,pc

; the cursor drawn: a line as tall as its text line, left of its character
ed_show         tst     gw_cs,pcr
                beq     es_x
                lbsr    es_rest         ; (0.032: a mark on show taken off)
                lda     gw_caln,pcr     ; (0.028: the boxes follow the
                cmpa    gw_dal,pcr      ;   cursor's paragraph)
                bne     es_b
                lda     gw_cspc,pcr
                cmpa    gw_dsp,pcr
                beq     es_0
es_b            lbsr    gw_ctl
                clr     <currentMode
es_0            ldd     gw_crul,pcr     ; (0.037: another ruler: its marks)
                cmpd    rl_cur,pcr
                beq     es_r
                std     rl_cur,pcr
                lbsr    gw_rldraw
es_r
                ldd     gw_cx,pcr
                subd    gw_xo,pcr
                blt     es_x
                addd    gw_x0,pcr
                cmpd    gw_cl,pcr
                bhi     es_x
                subd    #1
                bgt     es_1
                ldd     #1
es_1            std     <r3
                std     <r4
                lda     gw_cy0,pcr
                sta     <r2L
                lda     gw_cy1,pcr
                sta     <r2H
                lbsr    es_save         ; (inverted: taken off the same way)
es_x            rts

; the page drawn with the cursor on show: the window moved to it, down
; the page and across
ed_refresh      ldd     #0
                std     ed_from,pcr
                clr     ed_fc,pcr
                lda     gw_top,pcr
                sta     ed_t0,pcr
                lda     #40
                sta     ed_n,pcr
                lda     #1              ; (0.024: and no further down than
                sta     gl_ed,pcr       ;   the lines that changed)
                tst     gw_clf,pcr      ; (0.022: the first time from the
                beq     er_l            ;   line before the cursor's - as it
                lda     gw_cln,pcr      ;   was last drawn - down: the lines
                deca                    ;   above have not changed)
                bmi     er_l
                cmpa    gw_top,pcr
                bls     er_l
                sta     gw_rfrom,pcr
                lda     gw_rfrom,pcr    ; (0.031: the window's place found
                sta     ed_rf,pcr       ;   without drawing - gw_nd - and the
                clr     gw_rfrom,pcr    ;   page drawn once there: a line
                lda     #1              ;   down drew the window twice, or
                sta     gw_nd,pcr       ;   more, before)
er_l            lbsr    gw_render
                tst     gw_cs,pcr
                bne     er_fd
                dec     ed_n,pcr
                beq     er_f
                tst     gw_clf,pcr      ; its line is above the window: that
                beq     er_d            ;   line first; or below: a line down
                lda     gw_cln,pcr
                cmpa    gw_top,pcr
                bhs     er_d
                sta     gw_top,pcr
                bra     er_l
er_d            inc     gw_top,pcr
                bra     er_l
er_f            lda     ed_t0,pcr       ; (not found: as it was)
                sta     gw_top,pcr
                clr     gw_nd,pcr
                lbra    gw_render
er_fd           clr     gw_nd,pcr       ; drawn, once: from the cursor's line
                clr     ed_xm,pcr       ;   if the window did not move (0.033:
                bsr     er_h            ;   and across first, found without
                tst     ed_xm,pcr       ;   drawing: moved across, the text
                beq     er_f0           ;   drawn once, not twice)
                clr     gl_ed,pcr
                clr     gw_rfrom,pcr
                lbra    gw_hmove
er_f0           lda     gw_top,pcr
                cmpa    ed_t0,pcr
                bne     er_g
                lda     ed_rf,pcr
                sta     gw_rfrom,pcr
er_g            lbra    gw_render
er_h            lda     gw_view,pcr     ; across (not the TIGER 4 view: all
                cmpa    #1              ;   of its line shows)
                beq     er_x
                ldd     gw_cx,pcr
                subd    gw_xo,pcr
                bge     er_r
                ldd     gw_xo,pcr
                subd    #116
                bpl     er_s
                ldd     #0
er_s            std     gw_xo,pcr
                inc     ed_xm,pcr
                bra     er_h
er_r            addd    gw_x0,pcr
                cmpd    gw_cl,pcr
                bls     er_x
                ldd     gw_xo,pcr
                cmpd    gw_xm,pcr
                bhs     er_x
                addd    #116
                std     gw_xo,pcr
                inc     ed_xm,pcr
                bra     er_h
er_x            rts
er_hd           clr     ed_xm,pcr       ; across, if need be, and drawn there
                bsr     er_h
                tst     ed_xm,pcr
                beq     er_x
                clr     gl_ed,pcr
                clr     gw_rfrom,pcr
                lbra    gw_hmove

; the cursor to the character nearest gw_hx (a column of the page), on the
; text line at gw_hy (a row of the text area); past the last line on show:
; on that line (ed_scr set: the window a line down first, if there is more)
ed_hit          tst     ed_nouc,pcr     ; (0.032: taken off already)
                beq     eh_u
                clr     ed_nouc,pcr
                bra     eh_0
eh_u            lbsr    ed_uncaret      ; (0.022: the cursor's mark off its
                bcc     eh_0            ;   line; the place looked for with
                inc     ed_full,pcr     ;   nothing drawn; then the mark at
eh_0            lda     #1              ;   its new place - the page drawn
                sta     gw_nd,pcr       ;   only if the window had to move)
                sta     gw_hit,pcr
                tst     ed_full,pcr     ; (TigerWRITE 0.032: the line at the
                bne     eh_sl           ;   row alone, from the lines on show;
                lda     #4              ;   past the last, the window moved a
                sta     ed_n,pcr        ;   line down on the screen, gw_scroll)
eh_ft           lbsr    gl_fy
                bcc     eh_one
                tst     ed_scr,pcr
                beq     eh_lst
                dec     ed_n,pcr
                beq     eh_lst
                lda     gl_tab+GL_E+8,pcr       ; (the rows the screen moves)
                pshs    a
                lbsr    gw_scroll
                puls    a
                bcs     eh_lst
                nega
                adda    gw_hy,pcr
                sta     gw_hy,pcr
                lda     #1
                sta     gw_nd,pcr
                bra     eh_ft
eh_lst          lda     gl_yb,pcr       ; (under the last line: on it)
                beq     eh_sl
                deca
                sta     gw_hy,pcr
                lbsr    gl_fy
                bcs     eh_sl
eh_one          lbsr    gl_run
                bra     eh_x
eh_sl           lbsr    gw_render
                lda     gw_hit,pcr
                cmpa    #1
                bne     eh_x
                tst     ed_scr,pcr
                beq     eh_f
                tst     gw_more,pcr
                beq     eh_f
                inc     gw_top,pcr
                inc     ed_full,pcr
                lda     #255
                sta     gw_hy,pcr
                lbsr    gw_render
eh_f            lda     gw_y,pcr
                beq     eh_x
                deca
                sta     gw_hy,pcr
                lbsr    gw_render
eh_x            clr     gw_hit,pcr
                clr     gw_nd,pcr
                ldx     gw_cur,pcr
                lbsr    ed_norm
                stx     gw_cur,pcr
                tst     ed_full,pcr
                beq     ed_locate
                clr     ed_full,pcr
                clr     gw_clf,pcr      ; (the whole window)
                lbra    ed_refresh
; the cursor's mark at its place, nothing else drawn (the page whole if it
; is not in the window)
ed_locate       lbsr    gl_fc           ; (0.032: from its own line on show)
                bcs     elo_s
                clr     gw_cs,pcr
                lbsr    gl_run
                clr     gw_nd,pcr
                tst     gw_cs,pcr
                bne     elo_1
elo_s           lda     #1
                sta     gw_nd,pcr
                lbsr    gw_render
                clr     gw_nd,pcr
                tst     gw_cs,pcr
                bne     elo_1
                clr     gw_clf,pcr
                lbra    ed_refresh
elo_1           lbsr    ed_show
                lbra    er_hd
; X = the character before the cursor (the cursor's own if there is none)
ed_before       lbsr    ed_prev
                bcc     ebf_x
                ldx     gw_cur,pcr
ebf_x           rts
; the cursor's mark taken off: its line drawn again from the character
; before it, without it. Carry set: it could not be (nothing kept of the
; line)
ed_uncaret      tst     es_ok,pcr       ; (0.032: what it covered put back)
                beq     euc_o
                lbsr    es_rest
                andcc   #$FE
                rts
euc_o           ldx     gw_cur,pcr
                pshs    x
                bsr     ed_before
                stx     ed_from,pcr
                ldx     #0
                stx     gw_cur,pcr
                clra
                lbsr    eq_core
                puls    x
                stx     gw_cur,pcr
                tst     ed_qr,pcr
                bne     euc_ok
                orcc    #1
                rts
euc_ok          andcc   #$FE
                rts
; from pl_put (the first character from ed_from on) or at the line's end:
; the line's rows cleared from gw_x (a dot before: the cursor's mark) to
; the window's edge
ed_fclr         clr     ed_fc,pcr
                ldd     gw_x,pcr
                subd    gw_xo,pcr
                bge     efc_1
                ldd     #0
efc_1           addd    gw_x0,pcr
                tst     ed_sk,pcr       ; (a character stands just before:
                bne     efc_0           ;   its last column may be inked - the
                subd    #1              ;   cursor's mark was over it; none:
efc_0           cmpd    #1              ;   the mark was a dot to the left)
                bge     efc_2
                ldd     #1
efc_2           std     <r3
                ldd     gw_wr,pcr
                subd    #1+GW_BAR
                std     <r4
                cmpd    <r3
                blo     efc_x
                lda     gw_y,pcr
                adda    #AR_TOP
                sta     <r2L
                adda    gw_asc,pcr
                adda    gw_dsc,pcr
                adda    gw_lead,pcr
                deca
                cmpa    #AR_BOT
                bls     efc_3
                lda     #AR_BOT
efc_3           sta     <r2H
                clra
                jsr     SetPattern
                jsr     Rectangle
efc_x           rts
;----------------------------------------------------------------------
; The cursor's mark: a line a dot wide, inverted (es_save: r3 = r4 its
; column, r2L-r2H its rows; kept) and inverted again to take it off
; (es_rest) - nothing drawn again (2026-12-19: InvertRectangle, the
; Display manager's; the screen's memory is never read). es_ok is cleared
; by anything that draws over the text (gw_render, eq_core, the window
; moved on the screen).
;----------------------------------------------------------------------
es_save         jsr     TempHideMouse
                ldd     <r3
                std     esv_a,pcr
                ldd     <r2
                std     esv_b,pcr
                lda     #1
                sta     es_ok,pcr
                jmp     InvertRectangle
es_rest         tst     es_ok,pcr
                beq     esr_x
                jsr     TempHideMouse
                clr     es_ok,pcr
                ldd     <r2             ; (the caller's r2-r4 kept)
                ldx     <r3
                ldu     <r4
                pshs    d,x,u
                ldd     esv_a,pcr
                std     <r3
                std     <r4
                ldd     esv_b,pcr
                std     <r2
                jsr     InvertRectangle
                puls    d,x,u
                std     <r2
                stx     <r3
                stu     <r4
esr_x           rts

; a click in the text
ed_click        lda     <mouseYPos
                cmpa    #AR_TOP
                blo     ec_x
                cmpa    #AR_BOT
                bhi     ec_x
                suba    #AR_TOP
                sta     gw_hy,pcr
                ldd     <mouseXPos
                subd    gw_x0,pcr
                bpl     ec_1
                ldd     #0
ec_1            addd    gw_xo,pcr
                std     gw_hx,pcr
                clr     ed_scr,pcr
                clr     ed_full,pcr
                lbsr    sel_off         ; (0.034: a selection taken off, and
                lbsr    ed_hit          ;   where it was pressed kept: a
                ldx     gw_cur,pcr      ;   drag makes one, ed_rel)
                stx     ed_anc,pcr
                lda     #1
                sta     ed_dn,pcr
ec_x            rts


; (0.045, from DeskMate's Text Editor) CLEAR+UP and CLEAR+DOWN: the page's
; start and end; CLEAR+LEFT and CLEAR+RIGHT: the line's; CLEAR+I: typing
; puts characters over the ones there (overstrike) or in among them
ed_pgtop        ldb     #3              ; (in overlay L: a selection taken
                bra     enav            ;   off first, here)
ed_pgend        ldb     #6
                bra     enav
ed_lnbeg        ldb     #9
                bra     enav
ed_lnend        ldb     #12
enav            tst     gw_isopen,pcr
                beq     enx
                clr     ed_km,pcr
                pshs    b
                lbsr    sel_off
                puls    b
                lda     #OV_L
                lbra    ov_go
enx             rts
ed_ovtog        lda     ed_ovr,pcr
                eora    #1
                sta     ed_ovr,pcr
                rts
ed_ovr          fcb     0               ; 1: overstrike
; (0.045, DeskMate's way) CLEAR+M: a selection begun at the cursor, the
; arrows then making it longer or shorter; any other key ends it (a
; character then takes the selection's place, as after a drag)
ed_kmark        tst     gw_isopen,pcr
                beq     enx
                lbsr    sel_off
                lda     ed_km,pcr
                eora    #1
                sta     ed_km,pcr
                ldx     gw_cur,pcr
                stx     ed_anc,pcr
                rts
ed_km           fcb     0
ekm_a           pshs    a
                lbsr    sel_off
                puls    a
                lbsr    ek_0
                lbra    ks_ext


; (0.046, Word's way) options > show marks: a paragraph's end drawn as a
; small pilcrow, a tab as a short bar at mid-height (not printed or saved)
gw_marks        jsr     GotoFirstMenu
                lda     gw_mk,pcr
                eora    #1
                sta     gw_mk,pcr
                ldb     #' 
                tsta
                beq     gmk_1
                ldb     #'*
gmk_1           stb     mi_marks,pcr
                lbsr    gw_setview
                lbra    gw_hmove
gw_mk           fcb     0
; pl_mark: a pilcrow at gw_x; pl_mtab: a tab's bar from gw_x to Y (page x)
pl_mtab         sty     plm_s,pcr
                lda     #1
                bra     plm_0
pl_mark         clra
plm_0           sta     plm_k,pcr
                tst     gw_mk,pcr
                lbeq    plm_x
                tst     gw_dr,pcr
                lbeq    plm_x
                tst     gw_nd,pcr
                lbne    plm_x
                pshs    d,x,y
                ldd     gw_x,pcr
                subd    gw_xo,pcr
                lblt    plm_p
                addd    gw_x0,pcr
                std     <r3
                addd    #3
                cmpd    gw_cl,pcr
                bhi     plm_p
                std     <r4
                lda     gw_y,pcr
                adda    #AR_TOP
                adda    gw_asc,pcr
                tst     plm_k,pcr       ; (a tab: a bar 1 row high, mid-way)
                bne     plm_t
                deca
                sta     <r2H
                suba    #5
                sta     <r2L
                lda     #1
                jsr     SetPattern
                ldd     <r3             ; the pilcrow: its head 2 wide, 3
                addd    #1              ;   high, then its stem
                std     <r4
                lda     <r2L
                adda    #2
                pshs    a
                ldb     <r2H
                stb     ,-s
                sta     <r2H
                jsr     Rectangle
                ldd     <r4
                addd    #1
                std     <r3
                std     <r4
                puls    b
                stb     <r2H
                puls    a
                jsr     Rectangle
                bra     plm_p
plm_t           suba    #3
                sta     <r2L
                sta     <r2H
                ldd     plm_s,pcr       ; to the tab's stop, less a column
                subd    gw_xo,pcr
                addd    gw_x0,pcr
                subd    #2
                cmpd    gw_cl,pcr
                bls     plm_t1
                ldd     gw_cl,pcr
plm_t1          cmpd    <r3
                blo     plm_p
                std     <r4
                lda     #1
                jsr     SetPattern
                jsr     Rectangle
plm_p           puls    d,x,y
plm_x           rts
plm_k           fcb     0
plm_s           fdb     0


; (0.048) the status bar at the window's foot (2026-12-05): the
; page, the cursor's line on it and its column, in TIGER 4; drawn again
; only when one of them changed (from gw_tick, so after keys and clicks)
gw_stat         tst     gw_isopen,pcr
                lbeq    sbr_x
                tst     gw_cs,pcr       ; (the cursor placed)
                lbeq    sbr_x
                ldx     gw_cls,pcr      ; the column: the characters from
                ldy     #0              ;   the line's start, codes skipped
sbr_c           cmpx    gw_cur,pcr
                bhs     sbr_cd
                lda     ,x
                cmpa    #$11            ; (a ruler: 27 bytes, a picture 5, a
                bne     sbr_c1          ;   font 4)
                leax    27,x
                bra     sbr_c
sbr_c1          cmpa    #$10
                bne     sbr_c2
                leax    5,x
                bra     sbr_c
sbr_c2          cmpa    #$17
                bne     sbr_c4
                leax    4,x
                bra     sbr_c
sbr_c4          leax    1,x
                leay    1,y
                bra     sbr_c
sbr_cd          tfr     y,d
                addd    #1
                std     sbr_col,pcr
                lda     gw_page,pcr
                ldb     gw_cln,pcr
                cmpd    sbr_pl,pcr
                bne     sbr_d
                ldd     sbr_col,pcr
                cmpd    sbr_oc,pcr
                beq     sbr_x
sbr_d           lda     gw_page,pcr
                ldb     gw_cln,pcr
                std     sbr_pl,pcr
                ldd     sbr_col,pcr
                std     sbr_oc,pcr
                lbsr    sbr_frame
                leax    tiger4_rec,pcr
                stx     <r0
                jsr     LoadCharSet
                ldd     #6
                std     <r11
                leax    sbr_pg,pcr
                lbsr    sbr_str
                ldb     sbr_pl,pcr
                clra
                addd    #1
                lbsr    sbr_num
                leax    sbr_ln,pcr
                lbsr    sbr_str
                ldb     sbr_pl+1,pcr
                clra
                addd    #1
                lbsr    sbr_num
                leax    sbr_cl,pcr
                lbsr    sbr_str
                ldd     sbr_col,pcr
                lbsr    sbr_num
                jsr     UseSystemFont
sbr_x           rts
; the bar: its line and its rows cleared
sbr_frame       lda     #1
                jsr     SetPattern
                lda     #ST_LN
                ldb     #ST_LN
                bsr     sbr_rect
                clra
                jsr     SetPattern
                lda     #ST_Y
                ldb     #ST_B
sbr_rect        std     <r2
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #2
                std     <r4
                jmp     Rectangle
; X a string put at the pen (r11; D = its x when called from the start)
sbr_str         stx     <r0
                lda     #ST_B-1
                sta     <r1H
                jmp     PutString
; D a number at the pen
sbr_num         std     <r0
                lda     #ST_B-1
                sta     <r1H
                lda     #$C0            ; (left-justified, no leading zeros)
                jmp     PutDecimal
sbr_pl          fdb     $FFFF
; (0.049) repagination's cut, from overlay H to overlay M
rp_s            fdb     0
rp_rulp         fdb     0
rp_fid          fdb     0
rp_fst          fcb     0
sw_fl           fcb     0               ; text flowed on: the next page cut too
gw_cls          fdb     0               ; the cursor line's start (twpage)
sbr_oc          fdb     0
sbr_col         fdb     0
sbr_pg          fcn     "Page "
sbr_ln          fcn     "  Line "
sbr_cl          fcn     "  Col "

; (0.049, here in the tail for the resident part's room)
gw_repag        ldd     #OV_H*256+0     ; (0.049: H measures; a cut wanted,
                lbsr    ov_go           ;   M makes it)
                bcs     grp_x
                ldd     #OV_M*256+0
                lbra    ov_go
grp_x           rts

; A = a key, a document open: the arrows, the delete key, a character
ed_key          tst     ed_km,pcr       ; (0.045) selecting by keys: an
                beq     ekm_n           ;   arrow moves the selection's end
                cmpa    #KEY_LEFT
                lbeq    ekm_a
                cmpa    #KEY_RIGHT
                lbeq    ekm_a
                cmpa    #KEY_UP
                lbeq    ekm_a
                cmpa    #KEY_DOWN
                lbeq    ekm_a
                clr     ed_km,pcr
ekm_n           cmpa    #$20            ; (0.035: a word ended - a space or
                beq     ekw_h           ;   a return - for an add-on such as a
                cmpa    #$0D            ;   spell checker: twov.asm)
                bne     ekw_x
ekw_h           pshs    a
                lda     #AO_WORD
                lbsr    ao_event
                puls    a
ekw_x           tst     ed_sel,pcr      ; (0.034) a selection: a character
                beq     ek_0            ;   takes its place, the delete key
                cmpa    #KEY_DELETE     ;   takes it out, another key takes
                lbeq    sel_del         ;   it off first
                cmpa    #$0D
                beq     ek_s
                cmpa    #KEY_TAB
                beq     ek_s
                cmpa    #$20
                blo     ek_o
                cmpa    #$7E
                bhi     ek_o
ek_s            pshs    a
                lbsr    sel_rm
                puls    a
                bra     ek_0
ek_o            pshs    a
                lbsr    sel_off
                puls    a
ek_0            cmpa    #KEY_LEFT
                bne     ek_1
                lbsr    ed_prev
                lbcs    ek_x
                stx     gw_cur,pcr
                lbsr    ed_before
                stx     ed_from,pcr
                lbra    ed_step
ek_1            cmpa    #KEY_RIGHT
                bne     ek_2
                ldx     gw_cur,pcr
                lda     ,x
                lbeq    ek_x
                cmpa    #$0C
                lbeq    ek_x
                pshs    x
                lbsr    ed_before
                stx     ed_from,pcr
                puls    x
                leax    1,x
                lbsr    ed_norm
                stx     gw_cur,pcr
                lbra    ed_step
ek_2            cmpa    #KEY_UP
                bne     ek_3
                tst     gw_cs,pcr
                beq     ek_x
                lda     gw_cy0,pcr
                suba    #AR_TOP
                bne     eu_1
                tst     gw_top,pcr      ; on the first line on show: the
                beq     ek_x            ;   window a line up (0.032: the
                lbsr    ed_uncaret      ;   screen moved down a line, the
                bcs     eu_o            ;   line above drawn alone)
                lbsr    gw_scrup
                bcs     eu_o
                clr     ed_full,pcr
                lda     #1
                sta     ed_nouc,pcr
                clra
                bra     eu_2
eu_o            dec     gw_top,pcr
                lda     #1
                sta     ed_full,pcr
                clra
                bra     eu_2
eu_1            clr     ed_full,pcr
                deca
eu_2            sta     gw_hy,pcr
                ldd     gw_cx,pcr
                std     gw_hx,pcr
                clr     ed_scr,pcr
                lbra    ed_hit
ek_3            cmpa    #KEY_DOWN
                bne     ek_4
                tst     gw_cs,pcr
                beq     ek_x
                lda     gw_cy1,pcr
                suba    #AR_TOP-1
                adda    gw_clead,pcr
                sta     gw_hy,pcr
                ldd     gw_cx,pcr
                std     gw_hx,pcr
                lda     #1
                sta     ed_scr,pcr
                clr     ed_full,pcr
                lbra    ed_hit
ek_x            rts
ek_4            cmpa    #KEY_DELETE
                lbeq    ed_del
                cmpa    #$0D
                beq     ed_ins
                cmpa    #KEY_TAB
                beq     ed_ins
                cmpa    #$20
                blo     ek_x
                cmpa    #$7E
                bhi     ek_x
                tst     ed_ovr,pcr      ; (0.045) overstrike: the character
                beq     ed_ins          ;   at the cursor taken out first
                ldx     gw_cur,pcr      ;   (a letter, not a code, a return
                ldb     ,x              ;   or the page's end)
                cmpb    #$20
                blo     ed_ins
                cmpb    #$7E
                bhi     ed_ins
                pshs    a
                leax    1,x
                stx     gw_cur,pcr
                lbsr    ed_del
                puls    a
; A = a character, put in at the cursor (a full page: not)
ed_ins          pshs    a               ; (0.022: its line drawn from the
                lbsr    ed_before       ;   character before the first one
                stx     ed_if,pcr       ;   put in)
                puls    a
                clr     ed_bn,pcr       ; (0.019: the keys waiting are put in
                clr     ed_bs,pcr       ;   too, and the page drawn once for
                clr     ed_pend,pcr     ;   them all: none is lost to a draw)
ei_one          pshs    a
ei_r            lbsr    ed_eot
                tfr     x,d
                subd    gw_buf,pcr
                addd    #3
                cmpa    gw_bpg,pcr      ; (0.019: its buffer full: a bigger
                blo     ei_m            ;   one, if the page and the pool
                lbsr    gb_grow         ;   allow)
                bcc     ei_r
                tst     ed_gt,pcr       ; (0.038: no room - the fonts given
                bne     ei_rp           ;   back first, read again as the page
                inc     ed_gt,pcr       ;   is drawn - and tried again)
                lbsr    gf_drop
                ldx     #fn_desc        ;   (the Font Library too: it may lie
                jsr     md_free         ;   right after the page's pages)
                bra     ei_r
ei_rp           clr     ed_gt,pcr
                lbsr    gw_repag        ; (0.038: full - the page repaginated,
                puls    a               ;   what is below the cut on a new
                bcc     ed_ins          ;   page, the cursor with it if it
                bra     ei_done         ;   was there; then again)
ei_m            clr     ed_gt,pcr
                lda     ,x              ; from the end code down to the
                sta     1,x             ;   cursor: a place up
                cmpx    gw_cur,pcr
                beq     ei_d
                leax    -1,x
                bra     ei_m
ei_d            ldb     #1              ; (0.024: the lines below: a place on)
                lbsr    gl_adj
                puls    a
                sta     ,x+
                stx     gw_cur,pcr
                inc     ed_bn,pcr
                cmpa    #$20
                bne     ei_n
                inc     ed_bs,pcr
ei_n            lda     ed_bn,pcr
                cmpa    #100
                bhs     ei_done
                lbsr    tw_getc
                beq     ei_done
                cmpa    #$20            ; (another kind of key: after the
                blo     ei_p            ;   draw)
                cmpa    #$7E
                bls     ei_one
ei_p            sta     ed_pend,pcr
ei_done         lda     ed_bn,pcr
                beq     ei_x
                lda     #1
                sta     gw_dirty,pcr
                tst     ed_bs,pcr       ; (a space in a line's first word:
                beq     ei_q            ;   its start may fit the line above)
                ldx     gw_cur,pcr
                ldb     ed_bn,pcr
                negb
                leax    b,x
                lbsr    ed_fw
                bcc     ei_q
                lbsr    ed_refresh
                bra     ei_x
ei_q            ldx     ed_if,pcr
                stx     ed_from,pcr
                lda     ed_bn,pcr
                lbsr    ed_quick
ei_x            lda     ed_pend,pcr
                lbne    ed_key
                rts
; (0.030; the test, 2026-11-12: keys typed during a long draw were
; lost past the Kernal's 16) TigerWRITE's own queue of 64: each line drawn
; takes the keys waiting from the Kernal's (tw_drain); they are used first
; (tw_getc), and gw_key goes through them all before it returns
tw_drain        tst     tw_on,pcr       ; (only while gw_key runs: it alone
                bne     td_go           ;   goes through the queue after)
                rts
td_go           pshs    d,x,y,u
td_l            jsr     GetNextChar
                tsta
                beq     td_x
                ldb     tw_qh,pcr
                incb
                andb    #63
                cmpb    tw_qt,pcr
                beq     td_x            ; (full: that one is lost)
                pshs    b
                ldb     tw_qh,pcr
                leax    tw_q,pcr
                sta     b,x
                puls    b
                stb     tw_qh,pcr
                bra     td_l
td_x            puls    d,x,y,u,pc
; A = the next key (ours first, then the Kernal's), Z set: none
tw_getc         ldb     tw_qt,pcr
                cmpb    tw_qh,pcr
                beq     tg_k
                leax    tw_q,pcr
                lda     b,x
                incb
                andb    #63
                stb     tw_qt,pcr
                tsta
                rts
tg_k            jsr     GetNextChar
                tsta
                rts
; the character before the cursor taken out (a paragraph's end: the next
; paragraph joins this one, its own ruler gone)
ed_del          lbsr    ed_prev
                lbcs    ek_x
                stx     ed_p,pcr
                ldu     gw_cur,pcr      ; (0.022: the character before it:
                pshs    u               ;   its line is drawn from there)
                stx     gw_cur,pcr
                lbsr    ed_before
                stx     ed_if,pcr
                puls    u
                stu     gw_cur,pcr
                ldx     ed_p,pcr
                lda     ,x
                pshs    a
                ldb     #1
                bsr     ed_cut
                puls    a
                cmpa    #$0D
                bne     ed_dx
                ldx     ed_p,pcr
                lda     ,x
                cmpa    #$11
                bne     ed_dx
                ldb     #27
                bsr     ed_cut
                clr     gl_n,pcr        ; (0.024: other settings below now)
                ldx     ed_p,pcr        ; (within its line, not in a line's
                cmpx    ed_qls,pcr      ;   first word: that line alone)
                blo     ed_dx
                lbsr    ed_fw
                bcs     ed_dx
                ldx     ed_p,pcr
                lbsr    ed_norm
                stx     gw_cur,pcr
                lda     #1
                sta     gw_dirty,pcr
                ldx     ed_if,pcr
                stx     ed_from,pcr
                lda     #-1
                lbra    ed_quick
ed_dx           ldx     ed_p,pcr
                lbsr    ed_norm
                stx     gw_cur,pcr
                lda     #1
                sta     gw_dirty,pcr
                lbra    ed_refresh
; B bytes at ed_p out of the page
ed_cut          pshs    b
                ldx     ed_p,pcr        ; (0.024: the lines below: B back)
                negb
                lbsr    gl_adj
                lbsr    ed_eot
                stx     ed_e,pcr
                ldu     ed_p,pcr
                puls    b
                leay    b,u
ecu_l           lda     ,y+
                sta     ,u+
                cmpy    ed_e,pcr
                bls     ecu_l
                rts


;----------------------------------------------------------------------
; The cursor's line alone (0.018). A key that changes or moves within one
; line need not draw the page again - and must not: a page in two fonts
; that do not both fit the fonts' buffer reads them from the disk each
; time it is drawn whole. gw_render keeps how the cursor's line starts
; (ed_snap); ed_quick measures that line again and, if it still ends at
; the same place (moved by what the key put in or took out), is as tall
; and holds the cursor, draws it alone. Anything else: the page whole.
;----------------------------------------------------------------------
ed_snap         ldx     gw_ls,pcr
                stx     ed_qls,pcr
                ldx     gw_pe,pcr
                stx     ed_qpe,pcr
                lda     gw_y,pcr
                sta     ed_qy,pcr
                lda     gw_asc,pcr
                sta     ed_qasc,pcr
                lda     gw_dsc,pcr
                sta     ed_qdsc,pcr
                ldd     gw_lfid,pcr
                std     ed_qfid,pcr
                lda     gw_lfst,pcr
                sta     ed_qfst,pcr
                lda     gw_pf,pcr
                sta     ed_qpf,pcr
                lda     gw_pcr,pcr
                sta     ed_qpcr,pcr
                lda     gw_end,pcr
                sta     ed_qend,pcr
                ldd     gw_ind,pcr
                std     ed_qind,pcr
                lda     gw_aln,pcr
                sta     ed_qaln,pcr
                leax    gw_left,pcr
                leau    ed_qrul,pcr
                ldb     #20
esn_l           lda     ,x+
                sta     ,u+
                decb
                bne     esn_l
                lda     #1
                sta     ed_qv,pcr
                rts

; carry set: the cursor's line is not its paragraph's first and there is
; no space between its start and X
ed_fw           tst     ed_qv,pcr
                beq     efw_y
                tst     ed_qpf,pcr
                bne     efw_n
                stx     ed_e,pcr
                ldx     ed_qls,pcr
efw_l           cmpx    ed_e,pcr
                bhs     efw_y
                lda     ,x+
                cmpa    #$20
                bne     efw_l
efw_n           andcc   #$FE
                rts
efw_y           orcc    #1
                rts

; A = how many bytes the key put in at the cursor (-1: took out)
ed_quick        ldx     gw_cur,pcr      ; (the cursor before the line: not)
                cmpx    ed_qls,pcr
                lblo    ed_refresh
                bsr     eq_core
                lbcc    er_hd           ; (the window across, if need be)
                lbra    ed_refresh
; the cursor moved a place (ed_from set): its line's end drawn again; the
; cursor on another line now: its mark put there
ed_step         tst     es_ok,pcr       ; (0.032: the mark taken off as it
                beq     est_o           ;   was put on, and put at the new
                lbsr    es_rest         ;   place from its own line)
                ldd     #0
                std     ed_from,pcr
                lbra    ed_locate
est_o           clra
                bsr     eq_core
                lbcc    er_hd
                tst     ed_qr,pcr
                lbne    ed_locate
                lbra    ed_refresh
; A = how many bytes were put in (or, less than 0, taken out) before the
; line's end: the line measured and, if it still ends where it did, drawn
; (from ed_from on, if that is set and the line is set left). Carry
; clear: drawn, the cursor on it. Carry set: ed_qr 0, not drawn; ed_qr 1,
; drawn, the cursor not on it.
eq_core         sta     ed_qd,pcr
                clr     ed_qr,pcr
                lda     gw_more,pcr
                sta     ed_qm,pcr
                tst     ed_qv,pcr
                lbeq    eq_no
                tst     ed_qaln,pcr     ; (centred or set right: all of it
                beq     eq_m            ;   moves)
                ldd     #0
                std     ed_from,pcr
eq_m            lbsr    eq_set
                clr     gw_dr,pcr
                clr     gw_pcr,pcr
                clr     gw_end,pcr
                lbsr    pl_start
                lbsr    pl_line
                lbsr    pl_ax
                ldb     ed_qd,pcr       ; ends where it did?
                sex
                addd    ed_qpe,pcr
                cmpd    gw_pe,pcr
                lbne    eq_no
                lda     gw_asc,pcr
                cmpa    ed_qasc,pcr
                lbne    eq_no
                lda     gw_dsc,pcr
                cmpa    ed_qdsc,pcr
                lbne    eq_no
                lda     gw_pcr,pcr
                cmpa    ed_qpcr,pcr
                lbne    eq_no
                lda     gw_end,pcr
                cmpa    ed_qend,pcr
                lbne    eq_no
                clr     es_ok,pcr       ; (0.032: the line drawn over)
                ldd     ed_from,pcr
                beq     eq_all
                lda     #1              ; (cleared when ed_from is reached)
                sta     ed_fc,pcr
                bra     eq_d
eq_all          clra                    ; its rows cleared, and drawn
                jsr     SetPattern
                lda     gw_y,pcr
                adda    #AR_TOP
                sta     <r2L
                adda    gw_asc,pcr
                adda    gw_dsc,pcr
                adda    gw_lead,pcr
                deca
                cmpa    #AR_BOT
                bls     eq_b
                lda     #AR_BOT
eq_b            sta     <r2H
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #1+GW_BAR
                std     <r4
                jsr     Rectangle
eq_d            clr     ed_sk,pcr
                lbsr    eq_set
                lda     #1
                sta     gw_dr,pcr
                clr     gw_cs,pcr
                lbsr    pl_start
                ldd     gw_x,pcr
                addd    gw_ax,pcr
                std     gw_x,pcr
                lbsr    pl_line
                tst     ed_fc,pcr       ; (ed_from at the line's end)
                beq     eq_e
                lbsr    ed_fclr
eq_e            jsr     UseSystemFont
                clr     <currentMode
                lda     ed_qm,pcr
                sta     gw_more,pcr
                ldd     #0
                std     ed_from,pcr
                lda     #1
                sta     ed_qr,pcr
                ldx     gw_pe,pcr
                stx     ed_qpe,pcr
                tst     gw_cs,pcr       ; (the cursor is on another line)
                beq     eq_c
                lbsr    ed_show
                andcc   #$FE
                rts
eq_no           lda     ed_qm,pcr
                sta     gw_more,pcr
                ldd     #0
                std     ed_from,pcr
                clr     ed_fc,pcr
eq_c            orcc    #1
                rts
; the line's start as kept
eq_set          leax    ed_qrul,pcr
                leau    gw_left,pcr
                ldb     #20
eqs_l           lda     ,x+
                sta     ,u+
                decb
                bne     eqs_l
                ldd     ed_qind,pcr
                std     gw_ind,pcr
                lda     ed_qaln,pcr
                sta     gw_aln,pcr
                lda     ed_qy,pcr
                sta     gw_y,pcr
                lda     ed_qpf,pcr
                sta     gw_pf,pcr
                ldd     ed_qfid,pcr
                std     gw_fid,pcr
                std     gw_lfid,pcr
                lda     ed_qfst,pcr
                sta     gw_fst,pcr
                sta     gw_lfst,pcr
                lbsr    pl_font
                ldx     ed_qls,pcr
                stx     gw_ls,pcr
                stx     gw_p,pcr
                rts

;----------------------------------------------------------------------
; The boxes under the menus clicked (0.028; the TODO, as geoWrite's):
; LEFT, CENTER, RIGHT, FULL and the spacing 1, 1.5, 2 set for the cursor's
; paragraph. A paragraph's settings are its ruler (27 bytes, code $11, at
; its start; one ruler holds until the next): the paragraph without one
; gets a copy of the ruler in force there, and the paragraph after it, if
; it has none, a copy of the old one, so that only this paragraph changes.
; Byte 23 of a ruler: bits 0-1 the alignment, bits 2-3 the spacing.
;----------------------------------------------------------------------

; (0.050, in the tail: the part that stays is full)
; (0.050) A = an overlay, B = its entry: run, then the overlay that asked
; read back (an overlay can call another and go on); the carry kept
ov_call         pshs    d
                lda     ov_cur,pcr
                pshs    a
                ldd     1,s
                lbsr    ov_go
                puls    a
                leas    2,s
                pshs    cc
                cmpa    ov_cur,pcr
                beq     ovc_x
                lbsr    ov_load
ovc_x           puls    cc,pc
gw_print        ldd     #OV_N*256+0     ; (0.050) file > print
                lbra    ov_go
