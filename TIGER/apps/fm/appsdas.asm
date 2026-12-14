; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
dt_mk_das       lda     DTK_NDA         ; (0.558: kept: as they were)
                tst     dt_cm          
                bne     dmd_k
                ldx     #DT_DANM
                lda     #DESK_ACC
                ldb     #DT_DA_MAX
                lbsr    dt_ftypes
                lda     dt_nfnd        
                sta     DTK_NDA
dmd_k           sta     dt_nda         
                clrb
dmd_lp          cmpb    dt_nda         
                bhs     dmd_end
                pshs    b
                lda     #17             ; its name's offset
                mul
                addd    #DT_DANM
                jsr     dt_rel         
                pshs    d
                lda     2,s             ; item DT_GEOS_N + n
                adda    #DT_GEOS_N
                ldb     #5
                mul
                ldx     #m_geos+7
                leax    d,x
                puls    d
                std     ,x
                puls    b
                incb
                bra     dmd_lp
dmd_end         lda     dt_nda         
                adda    #DT_GEOS_N
                pshs    a
                ora     #VERTICAL
                sta     m_geos+6       
                puls    a
                ldb     #11
                mul
                addb    #12
                stb     m_geos+1       
                rts

; geos > a desk accessory: A = the item
