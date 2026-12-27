; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; accounts.inc - an account made and signed in (2026-12-27, out of
; users.asm): shared by the User Manager and Set Up (apps/setup.asm). The
; program gives u_name, u_val, u_cd, k_user, k_num, k_sess and s_user,
; s_doc, s_pic, s_dl.
;----------------------------------------------------------------------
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

