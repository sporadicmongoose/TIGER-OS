; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fname.asm - "File Name": the deskTop's file > rename, file > duplicate
; and folder > create (0.6, the deskTop split's second part: they ask for a
; name, so they share one accessory kept as a SYSTEM file). The deskTop
; says what to do in utilCmd (1 rename, 2 duplicate, 3 new folder, 4
; a copy pasted where the file is, 2026-12-29: "copy of ...", not asked), the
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
FN_COPYOF       equ     4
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
                cmpa    #FN_COPYOF
                lbeq    fn_of
                leay    s_rn,pcr
                cmpa    #FN_RENAME
                beq     fn_cp
                leay    s_dup,pcr
                cmpa    #FN_DUP
                beq     fn_copy
                leay    s_nf,pcr
                bra     fn_ask
fn_copy         leau    s_copyof,pcr    ; "Copy <name>" (11 of the name)
fn_c0           lda     ,u+
                beq     fn_c1
                sta     ,x+
                bra     fn_c0
fn_c1           ldu     #utilName
                ldb     #11
fn_c2           lda     ,u+
                beq     fn_c4
                sta     ,x+
                decb
                bne     fn_c2
fn_c4           clr     ,x              ; (cut at a space: without it)
                lda     ,-x
                cmpa    #$20
                beq     fn_c4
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
                ldd     #17             ; (its length, for the pages lent to
                std     <r2             ;   File Tools: drivers/hyborrow.asm)
                jsr     DupFile
                bra     fn_end
fn_d2           leax    buf,pcr         ; MakeDir: r0 the name
                stx     <r0
                jsr     MakeDir
fn_end          bcc     fn_x
fn_err          leay    buf,pcr         ; (2026-12-28: said as it is)
                jsr     ErrorBox
fn_x            jmp     RstrAppl

; "copy of <name>", or "copy 2 of" ... "copy 9 of": the name cut to fit
fn_of           leau    s_of,pcr
                lbsr    fn_put
                leau    s_of2,pcr
                lbsr    fn_put
                ldu     #utilName
                lbsr    fn_put
                ldx     #utilName
                stx     <r6
                leax    buf,pcr
                stx     <r7
                ldd     #17
                std     <r2
                jsr     DupFile
                bcc     fn_x
                cmpx    #NAME_EXISTS
                bne     fn_err
                inc     s_ofn,pcr       ; the next number
                lda     s_ofn,pcr
                cmpa    #'9
                bhi     fn_err
                lda     #$20            ; ("copy" goes on with it)
                sta     s_of+4,pcr
                leax    buf,pcr
                bra     fn_of
; U = a text, 0 its end: to X, up to 16 characters in buf
fn_put          lda     ,u+
                beq     fnp_x
                leay    buf+16,pcr
                pshs    y
                cmpx    ,s++
                bhs     fnp_x
                sta     ,x+
                bra     fn_put
fnp_x           clr     ,x
                rts
s_of            fcc     "copy"
                fcb     0
s_ofn           fcb     '1,0
s_of2           fcn     " of "

dlg_name        fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,20
                fcb     a3
                fcb     DBGETSTRING,16,34,r5,16
                fcb     DBTXTSTR,16,58
                fdb     s_la
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
s_rn            fcn     "Rename file to:"
s_dup           fcn     "Duplicate as:"
s_nf            fcn     "The new folder's name:"
s_la            fcn     "(left arrow erases)"
s_copyof        fcn     "Copy "
buf             zmb     18

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
