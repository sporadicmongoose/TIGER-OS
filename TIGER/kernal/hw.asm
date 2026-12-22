; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hw.asm - platform services: hardware set-up, vectors, reset hook
;
; Part of the platform layer (layer 1). Only this layer and the drivers
; touch the PIAs and the SAM.

;----------------------------------------------------------------------
; hw_init: put the machine in a known state. Interrupts must be masked.
;   - PIAs set up as Color BASIC sets them, all interrupt sources off
;   - SAM in all-RAM mode
;   - secondary vectors at $0100-$0111 (these are what the CPU uses, as
;     Phase 0 confirmed); no RAM vectors at $BFF2, which is inside the
;     bus hole and never written (see BUS_HOLE in memmap.inc)
;   - PMODE 4 screen at $0400, white
;----------------------------------------------------------------------
hw_init                                 ; (drive motors: the disk driver's
                                        ;   DV_INIT, 0.543)

                clr     PIA0_CA         ; PIA0 A: keyboard rows, all inputs
                clr     PIA0_DA
                lda     #$34
                sta     PIA0_CA
                clr     PIA0_CB         ; PIA0 B: column strobes, outputs
                lda     #$FF
                sta     PIA0_DB
                lda     #$34
                sta     PIA0_CB
                clr     PIA1_CA         ; PIA1 A: DAC and serial out, cassette in
                lda     #$FE
                sta     PIA1_DA
                lda     #$34
                sta     PIA1_CA
                clr     PIA1_CB         ; PIA1 B: VDG mode and sound out
                lda     #$FA
                sta     PIA1_DB
                lda     #$34
                sta     PIA1_CB
                lda     #$FF
                sta     PIA0_DB         ; no keyboard column selected
                lda     PIA0_DA         ; clear any pending flags
                lda     PIA0_DB
                lda     PIA1_DA
                lda     PIA1_DB

                sta     SAM_TYS         ; all-RAM mode

                lda     #OP_JMP         ; secondary vectors
                leax    fc_swi3,pcr     ; SWI3: far calls
                sta     SV_SWI3
                stx     SV_SWI3+1
                leax    k_rti,pcr
                sta     SV_SWI2
                stx     SV_SWI2+1
                sta     SV_SWI
                stx     SV_SWI+1
                sta     SV_NMI
                stx     SV_NMI+1
                sta     SV_FIRQ
                stx     SV_FIRQ+1
                leax    k_irq,pcr
                sta     SV_IRQ
                stx     SV_IRQ+1

                sta     SAM_V0C         ; SAM mode 110: 256x192 x 1 bit
                sta     SAM_V1S
                sta     SAM_V2S
                sta     SAM_F0C         ; display offset 2 x 512 = $0400
                sta     SAM_F1S
                sta     SAM_F2C
                sta     SAM_F3C
                sta     SAM_F4C
                sta     SAM_F5C
                sta     SAM_F6C
                lda     PIA1_DB
                anda    #$07
                ora     #VDG_RG6|VDG_CSS
                sta     PIA1_DB
                rts

; vsync_on: enable the 60 Hz VSYNC interrupt (PIA0 CB1)
vsync_on        lda     PIA0_CB
                ora     #$01
                sta     PIA0_CB
                lda     PIA0_DB
                rts

;----------------------------------------------------------------------
; reset_hook: make the reset button come back to the Kernal.
; Color BASIC's reset routine (running from ROM, map type 0) jumps to the
; address in RSTVEC if RSTFLG = $55 and that routine starts with a NOP.
; In ROM mode $8000-$FEFF reads as ROM, so the routine must live in low
; RAM: a small stub at RESET_STUB switches to all-RAM mode and enters the
; Kernal's warm start through the jump table.
;----------------------------------------------------------------------
reset_hook      leax    rstub,pcr
                ldu     #RESET_STUB
                ldb     #rstub_len
rh_copy         lda     ,x+
                sta     ,u+
                decb
                bne     rh_copy
                ldx     #RESET_STUB
                stx     RSTVEC
                lda     #$55
                sta     RSTFLG
                rts

rstub           nop                     ; Color BASIC checks for this NOP
                orcc    #CC_I|CC_F
                sta     SAM_TYS
                lds     #STACK_TOP
                jmp     JT_WARM
rstub_len       equ     *-rstub
                ifgt    rstub_len-14
                error   "reset stub larger than its slot"
                endc

;----------------------------------------------------------------------
; mooh_init: a MOOH memory cartridge (2026-11-02; registers from
; XRoar's mooh.c) gives virtual memory 62 blocks of 8K (moohN; 0 without
; one). Found by writing a task register and reading it back (nothing
; answers there on a plain CoCo 2). With its MMU on, $E000-$FEFF is always
; cartridge RAM, so the Kernal's top part is copied into block $3E first
; (through the free pool, empty at start-up); every other 8K stays the
; CoCo's own ($3F), where the VDG reads the screen. After a reset the MOOH
; is off again: a warm start maps block $3E back as it was (the running
; Kernal, as the CoCo's RAM would be), a cold start copies again.
; Interrupts are off here (start-up).
;----------------------------------------------------------------------
mooh_init       clr     moohN
                clr     mmuKind
                clr     moohB0
                lbsr    cc3_init        ; a CoCo 3 (util.asm: no room here)
                tst     mmuKind
                lbne    mo_x
                lda     #$15            ; there?
                sta     MOOH_TR0
                lda     MOOH_TR0
                anda    #$3F
                cmpa    #$15
                lbne    mo_x
                lda     #$2A
                sta     MOOH_TR0
                lda     MOOH_TR0
                anda    #$3F
                cmpa    #$2A
                bne     mo_x
                ldx     #MOOH_TR0       ; task 0: all the CoCo's own,
                lda     #MOOH_OWN       ;   the top part in block $3E
mo_t            sta     ,x+
                cmpx    #MOOH_TR0+7
                blo     mo_t
                lda     #MOOH_KBLK
                sta     ,x
                clr     MOOH_TASK
                tst     <k_howstart     ; warm: block $3E is the Kernal
                bne     mo_on
                ldx     #$E000          ; cold: the top part to the pool...
                ldu     #FREE_POOL
mo_c1           ldd     ,x++
                std     ,u++
                cmpx    #$FF00
                blo     mo_c1
                lda     #$40            ; ...the MMU on...
                sta     MOOH_INIT0
                ldx     #FREE_POOL      ; ...and into block $3E
                ldu     #$E000
mo_c2           ldd     ,x++
                std     ,u++
                cmpu    #$FF00
                blo     mo_c2
mo_on           lda     #$40
                sta     MOOH_INIT0
                tst     <k_howstart     ; (0.709) cold: segments 2-6 copied
                bne     mo_wm           ;   into blocks $39-$3D through the
                ldx     #$4000          ;   window ($2000; segment 1 is only
                lda     #MOOH_SYS+2     ;   the paging window on a MOOH: its
                sta     MOOH_TR0+1      ;   block $38 needs no copy)
mo_s            ldu     #$2000
mo_cp           ldd     ,x++
                std     ,u++
                cmpu    #$4000
                blo     mo_cp
                inc     MOOH_TR0+1
                cmpx    #$E000
                blo     mo_s
mo_wm           ldx     #MOOH_TR0+1     ; the system's map: segments 1-6
                lda     #MOOH_SYS+1     ;   in blocks $38-$3D (0 stays own,
mo_m            sta     ,x+             ;   where the VDG reads the screen)
                inca
                cmpa    #MOOH_SYS+7
                blo     mo_m
                lda     #MOOH_SYS+1     ; blocks 0-$37 for virtual memory
                sta     moohN
                lda     #1
                sta     mmuKind
mo_x            lbra    plat_init       ; (2026-12-22) platID and platCaps, then back

