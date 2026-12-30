; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; paneldrv.inc (2026-12-30) - a driver's page in Settings: who the driver is,
; and About (docs/driver-standard.md, 6; include/panels.inc). A part of
; the Panels module. What the driver says is asked once, when the page opens,
; and kept past the module: PD_INF, PD_STA.
;
;   y 45-66   its icon, its name, "In use" and its slot
;   y 70      the page's tabs, About the last
;   y 88      the settings
;----------------------------------------------------------------------
PD_WY           equ     46              ; who it is: its first row
PD_TX           equ     104             ;   its name's x
PD_TY           equ     70              ; the tabs' top
PD_Y0           equ     PD_TY+15        ; the settings' first row
PD_VX           equ     127             ; About: a value's x

; pd_ask: U = the panel's block: pn_dr, and the driver's answers. X, U kept
pd_ask          pshs    x,u
                clr     pn_dr,pcr
                ldd     -2,u
                cmpd    #'D*256+'R
                bne     pda_x
                ldd     -4,u
                leay    d,u
                sty     pd_fn,pcr
                bsr     pd_ag
pda_x           puls    x,u,pc
; pd_ag: asked, or (2026-12-30) asked again: another one now
pd_ag           leay    mod_end+PD_INF,pcr
                ldd     #DRX_INFO*256
                bsr     pd_get
                bcs     pdg_r
                lda     #1
                sta     pn_dr,pcr
                clr     mod_end+PD_STA,pcr ; (no answer: no lines)
                leay    mod_end+PD_STA,pcr
                ldd     #DRX_STATUS*256+PD_SMAX-2
                bsr     pd_get
                clr     mod_end+PD_STA+PD_SMAX-2,pcr ; (ended, whatever came)
                clr     mod_end+PD_STA+PD_SMAX-1,pcr
pdg_r           rts
; A = the call, B = the bytes kept (0: 256), Y = where
pd_get          pshs    b,y
                ldx     #diskBlkBuf
                jsr     [pd_fn,pcr]
                bcs     pdg_x
                ldb     ,s
                ldy     1,s
                ldx     #diskBlkBuf
pdg_l           lda     ,x+
                sta     ,y+
                decb
                bne     pdg_l
                andcc   #$FE
pdg_x           puls    b,y,pc
pd_fn           fdb     0

; X = a place in DRX_INFO's record (DRI_) -> X = the text or picture; Z set:
; there is none
pd_inf          leay    mod_end+PD_INF,pcr
                tfr     x,d
                ldd     d,y
                beq     pdi_x
                leax    d,y
                andcc   #$FB            ; (Z clear)
pdi_x           rts

; pd_who: the icon, the name and how it is
pd_who          tst     pn_dr,pcr
                beq     pdw_x
                ldx     #DRI_ICON
                bsr     pd_inf
                beq     pdw_n
                ldd     ,x++            ; its bytes a row, its rows
                sta     <r2L
                stb     <r2H
                mul
                cmpb    #72             ; (as BitmapUp's: 91 at most)
                bhi     pdw_n
                leay    pn_kbm,pcr
                stb     ,y
                lda     #128
                adda    ,y
                sta     ,y+
pdw_c           lda     ,x+
                sta     ,y+
                decb
                bne     pdw_c
                leay    pn_kbm,pcr
                sty     <r0
                lda     #SF_PX/8+1
                sta     <r1L
                lda     #PD_WY+1
                sta     <r1H
                jsr     BitmapUp
pdw_n           ldx     #DRI_NAME
                bsr     pd_inf
                beq     pdw_s
                lda     #SET_BOLD
                sta     <currentMode
                ldy     #PD_TX+4
                lda     #PD_WY+8
                lbsr    text
                clr     <currentMode
pdw_s           leax    s_inuse,pcr     ; (Display's is always the one in use)
                ldy     #PD_TX+4
                lda     #PD_WY+18
                lbsr    text
                leay    s_slot,pcr      ; its slot, if it has one
                bsr     pd_find
                beq     pdw_x
                lda     ,x
                cmpa    #'?             ; (not known: About says so)
                beq     pdw_x
                pshs    x
                leax    s_inslot,pcr
                lbsr    pd_more
                puls    x
                lbsr    pd_more
pdw_x           rts
pd_more         stx     <r0             ; X = a text, where the last one ended
                jmp     PutString

; pd_find: Y = a label -> X = its value in the status; Z set: no such line
pd_find         leax    mod_end+PD_STA,pcr
pdf_l           tst     ,x
                beq     pdf_x
                pshs    x,y
pdf_c           lda     ,x+
                cmpa    ,y+
                bne     pdf_n
                tsta
                bne     pdf_c
                leas    4,s             ; (X past the label: the value)
                lda     #1
pdf_x           rts
pdf_n           puls    x,y
                bsr     pd_past
                bsr     pd_past
                bra     pdf_l
pd_past         tst     ,x+
                bne     pd_past
                rts

; pd_tabs: X = the tabs' names; a driver's: its own, then About, whose page is
; drawn if it is shown
pd_tabs         ldx     pn_tn,pcr
                tst     pn_dr,pcr
                beq     pdt_x
                leay    mod_end+PD_NAM,pcr
                ldb     pn_np,pcr
                decb
                beq     pdt_a
pdt_l           lda     ,x+
                sta     ,y+
                bne     pdt_l
                decb
                bne     pdt_l
pdt_a           leax    s_about,pcr
pdt_c           lda     ,x+
                sta     ,y+
                bne     pdt_c
                lda     pn_pg,pcr
                inca
                cmpa    pn_np,pcr
                bne     pdt_r
                bsr     pd_about
pdt_r           equ     *
; pd_tn: -> X = the tabs' names, as they are shown
pd_tn           ldx     pn_tn,pcr
                tst     pn_dr,pcr
                beq     pdt_x
                leax    mod_end+PD_NAM,pcr
pdt_x           rts

; About: the status's lines, a rule, who made it and what it is
pd_about        lda     #PD_Y0+9
                sta     pn_y,pcr
                leax    mod_end+PD_STA,pcr
pdb_l           tst     ,x
                beq     pdb_m
                pshs    x
                ldy     #SF_PX
                lda     pn_y,pcr
                lbsr    text
                puls    x
                bsr     pd_past
                pshs    x
                ldy     #PD_VX+8
                lda     pn_y,pcr
                lbsr    text
                puls    x
                bsr     pd_past
                lda     pn_y,pcr
                adda    #11
                sta     pn_y,pcr
                cmpa    #BY-52          ; (what is past it is not shown)
                blo     pdb_l
pdb_m           lda     pn_y,pcr
                suba    #4
                ldx     #SF_PX
                ldy     #SF_PR
                lbsr    hline
                lda     pn_y,pcr
                adda    #9
                sta     pn_y,pcr
                ldx     #DRI_MAKER
                lbsr    pd_inf
                beq     pdb_t
                ldy     #SF_PX
                lda     pn_y,pcr
                lbsr    text
                lda     pn_y,pcr
                adda    #11
                sta     pn_y,pcr
pdb_t           ldx     #DRI_TEXT
                lbsr    pd_inf
                beq     pdb_x
                ldd     #SF_PX          ; the text, broken between words
                std     pd_wx,pcr
pdb_w           tst     ,x
                beq     pdb_x
                leay    pn_kbm,pcr      ; a word and the space after it
pdb_c           lda     ,x+
                beq     pdb_e
                sta     ,y+
                cmpa    #' '
                bne     pdb_c
                bra     pdb_o
pdb_e           leax    -1,x            ; (the end: seen again above)
pdb_o           clr     ,y
                pshs    x
                leax    pn_kbm,pcr
                lbsr    strw
                addd    pd_wx,pcr
                cmpd    #SF_PR+4        ; (its space may stick out)
                bls     pdb_p
                ldd     #SF_PX
                std     pd_wx,pcr
                lda     pn_y,pcr
                adda    #11
                sta     pn_y,pcr
                leax    pn_kbm,pcr
                lbsr    strw
                addd    pd_wx,pcr
pdb_p           ldy     pd_wx,pcr
                std     pd_wx,pcr
                lda     pn_y,pcr
                cmpa    #BY-6
                bhi     pdb_q
                leax    pn_kbm,pcr
                lbsr    text
pdb_q           puls    x
                bra     pdb_w
pdb_x           rts
pd_wx           fdb     0
pn_kbm          zmb     73              ; an icon for BitmapUp; a word
s_inuse         fcn     "In use"
s_inslot        fcn     ". Slot "
s_slot          fcn     "Slot"
s_about         fcn     "About"
