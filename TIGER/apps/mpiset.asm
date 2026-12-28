; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; mpiset.asm - the Multi-Pak panel of System Settings (0.548;
; 2026-11-03: a cartridge whose slot TIGER cannot read is placed by the
; user; 2026-11-09: the Multi-Pak's own settings, there only with the
; Multi-Pak's file in System). The MOOH answers whichever slot is chosen,
; and an IDE interface may answer through any slot but the floppy's, so
; neither's slot can be read: the user says where each one is. The values
; live in the Kernal (mpiCfg: the MOOH's slot, the IDE interface's; 0 not
; placed) and in TIGER Prefs (40-41); the IDE driver uses its slot from the
; next sector on, System Info lists both in their slots. A desk accessory
; kept as a SYSTEM file, drawn and run by the Panels module.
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
mod_name        fcs     "Multi-Pak"

                fcc     "TW"            ; (Settings' window: apps/setframe.inc)
                fcb     191,13
                fdb     0,255
da_start        leax    m_tab,pcr
                leau    pn_par,pcr
                jsr     UICall
                fcb     PE_RUN
                bcc     ds_x
                jmp     RstrAppl        ; (Panels could not be loaded)
ds_x            rts
m_apply         rts                     ; (read where they are used)

m_tab           fdb     mpiCfg
                fcb     40,2
                fcb     ST_CHOICE,0
                fcn     "MOOH memory cartridge in:"
                fcb     5
                fcn     "not here"
                fcn     "Slot 1"
                fcn     "Slot 2"
                fcn     "Slot 3"
                fcn     "Slot 4"
                fcb     ST_CHOICE,1
                fcn     "IDE hard drive interface in:"
                fcb     5
                fcn     "found by TIGER"
                fcn     "Slot 1"
                fcn     "Slot 2"
                fcn     "Slot 3"
                fcn     "Slot 4"
                fcb     0

s_title         fcn     "Multi-Pak"
s_err1          fcn     ""
s_err2          fcn     ""

pn_par          fdb     m_apply-pn_par,s_title-pn_par
                fdb     s_err1-pn_par,s_err2-pn_par
                fdb     0               ; (0.623) no note
                fdb     s_pg-pn_par
s_pg            fcn     "Memory"
                fcn     "Hard drive"
                fcn     "More"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
