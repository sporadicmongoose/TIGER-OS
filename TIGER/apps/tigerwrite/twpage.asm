; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; twpage.asm - TigerWRITE's page drawing and its fonts (0.012).
;
; gw_render draws the page a line at a time, each line twice over: first
; measured (where it breaks, how tall its tallest font stands and hangs,
; how wide it is), then drawn on that baseline, moved right if its
; paragraph is centred or set right. As geoWrite measures a line
; (docs/research-geowrite-apple2.md): the ruler's margins, the paragraph's
; first-line margin, tabs to the ruler's stops, the break after the last
; word that fits.
;
; The views (gw_view): 0 draft, the system font whatever the document
; names; 1 64 columns, TIGER 4, the screen's width for margins; 2 page,
; the document's own fonts and styles (the fonts: gf_use, below).
;----------------------------------------------------------------------
AR_TOP          equ     PG_TOP+RL_H+CT_H+2 ; the text's first row (0.016: a row
AR_BOT          equ     177             ;   clear of the line above, and of
                                        ;   the frame below;
                                        ;   0.048: 188 before the status bar)
ST_LN           equ     179             ; (0.048) the status bar: its line,
ST_Y            equ     180             ;   its rows (2026-12-05)
ST_B            equ     188

; (0.022, only what changed drawn again. gw_nd set: nothing is
; drawn - the pass finds the cursor, or the place of a click. gw_rfrom not
; 0: the lines before that one are left as they are on the screen, the
; rest cleared and drawn; it is for one call.)
gw_render       tst     gw_nd,pcr
                bne     grn_nc
                tst     gw_rfrom,pcr
                bne     grn_nc
                clr     gw_caln,pcr     ; (0.023: the window is not cleared
                clr     gw_cspc,pcr     ;   first: each line's rows are, as it
                                        ;   is drawn, and what is left under
                                        ;   the last - as geoWrite 64 does it,
                                        ;   seen in VICE, 2026-11-11)
grn_nc          tst     gw_nd,pcr       ; (0.032: the cursor's kept bytes are
                bne     grn_n0          ;   drawn over)
                clr     es_ok,pcr
                clr     ed_sel,pcr      ; (0.034: and a selection's mark)
grn_n0          lda     gw_more,pcr     ; (0.024: the lines' table, see gl_tab)
                sta     gl_om,pcr
                clr     gl_i,pcr
                clr     gl_ok,pcr
                tst     gw_nd,pcr
                bne     grn_g
                lda     gw_top,pcr
                cmpa    gl_top,pcr
                bne     grn_h
                tst     gl_ed,pcr       ; (only a key's draw stops early)
                beq     grn_h
                inc     gl_ok,pcr
grn_h           sta     gl_top,pcr
                clr     gl_ed,pcr
grn_g           clr     gw_line,pcr
                clr     gw_more,pcr
                clr     gw_cs,pcr       ; (0.017: the cursor not yet seen)
                clr     ed_qv,pcr
                clr     gw_clf,pcr
                clr     gw_hl,pcr
                clr     gw_y,pcr
                clr     gw_end,pcr
                lbsr    gr_defs
                ldd     #9              ; the system font until the page says
                std     gw_fid,pcr
                clr     gw_fst,pcr
                lbsr    pl_font
                lda     #1
                sta     gw_pf,pcr
                lbsr    gr_start        ; (TigerWRITE 0.032: from a line kept)
rl_lp           ldx     gw_p,pcr        ; a ruler: only at a paragraph's start
                lda     ,x
                cmpa    #$11
                bne     rl_1
                lbsr    pl_ruler
                bra     rl_lp
rl_1            stx     gw_ls,pcr       ; the line: measured
                lbsr    pc_rec          ; (0.032: a checkpoint every 8 lines)
                ldd     gw_fid,pcr
                std     gw_lfid,pcr
                lda     gw_fst,pcr
                sta     gw_lfst,pcr
                clr     gw_dr,pcr
                clr     gw_pcr,pcr
                lbsr    pl_start
                lbsr    pl_line
                lbsr    pl_ax
                ldx     gw_cur,pcr      ; (0.017: the cursor's line noted,
                cmpx    gw_ls,pcr       ;   on show or not)
                blo     rl_c0
                cmpx    gw_pe,pcr
                blo     rl_c1
                bne     rl_c0
                tst     gw_end,pcr
                beq     rl_c0
rl_c1           lda     gw_aln,pcr      ; (0.028: the boxes show the
                sta     gw_caln,pcr     ;   cursor's paragraph)
                ldx     gw_rul,pcr      ; (0.037: and its ruler, for the
                stx     gw_crul,pcr     ;   ruler's marks)
                lda     gw_spc,pcr
                sta     gw_cspc,pcr
                lda     gw_lead,pcr     ;   (and its rows under it: DOWN)
                sta     gw_clead,pcr
                lda     gw_line,pcr
                sta     gw_cln,pcr
                ldx     gw_ls,pcr       ; (0.048: its start, for the status
                stx     gw_cls,pcr      ;   bar's column)
                lda     #1
                sta     gw_clf,pcr
rl_c0           lda     gw_line,pcr     ; above the window: not drawn
                cmpa    gw_top,pcr
                lblo    rl_sk
                tst     gw_prb,pcr      ; (0.032: only the first line on show
                lbne    rl_prb          ;   looked for: gw_scrup)
                lda     gw_y,pcr        ; no room left for it: more below
                adda    gw_asc,pcr
                lbcs    rl_more
                adda    gw_dsc,pcr
                lbcs    rl_more
                adda    #AR_TOP
                lbcs    rl_more
                cmpa    #AR_BOT+1
                lbhi    rl_more
                tst     gw_nd,pcr       ; (0.024: where the line starts and
                bne     rl_t9           ;   its row kept; a line below the
                ldb     gl_i,pcr        ;   cursor's that starts where it did,
                cmpb    #GL_MAX         ;   on the row it did: it and all
                bhs     rl_t9           ;   below it are as they stand)
                lda     #GL_E
                mul
                leau    gl_tab,pcr
                leau    d,u
                tst     gl_ok,pcr
                beq     rl_t1
                ldb     gl_i,pcr
                cmpb    gl_n,pcr
                bhs     rl_t1
                tst     gw_clf,pcr
                beq     rl_t1
                lda     gw_line,pcr
                cmpa    gw_cln,pcr
                bls     rl_t1
                ldx     gw_ls,pcr
                cmpx    ,u
                bne     rl_t1
                lda     gw_y,pcr
                cmpa    8,u
                lbeq    rl_stop
rl_t1           ldx     gw_ls,pcr       ; (0.032: and how the line starts:
                stx     ,u              ;   its ruler, font, style, whether it
                ldx     gw_rul,pcr      ;   is its paragraph's first - a line
                stx     2,u             ;   on show gone over alone, gl_run,
                ldd     gw_lfid,pcr     ;   or drawn from, gr_start)
                std     4,u
                lda     gw_lfst,pcr
                sta     6,u
                lda     gw_pf,pcr
                sta     7,u
                lda     gw_y,pcr
                sta     8,u
                inc     gl_i,pcr
rl_t9           lda     gw_rfrom,pcr    ; (0.022: a line before the first to
                beq     rl_dr           ;   draw: left as it is; that one:
                cmpa    gw_line,pcr     ;   the window cleared from it down)
                lbhi    rl_h1
                bne     rl_dr
rl_dr           tst     gw_nd,pcr       ; (0.023: its rows cleared)
                bne     rl_dc
                lda     gw_y,pcr
                adda    gw_asc,pcr
                adda    gw_dsc,pcr
                adda    gw_lead,pcr
                adda    #AR_TOP-1
                lbsr    gr_clr
rl_dc           tst     gw_y,pcr        ; (the first line on show: its
                bne     rl_nf           ;   paragraph's settings, for the
                lda     gw_aln,pcr      ;   boxes under the ruler)
                sta     gw_caln,pcr
                ldx     gw_rul,pcr      ; (0.037: and its ruler, for the
                stx     gw_crul,pcr     ;   ruler's marks)
                lda     gw_spc,pcr
                sta     gw_cspc,pcr
rl_nf           tst     gw_clf,pcr      ; (0.018: the cursor's line, drawn:
                beq     rl_nq           ;   how it starts kept, to draw it
                lda     gw_cln,pcr      ;   alone after a key - ed_quick)
                cmpa    gw_line,pcr
                bne     rl_nq
                lbsr    ed_snap
rl_nq           ldd     gw_lfid,pcr     ; drawn: from its start again
                std     gw_fid,pcr
                lda     gw_lfst,pcr
                sta     gw_fst,pcr
                lbsr    pl_font
                ldx     gw_ls,pcr
                stx     gw_p,pcr
                lda     #1
                sta     gw_dr,pcr
                lbsr    pl_start
                ldd     gw_x,pcr
                addd    gw_ax,pcr
                std     gw_x,pcr
                lda     gw_hit,pcr      ; (0.017: a place looked for on
                cmpa    #1              ;   this line, if it reaches the
                bne     rl_h0           ;   row asked)
                lda     gw_y,pcr
                adda    gw_asc,pcr
                adda    gw_dsc,pcr
                adda    gw_lead,pcr
                cmpa    gw_hy,pcr
                bls     rl_h0
                inc     gw_hl,pcr
rl_h0           lbsr    pl_line
                tst     gw_hl,pcr       ; (right of all its characters: the
                beq     rl_h1           ;   line's end)
                clr     gw_hl,pcr
                lda     #2
                sta     gw_hit,pcr
                ldx     gw_pe,pcr
                tst     gw_pcr,pcr
                beq     rl_h2
                leax    -1,x
rl_h2           stx     gw_cur,pcr
rl_h1           tst     gw_one,pcr      ; (0.032: one line alone: the rest as
                lbne    rl_one          ;   it is on the screen)
                lbsr    tw_drain        ; (0.030: no key lost to a long draw)
                lda     gw_y,pcr
                adda    gw_asc,pcr
                adda    gw_dsc,pcr
                adda    gw_lead,pcr
                sta     gw_y,pcr
rl_sk           inc     gw_line,pcr
                lda     gw_pcr,pcr      ; (after a line end: a paragraph's
                sta     gw_pf,pcr       ;   first line next)
                ldx     gw_pe,pcr
                stx     gw_p,pcr
                tst     gw_end,pcr
                lbeq    rl_lp
                bra     rl_x
rl_more         inc     gw_more,pcr
rl_x            jsr     UseSystemFont
                clr     <currentMode
                tst     gw_nd,pcr
                bne     rl_xx
                lda     gl_i,pcr
                sta     gl_n,pcr
                lda     gw_y,pcr        ; (0.032: the last line's foot)
                sta     gl_yb,pcr
                lda     #AR_BOT         ; (0.023: under the last line)
                lbsr    gr_clr
                tst     gw_rfrom,pcr
                bne     rl_xc
                lbsr    gw_pbox         ; (where the view is on the page)
                lbsr    gw_ctl          ; (the cursor's paragraph's settings)
rl_xc           clr     gw_rfrom,pcr
                lbra    ed_show         ; (0.017: the cursor)
rl_xx           rts
rl_one          clr     gw_one,pcr
rl_stop         lda     gl_om,pcr       ; (the rest is on the screen)
                sta     gw_more,pcr
                jsr     UseSystemFont
                clr     <currentMode
                bra     rl_xc
; The lines on show as last drawn (0.024): where each starts in the page
; and its row. A key's draw goes from the cursor's line down; it stops at
; the first line that starts where it did on the row it did - nothing
; below it has changed. Every change to the page moves the table's places
; (gl_adj); a change that is not plain text in or out empties it (gl_n).
GL_MAX          equ     24
GL_E            equ     9               ; (0.032) an entry: start, ruler (0
; the places after X: B more (less, B below 0)
gl_adj          pshs    d,x,y,u
                lbsr    pc_cut          ; (0.032: the checkpoints from here)
                leau    gl_tab,pcr
                lda     gl_n,pcr
                beq     gla_x
                sex
                tfr     d,y             ; (A lost: counted again)
                lda     gl_n,pcr
gla_l           cmpx    ,u
                bhs     gla_r
                pshs    a
                tfr     y,d
                addd    ,u
                std     ,u
                puls    a
gla_r           cmpx    2,u             ; (its ruler, if after the place)
                bhs     gla_n
                pshs    a
                tfr     y,d
                addd    2,u
                std     2,u
                puls    a
gla_n           leau    GL_E,u
                deca
                bne     gla_l
gla_x           puls    d,x,y,u,pc
; the text area's rows from gw_y's to row A (the window's last at most)
; cleared
gr_clr          cmpa    #AR_BOT
                bls     grc_1
                lda     #AR_BOT
grc_1           sta     <r2H
                lda     gw_y,pcr
                adda    #AR_TOP
                bcs     grc_x
                cmpa    <r2H
                bhi     grc_x
                sta     <r2L
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #1+GW_BAR
                std     <r4
                clra
                jsr     SetPattern
                jmp     Rectangle
grc_x           rts
; (0.032) the first line on show, found (gw_prb): how it starts, how tall
rl_prb          ldx     gw_ls,pcr
                stx     pr_ls,pcr
                ldx     gw_rul,pcr
                stx     pr_rul,pcr
                ldd     gw_lfid,pcr
                std     pr_fid,pcr
                lda     gw_lfst,pcr
                sta     pr_fst,pcr
                lda     gw_pf,pcr
                sta     pr_pf,pcr
                lda     gw_asc,pcr
                adda    gw_dsc,pcr
                adda    gw_lead,pcr
                sta     pr_h,pcr
                lda     #1
                sta     pr_ok,pcr
                lbra    rl_x

;----------------------------------------------------------------------
; (TigerWRITE 0.032; 2026-11-14, the
; first the speed) The page's settings where it starts (gr_defs); where a
; draw starts (gr_start): at a line on show kept in gl_tab when it is asked
; to draw from one (gw_rfrom), else at the last checkpoint (pc_tab) at or
; above the window's first line and the cursor's, not the page's start.
; Checkpoints: every 8th line's start and the settings there, as offsets
; in the page (its buffer may move), kept until the page changes before
; them (pc_cut, from gl_adj).
;----------------------------------------------------------------------
gr_defs         ldd     #0
                std     gw_left,pcr
                std     gw_ind,pcr
                std     gw_rul,pcr
                clr     gw_aln,pcr
                clr     gw_spc,pcr
                ldd     #PGW-1
                std     gw_right,pcr
                leax    gw_tabs,pcr
                ldb     #8
grd_t           ldu     #PGW-1
                stu     ,x++
                decb
                bne     grd_t
                lbra    gr_v64

gr_start        ldx     gw_buf,pcr
                stx     gw_p,pcr
                lda     gw_rfrom,pcr    ; a line on show, kept
                beq     gs_c
                tst     gw_nd,pcr
                bne     gs_c
                lda     gw_top,pcr
                cmpa    gl_top,pcr
                bne     gs_c
                lda     gw_rfrom,pcr
                suba    gw_top,pcr
                bcs     gs_c
                cmpa    gl_n,pcr
                bhs     gs_c
                sta     gl_i,pcr
                ldb     #GL_E
                mul
                leau    gl_tab,pcr
                leau    d,u
                lda     gw_rfrom,pcr
                sta     gw_line,pcr
                lda     8,u
                sta     gw_y,pcr
                bra     gs_e
gs_c            lda     pc_n,pcr        ; a checkpoint
                lbeq    gs_x
                lda     gw_top,pcr
                lsra
                lsra
                lsra
                cmpa    pc_n,pcr
                blo     gs_k
                lda     pc_n,pcr
                deca
gs_k            tsta                    ; (the first is the page's start)
                lbeq    gs_x
                sta     gs_i,pcr
                ldb     #PC_E
                mul
                leau    pc_tab,pcr
                leau    d,u
                ldd     ,u              ; (not past the cursor: its line is
                addd    gw_buf,pcr      ;   looked for from above it)
                cmpd    gw_cur,pcr
                bls     gs_ok
                lda     gs_i,pcr
                deca
                bra     gs_k
gs_ok           lda     gs_i,pcr
                lsla
                lsla
                lsla
                sta     gw_line,pcr
                ldd     ,u              ; (offsets: into places)
                addd    gw_buf,pcr
                std     gs_ls,pcr
                ldd     2,u
                cmpd    #$FFFF
                beq     gs_nr
                addd    gw_buf,pcr
                bra     gs_r
gs_nr           ldd     #0
gs_r            std     gs_rul,pcr
                ldd     4,u
                std     gs_fid,pcr
                lda     6,u
                sta     gs_fst,pcr
                lda     7,u
                sta     gs_pf,pcr
                bra     gs_set
gs_e            ldd     ,u              ; (a gl_tab entry, U: places as they are)
                std     gs_ls,pcr
                ldd     2,u
                std     gs_rul,pcr
                ldd     4,u
                std     gs_fid,pcr
                lda     6,u
                sta     gs_fst,pcr
                lda     7,u
                sta     gs_pf,pcr
; the settings in gs_*: in force, the line at gs_ls next
gs_set          ldx     gs_rul,pcr
                beq     gss_1
                lbsr    pl_ruler
gss_1           ldd     gs_fid,pcr
                std     gw_fid,pcr
                lda     gs_fst,pcr
                sta     gw_fst,pcr
                lbsr    pl_font
                lda     gs_pf,pcr
                sta     gw_pf,pcr
                ldx     gs_ls,pcr
                stx     gw_p,pcr
gs_x            rts

; at a line's start (rl_1): every 8th line's kept, if it is the next one
PC_S            equ     8
PC_E            equ     8
PC_MAX          equ     24
pc_rec          lda     gw_line,pcr
                bita    #PC_S-1
                bne     pcr_x
                lsra
                lsra
                lsra
                cmpa    pc_n,pcr
                bne     pcr_x
                cmpa    #PC_MAX
                bhs     pcr_x
                inc     pc_n,pcr
                ldb     #PC_E
                mul
                leau    pc_tab,pcr
                leau    d,u
                ldd     gw_ls,pcr
                subd    gw_buf,pcr
                std     ,u
                ldd     gw_rul,pcr
                beq     pcr_n
                subd    gw_buf,pcr
                bra     pcr_r
pcr_n           ldd     #$FFFF
pcr_r           std     2,u
                ldd     gw_fid,pcr
                std     4,u
                lda     gw_fst,pcr
                sta     6,u
                lda     gw_pf,pcr
                sta     7,u
pcr_x           rts
; X = a place the page changes at: the checkpoints from there on gone, and
; the one before it too unless a space or a paragraph's end lies between
; its line's start and the place (a change in a line's first word can
; move the line's start up)
pc_cut          pshs    d,x,y,u
                tfr     x,d
                subd    gw_buf,pcr
                std     pcc_o,pcr
                leau    pc_tab,pcr
                clrb
pcc_l           cmpb    pc_n,pcr
                bhs     pcc_e
                ldx     ,u
                cmpx    pcc_o,pcr
                bhs     pcc_e
                leau    PC_E,u
                incb
                bra     pcc_l
pcc_e           tstb
                beq     pcc_s
                ldd     -PC_E,u         ; (B kept on the stack)
                pshs    b
                addd    gw_buf,pcr
                tfr     d,x
                ldd     pcc_o,pcr
                addd    gw_buf,pcr
                std     pcc_o,pcr
                puls    b
pcc_w           cmpx    pcc_o,pcr
                bhs     pcc_d
                lda     ,x+
                cmpa    #$20
                beq     pcc_s
                cmpa    #$0D
                beq     pcc_s
                bra     pcc_w
pcc_d           decb
pcc_s           stb     pc_n,pcr
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; gl_run (0.032): A = a line on show (its place in gl_tab), gone over alone
; as gw_render goes over it, nothing drawn: measured, the cursor's line
; noted (gw_clf ..., ed_snap), the cursor's place found (ed_mark: gw_cs),
; or the place asked for (gw_hit 1, gw_hx, gw_hy). One line in place of
; the whole window, for a click, the arrows, the cursor put on show.
;----------------------------------------------------------------------
gl_run          sta     gs_i,pcr
                ldb     #GL_E
                mul
                leau    gl_tab,pcr
                leau    d,u
                lda     gs_i,pcr
                adda    gw_top,pcr
                sta     gw_line,pcr
                lda     8,u
                sta     gw_y,pcr
                pshs    u
                lbsr    gr_defs
                puls    u
                lbsr    gs_e
                ldx     gw_p,pcr        ; measured (as rl_1)
                stx     gw_ls,pcr
                ldd     gw_fid,pcr
                std     gw_lfid,pcr
                lda     gw_fst,pcr
                sta     gw_lfst,pcr
                clr     gw_dr,pcr
                clr     gw_pcr,pcr
                clr     gw_end,pcr
                lbsr    pl_start
                lbsr    pl_line
                lbsr    pl_ax
                ldx     gw_cur,pcr      ; the cursor's line? (as rl_c0)
                cmpx    gw_ls,pcr
                blo     glr_n
                cmpx    gw_pe,pcr
                blo     glr_c
                bne     glr_n
                tst     gw_end,pcr
                beq     glr_n
glr_c           lda     gw_aln,pcr
                sta     gw_caln,pcr
                ldx     gw_rul,pcr      ; (0.037: and its ruler, for the
                stx     gw_crul,pcr     ;   ruler's marks)
                lda     gw_spc,pcr
                sta     gw_cspc,pcr
                lda     gw_lead,pcr
                sta     gw_clead,pcr
                lda     gw_line,pcr
                sta     gw_cln,pcr
                ldx     gw_ls,pcr       ; (0.048: its start, for the status
                stx     gw_cls,pcr      ;   bar's column)
                lda     #1
                sta     gw_clf,pcr
                lbsr    ed_snap
glr_n           lda     #1              ; gone over as drawn, nothing drawn
                sta     gw_nd,pcr
                ldd     gw_lfid,pcr
                std     gw_fid,pcr
                lda     gw_lfst,pcr
                sta     gw_fst,pcr
                lbsr    pl_font
                ldx     gw_ls,pcr
                stx     gw_p,pcr
                lda     #1
                sta     gw_dr,pcr
                lbsr    pl_start
                ldd     gw_x,pcr
                addd    gw_ax,pcr
                std     gw_x,pcr
                lda     gw_hit,pcr
                cmpa    #1
                bne     glr_0
                lda     gw_y,pcr
                adda    gw_asc,pcr
                adda    gw_dsc,pcr
                adda    gw_lead,pcr
                cmpa    gw_hy,pcr
                bls     glr_0
                inc     gw_hl,pcr
glr_0           lbsr    pl_line
                tst     gw_hl,pcr       ; (right of its characters: its end)
                beq     glr_1
                clr     gw_hl,pcr
                lda     #2
                sta     gw_hit,pcr
                ldx     gw_pe,pcr
                tst     gw_pcr,pcr
                beq     glr_2
                leax    -1,x
glr_2           stx     gw_cur,pcr
glr_1           jsr     UseSystemFont
                clr     <currentMode
                rts

; the line on show at row gw_hy: A = its place in gl_tab; carry set: none
; (the table not this window's, or the row under the last line)
gl_fy           lda     gw_top,pcr
                cmpa    gl_top,pcr
                bne     gfy_no
                lda     gl_n,pcr
                beq     gfy_no
                ldb     gl_yb,pcr       ; B: the foot of the line looked at
gfy_l           deca
                bmi     gfy_no
                pshs    a,b
                ldb     #GL_E
                mul
                leau    gl_tab,pcr
                leau    d,u
                puls    a,b
                pshs    b
                ldb     8,u
                cmpb    gw_hy,pcr
                bhi     gfy_nx          ; (starts below the row)
                puls    b
                cmpb    gw_hy,pcr       ; (ends above it: under the last)
                bls     gfy_no
                andcc   #$FE
                rts
gfy_nx          puls    b
                ldb     8,u
                bra     gfy_l
gfy_no          orcc    #1
                rts
; the line on show holding the cursor: A = its place in gl_tab; carry set:
; none (it may still be past the last: gl_run says, gw_cs)
gl_fc           lda     gw_top,pcr
                cmpa    gl_top,pcr
                bne     gfc_no
                lda     gl_n,pcr
                beq     gfc_no
gfc_l           deca
                bmi     gfc_no
                pshs    a
                ldb     #GL_E
                mul
                leau    gl_tab,pcr
                ldd     d,u
                cmpd    gw_cur,pcr
                puls    a
                bhi     gfc_l
                andcc   #$FE
                rts
gfc_no          orcc    #1
                rts

; (0.032) the window a line down by moving the screen: the text area's rows
; up by the first line's height, the table with them, and the lines that
; now fit drawn under (from the last on show, drawn again). Carry set: it
; cannot be (no line below, or the table not this window's)
gw_scroll       tst     gw_more,pcr
                lbeq    gsr_no
                lda     gw_top,pcr
                cmpa    gl_top,pcr
                lbne    gsr_no
                lda     gl_n,pcr
                cmpa    #2
                lblo    gsr_no
                lda     gl_tab+GL_E+8,pcr       ; the first line's height
                sta     gsr_h,pcr
                jsr     TempHideMouse
                clr     es_ok,pcr
                ldx     #SCREEN+AR_TOP*SCR_BPR  ; the rows moved up
                ldb     gsr_h,pcr
                lda     #SCR_BPR
                mul
                leay    d,x
                lda     #AR_BOT-AR_TOP+1
                suba    gsr_h,pcr
                sta     gsr_n,pcr
gsr_r           ldb     #SCR_BPR/2
gsr_c           ldu     ,y++
                stu     ,x++
                decb
                bne     gsr_c
                dec     gsr_n,pcr
                bne     gsr_r
                ldb     gsr_h,pcr       ; (the rows moved out of: cleared at
gsr_z           lda     #SCR_BPR/2      ;   once, so nothing shows twice while
gsr_zc          clr     ,x+             ;   the lines under are drawn)
                clr     ,x+
                deca
                bne     gsr_zc
                decb
                bne     gsr_z
                leau    gl_tab,pcr      ; the table: a line up, its rows less
                lda     gl_n,pcr
                deca
                sta     gl_n,pcr
                ldb     #GL_E
                mul
                tfr     d,y
gsr_t           lda     GL_E,u
                sta     ,u+
                leay    -1,y
                bne     gsr_t
                leau    gl_tab+8,pcr
                ldb     gl_n,pcr
gsr_y           lda     ,u
                suba    gsr_h,pcr
                sta     ,u
                leau    GL_E,u
                decb
                bne     gsr_y
                lda     gl_yb,pcr
                suba    gsr_h,pcr
                sta     gl_yb,pcr
                inc     gw_top,pcr
                lda     gw_top,pcr
                sta     gl_top,pcr
                ldx     gw_cur,pcr      ; drawn from the last line on show,
                pshs    x               ;   the cursor not looked for, nothing
                ldd     #0              ;   else asked
                std     gw_cur,pcr
                lda     gw_hit,pcr
                pshs    a
                clr     gw_hit,pcr
                clr     gw_nd,pcr
                clr     gl_ed,pcr
                lda     gw_top,pcr
                adda    gl_n,pcr
                deca
                sta     gw_rfrom,pcr
                lbsr    gw_render
                puls    a
                sta     gw_hit,pcr
                puls    x
                stx     gw_cur,pcr
                lbsr    gw_pbox
                andcc   #$FE
                rts
gsr_no          orcc    #1
                rts

; (0.032) the window a line up by moving the screen: the line above found
; (gw_prb), the text area's rows moved down by its height and the table
; with them, the lines pushed past the foot let go (their rows cleared),
; the new first line drawn alone (gw_one). Carry set: it cannot be.
AR_H            equ     AR_BOT-AR_TOP+1
gw_scrup        tst     gw_top,pcr
                lbeq    gsu_no
                lda     gw_top,pcr
                cmpa    gl_top,pcr
                lbne    gsu_no
                lda     gl_n,pcr
                lbeq    gsu_no
                dec     gw_top,pcr      ; the line above: found, not drawn
                clr     pr_ok,pcr
                lda     #1
                sta     gw_prb,pcr
                sta     gw_nd,pcr
                lbsr    gw_render
                clr     gw_prb,pcr
                clr     gw_nd,pcr
                tst     pr_ok,pcr
                lbeq    gsu_bk
                lda     pr_h,pcr
                cmpa    #AR_H-8
                lbhs    gsu_bk
                sta     gsr_h,pcr
                jsr     TempHideMouse
                clr     es_ok,pcr
                ldx     #SCREEN+AR_BOT*SCR_BPR  ; the rows moved down (from
                ldb     gsr_h,pcr               ;   the foot up)
                lda     #SCR_BPR
                mul
                pshs    d
                tfr     x,d
                subd    ,s++
                tfr     d,y
                lda     #AR_H
                suba    gsr_h,pcr
                sta     gsr_n,pcr
gsu_r           ldb     #SCR_BPR/2
gsu_c           ldu     ,y++
                stu     ,x++
                decb
                bne     gsu_c
                leax    -2*SCR_BPR,x
                leay    -2*SCR_BPR,y
                dec     gsr_n,pcr
                bne     gsu_r
                lda     gl_n,pcr        ; the table: a line in at its head
                cmpa    #GL_MAX
                blo     gsu_t0
                deca
gsu_t0          sta     gsr_n,pcr       ; (the entries kept)
                ldb     #GL_E
                mul
                leau    gl_tab,pcr
                leau    d,u             ; (U: past the last kept)
                tfr     d,y
                cmpy    #0
                beq     gsu_t2
gsu_t1          lda     -1,u
                sta     GL_E-1,u
                leau    -1,u
                leay    -1,y
                bne     gsu_t1
gsu_t2          leax    pr_ls,pcr       ; the new first
                leau    gl_tab,pcr
                ldb     #GL_E
gsu_t3          lda     ,x+
                sta     ,u+
                decb
                bne     gsu_t3
                clr     gl_tab+8,pcr
                lda     gsr_n,pcr
                inca
                sta     gl_n,pcr
                leau    gl_tab+GL_E+8,pcr       ; the rest: lower
                ldb     gsr_n,pcr
                beq     gsu_y0
gsu_y           lda     ,u
                adda    gsr_h,pcr
                sta     ,u
                leau    GL_E,u
                decb
                bne     gsu_y
gsu_y0          lda     gl_yb,pcr       ; the lines past the foot let go
                adda    gsr_h,pcr
                bcs     gsu_f1
gsu_fc          cmpa    #AR_H
                bls     gsu_fx
gsu_f1          lda     gl_n,pcr        ; (the last one's row: the new foot)
                cmpa    #1
                bne     gsu_f2
                lda     gsr_h,pcr
                bra     gsu_fx
gsu_f2
                deca
                sta     gl_n,pcr
                ldb     #GL_E
                mul
                leau    gl_tab,pcr
                leau    d,u
                lda     8,u
                bra     gsu_fc
gsu_fx          sta     gl_yb,pcr
                adda    #AR_TOP         ; (under it: cleared)
                cmpa    #AR_BOT
                bhi     gsu_d
                sta     <r2L
                lda     #AR_BOT
                sta     <r2H
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #1+GW_BAR
                std     <r4
                clra
                jsr     SetPattern
                jsr     Rectangle
gsu_d           lda     #1
                sta     gw_more,pcr
                lda     gw_top,pcr      ; the new first line drawn alone
                sta     gl_top,pcr
                ldx     gw_cur,pcr
                pshs    x
                ldd     #0
                std     gw_cur,pcr
                clr     gw_hit,pcr
                clr     gl_ed,pcr
                lda     #1
                sta     gw_one,pcr
                lda     gw_top,pcr
                sta     gw_rfrom,pcr
                lbsr    gw_render
                clr     gw_one,pcr
                puls    x
                stx     gw_cur,pcr
                lbsr    gw_pbox
                andcc   #$FE
                rts
gsu_bk          inc     gw_top,pcr      ; (as it was)
gsu_no          orcc    #1
                rts

; a measured line: gw_ax = how far right it is drawn (centred, or set
; right: by the room left on the line)
pl_ax           lda     gw_vlead,pcr    ; (0.028) the rows under the line:
                ldb     gw_view,pcr     ;   the view's, and with the
                cmpb    #1              ;   paragraph's spacing half the
                beq     pax_l           ;   line's height more (1.5) or all
                ldb     gw_spc,pcr      ;   of it (2); not in the 63-column
                beq     pax_l           ;   view
                pshs    a
                lda     gw_asc,pcr
                adda    gw_dsc,pcr
                cmpb    #1
                bne     pax_2
                lsra
pax_2           adda    ,s+
pax_l           sta     gw_lead,pcr
                ldd     #0
                std     gw_ax,pcr
                clr     gw_jn,pcr
                lda     gw_aln,pcr
                beq     pax_x
                cmpa    #3
                lbeq    pl_just
                ldd     gw_right,pcr
                subd    gw_x,pcr
                ble     pax_x
                pshs    d
                lda     gw_aln,pcr
                cmpa    #1
                puls    d
                bne     pax_r
                lsra
                rorb
pax_r           std     gw_ax,pcr
pax_x           rts

; (0.029) justified: the room left on the line shared among its spaces
; (gw_jn of them, gw_jq dots each, the first gw_jr one more: pll_draw);
; not the paragraph's last line, nor the page's. The spaces at the line's
; end are not widened, and the room they take is shared too.
pl_just         tst     gw_pcr,pcr
                bne     pax_x
                tst     gw_end,pcr
                bne     pax_x
                clr     gw_jt,pcr       ; the spaces, and those at the end
                ldx     gw_jls,pcr
pj_l            cmpx    gw_pe,pcr
                bhs     pj_e
                lda     ,x
                cmpa    #$11
                bne     pj_1
                leax    27,x
                bra     pj_l
pj_1            cmpa    #$17
                bne     pj_2
                leax    4,x
                bra     pj_l
pj_2            cmpa    #$10
                bne     pj_3
                leax    5,x
                bra     pj_l
pj_3            leax    1,x
                cmpa    #$20
                beq     pj_s
                clr     gw_jt,pcr
                bra     pj_l
pj_s            inc     gw_jn,pcr
                inc     gw_jt,pcr
                bra     pj_l
pj_e            lda     gw_jn,pcr
                suba    gw_jt,pcr
                sta     gw_jn,pcr
                beq     pax_x
                lda     #' '            ; the room: to the right margin, and
                ldb     gw_fst,pcr      ;   the end's spaces' own
                jsr     GetRealSize
                lda     gw_jt,pcr
                mul
                addd    gw_right,pcr
                subd    gw_x,pcr
                ble     pj_z
                ldx     #-1             ; / the spaces
                pshs    d
                ldb     gw_jn,pcr
                clra
                pshs    d
                ldd     2,s
pj_d            leax    1,x
                subd    ,s
                bcc     pj_d
                addd    ,s
                leas    4,s
                stx     gw_jq,pcr
                stb     gw_jr,pcr
                rts
pj_z            clr     gw_jn,pcr
                rts

; 64 columns: the margins are the screen's, whatever the ruler says
gr_v64          lda     gw_view,pcr
                cmpa    #1
                bne     gv6_x
                ldd     #0
                std     gw_left,pcr
                std     gw_ind,pcr
                clr     gw_aln,pcr
                ldd     gw_wr,pcr       ; (0.015: inside the outline: 252
                subd    #3              ;   of 256 dots, 63 columns)
                std     gw_right,pcr
gv6_x           rts

; X = a ruler in the page (27 bytes, words low byte first): left, right,
; 8 tab stops, the paragraph's first-line margin, the alignment
pl_ruler        stx     gw_rul,pcr      ; (0.032: the ruler in force)
                lda     2,x
                ldb     1,x
                std     gw_left,pcr
                lda     4,x
                ldb     3,x
                std     gw_right,pcr
                leau    gw_tabs,pcr
                leay    5,x
                ldb     #8
plr_t           pshs    b
                lda     1,y
                anda    #$7F            ; (bit 15: a decimal tab)
                ldb     ,y++
                std     ,u++
                puls    b
                decb
                bne     plr_t
                lda     22,x
                ldb     21,x
                std     gw_ind,pcr
                lda     23,x
                anda    #3
                sta     gw_aln,pcr
                lda     23,x            ; (line spacing: bits 2-3)
                lsra
                lsra
                anda    #3
                sta     gw_spc,pcr
                leax    27,x
                stx     gw_p,pcr
                lda     #1
                sta     gw_pf,pcr
                bsr     gr_v64
                ldx     gw_p,pcr
                rts

; a line's start: where it begins (a paragraph's first line: its own
; margin), and when measuring, the font's height to start from
pl_start        ldd     gw_left,pcr
                tst     gw_pf,pcr
                beq     pls_1
                ldd     gw_ind,pcr
pls_1           std     gw_x,pcr
                std     gw_xs,pcr
                tst     gw_dr,pcr
                bne     pls_x
                clr     gw_asc,pcr
                clr     gw_dsc,pcr
                lbsr    pl_hgt
pls_x           rts
; the font now in use: the line stands and hangs at least as far
pl_hgt          lda     <baselineOffset
                cmpa    gw_asc,pcr
                bls     plh_1
                sta     gw_asc,pcr
plh_1           lda     <curHeight
                suba    <baselineOffset
                bcs     plh_x
                cmpa    gw_dsc,pcr
                bls     plh_x
                sta     gw_dsc,pcr
plh_x           rts

;----------------------------------------------------------------------
; pl_line: the line from gw_p. Measuring (gw_dr 0): to where it breaks
; (gw_pe), gw_x its end, the tallest font noted. Drawing (gw_dr 1): up to
; gw_pe, each character put on the screen.
;----------------------------------------------------------------------
pl_line         ldx     gw_p,pcr
                stx     gw_jls,pcr
pll             tst     gw_dr,pcr
                beq     pll_1
                cmpx    gw_cur,pcr      ; (0.017: the cursor's place: noted.
                bne     pll_0           ;   At the line's end it is the next
                cmpx    gw_pe,pcr       ;   line's, unless the page ends
                blo     pll_c           ;   here)
                tst     gw_pcr,pcr
                bne     pll_0
                lda     ,x
                beq     pll_c
                cmpa    #$0C
                bne     pll_0
pll_c           lbsr    ed_mark
pll_0           cmpx    gw_pe,pcr
                lbhs    pll_ret
pll_1           lda     ,x
                lbeq    pll_endpg
                cmpa    #$0C            ; a page break: the page's end
                lbeq    pll_endpg
                cmpa    #$0D
                bne     pll_2
                lbsr    pl_mark         ; (0.046) its mark, if shown
                leax    1,x             ; the paragraph's end
                lda     #1
                sta     gw_pcr,pcr
                lbra    pll_brk
pll_2           cmpa    #$11            ; (a ruler: the next line's)
                lbeq    pll_brk
                cmpa    #$17
                bne     pll_3
                lda     2,x             ; a font and style
                ldb     1,x
                std     gw_fid,pcr
                lda     3,x
                sta     gw_fst,pcr
                leax    4,x
                stx     gw_p,pcr
                lbsr    pl_font
                tst     gw_dr,pcr
                bne     pll_f
                lbsr    pl_hgt
pll_f           ldx     gw_p,pcr
                bra     pll
pll_3           cmpa    #$10
                bne     pll_4
                leax    5,x             ; a picture: not shown yet
                lbra    pll
pll_4           cmpa    #$09
                lbeq    pll_tab
                cmpa    #$20
                bhi     pll_word
                blo     pll_5
                stx     gw_p,pcr        ; a space (drawn too: an underline
                tst     gw_dr,pcr       ;   runs through it)
                lbne    pll_draw
                lbsr    pl_cw
                clra
                addd    gw_x,pcr
                std     gw_x,pcr
                ldx     gw_p,pcr
pll_5           leax    1,x
                lbra    pll
pll_word        stx     gw_p,pcr
                tst     gw_dr,pcr
                bne     pll_draw
                ldd     #0              ; measured: the word's width; past
                std     gw_w,pcr        ;   the right margin, it starts the
plw_l           lda     ,x              ;   next line (unless it is alone on
                cmpa    #$21            ;   this one)
                blo     plw_e
                pshs    x
                lbsr    pl_cw
                puls    x
                clra
                addd    gw_w,pcr
                std     gw_w,pcr
                leax    1,x
                bra     plw_l
plw_e           stx     gw_we,pcr
                ldd     gw_x,pcr
                cmpd    gw_xs,pcr
                beq     plw_f
                addd    gw_w,pcr
                cmpd    gw_right,pcr
                bls     plw_f
                ldx     gw_p,pcr
                lbra    pll_brk
plw_f           ldd     gw_x,pcr
                addd    gw_w,pcr
                std     gw_x,pcr
                ldx     gw_we,pcr
                lbra    pll
pll_draw        lda     ,x
                lbsr    pl_put
                ldx     gw_p,pcr
                lda     ,x
                cmpa    #$20            ; (0.029) a space, justified: wider
                bne     pld_n
                tst     gw_jn,pcr
                beq     pld_n
                dec     gw_jn,pcr
                ldd     gw_jq,pcr
                tst     gw_jr,pcr
                beq     pld_a
                dec     gw_jr,pcr
                addd    #1
pld_a           addd    gw_x,pcr
                std     gw_x,pcr
pld_n           leax    1,x
                lbra    pll
pll_tab         clr     ed_sk,pcr       ; (0.022: white before what follows)
                leax    1,x
                stx     gw_p,pcr
                lda     gw_view,pcr
                cmpa    #1
                bne     plt_r
                ldd     gw_x,pcr        ; 64 columns: every eighth column
                addd    #32
                andb    #$E0
                tfr     d,y
                bra     plt_c
plt_r           leau    gw_tabs,pcr     ; the first stop past here
                ldb     #8
plt_l           ldy     ,u++
                cmpy    gw_x,pcr
                bhi     plt_c
                decb
                bne     plt_l
                bra     plt_n
plt_c           cmpy    gw_right,pcr
                bhs     plt_n
                lbsr    pl_mtab         ; (0.046) its mark, if shown
                sty     gw_x,pcr
                ldx     gw_p,pcr
                lbra    pll
plt_n           ldx     gw_p,pcr        ; none: the line ends here
                bra     pll_brk
pll_endpg       tst     gw_dr,pcr
                bne     pll_ret
                inc     gw_end,pcr
pll_brk         tst     gw_dr,pcr
                lbne    pll
                stx     gw_pe,pcr
pll_ret         stx     gw_p,pcr
                rts

; A = a character -> B = its width in the font and style in use
pl_cw           jsr     GetRealSize
                rts
; A = a character: drawn if its columns are on show; gw_x past it
pl_put          sta     gw_c,pcr
                bsr     pl_cw
                stb     gw_cw,pcr
                tst     gw_hl,pcr       ; (0.017: a place looked for: the
                beq     plp_nh          ;   first character whose middle is
                lsrb                    ;   at or past the column asked)
                clra
                addd    gw_x,pcr
                cmpd    gw_hx,pcr
                blo     plp_nh
                ldx     gw_p,pcr
                stx     gw_cur,pcr
                clr     gw_hl,pcr
                lda     #2
                sta     gw_hit,pcr
plp_nh          tst     gw_nd,pcr       ; (0.022: nothing drawn; or a line
                bne     plp_adv         ;   drawn from ed_from on: what is
                ldx     gw_p,pcr        ;   before it stays, the line cleared
                cmpx    ed_from,pcr     ;   from there when it is reached)
                bhs     plp_fc
                lda     #1              ; (a character left standing: the
                sta     ed_sk,pcr       ;   clearing starts hard after it)
                bra     plp_adv
plp_fc
                tst     ed_fc,pcr
                beq     plp_dr
                lbsr    ed_fclr
plp_dr
                lda     gw_y,pcr
                adda    gw_asc,pcr
                adda    #AR_TOP
                sta     <r1H
                ldd     gw_x,pcr
                subd    gw_xo,pcr
                blt     plp_adv
                addd    gw_x0,pcr
                pshs    d
                addb    gw_cw,pcr
                adca    #0
                cmpd    gw_cl,pcr
                puls    d
                bhi     plp_adv
                std     <r11
                lda     gw_c,pcr
                jsr     PutChar
plp_adv         ldb     gw_cw,pcr
                clra
                addd    gw_x,pcr
                std     gw_x,pcr
                rts

; the font and style in force (gw_fid, gw_fst) made the one drawn with
pl_font         lda     gw_view,pcr
                beq     plf_sys
                cmpa    #1
                bne     plf_pg
                leax    tiger4_rec,pcr
                stx     <r0
                jsr     LoadCharSet
                clr     <currentMode
                rts
plf_pg          ldd     gw_fid,pcr      ; the page view: the document's font,
                FONT    FN_USE          ;   or the system font if it cannot
                bcc     plf_ok          ;   be had (as geoWrite)
                jsr     UseSystemFont
plf_ok          tst     f_vlir_open     ; (the library read a font: the
                bne     plf_st          ;   document's file was closed)
                clr     gw_vl,pcr
plf_st          lda     gw_fst,pcr
                anda    #$F8            ; (super- and subscript: not yet)
                sta     <currentMode
                rts
plf_sys         jsr     UseSystemFont
                clr     <currentMode
                rts

; The fonts are the Font Library's since 0.025 (apps/fontlib.asm, include/
; fontlib.inc). The fonts it holds given back, if it holds any (before a
; box or a save needs the room: the File Selector, File Tools) - the
; library is not loaded only to drop nothing:
gf_drop         ldd     fn_buf
                beq     gfd_x
                FONT    FN_DROP
gfd_x           rts

; the document's record file open again, after a font was read
gw_reopen       andcc   #$FE            ; (0.044: already open is carry clear,
                tst     gw_vl,pcr       ;   whatever the caller's carry was)
                bne     gwr_x
                leax    gw_name,pcr
                stx     <r0
                jsr     OpenRecordFile
                bcs     gwr_x
                inc     gw_vl,pcr
                andcc   #$FE
gwr_x           rts

