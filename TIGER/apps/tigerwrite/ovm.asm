; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; (0.049) overlay M: the cut that overlay H asked for (rp_s, rp_rulp,
; rp_fid, rp_fst set there): the page above it written, the rest flowed into
; the next page or put in as a new one
RP_MAX          equ     6900
; cut at gw_ls (S): the page above it written, the rest a new page
o_rp_cut        ldx     rp_s,pcr        ; (0.049) a ruler and font at S
                stx     rp_h0,pcr       ;   already: no header put before
                clr     rp_hl,pcr       ;   it (it doubled them each time
                lda     ,x              ;   text flowed), else 31 bytes
                cmpa    #$11
                bne     rpc_31
                lda     27,x
                cmpa    #$17
                beq     rpc_0
rpc_31          leax    -31,x
                stx     rp_h0,pcr
                lda     #31
                sta     rp_hl,pcr
rpc_0           ldx     rp_rulp,pcr     ; the ruler in force there kept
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
                lbsr    rph_put         ; its start: the ruler and font
                ldx     rp_h0,pcr
                stx     <r7
                ldd     rp_e,pcr
                subd    rp_h0,pcr
                addd    #1
                std     <r2
                jsr     WriteRecord
                pshs    cc
                lbsr    rph_back        ; the 31 bytes back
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
                addb    rp_hl,pcr       ; (the header's bytes, if any)
                adca    #0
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
                subd    rp_h0,pcr       ;   and the ruler and font if put
                std     rp_ml,pcr
                addd    rp_nl,pcr
                cmpd    #RP_MAX
                lbhi    rpf_no
                lbsr    rph_put         ; the ruler and font before S
                lda     gw_page,pcr     ; put in at the next page's start
                inca
                lbsr    sw_at
                ldd     rp_h0,pcr
                std     <r0
                ldd     rp_ml,pcr
                std     <r1
                jsr     SWInsert
                pshs    cc
                lbsr    rph_back        ; the 31 bytes back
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
                inc     sw_fl,pcr       ; (0.049: that page cut in turn)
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
rp_e            fdb     0
rp_b0           fcb     0
rp_rul          rmb     27
rp_sv           rmb     31
rp_no           orcc    #1
                rts
; (0.049) the header before S: the 31 bytes there kept, the ruler and font
; put (rph_put); put back (rph_back); nothing when rp_hl is 0
rph_put         tst     rp_hl,pcr
                beq     rph_x
                ldx     rp_h0,pcr
                leau    rp_sv,pcr
                ldb     #31
rph_s           lda     ,x+
                sta     ,u+
                decb
                bne     rph_s
                ldx     rp_h0,pcr
                leau    rp_rul,pcr
                ldb     #27
rph_h           lda     ,u+
                sta     ,x+
                decb
                bne     rph_h
                lda     #$17
                sta     ,x+
                ldd     rp_fid,pcr      ; (the font's number low byte first)
                stb     ,x+
                sta     ,x+
                lda     rp_fst,pcr
                sta     ,x
rph_x           rts
rph_back        pshs    cc
                tst     rp_hl,pcr
                beq     rphb_x
                ldx     rp_h0,pcr
                leau    rp_sv,pcr
                ldb     #31
rph_b           lda     ,u+
                sta     ,x+
                decb
                bne     rph_b
rphb_x          puls    cc,pc
rp_h0           fdb     0
rp_hl           fcb     0
rp_vl           tst     f_vlir_open
                bne     rpvm_x
                clr     gw_vl,pcr
rpvm_x          rts
