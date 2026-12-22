; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; prcheck.asm - "Print Check" (2026-12-22, test disks only): the printing
; calls as a program makes them (the Print Library through IOCall):
; PR_DIMS, PR_OPEN, PR_TEXT, PR_PAGE, PR_CLOSE, each one's result on the
; screen ("ok" or its error)
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "iolib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     0
mod_name        fcs     "Print Check"

app_start       clra                    ; the screen white
                jsr     SetPattern
                clr     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                lda     #10
                sta     ln_y,pcr
                IO      PR_DIMS
                stx     p_x,pcr
                leax    s_dims,pcr
                bsr     res
                IO      PR_OPEN
                stx     p_x,pcr
                leax    s_open,pcr
                bsr     res
                bcs     hold
                leax    s_text,pcr
                IO      PR_TEXT
                stx     p_x,pcr
                leax    s_ptext,pcr
                bsr     res
                IO      PR_PAGE
                stx     p_x,pcr
                leax    s_page,pcr
                bsr     res
                IO      PR_CLOSE
                stx     p_x,pcr
                leax    s_close,pcr
                bsr     res
                leax    s_done,pcr
                bsr     line
hold            bra     hold
; X = a label: "label" then " ok" or " $hhhh" (p_x), carry kept
res             pshs    cc
                stx     p_l,pcr
                leau    s_out,pcr       ; label, then the result
rs_c            lda     ,x+
                beq     rs_r
                sta     ,u+
                bra     rs_c
rs_r            lda     #' 
                sta     ,u+
                lda     ,s
                lsra
                bcs     rs_e
                ldd     #$6F6B          ; "ok"
                std     ,u++
                bra     rs_z
rs_e            lda     #'$
                sta     ,u+
                lda     p_x,pcr
                bsr     hx2
                lda     p_x+1,pcr
                bsr     hx2
rs_z            clr     ,u
                leax    s_out,pcr
                bsr     line
                puls    cc,pc
hx2             pshs    a
                lsra
                lsra
                lsra
                lsra
                bsr     hx1
                puls    a
                anda    #15
hx1             adda    #'0
                cmpa    #'9
                bls     hx_s
                adda    #7
hx_s            sta     ,u+
                rts
line            stx     <r0
                ldd     #8
                std     <r11
                lda     ln_y,pcr
                sta     <r1H
                adda    #10
                sta     ln_y,pcr
                jmp     PutString
ln_y            fcb     0
p_x             fdb     0
p_l             fdb     0
s_dims          fcn     "PR_DIMS"
s_open          fcn     "PR_OPEN"
s_ptext         fcn     "PR_TEXT"
s_page          fcn     "PR_PAGE"
s_close         fcn     "PR_CLOSE"
s_done          fcn     "done"
s_text          fcc     "TIGER prints through the Print Library."
                fcb     13,0
s_out           zmb     40

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
