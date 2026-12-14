; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; tbmath_tab.inc - made by tools/mktbmath.py: do not edit

; LOG: 2 atanh(z)/z in z^2: degree 4, largest relative error 8.27e-12
ft_log          fcb     5
                fcb     $7E,$71,$D4,$DE,$4F  ; 0.236163590977
                fcb     $7F,$12,$19,$76,$4C  ; 0.285350510385
                fcb     $7F,$4C,$CD,$4D,$E0  ; 0.400003846735
                fcb     $80,$2A,$AA,$AA,$6E  ; 0.666666652542
                fcb     $82,$00,$00,$00,$00  ; 2.0

; EXP: e^r: degree 8, largest relative error 9.35e-12
ft_exp          fcb     9
                fcb     $71,$50,$AD,$27,$CC  ; 2.48761640194e-5
                fcb     $74,$50,$D5,$3F,$8A  ; 0.000199158669261
                fcb     $77,$36,$0B,$26,$FA  ; 0.0013888821677
                fcb     $7A,$08,$88,$40,$57  ; 0.00833326609791
                fcb     $7C,$2A,$AA,$AA,$BA  ; 0.0416666668898
                fcb     $7E,$2A,$AA,$AA,$D1  ; 0.166666668898
                fcb     $80,$00,$00,$00,$00  ; 0.5
                fcb     $81,$00,$00,$00,$00  ; 1.0
                fcb     $81,$00,$00,$00,$00  ; 1.0

; SIN: sin(r)/r in r^2, |r| <= pi/4: degree 4, largest relative error 1.24e-11
ft_sn           fcb     5
                fcb     $6E,$36,$5B,$A4,$B5  ; 2.71734568447e-6
                fcb     $74,$D0,$07,$73,$F3  ; -0.000198392022128
                fcb     $7A,$08,$88,$83,$A6  ; 0.00833332878392
                fcb     $7E,$AA,$AA,$AA,$A5  ; -0.166666666337
                fcb     $81,$00,$00,$00,$00  ; 1.0

; COS: cos(r) in r^2, |r| <= pi/4: degree 5, largest relative error 7.48e-12
ft_cs           fcb     6
                fcb     $6B,$91,$E2,$E0,$AA  ; -2.71734298396e-7
                fcb     $71,$50,$07,$4B,$43  ; 2.47989287558e-5
                fcb     $77,$B6,$0B,$59,$6A  ; -0.0013888880394
                fcb     $7C,$2A,$AA,$AA,$A2  ; 0.0416666665406
                fcb     $80,$80,$00,$00,$00  ; -0.5
                fcb     $81,$00,$00,$00,$00  ; 1.0

; ATN: atan(x)/x in x^2: degree 5, largest relative error 8.4e-12
ft_atn          fcb     6
                fcb     $7D,$9B,$DC,$0B,$7B  ; -0.0761032959854
                fcb     $7D,$61,$32,$4F,$08  ; 0.10995923751
                fcb     $7E,$92,$3E,$19,$0A  ; -0.142815009342
                fcb     $7E,$4C,$CC,$9D,$A8  ; 0.199999297503
                fcb     $7F,$AA,$AA,$AA,$86  ; -0.333333329065
                fcb     $81,$00,$00,$00,$00  ; 1.0

; SQR's first guess: degree 1, largest relative error 0.0574
ft_sqr          fcb     2
                fcb     $80,$25,$DF,$86,$CA  ; 0.647941994015
                fcb     $7F,$3B,$C1,$72,$C8  ; 0.366710268892

fc_ln2          fcb     $80,$31,$72,$17,$F8  ; ln 2
fc_ln2h         fcb     $80,$31,$72,$17,$00  ; ln 2, its first 24 bits
fc_ln2l         fcb     $68,$77,$D1,$CF,$7A  ; ln 2 less that
fc_iln2         fcb     $81,$38,$AA,$3B,$29  ; 1 / ln 2
fc_sqh          fcb     $80,$35,$04,$F3,$34  ; sqrt(1/2)
fc_2pi          fcb     $80,$22,$F9,$83,$6E  ; 2 / pi
fc_p2h          fcb     $81,$49,$0F,$00,$00  ; pi / 2, its first 16 bits
fc_p2l          fcb     $71,$5A,$A2,$21,$69  ; pi / 2 less that
fc_pi2          fcb     $81,$49,$0F,$DA,$A2  ; pi / 2
fc_pi6          fcb     $80,$06,$0A,$91,$C1  ; pi / 6
fc_rt3          fcb     $81,$5D,$B3,$D7,$43  ; sqrt 3
fc_t12          fcb     $7F,$09,$30,$A2,$F5  ; tan(pi / 12)
fc_one          fcb     $81,$00,$00,$00,$00  ; 1
fc_qtr          fcb     $7F,$00,$00,$00,$00  ; 1/4
fc_exmax        fcb     $87,$30,$0F,$33,$C7  ; EXP's largest argument
fc_exmin        fcb     $87,$B2,$D4,$FC,$25  ; EXP below this: 0
