; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sndtest.asm - Sound Test (the test disk only, 2026-12-20): a song in the
; background on a Color Computer 3 (SN_BGPLAY, GIME Sound) while the
; program goes on drawing: a bar grows a dot every 60th across the screen,
; so a screenshot shows the program running and the sound plays meanwhile.
; After the bar, SN_QUIET, SN_CLOSE and back to the deskTop. A key ends it
; sooner. Without a device that plays songs in the background, a box says
; so.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "soundlib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "Sound Test"

app_start       SOUND   SN_OPEN
                bcs     st_no
                bitb    #SNF_BGSONG
                beq     st_cl
                leax    t_song,pcr
                ldd     #t_end-t_song
                ldy     #64
                SOUND   SN_BGPLAY
                bcs     st_cl
                lda     #8              ; the bar: from x 8, a dot each 60th
                sta     t_x,pcr
                ldd     <$40
                std     t_t,pcr
st_l            jsr     GetNextChar
                tsta
                bne     st_q
                ldd     <$40
                cmpd    t_t,pcr
                beq     st_l
                std     t_t,pcr
                lda     #90             ; a column of the bar, rows 90-110
                sta     <r2L
                lda     #110
                sta     <r2H
                clra
                ldb     t_x,pcr
                std     <r3
                std     <r4
                jsr     InvertRectangle
                inc     t_x,pcr
                lda     t_x,pcr
                cmpa    #248
                blo     st_l
st_q            SOUND   SN_QUIET
st_cl           SOUND   SN_CLOSE
                jmp     EnterDeskTop
st_no           leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

dlg             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,24
                fdb     s_no
                fcb     OK,2,72
                fcb     0
s_no            fcn     "No sound device here."

t_x             fcb     0
t_t             fdb     0
t_song          includebin "../songs/BACH.SNG"
t_end           equ     *
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
