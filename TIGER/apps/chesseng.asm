; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; chesseng.asm - the chess engine for Chess (included by apps/chess.asm,
; and by tools/test_chess.py's wrapper for the move counts).
;
; The includer defines ce_ws: CE_WS bytes of workspace; ce_newgame sets
; it up. Everything is position independent.
;
; Board: 0x88, 128 bytes, square = rank * 16 + file (rank 0 = rank 1,
; White's side; a square with $88 set is off the board). Pieces: 0 empty,
; 1-6 P N B R Q K for White, 9-14 for Black (bit 3 = Black).
; A move is two bytes: from, to. A promotion carries its piece in bits 7
; and 3 of "to" (never set in a square): $00 queen, $08 rook, $80
; bishop, $88 knight.
; Scores are 16-bit signed centipawns. ce_score is White's (material and
; piece-square tables after Michniewski's "simplified evaluation"); it is
; updated by ce_make and put back by ce_unmake.
;
; Calls:
;   ce_newgame              the starting position, White to move
;   ce_try   A from, B to   (to's promotion bits from the caller): made if
;                           legal (carry clear), else carry set
;   ce_think A depth        the computer's move -> D = from, to (0: none)
;   ce_play  A from, B to   a move known legal (ce_think's) made
;   ce_back                 the last move taken back (carry set: none)
;   ce_state                A = 0 play on, 1 check, 2 checkmate,
;                           3 stalemate, 4 the move limit (a draw)
;   ce_gen, ce_make, ce_unmake, ce_illegal, ce_incheck, ce_att: the parts
;----------------------------------------------------------------------
CE_MATE         equ     30000
CE_INF          equ     32000
CE_MAXPLY       equ     10              ; the search's deepest ply
CE_GMAX         equ     120             ; game plies kept (then a draw)
CE_UNDO         equ     8               ; bytes an undo record
CE_MSTK         equ     1024            ; the move stack

ce_board        equ     ce_ws           ; 128
ce_side         equ     ce_ws+128       ; 0 White, 8 Black to move
ce_castle       equ     ce_ws+129       ; 1 WK, 2 WQ, 4 BK, 8 BQ
ce_ep           equ     ce_ws+130       ; the en passant square, $FF none
ce_ksq          equ     ce_ws+131       ; 2: the kings' squares
ce_score        equ     ce_ws+133       ; 2
ce_ply          equ     ce_ws+135       ; from the search's root
ce_hp           equ     ce_ws+136       ; 2: the undo records' top
ce_msp          equ     ce_ws+138       ; 2: the move stack's top
ce_best         equ     ce_ws+140       ; 2: the root's best move
ce_gply         equ     ce_ws+142       ; game plies made
ce_cap          equ     ce_ws+143       ; ce_gen: captures only
cg_from         equ     ce_ws+144
cg_n            equ     ce_ws+145
cg_dir          equ     ce_ws+146
cg_r2           equ     ce_ws+147
cg_pr           equ     ce_ws+148
at_sq           equ     ce_ws+149
at_t1           equ     ce_ws+150
at_t2           equ     ce_ws+151
cv_p            equ     ce_ws+152
cv_sq           equ     ce_ws+153
cv_f            equ     ce_ws+154
mk_t            equ     ce_ws+155
mk_p            equ     ce_ws+156
cc_base         equ     ce_ws+157
cc_rights       equ     ce_ws+158
ce_nodes        equ     ce_ws+159       ; 2 (counted for the tests)
ce_undo         equ     ce_ws+161       ; CE_UNDO * (CE_GMAX + CE_MAXPLY + 4)
ce_mstk         equ     ce_undo+CE_UNDO*(CE_GMAX+CE_MAXPLY+4)
CE_WS           equ     ce_mstk+CE_MSTK-ce_ws

;----------------------------------------------------------------------
; The starting position
;----------------------------------------------------------------------
ce_newgame      pshs    d,x,y
                leax    ce_ws,pcr
                ldy     #161
cn_clr          clr     ,x+
                leay    -1,y
                bne     cn_clr
                leax    ce_board,pcr
                leay    ce_init,pcr
                clrb
cn_back         lda     b,y             ; rank 1
                sta     b,x
                ora     #8
                addb    #112
                sta     b,x             ; rank 8
                subb    #96
                lda     #1
                sta     b,x             ; rank 2: White's pawns
                addb    #80
                lda     #9
                sta     b,x             ; rank 7: Black's
                subb    #95             ; (the next file)
                cmpb    #8
                blo     cn_back
                lda     #15
                sta     ce_castle,pcr
                lda     #$FF
                sta     ce_ep,pcr
                ldd     #4*256+116
                std     ce_ksq,pcr
                leax    ce_undo,pcr
                stx     ce_hp,pcr
                leax    ce_mstk,pcr
                stx     ce_msp,pcr
                puls    d,x,y,pc        ; (score 0: the position is even)
ce_init         fcb     4,2,3,5,6,3,2,4

;----------------------------------------------------------------------
; ce_gen: the side to move's moves (pseudo-legal: one may leave its own
; king in check) stored at U, two bytes each; U returned past them.
; ce_cap non-zero: captures and queen promotions only. Keeps Y.
;----------------------------------------------------------------------
ce_gen          pshs    y
                leay    ce_board,pcr
                lda     ce_side,pcr     ; the pawns' direction and ranks
                bne     cg_bset
                ldd     #16*256+$10     ; +16; start on $1x
                std     cg_dir,pcr
                lda     #$70            ; promote on $7x
                sta     cg_pr,pcr
                bra     cg_go
cg_bset         ldd     #$F060          ; -16; start on $6x
                std     cg_dir,pcr
                clr     cg_pr,pcr       ; promote on $0x
cg_go           clrb
cg_loop         lda     b,y
                beq     cg_nx
                eora    ce_side,pcr     ; bit 3 clear: one of ours
                bita    #8
                bne     cg_nx
                stb     cg_from,pcr
                anda    #7
                deca
                lsla
                leax    cg_tab,pcr
                ldd     a,x
                leax    d,x
                jsr     ,x
                ldb     cg_from,pcr
cg_nx           incb
                bitb    #8
                beq     cg_ok
                addb    #8
cg_ok           cmpb    #$80
                blo     cg_loop
                puls    y,pc
cg_tab          fdb     cg_pawn-cg_tab,cg_knight-cg_tab,cg_bishop-cg_tab
                fdb     cg_rook-cg_tab,cg_queen-cg_tab,cg_king-cg_tab

; a move from cg_from to B (keeps B)
cg_add          lda     cg_from,pcr
                sta     ,u+
                stb     ,u+
                rts

cg_knight       leax    ce_kn,pcr
                bra     cg_step8
cg_king         leax    ce_kg,pcr
                bsr     cg_step8
                tst     ce_cap,pcr
                bne     ck_x
                lbra    cg_castle
ck_x            rts
; eight steps at X
cg_step8        lda     #8
                sta     cg_n,pcr
cs_l            ldb     cg_from,pcr
                addb    ,x+
                bitb    #$88
                bne     cs_nx
                lda     b,y
                beq     cs_q
                eora    ce_side,pcr
                bita    #8
                beq     cs_nx           ; ours
                bsr     cg_add
                bra     cs_nx
cs_q            tst     ce_cap,pcr
                bne     cs_nx
                bsr     cg_add
cs_nx           dec     cg_n,pcr
                bne     cs_l
                rts

; sliders: X = the directions, A = how many
cg_bishop       leax    ce_kg+4,pcr     ; the diagonals
                lda     #4
                bra     cg_slide
cg_rook         leax    ce_kg,pcr       ; the files and ranks
                lda     #4
                bra     cg_slide
cg_queen        leax    ce_kg,pcr
                lda     #8
cg_slide        sta     cg_n,pcr
csl_d           ldb     cg_from,pcr
csl_l           addb    ,x
                bitb    #$88
                bne     csl_nd
                lda     b,y
                bne     csl_hit
                tst     ce_cap,pcr
                bne     csl_l
                bsr     cg_add
                bra     csl_l
csl_hit         eora    ce_side,pcr
                bita    #8
                beq     csl_nd
                lbsr     cg_add
csl_nd          leax    1,x
                dec     cg_n,pcr
                bne     csl_d
                rts

; pawns
cg_pawn         ldb     cg_from,pcr     ; one forward
                addb    cg_dir,pcr
                lda     b,y
                bne     cp_caps
                bsr     cp_quiet
                tst     ce_cap,pcr      ; two forward from the start
                bne     cp_caps
                lda     cg_from,pcr
                anda    #$F0
                cmpa    cg_r2,pcr
                bne     cp_caps
                addb    cg_dir,pcr
                lda     b,y
                bne     cp_caps
                lbsr     cg_add
cp_caps         ldb     cg_from,pcr     ; the captures, either side
                addb    cg_dir,pcr
                decb
                bsr     cp_one
                ldb     cg_from,pcr
                addb    cg_dir,pcr
                incb
cp_one          bitb    #$88
                bne     cp_r
                lda     b,y
                beq     cp_ep
                eora    ce_side,pcr
                bita    #8
                beq     cp_r
                tfr     b,a             ; a capture: a promotion or plain
                anda    #$F0
                cmpa    cg_pr,pcr
                beq     cp_pro
                lbra     cg_add
cp_ep           cmpb    ce_ep,pcr
                bne     cp_r
                lbra     cg_add
cp_r            rts
; one forward to B (empty): a promotion always, else unless captures only
cp_quiet        tfr     b,a
                anda    #$F0
                cmpa    cg_pr,pcr
                beq     cp_pro
                tst     ce_cap,pcr
                bne     cp_r
                lbra     cg_add
cp_pro          lbsr     cg_add          ; queen
                tst     ce_cap,pcr
                bne     cp_r
                orb     #$08            ; rook
                lbsr     cg_add
                eorb    #$88            ; bishop
                lbsr     cg_add
                orb     #$08            ; knight
                lbsr    cg_add
                andb    #$77
                rts

; castling (the king is on its square while a right is there)
cg_castle       clrb
                lda     ce_castle,pcr
                tst     ce_side,pcr
                beq     cc_go
                lsra
                lsra
                ldb     #112
cc_go           stb     cc_base,pcr
                anda    #3
                beq     cc_x
                sta     cc_rights,pcr
                addb    #4              ; not out of check
                lda     ce_side,pcr
                eora    #8
                lbsr    ce_att
                bcs     cc_x
                lda     cc_rights,pcr   ; the short side
                bita    #1
                beq     cc_long
                ldb     cc_base,pcr
                addb    #5
                lda     b,y
                bne     cc_long
                incb
                lda     b,y
                bne     cc_long
                lda     ce_side,pcr     ; f and g not attacked
                eora    #8
                decb
                lbsr    ce_att
                bcs     cc_long
                incb
                lbsr    ce_att
                bcs     cc_long
                bsr     cc_add
cc_long         lda     cc_rights,pcr   ; the long side
                bita    #2
                beq     cc_x
                ldb     cc_base,pcr
                incb
                lda     b,y             ; b, c, d empty
                bne     cc_x
                incb
                lda     b,y
                bne     cc_x
                incb
                lda     b,y
                bne     cc_x
                lda     ce_side,pcr     ; d and c not attacked
                eora    #8
                lbsr    ce_att
                bcs     cc_x
                decb
                lbsr    ce_att
                bcs     cc_x
cc_add          lda     cc_base,pcr     ; king from e to B
                adda    #4
                sta     cg_from,pcr
                lbra    cg_add
cc_x            rts

ce_kn           fcb     33,31,18,14,-14&255,-18&255,-31&255,-33&255
ce_kg           fcb     1,-1&255,16,-16&255,15,17,-15&255,-17&255

;----------------------------------------------------------------------
; ce_att: is square B attacked by colour A (0 or 8)? Carry set if so.
; Keeps every register.
;----------------------------------------------------------------------
ce_att          pshs    d,x,y
                leay    ce_board,pcr
                stb     at_sq,pcr
                tsta                    ; pawns
                bne     at_bp
                lda     #1
                subb    #15
                bsr     at_is
                bcs     at_hit
                subb    #2
                bsr     at_is
                bcs     at_hit
                bra     at_kn
at_bp           lda     #9
                addb    #15
                bsr     at_is
                bcs     at_hit
                addb    #2
                bsr     at_is
                bcs     at_hit
at_kn           lda     ,s              ; knights
                ora     #2
                leax    ce_kn,pcr
                bsr     at_step
                bcs     at_hit
                lda     ,s              ; the king
                ora     #6
                leax    ce_kg,pcr
                bsr     at_step
                bcs     at_hit
                lda     ,s              ; rooks and queens, on the files and
                ora     #4              ;   ranks
                leax    ce_kg,pcr
                bsr     at_ray
                bcs     at_hit
                lda     ,s              ; bishops and queens, diagonally
                ora     #3
                leax    ce_kg+4,pcr
                bsr     at_ray
                bcs     at_hit
                puls    d,x,y
                andcc   #~1
                rts
at_hit          puls    d,x,y
                orcc    #1
                rts
; piece A on square B? (carry set)
at_is           bitb    #$88
                bne     at_no
                cmpa    b,y
                bne     at_no
                orcc    #1
                rts
at_no           andcc   #~1
                rts
; eight steps at X from at_sq: piece A there?
at_step         sta     at_t1,pcr
                lda     #8
                sta     cg_n,pcr
ats_l           ldb     at_sq,pcr
                addb    ,x+
                bitb    #$88
                bne     ats_n
                lda     b,y
                cmpa    at_t1,pcr
                beq     at_yes
ats_n           dec     cg_n,pcr
                bne     ats_l
                bra     at_no
at_yes          orcc    #1
                rts
; four rays at X from at_sq: is the first piece met A, or the queen of
; A's colour?
at_ray          sta     at_t1,pcr
                anda    #8
                ora     #5
                sta     at_t2,pcr
                lda     #4
                sta     cg_n,pcr
atr_d           ldb     at_sq,pcr
atr_l           addb    ,x
                bitb    #$88
                bne     atr_n
                lda     b,y
                beq     atr_l
                cmpa    at_t1,pcr
                beq     at_yes
                cmpa    at_t2,pcr
                beq     at_yes
atr_n           leax    1,x
                dec     cg_n,pcr
                bne     atr_d
                bra     at_no

; ce_illegal (after ce_make): is the side that moved in check? Carry set
; if so. ce_incheck: is the side to move? Both keep every register.
ce_illegal      pshs    d,x
                lda     ce_side,pcr
                eora    #8
                bra     ci_go
ce_incheck      pshs    d,x
                lda     ce_side,pcr
ci_go           pshs    a               ; ,s the king's colour
                lsra
                lsra
                lsra
                leax    ce_ksq,pcr
                ldb     a,x
                puls    a
                eora    #8              ; attacked by the other colour
                lbsr     ce_att
                puls    d,x,pc          ; (PULS keeps the carry)

;----------------------------------------------------------------------
; ce_val: A = a piece, B = its square -> D = its value, White's way
; (Black's negative). Keeps X, Y, U.
;----------------------------------------------------------------------
ce_val          pshs    x
                sta     cv_p,pcr
                tfr     b,a
                anda    #7
                sta     cv_f,pcr
                tfr     b,a
                lsra
                lsra
                lsra
                lsra                    ; the rank
                ldb     cv_p,pcr
                bitb    #8
                beq     cv_w
                eora    #7              ; Black's: seen from its own side
cv_w            lsla
                lsla
                lsla
                adda    cv_f,pcr        ; 0-63
                pshs    a
                ldb     cv_p,pcr
                andb    #7
                decb
                lda     #64
                mul
                leax    ce_pst,pcr
                leax    d,x
                puls    b
                abx
                ldb     ,x              ; the square's bonus, signed
                sex
                pshs    d
                ldb     cv_p,pcr
                andb    #7
                lslb
                leax    ce_mat-2,pcr
                abx
                ldd     ,x
                addd    ,s++
                pshs    d
                lda     cv_p,pcr
                bita    #8
                puls    d               ; (PULS keeps the flags)
                beq     cv_x
                coma
                comb
                addd    #1
cv_x            puls    x,pc

; ce_score -= / += the value of piece A on B (keep every register)
mk_sub          pshs    d,x
                bsr     ce_val
                pshs    d
                ldd     ce_score,pcr
                subd    ,s++
                std     ce_score,pcr
                puls    d,x,pc
mk_add          pshs    d,x
                bsr     ce_val
                addd    ce_score,pcr
                std     ce_score,pcr
                puls    d,x,pc

;----------------------------------------------------------------------
; ce_make: A = from, B = to (with promotion bits). No checks: the move is
; one of ce_gen's. An undo record is pushed: from, to, the piece taken,
; castling rights, en passant square, score (2), the piece moved.
; ce_unmake: the last one taken back. Both keep every register.
;----------------------------------------------------------------------
ce_make         pshs    d,x,y,u
                leay    ce_board,pcr
                ldu     ce_hp,pcr
                std     ,u
                lda     ce_castle,pcr
                sta     3,u
                lda     ce_ep,pcr
                sta     4,u
                ldx     ce_score,pcr
                stx     5,u
                ldb     ,u              ; lift the piece
                lda     b,y
                sta     7,u
                sta     mk_p,pcr
                clr     b,y
                bsr     mk_sub
                ldb     1,u             ; what it takes
                andb    #$77
                stb     mk_t,pcr
                lda     b,y
                sta     2,u
                beq     mk_noc
                bsr     mk_sub
mk_noc          lda     mk_p,pcr
                anda    #7
                cmpa    #1
                bne     mk_put
                ldb     mk_t,pcr        ; a pawn: en passant?
                cmpb    4,u
                bne     mk_prom
                lda     ce_side,pcr     ; the pawn taken is behind "to"
                bne     mk_epb
                subb    #16
                bra     mk_ep2
mk_epb          addb    #16
mk_ep2          lda     b,y
                bsr     mk_sub
                clr     b,y
mk_prom         ldb     mk_t,pcr        ; to the last rank: promoted
                andb    #$70
                beq     mk_pro
                cmpb    #$70
                bne     mk_put
mk_pro          ldb     1,u
                andb    #$88
                lda     #5              ; $00 queen
                tstb
                beq     mk_pp
                deca                    ; $08 rook
                cmpb    #$08
                beq     mk_pp
                deca                    ; $80 bishop
                cmpb    #$80
                beq     mk_pp
                deca                    ; $88 knight
mk_pp           ldb     mk_p,pcr
                andb    #8
                pshs    b
                ora     ,s+
                sta     mk_p,pcr
mk_put          lda     mk_p,pcr        ; set it down
                ldb     mk_t,pcr
                sta     b,y
                lbsr    mk_add
                anda    #7
                cmpa    #6
                bne     mk_cr
                lda     ce_side,pcr     ; a king: its square, and castling
                lsra
                lsra
                lsra
                leax    ce_ksq,pcr
                stb     a,x
                subb    ,u
                cmpb    #2
                beq     mk_ks
                cmpb    #$FE
                bne     mk_cr
                ldb     ,u              ; the long side: the rook a -> d
                subb    #4
                lda     ,u
                deca
                bsr     mk_rook
                bra     mk_cr
mk_ks           ldb     ,u              ; the short side: the rook h -> f
                addb    #3
                lda     ,u
                inca
                bsr     mk_rook
mk_cr           ldb     ,u              ; the rights lost
                bsr     mk_rights
                ldb     mk_t,pcr
                bsr     mk_rights
                lda     #$FF            ; a pawn's two steps: en passant
                sta     ce_ep,pcr
                lda     7,u
                anda    #7
                cmpa    #1
                bne     mk_end
                ldb     mk_t,pcr
                subb    ,u
                cmpb    #32
                beq     mk_ep
                cmpb    #$E0
                bne     mk_end
mk_ep           ldb     ,u
                addb    mk_t,pcr
                lsrb
                stb     ce_ep,pcr
mk_end          lda     ce_side,pcr
                eora    #8
                sta     ce_side,pcr
                inc     ce_ply,pcr
                leau    CE_UNDO,u
                stu     ce_hp,pcr
                ldx     ce_nodes,pcr
                leax    1,x
                stx     ce_nodes,pcr
                puls    d,x,y,u,pc

; the rook from B to A
mk_rook         pshs    a
                lda     b,y
                lbsr    mk_sub
                clr     b,y
                ldb     ,s+
                sta     b,y
                lbra    mk_add

; B = a square: a king or rook moving from it, or taken on it, loses
; that castling right
mk_rights       leax    mk_rtab,pcr
mkr_l           lda     ,x++
                cmpa    #$FF
                beq     mkr_x
                pshs    b
                cmpa    ,s+
                bne     mkr_l
                lda     -1,x
                anda    ce_castle,pcr
                sta     ce_castle,pcr
mkr_x           rts
mk_rtab         fcb     0,$FD,4,$FC,7,$FE,112,$F7,116,$F3,119,$FB,$FF

ce_unmake       pshs    d,x,y,u
                leay    ce_board,pcr
                ldu     ce_hp,pcr
                leau    -CE_UNDO,u
                stu     ce_hp,pcr
                lda     ce_side,pcr
                eora    #8
                sta     ce_side,pcr
                dec     ce_ply,pcr
                ldb     1,u             ; "to": what was there
                andb    #$77
                stb     mk_t,pcr
                lda     2,u
                sta     b,y
                ldb     ,u              ; "from": the piece, as it was
                lda     7,u
                sta     b,y
                anda    #7
                cmpa    #1
                bne     um_k
                ldb     mk_t,pcr        ; a pawn taken en passant
                cmpb    4,u
                bne     um_r
                lda     ce_side,pcr
                bne     um_epb
                subb    #16
                bra     um_ep2
um_epb          addb    #16
um_ep2          lda     ce_side,pcr
                eora    #8
                ora     #1
                sta     b,y
                bra     um_r
um_k            cmpa    #6
                bne     um_r
                lda     ce_side,pcr     ; a king: its square, its rook
                lsra
                lsra
                lsra
                leax    ce_ksq,pcr
                ldb     ,u
                stb     a,x
                ldb     mk_t,pcr
                subb    ,u
                cmpb    #2
                beq     um_ks
                cmpb    #$FE
                bne     um_r
                ldb     ,u              ; the rook d -> a
                decb
                lda     b,y
                clr     b,y
                subb    #3
                sta     b,y
                bra     um_r
um_ks           ldb     ,u              ; the rook f -> h
                incb
                lda     b,y
                clr     b,y
                addb    #2
                sta     b,y
um_r            lda     3,u
                sta     ce_castle,pcr
                lda     4,u
                sta     ce_ep,pcr
                ldx     5,u
                stx     ce_score,pcr
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; The search: negamax with alpha-beta, then captures to quiet (MVV).
; ce_ab: A = depth, X = alpha, Y = beta -> D = the score for the side
; to move. At ply 0 the best move goes to ce_best.
;----------------------------------------------------------------------
AB_DEP          equ     0
AB_LEG          equ     1
AB_AL           equ     2
AB_BE           equ     4
AB_BST          equ     6
AB_ST           equ     8
AB_CUR          equ     10
AB_END          equ     12
AB_SZ           equ     14

ce_ab           tsta
                lbeq    ce_qs
                leas    -AB_SZ,s
                sta     AB_DEP,s
                clr     AB_LEG,s
                stx     AB_AL,s
                sty     AB_BE,s
                ldd     #-CE_INF
                std     AB_BST,s
                ldu     ce_msp,pcr
                stu     AB_ST,s
                clr     ce_cap,pcr
                lbsr    ce_gen
                stu     AB_END,s
                stu     ce_msp,pcr
                ldu     AB_ST,s         ; captures first: a partition
                tfr     u,x
                leay    ce_board,pcr
ab_part         cmpx    AB_END,s
                bhs     ab_pd
                ldb     1,x
                andb    #$77
                tst     b,y
                beq     ab_pn
                ldd     ,x              ; swap ,x and ,u
                pshs    d
                ldd     ,u
                std     ,x
                puls    d
                std     ,u++
ab_pn           leax    2,x
                bra     ab_part
ab_pd           ldx     AB_ST,s
                stx     AB_CUR,s
ab_loop         ldx     AB_CUR,s
                cmpx    AB_END,s
                lbhs    ab_done
                ldd     ,x++
                stx     AB_CUR,s
                lbsr    ce_make
                lbsr    ce_illegal
                bcc     ab_ok
                lbsr    ce_unmake
                bra     ab_loop
ab_ok           inc     AB_LEG,s
                ldd     AB_BE,s         ; -ab(depth - 1, -beta, -alpha)
                coma
                comb
                addd    #1
                tfr     d,x
                ldd     AB_AL,s
                coma
                comb
                addd    #1
                tfr     d,y
                lda     AB_DEP,s
                deca
                lbsr    ce_ab
                coma
                comb
                addd    #1
                lbsr    ce_unmake
                cmpd    AB_BST,s
                ble     ab_loop
                std     AB_BST,s
                cmpd    AB_AL,s
                ble     ab_loop
                std     AB_AL,s
                tst     ce_ply,pcr      ; the root: keep the move
                bne     ab_cut
                ldx     AB_CUR,s
                ldx     -2,x
                stx     ce_best,pcr
ab_cut          cmpd    AB_BE,s
                blt     ab_loop
ab_done         ldu     AB_ST,s
                stu     ce_msp,pcr
                tst     AB_LEG,s
                bne     ab_ret
                lbsr    ce_incheck      ; no move: mated or stalemate
                bcc     ab_stale
                ldb     ce_ply,pcr
                clra
                subd    #CE_MATE        ; ply - MATE: sooner is worse
                bra     ab_x
ab_stale        ldd     #0
                bra     ab_x
ab_ret          ldd     AB_BST,s
ab_x            leas    AB_SZ,s
                rts

QS_AL           equ     0
QS_BE           equ     2
QS_ST           equ     4
QS_CUR          equ     6
QS_END          equ     8
QS_SZ           equ     10

ce_qs           leas    -QS_SZ,s
                stx     QS_AL,s
                sty     QS_BE,s
                ldd     ce_score,pcr    ; standing still
                tst     ce_side,pcr
                beq     qs_w
                coma
                comb
                addd    #1
qs_w            cmpd    QS_BE,s
                lbge    qs_x
                cmpd    QS_AL,s
                ble     qs_ply
                std     QS_AL,s
qs_ply          lda     ce_ply,pcr
                cmpa    #CE_MAXPLY
                lbhs    qs_ret
                ldu     ce_msp,pcr
                stu     QS_ST,s
                lda     #1
                sta     ce_cap,pcr
                lbsr    ce_gen
                clr     ce_cap,pcr
                stu     QS_END,s
                stu     ce_msp,pcr
                ldx     QS_ST,s
                stx     QS_CUR,s
qs_loop         ldx     QS_CUR,s
                cmpx    QS_END,s
                bhs     qs_done
                bsr     qs_pick
                ldd     ,x++
                stx     QS_CUR,s
                lbsr    ce_make
                lbsr    ce_illegal
                bcc     qs_ok
                lbsr    ce_unmake
                bra     qs_loop
qs_ok           ldd     QS_BE,s
                coma
                comb
                addd    #1
                tfr     d,x
                ldd     QS_AL,s
                coma
                comb
                addd    #1
                tfr     d,y
                bsr     ce_qs
                coma
                comb
                addd    #1
                lbsr    ce_unmake
                cmpd    QS_BE,s
                bge     qs_cut
                cmpd    QS_AL,s
                ble     qs_loop
                std     QS_AL,s
                bra     qs_loop
qs_cut          ldu     QS_ST,s
                stu     ce_msp,pcr
                bra     qs_x
qs_done         ldu     QS_ST,s
                stu     ce_msp,pcr
qs_ret          ldd     QS_AL,s
qs_x            leas    QS_SZ,s
                rts

; the capture of the most valuable piece to the front of X..QS_END (an
; empty square: a promotion, as a queen). Keeps X.
qs_pick         pshs    d,y,u
                leay    ce_board,pcr
                tfr     x,u             ; U = the best so far
                clr     ,-s             ; ,s its value
                pshs    x
qsp_l           cmpx    2+1+6+2+QS_END,s
                bhs     qsp_sw
                ldb     1,x
                andb    #$77
                lda     b,y
                anda    #7
                bne     qsp_v
                lda     #5
qsp_v           cmpa    2,s
                bls     qsp_n
                sta     2,s
                tfr     x,u
qsp_n           leax    2,x
                bra     qsp_l
qsp_sw          puls    x
                leas    1,s
                ldd     ,x              ; swap ,x and ,u
                pshs    d
                ldd     ,u
                std     ,x
                puls    d
                std     ,u
                puls    d,y,u,pc

;----------------------------------------------------------------------
; The game's calls
;----------------------------------------------------------------------
ce_try          pshs    d,x,u
                ldu     ce_msp,pcr
                clr     ce_cap,pcr
                lbsr    ce_gen
                ldx     ce_msp,pcr
ct_l            pshs    u
                cmpx    ,s++
                bhs     ct_no
                ldd     ,x++
                cmpd    ,s
                bne     ct_l
                lbsr    ce_make
                lbsr    ce_illegal
                bcc     ct_yes
                lbsr    ce_unmake
ct_no           puls    d,x,u
                orcc    #1
                rts
ct_yes          inc     ce_gply,pcr
                clr     ce_ply,pcr
                puls    d,x,u
                andcc   #~1
                rts

ce_play         lbsr    ce_make
                inc     ce_gply,pcr
                clr     ce_ply,pcr
                rts

ce_back         tst     ce_gply,pcr
                beq     cb_no
                lbsr    ce_unmake
                dec     ce_gply,pcr
                clr     ce_ply,pcr
                andcc   #~1
                rts
cb_no           orcc    #1
                rts

ce_think        pshs    x,y,u
                clr     ce_ply,pcr
                ldx     #0
                stx     ce_best,pcr
                stx     ce_nodes,pcr
                ldx     #-CE_INF
                ldy     #CE_INF
                lbsr    ce_ab
                clr     ce_ply,pcr
                ldd     ce_best,pcr
                puls    x,y,u,pc

ce_state        pshs    b,x,u
                lda     ce_gply,pcr
                cmpa    #CE_GMAX
                bhs     cst_lim
                ldu     ce_msp,pcr
                clr     ce_cap,pcr
                lbsr    ce_gen
                ldx     ce_msp,pcr
cst_l           pshs    u
                cmpx    ,s++
                bhs     cst_none
                ldd     ,x++
                lbsr    ce_make
                lbsr    ce_illegal
                pshs    cc
                lbsr    ce_unmake
                puls    cc
                bcs     cst_l
                clr     ce_ply,pcr      ; a move: check or not
                lbsr    ce_incheck
                lda     #0
                adca    #0              ; 1 if in check
                puls    b,x,u,pc
cst_none        clr     ce_ply,pcr
                lbsr    ce_incheck
                lda     #3
                bcc     cst_x
                lda     #2
cst_x           puls    b,x,u,pc
cst_lim         lda     #4
                puls    b,x,u,pc

;----------------------------------------------------------------------
; Values (Michniewski's "simplified evaluation function"): material and
; a bonus a square, rank 1 first, White's view (Black's mirrored).
;----------------------------------------------------------------------
ce_mat          fdb     100,320,330,500,900,0
ce_pst          ; pawns
                fcb     0,0,0,0,0,0,0,0
                fcb     5,10,10,-20&255,-20&255,10,10,5
                fcb     5,-5&255,-10&255,0,0,-10&255,-5&255,5
                fcb     0,0,0,20,20,0,0,0
                fcb     5,5,10,25,25,10,5,5
                fcb     10,10,20,30,30,20,10,10
                fcb     50,50,50,50,50,50,50,50
                fcb     0,0,0,0,0,0,0,0
                ; knights
                fcb     -50&255,-40&255,-30&255,-30&255,-30&255,-30&255,-40&255,-50&255
                fcb     -40&255,-20&255,0,5,5,0,-20&255,-40&255
                fcb     -30&255,5,10,15,15,10,5,-30&255
                fcb     -30&255,0,15,20,20,15,0,-30&255
                fcb     -30&255,5,15,20,20,15,5,-30&255
                fcb     -30&255,0,10,15,15,10,0,-30&255
                fcb     -40&255,-20&255,0,0,0,0,-20&255,-40&255
                fcb     -50&255,-40&255,-30&255,-30&255,-30&255,-30&255,-40&255,-50&255
                ; bishops
                fcb     -20&255,-10&255,-10&255,-10&255,-10&255,-10&255,-10&255,-20&255
                fcb     -10&255,5,0,0,0,0,5,-10&255
                fcb     -10&255,10,10,10,10,10,10,-10&255
                fcb     -10&255,0,10,10,10,10,0,-10&255
                fcb     -10&255,5,5,10,10,5,5,-10&255
                fcb     -10&255,0,5,10,10,5,0,-10&255
                fcb     -10&255,0,0,0,0,0,0,-10&255
                fcb     -20&255,-10&255,-10&255,-10&255,-10&255,-10&255,-10&255,-20&255
                ; rooks
                fcb     0,0,0,5,5,0,0,0
                fcb     -5&255,0,0,0,0,0,0,-5&255
                fcb     -5&255,0,0,0,0,0,0,-5&255
                fcb     -5&255,0,0,0,0,0,0,-5&255
                fcb     -5&255,0,0,0,0,0,0,-5&255
                fcb     -5&255,0,0,0,0,0,0,-5&255
                fcb     5,10,10,10,10,10,10,5
                fcb     0,0,0,0,0,0,0,0
                ; queens
                fcb     -20&255,-10&255,-10&255,-5&255,-5&255,-10&255,-10&255,-20&255
                fcb     -10&255,0,5,0,0,0,0,-10&255
                fcb     -10&255,5,5,5,5,5,0,-10&255
                fcb     0,0,5,5,5,5,0,-5&255
                fcb     -5&255,0,5,5,5,5,0,-5&255
                fcb     -10&255,0,5,5,5,5,0,-10&255
                fcb     -10&255,0,0,0,0,0,0,-10&255
                fcb     -20&255,-10&255,-10&255,-5&255,-5&255,-10&255,-10&255,-20&255
                ; king (the middle game)
                fcb     20,30,10,0,0,10,30,20
                fcb     20,20,0,0,0,0,20,20
                fcb     -10&255,-20&255,-20&255,-20&255,-20&255,-20&255,-20&255,-10&255
                fcb     -20&255,-30&255,-30&255,-40&255,-40&255,-30&255,-30&255,-20&255
                fcb     -30&255,-40&255,-40&255,-50&255,-50&255,-40&255,-40&255,-30&255
                fcb     -30&255,-40&255,-40&255,-50&255,-50&255,-40&255,-40&255,-30&255
                fcb     -30&255,-40&255,-40&255,-50&255,-50&255,-40&255,-40&255,-30&255
                fcb     -30&255,-40&255,-40&255,-50&255,-50&255,-40&255,-40&255,-30&255
