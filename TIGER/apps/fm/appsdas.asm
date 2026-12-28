; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
dt_mk_das       lda     DTK_NDA         ; (names and count: dt_scan, or kept)
dmd_k           sta     dt_nda,pcr
                clrb
dmd_lp          cmpb    dt_nda,pcr
                bhs     dmd_end
                pshs    b
                lda     #17             ; its name's offset
                mul
                addd    #DT_DANM
                lbsr    dt_rel
                pshs    d
                lda     2,s             ; item DT_GEOS_N + n
                adda    #DT_GEOS_N
                ldb     #5
                mul
                leax    m_geos+7,pcr
                leax    d,x
                puls    d
                std     ,x
                puls    b
                incb
                bra     dmd_lp
dmd_end         lda     dt_nda,pcr
                adda    #DT_GEOS_N
                pshs    a
                ora     #VERTICAL|MENU_SIDE
                sta     m_geos+6,pcr
                puls    a
                ldb     #11
                mul
                addb    #12
                stb     m_geos+1,pcr
                rts

; geos > a desk accessory: A = the item
