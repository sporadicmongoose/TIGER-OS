; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; diskutil.asm - disk > utilities: Disk Utilities (2026-11-11:
; the disk menu's tools fold into one program), an icon for each: rename,
; copy, verify, format, for the disk in the deskTop's drive (utilDrive).
; A desk accessory kept as a SYSTEM file, as Settings. Each tool is its
; own SYSTEM file, read when chosen (so a 64K machine holds one at a
; time): its name in utilName and daReply set, 1: a desk accessory, 2: an
; application; the deskTop runs it when this box has closed.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"
                include "devtab.inc"    ; (0.740) sname.inc

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     16
mod_name        fcs     "Disk Utilities"

; "TW": 8 pixels in the box's corner kept while it is open (as Settings)
                fcc     "TW"
                fcb     191,191
                fdb     0,7

da_start        clr     daReply
                clr     utilCmd
                lda     utilDrive       ; "For the disk in FD0:" (0.740:
                leax    s_drv,pcr       ;   the device's name)
                leay    s_drv0,pcr
                leau    s_drvl,pcr
                lbsr    sn_msg
                leax    dlg_du,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L            ; an icon: its tool's name
                suba    #DU_RENAME
                cmpa    #6
                bhs     du_x
                leax    du_kind,pcr
                ldb     a,x
                pshs    b
                leax    du_names,pcr
                tsta
                beq     du_c
du_n            tst     ,x+
                bne     du_n
                deca
                bne     du_n
du_c            ldu     #utilName
du_l            lda     ,x+
                sta     ,u+
                bne     du_l
                puls    b
                stb     daReply
du_x            jmp     RstrAppl

DU_RENAME       equ     $21             ; what the icons answer, in the
DU_COPY         equ     $22             ;   order of du_names
DU_VERIFY       equ     $23
DU_FORMAT       equ     $24
DU_RSDOS        equ     $25             ; (0.678) RS-DOS Disk
DU_PARTS        equ     $26             ; (0.750) Partitions
du_go1          lda     #DU_RENAME
                bra     du_ret
du_go2          lda     #DU_COPY
                bra     du_ret
du_go3          lda     #DU_VERIFY
                bra     du_ret
du_go4          lda     #DU_FORMAT
                bra     du_ret
du_go5          lda     #DU_RSDOS
                bra     du_ret
du_go6          lda     #DU_PARTS
du_ret          sta     sysDBData
                jmp     RstrFrmDialogue
du_names        fcn     "Rename Disk"
                fcn     "Disk Copy"
                fcn     "Verify Disk"
                fcn     "Format"
                fcn     "RS-DOS Disk"
                fcn     "Partitions"    ; (0.750)
du_kind         fcb     1,2,1,2,1,2     ; accessory, application

DB_B            equ     140             ; the box's bottom (0.750: two rows)
dlg_du          fcb     1               ; shadow; the box (a row of four)
                fcb     24,DB_B
                fdb     16,239          ; (0.678: five)
                fcb     DB_USR_ROUTINE  ; (the title bar and close box, as
                fdb     du_draw         ;   Settings: no OK)
                fcb     DBOPVEC
                fdb     du_click
                fcb     DBUSRICON,2,18
                fdb     du_ic1
                fcb     DBTXTSTR,13,48
                fdb     s_rename
                fcb     DBUSRICON,7,18
                fdb     du_ic2
                fcb     DBTXTSTR,57,48
                fdb     s_copy
                fcb     DBUSRICON,12,18
                fdb     du_ic3
                fcb     DBTXTSTR,94,48
                fdb     s_verify
                fcb     DBUSRICON,17,18
                fdb     du_ic4
                fcb     DBTXTSTR,132,48
                fdb     s_format
                fcb     DBUSRICON,22,18
                fdb     du_ic5
                fcb     DBTXTSTR,171,48
                fdb     s_rsdos
                fcb     DBUSRICON,2,54  ; (0.750) the second row
                fdb     du_ic6
                fcb     DBTXTSTR,4,84
                fdb     s_parts
                fcb     DBTXTSTR,8,102
                fdb     s_drv
                fcb     DBTXTSTR,108,102
                fdb     s_drvl
                fcb     0
du_ic1          fdb     dt_ic_durename
                fcb     0,0,3,21
                fdb     du_go1
du_ic2          fdb     dt_ic_ducopy
                fcb     0,0,3,21
                fdb     du_go2
du_ic3          fdb     dt_ic_duverify
                fcb     0,0,3,21
                fdb     du_go3
du_ic4          fdb     dt_ic_duformat
                fcb     0,0,3,21
                fdb     du_go4
du_ic5          fdb     dt_ic_dursdos
                fcb     0,0,3,21
                fdb     du_go5
du_ic6          fdb     dt_ic_duparts
                fcb     0,0,3,21
                fdb     du_go6
s_du_title      fcn     "Disk Utilities"
du_draw         ldd     #DB_B*256+24
                std     ui_rec+UR_B,pcr
                ldd     #16
                std     ui_rec+UR_L,pcr
                ldd     #239
                std     ui_rec+UR_R,pcr
                leax    s_du_title,pcr
                UI      UI_TITLE
                rts
du_click        tst     <mouseData      ; the close box: nothing chosen
                bmi     duc_x
                UI      UI_INCLOSE
                bcc     duc_x
                lda     #CANCEL
                sta     sysDBData
                jmp     RstrFrmDialogue
duc_x           rts
ui_rec          zmb     UR_SIZE
s_rename        fcn     "Rename"
s_copy          fcn     "Copy"
s_verify        fcn     "Verify"
s_format        fcn     "Format"
s_rsdos         fcn     "RS-DOS"
s_parts         fcn     "Partitions"
s_drv           zmb     28              ; (0.740: built, sn_msg)
s_drv0          fcn     "For the disk in "
s_drvl          fcb     0               ; (the second line: none now)
                include "sname.inc"
                include "duicons.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
