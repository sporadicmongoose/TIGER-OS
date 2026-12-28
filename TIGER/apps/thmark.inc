; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; thmark.inc (2026-12-27): "Set in Thistle" on Settings' pages (the Panels
; module). A page that shows a value taken from Thistle at this start says
; so at the right of its name; one changed there and kept with OK switches
; that item off (TIGER Prefs P_THSW), so the user's last word counts. The
; switches themselves: Settings > Thistle.
;   th_find   which value of this page it is, if any (reads TIGER Prefs)
;   th_see    a setting about to be drawn: is it that one?
;   th_show   the words, if so (a page with tabs: only where it stands)
;   th_off    TIGER Prefs read at mod_end: the switch, if it was changed
;----------------------------------------------------------------------
th_find         ldx     #th_blk
                ldd     ,x
                cmpd    #$5448          ; "TH"
                bne     thf_x
                tst     THB_SAVED,x
                beq     thf_x
                lda     THB_SKIP,x
                bita    #4              ; (its settings kept back)
                bne     thf_x
                leau    th_tab,pcr
thf_l           lda     ,u
                bmi     thf_x
                cmpa    sf_c,pcr
                beq     thf_1
                leau    5,u
                bra     thf_l
thf_1           ldd     #$FFFF
                std     th_ix,pcr
                lda     2,u             ; a value TIGER has no use for: not
                lda     a,x             ;   given
                cmpa    3,u
                bhi     thf_2
                ldb     1,u
                cmpb    #TS_PRN
                bne     thf_3
                tsta                    ; (300 baud)
                beq     thf_2
thf_3           lda     4,u
                sta     th_ix,pcr
thf_2           ldb     1,u
                cmpb    #TS_PRN         ; something else on the serial port:
                bne     thf_4           ;   no printer
                lda     THB_PORT,x
                deca
                cmpa    #3
                bhs     thf_4
                clr     th_ix+1,pcr
thf_4           lda     th_ix,pcr
                anda    th_ix+1,pcr
                bmi     thf_x           ; (neither)
                pshs    b
                lda     curDrive
                sta     p_drv,pcr
                lda     sysDrv
                lbsr    pk_read
                bcs     thf_5
                lda     mod_end+P_THSW,pcr ; put in place, and not off
                coma
                anda    mod_end+P_THAP,pcr
                anda    ,s
                sta     th_bit,pcr
thf_5           lbsr    ok_back
                puls    b
thf_x           rts

th_see          lda     pn_i,pcr        ; (X kept)
                cmpa    th_ix,pcr
                beq     ths_y
                cmpa    th_ix+1,pcr
                bne     ths_x
ths_y           inc     th_on,pcr
ths_x           rts

th_show         tst     th_bit,pcr
                beq     ths_x
                clra
                jsr     SetPattern
                leax    s_thm,pcr
                lbsr    strw
                pshs    d
                ldd     #SF_PR
                subd    ,s++
                pshs    d
                tfr     d,x
                ldy     #SF_PR
                ldd     #28*256+40
                lbsr    rect
                puls    y
                tst     th_on,pcr
                beq     ths_x
                leax    s_thm,pcr
                lda     #36
                lbra    text

th_off          tst     th_bit,pcr
                beq     ths_x
                leau    pn_old,pcr
                ldx     pn_tab,pcr
                ldx     ,x
                lda     th_ix,pcr
                bsr     tho_c
                bne     tho_y
                lda     th_ix+1,pcr
                bsr     tho_c
                beq     ths_x
tho_y           lda     th_bit,pcr
                ora     mod_end+P_THSW,pcr
                sta     mod_end+P_THSW,pcr
                rts
; A = a setting's index ($FF none): Z clear if it isn't what it was
tho_c           tsta
                bmi     tho_n
                ldb     a,u
                eorb    a,x
                cmpb    #1              ; (left or right port: TIGER's own)
                bne     tho_t
                lda     th_bit,pcr
                cmpa    #TS_PTR
                beq     tho_x
tho_t           tstb
tho_x           rts
tho_n           clrb
                rts

; the page's category, its switch, Thistle's byte, its highest value of use,
; the setting's index
th_tab          fcb     0,TS_MON,THB_MON,1,6
                fcb     2,TS_PTR,THB_PTR,3,13
                fcb     3,TS_SND,THB_SND,3,0
                fcb     4,TS_PRN,THB_BAUD,5,1
                fcb     $FF
s_thm           fcn     "Set in Thistle"
th_bit          fcb     0               ; the switch's bit, 0: no such value
th_ix           fdb     $FFFF           ; the settings' indexes
th_on           fcb     0               ; one is on the page drawn
