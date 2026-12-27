; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; users.asm - "User Manager" (2026-12-22: accounts, as macOS: the first
; account an admin, root disabled; docs/TIGER-Design-Document.md,
; "Multiuser").
;
; A SYSTEM desk accessory. Accounts live in the registry (the I/O
; Library's IO_R* calls), so they exist on a system whose system drive is
; not a floppy (a hard drive, an SD card, DriveWire); on a floppy system
; there is one user and nothing to sign in to.
;
;   "Users/1" .. "Users/9"   an account: its flags (UF_*), its name
;                            (1-15 characters, 0-ended)
;   "Session/User"           the signed-in account's number (1 byte)
;
; Run by Start-up at a cold start with utilCmd = UC_START:
;   - no account: a box makes the first one (an admin), its home made
;     (USER/<name> with Documents, Pictures and Downloads), signed in;
;   - one account: signed in with no box;
;   - two or more: the sign-in box, the accounts in a list (click twice,
;     or ENTER, on yours).
; Run from Settings (any other utilCmd): the User Manager. The accounts in
; a list; Add (a standard user, home made), Admin (an admin made standard
; or a standard user made admin; at least one admin stays), Delete (not
; the signed-in account, not the last admin; the home is kept).
;
; Not yet (2026-12-22): passwords (the Shadow file, salted SHA-256), root
; (user 0) enabled by an admin, groups beyond admin, homes on the deskTop.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"
                include "iolib.inc"
                include "drvif.inc"

UC_START        equ     $55             ; utilCmd: run by Start-up
UA_ADD          equ     $40             ; the manager's box: Add, Admin, Delete
UF_ADMIN        equ     $01             ; an account's flags: in group 0
NU              equ     9               ; accounts at most (Users/1-9)
NLEN            equ     15              ; a name's characters at most
ESZ             equ     24              ; a row's text: name + " (admin)"
BX0             equ     48              ; the box: 160 x 130
BX1             equ     207
BY0             equ     30
BY1             equ     159
LX              equ     BX0+6           ; the list
LY              equ     BY0+16
LROWS           equ     6
LRH             equ     12
BTY0            equ     BY1-14          ; the buttons (the manager's)
BTY1            equ     BY1-4

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     0
mod_name        fcs     "User Manager"

; "TW": the window (rows, x), for tools/svcheck.py
                fcc     "TW"
                fcb     BY1+8,BY0
                fdb     BX0,BX1+8

da_start        lda     utilCmd
                clr     utilCmd         ; (not left for the next accessory)
                clr     daReply
                cmpa    #UC_START
                bne     ds_m
                inc     u_boot,pcr
ds_m            lda     curDrive        ; (the drive as it was, at the end)
                sta     u_drv,pcr
                lda     sysDrv          ; a floppy system: no registry
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                bne     ds_r
                tst     u_boot,pcr      ; (at start-up: nothing to do)
                bne     ds_x
                leax    dlg_noreg,pcr
                lbsr    msg
                bra     ds_x
ds_r            lbsr    load
                tst     u_boot,pcr
                bne     ds_boot
                clr     u_sel,pcr
ds_um           leax    dlg_um,pcr      ; the User Manager (its buttons close
                stx     <r0             ;   it, their own box comes, and it
                jsr     DoDlgBox        ;   opens again: boxes don't nest)
                lda     <r0L
                cmpa    #UA_ADD
                blo     ds_x
                cmpa    #UA_ADD+2
                bhi     ds_x
                ldb     u_sel,pcr       ; (the chosen one, kept)
                cmpa    #UA_ADD
                bne     ds_a1
                lbsr    do_add
                bra     ds_um
ds_a1           cmpa    #UA_ADD+1
                bne     ds_a2
                lbsr    do_adm
                bra     ds_um
ds_a2           lbsr    do_del
                bra     ds_um
ds_boot         lda     nu,pcr          ; start-up
                bne     dsb_1
                lbsr    first           ; no account: the first one
                bra     ds_x
dsb_1           cmpa    #1
                bne     dsb_2
                lda     u_id,pcr        ; one: signed in
                lbsr    signin
                bra     ds_x
dsb_2           leax    dlg_um,pcr      ; two or more: the sign-in box
                stx     <r0             ;   (the registry written after it
                jsr     DoDlgBox        ;   has closed: no module loaded
                lda     u_sel,pcr       ;   while it is open)
                leax    u_id,pcr
                lda     a,x
                lbsr    signin
ds_x            lda     u_drv,pcr
                jsr     SetDevice
                jmp     RstrAppl

; msg: X = a box (OK only) shown
msg             stx     <r0
                jmp     DoDlgBox

;----------------------------------------------------------------------
; load: Users/1-9 read into the table: u_id (number), u_fl (flags) and
; the list's text (the name, " (admin)" after an admin's), nu of them
;----------------------------------------------------------------------
load            clr     nu,pcr
                lda     #'1
                sta     k_num,pcr
ld_l            leax    k_user,pcr
                leay    u_val,pcr
                ldb     #NLEN+2
                IO      IO_RGET
                bcs     ld_n
                lda     nu,pcr          ; this one's row
                leax    u_id,pcr
                ldb     k_num,pcr
                subb    #'0
                stb     a,x
                leax    u_fl,pcr
                ldb     u_val,pcr
                stb     a,x
                lbsr    row_at          ; X = its text
                leay    u_val+1,pcr
                ldb     #NLEN
ld_c            lda     ,y+
                beq     ld_e
                sta     ,x+
                decb
                bne     ld_c
ld_e            lda     u_val,pcr
                bita    #UF_ADMIN
                beq     ld_z
                leay    s_adm,pcr
ld_a            lda     ,y+
                sta     ,x+
                bne     ld_a
                leax    -1,x
ld_z            clr     ,x
                inc     nu,pcr
ld_n            inc     k_num,pcr
                lda     k_num,pcr
                cmpa    #'1+NU
                blo     ld_l
                rts

; row_at: A = a row -> X = its text
row_at          pshs    a,b
                ldb     #ESZ
                mul
                leax    u_txt,pcr
                leax    d,x
                puls    a,b,pc

; admins: -> A = how many admins
admins          clra
                clrb
                leax    u_fl,pcr
ad_l            cmpb    nu,pcr
                bhs     ad_x
                pshs    a
                lda     b,x
                bita    #UF_ADMIN
                puls    a
                beq     ad_n
                inca
ad_n            incb
                bra     ad_l
ad_x            rts

;----------------------------------------------------------------------
; first: the first account (start-up, none there): its name asked; an
; admin; its home made; signed in. No name typed: "User".
;----------------------------------------------------------------------
first           clr     u_name,pcr
                leax    u_name,pcr
                stx     <a2
                leax    dlg_first,pcr
                stx     <r0
                jsr     DoDlgBox
                tst     u_name,pcr
                bne     fi_n
                leax    s_dflt,pcr
                leay    u_name,pcr
fi_c            lda     ,x+
                sta     ,y+
                bne     fi_c
fi_n            lda     #1              ; Users/1, an admin
                ldb     #UF_ADMIN
                lbsr    store
                bcs     fi_x
                lbsr    mkhome
                lda     #1
                lbra    signin
fi_x            rts

; store: A = the account's number, B = its flags, u_name its name: put in
; the registry. Carry set: not written.
store           adda    #'0
                sta     k_num,pcr
                stb     u_val,pcr
                leax    u_name,pcr
                leay    u_val+1,pcr
                ldb     #1
st_c            incb
                lda     ,x+
                sta     ,y+
                bne     st_c
                leax    k_user,pcr
                leay    u_val,pcr
                IO      IO_RSET
                rts

; signin: A = the account's number: "Session/User"
signin          sta     u_val,pcr
                leax    k_sess,pcr
                leay    u_val,pcr
                ldb     #1
                IO      IO_RSET
                rts

; cur: -> A = the signed-in account's number (0: none known)
cur             leax    k_sess,pcr
                leay    u_val,pcr
                ldb     #1
                IO      IO_RGET
                lda     u_val,pcr
                bcc     cu_x
                clra
cu_x            rts

;----------------------------------------------------------------------
; mkhome: u_name's home on the system drive: USER/<name>, and in it
; Documents, Pictures and Downloads (a name already there: kept)
;----------------------------------------------------------------------
mkhome          lda     sysDrv
                jsr     SetDevice
                jsr     OpenDisk
                bcs     mh_x
                jsr     GetCurDir
                std     u_cd,pcr
                ldd     #0
                jsr     SetCurDir
                leax    s_user,pcr      ; USER (made if it is not there)
                bsr     mh_in
                bcs     mh_r
                leax    u_name,pcr
                bsr     mh_in
                bcs     mh_r
                leax    s_doc,pcr
                bsr     mh_mk
                leax    s_pic,pcr
                bsr     mh_mk
                leax    s_dl,pcr
                bsr     mh_mk
mh_r            ldd     u_cd,pcr
                jmp     SetCurDir
mh_x            rts
; mh_mk: X = a name: a folder made here
mh_mk           stx     <r0
                jmp     MakeDir
; mh_in: X = a name: the folder made here if missing, and gone into.
; Carry set: neither.
mh_in           pshs    x
                stx     <r0
                jsr     MakeDir         ; (NAME_EXISTS: there already)
                puls    x
                stx     <r6
                jsr     FindFile
                bcs     mi_x
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     mi_no
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                andcc   #~1
mi_x            rts
mi_no           orcc    #1
                rts

;----------------------------------------------------------------------
; the box: the User Manager, or (u_boot) the sign-in box
;----------------------------------------------------------------------
dlg_um          fcb     1               ; shadow
                fcb     BY0,BY1
                fdb     BX0,BX1
                fcb     DB_USR_ROUTINE
                fdb     um_draw
                fcb     DBOPVEC
                fdb     um_click
                fcb     0

um_draw         ldd     #BY1*256+BY0
                std     ui_rec+UR_B,pcr
                ldd     #BX0
                std     ui_rec+UR_L,pcr
                ldd     #BX1
                std     ui_rec+UR_R,pcr
                leax    s_title,pcr
                tst     u_boot,pcr
                beq     ud_t
                leax    s_signin,pcr
ud_t            UI      UI_TITLE
                ldd     #LX             ; the list
                std     ui_lst+UL_X,pcr
                lda     #LY
                sta     ui_lst+UL_Y,pcr
                ldd     #(BX1-BX0-12)*256+LROWS
                std     ui_lst+UL_W,pcr
                lda     #LRH
                sta     ui_lst+UL_RH,pcr
                leax    u_txt,pcr
                stx     ui_lst+UL_TAB,pcr
                lda     #ESZ
                sta     ui_lst+UL_ESZ,pcr
                lda     nu,pcr
                sta     ui_lst+UL_CNT,pcr
                clr     ui_lst+UL_FLG,pcr
                clr     ui_lst+UL_TOP,pcr
                lda     u_sel,pcr       ; (the one chosen before)
                cmpa    nu,pcr
                blo     ud_s
                clra
ud_s            sta     ui_lst+UL_SEL,pcr
                tst     nu,pcr
                bne     ud_l
                dec     ui_lst+UL_SEL,pcr
ud_l            UIL     UI_LIST
                leax    um_key,pcr      ; the keys: this box's own
                stx     keyVector
                tst     u_boot,pcr
                beq     ud_b
                leax    s_pick,pcr      ; sign-in: the line under the list
                stx     <r0
                ldd     #BX0+6
                std     <r11
                lda     #BY1-6
                sta     <r1H
                jmp     PutString
ud_b            clr     u_bi,pcr        ; the manager: its three buttons
ud_bl           lda     u_bi,pcr
                lbsr    btn_at
                leax    s_b0,pcr        ; its label
                ldb     u_bi,pcr
                beq     ud_bt
                leax    s_b1,pcr
                decb
                beq     ud_bt
                leax    s_b2,pcr
ud_bt           clrb
                UI      UI_LBTN
                inc     u_bi,pcr
                lda     u_bi,pcr
                cmpa    #3
                blo     ud_bl
                rts

; btn_at: A = a button (0 Add, 1 Admin, 2 Delete): r2-r4 set to it
btn_at          ldb     #BTY0
                stb     <r2L
                ldb     #BTY1
                stb     <r2H
                ldb     #48
                mul
                addd    #BX0+6
                std     <r3
                addd    #44
                std     <r4
                rts

; a click: the close box (the manager) ends it; on the list: an account
; chosen; a second click on it (sign-in): signed in; a button
um_click        tst     <mouseData
                bmi     uc_rel
                tst     u_boot,pcr
                bne     uc_1
                UI      UI_INCLOSE
                bcc     uc_1
                lbra    um_end
uc_1            UIL     UI_LHIT
                cmpa    #1
                bne     uc_b
                cmpb    ui_lst+UL_SEL,pcr
                beq     uc_twice
                tfr     b,a
                UIL     UI_LSEL
uc_x            rts
uc_rel          UIL     UI_LHIT         ; (a release: the thumb let go)
                rts
uc_twice        tst     u_boot,pcr
                beq     uc_x
                lbra    um_go
uc_b            tst     u_boot,pcr      ; the manager's buttons
                bne     uc_x
                clr     u_bi,pcr
uc_bl           lda     u_bi,pcr
                bsr     btn_at
                UI      UI_INRECT
                bcs     uc_hit
                inc     u_bi,pcr
                lda     u_bi,pcr
                cmpa    #3
                blo     uc_bl
                rts
uc_hit          lda     ui_lst+UL_SEL,pcr
                sta     u_sel,pcr
                lda     u_bi,pcr
                adda    #UA_ADD
                sta     sysDBData
                jmp     RstrFrmDialogue

um_key          lda     keyData
                anda    #$7F
                cmpa    #KEY_DOWN
                beq     uk_d
                cmpa    #KEY_UP
                beq     uk_u
                cmpa    #CR
                beq     uk_cr
                tst     u_boot,pcr      ; (sign-in: no way out but a name)
                bne     uk_x
                cmpa    #KEY_STOP
                beq     um_end
                cmpa    #KEY_ESC
                beq     um_end
uk_x            rts
uk_d            lda     ui_lst+UL_SEL,pcr
                inca
                cmpa    nu,pcr
                bhs     uk_x
                UIL     UI_LSEL
                rts
uk_u            lda     ui_lst+UL_SEL,pcr
                beq     uk_x
                bmi     uk_x
                deca
                UIL     UI_LSEL
                rts
uk_cr           tst     u_boot,pcr
                beq     uk_x
um_go           lda     ui_lst+UL_SEL,pcr ; sign-in: the chosen account
                bmi     uk_x
                sta     u_sel,pcr
um_end          lda     #CANCEL
                sta     sysDBData
                jmp     RstrFrmDialogue

; do_add: a new account: its name asked, a standard user, its home made
do_add          lda     nu,pcr
                cmpa    #NU
                bhs     da_full
                lda     #1              ; the first free number
                sta     u_bi,pcr
da_f            lda     u_bi,pcr
                leax    u_id,pcr
                ldb     nu,pcr
da_s            decb
                bmi     da_free
                cmpa    b,x
                bne     da_s
                inc     u_bi,pcr
                bra     da_f
da_free         clr     u_name,pcr
                leax    u_name,pcr
                stx     <a2
                leax    dlg_add,pcr
                lbsr    sub_box
                lda     <r0L
                cmpa    #CANCEL
                beq     da_x
                tst     u_name,pcr
                beq     da_x
                lbsr    name_used
                bcs     da_dup
                lda     u_bi,pcr
                clrb                    ; a standard user
                lbsr    store
                bcs     da_err
                lbsr    mkhome
                lbsr    load            ; the list again
da_x            rts
da_full         leax    dlg_full,pcr
                bra     da_m
da_dup          leax    dlg_dup,pcr
                bra     da_m
da_err          leax    dlg_err,pcr
da_m            lbra    sub_box

; do_adm: the chosen account: admin <-> standard (at least one admin)
do_adm          lbsr    chosen
                bcs     dm_x
                leax    u_fl,pcr
                ldb     a,x
                bitb    #UF_ADMIN
                beq     dm_set
                pshs    a,b
                lbsr    admins
                cmpa    #2
                puls    a,b
                blo     dm_last
dm_set          eorb    #UF_ADMIN
                pshs    b
                lbsr    get_name        ; u_name = its name
                leax    u_id,pcr
                lda     a,x
                puls    b
                lbsr    store
                bcs     dm_err
                lbra    load
dm_last         leax    dlg_last,pcr
                bra     dm_m
dm_err          leax    dlg_err,pcr
dm_m            lbra    sub_box
dm_x            rts

; do_del: the chosen account taken out (not the signed-in one, not the
; last admin), after a yes; its home kept
do_del          lbsr    chosen
                bcs     dm_x
                sta     u_bi,pcr
                leax    u_id,pcr
                ldb     a,x
                pshs    b
                lbsr    cur
                cmpa    ,s+
                beq     dd_me
                lda     u_bi,pcr
                leax    u_fl,pcr
                ldb     a,x
                bitb    #UF_ADMIN
                beq     dd_ok
                lbsr    admins
                cmpa    #2
                blo     dd_last
dd_ok           leax    dlg_del,pcr
                lbsr    sub_box
                lda     <r0L
                cmpa    #YES
                bne     dd_x
                lda     u_bi,pcr
                leax    u_id,pcr
                lda     a,x
                adda    #'0
                sta     k_num,pcr
                leax    k_user,pcr
                IO      IO_RDEL
                lbsr    load
dd_x            rts
dd_me           leax    dlg_me,pcr
                bra     dd_m
dd_last         leax    dlg_last,pcr
dd_m            lbra    sub_box

; chosen: -> A = the chosen row; carry set if none
chosen          lda     u_sel,pcr
                bmi     ch_no
                cmpa    nu,pcr
                bhs     ch_no
                andcc   #~1
                rts
ch_no           orcc    #1
                rts

; get_name: A = a row -> u_name = its account's name (A kept)
get_name        pshs    a
                lbsr    row_at
                leay    u_name,pcr
                ldb     #NLEN
gn_l            lda     ,x+
                cmpa    #' '            ; (the name ends at " (admin)")
                bne     gn_s
                lda     ,x
                cmpa    #'(
                beq     gn_e
                lda     #' '
gn_s            tsta
                beq     gn_e
                sta     ,y+
                decb
                bne     gn_l
gn_e            clr     ,y
                puls    a,pc

; name_used: carry set if u_name is an account's already (any case)
name_used       clr     u_bj,pcr
nu_l            lda     u_bj,pcr
                cmpa    nu,pcr
                bhs     nu_no
                lbsr    row_at
                leay    u_name,pcr
nu_c            lda     ,y+
                beq     nu_end
                bsr     upper
                pshs    a
                lda     ,x+
                bsr     upper
                cmpa    ,s+
                beq     nu_c
nu_n            inc     u_bj,pcr
                bra     nu_l
nu_end          lda     ,x              ; the row's name ends here too
                beq     nu_yes
                cmpa    #' '
                bne     nu_n
nu_yes          orcc    #1
                rts
nu_no           andcc   #~1
                rts
upper           cmpa    #'a
                blo     up_x
                cmpa    #'z
                bhi     up_x
                suba    #$20
up_x            rts

; sub_box: X = a box shown over this one (the manager drawn again after)
sub_box         stx     <r0
                jmp     DoDlgBox

;----------------------------------------------------------------------
; the boxes and texts
;----------------------------------------------------------------------
dlg_first       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,16
                fdb     s_wel1
                fcb     DBTXTSTR,16,28
                fdb     s_wel2
                fcb     DBTXTSTR,16,40
                fdb     s_wel3
                fcb     DBGETSTRING,16,52
                fcb     a2,NLEN
                fcb     OK,17,72
                fcb     0
dlg_add         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_new
                fcb     DBGETSTRING,16,34
                fcb     a2,NLEN
                fcb     OK,1,72
                fcb     CANCEL,17,72
                fcb     0
dlg_del         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_del1
                fcb     DBTXTSTR,16,34
                fdb     s_del2
                fcb     YES,1,72
                fcb     NO,17,72
                fcb     0
dlg_noreg       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_nr1
                fcb     DBTXTSTR,16,32
                fdb     s_nr2
                fcb     DBTXTSTR,16,44
                fdb     s_nr3
                fcb     OK,17,72
                fcb     0
dlg_full        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_full
                fcb     OK,17,72
                fcb     0
dlg_dup         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_dup
                fcb     OK,17,72
                fcb     0
dlg_last        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_last1
                fcb     DBTXTSTR,16,36
                fdb     s_last2
                fcb     OK,17,72
                fcb     0
dlg_me          fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_me1
                fcb     DBTXTSTR,16,36
                fdb     s_me2
                fcb     OK,17,72
                fcb     0
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_err
                fcb     OK,17,72
                fcb     0

s_title         fcn     "User Manager"
s_signin        fcn     "Sign in"
s_pick          fcn     "Double-click your name."
s_wel1          fcn     "Welcome to TIGER."
s_wel2          fcn     "Create your user account."
s_wel3          fcn     "Enter your name:"
s_new           fcn     "New account name:"
s_del1          fcn     "Delete this account?"
s_del2          fcn     "Its home folder is kept."
s_nr1           fcn     "User accounts require a"
s_nr2           fcn     "hard drive, SD card or"
s_nr3           fcn     "DriveWire system drive."
s_full          fcn     "The limit is 9 accounts."
s_dup           fcn     "That name is in use."
s_last1         fcn     "At least one administrator"
s_last2         fcn     "account is required."
s_me1           fcn     "The account in use"
s_me2           fcn     "cannot be deleted."
s_err           fcn     "Account not saved."
s_adm           fcn     " (admin)"
s_dflt          fcn     "User"
s_user          fcn     "USER"
s_doc           fcn     "Documents"
s_pic           fcn     "Pictures"
s_dl            fcn     "Downloads"
s_b0            fcn     "Add"
s_b1            fcn     "Admin"
s_b2            fcn     "Delete"
k_user          fcc     "Users/"
k_num           fcb     '1,0
k_sess          fcn     "Session/User"

u_boot          fcb     0
u_drv           fcb     0
u_cd            fdb     0
u_bi            fcb     0
u_bj            fcb     0
u_sel           fcb     0
nu              fcb     0
u_id            zmb     NU
u_fl            zmb     NU
u_name          zmb     NLEN+1
u_val           zmb     NLEN+3
u_txt           zmb     NU*ESZ
ui_rec          zmb     UR_SIZE
ui_lst          zmb     UL_SIZE

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
