; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; boing-ball.asm - recovered from the program of November 2026 (demos/README.md)

;****************************************************
;* Used Labels                                      *
;****************************************************

M09DD   EQU     $09DD
M1000   EQU     $1000
M1201   EQU     $1201
M1800   EQU     $1800
M18A0   EQU     $18A0
M1AA0   EQU     $1AA0
M1C00   EQU     $1C00
M5007   EQU     $5007
M580B   EQU     $580B
M64FF   EQU     $64FF
M6806   EQU     $6806
M7C00   EQU     $7C00
M85F9   EQU     $85F9
M85FE   EQU     $85FE
Z9806   EQU     $9806
MouseUp EQU     $989A
MouseOff EQU     $989D
ClearMouseMode EQU     $98AC
EnterDeskTop EQU     $993C
OpenRecordFile EQU     $9984
CloseRecordFile EQU     $9987
PointRecord EQU     $9990
ReadRecord EQU     $999C
ArtPhase EQU     $9A13
IOCall  EQU     $9AB8
MB803   EQU     $B803
MFAC0   EQU     $FAC0
PIA0DA  EQU     $FF00
PIA0DB  EQU     $FF02
PIA1DB  EQU     $FF22

;****************************************************
;* Program Code / Data Areas                        *
;****************************************************

M001C   EQU     $001C
M0021   EQU     $0021
M0040   EQU     $0040
M0048   EQU     $0048
M004D   EQU     $004D
M00CC   EQU     $00CC
M0101   EQU     $0101
M0219   EQU     $0219
M0400   EQU     $0400
M0540   EQU     $0540
M0680   EQU     $0680
M0708   EQU     $0708
Z077F   EQU     $077F

        ORG     $0000

M0000   FCB     $87,$CD
M0002   FCB     $09
M0003   FCB     $DD
M0004   FCB     $00,$0D,$11,$81,$FC,$00,$17,$0A
        FCC     "8"
M000D   FCC     "B"
M000E   FCC     "oi"
M0010   FCC     "ng Bal"
        FCB     $EC
start   JSR     MouseOff
        JSR     ClearMouseMode
        LDA     PIA1DB
        PSHS    A
        ANDA    #$07
        ORA     #$F8
        STA     PIA1DB
        LEAX    M09DD,PCR
        TFR     X,U
        LEAY    $0A38,X
        LBSR    Z077F
        PULS    A
        STA     ,U
        LDA     M85FE
        CMPA    #$32
        BNE     Z0043
M0041   INC     $01,U
Z0043   PSHS    U
        LDA     #$FF
        JSR     ArtPhase
        PULS    U
        CMPA    #$FF
        BEQ     Z0054
M0050   ANDA    #$01
        STA     $02,U
Z0054   LDX     #M0400
        LDY     #M1C00
        LBSR    Z077F
        LDD     #M580B
        LEAX    M087F,PCR
        LBSR    Z078B
        PSHS    U
        JSR     IOCall
        FCB     $C0
        PULS    U
        BCS     Z0078
        INC     $03,U
        STB     $04,U
        BSR     Z00C2
Z0078   LBSR    Z01CE
        BCS     Z009E
        LBSR    Z022B
        LDD     #M1201
        STD     $10,U
        LDD     #M1800
        STD     $12,U
        STA     $16,U
        LDD     #M0101
        STA     $17,U
        STB     $18,U
        LDD     M0040
        STD     $0A,U
        BRA     Z00E6
Z009E   LDX     #M0400
        LDY     #M1C00
        LBSR    Z077F
        LDD     #M5007
        LEAX    M088A,PCR
        LBSR    Z078B
        LDD     #M6806
        LEAX    M089D,PCR
        LBSR    Z078B
        LBSR    Z06F4
        LBRA    Z01B3
Z00C2   LDA     $04,U
        BITA    #$10
        BEQ     Z00E5
        PSHS    U
        LEAX    M07D8,PCR
Z00CE   LDA     ,X+
        BMI     Z00E3
        LDB     ,X+
        LDY     ,X++
        PSHS    X
        TFR     Y,X
        JSR     IOCall
        FCB     $E1
        PULS    X
        BRA     Z00CE
Z00E3   PULS    U
Z00E5   RTS
Z00E6   TST     $06,U
        LBNE    Z01B3
        LDB     #$02
        LBSR    Z06E4
        TST     $0E,U
        BEQ     Z0105
        DEC     $0E,U
        BNE     Z0105
        TST     $03,U
        BEQ     Z0105
        PSHS    U
        JSR     IOCall
        FCB     $CC
        PULS    U
Z0105   LDA     $10,U
        ADDA    $11,U
        CMPA    #$08
        BHI     Z0114
        LDD     #M0801
        BRA     Z011B
Z0114   CMPA    #$64
        BCS     Z0126
        LDD     #M64FF
Z011B   STD     $10,U
        STB     $18,U
        LBSR    Z0625
        BRA     Z0129
Z0126   STA     $10,U
Z0129   LDD     $14,U
        ADDD    #M0048
        STD     $14,U
        ADDD    $12,U
        BMI     Z0154
        CMPD    #M1000
        BCS     Z0154
        CMPD    #M7C00
        BCS     Z0162
        LDD     #M7C00
        STD     $12,U
        LDD     #MFAC0
        STD     $14,U
        LBSR    Z0659
        BRA     Z0165
Z0154   LDD     #M1000
        STD     $12,U
        LDD     #M0000
        STD     $14,U
        BRA     Z0165
Z0162   STD     $12,U
Z0165   LDA     $12,U
        STA     $16,U
        LDA     $17,U
        ADDA    $18,U
        ANDA    #$07
        STA     $17,U
        LBSR    Z036C
        LBSR    Z039B
        LBSR    Z0411
        LBSR    Z0717
        TST     $06,U
        LBNE    Z01B3
        TST     $07,U
        BEQ     Z019C
        CLR     $07,U
        CLR     $08,U
        LBSR    Z01CE
        LBCS    Z009E
        LBSR    Z022B
        BRA     Z01AC
Z019C   TST     $08,U
        BEQ     Z01B0
        CLR     $08,U
        TST     $01,U
        BNE     Z01A9
        LBSR    Z020F
Z01A9   LBSR    Z022B
Z01AC   LDD     M0040
        STD     $0A,U
Z01B0   LBRA    Z00E6
Z01B3   TST     $03,U
        BEQ     Z01C3
        PSHS    U
        JSR     IOCall
        FCB     $CC,$BD,$9A,$B8,$C3
        PULS    U
Z01C3   LDA     ,U
        STA     PIA1DB
        JSR     MouseUp
        JMP     EnterDeskTop
Z01CE   PSHS    U
        LEAX    M0829,PCR
        STX     M0000
        JSR     OpenRecordFile
        PULS    U
        BCS     Z020E
        LDA     $01,U
        PSHS    U
        JSR     PointRecord
        PULS    U
        BCS     Z01F9
        LEAX    $60,U
        STX     M000E
        LDD     #M0708
        STD     M0004
        PSHS    U
        JSR     ReadRecord
        PULS    U
Z01F9   PSHS    U,X,CC
        JSR     CloseRecordFile
        PULS    U,X,CC
M0200   BCS     Z020E
        TST     $01,U
        BNE     Z020C
        TST     $02,U
        BEQ     Z020C
        BSR     Z020F
Z020C   ANDCC   #$FE
Z020E   RTS
Z020F   LEAX    $60,U
        LDY     #M0640
Z0216   LDA     ,X
        TFR     A,B
        ANDA    #$55
        ASLA
        ANDB    #$AA
        LSRB
        PSHS    B
        ORA     ,S+
        STA     ,X+
        LEAY    -$01,Y
        BNE     Z0216
        RTS
Z022B   LDX     #M0400
        LDY     #M1C00
        LBSR    Z077F
        LDA     #$FF
        TST     $01,U
        BNE     Z0243
        LDA     #$55
        TST     $02,U
        BEQ     Z0243
        LDA     #$AA
Z0243   LDX     #M0540
        LDY     #M1AA0
        LDB     #$20
Z024C   STA     ,X+
        STA     ,Y+
        DECB
        BNE     Z024C
        LDD     #M0200
        LEAX    M0838,PCR
        LBSR    Z078B
        LDB     #$0C
        LEAX    M0843,PCR
        TST     $01,U
        BEQ     Z026B
        LEAX    M0848,PCR
Z026B   LBSR    Z078B
        LDB     #$12
        LDA     M85F9
        LEAX    M084D,PCR
        TSTA
        BEQ     Z0286
        LEAX    M0852,PCR
        CMPA    #$01
        BEQ     Z0286
        LEAX    M0857,PCR
Z0286   LBSR    Z078B
        LBSR    Z0356
        LDD     #MB803
        LEAX    M0866,PCR
        LBSR    Z078B
        LDA     #$55
        TST     $01,U
        BNE     Z02A2
        TST     $02,U
        BEQ     Z02A2
        LDA     #$AA
Z02A2   STA     $09,U
        LEAY    M07ED,PCR
Z02A8   LDA     ,Y+
        BEQ     Z02C3
        LDB     #$20
        MUL
        ADDB    ,Y+
        ADCA    #$00
        ADDD    #M0400
        TFR     D,X
        LDB     ,Y+
        LDA     $09,U
Z02BC   STA     ,X+
        DECB
        BNE     Z02BC
        BRA     Z02A8
Z02C3   LDA     #$02
Z02C5   PSHS    A
        LDX     #M0680
        LEAX    A,X
        LDB     #$40
        TST     $01,U
        BNE     Z02D8
        TST     $02,U
        BEQ     Z02D8
        LDB     #$80
Z02D8   LDA     #$78
Z02DA   PSHS    A
        TFR     B,A
        ORA     ,X
        STA     ,X
        LEAX    $20,X
        PULS    A
        DECA
        BNE     Z02DA
        PULS    A
        ADDA    #$03
        CMPA    #$1E
        BCS     Z02C5
        LEAY    M080C,PCR
Z02F6   LDA     ,Y+
        BEQ     Z034F
        LDB     ,Y+
        PSHS    Y
        STB     $15,U
        CLRB
        STD     $0C,U
        LDA     #$8D
Z0306   PSHS    A
        LDB     #$20
        MUL
        ADDD    #M0400
        TFR     D,X
M0310   LDA     $0C,U
        LSRA
        LSRA
        LSRA
        LEAX    A,X
        LDA     $0C,U
        ANDA    #$07
        TST     $01,U
        BNE     Z032E
        ANDA    #$06
        LEAY    M0819,PCR
        LDA     A,Y
        TST     $02,U
        BEQ     Z0334
        ASLA
M032C   BRA     Z0334
Z032E   LEAY    M0821,PCR
        LDA     A,Y
Z0334   ORA     ,X
        STA     ,X
        LDB     $15,U
        SEX
        ASLB
        ROLA
        ASLB
        ROLA
        ADDD    $0C,U
        STD     $0C,U
        PULS    A
        INCA
        CMPA    #$AF
        BCS     Z0306
        PULS    Y
        BRA     Z02F6
Z034F   CLR     $32,U
        CLR     $19,U
        RTS
Z0356   LDD     #M0219
        LEAX    M0861,PCR
        TST     $03,U
        BEQ     Z0369
        TST     $05,U
        BNE     Z0369
        LEAX    M085C,PCR
Z0369   LBRA    Z078B
Z036C   LDB     $32,U
        BEQ     Z039A
        LDA     $33,U
        LDX     #M18A0
        LEAX    A,X
        LEAY    $34,U
        LDA     #$05
        STA     $22,U
Z0381   LDB     $32,U
        PSHS    X
Z0386   LDA     ,Y+
        STA     ,X+
        DECB
        BNE     Z0386
        PULS    X
        LEAX    $20,X
        DEC     $22,U
        BNE     Z0381
        CLR     $32,U
Z039A   RTS
Z039B   LDB     #$05
        LDA     $16,U
        CMPA    #$6C
        BCC     Z03AA
        DECB
        CMPA    #$50
        BCC     Z03AA
        DECB
Z03AA   STB     $32,U
        LDA     $10,U
        LSRA
        LSRA
        CMPB    #$05
        BEQ     Z03B7
        INCA
Z03B7   STA     $33,U
        LDX     #M18A0
        LEAX    A,X
        LEAY    $34,U
        LDA     #$05
        STA     $22,U
Z03C7   LDB     $32,U
        PSHS    X
        LDA     $22,U
        LSRA
        LDA     #$44
        BCC     Z03D6
        LDA     #$11
Z03D6   TST     $01,U
        BNE     Z03DF
        TST     $02,U
        BEQ     Z03DF
        ASLA
Z03DF   STA     $09,U
Z03E1   LDA     ,X
        STA     ,Y+
        ORA     $09,U
        STA     ,X+
        DECB
        BNE     Z03E1
        PULS    X
        LEAX    $20,X
        DEC     $22,U
        BNE     Z03C7
        RTS
Z03F7   LDA     #$78
        STA     $09,U
Z03FB   LDD     ,X++
        STD     ,Y++
        DEC     $09,U
        BNE     Z03FB
        RTS
Z0404   PSHS    B
        LDB     #$20
        MUL
        ADDB    ,S+
        ADCA    #$00
        ADDD    #M0400
        RTS
Z0411   LDA     $10,U
        TFR     A,B
        ANDA    #$03
        ASLA
        STA     $1D,U
        LSRB
        LSRB
        STB     $1C,U
        LDA     $16,U
        STA     $1B,U
        LDB     $1C,U
        BSR     Z0404
        TFR     D,X
        LEAY    $0768,U
        LDA     #$28
        STA     $22,U
Z0437   LDD     ,X
        STD     ,Y++
        LDD     $02,X
        STD     ,Y++
        LDD     $04,X
        STD     ,Y++
        LEAX    $20,X
        DEC     $22,U
        BNE     Z0437
        TST     $19,U
        LBEQ    Z04EA
        LDA     $19,U
        CMPA    $1B,U
        BCC     Z045D
        LDA     $1B,U
Z045D   STA     $1E,U
        LDA     $19,U
        ADDA    #$28
        LDB     $1B,U
        ADDB    #$28
        PSHS    B
        CMPA    ,S+
        BLS     Z0472
        TFR     B,A
Z0472   STA     $1F,U
        CMPA    $1E,U
        BLS     Z04EA
        LDA     $1A,U
        CMPA    $1C,U
        BCC     Z0485
        LDA     $1C,U
Z0485   STA     $20,U
        LDA     $1A,U
        ADDA    #$06
        LDB     $1C,U
        ADDB    #$06
        PSHS    B
        CMPA    ,S+
        BLS     Z049A
        TFR     B,A
Z049A   STA     $21,U
        CMPA    $20,U
        BLS     Z04EA
        LDA     $1E,U
Z04A5   PSHS    A
        SUBA    $19,U
        LDB     #$06
        MUL
        ADDB    $20,U
        ADCA    #$00
        SUBB    $1A,U
        SBCA    #$00
        LEAX    $0858,U
        LEAX    D,X
        LDA     ,S
        SUBA    $1B,U
        LDB     #$06
        MUL
        ADDB    $20,U
        ADCA    #$00
        SUBB    $1C,U
        SBCA    #$00
        LEAY    $0768,U
        LEAY    D,Y
        LDB     $21,U
        SUBB    $20,U
Z04DB   LDA     ,X+
        STA     ,Y+
        DECB
        BNE     Z04DB
        PULS    A
        INCA
        CMPA    $1F,U
        BCS     Z04A5
Z04EA   LEAX    $0768,U
        LEAY    $0948,U
        LBSR    Z03F7
        LDA     $17,U
        LDB     #$C8
        MUL
        LEAX    $60,U
        LEAX    D,X
        STX     $24,U
        LEAX    $06A0,U
        LEAY    $0948,U
        LDA     #$28
        STA     $22,U
Z0510   PSHS    Y,X
        LDY     $24,U
        LDD     ,X
        STD     $26,U
        LDD     $02,X
        STD     $28,U
        LDA     $04,X
        STA     $2A,U
        CLR     $2B,U
        LDD     ,Y
        STD     $2C,U
        LDD     $02,Y
        STD     $2E,U
        LDA     $04,Y
        STA     $30,U
        CLR     $31,U
        LDB     $1D,U
        BEQ     Z055B
Z053F   LEAX    $26,U
        BSR     Z054E
        LEAX    $2C,U
        BSR     Z054E
        DECB
        BNE     Z053F
        BRA     Z055B
Z054E   LSR     ,X
        ROR     $01,X
        ROR     $02,X
        ROR     $03,X
        ROR     $04,X
        ROR     $05,X
        RTS
Z055B   LEAY    $05,Y
        STY     $24,U
        PULS    Y,X
        LEAX    $05,X
        PSHS    X
        CLRB
Z0568   LEAX    $26,U
        LDA     B,X
        COMA
        ANDA    B,Y
        LEAX    $2C,U
        ORA     B,X
        STA     B,Y
        INCB
        CMPB    #$06
        BCS     Z0568
        PULS    X
        LEAY    $06,Y
        DEC     $22,U
        BNE     Z0510
        TST     $19,U
        BEQ     Z05E7
        LEAX    $0858,U
        LDA     $19,U
        LDB     $1A,U
        LBSR    Z0404
        TFR     D,Y
        LDA     #$28
        STA     $22,U
        LDA     $19,U
Z05A1   PSHS    A
        CMPA    $1B,U
        BCS     Z05CE
        SUBA    $1B,U
        CMPA    #$28
        BCC     Z05CE
        CLRB
Z05B0   LDA     $1A,U
        PSHS    B
        ADDA    ,S+
        CMPA    $1C,U
        BCS     Z05C3
        SUBA    $1C,U
        CMPA    #$06
        BCS     Z05C7
Z05C3   LDA     B,X
        STA     B,Y
Z05C7   INCB
        CMPB    #$06
        BCS     Z05B0
        BRA     Z05DA
Z05CE   LDD     ,X
        STD     ,Y
        LDD     $02,X
        STD     $02,Y
        LDD     $04,X
        STD     $04,Y
Z05DA   LEAX    $06,X
        LEAY    $20,Y
        PULS    A
        INCA
        DEC     $22,U
        BNE     Z05A1
Z05E7   LEAX    $0948,U
        LDA     $1B,U
        LDB     $1C,U
        LBSR    Z0404
        TFR     D,Y
        LDA     #$28
        STA     $09,U
Z05FA   LDD     ,X++
        STD     ,Y
        LDD     ,X++
        STD     $02,Y
        LDD     ,X++
        STD     $04,Y
        LEAY    $20,Y
        DEC     $09,U
        BNE     Z05FA
        LEAX    $0768,U
        LEAY    $0858,U
        LBSR    Z03F7
        LDA     $1C,U
        STA     $1A,U
        LDA     $1B,U
        STA     $19,U
        RTS
Z0625   TST     $03,U
        BEQ     Z06A1
        TST     $05,U
        BNE     Z06A1
        PSHS    U
        LDA     $04,U
        BITA    #$10
        BEQ     Z0645
        LDD     #M001C
        JSR     IOCall
        FCB     $C9,$CC,$03
        BGE     $05FD
M0640   ORA     $00B8
        FCB     $C9
        BRA     Z0653
Z0645   LDD     #M0021
        JSR     IOCall
        FCB     $C9,$CC,$01,$00,$BD,$9A,$B8,$C9
Z0653   PULS    U
        LDA     #$02
        BRA     Z06C2
Z0659   TST     $03,U
        BEQ     Z06A1
        TST     $05,U
        BNE     Z06A1
        PSHS    U
        LDA     $04,U
        BITA    #$10
        BEQ     Z06B0
        LDD     #M0010
        JSR     IOCall
        FCB     $C9,$CC,$03,$10,$BD,$9A,$B8,$C9,$CC,$00,$03,$BD,$9A
        EORA    $D225
        BHI     $064D
        NEG     M000D
        JSR     IOCall
        FCB     $C9,$CC,$03,$00,$BD,$9A,$B8,$C9,$CC,$00,$02,$BD,$9A
        EORA    $D225
        FCB     $0B
        JSR     IOCall
        FCB     $CC
        PULS    U
        LDD     M0040
        STD     $0A,U
Z06A1   RTS
Z06A2   JSR     IOCall
        FCB     $CC
        PULS    U
        LDD     M0040
        STD     $0A,U
        LDB     #$02
        BRA     Z06E4
Z06B0   LDD     #M0010
        JSR     IOCall
        FCB     $C9,$CC,$01,$17,$BD,$9A,$B8,$C9
        PULS    U
        LDA     #$05
Z06C2   LDB     $04,U
        BITB    #$04
        BEQ     Z06CB
        STA     $0E,U
        RTS
Z06CB   TFR     A,B
        CLRA
        PSHS    U
        JSR     IOCall
        FCB     $D2
        PSHS    CC
        JSR     IOCall
        FCB     $CC
        PULS    U,CC
        LDD     M0040
        STD     $0A,U
        BCC     Z06A1
        LDB     #$02
Z06E4   CLRA
        ADDD    $0A,U
        STD     $0C,U
Z06E9   LDD     M0040
        SUBD    $0C,U
        BMI     Z06E9
        LDD     M0040
        STD     $0A,U
        RTS
Z06F4   LDA     M0041
Z06F6   CMPA    M0041
        BEQ     Z06F6
        PSHS    U
        JSR     Z9806
        PULS    U
        BNE     Z0716
        PSHS    CC
        ORCC    #$50
        LDA     #$FF
        STA     PIA0DB
        LDA     PIA0DA
        PULS    CC
        COMA
        ANDA    #$03
        BEQ     Z06F4
Z0716   RTS
Z0717   PSHS    Y,X,D
Z0719   PSHS    U
        JSR     Z9806
        PULS    U
        BEQ     Z0770
        CMPA    #$61
        BCS     Z072C
        CMPA    #$7A
        BHI     Z072C
        SUBA    #$20
Z072C   LEAX    >M0772,PCR
Z0730   LDB     ,X+
        BEQ     Z0719
        CMPA    ,X+
        BNE     Z0730
        DECB
        BEQ     Z075A
        DECB
        BEQ     Z075E
        DECB
        BEQ     Z0768
        LDA     $05,U
        EORA    #$01
        STA     $05,U
        BEQ     Z0755
        TST     $03,U
        BEQ     Z0755
        PSHS    U
        JSR     IOCall
        FCB     $CC
        PULS    U
Z0755   LBSR    Z0356
        BRA     Z0719
Z075A   INC     $06,U
        BRA     Z0770
Z075E   LDA     $01,U
        EORA    #$01
        STA     $01,U
        INC     $07,U
        BRA     Z0770
Z0768   LDA     $02,U
        EORA    #$01
        STA     $02,U
        INC     $08,U
Z0770   PULS    PC,Y,X,D
M0772   FCB     $01
        FCB     $51
        FCB     $01
        LBRA    Z0893
        FCB     $02
        RORB
        COM     M0050
        LSR     M004D
        NEG     M00CC
        NEG     M0000
Z0782   STD     ,X++
        PSHS    Y
        CMPX    ,S++
        BCS     Z0782
        RTS
Z078B   PSHS    Y,X,D
        LDA     #$20
        LDB     ,S
        MUL
        ADDB    $01,S
        ADCA    #$00
        ADDD    #M0400
        TFR     D,Y
Z079B   LDA     ,X+
        BEQ     Z07A5
        BSR     Z07A7
        LEAY    $01,Y
        BRA     Z079B
Z07A5   PULS    PC,Y,X,D
Z07A7   PSHS    Y,X,D
        CMPA    #$61
        BCS     Z07B3
        CMPA    #$7A
        BHI     Z07B3
        SUBA    #$20
Z07B3   CMPA    #$20
        BCS     Z07BB
        CMPA    #$5A
        BLS     Z07BD
Z07BB   LDA     #$20
Z07BD   SUBA    #$20
        LDB     #$05
        MUL
        LEAX    M08B3,PCR
        LEAX    D,X
        LDB     #$05
Z07CA   LDA     ,X+
        STA     ,Y
        LEAY    $20,Y
        DECB
        BNE     Z07CA
        CLR     ,Y
        PULS    PC,Y,X,D
M07D8   FCB     $00,$00,$00,$02,$00,$04,$00,$0F,$00,$03,$04,$94,$03
        FCB     $04,$00,$0B,$03,$03,$09,$02,$FF
M07ED   FCB     $14,$02,$1C
        FCC     "("
        FCB     $02,$1C
        FCC     "<"
        FCB     $02,$1C
        FCC     "P"
        FCB     $02,$1C
        FCC     "d"
        FCB     $02,$1C
        FCC     "x"
        FCB     $02,$1C,$8C,$02
M0801   FCB     $1C,$94,$01,$1E,$9E,$01,$1E,$AA,$01,$1E,$00
M080C   FCB     $18,$D0
        FCC     "@"
        FCB     $E2
        FCC     "l"
        FCB     $F6,$94,$0A,$C0,$1E,$E8
        FCC     "0"
        FCB     $00
M0819   FCC     "@"
        FCB     $00,$10,$00,$04,$00,$01,$00
M0821   FCB     $80
        FCC     "@ "
        FCB     $10,$08,$04,$02,$01
M0829   FCC     "Boing 64K Data"
        FCB     $00
M0838   FCC     "BOING BALL"
        FCB     $00
M0843   FCC     "NTSC"
        FCB     $00
M0848   FCC     "PAL "
        FCB     $00
M084D   FCC     "64K "
        FCB     $00
M0852   FCC     "MOOH"
        FCB     $00
M0857   FCC     "CC3 "
        FCB     $00
M085C   FCC     "SFX "
        FCB     $00
M0861   FCC     "MUTE"
        FCB     $00
M0866   FCC     "V:VID P:PHS M:SFX Q:QUIT"
        FCB     $00
M087F   FCC     "LOADING..."
        FCB     $00
M088A   FCC     "MISSING B"
Z0893   FCC     "OING DATA"
        FCB     $00
M089D   FCC     "PRESS KEY FOR DESKTOP"
        FCB     $00
M08B3   FCB     $00,$00,$00,$00,$00
        FCC     "   "
        FCB     $00
        FCC     " PP"
        FCB     $00,$00,$00
        FCC     "P"
        FCB     $F8
        FCC     "P"
        FCB     $F8
        FCC     "Px"
        FCB     $A0
        FCC     "p("
        FCB     $F0,$C8,$10
        FCC     " @"
        FCB     $98
        FCC     "`"
        FCB     $90
        FCC     "`"
        FCB     $A8
        FCC     "h  @"
        FCB     $00,$00,$10
        FCC     "   "
        FCB     $10
        FCC     "@   @ "
        FCB     $A8
        FCC     "p"
        FCB     $A8
        FCC     " "
        FCB     $00
        FCC     " "
        FCB     $F8
        FCC     " "
        FCB     $00,$00,$00,$00
        FCC     "0"
        FCB     $10,$00,$00,$F8,$00,$00,$00,$00,$00
        FCC     "``"
        FCB     $08,$10
        FCC     " @"
        FCB     $80
        FCC     "p"
        FCB     $98,$A8,$C8
        FCC     "p `  pp"
        FCB     $88
        FCC     "0@"
        FCB     $F8,$F0,$08
        FCC     "p"
        FCB     $08,$F0,$88,$88,$F8,$08,$08,$F8,$80,$F0,$08,$F0
        FCC     "p"
        FCB     $80,$F0,$88
        FCC     "p"
        FCB     $F8,$08,$10
        FCC     "  p"
        FCB     $88
        FCC     "p"
        FCB     $88
        FCC     "pp"
        FCB     $88
        FCC     "x"
        FCB     $08
        FCC     "p"
        FCB     $00
        FCC     "`"
        FCB     $00
        FCC     "`"
        FCB     $00,$00
        FCC     "`"
        FCB     $00
        FCC     "` "
        FCB     $10
        FCC     " @ "
        FCB     $10,$00,$F8,$00,$F8,$00
        FCC     "@ "
        FCB     $10
        FCC     " @p"
        FCB     $88
        FCC     "0"
        FCB     $00
        FCC     " p"
        FCB     $B8,$A8,$80
        FCC     "xp"
        FCB     $88,$F8,$88,$88,$F0,$88,$F0,$88,$F0
        FCC     "x"
        FCB     $80,$80,$80
        FCC     "x"
        FCB     $F0,$88,$88,$88,$F0,$F8,$80,$F0,$80,$F8,$F8,$80,$F0
        FCB     $80,$80
        FCC     "x"
        FCB     $80,$98,$88
        FCC     "x"
        FCB     $88,$88,$F8,$88,$88
        FCC     "p   p8"
        FCB     $08,$08,$88
        FCC     "p"
        FCB     $88,$90,$E0,$90,$88,$80,$80,$80,$80,$F8,$88,$D8,$A8
        FCB     $88,$88,$88,$C8,$A8,$98,$88
        FCC     "p"
        FCB     $88,$88,$88
        FCC     "p"
        FCB     $F0,$88,$F0,$80,$80
        FCC     "p"
        FCB     $88,$A8,$90
        FCC     "h"
        FCB     $F0,$88,$F0,$90,$88
        FCC     "x"
        FCB     $80
        FCC     "p"
        FCB     $08,$F0,$F8
        FCC     "    "
        FCB     $88,$88,$88,$88
        FCC     "p"
        FCB     $88,$88,$88
        FCC     "P "
        FCB     $88,$88,$A8,$D8,$88,$88
        FCC     "P P"
        FCB     $88,$88
        FCC     "P   "
        FCB     $F8,$10
        FCC     " @"
        FCB     $F8,$CA
        FCC     "M"
        FCB     $D3

        END
