; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; computer.asm - "Computer" (2026-12-30): what this machine has, in one window:
; its drives with their disks' whole names (the desk has room for the device's
; only, if the name is long) and its other devices. A SYSTEM accessory, opened
; from the TIGER menu.
;
; A click chooses, a second one opens; the arrows, ENTER and BREAK as well. A
; drive: daReply 5 and the drive in utilDrive, and the deskTop opens it when
; this has closed. A device: its page in Settings (daReply 1, utilName).
;
; An empty floppy drive takes long to answer, so a floppy is only looked at when
; a disk was read in it before (DF_MEDIA) or TIGER runs from it.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"    ; (dv_tab)
                include "uilib.inc"
                include "devtab.inc"

BX0             equ     4               ; the box
BX1             equ     243
BY0             equ     22
BY1             equ     145
CELL            equ     48              ; a place's width; 5 in a row
COL0            equ     2               ; the first icon's byte column
CX0             equ     COL0*8+12       ; the first place's middle
DY              equ     BY0+25          ; the drives' icons
VY              equ     DY+54           ; the devices' icons
NDEV            equ     5               ; devices shown
DRV_FLG         equ     22              ; drvif.inc's DV_FLAGS, DVF_MOVED
DRV_MOVED       equ     4

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     16
mod_name        fcs     "Computer"

                fcc     "TW"            ; (rows, x: for tools/svcheck.py)
                fcb     BY1+1,BY0
                fdb     BX0,BX1+1

da_start        clr     daReply
                lda     utilDrive
                sta     o_drv,pcr
                bsr     names
                leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     RstrAppl

; the drives there are: n_drv, their numbers and their disks' names
names           clr     n_drv,pcr
                clrb
nm_1            cmpb    numDrives
                bhs     nm_x
                cmpb    #4
                bhs     nm_x
                pshs    b
                lbsr    hidden
                bcs     nm_n
                ldb     n_drv,pcr
                leax    drv,pcr
                lda     ,s
                sta     b,x
                lda     #17
                mul
                leax    nam,pcr
                leax    d,x
                clr     ,x
                inc     n_drv,pcr
                pshs    x
                ldb     2,s
                bsr     look
                puls    x
                bcs     nm_n
                bsr     name
nm_n            puls    b
                incb
                bra     nm_1
nm_x            lda     o_drv,pcr
                jmp     SetDevice

; B = a drive: its disk opened; carry set: not looked at, or none
look            ldx     #driveType
                lda     b,x
                anda    #DRV_KIND
                bne     lk_go
                cmpb    sysDrv
                beq     lk_go
                lbsr    desc            ; a floppy: only if one was read before
                bcs     lk_x
                lda     DE_FLAGS,y
                bita    #DF_MEDIA
                bne     lk_go
                orcc    #1
lk_x            rts
lk_go           tfr     b,a
                jsr     SetDevice
                bcs     lk_x
                jsr     GetCurDir       ; (its folder stays the current one)
                pshs    d
                jsr     OpenDisk
                pshs    cc
                ldd     1,s
                jsr     SetCurDir
                puls    cc
                leas    2,s
                rts

; the open disk's name to X
name            pshs    x
                leax    dkptr,pcr
                jsr     GetPtrCurDkNm
                ldx     dkptr,pcr
                puls    u
                ldb     #16
na_1            lda     ,x+
                beq     na_e
                cmpa    #$A0
                beq     na_e
                sta     ,u+
                decb
                bne     na_1
na_e            clr     ,u
                rts

; B = a drive -> Y = its device's descriptor; carry set: none. B kept
desc            lda     devTab
                beq     de_no
                pshs    b
                clrb
                tfr     d,y
                leay    DTH_SIZE,y
                lda     #DEV_MAX
de_1            ldb     DE_KIND,y
                cmpb    #DK_DISK
                bne     de_n
                ldb     DE_UNIT,y
                cmpb    ,s
                beq     de_f
de_n            leay    DEV_SIZE,y
                deca
                bne     de_1
                puls    b
de_no           orcc    #1
                rts
de_f            andcc   #$FE
                puls    b,pc

; B = a drive -> carry set: a floppy's letter with no driver (as the deskTop's
; dt_dhid). B kept
hidden          ldx     #driveType
                lda     b,x
                anda    #DRV_KIND
                bne     hi_ok
                ldx     #dv_tab
                abx
                abx
                ldx     ,x
                lda     DRV_FLG,x
                bita    #DRV_MOVED
                beq     hi_ok
                orcc    #1
                rts
hi_ok           andcc   #$FE
                rts

;----------------------------------------------------------------------
; the window
;----------------------------------------------------------------------
dlg             fcb     1               ; shadow
                fcb     BY0,BY1
                fdb     BX0,BX1
                fcb     DB_USR_ROUTINE
                fdb     draw
                fcb     DBOPVEC
                fdb     click
                fcb     0

draw            ldd     #BY1*256+BY0
                std     ui_rec+UR_B,pcr
                ldd     #BX0
                std     ui_rec+UR_L,pcr
                ldd     #BX1
                std     ui_rec+UR_R,pcr
                leax    s_title,pcr
                UI      UI_TITLE
                leax    s_drives,pcr
                lda     #DY-4
                bsr     head
                leax    s_devs,pcr
                lda     #VY-4
                bsr     head
                lda     #$FF
                sta     sel,pcr
                clra
dr_1            pshs    a
                bsr     exists
                bcs     dr_n
                lbsr    place
dr_n            puls    a
                inca
                cmpa    #5+NDEV
                blo     dr_1
                UI      UI_STATUS
                lbsr    status
                ldd     keyVector
                std     old_key,pcr
                leax    key,pcr
                stx     keyVector
                rts

; X = a heading, A = its base line: a dotted rule to the right of it
head            sta     <r1H
                pshs    a
                ldd     #BX0+7
                std     <r11
                stx     <r0
                jsr     PutString
                ldd     <r11
                addd    #5
                std     <r3
                ldd     #BX1-8
                std     <r4
                puls    a
                suba    #3
                sta     <r11L
                lda     #$AA
                jmp     HorizontalLine

; A = a place (0-4 the drives, 5-9 the devices) -> carry set: nothing there
exists          cmpa    #5
                lbhs    hi_ok
                cmpa    n_drv,pcr
                lblo    hi_ok
                orcc    #1
                rts

; A = a place: its icon and its two lines
place           sta     p_no,pcr
                lbsr    where
                lda     p_no,pcr        ; the icon
                suba    #5
                bhs     pl_dev
                adda    #5
                leax    drv,pcr
                ldb     a,x
                ldx     #driveType
                ldb     b,x
                leax    dt_ic_drive,pcr ; 5 1/4", 3 1/2", a hard drive
                bitb    #DRV_35IN
                beq     pl_1
                leax    dt_ic_d35,pcr
pl_1            andb    #DRV_KIND
                cmpb    #DRK_IDE
                blo     pl_ic
                leax    dt_ic_hdd,pcr
                bra     pl_ic
pl_dev          leax    icons,pcr
                asla
                ldd     a,x
                leax    icons,pcr
                leax    d,x
pl_ic           stx     <r0
                lda     p_col,pcr
                ldb     p_y,pcr
                sta     <r1L
                stb     <r1H
                ldd     #3*256+21
                sta     <r2L
                stb     <r2H
                jsr     BitmapUp
                clrb
; B not 0: the name's pill black (chosen). p_no, p_col, p_y
labels          stb     p_rev,pcr
                lbsr    small
                lbsr    text            ; X = the name, Y = the device's
                pshs    y
                lbsr    fit
                lda     p_y,pcr
                adda    #30
                ldb     p_rev,pcr
                bsr     label
                puls    x
                cmpx    #0
                beq     lb_x
                lda     p_y,pcr         ; (below it by the letters' height)
                adda    #31
                adda    <curHeight
                clrb
                bsr     label
lb_x            jmp     UseSystemFont

; A = a place -> p_col, p_y, p_cx
where           ldb     #DY
                suba    #5
                bhs     wh_1
                adda    #5
                bra     wh_2
wh_1            ldb     #VY
wh_2            stb     p_y,pcr
                pshs    a
                ldb     #CELL/8
                mul
                addb    #COL0
                stb     p_col,pcr
                puls    a
                ldb     #CELL
                mul
                addd    #CX0
                std     p_cx,pcr
                rts

; X = a text, A = its base line, B = white on black if not 0: in the middle
; of the place, its box cleared
label           sta     <r1H
                pshs    b,x
                bsr     width
                tstb
                beq     la_x
                lsrb
                negb
                sex
                addd    p_cx,pcr
                std     <r11
                pshs    d               ; the box: 1 dot more each way
                subd    #1
                std     <r3
                lda     <r1H
                suba    <baselineOffset
                deca
                sta     <r2L
                adda    <curHeight
                inca
                sta     <r2H
                ldx     3,s
                bsr     width
                clra
                addd    ,s
                std     <r4
                lda     2,s             ; (pattern 0 white, 1 black)
                beq     la_1
                lda     #1
la_1            jsr     SetPattern
                jsr     Rectangle
                puls    d
                std     <r11
                ldd     1,s
                std     <r0
                tst     ,s
                beq     la_2
                lda     #SET_REVERSE
                sta     <currentMode
la_2            jsr     PutString
                clr     <currentMode
la_x            puls    b,x,pc

; X = a text -> B = its width in dots (255 at most). X, Y, U kept
width           pshs    x,y,u
                clr     ,-s
wi_1            lda     ,x+
                beq     wi_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                adda    ,s
                bcs     wi_f
                sta     ,s
                bra     wi_1
wi_f            lda     #255
                sta     ,s
wi_x            puls    b
                puls    x,y,u,pc

; X = a name -> X = buf: cut to its place, "..." after it
fit             leau    buf,pcr
fi_1            lda     ,x+
                sta     ,u+
                bne     fi_1
                leau    -1,u
                leax    buf,pcr
                bsr     width
                cmpb    #CELL-3
                bls     fi_x
fi_2            clr     ,-u
                bsr     width
                cmpb    #CELL-9
                bhi     fi_2
                ldd     #'.*256+'.
                std     ,u++
                sta     ,u+
                clr     ,u
fi_x            rts

; p_no -> X = its name, Y = its device's name or 0
text            lda     p_no,pcr
                suba    #5
                bhs     te_dev
                adda    #5
                leax    drv,pcr
                ldb     a,x
                pshs    a
                leax    dev,pcr
                lbsr    devname
                puls    a
                ldb     #17
                mul
                leax    nam,pcr
                leax    d,x
                leay    dev,pcr
                tst     ,x
                bne     te_x
                tfr     y,x             ; (no name known: the device's alone)
                ldy     #0
te_x            rts
te_dev          leax    s_dn,pcr
te_1            tsta
                beq     te_2
                tst     ,x+
                bne     te_1
                deca
                bra     te_1
te_2            ldy     #0
                rts

; B = a drive: "HD0:" to X
devname         lbsr    desc
                bcs     dn_l
                leay    DE_SNAME,y
dn_1            lda     ,y+
                sta     ,x+
                bne     dn_1
                leax    -1,x
                bra     dn_2
dn_l            addb    #'A
                stb     ,x+
dn_2            ldd     #':*256
                std     ,x
                rts

; the names' font, as on the desk: Display's "Icon names"
small           tst     vidCfg+3
                bne     sm_1
                jmp     UseSystemFont   ; (no branch: the module moves)
sm_1            equ     *
                leax    tiger5_rec,pcr
                stx     <r0
                jmp     LoadCharSet

; the line at the foot: the whole name of what is chosen, or how it is done
status          UI      UI_STCLR
                lda     sel,pcr
                bmi     st_no
                sta     p_no,pcr
                lbsr    text
                pshs    y
                stx     <r0
                bsr     st_at
                jsr     PutString
                puls    x
                cmpx    #0
                beq     st_x
                pshs    x
                ldd     <r11
                addd    #6
                std     <r11
                puls    x
                stx     <r0
                jmp     PutString
st_no           leax    s_how,pcr
                stx     <r0
                bsr     st_at
                jmp     PutString
st_at           ldd     #BX0+7
                std     <r11
                lda     #BY1-3
                sta     <r1H
st_x            rts

;----------------------------------------------------------------------
; the button and the keys
;----------------------------------------------------------------------
click           tst     <mouseData
                bmi     cl_x
                UI      UI_INCLOSE
                bcc     cl_1
quit            lda     #CANCEL
qu_1            sta     sysDBData
                jmp     RstrFrmDialogue
cl_1            clra                    ; which place?
cl_2            pshs    a
                lbsr    exists
                bcs     cl_n
                sta     p_no,pcr
                lbsr    where
                ldd     <mouseXPos
                subd    p_cx,pcr
                addd    #CELL/2
                cmpd    #CELL
                bhs     cl_n
                lda     <mouseYPos
                suba    p_y,pcr
                cmpa    #40
                blo     cl_hit
cl_n            puls    a
                inca
                cmpa    #5+NDEV
                blo     cl_2
cl_x            rts
cl_hit          puls    a
                cmpa    sel,pcr
                beq     open
; A = a place to choose
choose          pshs    a
                lda     sel,pcr
                bmi     ch_1
                sta     p_no,pcr        ; the old one white again
                lbsr    where
                clrb
                lbsr    labels
ch_1            puls    a
                sta     sel,pcr
                sta     p_no,pcr
                lbsr    where
                ldb     #1
                lbsr    labels
                lbra    status

open            lda     sel,pcr
                bmi     cl_x
                suba    #5
                bhs     op_dev
                adda    #5
                leax    drv,pcr
                lda     a,x
                sta     utilDrive
                lda     #5              ; (the deskTop opens it)
                bra     op_x
op_dev          leax    s_dp,pcr        ; its page in Settings
op_1            tsta
                beq     op_2
                tst     ,x+
                bne     op_1
                deca
                bra     op_1
op_2            ldu     #utilName
op_3            lda     ,x+
                sta     ,u+
                bne     op_3
                lda     #1
op_x            sta     daReply
                lda     #OK
                lbra    qu_1

key             lda     keyData
                cmpa    #KEY_STOP
                lbeq    quit
                cmpa    #CR
                beq     open
                ldb     sel,pcr
                bpl     ke_1
                ldb     #$FF            ; none yet: the first
                cmpa    #KEY_RIGHT
                beq     ke_r
                cmpa    #KEY_DOWN
                lbne    cl_x
ke_1            cmpa    #KEY_RIGHT
                beq     ke_r
                cmpa    #KEY_LEFT
                beq     ke_l
                cmpa    #KEY_DOWN
                beq     ke_d
                cmpa    #KEY_UP
                lbne    cl_x
                subb    #5              ; up: the drive above, or the last one
                lbmi    cl_x
                cmpb    n_drv,pcr
                blo     ke_x
                ldb     n_drv,pcr
                decb
                bra     ke_x
ke_d            tstb
                bpl     ke_d1
                clrb
                bra     ke_x
ke_d1           cmpb    #5
                bhs     ke_no
                addb    #5
                bra     ke_x
ke_r            incb
                cmpb    n_drv,pcr
                bne     ke_r1
                ldb     #5              ; (from the last drive to the devices)
ke_r1           cmpb    #5+NDEV
                bhs     ke_no
                bra     ke_x
ke_l            decb
                bmi     ke_no
                cmpb    #4
                bne     ke_x
                ldb     n_drv,pcr
                decb
ke_x            tfr     b,a
                lbra    choose
ke_no           rts

s_title         fcn     "Computer"
s_drives        fcn     "Drives"
s_devs          fcn     "Devices"
s_how           fcn     "Click twice to open."
s_dn            fcn     "Screen"        ; the devices' names, then their pages
                fcn     "Keyboard"
                fcn     "Sound"
                fcn     "Printer"
                fcn     "Clock"
s_dp            fcn     "Display"
                fcn     "Keyboard Mouse"
                fcn     "Sound"
                fcn     "Printer"
                fcn     "Clock"
icons           fdb     dt_ic_screen-icons,dt_ic_keyboard-icons,dt_ic_music-icons
                fdb     dt_ic_printer-icons,dt_ic_clock-icons
                include "cpicons.inc"
                include "tiger5.inc"

n_drv           fcb     0
drv             zmb     4               ; the drives shown, by place
nam             zmb     4*17            ;   their disks' names
dev             zmb     8               ; "HD0:"
buf             zmb     20
sel             fcb     $FF             ; chosen, $FF none
o_drv           fcb     0
dkptr           fdb     0
old_key         fdb     0
p_no            fcb     0
p_col           fcb     0
p_y             fcb     0
p_cx            fdb     0
p_rev           fcb     0
ui_rec          zmb     UR_SIZE

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
