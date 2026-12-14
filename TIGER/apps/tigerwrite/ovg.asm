; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; overlay G (TigerWRITE 0.036; item 4): a font or a style applied - to the
; selection, or at the cursor for what is typed next. ap_op: 0 the font
; ap_fid (the style kept), 1 the style bit ap_bits turned on or off (on if
; the text's start does not have it), 2 plain. Font changes ($17, the ID
; word, the style) inside the selection are changed the same way; one is
; put at its start, and the one in force at its end put back after it
; (unless a font change or the page's end is there already).
;----------------------------------------------------------------------
o_gw_plain      lda     #2
                clrb
                bra     ogs_s
o_gw_bold       ldb     #$40
                bra     ogs_t
o_gw_italic     ldb     #$10
                bra     ogs_t
o_gw_outline    ldb     #$08
                bra     ogs_t
o_gw_under      ldb     #$80
ogs_t           lda     #1
ogs_s           sta     ap_op,pcr
                stb     ap_bits,pcr
o_gw_apply      jsr     GotoFirstMenu
                tst     gw_isopen,pcr
                lbeq    oga_x
                clr     ap_gt,pcr
                ldx     gw_cur,pcr      ; the places, as offsets (the buffer
                tfr     x,d             ;   may move as it grows)
                subd    gw_buf,pcr
                std     ap_po,pcr
                std     ap_qo,pcr
                tst     ed_sel,pcr
                beq     oga_r
                ldd     ed_sa,pcr
                subd    gw_buf,pcr
                std     ap_po,pcr
                ldd     ed_sb,pcr
                subd    gw_buf,pcr
                std     ap_qo,pcr
oga_r           lbsr    ed_eot          ; room for 8 bytes more
                tfr     x,d
                subd    gw_buf,pcr
                addd    #9
                cmpd    #7000
                lbhi    oga_x
                cmpa    gw_bpg,pcr
                blo     oga_ok
                lbsr    gb_grow
                bcc     oga_r
                tst     ap_gt,pcr       ; (no room: the fonts given back -
                lbne    oga_x           ;   read again as the page is drawn -
                inc     ap_gt,pcr       ;   and tried once more)
                lbsr    gf_drop
                bra     oga_r
oga_ok          ldd     ap_qo,pcr       ; the font in force at the end
                addd    gw_buf,pcr
                tfr     d,x
                leay    ap_rq,pcr
                lbsr    ap_at
                ldd     ap_po,pcr       ; and at the start, changed
                addd    gw_buf,pcr
                tfr     d,x
                leay    ap_np,pcr
                lbsr    ap_at
                lda     ap_np+3,pcr     ; (a style: on or off, by the start)
                anda    ap_bits,pcr
                clr     ap_set,pcr
                tsta
                bne     oga_s
                inc     ap_set,pcr
oga_s           leau    ap_np,pcr
                lbsr    ap_tr
                ldd     ap_po,pcr       ; the font changes inside
                addd    gw_buf,pcr
                tfr     d,x
                ldd     ap_qo,pcr
                addd    gw_buf,pcr
                std     ap_e,pcr
oga_l           cmpx    ap_e,pcr
                bhs     oga_i
                lda     ,x
                cmpa    #$17
                bne     oga_1
                tfr     x,u
                lbsr    ap_tr
                leax    4,x
                bra     oga_l
oga_1           cmpa    #$11
                bne     oga_2
                leax    27,x
                bra     oga_l
oga_2           cmpa    #$10
                bne     oga_3
                leax    5,x
                bra     oga_l
oga_3           leax    1,x
                bra     oga_l
oga_i           ldx     ap_e,pcr        ; the end's font put back after
                clr     ap_q4,pcr
                lda     ,x
                beq     oga_p
                cmpa    #$17
                beq     oga_p
                leay    ap_rq,pcr
                lbsr    ap_ins
                inc     ap_q4,pcr
oga_p           ldd     ap_po,pcr       ; the new one at the start
                addd    gw_buf,pcr
                tfr     d,x
                leay    ap_np,pcr
                lbsr    ap_ins
                ldd     ap_po,pcr       ; the cursor: after the new one (no
                addd    #4              ;   selection: what is typed takes
                tst     ed_sel,pcr      ;   it), or at the selection's end
                beq     oga_c
                ldd     ap_qo,pcr
                addd    #4
oga_c           addd    gw_buf,pcr
                std     gw_cur,pcr
                clr     ap_ks,pcr       ; (a selection: kept, from the new font
                tst     ed_sel,pcr      ;   change to its end; ap_done shows it
                beq     oga_k           ;   again)
                inc     ap_ks,pcr
                std     ed_sb,pcr
                ldd     ap_po,pcr
                addd    gw_buf,pcr
                std     ed_sa,pcr
oga_k           clr     ed_sel,pcr
                clr     gl_n,pcr
                clr     pc_n,pcr
                clr     ed_qv,pcr
                lda     #1
                sta     gw_dirty,pcr
                lbra    ap_done         ; (resident: the font read, drawn)
oga_x           rts

; U = a font change: changed by ap_op
ap_tr           lda     ap_op,pcr
                bne     apt_1
                ldd     ap_fid,pcr
                std     1,u
                rts
apt_1           cmpa    #2
                bne     apt_2
                clr     3,u
                rts
apt_2           lda     3,u
                tst     ap_set,pcr
                beq     apt_c
                ora     ap_bits,pcr
                sta     3,u
                rts
apt_c           ldb     ap_bits,pcr
                comb
                andb    3,u
                stb     3,u
                rts

; X = a place: the font change in force there into Y (4 bytes)
ap_at           pshs    x
                ldd     #$1700          ; (none: the system font)
                std     ,y
                ldd     #$0900
                std     2,y
                ldx     gw_buf,pcr
apa_l           cmpx    ,s
                bhs     apa_x
                lda     ,x
                beq     apa_x
                cmpa    #$17
                bne     apa_1
                ldd     ,x
                std     ,y
                ldd     2,x
                std     2,y
                leax    4,x
                bra     apa_l
apa_1           cmpa    #$11
                bne     apa_2
                leax    27,x
                bra     apa_l
apa_2           cmpa    #$10
                bne     apa_3
                leax    5,x
                bra     apa_l
apa_3           leax    1,x
                bra     apa_l
apa_x           puls    x,pc

; X = a place, Y = 4 bytes: put in there (the rest moved up)
ap_ins          pshs    x,y
                lbsr    ed_eot
apn_m           lda     ,x
                sta     4,x
                cmpx    ,s
                beq     apn_c
                leax    -1,x
                bra     apn_m
apn_c           puls    x,y
                ldd     ,y
                std     ,x
                ldd     2,y
                std     2,x
                rts
ap_np           fcb     0,0,0,0
ap_rq           fcb     0,0,0,0
ap_po           fdb     0
ap_qo           fdb     0
ap_e            fdb     0
ap_set          fcb     0
ap_q4           fcb     0
ap_gt           fcb     0
