; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: CC0-1.0
;----------------------------------------------------------------------
; counter.asm - a whole application in the usual shape: a menu bar, a
; screen of its own, the pointer, the keyboard and MainLoop.
;
; A click below the menu bar or the space bar adds one; R sets it to 0.
;----------------------------------------------------------------------
                include "tiger.inc"

MENU_H          equ     15              ; rows the menu bar takes
NUM_X           equ     112             ; the number's place
NUM_Y           equ     100             ;   (its baseline)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     start
                fdb     0
mod_name        fcs     "Counter"

start           jsr     UseSystemFont
                ldd     #0
                std     count,pcr
                lda     #$C0            ; draw on the screen
                sta     <dispBufferOn
                clra                    ; the top strip white, a line under it
                jsr     SetPattern
                clr     <r2L
                lda     #MENU_H-1
                sta     <r2H
                lbsr    full_width
                jsr     Rectangle
                lda     #1              ; black
                jsr     SetPattern
                lda     #MENU_H-1
                sta     <r2L
                jsr     Rectangle
                bsr     draw_all
                leax    menu,pcr
                stx     <r0
                clra                    ; the pointer on the first item
                jsr     DoMenu
                leax    redraw,pcr      ; a menu or a box that TIGER could not
                stx     recoverVector   ;   save under: we draw it again
                leax    click,pcr
                stx     otherPressVec
                leax    key,pcr
                stx     keyVector
                jmp     MainLoop        ; TIGER calls us from here on

;----------------------------------------------------------------------
; Events. Each ends with RTS, back to MainLoop.
;----------------------------------------------------------------------
click           lda     mouseData       ; bit 7: the button let go
                bmi     click_x
                lda     mouseYPos
                cmpa    #MENU_H
                blo     click_x
add_one         ldd     count,pcr
                addd    #1
                std     count,pcr
                bra     draw_num
click_x         rts

key             lda     keyData
                cmpa    #$20
                beq     add_one
                anda    #$DF            ; r or R
                cmpa    #'R'
                beq     to_zero
                rts

to_zero         ldd     #0
                std     count,pcr
                bra     draw_num

;----------------------------------------------------------------------
; Drawing
;----------------------------------------------------------------------
redraw
draw_all        clra                    ; white, below the menu bar
                jsr     SetPattern
                lda     #MENU_H
                sta     <r2L
                lda     scrHeight       ; never assume 256 x 192
                deca
                sta     <r2H
                bsr     full_width
                jsr     Rectangle
                leax    s_help,pcr
                ldd     #28
                std     <r11
                lda     #60
                sta     <r1H
                stx     <r0
                jsr     PutString
; falls into draw_num
draw_num        clra
                jsr     SetPattern
                lda     #NUM_Y-10
                sta     <r2L
                lda     #NUM_Y+4
                sta     <r2H
                ldd     #NUM_X
                std     <r3
                ldd     #NUM_X+47
                std     <r4
                jsr     Rectangle
                ldd     count,pcr
                std     <r0
                ldd     #NUM_X
                std     <r11
                lda     #NUM_Y
                sta     <r1H
                lda     #SET_LEFTJUST|SET_SUPRESS
                jmp     PutDecimal

full_width      ldd     #0              ; r3, r4 = the screen's sides
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                rts

;----------------------------------------------------------------------
; Menu actions. GotoFirstMenu closes the menu first.
;----------------------------------------------------------------------
do_about        jsr     GotoFirstMenu
                leax    about,pcr
                stx     <r0
                jmp     DoDlgBox
do_reset        jsr     GotoFirstMenu
                bra     to_zero
do_quit         jsr     GotoFirstMenu
                jmp     EnterDeskTop

menu            fcb     0,MENU_H-1      ; top, bottom
                fdb     0,60            ; left, right
                fcb     HORIZONTAL|2
                fdb     t_tiger
                fcb     SUB_MENU
                fdb     m_tiger
                fdb     t_file
                fcb     SUB_MENU
                fdb     m_file
m_tiger         fcb     MENU_H-1,MENU_H+14
                fdb     0,80
                fcb     VERTICAL|1
                fdb     t_about
                fcb     MENU_ACTION
                fdb     do_about
m_file          fcb     MENU_H-1,MENU_H+28
                fdb     16,76
                fcb     VERTICAL|2
                fdb     t_reset
                fcb     MENU_ACTION
                fdb     do_reset
                fdb     t_quit
                fcb     MENU_ACTION
                fdb     do_quit
t_tiger         fcb     127,0           ; the TIGER menu's own sign
t_file          fcn     "file"
t_about         fcn     "About Counter"
t_reset         fcn     "Set to 0"
t_quit          fcn     "Quit"

about           fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_about
                fcb     DBTXTSTR,16,40
                fdb     s_about2
                fcb     OK,2,72
                fcb     0
s_about         fcb     BOLDON
                fcc     "Counter"
                fcb     PLAINTEXT,0
s_about2        fcn     "A TIGER SDK example."
s_help          fcn     "Click, or press the space bar."

count           fdb     0

                fcb     0,0,0
mod_end         equ     *
