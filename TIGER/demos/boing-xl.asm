; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; boing-xl.asm - recovered from the program of November 2026 (demos/README.md)

;****************************************************
;* Used Labels                                      *
;****************************************************

M0C41   EQU     $0C41
M0DC0   EQU     $0DC0
M0E00   EQU     $0E00
M1401   EQU     $1401
M1600   EQU     $1600
M16C0   EQU     $16C0
M1AA0   EQU     $1AA0
M1C00   EQU     $1C00
M2000   EQU     $2000
M2DC0   EQU     $2DC0
M3B80   EQU     $3B80
M3C08   EQU     $3C08
M4C04   EQU     $4C04
M4E07   EQU     $4E07
M52FF   EQU     $52FF
M5807   EQU     $5807
M5A00   EQU     $5A00
M5C03   EQU     $5C03
M6806   EQU     $6806
M7606   EQU     $7606
M8497   EQU     $8497
M84A0   EQU     $84A0
M85F8   EQU     $85F8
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
VMAlloc EQU     $9A3D
VMFree  EQU     $9A40
IOCall  EQU     $9AB8
VMBlock EQU     $9AC7
MB803   EQU     $B803
MF9E0   EQU     $F9E0
PIA0DA  EQU     $FF00
PIA0DB  EQU     $FF02
PIA1DB  EQU     $FF22
MFFA1   EQU     $FFA1

;****************************************************
;* Program Code / Data Areas                        *
;****************************************************

M001C   EQU     $001C
M0021   EQU     $0021
M0040   EQU     $0040
M004D   EQU     $004D
M0050   EQU     $0050
M00CC   EQU     $00CC
M01B8   EQU     $01B8
M0200   EQU     $0200
M0219   EQU     $0219
M0601   EQU     $0601
M0680   EQU     $0680
M0900   EQU     $0900
Z097B   EQU     $097B

        ORG     $0000

M0000   FCB     $87
M0001   FCB     $CD
M0002   FCB     $0C
M0003   FCC     "A"
M0004   FCB     $00,$0D,$11,$81
M0008   FCC     "e"
        FCB     $00,$15,$18
        FCC     "@"
M000D   FCC     "B"
M000E   FCC     "oi"
M0010   FCC     "ng X"
        FCB     $CC
start   JSR     MouseOff
        JSR     ClearMouseMode
        LDA     PIA1DB
        PSHS    A
        ANDA    #$07
        ORA     #$F8
        STA     PIA1DB
        LEAX    M0C41,PCR
        TFR     X,U
        LEAY    $1840,X
        LBSR    Z097B
        PULS    A
        STA     ,U
        LDA     M84A0
        STA     $01,U
        LDA     #$FF
        STA     $08,U
M0041   LDA     M85FE
        CMPA    #$32
        BNE     Z004A
        INC     $02,U
Z004A   PSHS    U
        LDA     #$FF
        JSR     ArtPhase
        PULS    U
        CMPA    #$FF
        BEQ     Z005B
        ANDA    #$01
        STA     $03,U
Z005B   LDA     M85F9
        LBEQ    Z01B0
        LDA     M85F8
        CMPA    #$0D
        LBCS    Z01B0
        PSHS    U
        JSR     IOCall
        FCB     $C0
        PULS    U
        BCS     Z007B
        INC     $04,U
        STB     $05,U
        BSR     Z00AE
Z007B   LBSR    Z0270
        BCS     Z00A1
        LBSR    Z0464
        LDD     #M1401
        STD     $20,U
        LDD     #M1600
        STD     $22,U
        STA     $26,U
        LDA     #$01
        STA     $27,U
        STA     $28,U
        LDD     M0040
        STD     $16,U
        BRA     Z00D2
Z00A1   CMPX    #M0003
        LBEQ    Z01B0
        LBSR    Z01EF
        LBRA    Z0239
Z00AE   LDA     $05,U
        BITA    #$10
        BEQ     Z00D1
        PSHS    U
        LEAX    M09E7,PCR
Z00BA   LDA     ,X+
        BMI     Z00CF
        LDB     ,X+
        LDY     ,X++
        PSHS    X
        TFR     Y,X
        JSR     IOCall
        FCB     $E1
        PULS    X
        BRA     Z00BA
Z00CF   PULS    U
Z00D1   RTS
Z00D2   TST     $07,U
        LBNE    Z0239
        LDB     #$02
        LBSR    Z08FD
        TST     $1C,U
        BEQ     Z00F3
        DEC     $1C,U
        BNE     Z00F3
        TST     $04,U
        BEQ     Z00F3
        PSHS    U
        JSR     IOCall
        FCB     $CC
        PULS    U
Z00F3   LDA     $20,U
        ADDA    $21,U
        CMPA    #$06
        BHI     Z0102
        LDD     #M0601
M0100   BRA     Z0109
Z0102   CMPA    #$52
        BCS     Z0114
        LDD     #M52FF
Z0109   STD     $20,U
        STB     $28,U
        LBSR    Z083A
        BRA     Z0117
Z0114   STA     $20,U
Z0117   LDD     $24,U
        ADDD    #M0040
        STD     $24,U
        ADDD    $22,U
        BMI     Z0142
        CMPD    #M0E00
        BCS     Z0142
        CMPD    #M5A00
        BCS     Z0150
        LDD     #M5A00
        STD     $22,U
        LDD     #MF9E0
        STD     $24,U
        LBSR    Z086E
        BRA     Z0153
Z0142   LDD     #M0E00
        STD     $22,U
        LDD     #M0000
        STD     $24,U
        BRA     Z0153
Z0150   STD     $22,U
Z0153   LDA     $22,U
        STA     $26,U
        LDA     $27,U
        ADDA    $28,U
        BPL     Z0165
        LDA     #$0B
        BRA     Z016A
Z0165   CMPA    #$0C
        BCS     Z016A
        CLRA
Z016A   STA     $27,U
        LBSR    Z05F0
        LBSR    Z060F
        LBSR    Z0682
        LBSR    Z0911
        TST     $07,U
        LBNE    Z0239
        TST     $1D,U
        BEQ     Z0196
        CLR     $1D,U
        CLR     $1E,U
        LBSR    Z0270
        LBCS    Z00A1
        LBSR    Z0464
        BRA     Z01A8
Z0196   TST     $1E,U
        BEQ     Z01AD
        CLR     $1E,U
        TST     $02,U
        BNE     Z01A5
        LBSR    Z042D
Z01A5   LBSR    Z0464
Z01A8   LDD     M0040
        STD     $16,U
Z01AD   LBRA    Z00D2
Z01B0   LBSR    Z0267
        LDD     #M0000
        STD     $36,U
        LDX     #Z0400
        LDY     #M1C00
        LBSR    Z097B
        LDD     #M3C08
        LEAX    M0AAC,PCR
        LBSR    Z0987
        LDD     #M4C04
        LEAX    M0ABB,PCR
        LBSR    Z0987
        LDD     #M5C03
        LEAX    M0AD3,PCR
        LBSR    Z0987
        LDD     #M7606
        LEAX    M0B01,PCR
        LBSR    Z0987
        BSR     Z0216
        BRA     Z0239
Z01EF   LBSR    Z0267
        LDD     #M0000
        STD     $36,U
        LDX     #Z0400
        LDY     #M1C00
        LBSR    Z097B
        LDD     #M4E07
        LEAX    M0AEE,PCR
        LBSR    Z0987
        LDD     #M6806
        LEAX    M0B01,PCR
        LBSR    Z0987
Z0216   LDA     M0041
Z0218   CMPA    M0041
        BEQ     Z0218
        PSHS    U
        JSR     Z9806
        PULS    U
        BNE     Z0238
        PSHS    CC
        ORCC    #$50
        LDA     #$FF
        STA     PIA0DB
        LDA     PIA0DA
        PULS    CC
        COMA
        ANDA    #$03
        BEQ     Z0216
Z0238   RTS
Z0239   BSR     Z0267
        TST     $04,U
        BEQ     Z024B
        PSHS    U
        JSR     IOCall
        FCB     $CC,$BD,$9A,$B8,$C3
        PULS    U
Z024B   LDA     $08,U
        CMPA    #$FF
        BEQ     Z025C
        PSHS    U
        JSR     VMFree
        PULS    U
        LDA     #$FF
        STA     $08,U
Z025C   LDA     ,U
        STA     PIA1DB
        JSR     MouseUp
        JMP     EnterDeskTop
Z0267   LDA     $01,U
        STA     M84A0
        STA     MFFA1
        RTS
Z0270   BSR     Z0267
        LDD     #M0000
        STD     $36,U
        LDX     #M0900
        LDY     #M16C0
        LBSR    Z097B
        LDD     #M5807
        LEAX    M0A9B,PCR
        LBSR    Z0987
        LDA     $08,U
        CMPA    #$FF
        BEQ     Z029D
        PSHS    U
        JSR     VMFree
        PULS    U
        LDA     #$FF
        STA     $08,U
Z029D   PSHS    U
        LDA     #$0D
        JSR     VMAlloc
        PULS    U
        LBCS    Z0427
        STA     $08,U
        CLRB
Z02AD   PSHS    B
        LDA     $08,U
        PSHS    U
        JSR     VMBlock
        PULS    U
        PULS    B
        LBCS    Z0409
        LEAX    $0A,U
        CMPB    #$0C
        BCS     Z02C8
        STA     $09,U
        BRA     Z02CA
Z02C8   STA     B,X
Z02CA   INCB
        CMPB    #$0D
        BCS     Z02AD
        LEAX    M0A46,PCR
        TST     $02,U
        BEQ     Z02DB
        LEAX    M0A51,PCR
Z02DB   STX     M0000
        PSHS    U
        JSR     OpenRecordFile
        PULS    U
        LBCS    Z0426
        LDA     M8497
        CMPA    #$0D
        LBCS    Z03FD
        CLRA
        PSHS    U
        JSR     PointRecord
        PULS    U
        LBCS    Z0400
        LEAX    $40,U
M0300   STX     M000E
        LDD     #M0DC0
        STD     M0004
        PSHS    U
        JSR     ReadRecord
        PULS    U
        LBCS    Z0400
        LDA     $09,U
        STA     M84A0
        STA     MFFA1
        LEAX    $40,U
        LDY     #M2000
Z0321   LDD     ,X++
        STD     ,Y++
        CMPY    #M2DC0
        BCS     Z0321
        LBSR    Z0267
        CLR     $1A,U
Z0331   LDA     $1A,U
        INCA
        PSHS    U
        JSR     PointRecord
        PULS    U
        LBCS    Z0400
        LEAX    $40,U
        STX     M000E
        LDD     #M0DC0
        STD     M0004
        PSHS    U
        JSR     ReadRecord
        PULS    U
        LBCS    Z0400
        CLR     $1B,U
Z0358   LDA     $09,U
        STA     M84A0
        STA     MFFA1
        LDB     $1B,U
        ASLB
        LEAX    M09D7,PCR
        LDD     B,X
        LDX     #M2000
        LEAX    D,X
        LEAY    $0E00,U
        LDD     #M01B8
        STD     $18,U
Z0379   LDD     ,X++
        STD     ,Y++
        LDD     $18,U
        SUBD    #M0001
        STD     $18,U
        BNE     Z0379
        LDA     $1A,U
        LEAX    $0A,U
        LDA     A,X
        STA     M84A0
        STA     MFFA1
        LDB     $1B,U
        ASLB
        LEAY    M09DF,PCR
        LDD     B,Y
        LDX     #M2000
        LEAX    D,X
        LDB     $1B,U
        ASLB
        LEAY    M09D7,PCR
        LDD     B,Y
        LEAY    $40,U
        LEAY    D,Y
        PSHS    U
        LEAU    $0E00,U
        TFR     X,D
        ADDD    #M06E0
        PSHS    D
Z03C0   LDA     ,U+
        LDB     ,Y+
        STD     ,X++
        CMPX    ,S
        BCS     Z03C0
        LEAS    $02,S
        PULS    U
        LBSR    Z0267
        INC     $1B,U
        LDA     $1B,U
        CMPA    #$04
        LBCS    Z0358
        INC     $1A,U
        LDA     $1A,U
        CMPA    #$0C
        LBCS    Z0331
        PSHS    U
        JSR     CloseRecordFile
        PULS    U
        TST     $02,U
        BNE     Z03FA
        TST     $03,U
        BEQ     Z03FA
        BSR     Z042D
Z03FA   ANDCC   #$FE
        RTS
Z03FD   LDX     #M0008
Z0400   PSHS    U,X
        JSR     CloseRecordFile
        PULS    U,X
        BRA     Z040C
Z0409   LDX     #M0003
Z040C   PSHS    X
        LBSR    Z0267
        LDA     $08,U
        CMPA    #$FF
        BEQ     Z0422
        PSHS    U
        JSR     VMFree
        PULS    U
        LDA     #$FF
        STA     $08,U
Z0422   PULS    X
        ORCC    #$01
Z0426   RTS
Z0427   LDX     #M0003
        ORCC    #$01
        RTS
Z042D   CLR     $1A,U
Z0430   LDA     $1A,U
        LEAX    $0A,U
        LDA     A,X
        STA     M84A0
        STA     MFFA1
        LDX     #M2000
Z0440   LDA     $01,X
        TFR     A,B
        ANDA    #$55
        ASLA
        ANDB    #$AA
        LSRB
        PSHS    B
        ORA     ,S+
        STA     $01,X
        LEAX    $02,X
        CMPX    #M3B80
        BCS     Z0440
        INC     $1A,U
        LDA     $1A,U
        CMPA    #$0C
        BCS     Z0430
        LBRA    Z0267
Z0464   LEAX    $40,U
        TFR     X,D
        SUBD    #Z0400
        STD     $36,U
        LEAX    $40,U
        LEAY    $1840,U
        LBSR    Z097B
        LDA     #$FF
        TST     $02,U
        BNE     Z0487
        LDA     #$55
        TST     $03,U
        BEQ     Z0487
        LDA     #$AA
Z0487   LDX     #M0540
        LDD     $36,U
        LEAX    D,X
        LDY     #M1AA0
        LEAY    D,Y
        LDB     #$20
Z0497   STA     ,X+
        STA     ,Y+
        DECB
        BNE     Z0497
        LDD     #M0200
        LEAX    M0A5B,PCR
        LBSR    Z0987
        LDB     #$0C
        LEAX    M0A64,PCR
        TST     $02,U
        BEQ     Z04B6
        LEAX    M0A69,PCR
Z04B6   LBSR    Z0987
        LDB     #$12
        LDA     M85F9
        CMPA    #$01
        BEQ     Z04C8
        LEAX    M0A73,PCR
        BRA     Z04CC
Z04C8   LEAX    M0A6E,PCR
Z04CC   LBSR    Z0987
        LBSR    Z05DA
        LDD     #MB803
        LEAX    M0A82,PCR
        LBSR    Z0987
        LDA     #$55
        TST     $02,U
        BNE     Z04E8
        TST     $03,U
        BEQ     Z04E8
        LDA     #$AA
Z04E8   STA     $1A,U
        LEAY    M09FC,PCR
Z04EF   LDA     ,Y+
        BEQ     Z050E
        LDB     #$20
        MUL
        ADDB    ,Y+
        ADCA    #$00
        ADDD    #Z0400
        ADDD    $36,U
        TFR     D,X
        LDB     ,Y+
        LDA     $1A,U
Z0507   STA     ,X+
        DECB
        BNE     Z0507
        BRA     Z04EF
Z050E   LDA     #$02
Z0510   PSHS    A
        LDX     #M0680
        LDD     $36,U
        LEAX    D,X
        LDA     ,S
        LEAX    A,X
        LDB     #$40
        TST     $02,U
        BNE     Z052A
        TST     $03,U
        BEQ     Z052A
        LDB     #$80
Z052A   LDA     #$7F
Z052C   PSHS    A
        TFR     B,A
        ORA     ,X
        STA     ,X
        LEAX    $20,X
        PULS    A
        DECA
        BNE     Z052C
        PULS    A
        ADDA    #$03
M0540   CMPA    #$1E
        BCS     Z0510
        LEAY    M0A21,PCR
Z0548   LDA     ,Y+
        BEQ     Z05A9
        LDB     ,Y+
        PSHS    Y
        STB     $1B,U
        CLRB
        STD     $18,U
        LDA     #$93
Z0559   PSHS    A
        LDB     #$20
        MUL
        ADDD    #Z0400
        ADDD    $36,U
        TFR     D,X
        LDA     $18,U
        LSRA
        LSRA
        LSRA
        LEAX    A,X
        LDA     $18,U
        ANDA    #$07
        TST     $02,U
        BNE     Z0586
        ANDA    #$06
        LEAY    M0A36,PCR
        LDA     A,Y
        TST     $03,U
        BEQ     Z058C
        ASLA
        BRA     Z058C
Z0586   LEAY    M0A3E,PCR
        LDA     A,Y
Z058C   ORA     ,X
        STA     ,X
        LDB     $1B,U
        SEX
        ASLB
        ROLA
        ASLB
        ROLA
        ADDD    $18,U
        STD     $18,U
        PULS    A
        INCA
        CMPA    #$B1
        BCS     Z0559
        PULS    Y
        BRA     Z0548
Z05A9   LDD     #M0000
        STD     $36,U
        CLR     $29,U
        CLR     $2C,U
        LEAX    $40,U
        LDY     #Z0400
Z05BC   LDD     ,X++
        STD     ,Y++
        CMPY    #M1C00
        BCS     Z05BC
        RTS
Z05C7   LEAX    $40,U
        TFR     X,D
        SUBD    #Z0400
        STD     $36,U
        BSR     Z05DA
        LDD     #M0000
        STD     $36,U
Z05DA   LDD     #M0219
        LEAX    M0A7D,PCR
        TST     $04,U
        BEQ     Z05ED
        TST     $06,U
        BNE     Z05ED
        LEAX    M0A78,PCR
Z05ED   LBRA    Z0987
Z05F0   LDB     $2C,U
        BEQ     Z060E
        LDA     #$AA
        STA     $30,U
        LDA     #$AF
        STA     $31,U
        LDA     $2D,U
        STA     $32,U
        STB     $33,U
        CLR     $2C,U
        LBRA    Z07F6
Z060E   RTS
Z060F   LDB     #$0A
        LDA     $26,U
        CMPA    #$48
        BCC     Z0620
        LDB     #$08
        CMPA    #$2C
        BCC     Z0620
        LDB     #$06
Z0620   STB     $2C,U
        LDA     $20,U
        LSRA
        LSRA
        CMPB    #$08
        BHI     Z0632
        INCA
        CMPB    #$06
        BHI     Z0632
        INCA
Z0632   STA     $2D,U
        LDA     #$AA
        LDB     #$20
        MUL
        ADDB    $2D,U
        ADCA    #$00
        LEAX    $40,U
        LEAX    D,X
        LDY     #Z0400
        LEAY    D,Y
        LDA     #$05
        STA     $34,U
Z064F   LDA     $34,U
        LSRA
        LDA     #$44
        BCC     Z0659
        LDA     #$11
Z0659   TST     $02,U
        BNE     Z0662
        TST     $03,U
        BEQ     Z0662
        ASLA
Z0662   STA     $1A,U
        LDB     $2C,U
        PSHS    Y,X
Z066A   LDA     ,X+
        ORA     $1A,U
        STA     ,Y+
        DECB
        BNE     Z066A
        PULS    Y,X
        LEAX    $20,X
        LEAY    $20,Y
        DEC     $34,U
        BNE     Z064F
        RTS
Z0682   LDA     $20,U
        TFR     A,B
        LSRB
        LSRB
        STB     $2E,U
        ANDA    #$03
        STA     $2F,U
        TST     $29,U
        LBEQ    Z0743
        LDA     $2B,U
        STA     $32,U
        LDA     #$0B
        STA     $33,U
        LDA     $26,U
        CMPA    $2A,U
        BLS     Z06C3
        LDB     $2A,U
        STB     $30,U
        ADDB    #$50
        PSHS    B
        CMPA    ,S+
        BCS     Z06BB
        TFR     B,A
Z06BB   STA     $31,U
        LBSR    Z07F6
        BRA     Z06DD
Z06C3   BEQ     Z06DD
        ADDA    #$50
        CMPA    $2A,U
        BCC     Z06CF
        LDA     $2A,U
Z06CF   STA     $30,U
        LDA     $2A,U
        ADDA    #$50
        STA     $31,U
        LBSR    Z07F6
Z06DD   LDA     $2A,U
M06E0   CMPA    $26,U
        BCC     Z06E8
        LDA     $26,U
Z06E8   STA     $30,U
        LDA     $2A,U
        ADDA    #$50
        LDB     $26,U
        ADDB    #$50
        PSHS    B
        CMPA    ,S+
        BLS     Z06FD
        TFR     B,A
Z06FD   STA     $31,U
        CMPA    $30,U
        BLS     Z0743
        LDA     $2E,U
        CMPA    $2B,U
        BLS     Z0724
        SUBA    $2B,U
        CMPA    #$0B
        BLS     Z0716
        LDA     #$0B
Z0716   STA     $33,U
        LDA     $2B,U
        STA     $32,U
        LBSR    Z07F6
        BRA     Z0743
Z0724   BEQ     Z0743
        ADDA    #$0B
        CMPA    $2B,U
        BCC     Z0730
        LDA     $2B,U
Z0730   STA     $32,U
        LDB     $2B,U
        ADDB    #$0B
        SUBB    $32,U
        BLS     Z0743
        STB     $33,U
        LBSR    Z07F6
Z0743   LDA     $27,U
        LEAX    $0A,U
        LDA     A,X
        STA     M84A0
        STA     MFFA1
        LDA     $2F,U
        ASLA
        LEAX    M09DF,PCR
        LDD     A,X
        ADDD    #M2000
        TFR     D,X
        LDA     $26,U
        LDB     #$20
        MUL
        ADDB    $2E,U
        ADCA    #$00
        PSHS    U
        LDY     #Z0400
        LEAY    D,Y
        LEAU    $40,U
        LEAU    D,U
        LDA     #$50
        PSHS    A
Z077B   LDA     $00,U
        ANDA    ,X+
        ORA     ,X+
        STA     $00,Y
        LDA     $01,U
        ANDA    ,X+
        ORA     ,X+
        STA     $01,Y
        LDA     $02,U
        ANDA    ,X+
        ORA     ,X+
        STA     $02,Y
        LDA     $03,U
        ANDA    ,X+
        ORA     ,X+
        STA     $03,Y
        LDA     $04,U
        ANDA    ,X+
        ORA     ,X+
        STA     $04,Y
        LDA     $05,U
        ANDA    ,X+
        ORA     ,X+
        STA     $05,Y
        LDA     $06,U
        ANDA    ,X+
        ORA     ,X+
        STA     $06,Y
        LDA     $07,U
        ANDA    ,X+
        ORA     ,X+
        STA     $07,Y
        LDA     $08,U
        ANDA    ,X+
        ORA     ,X+
        STA     $08,Y
        LDA     $09,U
        ANDA    ,X+
        ORA     ,X+
        STA     $09,Y
        LDA     $0A,U
        ANDA    ,X+
        ORA     ,X+
        STA     $0A,Y
        LEAU    $20,U
        LEAY    $20,Y
        DEC     ,S
        BNE     Z077B
        LEAS    $01,S
        PULS    U
        LBSR    Z0267
        LDA     $26,U
        STA     $2A,U
        LDA     $2E,U
        STA     $2B,U
        LDA     #$01
        STA     $29,U
        RTS
Z07F6   LDA     $31,U
        SUBA    $30,U
        BLS     Z0839
        STA     $34,U
        LDA     $33,U
        BEQ     Z0839
        LDA     #$20
        SUBA    $33,U
        STA     $1B,U
        LDA     $30,U
        LDB     #$20
        MUL
        ADDB    $32,U
        ADCA    #$00
        LEAX    $40,U
        LEAX    D,X
        LDY     #Z0400
        LEAY    D,Y
Z0824   LDB     $33,U
Z0827   LDA     ,X+
        STA     ,Y+
        DECB
        BNE     Z0827
        LDB     $1B,U
        ABX
        LEAY    B,Y
        DEC     $34,U
        BNE     Z0824
Z0839   RTS
Z083A   TST     $04,U
        BEQ     Z08B7
        TST     $06,U
        BNE     Z08B7
        PSHS    U
        LDA     $05,U
        BITA    #$10
        BEQ     Z085A
        LDD     #M001C
        JSR     IOCall
        FCB     $C9,$CC,$03
        BGE     $0812
        ORA     $00B8
        FCB     $C9
        BRA     Z0868
Z085A   LDD     #M0021
        JSR     IOCall
        FCB     $C9,$CC,$01,$00,$BD,$9A,$B8,$C9
Z0868   PULS    U
        LDA     #$02
        BRA     Z08D9
Z086E   TST     $04,U
        BEQ     Z08B7
        TST     $06,U
        BNE     Z08B7
        PSHS    U
        LDA     $05,U
        BITA    #$10
        BEQ     Z08C7
        LDD     #M0010
        JSR     IOCall
        FCB     $C9,$CC,$03,$10,$BD,$9A,$B8,$C9,$CC,$00,$03,$BD,$9A
        EORA    $D225
        BLS     $0862
        NEG     M000D
        JSR     IOCall
        FCB     $C9,$CC,$03,$00,$BD,$9A,$B8,$C9,$CC,$00,$02,$BD,$9A
        EORA    $D225
        INC     $00BD
        ORA     $00B8
        FCB     $CC
        PULS    U
        LDD     M0040
        STD     $16,U
Z08B7   RTS
Z08B8   JSR     IOCall
        FCB     $CC
        PULS    U
        LDD     M0040
        STD     $16,U
        LDB     #$02
        BRA     Z08FD
Z08C7   LDD     #M0010
        JSR     IOCall
        FCB     $C9,$CC,$01,$17,$BD,$9A,$B8,$C9
        PULS    U
        LDA     #$05
Z08D9   LDB     $05,U
        BITB    #$04
        BEQ     Z08E3
        STA     $1C,U
        RTS
Z08E3   TFR     A,B
        CLRA
        PSHS    U
        JSR     IOCall
        FCB     $D2
        PSHS    CC
        JSR     IOCall
        FCB     $CC
        PULS    U,CC
        LDD     M0040
        STD     $16,U
        BCC     Z08B7
        LDB     #$02
Z08FD   CLRA
        ADDD    $16,U
        STD     $18,U
Z0904   LDD     M0040
        SUBD    $18,U
        BMI     Z0904
        LDD     M0040
        STD     $16,U
        RTS
Z0911   PSHS    Y,X,D
Z0913   PSHS    U
        JSR     Z9806
        PULS    U
        BEQ     Z096C
        CMPA    #$61
        BCS     Z0926
        CMPA    #$7A
        BHI     Z0926
        SUBA    #$20
Z0926   LEAX    >M096E,PCR
Z092A   LDB     ,X+
        BEQ     Z0913
        CMPA    ,X+
        BNE     Z092A
        DECB
        BEQ     Z0954
        DECB
        BEQ     Z0958
        DECB
        BEQ     Z0963
        LDA     $06,U
        EORA    #$01
        STA     $06,U
        BEQ     Z094F
        TST     $04,U
        BEQ     Z094F
        PSHS    U
        JSR     IOCall
        FCB     $CC
        PULS    U
Z094F   LBSR    Z05C7
        BRA     Z0913
Z0954   INC     $07,U
        BRA     Z096C
Z0958   LDA     $02,U
        EORA    #$01
        STA     $02,U
        INC     $1D,U
        BRA     Z096C
Z0963   LDA     $03,U
        EORA    #$01
        STA     $03,U
        INC     $1E,U
Z096C   PULS    PC,Y,X,D
M096E   FCB     $01
        FCB     $51
        FCB     $01
        LBRA    Z0A8F
        FCB     $02
        RORB
        COM     M0050
        LSR     M004D
        NEG     M00CC
        NEG     M0000
Z097E   STD     ,X++
        PSHS    Y
        CMPX    ,S++
        BCS     Z097E
        RTS
Z0987   PSHS    Y,X,D
        LDA     #$20
        LDB     ,S
        MUL
        ADDB    $01,S
        ADCA    #$00
        ADDD    #Z0400
        ADDD    $36,U
        TFR     D,Y
Z099A   LDA     ,X+
        BEQ     Z09A4
        BSR     Z09A6
        LEAY    $01,Y
        BRA     Z099A
Z09A4   PULS    PC,Y,X,D
Z09A6   PSHS    Y,X,D
        CMPA    #$61
        BCS     Z09B2
        CMPA    #$7A
        BHI     Z09B2
        SUBA    #$20
Z09B2   CMPA    #$20
        BCS     Z09BA
        CMPA    #$5A
        BLS     Z09BC
Z09BA   LDA     #$20
Z09BC   SUBA    #$20
        LDB     #$05
        MUL
        LEAX    M0B17,PCR
        LEAX    D,X
        LDB     #$05
Z09C9   LDA     ,X+
        STA     ,Y
        LEAY    $20,Y
        DECB
        BNE     Z09C9
        CLR     ,Y
        PULS    PC,Y,X,D
M09D7   FCB     $00,$00,$03
        FCC     "p"
        FCB     $06,$E0,$0A
        FCC     "P"
M09DF   FCB     $00,$00,$06,$E0,$0D,$C0,$14,$A0
M09E7   FCB     $00,$00,$00,$02,$00,$04,$00,$0F,$00,$03,$04,$94,$03
        FCB     $04,$00,$0B,$03,$03,$09,$02,$FF
M09FC   FCB     $14,$02,$1C,$26,$02,$1C
        FCC     "8"
        FCB     $02,$1C
        FCC     "J"
        FCB     $02,$1C
        FCC     "\"
        FCB     $02,$1C
        FCC     "n"
        FCB     $02,$1C,$80,$02,$1C,$92,$02,$1C,$98,$02,$1C,$9F,$01
        FCB     $1E,$A7,$01,$1E,$B0,$00
        FCC     " "
        FCB     $00
M0A21   FCB     $11,$B0
        FCC     ")"
        FCB     $C2
        FCC     "A"
        FCB     $D4
        FCC     "Y"
        FCB     $E6
        FCC     "q"
        FCB     $F8,$89,$08,$A1,$1A,$B9
        FCC     ","
        FCB     $D1
        FCC     ">"
        FCB     $E9
        FCC     "P"
        FCB     $00
M0A36   FCC     "@"
        FCB     $00,$10,$00,$04,$00,$01,$00
M0A3E   FCB     $80
        FCC     "@ "
        FCB     $10,$08,$04,$02,$01
M0A46   FCC     "Boing NTSC"
        FCB     $00
M0A51   FCC     "Boing PAL"
        FCB     $00
M0A5B   FCC     "BOING XL"
        FCB     $00
M0A64   FCC     "NTSC"
        FCB     $00
M0A69   FCC     "PAL "
        FCB     $00
M0A6E   FCC     "MOOH"
        FCB     $00
M0A73   FCC     "CC3 "
        FCB     $00
M0A78   FCC     "SFX "
        FCB     $00
M0A7D   FCC     "MUTE"
        FCB     $00
M0A82   FCC     "V:VID P:PHS M"
Z0A8F   FCC     ":SFX Q:QUIT"
        FCB     $00
M0A9B   FCC     "LOADING 80X80..."
        FCB     $00
M0AAC   FCC     "BOING XL 80X80"
        FCB     $00
M0ABB   FCC     "NEEDS >64K EXTENDED RAM"
        FCB     $00
M0AD3   FCC     "(MOOH OR COLOR COMPUTER 3)"
        FCB     $00
M0AEE   FCC     "MISSING BOING DATA"
        FCB     $00
M0B01   FCC     "PRESS KEY FOR DESKTOP"
        FCB     $00
M0B17   FCB     $00,$00,$00,$00,$00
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
        FCB     $F8,$AB,$8A
        FCC     "d"

        END
