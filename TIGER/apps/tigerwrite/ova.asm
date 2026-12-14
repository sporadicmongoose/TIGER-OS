; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
o_gw_start        jsr     dt_evict        ; (0.022: all the room there is: the
                jsr     tk_unload       ;   deskTop kept in memory behind a
                                        ;   program it starts, and the modules
                                        ;   it had loaded, go - started from
                                        ;   the deskTop there was no room for
                                        ;   a document's fonts)
                leax    s_ovv,pcr       ; (0.042) the overlays into memory
                stx     <r0             ;   once if there is virtual memory
                leas    -26,s           ;   (a MOOH, a CoCo 3, a swap file);
                sts     <r1             ;   else read from the disk as needed
                jsr     VMLoadVLIR      ;   (the lengths: on the stack)
                leas    26,s
                bcs     ogs_nv
                sta     ov_vh,pcr
                inc     ov_vok,pcr
ogs_nv
                lbsr    tw_xin          ; (0.032: the page in its own block)
                jsr     UseSystemFont
                ldd     scrWidth        ; (0.006) the screen's width from the
                subd    #1              ;   system, not a number here: the
                std     gw_wr,pcr       ;   same program on a wider screen
                subd    #2              ;   (2026-11-11)
                std     gw_cl,pcr
                ldd     #PGW+8
                subd    scrWidth
                std     gw_xm,pcr
                lbsr    gw_setview
                lda     #$C0            ; both screens
                sta     <dispBufferOn
                clra                    ; the menu bar's row: white to the
                jsr     SetPattern      ;   screen's right edge, the line under
                clr     <r2L            ;   it too (0.009: the clock is in the
                lda     #MB_H-2         ;   room right of the menus, as on the
                sta     <r2H            ;   deskTop)
                ldd     #0
                std     <r3
                ldd     gw_wr,pcr
                std     <r4
                jsr     Rectangle
                lda     #1
                jsr     SetPattern
                lda     #MB_H-1
                sta     <r2L
                sta     <r2H
                jsr     Rectangle
                clra
                jsr     SetPattern
                lbsr    o_gw_fresh        ; (0.020: an empty document at once)
                lbsr    gw_show
                leax    gw_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu
                leax    gw_key,pcr
                stx     keyVector
                leax    gw_press,pcr    ; (0.007) the tab's close box
                stx     otherPressVec
                leax    gw_tick,pcr     ; (0.009) the clock, each minute
                stx     appMain
                lda     #$FF
                sta     gw_min,pcr
                tst     dataFileName    ; (0.021: started by a document
                beq     gst_x           ;   opened on the deskTop: that one)
                ldx     #dataFileName
                leau    gw_pick,pcr
                ldb     #16
gst_c           lda     ,x+
                sta     ,u+
                decb
                bne     gst_c
                clr     ,u
                clr     dataFileName
                lbra    go_pick
gst_x           rts

tw_xin          lda     mmuKind
                cmpa    #1
                bne     txi_x
                lda     moohN
                beq     txi_x
                ldx     #VM_SB          ; (virtual memory in use: not ours)
                ldb     #VM_FR-VM_SB
txi_s           tst     ,x+
                bne     txi_x
                decb
                bne     txi_s
                jsr     wl_reserve      ; (the window's pages kept out of the
                bcs     txi_x           ;   pool: they were given back when
                dec     moohN           ;   TigerWRITE started, tk_unload)
                lda     moohN
                adda    moohB0
                sta     tw_blk,pcr
                ldx     #$7D00          ; the system font, into the block
txi_f           pshs    cc
                orcc    #$50
                ldu     #diskBlkBuf
                ldb     #128
txi_1           ldy     ,x++
                sty     ,u++
                decb
                bne     txi_1
                leax    -256,x
                lda     tw_blk,pcr
                sta     MOOH_TR0+3
                ldu     #diskBlkBuf
                ldb     #128
txi_2           ldy     ,u++
                sty     ,x++
                decb
                bne     txi_2
                lda     win3
                sta     MOOH_TR0+3
                puls    cc
                cmpx    #$8000          ; (three pages, to $7FFF)
                bne     txi_f
                pshs    cc              ; the window shows it from now on
                orcc    #$50
                lda     tw_blk,pcr
                sta     win3
                sta     MOOH_TR0+3
                puls    cc
                inc     tw_xram,pcr
                ldx     #$6000
                stx     gw_buf,pcr
                lda     #GB_MAX
                sta     gw_bpg,pcr
txi_x           rts

o_gw_about        jsr     GotoFirstMenu
                leax    dlg_about,pcr
                stx     <r0
                jmp     DoDlgBox
dlg_about       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_ab1
                fcb     DBTXTSTR,16,34
                fdb     s_ab2
                fcb     DBTXTSTR,16,48
                fdb     s_ab3
                fcb     OK,16,70
                fcb     0
s_ab1           fcb     BOLDON
                fcc     "TigerWRITE "
                VER_TWRITE
                fcb     PLAINTEXT,0
s_ab2           fcc     "for TIGER "
                VER_TIGER
                fcb     0
s_ab3           fcn     "For the Color Computer."


o_gw_new          jsr     GotoFirstMenu
                lbsr    gw_ask
                lbcs gq_x
                lbsr    gw_shut
                lbsr    o_gw_fresh
                lbra    gw_show
; an empty document, not yet a file (gw_unt): one page - a ruler, the
; system font - to type on at once; it gets its name and its file when it
; is first saved (gw_saveas)
o_gw_fresh        lbsr    gb_free
                ldb     #4
                lbsr    gb_get
                bcs     gfr_x
                ldx     gw_buf,pcr
                leau    gw_blank,pcr
                ldb     #GW_BLANKN
gfr_c           lda     ,u+
                sta     ,x+
                decb
                bne     gfr_c
                leax    gw_set,pcr
                ldb     #9
gfr_s           clr     ,x+
                decb
                bne     gfr_s
                lda     #1              ; (its first page is page 1; a page:
                sta     gw_set,pcr      ;   752 rows)
                ldd     #$F002
                std     gw_set+7,pcr
                leau    s_untitled,pcr
                leax    gw_name,pcr
gfr_n           lda     ,u+
                sta     ,x+
                bne     gfr_n
                clr     gw_page,pcr
                clr     gw_top,pcr
                ldd     #0
                std     gw_xo,pcr
                clr     gw_vl,pcr
                clr     gw_dirty,pcr
                clr     gw_chg,pcr
                lda     #1
                sta     gw_isopen,pcr
                sta     gw_unt,pcr
                lbsr    ed_home
gfr_x           rts
gw_blank        fcb     $11,0,0,$DF,$01
                fcb     $DF,$01,$DF,$01,$DF,$01,$DF,$01
                fcb     $DF,$01,$DF,$01,$DF,$01,$DF,$01
                fcb     0,0,0,0,0,0
                fcb     $17,9,0,0
                fcb     0
GW_BLANKN       equ     *-gw_blank

o_gw_notyet       jsr     GotoFirstMenu
                leax    dlg_notyet,pcr
                stx     <r0
                jmp     DoDlgBox
dlg_notyet      fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_ny1
                fcb     DBTXTSTR,16,38
                fdb     s_ny2
                fcb     OK,16,70
                fcb     0
s_ny1           fcn     "This is not ready yet."
s_ny2           fcn     "It comes in a later build."

; (0.040; 2026-11-17: in 63 columns the menu still offered "63
; columns", no way back shown) ov_arg = the view chosen (0 draft, 1 the 63
; columns, 2 page). In 63 columns the item reads "40 columns" and goes back
; to the view marked "*" (the one it came from; the mark stays there).
o_gw_view       lda     ov_arg,pcr
                cmpa    #1
                bne     ogv_s
                ldb     gw_view,pcr
                decb
                bne     ogv_s           ; into 63 columns
                lda     #2              ; out: back to the marked view
                ldb     mi_vpage,pcr
                cmpb    #'*
                beq     ogv_s
                clra
ogv_s           sta     gw_view,pcr
                ldd     #'6*256+'3
                std     mi_v64,pcr
                lda     gw_view,pcr
                cmpa    #1
                bne     ogv_m
                ldd     #'4*256+'0
                std     mi_v64,pcr
                bra     ogv_x
ogv_m           ldb     #' 
                stb     mi_vpage,pcr
                stb     mi_vdraft,pcr
                ldb     #'*
                tsta
                beq     ogv_d
                stb     mi_vpage,pcr
                bra     ogv_x
ogv_d           stb     mi_vdraft,pcr
ogv_x           lbsr    gw_setview
                lbra    gw_hmove
s_ovv           fcn     "TW Overlays"

