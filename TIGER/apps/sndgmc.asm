; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sndgmc.asm - "Sound GMC": the Sound Library's driver module for the Games Master
; Cartridge
; (2026-12-28; the driver itself: apps/snd_gmc.asm). Loaded when it is the
; device in use, let go at SN_CLOSE. It stays in near memory: its loops and
; its waits are timed.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "soundlib.inc"
SND_GMC         equ     1
                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     sd_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Sound GMC"
sd_exports      fdb     gmc_drv
                include "snd_gmc.asm"
                include "../drivers/snddrv.inc"
                include "snd_tab.inc"
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
