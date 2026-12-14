; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; ---- twpage.asm's variables and tables (TigerWRITE 0.032: kept with the
;      resident part; the code itself is let go during the File Selector)
gl_tab          rmb     GL_MAX*GL_E     ;   none), font, style, first, row
gl_n            fcb     0
gl_yb           fcb     0               ; (0.032) the row under the last
gl_i            fcb     0
gl_ok           fcb     0
gl_om           fcb     0
gl_ed           fcb     0
gl_top          fcb     $FF
gw_nd           fcb     0
gw_rfrom        fcb     0
gw_one          fcb     0               ; (0.032) one line drawn, then stop
gw_prb          fcb     0               ; (0.032) the first line on show found
pr_ls           fdb     0               ; (as a gl_tab entry, in that order)
pr_rul          fdb     0
pr_fid          fdb     0
pr_fst          fcb     0
pr_pf           fcb     0
pr_y            fcb     0
pr_h            fcb     0
pr_ok           fcb     0
gs_i            fcb     0
gs_ls           fdb     0
gs_rul          fdb     0
gs_fid          fdb     0
gs_fst          fcb     0
gs_pf           fcb     0
pcc_o           fdb     0
pc_n            fcb     0
pc_tab          rmb     PC_MAX*PC_E
gsr_h           fcb     0
gsr_n           fcb     0
gw_jls          fdb     0               ; the line's start
gw_jn           fcb     0               ; spaces to widen
gw_jt           fcb     0
gw_jq           fdb     0
gw_jr           fcb     0
gw_rul          fdb     0               ; (0.032) the ruler in force (0: none)
gw_vl           fcb     0               ; the document's record file is open
gw_y            fcb     0               ; the line's top, rows from the text's
gw_asc          fcb     0               ; its tallest font: above the baseline
gw_dsc          fcb     0               ;   and below
gw_lead         fcb     2               ; rows between lines
gw_vlead        fcb     2               ;   (the view's own)
gw_clead        fcb     2               ;   (the cursor's line's)
gw_dr           fcb     0               ; 0 measuring, 1 drawing
gw_end          fcb     0               ; the page's end was reached
gw_pcr          fcb     0               ; the line ended its paragraph
gw_pf           fcb     1               ; a paragraph's first line
gw_aln          fcb     0               ; 0 left, 1 centred, 2 right, 3 both
gw_spc          fcb     0               ; line spacing: 0 one, 1 one and a half, 2 two
gw_caln         fcb     0               ; those of the first line on show
gw_cspc         fcb     0
gw_ind          fdb     0               ; the paragraph's first-line margin
gw_ax           fdb     0               ; the line moved right by this
gw_xs           fdb     0               ; where the line began
gw_ls           fdb     0               ; the line's start in the page,
gw_pe           fdb     0               ;   its end,
gw_we           fdb     0               ;   a word's end
gw_fid          fdb     9               ; the font in force (ID word)
gw_fst          fcb     0               ;   and style
gw_lfid         fdb     9               ; those at the line's start
gw_lfst         fcb     0
; ---- twedit.asm's variables and tables (TigerWRITE 0.032: kept with the
;      resident part; the code itself is let go during the File Selector)
es_ok           fcb     0
esv_n           fcb     0
esv_a           fdb     0
esv_b           rmb     32
ed_nouc         fcb     0
ed_from         fdb     0               ; a line drawn from this place on (0:
ed_fc           fcb     0               ;   all of it); its clearing is due
ed_full         fcb     0
ed_sk           fcb     0
ed_qr           fcb     0               ; eq_core drew the line
ed_if           fdb     0
ed_rf           fcb     0
tw_on           fcb     0
tw_qh           fcb     0
tw_qt           fcb     0
tw_q            rmb     64
ed_bn           fcb     0
ed_bs           fcb     0
ed_pend         fcb     0
ed_qv           fcb     0               ; the cursor's line's start is kept:
ed_qls          fdb     0               ;   where it starts and ends,
ed_qpe          fdb     0
ed_qy           fcb     0               ;   its row, how tall,
ed_qasc         fcb     0
ed_qdsc         fcb     0
ed_qfid         fdb     0               ;   the font and style there,
ed_qfst         fcb     0
ed_qpf          fcb     0               ;   a paragraph's first line,
ed_qpcr         fcb     0               ;   its last, the page's last,
ed_qend         fcb     0
ed_qind         fdb     0               ;   the ruler: the margins, tabs
ed_qaln         fcb     0
ed_qrul         zmb     20
ed_qd           fcb     0
ed_qm           fcb     0
gw_cur          fdb     0               ; the cursor: a place in the page
gw_cs           fcb     0               ; it came on the screen, at
gw_cx           fdb     0               ;   this column of the page,
gw_cy0          fcb     0               ;   these rows of the screen
gw_cy1          fcb     0
gw_clf          fcb     0               ; its line was found:
gw_cln          fcb     0               ;   this one
gw_hit          fcb     0               ; 1 a place is looked for, 2 found
gw_hl           fcb     0               ;   (on the line being drawn)
gw_hx           fdb     0
gw_hy           fcb     0
ed_scr          fcb     0
ed_n            fcb     0
ed_t0           fcb     0
ed_p            fdb     0
ed_e            fdb     0
ebx_tab         fcb     3,25,$FC,0
                fcb     33,63,$FC,1
                fcb     71,97,$FC,2
                fcb     105,127,$FC,3
                fcb     186,196,$F3,0
                fcb     204,222,$F3,4
                fcb     230,240,$F3,8
                fcb     0
ef_and          fcb     0
ef_or           fcb     0
ef_p            fdb     0
ef_r            fdb     0
ef_old          rmb     27
ef_def          fcb     $11
                fcb     0,0
                fcb     (PGW-1)&$FF,(PGW-1)>>8
                fcb     (PGW-1)&$FF,(PGW-1)>>8,(PGW-1)&$FF,(PGW-1)>>8
                fcb     (PGW-1)&$FF,(PGW-1)>>8,(PGW-1)&$FF,(PGW-1)>>8
                fcb     (PGW-1)&$FF,(PGW-1)>>8,(PGW-1)&$FF,(PGW-1)>>8
                fcb     (PGW-1)&$FF,(PGW-1)>>8,(PGW-1)&$FF,(PGW-1)>>8
                fcb     0,0
                fcb     0
                fcb     0,0,0
ed_xm           fcb     0               ; (0.033) the page moved across
; (0.034) the selection and the clipboard (twsel.asm)
ed_sel          fcb     0               ; a selection on show
ed_sa           fdb     0               ;   its first place, the place after
ed_sb           fdb     0               ;   its last
ed_anc          fdb     0               ; where the button was pressed
ed_dn           fcb     0               ;   (in the text)
sp_p            fdb     0
sp_i            fcb     0
sp_x            fdb     0
si_a            fcb     0
si_xa           fdb     0
si_t            fcb     0
si_b            fcb     0
sd_f            fcb     0
sd_fb           fcb     0,0,0,0
sd_e            fdb     0
fa_b            fcb     0,0,0,0
cb_buf          fdb     0               ; the clipboard: its pool pages,
cb_pg           fcb     0               ;   how many, its length (0: empty)
cb_len          fdb     0
cb_new          fdb     0
; (0.037) the ruler's marks: the cursor's paragraph's ruler (0: none, the
; page's own settings), the one the marks show, the mark pressed
gw_crul         fdb     0
rl_cur          fdb     0
rl_kind         fcb     0
ed_gt           fcb     0               ; (0.038) the fonts given back once
