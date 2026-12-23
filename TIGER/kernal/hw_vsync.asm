; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_vsync.asm: the frame interrupt switched on (from kernal/hw.asm)
; (2026-12-23: moved after the reset landing pad, to make room before it
; for MACall in TIGER's jump table)
; vsync_on: enable the 60 Hz VSYNC interrupt (PIA0 CB1)
vsync_on        lda     PIA0_CB
                ora     #$01
                sta     PIA0_CB
                lda     PIA0_DB
                rts
