; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; overlay H (TigerWRITE 0.038; the first of the big items, 2026-11-15):
; repagination. The page is gone over line by line as it is drawn, not
; drawing; where a line would end below the page's text height (the page's
; length less the header's and footer's: the header block's settings) or
; past RP_MAX bytes, the page is cut before that line: what is above it
; written as this page, the rest as a new page put in after it (a page
; record starts with the ruler and font in force: they are put first). The
; cursor, if it was in what moved, goes with it to the new page. Only a
; document with a file (an untitled one is one page). Carry clear: cut.
; (The pages after are not gone over now: each when it is next written.)
;----------------------------------------------------------------------
RP_MAX          equ     6900
o_gw_repag      tst     gw_isopen,pcr
                lbeq    rp_no
                tst     gw_unt,pcr
                lbne    rp_no
                ldb     gw_set+7,pcr    ; the text's height: the page's
                lda     gw_set+8,pcr    ;   length less the header's and
                pshs    d               ;   the footer's
                ldb     gw_set+3,pcr
                lda     gw_set+4,pcr
                pshs    d
                ldb     gw_set+5,pcr
                lda     gw_set+6,pcr
                addd    ,s++
                std     rp_h,pcr
                puls    d
                subd    rp_h,pcr
                bhi     rp_h1
                ldd     #752
rp_h1           std     rp_h,pcr
                ldd     #9              ; gone over as gw_render does
                std     gw_fid,pcr
                clr     gw_fst,pcr
                lbsr    pl_font
                lda     #1
                sta     gw_pf,pcr
                clr     gw_end,pcr      ; (0.047: left set by the last drawing,
                ldx     gw_buf,pcr      ;   it ended this after one line)
                stx     gw_p,pcr
                ldd     #0
                std     rp_y,pcr
                std     rp_first,pcr
rp_lp           ldx     gw_p,pcr
                lda     ,x
                cmpa    #$11
                bne     rp_1
                lbsr    pl_ruler
                bra     rp_lp
rp_1            stx     gw_ls,pcr
                ldd     rp_first,pcr    ; (the first line: never cut before)
                bne     rp_2
                stx     rp_first,pcr
rp_2            ldd     gw_fid,pcr      ; the font in force at its start
                std     rp_fid,pcr
                lda     gw_fst,pcr
                sta     rp_fst,pcr
                clr     gw_dr,pcr
                clr     gw_pcr,pcr
                lbsr    pl_start
                lbsr    pl_line
                ldx     gw_ls,pcr
                cmpx    rp_first,pcr
                beq     rp_3
                ldd     gw_pe,pcr       ; past the bytes a page may hold?
                subd    gw_buf,pcr
                cmpd    #RP_MAX
                bhi     rp_want
rp_3            lda     gw_asc,pcr      ; its rows
                adda    gw_dsc,pcr
                adda    gw_lead,pcr
                tfr     a,b
                clra
                addd    rp_y,pcr
                std     rp_y,pcr
                ldx     gw_ls,pcr
                cmpx    rp_first,pcr
                beq     rp_4
                cmpd    rp_h,pcr        ; below the page's foot?
                bhi     rp_want
rp_4            lda     gw_pcr,pcr
                sta     gw_pf,pcr
                ldx     gw_pe,pcr
                stx     gw_p,pcr
                tst     gw_end,pcr
                lbeq    rp_lp
                jsr     UseSystemFont   ; all of it fits
                bsr     rp_vl
rp_no           orcc    #1
                rts
; (reading a font closes the document's record file: noted, so that
; gw_reopen opens it again)
rp_vl           tst     f_vlir_open
                bne     rpv_x
                clr     gw_vl,pcr
rpv_x           rts
; (0.049) a cut wanted at gw_ls: its place, its ruler and font kept for
; overlay M, which cuts (twov.asm's gw_repag calls it next); carry clear
rp_want         jsr     UseSystemFont
                bsr     rp_vl
                ldx     gw_ls,pcr       ; (a line that starts a paragraph
                lda     -27,x           ;   with a ruler starts after it: the
                cmpa    #$11            ;   cut goes before the ruler, which
                bne     rpw_s           ;   then leads the next page instead
                lda     -28,x           ;   of being left at this one's end)
                cmpa    #$0D
                bne     rpw_s
                leax    -27,x
rpw_s           stx     rp_s,pcr
                ldx     gw_rul,pcr
                stx     rp_rulp,pcr
                andcc   #$FE
                rts
rp_h            fdb     0
rp_y            fdb     0
rp_first        fdb     0
