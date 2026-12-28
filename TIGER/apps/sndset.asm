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
; values live in the Kernal (sndCfg) and in TIGER Prefs (42-45). A desk accessory kept as a SYSTEM file, drawn and run by the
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
                bsr     m_opt
                leau    pn_par,pcr
                jsr     UICall
                fcb     PE_RUN
                bcc     ds_x
                jmp     RstrAppl        ; (Panels could not be loaded)
ds_x            rts
m_apply         rts                     ; (read when a program opens sound)
; (0.661: 2026-11-17) no note before OK; the
; Joystick panel still asks (apps/portask.inc)
m_note          ldu     #0
                ldy     #0
                andcc   #$FE
                rts
m_old           fcb     0
; -> X = the table: on a Color Computer 3 with Ad-hoc, its DAC in the
; background (2026-12-28: only when chosen here), else without: what stands
; before that name moved up over it
m_opt           leax    m_tab,pcr
                lda     mmuKind
                cmpa    #2
                beq     mo_x
                leax    m_n6-m_adh,x
                lda     m_num,pcr
                cmpa    #5              ; (moved already)
                beq     mo_x
                lda     #5
                sta     m_num,pcr
                leax    m_adh,pcr
                leay    m_n6,pcr
                ldb     #m_adh-m_tab
mo_l            lda     ,-x
                sta     ,-y
                decb
                bne     mo_l
                leax    ,y
mo_x            rts

m_tab           fdb     sndCfg
                fcb     42,4
                fcb     ST_CHOICE,0
                fcn     "Play sound on:"
m_num           fcb     6
                fcn     "found by TIGER"
                fcn     "Speech/Sound Cartridge"
                fcn     "Orchestra-90"
                fcn     "Games Master Cartridge"
                fcn     "the Color Computer's sound"
m_adh           fcn     "Ad-hoc: DAC, three voices"
m_n6
                fcb     ST_IF|ST_CHOICE,1,0,3 ; (0.612: only for it)
                fcn     "Games Master Cartridge in:"
                fcb     5
                fcn     "no Multi-Pak"
                fcn     "Slot 1"
                fcn     "Slot 2"
                fcn     "Slot 3"
                fcn     "Slot 4"
; (0.612) TIGER's own voice, on the devices that use it (
; 2026-11-14: not for the Speech/Sound Cartridge, whose voice is fixed);
; "found by TIGER" may be the cartridge, but the choice is kept for when
; it is not
                fcb     ST_IF|ST_CHOICE,2,0,0
                fcn     "TIGER's voice:"
                fcb     2
                fcn     "Male"
                fcn     "Female"
                fcb     ST_IF|ST_CHOICE,3,0,0
                fcn     "Its speed:"
                fcb     3
                fcn     "Normal"
                fcn     "Slower"
                fcn     "Faster"
                fcb     ST_IF|ST_CHOICE,2,0,2
                fcn     "TIGER's voice:"
                fcb     2
                fcn     "Male"
                fcn     "Female"
                fcb     ST_IF|ST_CHOICE,3,0,2
                fcn     "Its speed:"
                fcb     3
                fcn     "Normal"
                fcn     "Slower"
                fcn     "Faster"
                fcb     ST_IF|ST_CHOICE,2,0,4
                fcn     "TIGER's voice:"
                fcb     2
                fcn     "Male"
                fcn     "Female"
                fcb     ST_IF|ST_CHOICE,3,0,4
                fcn     "Its speed:"
                fcb     3
                fcn     "Normal"
                fcn     "Slower"
                fcn     "Faster"
                fcb     ST_IF|ST_CHOICE,2,0,5
                fcn     "TIGER's voice:"
                fcb     2
                fcn     "Male"
                fcn     "Female"
                fcb     ST_IF|ST_CHOICE,3,0,5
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
