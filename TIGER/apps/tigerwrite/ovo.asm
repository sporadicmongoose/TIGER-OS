; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; ovo.asm (TigerWRITE 0.050): one page printed in draft (file > print,
; overlay N, calls it for each page through ov_call). See ovn.asm.
;----------------------------------------------------------------------
PN_PAPER        equ     8               ; the paper's left margin, in chars
;----------------------------------------------------------------------
; The page in the buffer printed. The line is built after the page's end
; in the buffer (its room past the text), then printed with its margin.
;----------------------------------------------------------------------
pn_page         lbsr    ed_eot          ; (the text's end, as it is now)
                leau    2,x
                stu     pn_lb,pcr       ; the line's characters
                leau    100,u
                stu     pn_ob,pcr       ; the line as printed
                ldd     #0              ; a ruler until the page's own
                std     pn_lm,pcr
                std     pn_in,pcr
                std     pn_tb,pcr
                ldx     gw_buf,pcr
                ldd     #479
                std     pn_rm,pcr
                clr     pn_al,pcr
                clr     pn_n,pcr
                lda     #1
                sta     pn_fst,pcr
pp_l            ldb     ,x+
                beq     pp_end
                cmpb    #$11            ; a ruler: its numbers
                bne     pp_1
                stx     pn_tb,pcr
                ldd     ,x
                exg     a,b
                std     pn_lm,pcr
                ldd     2,x
                exg     a,b
                std     pn_rm,pcr
                ldd     20,x
                exg     a,b
                std     pn_in,pcr
                lda     22,x
                anda    #3
                sta     pn_al,pcr
                leax    26,x
                bra     pp_l
pp_1            cmpb    #$17            ; a font change: left out
                bne     pp_2
                leax    3,x
                bra     pp_l
pp_2            cmpb    #$10            ; a picture: left out
                bne     pp_3
                leax    4,x
                bra     pp_l
pp_3            cmpb    #$0D            ; a paragraph's end
                bne     pp_4
                lbsr    pn_line
                bcs     pp_x
                lda     #1
                sta     pn_fst,pcr
                bra     pp_l
pp_4            cmpb    #$0C            ; a page break: the page's end
                beq     pp_end
                cmpb    #$09
                bne     pp_5
                lbsr    pn_tab
                bcs     pp_x
                bra     pp_l
pp_5            cmpb    #' '            ; other codes left out
                blo     pp_l
                cmpb    #$7F
                bhs     pp_l
                lbsr    pn_add
                bcs     pp_x
                bra     pp_l
pp_end          tst     pn_n,pcr        ; the last line, if any
                beq     pp_ok
                lbra    pn_line
pp_ok           andcc   #$FE
pp_x            rts

; this line's first dot -> D (the indent on a paragraph's first line)
pn_x0           ldd     pn_lm,pcr
                tst     pn_fst,pcr
                beq     px_x
                ldd     pn_in,pcr
px_x            rts
; how many characters fit on this line -> B
pn_wid          bsr     pn_x0
                pshs    d
                ldd     pn_rm,pcr
                subd    ,s++
                bcs     pw_1
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                tsta
                beq     pw_x
                ldb     #255
pw_x            tstb
                bne     pw_r
pw_1            ldb     #1
pw_r            rts

; character B added; the line printed (at its last space) when it is full
pn_add          pshs    b,x
                bsr     pn_wid
                cmpb    pn_n,pcr
                bhi     pa_put
                ldx     pn_lb,pcr       ; full: the last space
                lda     pn_n,pcr
pa_sp           deca
                bmi     pa_all
                ldb     a,x
                cmpb    #' '
                bne     pa_sp
                tsta
                beq     pa_all
                pshs    a               ; the line to it printed, the word
                ldb     pn_n,pcr        ;   after it kept for the next
                stb     pn_n2,pcr
                sta     pn_n,pcr
                lbsr    pn_out
                clr     pn_fst,pcr      ; (the next line: the paragraph's)
                puls    a
                bcs     pa_x
                inca                    ; (the space left out)
                ldx     pn_lb,pcr
                leau    a,x
                nega
                adda    pn_n2,pcr
                sta     pn_n,pcr
                beq     pa_put
                tfr     a,b
pa_mv           lda     ,u+
                sta     ,x+
                decb
                bne     pa_mv
                bra     pa_put
pa_all          lbsr    pn_line         ; no space: cut where it is full
                bcs     pa_x
pa_put          ldx     pn_lb,pcr
                lda     pn_n,pcr
                ldb     ,s
                stb     a,x
                inc     pn_n,pcr
                andcc   #$FE
pa_x            puls    b,x,pc

; a tab: spaces to the next stop past here on this paragraph's ruler
pn_tab          pshs    x
                lbsr    pn_x0
                pshs    d
                ldb     pn_n,pcr
                lda     #8
                mul
                addd    ,s++
                std     pn_d,pcr        ; where the line has got to (dots)
                ldx     pn_tb,pcr
                beq     pt_1
                leax    4,x             ; the 8 stops
                lda     #8
pt_s            pshs    a
                ldd     ,x++
                exg     a,b
                cmpd    pn_d,pcr
                puls    a
                bhi     pt_f
                deca
                bne     pt_s
pt_1            ldb     #' '            ; none: one space
                lbsr    pn_add
                puls    x,pc
pt_f            leax    -2,x            ; spaces up to that stop
                ldd     ,x
                exg     a,b
                subd    pn_d,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                tstb
                beq     pt_1
pt_l            pshs    b
                ldb     #' '
                lbsr    pn_add
                puls    b
                bcs     pt_x
                decb
                bne     pt_l
pt_x            puls    x,pc

; the line (pn_n characters) printed and emptied; the next line is not a
; paragraph's first
pn_line         lbsr    pn_out
                pshs    cc              ; (its carry kept)
                clr     pn_n,pcr
                clr     pn_fst,pcr
                puls    cc,pc
; the first pn_n characters printed with the paper's margin, the line's
; start and its alignment (centred, right); pn_n kept in pn_n2
pn_out          pshs    x
                lbsr    pn_x0           ; the spaces before it
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                addb    #PN_PAPER
                pshs    b
                lda     pn_al,pcr       ; centred or right: the room left
                beq     po_0
                cmpa    #3              ; (full: as left, in a draft)
                beq     po_0
                lbsr    pn_wid
                subb    pn_n,pcr
                bls     po_0
                lda     pn_al,pcr
                cmpa    #1
                bne     po_r
                lsrb
po_r            addb    ,s
                stb     ,s
po_0            ldx     pn_ob,pcr
                puls    b
                lda     #' '
po_sp           tstb
                beq     po_t
                sta     ,x+
                decb
                bra     po_sp
po_t            ldu     pn_lb,pcr
                ldb     pn_n,pcr
                beq     po_e
po_c            lda     ,u+
                sta     ,x+
                decb
                bne     po_c
po_e            ldd     #$0D00          ; CR, the end
                std     ,x
                ldx     pn_ob,pcr
                IO      PR_TEXT
                puls    x,pc

pn_lb           fdb     0               ; the line being built
pn_ob           fdb     0               ; the line as printed
pn_lm           fdb     0               ; the ruler: left margin, right,
pn_rm           fdb     0               ;   first line's indent (dots),
pn_in           fdb     0
pn_tb           fdb     0               ;   where it is (its stops), the
pn_al           fcb     0               ;   alignment
pn_d            fdb     0
pn_n            fcb     0               ; characters on the line
pn_n2           fcb     0
pn_fst          fcb     0               ; a paragraph's first line
