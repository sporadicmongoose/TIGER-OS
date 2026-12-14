; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tbmath.asm - TigerBASIC's maths functions (2026-11-21; docs/tigerbasic-
; design.md, stage 2), on apps/tbfloat.asm; included after it. Each takes
; FA and leaves its result in FA; C = 1 on an error with A = FE_OVF,
; FE_DIV0 or FE_ILL (an illegal quantity: SQR or LOG of a number below 0,
; ...). FB is changed. The polynomials and constants: apps/tbmath_tab.inc
; (tools/mktbmath.py).
;   fp_sqr  fp_log  fp_exp  fp_sin  fp_cos  fp_tan  fp_atn
;   fp_pwr  FA = FA ^ FB
;   fp_rnd  FA = a random number from 0 up to (not reaching) FA; X = 4
;           bytes of the generator's state (never all 0), kept by the caller
;----------------------------------------------------------------------


fm_ill          lda     #FE_ILL
                orcc    #1
                rts

; fp_poly: FA = P(FA), X = a table: a count, then the coefficients (5 bytes
; each) from the highest power down. Horner's rule.
fp_poly         leas    -8,s            ; 0 x, 5 the table, 7 count
                stx     5,s
                leax    ,s
                lbsr    fp_sta
                ldx     5,s
                lda     ,x+
                sta     7,s
                lbsr    fp_lda
                leax    5,x
                stx     5,s
fpo_l           dec     7,s
                beq     fpo_x
                leax    ,s
                lbsr    fp_ldb
                lbsr    fp_mul
                bcs     fpo_e
                ldx     5,s
                lbsr    fp_ldb
                leax    5,x
                stx     5,s
                lbsr    fp_add
                bcs     fpo_e
                bra     fpo_l
fpo_x           andcc   #$FE
fpo_e           leas    8,s
                rts

;---------------------------------------------------------------------- SQR
; x = m 2^e: f = m (e even) or m/2 (e odd), 1/4 <= f < 1; three Newton
; steps from a straight-line guess; then 2^(e/2) or 2^((e+1)/2).
fp_sqr          tst     <FAE
                bne     fsq_1
                andcc   #$FE
                rts
fsq_1           tst     <FAS
                bmi     fm_ill
                leas    -11,s           ; 0 f, 5 y, 10 the exponent's half
                lda     <FAE
                suba    #128
                bita    #1
                beq     fsq_ev
                inca
                asra
                ldb     #127
                bra     fsq_2
fsq_ev          asra
                ldb     #128
fsq_2           sta     10,s
                stb     <FAE
                leax    ,s
                lbsr    fp_sta
                leax    ft_sqr,pcr
                bsr     fp_poly
                lda     #3
                sta     <FT+5           ; (FT+5: not used by mul, div, add)
fsq_l           leax    5,s
                lbsr    fp_sta
                leax    ,s              ; y = (y + f / y) / 2
                lbsr    fp_lda
                leax    5,s
                lbsr    fp_ldb
                lbsr    fp_div
                leax    5,s
                lbsr    fp_ldb
                lbsr    fp_add
                dec     <FAE
                dec     <FT+5
                bne     fsq_l
                lda     <FAE
                adda    10,s
                sta     <FAE
                leas    11,s
                andcc   #$FE
                rts

;---------------------------------------------------------------------- LOG
; x = m 2^e, sqrt(1/2) <= m < sqrt 2; z = (m-1)/(m+1);
; ln x = e ln 2 + z P(z^2)
fp_log          tst     <FAE
                lbeq    fm_ill
                tst     <FAS
                lbmi    fm_ill
                leas    -12,s           ; 0 m, then z; 5 m-1; 10 e (16 bits)
                lda     <FAE
                suba    #128
                sta     11,s
                lda     #128
                sta     <FAE
                leax    fc_sqh,pcr
                lbsr    fp_ldb
                lbsr    fp_cmp
                bpl     flg_1
                inc     <FAE
                dec     11,s
flg_1           ldb     11,s
                sex
                std     10,s
                leax    ,s
                lbsr    fp_sta
                leax    fc_one,pcr
                lbsr    fp_ldb
                lbsr    fp_sub
                leax    5,s
                lbsr    fp_sta
                leax    ,s
                lbsr    fp_lda
                leax    fc_one,pcr
                lbsr    fp_ldb
                lbsr    fp_add
                lbsr    fp_tfab
                leax    5,s
                lbsr    fp_lda
                lbsr    fp_div
                leax    ,s
                lbsr    fp_sta          ; z
                lbsr    fp_tfab
                lbsr    fp_mul
                leax    ft_log,pcr
                lbsr    fp_poly
                leax    ,s
                lbsr    fp_ldb
                lbsr    fp_mul
                leax    ,s
                lbsr    fp_sta          ; ln m
                ldd     10,s
                lbsr    fp_fint
                leax    fc_ln2,pcr
                lbsr    fp_ldb
                lbsr    fp_mul
                leax    ,s
                lbsr    fp_ldb
                lbsr    fp_add
                leas    12,s
                rts

;---------------------------------------------------------------------- EXP
; n = the nearest whole number to x / ln 2, r = x - n ln 2 (ln 2 in two
; parts, so that n x its first part is exact); e^x = P(r) 2^n
fp_exp          leax    fc_exmax,pcr
                lbsr    fp_ldb
                lbsr    fp_cmp
                cmpa    #1
                bne     fex_1
                lda     #FE_OVF
                orcc    #1
                rts
fex_1           leax    fc_exmin,pcr
                lbsr    fp_ldb
                lbsr    fp_cmp
                tsta
                bpl     fex_2
                clr     <FAE            ; too small: 0
                andcc   #$FE
                rts
fex_2           leas    -12,s           ; 0 x, then x - n hi; 5 n; 10 n
                leax    ,s
                lbsr    fp_sta
                leax    fc_iln2,pcr
                lbsr    fp_ldb
                lbsr    fp_mul
                leax    fc_half,pcr
                lbsr    fp_ldb
                lbsr    fp_add
                lbsr    fp_int
                lbsr    fp_toint
                std     10,s
                leax    5,s
                lbsr    fp_sta
                leax    fc_ln2h,pcr
                lbsr    fp_ldb
                lbsr    fp_mul
                lbsr    fp_tfab
                leax    ,s
                lbsr    fp_lda
                lbsr    fp_sub
                leax    ,s
                lbsr    fp_sta
                leax    5,s
                lbsr    fp_lda
                leax    fc_ln2l,pcr
                lbsr    fp_ldb
                lbsr    fp_mul
                lbsr    fp_tfab
                leax    ,s
                lbsr    fp_lda
                lbsr    fp_sub          ; r
                leax    ft_exp,pcr
                lbsr    fp_poly
                ldd     10,s            ; the exponent + n
                addb    <FAE
                adca    #0
                leas    12,s
                cmpd    #0
                ble     fex_z
                cmpd    #255
                bgt     fex_ov
                stb     <FAE
                andcc   #$FE
                rts
fex_z           clr     <FAE
                andcc   #$FE
                rts
fex_ov          lda     #FE_OVF
                orcc    #1
                rts

;---------------------------------------------------------------------- SIN, COS, TAN
; k = the nearest whole number to |x| / (pi/2); r = |x| - k pi/2, pi/2 in
; two parts (k x its first 16 bits exact), so -pi/4 <= r <= pi/4 with
; little lost; the quarter q = k mod 4 (one more for COS) chooses
; sin r, cos r, -sin r or -cos r; sin r = r S(r^2), cos r = C(r^2).
fp_cos          lda     #1              ; cos x = sin(x + pi/2): q + 1,
                bra     fsn_0           ;   and cos(-x) = cos x
fp_sin          clra
fsn_0           leas    -18,s           ; 0 |x|, then r; 5 k; 10 r^2;
                sta     16,s            ;   15 the sign (SIN only); 16 q's
                clr     15,s            ;   addition; 17 the quarter
                tsta
                bne     fsn_ab
                lda     <FAS
                sta     15,s
fsn_ab          clr     <FAS
                bsr     fsn_red
                lda     16,s            ; the quarter
                adda    17,s
                anda    #3
                bita    #2              ; quarters 2, 3: the other sign
                beq     fsn_1
                com     15,s
fsn_1           bita    #1              ; quarters 1, 3: cos r
                bne     fsn_c
                lbsr    fsn_s
                bra     fsn_2
fsn_c           lbsr    fsn_cr
fsn_2           tst     15,s
                bpl     fsn_x
                lbsr    fp_neg
fsn_x           leas    18,s
                andcc   #$FE
                rts

; fsn_red: FA = |x| -> r at 0,s and r^2 at 10,s; the quarter (0-3) at
; 17,s (the caller's frame, below its return address: offsets + 2 here)
fsn_red         leax    2,s
                lbsr    fp_sta
                leax    fc_2pi,pcr
                lbsr    fp_ldb
                lbsr    fp_mul
                leax    fc_half,pcr
                lbsr    fp_ldb
                lbsr    fp_add
                lbsr    fp_int          ; k
                leax    7,s
                lbsr    fp_sta
                leax    fc_qtr,pcr      ; q = k - 4 INT(k / 4)
                lbsr    fp_ldb
                lbsr    fp_mul
                lbsr    fp_int
                tst     <FAE            ; x 4 (0 stays 0)
                beq     fsr_1
                inc     <FAE
                inc     <FAE
fsr_1           lbsr    fp_tfab
                leax    7,s
                lbsr    fp_lda
                lbsr    fp_sub
                lbsr    fp_toint
                stb     19,s
                leax    7,s             ; r = (|x| - k hi) - k lo
                lbsr    fp_lda
                leax    fc_p2h,pcr
                lbsr    fp_ldb
                lbsr    fp_mul
                lbsr    fp_tfab
                leax    2,s
                lbsr    fp_lda
                lbsr    fp_sub
                leax    2,s
                lbsr    fp_sta
                leax    7,s
                lbsr    fp_lda
                leax    fc_p2l,pcr
                lbsr    fp_ldb
                lbsr    fp_mul
                lbsr    fp_tfab
                leax    2,s
                lbsr    fp_lda
                lbsr    fp_sub
                leax    2,s
                lbsr    fp_sta
                lbsr    fp_tfab
                lbsr    fp_mul
                leax    12,s
                lbra    fp_sta

; fsn_s: FA = sin r; fsn_cr: FA = cos r (r at 0,s, r^2 at 10,s of the
; caller's frame: + 2 here)
fsn_s           leax    12,s
                lbsr    fp_lda
                leax    ft_sn,pcr
                lbsr    fp_poly
                leax    2,s
                lbsr    fp_ldb
                lbra    fp_mul
fsn_cr          leax    12,s
                lbsr    fp_lda
                leax    ft_cs,pcr
                lbra    fp_poly

; TAN: the same reduction; even quarters sin r / cos r, odd -cos r / sin r
fp_tan          leas    -18,s           ; (as SIN's frame) and 15 the sign
                lda     <FAS
                sta     15,s
                clr     <FAS
                lbsr    fsn_red
                bsr     fsn_cr          ; (0,s r stays; 5,s: k, now free)
                leax    5,s
                lbsr    fp_sta
                bsr     fsn_s
                lda     17,s
                bita    #1
                bne     ftn_o
                leax    5,s             ; sin r / cos r
                lbsr    fp_ldb
                lbsr    fp_div
                bra     ftn_s
ftn_o           lbsr    fp_tfab         ; -cos r / sin r
                leax    5,s
                lbsr    fp_lda
                lbsr    fp_div
                bcs     ftn_e
                lbsr    fp_neg          ; (COM sets C: not an error)
                bra     ftn_g
ftn_s           bcs     ftn_e
ftn_g           tst     15,s
                bpl     ftn_x
                lbsr    fp_neg
ftn_x           leas    18,s
                andcc   #$FE
                rts
ftn_e           leas    18,s
                rts

;---------------------------------------------------------------------- ATN
; |x|; above 1: pi/2 - atn(1/x); above tan(pi/12): pi/6 + atn((x sqrt3 - 1)
; / (x + sqrt3)); then x P(x^2); the sign put back
fp_atn          leas    -13,s           ; 0 x, 5 a part, 10 sign, 11 1/x
                lda     <FAS            ;   taken, 12 pi/6 taken
                sta     10,s
                clr     <FAS
                clr     11,s
                clr     12,s
                leax    fc_one,pcr
                lbsr    fp_ldb
                lbsr    fp_cmp
                cmpa    #1
                bne     fat_1
                lbsr    fp_tfab
                leax    fc_one,pcr
                lbsr    fp_lda
                lbsr    fp_div
                inc     11,s
fat_1           leax    fc_t12,pcr
                lbsr    fp_ldb
                lbsr    fp_cmp
                cmpa    #1
                bne     fat_2
                leax    ,s
                lbsr    fp_sta
                leax    fc_rt3,pcr
                lbsr    fp_ldb
                lbsr    fp_mul
                leax    fc_one,pcr
                lbsr    fp_ldb
                lbsr    fp_sub
                leax    5,s
                lbsr    fp_sta
                leax    ,s
                lbsr    fp_lda
                leax    fc_rt3,pcr
                lbsr    fp_ldb
                lbsr    fp_add
                lbsr    fp_tfab
                leax    5,s
                lbsr    fp_lda
                lbsr    fp_div
                inc     12,s
fat_2           leax    ,s
                lbsr    fp_sta
                lbsr    fp_tfab
                lbsr    fp_mul
                leax    ft_atn,pcr
                lbsr    fp_poly
                leax    ,s
                lbsr    fp_ldb
                lbsr    fp_mul
                tst     12,s
                beq     fat_3
                leax    fc_pi6,pcr
                lbsr    fp_ldb
                lbsr    fp_add
fat_3           tst     11,s
                beq     fat_4
                lbsr    fp_tfab
                leax    fc_pi2,pcr
                lbsr    fp_lda
                lbsr    fp_sub
fat_4           tst     10,s
                bpl     fat_x
                lbsr    fp_neg
fat_x           leas    13,s
                andcc   #$FE
                rts

;---------------------------------------------------------------------- ^
; x ^ y: y = 0: 1. x = 0: 0 (y > 0) or division by 0. y whole and within
; -32767..32767: by squaring (x may be below 0). Otherwise x must be above
; 0: e^(y ln x).
fp_pwr          leas    -17,s           ; 0 x, 5 y, 10 the result, 15 n
                leax    ,s
                lbsr    fp_sta
                lbsr    fp_swap
                leax    5,s
                lbsr    fp_sta          ; (FA = y now)
                tst     <FAE
                bne     fpw_1
fpw_one         leax    fc_one,pcr
                lbsr    fp_lda
                lbra    fpw_ok
fpw_1           ldx     #FBE            ; x = 0?
                tst     ,x
                bne     fpw_2
                tst     <FAS
                bmi     fpw_d0
                clr     <FAE
                lbra    fpw_ok
fpw_d0          leas    17,s
                lda     #FE_DIV0
                orcc    #1
                rts
fpw_2           lbsr    fp_int          ; whole?
                leax    5,s
                lbsr    fp_ldb
                lbsr    fp_cmp
                bne     fpw_lg
                lbsr    fp_toint
                bcs     fpw_lg
                cmpd    #$8000
                beq     fpw_lg
                tsta                    ; n = |y|
                bpl     fpw_p
                coma
                comb
                addd    #1
fpw_p           std     15,s
                leax    fc_one,pcr
                lbsr    fp_lda
                leax    10,s
                lbsr    fp_sta
fpw_sq          ldd     15,s            ; n odd: result x base
                lsra
                rorb
                std     15,s
                bcc     fpw_n
                leax    10,s
                lbsr    fp_lda
                leax    ,s
                lbsr    fp_ldb
                lbsr    fp_mul
                bcs     fpw_er
                leax    10,s
                lbsr    fp_sta
fpw_n           ldd     15,s
                beq     fpw_dn
                leax    ,s              ; base x base
                lbsr    fp_lda
                leax    ,s
                lbsr    fp_ldb
                lbsr    fp_mul
                bcs     fpw_er
                leax    ,s
                lbsr    fp_sta
                bra     fpw_sq
fpw_dn          leax    10,s
                lbsr    fp_lda
                leax    5,s             ; y below 0: 1 / it
                tst     1,x
                bpl     fpw_ok
                lbsr    fp_tfab
                leax    fc_one,pcr
                lbsr    fp_lda
                lbsr    fp_div
                bcs     fpw_er
                bra     fpw_ok
fpw_lg          leax    ,s              ; e^(y ln x)
                tst     1,x
                bmi     fpw_il
                lbsr    fp_lda
                lbsr    fp_log
                bcs     fpw_er
                leax    5,s
                lbsr    fp_ldb
                lbsr    fp_mul
                bcs     fpw_er
                lbsr    fp_exp
                bcs     fpw_er
fpw_ok          leas    17,s
                andcc   #$FE
                rts
fpw_il          lda     #FE_ILL
                orcc    #1
fpw_er          leas    17,s
                rts

;---------------------------------------------------------------------- RND
; xorshift (13, 17, 5) on the 32-bit state at X; the state / 2^32 x FA
fp_rnd          pshs    x
                lbsr    fp_tfab         ; FB = the argument, kept
                ldx     ,s
                ldd     ,x              ; a state of 0 would stay 0
                bne     frn_1
                ldd     2,x
                bne     frn_1
                incb
                std     2,x
frn_1           ldx     ,s
                ldd     ,x              ; t = s << 13
                std     <FAM
                ldd     2,x
                std     <FAM+2
                ldb     #13
                bsr     frn_sl
                bsr     frn_xr
                ldd     ,x              ; t = s >> 17
                std     <FAM
                ldd     2,x
                std     <FAM+2
                ldb     #17
frn_r1          lsr     <FAM
                ror     <FAM+1
                ror     <FAM+2
                ror     <FAM+3
                decb
                bne     frn_r1
                bsr     frn_xr
                ldd     ,x              ; t = s << 5
                std     <FAM
                ldd     2,x
                std     <FAM+2
                ldb     #5
                bsr     frn_sl
                bsr     frn_xr
                ldd     ,x              ; the number: s / 2^32
                std     <FAM
                ldd     2,x
                std     <FAM+2
                clr     <FAG
                clr     <FAS
                lda     #128
                sta     <FAE
                lbsr    fp_norm
                lbsr    fp_mul          ; x the argument (in FB)
                puls    x,pc
frn_sl          lsl     <FAM+3
                rol     <FAM+2
                rol     <FAM+1
                rol     <FAM
                decb
                bne     frn_sl
                rts
frn_xr          ldd     ,x              ; s ^= t
                eora    <FAM
                eorb    <FAM+1
                std     ,x
                ldd     2,x
                eora    <FAM+2
                eorb    <FAM+3
                std     2,x
                rts

                include "tbmath_tab.inc"
