; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; taskfar.asm - the task bar's far part (2026-12-30): a piece of the Kernal's cap
; (docs/kernal-parts.md): a table of LBRAs, no variables of its own, and nobody
; keeps an address in it. X = the variables (include/taskbar.inc), in the Window
; Manager; the rest is on the stack. Position-independent.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "draw.inc"
                include "winlib.inc"
                include "taskbar.inc"

                org     0
                lbra    tf_draw
                lbra    tf_click
                andcc   #$FE            ; TF_HERE: it is there
                rts
                lbra    tf_desk
                lbra    tf_clock

; a press in the bar's rows
tf_click        ldd     <mouseXPos
                subd    #FIRST-1
                bpl     tc_w
                inc     V_MENU,x        ; the emblem: the start menu, in the next
                clr     V_DRAWN,x       ;   pass, when the main loop is free
                bra     tc_now
tc_w            tfr     x,u
                leas    -WS_LEN-2,s     ; (where in the row of buttons; a WS_)
                std     ,s
                clra                    ; which button? (none while a box must
                WM      WM_NEXT         ;   be answered)
                bcs     tc_x
                tsta
                beq     tc_all
                leax    2,s
                WM      WM_GET
                lda     WS_FLAGS,x
                bita    #WF_MODAL
                beq     tc_all
                lda     WS_STATE,x
                bita    #WSS_MIN
                beq     tc_x
tc_all          ldd     ,s
                leay    V_HND,u
tc_f            tst     ,y
                beq     tc_x
                subd    V_WIDE,u
                blt     tc_got
                leay    1,y
                bra     tc_f
tc_got          lda     ,y
                leax    2,s
                WM      WM_GET
                bcs     tc_x
                ldb     WS_STATE,x
                bitb    #WSS_MIN
                beq     tc_1
                ldx     #WSV_NORMAL
                bra     tc_set
tc_1            bitb    #WSS_FRONT
                beq     tc_2
                ldb     WS_FLAGS,x
                bitb    #WF_MIN
                beq     tc_x
                ldx     #WSV_MIN
                bra     tc_set
tc_2            ldx     #WSV_FRONT
tc_set          ldb     #WSET_STATE
                WM      WM_SET
                tfr     u,x
                leas    WS_LEN+2,s
tc_now          lda     <k_ticks+1      ; to be seen at once
                suba    #15
                sta     V_LAST,x
                rts
tc_x            leas    WS_LEN+2,s
                rts

; the start menu (apps/startmenu.asm), and what was chosen in it. A name must be
; in near memory, as another piece comes here while it is looked for
tf_menu         clr     V_MENU,x
                clr     V_DRAWN,x       ; (the bar anew afterwards)
                lda     curDrive
                sta     utilDrive       ; (what the utilities work on)
                pshs    a
                lda     sysDrv
                jsr     SetDevice
                jsr     GetCurDir
                pshs    d
                leas    -12,s
                leax    s_start,pcr
                leay    ,s
tm_c            lda     ,x+
                sta     ,y+
                bne     tm_c
                clr     daReply
tm_st           leax    ,s
tm_da           stx     <r6
                jsr     FindFile
                bcs     tm_err
                ldx     #dirEntryBuf
                stx     <r9
                jsr     LdDeskAcc       ; (back when it closes)
                bcs     tm_err
                ldb     daReply
                beq     tm_x
                cmpb    #2              ; an application: "Start Menu" asks
                beq     tm_st
                clr     daReply
                ldx     #utilName
                decb                    ; an accessory
                beq     tm_da
                cmpb    #3
                bne     tm_app
                jmp     EnterDeskTop
tm_app          stx     <r6
                jsr     FindFile
                bcs     tm_err
                ldx     #dirEntryBuf
                stx     <r9
                jsr     LdApplic        ; (back only if it failed)
tm_err          jsr     ErrorBox
tm_x            leas    12,s
                puls    d
                jsr     SetCurDir
                puls    a
                jmp     SetDevice
s_start         fcn     "Start Menu"

; what drawing needs, on the stack: U = its start, the GC_ record
F_WS            equ     GC_SIZE         ; a WS_ record
F_V             equ     F_WS+WS_LEN     ; (2) the variables
F_X             equ     F_V+2           ; (2) the button's left
F_R             equ     F_X+2           ; (2) its last dot
F_AT            equ     F_R+2           ; a point; from here on filled from tf_tab
F_LOGO          equ     F_AT+4
F_BOX           equ     F_LOGO+2
F_SEGS          equ     F_BOX+16
F_FULL          equ     F_SEGS+32
F_SIZE          equ     F_FULL+16

; the windows with a button into V_HND (0-ended), their number V_N; X kept
tf_list         pshs    x
                leas    -WS_LEN,s
                leau    V_HND,x
                leay    V_N,x
                clr     ,y
                lda     #1
tl_1            leax    ,s
                WM      WM_GET
                bcs     tl_n
                ldb     WS_FLAGS,x
                bitb    #WF_PANEL|WF_NOTASK
                bne     tl_n
                sta     ,u+
                inc     ,y
tl_n            inca
                cmpa    #16
                bls     tl_1
                clr     ,u
                leas    WS_LEN,s
                puls    x,pc

tf_draw         tst     V_MENU,x
                lbne    tf_menu
                bsr     tf_list
                leas    -F_SIZE,s
                leau    ,s
                stx     F_V,u
                leax    tf_tab,pcr
                leay    F_AT,u
                ldb     #F_SIZE-F_AT
td_1            lda     ,x+
                sta     ,y+
                decb
                bne     td_1
                DRAW    DR_INIT
                lda     #15
                sta     GC_BG,u
                ldb     scrHeight
                subb    #ROWS
                clra
                std     GC_Y,u
                ldd     scrWidth
                leax    F_BOX,u
                std     BX_W,x
                std     BX_SIZE+BX_W,x
                ldb     #1
                DRAW    DR_CLEAR
                leax    BX_SIZE,x       ; its line
                ldb     #1
                DRAW    DR_FILL
                leax    F_LOGO,u
                leay    F_AT,u
                clrb
                DRAW    DR_TEXT
                ldd     scrWidth        ; the clock
                subd    #CLKW-2
                std     F_AT,u
                leas    -10,s
                leax    ,s
                lbsr    tf_time
                leay    F_AT,u
                clrb
                DRAW    DR_TEXT
                leas    10,s
                ldd     #4              ; (the titles': where from here on)
                std     F_AT,u
                ldy     F_V,u
                tst     V_N,y
                beq     td_x
                ldd     scrWidth        ; how wide: as many as there are, or
                subd    #FIRST+2+CLKW        ;   the widest
                pshs    d
                ldb     V_N,y
                clra
                pshs    d
                ldx     #0
                ldd     2,s
td_2            leax    1,x             ; (a small number: subtracting does)
                subd    ,s
                bpl     td_2
                leas    4,s
                leax    -1,x
                cmpx    #WIDEST
                bls     td_3
                ldx     #WIDEST
td_3            stx     V_WIDE,y
                ldd     #FIRST
                std     F_X,u
                leay    V_HND,y
td_4            lda     ,y+
                beq     td_x
                pshs    y
                bsr     tf_one
                ldy     F_V,u
                ldd     F_X,u
                addd    V_WIDE,y
                std     F_X,u
                puls    y
                bra     td_4
td_x            leas    F_SIZE,s
                rts

; the button of window A at F_X
tf_one          leax    F_WS,u
                WM      WM_GET
                bcs     to_x
                clr     GC_FG,u
                lda     #15
                sta     GC_BG,u
                ldy     F_V,u
                ldd     V_WIDE,y        ; (two dots between them)
                subd    #3
                std     F_R,u           ; its last dot
                ldd     F_X,u
                std     GC_X,u
                lda     F_WS+WS_STATE,u
                bita    #WSS_FRONT
                beq     to_t
                leax    F_FULL,u
                ldd     F_R,u
                addd    #1
                std     BX_SIZE+BX_W,x
                subd    #2
                std     BX_W,x
                ldb     #2
                DRAW    DR_FILL
                lda     #15
                sta     GC_FG,u
                clr     GC_BG,u
to_t            ldd     GC_R,u          ; its title, as much as fits
                pshs    d
                ldd     F_X,u
                addd    F_R,u
                subd    #2
                std     GC_R,u
                leax    F_WS+WS_TITLE,u
                leay    F_AT,u
                clrb
                DRAW    DR_TEXT
                puls    d
                std     GC_R,u
                lda     F_WS+WS_STATE,u
                bita    #WSS_FRONT|WSS_MIN
                bne     to_x
                leax    F_SEGS,u        ; an outline without its corners,
                ldd     F_R,u           ;   after the text, which clears its rows
                std     24,x            ; the right side
                std     28,x
                subd    #1
                std     4,x             ; above, below
                std     20,x
                ldb     #4
                DRAW    DR_SEGS
to_x            rts

tf_tab          fdb     2,9             ; F_AT
                fcb     127,0           ; F_LOGO
                fdb     0,0,0,ROWS      ; F_BOX
                fdb     0,0,0,1
                fdb     1,2,0,2         ; F_SEGS: above, left, below, right
                fdb     0,3,0,10
                fdb     1,11,0,11
                fdb     0,3,0,10
                fdb     1,2,0,10        ; F_FULL
                fdb     0,3,0,8

;----------------------------------------------------------------------
; the bar on the deskTop (2026-12-30), whose windows are its own and not the
; Window Manager's: with the Kernal's calls, so that no library is loaded for it.
; The same looks, dot for dot
;----------------------------------------------------------------------
K_TOP           equ     0               ; on the stack: the bar's first row,
K_N             equ     1               ;   buttons still to draw,
K_X             equ     2               ;   (2) this one's left
K_END           equ     4               ;   (2) where its title must end,
K_T             equ     6               ;   (2) the title,
K_R             equ     8               ;   (2) the next window's record
tf_desk         ldb     ,x+
                pshs    x
                leas    -K_R,s
                stb     K_N,s
                clra                    ; white, and its line
                jsr     SetPattern
                lda     scrHeight
                deca
                sta     <r2H
                suba    #ROWS-1
                sta     <r2L
                sta     K_TOP,s
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jsr     Rectangle
                lda     K_TOP,s
                sta     <r11L
                lda     #$FF
                jsr     HorizontalLine
                ldd     #2              ; the emblem
                std     <r11
                lda     K_TOP,s
                adda    #9
                sta     <r1H
                clr     <currentMode
                lda     #127
                jsr     PutChar
                lbsr    tf_clock
                ldd     #FIRST
                std     K_X,s
tk_1            dec     K_N,s
                lbmi    tk_x
                ldy     K_R,s           ; its record
                lda     ,y+
                ldx     ,y++
                sty     K_R,s
                stx     K_T,s
                tsta
                beq     tk_text
                lda     #1              ; the front one: black, white letters
                jsr     SetPattern
                ldd     #$020B
                bsr     tk_rows
                ldd     #1
                lbsr    tk_cols
                jsr     Rectangle
                ldd     #$030A
                bsr     tk_rows
                ldd     #0
                bsr     tk_cols
                jsr     Rectangle
                lda     #SET_REVERSE
                sta     <currentMode
tk_text         ldd     K_X,s           ; its title, as much as fits
                addd    #4
                std     <r11
                addd    #BTN-6
                std     K_END,s
                lda     K_TOP,s
                adda    #9
                sta     <r1H
                ldy     K_T,s
tk_c            lda     ,y+
                beq     tk_n
                pshs    a,y
                jsr     GetCharWidth
                tfr     a,b
                clra
                addd    <r11
                cmpd    K_END+3,s
                puls    a,y
                bhi     tk_n
                pshs    y
                jsr     PutChar
                puls    y
                bra     tk_c
tk_n            clr     <currentMode
                ldy     K_R,s
                tst     -3,y            ; the front one?
                bne     tk_next
                ldd     #1              ; the other: an outline without corners, after
                                        ;   the letters (they clear what is behind)
                bsr     tk_cols
                lda     #2
                bsr     tk_line
                lda     #11
                bsr     tk_line
                ldd     K_X,s
                bsr     tk_side
                ldd     K_X,s
                addd    #BTN
                bsr     tk_side
tk_next         ldd     K_X,s
                addd    #WIDEST
                std     K_X,s
                lbra    tk_1
tk_x            leas    K_R+2,s
                andcc   #$FE
                rts
; (the stack is 2 lower in these: the return)
tk_rows         adda    K_TOP+2,s       ; A, B = rows of the bar -> r2L, r2H
                addb    K_TOP+2,s
                sta     <r2L
                stb     <r2H
                rts
tk_cols         pshs    d               ; D = dots in from both sides -> r3, r4
                addd    K_X+4,s
                std     <r3
                ldd     K_X+4,s
                addd    #BTN
                subd    ,s++
                std     <r4
                rts
tk_line         adda    K_TOP+2,s       ; A = a row: a line r3 to r4
                sta     <r11L
                lda     #$FF
                jmp     HorizontalLine
tk_side         std     <r4             ; D = x: a line down the button's side
                lda     K_TOP+2,s
                adda    #3
                sta     <r3L
                adda    #7
                sta     <r3H
                lda     #$FF
                jmp     VerticalLine

; the clock at the bar's right, on the deskTop (a program's: tf_draw)
tf_clock        leas    -10,s
                clra
                jsr     SetPattern
                lda     scrHeight
                deca
                sta     <r2H
                suba    #ROWS-2
                sta     <r2L
                adda    #8
                pshs    a
                ldd     scrWidth
                subd    #1
                std     <r4
                subd    #CLKW-1
                std     <r3
                pshs    d
                jsr     Rectangle
                puls    d
                addd    #2
                std     <r11
                puls    a
                sta     <r1H
                leax    ,s
                bsr     tf_time
                stx     <r0
                jsr     UseSystemFont
                clr     <currentMode
                jsr     PutString
                leas    10,s
                andcc   #$FE
                rts
; X = 10 bytes: the time in them, "12:01 PM" or "18:01"; X kept
tf_time         pshs    x
                lda     hour
                ldb     clkFmt
                bitb    #CLK_24H
                bne     tt_24
                tsta
                bne     tt_1
                lda     #12
tt_1            cmpa    #12
                bls     tt_24
                suba    #12
tt_24           bsr     tt_2d
                lda     #':
                sta     ,x+
                lda     minutes
                bsr     tt_2d
                ldb     clkFmt
                bitb    #CLK_24H
                bne     tt_e
                lda     #$20
                sta     ,x+
                ldd     #'A*256+'M
                pshs    a
                lda     hour
                cmpa    #12
                puls    a
                blo     tt_am
                lda     #'P
tt_am           std     ,x++
tt_e            clr     ,x
                puls    x,pc
tt_2d           ldb     #'0-1           ; A = 0 to 99: two figures
tt_3            incb
                suba    #10
                bhs     tt_3
                adda    #10+'0
                exg     a,b
                std     ,x++
                rts
