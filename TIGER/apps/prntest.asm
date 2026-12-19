; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; prntest.asm - Print Test (2026-12-19; docs/printing.md): a test page on
; the printer set in Settings > Printer: two lines of text, a graphics band
; (a frame with stripes, 2 rows of 8 dots), the page out. A desk accessory
; kept as a SYSTEM file; the Printer panel has the deskTop run it after it
; closes. Also an example of the printing calls (include/iolib.inc).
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
                fdb     da_start
                fdb     640             ; the graphics row
mod_name        fcs     "Print Test"

da_start        lbsr    p_test
                bcc     ds_x
                leax    dlg_err,pcr
                stx     <r0
                jsr     DoDlgBox
ds_x            jmp     RstrAppl

; p_test: a test page: two lines of text, a graphics band of 16 rows (a
; frame with diagonal stripes), the page out
p_test          IO      PR_OPEN
                lbcs    ptt_x
                leax    s_t1,pcr
                IO      PR_TEXT
                lbcs    ptt_x
                clr     p_n,pcr         ; two rows of graphics
ptt_g           leax    mod_end,pcr     ; the row: 8 lines of 80 bytes
                clr     p_l,pcr
ptt_l           lda     #$11            ; stripes, a dot further each line
                ldb     p_l,pcr
                addb    p_n,pcr
                andb    #3
                beq     ptt_s
ptt_r           lsla
                adca    #0
                decb
                bne     ptt_r
ptt_s           ldb     p_n,pcr         ; the band's top and bottom: solid
                orb     p_l,pcr
                beq     ptt_so          ;   (row 0, line 0)
                ldb     p_n,pcr
                cmpb    #1
                bne     ptt_f
                ldb     p_l,pcr
                cmpb    #7
                bne     ptt_f
ptt_so          lda     #$FF
ptt_f           ldb     #80
ptt_b           sta     ,x+
                decb
                bne     ptt_b
                lda     -80,x           ; its ends: a dot each
                ora     #$80
                sta     -80,x
                lda     -1,x
                ora     #$01
                sta     -1,x
                inc     p_l,pcr
                lda     p_l,pcr
                cmpa    #8
                blo     ptt_l
                leax    mod_end,pcr
                IO      PR_GFX
                bcs     ptt_x
                inc     p_n,pcr
                lda     p_n,pcr
                cmpa    #2
                blo     ptt_g
                leax    s_t2,pcr
                IO      PR_TEXT
                bcs     ptt_x
                IO      PR_PAGE
                bcs     ptt_x
                IO      PR_CLOSE
ptt_x           rts


dlg_err         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,20
                fdb     s_e1
                fcb     DBTXTSTR,12,32
                fdb     s_e2
                fcb     OK,16,72
                fcb     0
s_e1            fcn     "The printer did not answer:"
s_e2            fcn     "is it on, with paper in it?"
s_t1            fcc     "TIGER printer test: text, then a graphics band."
                fcb     13
                fcc     "ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz 0123456789"
                fcb     13,0
s_t2            fcc     "End of the test page."
                fcb     13,0
p_n             fcb     0
p_l             fcb     0

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
