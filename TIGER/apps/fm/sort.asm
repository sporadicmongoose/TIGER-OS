; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
av_set          sta     dt_view,pcr
                jsr     GotoFirstMenu
                bsr     dt_sort
                clr     dt_cur_page,pcr
                tst     dt_win_open,pcr
                beq     *+5            
                lbra    dt_page_redraw
                rts
; dt_sort: DT_ORD and dt_vn from dt_view: the files it shows (all, or the
; applications or desk accessories), sorted. (0.572: up to 255 files, none
; of them kept: by icon, the folder's own order, nothing is read; any
; other view walks the folder once, each file's type looked at and, for a
; sorted view, a key made of it - 16 bytes a file in pool pages taken for
; the sort, 8 when there is less room, the folder's order when there is
; none - then a Shell sort. Size and date: the larger and the newer first,
; then by name; type: then by name.)
dt_sort         lda     #$FF            ; (the rows kept: of another order)
                leax    dt_rtag,pcr
                sta     ,x
                sta     1,x
                sta     2,x
                sta     3,x
                clr     dt_vn,pcr
                ldd     #0
                std     dt_kb,pcr
                lda     dt_view,pcr
                beq     dts_id
                cmpa    #DV_APPL
                bhs     dts_ps          ; the types only: no keys
                lda     dt_file_count,pcr
                cmpa    #2
                blo     dts_id
                ldb     #16
                bsr     dts_al
                bcc     dts_ps
                ldb     #8
                bsr     dts_al
                bcc     dts_ps
dts_id          clrb                    ; the folder's order
dts_i           cmpb    dt_file_count,pcr
                bhs     dts_ix
                leax    DT_ORD,pcr
                abx
                stb     ,x
                incb
                bra     dts_i
dts_ix          stb     dt_vn,pcr
                rts
; B = a key's size: pool pages for every file's; carry set: no room
dts_al          stb     dt_ew,pcr
                lda     dt_file_count,pcr
                mul
                cmpd    #FM_KEYS        ; (0.649) few enough: the icon cache's
                bhi     dal_p           ;   room (fixed RAM; the pool is often
                clr     dt_kpg,pcr      ;   full beside the deskTop), its icons
                ldx     #DT_ICACHE      ;   read again after (dts_r)
                stx     dt_kb,pcr
                andcc   #$FE
                rts
dal_p           addd    #255
                tfr     a,b
                stb     dt_kpg,pcr
                jsr     mm_alloc
                bcs     dal_x
                stx     dt_kb,pcr
dal_x           rts
dts_ps          clr     dt_si,pcr             ; the folder's files, one by one
                jsr     Get1stDirEntry
dts_p           bcs     dts_pe
                cmpy    #0
                bne     dts_pe
                lda     dt_si,pcr
                cmpa    dt_file_count,pcr
                bhs     dts_pe
                lbsr    dt_typ
                sta     dt_kt,pcr
                ldb     dt_view,pcr
                cmpb    #DV_APPL
                blo     dts_in
                cmpa    #APPLICATION
                beq     dts_ap
                cmpa    #DESK_ACC
                bne     dts_nx
                lda     #DV_DACC
                bra     dts_cv
dts_ap          lda     #DV_APPL
dts_cv          cmpa    dt_view,pcr
                bne     dts_nx
dts_in          ldx     dt_kb,pcr
                beq     dts_o
                lda     dt_vn,pcr
                lbsr    dt_eadr
                tfr     x,u
                lbsr    dt_mkkey
                bra     dts_c
dts_o           ldb     dt_vn,pcr
                leax    DT_ORD,pcr
                abx
                lda     dt_si,pcr
                sta     ,x
dts_c           inc     dt_vn,pcr
dts_nx          inc     dt_si,pcr
                jsr     GetNxtDirEntry
                bra     dts_p
dts_pe          ldx     dt_kb,pcr
                beq     dts_x
                lbsr    dt_shell
                clr     dt_si,pcr             ; the order into DT_ORD
dts_w           lda     dt_si,pcr
                cmpa    dt_vn,pcr
                bhs     dts_r
                lbsr    dt_eadr
                ldb     dt_ew,pcr
                decb
                lda     b,x
                ldb     dt_si,pcr
                leax    DT_ORD,pcr
                abx
                sta     ,x
                inc     dt_si,pcr
                bra     dts_w
dts_r           ldx     dt_kb,pcr
                ldb     dt_kpg,pcr
                beq     dts_ic          ; (the icon cache's room: its icons
                jsr     mm_rel          ;   to be read again)
                rts
dts_ic          leax    dt_icv,pcr
                ldb     #DT_MAXF
dts_iv          clr     ,x+
                decb
                bne     dts_iv
dts_x           rts

; A = a key's number: X = it
dt_eadr         ldb     dt_ew,pcr
                mul
                addd    dt_kb,pcr
                tfr     d,x
                rts

; U = a key, made of the file in dirEntryBuf (its type dt_kt, its number
; dt_si, the key's last byte)
dt_mkkey        tfr     u,y
                ldb     dt_ew,pcr
                decb
                leau    b,u
                lda     dt_view,pcr
                cmpa    #DV_TYPE
                bne     dmk_1
                lda     dt_kt,pcr
                sta     ,y+
                bra     dmk_n
dmk_1           ldb     #2
                ldx     #dirEntryBuf+OFF_SIZE
                cmpa    #DV_SIZE
                beq     dmk_c
                ldb     #5
                ldx     #dirEntryBuf+OFF_YEAR
                cmpa    #DV_DATE
                bne     dmk_n
dmk_c           lda     ,x+             ; larger, newer: first
                coma
                sta     ,y+
                decb
                bne     dmk_c
dmk_n           ldx     #dirEntryBuf+OFF_FNAME ; then the name (A-Z, a = A)
dmk_l           pshs    u
                cmpy    ,s++
                bhs     dmk_x
                lda     ,x+
                bsr     dtb_up
                sta     ,y+
                bra     dmk_l
dmk_x           lda     dt_si,pcr
                sta     ,u
                rts
dtb_up          cmpa    #$A0            ; (the name's padding: before any
                bne     dtu_1           ;   letter, so "Clock" comes before
                clra                    ;   "Clock Info")
dtu_1           cmpa    #'a
                blo     dtu_x
                cmpa    #'z
                bhi     dtu_x
                suba    #$20
dtu_x           rts

; The keys (dt_vn of them, dt_ew bytes each, at dt_kb) into order
dt_shell        lda     dt_vn,pcr
                sta     dt_gap,pcr
dsh_g           lsr     dt_gap,pcr
                beq     dsh_x
                lda     dt_gap,pcr
                sta     dt_sb,pcr
dsh_i           lda     dt_sb,pcr
                cmpa    dt_vn,pcr
                bhs     dsh_g
                sta     dt_sj,pcr
dsh_j           lda     dt_sj,pcr
                cmpa    dt_gap,pcr
                blo     dsh_n
                lbsr    dt_eadr
                tfr     x,u
                lda     dt_sj,pcr
                suba    dt_gap,pcr
                lbsr    dt_eadr
                ldb     dt_ew,pcr
                pshs    x,u
dsh_c           lda     ,x+
                cmpa    ,u+
                blo     dsh_ok
                bhi     dsh_sw
                decb
                bne     dsh_c
dsh_ok          puls    x,u
                bra     dsh_n
dsh_sw          puls    x,u
                ldb     dt_ew,pcr
dsh_s           lda     ,x
                pshs    a
                lda     ,u
                sta     ,x+
                puls    a
                sta     ,u+
                decb
                bne     dsh_s
                lda     dt_sj,pcr
                suba    dt_gap,pcr
                sta     dt_sj,pcr
                bra     dsh_j
dsh_n           inc     dt_sb,pcr
                bne     dsh_i
dsh_x           rts
FM_KEYS         equ     1024            ; (0.649) the sort's keys in the icon
                                        ;   cache (DT_ICACHE): 64 files at 16
                                        ;   bytes, 128 at 8; more: pool pages
