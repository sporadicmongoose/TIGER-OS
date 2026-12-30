; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; panel.inc - a settings panel drawn from a settings table (docs/drivers.md
; section 2; 2026-11-02: the panels show only what the loaded
; driver offers). Since 0.541 the Panels module's engine (apps/panels.asm),
; shared by Display, Keyboard Mouse and Joystick, which keep only their
; tables (include/panels.inc). In the Clock panel's style.
;
; Set before p_start (pe_main): pn_apply (the panel's routine that puts
; setting A into effect; 0.618: A = $FF on OK, for a setting that waits
; for it), pn_ttl (its title), pn_e1/pn_e2 (said if the
; table could not be had).
;
; Table: fdb the settings' block (Kernal RAM); fcb its place in TIGER
; Prefs, its size; then per setting: fcb kind, index; the label (zero-
; terminated); for CHOICE: fcb count, then the names; the end: fcb 0.
; Shown: the label, then one radio button per choice beneath it. OK saves
; the block in TIGER Prefs (drive A); Cancel puts the old values back.
;----------------------------------------------------------------------
RX              equ     WX0+16              ; radio buttons (a byte column)
RX2             equ     WX0+96             ; (2026-12-19) a second column's
LH              equ     12              ; a line
BY              equ     WY1-20          ; Cancel, OK
CX0             equ     48              ; Cancel and OK, where the UI puts them
OX0             equ     160             ;   (UI_PAIR; for the pages between)
BW              equ     48
PN_HITS         equ     20
TX              equ     WX0+8           ; tiles: 16 x 12, 18 apart (0.551:
                                        ;   clear of the scroll bar)
SX              equ     WX0+80             ; scales: radio buttons 16 apart (byte
                                        ;   columns)
KW              equ     28              ; key boxes: 28 x 12, 30 apart
KB_RKEY         equ     $6D             ; the Kernal's last key (matrix index)
TW              equ     16

; p_start: X = the table (carry set: none, X = why)
p_start         bcc     ps_ok
                lbsr    w_draw
                ldy     #WX0+8
                ldx     pn_e1,pcr
                lda     #WY0+30
                lbsr    text
                ldy     #WX0+8
                ldx     pn_e2,pcr
                lda     #WY0+42
                lbsr    text
                inc     done,pcr        ; OK and Cancel: just leave
                bra     ps_v
ps_ok           stx     pn_tab,pcr
                ldy     ,x              ; the old values, for Cancel
                ldb     3,x
                leau    pn_old,pcr
ps_c            lda     ,y+
                sta     ,u+
                decb
                bne     ps_c
                lbsr    w_draw
                lbsr    th_find         ; (does this page show a value of
                lbsr    p_draw          ;   Thistle's?)
ps_v            leax    p_click,pcr
                stx     otherPressVec
                leax    p_key,pcr
                stx     keyVector
                rts

;----------------------------------------------------------------------
; drawing
;----------------------------------------------------------------------
w_draw          lbsr    sf_who          ; Settings' window (2026-12-26), this
                lbsr    sf_draw         ;   panel's category chosen in it
                ldx     pn_ttl,pcr
                lbsr    sf_head
                ldb     #1
                lbsr    sf_foot
                lda     #$FF            ; (no other category asked for)
                sta     pn_go,pcr
                rts

; the settings: labels and radio buttons, top to bottom (those whose
; condition does not hold left out); the radio buttons' places noted for
; clicks (pn_hit: y, setting, choice, x or 0)
p_draw          clra                    ; the area cleared
                jsr     SetPattern
                lda     #WY0+13
                ldb     #BY-8
                ldx     #WX0+1
                ldy     #SF_R-1
                lbsr    rect
                lbsr    pd_who          ; (a driver's page: who it is)
                clr     pn_nh,pcr
                clr     th_on,pcr
                clr     pn_cp,pcr       ; laid out from page 0
                lda     pn_y0,pcr
                sta     pn_y,pcr
                ldx     pn_tab,pcr
                leax    4,x
pd_s            tst     ,x              ; a setting
                lbeq    pd_x
                lbsr    e_head          ; kind, index; Z clear: not shown
                beq     pd_sh
                lbsr    e_body          ; (past it)
                bra     pd_s
pd_sh           lbsr    e_size          ; (2026-11-03: settings that
                adda    pn_y,pcr        ;   would pass the buttons go on
                bcs     pd_pg           ;   another page, "< 1/2 >" turns
                cmpa    #BY-4           ;   them)
                bls     pd_on
pd_pg           lda     pn_y,pcr
                cmpa    pn_y0,pcr
                beq     pd_on           ; (a page's first: kept on it)
                inc     pn_cp,pcr
                lda     pn_y0,pcr
                sta     pn_y,pcr
pd_on           lda     pn_cp,pcr       ; not on the page shown: passed by
                cmpa    pn_pg,pcr
                beq     pd_sh0
                lbsr    e_size
                adda    pn_y,pcr
                sta     pn_y,pcr
                lbsr    e_body
                lbra    pd_s
pd_sh0          lbsr    th_see
                lda     pn_k,pcr        ; a caption: its words over the
                cmpa    #ST_CAPTION     ;   scales
                lbeq    pd_cap
                pshs    x               ; its label
                ldy     #WX0+8
                lda     pn_y,pcr
                adda    #8
                lbsr    text
                puls    x
pd_l            tst     ,x+             ; past the label
                bne     pd_l
                lda     pn_k,pcr
                cmpa    #ST_SWATCH
                bne     pd_ch
                lda     ,x+             ; a swatch: a box in its pattern
                pshs    x
                lbsr    swatch
                puls    x
                bra     pd_ch2
pd_ch           cmpa    #ST_SCALE
                bne     pd_kk
                lbsr    scale
                lbra    pd_s1
pd_kk           cmpa    #ST_KEYS
                bne     pd_t
                lbsr    keys
                lbra    pd_n
pd_t            cmpa    #ST_TILES
                bne     pd_pi
                lbsr    tiles
                lbra    pd_n
pd_pi           cmpa    #ST_PICTURE     ; (0.653) a picture: < it >, its name
                bne     pd_ch1
                lbsr    picture
                lbra    pd_s
pd_ch1          cmpa    #ST_DROP        ; (2026-12-30) a drop-down list
                bne     pd_ch3
                lbsr    drop
                lbra    pd_n
pd_ch3          cmpa    #ST_CHOICE
                lbne    pd_n
pd_ch2          lda     ,x+             ; its choices
                sta     pn_cn,pcr
                clr     pn_c,pcr
                lbsr    c_rows          ; (2026-12-19) more than 6: two
                sta     pn_cr,pcr       ;   columns, pn_cr rows (0: one)
                lda     pn_y,pcr
                sta     pn_cy,pcr
                lda     #RX
                sta     pn_rx,pcr
pd_c            lda     pn_cr,pcr       ; the second column's first?
                beq     pd_c1
                cmpa    pn_c,pcr
                bne     pd_c1
                lda     pn_cy,pcr
                sta     pn_y,pcr
                lda     #RX2
                sta     pn_rx,pcr
pd_c1           lda     pn_y,pcr
                adda    #LH
                sta     pn_y,pcr
                pshs    x
                lbsr    radio           ; (this choice: pn_c)
                lda     pn_y,pcr        ; its name
                adda    #7
                ldb     pn_rx,pcr
                addb    #10
                clra
                tfr     d,y
                lda     pn_y,pcr
                adda    #7
                ldx     ,s
                lbsr    text
                puls    x
pd_cl           tst     ,x+
                bne     pd_cl
                inc     pn_c,pcr
                lda     pn_c,pcr
                cmpa    pn_cn,pcr
                blo     pd_c
                lda     pn_cr,pcr       ; (two columns: below the longer)
                beq     pd_n
                ldb     #LH
                mul
                addb    pn_cy,pcr
                stb     pn_y,pcr
                clr     pn_cr,pcr       ;   (and one column again)
                lda     #RX
                sta     pn_rx,pcr
pd_n            lda     pn_y,pcr        ; a little room between settings
                adda    #4
                sta     pn_y,pcr
pd_s1           lda     pn_y,pcr        ; (scales and captions: none)
                adda    #LH
                sta     pn_y,pcr
                lbra    pd_s
pd_cap          pshs    x               ; the left word at the scales' left,
                ldy     #SX-6           ;   the right one at their right
                lda     pn_y,pcr
                adda    #8
                lbsr    text
                puls    x
pdc_l           tst     ,x+
                bne     pdc_l
                pshs    x
                lbsr    strw
                std     pn_w,pcr
                ldb     pn_i,pcr        ; (2026-12-30: over a scale of 5 and the
                lda     #16             ;   caption's index more)
                mul
                addd    #SX+4*16+14
                subd    pn_w,pcr
                tfr     d,y
                ldx     ,s
                lda     pn_y,pcr
                adda    #8
                lbsr    text
                puls    x
pdc_r           tst     ,x+
                bne     pdc_r
                bra     pd_s1
pd_x            lda     pn_cp,pcr       ; the pages
                inca
                adda    pn_dr,pcr       ; (a driver's: and About)
                sta     pn_np,pcr
                cmpa    #1              ; (0.625; 2026-11-14: pages
                beq     pd_1            ;   as tabs, as OS/2's notebooks: the
                tst     pn_tb,pcr       ;   first time there are two or more,
                bne     pd_1            ;   laid out again under a row of
                inc     pn_tb,pcr       ;   tabs)
                lda     #WY0+30
                sta     pn_y0,pcr
                lbra    p_draw
pd_1            lda     pn_np,pcr
                cmpa    pn_pg,pcr       ; (fewer now: the first shown)
                bhi     pd_de
                clr     pn_pg,pcr
                lbra    p_draw
pd_de           tst     pn_tb,pcr       ; (0.625: the pages are tabs)
                beq     pd_dx
                lbsr    pd_tabs         ; (a driver's: X = their names, About's
                lda     pn_pg,pcr       ;   page drawn if it is the one shown)
                ldb     pn_np,pcr
                lbsr    sf_tabs
pd_dx           lbra    th_show
s_tabs          fcn     "Page 1"
                fcn     "Page 2"
                fcn     "Page 3"
                fcn     "Page 4"
                fcn     "Page 5"
                fcn     "Page 6"

; X -> a shown setting's label (pn_k its kind): A = the rows it takes (X
; kept), as p_draw lays it out
e_size          pshs    x
es_l            tst     ,x+
                bne     es_l
                lda     pn_k,pcr
                cmpa    #ST_CAPTION
                beq     es_1
                cmpa    #ST_SCALE
                beq     es_1
                cmpa    #ST_KEYS
                beq     es_k
                cmpa    #ST_TILES
                beq     es_t
                cmpa    #ST_PICTURE
                beq     es_p
                cmpa    #ST_SWATCH
                bne     es_c
                leax    1,x
                bra     es_n
es_c            cmpa    #ST_CHOICE
                bne     es_o
es_n            lda     ,x
                lbsr    c_rows1         ; (2026-12-19: two columns' rows)
                ldb     #LH
                mul
                addb    #4+LH
                tfr     b,a
                puls    x,pc
es_o            lda     #4+LH
                puls    x,pc
es_1            lda     #LH
                puls    x,pc
es_k            lda     #2*(LH+2)+4+LH
                puls    x,pc
es_t            lda     #LH+2+4+4+LH
                puls    x,pc
es_p            lda     #PI_SIZE
                puls    x,pc

; X -> a setting: pn_k = its kind, pn_i = its index, X past its head; Z
; set if it is shown (no condition, or its condition holds: setting
; cidx's value = cval)
e_head          lda     ,x+
                sta     pn_k,pcr
                lda     ,x+
                sta     pn_i,pcr
                lda     pn_k,pcr
                bpl     eh_y
                anda    #$7F
                sta     pn_k,pcr
                lda     ,x+             ; the condition
                ldb     ,x+
                pshs    x
                ldx     pn_tab,pcr
                ldx     ,x
                cmpb    a,x
                puls    x,pc            ; (PULS keeps Z)
eh_y            clra                    ; Z set
                rts

; X -> a setting's label: X past the rest of the setting
e_body          tst     ,x+
                bne     e_body
                lda     pn_k,pcr
                cmpa    #ST_TILES
                bne     eb_s
                ldb     ,x+             ; (its patterns)
                abx
                rts
eb_s            cmpa    #ST_SCALE
                bne     eb_k
                leax    1,x             ; (its count)
                rts
eb_k            cmpa    #ST_CAPTION
                bne     eb_k2
eb_cw           tst     ,x+             ; (its right word)
                bne     eb_cw
                rts
eb_k2           cmpa    #ST_KEYS
                beq     eb_n
                cmpa    #ST_DROP
                beq     eb_n
                cmpa    #ST_PICTURE     ; (its file prefix, then as a choice)
                bne     eb_sw
eb_pf           tst     ,x+
                bne     eb_pf
                bra     eb_n
eb_sw
                cmpa    #ST_SWATCH
                bne     eb_c
                leax    1,x             ; (its pattern)
                bra     eb_n
eb_c            cmpa    #ST_CHOICE
                bne     eb_x
eb_n            ldb     ,x+             ; the choices' names
eb_l            tst     ,x+
                bne     eb_l
                decb
                bne     eb_l
eb_x            rts

; A = a pattern byte: a 40 x 10 box of it at the right of the label's line
; (the artifact colour test: the user says which colour it shows)
swatch          ldb     #8
                leax    pn_pat,pcr
sp_l            sta     ,x+
                decb
                bne     sp_l
                leax    pn_pat,pcr
                stx     <curPattern
                lda     pn_y,pcr
                tfr     a,b
                addb    #9
                pshs    d               ; (2026-12-30) right after the label's
                ldd     <r11            ;   words, where the text ended
                addd    #6
                tfr     d,x
                addd    #39
                tfr     d,y
                puls    d
                lbsr    rect
                lda     #$FF
                jmp     FrameRectangle

; X -> a tile row (count, patterns): the tiles on the next line, the one
; chosen framed twice; each noted for clicks. X past the row.
tiles           lda     pn_y,pcr
                adda    #LH+2
                sta     pn_y,pcr
                lda     ,x+
                sta     pn_cn,pcr
                clr     pn_c,pcr
tl_l            lda     pn_c,pcr        ; its x: TX + 18 c
                ldb     #18
                mul
                addb    #TX
                stb     pn_tx,pcr
                lda     pn_tx,pcr       ; noted (its x)
                ldb     #TW
                lbsr    p_note
                pshs    x               ; drawn in its pattern
                lda     ,x
                jsr     SetPattern
                lda     pn_y,pcr
                tfr     a,b
                addb    #11
                ldx     #0
                ldy     #0
                pshs    a,b
                ldb     pn_tx,pcr
                clra
                tfr     d,x
                addd    #TW-1
                tfr     d,y
                puls    a,b
                lbsr    rect
                lda     #$FF
                jsr     FrameRectangle
                lbsr    tl_frame
                puls    x
                leax    1,x
                inc     pn_c,pcr
                lda     pn_c,pcr
                cmpa    pn_cn,pcr
                lblo    tl_l
                lda     pn_y,pcr
                adda    #4
                sta     pn_y,pcr
                rts

; (0.653; 2026-11-15: the wallpapers' list ran over the buttons,
; and no sample) X -> a picture setting past its label: its file prefix,
; count, names. The picture (64 x 48, BitmapUp's form, from byte 6144 of
; "prefix n": art/wallpapers.py) in a frame, < and > beside it, the name
; under it. X past the setting.
PI_X            equ     128             ; the picture (byte column 16: 96 ran
                                        ;   over the list's line, x 70)
PI_SIZE         equ     12+48+10        ; the rows it takes, label included
picture         stx     pn_ppf,pcr
pic_p           tst     ,x+
                bne     pic_p
                lda     ,x+
                sta     pn_pcn,pcr
                stx     pn_pnm,pcr
                ldb     pn_pcn,pcr
pic_n           tst     ,x+
                bne     pic_n
                decb
                bne     pic_n
                pshs    x
                lda     pn_y,pcr        ; the picture's top (under the label)
                adda    #12
                sta     pn_py,pcr
                adda    #18             ; < and >: noted (their row)
                sta     pn_y,pcr
                clr     pn_c,pcr
                lda     #PI_X-28
                ldb     #16
                lbsr    p_note
                inc     pn_c,pcr
                lda     #PI_X+64+12
                ldb     #16
                lbsr    p_note
                clr     pn_c,pcr
                bsr     pi_draw
                lda     pn_py,pcr       ; past it and its name
                adda    #48+10
                sta     pn_y,pcr
                puls    x,pc

; the picture of setting pn_i's value, its frame, < >, its name
pi_draw         clra                    ; its area cleared
                jsr     SetPattern
                lda     pn_py,pcr
                deca
                ldb     pn_py,pcr
                addb    #48+9
                ldx     #PI_X-30
                ldy     #PI_X+64+30
                lbsr    rect
                lda     pn_py,pcr       ; the frame
                deca
                sta     <r2L
                adda    #49
                sta     <r2H
                ldd     #PI_X-1
                std     <r3
                ldd     #PI_X+64
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                ldx     #PI_X-28        ; < and >
                leay    s_pil,pcr
                lbsr    pi_arrow
                ldx     #PI_X+64+12
                leay    s_pir,pcr
                lbsr    pi_arrow
                lbsr    p_val           ; the picture (none: white)
                tsta
                lbeq    pi_nm
                leax    pn_fn,pcr       ; "prefix n"
                ldy     pn_ppf,pcr
pi_fc           ldb     ,y+
                beq     pi_fd
                stb     ,x+
                bra     pi_fc
pi_fd           adda    #'0
                sta     ,x+
                clr     ,x
                leax    pn_fn,pcr
                stx     <r6
                jsr     FindFile
                lbcs    pi_nm
                ldd     f_cur_fd        ; its descriptor: the data's first
                ldx     #diskBlkBuf     ;   sector (as the File Manager's
                jsr     ReadLSN         ;   wallpaper, apps/fm/paper.asm)
                lbcs    pi_nm
                ldd     diskBlkBuf+$11
                addd    #24             ; the picture: its 25th and 26th
                std     pn_lsn,pcr
                ldx     #diskBlkBuf
                jsr     ReadLSN
                lbcs    pi_nm
                ldx     #diskBlkBuf
                leay    pn_pic,pcr
                clrb
pi_c1           lda     ,x+
                sta     ,y+
                decb
                bne     pi_c1
                ldd     pn_lsn,pcr
                addd    #1
                ldx     #diskBlkBuf
                jsr     ReadLSN
                lbcs    pi_nm
                ldx     #diskBlkBuf
                leay    pn_pic+256,pcr
                ldb     #389-256
pi_c2           lda     ,x+
                sta     ,y+
                decb
                bne     pi_c2
                leax    pn_pic,pcr
                stx     <r0
                lda     #PI_X/8
                sta     <r1L
                lda     pn_py,pcr
                sta     <r1H
                lda     #8              ; 8 bytes wide, 48 rows
                sta     <r2L
                lda     #48
                sta     <r2H
                jsr     BitmapUp
                ldd     scrWidth        ; (2026-12-30: only on the 1-bit screen.
                cmpd    #SCR_WIDTH      ;   Another isn't at SCREEN: a driver's
                bne     pi_nm           ;   code is there, and has no such colours)
                lda     #$FF            ; (0.687, the fixes list: the samples
                jsr     ArtPhase        ;   ignored the colour answer) "Red":
                tsta                    ;   each row a dot to the right, as
                bne     pi_nm           ;   the desk's (apps/fm/paper.asm)
                jsr     TempHideMouse
                lda     pn_py,pcr
                ldb     #32
                mul
                addd    #SCREEN+PI_X/8
                tfr     d,x
                ldb     #48
pi_sh           andcc   #$FE
                ror     ,x
                ror     1,x
                ror     2,x
                ror     3,x
                ror     4,x
                ror     5,x
                ror     6,x
                ror     7,x
                leax    32,x
                decb
                bne     pi_sh
pi_nm           lbsr    p_val           ; its name, centred under it
                ldx     pn_pnm,pcr
                tsta
pi_nl           beq     pi_nw
pi_ns           tst     ,x+
                bne     pi_ns
                deca
                bra     pi_nl
pi_nw           pshs    x
                lbsr    strw
                lsra
                rorb
                pshs    d
                ldd     #PI_X+32
                subd    ,s++
                tfr     d,y
                puls    x
                lda     pn_py,pcr
                adda    #48+8
                lbra    text

; X = the left of a 16 x 12 box at the picture's middle, Y = its sign
pi_arrow        pshs    x,y
                lda     pn_py,pcr
                adda    #18
                sta     <r2L
                adda    #11
                sta     <r2H
                stx     <r3
                leax    15,x
                stx     <r4
                lda     #$FF
                jsr     FrameRectangle
                puls    x,y
                exg     x,y
                leay    5,y
                lda     pn_py,pcr
                adda    #18+8
                lbra    text
s_pil           fcn     "<"
s_pir           fcn     ">"

; X -> a scale's count: its radio buttons on the label's line, 16 apart
; from SX (value: the level); X past it
scale           lda     ,x+
                sta     pn_cn,pcr
                clr     pn_c,pcr
sc_l            lda     pn_c,pcr        ; its x
                lsla
                lsla
                lsla
                lsla
                adda    #SX
                sta     pn_tx,pcr
                ldb     #8              ; noted
                lbsr    p_note
                pshs    x
                lbsr    sc_bm
                puls    x
                inc     pn_c,pcr
                lda     pn_c,pcr
                cmpa    pn_cn,pcr
                blo     sc_l
                rts

; X -> key boxes (count, names): on the next line a box per key with the
; key's name in it (the one waiting for a key inverted), the names under;
; X past them
keys            lda     ,x+
                sta     pn_cn,pcr
                lda     pn_y,pcr
                adda    #LH+2
                sta     pn_y,pcr
                clr     pn_c,pcr
ky_l            lda     pn_c,pcr        ; its x: TX + 30 c
                ldb     #30
                mul
                addb    #TX
                stb     pn_tx,pcr
                lda     pn_c,pcr        ; noted (a key box: the choice's
                ora     #$80            ;   bit 7)
                sta     pn_c,pcr
                lda     pn_tx,pcr
                ldb     #KW
                lbsr    p_note
                lda     pn_c,pcr
                anda    #$7F
                sta     pn_c,pcr
                pshs    x
                lbsr    ky_box
ky_n            puls    x               ; its name under the box
                pshs    x
                ldb     pn_tx,pcr
                clra
                tfr     d,y
                lda     pn_y,pcr
                adda    #23
                lbsr    text
                puls    x
ky_s            tst     ,x+
                bne     ky_s
                inc     pn_c,pcr
                lda     pn_c,pcr
                cmpa    pn_cn,pcr
                lblo    ky_l
                lda     pn_y,pcr        ; past the names
                adda    #LH+2
                sta     pn_y,pcr
ky_x            rts

; the outer frame of tile pn_c (pn_tx, pn_y): black if chosen, white if not
tl_frame
                clra                    ; the outer frame: black if chosen,
                lbsr    p_val           ;   white if not
                cmpa    pn_c,pcr
                bne     tl_w
                lda     #$FF
                bra     tl_f
tl_w            clra
tl_f            pshs    a
                lda     pn_y,pcr
                suba    #2
                sta     <r2L
                adda    #15
                sta     <r2H
                ldb     pn_tx,pcr
                clra
                subd    #2
                std     <r3
                addd    #TW+3
                std     <r4
                puls    a
                jsr     FrameRectangle
                rts

; the radio button of choice pn_c at pn_tx, pn_y: on if it is the value
sc_bm           lbsr    p_val           ; (0.541: the UI Library's radio
                clrb                    ;   button)
                cmpa    pn_c,pcr
                bne     sc_b
                incb
sc_b            pshs    b
                ldb     pn_tx,pcr
                clra
                tfr     d,x
                lda     pn_y,pcr
                puls    b
                UI      UI_RADIO
                rts

; key box pn_c of setting pn_i at pn_tx, pn_y: its key's name; inverted if
; waiting for its key
ky_box
                clra                    ; the box
                jsr     SetPattern
                lda     pn_y,pcr
                tfr     a,b
                addb    #13
                pshs    a,b
                ldb     pn_tx,pcr
                clra
                tfr     d,x
                addd    #KW-1
                tfr     d,y
                puls    a,b
                lbsr    rect
                lda     #$FF
                jsr     FrameRectangle
                ldx     pn_tab,pcr      ; its key's name, centred
                ldx     ,x
                lda     pn_i,pcr
                adda    pn_c,pcr
                ldb     a,x
                lbsr    keyname         ; X = the name
                pshs    x
                lbsr    strw
                lsra
                rorb
                pshs    d
                ldb     pn_tx,pcr
                clra
                addd    #KW/2
                subd    ,s++
                tfr     d,y
                puls    x
                lda     pn_y,pcr
                adda    #10
                lbsr    text
                tst     pn_kw,pcr       ; waiting for its key: inverted
                beq     kb_x
                lda     pn_c,pcr
                cmpa    pn_kc,pcr
                bne     kb_x
                lda     pn_i,pcr
                cmpa    pn_ki,pcr
                bne     kb_x
                lda     pn_y,pcr
                sta     <r2L
                adda    #13
                sta     <r2H
                ldb     pn_tx,pcr
                clra
                std     <r3
                addd    #KW-1
                std     <r4
                jsr     InvertRectangle
kb_x            rts

; h_redo: A = a setting: only its own buttons, frames or boxes drawn again
; (2026-11-02: a click redrew the whole panel)
h_redo          sta     pn_t,pcr
                clr     pn_j,pcr
hr_l            lda     pn_j,pcr
                cmpa    pn_nh,pcr
                bhs     hr_x
                ldb     #6
                mul
                leax    pn_hit,pcr
                abx
                lda     1,x
                cmpa    pn_t,pcr
                bne     hr_n
                sta     pn_i,pcr
                lda     ,x
                sta     pn_y,pcr
                lda     2,x
                anda    #$7F
                sta     pn_c,pcr
                lda     3,x
                bne     hr_tx
                lda     #RX
hr_tx           sta     pn_tx,pcr
                lda     5,x
                cmpa    #ST_TILES
                bne     hr_k
                lbsr    tl_frame
                bra     hr_n
hr_k            cmpa    #ST_PICTURE     ; (0.653) the picture and name again,
                bne     hr_k2           ;   once (its < hit)
                tst     pn_c,pcr
                bne     hr_n
                lbsr    pi_draw
                bra     hr_n
hr_k2           cmpa    #ST_DROP        ; (the library has drawn it)
                beq     hr_n
                cmpa    #ST_KEYS
                bne     hr_b
                lbsr    ky_box
                bra     hr_n
hr_b            lbsr    sc_bm
hr_n            inc     pn_j,pcr
                bra     hr_l
hr_x            rts

; p_dep: A = a setting -> carry set if another is shown only for some value
; of it (then the whole panel is drawn again: settings come and go)
p_dep           sta     pn_t,pcr
                ldx     pn_tab,pcr
                leax    4,x
pdp_l           lda     ,x
                beq     pdp_no
                anda    #$7F
                sta     pn_k,pcr
                lda     ,x
                bpl     pdp_n
                lda     2,x
                cmpa    pn_t,pcr
                beq     pdp_y
                leax    2,x
pdp_n           leax    2,x
                lbsr    e_body
                bra     pdp_l
pdp_y           orcc    #$01
                rts
pdp_no          andcc   #$FE
                rts

; the hint while a key box waits, on a fixed line over the buttons (A = 0:
; cleared)
hint            pshs    a
                clra
                jsr     SetPattern
                lda     #BY-18
                ldb     #BY-8
                ldx     #WX0+2
                ldy     #WX1-2
                lbsr    rect
                puls    a
                tsta
                beq     hn_x
                ldy     #WX0+8
                leax    s_kpress,pcr
                lda     #BY-10
                lbra    text
hn_x            rts


; B = a key's matrix index -> X = its name (2-3 letters)
keyname         cmpb    #56
                blo     kn_i
                ldb     #56
kn_i            lda     #3
                mul
                leax    kn_tab,pcr
                abx
                leay    pn_kn,pcr
                ldb     #3
kn_c            lda     ,x+
                cmpa    #' '
                beq     kn_s
                sta     ,y+
kn_s            decb
                bne     kn_c
                clr     ,y
                leax    pn_kn,pcr
                rts
; the CoCo's keyboard matrix, row by row (row * 8 + column)
kn_tab          fcc     "@  A  B  C  D  E  F  G  "
                fcc     "H  I  J  K  L  M  N  O  "
                fcc     "P  Q  R  S  T  U  V  W  "
                fcc     "X  Y  Z  UP DN LF RT SPC"
                fcc     "0  1  2  3  4  5  6  7  "
                fcc     "8  9  :  ;  ,  -  .  /  "
                fcc     "ENTCLRBRK         ALTSHF"
                fcc     "?  "
s_kpress        fcn     "Press its new key (BREAK: keep)."

; p_note: A = x (0: the whole width), B = width: the place pn_y of choice
; pn_c of setting pn_i noted for clicks (X kept)
p_note          pshs    x
                pshs    a,b
                lda     pn_nh,pcr
                cmpa    #PN_HITS
                bhs     pn_x
                ldb     #6
                mul
                leax    pn_hit,pcr
                abx
                lda     pn_y,pcr
                sta     ,x
                lda     pn_i,pcr
                sta     1,x
                lda     pn_c,pcr
                sta     2,x
                lda     ,s
                sta     3,x
                lda     1,s
                sta     4,x
                lda     pn_k,pcr
                sta     5,x
                inc     pn_nh,pcr
pn_x            puls    a,b,x,pc

; a radio button at RX, pn_y for choice pn_c of setting pn_i, on if the
; setting's value is that choice; its place noted
radio           clra                    ; noted for clicks (the whole width;
                clrb                    ;   2026-12-19: two columns, its own)
                tst     pn_cr,pcr
                beq     rd_1
                lda     pn_rx,pcr
                ldb     #RX2-RX
rd_1            lbsr    p_note
                lda     pn_rx,pcr
                sta     pn_tx,pcr
                lbra    sc_bm
; (2026-12-19) a choice's rows: A = its count -> A = rows in two columns
; (count+1)/2 if more than 6 fit badly in one, else 0 (c_rows: pn_cn's);
; c_rows1 gives the rows either way (the count if one column)
c_rows          lda     pn_cn,pcr
                cmpa    #6
                bls     cr_0
                inca
                lsra
                rts
cr_0            clra
                rts
c_rows1         cmpa    #6
                bls     cr_1
                inca
                lsra
cr_1            rts
; A = setting pn_i's value; X -> it
p_val           ldx     pn_tab,pcr
                ldx     ,x
                lda     pn_i,pcr
                leax    a,x
                lda     ,x
                rts


;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
p_key           lda     pn_dl+UL_FLG,pcr ; an open list has every key
                bita    #UD_OPEN
                beq     pk_kw
                lda     keyData
                UID     pn_dl,UI_DKEY
                lbra    dr_ans
pk_kw           tst     pn_kw,pcr       ; a key box waiting: this key is
                beq     pk_n            ;   its (BREAK: as it was)
                clr     pn_kw,pcr
                clra
                lbsr    hint
                lda     keyData
                cmpa    #KEY_STOP
                beq     pk_k
                lda     <KB_RKEY
                pshs    a
                ldx     pn_tab,pcr
                ldx     ,x
                ldb     pn_ki,pcr
                addb    pn_kc,pcr
                puls    a
                sta     b,x
                lda     pn_ki,pcr
                jsr     [pn_apply,pcr]
pk_k            lda     pn_ki,pcr
                lbra    h_redo
pk_n            lda     keyData
                cmpa    #KEY_STOP       ; BREAK, SHIFT+BREAK: Cancel
                lbeq    p_cancel
                cmpa    #KEY_ESC
                lbeq    p_cancel
                cmpa    #13             ; ENTER: OK
                lbeq    p_ok
                ldb     #1              ; UP, DOWN: the category before, after
                cmpa    #KEY_DOWN
                beq     pk_go
                ldb     #-1
                cmpa    #KEY_UP
                bne     pk_nx
pk_go           tfr     b,a
                lbsr    sf_step
                lbne    p_goto
pk_nx           rts

p_click         lda     pn_dl+UL_FLG,pcr ; an open list has every press and
                bita    #UD_OPEN        ;   release
                lbne    dr_hit
                tst     <mouseData      ; presses
                lbmi    pc_x
                ldd     <mouseXPos
                std     p_mx,pcr
                lda     <mouseYPos
                sta     p_my,pcr
                UI      UI_INCLOSE      ; the close box: as Cancel
                lbcs    p_cancel
                lbsr    sf_hit          ; a category in the list
                cmpa    #$FF
                bne     p_goto
                lbsr    sf_fhit         ; Cancel, OK
                deca
                lbeq    p_cancel
                deca
                lbeq    p_ok
                tst     pn_tb,pcr       ; (0.625) a tab: its page
                beq     pc_r
                lbsr    pd_tn           ; (their names; a driver's with About)
                ldb     pn_np,pcr
                lbsr    sf_thit
                tsta
                bmi     pc_r
                cmpa    pn_pg,pcr
                beq     pc_x
                sta     pn_pg,pcr
                lbra    p_draw
; p_goto: A = another category: this panel ended, that one next. What was
; changed is kept, as OK does (nothing changed: nothing to save)
p_goto          cmpa    sf_c,pcr
                beq     pc_x
                sta     pn_go,pcr
                tst     done,pcr
                bne     p_leave
                ldx     pn_tab,pcr
                ldy     ,x
                ldb     3,x
                leau    pn_old,pcr
pg_l            lda     ,y+
                cmpa    ,u+
                lbne    p_ok
                decb
                bne     pg_l
; p_leave: the panel is done: the category asked for, or back
p_leave         lda     pn_go,pcr
                bmi     pl_x
                lbsr    sf_goto         ; (back: its file is not there)
pl_x            jmp     RstrAppl
pc_x            rts
pc_r            tst     done,pcr        ; (no table: nothing to choose)
                bne     pc_x
                clr     pn_j,pcr        ; a radio button or tile
pch_l           lda     pn_j,pcr
                cmpa    pn_nh,pcr
                lbhs    pc_x
                ldb     #6
                mul
                leax    pn_hit,pcr
                abx
                lda     p_my,pcr        ; its rows
                cmpa    ,x
                lblo    pch_n
                lda     ,x
                adda    #11
                cmpa    p_my,pcr
                lblo    pch_n
                ldb     3,x             ; a tile, a level, a key: its
                beq     pch_y           ;   columns too
                clra
                cmpd    p_mx,pcr
                lbhi    pch_n
                addb    4,x
                adca    #0
                subd    #1
                cmpd    p_mx,pcr
                lblo    pch_n
pch_y           lda     2,x             ; a key box: wait for its key
                bpl     pch_v
                anda    #$7F
                sta     pn_kc,pcr
                lda     1,x
                sta     pn_ki,pcr
                inc     pn_kw,pcr
                lda     #1
                lbsr    hint
                lda     pn_ki,pcr
                lbra    h_redo
pch_v
                lda     1,x             ; this one: the value set, put into
                sta     pn_i,pcr        ;   effect, the buttons redrawn
                ldb     5,x
                cmpb    #ST_DROP
                lbeq    dr_open
                                        ; (0.653) a picture's < or >: the
                cmpb    #ST_PICTURE     ;   one before or after, round
                bne     pch_c
                ldb     2,x
                lbsr    p_val
                pshs    x
                stb     pn_dir,pcr
                ldb     pn_pcn,pcr      ; (0.687, the fixes list) a picture
                stb     pn_try,pcr      ;   the disk does not have: passed
pch_lp          tst     pn_dir,pcr
                bne     pch_up
                deca
                bpl     pch_s
                lda     pn_pcn,pcr
                deca
                bra     pch_s
pch_up          inca
                cmpa    pn_pcn,pcr
                blo     pch_s
                clra
pch_s           pshs    a
                lbsr    pi_has
                puls    a
                bcc     pch_ok
                dec     pn_try,pcr
                bne     pch_lp
pch_ok          puls    x
                sta     ,x
                bra     pch_ap
pch_c           lda     2,x
                pshs    a
                lbsr    p_val
                puls    a
                sta     ,x
pch_ap          lda     pn_i,pcr
                jsr     [pn_apply,pcr]
                tst     pn_dr,pcr       ; (2026-12-30) a driver's page, and the
                beq     pch_a1          ;   panel says it is another now
                ldx     pd_fn,pcr       ;   (include/panels.inc)
                tst     ,-x
                beq     pch_a1
                clr     ,x
                lbsr    pd_ag
                lbra    p_draw
pch_a1          equ     *
                lda     pn_i,pcr        ; others shown for its values: all
                lbsr    p_dep           ;   again; else only its own
                lbcs    p_draw
                lda     pn_i,pcr
                lbra    h_redo
pch_n           inc     pn_j,pcr
                lbra    pch_l

; (2026-12-30; the owner: the screens as a "drop down selector") ST_DROP: X
; past its label (r11: where that ends): the closed list from there to the
; page's right. Its names, copied to entries of one size past the module
; (UI_DROP wants them so). X past the setting
DR_ESZ          equ     24
DR_MAX          equ     12
DR_ROWS         equ     6               ; (open: 74 rows, room for them below)
drop            ldd     <r11
                addd    #4+7
                andb    #$F8
                std     pn_dl+UL_X,pcr
                pshs    b
                ldb     #WX1-3
                subb    ,s+
                stb     pn_dl+UL_W,pcr
                lda     pn_y,pcr
                deca
                sta     pn_dl+UL_Y,pcr
                ldd     #DR_ROWS*256+12
                std     pn_dl+UL_ROWS,pcr ; (and UL_RH)
                lda     #DR_ESZ
                sta     pn_dl+UL_ESZ,pcr
                clr     pn_dl+UL_TOP,pcr
                clr     pn_dl+UL_FLG,pcr
                leay    mod_end+PD_DRP,pcr
                sty     pn_dl+UL_TAB,pcr
                lda     ,x+
                sta     pn_dl+UL_CNT,pcr
                sta     pn_cn,pcr
drp_n           ldb     #DR_ESZ-1       ; a name
drp_c           lda     ,x+
                beq     drp_z
                tstb
                beq     drp_c           ; (too long: cut)
                sta     ,y+
                decb
                bra     drp_c
drp_z           clr     ,y+             ;   and zeros
                decb
                bpl     drp_z
                dec     pn_cn,pcr
                bne     drp_n
                pshs    x
                lda     pn_i,pcr
                sta     pn_di,pcr
                lbsr    p_val
                sta     pn_dl+UL_SEL,pcr
                clr     pn_c,pcr
                lda     pn_dl+UL_X+1,pcr
                ldb     pn_dl+UL_W,pcr
                lbsr    p_note
                UID     pn_dl,UI_DROP
                puls    x,pc
; a press on the closed one, on an open one, a key: chosen, the value is set
; and put into effect as a radio button's. While it is open the page can draw
; itself again, for a list that finds no room to keep what it covers
dr_open         ldd     recoverVector
                std     pn_rv,pcr
                leax    p_draw,pcr
                stx     recoverVector
dr_hit          UID     pn_dl,UI_DHIT
dr_ans          pshs    a
                lda     pn_dl+UL_FLG,pcr
                bita    #UD_OPEN
                bne     dra_o
                ldx     pn_rv,pcr
                stx     recoverVector
dra_o           puls    a
                deca
                bne     dra_x
                lda     pn_di,pcr
                sta     pn_i,pcr
                lbsr    p_val
                stb     ,x
                lbra    pch_ap
dra_x           rts
pn_dl           zmb     UD_SIZE         ; its record
pn_di           fcb     0               ; its setting
pn_rv           fdb     0               ; recoverVector, while it is open

; pi_has: A = a picture's value -> carry clear if there is one (0, none,
; always), carry set if "prefix n" is not on the disk
pi_has          tsta
                beq     pih_y
                leax    pn_fn,pcr
                ldy     pn_ppf,pcr
pih_c           ldb     ,y+
                beq     pih_d
                stb     ,x+
                bra     pih_c
pih_d           adda    #'0
                sta     ,x+
                clr     ,x
                leax    pn_fn,pcr
                stx     <r6
                jsr     FindFile
                rts
pih_y           andcc   #$FE
                rts
pn_dir          fcb     0
pn_try          fcb     0

;----------------------------------------------------------------------
; Cancel: the old values back (each setting put into effect again); OK:
; the block saved in TIGER Prefs on drive A
;----------------------------------------------------------------------
p_cancel        tst     done,pcr
                bne     pcn_x
                ldx     pn_tab,pcr
                ldy     ,x
                ldb     3,x
                leau    pn_old,pcr
pcn_c           lda     ,u+
                sta     ,y+
                decb
                bne     pcn_c
                lbsr    p_all
pcn_x           lbra    p_leave

; every setting put into effect
p_all           ldx     pn_tab,pcr
                leax    4,x
pa_s            tst     ,x
                beq     pa_x
                lbsr    e_head
                lda     pn_i,pcr
                pshs    x
                jsr     [pn_apply,pcr]
                puls    x
                lbsr    e_body
                bra     pa_s
pa_x            rts

p_ok            tst     done,pcr        ; (said why it could not: leave)
                lbne    pcn_x
                ldx     pn_note,pcr     ; (0.623; 0.631 the panel's question:
                beq     ok_go           ;   apps/portask.inc) C set: the panel
                jsr     ,x              ;   stays open; U another block to
                pshs    cc              ;   save, Y a panel to run after
                cmpu    #0
                beq     okn_1
                stu     pn_x2,pcr
okn_1           sty     pn_next,pcr
                puls    cc
                bcc     ok_go
                rts
ok_go
                lda     #$FF            ; (0.618) OK: the panel's settings
                jsr     [pn_apply,pcr]  ;   that wait for it (the joystick's port)
                lda     curDrive
                sta     p_drv,pcr
                lda     sysDrv          ; the system drive's TIGER Prefs
                bsr     pk_save         ;   (0.546), and (0.614) the launch
                bcs     ok_no           ;   disk's, drive A, which start-up
                lda     sysDrv          ;   reads (a hard drive started from
                beq     ok_y            ;   a floppy: a failure there is not
                clra                    ;   said; the hard drive has them)
                bsr     pk_save
ok_y
                lda     sysDrv          ; (a floppy system: no registry,
                ldx     #driveType      ;   the I/O Library not read)
                ldb     a,x
                andb    #DRV_KIND
                beq     ok_y2
                IO      IO_RSYNC        ; (0.705) the registry too, if any
ok_y2           lbsr    ok_back
                ldx     pn_next,pcr     ; (0.631) a panel to run next: the
                beq     oky_x           ;   deskTop runs it (as Settings')
                ldu     #utilName
oky_c           lda     ,x+
                sta     ,u+
                bne     oky_c
                lda     #1
                sta     daReply
                jmp     RstrAppl
oky_x           lbra    p_leave
ok_no           lbsr    ok_back         ; kept until power-off: said so
                clra
                jsr     SetPattern
                lda     #BY-18
                ldb     #BY-8
                ldx     #WX0+2
                ldy     #WX1-2
                lbsr    rect
                ldy     #WX0+8
                leax    s_nos,pcr
                lda     #BY-10
                lbsr    text
                inc     done,pcr        ; the next OK leaves
                rts
; pk_save: TIGER Prefs on drive A (0-3) given the block; carry set if not
pk_save         bsr     pk_read
                bcs     pk_x
                leay    d_wt,pcr        ; its sector, for WriteFile
                lda     fileTrScTab
                beq     pk_no
                sta     ,y
                lda     fileTrScTab+1
                sta     1,y
                clr     2,y
                clr     3,y
                ldx     pn_tab,pcr      ; the block into its place
                ldy     ,x
                ldb     2,x
                leau    mod_end,pcr
                leau    b,u
                ldb     3,x
ok_c            lda     ,y+
                sta     ,u+
                decb
                bne     ok_c
                ldx     pn_x2,pcr       ; (0.630) and another block the Yes
                beq     ok_c3           ;   changed (the joystick's port)
                ldy     ,x
                ldb     2,x
                leau    mod_end,pcr
                leau    b,u
                ldb     3,x
ok_c2           lda     ,y+
                sta     ,u+
                decb
                bne     ok_c2
ok_c3           lbsr    th_off          ; (Thistle's value changed: its switch)
                leax    d_wt,pcr
                stx     <r6
                leax    mod_end,pcr
                stx     <r7
                jsr     WriteFile
                bcs     pk_x
pk_x            rts
; pk_read: drive A's TIGER Prefs at mod_end; carry set if not
pk_read         adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                bcs     pk_x
                leax    s_file,pcr
                stx     <r6
                jsr     FindFile
                bcs     pk_x
                ldd     #256
                std     <r2
                leax    mod_end,pcr
                stx     <r7
                jmp     ReadFile
pk_no           orcc    #1
                rts
ok_back         lda     p_drv,pcr       ; the deskTop's drive again
                adda    #8
                jmp     SetDevice

;----------------------------------------------------------------------
; helpers
;----------------------------------------------------------------------
; A = top, B = bottom, X = left, Y = right: Rectangle in the pattern set
rect            sta     <r2L
                stb     <r2H
                stx     <r3
                sty     <r4
                jmp     Rectangle

; A = y, X = left, Y = right: a black line
hline           sta     <r11L
                stx     <r3
                sty     <r4
                lda     #$FF
                jmp     HorizontalLine

; Y = x, X = string, A = baseline
text            sty     <r11
                sta     <r1H
                stx     <r0
                jmp     PutString

; X = a string -> D = its width in the current font
strw            ldd     #0
                pshs    d
sw_l            lda     ,x+
                beq     sw_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     sw_l
sw_x            puls    d,pc

s_cancel        fcn     "Cancel"
s_ok            fcn     "OK"
s_nos           fcn     "No TIGER Prefs on A: kept until off."
s_file          fcn     "TIGER Prefs"

pn_tab          fdb     0
pn_apply        fdb     0
pn_ttl          fdb     0               ; (0.541: the panel's title, lines)
pn_e1           fdb     0
pn_e2           fdb     0
pn_tn           fdb     0               ; (2026-12-28) the pages' names
pn_note         fdb     0               ; (0.623) the panel's note routine
pn_tb           fcb     0               ; (0.625) the pages shown as tabs
pn_y0           fcb     WY0+18          ;   and the settings' first row
pn_noted        fcb     0
pn_dr           fcb     0               ; (2026-12-30) 1: a driver's page
pn_x2           fdb     0               ; (0.630) another block to save, or 0
pn_go           fcb     $FF             ; the category asked for ($FF: none)
pn_next         fdb     0               ; (0.631) a panel to run after OK, or 0
pn_w            fdb     0
pn_y            fcb     0
pn_pg           fcb     0               ; the page shown
pn_cp           fcb     0               ; (laying out: this page)
pn_cr           fcb     0               ; (2026-12-19) a choice's rows in two
pn_cy           fcb     0               ;   columns (0: one), its top, the
pn_rx           fcb     RX              ;   column's x
pn_np           fcb     1               ; pages
pn_k            fcb     0
pn_i            fcb     0
pn_c            fcb     0
pn_cn           fcb     0
pn_j            fcb     0
pn_nh           fcb     0
pn_hit          zmb     6*PN_HITS
pn_t            fcb     0
pn_kw           fcb     0               ; waiting for a key (KEYS)
pn_ki           fcb     0
pn_kc           fcb     0
pn_tx           fcb     0
pn_ppf          fdb     0               ; (0.653) the picture setting: its file
pn_pnm          fdb     0               ;   prefix, its names, their count, its
pn_pcn          fcb     0               ;   top, the file's name, the sector,
pn_py           fcb     0               ;   the picture read
pn_lsn          fdb     0
pn_fn           zmb     20
pn_pic          zmb     389
pn_kn           zmb     4
pn_old          zmb     16
pn_pat          zmb     8
done            fcb     0
p_mx            fdb     0
p_my            fcb     0
p_drv           fcb     0
d_wt            zmb     4

ui_rec          zmb     UR_SIZE         ; the UI Library's record (include/uilib.inc)
