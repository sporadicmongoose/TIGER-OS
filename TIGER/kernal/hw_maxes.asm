; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_maxes.asm: the joystick axes (from kernal/mouse.asm)
; (2026-12-22: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
mr_ax0          lda     PIA0_CA         ; (0.602) the mux lines kept: they are
                ldb     PIA0_CB         ;   the sound's source too (the Speech/
                pshs    d               ;   Sound Cartridge's: Sound Library)
                lda     joyPort         ; X: mux 0 (right), 2 (left); Y: 1, 3
                anda    #1
                lsla
                pshs    a
                lbsr    m_zone
                stb     <m_dx
                lda     ,s+
                inca
                lbsr    m_zone
                stb     <m_dy
                puls    d
                sta     PIA0_CA
                stb     PIA0_CB
