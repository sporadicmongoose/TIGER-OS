; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; display.asm - the Display panel of System Settings (
; 2026-11-02): the video driver's settings, as its table lists them (the
; CoCo 2's: black and white or artifact colour, and the colours' phase).
; A desk accessory kept as a SYSTEM file; the panel itself is drawn and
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

D_TABSZ         equ     360             ; (2 pages with the module: a page more
                                        ;   and GIME Desk has no room beside)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     D_TABSZ         ; the driver's table
mod_name        fcs     "Display"

; its window, so TIGER keeps only that area while it is open (0.535): "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"            ; (Settings' window: apps/setframe.inc)
                fcb     191,13
                fdb     0,255
da_start        leax    d_tab,pcr       ; (2026-12-28) the video driver's table and
                ldd     #D_TABSZ        ;   its pages' names, into our own memory:
                jsr     VidSettings     ;   only what this machine's screen has
                bcs     ds_no
                tfr     y,d             ; (the names, from pn_par)
                leay    pn_par,pcr
                pshs    y
                subd    ,s++
                std     pn_nm,pcr
                bra     ds_2
ds_no           ldx     #0              ; (none: said why)
ds_2            leau    pn_par,pcr      ; (0.541: the Panels module draws and
                jsr     UICall          ;   runs it)
                fcb     PE_RUN
                bcc     ds_x
                jmp     RstrAppl        ; (Panels could not be loaded)
ds_x            rts
d_apply         jmp     VidApply

s_title         fcn     "Display"
s_err1          fcn     "The video driver (Video)"
s_err2          fcn     "could not be loaded."

pn_par          fdb     d_apply-pn_par,s_title-pn_par
                fdb     s_err1-pn_par,s_err2-pn_par
                fdb     0               ; (0.623) no note
pn_nm           fdb     0               ; the pages' names: the driver's

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
d_tab           equ     mod_end         ; (D_TABSZ bytes)
