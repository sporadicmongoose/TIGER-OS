; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; startmenu.asm - "Start Menu" (2026-12-30): what the task bar's emblem opens. A
; desk accessory kept as a SYSTEM file: in memory only while it is open.
;
; It is the Kernal's menu, a vertical one as an accessory's own, with the bar
; TIGER OS up its side (art/menu_band.py). What is chosen is run after it: its
; name goes to utilName and daReply says what it is, as with "Programs". The
; bar's far part does it (apps/taskfar.asm):
;       0       nothing
;       1       an accessory
;       3       an application: the user agreed that the program here ends
;       4       back to the deskTop, agreed too
; Called with daReply 2 (what Programs answered: an application) it doesn't show
; the menu but asks that question.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"    ; (da_sv_base)

ITEMS           equ     8
IH              equ     11              ; an item's rows with the 8-row font (curHeight
                                        ;   + 3; more with a taller one)
MT              equ     87              ; the menu's box
MB              equ     MT+ITEMS*IH+1
MR              equ     102

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     0
mod_name        fcs     "Start Menu"
                fcc     "TW"            ; its window, the shadow in it: only
                fcb     MB+2,MT-1       ;   that much of the screen is kept
                fdb     0,MR+2

da_start        lda     daReply
                clr     daReply
                cmpa    #2
                bne     ds_menu
                leax    s_start,pcr     ; an application was chosen
                lda     #3
                lbra    ask
ds_menu         tst     wm_desc         ; from the deskTop: Computer, where a program
                bpl     ds_0            ;   has "deskTop"
                ldd     #i_c
                std     menu+7+5,pcr
                ldd     #m_acc
                std     menu+7+5+3,pcr
ds_0            lda     scrHeight       ; more than 192 rows: that much lower, and
                suba    #192            ;   the rows that TIGER doesn't keep for
                beq     ds_1            ;   an accessory (see above) kept here
                sta     yo,pcr
                bsr     low
                jsr     ImprintRectangle
ds_1            lda     <curHeight      ; the menu's box: its foot on the bar, its
                adda    #3              ;   top by the font's height (640 x 225's
                ldb     #ITEMS          ;   is a row taller)
                mul
                stb     mh,pcr
                lda     #MB
                adda    yo,pcr
                sta     menu+1,pcr
                suba    mh,pcr
                deca
                sta     menu,pcr
                deca                    ; the box round it
                sta     <r2L
                lda     menu+1,pcr
                inca
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #MR+1
                std     <r4
                lda     #1              ; (with its shadow)
                jsr     RoundBox
                leax    menu,pcr
                stx     <r0
                clra
                jsr     DoMenu
                leax    p_press,pcr
                stx     otherPressVec
                leax    p_key,pcr
                stx     keyVector
                rts

p_press         tst     <mouseData      ; a press beside it closes it
                bmi     p_x
done            tst     yo,pcr
                beq     dn_1
                bsr     low
                jsr     RecoverRectangle
dn_1            jmp     RstrAppl
low             lda     #MB+3           ; the rows below what TIGER keeps
                ldb     #MB+2
                addb    yo,pcr
                sta     <r2L
                stb     <r2H
                ldd     #0
                std     <r3
                ldd     #MR+2
                std     <r4
                rts
yo              fcb     0               ; rows more than 192
mh              fcb     0               ; the items' rows
p_key           lda     keyData
                cmpa    #KEY_STOP
                beq     done
p_x             rts

; A = the item: its name -> utilName. No room for it beside the program that
; runs (Panels, and on a stock 64K the UI Library): to the deskTop instead
m_acc           pshs    a
                tst     wm_desc         ; (from the deskTop: it goes if need be)
                bmi     ma_y
                ldb     #27             ; Settings: Panels' pages
                cmpa    #2
                beq     ma_n
                tsta
                bne     ma_y
                ldb     #12-SMPG        ; Programs' own, its list; this menu's go to it
                tst     mmuKind         ; with extended RAM the UI Library is in a
                bne     ma_n            ;   block of its own
                addb    #18
ma_n            pshs    b
                ldx     #gs_desc        ; the Text Box goes, as when it is started:
                ldd     da_sv_vec+keyVector-appMain ; a menu worked by the keyboard
                subd    4,x             ;   (MD_VEC) has it in the middle. Not while the
                cmpd    #$0400          ;   program here has a line typed (its key
                blo     ma_a            ;   routine is in there then)
                jsr     md_free
ma_a            ldb     ,s
                jsr     mm_alloc
                puls    b
                bcs     m_noro
                jsr     mm_rel
ma_y            puls    a
                leax    names,pcr
ma_1            tsta
                beq     ma_c
ma_2            ldb     ,x+
                bne     ma_2
                deca
                bra     ma_1
ma_c            ldu     #utilName
ma_3            ldb     ,x+
                stb     ,u+
                bne     ma_3
                inc     daReply
                lbra    done
names           fcn     "Programs"      ; (in the items' order)
                fcn     "Computer"      ; (from the deskTop, in its place)
                fcn     "Settings"
                fcn     "Disk Utilities"
                fcn     "System Info"
                fcn     "Task Manager"
                fcn     "TIGER Info"

m_noro          puls    a
                leax    s_noro,pcr
                bra     md_1
m_desk          leax    s_desk,pcr
md_1            lda     #4
; X = what is about to happen, A = the answer for daReply if it may: asked, as it
; ends the program here (not asked: the deskTop is the one here)
ask             tst     wm_desc         ; (from the deskTop: nothing to be closed.
                bpl     ask_1           ;   No Window Manager there)
                clr     daReply
                cmpa    #4              ; (it is the deskTop)
                lbeq    as_x
                sta     daReply
                lbra    as_x
ask_1           pshs    a
                ldu     #utilName       ; "Start " and the program's name
                cmpa    #4
                bne     as_1
                leau    mod_nul,pcr
as_1            leay    t_1,pcr
                bsr     copy
                tfr     u,x
                bsr     copy
                lda     #'?
                bsr     endc
                ldu     da_sv_base      ; the name of the one here
                ldd     M_NAME,u
                leax    d,u
                leay    t_2,pcr
                ldb     #20
as_2            lda     ,x+
                pshs    cc
                anda    #$7F
                sta     ,y+
                puls    cc
                bmi     as_3
                decb
                bne     as_2
as_3            leax    s_ends,pcr
                bsr     copy
                clr     ,y
                leax    box,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                puls    a
                bne     as_x
                sta     daReply
as_x            lbra    done
copy            ldb     ,x+
                beq     as_r
                stb     ,y+
                bra     copy
endc            sta     ,y+
                clr     ,y
as_r            rts

m_shut          leax    sbox,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                bne     as_x
                jsr     DoneWithIO      ; (the drive in use: finished with)
                jmp     ToBasic

; the Kernal has drawn the menu: the bar up its side, a line over the last item,
; and the line it puts under a menu bar goes
                fdb     band            ; (MENU_SIDE's routine)
menu            fcb     MT,MB
                fdb     0,MR
                fcb     VERTICAL|MENU_SIDE|ITEMS
                fdb     i_1
                fcb     MENU_ACTION
                fdb     m_acc
                fdb     i_2
                fcb     MENU_ACTION
                fdb     m_desk
                fdb     i_3
                fcb     MENU_ACTION
                fdb     m_acc
                fdb     i_4
                fcb     MENU_ACTION
                fdb     m_acc
                fdb     i_5
                fcb     MENU_ACTION
                fdb     m_acc
                fdb     i_6
                fcb     MENU_ACTION
                fdb     m_acc
                fdb     i_7
                fcb     MENU_ACTION
                fdb     m_acc
                fdb     i_8
                fcb     MENU_ACTION
                fdb     m_shut
i_1             fcn     "Programs..."
i_2             fcn     "deskTop"
i_c             fcn     "Computer..."
i_3             fcn     "Settings..."
i_4             fcn     "Disk Utilities..."
i_5             fcn     "System Info"
i_6             fcn     "Task Manager"
i_7             fcn     "TIGER info"
i_8             fcn     "Shut down..."

band            leax    pic,pcr
                stx     <r0
                clra                    ; (column 0, the first row)
                ldb     menu,pcr
                sta     <r1L
                stb     <r1H
                ldd     #2*256+MB-MT    ; 2 bytes wide
                sta     <r2L
                stb     <r2H
                jsr     BitmapUp
                lda     mh,pcr          ; more rows than the picture: black below
                suba    #ITEMS*IH
                bls     bd_1
                lda     #1
                jsr     SetPattern
                lda     menu,pcr
                adda    #MB-MT
                sta     <r2L
                lda     menu+1,pcr
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #15
                std     <r4
                jsr     Rectangle
bd_1            ldd     #20             ; the line above the last item
                std     <r3
                ldd     #MR-3
                std     <r4
                lda     menu+1,pcr
                suba    <curHeight
                suba    #4
                sta     <r11L
                lda     #$AA
                jsr     HorizontalLine
                ldd     #16
                std     <r3
                ldd     #MR
                std     <r4
                lda     menu+1,pcr
                sta     <r11L
                clra
                jmp     HorizontalLine
pic             include "startband.inc"

box             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,22
                fdb     t_1
                fcb     DBTXTSTR,8,36
                fdb     t_2
                fcb     DBTXTSTR,8,48
                fdb     s_save
                fcb     YES,4,72
                fcb     NO,16,72
                fcb     0
sbox            fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,22
                fdb     s_shut
                fcb     DBTXTSTR,8,36
                fdb     s_save
                fcb     YES,4,72
                fcb     NO,16,72
                fcb     0
s_start         fcn     "Start "
s_desk          fcn     "Back to the deskTop"
s_noro          fcn     "No room here. To the deskTop"
s_ends          fcn     " will be closed."
s_shut          fcn     "Shut down TIGER, to RS-DOS?"
s_save          fcc     "Save your work first."
mod_nul         fcb     0
t_1             zmb     32
t_2             zmb     40
                fcb     0,0,0           ; (the module's CRC)
mod_end         equ     *
SMPG            equ     (mod_end-mod_start+255)/256
