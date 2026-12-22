; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tbrun.asm - TigerBASIC's program and its statements (2026-12-22; docs/
; tigerbasic-design.md, stage 4). Included after tbfloat, tbmath, tbvar,
; tbtok and tbexpr.
;
; The program: its lines one after another from RT_PRG, each a byte (the
; length of what follows), its tokens (tbtok.asm) and a 0; a 0 length ends
; it. A line may start with a number, then a label ("name:" or "@name").
;
; It knows nothing of the screen: all input and output goes through the
; hooks, addresses in the block. A hook keeps X, Y and U:
;   RT_HOUT  A = a character to print (13 a new line)
;   RT_HINL  a typed line into X (B characters at most), 0-ended; C = 1:
;            stopped, A = the code to stop with (FE_BRK)
;   RT_HCLS  the screen cleared
;   RT_HLOC  A = a row, B = a column (from 1): print there next
;   RT_HPOL  before each statement: C = 1 to stop here, A = the code
;            (FE_BRK, or a code of the caller's own to run in slices:
;            rn_cont goes on from the same place)
;   RT_HKEY, RT_HTIM  INKEY$ and TIMER (tbexpr.asm)
;
; The calls (U = the block, kept; C = 1 on an error, A its code):
;   pg_new    the program and its names emptied
;   pg_enter  X = a typed line. With a number: stored, in its place (a
;             number alone takes the line out): A = 0. Without: left in
;             RT_IBUF for rn_imm or pg_ins: A = 1. On an error X = where
;             in the typed line
;   pg_ins    RT_IBUF's line put into the program before the line at X
;   pg_del    the line at X taken out
;   pg_next   X = a line: X = the one after it; Z = 1 if that is the end
;   rn_run    the program run from its start, its variables emptied
;   rn_imm    RT_IBUF's line run at once (the variables kept)
;   rn_cont   gone on with after a stop
;             each: C = 0 when it ended; else RT_CL = the line it is in,
;             RT_PC = the statement
;   rn_clr    the variables emptied (rn_run does it)
;   rn_msg    A = an error's code: X = its message, 0-ended
;
; The caller sets, before pg_new: RT_NMBASE and RT_NMEND (the names),
; RT_PRG and RT_PRGX (the program: from, up to), RT_WLO and RT_WHI (the
; variables, arrays and strings), RT_IBUF (TK_MAXL + 4 bytes), RT_LBUF
; (256 bytes), RT_RND (not 0) and the hooks.
;----------------------------------------------------------------------
RT_HOUT         equ     85              ; the hooks
RT_HINL         equ     87
RT_HCLS         equ     89
RT_HLOC         equ     91
RT_HPOL         equ     93
RT_PRG          equ     95              ; the program, its end (its closing
RT_PRGE         equ     97              ;   0), and how far it may grow
RT_PRGX         equ     99
RT_WLO          equ     101             ; the workspace
RT_WHI          equ     103
RT_IBUF         equ     105             ; the line typed, stored
RT_LBUF         equ     107             ; INPUT's line
RT_CL           equ     109             ; the line being run
RT_PC           equ     111             ; the statement (0: cannot go on)
RT_LF           equ     113             ; 1: the first statement in its line
RT_COL          equ     114             ; PRINT's column, from 0
RT_CSLO         equ     115             ; the control stack: its start, its
RT_CSHI         equ     117             ;   end, the next free byte
RT_CSP          equ     119
RT_NV           equ     121             ; how many names have a place
RT_SL           equ     123             ; the scan's line; 1: the first
RT_SF           equ     125             ;   statement in it
RT_FC           equ     126             ; fe_go: what is looked for, how deep
RT_FD           equ     127
RT_TG           equ     128             ; a target, a name
RT_ONY          equ     130             ; ON: the target chosen
RT_INY          equ     132             ; INPUT: its names; "? " or not
RT_INQ          equ     134
RT_IST          equ     135             ; a list of fields: where, how many
RT_DST          equ     139             ;   characters, 1 if one is left
RT_DSL          equ     143             ; READ: its line, its statement; 1:
RT_DSY          equ     145             ;   that statement not looked at yet
RT_DSF          equ     147
RT_FX           equ     148             ; a field
RT_FB           equ     150
RT_SEL          equ     151             ; SELECT's value: kind, number/string
RT_RSIZE        equ     157

FE_LINE         equ     11              ; no such line or label
FE_NEXT         equ     12              ; NEXT without FOR
FE_RET          equ     13              ; RETURN without GOSUB
FE_DATA         equ     14              ; out of data
FE_LOOP         equ     15              ; LOOP, WEND, UNTIL without a start
FE_NOEND        equ     16              ; FOR, DO, IF... without its end
FE_DEEP         equ     17              ; nested too deep
FE_NYET         equ     18              ; not in this TigerBASIC
FE_BRK          equ     19              ; stopped (STOP, or a key)
FE_CONT         equ     20              ; nothing to go on with

F_SUB           equ     1               ; the control stack's frames, read
F_FOR           equ     2               ;   from their ends: -1 the kind, -3
F_WHILE         equ     4               ;   the line, -5 the place; a FOR's:
F_DO            equ     8               ;   -7 its name, -12 step, -17 limit
FOR_SZ          equ     17
FR_SZ           equ     5
CS_SZ           equ     400
NV_SPARE        equ     16              ; names a direct line may add
NTEMPS          equ     32

E_LOOP          equ     0               ; fe_go's kinds
E_FOR           equ     1
E_IF            equ     2
E_SEL           equ     3

;====================================================================== program
pg_new          ldx     RT_NMBASE,u
                stx     RT_NMTOP,u
                ldx     RT_PRG,u
                clr     ,x
                stx     RT_PRGE,u
                clr     RT_PC,u
                clr     RT_PC+1,u
                lbra    rn_clr

pg_next         ldb     ,x
                beq     pgn_x
                abx
                leax    1,x
                tst     ,x
pgn_x           rts

pg_enter        ldy     RT_IBUF,u
                leay    1,y
                lbsr    tk_line
                bcs     pge_x
                ldy     RT_IBUF,u
                incb
                stb     ,y              ; the length, the closing 0, the end
                clra
                leax    d,y
                clr     ,x
                clr     1,x
                lda     1,y
                cmpa    #TK_INT
                beq     pge_n
                lda     #1
                andcc   #$FE
pge_x           rts
pge_n           ldb     ,y              ; (room first: an old line is not
                clra                    ;   lost for one that does not fit)
                addd    #1
                addd    RT_PRGE,u
                cmpd    RT_PRGX,u
                blo     pge_r
                ldb     ,y
                cmpb    #4
                beq     pge_r
                lda     #FE_MEM
                orcc    #1
                rts
pge_r           ldx     RT_PRG,u        ; its place: before the first higher
pge_l           tst     ,x
                beq     pge_i
                lda     1,x
                cmpa    #TK_INT
                bne     pge_s
                ldd     2,x
                cmpd    2,y
                bhi     pge_i
                bne     pge_s
                bsr     pg_del          ; the same: gone
                bra     pge_i
pge_s           bsr     pg_next
                bra     pge_l
pge_i           ldy     RT_IBUF,u
                clra
                ldb     ,y
                cmpb    #4              ; a number alone: 3 bytes and the 0
                beq     pge_z
                bsr     pg_ins
                bcs     pge_x
pge_z           clra
                rts

pg_ins          pshs    x,y
                ldy     RT_IBUF,u       ; room for it?
                ldb     ,y
                clra
                addd    #1
                addd    RT_PRGE,u
                cmpd    RT_PRGX,u
                bhs     pgi_f
                ldx     RT_PRGE,u       ; the rest up
                std     RT_PRGE,u
                tfr     d,y
                leax    1,x
                leay    1,y
pgi_l           lda     ,-x
                sta     ,-y
                cmpx    ,s
                bhi     pgi_l
                ldy     RT_IBUF,u
                ldb     ,y
                incb                    ; (0: 256 bytes)
pgi_c           lda     ,y+
                sta     ,x+
                decb
                bne     pgi_c
                bsr     pg_chg
                puls    x,y,pc
pgi_f           lda     #FE_MEM
                orcc    #1
                puls    x,y,pc
pg_chg          clr     RT_PC,u         ; (changed: no going on)
                clr     RT_PC+1,u
                andcc   #$FE
                rts

pg_del          pshs    x,y
                ldb     ,x
                beq     pgd_x
                tfr     x,y
                abx
                leax    1,x
pgd_l           lda     ,x+
                sta     ,y+
                cmpx    RT_PRGE,u
                bls     pgd_l
                leay    -1,y
                sty     RT_PRGE,u
pgd_x           bsr     pg_chg
                puls    x,y,pc

;====================================================================== running
; the workspace: the variables' slots, the arrays' slots, the temporary
; strings, the control stack, the arrays; the strings from its top down
rn_clr          bsr     nm_cnt
                addd    #NV_SPARE
                std     RT_NV,u
                ldx     RT_WLO,u
                stx     RT_VARS,u
                pshs    d
                aslb                    ; 7 bytes a name
                rola
                addd    ,s
                aslb
                rola
                addd    ,s++
                addd    RT_WLO,u
                bcs     rcl_f
                pshs    d               ; (the slots' end)
                addd    #3*NTEMPS+CS_SZ+16
                cmpd    RT_WHI,u
                bhs     rcl_f2
                puls    d
                pshs    d
                ldd     RT_NV,u
                aslb
                rola
                pshs    d
                ldd     2,s
                subd    ,s++
                std     RT_ARRS,u
                puls    d
                std     RT_TMPLO,u
                std     RT_TSP,u
                addd    #3*NTEMPS
                std     RT_TMPHI,u
                std     RT_CSLO,u
                std     RT_CSP,u
                addd    #CS_SZ
                std     RT_CSHI,u
                std     RT_ARBASE,u
                std     RT_ARTOP,u
                ldd     RT_WHI,u
                std     RT_STTOP,u
                std     RT_STBOT,u
rcl_l           clr     ,x+
                cmpx    RT_CSLO,u
                blo     rcl_l
                clr     RT_COL,u
                lbra    dt_top          ; DATA from its start
rcl_f2          leas    2,s
rcl_f           lda     #FE_MEM
                orcc    #1
                rts

nm_cnt          ldx     RT_NMBASE,u     ; D = the names there are
                ldd     #0
nmc_l           cmpx    RT_NMTOP,u
                bhs     nmc_x
                addd    #1
                pshs    b
                ldb     ,x+
                andb    #$3F
                abx
                puls    b
                bra     nmc_l
nmc_x           rts

rn_run          lbsr    rn_clr
                bcs     rnr_x
                sts     RT_ESP,u
                ldx     RT_PRG,u
                stx     RT_CL,u
                tst     ,x
                bne     rn_ln
                lbra    rn_fin
rnr_x           rts

rn_imm          bsr     nm_cnt
                cmpd    RT_NV,u
                bhi     rcl_f
                sts     RT_ESP,u
                ldd     RT_CSLO,u       ; (nothing waits from before)
                std     RT_CSP,u
                ldx     RT_IBUF,u
                stx     RT_CL,u
                bra     rn_ln

rn_cont         ldy     RT_PC,u
                bne     rnc_1
                lda     #FE_CONT
                orcc    #1
                rts
rnc_1           sts     RT_ESP,u
                bra     rn_st

; the next line
rn_nl           ldx     RT_CL,u
                lbsr    pg_next
                stx     RT_CL,u
                tst     ,x
                beq     rn_fin
rn_ln           ldx     RT_CL,u
                lbsr    ln_st
rn_l1           lda     #1
                sta     RT_LF,u
                bra     rn_st
; a statement is done: what follows it?
rn_end          lda     ,y
                beq     rn_nl
                cmpa    #':'
                beq     rn_col
                cmpa    #T_ELSE         ; (an IF's first half done)
                beq     rn_nl
                cmpa    #TK_REM
                beq     rn_nl
                lbra    ev_syn
rn_col          leay    1,y
rn_mid          clr     RT_LF,u
; the statement at Y
rn_st           lda     ,y
                beq     rn_nl
                cmpa    #':'
                beq     rn_col
                sty     RT_PC,u
                jsr     [RT_HPOL,u]
                bcs     rn_out
                ldx     RT_TSP,u
                cmpx    RT_TMPLO,u
                beq     rns_1
                lbsr    ev_tfree
rns_1           lda     ,y+
                bpl     rns_2
                cmpa    #T_LAST
                lbhi    ev_syn
                leax    st_tab,pcr
                suba    #$80
                tfr     a,b
                clra
                aslb
                rola
                ldd     d,x
                lbeq    ev_syn          ; (an operator or a function)
                jmp     d,x
rns_2           cmpa    #TK_VAR
                lbeq    st_asg
                cmpa    #TK_REM
                beq     rn_nl
                lbra    ev_syn
rn_out          lbra    ev_err
rn_fin          clr     RT_PC,u
                clr     RT_PC+1,u
                lbsr    ev_tfree
                lds     RT_ESP,u
                clra
                rts
; on from Y, in the scan's line
rn_sl           ldx     RT_SL,u
                stx     RT_CL,u
                bra     rn_mid

ST              macro
                fdb     \1-st_tab
                endm
st_tab          ST      st_print        ; PRINT
                ST      st_input
                ST      st_let
                ST      st_if
                ST      ev_syn          ; THEN
                ST      st_else
                ST      st_else         ; ELSEIF
                ST      st_end
                ST      st_for
                ST      ev_syn          ; TO
                ST      ev_syn          ; STEP
                ST      st_next
                ST      st_while
                ST      st_wend
                ST      st_do
                ST      st_loop
                ST      st_until
                ST      st_exit
                ST      st_goto
                ST      st_gosub
                ST      st_return
                ST      st_dim
                ST      st_nyet         ; REDIM
                ST      rn_nl           ; REM
                ST      rn_nl           ; DATA
                ST      st_read
                ST      st_restore
                ST      st_nyet         ; SUB
                ST      st_nyet         ; FUNCTION
                ST      st_nyet         ; CALL
                ST      st_nyet         ; SHARED
                ST      st_nyet         ; STATIC
                ST      st_const
                ST      st_select
                ST      st_case
                ST      ev_syn          ; IS
                ST      st_on
                ST      st_stop
                ST      st_cls
                ST      st_locate
                ST      st_random
                ST      st_swap
                ST      ev_syn          ; AS
                ST      ev_syn          ; INTEGER
                ST      ev_syn          ; SINGLE
                ST      ev_syn          ; STRING
                ST      st_nyet         ; OPEN
                ST      st_nyet         ; CLOSE
                ST      st_line
                ST      st_nyet         ; GET
                ST      st_nyet         ; PUT
                fill    0,2*(T_REPEAT-T_PUT-1)
                ST      st_do           ; REPEAT
; (the 0s: operators and functions, which start no statement)

st_nyet         lda     #FE_NYET
                lbra    ev_err

;---------------------------------------------------------------------- helpers
ex              clrb                    ; any expression
                lbra    ev_e
exn             bsr     ex              ; a number, in FA
                lbra    ev_num
exi             bsr     exn             ; a whole number, in D
                lbra    ev_cint
; Z = 1 at a statement's end
eos             lda     ,y
                beq     eos_x
                cmpa    #':'
                beq     eos_x
                cmpa    #T_ELSE
                beq     eos_x
                cmpa    #TK_REM
eos_x           rts

; past one item: A = its first byte (never at a line's closing 0)
sk_it           lda     ,y+
                bmi     ski_x
                cmpa    #TK_HEX
                bhi     ski_x
                cmpa    #TK_FLT
                beq     ski_5
                cmpa    #TK_STR
                beq     ski_n
                cmpa    #TK_RAW
                beq     ski_n
                cmpa    #TK_REM
                beq     ski_n
                leay    2,y
ski_x           rts
ski_5           leay    5,y
                rts
ski_n           pshs    b
                ldb     ,y+
                clra
                leay    d,y
                puls    b
                lda     #TK_STR         ; (any of the three)
                rts
; to the end of the statement at Y
sk_st           bsr     eos
                beq     ski_x
                bsr     sk_it
                bra     sk_st

; X = a line: Y = its first statement, past its number and label
ln_st           leay    1,x
                lda     ,y
                cmpa    #TK_INT
                bne     lns_1
                leay    3,y
                lda     ,y
lns_1           cmpa    #'@'
                beq     lns_at
                cmpa    #TK_VAR
                bne     lns_x
                lda     3,y
                cmpa    #':'
                bne     lns_x
                leay    4,y
lns_x           rts
lns_at          lda     1,y
                cmpa    #TK_VAR
                bne     lns_x
                leay    4,y
                rts

; the next statement after Y, in RT_SL's line or a later one: A its first
; byte; C = 1: there is none. (What follows THEN or ELSE is one)
sc_st           lda     ,y
                beq     scs_nl
                cmpa    #':'
                beq     scs_c
                bsr     sk_it
                cmpa    #T_THEN
                beq     scs_2
                cmpa    #T_ELSE
                bne     sc_st
                bra     scs_2
scs_c           leay    1,y
scs_2           clr     RT_SF,u
scs_t           lda     ,y
                beq     scs_nl
                cmpa    #':'
                beq     scs_c
                andcc   #$FE
                rts
scs_nl          ldx     RT_SL,u
                lbsr    pg_next
                stx     RT_SL,u
                tst     ,x
                beq     scs_e
                bsr     ln_st
                lda     #1
                sta     RT_SF,u
                bra     scs_t
scs_e           orcc    #1
                rts

; from the statement at Y (RT_CL's line), the end of the loop or block it
; is in: B = the kind. Y = that statement, A its token; for IF and SELECT
; also ELSE, ELSEIF or CASE on the way (fe_on: on from there); for FOR, Y is
; past the name in NEXT that ends it
fe_go           ldx     RT_CL,u
                stx     RT_SL,u
fe_on           stb     RT_FC,u
                clr     RT_FD,u
fe_l            bsr     sc_st
                bcc     fe_1
                lda     #FE_NOEND
                lbra    ev_err
fe_1            ldb     RT_FC,u
                beq     fe_lp
                cmpb    #E_IF
                beq     fe_if
                bhi     fe_se
                cmpa    #T_FOR
                beq     fe_in
                cmpa    #T_NEXT
                bne     fe_l
                leay    1,y             ; NEXT a, b: one after another
fe_nx           lda     ,y
                cmpa    #TK_VAR
                bne     fe_n1
                leay    3,y
fe_n1           tst     RT_FD,u
                beq     fe_nf
                dec     RT_FD,u
                lda     ,y
                cmpa    #','
                bne     fe_l
                leay    1,y
                bra     fe_nx
fe_nf           lda     #T_NEXT
                rts
fe_lp           cmpa    #T_WHILE
                beq     fe_in
                cmpa    #T_DO
                beq     fe_in
                cmpa    #T_REPEAT
                beq     fe_in
                cmpa    #T_WEND
                beq     fe_out
                cmpa    #T_LOOP
                beq     fe_out
                cmpa    #T_UNTIL
                bne     fe_l
fe_out          tst     RT_FD,u
                beq     fe_x
                dec     RT_FD,u
                bra     fe_l
fe_in           inc     RT_FD,u
                bra     fe_l
fe_x            rts
fe_if           cmpa    #T_IF
                bne     fe_i1
                bsr     is_blk
                bcs     fe_in
                bra     fe_l
fe_i1           cmpa    #T_END
                bne     fe_i2
                ldb     1,y
                cmpb    #T_IF
                beq     fe_out
fe_l2           bra     fe_l
fe_i2           cmpa    #T_ELSE
                beq     fe_mid
                cmpa    #T_ELSEIF
                bne     fe_l2
fe_mid          tst     RT_FD,u         ; (not one of a block inside)
                bne     fe_l2
                tst     RT_SF,u         ; (nor a one-line IF's)
                beq     fe_l2
                rts
fe_se           cmpa    #T_SELECT
                beq     fe_in
                cmpa    #T_END
                bne     fe_s1
                ldb     1,y
                cmpb    #T_SELECT
                beq     fe_out
                bra     fe_l2
fe_s1           cmpa    #T_CASE
                bne     fe_l2
                tst     RT_FD,u
                bne     fe_l2
                rts
; C = 1 if the IF at Y is a block: nothing after its THEN (Y kept)
is_blk          pshs    y
isb_l           lda     ,y
                beq     isb_n
                lbsr    sk_it
                cmpa    #T_THEN
                bne     isb_l
                lda     ,y
                beq     isb_y
                cmpa    #TK_REM
                beq     isb_y
isb_n           andcc   #$FE
                puls    y,pc
isb_y           orcc    #1
                puls    y,pc

; a line's number or a label at Y: X = its line's first statement, RT_SL
; that line; Y past it
tg_find         lda     ,y+
                cmpa    #TK_INT
                beq     tgf_n
                cmpa    #'@'
                bne     tgf_1
                lda     ,y+
tgf_1           cmpa    #TK_VAR
                lbne    ev_syn
tgf_n           ldx     ,y++
                stx     RT_TG,u
                pshs    a,y
                ldx     RT_PRG,u
tgf_l           tst     ,x
                beq     tgf_f
                leay    1,x
                lda     ,s
                cmpa    #TK_INT
                bne     tgf_lb
                cmpa    ,y
                bne     tgf_nx
tgf_c           ldd     1,y
                cmpd    RT_TG,u
                beq     tgf_y
tgf_nx          lbsr    pg_next
                bra     tgf_l
tgf_lb          lda     ,y              ; a label: past the number
                cmpa    #TK_INT
                bne     tgf_2
                leay    3,y
                lda     ,y
tgf_2           cmpa    #'@'
                bne     tgf_3
                leay    1,y
                lda     ,y
                cmpa    #TK_VAR
                beq     tgf_c
                bra     tgf_nx
tgf_3           cmpa    #TK_VAR
                bne     tgf_nx
                lda     3,y
                cmpa    #':'
                bne     tgf_nx
                bra     tgf_c
tgf_y           stx     RT_SL,u
                lbsr    ln_st
                tfr     y,x
                puls    a,y,pc
tgf_f           lda     #FE_LINE
                lbra    ev_err

;---------------------------------------------------------------------- frames
; a frame of kind A for the place Y in this line
fr_new          ldx     RT_CSP,u
                leax    FR_SZ,x
                bsr     fr_room
                sta     -1,x
                sty     -5,x
                ldd     RT_CL,u
                std     -3,x
                rts
fr_room         cmpx    RT_CSHI,u
                bhi     fr_deep
                stx     RT_CSP,u
                rts
fr_deep         lda     #FE_DEEP
                lbra    ev_err
; the nearest frame of a kind in A (bits), not past a GOSUB's: X = its end;
; C = 1: none. fr_nx: the next one down
fr_find         ldx     RT_CSP,u
frf_l           cmpx    RT_CSLO,u
                bls     frf_n
                bita    -1,x
                bne     frf_y
                ldb     -1,x
                cmpb    #F_SUB
                beq     frf_n
fr_nx           bsr     fr_foot
                bra     frf_l
frf_y           andcc   #$FE
                rts
frf_n           orcc    #1
                rts
fr_foot         ldb     -1,x            ; X = the frame's start
                cmpb    #F_FOR
                bne     frt_1
                leax    -FOR_SZ,x
                rts
frt_1           leax    -FR_SZ,x
                rts
fr_pop          bsr     fr_foot         ; it and what is in it gone
                stx     RT_CSP,u
                rts
; a loop started again at Y (a jump had left it): its old frame gone
fr_same         lda     #F_WHILE+F_DO
                bsr     fr_find
frs_l           bcs     frf_y
                cmpy    -5,x
                bne     frs_n
                ldd     RT_CL,u
                cmpd    -3,x
                beq     fr_pop
frs_n           lda     #F_WHILE+F_DO
                bsr     fr_nx
                bra     frs_l
; the FOR of the name RT_TG: X, or C = 1
fr_for          lda     #F_FOR
                bsr     fr_find
fro_l           bcs     fro_x
                ldd     -7,x
                cmpd    RT_TG,u
                beq     frf_y
                lda     #F_FOR
                bsr     fr_nx
                bra     fro_l
fro_x           rts

;====================================================================== values
; LET: the value put in its place
st_asg          leay    -1,y
st_let          bsr     do_let
                lbra    rn_end
st_const        bsr     do_let
                lda     ,y
                cmpa    #','
                lbne    rn_end
                leay    1,y
                bra     st_const
do_let          bsr     lv
                pshs    a,x
                lda     #'='
                lbsr    ev_want
                lbsr    ex
                puls    a,x
; the value into X, its kind A
put             tsta
                bmi     put_s
                tst     RT_VT,u
                lbmi    ev_type
                tsta
                lbeq    fp_sta
                pshs    x
                lbsr    ev_cint
                puls    x
                std     ,x
                rts
put_s           tst     RT_VT,u
                lbpl    ev_type
                pshs    y
                ldy     RT_VS,u
                lbsr    st_assign
                puls    y
                lbra    ev_ckc
; a name at Y: X = its place, A its kind
lv              lda     ,y
                cmpa    #TK_VAR
                lbne    ev_syn
                lbra    ev_ref

st_swap         bsr     lv
                pshs    a,x
                lda     #','
                lbsr    ev_want
                bsr     lv
                cmpa    ,s+
                lbne    ev_type
                pshs    a,x             ; 0 the kind, 1 one, 3 the other
                ldb     #5
                tsta
                beq     sws_1
                ldb     #2
                tsta
                bpl     sws_1
                incb
sws_1           pshs    b,y             ; 0 count, 1 y, 3 kind, 4, 6
                ldx     4,s
                ldy     6,s
sws_l           lda     ,x
                ldb     ,y
                stb     ,x+
                sta     ,y+
                dec     ,s
                bne     sws_l
                tst     3,s
                bpl     sws_x
                ldx     4,s             ; strings: their owners told
                bsr     own
                ldx     6,s
                bsr     own
sws_x           ldy     1,s
                leas    8,s
                lbra    rn_end
; X = a descriptor moved here: its string's back-link put right
own             ldb     ,x
                beq     own_x
                clra
                pshs    x
                addd    1,x
                tfr     d,x
                puls    d
                std     1,x
own_x           rts

st_dim          lda     ,y
                cmpa    #TK_VAR
                lbne    ev_syn
                ldd     1,y
                leay    3,y
                pshs    d               ; the name's token
                lda     ,y
                cmpa    #'('
                bne     dim_z           ; (a plain name: there already)
                clrb
                pshs    b               ; 0 how many, 1 the name
dim_l           leay    1,y             ; the bounds, after the control
                lbsr    exi             ;   stack's top (not in use)
                pshs    d
                ldb     2,s
                cmpb    #8
                lbhs    ev_syn
                aslb
                ldx     RT_CSP,u
                abx
                leax    2,x
                cmpx    RT_CSHI,u
                lbhi    fr_deep
                puls    d
                std     -2,x
                inc     ,s
                lda     ,y
                cmpa    #','
                beq     dim_l
                lda     #')'
                lbsr    ev_want
                ldd     1,s
                anda    #$3F
                aslb
                rola
                addd    RT_ARRS,u
                tfr     d,x
                lda     1,s
                clrb                    ; the kind, 0-2
                asla
                rolb
                asla
                rolb
                tfr     b,a
                ldb     ,s
                pshs    y
                ldy     RT_CSP,u
                lbsr    ar_dim
                puls    y
                lbsr    ev_ckc
                leas    1,s
dim_z           leas    2,s
                lda     ,y
                cmpa    #T_AS
                lbeq    st_nyet
                cmpa    #','
                lbne    rn_end
                leay    1,y
                bra     st_dim

st_random       lbsr    eos             ; RANDOMIZE [n]
                beq     rnd_t
                lbsr    exn
                bra     rnd_1
rnd_t           pshs    y
                jsr     [RT_HTIM,u]     ; (none: the time)
                puls    y
rnd_1           leax    RT_TKW,u
                lbsr    fp_sta
                ldd     RT_TKW,u
                eora    #$5A
                std     RT_RND+2,u
                ldd     RT_TKW+2,u
                orb     #1              ; (never all 0)
                std     RT_RND,u
                lbra    rn_end

;====================================================================== jumps
st_goto         lbsr    tg_find
go_x            ldd     RT_SL,u         ; to X, in RT_SL
                std     RT_CL,u
                tfr     x,y
                lbra    rn_l1
st_gosub        lbsr    tg_find
gosub_x         pshs    x
                lda     #F_SUB
                lbsr    fr_new
                puls    x
                bra     go_x
st_return       lda     #F_SUB
                lbsr    fr_find
                bcc     ret_1
                lda     #FE_RET
                lbra    ev_err
ret_1           ldy     -5,x
                ldd     -3,x
                std     RT_CL,u
                lbsr    fr_pop
                lbra    rn_end

st_on           lbsr    exi             ; ON n GOTO / GOSUB a, b, ...
                tsta
                lbmi    ev_ill
                pshs    d
                ldd     #0
                std     RT_ONY,u
                lda     ,y+
                pshs    a               ; 0 the word, 1 n
                cmpa    #T_GOTO
                beq     on_l
                cmpa    #T_GOSUB
                lbne    ev_syn
on_l            ldd     1,s
                subd    #1
                std     1,s
                bne     on_1
                sty     RT_ONY,u
on_1            lbsr    eos
                lbeq    ev_syn
                lbsr    sk_it
                cmpa    #'@'
                bne     on_2
                lbsr    sk_it
on_2            lda     ,y
                cmpa    #','
                bne     on_3
                leay    1,y
                bra     on_l
on_3            puls    a
                leas    2,s
                ldx     RT_ONY,u
                lbeq    rn_end          ; (none of them)
                pshs    a,y
                tfr     x,y
                lbsr    tg_find
                puls    a,y
                cmpa    #T_GOSUB
                lbeq    gosub_x
                lbra    go_x

st_end          lda     ,y
                cmpa    #T_IF           ; END IF, END SELECT: passed
                beq     end_1
                cmpa    #T_SELECT
                beq     end_1
                lbsr    eos
                lbeq    rn_fin
                cmpa    #T_SUB
                lbeq    st_nyet
                cmpa    #T_FUNCTION
                lbeq    st_nyet
                lbra    ev_syn
end_1           leay    1,y
                lbra    rn_end
st_stop         lbsr    eos
                lbne    ev_syn
                sty     RT_PC,u         ; (rn_cont goes on after it)
                lda     #FE_BRK
                lbra    ev_err

;---------------------------------------------------------------------- IF
st_if           bsr     if_c
if_1            tst     ,s+
                beq     if_no
if_go           lda     ,y              ; a line's number alone: GOTO
                cmpa    #TK_INT
                lbeq    st_goto
                lbra    rn_mid
if_no           lda     ,y              ; false: a block?
                beq     if_bk
                cmpa    #TK_REM
                beq     if_bk
                clrb                    ; one line: its own ELSE
if_l            lda     ,y
                lbeq    rn_nl
                lbsr    sk_it
                cmpa    #T_IF
                bne     if_2
                incb
if_2            cmpa    #T_ELSE
                bne     if_l
                decb
                bpl     if_l
                bra     if_go
if_bk           ldb     #E_IF
                lbsr    fe_go
                ldx     RT_SL,u
                stx     RT_CL,u
                leay    1,y
                cmpa    #T_ELSEIF
                beq     st_if
                cmpa    #T_ELSE
                lbeq    rn_mid
                leay    1,y             ; END IF
                lbra    rn_end
; the condition and THEN: left on the stack, 0 for false
if_c            lbsr    exn
                puls    x
                lda     <FAE
                pshs    a
                pshs    x
                lda     ,y
                cmpa    #T_GOTO         ; IF c GOTO n
                bne     ifc_1
                leay    1,y
                rts
ifc_1           lda     #T_THEN
                lbra    ev_want
; ELSE or ELSEIF come to: what was before it is done
st_else         tst     RT_LF,u
                lbeq    rn_nl           ; (a one-line IF's)
                ldb     #E_IF
                lbsr    fe_go
els_l           cmpa    #T_END
                beq     els_1
                ldb     #E_IF
                lbsr    fe_on
                bra     els_l
els_1           leay    2,y
fin_sl          ldx     RT_SL,u
                stx     RT_CL,u
                lbra    rn_end

;---------------------------------------------------------------------- SELECT
st_select       lda     #T_CASE
                lbsr    ev_want
                lbsr    ex
                lda     RT_VT,u
                sta     RT_SEL,u
                bmi     sel_s
                leax    RT_SEL+1,u
                lbsr    fp_sta
                bra     sel_1
sel_s           ldd     RT_VS,u
                std     RT_SEL+1,u
sel_1           ldb     #E_SEL
                lbsr    fe_go
sel_l           cmpa    #T_END
                beq     els_1           ; (none of them)
                leay    1,y
                lda     ,y
                cmpa    #T_ELSE
                bne     sel_t
                leay    1,y
                bra     fin_sl
sel_t           lda     ,y              ; a test
                cmpa    #T_IS
                bne     sel_v
                leay    1,y
                lbsr    ev_op           ; IS < x
                lbcs    ev_syn
                suba    #OP_REL
                lbls    ev_syn
                tfr     x,y
                pshs    a
                bsr     sel_c
                bra     sel_q
sel_v           bsr     sel_c           ; x, or x TO y
                ldb     ,y
                cmpb    #T_TO
                beq     sel_r
                ldb     #2
                pshs    b
                bra     sel_q
sel_r           leay    1,y
                pshs    a
                bsr     sel_c
                bita    #3              ; not above y
                bne     sel_r1
                clr     ,s
sel_r1          lda     ,s              ; nor below x
                ldb     #6
                stb     ,s
sel_q           bita    ,s+
                bne     sel_y
                lda     ,y
                cmpa    #','
                bne     sel_n
                leay    1,y
                bra     sel_t
sel_n           ldb     #E_SEL          ; no: the next CASE
                lbsr    fe_on
                bra     sel_l
sel_y           lbsr    sk_st
                lbra    fin_sl
; an expression against the value: A = 1 the value less, 2 equal, 4 greater
sel_c           lbsr    ex
                lda     RT_VT,u
                eora    RT_SEL,u
                lbmi    ev_type
                tst     RT_VT,u
                bmi     sec_s
                lbsr    fp_tfab
                leax    RT_SEL+1,u
                lbsr    fp_lda
                lbsr    fp_cmp
                bra     sec_x
sec_s           pshs    y
                ldx     RT_SEL+1,u
                ldy     RT_VS,u
                lbsr    st_cmp
                puls    y
                pshs    a
                ldx     RT_VS,u
                cmpx    RT_SEL+1,u
                beq     sec_1
                lbsr    ev_drop
sec_1           puls    a
sec_x           adda    #1              ; $FF, 0, 1 -> 1, 2, 4
                bne     sec_2
                lda     #1
                rts
sec_2           asla
                rts
; CASE come to: the one before it is done
st_case         ldb     #E_SEL
                lbsr    fe_go
cas_l           cmpa    #T_END
                lbeq    els_1
                ldb     #E_SEL
                lbsr    fe_on
                bra     cas_l

;---------------------------------------------------------------------- FOR
st_for          lda     ,y
                cmpa    #TK_VAR
                lbne    ev_syn
                ldd     1,y
                lbmi    ev_type         ; (a string)
                std     RT_TG,u
                pshs    d
                lda     3,y
                cmpa    #'='
                lbne    ev_syn          ; (an array's element)
                lbsr    fr_for          ; one of this name left: gone
                bcs     for_1
                lbsr    fr_pop
for_1           lbsr    do_let
                lda     #T_TO
                lbsr    ev_want
                lbsr    exn
                ldx     RT_CSP,u        ; its frame
                leax    FOR_SZ,x
                lbsr    fr_room
                leax    -FOR_SZ,x
                lbsr    fp_sta
                lda     ,y
                cmpa    #T_STEP
                bne     for_2
                leay    1,y
                lbsr    exn
                bra     for_3
for_2           ldd     #1
                lbsr    fp_fint
for_3           ldx     RT_CSP,u
                leax    -12,x
                lbsr    fp_sta
                ldx     RT_CSP,u
                puls    d
                std     -7,x
                sty     -5,x
                ldd     RT_CL,u
                std     -3,x
                lda     #F_FOR
                sta     -1,x
                bsr     for_in
                lbcc    rn_end
                bsr     for_v           ; not once
                lbsr    fr_pop
for_sk          ldb     #E_FOR
                lbsr    fe_go
                ldx     RT_SL,u
                stx     RT_CL,u
nxt_e           lda     ,y              ; NEXT a, b: b's turn
                cmpa    #','
                lbne    rn_end
                leay    1,y
                bra     nxt_1
for_v           ldx     RT_CSP,u
                rts
; the top FOR: C = 0 if its variable is within the limit
for_in          bsr     for_g
; (FA the variable)
for_lim         ldx     RT_CSP,u
                leax    -17,x
                lbsr    fp_ldb
                lbsr    fp_cmp
                ldx     RT_CSP,u
                tst     -11,x           ; the step's sign
                bpl     fol_u
                nega
fol_u           cmpa    #1
                beq     fol_o
                andcc   #$FE
                rts
fol_o           orcc    #1
                rts
; its variable: X its place, FA its value
for_g           bsr     for_v
                ldd     -7,x
                pshs    a
                anda    #$3F
                pshs    d
                aslb
                rola
                aslb
                rola
                addd    ,s++
                addd    RT_VARS,u
                tfr     d,x
                puls    a
                asla
                bmi     fog_i
                lbra    fp_lda
fog_i           pshs    x
                ldd     ,x
                lbsr    fp_fint
                puls    x,pc

st_next         lda     ,y
                cmpa    #TK_VAR
                beq     nxt_1
                lda     #F_FOR          ; the nearest
                lbsr    fr_find
                bra     nxt_2
nxt_1           lda     ,y
                cmpa    #TK_VAR
                lbne    ev_syn
                ldd     1,y
                std     RT_TG,u
                leay    3,y
                lbsr    fr_for
nxt_2           bcc     nxt_3
                lda     #FE_NEXT
                lbra    ev_err
nxt_3           stx     RT_CSP,u        ; (what was in it gone)
                bsr     for_g
                pshs    x
                ldx     RT_CSP,u
                leax    -12,x
                lbsr    fp_ldb
                lbsr    fp_add
                lbsr    ev_ckc
                lbsr    for_v
                lda     #$40
                anda    -7,x
                clr     RT_VT,u
                puls    x
                lbsr    put             ; (an integer: rounded, put back)
                lbsr    for_in
                bcs     nxt_4
                lbsr    for_v
                ldy     -5,x            ; round again
                ldd     -3,x
                std     RT_CL,u
                lbra    rn_end
nxt_4           lbsr    for_v
                lbsr    fr_pop
                lbra    nxt_e

;---------------------------------------------------------------------- loops
st_while        lbsr    fr_same         ; WHILE c
                pshs    y
                lbsr    exn
                tst     <FAE
                beq     whl_n
                pshs    y
                ldy     2,s
                lda     #F_WHILE
                lbsr    fr_new
                puls    y
                leas    2,s
                lbra    rn_end
whl_n           leas    2,s
lp_out          ldb     #E_LOOP         ; past the loop's end
                lbsr    fe_go
                leay    1,y
                lbsr    sk_st
                lbra    fin_sl

st_do           lbsr    fr_same         ; DO, DO WHILE c, DO UNTIL c; REPEAT
                pshs    y
                bsr     lp_c
                bcs     whl_n
                pshs    y
                ldy     2,s
                lda     #F_DO
                lbsr    fr_new
                puls    y
                leas    2,s
                lbra    rn_end
; WHILE c or UNTIL c at Y, or neither: C = 1 to leave the loop
lp_c            lda     ,y
                cmpa    #T_WHILE
                beq     lpc_w
                cmpa    #T_UNTIL
                beq     lpc_u
                andcc   #$FE
                rts
lpc_w           leay    1,y
                lbsr    exn
                tst     <FAE
                beq     lpc_y
lpc_n           andcc   #$FE
                rts
lpc_u           leay    1,y
                lbsr    exn
                tst     <FAE
                beq     lpc_n
lpc_y           orcc    #1
                rts

st_until        leay    -1,y            ; REPEAT's end
st_wend
st_loop         lda     #F_WHILE+F_DO
                lbsr    fr_find
                bcc     loo_1
                lda     #FE_LOOP
                lbra    ev_err
loo_1           stx     RT_CSP,u        ; (what was in it gone)
                bsr     lp_c
                ldx     RT_CSP,u
                bcs     loo_x
                ldy     -5,x
                ldd     -3,x
                std     RT_CL,u
                lda     -1,x
                cmpa    #F_WHILE
                lbeq    st_while
                bra     st_do
loo_x           lbsr    fr_pop
                lbra    rn_end

st_exit         lda     ,y+
                cmpa    #T_FOR
                beq     exi_f
                cmpa    #T_DO
                beq     exi_l
                cmpa    #T_WHILE
                beq     exi_l
                cmpa    #T_SUB
                lbeq    st_nyet
                cmpa    #T_FUNCTION
                lbeq    st_nyet
                lbra    ev_syn
exi_l           lda     #F_WHILE+F_DO
                lbsr    fr_find
                bcc     exi_1
                lda     #FE_LOOP
                lbra    ev_err
exi_1           lbsr    fr_pop
                lbra    lp_out
exi_f           lda     #F_FOR
                lbsr    fr_find
                lbcs    nxt_2
                lbsr    fr_pop
                lbra    for_sk

;====================================================================== printing
o_cr            lda     #13
o_ch            pshs    a
                jsr     [RT_HOUT,u]
                puls    a
                cmpa    #13
                beq     och_c
                inc     RT_COL,u
                rts
och_c           clr     RT_COL,u
                rts
o_sp            lda     #' '
                bra     o_ch
; B characters at X
o_str           tstb
                beq     ost_x
ost_l           lda     ,x+
                pshs    b
                bsr     o_ch
                puls    b
                decb
                bne     ost_l
ost_x           rts
; a 0-ended text at X
o_txt           lda     ,x+
                beq     ost_x
                bsr     o_ch
                bra     o_txt

st_print        clrb                    ; B: 0 a new line at the end
prt_l           lbsr    eos
                lbeq    prt_e
                cmpa    #';'
                beq     prt_s
                cmpa    #','
                beq     prt_c
                cmpa    #T_TAB
                beq     prt_t
                cmpa    #T_SPC
                beq     prt_p
                lbsr    ex
                tst     RT_VT,u
                bmi     prt_x
                pshs    y               ; a number: " 5 " or "-5 "
                leay    RT_TKW,u
                tst     <FAE
                beq     prt_1
                tst     <FAS
                bne     prt_2
prt_1           lda     #' '
                sta     ,y+
prt_2           lbsr    fp_str
                lda     #' '
                sta     ,y+
                clr     ,y
                leax    RT_TKW,u
                bsr     o_txt
                puls    y
                bra     st_print
prt_x           ldx     RT_VS,u
                ldb     ,x
                ldx     1,x
                bsr     o_str
                ldx     RT_VS,u
                lbsr    ev_drop
                bra     st_print
prt_s           leay    1,y
prt_m           ldb     #1
                bra     prt_l
prt_c           leay    1,y             ; the next column of 14
prc_l           bsr     o_sp
                lda     RT_COL,u
prc_m           beq     prt_m
                suba    #14
                bhs     prc_m
                bra     prc_l
prt_t           bsr     prt_n           ; TAB(n): to column n, from 1
                tstb
                beq     prt_t0
                decb
prt_t0
                cmpb    RT_COL,u
                bhs     prt_t1
                pshs    b
                lbsr    o_cr
                puls    b
prt_t1          cmpb    RT_COL,u
                beq     prt_m
                pshs    b
                lbsr    o_sp
                puls    b
                bra     prt_t1
prt_p           bsr     prt_n           ; SPC(n)
prt_p1          tstb
                beq     prt_m
                pshs    b
                lbsr    o_sp
                puls    b
                decb
                bra     prt_p1
prt_e           tstb
                lbne    rn_end
                lbsr    o_cr
                lbra    rn_end
prt_n           leay    1,y             ; (n), 0-255: B
                lda     #'('
                lbsr    ev_want
                lbsr    exi
                tsta
                lbne    ev_ill
                pshs    b
                lda     #')'
                lbsr    ev_want
                puls    b,pc

st_cls          jsr     [RT_HCLS,u]
                clr     RT_COL,u
                lbra    rn_end
st_locate       lbsr    exi             ; LOCATE row, column
                tsta
                lbne    ev_ill
                pshs    b
                lda     #','
                lbsr    ev_want
                lbsr    exi
                tsta
                lbne    ev_ill
                tstb
                lbeq    ev_ill
                puls    a
                tsta
                lbeq    ev_ill
                jsr     [RT_HLOC,u]
                decb
                stb     RT_COL,u
                lbra    rn_end

;====================================================================== fields
; the next field of a list ("a, b", "x y"): X = the list's 4 bytes: RT_FX,
; RT_FB the field, spaces round it off; C = 1: there is none
fld             tst     3,x
                bne     fld_0
                orcc    #1
                rts
fld_0           pshs    x,y
                ldy     ,x
                ldb     2,x
                clr     3,x
fld_s           tstb
                beq     fld_p
                lda     ,y
                cmpa    #' '
                bne     fld_p
                leay    1,y
                decb
                bra     fld_s
fld_p           clr     RT_FB,u
                tstb
                beq     fld_pl
                lda     ,y
                cmpa    #'"'
                bne     fld_pl
                leay    1,y             ; in quotes
                decb
                sty     RT_FX,u
fld_q           tstb
                beq     fld_x
                decb
                lda     ,y+
                cmpa    #'"'
                beq     fld_c
                inc     RT_FB,u
                bra     fld_q
fld_pl          sty     RT_FX,u
fld_u           tstb
                beq     fld_tr
                lda     ,y
                cmpa    #','
                beq     fld_tr
                leay    1,y
                decb
                inc     RT_FB,u
                bra     fld_u
fld_tr          pshs    b,x             ; spaces after it
                ldx     RT_FX,u
                ldb     RT_FB,u
                abx
fld_t1          tst     RT_FB,u
                beq     fld_t2
                lda     ,-x
                cmpa    #' '
                bne     fld_t2
                dec     RT_FB,u
                bra     fld_t1
fld_t2          puls    b,x
fld_c           tstb                    ; the comma after it
                beq     fld_x
                decb
                lda     ,y+
                cmpa    #','
                bne     fld_c
                inc     3,x
fld_x           sty     ,x
                stb     2,x
                andcc   #$FE
                puls    x,y,pc

; the field into X, its kind A; C = 1: not a number
fld_in          pshs    a,x
                tsta
                bpl     fdi_n
                lbsr    ev_tmp
                ldb     RT_FB,u
                stb     ,x
                ldd     RT_FX,u
                std     1,x
                lbsr    ev_sv
fdi_p           puls    a,x
                lbsr    put
                lbsr    ev_tfree
                andcc   #$FE
                rts
fdi_n           pshs    y
                ldx     RT_FX,u
                leay    RT_TKW,u
                ldb     RT_FB,u
                beq     fdi_0           ; (nothing: 0)
                cmpb    #39
                bhi     fdi_f
fdi_l           lda     ,x+
                sta     ,y+
                decb
                bne     fdi_l
                clr     ,y
                leay    RT_TKW,u
                lbsr    fp_val
                bcs     fdi_f
                tst     ,y
                bne     fdi_f
                bra     fdi_1
fdi_0           clr     <FAE
fdi_1           puls    y
                clr     RT_VT,u
                bra     fdi_p
fdi_f           puls    y
                leas    3,s
                orcc    #1
                rts

;---------------------------------------------------------------------- INPUT
st_line         lda     #T_INPUT        ; LINE INPUT: a whole line
                lbsr    ev_want
                bsr     inp_p
                clr     RT_INQ,u        ; (no "? ")
                lbsr    inp_r
                lbsr    lv
                tsta
                lbpl    ev_type
                pshs    a,x
                ldx     RT_LBUF,u
                stx     RT_FX,u
                ldb     RT_IST+2,u
                stb     RT_FB,u
                puls    a,x
                lbsr    fld_in
                lbra    rn_end
st_input        bsr     inp_p
                sty     RT_INY,u
inp_a           bsr     inp_r
inp_l           lbsr    lv
                pshs    a,x
                leax    RT_IST,u
                lbsr    fld
                puls    a,x
                bcs     inp_b
                lbsr    fld_in
                bcs     inp_b
                lda     ,y
                cmpa    #','
                bne     inp_e
                leay    1,y
                bra     inp_l
inp_e           tst     RT_IST+3,u      ; more typed than asked for?
                lbeq    rn_end
inp_b           leax    s_redo,pcr      ; again
                lbsr    o_txt
                ldy     RT_INY,u
                bra     inp_a
; the prompt: "text" and ; ("? " after it) or , (not)
inp_p           lda     #1
                sta     RT_INQ,u
                lda     ,y
                cmpa    #TK_STR
                bne     inp_x
                ldb     1,y
                leax    2,y
                lbsr    o_str
                lbsr    sk_it
                lda     ,y+
                cmpa    #';'
                beq     inp_x
                clr     RT_INQ,u
                cmpa    #','
                lbne    ev_syn
inp_x           rts
; a line typed, ready for fld
inp_r           tst     RT_INQ,u
                beq     inr_1
                leax    s_ques,pcr
                lbsr    o_txt
inr_1           ldx     RT_LBUF,u
                ldb     #250
                jsr     [RT_HINL,u]
                lbcs    ev_err
                clr     RT_COL,u
                stx     RT_IST,u
                clrb
inr_l           tst     ,x+
                beq     inr_2
                incb
                bra     inr_l
inr_2           stb     RT_IST+2,u
                lda     #1
                sta     RT_IST+3,u
                rts
s_ques          fcc     "? "
                fcb     0
s_redo          fcc     "Type it again"
                fcb     13,0

;---------------------------------------------------------------------- READ
st_read         lbsr    lv
                pshs    a,x
rea_1           leax    RT_DST,u
                lbsr    fld
                bcc     rea_2
                bsr     dt_next
                bra     rea_1
rea_2           puls    a,x
                lbsr    fld_in
                lbcs    ev_syn
                lda     ,y
                cmpa    #','
                lbne    rn_end
                leay    1,y
                bra     st_read
; the next DATA made the list
dt_next         pshs    y
                ldx     RT_DSL,u
                beq     dtn_n
                stx     RT_SL,u
                ldy     RT_DSY,u
                lda     ,y
                tst     RT_DSF,u
                bne     dtn_1
dtn_l           lbsr    sc_st
                bcs     dtn_n
dtn_1           clr     RT_DSF,u
                cmpa    #T_DATA
                bne     dtn_l
                sty     RT_DSY,u
                ldx     RT_SL,u
                stx     RT_DSL,u
                leay    1,y             ; TK_RAW, a length, the text
                ldb     1,y
                leay    2,y
                sty     RT_DST,u
                stb     RT_DST+2,u
                lda     #1
                sta     RT_DST+3,u
                puls    y,pc
dtn_n           lda     #FE_DATA
                lbra    ev_err
st_restore      lbsr    eos
                bne     rst_1
                bsr     dt_top
                lbra    rn_end
rst_1           lbsr    tg_find
                ldd     RT_SL,u
                bsr     dt_set
                lbra    rn_end
dt_top          pshs    y
                ldd     #0
                ldx     RT_PRG,u
                tst     ,x
                beq     dtt_1
                pshs    x
                lbsr    ln_st
                tfr     y,x
                puls    d
dtt_1           bsr     dt_set
                puls    y,pc
dt_set          std     RT_DSL,u        ; D the line, X the statement
                stx     RT_DSY,u
                clr     RT_DST+3,u
                lda     #1
                sta     RT_DSF,u
                andcc   #$FE
                rts

;====================================================================== messages
rn_msg          pshs    a
                leax    rm_tab,pcr
                cmpa    #FE_CONT
                bhi     rmg_x
rmg_l           dec     ,s
                bmi     rmg_x
rmg_s           tst     ,x+
                bne     rmg_s
                bra     rmg_l
rmg_x           puls    a,pc
rm_tab          fcn     "Error"
                fcn     "Number too big"
                fcn     "Division by zero"
                fcn     "Syntax error"
                fcn     "Value not allowed"
                fcn     "Out of memory"
                fcn     "Subscript out of range"
                fcn     "Array already made"
                fcn     "Text too long"
                fcn     "Number and text mixed"
                fcn     "Expression too complex"
                fcn     "No such line or label"
                fcn     "NEXT without FOR"
                fcn     "RETURN without GOSUB"
                fcn     "Out of DATA"
                fcn     "Loop end without a start"
                fcn     "No end to this block"
                fcn     "Nested too deep"
                fcn     "Not in this version yet"
                fcn     "Stopped"
                fcn     "Nothing to continue"
