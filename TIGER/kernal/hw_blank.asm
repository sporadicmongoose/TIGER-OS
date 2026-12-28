; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_blank.asm: a Color Computer 3's screen dark until its video driver is
; in (2026-12-28; the owner: "drivers can load before the OS so that video
; drivers can initialize the correct video mode"). scr_dark: every palette
; register black, so the VDG's 256 x 192 the Kernal starts in is never seen;
; Start-up's first step is VidApply, which sets the mode and its colours.
; scr_lit: no Start-up or no driver: that screen after all, black and white.
scr_dark        lda     mmuKind
                cmpa    #2
                bne     sdk_x
                ldx     #GIME_PAL0
sdk_l           clr     ,x+
                cmpx    #GIME_PAL0+16
                blo     sdk_l
sdk_x           rts
scr_lit         lda     mmuKind
                cmpa    #2
                bne     sdk_x
                ldd     #$123F          ; (RG6's: green; white)
                sta     GIME_PAL0+9
                stb     GIME_PAL0+11
                rts
