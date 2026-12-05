;----------------------------------------------------------------------
; overlay H (TigerWRITE 0.038; the first of the big items, 2026-11-15):
; repagination. The page is gone over line by line as it is drawn, not
; drawing; where a line would end below the page's text height (the page's
; length less the header's and footer's: the header block's settings) or
; past RP_MAX bytes, the page is cut before that line: what is above it
; written as this page, the rest as a new page put in after it (a page
; record starts with the ruler and font in force: they are put first). The
; cursor, if it was in what moved, goes with it to the new page. Only a
; document with a file (an untitled one is one page). Carry clear: cut.
; (The pages after are not gone over now: each when it is next written.)
;----------------------------------------------------------------------
RP_MAX          equ     6900
o_gw_repag      tst     gw_isopen,pcr
                lbeq    rp_no
                tst     gw_unt,pcr
                lbne    rp_no
                ldb     gw_set+7,pcr    ; the text's height: the page's
                lda     gw_set+8,pcr    ;   length less the header's and
                pshs    d               ;   the footer's
                ldb     gw_set+3,pcr
                lda     gw_set+4,pcr
                pshs    d
                ldb     gw_set+5,pcr
                lda     gw_set+6,pcr
                addd    ,s++
                std     rp_h,pcr
                puls    d
                subd    rp_h,pcr
                bhi     rp_h1
                ldd     #752
rp_h1           std     rp_h,pcr
                ldd     #9              ; gone over as gw_render does
                std     gw_fid,pcr
                clr     gw_fst,pcr
                lbsr    pl_font
                lda     #1
                sta     gw_pf,pcr
                ldx     gw_buf,pcr
                stx     gw_p,pcr
                ldd     #0
                std     rp_y,pcr
                std     rp_first,pcr
rp_lp           ldx     gw_p,pcr
                lda     ,x
                cmpa    #$11
                bne     rp_1
                lbsr    pl_ruler
                bra     rp_lp
rp_1            stx     gw_ls,pcr
                ldd     rp_first,pcr    ; (the first line: never cut before)
                bne     rp_2
                stx     rp_first,pcr
rp_2            ldd     gw_fid,pcr      ; the font in force at its start
                std     rp_fid,pcr
                lda     gw_fst,pcr
                sta     rp_fst,pcr
                clr     gw_dr,pcr
                clr     gw_pcr,pcr
                lbsr    pl_start
                lbsr    pl_line
                ldx     gw_ls,pcr
                cmpx    rp_first,pcr
                beq     rp_3
                ldd     gw_pe,pcr       ; past the bytes a page may hold?
                subd    gw_buf,pcr
                cmpd    #RP_MAX
                bhi     rp_cut
rp_3            lda     gw_asc,pcr      ; its rows
                adda    gw_dsc,pcr
                adda    gw_lead,pcr
                tfr     a,b
                clra
                addd    rp_y,pcr
                std     rp_y,pcr
                ldx     gw_ls,pcr
                cmpx    rp_first,pcr
                beq     rp_4
                cmpd    rp_h,pcr        ; below the page's foot?
                bhi     rp_cut
rp_4            lda     gw_pcr,pcr
                sta     gw_pf,pcr
                ldx     gw_pe,pcr
                stx     gw_p,pcr
                tst     gw_end,pcr
                lbeq    rp_lp
                jsr     UseSystemFont   ; all of it fits
                bsr     rp_vl
rp_no           orcc    #1
                rts
; (reading a font closes the document's record file: noted, so that
; gw_reopen opens it again)
rp_vl           tst     f_vlir_open
                bne     rpv_x
                clr     gw_vl,pcr
rpv_x           rts
; cut at gw_ls (S): the page above it written, the rest a new page
rp_cut          jsr     UseSystemFont
                bsr     rp_vl
                ldx     gw_ls,pcr
                stx     rp_s,pcr
                ldx     gw_rul,pcr      ; the ruler in force there kept
                leau    rp_rul,pcr
                ldb     #27
rpc_r           lda     ,x+
                sta     ,u+
                decb
                bne     rpc_r
                lbsr    gf_drop         ; (File Tools' room; the file open)
                ldx     #fn_desc        ; (0.038: and the idle Font Library
                jsr     md_free         ;   and UI Library: they are read
                ldx     #ui_desc        ;   again when next called; on a 64K
                jsr     md_free         ;   CoCo 2 a long page leaves no room)
                lbsr    gw_reopen
                lbcs    rp_no
                lbsr    ed_eot          ; the page's end code
                stx     rp_e,pcr
                lda     gw_page,pcr     ; first the new page, after this one:
                inca                    ;   the next (if there is one) moved
                jsr     PointRecord     ;   up, an empty record in its place
                lbcs    rp_no           ;   (TIGER 0.635's InsertRecord);
                cmpx    #0              ;   nothing is cut until it is
                bne     rpc_n           ;   written: no text can be lost
                jsr     InsertRecord
                lbcs    rp_no
rpc_n
                ldx     rp_s,pcr        ; its start: the 31 bytes before S
                leax    -31,x           ;   kept, the ruler and the font put
                leau    rp_sv,pcr       ;   there for the record's start
                ldb     #31
rpc_s           lda     ,x+
                sta     ,u+
                decb
                bne     rpc_s
                ldx     rp_s,pcr
                leax    -31,x
                leau    rp_rul,pcr
                ldb     #27
rpc_h           lda     ,u+
                sta     ,x+
                decb
                bne     rpc_h
                lda     #$17
                sta     ,x+
                ldd     rp_fid,pcr      ; (the font's number low byte first)
                stb     ,x+
                sta     ,x+
                lda     rp_fst,pcr
                sta     ,x+
                ldx     rp_s,pcr
                leax    -31,x
                stx     <r7
                ldd     rp_e,pcr
                subd    rp_s,pcr
                addd    #32
                std     <r2
                jsr     WriteRecord
                pshs    cc
                ldx     rp_s,pcr        ; the 31 bytes back
                leax    -31,x
                leau    rp_sv,pcr
                ldb     #31
rpc_b           lda     ,u+
                sta     ,x+
                decb
                bne     rpc_b
                puls    cc
                lbcs    rp_no
                ldx     rp_s,pcr        ; then this page: to S
                lda     ,x
                sta     rp_b0,pcr
                clr     ,x
                lda     gw_page,pcr
                jsr     PointRecord
                bcs     rpc_f
                ldx     gw_buf,pcr
                stx     <r7
                ldd     rp_s,pcr
                subd    gw_buf,pcr
                addd    #1
                std     <r2
                jsr     WriteRecord
rpc_f           ldx     rp_s,pcr
                lda     rp_b0,pcr
                sta     ,x
                lbcs    rp_no
                jsr     UpdateRecordFile
                lda     #1              ; (0.044: pages added: the pages in
                sta     sw_need,pcr     ;   memory built again at the turn)
                clr     gw_dirty,pcr    ; (written)
                inc     gw_chg,pcr
                clr     gl_n,pcr
                clr     pc_n,pcr
                clr     ed_qv,pcr
                ldd     gw_cur,pcr      ; the cursor in what moved: it goes
                cmpd    rp_s,pcr        ;   to the new page
                bhs     rpc_m
                ldx     rp_s,pcr        ; (else: this page ends at S)
                clr     ,x
                andcc   #$FE
                rts
rpc_m           subd    rp_s,pcr
                addd    #31
                std     rp_s,pcr        ; (its place on the new page)
                lda     gw_page,pcr
                inca
                sta     gw_page,pcr
                lbsr    gw_load
                ldd     rp_s,pcr
                addd    gw_buf,pcr
                tfr     d,x
                lbsr    ed_norm
                stx     gw_cur,pcr
                clr     gw_top,pcr
                lbsr    gw_show
                andcc   #$FE
                rts
rp_h            fdb     0
rp_y            fdb     0
rp_first        fdb     0
rp_fid          fdb     0
rp_fst          fcb     0
rp_s            fdb     0
rp_e            fdb     0
rp_b0           fcb     0
rp_rul          rmb     27
rp_sv           rmb     31
