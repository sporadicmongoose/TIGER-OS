; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_basic.asm: back to Color BASIC (from kernal/kernal.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
; (2026-12-23: as as_basic does it (autostart.asm). This code is above
; $8000, so it could not switch the ROMs in itself: the next instruction
; came out of the ROM. A MOOH's MMU was left on too.)
k_ToBasic       jmp     as_basic
