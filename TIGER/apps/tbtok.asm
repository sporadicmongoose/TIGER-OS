; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tbtok.asm - TigerBASIC's lines: checked and stored as tokens when typed,
; listed back as text (2026-11-21; docs/tigerbasic-design.md, stage 4).
; Included after tbfloat.asm and tbvar.asm.
;
; A stored line (tk_line's output, at most TK_MAXL bytes):
;   $80-     a keyword (tbtok_tab.inc, made by tools/mktbtok.py)
;   TK_FLT   a number: 5 bytes, tbfloat's form
;   TK_INT   a whole number 0-32767: 2 bytes
;   TK_HEX   &H and a number: 2 bytes (listed back as &H)
;   TK_STR   a string: its length, its characters
;   TK_VAR   a name: its number in the names table (2 bytes; the top two
;            bits its type, 0 a number, 1 an integer, 2 a string)
;   TK_RAW   the rest of the line after REM or DATA: length, characters
;   TK_REM   ' and the rest of the line: length, characters
;   $21-$7E  any other character (operators, brackets, commas...)
; Spaces are dropped; tl_list puts them back its own way, so a line
; always lists the same however it was typed. A whole number written
; with a point (2.0) is stored as a whole number.
;
; Names: letters, digits, "." and "_", a letter first, up to 40; a name
; ending in $ is a string, % an integer, else (or !) a number; A, A% and
; A$ are three names. Case does not matter (the first spelling is kept
; for listing). The names table: for each, a byte (type x 64 + length)
; and its characters; a name's number is its place in the table.
;
; U points to the runtime's block (tbvar.asm's, these after it). The
; calls keep U; C = 1 on an error, A its code:
;   tk_line   X = the typed line (0-ended), Y = where the tokens go:
;             B = their length; on an error X = where in the line
;   tl_list   X = a stored line, B = its length, Y = where its text
;             goes (512 bytes is enough): Y left on the closing 0
;----------------------------------------------------------------------
RT_NMBASE       equ     12              ; the names table's start
RT_NMTOP        equ     14              ; its end (the next free byte)
RT_NMEND        equ     16              ; how far it may grow
RT_TKST         equ     18              ; tk_line: the stored line's start
RT_TKLIM        equ     20              ;   its limit (tl_list: its end)
RT_TKN          equ     22              ;   a word's length (tl_list: the
RT_TKT          equ     23              ;   last item's kind); its type
RT_TKS          equ     24              ;   (tl_list: a space due); where
RT_TKW          equ     26              ;   it was typed; the word (40)
RT_TSIZE        equ     66

TK_FLT          equ     1
TK_INT          equ     2
TK_STR          equ     3
TK_VAR          equ     4
TK_RAW          equ     5
TK_REM          equ     6
TK_HEX          equ     7
TK_MAXW         equ     40
TK_MAXL         equ     250

                include "tbtok_tab.inc"

;---------------------------------------------------------------------- tk_line
tk_line         sty     RT_TKST,u
                leay    TK_MAXL,y
                sty     RT_TKLIM,u
                ldy     RT_TKST,u
tkl_n           lda     ,x
                lbeq    tkl_end
                cmpa    #' '
                bne     tkl_1
                leax    1,x
                bra     tkl_n
tkl_1           lbsr    tk_alpha
                lbcs    tkl_word
                cmpa    #'0'
                blo     tkl_2
                cmpa    #'9'
                lbls    tkl_num
tkl_2           cmpa    #'.'
                bne     tkl_3
                ldb     1,x
                cmpb    #'0'
                blo     tkl_p
                cmpb    #'9'
                lbls    tkl_num
                bra     tkl_p
tkl_3           cmpa    #'"'
                lbeq    tkl_str
                cmpa    #$27
                lbeq    tkl_apo
                cmpa    #'&'
                bne     tkl_4
                ldb     1,x
                andb    #$DF
                cmpb    #'H'
                lbeq    tkl_hex
tkl_4           cmpa    #'?'            ; ? is PRINT
                bne     tkl_p
                lda     #T_PRINT
                leax    1,x
                bra     tkl_pt
tkl_p           cmpa    #$21
                blo     tkl_bad
                cmpa    #$7E
                bhi     tkl_bad
                leax    1,x
tkl_pt          lbsr    tk_put
                bcs     tk_rts
                bra     tkl_n
tkl_bad         lda     #FE_SYN
                orcc    #1
tk_rts          rts
tkl_end         tfr     y,d
                subd    RT_TKST,u
                andcc   #$FE
                rts

; a word: a keyword or a name
tkl_word        stx     RT_TKS,u
                pshs    y
                leay    RT_TKW,u
                clrb
tkw_l           lda     ,x
                lbsr    tk_wch
                bcc     tkw_e
                lbsr    tk_up
                cmpb    #TK_MAXW
                bhs     tkw_lng
                sta     ,y+
                incb
                leax    1,x
                bra     tkw_l
tkw_lng         puls    y
                lda     #FE_LONG
                orcc    #1
                rts
tkw_e           stb     RT_TKN,u
                lda     ,x
                cmpa    #'$'            ; MID$ and the like first
                bne     tkw_k
                sta     ,y
                incb
                lbsr    tk_kwf
                bcc     tkw_k0
                leax    1,x
                bra     tkw_tok
tkw_k0          ldb     RT_TKN,u
tkw_k           lbsr    tk_kwf
                bcs     tkw_tok
                clra                    ; a name: its type from its end
                ldb     ,x
                cmpb    #'$'
                bne     tkw_t1
                lda     #2
                bra     tkw_ts
tkw_t1          cmpb    #'%'
                bne     tkw_t2
                lda     #1
                bra     tkw_ts
tkw_t2          cmpb    #'!'
                bne     tkw_tn
tkw_ts          leax    1,x
tkw_tn          sta     RT_TKT,u
                puls    y
                lbsr    tk_name
                bcs     tk_rts
                pshs    d
                lda     #TK_VAR
                lbsr    tk_put
                puls    d
                bcs     tk_rts
                lbsr    tk_put2
                bcs     tk_rts
                lbra    tkl_n
tkw_tok         puls    y
                lbsr    tk_put
                lbcs    tk_rts
                cmpa    #T_REM
                beq     tkl_raw
                cmpa    #T_DATA
                lbne    tkl_n
tkl_raw         lda     ,x              ; REM, DATA: the rest as it is
                cmpa    #' '
                bne     tkr_1
                leax    1,x
                bra     tkl_raw
tkr_1           lda     #TK_RAW
                bra     tkr_go
tkl_apo         leax    1,x
                lda     #TK_REM
tkr_go          lbsr    tk_put
                lbcs    tk_rts
                pshs    y               ; the length's place
                clra
                lbsr    tk_put
                bcs     tkr_err
tkr_l           lda     ,x
                beq     tkr_end
                lbsr    tk_put
                bcs     tkr_err
                leax    1,x
                bra     tkr_l
tkr_end         tfr     y,d
                subd    ,s
                decb
                stb     [,s]
                leas    2,s
                lbra    tkl_n
tkr_err         leas    2,s
                rts

; a string
tkl_str         leax    1,x
                lda     #TK_STR
                lbsr    tk_put
                lbcs    tk_rts
                pshs    y
                clra
                lbsr    tk_put
                bcs     tkr_err
tks_l           lda     ,x
                beq     tkr_end
                leax    1,x
                cmpa    #'"'
                beq     tkr_end
                lbsr    tk_put
                bcs     tkr_err
                bra     tks_l

; a number
tkl_num         pshs    y
                tfr     x,y
                lbsr    fp_val
                tfr     y,x
                puls    y
                lbcs    tk_rts
                lda     ,x
                cmpa    #'!'
                bne     tkn_1
                leax    1,x
tkn_1           pshs    x
                leax    RT_TKW,u
                lbsr    fp_sta
                lbsr    fp_toint
                bcs     tkn_f
                tsta
                bmi     tkn_f
                pshs    d
                lbsr    fp_fint
                leax    RT_TKW,u
                lbsr    fp_ldb
                lbsr    fp_cmp
                puls    d
                bne     tkn_f
                pshs    d               ; whole, 0-32767
                lda     #TK_INT
                lbsr    tk_put
                puls    d
                bcs     tkn_x
                lbsr    tk_put2
                bra     tkn_x
tkn_f           lda     #TK_FLT
                lbsr    tk_put
                bcs     tkn_x
                leax    RT_TKW,u
                ldb     #5
tkn_fl          lda     ,x+
                lbsr    tk_put
                bcs     tkn_x
                decb
                bne     tkn_fl
tkn_x           puls    x
                lbcs    tk_rts
                lbra    tkl_n

; &H and hexadecimal digits
tkl_hex         leax    2,x
                ldd     #0
                pshs    d
tkh_l           lda     ,x
                cmpa    #'0'
                blo     tkh_e
                cmpa    #'9'
                bls     tkh_d
                anda    #$DF
                cmpa    #'A'
                blo     tkh_e
                cmpa    #'F'
                bhi     tkh_e
                suba    #7
tkh_d           suba    #'0'
                ldb     ,s
                andb    #$F0
                bne     tkh_ov
                ldb     #4
tkh_s           asl     1,s
                rol     ,s
                decb
                bne     tkh_s
                ora     1,s
                sta     1,s
                leax    1,x
                bra     tkh_l
tkh_ov          leas    2,s
                lda     #FE_OVF
                orcc    #1
                rts
tkh_e           lda     #TK_HEX
                lbsr    tk_put
                puls    d
                lbcs    tk_rts
                lbsr    tk_put2
                lbcs    tk_rts
                lbra    tkl_n

; A to the stored line (keeps A, B, X)
tk_put          sta     ,y+
                cmpy    RT_TKLIM,u
                bhi     tkp_f
                andcc   #$FE
                rts
tkp_f           lda     #FE_LONG
                orcc    #1
                rts
; D to it, high byte first
tk_put2         pshs    b
                lbsr    tk_put
                puls    b
                bcs     tkp2_x
                tfr     b,a
                lbra    tk_put
tkp2_x          rts

; C = 1 if A is a letter (A kept)
tk_alpha        pshs    a
                anda    #$DF
                cmpa    #'A'
                blo     tka_n
                cmpa    #'Z'
                bhi     tka_n
                puls    a
                orcc    #1
                rts
tka_n           puls    a
                andcc   #$FE
                rts
; C = 1 if A may be in a name
tk_wch          bsr     tk_alpha
                bcs     tkc_y
                cmpa    #'.'
                beq     tkc_y
                cmpa    #'_'
                beq     tkc_y
                cmpa    #'0'
                blo     tkc_n
                cmpa    #'9'
                bhi     tkc_n
tkc_y           orcc    #1
                rts
tkc_n           andcc   #$FE
                rts
; A in capitals
tk_up           cmpa    #'a'
                blo     tku_x
                cmpa    #'z'
                bhi     tku_x
                suba    #$20
tku_x           rts

; the word at RT_TKW, B long: C = 1 and A = its token if a keyword
tk_kwf          pshs    b,x,y
                leay    tk_kw,pcr
                lda     #$80
                pshs    a
tkf_e           tst     ,y
                beq     tkf_no
                leax    RT_TKW,u
                ldb     1,s
tkf_c           lda     ,y+
                bmi     tkf_lst
                tstb
                beq     tkf_sk
                cmpa    ,x+
                bne     tkf_sk
                decb
                bra     tkf_c
tkf_lst         anda    #$7F
                cmpb    #1
                bne     tkf_nx
                cmpa    ,x
                bne     tkf_nx
                puls    a
                orcc    #1
                puls    b,x,y,pc
tkf_sk          lda     ,y+
                bpl     tkf_sk
tkf_nx          inc     ,s
                bra     tkf_e
tkf_no          leas    1,s
                andcc   #$FE
                puls    b,x,y,pc

; the name at RT_TKW (RT_TKN long, typed at RT_TKS, type RT_TKT): D = its
; number, added to the table if new (keeps X, Y)
tk_name         pshs    x,y
                ldb     RT_TKT,u
                lslb
                lslb
                lslb
                lslb
                lslb
                lslb
                orb     RT_TKN,u
                pshs    b
                ldd     #0
                pshs    d               ; 0 the number, 2 the head byte
                ldx     RT_NMBASE,u
tnm_e           cmpx    RT_NMTOP,u
                bhs     tnm_add
                lda     ,x
                cmpa    2,s
                bne     tnm_nx
                leay    RT_TKW,u
                ldb     RT_TKN,u
                pshs    x
                leax    1,x
tnm_c           lda     ,x+
                lbsr    tk_up
                cmpa    ,y+
                bne     tnm_ne
                decb
                bne     tnm_c
                puls    x
                puls    d
                bra     tnm_ty
tnm_ne          puls    x
tnm_nx          lda     ,x
                anda    #$3F
                leax    a,x
                leax    1,x
                ldd     ,s
                addd    #1
                std     ,s
                bra     tnm_e
tnm_add         ldb     RT_TKN,u
                abx
                cmpx    RT_NMEND,u
                bhs     tnm_ful
                ldx     RT_NMTOP,u
                lda     2,s
                sta     ,x+
                ldy     RT_TKS,u
                ldb     RT_TKN,u
tnm_cp          lda     ,y+
                sta     ,x+
                decb
                bne     tnm_cp
                stx     RT_NMTOP,u
                puls    d
tnm_ty          pshs    b               ; the type into the top two bits
                ldb     1,s             ;   (the head byte's)
                andb    #$C0
                pshs    b
                ora     ,s+
                puls    b
                leas    1,s
                andcc   #$FE
                puls    x,y,pc
tnm_ful         leas    3,s
                lda     #FE_MEM
                orcc    #1
                puls    x,y,pc

;---------------------------------------------------------------------- tl_list
K_START         equ     0               ; the kinds of item, for the spaces
K_WORD          equ     1               ; a name, a number, a string, a function
K_STMT          equ     2               ; another keyword
K_OP            equ     3               ; + - * / ^ \ = < >
K_OPEN          equ     4               ; (
K_CLOSE         equ     5               ; )
K_PUN           equ     6               ; the rest

tl_list         pshs    x
                abx
                stx     RT_TKLIM,u
                puls    x
                clr     RT_TKN,u
                clr     RT_TKT,u
                clr     RT_TKW,u
tll_n           cmpx    RT_TKLIM,u
                bhs     tll_end
                lda     ,x+
                lbmi    tll_kw
                cmpa    #TK_FLT
                lbeq    tll_flt
                cmpa    #TK_INT
                lbeq    tll_int
                cmpa    #TK_HEX
                lbeq    tll_hex
                cmpa    #TK_STR
                lbeq    tll_str
                cmpa    #TK_VAR
                lbeq    tll_var
                cmpa    #TK_RAW
                lbeq    tll_raw
                cmpa    #TK_REM
                lbeq    tll_apo
                lbra    tll_ch
tll_end         clr     ,y
                andcc   #$FE
                rts

; a space before a word if one is due (B = the word's kind)
tl_wsp          tst     RT_TKT,u
                bne     tlw_sp
                lda     RT_TKN,u
                cmpa    #K_WORD
                beq     tlw_sp
                cmpa    #K_STMT
                beq     tlw_sp
                cmpa    #K_CLOSE
                bne     tlw_ns
tlw_sp          lda     #' '
                sta     ,y+
tlw_ns          clr     RT_TKT,u
                stb     RT_TKN,u
                rts

tll_kw          pshs    a
                lbsr    tl_isfn
                ldb     #K_STMT
                bcc     tlk_1
                ldb     #K_WORD
tlk_1           bsr     tl_wsp
                puls    a
                pshs    x
                leax    tk_kw,pcr
                suba    #$80
tlk_2           tsta
                beq     tlk_4
tlk_3           ldb     ,x+
                bpl     tlk_3
                deca
                bra     tlk_2
tlk_4           lda     ,x+
                bmi     tlk_5
                sta     ,y+
                bra     tlk_4
tlk_5           anda    #$7F
                sta     ,y+
                puls    x
                lbra    tll_n

; C = 1 if token A is a function (keeps A, B, X)
tl_isfn         pshs    a,b,x
                suba    #$80
                tfr     a,b
                lsrb
                lsrb
                lsrb
                leax    tk_fn,pcr
                abx
                anda    #7
                ldb     ,x
tlf_s           tsta
                beq     tlf_t
                lslb
                deca
                bra     tlf_s
tlf_t           lslb
                puls    a,b,x,pc

tll_flt         ldb     #K_WORD
                bsr     tl_wsp
                pshs    x
                lbsr    fp_lda
                lbsr    fp_str
                puls    x
                leax    5,x
                lbra    tll_n

tll_int         ldb     #K_WORD
                lbsr    tl_wsp
                ldd     ,x++
                lbsr    tl_dec
                lbra    tll_n

tll_hex         ldb     #K_WORD
                lbsr    tl_wsp
                ldd     #$2648          ; "&H"
                std     ,y++
                ldd     ,x++
                pshs    x,d
                ldd     #$0400          ; 0 digits left, 1 one shown
                pshs    d
thx_n           lda     2,s
                lsra
                lsra
                lsra
                lsra
                ldb     #4
thx_r           asl     3,s
                rol     2,s
                decb
                bne     thx_r
                tsta
                bne     thx_o
                tst     1,s
                bne     thx_o
                ldb     ,s
                cmpb    #1
                bne     thx_k
thx_o           inc     1,s
                adda    #'0'
                cmpa    #'9'
                bls     thx_d
                adda    #7
thx_d           sta     ,y+
thx_k           dec     ,s
                bne     thx_n
                leas    4,s
                puls    x
                lbra    tll_n

tll_str         ldb     #K_WORD
                lbsr    tl_wsp
                lda     #'"'
                sta     ,y+
                ldb     ,x+
                beq     tls_e
tls_l           lda     ,x+
                sta     ,y+
                decb
                bne     tls_l
tls_e           lda     #'"'
                sta     ,y+
                lbra    tll_n

tll_var         ldb     #K_WORD
                lbsr    tl_wsp
                ldd     ,x++
                anda    #$3F            ; (the type bits off: the number)
                pshs    x
                ldx     RT_NMBASE,u
tlv_s           cmpd    #0
                beq     tlv_f
                pshs    d
                lda     ,x
                anda    #$3F
                leax    a,x
                leax    1,x
                puls    d
                subd    #1
                bra     tlv_s
tlv_f           ldb     ,x+
                pshs    b
                andb    #$3F
tlv_c           lda     ,x+
                sta     ,y+
                decb
                bne     tlv_c
                puls    a
                anda    #$C0
                cmpa    #$40
                bne     tlv_2
                lda     #'%'
                sta     ,y+
                bra     tlv_e
tlv_2           cmpa    #$80
                bne     tlv_e
                lda     #'$'
                sta     ,y+
tlv_e           puls    x
                lbra    tll_n

tll_raw         ldb     ,x+
                beq     tlr_e
                lda     #' '
                sta     ,y+
tlr_c           lda     ,x+
                sta     ,y+
                decb
                bne     tlr_c
tlr_e           lda     #K_PUN
                sta     RT_TKN,u
                clr     RT_TKT,u
                lbra    tll_n
tll_apo         lda     RT_TKN,u
                beq     tla_1
                lda     #' '
                sta     ,y+
tla_1           lda     #$27
                sta     ,y+
                ldb     ,x+
                beq     tlr_e
                bra     tlr_c

tll_ch          cmpa    #'('
                beq     tlc_op
                cmpa    #')'
                beq     tlc_cl
                cmpa    #','
                beq     tlc_cm
                cmpa    #';'
                beq     tlc_cm
                cmpa    #':'
                beq     tlc_cm
                lbsr    tl_isop
                bcs     tlc_ar
                tst     RT_TKT,u        ; another: # and the like
                bne     tlc_os
                ldb     RT_TKN,u
                cmpb    #K_WORD
                beq     tlc_os
                cmpb    #K_STMT
                beq     tlc_os
                cmpb    #K_CLOSE
                bne     tlc_on
tlc_os          ldb     #' '
                stb     ,y+
tlc_on          sta     ,y+
                clr     RT_TKT,u
                ldb     #K_PUN
                stb     RT_TKN,u
                lbra    tll_n
tlc_op          ldb     RT_TKN,u
                cmpb    #K_STMT
                beq     tlc_osp
                tst     RT_TKT,u
                beq     tlc_ons
tlc_osp         ldb     #' '
                stb     ,y+
tlc_ons         sta     ,y+
                clr     RT_TKT,u
                ldb     #K_OPEN
                stb     RT_TKN,u
                lbra    tll_n
tlc_cl          sta     ,y+
                clr     RT_TKT,u
                ldb     #K_CLOSE
                stb     RT_TKN,u
                lbra    tll_n
tlc_cm          sta     ,y+
                ldb     #1
                stb     RT_TKT,u
                ldb     #K_PUN
                stb     RT_TKN,u
                lbra    tll_n
tlc_ar          ldb     RT_TKN,u        ; <= >= <> => =< ><: one operator
                cmpb    #K_OP
                bne     tlc_a1
                ldb     RT_TKW,u
                cmpb    #'<'
                beq     tlc_a0
                cmpb    #'>'
                beq     tlc_a0
                cmpb    #'='
                bne     tlc_a1
                cmpa    #'<'
                beq     tlc_aj
                cmpa    #'>'
                beq     tlc_aj
                bra     tlc_a1
tlc_a0          cmpa    #'='
                beq     tlc_aj
                cmpa    #'>'
                beq     tlc_aj
                cmpa    #'<'
                bne     tlc_a1
tlc_aj          sta     ,y+
                clr     RT_TKW,u        ; no third
                lbra    tll_n
tlc_a1          ldb     RT_TKN,u
                cmpb    #K_WORD
                beq     tlc_bin
                cmpb    #K_CLOSE
                beq     tlc_bin
                cmpb    #K_STMT         ; a sign
                beq     tlc_usp
                tst     RT_TKT,u
                beq     tlc_uns
tlc_usp         ldb     #' '
                stb     ,y+
tlc_uns         sta     ,y+
                clr     RT_TKW,u        ; a sign starts no pair
                clr     RT_TKT,u
                ldb     #K_OP
                stb     RT_TKN,u
                lbra    tll_n
tlc_bin         ldb     #' '
                stb     ,y+
                sta     ,y+
                sta     RT_TKW,u
                ldb     #1
                stb     RT_TKT,u
                ldb     #K_OP
                stb     RT_TKN,u
                lbra    tll_n

; C = 1 if A is an operator's character (keeps A)
tl_isop         pshs    x
                leax    tl_ops,pcr
tlo_l           tst     ,x
                beq     tlo_n
                cmpa    ,x+
                bne     tlo_l
                orcc    #1
                puls    x,pc
tlo_n           andcc   #$FE
                puls    x,pc
tl_ops          fcc     "+-*/^\=<>"
                fcb     0

; D (0-65535) in decimal at Y
tl_dec          pshs    x,d
                leas    -2,s            ; 0 a digit shown, 1 the digit
                clr     ,s
                leax    tl_p10,pcr
tdc_n           lda     #'0'
                sta     1,s
                ldd     2,s
tdc_s           subd    ,x
                blo     tdc_d
                inc     1,s
                bra     tdc_s
tdc_d           addd    ,x++
                std     2,s
                lda     1,s
                cmpa    #'0'
                bne     tdc_o
                tst     ,s
                bne     tdc_o
                ldd     -2,x
                cmpd    #1
                bne     tdc_k
                lda     1,s
tdc_o           sta     ,y+
                inc     ,s
tdc_k           ldd     -2,x
                cmpd    #1
                bne     tdc_n
                leas    2,s
                puls    d,x,pc
tl_p10          fdb     10000,1000,100,10,1
