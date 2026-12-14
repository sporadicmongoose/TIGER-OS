; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; ovi.asm (TigerWRITE 0.041; 2026-11-17): file > save as.. An untitled document: as
; save (its name asked). Otherwise the new name asked, a new record file
; made (File Tools' 8, the header as a new document's), the page on show
; written into it from memory first, then every other page read from the
; document (gw_load) and written as the same record, until a page with
; nothing after the one on show; the document is then the new file, its
; page on show read again. The old file keeps what it had: the page on
; show as last saved (pages turned past were written when turned, as
; geoWrite does).
o_gw_svas       jsr     GotoFirstMenu
                tst     gw_isopen,pcr
                lbeq    sva_x
                tst     gw_unt,pcr
                lbne    gw_save
                lda     gw_page,pcr
                sta     sva_pg,pcr
                clr     sva_nm,pcr
                leax    sva_nm,pcr
                stx     <r5
                leax    dlg_svas,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OK
                beq     sva_1
                cmpa    #DBGETSTRING
                lbne    sva_x
sva_1           tst     sva_nm,pcr
                lbeq    sva_x
                ldx     #tk_desc        ; (the Toolkit, for the name's field,
                jsr     md_free         ;   let go: File Tools' room; and the
                lbsr    gf_drop         ;   fonts and the UI Library, read
                ldx     #fn_desc        ;   again when next called)
                jsr     md_free
                ldx     #ui_desc
                jsr     md_free
                lbsr    sva_cl
                leax    sva_nm,pcr
                stx     <r0
                leax    sva_hdr,pcr
                stx     <r1
                lda     #APPL_DATA
                sta     <r2L
                lbsr    sva_ft
                bcs     sva_e
                lbsr    ed_eot          ; the page on show, as it is
                leax    1,x
                tfr     x,d
                subd    gw_buf,pcr
                std     gl_len,pcr
                lda     sva_pg,pcr
                bsr     sva_wr
                bcs     sva_e
                clr     sva_i,pcr
sva_l           lda     sva_i,pcr
                cmpa    sva_pg,pcr
                beq     sva_n           ; (written already)
                lbsr    gw_load         ; a page from the document
                lbsr    sva_cl
                ldd     gl_len,pcr
                bne     sva_w
                lda     sva_i,pcr       ; (none: past the page on show, all
                cmpa    sva_pg,pcr      ;   copied)
                bhi     sva_d
                bra     sva_n
sva_w           lda     sva_i,pcr
                bsr     sva_wr
                bcs     sva_e
sva_n           inc     sva_i,pcr
                lda     sva_i,pcr
                cmpa    #61
                blo     sva_l
sva_d           leax    sva_nm,pcr      ; the document is now the new file
                leau    gw_name,pcr
                ldb     #17
sva_c           lda     ,x+
                sta     ,u+
                decb
                bne     sva_c
                clr     gw_chg,pcr
                clr     gw_dirty,pcr
                bra     sva_r
sva_e           bsr     sva_cl
                leax    dlg_svno,pcr
                stx     <r0
                jsr     DoDlgBox
sva_r           bsr     sva_cl          ; the page that was on show, again
                clr     gw_top,pcr
                lda     sva_pg,pcr
                lbsr    gw_load
                lbra    gw_show
sva_x           rts
; A = a record: the page buffer's gl_len bytes written as it in the new
; file; carry set: not
sva_wr          pshs    a
                leax    sva_nm,pcr
                stx     <r0
                jsr     OpenRecordFile
                puls    a
                bcs     svw_x
                jsr     PointRecord
                bcs     svw_e
                ldx     gw_buf,pcr
                stx     <r7
                ldd     gl_len,pcr
                std     <r2
                jsr     WriteRecord
                bcs     svw_e
                jmp     CloseRecordFile
svw_e           jsr     CloseRecordFile
                orcc    #1
svw_x           rts
; File Tools' routine 8, as the Kernal's own entries call it (the gate
; takes the registers from the stack)
sva_ft          leas    -2,s
                pshs    d,x,y,u
                ldb     #8*3
                jmp     ftg_ix
; the document's file closed (gw_load leaves it open)
sva_cl          tst     gw_vl,pcr
                beq     svc_x
                jsr     CloseRecordFile
                clr     gw_vl,pcr
svc_x           rts
sva_pg          fcb     0
sva_i           fcb     0
sva_nm          zmb     18
dlg_svas        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_sv1
                fcb     DBGETSTRING,16,34,r5,16
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
s_sv1           fcn     "Save a copy of it as:"
dlg_svno        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_sn1
                fcb     DBTXTSTR,16,38
                fdb     s_sn2
                fcb     OK,16,70
                fcb     0
s_sn1           fcn     "The copy could not be made: the name"
s_sn2           fcn     "is in use, or the disk is full."
; a new document's header block (as ovb.asm's gw_hdr)
sva_hdr         fcb     $44,3,$83,APPL_DATA,1
                fcb     $4D,16
                fcc     "Write Image V2.1"
                fcb     $89,9,1,0,0,0,0,0,0,$F0,$02
                fcb     0
; (0.043) a document that could not be opened: said (moved from the
; resident part for room)
o_gw_noopen     leax    dlg_noopen,pcr
                stx     <r0
                jmp     DoDlgBox
dlg_noopen      fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_no1
                fcb     DBTXTSTR,16,38
                fdb     s_no2
                fcb     OK,16,70
                fcb     0
s_no1           fcn     "This document could not"
s_no2           fcn     "be opened."

