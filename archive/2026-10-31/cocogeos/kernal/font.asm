;----------------------------------------------------------------------
; font.asm - GEOS text: UseSystemFont, LoadCharSet, GetCharWidth,
; PutChar, PutString. Fonts are standard GEOS font records (words low
; byte first, as on disk), so C64 font files load unchanged.
;
; Position: r11 = x of the character's left edge, r1H = baseline row
; ("1 above the underline"); the cell's top row is r1H - baselineOffset.
; Each character replaces its whole cell (ink and background), as GEOS.
; Styles (currentMode): underline, bold (+1 px), reverse, italic (rows
; above the baseline lean right; ink only, so the slant can overhang the
; next character) and outline (+2 px wide, a row above and below).
;----------------------------------------------------------------------

; text state at start-up: system font, plain, whole screen
t_init          clr     <currentMode
                clr     <windowTop
                lda     #SCR_HEIGHT-1
                sta     <windowBottom
                ldd     #0
                std     <leftMargin
                ldd     #SCR_WIDTH-1
                std     <rightMargin
                bra     k_UseSystemFont

; UseSystemFont: the built-in BSW font (BSW 8 on Level 1)
k_UseSystemFont leax    sysfont,pcr
                bra     t_load

; LoadCharSet: r0 = font record
k_LoadCharSet   ldx     <r0
t_load          lda     ,x
                sta     <baselineOffset
                ldd     1,x
                exg     a,b
                std     <curSetWidth
                lda     3,x
                sta     <curHeight
                ldd     4,x
                exg     a,b
                leay    d,x
                sty     <curIndexTable
                ldd     6,x
                exg     a,b
                leay    d,x
                sty     <cardDataPntr
                rts

; X -> index entry of printable character A (32-126); C set if not printable
t_index         cmpa    #32
                blo     ti_no
                cmpa    #127
                bhs     ti_no
                suba    #32
                lsla
                tfr     a,b
                ldx     <curIndexTable
                abx
                andcc   #~CC_C
                rts
ti_no           orcc    #CC_C
                rts

; GetCharWidth: A = character -> A = width in pixels (0 if not printable)
k_GetCharWidth  bsr     t_index
                bcs     gcw_0
                ldd     ,x
                exg     a,b
                std     <t_b0
                ldd     2,x
                exg     a,b
                subd    <t_b0
                tfr     b,a
                rts
gcw_0           clra
                rts

;----------------------------------------------------------------------
; GetRealSize: A = character
; Returns: A = baselineOffset, B = width, Y = width, X = height
;----------------------------------------------------------------------
k_GetRealSize   bsr     k_GetCharWidth
                tsta
                beq     grs_zero
                ldb     <currentMode
                bitb    #SET_BOLD
                beq     grs_nb
                inca
grs_nb          ldb     <currentMode
                bitb    #SET_OUTLINE
                beq     grs_no
                adda    #2
grs_no          clrb
                exg     a,b             ; D = width (A=0, B=width)
                tfr     d,y             ; Y = width
                ldb     <curHeight
                lda     <currentMode
                bita    #SET_OUTLINE
                beq     grs_noh
                addb    #2
grs_noh         clra
                tfr     d,x             ; X = height
                tfr     y,d             ; B = width
                lda     <baselineOffset ; A = baseline offset
                rts
grs_zero        ldy     #0
                ldx     #0
                clra
                clrb
                rts

;----------------------------------------------------------------------
; SmallPutChar: fast PutChar for printable ASCII
;----------------------------------------------------------------------
k_SmallPutChar  lbra    k_PutChar

;----------------------------------------------------------------------
; PutString: r0 = zero-terminated string; r11, r1H as PutChar.
; r0 is left pointing after the terminator.
;----------------------------------------------------------------------
k_PutString     ldx     <r0
                lda     ,x+
                stx     <r0
                tsta
                beq     ps_done
                bsr     k_PutChar
                bra     k_PutString
ps_done         rts

;----------------------------------------------------------------------
; PutChar: A = character
;----------------------------------------------------------------------
k_PutChar       cmpa    #32
                lblo    t_ctrl
                lbsr    t_index
                lbcs    pch_done
                ldd     ,x              ; bit offset of the glyph
                exg     a,b
                std     <t_b0
                ldd     2,x
                exg     a,b
                subd    <t_b0
                stb     <t_w            ; width
                lbeq    pch_done
                stb     <t_gw           ; the glyph's own bits (masked before
                lda     <currentMode    ;   bold, so no neighbour leaks in)
                bita    #SET_BOLD       ; real width (GEOS GetRealSize):
                beq     pch_nb          ;   bold +1, outline +2
                inc     <t_w
pch_nb          ldb     <t_w
                bita    #SET_OUTLINE
                beq     pch_no
                addb    #2
                stb     <t_w
pch_no          clra                    ; right margin: fault if x+w-1 > right
                addd    <r11
                subd    #1
                cmpd    <rightMargin
                lbgt    pch_fault
                ldb     <t_w            ; cell mask: top t_w bits of 24
                bsr     t_mask
                ldd     t_k
                std     <t_m
                lda     t_k+2
                sta     <t_m+2
                ldb     <t_gw           ; glyph mask
                bsr     t_mask
                ldd     t_k
                std     <t_gm
                lda     t_k+2
                sta     <t_gm+2
                ldb     <t_b0+1         ; source shift and first byte
                andb    #7
                stb     <t_ssh
                ldd     <t_b0
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                addd    <cardDataPntr
                std     <t_src
                lbsr    g_setbuf
                ldb     <r11+1          ; destination shift and column
                andb    #7
                stb     <t_dsh
                ldd     <r11
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     <t_col
                lda     <r1H            ; rows: the font's, one more above
                suba    <baselineOffset ;   and below for outline
                sta     <t_y
                clr     <t_row
                lda     <curHeight
                sta     t_rend
                lda     #SCR_BPR        ; bytes to write per row, at most
                suba    <t_col          ;   3 and not past the row end
                cmpa    #3
                bls     pch_nb3
                lda     #3
pch_nb3         sta     <t_nb
                lda     <currentMode
                bita    #SET_ITALIC|SET_OUTLINE
                lbeq    pch_fast        ; plain/bold/underline/reverse
                bita    #SET_OUTLINE
                lbeq    pch_row
                dec     <t_y
                dec     <t_row
                inc     t_rend
                inc     t_rend
                lbra    pch_row

; B = width (1-24) -> t_k = 24 bits with the top B set
t_mask          ldx     #t_k
tmk_lp          cmpb    #8
                blo     tmk_p
                lda     #$FF
                subb    #8
                bra     tmk_s
tmk_p           leay    tmk_tab,pcr
                lda     b,y
                clrb
tmk_s           sta     ,x+
                cmpx    #t_k+3
                blo     tmk_lp
                rts
tmk_tab         fcb     $00,$80,$C0,$E0,$F0,$F8,$FC,$FE

;----------------------------------------------------------------------
; Fast path (no italic, no outline): the masks are aligned to x once per
; character, each row is shifted straight from the font's bit position
; to the screen's, and only the bytes the cell covers are written.
;----------------------------------------------------------------------
pch_fast        ldd     <t_m            ; write mask = cell mask >> dsh,
                std     <t_mm           ;   glyph mask likewise
                lda     <t_m+2
                sta     <t_mm+2
                ldb     <t_dsh
                beq     pf_m
pf_ms           lsr     <t_mm
                ror     <t_mm+1
                ror     <t_mm+2
                lsr     <t_gm
                ror     <t_gm+1
                ror     <t_gm+2
                decb
                bne     pf_ms
pf_m            ldb     <t_dsh          ; bytes the cell covers
                addb    <t_w
                decb
                lsrb
                lsrb
                lsrb
                incb
                cmpb    <t_nb
                bhs     pf_nb
                stb     <t_nb
pf_nb           lda     <currentMode    ; styles drawn per row
                anda    #SET_BOLD|SET_UNDERLINE|SET_REVERSE
                sta     t_fl
                ldb     <t_dsh          ; net shift, font -> screen: an
                subb    <t_ssh          ;   entry into a shift ladder
                bmi     pf_nl
                lslb
                lslb
                negb
                leax    pfv_r0,pcr
                bra     pf_ns
pf_nl           lslb                    ; (B = -n: -4n)
                lslb
                leax    pfv_l0,pcr
pf_ns           leax    b,x
                stx     t_shj
                ldx     <t_src
                stx     <t_fp
                tfr     cc,a        ; can the rows be written directly?
                sta     t_cc        ;   (IRQs held for this one character,
                orcc    #CC_I       ;   so the pointer cannot move in)
                lda     <t_y
                adda    <curHeight
                lbcs    pf_slow
                deca
                sta     <t_tmp3     ; last row
                ldx     <g_base
                cmpx    #SCREEN
                bne     pf_dir      ; back screen only: no pointer, no box
                tst     <m_drawn
                beq     pf_c2
                lda     <m_top      ; the pointer's rows overlap?
                cmpa    <t_tmp3
                bhi     pf_c2
                adda    <m_rows
                deca
                cmpa    <t_y
                lbhs    pf_slow
pf_c2           tst     ov_on       ; a protected box's rows overlap?
                beq     pf_dir
                lda     ov_top
                cmpa    <t_tmp3
                bhi     pf_dir
                lda     ov_bot
                cmpa    <t_y
                lbhs    pf_slow
; direct: no pointer and no protected box on these rows
pf_dir          lda     <t_y        ; all rows inside the window? (else
                cmpa    <windowTop  ;   row by row, which checks each)
                lblo    pf_slow
                lda     <t_tmp3
                cmpa    <windowBottom
                lbhi    pf_slow
                pshs    u
                ldb     <t_y
                lbsr    g_row
                ldb     <t_col
                abx
                tfr     x,u         ; U = row address
                ldy     <t_fp       ; Y = font row
pd_row          lbsr    pf_v
                ldb     <t_nb       ; v lies inside mm, so
                lda     ,u          ;   screen = (screen OR mm) EOR v
                ora     <t_mm
                eora    <t_v
                sta     ,u
                decb
                beq     pd_m
                lda     1,u
                ora     <t_mm+1
                eora    <t_v+1
                sta     1,u
                decb
                beq     pd_m
                lda     2,u
                ora     <t_mm+2
                eora    <t_v+2
                sta     2,u
pd_m            tst     <g_mir      ; front and back: same bytes to the back
                beq     pd_next
                ldb     <t_nb
                leax    BACKBUF-SCREEN,u
                lda     ,u
                sta     ,x
                decb
                beq     pd_next
                lda     1,u
                sta     1,x
                decb
                beq     pd_next
                lda     2,u
                sta     2,x
pd_next         inc     <t_y
                ldd     <curSetWidth
                leay    d,y
                leau    SCR_BPR,u
                inc     <t_row
                lda     <t_row
                cmpa    <curHeight
                blo     pd_row
                puls    u
                lda     t_cc
                tfr     a,cc
                lbra    pch_adv
; per row, with pointer priority and the protected box
pf_slow         lda     t_cc
                tfr     a,cc
pf_row          lda     <t_y            ; inside the window?
                cmpa    <windowTop
                blo     pf_next
                cmpa    <windowBottom
                bhi     pf_next
                ldy     <t_fp
                bsr     pf_v
pf_out          lbsr    pch_out
pf_next         inc     <t_y
                ldd     <t_fp
                addd    <curSetWidth
                std     <t_fp
                inc     <t_row
                lda     <t_row
                cmpa    <curHeight
                lblo    pf_row
                lbra    pch_adv

; t_v = the font row at t_fp, shifted to the screen position, glyph bits
; only, with bold, underline and reverse
pf_v            lda     2,y             ; Y = font row
                sta     <t_v+2
                ldd     ,y
                jmp     [t_shj]
                lsra                    ; shift right ladder (7 steps)
                rorb
                ror     <t_v+2
                lsra
                rorb
                ror     <t_v+2
                lsra
                rorb
                ror     <t_v+2
                lsra
                rorb
                ror     <t_v+2
                lsra
                rorb
                ror     <t_v+2
                lsra
                rorb
                ror     <t_v+2
                lsra
                rorb
                ror     <t_v+2
pfv_r0          bra     pf_st
                lsl     <t_v+2          ; shift left ladder (7 steps)
                rolb
                rola
                lsl     <t_v+2
                rolb
                rola
                lsl     <t_v+2
                rolb
                rola
                lsl     <t_v+2
                rolb
                rola
                lsl     <t_v+2
                rolb
                rola
                lsl     <t_v+2
                rolb
                rola
                lsl     <t_v+2
                rolb
                rola
pfv_l0
pf_st           anda    <t_gm           ; the glyph's own bits
                andb    <t_gm+1
                std     <t_v
                lda     <t_v+2
                anda    <t_gm+2
                sta     <t_v+2
                lda     t_fl            ; plain: done
                beq     pf_vx
                bita    #SET_BOLD
                beq     pf_ul
                ldd     <t_v            ; bold: v |= v >> 1
                lsra
                rorb
                std     <t_tmp3
                lda     <t_v+2
                rora
                ora     <t_v+2
                sta     <t_v+2
                ldd     <t_tmp3
                ora     <t_v
                orb     <t_v+1
                std     <t_v
pf_ul
                lda     <currentMode
                bita    #SET_UNDERLINE
                beq     pf_rev
                lda     <t_row          ; underline row = baseline + 1
                deca
                cmpa    <baselineOffset
                bne     pf_rev
                ldd     <t_mm
                std     <t_v
                lda     <t_mm+2
                sta     <t_v+2
pf_rev          lda     <currentMode
                bita    #SET_REVERSE
                beq     pf_vx
                ldd     <t_v
                eora    <t_mm
                eorb    <t_mm+1
                std     <t_v
                lda     <t_v+2
                eora    <t_mm+2
                sta     <t_v+2
pf_vx           rts

; B = glyph row (signed) -> t_v = its 24 bits, aligned, bold applied,
; masked to the glyph; 0 outside the font's rows
t_fetch         clr     <t_v
                clr     <t_v+1
                clr     <t_v+2
                tstb
                bmi     tf_x
                cmpb    <curHeight
                bhs     tf_x
                pshs    b               ; address = t_src + row * curSetWidth
                lda     <curSetWidth+1
                mul
                addd    <t_src
                std     t_k
                lda     <curSetWidth
                ldb     ,s+
                mul
                tfr     b,a
                clrb
                addd    t_k
                tfr     d,x
                ldd     ,x
                std     <t_v
                lda     2,x
                sta     <t_v+2
                ldb     <t_ssh
                beq     tf_al
tf_sl           lsl     <t_v+2
                rol     <t_v+1
                rol     <t_v
                decb
                bne     tf_sl
tf_al           ldd     <t_v            ; the glyph's own bits
                anda    <t_gm
                andb    <t_gm+1
                std     <t_v
                lda     <t_v+2
                anda    <t_gm+2
                sta     <t_v+2
                lda     <currentMode
                bita    #SET_BOLD
                beq     tf_x
                ldd     <t_v            ; bold: v |= v >> 1
                lsra
                rorb
                std     <t_tmp3
                lda     <t_v+2
                rora
                ora     <t_v+2
                sta     <t_v+2
                ldd     <t_tmp3
                ora     <t_v
                orb     <t_v+1
                std     <t_v
tf_x            rts

; outline row: o = (h(f(r-1)) | h(f(r)) | h(f(r+1))) AND NOT f(r), every
; f moved one pixel right; h(v) = v | v<<1 | v>>1
t_oline         clr     t_o
                clr     t_o+1
                clr     t_o+2
                ldb     <t_row
                decb
                bsr     t_fetch
                bsr     t_ohor
                ldb     <t_row
                incb
                bsr     t_fetch
                bsr     t_ohor
                ldb     <t_row
                bsr     t_fetch
                bsr     t_ohor          ; (leaves t_v = f(r) moved right)
                ldd     <t_v
                coma
                comb
                anda    t_o
                andb    t_o+1
                std     <t_v
                lda     <t_v+2
                coma
                anda    t_o+2
                sta     <t_v+2
                rts
t_ohor          lsr     <t_v            ; move right one pixel
                ror     <t_v+1
                ror     <t_v+2
                ldd     <t_v            ; o |= v
                ora     t_o
                orb     t_o+1
                std     t_o
                lda     <t_v+2
                ora     t_o+2
                sta     t_o+2
                ldd     <t_v            ; o |= v >> 1
                lsra
                rorb
                std     t_k
                lda     <t_v+2
                rora
                ora     t_o+2
                sta     t_o+2
                ldd     t_k
                ora     t_o
                orb     t_o+1
                std     t_o
                ldd     <t_v+1          ; o |= v << 1
                lslb
                rola
                std     t_k+1
                lda     <t_v
                rola
                ora     t_o
                sta     t_o
                ldd     t_k+1
                ora     t_o+1
                orb     t_o+2
                std     t_o+1
                rts

pch_row         lda     <t_y            ; inside the window?
                cmpa    <windowTop
                lblo    pch_next
                cmpa    <windowBottom
                lbhi    pch_next
                lda     <currentMode
                bita    #SET_OUTLINE
                beq     pch_plain
                lbsr    t_oline
                bra     pch_ul
pch_plain       ldb     <t_row
                lbsr    t_fetch
pch_ul          lda     <currentMode
                bita    #SET_UNDERLINE
                beq     pch_rev
                lda     <t_row          ; underline row = baseline + 1
                deca
                cmpa    <baselineOffset
                bne     pch_rev
                ldd     <t_m
                std     <t_v
                lda     <t_m+2
                sta     <t_v+2
pch_rev         lda     <currentMode
                bita    #SET_REVERSE
                beq     pch_wr
                ldd     <t_v
                eora    <t_m
                eorb    <t_m+1
                std     <t_v
                lda     <t_v+2
                eora    <t_m+2
                sta     <t_v+2
pch_wr          ldd     <t_m            ; write mask: the cell
                std     <t_mm
                lda     <t_m+2
                sta     <t_mm+2
                ldb     <t_dsh
                lda     <currentMode
                bita    #SET_ITALIC
                beq     pch_sh
                ldd     <t_v            ; italic: ink only (the slant
                std     <t_mm           ;   overhangs the next character),
                lda     <t_v+2          ;   rows above the baseline moved
                sta     <t_mm+2         ;   right by half their height
                lda     <baselineOffset
                suba    <t_row
                bmi     pch_i0
                lsra
                adda    <t_dsh
                tfr     a,b
                bra     pch_sh
pch_i0          ldb     <t_dsh
pch_sh          tstb
                beq     pch_put
pch_sr          lsr     <t_v
                ror     <t_v+1
                ror     <t_v+2
                lsr     <t_mm
                ror     <t_mm+1
                ror     <t_mm+2
                decb
                bne     pch_sr
pch_put         bsr     pch_out
pch_next        inc     <t_y
                inc     <t_row
                lda     <t_row
                cmpa    t_rend
                lblt    pch_row
pch_adv         ldb     <t_w            ; advance x
                clra
                addd    <r11
                std     <r11
pch_done        rts
; write row t_y: t_nb bytes from column t_col,
; screen = (screen AND NOT mm) OR (NOT v AND mm), with pointer priority
pch_out         ldb     <t_y
                lbsr    g_row
                ldb     <t_col
                abx
                stx     <g_span         ; span known before m_rb: faster
                lda     <t_nb           ;   under a protected box
                sta     <g_spn
                ldb     <t_y
                lbsr    m_rb
                pshs    u
                ldu     #t_v
                ldb     <t_nb
po_lp           lda     t_mm-t_v,u
                coma
                anda    ,x
                sta     <t_tmp3
                lda     ,u+
                coma
                anda    t_mm-t_v-1,u
                ora     <t_tmp3
                sta     ,x+
                decb
                bne     po_lp
                puls    u
                lbra    m_re

pch_fault        ldx     StringFaultVec  ; past the right margin: nothing drawn;
                beq     pchf_x          ;   GEOS jumps through StringFaultVec
                jmp     ,x
pchf_x           orcc    #CC_C
                rts

;----------------------------------------------------------------------
; Control codes (values from geosConstants)
;----------------------------------------------------------------------
t_ctrl          cmpa    #CR
                bne     tc_lf
                ldd     <leftMargin
                std     <r11
tc_down         lda     <r1H
                adda    <curHeight
                sta     <r1H
                rts
tc_lf           cmpa    #LF
                beq     tc_down
                ldb     #SET_UNDERLINE
                cmpa    #ULINEON
                beq     tc_on
                cmpa    #ULINEOFF
                beq     tc_off
                ldb     #SET_REVERSE
                cmpa    #REV_ON
                beq     tc_on
                cmpa    #REV_OFF
                beq     tc_off
                ldb     #SET_BOLD
                cmpa    #BOLDON
                beq     tc_on
                ldb     #SET_ITALIC
                cmpa    #ITALICON
                beq     tc_on
                ldb     #SET_OUTLINE
                cmpa    #OUTLINEON
                beq     tc_on
                cmpa    #PLAINTEXT
                bne     tc_goto
                clr     <currentMode
                rts
tc_on           orb     <currentMode
                stb     <currentMode
                rts
tc_off          comb
                andb    <currentMode
                stb     <currentMode
                rts
tc_goto         ldx     <r0             ; GOTOX: word x; GOTOY: byte y;
                cmpa    #GOTOY          ; GOTOXY: word x, byte y (from the string)
                beq     tc_y
                cmpa    #GOTOX
                beq     tc_x
                cmpa    #GOTOXY
                bne     tc_done
                bsr     tc_getx
                bra     tc_y
tc_x            bsr     tc_getx
                stx     <r0
                rts
tc_getx         ldd     ,x++
                exg     a,b
                std     <r11
                rts
tc_y            lda     ,x+
                sta     <r1H
                stx     <r0
tc_done         rts
