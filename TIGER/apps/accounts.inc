; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; accounts.inc - an account made and signed in (2026-12-27, out of
; users.asm): shared by the User Manager and Set Up (apps/setup.asm). The
; program gives u_name, u_val, k_user, k_num and k_sess. The account's folder
; is made when it first signs in: "New Home" (apps/newhome.asm).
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
                pshs    b
                bsr     st_put
                puls    b
                bcc     st_x
                tst     mmuKind         ; (2026-12-31) a stock 64K: what the name's
                bne     st_no           ;   box needed let go, or the I/O Library,
                pshs    b               ;   which keeps the registry, has no room
                ldx     #gs_desc
                jsr     md_free
                ldx     #tk_desc
                jsr     md_free
                ldx     #ui_desc
                jsr     md_free
                puls    b
st_put          leax    k_user,pcr
                leay    u_val,pcr
                IO      IO_RSET
st_x            rts
st_no           orcc    #1
                rts

; signin: A = the account's number: "Session/User"
signin          sta     u_val,pcr
                leax    k_sess,pcr
                leay    u_val,pcr
                ldb     #1
                IO      IO_RSET
                rts
