; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; tiger.inc - everything a TIGER program needs, in one line.
;
; A program that wants less can include the parts by themselves. None of
; them makes any code: they are equates and macros. Not included here,
; because programs must not use them: hw.inc (the hardware itself) and
; memmap.inc (the whole memory map: tigerpub.inc is the part that is yours).
;----------------------------------------------------------------------
                include "geosregs.inc"  ; r0-r15, a0-a15
                include "geosconst.inc" ; constants, keys, error codes
                include "geosvars.inc"  ; the Kernal's public variables
                include "tigerpub.inc"  ; scrWidth, platCaps, dataFileName, ...
                include "module.inc"    ; the module header
                include "geosapi.inc"   ; the calls
                include "displib.inc"   ; DM: the Display Manager
                include "uilib.inc"     ; UI, UIL: windows, lists, buttons
                include "iolib.inc"     ; IO: devices, the registry
