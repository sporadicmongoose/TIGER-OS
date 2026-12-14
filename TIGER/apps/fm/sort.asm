; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
av_set          sta     dt_view        
                jsr     GotoFirstMenu
                bsr     dt_sort
                clr     dt_cur_page    
                tst     dt_win_open    
                beq     *+5            
                jmp     dt_page_redraw 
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
                ldx     #dt_rtag       
                sta     ,x
                sta     1,x
                sta     2,x
                sta     3,x
                clr     dt_vn          
                ldd     #0
                std     dt_kb          
                lda     dt_view        
                beq     dts_id
                cmpa    #DV_APPL
                bhs     dts_ps          ; the types only: no keys
                lda     dt_file_count  
                cmpa    #2
                blo     dts_id
                ldb     #16
                bsr     dts_al
                bcc     dts_ps
                ldb     #8
                bsr     dts_al
                bcc     dts_ps
dts_id          clrb                    ; the folder's order
dts_i           cmpb    dt_file_count  
                bhs     dts_ix
                ldx     #DT_ORD        
                abx
                stb     ,x
                incb
                bra     dts_i
dts_ix          stb     dt_vn          
                rts
; B = a key's size: pool pages for every file's; carry set: no room
dts_al          stb     dt_ew          
                lda     dt_file_count  
                mul
                cmpd    #FM_KEYS        ; (0.649) few enough: the icon cache's
                bhi     dal_p           ;   room (fixed RAM; the pool is often
                clr     dt_kpg          ;   full beside the deskTop), its icons
                ldx     #DT_ICACHE      ;   read again after (dts_r)
                stx     dt_kb
                andcc   #$FE
                rts
dal_p           addd    #255
                tfr     a,b
                stb     dt_kpg         
                jsr     mm_alloc
                bcs     dal_x
                stx     dt_kb          
dal_x           rts
dts_ps          clr     dt_si                 ; the folder's files, one by one
                jsr     Get1stDirEntry
dts_p           bcs     dts_pe
                cmpy    #0
                bne     dts_pe
                lda     dt_si          
                cmpa    dt_file_count  
                bhs     dts_pe
                jsr     dt_typ         
                sta     dt_kt          
                ldb     dt_view        
                cmpb    #DV_APPL
                blo     dts_in
                cmpa    #APPLICATION
                beq     dts_ap
                cmpa    #DESK_ACC
                bne     dts_nx
                lda     #DV_DACC
                bra     dts_cv
dts_ap          lda     #DV_APPL
dts_cv          cmpa    dt_view        
                bne     dts_nx
dts_in          ldx     dt_kb          
                beq     dts_o
                lda     dt_vn          
                lbsr    dt_eadr
                tfr     x,u
                lbsr    dt_mkkey
                bra     dts_c
dts_o           ldb     dt_vn          
                ldx     #DT_ORD        
                abx
                lda     dt_si          
                sta     ,x
dts_c           inc     dt_vn          
dts_nx          inc     dt_si          
                jsr     GetNxtDirEntry
                bra     dts_p
dts_pe          ldx     dt_kb          
                beq     dts_x
                lbsr    dt_shell
                clr     dt_si                 ; the order into DT_ORD
dts_w           lda     dt_si          
                cmpa    dt_vn          
                bhs     dts_r
                lbsr    dt_eadr
                ldb     dt_ew          
                decb
                lda     b,x
                ldb     dt_si          
                ldx     #DT_ORD        
                abx
                sta     ,x
                inc     dt_si          
                bra     dts_w
dts_r           ldx     dt_kb          
                ldb     dt_kpg         
                beq     dts_ic          ; (the icon cache's room: its icons
                jsr     mm_rel          ;   to be read again)
                rts
dts_ic          ldx     #dt_icv
                ldb     #DT_MAXF
dts_iv          clr     ,x+
                decb
                bne     dts_iv
dts_x           rts

; A = a key's number: X = it
dt_eadr         ldb     dt_ew          
                mul
                addd    dt_kb          
                tfr     d,x
                rts

; U = a key, made of the file in dirEntryBuf (its type dt_kt, its number
; dt_si, the key's last byte)
dt_mkkey        tfr     u,y
                ldb     dt_ew          
                decb
                leau    b,u
                lda     dt_view        
                cmpa    #DV_TYPE
                bne     dmk_1
                lda     dt_kt          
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
dmk_x           lda     dt_si          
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
dt_shell        lda     dt_vn          
                sta     dt_gap         
dsh_g           lsr     dt_gap         
                beq     dsh_x
                lda     dt_gap         
                sta     dt_sb          
dsh_i           lda     dt_sb          
                cmpa    dt_vn          
                bhs     dsh_g
                sta     dt_sj          
dsh_j           lda     dt_sj          
                cmpa    dt_gap         
                blo     dsh_n
                lbsr    dt_eadr
                tfr     x,u
                lda     dt_sj          
                suba    dt_gap         
                lbsr    dt_eadr
                ldb     dt_ew          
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
                ldb     dt_ew          
dsh_s           lda     ,x
                pshs    a
                lda     ,u
                sta     ,x+
                puls    a
                sta     ,u+
                decb
                bne     dsh_s
                lda     dt_sj          
                suba    dt_gap         
                sta     dt_sj          
                bra     dsh_j
dsh_n           inc     dt_sb          
                bne     dsh_i
dsh_x           rts
FM_KEYS         equ     1024            ; (0.649) the sort's keys in the icon
                                        ;   cache (DT_ICACHE): 64 files at 16
                                        ;   bytes, 128 at 8; more: pool pages
