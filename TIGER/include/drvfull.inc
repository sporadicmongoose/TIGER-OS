; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; drvfull.inc - for a driver's full part (docs/driver-standard.md; include/
; driver.inc first): its answers. It may be in far memory, seen only while it
; runs, so it never gives a pointer into itself: it copies.
; The driver has its card at the label "card".
;   drv_answer  X = the caller's buffer, D = its size, U = the caller's card,
;               Y = what to give, dr_n its length: copied. X kept, D =
;               the length. Carry set, X = the error: not our low part
;               (INV_PARAM), or it doesn't fit (INSUFF_SPACE)
;----------------------------------------------------------------------
drv_answer      cmpd    dr_n,pcr
                blo     dra_big
                pshs    x,y
                leay    card,pcr        ; the two parts of one driver?
                ldd     DRC_VER,u       ; (the standard, the class)
                cmpd    DRC_VER,y
                bne     dra_no
                leay    DRC_NAME,y
                leau    DRC_NAME,u
dra_m           lda     ,u+             ; (the pipe's name)
                cmpa    ,y+
                bne     dra_no
                tsta
                bne     dra_m
                ldy     2,s
                ldd     dr_n,pcr
                leau    d,x
                pshs    u
dra_c           lda     ,y+
                sta     ,x+
                cmpx    ,s
                blo     dra_c
                leas    2,s
                ldd     dr_n,pcr
                andcc   #$FE
                puls    x,y,pc
dra_no          leas    4,s
                ldx     #INV_PARAM
                bra     dra_e
dra_big         ldx     #INSUFF_SPACE
dra_e           orcc    #$01
                rts
dr_n            fdb     0
