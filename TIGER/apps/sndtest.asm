; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sndtest.asm - Sound Test (the test disk only, 2026-12-20; 2026-12-28): what
; SN_CAPS says of the device in use, a tone (SN_TONE), a beep (SN_BEEP), then
; a song on a sound device (SN_PLAY; a key stops it) or what SN_NOTE says
; without one. A key goes back to the deskTop.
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

app_start       leax    caps,pcr
                SOUND   SN_CAPS
                lbcs    st_e
                clra                    ; the screen cleared
                jsr     SetPattern
                ldd     #191*256
                std     <r2
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                lda     #20
                leax    caps+SC_NAME,pcr
                lbsr    line
                lda     #34             ; its numbers: device, kind, voices,
                sta     st_y,pcr        ;   flags, lowest and highest key
                leau    caps,pcr
                ldb     #6
st_n            pshs    b,u
                lda     st_y,pcr
                sta     <r1H
                ldd     #8
                std     <r11
                ldb     ,u
                clra
                std     <r0
                lda     #%11000000
                jsr     PutDecimal
                lda     st_y,pcr
                adda    #12
                sta     st_y,pcr
                puls    b,u
                leau    1,u
                decb
                bne     st_n
                ldd     #49*256+50      ; A4, half a second
                ldx     #30
                SOUND   SN_TONE
                bcs     st_e
                SOUND   SN_BEEP
                inc     step,pcr
                lda     #112
                leax    s_tone,pcr
                lbsr    line
                leax    t_song,pcr
                ldd     #t_end-t_song
                ldy     #SN_TEMPO1
                SOUND   SN_PLAY
                bcc     st_ok
                cmpx    #NO_SOUND_DEV
                bne     st_ok           ; (a key stopped it)
                lda     #3
                sta     step,pcr
                ldy     #0
                jsr     ErrorBox
                bra     st_cl
st_ok           inc     step,pcr
                lda     #126
                leax    s_song,pcr
                lbsr    line
                lda     caps+SC_FLAGS,pcr
                bita    #SNF_SPEECH
                beq     st_k
                leax    s_say,pcr
                stx     <r0
                SOUND   SN_SAY
st_k            jsr     GetNextChar
                tsta
                beq     st_k
st_cl           SOUND   SN_CLOSE
                jmp     EnterDeskTop
st_e            ldy     #0
                jsr     ErrorBox
                bra     st_cl
line            sta     <r1H
                stx     <r0
                ldd     #8
                std     <r11
                jmp     PutString
s_tone          fcn     "Tone and beep: done"
s_say           fcn     "Hello, this is Tiger, on a color computer."
s_song          fcn     "Song: done"
st_y            fcb     0
                fcc     "SNDT"          ; (tools/check_sound.py finds these)
step            fcb     0               ; 1 toned, 2 the song played, 3 no device
caps            zmb     SC_SIZE
t_song          includebin "../songs/BACH.SNG"
t_end           equ     *
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
