; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; ovk.asm (TigerWRITE 0.043): options > change, on DeskMate's model: one
; text put in place of another from the cursor to the document's end, page
; by page, and how many said. Capitals and small letters alike; a code
; breaks a match. A page full (7000 bytes, or no room): it stops there.
; Turning a page writes the changed one (overlays H and B), so this one is
; read again after (gw_jturn): what it keeps is in a frame on the stack.
;----------------------------------------------------------------------
FR_F            equ     0               ; the frame: the text to find, the
FR_R            equ     32              ;   text to put, how many
FR_N            equ     64
FR_SZ           equ     66
o_gw_change     jsr     GotoFirstMenu
                tst     gw_isopen,pcr
                lbeq    och_x
                leas    -FR_SZ,s
                leax    FR_F,s
                leau    dlg_fd,pcr
                clrb
                lbsr    fr_ask
                bcs     och_q
                leax    FR_R,s
                leau    dlg_ch,pcr
                ldb     #1              ; (may be empty: the text taken out)
                lbsr    fr_ask
                bcs     och_q
                ldd     #0
                std     FR_N,s
                ldx     gw_cur,pcr      ; this page from the cursor
och_pg          leau    ,s
                stu     fk_fr,pcr
                lbsr    fr_page
                bcs     och_e           ; (full: stopped)
                tst     gw_unt,pcr
                bne     och_e
                lda     gw_page,pcr     ; the next (this one written)
                inca
                lbsr    gw_jturn
                beq     och_e
                ldx     gw_cur,pcr
                bra     och_pg
och_e           lbsr    gw_show
                ldd     FR_N,s
                leay    fr_num,pcr
                lbsr    fr_dec
                leax    fr_num,pcr
                stx     <r5
                leax    dlg_cd,pcr
                stx     <r0
                jsr     DoDlgBox
och_q           leas    FR_SZ,s
och_x           rts
; X = a place: every one found from there changed; carry set: the page
; full. The cursor then at the page's start
fr_page         ldu     fk_fr,pcr
                leau    FR_F,u
                lbsr    fr_scan
                bcs     frp_d
                lbsr    fr_rep          ; X past what was put in
                bcs     frp_f
                ldu     fk_fr,pcr
                ldd     FR_N,u
                addd    #1
                std     FR_N,u
                bra     fr_page
frp_f           lbsr    ed_home
                orcc    #1
                rts
frp_d           lbsr    ed_home
                andcc   #$FE
                rts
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

; X = where the found text starts: the other put in its place (the page's
; buffer made bigger if it must be; a page past 7000 bytes: not). X past
; it; carry set: no room
fr_rep          tfr     x,d
                subd    gw_buf,pcr
                std     fr_o,pcr        ; (a place kept as an offset: the
                ldx     fk_fr,pcr        ;   buffer may move as it grows)
                lbsr    fr_len
                stb     fr_lf,pcr
                ldx     fk_fr,pcr
                leax    FR_R,x
                lbsr    fr_len
                stb     fr_lr,pcr
frr_r           lbsr    ed_eot          ; the page's size with the change
                tfr     x,d
                subd    gw_buf,pcr
                addd    #1
                addb    fr_lr,pcr
                adca    #0
                subb    fr_lf,pcr
                sbca    #0
                cmpd    #7000
                bhi     frr_no
                cmpa    gw_bpg,pcr
                blo     frr_ok
                lbsr    gb_grow
                bcc     frr_r
frr_no          orcc    #1
                rts
frr_ok          lbsr    ed_eot
                stx     fr_e,pcr        ; the end code
                ldd     gw_buf,pcr
                addd    fr_o,pcr
                std     fr_m,pcr        ; the found text
                ldb     fr_lr,pcr
                cmpb    fr_lf,pcr
                beq     frr_cp
                bhi     frr_up
                ldx     fr_m,pcr        ; shorter: the rest down
                ldb     fr_lf,pcr
                abx
                ldy     fr_m,pcr
                ldb     fr_lr,pcr
                leay    b,y
frr_d           lda     ,x+
                sta     ,y+
                cmpx    fr_e,pcr
                bls     frr_d
                bra     frr_cp
frr_up          subb    fr_lf,pcr       ; longer: the rest up, from its end
                ldx     fr_e,pcr
                leay    b,x
                ldd     fr_m,pcr
                addb    fr_lf,pcr
                adca    #0
                std     fr_o,pcr        ; (where to stop)
frr_u           lda     ,x
                sta     ,y
                cmpx    fr_o,pcr
                beq     frr_cp
                leax    -1,x
                leay    -1,y
                bra     frr_u
frr_cp          ldx     fk_fr,pcr        ; the new text in
                leax    FR_R,x
                ldy     fr_m,pcr
                ldb     fr_lr,pcr
                beq     frr_e
frr_c           lda     ,x+
                sta     ,y+
                decb
                bne     frr_c
frr_e           lda     #1
                sta     gw_dirty,pcr
                clr     gl_n,pcr        ; (the lines measured again)
                clr     pc_n,pcr
                tfr     y,x
                andcc   #$FE
                rts

; D: its digits at Y, 0-ended
fr_dec          pshs    d
                leax    frd_p,pcr
                ldb     #5
                pshs    b
                clr     ,-s             ; 0 a digit shown, 1 left, 2 the value
frd_n           lda     #'0'-1
                pshs    a
                ldd     3,s
frd_s           inc     ,s
                subd    ,x
                bcc     frd_s
                addd    ,x++
                std     3,s
                puls    a
                cmpa    #'0'
                bne     frd_o
                tst     ,s
                bne     frd_o
                ldb     1,s             ; (the units always)
                cmpb    #1
                bne     frd_k
frd_o           sta     ,y+
                inc     ,s
frd_k           dec     1,s
                bne     frd_n
                clr     ,y
                leas    4,s
                rts
frd_p           fdb     10000,1000,100,10,1

dlg_fd          fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_fd
                fcb     DBGETSTRING,16,34,r5,30
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
dlg_ch          fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_ch
                fcb     DBGETSTRING,16,34,r5,30
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
dlg_cd          fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,30
                fdb     s_cd
                fcb     DBVARSTR,90,30,r5
                fcb     OK,16,70
                fcb     0
s_fd            fcn     "Find:"
s_ch            fcn     "Change it to:"
s_cd            fcn     "Changed:"
fk_fr           fdb     0               ; the frame (set for each page)
fr_lf           fcb     0               ; the two texts' lengths,
fr_lr           fcb     0
fr_o            fdb     0               ;   the found text's place (offset),
fr_m            fdb     0               ;   then its address, the end code
fr_e            fdb     0
fr_num          rmb     6
