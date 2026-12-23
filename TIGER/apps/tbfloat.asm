; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tbfloat.asm - TigerBASIC's floating point (2026-11-21; docs/tigerbasic-
; design.md section 1). Included into TigerBASIC; position-independent.
;
; A number is 5 bytes, the format of Microsoft's 6502 and 6809 BASICs:
; byte 0 the exponent, biased by 128 (0: the number is 0); bytes 1-4 the
; mantissa m, 0.5 <= m < 1, high byte first, its top bit (always 1) given
; to the sign. The value is m * 2^(e-128). 1.0 = 81 00 00 00 00.
;
; Worked on unpacked, in two accumulators in the application's pseudo-
; registers a0-a9 ($20-$33, the Kernal leaves them alone; DP = 0):
;   FA: FAE exponent, FAM 4 mantissa bytes (top bit 1), FAG a guard byte
;       below them for rounding, FAS the sign ($00 or $FF)
;   FB: the same, at FBE ... FBS
; FT: 6 bytes of scratch for the routines.
;
; The calls (all keep Y and U; X and D are changed unless said):
;   fp_lda  X -> FA      fp_ldb  X -> FB      fp_sta  FA -> X
;   fp_tfab FA -> FB     fp_swap FA <-> FB    fp_neg  FA = -FA
;   fp_add  FA += FB     fp_sub  FA -= FB (FB's sign is turned)
;   fp_mul  FA *= FB     fp_div  FA /= FB
;           C = 1 on an error, A = FE_OVF (too big) or FE_DIV0 (/ 0);
;           a result too small to hold becomes 0, as in BASIC
;   fp_cmp  A = $FF, 0 or 1 as FA <, = or > FB (flags set by A)
;   fp_fint D (signed) -> FA
;   fp_toint FA -> D, toward 0; C = 1 if out of -32768..32767
;   fp_int  FA = the largest whole number not above FA (BASIC's INT);
;           changes FB
;   fp_str  FA -> text at Y (at least 16 bytes), 0-ended, BASIC's way:
;           up to 9 digits, "-" when below 0, E notation below 0.01 or
;           from 1E9; Y is left on the 0; changes FA and FB
;   fp_val  the text at Y -> FA ([+-]digits[.digits][E[+-]digits]);
;           Y left past it; C = 1, A = FE_SYN if no digit, else as fp_mul
;----------------------------------------------------------------------
FAE             equ     $20
FAM             equ     $21
FAG             equ     $25
FAS             equ     $26
FBE             equ     $27
FBM             equ     $28
FBG             equ     $2C
FBS             equ     $2D
FT              equ     $2E             ; $2E-$33

FE_OVF          equ     1
FE_DIV0         equ     2
FE_SYN          equ     3
FE_ILL          equ     4               ; illegal quantity

;---------------------------------------------------------------------- moves
fp_lda          lda     ,x
                sta     <FAE
                ldd     1,x
                std     <FAM
                ldd     3,x
                std     <FAM+2
                clr     <FAG
                clrb
                lda     <FAM
                bpl     fla_p
                decb
fla_p           stb     <FAS
                ora     #$80
                sta     <FAM
                rts

fp_ldb          lda     ,x
                sta     <FBE
                ldd     1,x
                std     <FBM
                ldd     3,x
                std     <FBM+2
                clr     <FBG
                clrb
                lda     <FBM
                bpl     flb_p
                decb
flb_p           stb     <FBS
                ora     #$80
                sta     <FBM
                rts

fp_sta          lda     <FAE
                sta     ,x
                beq     fsa_z
                lda     <FAS
                anda    #$80
                ldb     <FAM
                andb    #$7F
                pshs    a
                orb     ,s+
                stb     1,x
                ldd     <FAM+1
                std     2,x
                lda     <FAM+3
                sta     4,x
                rts
fsa_z           clr     1,x
                clr     2,x
                clr     3,x
                clr     4,x
                rts

fp_tfab         ldd     <FAE
                std     <FBE
                ldd     <FAM+1
                std     <FBM+1
                ldd     <FAM+3
                std     <FBM+3
                lda     <FAS
                sta     <FBS
                rts

fp_swap         ldx     #FAE
fsw_l           lda     ,x
                ldb     7,x
                sta     7,x
                stb     ,x+
                cmpx    #FAE+7
                bne     fsw_l
                rts

fp_neg          tst     <FAE
                beq     fng_x
                com     <FAS
fng_x           andcc   #$FE            ; (COM sets C: cleared, not an error)
                rts

;---------------------------------------------------------------------- normalise and round
; fp_norm: FA's 40 bits (mantissa and guard) shifted left until the top bit
; is 1, the exponent counted down (to 0: the result is 0); then rounded.
fp_norm         lda     <FAE
                beq     fnm_z
fnm_by          tst     <FAM
                bne     fnm_bl
                ldd     <FAM+1          ; a byte at a time while the top
                std     <FAM            ;   byte is 0
                ldd     <FAM+3
                std     <FAM+2
                clr     <FAG
                lda     <FAE
                suba    #8
                bls     fnm_z
                sta     <FAE
                bra     fnm_by
fnm_bl          lda     <FAM
                bmi     fp_round
                lsl     <FAG
                rol     <FAM+3
                rol     <FAM+2
                rol     <FAM+1
                rol     <FAM
                dec     <FAE
                bne     fnm_bl
fnm_z           clr     <FAE
                clr     <FAG
                andcc   #$FE
                rts

; fp_round: the guard byte rounds the mantissa (half up), then is cleared
fp_round        lda     <FAG
                clr     <FAG
                bpl     frd_ok
                inc     <FAM+3
                bne     frd_ok
                inc     <FAM+2
                bne     frd_ok
                inc     <FAM+1
                bne     frd_ok
                inc     <FAM
                bne     frd_ok
                lda     #$80            ; carried out of the top: 0.5 x 2
                sta     <FAM
                inc     <FAE
                beq     fp_ovf
frd_ok          andcc   #$FE
                rts
fp_ovf          lda     #FE_OVF
                orcc    #1
                rts

;---------------------------------------------------------------------- add, subtract
fp_sub          com     <FBS
fp_add          tst     <FBE
                beq     fp_round        ; + 0
                tst     <FAE
                bne     fad_1
                ldd     <FBE            ; 0 + FB: FB
                std     <FAE
                ldd     <FBM+1
                std     <FAM+1
                ldd     <FBM+3
                std     <FAM+3
                lda     <FBS
                sta     <FAS
                clr     <FAG
                andcc   #$FE
                rts
fad_1           clr     <FBG
                lda     <FAE            ; the larger exponent in FA
                suba    <FBE
                bhs     fad_2
                lbsr    fp_swap
                lda     <FAE
                suba    <FBE
fad_2           cmpa    #40
                bhs     fp_round        ; FB too small to count
                sta     <FT
fad_by          lda     <FT             ; FB shifted right to FA's scale
                cmpa    #8
                blo     fad_bi
                suba    #8
                sta     <FT
                ldd     <FBM+2
                std     <FBM+3
                ldd     <FBM
                std     <FBM+1
                clr     <FBM
                bra     fad_by
fad_bi          tsta
                beq     fad_3
fad_bl          lsr     <FBM
                ror     <FBM+1
                ror     <FBM+2
                ror     <FBM+3
                ror     <FBG
                deca
                bne     fad_bl
fad_3           lda     <FAS
                cmpa    <FBS
                bne     fad_sb
                lda     <FAG            ; the same signs: the sizes add
                adda    <FBG
                sta     <FAG
                lda     <FAM+3
                adca    <FBM+3
                sta     <FAM+3
                lda     <FAM+2
                adca    <FBM+2
                sta     <FAM+2
                lda     <FAM+1
                adca    <FBM+1
                sta     <FAM+1
                lda     <FAM
                adca    <FBM
                sta     <FAM
                bcc     fad_r
                ror     <FAM            ; carried: one place right
                ror     <FAM+1
                ror     <FAM+2
                ror     <FAM+3
                ror     <FAG
                inc     <FAE
                lbeq    fp_ovf
fad_r           lbra    fp_round
fad_sb          lda     <FAG            ; different signs: FA's size less
                suba    <FBG            ;   FB's
                sta     <FAG
                lda     <FAM+3
                sbca    <FBM+3
                sta     <FAM+3
                lda     <FAM+2
                sbca    <FBM+2
                sta     <FAM+2
                lda     <FAM+1
                sbca    <FBM+1
                sta     <FAM+1
                lda     <FAM
                sbca    <FBM
                sta     <FAM
                bcc     fad_n
                com     <FAS            ; FB was the bigger: turned round
                com     <FAM
                com     <FAM+1
                com     <FAM+2
                com     <FAM+3
                com     <FAG
                inc     <FAG
                bne     fad_n
                inc     <FAM+3
                bne     fad_n
                inc     <FAM+2
                bne     fad_n
                inc     <FAM+1
                bne     fad_n
                inc     <FAM
fad_n           lbra    fp_norm

                ifdef   H6309           ; (2026-12-22: the Math Library for a 6309)
                include "tbf6309.asm"
                else
;---------------------------------------------------------------------- multiply
fp_mul          lda     <FAE
                lbeq    fml_z
                lda     <FBE
                lbeq    fml_z
                lda     <FAS
                eora    <FBS
                sta     <FAS
                clra                    ; the exponent, 16 bits: EA + EB - 128
                ldb     <FAE
                addb    <FBE
                adca    #0
                subd    #128
                std     <FT
                leas    -8,s            ; the 64-bit product, high byte first
                ldd     #0
                std     ,s
                std     2,s
                std     4,s
                std     6,s
                lda     #3
                sta     <FT+2           ; i: FA's byte
fml_i           lda     #3
                sta     <FT+3           ; j: FB's byte
fml_j           ldx     #FAM
                ldb     <FT+2
                lda     b,x
                ldx     #FBM
                ldb     <FT+3
                ldb     b,x
                mul
                std     <FT+4
                lda     <FT+2
                adda    <FT+3
                leax    a,s             ; into bytes i+j and i+j+1
                ldd     ,x
                addd    <FT+4
                std     ,x
                bcc     fml_n
fml_c           inc     ,-x             ; the carry up
                beq     fml_c
fml_n           dec     <FT+3
                bpl     fml_j
                dec     <FT+2
                bpl     fml_i
                ldd     ,s              ; the top 40 bits
                std     <FAM
                ldd     2,s
                std     <FAM+2
                lda     4,s
                sta     <FAG
                lda     5,s
                sta     <FT+4
                leas    8,s
                ldd     <FT
                tst     <FAM            ; 0.25 <= product < 0.5: one left
                bmi     fml_e
                lsl     <FT+4
                rol     <FAG
                rol     <FAM+3
                rol     <FAM+2
                rol     <FAM+1
                rol     <FAM
                subd    #1
fml_e           cmpd    #0
                ble     fml_z           ; too small: 0
                cmpd    #255
                lbgt    fdv_ov
                stb     <FAE
                lbra    fp_round
fml_z           clr     <FAE
                clr     <FAG
                andcc   #$FE
                rts

;---------------------------------------------------------------------- divide
fp_div          lda     <FBE
                bne     fdv_1
                lda     #FE_DIV0
                orcc    #1
                rts
fdv_1           lda     <FAE
                beq     fml_z
                lda     <FAS
                eora    <FBS
                sta     <FAS
                clra                    ; the exponent: EA - EB + 128
                ldb     <FAE
                subb    <FBE
                sbca    #0
                addd    #128
                std     <FT
                leas    -5,s            ; the quotient, 40 bits
                clr     ,s
                clr     1,s
                clr     2,s
                clr     3,s
                clr     4,s
                clr     <FT+2           ; the remainder's 33rd bit
                clr     <FT+4           ; 1: the extra bit taken
                lda     #40
                sta     <FT+3
fdv_l           tst     <FT+2           ; remainder >= divisor?
                bne     fdv_ge
                ldd     <FAM
                cmpd    <FBM
                bhi     fdv_ge
                blo     fdv_lt
                ldd     <FAM+2
                cmpd    <FBM+2
                blo     fdv_lt
fdv_ge          ldd     <FAM+2
                subd    <FBM+2
                std     <FAM+2
                ldd     <FAM
                sbcb    <FBM+1
                sbca    <FBM
                std     <FAM
                clr     <FT+2
                orcc    #1
                bra     fdv_sh
fdv_lt          andcc   #$FE
fdv_sh          rol     4,s             ; the bit into the quotient
                rol     3,s
                rol     2,s
                rol     1,s
                rol     ,s
                lsl     <FAM+3          ; the remainder doubled
                rol     <FAM+2
                rol     <FAM+1
                rol     <FAM
                rol     <FT+2
                dec     <FT+3
                bne     fdv_l
                tst     <FT+4
                bne     fdv_o
                lda     ,s              ; quotient's first bit (2^0) 1:
                bmi     fdv_hi          ;   >= 1, the exponent one more
                inc     <FT+4           ; 0: one more bit, so that the top
                inc     <FT+3           ;   bit is 1
                bra     fdv_l
fdv_hi          ldd     <FT
                addd    #1
                std     <FT
fdv_o           ldd     ,s
                std     <FAM
                ldd     2,s
                std     <FAM+2
                lda     4,s
                sta     <FAG
                leas    5,s
                ldd     <FT
                cmpd    #0
                lble    fml_z
                cmpd    #255
                bgt     fdv_ov
                stb     <FAE
                lbra    fp_round
fdv_ov          lbra    fp_ovf
                endc

;---------------------------------------------------------------------- compare
fp_cmp          lda     <FAE
                bne     fcp_1
                lda     <FBE
                beq     fcp_eq
                lda     <FBS            ; 0 against FB: FB's sign
                bmi     fcp_gt
                bra     fcp_lt
fcp_1           lda     <FBE
                bne     fcp_2
                lda     <FAS            ; FA against 0
                bmi     fcp_lt
                bra     fcp_gt
fcp_2           lda     <FAS
                cmpa    <FBS
                beq     fcp_3
                tsta
                bmi     fcp_lt
                bra     fcp_gt
fcp_3           lda     <FAE            ; the same sign: the sizes
                cmpa    <FBE
                bne     fcp_m
                ldd     <FAM
                cmpd    <FBM
                bne     fcp_m
                ldd     <FAM+2
                cmpd    <FBM+2
                beq     fcp_eq
fcp_m           bcs     fcp_ml
                lda     <FAS            ; FA's size the bigger
                bmi     fcp_lt
                bra     fcp_gt
fcp_ml          lda     <FAS
                bmi     fcp_gt
fcp_lt          lda     #$FF
                rts
fcp_eq          clra
                rts
fcp_gt          lda     #1
                rts

;---------------------------------------------------------------------- integers
fp_fint         clr     <FAS
                tsta
                bpl     ffi_p
                com     <FAS
                coma
                comb
                addd    #1
ffi_p           std     <FAM
                clr     <FAM+2
                clr     <FAM+3
                clr     <FAG
                lda     #144            ; D x 2^16 / 65536
                sta     <FAE
                lbra    fp_norm

fp_toint        lda     <FAE
                cmpa    #128
                bhi     fti_1
                ldd     #0              ; below 1 in size: 0
                andcc   #$FE
                rts
fti_1           cmpa    #144
                bhi     fti_ov
                lda     #144
                suba    <FAE
                sta     <FT
                ldd     <FAM
fti_l           tst     <FT
                beq     fti_d
                lsra
                rorb
                dec     <FT
                bra     fti_l
fti_d           tst     <FAS
                bmi     fti_n
                tsta
                bmi     fti_ov
                andcc   #$FE
                rts
fti_n           cmpd    #$8000
                bhi     fti_ov
                coma
                comb
                addd    #1
                andcc   #$FE
                rts
fti_ov          lda     #FE_OVF
                orcc    #1
                rts

fp_int          lda     <FAE
                beq     fin_x
                cmpa    #160            ; from 2^31 up: whole already
                bhs     fin_x
                cmpa    #128
                bhi     fin_1
                tst     <FAS            ; below 1 in size: 0, or -1
                bmi     fin_m1
                clr     <FAE
                bra     fin_x
fin_m1          lda     #$81
                sta     <FAE
                lda     #$80
                sta     <FAM
                clr     <FAM+1
                clr     <FAM+2
                clr     <FAM+3
                bra     fin_x
fin_1           clr     <FT+1           ; any fraction bit set
                lda     #160            ; the fraction's bits: 160 - e
                suba    <FAE
                ldx     #FAM+3
fin_b           cmpa    #8
                blo     fin_p
                ldb     ,x
                orb     <FT+1
                stb     <FT+1
                clr     ,x
                leax    -1,x
                suba    #8
                bra     fin_b
fin_p           tsta
                beq     fin_e
                sta     <FT+2
                ldb     #$FF
fin_mk          lslb
                dec     <FT+2
                bne     fin_mk
                stb     <FT+2           ; the bits kept
                comb
                andb    ,x
                orb     <FT+1
                stb     <FT+1
                ldb     ,x
                andb    <FT+2
                stb     ,x
fin_e           tst     <FAS            ; below 0 with a fraction: one less
                bpl     fin_x
                tst     <FT+1
                beq     fin_x
                lda     #$81
                sta     <FBE
                lda     #$80
                sta     <FBM
                clr     <FBM+1
                clr     <FBM+2
                clr     <FBM+3
                lda     #$FF
                sta     <FBS
                lbra    fp_add
fin_x           andcc   #$FE
                rts

;---------------------------------------------------------------------- to text
fp_str          lda     <FAE
                bne     fst_1
                lda     #'0'
                sta     ,y+
                clr     ,y
                rts
fst_1           tst     <FAS
                bpl     fst_2
                lda     #'-'
                sta     ,y+
                clr     <FAS
fst_2           lda     <FAE            ; L = floor((e - 129) x log10 2),
                suba    #129            ;   77/256 for log10 2: the power
                bmi     fst_ln          ;   to take is 8 - L (one step off
                ldb     #77             ;   at most: put right below)
                mul
                tfr     a,b
                bra     fst_lg
fst_ln          nega
                ldb     #77
                mul
                addd    #255
                tfr     a,b
                negb
fst_lg          negb                    ; the power s = 8 - L: x 10^s
                addb    #8
                pshs    b
                tfr     b,a
                lbsr    fp_p10
                neg     ,s              ; the power taken out: -s
fst_up          leax    fc_1e9,pcr      ; from 1E9: / 10
                lbsr    fp_ldb
                lbsr    fp_cmp
                bmi     fst_dn
                leax    fc_ten,pcr
                lbsr    fp_ldb
                lbsr    fp_div
                inc     ,s
                bra     fst_up
fst_dn          leax    fc_1e8,pcr      ; below 1E8: x 10
                lbsr    fp_ldb
                lbsr    fp_cmp
                bpl     fst_ok
                leax    fc_ten,pcr
                lbsr    fp_ldb
                lbsr    fp_mul
                dec     ,s
                bra     fst_dn
fst_ok          leax    fc_half,pcr     ; rounded to a whole number
                lbsr    fp_ldb
                lbsr    fp_add
                lda     #160            ; the 32-bit whole number
                suba    <FAE
                beq     fst_c
fst_sh          lsr     <FAM
                ror     <FAM+1
                ror     <FAM+2
                ror     <FAM+3
                deca
                bne     fst_sh
fst_c           ldd     <FAM            ; rounded up to 1E9: 1E8, one more
                cmpd    #$3B9A          ;   power
                blo     fst_dg
                bhi     fst_bg
                ldd     <FAM+2
                cmpd    #$CA00
                blo     fst_dg
fst_bg          ldd     #$05F5
                std     <FAM
                ldd     #$E100
                std     <FAM+2
                inc     ,s
fst_dg          leas    -9,s            ; the 9 digits; the power at 9,s
                leax    fc_p10,pcr
                lda     #9
                sta     <FT+1
fdg_l           clr     <FT
fdg_s           ldd     <FAM            ; take this power of ten out while
                cmpd    ,x              ;   it goes
                blo     fdg_n
                bhi     fdg_t
                ldd     <FAM+2
                cmpd    2,x
                blo     fdg_n
fdg_t           ldd     <FAM+2
                subd    2,x
                std     <FAM+2
                ldd     <FAM
                sbcb    1,x
                sbca    ,x
                std     <FAM
                inc     <FT
                bra     fdg_s
fdg_n           lda     <FT             ; digit 9 - (those left) (U is kept:
                adda    #'0'            ;   the runtime's)
                ldb     #9
                subb    <FT+1
                sta     b,s
                leax    4,x
                dec     <FT+1
                bne     fdg_l
fst_nz          lda     #9              ; nd: the digits but trailing 0s
                sta     <FT+3
fst_tz          ldb     <FT+3           ; while digit nd-1 is '0': nd - 1
                decb
                lda     b,s
                cmpa    #'0'
                bne     fst_tq
                dec     <FT+3
                bra     fst_tz
fst_tq          lda     9,s             ; p = power + 9: digits before
                adda    #9              ;   the point
                sta     <FT+2
                bvs     fst_e           ; (never: -48..50)
                cmpa    #9
                bgt     fst_e
                cmpa    #-1
                blt     fst_e
                tsta
                ble     fst_fr
                clrb                    ; 1 <= p <= 9: ddd[.ddd]
fst_ip          lda     b,s
                sta     ,y+
                incb
                cmpb    <FT+2
                blo     fst_ip
                cmpb    <FT+3
                bhs     fst_end
                lda     #'.'
                sta     ,y+
fst_fp          lda     b,s
                sta     ,y+
                incb
                cmpb    <FT+3
                blo     fst_fp
                bra     fst_end
fst_fr          lda     #'.'            ; p = 0 or -1: .ddd or .0ddd
                sta     ,y+
                lda     <FT+2
                beq     fst_f0
                lda     #'0'
                sta     ,y+
fst_f0          clrb
                bra     fst_fp
fst_e           clrb                    ; d[.ddd]E+xx
                lda     ,s
                sta     ,y+
                incb
                cmpb    <FT+3
                bhs     fst_ex
                lda     #'.'
                sta     ,y+
fst_em          lda     b,s
                sta     ,y+
                incb
                cmpb    <FT+3
                blo     fst_em
fst_ex          lda     #'E'
                sta     ,y+
                lda     <FT+2           ; the power p - 1
                deca
                ldb     #'+'
                tsta
                bpl     fst_es
                ldb     #'-'
                nega
fst_es          stb     ,y+
                ldb     #'0'-1
fst_et          incb
                suba    #10
                bhs     fst_et
                adda    #10+'0'
                stb     ,y+
                sta     ,y+
fst_end         clr     ,y
                leas    10,s
                andcc   #$FE
                rts

;---------------------------------------------------------------------- from text
; The first 9 or 10 significant digits are gathered as a 32-bit whole
; number (exact; rounded on the first dropped), the rest only counted; then made a number and scaled by the
; power of ten.
fp_val          leas    -6,s            ; 0 sign, 1 power, 2 digits kept,
                clr     5,s             ;   3 a digit seen, 4 E's sign,
                clr     ,s              ;   5 the first digit dropped: 1
                clr     1,s             ;   below 5, 2 from 5 (round up)
                clr     2,s
                clr     3,s
                clr     <FAM
                clr     <FAM+1
                clr     <FAM+2
                clr     <FAM+3
                lda     ,y
                cmpa    #'+'
                beq     fvl_sg
                cmpa    #'-'
                bne     fvl_ip
                com     ,s
fvl_sg          leay    1,y
fvl_ip          lda     ,y              ; the whole part
                cmpa    #'0'
                blo     fvl_pt
                cmpa    #'9'
                bhi     fvl_pt
                leay    1,y
                inc     3,s
                lbsr    fvl_dig
                bcc     fvl_ip
                bsr     fvl_rd
                inc     1,s             ; beyond 9 digits: x 10
                bra     fvl_ip
fvl_pt          cmpa    #'.'
                bne     fvl_ex
                leay    1,y
fvl_fp          lda     ,y              ; the fraction
                cmpa    #'0'
                blo     fvl_ex
                cmpa    #'9'
                bhi     fvl_ex
                leay    1,y
                inc     3,s
                lbsr    fvl_dig
                bcc     fvl_fk
                bsr     fvl_rd          ; beyond 9 digits: dropped
                bra     fvl_fp
fvl_fk          dec     1,s
                bra     fvl_fp
fvl_rd          tst     7,s             ; the first dropped digit (A)
                bne     fvr_x           ;   says whether to round up
                ldb     #1
                cmpa    #5
                blo     fvr_s
                incb
fvr_s           stb     7,s
fvr_x           rts
fvl_ex          tst     3,s
                bne     fvl_e0
                leas    6,s
                lda     #FE_SYN
                orcc    #1
                rts
fvl_e0          lda     ,y              ; E[+-]dd
                cmpa    #'E'
                beq     fvl_e1
                cmpa    #'e'
                bne     fvl_mk
fvl_e1          leay    1,y
                clr     4,s
                lda     ,y
                cmpa    #'+'
                beq     fvl_e2
                cmpa    #'-'
                bne     fvl_e3
                com     4,s
fvl_e2          leay    1,y
fvl_e3          clrb
fvl_ed          lda     ,y
                cmpa    #'0'
                blo     fvl_ee
                cmpa    #'9'
                bhi     fvl_ee
                leay    1,y
                suba    #'0'
                cmpb    #9              ; past 99: kept at 99
                bhi     fvl_ec
                pshs    a
                lda     #10
                mul
                addb    ,s+
                bra     fvl_ed
fvl_ec          ldb     #99
                bra     fvl_ed
fvl_ee          tst     4,s
                bpl     fvl_ea
                negb
fvl_ea          sex                     ; the power, kept within a byte
                pshs    d
                ldb     3,s
                sex
                addd    ,s++
                cmpd    #127
                ble     fvl_eb
                ldb     #127
fvl_eb          cmpd    #-128
                bge     fvl_ef
                ldb     #-128
fvl_ef          stb     1,s
fvl_mk          lda     5,s             ; rounded on the first digit
                cmpa    #2              ;   dropped
                bne     fvl_m2
                inc     <FAM+3
                bne     fvl_m2
                inc     <FAM+2
                bne     fvl_m2
                inc     <FAM+1
                bne     fvl_m2
                inc     <FAM
fvl_m2          lda     ,s              ; the number: the 32 bits / 2^32
                sta     <FAS            ;   x 2^32
                clr     <FAG
                lda     #160
                sta     <FAE
                lbsr    fp_norm
                lda     1,s             ; x 10^power
                lbsr    fp_p10
                leas    6,s
                rts

; fvl_dig: A = a digit's character: FAM = FAM x 10 + it, while fewer than
; 9 digits are kept (a 10th while it fits) (leading 0s not counted); C = 1: not kept (the
; caller counts the power). The counters are the caller's 2,s (here 4,s).
fvl_dig         suba    #'0'
                ldb     4,s
                cmpb    #9
                blo     fvd_k
                bhi     fvd_no
                ldx     <FAM            ; a 10th digit while it fits in 32
                cmpx    #$1999          ;   bits: up to 429496728 x 10 + 9
                blo     fvd_go
                bhi     fvd_no
                ldx     <FAM+2
                cmpx    #$9998
                bls     fvd_go
                bra     fvd_no
fvd_k           tstb
                bne     fvd_go
                tsta
                beq     fvd_z           ; a leading 0
fvd_go          inc     4,s
                sta     <FT
                ldd     <FAM            ; x 10: (x 4 + x) x 2
                std     <FBM
                ldd     <FAM+2
                std     <FBM+2
                bsr     fvd_x2
                bsr     fvd_x2
                ldd     <FAM+2
                addd    <FBM+2
                std     <FAM+2
                ldd     <FAM
                adcb    <FBM+1
                adca    <FBM
                std     <FAM
                bsr     fvd_x2
                ldb     <FT             ; + the digit
                clra
                addd    <FAM+2
                std     <FAM+2
                ldd     <FAM
                adcb    #0
                adca    #0
                std     <FAM
fvd_z           andcc   #$FE
                rts
fvd_no          orcc    #1
                rts
fvd_x2          lsl     <FAM+3
                rol     <FAM+2
                rol     <FAM+1
                rol     <FAM
                rts

;---------------------------------------------------------------------- powers of ten
; fp_p10: FA x 10^A (A signed): by the exact powers 1E1..1E13, 1E13 at a
; time; C = 1 and A = FE_OVF if too big
fp_p10          tsta
                beq     fpt_ok
                bmi     fpt_dv
fpt_ml          cmpa    #13
                bls     fpt_m1
                suba    #13
                pshs    a
                lda     #13
                bsr     fpt_ld
                lbsr    fp_mul
                bcs     fpt_er
                puls    a
                bra     fpt_ml
fpt_er          leas    1,s             ; (A is the error)
                rts
fpt_m1          bsr     fpt_ld
                lbra    fp_mul
fpt_dv          nega
fpt_dl          cmpa    #13
                bls     fpt_d1
                suba    #13
                pshs    a
                lda     #13
                bsr     fpt_ld
                lbsr    fp_div
                puls    a
                bra     fpt_dl
fpt_d1          bsr     fpt_ld
                lbra    fp_div
fpt_ok          andcc   #$FE
                rts
fpt_ld          deca                    ; FB = 1E(A), 1 to 13
                ldb     #5
                mul
                leax    fc_pt,pcr
                leax    b,x
                lbra    fp_ldb
fc_pt           fcb     $84,$20,$00,$00,$00
                fcb     $87,$48,$00,$00,$00
                fcb     $8A,$7A,$00,$00,$00
                fcb     $8E,$1C,$40,$00,$00
                fcb     $91,$43,$50,$00,$00
                fcb     $94,$74,$24,$00,$00
                fcb     $98,$18,$96,$80,$00
                fcb     $9B,$3E,$BC,$20,$00
                fcb     $9E,$6E,$6B,$28,$00
                fcb     $A2,$15,$02,$F9,$00
                fcb     $A5,$3A,$43,$B7,$40
                fcb     $A8,$68,$D4,$A5,$10
                fcb     $AC,$11,$84,$E7,$2A

;---------------------------------------------------------------------- constants
fc_ten          fcb     $84,$20,$00,$00,$00
fc_half         fcb     $80,$00,$00,$00,$00
fc_1e8          fcb     $9B,$3E,$BC,$20,$00
fc_1e9          fcb     $9E,$6E,$6B,$28,$00
fc_p10          fdb     $05F5,$E100     ; 1E8 ... 1, 32 bits each
                fdb     $0098,$9680
                fdb     $000F,$4240
                fdb     $0001,$86A0
                fdb     $0000,$2710
                fdb     $0000,$03E8
                fdb     $0000,$0064
                fdb     $0000,$000A
                fdb     $0000,$0001
