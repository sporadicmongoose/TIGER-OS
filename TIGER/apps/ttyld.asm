; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; ttyld.asm - a terminal's line discipline (2026-12-29), BSD's: what the keys
; do before a program reads them, and what a program's bytes become on the way
; out. Position independent; no screen, no keyboard, no Kernal: bytes in, bytes
; out. U = the record (include/ttyld.inc) at every call. Registers not named as
; results are kept.
;   tl_init    the record cooked, as tty.inc's termios says (TL_ECHOV is the
;              caller's to set first)
;   tl_input   A = a byte from the device -> A = 0, or the signal it asks for
;   tl_read    X = where to, Y = at most (not 0) -> Y = how many; Y = 0: end of
;              file. Carry: nothing to read yet
;   tl_putc    A = a byte a program writes
;   tl_avail   -> D = bytes that can be read now
;   tl_flush   the input dropped
;   tl_setl    A = the new c_lflag's low byte: ICANON turned on or off
;----------------------------------------------------------------------

tl_init         pshs    d,x
                leax    TL_RD,u
                ldb     #TL_RING-TL_RD
tli_1           clr     ,x+
                decb
                bne     tli_1
                leax    tl_def,pcr
                clrb
tli_2           lda     b,x
                sta     b,u
                incb
                cmpb    #TIO_SIZE
                blo     tli_2
                puls    d,x,pc

tl_def          fcb     TIO_SIZE
                fdb     ICRNL+IXON
                fdb     OPOST+ONEWLINE
                fdb     CS8
                fdb     ICANON+ECHO+ECHOE+ISIG+IEXTEN
                fcb     4,TL_VOFF,8,21,23,18,22,3,28,26,17,19,1,0
                fcb     TL_VOFF,TL_VOFF
                fcb     B9600,B9600

; ----- output --------------------------------------------------------
tl_raw          jmp     [TL_ECHOV,u]    ; A to the device

; A to the device, the column kept
tl_dev          pshs    a
                cmpa    #13
                beq     tld_0
                cmpa    #8
                beq     tld_bs
                cmpa    #9
                beq     tld_tab
                cmpa    #32
                blo     tld_go
                inc     TL_COL,u
                bra     tld_go
tld_0           clr     TL_COL,u
                bra     tld_go
tld_bs          tst     TL_COL,u
                beq     tld_go
                dec     TL_COL,u
                bra     tld_go
tld_tab         lda     TL_COL,u
                ora     #7
                inca
                sta     TL_COL,u
tld_go          lda     ,s
                bsr     tl_raw
                puls    a,pc

tl_putc         pshs    d
                ldb     TIO_OFLAG+1,u
                bitb    #OPOST
                beq     tlp_as
                cmpa    #10
                bne     tlp_1
                bitb    #ONEWLINE
                beq     tlp_nl
                lda     TL_FLAGS,u      ; CR LF from the program: one new line
                bita    #TLF_CR
                bne     tlp_x
                bra     tlp_crlf
tlp_nl          bitb    #ONLCR
                beq     tlp_lf
tlp_crlf        lda     #13
                lbsr    tl_dev
tlp_lf          lda     #10
                lbsr    tl_dev
                bra     tlp_x
tlp_1           cmpa    #13
                bne     tlp_2
                bitb    #ONEWLINE
                beq     tlp_as
                bsr     tlp_eol
                lda     TL_FLAGS,u
                ora     #TLF_CR
                sta     TL_FLAGS,u
                puls    d,pc
tlp_2           cmpa    #9
                bne     tlp_as
                bitb    #OXTABS
                beq     tlp_as
tlp_sp          lda     #32
                lbsr    tl_dev
                lda     TL_COL,u
                bita    #7
                bne     tlp_sp
                bra     tlp_x
tlp_as          lbsr    tl_dev
tlp_x           lda     TL_FLAGS,u
                anda    #~TLF_CR
                sta     TL_FLAGS,u
                puls    d,pc
tlp_eol         lda     #13
                lbsr    tl_dev
                lda     #10
                lbra    tl_dev

; ----- echo ----------------------------------------------------------
; A = a byte typed: shown (a control but TAB and the newline as ^X)
tl_show         pshs    a
                cmpa    #9
                beq     tls_as
                cmpa    #10
                beq     tls_as
                cmpa    #127
                beq     tls_del
                cmpa    #32
                bhs     tls_as
                lda     #'^
                lbsr    tl_dev
                lda     ,s
                adda    #64
tls_c           lbsr    tl_dev
                puls    a,pc
tls_del         lda     #'^
                lbsr    tl_dev
                lda     #'?
                bra     tls_c
tls_as          lbsr    tl_putc
                puls    a,pc

tl_echo         pshs    b
                ldb     TIO_LFLAG+1,u
                bitb    #ECHO
                beq     tle_x
                bsr     tl_show
tle_x           puls    b,pc

; a new line shown (a program's CR just before doesn't swallow it)
tl_echonl       pshs    a
                lda     TL_FLAGS,u
                anda    #~TLF_CR
                sta     TL_FLAGS,u
                lda     #10
                lbsr    tl_putc
                puls    a,pc

; the column the open line's end is at -> A
tl_colat        pshs    b,x
                ldb     TL_LS,u
                lda     TL_LCOL,u
tca_1           cmpb    TL_WR,u
                beq     tca_x
                pshs    b
                leax    TL_RING,u
                abx
                ldb     ,x
                cmpb    #9
                bne     tca_2
                ora     #7
                bra     tca_n
tca_2           cmpb    #32
                blo     tca_ctl
                cmpb    #127
                bne     tca_n
tca_ctl         inca
tca_n           inca
                puls    b
                incb
                bra     tca_1
tca_x           puls    b,x,pc

; the open line's last byte taken off and, with ECHOE, off the screen.
; Carry: the line is empty
tl_rub          pshs    d,x
                ldb     TL_WR,u
                cmpb    TL_LS,u
                bne     tlr_1
                orcc    #1
                puls    d,x,pc
tlr_1           decb
                stb     TL_WR,u
                lda     TIO_LFLAG+1,u
                bita    #ECHO
                beq     tlr_x
                bita    #ECHOE
                bne     tlr_e
                lda     TIO_CC+VERASE,u ; no ECHOE: the key itself shown
                lbsr    tl_show
                bra     tlr_x
tlr_e           lbsr    tl_colat        ; where it began
                pshs    a
tlr_bs          lda     TL_COL,u
                cmpa    ,s
                bls     tlr_2
                lda     #8
                lbsr    tl_dev
                lda     #32
                lbsr    tl_dev
                lda     #8
                lbsr    tl_dev
                bra     tlr_bs
tlr_2           leas    1,s
tlr_x           andcc   #$FE
                puls    d,x,pc

; the open line's last byte -> A. Carry: none
tl_last         pshs    b,x
                ldb     TL_WR,u
                cmpb    TL_LS,u
                beq     tll_no
                decb
                leax    TL_RING,u
                abx
                lda     ,x
                andcc   #$FE
                puls    b,x,pc
tll_no          orcc    #1
                puls    b,x,pc

; ----- input ---------------------------------------------------------
; A into the ring; carry: full (one place is kept for a line's end unless B != 0)
tl_store        pshs    d,x
                ldb     TL_WR,u
                subb    TL_RD,u         ; bytes held
                cmpb    #TL_MAX-1
                blo     tst_1
                tst     1,s
                beq     tst_full
                cmpb    #TL_MAX
                bhs     tst_full
tst_1           ldb     TL_WR,u
                leax    TL_RING,u
                abx
                sta     ,x
                inc     TL_WR,u
                andcc   #$FE
                puls    d,x,pc
tst_full        orcc    #1
                puls    d,x,pc

; the open line is finished (may be empty: end of file). Carry: no room
tl_commit       pshs    d,x
                ldb     TL_NL,u
                cmpb    #TL_LINES
                blo     tcm_1
                orcc    #1
                puls    d,x,pc
tcm_1           leax    TL_LEN,u
                abx
                lda     TL_WR,u
                suba    TL_LS,u
                sta     ,x
                lda     TL_WR,u
                sta     TL_LS,u
                inc     TL_NL,u
                andcc   #$FE
                puls    d,x,pc

tl_flush        pshs    a
                lda     TL_WR,u
                sta     TL_RD,u
                sta     TL_LS,u
                clr     TL_NL,u
                puls    a,pc

tl_input        pshs    b,x
                ldb     TIO_IFLAG+1,u
                bitb    #ISTRIP
                beq     tin_1
                anda    #$7F
tin_1           ldb     TL_FLAGS,u
                bitb    #TLF_LNEXT
                beq     tin_2
                andb    #~TLF_LNEXT
                stb     TL_FLAGS,u
                lbra    tin_plain
tin_2           ldb     TIO_IFLAG+1,u
                cmpa    #13
                bne     tin_3
                bitb    #IGNCR
                lbne    tin_done
                bitb    #ICRNL
                beq     tin_4
                lda     #10
                bra     tin_4
tin_3           cmpa    #10
                bne     tin_4
                bitb    #INLCR
                beq     tin_4
                lda     #13
tin_4           cmpa    #TL_VOFF        ; (a key that no c_cc can be)
                lbeq    tin_plain
                bitb    #IXON
                beq     tin_sig
                cmpa    TIO_CC+VSTOP,u
                bne     tin_5
                ldb     TL_FLAGS,u
                orb     #TLF_STOP
                stb     TL_FLAGS,u
                lbra    tin_done
tin_5           cmpa    TIO_CC+VSTART,u
                bne     tin_6
tin_go          ldb     TL_FLAGS,u
                andb    #~TLF_STOP
                stb     TL_FLAGS,u
                lbra    tin_done
tin_6           ldb     TIO_IFLAG,u     ; IXANY: any key starts it again
                bitb    #IXANY/256
                beq     tin_sig
                ldb     TL_FLAGS,u
                andb    #~TLF_STOP
                stb     TL_FLAGS,u
tin_sig         ldb     TIO_LFLAG+1,u
                bitb    #ISIG
                beq     tin_can
                cmpa    TIO_CC+VINTR,u
                bne     tin_q
                ldb     #SIGINT
                bra     tin_s
tin_q           cmpa    TIO_CC+VQUIT,u
                bne     tin_can
                ldb     #SIGQUIT
tin_s           pshs    b
                ldb     TIO_LFLAG+1,u
                bitb    #NOFLSH
                bne     tin_s1
                lbsr    tl_flush
tin_s1          lbsr    tl_echo
                puls    a
                puls    b,x,pc
tin_can         ldb     TIO_LFLAG+1,u
                bitb    #ICANON
                lbeq    tin_plain
                bitb    #IEXTEN
                beq     tin_c1
                cmpa    TIO_CC+VLNEXT,u
                bne     tin_w
                ldb     TL_FLAGS,u
                orb     #TLF_LNEXT
                stb     TL_FLAGS,u
                lbra    tin_done
tin_w           cmpa    TIO_CC+VWERASE,u
                bne     tin_r
tin_w1          lbsr    tl_last         ; the blanks, then the word
                lbcs    tin_done
                cmpa    #32
                beq     tin_w2
                cmpa    #9
                bne     tin_w3
tin_w2          lbsr    tl_rub
                bra     tin_w1
tin_w3          lbsr    tl_rub
                lbsr    tl_last
                lbcs    tin_done
                cmpa    #32
                lbeq    tin_done
                cmpa    #9
                lbeq    tin_done
                bra     tin_w3
tin_r           cmpa    TIO_CC+VREPRINT,u
                bne     tin_c1
                lbsr    tl_echo
                lbsr    tl_echonl
                clr     TL_LCOL,u
                ldb     TL_LS,u
tin_r1          cmpb    TL_WR,u
                lbeq    tin_done
                leax    TL_RING,u
                abx
                lda     ,x
                lbsr    tl_echo
                incb
                bra     tin_r1
tin_c1          cmpa    TIO_CC+VERASE,u
                bne     tin_k
                lbsr    tl_rub
                lbra    tin_done
tin_k           cmpa    TIO_CC+VKILL,u
                bne     tin_eof
tin_k1          lbsr    tl_rub
                bcc     tin_k1
                ldb     TIO_LFLAG+1,u
                bitb    #ECHOK
                lbeq    tin_done
                bitb    #ECHO
                lbeq    tin_done
                lbsr    tl_echonl
                lbra    tin_done
tin_eof         cmpa    TIO_CC+VEOF,u
                bne     tin_eol
                lbsr    tl_commit
                bcs     tin_bel
                lbra    tin_done
tin_eol         cmpa    #10
                beq     tin_nl
                cmpa    TIO_CC+VEOL,u
                bne     tin_plain
tin_nl          ldb     TL_NL,u         ; room for the line first
                cmpb    #TL_LINES
                bhs     tin_bel
                ldb     #1
                lbsr    tl_store
                bcs     tin_bel
                ldb     TIO_LFLAG+1,u
                bitb    #ECHO+ECHONL
                beq     tin_nl1
                cmpa    #10
                bne     tin_nl0
                lbsr    tl_echonl
                bra     tin_nl1
tin_nl0         lbsr    tl_echo         ; (VEOL's own key)
tin_nl1         lbsr    tl_commit
                bra     tin_done
tin_plain       ldb     TL_WR,u         ; the line begins here on the screen
                cmpb    TL_LS,u
                bne     tin_p1
                ldb     TL_COL,u
                stb     TL_LCOL,u
tin_p1          clrb
                lbsr    tl_store
                bcs     tin_bel
                lbsr    tl_echo
                bra     tin_done
tin_bel         lda     #7
                lbsr    tl_raw
tin_done        clra
                puls    b,x,pc

; ----- reading -------------------------------------------------------
tl_avail        ldb     TIO_LFLAG+1,u
                bitb    #ICANON
                beq     tla_r
                clrb
                tst     TL_NL,u
                beq     tla_x
                ldb     TL_LEN,u
                bra     tla_x
tla_r           ldb     TL_WR,u
                subb    TL_RD,u
tla_x           clra
                rts

tl_read         pshs    d,x,u
                ldb     TIO_LFLAG+1,u
                bitb    #ICANON
                beq     trd_1
                tst     TL_NL,u
                beq     trd_no
                bra     trd_2
trd_1           ldb     TL_WR,u
                cmpb    TL_RD,u
                beq     trd_no
trd_2           lbsr    tl_avail        ; B = there, Y = wanted
                cmpy    #256
                bhs     trd_3
                pshs    y
                cmpb    1,s
                bls     trd_4
                ldb     1,s
trd_4           leas    2,s
trd_3           clra
                tfr     d,y             ; how many
                pshs    b
                cmpy    #0
                beq     trd_6
                pshs    y
trd_5           ldb     TL_RD,u
                pshs    x
                leax    TL_RING,u
                abx
                lda     ,x
                puls    x
                sta     ,x+
                inc     TL_RD,u
                leay    -1,y
                bne     trd_5
                puls    y
trd_6           puls    a               ; A = how many
                ldb     TIO_LFLAG+1,u
                bitb    #ICANON
                beq     trd_ok
                ldb     TL_LEN,u        ; the line is shorter by that
                pshs    a
                subb    ,s+
                stb     TL_LEN,u
                bne     trd_ok
                leax    TL_LEN,u        ; all of it read: the next one
                ldb     #TL_LINES-1
trd_7           lda     1,x
                sta     ,x+
                decb
                bne     trd_7
                dec     TL_NL,u
trd_ok          andcc   #$FE
                puls    d,x,u,pc
trd_no          orcc    #1
                puls    d,x,u,pc

; ICANON on or off: what waits is kept
tl_setl         pshs    d
                eora    TIO_LFLAG+1,u
                bita    #ICANON
                beq     tsl_x
                lda     TL_RD,u
                sta     TL_LS,u
                clr     TL_NL,u
                lda     ,s
                bita    #ICANON
                bne     tsl_x           ; raw to cooked: an open line
                lda     TL_WR,u         ; cooked to raw: all of it there
                sta     TL_LS,u
tsl_x           lda     ,s
                sta     TIO_LFLAG+1,u
                puls    d,pc
