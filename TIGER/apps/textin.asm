; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; textin.asm - the Text Box module (TIGER 0.656): GetString (and, 0.713,
; the menus from the keys), out
; of the Toolkit (the tester, 2026-11-17: TigerWRITE on a MOOH could
; not name a document - the Toolkit's 12 pages found no room beside it;
; this is 2). The Kernal's k_GetString calls it through gs_desc
; (kernal/files.asm); it stays usable while the line is typed (its key
; routine is keyVector's): let go only by EnterDeskTop.
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "tksyms.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "theme.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     gs_exports
                fdb     0
mod_name        fcs     "Text Box"
gs_exports      fdb     tb_main

; (0.713) routines: 0 GetString, 1 the menus from the keys, 2 (2026-12-19)
; a dialog box's focus moved by the arrow keys or TAB (moved out
; of the Kernal for room: the GUI Toolset's record 4,; with GetString so the 156K disk keeps one file)
tb_main         ldb     tkIx
                beq     tk_getstr
                decb
                lbeq    mk_main
                lbra    df_main

; GetString (GEOS; moved here from the Kernal in 0.522 to make room): as
; GEOS's. It stays usable while the line is typed: the module is let go
; only by EnterDeskTop.
tk_getstr       ldd     <r0
                std     gs_buf,pcr
                lda     <r1L
                sta     gs_flag,pcr
                lda     <r1H
                sta     gs_y
                lda     <r2L
                sta     gs_max,pcr
                lda     <r1H            ; show the text already there
                pshs    a
                adda    <baselineOffset
                sta     <r1H
                jsr     PutString
                puls    a
                sta     <r1H
                ldd     <r0             ; r0 is past the 0
                subd    gs_buf,pcr
                decb
                cmpb    gs_max,pcr
                bls     gs_l
                ldb     gs_max,pcr
gs_l            stb     gs_len,pcr
                ldd     <r11
                std     gs_x
                ldd     keyVector       ; RETURN goes there later
                std     gs_ret,pcr
                leax    gs_key,pcr
                stx     keyVector
                leax    gs_fault,pcr
                stx     StringFaultVec
                tst     gs_flag,pcr
                bpl     gs_p
                ldd     <r4
                std     StringFaultVec
gs_p            lda     <curHeight
                jsr     InitTextPrompt
                jmp     PromptOn

; the line is full (from PutChar): take no more characters
gs_fault        lda     gs_len,pcr
                sta     gs_max,pcr
                dec     gs_len,pcr
                rts

; keyVector while a string is typed
gs_key          jsr     PromptOff
                ldd     gs_x
                std     <r11
                lda     gs_y
                sta     <r1H
                lda     keyData
                bmi     gk_on
                cmpa    #CR
                lbeq    gk_cr
                cmpa    #BACKSPACE      ; LEFT or SHIFT-LEFT (DELETE):
                beq     gk_bs           ;   both delete, as GEOS's
                cmpa    #KEY_DELETE     ;   GetString
                beq     gk_bs
                cmpa    #' '
                blo     gk_on
                ldb     gs_len,pcr
                cmpb    gs_max,pcr
                bhs     gk_on
                ldx     gs_buf,pcr          ; store it, then draw it
                abx
                sta     ,x
                pshs    a
                lbsr    gs_begin
                lda     <r1H
                adda    <baselineOffset
                sta     <r1H
                puls    a
                jsr     PutChar
                lbsr    gs_end
                inc     gs_len,pcr
                ldd     <r11
                std     gs_x
                ldx     gs_buf,pcr          ; keep it terminated
                ldb     gs_len,pcr
                abx
                clr     ,x
gk_on           jmp     PromptOn

gk_bs           ldb     gs_len,pcr          ; BACKSPACE: clear the last one
                beq     gk_on
                decb
                stb     gs_len,pcr
                ldx     gs_buf,pcr
                abx
                lda     ,x
                clr     ,x
                jsr     GetCharWidth
                ldb     <currentMode
                bitb    #SET_BOLD
                beq     gkb_w
                inca
gkb_w           tfr     a,b
                clra
                std     <r4             ; (width for now)
                ldd     gs_x
                subd    <r4
                std     gs_x
                std     <r3
                addd    <r4
                subd    #1
                std     <r4
                lda     gs_y
                sta     <r2L
                adda    <curHeight
                deca
                sta     <r2H
                bsr     gs_begin
                ldd     <curPattern
                pshs    d
                clra
                jsr     SetPattern
                jsr     Rectangle
                puls    d
                std     <curPattern
                bsr     gs_end
                bra     gk_on

gk_cr           ldd     #0              ; RETURN: done
                std     keyVector
                std     StringFaultVec
                ldx     gs_ret,pcr
                ldb     gs_len,pcr
                cmpx    #0
                beq     gkc_x
                jmp     ,x
gkc_x           rts

; draw as GEOS GetString does: ST_WRGS_FORE ($20) means front only; in a
; dialog, draw inside its protected box
gs_begin        lda     <dispBufferOn
                sta     gs_svdbo,pcr
                bita    #$20
                beq     gsb_1
                lda     #$A0
                sta     <dispBufferOn
gsb_1           lda     ov_on
                sta     gs_svov,pcr
                tst     db_on
                beq     gsb_x
                clr     ov_on
gsb_x           rts
gs_end          lda     gs_svdbo,pcr
                sta     <dispBufferOn
                lda     gs_svov,pcr
                sta     ov_on
                rts


gs_buf          fdb     0
gs_len          fcb     0
gs_max          fcb     0
gs_flag         fcb     0
gs_ret          fdb     0
gs_svdbo        fcb     0
gs_svov         fcb     0

;----------------------------------------------------------------------
; The menus from the keyboard (0.713: out of the Kernal; kernal/menu.asm
; mn_key calls here only when the keys have the menus or CLEAR, or
; CLEAR+0, takes them, so a program that never uses them never loads it).
; CLEAR or CLEAR+0 takes the menu bar, the arrows move (LEFT/RIGHT along a
; bar, UP/DOWN in a pull-down, LEFT/RIGHT from a pull-down to its neighbour
; on the bar), ENTER (or DOWN on the bar) opens or chooses, BREAK, CLEAR,
; CLEAR+BREAK or ESC leaves. A dimmed item (ITEM_DIM) is not chosen.
; mk_main: A = the key; carry set if it was taken.
;----------------------------------------------------------------------
mk_main         tst     mn_kbd
                bne     mk_on
mk_go
                jsr     GotoFirstMenu
                clr     menuOptionTab
                lbsr    mk_inv
                inc     mn_kbd
mk_yes          orcc    #CC_C
                rts
mk_no           andcc   #~CC_C
                rts
mk_on           anda    #$7F            ; (0.713) BREAK, CLEAR+BREAK, ESC or
                cmpa    #KEY_STOP       ;   CLEAR again: leave
                lbeq    mk_quit
                cmpa    #KEY_ESC
                lbeq    mk_quit
                cmpa    #KEY_CLEAR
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
mk_side         jsr     mk_type         ; RIGHT on a submenu item: open it
                tsta
                bmi     mk_enter
                bita    #DYN_SUB_MENU
                bne     mk_enter
                ldb     #1
mk_sd           tst     menuNumber      ; to the bar's neighbour, if the
                beq     mk_yes          ;   parent is a bar; else back one
                pshs    b
                jsr     DoPreviousMenu
                puls    b
                tst     menuOptNumber
                bmi     mk_back
                tst     menuNumber
                bne     mk_back
                lbsr    mk_step         ; the neighbour, unhighlighted
                jsr     mk_type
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
mk_enter        jsr     mk_type         ; (0.713) a dimmed item: nothing
                bita    #ITEM_DIM
                lbne    mk_yes
                bsr     mk_inv          ; mc_hit inverts it again
                jsr     mk_type         ; (2026-12-30) an action: run as if the menu
                bita    #DYN_SUB_MENU|$80 ; code had called it, not from in here: what
                bne     mk_open         ;   it starts may let this module's pages go
                ldb     menuNumber
                ldx     #menuOptionTab
                lda     b,x
                sta     mn_i
                clr     mn_kbd
                jmp     mc_hit          ; (it comes back with the carry set)
mk_open         lda     menuNumber
                pshs    a
                ldb     menuNumber
                ldx     #menuOptionTab
                lda     b,x
                sta     mn_i
                clr     mn_kbd          ; (an action may never come back: an
                jsr     mc_hit          ;   application started from the menu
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
mk_q1           jsr     GotoFirstMenu
mk_done         clr     mn_kbd
                lbra    mk_yes

; invert the keyboard's item of the current menu
mk_inv          ldb     menuNumber
                ldx     #menuOptionTab
                lda     b,x
                sta     mn_i
                jmp     mn_invert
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


; routine 2 (2026-12-19), a dialog box's key (kernal/dlgbox.asm db_key):
; RIGHT, DOWN or TAB move the focus on, LEFT or UP back, to the next
; button or icon that way, round at the ends, the old dotted outline drawn
; over in white; ENTER with the focus on a button answers it, on one of the
; program's icons runs its routine as a click would. db_fi: the focus's number + 1, 0 none.
; Out: carry clear, A kept: not taken; carry set: A = 0 taken, else the
; button's answer
df_main         ldb     #1
                cmpa    #KEY_RIGHT
                beq     df_s
                cmpa    #KEY_DOWN
                beq     df_s
                cmpa    #KEY_TAB
                beq     df_s
                ldb     #-1
                cmpa    #KEY_LEFT
                beq     df_s
                cmpa    #KEY_UP
                beq     df_s
                cmpa    #CR
                bne     df_no
                ldb     db_fi
                beq     df_no
                ldx     #db_cmds-1
                lda     b,x
                beq     df_pi
                orcc    #CC_C
                rts
df_pi           lda     #8              ; a program's icon: its routine, as
                mul                     ;   a click runs it
                ldx     #db_itab+4-8
                leax    d,x
                ldd     6,x             ; (an offset in the program: t_rel)
                jsr     t_rel
                tfr     d,x
                jsr     ,x
                clra
                orcc    #CC_C
                rts
df_no           andcc   #~CC_C
                rts
df_s            lda     db_itab
                beq     df_r
                pshs    a,b             ; (1,s the count, 2,s the step,
                pshs    a               ;   0,s the tries left)
                lda     db_fi           ; (from 1; none: from the end
                bne     df_l            ;   or the start)
                tst     2,s
                bpl     df_l
                lda     1,s
                inca
df_l            adda    2,s
                bne     df_1
                lda     1,s             ; (below 1: the last)
df_1            cmpa    1,s
                bls     df_c
                lda     #1              ; (past the last: the first)
df_c            dec     ,s
                bmi     df_x            ; (none at all)
                cmpa    db_fi
                beq     df_x            ; (the only one)
                pshs    a
                ldb     db_fi           ; the old outline off: white
                beq     df_n
                bsr     df_box
                lda     <r2L
                suba    #2
                sta     <r2L
                lda     <r2H
                adda    #2
                sta     <r2H
                ldd     <r3
                subd    #2
                std     <r3
                ldd     <r4
                addd    #2
                std     <r4
                clra
                jsr     FrameRectangle
df_n            puls    b
                stb     db_fi
                bsr     df_box
                lda     #TDS_FOCUS
                jsr     TigerDraw
df_x            leas    3,s
df_r            clra
                orcc    #CC_C
                rts
; df_box: B = a button's number + 1 -> r2L/r2H/r3/r4 the button's box (as
; kernal/dlgbox.asm db_focus works it out)
df_box          lda     #8
                mul
                ldu     #db_itab+4-8
                leau    d,u
                lda     3,u
                sta     <r2L
                adda    5,u
                deca
                sta     <r2H
                ldb     4,u
                addb    2,u
                bsr     df_x8
                subd    #1
                std     <r4
                ldb     2,u
df_x8           clra                    ; (a column -> pixels)
                lslb
                rola
                lslb
                rola
                lslb
                rola
                std     <r3
                rts

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
