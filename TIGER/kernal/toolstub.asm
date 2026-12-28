; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; toolstub.asm - the Kernal's side of the Toolkit (0.517): Apple II
; GEOS's calls TIGER adds (docs/research-geowrite-apple2.md), kept in a
; module on the system disk ("Toolkit", apps/toolkit.asm) so they cost
; the Kernal only their jump table entries and this.
;
; Each Toolkit entry in the jump table is JSR tk_go (tools/mkjt.py); its
; return address tells which call it is. The first call loads the module
; (r0-r15 kept, as the caller's parameters are there), and every call
; then runs the module's one routine with A, B, X, Y and U as the caller
; left them and tkIx = 3 x the call's number. If the module cannot be
; loaded: carry set, X = the error (FILE_NOT_FOUND, INSUFF_SPACE).
; EnterDeskTop lets it go, as the other modules.
;----------------------------------------------------------------------
tk_desc         fcb     $FF,1
                fdb     s_tkmod
                fdb     0
s_tkmod         fcn     "Toolkit"

tk_go           pshs    d,x,y,u         ; (8,s: the entry's return address)
                ldd     8,s
                subd    #tk_jt0+3
tkg_ix          ldx     #tk_desc
tkg_d           stb     tkIx            ; (0.535) X = the module's descriptor
                stx     tk_cur
                lda     MD_H,x
                inca
                bne     tkg_r           ; loaded already
                ldy     #r0             ; the caller's r0-r15 onto the stack
                ldb     #16
tkg_s           ldu     ,y++
                pshs    u
                decb
                bne     tkg_s
                sts     bw_sp           ; (where they are: hyborrow.asm)
                ldx     tk_cur
                stx     mdl_d
                lbsr    md_load
                ldy     #r0+32          ; (the carry survives these)
                ldb     #16
tkg_b           puls    u
                stu     ,--y
                decb
                bne     tkg_b
                bcs     tkg_e
                ldx     mdl_d           ; (2026-12-28: again: loading may let the
                stx     tk_cur          ;   deskTop in banks go, whose vm_reset
                                        ;   comes through the gate too)
tkg_r           lbra    wl_go           ; (0.600: kernal/fontx.asm, the window)
tkg_e           leas    10,s
                rts

; (2026-12-28) the I/O Library goes, if it is in the pool and nobody uses it
; (the byte before its entry: apps/iolib.asm, io_use). It never did: 19 pages
; from its first call to EnterDeskTop, the UI Library's room on a stock 64K
io_idle         ldx     io_desc+MD_VEC
                tst     -1,x
                bne     ioi_x
                ldx     #io_desc
                lbra    md_free
ioi_x           rts

; DupFile (TIGER's own call): File Tools' routine 12 since 2026-12-28
k_DupFile       leas    -2,s            ; (as if from a Toolkit entry)
                pshs    d,x,y,u
                ldb     #12*3
                lbra    ftg_ix

; GetString (GEOS): the Toolkit's routine 19 from 0.522 to 0.655
k_GetString     clrb                    ; (0.656: the Text Box module's,
                lbra    tb_call         ;   its routine 0: kernal/menu.asm)

; SetMsePic (GEOS 128, Apple II GEOS): the Toolkit's routine 20 (0.522)
k_SetMsePic     leas    -2,s
                pshs    d,x,y,u
                ldb     #20*3
                bra     tkg_ix
; MoveBData, SwapBData, VerifyBData, DoBOp (GEOS 128's back RAM, on
; virtual memory: the Toolkit's routine 21, Y = the operation; 0.522)
k_MoveBData     ldy     #0
                bra     k_DoBOp
k_SwapBData     ldy     #2
                bra     k_DoBOp
k_VerifyBData   ldy     #3
k_DoBOp         leas    -2,s
                pshs    d,x,y,u
                ldb     #21*3
                bra     tkg_ix

; (2026-12-27) pages of the running program lent to File Tools and HyFS
; Write on a stock 64K, and given back (drivers/hyborrow.asm: two pieces of
; 256 bytes in the bootstrap area of the system's HyFS volume, run in the disk
; cache's sector). bw_get: md_load has no room for mdl_pg pages (carry clear:
; there is now). bw_put: the outermost call is over; every register kept
bw_get          ldx     mdl_d
                cmpx    #ft_desc
                beq     bwg_1
                cmpx    #hw_desc
                bne     bwg_no
bwg_1           lda     #254
                ldx     bw_lsn          ; (0: none. Set by the Drivers module)
                beq     bwg_no
bw_go           ldb     curDrive
                pshs    d
                lda     sysDrv
                lbsr    k_SetDevice
                jsr     [bv_dci]        ; (the cache emptied: its sector is used)
                ldx     bw_lsn          ; the area's first sector
                ldb     ,s
                abx
                tfr     x,d
bw_nxt          ldx     #DC_DATA        ; (D: a piece goes on in another)
                lbsr    rrl_1
                bcs     bwg_e
                jsr     DC_DATA
bwg_e           pshs    cc
                lda     2,s
                lbsr    k_SetDevice
                puls    cc
                leas    2,s
                rts
bwg_no          orcc    #CC_C
                rts
bw_put          pshs    cc,d,x,y,u
                ldx     bw_lsn
                beq     bwp_x
                lda     bw_n
                beq     bwp_x
                lda     #255
                bsr     bw_go
                lbcs    k_Panic         ; (the program is not whole)
bwp_x           puls    cc,d,x,y,u,pc

