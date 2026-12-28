; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; input.asm - the Keyboard Mouse panel of System Settings (
; 2026-11-02: the keyboard mouse is the Kernal's, so its panel stands apart
; from the joystick and mouse controls, which come with the input driver;
; first named Input) (2026-11-02): the keyboard
; mouse's keys (CLEAR+@ turns it on), the pointer's speed, the delay until
; a key repeats and the repeat speed. The speed is the keyboard mouse's
; alone; the joystick's and the double-click speed belong to the pointing
; device's panel (2026-11-02). The values
; live in the Kernal (inpCfg; InpApply puts them into effect) and in TIGER
; Prefs (8-23). The pointing device's own settings (the joystick port...)
; will come from its input driver. A desk accessory kept as a SYSTEM file;
; the panel itself is drawn and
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
mod_name        fcs     "Keyboard Mouse"

; its window, so TIGER keeps only that area while it is open (0.535): "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"            ; (Settings' window: apps/setframe.inc)
                fcb     191,13
                fdb     0,255
da_start        leax    i_tab,pcr
                leau    pn_par,pcr      ; (0.541: the Panels module draws and
                jsr     UICall          ;   runs it)
                fcb     PE_RUN
                bcc     ds_x
                jmp     RstrAppl        ; (Panels could not be loaded)
ds_x            rts
i_apply         jmp     InpApply

i_tab           fdb     inpCfg
                fcb     8,16
                fcb     ST_KEYS,0
                fcn     "Keyboard mouse (CLEAR+@):"
                fcb     5
                fcn     "Up"
                fcn     "Down"
                fcn     "Left"
                fcn     "Right"
                fcn     "Click"
                fcb     ST_CAPTION,0
                fcn     "Slow"
                fcn     "Fast"
                fcb     ST_SCALE,5
                fcn     "Mouse speed:"
                fcb     5
                fcb     ST_SCALE,7
                fcn     "Key repeat:"
                fcb     5
                fcb     ST_CAPTION,0
                fcn     "Long"
                fcn     "Short"
                fcb     ST_SCALE,6
                fcn     "Repeat delay:"
                fcb     5
                fcb     0

s_title         fcn     "Keyboard Mouse"
s_err1          fcn     ""
s_err2          fcn     ""

pn_par          fdb     i_apply-pn_par,s_title-pn_par
                fdb     s_err1-pn_par,s_err2-pn_par
                fdb     0               ; (0.623) no note
                fdb     0


                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
