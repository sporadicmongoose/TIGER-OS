; hw.asm - platform services: hardware set-up, vectors, reset hook
;
; Part of the platform layer (layer 1). Only this layer and the drivers
; touch the PIAs and the SAM.

;----------------------------------------------------------------------
; hw_init: put the machine in a known state. Interrupts must be masked.
;   - PIAs set up as Color BASIC sets them, all interrupt sources off
;   - SAM in all-RAM mode
;   - secondary vectors at $0100-$0111 (these are what the CPU uses, as
;     Phase 0 confirmed), plus RAM vectors at $BFF2 for safety
;   - PMODE 4 screen at $0400, white
;----------------------------------------------------------------------
hw_init         clr     DSKREG          ; drive motors off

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
                leax    k_rti,pcr
                sta     SV_SWI3
                stx     SV_SWI3+1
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
                ldx     #SV_SWI3        ; RAM vectors, pointing at the same
                stx     VEC_SWI3
                ldx     #SV_SWI2
                stx     VEC_SWI2
                ldx     #SV_FIRQ
                stx     VEC_FIRQ
                ldx     #SV_IRQ
                stx     VEC_IRQ
                ldx     #SV_SWI
                stx     VEC_SWI
                ldx     #SV_NMI
                stx     VEC_NMI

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
                ora     #VDG_PMODE4|VDG_CSS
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
