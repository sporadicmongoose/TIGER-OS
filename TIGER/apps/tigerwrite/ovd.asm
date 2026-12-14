; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; edit > cut, copy, paste
;----------------------------------------------------------------------
o_gw_cut          jsr     GotoFirstMenu
                bsr     cp_go
                bcs     gcu_x
                lbra    d_seldel
gcu_x           rts

o_gw_copy         jsr     GotoFirstMenu
cp_go           tst     gw_isopen,pcr
                lbeq cpg_no
                tst     ed_sel,pcr
                lbeq cpg_no
                ldx     ed_sa,pcr       ; (a picture in it: not)
cpg_p           cmpx    ed_sb,pcr
                bhs     cpg_f
                lda     ,x
                cmpa    #$10
                lbeq cpg_no
                cmpa    #$11
                bne     cpg_p1
                leax    27,x
                bra     cpg_p
cpg_p1          cmpa    #$17
                bne     cpg_p2
                leax    3,x
cpg_p2          leax    1,x
                bra     cpg_p
cpg_f           ldx     ed_sa,pcr       ; the font in force at its start
                lbsr    fn_at
                ldd     ed_sb,pcr       ; the size: the font, then the text
                subd    ed_sa,pcr
                addd    #4
                std     cb_new,pcr
                lbsr    o_cb_free
                ldd     cb_new,pcr
                addd    #255
                tfr     a,b
                stb     cb_pg,pcr
                clr     gl_try,pcr
cpg_a           ldb     cb_pg,pcr
                jsr     mm_alloc
                bcc     cpg_c
                tst     gl_try,pcr      ; (no room: the fonts' buffer goes)
                bne     cpg_n0
                inc     gl_try,pcr
                lbsr    gf_drop
                bra     cpg_a
cpg_c           stx     cb_buf,pcr
                ldd     fa_b,pcr
                std     ,x++
                ldd     fa_b+2,pcr
                std     ,x++
                ldu     ed_sa,pcr
cpg_m           cmpu    ed_sb,pcr
                bhs     cpg_e
                lda     ,u+
                sta     ,x+
                bra     cpg_m
cpg_e           ldd     cb_new,pcr
                std     cb_len,pcr
                andcc   #$FE
                rts
cpg_n0          clr     cb_pg,pcr
cpg_no          orcc    #1
                rts

; the clipboard let go (on quit too)
o_cb_free         ldd     cb_len,pcr
                beq     cbf_x
                ldx     cb_buf,pcr
                ldb     cb_pg,pcr
                jsr     mm_rel
                ldd     #0
                std     cb_len,pcr
cbf_x           rts

o_gw_paste        jsr     GotoFirstMenu
                tst     gw_isopen,pcr
                lbeq gpa_x
                ldd     cb_len,pcr
                lbeq gpa_x
                tst     ed_sel,pcr
                beq     gpa_0
                lbsr    d_selrm
gpa_0           ldx     gw_cur,pcr      ; the font in force here, to put back
                lbsr    fn_at           ;   after (not before another font
                ldd     cb_len,pcr      ;   change or the page's end)
                std     cb_new,pcr
                ldx     gw_cur,pcr
                lda     ,x
                beq     gpa_1
                cmpa    #$17
                beq     gpa_1
                ldd     cb_new,pcr
                addd    #4
                std     cb_new,pcr
gpa_1           lbsr    ed_eot          ; room: the page's 7000 bytes, and
                tfr     x,d             ;   its buffer grown if need be
                subd    gw_buf,pcr
                addd    cb_new,pcr
                cmpd    #7000
                bhi     gpa_r
                addd    #1
                cmpa    gw_bpg,pcr
                blo     gpa_m
                lbsr    gb_grow
                bcc     gpa_1
gpa_r           clr     gw_clf,pcr      ; (no room: as it is now)
                lbra    ed_refresh
gpa_m           ldd     cb_new,pcr      ; the text from the cursor on moved
                leau    d,x             ;   up (X: the end code)
gpa_mv          lda     ,x
                sta     ,u
                cmpx    gw_cur,pcr
                beq     gpa_c
                leax    -1,x
                leau    -1,u
                bra     gpa_mv
gpa_c           ldu     cb_buf,pcr      ; the clipboard in
                ldy     cb_len,pcr
gpa_cl          lda     ,u+
                sta     ,x+
                leay    -1,y
                bne     gpa_cl
                stx     gw_cur,pcr
                ldd     cb_new,pcr
                subd    cb_len,pcr
                beq     gpa_d
                ldd     fa_b,pcr        ; the font put back
                std     ,x
                ldd     fa_b+2,pcr
                std     2,x
gpa_d           clr     gl_n,pcr
                clr     pc_n,pcr
                clr     ed_qv,pcr
                lda     #1
                sta     gw_dirty,pcr
                clr     gw_clf,pcr
                lbra    ed_refresh
gpa_x           rts

; X = a place in the page: fa_b the font change in force there ($17, the
; font's number, its style), from the page's start
fn_at           stx     sp_p,pcr
                lda     #$17
                sta     fa_b,pcr
                ldd     #9              ; (none: the system font, as drawn)
                std     fa_b+1,pcr
                clr     fa_b+3,pcr
                ldx     gw_buf,pcr
fa_l            cmpx    sp_p,pcr
                bhs     fa_x
                lda     ,x
                beq     fa_x
                cmpa    #$17
                bne     fa_1
                ldd     1,x
                std     fa_b+1,pcr
                lda     3,x
                sta     fa_b+3,pcr
                leax    4,x
                bra     fa_l
fa_1            cmpa    #$11
                bne     fa_2
                leax    27,x
                bra     fa_l
fa_2            cmpa    #$10
                bne     fa_3
                leax    5,x
                bra     fa_l
fa_3            leax    1,x
                bra     fa_l
fa_x            rts

; the selection taken out of the page, nothing drawn (a font change in it:
; the last one kept, for the text after it); the cursor where it began
d_selrm          clr     ed_sel,pcr
                clr     sd_f,pcr
                ldx     ed_sa,pcr
dsr_l           cmpx    ed_sb,pcr
                bhs     dsr_m
                lda     ,x
                cmpa    #$17
                bne     dsr_1
                ldd     ,x
                std     sd_fb,pcr
                ldd     2,x
                std     sd_fb+2,pcr
                inc     sd_f,pcr
                leax    4,x
                bra     dsr_l
dsr_1           cmpa    #$11
                bne     dsr_2
                leax    27,x
                bra     dsr_l
dsr_2           cmpa    #$10
                bne     dsr_3
                leax    5,x
                bra     dsr_l
dsr_3           leax    1,x
                bra     dsr_l
dsr_m           ldu     ed_sa,pcr
                tst     sd_f,pcr
                beq     dsr_n
                ldd     sd_fb,pcr
                std     ,u++
                ldd     sd_fb+2,pcr
                std     ,u++
dsr_n           pshs    u               ; (to the end code, with it: found
                lbsr    ed_eot          ;   as the page is read, a 0 can be
                leax    1,x             ;   part of a font change)
                stx     sd_e,pcr
                puls    u
                ldy     ed_sb,pcr
dsr_c           cmpy    sd_e,pcr
                bhs     dsr_d
                lda     ,y+
                sta     ,u+
                bra     dsr_c
dsr_d           ldx     ed_sa,pcr
                lbsr    ed_norm
                stx     gw_cur,pcr
                ldd     gl_tab,pcr      ; (begun above the window: the window
                cmpd    ed_sa,pcr       ;   from the page's top, then down to
                bls     dsr_t           ;   the cursor)
                clr     gw_top,pcr
dsr_t           clr     gl_n,pcr
                clr     pc_n,pcr
                clr     ed_qv,pcr
                lda     #1
                sta     gw_dirty,pcr
                rts

; the selection taken out and the page drawn
d_seldel         lbsr    d_selrm
                clr     gw_clf,pcr
                lbra    ed_refresh
