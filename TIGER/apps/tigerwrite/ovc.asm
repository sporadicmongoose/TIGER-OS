; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; twsel.asm (TigerWRITE 0.034; the list, 2026-11-15, item 3):
; selection, cut, copy and paste.
;
; A selection is made by dragging in the text (pressed at one place, let
; go at another) and shown inverted. ed_sa..ed_sb are its first place and
; the place after its last; the cursor stays where the button was let go.
; Typing replaces it, the delete key takes it out, an arrow or a click
; takes it off. The clipboard is in memory (pool pages), in geoWrite's
; text scrap form: the text starting with the font in force at its start
; (docs/research-geowrite-apple2.md, "Copy and paste"); a selection with a
; picture in it is not copied, as geoWrite. Pasted text has the font in
; force at the cursor put back after it.
;----------------------------------------------------------------------

; X = a place in the page: sp_i its line in the table (the lines on show),
; sp_x its column on the screen; a place above the window: the first line
; from the left, below: the last line to the right. Carry set: the table
; is not this window's (nothing shown)
sel_pt          lda     gw_top,pcr
                cmpa    gl_top,pcr
                lbne spt_no
                lda     gl_n,pcr
                lbeq spt_no
                stx     sp_p,pcr
                ldd     gl_tab,pcr
                cmpd    sp_p,pcr
                bls     spt_f
                clr     sp_i,pcr
                ldd     #1
                bra     spt_s
spt_f           ldx     gw_cur,pcr
                pshs    x
                ldx     sp_p,pcr
                stx     gw_cur,pcr
                lbsr    gl_fc
                sta     sp_i,pcr
                clr     gw_cs,pcr
                lbsr    gl_run
                clr     gw_nd,pcr
                puls    x
                stx     gw_cur,pcr
                tst     gw_cs,pcr
                bne     spt_c
                lda     gl_n,pcr
                deca
                sta     sp_i,pcr
                bra     spt_r
spt_c           ldd     gw_cx,pcr
                subd    gw_xo,pcr
                addd    gw_x0,pcr
                cmpd    #1
                bge     spt_1
                ldd     #1
spt_1           pshs    d
                ldd     gw_wr,pcr
                subd    #2
                cmpd    ,s
                puls    d
                bge     spt_s
spt_r           ldd     gw_wr,pcr
                subd    #2
spt_s           std     sp_x,pcr
                andcc   #$FE
                rts
spt_no          orcc    #1
                rts

; A = a line in the table: si_t, si_b its first and last rows
si_rows         pshs    a
                ldb     #GL_E
                mul
                leau    gl_tab,pcr
                leau    d,u
                lda     8,u
                adda    #AR_TOP
                sta     si_t,pcr
                puls    a
                inca
                cmpa    gl_n,pcr
                bhs     sir_l
                lda     GL_E+8,u
                bra     sir_b
sir_l           lda     gl_yb,pcr
sir_b           adda    #AR_TOP-1
                cmpa    #AR_BOT
                bls     sir_x
                lda     #AR_BOT
sir_x           sta     si_b,pcr
                rts

; the selection's rows inverted (on, or off again: the same rows)
sel_inv         ldx     ed_sa,pcr
                lbsr    sel_pt
                lbcs si_x
                lda     sp_i,pcr
                sta     si_a,pcr
                ldd     sp_x,pcr
                std     si_xa,pcr
                ldx     ed_sb,pcr
                lbsr    sel_pt
                lbcs si_x
                jsr     TempHideMouse
                lda     si_a,pcr
                bsr     si_rows
                ldd     si_xa,pcr
                std     <r3
                lda     si_a,pcr
                cmpa    sp_i,pcr
                bne     si_m
                ldd     sp_x,pcr        ; on one line
                subd    #1
                std     <r4
                bra     si_do
si_m            ldd     gw_wr,pcr       ; the first line to the right
                subd    #2
                std     <r4
                bsr     si_do
                lda     si_a,pcr        ; the lines between, whole
                inca
                cmpa    sp_i,pcr
                beq     si_l
                lbsr si_rows
                lda     si_t,pcr
                pshs    a
                lda     sp_i,pcr
                deca
                lbsr si_rows
                puls    a
                sta     si_t,pcr
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #2
                std     <r4
                bsr     si_do
si_l            lda     sp_i,pcr        ; the last line from the left
                lbsr si_rows
                ldd     #1
                std     <r3
                ldd     sp_x,pcr
                subd    #1
                std     <r4
si_do           ldd     <r4
                cmpd    <r3
                blt     si_x
                lda     si_t,pcr
                sta     <r2L
                lda     si_b,pcr
                sta     <r2H
                jmp     InvertRectangle
si_x            rts

; the selection's mark taken off, the cursor's put back
o_sel_off         tst     ed_sel,pcr
                beq     so_x
                lbsr    sel_inv
                clr     ed_sel,pcr
                lbra    ed_locate
so_x            rts

; the button let go (ed_dn: pressed in the text): a selection from where it
; was pressed to here, if they differ
o_ed_rel          tst     ed_dn,pcr
                beq     erl_x
                clr     ed_dn,pcr
                lda     <mouseYPos
                cmpa    #AR_TOP
                bhs     erl_1
                lda     #AR_TOP
erl_1           cmpa    #AR_BOT
                bls     erl_2
                lda     #AR_BOT
erl_2           suba    #AR_TOP
                sta     gw_hy,pcr
                ldd     <mouseXPos
                subd    gw_x0,pcr
                bpl     erl_3
                ldd     #0
erl_3           addd    gw_xo,pcr
                std     gw_hx,pcr
                clr     ed_scr,pcr
                clr     ed_full,pcr
                lbsr    ed_hit
o_ks_ext        ldx     gw_cur,pcr      ; (0.045: also the keyboard's select)
                cmpx    ed_anc,pcr
                beq     erl_x
                bhi     erl_4
                stx     ed_sa,pcr
                ldx     ed_anc,pcr
                stx     ed_sb,pcr
                bra     erl_5
erl_4           stx     ed_sb,pcr
                ldx     ed_anc,pcr
                stx     ed_sa,pcr
erl_5           lbsr    ed_uncaret
                lbsr    sel_inv
                lda     #1
                sta     ed_sel,pcr
erl_x           rts

; the selection taken out of the page, nothing drawn (a font change in it:
; the last one kept, for the text after it); the cursor where it began
o_sel_rm          clr     ed_sel,pcr
                clr     sd_f,pcr
                ldx     ed_sa,pcr
srm_l           cmpx    ed_sb,pcr
                bhs     srm_m
                lda     ,x
                cmpa    #$17
                bne     srm_1
                ldd     ,x
                std     sd_fb,pcr
                ldd     2,x
                std     sd_fb+2,pcr
                inc     sd_f,pcr
                leax    4,x
                bra     srm_l
srm_1           cmpa    #$11
                bne     srm_2
                leax    27,x
                bra     srm_l
srm_2           cmpa    #$10
                bne     srm_3
                leax    5,x
                bra     srm_l
srm_3           leax    1,x
                bra     srm_l
srm_m           ldu     ed_sa,pcr
                tst     sd_f,pcr
                beq     srm_n
                ldd     sd_fb,pcr
                std     ,u++
                ldd     sd_fb+2,pcr
                std     ,u++
srm_n           pshs    u               ; (to the end code, with it: found
                lbsr    ed_eot          ;   as the page is read, a 0 can be
                leax    1,x             ;   part of a font change)
                stx     sd_e,pcr
                puls    u
                ldy     ed_sb,pcr
srm_c           cmpy    sd_e,pcr
                bhs     srm_d
                lda     ,y+
                sta     ,u+
                bra     srm_c
srm_d           ldx     ed_sa,pcr
                lbsr    ed_norm
                stx     gw_cur,pcr
                ldd     gl_tab,pcr      ; (begun above the window: the window
                cmpd    ed_sa,pcr       ;   from the page's top, then down to
                bls     srm_t           ;   the cursor)
                clr     gw_top,pcr
srm_t           clr     gl_n,pcr
                clr     pc_n,pcr
                clr     ed_qv,pcr
                lda     #1
                sta     gw_dirty,pcr
                rts

; the selection taken out and the page drawn
o_sel_del         lbsr    sel_rm
                clr     gw_clf,pcr
                lbra    ed_refresh

;----------------------------------------------------------------------

; (0.036) the selection ed_sa..ed_sb shown again (after a style applied)
o_sel_show      lbsr    ed_uncaret
                lbsr    sel_inv
                lda     #1
                sta     ed_sel,pcr
                rts
