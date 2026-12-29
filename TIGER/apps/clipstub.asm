; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; clipstub.asm - text or a picture to the clipboard, or from it, in one go
; (include/clip.inc); a program that wants this includes it once
;----------------------------------------------------------------------
clip_put        pshs    a,x,y
                bsr     clip_r
                clr     clip_rec+CR_LEN,pcr
                sty     clip_rec+CR_LEN+1,pcr
                clrb
                tfr     y,x
                CLIP    CB_CLEAR
                bcs     clp_e
                leax    clip_rec,pcr
                CLIP    CB_PUT
                bcs     clp_e
                puls    a,x,y,pc
clp_e           stx     1,s             ; (X = the error)
                puls    a,x,y,pc
clip_r          sta     clip_rec+CR_KIND,pcr
                lda     #CR_SIZE
                sta     clip_rec,pcr
                stx     clip_rec+CR_BUF,pcr
                sty     clip_rec+CR_CNT,pcr
                rts

clip_get        pshs    x,y
                bsr     clip_r
                clr     clip_rec+CR_POS,pcr
                clr     clip_rec+CR_POS+1,pcr
                clr     clip_rec+CR_POS+2,pcr
                leax    clip_rec,pcr
                CLIP    CB_GET
                bcc     clg_x
                cmpx    #FILE_NOT_FOUND ; none of that kind
                beq     clg_0
                stx     ,s
                orcc    #1
                bra     clg_x
clg_0           clra
                clrb                    ; (the carry clear)
clg_x           puls    x,y,pc

clip_rec        zmb     CR_SIZE
