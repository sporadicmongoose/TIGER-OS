; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; drvlow.inc - for a driver's low part (docs/driver-standard.md; include/
; driver.inc first, and the Kernal's md_go and md_free): how it reaches its
; full part. The full part is opened by the pipe name in the low part's
; card, so any number of drivers may be loaded, each with its own. It goes to
; far memory where there is any (a MOOH, a Color Computer 3) and stays there,
; else into the pool for the call. (The pipe manager, when there is one, goes
; in here: the drivers don't change.)
;   drv_call    U = the card, dl_fx = the full part's routine (DRX_);
;               A, B, X, Y as the routine takes them. What it returns, with
;               its carry; or carry set and X the error: not there, or no room
; The driver sets DL_N, how many routines its full part has, before this.
;----------------------------------------------------------------------
drv_call        bsr     dl_go
                pshs    cc,d,x,y        ; the pool's copy let go (one in far
                leax    dl_desc,pcr     ;   memory stays: md_free knows)
                jsr     md_free
                puls    cc,d,x,y,pc
dl_go           pshs    d,x,y,u         ; (as md_go wants them, over our return)
                leax    dl_desc,pcr
                leau    DRC_NAME,u
                stu     2,x             ; (its name; kernal/modstub.asm: MD_NAME)
                ldb     dl_fx,pcr
                lslb
                jmp     md_go
dl_fx           fcb     0
dl_desc         fcb     $FF,$C0+DL_N    ; ($C0: a window library, block B)
                fdb     0
                zmb     2*DL_N
; one driver file with several full parts to choose from (Video) must not
; change its mind while one is in: dl_desc holds one
