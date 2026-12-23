; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_kbd.asm: the keyboard matrix scan (from kernal/kbd.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
; kb_mscan: the CoCo's own matrix into kb_cur
kb_mscan        lda     #$FF            ; no column: what is low is a joystick
                sta     PIA0_DB
                lda     PIA0_DA
                coma
                anda    #$7F
                sta     <kb_jmask
                lda     #0              ; quick look: all columns at once
                sta     PIA0_DB
                lda     PIA0_DA
                coma
                anda    #$7F
                pshs    a
                lda     <kb_jmask
                coma
                anda    ,s+
                bne     ks_full         ; something pressed: full scan
                tst     <kb_any         ; nothing now, nothing last time:
                bne     ks_full         ;   done (saves most of the scan)
                lda     #$FF
                sta     PIA0_DB
                orcc    #CC_C           ; (nothing to do)
                rts
ks_full         ldx     #kb_cur
                leay    colmask,pcr
                clrb
ks_col          lda     b,y
                sta     PIA0_DB
                lda     PIA0_DA
                coma                    ; 1 = pressed
                anda    #$7F
                pshs    a
                lda     <kb_jmask
                coma
                anda    ,s+
                sta     b,x
                incb
                cmpb    #8
                blo     ks_col
                lda     #$FF
                sta     PIA0_DB
                lda     PIA0_DA         ; a button pressed during the scan:
                coma                    ;   mask its rows in every column
                anda    #$7F
                ora     <kb_jmask
                sta     <kb_jmask
                coma
                ldb     #8
ks_mask         anda    ,x              ; A = NOT mask; X = kb_cur
                sta     ,x+
                coma
                coma
                lda     <kb_jmask
                coma
                decb
                bne     ks_mask
                andcc   #~CC_C
                rts
