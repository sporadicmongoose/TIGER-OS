; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; a press in the row of boxes: which one, then ed_fmt
o_ed_box          ldd     <mouseXPos
                tsta
                bne     ebx_x
                leax    ebx_tab,pcr
ebx_l           lda     ,x
                beq     ebx_x
                cmpb    ,x
                blo     ebx_n
                cmpb    1,x
                bls     ebx_y
ebx_n           leax    4,x
                bra     ebx_l
ebx_y           ldd     2,x
                lbra    ed_fmt
ebx_x           rts
; each box: its columns (the word and the box), the bits kept, those set

; A = the bits of byte 23 kept, B = those set, for the cursor's paragraph
ed_fmt          std     ef_and,pcr
ef_room         lbsr    ed_eot          ; room for two rulers more, or none
                tfr     x,d             ;   is put in (a full page)
                subd    gw_buf,pcr
                addd    #2*27+3
                cmpa    gw_bpg,pcr
                blo     ef_ok
                lbsr    gb_grow
                bcc     ef_room
                rts
ef_ok           ldd     #0              ; the paragraph's start (P) and the
                std     ef_r,pcr        ;   ruler in force there (R, 0: none)
                ldx     gw_buf,pcr
                stx     ef_p,pcr
ef_s            cmpx    gw_cur,pcr
                bhs     ef_f
                lda     ,x
                beq     ef_f
                cmpa    #$11
                bne     ef_s1
                stx     ef_r,pcr
                leax    27,x
                bra     ef_s
ef_s1           cmpa    #$17
                bne     ef_s2
                leax    4,x
                bra     ef_s
ef_s2           cmpa    #$10
                bne     ef_s3
                leax    5,x
                bra     ef_s
ef_s3           leax    1,x
                cmpa    #$0D
                bne     ef_s
                stx     ef_p,pcr
                bra     ef_s
ef_f            leau    ef_old,pcr      ; the ruler in force kept (a ruler
                ldx     ef_r,pcr        ;   with the page's own settings
                bne     ef_c            ;   if there is none)
                leax    ef_def,pcr
ef_c            ldb     #27
ef_cl           lda     ,x+
                sta     ,u+
                decb
                bne     ef_cl
                ldx     gw_cur,pcr      ; the next paragraph's start (Q): if
ef_q            lbsr    ed_norm         ;   it has no ruler, the old one
                lda     ,x+
                beq     ef_p0
                cmpa    #$0C
                beq     ef_p0
                cmpa    #$0D
                bne     ef_q
                lda     ,x
                beq     ef_p0
                cmpa    #$0C
                beq     ef_p0
                cmpa    #$11
                beq     ef_p0
                leau    ef_old,pcr
                bsr     ef_put
ef_p0           ldx     ef_p,pcr        ; this paragraph: its own ruler
                lda     ,x              ;   changed, or the old one put in
                cmpa    #$11            ;   and changed
                beq     ef_set
                leau    ef_old,pcr
                bsr     ef_put
                ldd     gw_cur,pcr
                addd    #27
                std     gw_cur,pcr
                ldx     ef_p,pcr
ef_set          pshs    x               ; (0.032: the checkpoints from here)
                ldx     ef_p,pcr
                lbsr    pc_cut
                puls    x
                lda     23,x
                anda    ef_and,pcr
                ora     ef_or,pcr
                sta     23,x
                lbsr    er_apply        ; (0.037: a ruler's mark moved)
                lda     #1
                sta     gw_dirty,pcr
                clr     gl_n,pcr        ; (every line from the top again)
                clr     gw_clf,pcr
                lbra    ed_refresh
; U = a ruler put in at X (the page's end code and all before it from X on
; moved 27 up)
ef_put          pshs    x,u
                lbsr    ed_eot
ep_m            lda     ,x
                sta     27,x
                cmpx    ,s
                beq     ep_c
                leax    -1,x
                bra     ep_m
ep_c            puls    x,u
                ldb     #27
ep_cl           lda     ,u+
                sta     ,x+
                decb
                bne     ep_cl
                rts
; the page's settings when it has no ruler (gw_render's): margins 0 and
; the page's width, the tabs there too, left, single spacing

;----------------------------------------------------------------------
; (TigerWRITE 0.037; item 5) the ruler's marks, taken
; and moved: a press on the ruler near the left or right margin's mark
; (the top rows), the paragraph's indent (the bar), a tab (the foot rows),
; or on the foot where there is none - a new tab; let go where the mark is
; to go (a tab let go off the ruler: taken away). The change goes to the
; cursor's paragraph's own ruler, put in if it has none (ed_fmt).
;----------------------------------------------------------------------
o_ed_rlp        clr     rl_kind,pcr
                lda     gw_view,pcr
                cmpa    #1
                beq     erp_x
                ldd     <mouseXPos
                subd    gw_x0,pcr
                addd    gw_xo,pcr
                std     er_px,pcr
                ldx     rl_cur,pcr
                bne     erp_r
                leax    ef_def,pcr
erp_r           lda     <mouseYPos
                cmpa    #RL_Y+RL_H-4
                blo     erp_top
                leau    5,x             ; the foot: a tab, or a new one
                lda     #4
erp_t           pshs    a
                ldb     ,u
                lda     1,u
                anda    #$7F
                bsr     er_near
                puls    a
                bcc     erp_k
                leau    2,u
                inca
                cmpa    #12
                blo     erp_t
                bra     erp_k           ; (12: a new tab)
erp_top         ldb     21,x            ; the indent first (a bar under the
                lda     22,x            ;   margin's mark), then the margins
                bsr     er_near
                lda     #3
                bcc     erp_k
                ldb     1,x
                lda     2,x
                bsr     er_near
                lda     #1
                bcc     erp_k
                ldb     3,x
                lda     4,x
                bsr     er_near
                lda     #2
                bcs     erp_x
erp_k           sta     rl_kind,pcr
erp_x           rts
; D near er_px (4 dots either way): carry clear
er_near         subd    er_px,pcr
                bpl     ern_p
                coma
                comb
                addd    #1
ern_p           cmpd    #4
                bls     ern_y
                orcc    #1
                rts
ern_y           andcc   #$FE
                rts

o_ed_rlr        lda     rl_kind,pcr
                sta     er_k,pcr
                clr     rl_kind,pcr
                tsta
                beq     err_x
                ldd     <mouseXPos      ; where it goes, on the page
                subd    gw_x0,pcr
                addd    gw_xo,pcr
                bpl     err_1
                ldd     #0
err_1           cmpd    #PGW-1
                bls     err_2
                ldd     #PGW-1
err_2           std     er_nx,pcr
                clr     er_on,pcr       ; let go on the ruler (a little
                lda     <mouseYPos      ;   below it too)?
                cmpa    #RL_Y
                blo     err_3
                cmpa    #RL_Y+RL_H+3
                bhi     err_3
                inc     er_on,pcr
err_3           lda     er_k,pcr        ; a new tab let go off it: nothing
                cmpa    #12
                bne     err_4
                tst     er_on,pcr
                beq     err_x
err_4           lda     #$FF            ; byte 23 kept: ed_fmt does the rest
                clrb
                lbra    ed_fmt
err_x           rts

; X = the paragraph's ruler: the mark er_k moved to er_nx
er_apply        ldb     er_k,pcr        ; (which mark: read before cleared)
                lbeq    era_x
                clr     er_k,pcr
                clr     rl_cur,pcr      ; (the marks drawn again)
                clr     rl_cur+1,pcr
                cmpb    #1
                bne     era_2
                ldd     er_nx,pcr       ; the left margin: left of the right
                pshs    d
                ldb     3,x
                lda     4,x
                subd    #16
                cmpd    ,s
                puls    d
                blo     era_x
                stb     1,x
                sta     2,x
                rts
era_2           cmpb    #2
                bne     era_3
                ldd     er_nx,pcr       ; the right: right of the left
                pshs    d
                ldb     1,x
                lda     2,x
                addd    #16
                cmpd    ,s
                puls    d
                bhi     era_x
                stb     3,x
                sta     4,x
                rts
era_3           cmpb    #3
                bne     era_4
                ldd     er_nx,pcr       ; the indent
                stb     21,x
                sta     22,x
                rts
era_4           cmpb    #12
                beq     era_n
                subb    #4              ; a tab: moved, or off the ruler gone
                lslb
                leau    5,x
                leau    b,u
                ldd     er_nx,pcr
                tst     er_on,pcr
                bne     era_s
                ldd     #PGW-1          ; (geoWrite's unused)
era_s           stb     ,u
                sta     1,u
                bra     er_sort
era_n           leau    5,x             ; a new tab: in the first free one
                ldb     #8
ern_l           lda     1,u
                anda    #$7F
                pshs    b
                ldb     ,u
                cmpd    #PGW-1          ; (geoWrite's unused: 479)
                puls    b
                bhs     ern_f
                leau    2,u
                decb
                bne     ern_l
era_x           rts                     ; (all 8 in use)
ern_f           ldd     er_nx,pcr
                stb     ,u
                sta     1,u
; the tabs in order (as geoWrite keeps them)
er_sort         lda     #7
ers_p           pshs    a
                leau    5,x
                lda     #7
ers_i           pshs    a
                lda     1,u
                anda    #$7F
                ldb     ,u
                std     er_t,pcr
                lda     3,u
                anda    #$7F
                ldb     2,u
                cmpd    er_t,pcr
                bhs     ers_n
                ldd     ,u
                pshs    d
                ldd     2,u
                std     ,u
                puls    d
                std     2,u
ers_n           leau    2,u
                puls    a
                deca
                bne     ers_i
                puls    a
                deca
                bne     ers_p
                rts
er_px           fdb     0
er_nx           fdb     0
er_t            fdb     0
er_k            fcb     0
er_on           fcb     0
