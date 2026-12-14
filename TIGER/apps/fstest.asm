; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fstest.asm - "Screen Test": the video driver's full-screen modes
; (docs/drivers.md). Asks for PMODE 3 and fills the screen with four
; bands, one per byte value; any key: the next PMODE (0-3); ENTER: back to
; GEOS by VidGUI; CLEAR+BREAK: back to GEOS whatever the program does.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"

SCREEN          equ     $0400

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     16
mod_name        fcs     "Screen Test"

app_start       lda     #3
                sta     mode,pcr
                lbsr    go
                ldx     #SCREEN         ; four bands: 00 55 AA FF
                lda     #$00
                bsr     band
                lda     #$55
                bsr     band
                lda     #$AA
                bsr     band
                lda     #$FF
                bsr     band
                leax    key,pcr
                stx     keyVector
                rts
band            ldy     #6144/4
bd_l            sta     ,x+
                leay    -1,y
                bne     bd_l
                rts

go              lda     mode,pcr        ; this mode, colour set 0
                clrb
                jmp     VidFull

key             lda     keyData
                cmpa    #13             ; ENTER: back to GEOS, the program's
                beq     back            ;   own way
                lda     mode,pcr        ; the next mode
                inca
                anda    #3
                sta     mode,pcr
                bra     go
back            jsr     VidGUI
                jmp     EnterDeskTop

mode            fcb     0

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
