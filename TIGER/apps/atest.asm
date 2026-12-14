; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; atest.asm (0.708) - "A Test": the starter of a test A program (the test
; disk only); its image is apps/atest_img.asm, joined by tools/mkaprog.py.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "aksyms.inc"
A_NAME          macro
                fcs     "A Test"
                endm
                include "astart.inc"
