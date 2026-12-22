; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; settings.asm - geos > Settings...: TIGER's control panel (
; 2026-11-02: one place for the settings panels; 2026-12-19: the TIGER
; Look Book's Settings, its layout for a 64K machine: a box of about 3K, the
; categories as a list of names at the left, the chosen one's page at the
; right, the buttons along its foot).
;
; Stage 1 (2026-12-19): the list and the page's heading and summary; Open
; (or ENTER, or a second click on the chosen name) runs the category's
; panel. Stage 2: the box is the panels' own window, so the panel's page
; opens in its place, and when the panel closes (OK or Cancel) the deskTop
; opens Settings again on that category (stLast bit 7, dt_tick);
; Close leaves. Next: Defaults on each page.
;
; Keys: UP and DOWN choose, ENTER opens, BREAK closes. A desk accessory kept
; as a SYSTEM file. The panel chosen: its name in utilName and daReply set;
; the deskTop runs it when this box has closed (one accessory at a time).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"

BX0             equ     40              ; the box: the panels' window (176 x
BX1             equ     215             ;   130, include/panels.inc), so a
BY0             equ     40              ;   panel opens in its place and
BY1             equ     169             ;   comes back to it (stage 2)
LX0             equ     BX0+4           ; the list: names, one a row
LX1             equ     BX0+66
LY0             equ     BY0+13          ; its first row's top
LH              equ     10              ; a row
NROW            equ     10
PX              equ     LX1+6           ; the page
FY              equ     BY1-14          ; the foot's line
BTY0            equ     BY1-12          ; the buttons
BTY1            equ     BY1-3
ST_FIRST        equ     $21             ; what the box answers: $21 + entry

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     16
mod_name        fcs     "Settings"

; (0.549) "TW": 8 pixels in the box's corner kept while it is open, not the
; whole screen; the box keeps what it covers itself
                fcc     "TW"
                fcb     191,191
                fdb     0,7

da_start        clr     daReply
                clr     s_n,pcr         ; the categories to show
                clr     s_i,pcr
dsl_l           lda     s_n,pcr         ; (2026-12-22: no more than the
                cmpa    #NROW           ;   rows: with a Multi-Pak, the
                bhs     dsl_d           ;   last, System Info, is left out)
                lda     s_i,pcr
                cmpa    #NCAT
                bhs     dsl_d
                lbsr    s_ent           ; X -> the entry
                lda     ,x              ; (its condition)
                beq     dsl_y
                cmpa    #1
                bne     dsl_m
                leax    E_FILE,x        ; 1: its file in System
                stx     <r6
                jsr     FindFile
                bcs     dsl_n
                bra     dsl_y
dsl_m           lda     $FF7F           ; 2: a Multi-Pak (its register reads
                bita    #$CC            ;   back) and the panel's file
                bne     dsl_n
                lda     s_i,pcr
                lbsr    s_ent
                leax    E_FILE,x
                stx     <r6
                jsr     FindFile
                bcs     dsl_n
dsl_y           leax    s_ids,pcr
                ldb     s_n,pcr
                lda     s_i,pcr
                sta     b,x
                inc     s_n,pcr
dsl_n           inc     s_i,pcr
                bra     dsl_l
dsl_d           clr     s_sel,pcr       ; (stage 2) the category last
                lda     stLast          ;   opened, chosen again
                anda    #$7F
                sta     stLast          ; (back here: no return pending)
                cmpa    s_n,pcr
                bhs     dsl_b
                sta     s_sel,pcr
dsl_b
                leax    dlg_settings,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L            ; an entry: its panel's name
                suba    #ST_FIRST
                bcs     ast_x
                cmpa    s_n,pcr
                bhs     ast_x
                leax    s_ids,pcr
                lda     a,x
                lbsr    s_ent
                leax    E_FILE,x
                ldu     #utilName
ast_l           lda     ,x+
                sta     ,u+
                bne     ast_l
                inc     daReply
ast_x           jmp     RstrAppl

; s_ent: A = a category -> X = its entry
s_ent           leax    s_cat,pcr
                tsta
                beq     se_x
se_l            leax    1,x             ; past its condition and its
                ldb     #5              ;   five strings
se_s            tst     ,x+
                bne     se_s
                decb
                bne     se_s
                deca
                bne     se_l
se_x            rts

dlg_settings    fcb     1               ; shadow; the box
                fcb     BY0,BY1
                fdb     BX0,BX1
                fcb     DB_USR_ROUTINE
                fdb     st_draw
                fcb     DBOPVEC
                fdb     st_click
                fcb     0

;----------------------------------------------------------------------
; drawing
;----------------------------------------------------------------------
st_draw         ldd     #BY1*256+BY0    ; the title bar and close box
                std     ui_rec+UR_B,pcr
                ldd     #BX0
                std     ui_rec+UR_L,pcr
                ldd     #BX1
                std     ui_rec+UR_R,pcr
                leax    s_title,pcr
                UI      UI_TITLE
                lda     #FY             ; the foot's line
                sta     <r11L
                ldd     #BX0+1
                std     <r3
                ldd     #BX1-1
                std     <r4
                lda     #$FF
                jsr     HorizontalLine
                lda     #LY0-2          ; the list's frame
                sta     <r2L
                lda     #LY0+NROW*LH
                sta     <r2H
                ldd     #LX0-2
                std     <r3
                ldd     #LX1
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                clr     s_i,pcr         ; the names
sd_l            lda     s_i,pcr
                cmpa    s_n,pcr
                bhs     sd_e
                cmpa    #NROW
                bhs     sd_e
                lbsr    s_row
                inc     s_i,pcr
                bra     sd_l
sd_e            lbsr    s_inv           ; the chosen one
                lbsr    s_page
                lda     #BTY0           ; Open, Close
                sta     <r2L
                lda     #BTY1
                sta     <r2H
                ldd     #BX1-82
                std     <r3
                ldd     #BX1-46
                std     <r4
                leax    s_open,pcr
                clrb
                UI      UI_LBTN
                ldd     #BX1-40
                std     <r3
                ldd     #BX1-4
                std     <r4
                leax    s_close,pcr
                clrb
                UI      UI_LBTN
                leax    st_key,pcr      ; the keys: this box's own
                stx     keyVector
                rts

; s_row: row s_i's name
s_row           lda     s_i,pcr
                bsr     s_rowy
                adda    #6              ; (2026-12-20: 1 line of the bar above
                sta     <r1H            ;   the capitals, the descenders in it)
                ldd     #LX0
                std     <r11
                lda     s_i,pcr
                leax    s_ids,pcr
                lda     a,x
                lbsr    s_ent
                lbsr    s_sname
                stx     <r0
                jmp     PutString

; s_rowy: A = a row -> A = its top
s_rowy          ldb     #LH
                mul
                tfr     b,a
                adda    #LY0
                rts

; s_inv: the chosen row inverted (again: back)
s_inv           lda     s_sel,pcr
                bsr     s_rowy          ; (2026-12-20: the whole row, 10 lines)
                sta     <r2L
                adda    #LH-1
                sta     <r2H
                ldd     #LX0-1
                std     <r3
                ldd     #LX1-1
                std     <r4
                jmp     InvertRectangle

; s_page: the chosen category's page: its name, its summary
s_page          clra                    ; cleared
                jsr     SetPattern
                lda     #LY0-2
                sta     <r2L
                lda     #FY-2
                sta     <r2H
                ldd     #PX
                std     <r3
                ldd     #BX1-2
                std     <r4
                jsr     Rectangle
                lda     s_sel,pcr
                leax    s_ids,pcr
                lda     a,x
                lbsr    s_ent
                lbsr    s_sname         ; X -> the name (then 3 lines)
                pshs    x
                lda     #SET_BOLD
                sta     <currentMode
                ldd     #PX
                std     <r11
                lda     #LY0+8
                sta     <r1H
                stx     <r0
                jsr     PutString
                clr     <currentMode
                puls    x
                lda     #LY0+24         ; its three lines
                pshs    a
                ldb     #3
sp_l            pshs    b
sp_n            tst     ,x+             ; (the next string)
                bne     sp_n
                pshs    x
                ldd     #PX
                std     <r11
                lda     3,s
                sta     <r1H
                stx     <r0
                jsr     PutString
                puls    x
                lda     1,s
                adda    #LH
                sta     1,s
                puls    b
                decb
                bne     sp_l
                puls    a,pc

; s_sname: X -> an entry -> X = its shown name
s_sname         leax    E_FILE,x
ss_l            tst     ,x+
                bne     ss_l
                rts

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
st_click        tst     <mouseData      ; (presses only)
                bmi     stc_x
                UI      UI_INCLOSE      ; the close box
                bcs     st_cancel
                lda     <mouseYPos      ; the buttons
                cmpa    #BTY0
                blo     stc_l
                cmpa    #BTY1
                bhi     stc_x
                ldd     <mouseXPos
                cmpd    #BX1-82
                blo     stc_x
                cmpd    #BX1-46
                bls     st_open
                cmpd    #BX1-40
                blo     stc_x
                cmpd    #BX1-4
                bls     st_cancel
stc_x           rts
stc_l           ldd     <mouseXPos      ; a name in the list
                cmpd    #LX0-1
                blo     stc_x
                cmpd    #LX1
                bhs     stc_x
                lda     <mouseYPos
                suba    #LY0
                bcs     stc_x
                clrb                    ; / LH
stc_d           cmpa    #LH
                blo     stc_r
                suba    #LH
                incb
                bra     stc_d
stc_r           cmpb    s_n,pcr
                bhs     stc_x
                cmpb    s_sel,pcr       ; the chosen one again: opened
                beq     st_open
                tfr     b,a
                bra     st_pick

st_cancel       lda     #CANCEL
                sta     sysDBData
                jmp     RstrFrmDialogue
st_open         lda     s_sel,pcr
                ora     #$80            ; (bit 7: Settings again after the
                sta     stLast          ;   panel: the deskTop's dt_tick)
                anda    #$7F
                adda    #ST_FIRST
                sta     sysDBData
                jmp     RstrFrmDialogue

; st_pick: A = a row: chosen, its page shown
st_pick         pshs    a
                lbsr    s_inv
                puls    a
                sta     s_sel,pcr
                lbsr    s_inv
                lbra    s_page

st_key          lda     keyData
                anda    #$7F
                cmpa    #KEY_DOWN
                beq     sk_d
                cmpa    #KEY_RIGHT
                beq     sk_d
                cmpa    #KEY_UP
                beq     sk_u
                cmpa    #KEY_LEFT
                beq     sk_u
                cmpa    #CR
                beq     st_open
                cmpa    #KEY_STOP
                beq     st_cancel
                cmpa    #KEY_ESC
                beq     st_cancel
                rts
sk_d            lda     s_sel,pcr
                inca
                cmpa    s_n,pcr
                blo     st_pick
                rts
sk_u            lda     s_sel,pcr
                beq     sk_x
                deca
                bra     st_pick
sk_x            rts

;----------------------------------------------------------------------
; the categories: a condition (0 always, 1 its file in System, 2 a
; Multi-Pak and its file), the panel's file, the name shown, three lines
;----------------------------------------------------------------------
E_FILE          equ     1
NCAT            equ     11
s_cat           fcb     0
                fcn     "Display"
                fcn     "Display"
                fcn     "Screen mode,"
                fcn     "colours, the desk"
                fcn     "and its wallpaper."
                fcb     0
                fcn     "Keyboard Mouse"
                fcn     "Keyboard"
                fcn     "The keys that move"
                fcn     "the pointer; key"
                fcn     "repeat, double-click."
                fcb     0
                fcn     "Joystick"
                fcn     "Joystick"
                fcn     "Its port, the"
                fcn     "pointer's speed,"
                fcn     "double-click speed."
                fcb     1
                fcn     "Sound"
                fcn     "Sound"
                fcn     "The sound device,"
                fcn     "the voice, how fast"
                fcn     "it speaks."
                fcb     1
                fcn     "Printer"
                fcn     "Printer"
                fcn     "The printer on the"
                fcn     "serial port, its"
                fcn     "speed; a test page."
                fcb     0
                fcn     "Clock"
                fcn     "Clock"
                fcn     "The date and time,"
                fcn     "how they are shown."
                fcn     ""
                fcb     0
                fcn     "Drives"
                fcn     "Drives"
                fcn     "The drives and their"
                fcn     "kinds."
                fcn     ""
                fcb     0
                fcn     "Swap Files"
                fcn     "Memory"
                fcn     "Swap files; where"
                fcn     "the screen behind"
                fcn     "windows is kept."
                fcb     1               ; (2026-12-22)
                fcn     "User Manager"
                fcn     "Users"
                fcn     "The accounts: add,"
                fcn     "make an admin,"
                fcn     "delete."
                fcb     2
                fcn     "Multi-Pak"
                fcn     "Multi-Pak"
                fcn     "What each slot of"
                fcn     "the Multi-Pak holds."
                fcn     ""
                fcb     0
                fcn     "System Info"
                fcn     "System Info"
                fcn     "This computer, its"
                fcn     "memory, its devices,"
                fcn     "TIGER's version."

s_title         fcn     "Settings"
s_open          fcn     "Open"
s_close         fcn     "Close"
s_n             fcb     0               ; categories shown
s_i             fcb     0
s_sel           fcb     0               ; the chosen one (a row)
s_ids           zmb     NCAT            ; each row's category
ui_rec          zmb     UR_SIZE

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
