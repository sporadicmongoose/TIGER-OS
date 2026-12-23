; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; mathlib.asm - TIGER's Math Library (2026-12-22): the 6809's engine, which
; can do every call; include/mathlib.inc has the calls. Assembled with H6309
; it is the 6309's: its own multiply and divide (tbf6309.asm), the same
; answers. The arithmetic is
; TigerBASIC's (tbfloat.asm, tbmath.asm), which works in a0-a9: they are
; the program's, so they are kept here around every call.
; Called through the Kernal's MACall as the I/O Library is through IOCall
; (tkIx = the call's number, every register as the caller left it). It has
; no state of its own, and runs anywhere (PCR).
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "mathlib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     ma_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Math Library"
ma_exports      fdb     ma_main

; the frame while a call runs: a0-a9, then the caller's registers
MF_D            equ     20
MF_X            equ     22
MF_Y            equ     24
MF_U            equ     26

; the kinds of call in ma_tab: what is fetched and stored around it
MK_NO           equ     0               ; not there yet
MK_1            equ     1               ; X's = f(X's)
MK_2            equ     2               ; X's = f(X's, Y's)
MK_OWN          equ     $80             ; its own way: jumped to, U = nothing

; ma_ent: a call's three bytes (its number is its place in the table)
ma_ent          macro
                fcb     \1
                fdb     \2-ma_tab
                endm

; ma_rest: a0-a9 and the caller's registers back
ma_rest         macro
                puls    d,x
                std     <$30
                stx     <$32
                puls    d,x,y,u
                std     <$28
                stx     <$2A
                sty     <$2C
                stu     <$2E
                puls    d,x,y,u
                std     <$20
                stx     <$22
                sty     <$24
                stu     <$26
                puls    d,x,y,u
                endm

ma_main         pshs    d,x,y,u
                ldd     <$20            ; a0-a9 kept
                ldx     <$22
                ldy     <$24
                ldu     <$26
                pshs    d,x,y,u
                ldd     <$28
                ldx     <$2A
                ldy     <$2C
                ldu     <$2E
                pshs    d,x,y,u
                ldd     <$30
                ldx     <$32
                pshs    d,x
                ldb     tkIx
                cmpb    #MA_WHO
                bhi     ma_none
                leax    ma_tab,pcr
                abx
                tfr     x,u
                lda     ,u
                beq     ma_none
                bmi     ma_own
                ldx     MF_X,s
                lbsr    fp_lda
                lda     ,u
                deca
                beq     ma_go
                ldx     MF_Y,s
                lbsr    fp_ldb
ma_go           ldd     1,u
                leax    ma_tab,pcr
                jsr     d,x
                bcs     ma_err
ma_put          ldx     MF_X,s          ; the answer over X's number
                lbsr    fp_sta
ma_ok           ma_rest
                andcc   #$FE
                rts
ma_own          ldd     1,u
                leax    ma_tab,pcr
                jmp     d,x

ma_none         ldx     #NOT_AVAILABLE
                bra     ma_fail
ma_err          leax    ma_codes-1,pcr  ; A = tbfloat's FE_ error
                ldb     a,x
                clra
                tfr     d,x
ma_fail         stx     MF_X,s
                ma_rest
                orcc    #1
                rts
ma_codes        fcb     MATH_OVF,MATH_DIV0,MATH_TEXT,INV_PARAM

; every call, three bytes each: its kind and where it is
ma_tab          equ     *
                ma_ent  MK_NO,ma_tab    ; 0 MA_UMUL
                ma_ent  MK_NO,ma_tab    ; 3 MA_SMUL
                ma_ent  MK_NO,ma_tab    ; 6 MA_UDIV
                ma_ent  MK_NO,ma_tab    ; 9 MA_SDIV
                ma_ent  MK_NO,ma_tab    ; 12 MA_USQRT
                ma_ent  MK_NO,ma_tab    ; 15 MA_SINCOS
                ma_ent  MK_NO,ma_tab    ; 18 MA_ANGLE
                ma_ent  MK_NO,ma_tab    ; 21 MA_DIST
                ma_ent  MK_NO,ma_tab    ; 24 MA_SCALE
                ma_ent  MK_NO,ma_tab    ; 27 (free)
                ma_ent  MK_2,fp_add     ; 30 MA_ADD
                ma_ent  MK_2,fp_sub     ; 33 MA_SUB
                ma_ent  MK_2,fp_mul     ; 36 MA_MUL
                ma_ent  MK_2,fp_div     ; 39 MA_DIV
                ma_ent  MK_OWN,mo_cmp   ; 42 MA_CMP
                ma_ent  MK_1,fp_int     ; 45 MA_INT
                ma_ent  MK_1,fp_sqr     ; 48 MA_SQR
                ma_ent  MK_1,fp_log     ; 51 MA_LOG
                ma_ent  MK_1,fp_exp     ; 54 MA_EXP
                ma_ent  MK_1,fp_sin     ; 57 MA_SIN
                ma_ent  MK_1,fp_cos     ; 60 MA_COS
                ma_ent  MK_1,fp_tan     ; 63 MA_TAN
                ma_ent  MK_1,fp_atn     ; 66 MA_ATN
                ma_ent  MK_2,fp_pwr     ; 69 MA_POW
                ma_ent  MK_OWN,mo_fromw ; 72 MA_FROMW
                ma_ent  MK_OWN,mo_tow   ; 75 MA_TOW
                ma_ent  MK_OWN,mo_from  ; 78 MA_FROMTXT
                ma_ent  MK_OWN,mo_to    ; 81 MA_TOTXT
                ma_ent  MK_OWN,mo_poly  ; 84 MA_POLY
                ma_ent  MK_NO,ma_tab    ; 87 MA_SUM
                ma_ent  MK_NO,ma_tab    ; 90 MA_DOT
                ma_ent  MK_NO,ma_tab    ; 93 MA_TURN
                ma_ent  MK_OWN,mo_who   ; 96 MA_WHO

;---------------------------------------------------------------------- the calls with their own way
; MA_CMP: A = $FF, 0 or 1 (the caller can branch on it: Z and N are A's)
mo_cmp          ldx     MF_X,s
                lbsr    fp_lda
                ldx     MF_Y,s
                lbsr    fp_ldb
                lbsr    fp_cmp
                sta     MF_D,s
                ma_rest
                tsta
                andcc   #$FE
                rts

; MA_FROMW: D -> the number at X
mo_fromw        ldd     MF_D,s
                lbsr    fp_fint
                lbra    ma_put

; MA_TOW: the number at X -> D, toward 0
mo_tow          ldx     MF_X,s
                lbsr    fp_lda
                lbsr    fp_toint
                lbcs    ma_err
                std     MF_D,s
                lbra    ma_ok

; MA_FROMTXT: the text at Y -> the number at X; Y past it
mo_from         ldy     MF_Y,s
                lbsr    fp_val
                lbcs    ma_err
                sty     MF_Y,s
                lbra    ma_put

; MA_TOTXT: the number at X -> the text at Y, 0-ended
mo_to           ldx     MF_X,s
                lbsr    fp_lda
                ldy     MF_Y,s
                lbsr    fp_str
                lbra    ma_ok

; MA_POLY: X's = the polynomial at Y of it (a count, the numbers)
mo_poly         ldx     MF_Y,s
                tst     ,x
                bne     mpy_1
                lda     #FE_ILL         ; (no numbers at all)
                lbra    ma_err
mpy_1           ldx     MF_X,s
                lbsr    fp_lda
                ldx     MF_Y,s
                lbsr    fp_poly
                lbcs    ma_err
                lbra    ma_put

; MA_WHO: A = the MAE_ bits; X (not 0) = 16 bytes, for the engine's name
mo_who          lda     #MA_ENG
                sta     MF_D,s
                ldx     MF_X,s
                beq     mwh_x
                leay    ma_name,pcr
mwh_l           lda     ,y+
                sta     ,x+
                bne     mwh_l
mwh_x           lbra    ma_ok
                ifdef   H6309
ma_name         fcn     "6309"
MA_ENG          equ     MAE_6309
                else
ma_name         fcn     "6809"
MA_ENG          equ     0
                endc

                include "tbfloat.asm"
                include "tbmath.asm"

                fcb     0,0,0           ; the CRC (tools/mkmod.py)
mod_end         equ     *
