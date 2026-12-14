; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; ovj.asm (TigerWRITE 0.043; the list, 2026-11-15, item 7: "Find and
; Replace"; on DeskMate's model): options > search finds a text from the
; cursor on, turning pages, and shows it selected (the cursor after it, so
; searching again finds the next); not found: the page and the cursor as
; they were. options > change puts one text in place of another from the
; cursor to the document's end and says how many. Capitals and small
; letters are alike to both; a code (a ruler, a font change, a picture)
; breaks a match. This overlay is search; change is overlay K (ovk.asm).
;----------------------------------------------------------------------
o_gw_find       jsr     GotoFirstMenu
                tst     gw_isopen,pcr
                lbeq    ofd_x
                tst     gw_unt,pcr      ; a changed page written first (the
                bne     ofd_0           ;   search may turn pages): turned to
                tst     gw_dirty,pcr    ;   itself, this overlay read again
                beq     ofd_0           ;   after; the cursor kept
                ldd     gw_cur,pcr
                subd    gw_buf,pcr
                pshs    d
                lda     gw_page,pcr
                lbsr    gw_jturn
                puls    d
                addd    gw_buf,pcr
                std     gw_cur,pcr
ofd_0
                leax    fd_s,pcr
                leau    dlg_fd,pcr
                clrb
                lbsr    fr_ask
                lbcs    ofd_x
                clr     fd_turn,pcr
                lda     gw_page,pcr
                sta     fd_pg,pcr
                ldd     gw_cur,pcr
                subd    gw_buf,pcr
                std     fd_off,pcr
                ldx     gw_cur,pcr
ofd_l           leau    fd_s,pcr
                lbsr    fr_scan
                bcc     ofd_hit
                tst     gw_unt,pcr      ; (an untitled document: one page)
                bne     ofd_no
                lda     gw_page,pcr     ; the next page (this one was written
                inca                    ;   by gw_find; nothing is changed)
                lbsr    gw_jturn
                beq     ofd_no
                inc     fd_turn,pcr
                ldx     gw_cur,pcr      ; (its start)
                bra     ofd_l
ofd_hit         stx     ed_sa,pcr
                leax    fd_s,pcr
                lbsr    fr_len
                ldx     ed_sa,pcr
                abx
                stx     ed_sb,pcr
                stx     gw_cur,pcr
                tst     fd_turn,pcr
                beq     ofd_s
                lbsr    gw_show
ofd_s           lbsr    ed_refresh
                lbra    sel_show        ; (the last act: overlay C)
ofd_no          tst     fd_turn,pcr     ; not found: back as it was
                beq     ofd_m
                lda     fd_pg,pcr
                sta     gw_page,pcr
                clr     gw_top,pcr
                lbsr    gw_load
                ldd     gw_buf,pcr
                addd    fd_off,pcr
                std     gw_cur,pcr
                lbsr    gw_show
ofd_m           leax    dlg_nf,pcr
                stx     <r0
                jmp     DoDlgBox
ofd_x           rts

; X = where the text goes, U = the box; B = 1 if it may be left empty.
; Carry set: cancelled (or empty when it may not be)
fr_ask          pshs    b,x
                clr     ,x
                stx     <r5
                stu     <r0
                jsr     DoDlgBox
                puls    b,x
                lda     <r0L
                cmpa    #OK
                beq     fra_1
                cmpa    #DBGETSTRING
                bne     fra_n
fra_1           tstb
                bne     fra_y
                tst     ,x
                beq     fra_n
fra_y           andcc   #$FE
                rts
fra_n           orcc    #1
                rts

; X = a place, U = a text (0-ended): X = the first place from there where
; it is (past codes); carry set: not on this page
fr_scan         lbsr    ed_norm
                tst     ,x
                beq     frs_no
                pshs    x,u
frs_c           lda     ,u+
                beq     frs_y
                lbsr    fr_up
                pshs    a
                lda     ,x+
                lbsr    fr_up
                cmpa    ,s+
                beq     frs_c
                puls    x,u
                leax    1,x
                bra     fr_scan
frs_y           puls    x,u
                andcc   #$FE
                rts
frs_no          orcc    #1
                rts
fr_up           cmpa    #'a'
                blo     fru_x
                cmpa    #'z'
                bhi     fru_x
                suba    #$20
fru_x           rts
; X = a text: B = its length
fr_len          clrb
frl_l           tst     ,x+
                beq     frl_x
                incb
                bra     frl_l
frl_x           rts

dlg_fd          fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_fd
                fcb     DBGETSTRING,16,34,r5,30
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
dlg_nf          fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,30
                fdb     s_nf
                fcb     OK,16,70
                fcb     0
s_fd            fcn     "Find:"
s_nf            fcn     "Not found."
fd_turn         fcb     0               ; a page was turned
fd_pg           fcb     0               ; the page and the cursor it started
fd_off          fdb     0               ;   at (an offset)
fd_s            rmb     31              ; the text
