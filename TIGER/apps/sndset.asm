; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sndset.asm - the Sound panel of System Settings (0.606;
; 2026-11-12: drivers for each sound device, "make sure it's
; interchangeable"): which device the Sound Library plays on. The
; Speech/Sound Cartridge answers when asked, so TIGER finds it (else the
; CoCo's own sound); the Orchestra-90 and the Games Master Cartridge
; cannot be asked, so the user says when one is there, and for the Games
; Master its Multi-Pak slot (it shares the floppy controller's
; addresses). (0.612) TIGER's own voice too: male or female, a speed. The
; values live in the Kernal (sndCfg) and in TIGER Prefs (42-45). (2026-12-30)
; The master volume, "Off" the mute: it shares two of those bytes with the voice
; (drivers/sndvol.inc), so the page works on a copy that has each apart. A desk accessory kept as a SYSTEM file, drawn and run by the
; Panels module.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "panels.inc"
                include "geosvars.inc"
                include "memmap.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     0
mod_name        fcs     "Sound"

                fcc     "TW"            ; (Settings' window: apps/setframe.inc)
                fcb     191,13
                fdb     0,255
da_start        lda     sndCfg          ; (0.623) the device as it was
                sta     m_old,pcr
                lbsr    m_opt
                leau    pn_par,pcr
                jsr     UICall
                fcb     PE_RUN
                bcc     ds_x
                jmp     RstrAppl        ; (Panels could not be loaded)
ds_x            rts
; a setting changed: the copy's to sndCfg, heard from the next sound on. The
; packed bytes not as they were left here: Cancel has put the old ones back
m_apply         ldd     m_blk+2,pcr
                cmpd    m_was,pcr
                bne     ma_un
                lda     m_lev,pcr       ; the volume's radio button: 0 off (the
                bne     ma_on           ;   volume kept), 1-5 as loud as they say
                lda     m_blk+2,pcr
                ora     #$80
                sta     m_blk+2,pcr
                bra     ma_v
ma_on           clr     m_blk+2,pcr
                cmpa    m_lwas,pcr      ; (not touched: a volume between two of
                beq     ma_v            ;   them stays as it is)
                sta     m_lwas,pcr
                leax    m_levs-1,pcr
                ldb     a,x
                stb     m_blk+3,pcr
ma_v            lda     m_blk+2,pcr
                anda    #$80
                ora     m_voi,pcr
                sta     m_blk+2,pcr
                lda     m_blk+3,pcr
                anda    #$FC
                ora     m_spd,pcr
                sta     m_blk+3,pcr
                bra     ma_put
ma_un           lbsr    m_unp
ma_put          ldd     m_blk+2,pcr
                std     m_was,pcr
                std     sndCfg+2
                ldd     m_blk,pcr
                std     sndCfg
                rts
; the packed bytes apart: the voice, its speed, the volume's button
m_unp           lda     m_blk+2,pcr
                anda    #1
                sta     m_voi,pcr
                ldb     m_blk+3,pcr
                tfr     b,a
                anda    #3
                sta     m_spd,pcr
                lda     #5              ; the loudest it reaches (63 less it,
                leax    m_levs+4,pcr    ;   x 4: the smaller the louder)
                andb    #$FC
mu_l            cmpb    ,x
                bls     mu_1
                leax    -1,x
                deca
                cmpa    #1
                bne     mu_l
mu_1            sta     m_lwas,pcr
                tst     m_blk+2,pcr
                bpl     mu_2
                clra
mu_2            cmpb    #$FC            ; (volume 0: off too)
                blo     mu_3
                clra
mu_3            sta     m_lev,pcr
                rts
m_levs          fcb     4*40,4*30,4*20,4*10,0   ; volumes 23, 33, 43, 53, 63
m_blk           fdb     0,0             ; sndCfg's four bytes
m_voi           fcb     0               ; 4: the voice
m_spd           fcb     0               ; 5: its speed
m_lev           fcb     0               ; 6: the volume's button
m_lwas          fcb     0               ; the button its volume is
m_was           fdb     0               ; the packed bytes as this page left them
; (0.661: 2026-11-17) no note before OK; the
; Joystick panel still asks (apps/portask.inc)
m_note          ldu     #0
                ldy     #0
                andcc   #$FE
                rts
m_old           fcb     0
; -> X = the table (2026-12-28: a system that had "Ad-hoc", 5, chosen: the
; computer's own)
m_opt           lda     sndCfg
                cmpa    #5
                blo     mo_1
                lda     #4
                sta     sndCfg
mo_1            ldd     sndCfg
                std     m_blk,pcr
                ldd     sndCfg+2
                std     m_blk+2,pcr
                std     m_was,pcr
                bsr     m_unp
                leay    m_blk,pcr
                leax    m_tab,pcr
                sty     ,x
                rts

m_tab           fdb     0               ; (m_blk)
                fcb     42,4
                fcb     ST_CHOICE,0
                fcn     "Play sound on:"
                fcb     5
                fcn     "found by TIGER"
                fcn     "Speech/Sound Cartridge"
                fcn     "Orchestra-90"
                fcn     "Games Master Cartridge"
                fcn     "built in: beeps, no music"
                fcb     ST_CAPTION,1
                fcn     "Off"
                fcn     "Loud"
                fcb     ST_SCALE,6
                fcn     "Volume:"
                fcb     6
                fcb     ST_IF|ST_CHOICE,1,0,3 ; (0.612: only for it)
                fcn     "Games Master Cartridge in:"
                fcb     5
                fcn     "no Multi-Pak"
                fcn     "Slot 1"
                fcn     "Slot 2"
                fcn     "Slot 3"
                fcn     "Slot 4"
; (0.612) TIGER's own voice: the Orchestra-90's (2026-12-28: the computer's own
; sound doesn't speak; the Speech/Sound Cartridge has its own voice)
                fcb     ST_IF|ST_CHOICE,4,0,2
                fcn     "TIGER's voice:"
                fcb     2
                fcn     "Male"
                fcn     "Female"
                fcb     ST_IF|ST_CHOICE,5,0,2
                fcn     "Its speed:"
                fcb     3
                fcn     "Normal"
                fcn     "Slower"
                fcn     "Faster"
                fcb     0

s_title         fcn     "Sound"
s_err1          fcn     ""
s_err2          fcn     ""

pn_par          fdb     m_apply-pn_par,s_title-pn_par
                fdb     s_err1-pn_par,s_err2-pn_par
                fdb     m_note-pn_par       ; (0.623) its note before OK
                fdb     s_pg-pn_par
s_pg            fcn     "Output"
                fcn     "Voice"
                fcn     "More"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
