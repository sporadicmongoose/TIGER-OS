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
                clr     gw_end,pcr      ; (0.047: left set by the last drawing,
                ldx     gw_buf,pcr      ;   it ended this after one line)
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
                lbsr    rp_flow         ; (0.047) into the next page, if the
                lbcc    rpc_w           ;   pages are in memory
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
rpc_w           ldx     rp_s,pcr        ; then this page: to S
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
                tst     rp_fl,pcr       ; (0.047: flowed: this page put in
                beq     rpc_ad          ;   the pages in memory at the turn,
                lda     gw_page,pcr     ;   as a page written is)
                inca
                sta     sw_pend,pcr
                bra     rpc_dn
rpc_ad          lda     #1              ; (0.044: pages added: the pages in
                sta     sw_need,pcr     ;   memory built again at the turn)
rpc_dn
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

; (0.047, the sliding window's flow) the pages in memory and a page after
; this one: what is cut off is put at the next page's start in the sliding
; text, with the ruler and font in force before it (a mid-page ruler there
; is geoWrite's own), and that page's record written from the sliding text
; (WriteRecord, r7 = $FFFF); it is gone over in turn when it is next shown.
; Carry set: not done (no pages in memory, the last page, or the next one
; would pass RP_MAX), the new page put in as before.
rp_flow         clr     rp_fl,pcr
                tst     sw_on,pcr
                lbeq    rpf_no
                tst     sw_need,pcr
                lbne    rpf_no
                lda     gw_page,pcr
                inca
                cmpa    usedRecords
                lbhs    rpf_no
                cmpa    #61
                lbhs    rpf_no
                lbsr    sw_at           ; (D the next page's length)
                std     rp_nl,pcr
                ldx     rp_e,pcr        ; (a page break at the end: a page of
                lda     -1,x            ;   its own, put in as before - the
                cmpa    #$0C            ;   next page starts after a hard
                lbeq    rpf_no          ;   break, so nothing flows into it)
                ldd     rp_e,pcr        ; what moves: S to the end code,
                subd    rp_s,pcr        ;   and 31 bytes of ruler and font
                addd    #31
                std     rp_ml,pcr
                addd    rp_nl,pcr
                cmpd    #RP_MAX
                lbhi    rpf_no
                ldx     rp_s,pcr        ; the ruler and font put before S,
                leax    -31,x           ;   the 31 bytes there kept
                leau    rp_sv,pcr
                ldb     #31
rpf_s           lda     ,x+
                sta     ,u+
                decb
                bne     rpf_s
                ldx     rp_s,pcr
                leax    -31,x
                leau    rp_rul,pcr
                ldb     #27
rpf_h           lda     ,u+
                sta     ,x+
                decb
                bne     rpf_h
                lda     #$17
                sta     ,x+
                ldd     rp_fid,pcr
                stb     ,x+
                sta     ,x+
                lda     rp_fst,pcr
                sta     ,x+
                lda     gw_page,pcr     ; put in at the next page's start
                inca
                lbsr    sw_at
                ldd     rp_s,pcr
                subd    #31
                std     <r0
                ldd     rp_ml,pcr
                std     <r1
                jsr     SWInsert
                pshs    cc
                ldx     rp_s,pcr        ; the 31 bytes back
                leax    -31,x
                leau    rp_sv,pcr
                ldb     #31
rpf_b           lda     ,u+
                sta     ,x+
                decb
                bne     rpf_b
                puls    cc
                bcs     rpf_bad
                ldx     sw_p,pcr        ; its length
                leax    SWT,x
                ldb     gw_page,pcr
                incb
                lslb
                abx
                ldd     rp_nl,pcr
                addd    rp_ml,pcr
                std     ,x
                std     <r2
                lda     gw_page,pcr     ; its record written from it
                inca
                jsr     PointRecord
                bcs     rpf_bad
                lda     gw_page,pcr
                inca
                lbsr    sw_at
                ldd     rp_nl,pcr
                addd    rp_ml,pcr
                std     <r2
                ldd     #$FFFF
                std     <r7
                ldd     sw_p,pcr
                std     <r6
                addd    #256
                std     <r5
                jsr     WriteRecord
                bcs     rpf_bad
                inc     rp_fl,pcr
                andcc   #$FE
                rts
rpf_bad         lbsr    sw_free         ; (the pages in memory dropped: read
                lda     #1              ;   from their records again)
                sta     sw_need,pcr
rpf_no          orcc    #1
                rts
rp_fl           fcb     0
rp_nl           fdb     0
rp_ml           fdb     0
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
