; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; ovn.asm (TigerWRITE 0.050): file > print. Draft printing: the text of
; the pages asked for, laid out by each paragraph's ruler (the margins,
; the first line's indent, the tab stops, centred and right-aligned
; lines), a line at a time through the printing API (the I/O Library's
; PR_ calls, docs/printing.md), ten characters an inch, so a geoWrite
; line of 80 dots an inch is a character every 8 dots. Fonts, styles and
; pictures are left out (their printing waits for drawing into a buffer).
; The pages are turned to as the user would (gw_jturn: the page written if
; changed, the pages in memory used); the page on show is turned back to
; at the end. The loop's numbers live on the stack: turning a page may read
; this overlay again, which resets its own bytes.
;----------------------------------------------------------------------

o_gw_print      jsr     GotoFirstMenu
                tst     gw_isopen,pcr
                lbeq    pn_x
                leax    pn_s,pcr        ; which pages: "2", "2-5", "" (all)
                clr     ,x
                stx     <r5
                leax    dlg_pn,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #CANCEL
                lbeq    pn_x
                ldx     #tk_desc        ; the Toolkit (the field's), the fonts,
                jsr     md_free         ;   the Font Library and UI Library let
                lbsr    gf_drop         ;   go, as save-as does, so the Print
                ldx     #fn_desc        ;   Library has room on a 64K CoCo 2
                jsr     md_free         ;   (they are read again when next
                ldx     #ui_desc        ;   called)
                jsr     md_free
                IO      PR_OPEN         ; no printer chosen: said so
                lbcs    pn_err
                lda     usedRecords     ; the last page
                tst     gw_unt,pcr      ; (untitled: the one page)
                beq     pn_c
                lda     #1
pn_c            deca
                pshs    a               ; 2,s last
                lda     gw_page,pcr
                pshs    a               ; 1,s the page on show
                clra
                pshs    a               ; 0,s this page (0: the first)
                leax    pn_s,pcr
                lbsr    pn_num          ; "from"
                bcs     pn_go           ; (none: all of them)
                decb
                stb     ,s
                lda     ,x+
                cmpa    #'-'
                beq     pn_to
                stb     2,s             ; (one page)
                bra     pn_go
pn_to           lbsr    pn_num          ; "to" (none: to the last)
                bcs     pn_go
                decb
                cmpb    2,s
                bhi     pn_go
                stb     2,s
pn_go           lda     ,s              ; past the last: nothing
                cmpa    2,s
                bhi     pn_end
pn_pg           lda     ,s
                tst     gw_unt,pcr
                bne     pn_now
                cmpa    gw_page,pcr
                beq     pn_now
                lbsr    gw_jturn        ; (this overlay may be read again)
                beq     pn_end
pn_now          ldd     #OV_O*256+0     ; the page printed (overlay O; this
                lbsr    ov_call         ;   one read back after)
                bcs     pn_ferr
                IO      PR_PAGE         ; (a form feed: the next sheet)
                bcs     pn_ferr
                lda     ,s
                inca
                sta     ,s
                cmpa    2,s
                bls     pn_pg
pn_end          IO      PR_CLOSE
                lda     1,s             ; back to the page on show (drawn)
                leas    3,s
                cmpa    gw_page,pcr
                lbne    gpg_go
                rts
pn_ferr         leas    3,s             ; the printer did not answer
                ldx     #0
pn_err          pshs    x               ; (X: why)
                IO      PR_CLOSE
                puls    d
                leax    s_pnf,pcr
                cmpd    #DEV_NOT_FOUND  ; none chosen in Settings > Printer
                bne     pn_e1
                leax    s_pnn,pcr
pn_e1           stx     <r5
                leax    dlg_pne,pcr
                stx     <r0
                jmp     DoDlgBox
pn_x            rts

; X = text: a number -> B (1-255), X past it; carry set: none
pn_num          clrb
                lda     ,x
                cmpa    #' '
                bne     pnn_1
                leax    1,x
                bra     pn_num
pnn_1           suba    #'0'
                cmpa    #9
                bhi     pnn_no
pnn_l           lda     ,x
                suba    #'0'
                cmpa    #9
                bhi     pnn_x
                pshs    a
                lda     #10
                mul
                addb    ,s+
                leax    1,x
                bra     pnn_l
pnn_x           tstb
                beq     pnn_no
                andcc   #$FE
                rts
pnn_no          orcc    #1
                rts

pn_s            rmb     8               ; the pages asked for

dlg_pn          fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,16
                fdb     s_pn1
                fcb     DBTXTSTR,16,28
                fdb     s_pn2
                fcb     DBGETSTRING,16,42,r5,7
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
dlg_pne         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,30,r5
                fcb     OK,16,70
                fcb     0
s_pn1           fcn     "Print the text (draft)."
s_pn2           fcn     "Pages: 2, 2-5, or all"
s_pnn           fcn     "No printer is chosen."
s_pnf           fcn     "The printer did not answer."
