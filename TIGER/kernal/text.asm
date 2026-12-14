; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; text.asm - 8x8 text on the PMODE 4 screen (32 x 24 cells)
;
; A stopgap for the Kernal's test screen until the real graphics and
; font routines (PutChar, PutString with GEOS fonts) arrive in Phase 2.
; Each text row is 8 pixel rows x 32 bytes = 256 bytes, so a cell's
; address is SCREEN + row * 256 + column.

; print: X = zero-terminated string, A = column, B = row.
;        Returns with X just past the terminating zero.
print           pshs    d,u
                addb    #SCREEN/256
                exg     a,b
                tfr     d,u
pr_loop         lda     ,x+
                beq     pr_end
                lbsr    putch
                leau    1,u
                bra     pr_loop
pr_end          puls    d,u,pc

; putch: A = character, U = cell address. Black on white, or white on
; black when tx_inv is nonzero. Lower case prints as upper case for now.
putch           lbsr    g_setbuf        ; front screen (mirrored to the back)
                pshs    d
                tfr     u,d             ; text cell rows from its address
                subd    #SCREEN
                lslb
                rola
                lslb
                rola
                lslb
                rola                    ; A = row (address / 32)
                sta     <k_prow
                puls    d
                pshs    d,x,y,u
                cmpa    #'a
                blo     pc_upper
                suba    #32
pc_upper        suba    #32
                cmpa    #63
                bls     pc_ok
                clra
pc_ok           ldb     #8
                mul
                leay    font,pcr
                leay    d,y
                ldb     #8
pc_loop         lda     ,y+
                tst     <tx_inv
                bne     pc_put
                coma
pc_put          pshs    b
                ldb     <k_prow         ; each row with pointer priority
                stu     <g_span
                pshs    b
                ldb     #1
                stb     <g_spn
                puls    b
                lbsr    m_rb
                sta     ,u
                lbsr    m_re
                inc     <k_prow
                puls    b
                leau    32,u
                decb
                bne     pc_loop
                puls    d,x,y,u,pc

; prnum: D = value, U = cell address; prints 5 decimal digits
prnum           pshs    d,x,y,u
                leax    pow10,pcr
pn_next         ldy     ,x++
                beq     pn_done
                lda     #'0
                sta     <k_digit
                ldd     ,s
                sty     <k_tmp
pn_sub          cmpd    <k_tmp
                blo     pn_out
                subd    <k_tmp
                inc     <k_digit
                bra     pn_sub
pn_out          std     ,s
                lda     <k_digit
                lbsr    putch
                leau    1,u
                bra     pn_next
pn_done         puls    d,x,y,u,pc
pow10           fdb     10000,1000,100,10,1,0

; prhex: A = value, U = cell address; prints 2 hex digits
prhex           pshs    d,u
                lsra
                lsra
                lsra
                lsra
                bsr     ph_dig
                leau    1,u
                lda     ,s
                anda    #$0F
                bsr     ph_dig
                puls    d,u,pc
ph_dig          adda    #'0
                cmpa    #'9
                bls     ph_put
                adda    #'A-'9-1
ph_put          lbra    putch

; fill_row: A = byte, B = text row; fills the row's 256 bytes
fill_row        pshs    d,x,y
                addb    #SCREEN/256
                tfr     b,a
                clrb
                tfr     d,x
                lda     ,s
                tfr     a,b
                ldy     #128
fr_loop         std     ,x++
                leay    -1,y
                bne     fr_loop
                puls    d,x,y,pc

;----------------------------------------------------------------------
; Console: a typing area from row tx_top to tx_bot with a cursor
;----------------------------------------------------------------------

; tx_here: U = cell address of the cursor (uses D)
tx_here         lda     <tx_col
                ldb     <tx_row
                addb    #SCREEN/256
                exg     a,b
                tfr     d,u
                rts

; cur_toggle: invert the cursor cell
cur_toggle      lbsr    g_setbuf
                pshs    d,u
                bsr     tx_here
                lda     <tx_row         ; first screen row of the cell
                lsla
                lsla
                lsla
                sta     <k_prow
                lda     #8
ct_loop         ldb     <k_prow         ; each row with pointer priority
                stu     <g_span
                pshs    b
                ldb     #1
                stb     <g_spn
                puls    b
                lbsr    m_rb
                com     ,u
                lbsr    m_re
                inc     <k_prow
                leau    32,u
                deca
                bne     ct_loop
                lda     <tx_curon
                eora    #1
                sta     <tx_curon
                puls    d,u,pc

; cur_hide: remove the cursor if it is showing
cur_hide        tst     <tx_curon
                bne     cur_toggle
                rts

; con_clear: wipe the typing area, cursor to its top left
con_clear       pshs    d
                ldb     <tx_top
cc_loop         lda     #$FF
                lbsr    fill_row
                incb
                cmpb    <tx_bot
                bls     cc_loop
                clr     <tx_col
                lda     <tx_top
                sta     <tx_row
                clr     <tx_curon
                puls    d,pc

; con_out: A = key code / character to show at the cursor
con_out         pshs    d,x,u
                bsr     cur_hide
                lda     ,s
                cmpa    #KEY_CR
                beq     co_nl
                cmpa    #KEY_BS
                beq     co_bs
                cmpa    #KEY_DEL
                beq     co_bs
                cmpa    #KEY_CLEAR
                beq     co_clr
                cmpa    #KEY_HOME
                beq     co_clr
                cmpa    #KEY_RIGHT
                beq     co_right
                cmpa    #KEY_UP
                beq     co_up
                cmpa    #KEY_DOWN
                beq     co_down
                cmpa    #' '
                blo     co_x
                lda     #' '            ; blank the cell, then draw the
                lbsr    tx_here         ; character in TIGER 8 with PutChar
                lbsr    putch
                pshs    y
                ldb     <tx_col
                lda     #8
                mul
                addd    #1
                std     <r11
                lda     <tx_row
                lsla
                lsla
                lsla
                adda    #6              ; baseline: cell top + 6
                sta     <r1H
                lda     2,s
                jsr     PutChar
                puls    y
co_right        inc     <tx_col
                lda     <tx_col
                cmpa    #32
                blo     co_x
co_nl           clr     <tx_col
co_down         inc     <tx_row
                lda     <tx_row
                cmpa    <tx_bot
                bls     co_x
                lda     <tx_bot
                sta     <tx_row
                bsr     con_scroll
                bra     co_x
co_up           lda     <tx_row
                cmpa    <tx_top
                bls     co_x
                dec     <tx_row
                bra     co_x
co_bs           lda     <tx_col
                beq     bs_wrap
                dec     <tx_col
                bra     bs_erase
bs_wrap         lda     <tx_row
                cmpa    <tx_top
                bls     co_x
                dec     <tx_row
                lda     #31
                sta     <tx_col
bs_erase        lbsr    tx_here
                lda     #' '
                lbsr    putch
                bra     co_x
co_clr          lbsr    con_clear
co_x            puls    d,x,u,pc

; con_scroll: move the typing area up one text row, blank the last
con_scroll      pshs    d,x,y
                lda     <tx_bot
                adda    #SCREEN/256+1
                clrb
                std     <k_tmp          ; end of the source
                lda     <tx_top
                adda    #SCREEN/256
                clrb
                tfr     d,x
                leay    256,x
cs_loop         ldd     ,y++
                std     ,x++
                cmpy    <k_tmp
                blo     cs_loop
                lda     #$FF
                ldb     <tx_bot
                lbsr    fill_row
                puls    d,x,y,pc
