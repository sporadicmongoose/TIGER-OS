; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
o_gw_saveas       lbsr    gf_drop
                clr     gw_nbuf,pcr
                leax    gw_nbuf,pcr
                stx     <r5
                leax    dlg_sname,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OK
                beq     gsa_1
                cmpa    #DBGETSTRING
                bne     gsa_no
gsa_1           tst     gw_nbuf,pcr
                beq     gsa_no
                ldx     #tk_desc        ; (0.039; a tester on 0.644, a 64K CoCo
                jsr     md_free         ;   on FujiNet: "could not be made") the
                                        ;   Toolkit, loaded for the name's field,
                                        ;   let go: File Tools (14 pages) found
                                        ;   no run beside it and the Font Library
                leax    gw_nbuf,pcr
                stx     <r0
                leax    gw_hdr,pcr
                stx     <r1
                lda     #APPL_DATA
                sta     <r2L
                bsr     gsa_ft
                bcs     gsa_e
                leax    gw_nbuf,pcr
                leau    gw_name,pcr
                ldb     #17
gsa_c           lda     ,x+
                sta     ,u+
                decb
                bne     gsa_c
                clr     gw_unt,pcr
                clr     gw_vl,pcr
                andcc   #$FE
                rts
; File Tools' routine 8, as the Kernal's own entries call it (the gate
; takes the registers from the stack)
gsa_ft          leas    -2,s
                pshs    d,x,y,u
                ldb     #8*3
                jmp     ftg_ix
gsa_e           leax    dlg_nomake,pcr
                stx     <r0
                jsr     DoDlgBox
gsa_no          orcc    #1
                rts
gw_nbuf         zmb     18
dlg_sname       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_sn1
                fcb     DBGETSTRING,16,34,r5,16
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
s_sn1           fcn     "Save the document as:"
dlg_nomake      fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_nm1
                fcb     DBTXTSTR,16,38
                fdb     s_nm2
                fcb     OK,16,70
                fcb     0
s_nm1           fcn     "The document could not be made:"
s_nm2           fcn     "the name is in use, or the disk full."
; what a new document's header block holds: the file's kinds, its class,
; the settings (the first page's number 1, a page 752 rows)
gw_hdr          fcb     $44,3,$83,APPL_DATA,1
                fcb     $4D,16
                fcc     "Write Image V2.1"
                fcb     $89,9,1,0,0,0,0,0,0,$F0,$02
                fcb     0


o_gw_save         jsr     GotoFirstMenu
                lbsr o_gw_upd
                bcc     gsv_x
gsv_e           leax    dlg_nosave,pcr
                stx     <r0
                jmp     DoDlgBox
gsv_x           rts
; gw_upd: the page on show written and the file brought up to date; carry
; set: it could not be (the untitled document's name not given, or a disk
; error: X)
o_gw_upd          tst     gw_isopen,pcr
                beq     gup_x
                lbsr    o_gw_wrpage
                bcs     gup_e
                jsr     UpdateRecordFile
                bcs     gup_e
                clr     gw_chg,pcr
gup_x           andcc   #$FE
gup_e           rts

; gw_ask (0.026, the TODO: "save changes?" on quit, close and
; open): if the document has changed since it was opened or last saved,
; "Save the changes to NAME?" Yes: saved (an untitled one asks its name);
; No: the page on show is left as it is on the disk (a page turned past
; was saved when it was turned, as geoWrite does); Cancel, or a save that
; failed: carry set, nothing done
o_gw_ask          tst     gw_isopen,pcr
                beq     gak_n
                lda     gw_dirty,pcr
                ora     gw_chg,pcr
                beq     gak_n
                leax    gw_name,pcr
                stx     <a2
                leax    dlg_ask,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #NO
                beq     gak_no
                cmpa    #YES
                bne     gak_c
                lbsr o_gw_upd
                bcc     gak_n
                tst     gw_unt,pcr      ; (untitled still: no name given)
                bne     gak_c
                leax    dlg_nosave,pcr  ; (could not: said, and nothing more
                stx     <r0             ;   done)
                jsr     DoDlgBox
gak_c           orcc    #1
                rts
gak_no          clr     gw_dirty,pcr
                clr     gw_chg,pcr
gak_n           andcc   #$FE
                rts
dlg_ask         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_ask1
                fcb     DBVARSTR,16,38
                fcb     a2
                fcb     YES,1,72
                fcb     NO,9,72
                fcb     CANCEL,17,72
                fcb     0
s_ask1          fcn     "Save the changes to"

dlg_nosave      fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_ns1
                fcb     DBTXTSTR,16,38
                fdb     s_ns2
                fcb     OK,16,70
                fcb     0
s_ns1           fcn     "The page could not be saved:"
s_ns2           fcn     "the disk is full or unreadable."
; the page on show into its record (its length: to its end code, the
; codes' own bytes passed over); carry set: not written
o_gw_wrpage       lda     #AO_SAVE        ; (0.035: an add-on told first)
                lbsr    ao_event
                tst     gw_unt,pcr      ; (0.020: not a file yet: its name
                beq     gwp_0           ;   asked, the file made)
                lbsr    o_gw_saveas
                bcs     gwp_x0
                lbsr    gw_show
gwp_0           lbsr    gf_drop         ; (0.012: File Tools needs room: the
                ldx     #fn_desc        ; (0.038: and the idle Font Library
                jsr     md_free         ;   and UI Library: they are read
                ldx     #ui_desc        ;   again when next called; on a 64K
                jsr     md_free         ;   CoCo 2 a long page leaves no room)
                lbsr    gw_reopen       ;   fonts' buffer back; the document's
                bcs     gwp_x           ;   file open again)
                lda     gw_page,pcr
                jsr     PointRecord
                bcs     gwp_x
                ldx     gw_buf,pcr
                stx     <r7
gwp_l           lda     ,x
                beq     gwp_e
                cmpa    #$11
                bne     gwp_1
                leax    27,x
                bra     gwp_l
gwp_1           cmpa    #$17
                bne     gwp_2
                leax    4,x
                bra     gwp_l
gwp_2           cmpa    #$10
                bne     gwp_3
                leax    5,x
                bra     gwp_l
gwp_3           leax    1,x
                bra     gwp_l
gwp_e           leax    1,x             ; (the end code too)
                tfr     x,d
                subd    <r7
                std     <r2
                jsr     WriteRecord
                bcs     gwp_x
                lda     gw_page,pcr     ; (0.044: into the pages in memory
                inca                    ;   at the next turn)
                sta     sw_pend,pcr
                tst     gw_dirty,pcr    ; (0.026: written changes: the
                beq     gwp_c           ;   document has changed since it was
                inc     gw_chg,pcr      ;   opened or updated)
gwp_c           clr     gw_dirty,pcr
gwp_x           rts
gwp_x0          rts
o_gw_flush        tst     gw_dirty,pcr    ; the page written if it was changed
                beq     gwf_x
                lbsr o_gw_wrpage
gwf_x           rts
