; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; setframe.inc (2026-12-26): Settings' window, the Look Book's (revision 4,
; art/settings_v4.py): under the menu bar to the screen's foot, the
; categories with their icons at the left, a page at the right, its buttons
; along the foot. Shared by every program that is one of its pages, so
; Settings looks like one window: Settings itself (the pages of those that
; still have a box of their own), the Panels module (Display, Keyboard,
; Joystick, Sound, Printer, Multi-Pak) and System Info. Another category
; chosen: this accessory ends and the deskTop runs that one's (sf_goto).
;
; The includer has ui_rec, uilib.inc, module.inc and memmap.inc, and in its
; header, before its start: SF_TW (the window kept while it is open).
;
;   sf_draw   A = a category: the window, the list, that one chosen, the
;             foot's line; the page blank
;   sf_who    A = the category whose program this is (its module's name)
;   sf_head   X = the page's name: bold, with a line under it
;   sf_page   the page blank
;   sf_foot   B = 0 Close; 1 Cancel and OK
;   sf_fhit   a press: A = 0 not on them, 1 Cancel, 2 OK or Close
;   sf_hit    a press: A = the category under it, $FF none
;   sf_pick   A = a category: the one chosen in the list from now
;   sf_step   A = 1 or -1: the category after or before (Z clear), Z: none
;   sf_ent    A = a category: X = its entry (SF_TYPE, then its file's name,
;             then the name shown)
;   sf_goto   A = a category: its program next. Returns only if its file is
;             not on the system drive (carry set)
;   sf_btn    r2, r3, r4 = a button, X = its label, B: 0, 1 solid (the
;             default, a tab in front), 2 not to be had (dotted)
;   sf_tabs, sf_thit  a page's tabs
;----------------------------------------------------------------------
SF_T            equ     13              ; the window
SF_B            equ     190
SF_L            equ     0
SF_R            equ     254
SF_LX           equ     70              ; the line right of the list
SF_LT           equ     25              ; its first row's top, a row
SF_LH           equ     12
SF_FY           equ     173             ; the foot's line
SF_BT           equ     SF_FY+3         ;   its buttons
SF_BB           equ     SF_BT+11
SF_CX           equ     156             ;   Cancel's x, OK's, their width - 1
SF_OX           equ     204
SF_BW           equ     44
SF_PX           equ     75              ; the page: its text's left, its right
SF_PR           equ     250
SF_PT           equ     46              ;   under its name's line
SF_N            equ     12              ; categories
SF_MPK          equ     9               ; (Multi-Pak's, System Info's place)
SF_INFO         equ     10              ; (Thistle's after it: 11)
SF_TYPE         equ     0               ; an entry: 0 a box of its own,
SF_FILE         equ     1               ;   1 a page in this window

SF_TW           macro
                fcc     "TW"
                fcb     191,SF_T
                fdb     0,255
                endm

sf_draw         sta     sf_c,pcr
                lda     #SF_T
                sta     <r2L
                lda     #SF_B
                sta     <r2H
                ldd     #SF_L
                std     <r3
                ldd     #SF_R
                std     <r4
                leax    sf_ttl,pcr
                UI      UI_WIN
                clr     sf_mp,pcr       ; a Multi-Pak (its register reads
                lda     $FF7F           ;   back)?
                bita    #$CC
                bne     sfd_1
                inc     sf_mp,pcr
sfd_1           clr     sf_i,pcr        ; the list
sfd_l           lda     sf_i,pcr
                lbsr    sf_cat_y
                bmi     sfd_n           ; (not shown)
                sta     sf_y,pcr
                lda     sf_i,pcr
                ldb     #18
                mul
                leax    sf_pics,pcr
                leax    d,x
                leau    sf_bm,pcr       ; (its picture, as BitmapUp's)
                lda     #128+18
                sta     ,u+
                ldb     #18
sfd_c           lda     ,x+
                sta     ,u+
                decb
                bne     sfd_c
                leax    sf_bm,pcr
                stx     <r0
                clr     <r1L
                lda     sf_y,pcr
                adda    #2
                sta     <r1H
                ldd     #9*256+2        ; (r2H rows, r2L bytes)
                std     <r2
                jsr     BitmapUp
                lda     sf_i,pcr
                lbsr    sf_name
                stx     <r0
                ldd     #17
                std     <r11
                lda     sf_y,pcr
                adda    #9
                sta     <r1H
                jsr     PutString
sfd_n           inc     sf_i,pcr
                lda     sf_i,pcr
                cmpa    #SF_N
                blo     sfd_l
                lda     #SF_T+11        ; the line right of it
                sta     <r3L
                lda     #SF_FY-1
                sta     <r3H
                ldd     #SF_LX
                std     <r4
                lda     #$FF
                jsr     VerticalLine
                lda     #SF_FY          ; the foot's
                ldx     #SF_L+1
                ldy     #SF_R-1
                bsr     sf_line
                lbra    sf_inv
sf_line         sta     <r11L
                stx     <r3
                sty     <r4
                lda     #$FF
                jmp     HorizontalLine

; sf_cat_y: A = a category -> A = its row's top; negative: not shown (the
; Multi-Pak, without one)
sf_cat_y        tst     sf_mp,pcr
                bne     sfy_1
                cmpa    #SF_MPK
                blo     sfy_1
                beq     sfy_no
                deca
sfy_1           ldb     #SF_LH
                mul
                tfr     b,a
                adda    #SF_LT
                cmpa    #SF_FY          ; (below 128 or not: N is no use)
                bhs     sfy_no
                andcc   #$F7         ; (N clear)
                rts
sfy_no          lda     #$FF
                rts

sf_hit          ldd     <mouseXPos
                cmpd    #SF_LX
                bhs     sfh_no
                lda     <mouseYPos
                cmpa    #SF_FY
                bhs     sfh_no
                suba    #SF_LT
                blo     sfh_no
                clrb
sfh_l           suba    #SF_LH
                blo     sfh_1
                incb
                bra     sfh_l
sfh_1           tfr     b,a
                tst     sf_mp,pcr
                bne     sfh_2
                cmpa    #SF_MPK
                blo     sfh_2
                inca
sfh_2           cmpa    #SF_N
                blo     sfh_x
sfh_no          lda     #$FF
sfh_x           rts

sf_step         adda    sf_c,pcr
                cmpa    #SF_MPK         ; (past the Multi-Pak, without one)
                bne     sfs_1
                tst     sf_mp,pcr
                bne     sfs_1
                cmpa    sf_c,pcr
                bhi     sfs_u
                deca
                bra     sfs_1
sfs_u           inca
sfs_1           cmpa    #SF_N
                blo     sfs_y
                clrb                    ; (Z: none)
                rts
sfs_y           ldb     #1
                rts

sf_pick         pshs    a
                bsr     sf_inv
                puls    a
                sta     sf_c,pcr
; sf_inv: the chosen category's row reversed (again: back)
sf_inv          lda     sf_c,pcr
                bsr     sf_cat_y
                cmpa    #$FF
                beq     sfi_x
                sta     <r2L
                adda    #SF_LH-1
                sta     <r2H
                ldd     #SF_L+1
                std     <r3
                ldd     #SF_LX-1
                std     <r4
                jmp     InvertRectangle
sfi_x           rts

sf_ent          leax    sf_cat,pcr
                tsta
                beq     sfe_x
sfe_l           leax    1,x             ; past its type, its two names
                bsr     sfe_s
                bsr     sfe_s
                deca
                bne     sfe_l
sfe_x           rts
sfe_s           tst     ,x+
                bne     sfe_s
                rts
sf_name         bsr     sf_ent          ; X = the name shown
                leax    SF_FILE,x
                bra     sfe_s

; sf_who: the module running (at appBase): the category of its name
sf_who          clr     sf_i,pcr
sfw_l           lda     sf_i,pcr
                bsr     sf_ent
                leax    SF_FILE,x
                ldu     appBase
                ldd     4,u             ; (its name: fcs)
                leau    d,u
sfw_c           lda     ,u
                anda    #$7F
                cmpa    ,x+
                bne     sfw_n
                tst     ,u+
                bpl     sfw_c
                tst     ,x
                beq     sfw_y
sfw_n           inc     sf_i,pcr
                lda     sf_i,pcr
                cmpa    #SF_N
                blo     sfw_l
                clr     sf_i,pcr
sfw_y           lda     sf_i,pcr
                rts

sf_goto         sta     sf_i,pcr
                bsr     sf_ent
                tst     SF_TYPE,x       ; (one with a box of its own: its page
                bne     sfg_1           ;   in Settings)
                leax    sf_ttl-1,pcr
sfg_1           leax    SF_FILE,x
                pshs    x
                stx     <r6
                jsr     FindFile
                puls    x
                bcs     sfg_x
                ldu     #utilName
sfg_c           lda     ,x+
                sta     ,u+
                bne     sfg_c
                lda     sf_i,pcr
                sta     stLast
                lda     #1
                sta     daReply
                jmp     RstrAppl
sfg_x           rts

sf_page         clra
                jsr     SetPattern
                lda     #SF_T+11
                sta     <r2L
                lda     #SF_FY-1
                sta     <r2H
                ldd     #SF_LX+1
                std     <r3
                ldd     #SF_R-1
                std     <r4
                jmp     Rectangle

sf_head         lda     #SET_BOLD
                sta     <currentMode
                stx     <r0
                ldd     #SF_PX
                std     <r11
                lda     #36
                sta     <r1H
                jsr     PutString
                clr     <currentMode
                lda     #42
                ldx     #SF_PX
                ldy     #SF_PR
                lbra    sf_line

sf_foot         pshs    b
                clra
                jsr     SetPattern
                lda     #SF_BT-1
                sta     <r2L
                lda     #SF_BB+1
                sta     <r2H
                ldd     #SF_CX
                std     <r3
                ldd     #SF_R-3
                std     <r4
                jsr     Rectangle
                lda     #SF_BT
                sta     <r2L
                lda     #SF_BB
                sta     <r2H
                leax    sf_cls,pcr
                tst     ,s+
                beq     sff_1
                ldd     #SF_CX
                std     <r3
                ldd     #SF_CX+SF_BW
                std     <r4
                leax    sf_can,pcr
                clrb
                bsr     sf_btn
                leax    sf_okl,pcr
sff_1           ldd     #SF_OX
                std     <r3
                ldd     #SF_OX+SF_BW
                std     <r4
                ldb     #1              ; (the default: solid)
; a button drawn here, not by the UI Library: when memory is too short for
; the Display manager the theme's come out square
sf_btn          stx     sf_p,pcr        ; (r2-r4 kept)
                stb     sf_y,pcr
                ldd     <r2
                std     sf_r,pcr
                ldd     <r3
                std     sf_r+2,pcr
                ldd     <r4
                std     sf_r+4,pcr
                ldb     sf_y,pcr
                bitb    #2              ; not to be had: dotted
                beq     sfb_1
                clra
                jsr     SetPattern
                jsr     Rectangle
                lda     #$AA
                jsr     FrameRectangle
                bra     sfb_t
sfb_1           clra                    ; (its corners white, then its shape
                jsr     SetPattern      ;   black, and white inside it)
                jsr     Rectangle
                ldb     sf_y,pcr
                bitb    #1
                bne     sfb_t           ; (solid: the name first, then all of
                lda     #1              ;   it reversed)
                jsr     SetPattern
                ldx     #Rectangle
                lbsr    sf_shape
                ldd     sf_r,pcr
                deca
                incb
                std     sf_r,pcr
                ldd     sf_r+2,pcr
                addd    #1
                std     sf_r+2,pcr
                ldd     sf_r+4,pcr
                subd    #1
                std     sf_r+4,pcr
                clra
                jsr     SetPattern
                ldx     #Rectangle
                lbsr    sf_shape
                ldd     sf_r,pcr
                inca
                decb
                std     sf_r,pcr
                ldd     sf_r+2,pcr
                subd    #1
                std     sf_r+2,pcr
                ldd     sf_r+4,pcr
                addd    #1
                std     sf_r+4,pcr
sfb_t           ldx     sf_p,pcr        ; its name, centred
                lbsr    sf_tw
                pshs    d
                ldd     sf_r+2,pcr
                addd    sf_r+4,pcr
                addd    #1
                subd    ,s++
                lsra
                rorb
                std     <r11
                lda     sf_r,pcr
                suba    #3
                sta     <r1H
                ldx     sf_p,pcr
                stx     <r0
                jsr     PutString
                ldb     sf_y,pcr
                bitb    #1
                beq     sf_rback
                ldx     #InvertRectangle
                bsr     sf_shape
sf_rback        ldd     sf_r,pcr
                std     <r2
                ldd     sf_r+2,pcr
                std     <r3
                ldd     sf_r+4,pcr
                std     <r4
                rts
; sf_shape: the rectangle sf_r with round corners, by X (Rectangle or
; InvertRectangle), in bands from its top and its foot
sf_shape        stx     sf_f,pcr
                leau    sf_shp,pcr      ; (first row, last row, how far in)
sfo_l           lda     sf_r+1,pcr
                adda    ,u
                sta     <r2L
                lda     sf_r+1,pcr
                adda    1,u
                sta     <r2H
                tst     2,u             ; (the last: down to the same from
                bne     sfo_1           ;   the foot)
                lda     sf_r,pcr
                suba    ,u
                sta     <r2H
sfo_1           bsr     sfo_x
                tst     2,u
                beq     sfo_e
                lda     sf_r,pcr
                suba    ,u
                sta     <r2H
                lda     sf_r,pcr
                suba    1,u
                sta     <r2L
                bsr     sfo_x
                leau    3,u
                bra     sfo_l
sfo_x           clra
                ldb     2,u
                pshs    d
                addd    sf_r+2,pcr
                std     <r3
                ldd     sf_r+4,pcr
                subd    ,s++
                std     <r4
                pshs    u
                jsr     [sf_f,pcr]
                puls    u
sfo_e           rts
sf_shp          fcb     0,0,3,1,2,1,3,3,0

; sf_tw: X = a string -> D = its width
sf_tw           ldd     #0
                pshs    d
sfw_w           lda     ,x+
                beq     sfw_e
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     sfw_w
sfw_e           puls    d,pc

; sf_tabs: X = the tabs' names (0-ended, one after another), B = how many,
; A = the one in front: round buttons under the page's name, where each is
; kept for sf_thit
SF_TT           equ     46
SF_TB           equ     SF_TT+11
SF_TMAX         equ     6
sf_tabs         sta     sf_tf,pcr
                stb     sf_tn,pcr
                stx     sf_tp,pcr
                clr     sf_i,pcr
                lda     #SF_PX
                sta     sf_tx,pcr
sfn_l           lda     sf_ty,pcr
                sta     <r2L
                adda    #SF_TB-SF_TT
                sta     <r2H
                clra
                ldb     sf_tx,pcr
                std     <r3
                ldx     sf_tp,pcr
                bsr     sf_tw
                addb    #10
                addb    sf_tx,pcr
                std     <r4
                leax    sf_tr,pcr
                lda     sf_i,pcr
                stb     a,x
                addb    #3
                stb     sf_tx,pcr
                clrb
                cmpa    sf_tf,pcr
                bne     sfn_1
                incb
sfn_1           ldx     sf_tp,pcr
                lbsr    sf_btn
                ldx     sf_tp,pcr
sfn_s           tst     ,x+
                bne     sfn_s
                stx     sf_tp,pcr
                inc     sf_i,pcr
                lda     sf_i,pcr
                cmpa    sf_tn,pcr
                blo     sfn_l
                rts
; sf_thit: a press: A = the tab under it, $FF none
sf_thit         lda     <mouseYPos
                suba    sf_ty,pcr
                blo     sfm_no
                cmpa    #SF_TB-SF_TT
                bhi     sfm_no
                ldd     <mouseXPos
                cmpd    #SF_PX
                blo     sfm_no
                leax    sf_tr,pcr
                clra
sfm_l           cmpb    a,x
                bls     sfm_x
                inca
                cmpa    sf_tn,pcr
                blo     sfm_l
sfm_no          lda     #$FF
sfm_x           rts

sf_fhit         lda     <mouseYPos
                cmpa    #SF_BT
                blo     sft_no
                cmpa    #SF_BB
                bhi     sft_no
                ldd     <mouseXPos
                cmpd    #SF_OX+SF_BW
                bhi     sft_no
                cmpd    #SF_OX
                bhs     sft_2
                cmpd    #SF_CX+SF_BW
                bhi     sft_no
                cmpd    #SF_CX
                blo     sft_no
                lda     #1
                rts
sft_2           lda     #2
                rts
sft_no          clra
                rts

sf_cat          fcb     1
                fcn     "Display"
                fcn     "Display"
                fcb     1
                fcn     "Keyboard Mouse"
                fcn     "Keyboard"
                fcb     1
                fcn     "Joystick"
                fcn     "Joystick"
                fcb     1
                fcn     "Sound"
                fcn     "Sound"
                fcb     1
                fcn     "Printer"
                fcn     "Printer"
                fcb     0
                fcn     "Clock"
                fcn     "Clock"
                fcb     0
                fcn     "Drives"
                fcn     "Drives"
                fcb     0
                fcn     "Swap Files"
                fcn     "Memory"
                fcb     0
                fcn     "User Manager"
                fcn     "Users"
                fcb     1
                fcn     "Multi-Pak"
                fcn     "Multi-Pak"
                fcb     1
                fcn     "System Info"
                fcn     "System Info"
                fcb     1
                fcn     "Thistle"
                fcn     "Thistle"
                fcb     1
sf_ttl          fcn     "Settings"
sf_cls          fcn     "Close"
sf_can          fcn     "Cancel"
sf_okl          fcn     "OK"
sf_c            fcb     0               ; the category chosen
sf_mp           fcb     0               ; a Multi-Pak is there
sf_i            fcb     0
sf_y            fcb     0
sf_r            zmb     6
sf_p            fdb     0
sf_f            fdb     0
sf_ty           fcb     SF_TT           ; the tabs' top row (a driver's page: lower)
sf_tf           fcb     0
sf_tn           fcb     0
sf_tp           fdb     0
sf_tx           fcb     0
sf_tr           zmb     SF_TMAX
sf_bm           zmb     19
                include "setpics.inc"
