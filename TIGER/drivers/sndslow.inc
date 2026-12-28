; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; sndslow.inc - a Color Computer 3 at 0.89 MHz while the Speech/Sound
; Cartridge is used (apps/snd_ssc.asm says why), then fast again
ssc_slow        pshs    cc,a
                lda     mmuKind
                cmpa    #2
                bne     ssl_x
                sta     $FFD8
ssl_x           puls    cc,a,pc
ssc_fast        pshs    cc,a
                lda     mmuKind
                cmpa    #2
                bne     ssf_x
                tst     sm_hold,pcr     ; (a song: slow to its end)
                bne     ssf_x
                tst     sm_vm,pcr       ; (a note is held: still slow)
                bne     ssf_x
                sta     $FFD9
ssf_x           puls    cc,a,pc
