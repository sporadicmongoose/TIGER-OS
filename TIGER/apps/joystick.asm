; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; joystick.asm - the Joystick panel of System Settings (0.6: the pointing
; device's own settings, apart from the keyboard mouse's;
; 2026-11-02): which port, the pointer's speed and the double-click speed.
; The values live in the Kernal (inpCfg 13, 14 and 8; InpApply puts them
; into effect) and in TIGER Prefs (8-23). When the pointing devices become
; drivers of their own, this is the joystick driver's panel. A desk
; accessory kept as a SYSTEM file; the panel itself is drawn and
; run by the Panels module (0.541: apps/panels.asm).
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
mod_name        fcs     "Joystick"

; its window, so TIGER keeps only that area while it is open (0.535): "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"            ; (Settings' window: apps/setframe.inc)
                fcb     191,13
                fdb     0,255
da_start        leax    j_tab,pcr
                leau    pn_par,pcr      ; (0.541: the Panels module draws and
                jsr     UICall          ;   runs it)
                fcb     PE_RUN
                bcc     ds_x
                jmp     RstrAppl        ; (Panels could not be loaded)
ds_x            rts
; (0.618; 2026-11-14: the port switched at once "making the OK
; button useless": the pointer went to the other stick) the port takes
; effect on OK only (A = $FF, the Panels module's OK); the other settings
; at once, as before
j_apply         cmpa    #$FF
                bne     ja_1
                jmp     InpApply
ja_1            lda     joyPort         ; the port in use kept
                pshs    a
                jsr     InpApply
                puls    a
                sta     joyPort
                rts

; (0.623; 2026-11-14) the right port newly chosen
; with sound from a cartridge: the stick read there puts the mux on the
; DAC for a moment each 60th, a tick under the cartridge's sound
j_note          ldu     #0              ; (0.623; 0.631 the question with
                ldy     #0              ;   its tick box, apps/portask.inc)
                lbsr    pa_off
                bcs     jn_no
                lda     inpCfg+13       ; the right port chosen,
                cmpa    #8              ;   (2026-12-19: not the cartridge)
                beq     jn_no
                bita    #1              ;   (0.717: hi-res or not; a mouse)
                bne     jn_no
                lda     joyPort         ;   the left in use until now,
                beq     jn_no
                lda     sndCfg          ;   and not the CoCo's own sound (4, or
                cmpa    #4              ;   5: Ad-hoc)
                bhs     jn_no
                lbsr    pa_ask
                leau    pa_blk,pcr      ; (the tick saved with the panel)
                ldy     #0
                cmpa    #YES            ; Yes: this panel stays open, to swap
                beq     jn_y
jn_no           andcc   #$FE
                rts
jn_y            orcc    #1
                rts
                include "portask.inc"

j_tab           fdb     inpCfg
                fcb     8,16
                fcb     ST_CHOICE,13
                fcn     "Port:"
                fcb     9               ; (0.717) bit 1: the hi-res interface
                fcn     "Right"         ;   (from the next start-up: Start-up
                fcn     "Left"          ;   sets its reader up); (2026-12-15)
                fcn     "Right hi-res"  ;   bit 2: a mouse that reports where
                fcn     "Left hi-res"   ;   it is (Tandy's Color Mouse, the
                fcn     "Right mouse"   ;   TTGO VGA32 board's PS/2 mouse);
                fcn     "Left mouse"    ;   (2026-12-19) 3: the CoCo Max 3
                fcn     "Right Max 3"   ;   hi-res adapter; 4 (8): the CoCo
                fcn     "Left Max 3"    ;   Max Hi-Res Input Module, a
                fcn     "Max cartridge" ;   cartridge (apps/startup.asm)
                fcb     ST_CAPTION,0
                fcn     "Slow"
                fcn     "Fast"
                fcb     ST_SCALE,14
                fcn     "Pointer speed:"
                fcb     5
                fcb     ST_SCALE,8
                fcn     "Double-click:"
                fcb     5
                fcb     0

s_title         fcn     "Joystick"
s_err1          fcn     ""
s_err2          fcn     ""

pn_par          fdb     j_apply-pn_par,s_title-pn_par
                fdb     s_err1-pn_par,s_err2-pn_par
                fdb     j_note-pn_par       ; (0.623) its note before OK
                fdb     0


                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
