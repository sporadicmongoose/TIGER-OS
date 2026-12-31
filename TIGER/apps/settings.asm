; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; settings.asm - Settings, TIGER's control panel (2026-11-02: one place for
; the settings panels; 2026-12-26: the TIGER Look Book's, revision 4: the
; whole screen under the menu bar, the categories with their icons at the
; left, the chosen one's page at the right).
;
; The window and its list are apps/setframe.inc's, shared with the programs
; that are its pages: the panels the Panels module draws, and System Info.
; This one opens the category last used (stLast): if it has a program with
; a page in the window, that one runs in its place; else its page here says
; what it is for, with a button for its own box. When that box closes the
; deskTop opens Settings again on it (stLast bit 7, dt_tick).
;
; Keys: UP and DOWN choose, ENTER opens, BREAK closes. A desk accessory kept
; as a SYSTEM file; what runs next: its name in utilName and daReply set
; (one accessory at a time).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"
                include "aksyms.inc"    ; (appBase)

OBT             equ     98              ; Open...: its rows, its right
OBB             equ     OBT+11
OBR             equ     SF_PX+56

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
                fcc     "TW"            ; (Settings' window: setframe.inc)
                fcb     191,13
                fdb     0,255

da_start        clr     daReply
                lda     stLast          ; the category last used (bit 7: its
                anda    #$7F            ;   box has just closed)
                cmpa    #SF_N
                blo     ds_1
                clra
ds_1            sta     stLast
                lbsr    sf_ent
                tst     SF_TYPE,x       ; one with its page in the window:
                beq     ds_2            ;   its program
                lda     stLast
                lbsr    sf_goto         ; (back: not on this drive)
ds_2            lda     stLast
                lbsr    sf_draw
                bsr     st_page
                leax    st_click,pcr
                stx     otherPressVec
                leax    st_key,pcr
                stx     keyVector
                rts

; st_page: the chosen category's: its name, what it is for, Open...
st_page         lbsr    sf_page
                lda     sf_c,pcr
                lbsr    sf_name
                lbsr    sf_head
                clrb
                lbsr    sf_foot
                leax    s_miss,pcr      ; (a page's program that is missing)
                lda     sf_c,pcr
                pshs    x
                lbsr    sf_ent
                tst     SF_TYPE,x
                puls    x
                bne     sp_3
                leax    s_text,pcr      ; its three lines
                lda     sf_c,pcr
                suba    #ST_FIRST
                ldb     #3
                mul
sp_s            tstb
                beq     sp_3
sp_n            tst     ,x+
                bne     sp_n
                decb
                bra     sp_s
sp_3            lda     #58
                sta     s_row,pcr
                lda     #3
                sta     s_n,pcr
sp_l            stx     s_p,pcr
                stx     <r0
                ldd     #SF_PX
                std     <r11
                lda     s_row,pcr
                sta     <r1H
                adda    #11
                sta     s_row,pcr
                jsr     PutString
                ldx     s_p,pcr
sp_e            tst     ,x+
                bne     sp_e
                dec     s_n,pcr
                bne     sp_l
                lda     #OBT
                sta     <r2L
                lda     #OBB
                sta     <r2H
                ldd     #SF_PX
                std     <r3
                ldd     #OBR
                std     <r4
                leax    s_open,pcr
                clrb
                lda     sf_c,pcr
                bsr     st_type
                beq     sp_b
                ldb     #2              ; (dotted: not to be had)
sp_b            lbra    sf_btn
st_type         pshs    b,x             ; A = a category: Z set: its own box
                lbsr    sf_ent
                tst     SF_TYPE,x
                puls    b,x,pc

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
st_click        tst     <mouseData      ; (presses only)
                bmi     stc_x
                UI      UI_INCLOSE
                bcs     st_quit
                lbsr    sf_fhit
                tsta
                bne     stc_f
                lbsr    sf_hit          ; a category
                cmpa    #$FF
                bne     stc_c
                lda     <mouseYPos      ; Open...
                cmpa    #OBT
                blo     stc_x
                cmpa    #OBB
                bhi     stc_x
                ldd     <mouseXPos
                cmpd    #SF_PX
                blo     stc_x
                cmpd    #OBR
                bls     st_open
stc_x           rts
stc_f           cmpa    #2              ; (only Close is there)
                bne     stc_x
st_quit         jmp     RstrAppl
stc_c           cmpa    sf_c,pcr        ; the chosen one again: opened
                beq     st_open
; st_pick: A = a category: its page
st_pick         pshs    a
                bsr     st_type
                beq     stp_h
                lda     ,s
                lbsr    sf_goto         ; (back: not on this drive)
stp_h           puls    a
                sta     stLast
                lbsr    sf_pick
                lbra    st_page

; st_open: the category's own box; Settings again after it
st_open         lda     sf_c,pcr
                bsr     st_type
                bne     stc_x
                lda     sf_c,pcr
                lbsr    sf_ent
                leax    SF_FILE,x
                pshs    x
                stx     <r6
                jsr     FindFile
                puls    x
                bcs     st_none
                ldu     #utilName
sto_l           lda     ,x+
                sta     ,u+
                bne     sto_l
                lda     sf_c,pcr
                ora     #$80
                sta     stLast
                lda     #1
                sta     daReply
                bra     st_quit
st_none         leax    s_miss,pcr
                lbra    sp_3

st_key          lda     keyData
                anda    #$7F
                cmpa    #CR
                beq     st_open
                cmpa    #KEY_STOP
                beq     st_quit
                cmpa    #KEY_ESC
                beq     st_quit
                ldb     #1
                cmpa    #KEY_DOWN
                beq     stk_go
                ldb     #-1
                cmpa    #KEY_UP
                bne     stk_x
stk_go          tfr     b,a
                lbsr    sf_step
                bne     st_pick
stk_x           rts

; the categories with a box of their own (Clock, Drives, Memory, Users):
; three lines each
ST_FIRST        equ     5
s_text          fcn     "The date and time, and"
                fcn     "how they are shown."
                fcn     ""
                fcn     "The drives and their"
                fcn     "kinds."
                fcn     ""
                fcn     "How much memory there"
                fcn     "is, and what is free"
                fcn     "for programs."
                fcn     "The accounts: add, make"
                fcn     "an admin, delete."
                fcn     ""
s_miss          fcn     "This part of Settings is"
                fcn     "not on the system drive."
                fcn     ""
s_open          fcn     "Open..."
s_p             fdb     0
s_row           fcb     0
s_n             fcb     0
ui_rec          zmb     UR_SIZE

                include "setframe.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
