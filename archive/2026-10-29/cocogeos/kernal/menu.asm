;----------------------------------------------------------------------
; menu.asm - GEOS menus (high part): DoMenu, ReDoMenu, RecoverMenu,
; RecoverAllMenus, DoPreviousMenu, GotoFirstMenu.
;
; Menu structure (6809 byte order):
;   fcb top,bottom  fdb left,right  fcb flags|count
;     flags: VERTICAL ($80), CONSTRAINED ($40, accepted), count 1-15
;   then per item: fdb text  fcb type  fdb target
;     type MENU_ACTION ($00): target = routine, called with A = item
;     type SUB_MENU ($80): target = submenu structure
;     type DYN_SUB_MENU ($40): target = routine returning r0 = submenu
;
; Menus are drawn on the front screen only, in the system font; open
; submenus are protected (ov_set) and recovered from the back screen.
; Item limits come from the text widths, as in GEOS: horizontal items
; are text + 4 pixels before and 3 after; vertical items are one text
; line + 3 rows tall.
;----------------------------------------------------------------------

MAX_M_NESTING   equ     4
M_ITEM          equ     5               ; bytes per item entry
OFF_ITEMS       equ     7               ; first item after the header

; X = menu structure -> menuTop/Bottom/Left/Right/OptNumber
mn_desc         lda     ,x
                sta     menuTop
                lda     1,x
                sta     menuBottom
                ldd     2,x
                std     menuLeft
                ldd     4,x
                std     menuRight
                lda     6,x
                sta     menuOptNumber
                rts

; the current menu's box -> r2L/r2H/r3/r4
mn_box          lda     menuTop
                sta     <r2L
                lda     menuBottom
                sta     <r2H
                ldd     menuLeft
                std     <r3
                ldd     menuRight
                std     <r4
                rts

; DoMenu: r0 = menu structure, A = item the pointer starts on (ignored)
k_DoMenu        clr     menuNumber
                ldx     <r0
                stx     menuStack
                lbsr    mn_draw
                lda     <mouseOn
                ora     #SET_MENUON
                sta     <mouseOn
                rts

; draw menu level menuNumber (structure in menuStack), compute its limits
mn_draw         lbsr    ov_clear        ; the menu may draw over itself
                ldb     menuNumber
                lslb
                ldx     #menuStack
                ldx     b,x
                stx     mn_cur
                lbsr    mn_desc
                lda     <dispBufferOn   ; front only, plain system font
                pshs    a
                lda     #$80
                sta     <dispBufferOn
                ldd     <curPattern
                pshs    d
                clra
                jsr     SetPattern
                bsr     mn_box
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                puls    d
                std     <curPattern
                jsr     UseSystemFont
                clr     <currentMode
                ldx     mn_cur          ; items
                leax    OFF_ITEMS,x
                stx     mn_item
                clr     mn_i
                tst     menuOptNumber
                lbmi    mnd_vert
; horizontal: x runs from left
                ldd     menuLeft
                std     mn_x
mnh_loop        lbsr    mn_limit_x      ; limit[i] = x
                ldd     mn_x
                addd    #4
                std     <r11
                lda     menuTop
                adda    #2
                adda    <baselineOffset
                sta     <r1H
                ldx     mn_item
                ldx     ,x
                stx     <r0
                jsr     PutString
                ldd     <r11
                addd    #3
                std     mn_x
                lbsr    mn_next
                beq     mnh_end
                ldd     mn_x            ; separator
                std     <r4
                lda     menuTop
                sta     <r3L
                lda     menuBottom
                sta     <r3H
                lda     #$FF
                jsr     VerticalLine
                bra     mnh_loop
mnh_end         lbsr    mn_limit_x      ; final limit
                bra     mnd_done
; vertical: y runs from top
mnd_vert        lda     menuTop
                sta     mn_y
mnv_loop        lbsr    mn_limit_y
                ldd     menuLeft
                addd    #4
                std     <r11
                lda     mn_y
                adda    #2
                adda    <baselineOffset
                sta     <r1H
                ldx     mn_item
                ldx     ,x
                stx     <r0
                jsr     PutString
                lda     mn_y
                adda    <curHeight
                adda    #3
                sta     mn_y
                lbsr    mn_next
                beq     mnv_end
                lda     mn_y            ; separator
                sta     <r11L
                ldd     menuLeft
                std     <r3
                ldd     menuRight
                std     <r4
                lda     #$FF
                jsr     HorizontalLine
                bra     mnv_loop
mnv_end         lbsr    mn_limit_y
mnd_done        puls    a
                sta     <dispBufferOn
                tst     menuNumber      ; protect an open submenu
                beq     mnd_x
                lbsr    mn_box
                lbsr    ov_set
mnd_x           rts

; store limit[mn_i] = mn_x (horizontal, words)
mn_limit_x      ldb     mn_i
                lslb
                ldx     #menuLimitTab
                abx
                ldd     mn_x
                std     ,x
                rts
; store limit[mn_i] = mn_y (vertical, as words too)
mn_limit_y      ldb     mn_i
                lslb
                ldx     #menuLimitTab
                abx
                clra
                ldb     mn_y
                std     ,x
                rts
; next item: Z set when all items are done
mn_next         ldx     mn_item
                leax    M_ITEM,x
                stx     mn_item
                inc     mn_i
                lda     menuOptNumber
                anda    #$1F
                cmpa    mn_i
                rts

;----------------------------------------------------------------------
; Closing menus
;----------------------------------------------------------------------
; RecoverMenu: take the current menu off the screen
k_RecoverMenu   lbsr    ov_clear
                lbsr    mn_box
                jsr     RecoverRectangle
                rts

; DoPreviousMenu: close the current submenu, redraw its parent
k_DoPreviousMenu
                tst     menuNumber
                beq     dpm_x
                bsr     k_RecoverMenu
                dec     menuNumber
                lbsr    mn_draw
dpm_x           rts

; GotoFirstMenu: close every submenu
k_GotoFirstMenu tst     menuNumber
                beq     gfm_x
                bsr     k_DoPreviousMenu
                bra     k_GotoFirstMenu
gfm_x           rts

; ReDoMenu: redraw the current menu
k_ReDoMenu      lbra    mn_draw

; RecoverAllMenus: close every submenu, then take the top menu away too
k_RecoverAllMenus
                bsr     k_GotoFirstMenu
                bsr     k_RecoverMenu
                lda     <mouseOn
                anda    #~SET_MENUON
                sta     <mouseOn
                rts

;----------------------------------------------------------------------
; Clicks and the pointer leaving a submenu (called from MainLoop)
;----------------------------------------------------------------------
; mn_click: button pressed with menus on. C set if the click was used.
mn_click        lbsr    mn_box
                jsr     IsMseInRegion
                tsta
                bne     mc_in
                tst     menuNumber      ; outside: close open submenus
                beq     mc_no           ;   (the click is not used further)
                bsr     k_GotoFirstMenu
                orcc    #CC_C
                rts
mc_no           andcc   #~CC_C
                rts
mc_in           clr     mn_i            ; which item?
                ldx     #menuLimitTab
mc_find         ldd     2,x             ; next limit
                tst     menuOptNumber
                bmi     mc_v
                cmpd    <mouseXPos
                bhi     mc_hit
                bra     mc_more
mc_v            cmpb    <mouseYPos
                bhi     mc_hit
mc_more         leax    2,x
                inc     mn_i
                lda     menuOptNumber
                anda    #$1F
                cmpa    mn_i
                bhi     mc_find
                orcc    #CC_C           ; on a separator past the end
                rts
mc_hit          lbsr    mn_invert       ; highlight the item
                ldb     menuNumber      ; remember it
                ldx     #menuOptionTab
                lda     mn_i
                sta     b,x
                ldb     mn_i            ; its entry
                lda     #M_ITEM
                mul
                ldx     mn_cur
                leax    OFF_ITEMS,x
                leax    d,x
                lda     2,x             ; type
                ldx     3,x             ; target
                tsta
                bmi     mc_sub
                bita    #DYN_SUB_MENU
                bne     mc_dyn
                lda     mn_i            ; action: A = item
                jsr     ,x
                orcc    #CC_C
                rts
mc_dyn          lda     mn_i            ; dynamic: the routine returns r0
                jsr     ,x
                ldx     <r0
mc_sub          lda     menuNumber      ; open the submenu
                cmpa    #MAX_M_NESTING-1
                bhs     mc_done
                inca
                sta     menuNumber
                lsla
                ldy     #menuStack
                stx     a,y
                lbsr    mn_draw
mc_done         orcc    #CC_C
                rts

; invert item mn_i of the current menu
mn_invert       ldb     mn_i
                lslb
                ldx     #menuLimitTab
                abx
                tst     menuOptNumber
                bmi     mi_v
                ldd     ,x              ; horizontal: between two limits
                addd    #1
                std     <r3
                ldd     2,x
                subd    #1
                std     <r4
                lda     menuTop
                inca
                sta     <r2L
                lda     menuBottom
                deca
                sta     <r2H
                bra     mi_go
mi_v            lda     1,x             ; vertical
                inca
                sta     <r2L
                lda     3,x
                deca
                sta     <r2H
                ldd     menuLeft
                addd    #1
                std     <r3
                ldd     menuRight
                subd    #1
                std     <r4
mi_go           lda     ov_on           ; inside its own protected box
                pshs    a
                clr     ov_on
                lda     <dispBufferOn
                pshs    a
                lda     #$80
                sta     <dispBufferOn
                jsr     InvertRectangle
                puls    a
                sta     <dispBufferOn
                puls    a
                sta     ov_on
                rts

; mn_fault: called every MainLoop pass. A submenu closes when the pointer
; is neither in it nor in its parent (GEOS's mouse fault).
mn_fault        lda     <mouseOn
                bita    #SET_MENUON
                beq     mf_x
                tst     menuNumber
                beq     mf_x
                lbsr    mn_box
                jsr     IsMseInRegion
                tsta
                bne     mf_x
                ldb     menuNumber      ; the parent's box
                decb
                lslb
                ldx     #menuStack
                ldx     b,x
                lda     ,x
                sta     <r2L
                lda     1,x
                sta     <r2H
                ldd     2,x
                std     <r3
                ldd     4,x
                std     <r4
                jsr     IsMseInRegion
                tsta
                bne     mf_x
                lbsr    k_DoPreviousMenu
mf_x            rts
