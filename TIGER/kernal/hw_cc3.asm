; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw_cc3.asm: a Color Computer 3 found and set up (from kernal/start.asm)
; (2026-12-23: the hardware layer: code that names a register, in a file
; of its own, included where it was: the Kernal's bytes are unchanged)
;----------------------------------------------------------------------
; cc3_init (from mooh_init): mmuKind 2 and moohN, moohB0 set on a CoCo 3
cc3_init
                lda     GIME_PAL0       ; a CoCo 3: its RAM past the 64K is
                pshs    a               ;   used as a MOOH's would be (the
                lda     #$15            ;   user, 2026-11-03); its palette
                sta     GIME_PAL0       ;   registers answer (on a CoCo 2
                lda     GIME_PAL0       ;   nothing does)
                anda    #$3F
                cmpa    #$15
                bne     c3_no
                lda     #$2A
                sta     GIME_PAL0
                lda     GIME_PAL0
                anda    #$3F
                cmpa    #$2A
                bne     c3_no
                puls    a
                sta     GIME_PAL0
                bra     c3_go
c3_no           puls    a
                sta     GIME_PAL0
                rts

; a CoCo 3: the 64K as BASIC maps it (blocks $38-$3F, task 0), and the rest
; of its RAM for virtual memory: 128K (block numbers' top bits ignored:
; block $00 is block $30) gives $30-$37, 512K gives $00-$37. Tested through
; segment 3 ($6000, the free pool) with interrupts off.
c3_go           sta     SAM_R1S         ; double speed, 1.79 MHz (
                                        ;   2026-11-03: by default on a CoCo 3)
                lda     #GIME_INIT0
                sta     MOOH_INIT0
                ldx     #MOOH_TR0
                lda     #GIME_OWN
c3_t            sta     ,x+
                inca
                cmpx    #MOOH_TR0+8
                blo     c3_t
                clr     MOOH_TASK
                lda     #$30
                sta     MOOH_TR0+3
                lda     #$A5
                sta     $6000
                clr     MOOH_TR0+3
                lda     #$5A
                sta     $6000
                lda     #$30
                sta     MOOH_TR0+3
                ldb     $6000
                lda     #GIME_OWN+3
                sta     MOOH_TR0+3
                lda     #$38            ; 512K: 56 blocks from $00
                cmpb    #$5A
                bne     c3_n
                lda     #$30            ; 128K: 8 from $30
                sta     moohB0
                lda     #8
c3_n            sta     moohN
                lda     #2
                sta     mmuKind
                rts
