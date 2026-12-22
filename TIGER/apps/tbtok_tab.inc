; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; tbtok_tab.inc - made by tools/mktbtok.py: do not edit
;
T_PRINT           equ     $80
T_INPUT           equ     $81
T_LET             equ     $82
T_IF              equ     $83
T_THEN            equ     $84
T_ELSE            equ     $85
T_ELSEIF          equ     $86
T_END             equ     $87
T_FOR             equ     $88
T_TO              equ     $89
T_STEP            equ     $8A
T_NEXT            equ     $8B
T_WHILE           equ     $8C
T_WEND            equ     $8D
T_DO              equ     $8E
T_LOOP            equ     $8F
T_UNTIL           equ     $90
T_EXIT            equ     $91
T_GOTO            equ     $92
T_GOSUB           equ     $93
T_RETURN          equ     $94
T_DIM             equ     $95
T_REDIM           equ     $96
T_REM             equ     $97
T_DATA            equ     $98
T_READ            equ     $99
T_RESTORE         equ     $9A
T_SUB             equ     $9B
T_FUNCTION        equ     $9C
T_CALL            equ     $9D
T_SHARED          equ     $9E
T_STATIC          equ     $9F
T_CONST           equ     $A0
T_SELECT          equ     $A1
T_CASE            equ     $A2
T_IS              equ     $A3
T_ON              equ     $A4
T_STOP            equ     $A5
T_CLS             equ     $A6
T_LOCATE          equ     $A7
T_RANDOMIZE       equ     $A8
T_SWAP            equ     $A9
T_AS              equ     $AA
T_INTEGER         equ     $AB
T_SINGLE          equ     $AC
T_STRING          equ     $AD
T_OPEN            equ     $AE
T_CLOSE           equ     $AF
T_LINE            equ     $B0
T_GET             equ     $B1
T_PUT             equ     $B2
T_AND             equ     $B3
T_OR              equ     $B4
T_NOT             equ     $B5
T_XOR             equ     $B6
T_MOD             equ     $B7
T_EQV             equ     $B8
T_IMP             equ     $B9
T_ABS             equ     $BA
T_ATN             equ     $BB
T_COS             equ     $BC
T_EXP             equ     $BD
T_FIX             equ     $BE
T_INT             equ     $BF
T_LOG             equ     $C0
T_RND             equ     $C1
T_SGN             equ     $C2
T_SIN             equ     $C3
T_SQR             equ     $C4
T_TAN             equ     $C5
T_VAL             equ     $C6
T_LEN             equ     $C7
T_ASC             equ     $C8
T_CHRS            equ     $C9
T_STRS            equ     $CA
T_LEFTS           equ     $CB
T_RIGHTS          equ     $CC
T_MIDS            equ     $CD
T_INSTR           equ     $CE
T_SPACES          equ     $CF
T_STRINGS         equ     $D0
T_UCASES          equ     $D1
T_LCASES          equ     $D2
T_TAB             equ     $D3
T_SPC             equ     $D4
T_TIMER           equ     $D5
T_INKEYS          equ     $D6
T_REPEAT          equ     $D7
T_LAST          equ     $D7
; the keywords in token order, each one's last character + $80
tk_kw
                fcb     $50,$52,$49,$4E,$D4   ; PRINT
                fcb     $49,$4E,$50,$55,$D4   ; INPUT
                fcb     $4C,$45,$D4   ; LET
                fcb     $49,$C6   ; IF
                fcb     $54,$48,$45,$CE   ; THEN
                fcb     $45,$4C,$53,$C5   ; ELSE
                fcb     $45,$4C,$53,$45,$49,$C6   ; ELSEIF
                fcb     $45,$4E,$C4   ; END
                fcb     $46,$4F,$D2   ; FOR
                fcb     $54,$CF   ; TO
                fcb     $53,$54,$45,$D0   ; STEP
                fcb     $4E,$45,$58,$D4   ; NEXT
                fcb     $57,$48,$49,$4C,$C5   ; WHILE
                fcb     $57,$45,$4E,$C4   ; WEND
                fcb     $44,$CF   ; DO
                fcb     $4C,$4F,$4F,$D0   ; LOOP
                fcb     $55,$4E,$54,$49,$CC   ; UNTIL
                fcb     $45,$58,$49,$D4   ; EXIT
                fcb     $47,$4F,$54,$CF   ; GOTO
                fcb     $47,$4F,$53,$55,$C2   ; GOSUB
                fcb     $52,$45,$54,$55,$52,$CE   ; RETURN
                fcb     $44,$49,$CD   ; DIM
                fcb     $52,$45,$44,$49,$CD   ; REDIM
                fcb     $52,$45,$CD   ; REM
                fcb     $44,$41,$54,$C1   ; DATA
                fcb     $52,$45,$41,$C4   ; READ
                fcb     $52,$45,$53,$54,$4F,$52,$C5   ; RESTORE
                fcb     $53,$55,$C2   ; SUB
                fcb     $46,$55,$4E,$43,$54,$49,$4F,$CE   ; FUNCTION
                fcb     $43,$41,$4C,$CC   ; CALL
                fcb     $53,$48,$41,$52,$45,$C4   ; SHARED
                fcb     $53,$54,$41,$54,$49,$C3   ; STATIC
                fcb     $43,$4F,$4E,$53,$D4   ; CONST
                fcb     $53,$45,$4C,$45,$43,$D4   ; SELECT
                fcb     $43,$41,$53,$C5   ; CASE
                fcb     $49,$D3   ; IS
                fcb     $4F,$CE   ; ON
                fcb     $53,$54,$4F,$D0   ; STOP
                fcb     $43,$4C,$D3   ; CLS
                fcb     $4C,$4F,$43,$41,$54,$C5   ; LOCATE
                fcb     $52,$41,$4E,$44,$4F,$4D,$49,$5A,$C5   ; RANDOMIZE
                fcb     $53,$57,$41,$D0   ; SWAP
                fcb     $41,$D3   ; AS
                fcb     $49,$4E,$54,$45,$47,$45,$D2   ; INTEGER
                fcb     $53,$49,$4E,$47,$4C,$C5   ; SINGLE
                fcb     $53,$54,$52,$49,$4E,$C7   ; STRING
                fcb     $4F,$50,$45,$CE   ; OPEN
                fcb     $43,$4C,$4F,$53,$C5   ; CLOSE
                fcb     $4C,$49,$4E,$C5   ; LINE
                fcb     $47,$45,$D4   ; GET
                fcb     $50,$55,$D4   ; PUT
                fcb     $41,$4E,$C4   ; AND
                fcb     $4F,$D2   ; OR
                fcb     $4E,$4F,$D4   ; NOT
                fcb     $58,$4F,$D2   ; XOR
                fcb     $4D,$4F,$C4   ; MOD
                fcb     $45,$51,$D6   ; EQV
                fcb     $49,$4D,$D0   ; IMP
                fcb     $41,$42,$D3   ; ABS
                fcb     $41,$54,$CE   ; ATN
                fcb     $43,$4F,$D3   ; COS
                fcb     $45,$58,$D0   ; EXP
                fcb     $46,$49,$D8   ; FIX
                fcb     $49,$4E,$D4   ; INT
                fcb     $4C,$4F,$C7   ; LOG
                fcb     $52,$4E,$C4   ; RND
                fcb     $53,$47,$CE   ; SGN
                fcb     $53,$49,$CE   ; SIN
                fcb     $53,$51,$D2   ; SQR
                fcb     $54,$41,$CE   ; TAN
                fcb     $56,$41,$CC   ; VAL
                fcb     $4C,$45,$CE   ; LEN
                fcb     $41,$53,$C3   ; ASC
                fcb     $43,$48,$52,$A4   ; CHR$
                fcb     $53,$54,$52,$A4   ; STR$
                fcb     $4C,$45,$46,$54,$A4   ; LEFT$
                fcb     $52,$49,$47,$48,$54,$A4   ; RIGHT$
                fcb     $4D,$49,$44,$A4   ; MID$
                fcb     $49,$4E,$53,$54,$D2   ; INSTR
                fcb     $53,$50,$41,$43,$45,$A4   ; SPACE$
                fcb     $53,$54,$52,$49,$4E,$47,$A4   ; STRING$
                fcb     $55,$43,$41,$53,$45,$A4   ; UCASE$
                fcb     $4C,$43,$41,$53,$45,$A4   ; LCASE$
                fcb     $54,$41,$C2   ; TAB
                fcb     $53,$50,$C3   ; SPC
                fcb     $54,$49,$4D,$45,$D2   ; TIMER
                fcb     $49,$4E,$4B,$45,$59,$A4   ; INKEY$
                fcb     $52,$45,$50,$45,$41,$D4   ; REPEAT
                fcb     0
; a bit for each token from $80: 1 for a function or a value
tk_fn
                fcb     $00,$00,$00,$00,$00,$00,$00,$3F,$FF,$FF,$FE,$00,$00,$00,$00,$00
; and one for an operator word (AND, MOD...)
tk_op
                fcb     $00,$00,$00,$00,$00,$00,$1F,$C0,$00,$00,$00,$00,$00,$00,$00,$00
