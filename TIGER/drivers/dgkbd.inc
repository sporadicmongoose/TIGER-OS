; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; kb_dscan (0.669): the Dragon's matrix is the CoCo's with the rows turned
; by two: its rows 0-1 are the digits and 8 9 : ; , - . / (the CoCo's
; 4-5), its rows 2-5 @ A-G ... X Y Z, the arrows, space (the CoCo's 0-3);
; row 6 (ENTER, CLEAR, BREAK, SHIFT) the same. Scanned by the Kernal's
; kb_mscan, then each column turned into the CoCo's layout.
;----------------------------------------------------------------------
kb_dscan        jsr     kb_mscan
                bcs     kds_x
                ldx     #kb_cur
                ldb     #8
kds_l           lda     ,x              ; rows 0-1 -> 4-5
                anda    #$03
                lsla
                lsla
                lsla
                lsla
                pshs    a
                lda     ,x              ; rows 2-5 -> 0-3, row 6 kept
                anda    #$7C
                lsra
                lsra
                bita    #$10            ; (row 6 came down to 4: back up)
                beq     kds_6
                eora    #$50
kds_6           ora     ,s+
                sta     ,x+
                decb
                bne     kds_l
                andcc   #~CC_C
kds_x           rts
