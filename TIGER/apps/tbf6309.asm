; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tbf6309.asm - fp_mul and fp_div for a 6309 (2026-12-22), in place of
; tbfloat.asm's when H6309 is defined: the same answers to the bit, with
; MULD (16 x 16) and DIVQ (32 / 16). Emulation mode; W is used, so an
; interrupt that uses it must keep it, as TIGER's do.
; MULD is signed: a word from $8000 up counts as 65536 less, so the other
; word is added to the answer's high word (u16 below).
;----------------------------------------------------------------------

; u16: D:W = D x \1, unsigned; \2 = where D's word is also kept
u16             macro
                muld    \1
                tst     \2
                bpl     u1@
                addd    \1
u1@             tst     \1
                bpl     u2@
                addd    \2
u2@             equ     *
                endm

;---------------------------------------------------------------------- multiply
; The top words of both are $8000 up. The 64-bit product's lowest word
; changes nothing, so it is not kept.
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
                leas    -6,s            ; the product's top 48 bits
                ldd     <FAM+2          ; low x low: its high word
                u16     <FBM+2,<FAM+2
                std     4,s
                ldd     <FAM            ; high x high
                muld    <FBM
                addd    <FAM
                addd    <FBM
                std     ,s
                stw     2,s
                ldd     <FAM            ; the two in the middle
                muld    <FBM+2
                addd    <FBM+2
                tst     <FBM+2
                bpl     fml_1
                addd    <FAM
fml_1           addw    4,s
                adcd    2,s
                stw     4,s
                std     2,s
                bcc     fml_2
                ldd     ,s
                incd
                std     ,s
fml_2           ldd     <FAM+2
                muld    <FBM
                addd    <FAM+2
                tst     <FAM+2
                bpl     fml_3
                addd    <FBM
fml_3           addw    4,s
                adcd    2,s             ; D:W = the lower 32 of the 48 bits
                bcc     fml_4
                std     2,s
                ldd     ,s
                incd
                std     ,s
                ldd     2,s
fml_4           tst     ,s              ; 0.25 <= product < 0.5: one left
                bmi     fml_5
                stw     4,s
                lsl     5,s
                rol     4,s
                rold
                rol     1,s
                rol     ,s
                std     <FAM+2
                lda     4,s
                sta     <FAG
                ldd     ,s
                std     <FAM
                leas    6,s
                ldd     <FT
                subd    #1
                bra     fml_e
fml_5           std     <FAM+2
                stw     4,s
                lda     4,s
                sta     <FAG
                ldd     ,s
                std     <FAM
                leas    6,s
                ldd     <FT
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
; FA / FB, both 32 bits with the top one 1: two 16-bit digits of the
; quotient, then the one bit more that the rounding wants. When FA's
; mantissa is not below FB's it is halved first (the exponent one more).
; A digit is guessed low, from the remainder and FB's top word + 1, both
; halved so that DIVQ sees them as positive: at most a few less than the
; true one, and put right by taking FB away.
; The frame: 0 the guess's divisor, 2 the digit, 4 the first digit,
; 6 the remainder's bits still to come, 8 a product (not FT+2 to FT+5: SQR
; counts in FT+5)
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
                leas    -12,s
                ldd     <FBM
                lsrd
                incd
                std     ,s
                clr     6,s
                clr     7,s
                ldq     <FAM            ; FA's below FB's?
                cmpd    <FBM
                bhi     fdv_2
                blo     fdv_3
                cmpw    <FBM+2
                blo     fdv_3
fdv_2           lsrd                    ; no: halved
                rorw
                stq     <FAM
                ror     6,s
                ldd     <FT
                incd
                std     <FT
fdv_3           bsr     fdv_dg
                ldd     2,s
                std     4,s
                clr     6,s
                clr     7,s
                bsr     fdv_dg
                ldq     <FBM            ; the bit more: twice the remainder
                subw    <FAM+2          ;   not below FB
                sbcd    <FAM
                clr     <FAG
                cmpd    <FAM
                bhi     fdv_5
                blo     fdv_4
                cmpw    <FAM+2
                bhi     fdv_5
fdv_4           com     <FAG
fdv_5           ldd     4,s
                std     <FAM
                ldd     2,s
                std     <FAM+2
                leas    12,s
                ldd     <FT
                cmpd    #0
                lble    fml_z
                cmpd    #255
                bgt     fdv_ov
                stb     <FAE
                lbra    fp_round
fdv_ov          lbra    fp_ovf

; fdv_dg: one digit (the frame is 2 further up here). FAM, the remainder,
; is below FB; with the next 16 bits, FAM and 8,s, over FB: the digit in
; 4,s and the remainder in FAM
fdv_dg          ldq     <FAM
                tst     2,s             ; the divisor $8000: DIVQ would take it
                bmi     fdd_1           ;   as below 0
                lsrd
                rorw
                divq    2,s
                stw     4,s
                bra     fdd_2
fdd_1           std     4,s
fdd_2           ldd     4,s             ; less the digit x FB's low word
                muld    <FBM+2
                tst     4,s             ; (as u16; its comma would end the
                bpl     fdd_a           ;   macro's argument)
                addd    <FBM+2
fdd_a           tst     <FBM+2
                bpl     fdd_b
                addd    4,s
fdd_b           equ     *
                stq     10,s
                ldd     <FAM+2
                ldw     8,s
                subw    12,s
                sbcd    10,s
                std     <FAM+2
                stw     8,s
                ldd     <FAM
                sbcd    #0
                std     <FAM
                ldd     4,s             ;   and x its high word
                muld    <FBM
                addd    4,s
                tst     4,s
                bpl     fdd_3
                addd    <FBM
fdd_3           stq     10,s
                ldq     <FAM
                subw    12,s
                sbcd    10,s           ; D, W and 8,s: what is left
                bne     fdd_6
fdd_4           cmpw    <FBM            ; still FB or more?
                bhi     fdd_6
                blo     fdd_7
                ldd     8,s
                cmpd    <FBM+2
                blo     fdd_7
                clrd
fdd_6           pshs    d               ; FB away, the digit one more
                ldd     10,s
                subd    <FBM+2
                std     10,s
                puls    d
                bcc     fdd_8
                subw    #1
                sbcd    #0
fdd_8           subw    <FBM
                sbcd    #0
                inc     5,s
                bne     fdd_9
                inc     4,s
fdd_9           tstd
                bne     fdd_6
                bra     fdd_4
fdd_7           stw     <FAM
                ldd     8,s
                std     <FAM+2
                rts
