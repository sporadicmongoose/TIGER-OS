; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fm_places (2026-12-28): where the desk's icons were put (DT_POS, 6 x a byte
; column and a top row, 0 its own place), in the system drive's TIGER Prefs,
; bytes 64-75. A = 0: read (none if there is no such file), else kept.
; The deskTop's drive and folder are as they were after it.
;----------------------------------------------------------------------
PF_PLACES       equ     64
fm_places       sta     fp_w,pcr
                bne     fp_1
                ldx     #DT_POS
                ldb     #DT_POSN
fp_z            clr     ,x+
                decb
                bne     fp_z
fp_1            jsr     GetCurDir
                pshs    d
                lda     sysDrv
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                bcs     fp_x
                leax    s_fp_prefs,pcr
                stx     <r6
                jsr     FindFile
                bcs     fp_x
                ldd     #256
                std     <r2
                ldx     #fileHeader     ; (nothing needs it now)
                stx     <r7
                jsr     ReadFile
                bcs     fp_x
                ldd     fileHeader
                cmpd    #'T*256+2
                bne     fp_x
                ldx     #fileHeader+PF_PLACES
                ldy     #DT_POS
                tst     fp_w,pcr
                beq     fp_c
                exg     x,y
fp_c            ldb     #DT_POSN
fp_l            lda     ,x+
                sta     ,y+
                decb
                bne     fp_l
                tst     fp_w,pcr
                beq     fp_x
                ldd     fileTrScTab     ; its sector, for WriteFile
                tsta
                beq     fp_x
                std     fp_wt,pcr
                leax    fp_wt,pcr
                stx     <r6
                ldx     #fileHeader
                stx     <r7
                jsr     WriteFile
fp_x            lda     dt_cur_drive,pcr
                cmpa    sysDrv
                beq     fp_d
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
fp_d            puls    d
                jmp     SetCurDir
fp_w            fcb     0
fp_wt           fdb     0,0             ; (one full sector)
s_fp_prefs      fcn     "TIGER Prefs"
