; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
fm_paper        jsr     HideOnlyMouse   ; (0.657; 2026-11-17: a square
                pshs    a               ;   of the old desk stayed by the pointer:
                                        ;   it put back what it kept from before)
                lda     <r2L            ; the area
                sta     dwp_t,pcr
                lda     <r2H
                sta     dwp_b,pcr
                ldd     <r3             ; its byte columns and edge masks
                tfr     b,a
                anda    #7
                ldb     #$FF
dwp_lm          tsta
                beq     dwp_l2
                lsrb
                deca
                bra     dwp_lm
dwp_l2          stb     dwp_ml,pcr
                ldd     <r3
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     dwp_cl,pcr
                ldd     <r4
                tfr     b,a
                anda    #7
                eora    #7
                ldb     #$FF
dwp_rm          tsta
                beq     dwp_r2
                lslb
                deca
                bra     dwp_rm
dwp_r2          stb     dwp_mr,pcr
                ldd     <r4
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     dwp_cr,pcr
                lda     #$FF            ; (0.658; 2026-11-17: the
                jsr     ArtPhase        ;   colour question changed nothing)
                sta     dwp_ph,pcr      ;   the answer: 0 (red) shifts each
                puls    a               ;   row a dot right (0.659)
                adda    #'0             ; "Wallpaper n"
                sta     s_paper+10,pcr
                leax    s_paper,pcr
                stx     <r6
                jsr     FindFile
                lbcs    dwp_x
                ldd     f_cur_fd        ; its descriptor: the first segment's
                ldx     #diskBlkBuf     ;   start (3 bytes at $10; disks are
                jsr     ReadLSN         ;   under 65536 sectors)
                lbcs    dwp_x
                ldd     diskBlkBuf+$11
                std     dwp_lsn,pcr
                lda     dwp_t,pcr       ; the sector holding the first row
                anda    #$F8
dwp_s           sta     dwp_y,pcr
                cmpa    dwp_b,pcr
                lbhi    dwp_x
                lsra
                lsra
                lsra
                tfr     a,b
                clra
                addd    dwp_lsn,pcr
                ldx     #diskBlkBuf
                jsr     ReadLSN
                lbcs    dwp_x
                lda     dwp_ph,pcr      ; (0.658) the other phase: the rows a
                bne     dwp_p0          ;   dot to the right. (0.659;
                                        ;   2026-11-17, a real screen: the box
                                        ;   blue and "Blue" gave red for blue:
                                        ;   the pictures are drawn for the
                                        ;   machine whose box shows blue, so
                                        ;   the shift is for "Red", phase 0;
                                        ;   $FF, not asked: none)
                ldx     #diskBlkBuf
dwp_sr          andcc   #$FE
                ldb     #32
dwp_sb          ror     ,x+
                decb
                bne     dwp_sb
                cmpx    #diskBlkBuf+256
                blo     dwp_sr
dwp_p0          ldy     #diskBlkBuf     ; its 8 rows
dwp_row         lda     dwp_y,pcr
                cmpa    dwp_t,pcr
                blo     dwp_nr
                cmpa    dwp_b,pcr
                bhi     dwp_x
                ldb     #32             ; the screen's row
                mul
                addd    #SCREEN
                tfr     d,u
                ldb     dwp_cl,pcr
dwp_c           cmpb    dwp_cr,pcr
                bhi     dwp_nr
                lda     #$FF            ; this byte's mask
                cmpb    dwp_cl,pcr
                bne     dwp_c1
                anda    dwp_ml,pcr
dwp_c1          cmpb    dwp_cr,pcr
                bne     dwp_c2
                anda    dwp_mr,pcr
dwp_c2          sta     dwp_k,pcr
                lda     b,y             ; the picture's bits in the mask,
                anda    dwp_k,pcr       ;   the screen's outside it
                pshs    a
                lda     dwp_k,pcr
                coma
                anda    b,u
                ora     ,s+
                sta     b,u
                incb
                bra     dwp_c
dwp_nr          leay    32,y
                lda     dwp_y,pcr
                inca
                sta     dwp_y,pcr
                bita    #7
                bne     dwp_row
                lbra    dwp_s           ; the next sector
dwp_x           rts
dwp_t           fcb     0
dwp_ph          fcb     0               ; (0.658) ArtPhase's answer
dwp_b           fcb     0
dwp_y           fcb     0
dwp_cl          fcb     0
dwp_cr          fcb     0
dwp_ml          fcb     0
dwp_mr          fcb     0
dwp_k           fcb     0
dwp_lsn         fdb     0
s_paper         fcc     "Wallpaper "
                fcb     '1,0
