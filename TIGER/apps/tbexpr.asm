; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tbexpr.asm - TigerBASIC's expressions (2026-11-22; docs/tigerbasic-
; design.md, stage 4): a stored line's tokens (tbtok.asm) worked out to a
; number or a string. Included after tbfloat, tbmath, tbvar and tbtok.
;
; Precedence, lowest first (QuickBASIC's): IMP, EQV, XOR, OR, AND, NOT,
; the comparisons (= <> < > <= >=), + -, MOD, \, * /, a sign, ^. True is
; -1, false 0. AND, OR, XOR, EQV, IMP, NOT, MOD and \ work on whole numbers
; (-32768..32767, rounded to the nearest).
;
; The value: RT_VT 0 a number (in FA), $80 a string (RT_VS its
; descriptor: a variable's, or a temporary one). A string result goes into
; a temporary descriptor (RT_TMPLO..RT_TMPHI, taken in turn from RT_TSP);
; ev_tfree empties them all, after each statement.
;
;   ev_eval  Y = the tokens: the expression worked out; Y left on the
;            first token after it. C = 1 on an error, A its code (Y then
;            somewhere in the expression). Keeps U.
;   ev_e     the same inside a statement, B = the lowest precedence to
;            take: an error unwinds to the stack saved in RT_ESP
;   ev_tfree the temporaries emptied
;----------------------------------------------------------------------
RT_VARS         equ     66              ; the variables' slots, 5 bytes each
RT_ARRS         equ     68              ; the arrays' slots, 2 bytes each
RT_TSP          equ     70              ; the next temporary descriptor
RT_ESP          equ     72              ; the stack to go back to on an error
RT_VT           equ     74              ; the value's kind: 0 number, $80 string
RT_VS           equ     75              ; a string value's descriptor
RT_RND          equ     77              ; RND's state (4 bytes, never all 0)
RT_HKEY         equ     81              ; INKEY$'s hook: A = a key, 0 none
RT_HTIM         equ     83              ; TIMER's: FA = seconds (hooks keep Y, U)
RT_ESIZE        equ     85

FE_TYPE         equ     9               ; a number where a string must be, or
FE_CPLX         equ     10              ;   the reverse; too many strings at once

; the operators: a code and a precedence
OP_ADD          equ     1
OP_SUB          equ     2
OP_MUL          equ     3
OP_DIV          equ     4
OP_POW          equ     5
OP_IDIV         equ     6
OP_MOD          equ     7
OP_AND          equ     8
OP_OR           equ     9
OP_XOR          equ     10
OP_EQV          equ     11
OP_IMP          equ     12
OP_REL          equ     16              ; + 1 less, 2 equal, 4 greater
PR_NOT          equ     6
PR_REL          equ     7
PR_NEG          equ     12

;---------------------------------------------------------------------- entry
ev_eval         sts     RT_ESP,u        ; (an error comes back to the caller)
                clrb
                lbsr    ev_e
                andcc   #$FE
                rts
ev_err          lds     RT_ESP,u        ; A = the error
                orcc    #1
                rts
ev_syn          lda     #FE_SYN
                bra     ev_err
ev_type         lda     #FE_TYPE
                bra     ev_err
ev_ckc          bcs     ev_err          ; (after a call that may fail)
                rts

; the value must be a number / a string
ev_num          tst     RT_VT,u
                bmi     ev_type
                rts
ev_str          tst     RT_VT,u
                bpl     ev_type
                rts
; A must be the next token: past it
ev_want         cmpa    ,y+
                bne     ev_syn
                rts

;---------------------------------------------------------------------- ev_e
ev_e            pshs    b               ; the lowest precedence taken
                lbsr    ev_un
ee_lp           lbsr    ev_op           ; an operator next?
                bcs     ee_x
                cmpb    ,s
                blo     ee_x
                tfr     x,y             ; taken: past it
                pshs    a,b             ; 0 op, 1 its precedence
                leas    -6,s            ; the left side kept: 0 its kind,
                lda     RT_VT,u         ;   1-5 the number, or 1-2 the
                sta     ,s              ;   string's descriptor
                bmi     ee_ls
                leax    1,s
                lbsr    fp_sta
                bra     ee_rt
ee_ls           ldd     RT_VS,u
                std     1,s
ee_rt           ldb     7,s             ; the right side, tighter
                incb
                lbsr    ev_e
                lda     ,s              ; both of a kind?
                eora    RT_VT,u
                lbmi    ev_type
                tst     RT_VT,u
                bmi     ee_s
                lbsr    fp_tfab         ; numbers: FB the right, FA the left
                leax    1,s
                lbsr    fp_lda
                lda     6,s
                cmpa    #OP_REL
                bhs     ee_rel
                cmpa    #OP_ADD
                bne     ee_1
                lbsr    fp_add
                bra     ee_ok
ee_1            cmpa    #OP_SUB
                bne     ee_2
                lbsr    fp_sub
                bra     ee_ok
ee_2            cmpa    #OP_MUL
                bne     ee_3
                lbsr    fp_mul
                bra     ee_ok
ee_3            cmpa    #OP_DIV
                bne     ee_4
                lbsr    fp_div
                bra     ee_ok
ee_4            cmpa    #OP_POW
                bne     ee_5
                lbsr    fp_pwr
                bra     ee_ok
ee_5            lbsr    ev_iop          ; the whole-number ones
ee_ok           lbsr    ev_ckc
ee_nx           leas    8,s
                bra     ee_lp
ee_x            leas    1,s
                rts
ee_rel          lbsr    fp_cmp          ; A = $FF, 0, 1
                bra     ee_tf
ee_s            lda     6,s             ; strings: + or a comparison
                cmpa    #OP_ADD
                beq     ee_cat
                cmpa    #OP_REL
                lblo    ev_type
                pshs    y
                ldx     3,s             ; (the left's descriptor)
                ldy     RT_VS,u
                lbsr    st_cmp
                puls    y
                pshs    a
                ldx     2,s
                lbsr    ev_drop
                ldx     RT_VS,u
                lbsr    ev_drop
                puls    a
                clr     RT_VT,u
ee_tf           inca                    ; $FF, 0, 1 -> 1, 2, 4
                ldb     #1
eet_1           tsta
                beq     eet_2
                aslb
                deca
                bra     eet_1
eet_2           tfr     b,a
                anda    6,s             ; the comparison's bits
                beq     eet_f
                ldd     #-1
                bra     eet_v
eet_f           ldd     #0
eet_v           lbsr    fp_fint
                bra     ee_nx
ee_cat          lbsr    ev_tmp          ; a + b, into a new temporary
                pshs    x,y
                ldy     5,s             ; (the left's descriptor)
                ldd     RT_VS,u
                lbsr    st_cat
                lbsr    ev_ckc
                ldx     5,s
                lbsr    ev_drop
                ldx     RT_VS,u
                lbsr    ev_drop
                puls    x,y
                lbsr    ev_sv
                lbra    ee_nx

; the whole-number operators: A the operator, FA the left, FB the right
ev_iop          pshs    a               ; (the caller's left side at 4,s)
                lbsr    fp_swap
                lbsr    ev_cint         ; the right first (ev_cint uses FB)
                pshs    d
                leax    6,s
                lbsr    fp_lda          ; the left again
                lbsr    ev_cint
                tfr     d,x
                puls    d               ; D the right, X the left
                pshs    d,x             ; 0 the right, 2 the left
                lda     4,s
                cmpa    #OP_AND
                bne     eio_1
                ldd     2,s
                anda    ,s
                andb    1,s
                bra     eio_v
eio_1           cmpa    #OP_OR
                bne     eio_2
                ldd     2,s
                ora     ,s
                orb     1,s
                bra     eio_v
eio_2           cmpa    #OP_XOR
                bne     eio_3
                ldd     2,s
                eora    ,s
                eorb    1,s
                bra     eio_v
eio_3           cmpa    #OP_EQV
                bne     eio_4
                ldd     2,s
                eora    ,s
                eorb    1,s
                coma
                comb
                bra     eio_v
eio_4           cmpa    #OP_IMP
                bne     eio_5
                ldd     2,s             ; NOT left OR right
                coma
                comb
                ora     ,s
                orb     1,s
                bra     eio_v
eio_5           ldd     ,s              ; \ and MOD: / 0?
                bne     eio_6
                leas    5,s
                lda     #FE_DIV0
                orcc    #1
                rts
eio_6           ldd     2,s
                ldx     ,s
                lbsr    ev_div16        ; D quotient, X remainder
                pshs    a
                lda     5,s
                cmpa    #OP_MOD
                puls    a
                bne     eio_v
                tfr     x,d
eio_v           leas    5,s
                lbsr    fp_fint
                andcc   #$FE
                rts

; FA to a whole number, rounded (half away from 0): D; out of range: error
ev_cint         lda     <FAE
                beq     evc_0
                lbsr    fp_ldb_pc       ; (FB = 0.5 with FA's sign)
                lda     <FAS
                sta     <FBS
                lbsr    fp_add
                lbsr    fp_toint
                bcc     evc_x
                lda     #FE_OVF
                lbra    ev_err
evc_0           ldd     #0
evc_x           rts
evc_h           fcb     $80,$00,$00,$00,$00     ; 0.5
fp_ldb_pc       leax    evc_h,pcr       ; (position-independent: FB = 0.5)
                lbra    fp_ldb

; D / X, signed: D the quotient (toward 0), X the remainder (the sign of D)
ev_div16        pshs    d,x             ; 0 a, 2 b
                clr     ,-s             ; the quotient's sign
                clr     ,-s             ; the remainder's sign
                ldd     2,s
                bpl     edv_1
                com     ,s
                com     1,s
                lbsr    ev_negd
                std     2,s
edv_1           ldd     4,s
                bpl     edv_2
                com     1,s
                lbsr    ev_negd
                std     4,s
edv_2           ldd     #0              ; long division, 16 steps
                pshs    d               ; 0 the remainder
                ldb     #16
                pshs    b               ; 0 the count, 1 rem, 3 r sign, 4 q
edv_l           asl     6,s             ;   sign, 5 a (becomes q), 7 b
                rol     5,s
                rol     2,s
                rol     1,s
                ldd     1,s
                subd    7,s
                blo     edv_n
                std     1,s
                inc     6,s
edv_n           dec     ,s
                bne     edv_l
                ldd     5,s             ; the quotient
                tst     4,s
                beq     edv_q
                lbsr    ev_negd
edv_q           pshs    d
                ldd     3,s             ; the remainder
                tst     5,s
                beq     edv_r
                lbsr    ev_negd
edv_r           tfr     d,x
                puls    d
                leas    9,s
                rts
ev_negd         coma
                comb
                addd    #1
                rts

;---------------------------------------------------------------------- operators
; is the token at Y an operator? C = 0: A its code, B its precedence, X
; past it; C = 1: no
ev_op           tfr     y,x
                lda     ,x+
                cmpa    #'+'
                bne     eop_1
                ldd     #OP_ADD*256+8
                lbra    eop_y
eop_1           cmpa    #'-'
                bne     eop_2
                ldd     #OP_SUB*256+8
                lbra    eop_y
eop_2           cmpa    #'*'
                bne     eop_3
                ldd     #OP_MUL*256+11
                lbra    eop_y
eop_3           cmpa    #'/'
                bne     eop_4
                ldd     #OP_DIV*256+11
                lbra    eop_y
eop_4           cmpa    #'^'
                bne     eop_5
                ldd     #OP_POW*256+13
                lbra    eop_y
eop_5           cmpa    #'\'
                bne     eop_6
                ldd     #OP_IDIV*256+10
                lbra    eop_y
eop_6           cmpa    #T_MOD
                bne     eop_7
                ldd     #OP_MOD*256+9
                lbra    eop_y
eop_7           cmpa    #T_AND
                bne     eop_8
                ldd     #OP_AND*256+5
                lbra    eop_y
eop_8           cmpa    #T_OR
                bne     eop_9
                ldd     #OP_OR*256+4
                lbra    eop_y
eop_9           cmpa    #T_XOR
                bne     eop_10
                ldd     #OP_XOR*256+3
                lbra    eop_y
eop_10          cmpa    #T_EQV
                bne     eop_11
                ldd     #OP_EQV*256+2
                lbra    eop_y
eop_11          cmpa    #T_IMP
                bne     eop_12
                ldd     #OP_IMP*256+1
                lbra    eop_y
eop_12          clrb                    ; a comparison: its bits
                bsr     eop_rb
                beq     eop_n
                pshs    b
eop_rl          lda     ,x              ; a second character?
                bsr     eop_rb2
                beq     eop_rx
                orb     ,s
                cmpb    ,s              ; (the same one twice: not taken)
                beq     eop_rx
                stb     ,s
                leax    1,x
eop_rx          puls    a
                adda    #OP_REL
                ldb     #PR_REL
eop_y           andcc   #$FE
                rts
eop_n           orcc    #1
                rts
eop_rb          lda     -1,x            ; B = the character's bit (Z if none)
eop_rb2         clrb
                cmpa    #'<'
                bne     erb_1
                ldb     #1
erb_1           cmpa    #'='
                bne     erb_2
                ldb     #2
erb_2           cmpa    #'>'
                bne     erb_3
                ldb     #4
erb_3           tstb
                rts

;---------------------------------------------------------------------- operands
ev_un           lda     ,y
                cmpa    #'-'            ; a sign
                bne     eun_1
                leay    1,y
                ldb     #PR_NEG
                lbsr    ev_e
                lbsr    ev_num
                lbra    fp_neg
eun_1           cmpa    #'+'
                bne     eun_2
                leay    1,y
                ldb     #PR_NEG
                lbsr    ev_e
                lbra    ev_num
eun_2           cmpa    #T_NOT
                bne     eun_3
                leay    1,y
                ldb     #PR_REL
                lbsr    ev_e
                lbsr    ev_num
                lbsr    ev_cint
                coma
                comb
                lbra    fp_fint
eun_3           cmpa    #'('
                bne     eun_4
                leay    1,y
                clrb
                lbsr    ev_e
                lda     #')'
                lbra    ev_want
eun_4           clr     RT_VT,u
                cmpa    #TK_INT
                beq     eun_i
                cmpa    #TK_HEX
                bne     eun_5
eun_i           ldd     1,y
                leay    3,y
                lbra    fp_fint
eun_5           cmpa    #TK_FLT
                bne     eun_6
                leax    1,y
                lbsr    fp_lda
                leay    6,y
                rts
eun_6           cmpa    #TK_STR         ; a literal: a temporary pointing
                bne     eun_7           ;   into the line
                lbsr    ev_tmp
                ldb     1,y
                stb     ,x
                leay    2,y
                sty     1,x
                clra
                leay    d,y
                lbra    ev_sv
eun_7           cmpa    #TK_VAR
                lbeq    ev_var
                tsta
                lbmi    ev_fn
                lbra    ev_syn

; X = a descriptor: the value is that string. A temporary on top is
; moved down over the free ones under it (those let go: length 0, address
; $FFFF), so a long join does not use up the temporaries
ev_sv           lda     #$80
                sta     RT_VT,u
                leax    3,x
                cmpx    RT_TSP,u
                pshs    cc
                leax    -3,x
                puls    cc
                bne     esv_x
esv_l           cmpx    RT_TMPLO,u
                bls     esv_t
                ldd     -2,x
                cmpd    #$FFFF
                bne     esv_t
                lda     ,x              ; down one
                sta     -3,x
                ldd     1,x
                std     -2,x
                leax    -3,x
                tst     ,x              ; in the heap: its back-link
                beq     esv_l
                ldd     1,x
                cmpd    RT_STBOT,u
                blo     esv_l
                cmpd    RT_STTOP,u
                bhs     esv_l
                pshs    x
                ldb     ,x
                clra
                addd    1,x
                tfr     d,x
                puls    d
                std     1,x
                tfr     d,x
                bra     esv_l
esv_t           leax    3,x
                stx     RT_TSP,u
                leax    -3,x
esv_x           stx     RT_VS,u
                rts

; a temporary descriptor: X (emptied); error if none is left
ev_tmp          ldx     RT_TSP,u
                cmpx    RT_TMPHI,u
                bhs     etm_f
                clr     ,x
                clr     1,x
                clr     2,x
                leax    3,x
                stx     RT_TSP,u
                leax    -3,x
                rts
etm_f           lda     #FE_CPLX
                lbra    ev_err
; X = a descriptor: if a temporary, its string let go (it has been used)
ev_drop         cmpx    RT_TMPLO,u
                blo     edr_x
                cmpx    RT_TMPHI,u
                bhs     edr_x
                lbsr    st_free
                pshs    d
                ldd     #$FFFF          ; (marked free)
                std     1,x
                puls    d
edr_x           rts
; every temporary emptied
ev_tfree        ldx     RT_TMPLO,u
etf_l           cmpx    RT_TSP,u
                bhs     etf_x
                lbsr    st_free
                leax    3,x
                bra     etf_l
etf_x           ldx     RT_TMPLO,u
                stx     RT_TSP,u
                rts

; a variable, or an array's element
ev_var          bsr     ev_ref
                tsta
                beq     evv_n
                lbmi    ev_sv
                clr     RT_VT,u         ; an integer
                ldd     ,x
                lbra    fp_fint
evv_n           clr     RT_VT,u
                lbra    fp_lda
; the name at Y (its TK_VAR), subscripts and all: X = the value's place, A =
; its type (0 a number, $40 an integer, $80 a string), Y past it
ev_ref          ldd     1,y
                leay    3,y
                pshs    d               ; its token: the type bits, its number
                lda     ,y
                cmpa    #'('
                beq     evv_ar
                puls    d
                pshs    a
                anda    #$3F
                pshs    d               ; the slot: RT_VARS + 5 x its number
                aslb
                rola
                aslb
                rola
                addd    ,s++
                addd    RT_VARS,u
                tfr     d,x
evv_get         puls    a               ; X the value's place, A the type
                anda    #$C0
                rts
evv_ar          leay    1,y             ; the subscripts onto the stack
                clrb
                pshs    b               ; 0 how many, then each, the last
eva_l           clrb                    ;   first, then the name's token
                lbsr    ev_e
                lbsr    ev_num
                lbsr    ev_cint
                tfr     d,x             ; (the subscript; B is the count's)
                puls    b
                pshs    x
                incb
                pshs    b
                cmpb    #8
                lbhi    ev_syn
                lda     ,y+
                cmpa    #','
                beq     eva_l
                cmpa    #')'
                lbne    ev_syn
                pshs    y               ; copied to RT_TKW, the first first
                lda     2,s
                pshs    a               ; 0 a counter, 1 y, 3 how many, 4 ..
                leax    4,s
                ldb     3,s
                decb
                aslb
                abx
                leay    RT_TKW,u
eva_c           ldd     ,x
                std     ,y++
                leax    -2,x
                dec     ,s
                bne     eva_c
                leas    1,s
                puls    y               ; 0 how many, 1 the subscripts, then
                ldb     ,s              ;   the name's token
                aslb
                incb
                lda     b,s             ; its type bits
                pshs    a               ; 0 type bits, 1 how many, 2 ..
                ldb     1,s
                aslb
                addb    #2
                ldd     b,s             ; the name's token
                anda    #$3F
                aslb
                rola
                addd    RT_ARRS,u
                tfr     d,x             ; the array's slot
                lda     ,s
                lsra
                lsra
                lsra
                lsra
                lsra
                lsra
                ldb     1,s
                pshs    y
                leay    RT_TKW,u
                lbsr    ar_elem         ; X = the element
                lbsr    ev_ckc
                puls    y
                puls    a               ; the type bits
                puls    b               ; how many
                aslb
                addb    #2
                leas    b,s
                pshs    a
                lbra    evv_get

;---------------------------------------------------------------------- functions
ev_ill          lda     #FE_ILL
                lbra    ev_err
ev_fn           leay    1,y             ; A = the function's token
                cmpa    #T_RND
                lbeq    efn_rnd
                cmpa    #T_INKEYS
                lbeq    efn_key
                cmpa    #T_TIMER
                lbeq    efn_tim
                cmpa    #T_STRINGS
                lbeq    efn_sgs
                pshs    a
                lda     #'('
                lbsr    ev_want
                clrb
                lbsr    ev_e            ; the first argument
                puls    a
                leax    efn_tab,pcr     ; those of one number
efn_l           tst     ,x
                beq     efn_s
                cmpa    ,x
                beq     efn_hit
                leax    4,x
                bra     efn_l
efn_hit         lbsr    ev_num
                jsr     1,x
                lbsr    ev_ckc
efn_cl          lda     #')'
                lbra    ev_want
efn_s           cmpa    #T_INSTR
                lbeq    efn_ins
                pshs    a               ; the rest take a string first
                lbsr    ev_str
                puls    a
                ldx     RT_VS,u
                cmpa    #T_LEN
                bne     efs_1
                ldb     ,x
                clra
                bra     efs_n
efs_1           cmpa    #T_ASC
                bne     efs_2
                ldb     ,x
                lbeq    ev_ill
                ldx     1,x
                ldb     ,x
                clra
                ldx     RT_VS,u
efs_n           pshs    d               ; a number from the string
                lbsr    ev_drop
                puls    d
                clr     RT_VT,u
                lbsr    fp_fint
                bra     efn_cl
efs_2           cmpa    #T_VAL
                lbeq    efn_val
                cmpa    #T_UCASES
                lbeq    efn_uc
                cmpa    #T_LCASES
                lbeq    efn_uc
                pshs    a               ; LEFT$, RIGHT$, MID$: a number next
                pshs    x               ; 0 the string, 2 the function
                lda     #','
                lbsr    ev_want
                clrb
                lbsr    ev_e
                lbsr    ev_num
                lbsr    ev_cint
                tsta
                lbne    ev_ill
                lda     2,s
                cmpa    #T_MIDS
                beq     efs_mid
                cmpa    #T_LEFTS
                beq     efs_lf
                cmpa    #T_RIGHTS
                lbne    ev_syn
                ldx     ,s              ; RIGHT$: from length - n
                lda     ,x
                pshs    b
                suba    ,s+
                bcc     efs_go
                clra
                bra     efs_go
efs_lf          clra
efs_go          pshs    d               ; 0 first, 1 count, 2 string
                lbsr    ev_tmp
                pshs    x,y             ; 0 result, 2 y, 4 first, 5 count,
                ldd     4,s             ;   6 the string
                ldy     6,s
                lbsr    st_mid
                lbsr    ev_ckc
                ldx     6,s
                lbsr    ev_drop
                puls    x,y
                leas    5,s
                lbsr    ev_sv
                lbra    efn_cl
efs_mid         tstb                    ; MID$: the first from 1
                lbeq    ev_ill
                decb
                lda     #255            ; the count, 255 if not given
                pshs    d
                lda     ,y
                cmpa    #','
                bne     efm_1
                leay    1,y
                clrb
                lbsr    ev_e
                lbsr    ev_num
                lbsr    ev_cint
                tsta
                lbne    ev_ill
                stb     ,s
efm_1           puls    d               ; A the count, B the first
                exg     a,b
                bra     efs_go

; RND, RND(n): from 0 up to (not reaching) 1
efn_rnd         lda     ,y
                cmpa    #'('
                bne     efr_1
                leay    1,y
                clrb
                lbsr    ev_e
                lbsr    ev_num
                lda     #')'
                lbsr    ev_want
efr_1           ldd     #1
                lbsr    fp_fint
                leax    RT_RND,u
                lbsr    fp_rnd
                clr     RT_VT,u
                rts

; VAL: the string's number (0 if it has none)
efn_val         pshs    y
                leay    RT_TKW,u        ; up to 39 characters, 0-ended
                ldb     ,x
                cmpb    #39
                bls     efv_1
                ldb     #39
efv_1           ldx     1,x
                pshs    b
                tstb
                beq     efv_3
efv_2           lda     ,x+
                sta     ,y+
                decb
                bne     efv_2
efv_3           clr     ,y
                leas    1,s
                ldx     RT_VS,u
                lbsr    ev_drop
                leay    RT_TKW,u
efv_sp          lda     ,y              ; spaces first
                cmpa    #' '
                bne     efv_4
                leay    1,y
                bra     efv_sp
efv_4           lbsr    fp_val
                bcc     efv_ok
                cmpa    #FE_SYN         ; no number: 0
                lbne    ev_err
                clr     <FAE
efv_ok          puls    y
                clr     RT_VT,u
                lbra    efn_cl

; UCASE$, LCASE$
efn_uc          pshs    a,x             ; 0 the function, 1 the string
                lbsr    ev_tmp
                pshs    x,y             ; 0 result, 2 y, 4 fn, 5 the string
                ldd     #255
                ldy     5,s
                lbsr    st_mid          ; (a copy: A = 0 the first, B all)
                lbsr    ev_ckc
                ldx     5,s
                lbsr    ev_drop
                ldx     ,s
                ldb     ,x
                beq     efu_x
                ldx     1,x
efu_l           lda     ,x
                pshs    b
                ldb     5,s             ; (the function)
                cmpb    #T_UCASES
                bne     efu_lo
                lbsr    tk_up
                bra     efu_st
efu_lo          cmpa    #'A'
                blo     efu_st
                cmpa    #'Z'
                bhi     efu_st
                adda    #$20
efu_st          sta     ,x+
                puls    b
                decb
                bne     efu_l
efu_x           puls    x,y
                leas    3,s
                lbsr    ev_sv
                lbra    efn_cl

; INSTR([start,] a$, b$): where b$ is in a$ from start (1 on), or 0
efn_ins         ldb     #1
                tst     RT_VT,u
                bmi     efi_1
                lbsr    ev_cint         ; a start given
                tsta
                lbne    ev_ill
                tstb
                lbeq    ev_ill
                pshs    b
                lda     #','
                lbsr    ev_want
                clrb
                lbsr    ev_e
                puls    b
efi_1           lbsr    ev_str
                ldx     RT_VS,u
                pshs    b,x             ; 0 start, 1 a$
                lda     #','
                lbsr    ev_want
                clrb
                lbsr    ev_e
                lbsr    ev_str
                ldx     RT_VS,u
                pshs    x,y             ; 0 b$, 2 y, 4 start, 5 a$
                clrb                    ; the answer
                ldx     5,s
                lda     ,x              ; a$'s length
                ldx     ,s
                suba    ,x              ; - b$'s: the last place it may start
                bcs     efi_e
                inca
                cmpa    4,s             ; (places start .. la-lb+1)
                blo     efi_e
                ldb     4,s
efi_l           pshs    a,b             ; 0 last, 1 this place (1 on)
                ldx     7,s             ; a$'s characters from this place
                ldx     1,x
                decb
                abx
                ldy     2,s
                lda     ,y              ; b$'s length
                beq     efi_hit
                ldy     1,y
efi_c           ldb     ,x+
                cmpb    ,y+
                bne     efi_no
                deca
                bne     efi_c
efi_hit         puls    a,b
                bra     efi_e
efi_no          puls    a,b
                incb
                pshs    a
                cmpb    ,s+
                bls     efi_l
                clrb
efi_e           clra
                pshs    d
                ldx     2,s
                lbsr    ev_drop
                ldx     7,s
                lbsr    ev_drop
                puls    d
                puls    x,y
                leas    3,s
                clr     RT_VT,u
                lbsr    fp_fint
                lbra    efn_cl

; the functions of one number: a token, then a jump
efn_tab         fcb     T_ABS
                lbra    efn_abs
                fcb     T_ATN
                lbra    fp_atn
                fcb     T_COS
                lbra    fp_cos
                fcb     T_EXP
                lbra    fp_exp
                fcb     T_FIX
                lbra    efn_fix
                fcb     T_INT
                lbra    fp_int
                fcb     T_LOG
                lbra    fp_log
                fcb     T_SGN
                lbra    efn_sgn
                fcb     T_SIN
                lbra    fp_sin
                fcb     T_SQR
                lbra    fp_sqr
                fcb     T_TAN
                lbra    fp_tan
                fcb     T_CHRS
                lbra    efn_chr
                fcb     T_STRS
                lbra    efn_strs
                fcb     T_SPACES
                lbra    efn_spc
                fcb     0
efn_abs         clr     <FAS
                andcc   #$FE
                rts
efn_sgn         lda     <FAE
                beq     efg_x
                ldd     #1
                tst     <FAS
                beq     efg_p
                ldd     #-1
efg_p           lbra    fp_fint
efg_x           andcc   #$FE
                rts
efn_fix         lda     <FAS            ; toward 0: INT of the size, signed
                pshs    a
                clr     <FAS
                lbsr    fp_int
                puls    a
                ldb     <FAE
                beq     eff_x
                sta     <FAS
eff_x           andcc   #$FE
                rts
efn_chr         lbsr    ev_cint         ; CHR$(n)
                tsta
                lbne    ev_ill
                pshs    b
                ldb     #1
                bra     efc_mk
efn_spc         lbsr    ev_cint         ; SPACE$(n)
                tsta
                lbne    ev_ill
                pshs    b
                lda     #' '
                sta     ,s
efc_mk          pshs    b,y             ; 0 the length, 1 y, 3 the character
                lbsr    ev_tmp
                ldb     ,s
                lbsr    st_new
                lbsr    ev_ckc
                ldb     ,s
                beq     efc_x
                lda     3,s
efc_l           sta     ,y+
                decb
                bne     efc_l
efc_x           puls    b,y
                leas    1,s
                lbsr    ev_sv
                andcc   #$FE
                rts
efn_strs        pshs    y               ; STR$(n): a space before one not
                leay    RT_TKW,u        ;   below 0, as BASIC prints it
                tst     <FAS
                bne     efr_2
                lda     #' '
                sta     ,y+
efr_2           lbsr    fp_str
                tfr     y,d
                leax    RT_TKW,u
                pshs    x
                subd    ,s++
                puls    y
                lbsr    ev_mkstr
                andcc   #$FE
                rts

efn_tim         clr     RT_VT,u         ; TIMER
                jmp     [RT_HTIM,u]
efn_key         jsr     [RT_HKEY,u]     ; INKEY$: one character or none
                tfr     a,b
                tsta
                beq     efn_rep
                lda     #1
; a string of A characters B
efn_rep         pshs    b
                tfr     a,b
                lbra    efc_mk
efn_sgs         lda     #'('            ; STRING$(n, code or string)
                lbsr    ev_want
                clrb
                lbsr    ev_e
                lbsr    ev_num
                lbsr    ev_cint
                tsta
                lbne    ev_ill
                pshs    b
                lda     #','
                lbsr    ev_want
                clrb
                lbsr    ev_e
                tst     RT_VT,u
                bmi     efg_s
                lbsr    ev_cint
                tsta
                lbne    ev_ill
                bra     efg_m
efg_s           ldx     RT_VS,u
                ldb     ,x
                lbeq    ev_ill
                ldb     [1,x]
                lbsr    ev_drop
efg_m           puls    a
                bsr     efn_rep
                lda     #')'
                lbra    ev_want

; X = text, B = its length: a new temporary string of it, the value
ev_mkstr        pshs    b,x,y           ; 0 length, 1 the text, 3 y
                lbsr    ev_tmp
                ldb     ,s
                lbsr    st_new          ; Y = its characters
                lbsr    ev_ckc
                ldb     ,s
                beq     emk_x
                pshs    x
                ldx     3,s
                lbsr    st_cpy
                puls    x
emk_x           puls    b
                leas    2,s
                puls    y
                lbra    ev_sv
