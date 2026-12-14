; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fname.asm - "File Name": the deskTop's file > rename, file > duplicate
; and folder > create (0.6, the deskTop split's second part: they ask for a
; name, so they share one accessory kept as a SYSTEM file). The deskTop
; says what to do in utilCmd (1 rename, 2 duplicate, 3 new folder), the
; file in utilName, the drive in utilDrive and the folder its window shows
; in trashLsn (utilDir).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"

FN_RENAME       equ     1
FN_DUP          equ     2
FN_FOLDER       equ     3
utilDir         equ     trashLsn

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     0
mod_name        fcs     "File Name"

; (0.549) "TW" with one byte: nothing of the screen kept for it but its
; dialog boxes' own (the whole screen does not fit the save-under area on a
; 64K CoCo, so the deskTop redrew it when this closed: 2026-11-09)
                fcc     "TW"
                fcb     191,191
                fdb     0,7
da_start        lda     utilDrive       ; the deskTop's drive and folder
                jsr     SetDevice
                ldd     utilDir
                jsr     SetCurDir
                lbcs    fn_err
                leax    buf,pcr         ; the name to start from
                clr     ,x
                lda     utilCmd
                leay    s_rn,pcr
                cmpa    #FN_RENAME
                beq     fn_cp
                leay    s_dup,pcr
                cmpa    #FN_DUP
                beq     fn_copy
                leay    s_nf,pcr
                bra     fn_ask
fn_copy         leau    s_copyof,pcr    ; "Copy <name>" (8 of the name)
fn_c0           lda     ,u+
                beq     fn_c1
                sta     ,x+
                bra     fn_c0
fn_c1           ldu     #utilName
                ldb     #8
fn_c2           lda     ,u+
                beq     fn_c4
                sta     ,x+
                decb
                bne     fn_c2
fn_c4           clr     ,x
                bra     fn_ask
fn_cp           ldu     #utilName       ; rename: the name as it is
                ldb     #16
fn_c3           lda     ,u+
                sta     ,x+
                beq     fn_ask
                decb
                bne     fn_c3
                clr     ,x
fn_ask          sty     <a3             ; the question
                leax    buf,pcr
                stx     <r5
                leax    dlg_name,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OK
                beq     fn_do
                cmpa    #DBGETSTRING
                bne     fn_x
fn_do           tst     buf,pcr
                beq     fn_x
                lda     utilCmd
                cmpa    #FN_RENAME
                bne     fn_d1
                ldx     #utilName       ; RenameFile: r6 the file, r0 the name
                stx     <r6
                leax    buf,pcr
                stx     <r0
                jsr     RenameFile
                bra     fn_end
fn_d1           cmpa    #FN_DUP
                bne     fn_d2
                ldx     #utilName       ; DupFile: r6 the file, r7 the copy
                stx     <r6
                leax    buf,pcr
                stx     <r7
                jsr     DupFile
                bra     fn_end
fn_d2           leax    buf,pcr         ; MakeDir: r0 the name
                stx     <r0
                jsr     MakeDir
fn_end          bcc     fn_x
fn_err          leay    s_e_ro1,pcr     ; a disk TIGER only reads, or
                leau    s_e_ro2,pcr     ;   write-protected
                cmpx    #WR_PR_ON
                beq     fn_say
                leay    s_e1,pcr
                leau    s_e2,pcr
fn_say          sty     <a2
                stu     <a3
                leax    dlg_err,pcr
                stx     <r0
                jsr     DoDlgBox
fn_x            jmp     RstrAppl

dlg_name        fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,20
                fcb     a3
                fcb     DBGETSTRING,16,34,r5,16
                fcb     DBTXTSTR,16,58
                fdb     s_la
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBVARSTR,16,38
                fcb     a3
                fcb     OK,16,70
                fcb     0

s_rn            fcn     "Rename file to:"
s_dup           fcn     "Duplicate as:"
s_nf            fcn     "The new folder's name:"
s_la            fcn     "(left arrow erases)"
s_copyof        fcn     "Copy "
s_e1            fcn     "That could not be done: the name"
s_e2            fcn     "is in use, or there is no room."
s_e_ro1         fcn     "This disk cannot be written: it is"
s_e_ro2         fcn     "write-protected, or an RS-DOS disk."
buf             zmb     18

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
