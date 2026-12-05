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
; Menus are drawn in the system font; what an opening submenu covers is
; kept in the save-under area (0.525) and put back when it closes; open
; submenus are protected (ov_set).
; Item limits come from the text widths, as in GEOS: horizontal items
; are text + 4 pixels before and 3 after; vertical items are one text
; line + 3 rows tall.
;
; Closing a submenu does not redraw its parent: the submenu's area is
; recovered, the parent's limits are measured again without drawing
; (mn_meas) and only its highlighted item is inverted back. A full redraw
; of the menu bar on every close was visible on a real CoCo (the user,
; 2026-10-31). If the submenu overlapped its parent, the parent is
; redrawn as before.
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
                clr     mn_meas
                clr     mn_kbd
                ldx     <r0
                stx     menuStack
                bsr     mn_draw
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
                bsr     mn_desc
                lda     <dispBufferOn   ; front only, plain system font
                pshs    a
                lda     #$80
                sta     <dispBufferOn
                tst     mn_meas
                bne     mnd_font
                bsr     mn_box          ; TIGER's UI (0.525): a submenu is a
                tst     menuNumber      ;   rounded box with its shadow; the
                beq     mnd_bar         ;   bar white with a line under it
                lda     #1
                jsr     RoundBox
                bra     mnd_font
mnd_bar         ldd     <curPattern
                pshs    d
                clra
                jsr     SetPattern
                jsr     Rectangle
                lda     <r2H
                sta     <r11L
                lda     #$FF
                jsr     HorizontalLine
                puls    d
                std     <curPattern
mnd_font        jsr     UseSystemFont
                clr     <currentMode
                ldx     mn_cur          ; items
                leax    OFF_ITEMS,x
                stx     mn_item
                clr     mn_i
                tst     menuOptNumber
                bmi     mnd_vert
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
                ldd     ,x              ; item text (offset from the app base)
                lbsr    t_rel
                tfr     d,x
                stx     <r0
                bsr     mn_text
                ldd     <r11
                addd    #3
                std     mn_x
                lbsr    mn_next
                bne     mnh_loop        ; (no lines between titles: 0.525)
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
                ldd     ,x              ; item text (offset from the app base)
                lbsr    t_rel
                tfr     d,x
                stx     <r0
                bsr     mn_text
                lda     mn_y
                adda    <curHeight
                adda    #3
                sta     mn_y
                lbsr    mn_next
                bne     mnv_loop        ; (no lines between items: 0.525)
mnv_end         lbsr    mn_limit_y
mnd_done        puls    a
                sta     <dispBufferOn
                tst     menuNumber      ; protect an open submenu
                beq     mnd_x
                lbsr    mn_box
                lbsr    ov_set
mnd_x           rts

; draw the item text at r0, or with mn_meas only advance r11 by its width
mn_text         tst     mn_meas
                beq     mt_draw
                ldx     <r0
mt_loop         lda     ,x+
                beq     mt_x
                cmpa    #$20            ; style codes take no room
                blo     mt_loop
                pshs    x
                jsr     GetCharWidth
                tfr     a,b
                clra
                addd    <r11
                std     <r11
                puls    x
                bra     mt_loop
mt_x            rts

; draw an item; a TAB ($09) in it puts the rest against the menu's right
; edge (a shortcut, "open<TAB><CLEAR>Z": the user, 2026-11-01); a CLEAR
; symbol after it starts MN_KSLOT from the edge, so the symbols line up
MN_KSLOT        equ     14              ; the symbol (8) and the widest letter (6)
mt_draw         ldx     <r0
mtd_lp          lda     ,x+
                beq     mt_x
                cmpa    #9
                beq     mtd_tab
                pshs    x
                jsr     PutChar
                puls    x
                bra     mtd_lp
mtd_tab         lda     ,x              ; the CLEAR symbol: in a column, the
                cmpa    #$80            ;   letters after it (as Apple II
                bne     mtd_t2          ;   GEOS lines up its open-apple)
                ldd     menuRight
                subd    #4+MN_KSLOT
                std     <r11
                bra     mtd_lp
mtd_t2          pshs    x               ; the rest's width
                ldd     #0
                pshs    d
mtd_w           lda     ,x+
                beq     mtd_wx
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     mtd_w
mtd_wx          ldd     menuRight
                subd    #4
                subd    ,s++
                std     <r11
                puls    x
                bra     mtd_lp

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
; RecoverMenu: take the current menu off the screen (its shadow too): a
; submenu from its save-under entry; the bar (it has none) through
; RecoverRectangle (the program's recoverVector)
k_RecoverMenu   lbsr    ov_clear
                lbsr    mn_box
                bsr     mn_shbox
                tst     menuNumber
                lbne    sv_pop
                jmp     RecoverRectangle
; a submenu: r2H/r4 out to its shadow (on the screen; RoundBox's 1 pixel)
mn_shbox        tst     menuNumber
                beq     msb_x
                lda     <r2H
                cmpa    #SCR_HEIGHT-1
                bhs     msb_1
                inca
msb_1           sta     <r2H
                ldd     <r4
                cmpd    #SCR_WIDTH-1
                bhs     msb_2
                addd    #1
msb_2           std     <r4
msb_x           rts

; DoPreviousMenu: close the current submenu, redraw its parent
k_DoPreviousMenu
                tst     menuNumber
                beq     dpm_x
                lbsr    mn_box          ; the submenu's box, kept for the
                ldd     <r2             ;   overlap test (A r2H, B r2L, r3, r4)
                ldx     <r3
                ldy     <r4
                pshs    d,x,y
                bsr     k_RecoverMenu
                dec     menuNumber
                lda     #1              ; parent: limits only
                sta     mn_meas
                lbsr    mn_draw
                clr     mn_meas
                ; overlap if child.top < bottom, child.bottom >= top,
                ; child.left <= right and child.right >= left (a submenu
                ; hanging from the bar shares the bar's bottom row: that
                ; row is drawn again below)
                lda     1,s             ; child top (r2L)
                cmpa    menuBottom
                bhs     dpm_apart
                lda     ,s              ; child bottom (r2H)
                cmpa    menuTop
                blo     dpm_apart
                ldd     2,s             ; child left
                cmpd    menuRight
                bhi     dpm_apart
                ldd     4,s             ; child right
                cmpd    menuLeft
                blo     dpm_apart
                leas    6,s
                lbra    mn_draw         ; overlapped: redraw the parent
dpm_apart       ldb     menuNumber      ; un-highlight the parent's item
                ldx     #menuOptionTab
                lda     b,x
                sta     mn_i
                lbsr    mn_invert
                lda     1,s             ; shared row: the recover took the
                cmpa    menuBottom      ;   parent's bottom line away there
                bne     dpm_done
                sta     <r11L
                ldd     2,s
                std     <r3
                ldd     4,s
                std     <r4
                lda     ov_on           ; front screen, inside the parent's
                pshs    a               ;   own protected box
                clr     ov_on
                lda     #$FF
                jsr     HorizontalLine
                puls    a
                sta     ov_on
dpm_done        leas    6,s
dpm_x           rts

; GotoFirstMenu: close every submenu
k_GotoFirstMenu tst     menuNumber
                beq     gfm_x
                lbsr    k_DoPreviousMenu
                bra     k_GotoFirstMenu
gfm_x           rts

; ReDoMenu: redraw the current menu
k_ReDoMenu      lbra    mn_draw

; RecoverAllMenus: close every submenu, then take the top menu away too
k_RecoverAllMenus
                bsr     k_GotoFirstMenu
                lbsr    k_RecoverMenu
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
                beq     mc_no
                bsr     k_GotoFirstMenu
                lbsr    mn_box          ; on another item of the top menu?
                jsr     IsMseInRegion   ;   then this same click opens it
                tsta                    ;   (one click switches menus; it
                bne     mc_in           ;   took two before, the user)
                orcc    #CC_C           ; elsewhere: the click only closed
                rts                     ;   the menus
mc_no           andcc   #~CC_C
                rts
mc_in           bsr     mn_find
                bcc     mc_hit
                orcc    #CC_C           ; on a separator past the end
                rts

; mn_find: which item of the current menu is the pointer on? mn_i = item,
; carry clear; carry set when none (a separator past the end)
mn_find         clr     mn_i
                ldx     #menuLimitTab
mc_find         ldd     2,x             ; next limit
                tst     menuOptNumber
                bmi     mc_v
                cmpd    <mouseXPos
                bhi     mc_found
                bra     mc_more
mc_v            cmpb    <mouseYPos
                bhi     mc_found
mc_more         leax    2,x
                inc     mn_i
                lda     menuOptNumber
                anda    #$1F
                cmpa    mn_i
                bhi     mc_find
                orcc    #CC_C
                rts
mc_found        andcc   #~CC_C
                rts
mc_hit          bsr     mn_invert       ; highlight the item
                tst     menuNumber      ; a bar item: keep its x range for
                bne     mc_nobar        ;   mn_fault's menu switching
                ldd     <r3
                std     mn_hl_l
                ldd     <r4
                std     mn_hl_r
mc_nobar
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
                ldd     3,x             ; target (offset from the app base)
                lbsr    t_rel
                pshs    d
                lda     2,x             ; type
                puls    x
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
                lbsr    mn_desc         ; what it will cover: kept
                lbsr    mn_box
                lbsr    mn_shbox
                clra
                lbsr    sv_push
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
                ldd     menuLeft        ; (inside the rounded corners: 0.525)
                addd    #3
                std     <r3
                ldd     menuRight
                subd    #3
                std     <r4
mi_go           lda     ov_on           ; inside its own protected box
                pshs    a
                clr     ov_on
                jsr     InvertRectangle
                puls    a
                sta     ov_on
                rts

; mn_fault: called every MainLoop pass. A submenu closes when the pointer
; is neither in it nor in its parent (GEOS's mouse fault). Decided with
; interrupts off: the pointer moves in the frame interrupt, and a move
; between two of the checks closed a menu the pointer had just entered
; (0.525, seen in the simulator).
mn_fault        pshs    cc
                orcc    #CC_I
                bsr     mf_dec
                puls    cc
                deca
                lbeq    k_DoPreviousMenu ; 1: it closes
                deca
                bne     mf_x            ; 2: another title on the bar
mf_sw           lbsr    k_DoPreviousMenu ; back to the bar (limits measured)
                lbsr    mn_find
                bcs     mf_x
                ldb     mn_i            ; open it only if it has a submenu:
                lda     #M_ITEM         ;   hovering never runs an action
                mul
                ldx     mn_cur
                leax    OFF_ITEMS,x
                leax    d,x
                lda     2,x
                bmi     mf_open
                bita    #DYN_SUB_MENU
                beq     mf_x
mf_open         lbra    mc_hit
mf_x            rts

; -> A = 0 nothing, 1 close the submenu, 2 the pointer is on another title
mf_dec          tst     mn_kbd          ; (the keyboard has the menus)
                bne     mfd_0
                lda     <mouseOn
                bita    #SET_MENUON
                beq     mfd_0
                tst     menuNumber
                beq     mfd_0
                lbsr    mn_box
                jsr     IsMseInRegion
                tsta
                bne     mfd_0
                lda     menuNumber      ; a submenu of a horizontal bar,
                cmpa    #1              ;   pointer on the bar but off the
                bne     mf_par          ;   open item: switch to the item
                ldx     menuStack       ;   under the pointer, as modern
                lda     6,x             ;   menus do (the user, 2026-11-01)
                bmi     mf_par          ; (vertical top menu: not here)
                bsr     mf_rect
                jsr     IsMseInRegion
                tsta
                beq     mf_par
                ldd     <mouseXPos
                cmpd    mn_hl_l
                blo     mfd_2
                cmpd    mn_hl_r
                bls     mfd_0           ; still on the open item
mfd_2           lda     #2
                rts
mf_par          ldb     menuNumber      ; the parent's box
                decb
                lslb
                ldx     #menuStack
                ldx     b,x
                bsr     mf_rect
                jsr     IsMseInRegion
                tsta
                bne     mfd_0
                lda     #1
                rts
mfd_0           clra
                rts
; X = a menu structure -> r2L/r2H, r3/r4: its box
mf_rect         lda     ,x
                sta     <r2L
                lda     1,x
                sta     <r2H
                ldd     2,x
                std     <r3
                ldd     4,x
                std     <r4
                rts

;----------------------------------------------------------------------
; The menus from the keyboard (the user, 2026-11-02): CLEAR+0 (KEY_F10)
; takes the menu bar, the arrows move (LEFT/RIGHT along a bar, UP/DOWN in
; a pull-down, LEFT/RIGHT from a pull-down to its neighbour on the bar),
; ENTER (or DOWN on the bar) opens or chooses, CLEAR+BREAK (or ESC) leaves.
; While it is on every key comes here. The item the keyboard is on is
; menuOptionTab[menuNumber], shown inverted, as a clicked one is.
; mn_key: A = the key; carry set if it was taken (MainLoop)
;----------------------------------------------------------------------
mn_kbd          fcb     0

mn_key          tst     mn_kbd
                bne     mk_on
                cmpa    #KEY_F10
                bne     mk_no
                ldb     <mouseOn
                bitb    #SET_MENUON
                beq     mk_no
                lbsr    k_GotoFirstMenu
                clr     menuOptionTab
                lbsr    mk_inv
                inc     mn_kbd
mk_yes          orcc    #CC_C
                rts
mk_no           andcc   #~CC_C
                rts
mk_on           cmpa    #$80+KEY_STOP   ; CLEAR+BREAK or ESC: leave
                lbeq    mk_quit
                cmpa    #KEY_ESC
                lbeq    mk_quit
                cmpa    #CR
                beq     mk_enter
                ldb     menuOptNumber
                bmi     mk_vert
                cmpa    #KEY_RIGHT      ; a bar
                beq     mk_next
                cmpa    #KEY_LEFT
                beq     mk_prev
                cmpa    #KEY_DOWN
                beq     mk_enter
                bra     mk_yes
mk_vert         cmpa    #KEY_DOWN       ; a pull-down
                beq     mk_next
                cmpa    #KEY_UP
                beq     mk_prev
                cmpa    #KEY_RIGHT
                beq     mk_side
                cmpa    #KEY_LEFT
                bne     mk_yes
                ldb     #$FF            ; LEFT
                bra     mk_sd
mk_side         lbsr    mk_type         ; RIGHT on a submenu item: open it
                tsta
                bmi     mk_enter
                bita    #DYN_SUB_MENU
                bne     mk_enter
                ldb     #1
mk_sd           tst     menuNumber      ; to the bar's neighbour, if the
                beq     mk_yes          ;   parent is a bar; else back one
                pshs    b
                lbsr    k_DoPreviousMenu
                puls    b
                tst     menuOptNumber
                bmi     mk_back
                tst     menuNumber
                bne     mk_back
                bsr     mk_step         ; the neighbour, unhighlighted
                lbsr    mk_type
                tsta
                bmi     mk_open
                bita    #DYN_SUB_MENU
                bne     mk_open
                bsr     mk_inv          ; an action: only show it
                bra     mk_yes
mk_back         bsr     mk_inv          ; back one level: its item again
                bra     mk_yes
mk_next         ldb     #1
                bra     mk_mv
mk_prev         ldb     #$FF
mk_mv           pshs    b
                bsr     mk_inv          ; off the old one
                puls    b
                bsr     mk_step
                bsr     mk_inv
                lbra    mk_yes
mk_enter        bsr     mk_inv          ; mc_hit inverts it again
mk_open         lda     menuNumber
                pshs    a
                ldb     menuNumber
                ldx     #menuOptionTab
                lda     b,x
                sta     mn_i
                clr     mn_kbd          ; (an action may never come back: an
                lbsr    mc_hit          ;   application started from the menu
                puls    a               ;   kept the keys going to the menus)
                cmpa    menuNumber
                bhs     mk_done         ; an action ran: the keyboard is done
                inc     mn_kbd
                ldb     menuNumber      ; a submenu: its first item
                ldx     #menuOptionTab
                clr     b,x
                bsr     mk_inv
                lbra    mk_yes
mk_quit         tst     menuNumber
                bne     mk_q1
                bsr     mk_inv          ; the bar's item off
mk_q1           lbsr    k_GotoFirstMenu
mk_done         clr     mn_kbd
                lbra    mk_yes

; invert the keyboard's item of the current menu
mk_inv          ldb     menuNumber
                ldx     #menuOptionTab
                lda     b,x
                sta     mn_i
                lbra    mn_invert
; move the keyboard's item by B (1 or -1), wrapping
mk_step         pshs    b
                ldb     menuNumber
                ldx     #menuOptionTab
                abx
                lda     menuOptNumber
                anda    #$1F
                pshs    a
                lda     ,x
                adda    1,s
                bpl     mks_1
                lda     ,s
                deca
mks_1           cmpa    ,s
                blo     mks_2
                clra
mks_2           sta     ,x
                leas    2,s
                rts
; A = the type of the keyboard's item of the current menu
mk_type         ldb     menuNumber
                ldx     #menuOptionTab
                ldb     b,x
                lda     #M_ITEM
                mul
                ldx     mn_cur
                leax    OFF_ITEMS,x
                leax    d,x
                lda     2,x
                rts
