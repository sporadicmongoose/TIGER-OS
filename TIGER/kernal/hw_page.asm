; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_page.asm: the SAM display offset (from kernal/graph.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
k_ShowPage      sta     SAM_F2C
                sta     SAM_F3C
                rts
