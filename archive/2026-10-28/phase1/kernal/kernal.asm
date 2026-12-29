; kernal.asm - CoCo GEOS Kernal, Phase 1
;
; Loaded at $9800 by the boot loader (track 34) with the SAM in all-RAM
; mode and interrupts masked. Phase 1 proves the foundations: taking over
; the machine, the 60 Hz interrupt, the keyboard, and surviving the reset
; button. Its screen echoes what is typed.
;
; The jump table at the start is the Kernal's fixed entry list; later
; phases add the GEOS calls after these.

                pragma  6809
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "kvars.inc"
                setdp   0

; Where Color BASIC's reset routine lives. On reset the CPU always fetches
; its reset vector from the ROM, which points here. If the SAM stays in
; all-RAM mode through a reset (unverified either way: checklist), the
; CPU runs the RAM at this address, so the Kernal keeps a landing pad here.
BASIC_RESET     equ     $A027

                org     KERNAL

;----------------------------------------------------------------------
; Jump table
;----------------------------------------------------------------------
JT_COLD         lbra    k_cold          ; $9800 cold start (from the boot loader)
JT_WARM         lbra    k_warm          ; $9803 warm start (after reset)
JT_GETKEY       lbra    kb_get          ; $9806 A = next key, Z set if none
JT_CONOUT       lbra    con_out         ; $9809 show A on the test console

;----------------------------------------------------------------------
; Start-up
;----------------------------------------------------------------------
k_cold          orcc    #CC_I|CC_F
                lds     #STACK_TOP
                clra
                tfr     a,dp
                ldx     #0              ; clear the direct page
kc_clr          clr     ,x+
                cmpx    #$0100
                blo     kc_clr
                lda     #$A5
                sta     <k_coldflag
                bra     k_start

k_land          orcc    #CC_I|CC_F      ; from the $A027 landing pad
                lds     #STACK_TOP
                clra
                tfr     a,dp
                lda     #2
                bra     k_warm2

k_warm          orcc    #CC_I|CC_F      ; from the reset stub
                lds     #STACK_TOP
                clra
                tfr     a,dp
                lda     #1
k_warm2         ldb     <k_coldflag
                cmpb    #$A5
                bne     k_cold          ; memory lost: start from scratch
                sta     <k_howstart
                ldd     <k_resets
                addd    #1
                std     <k_resets

k_start         lbsr    hw_init
                lbsr    reset_hook
                lbsr    kb_init
                lbsr    scr_init
                lbsr    vsync_on
                andcc   #~CC_I          ; IRQ on (FIRQ stays masked)

;----------------------------------------------------------------------
; Main loop: echo keys, show the frame count, blink the cursor
;----------------------------------------------------------------------
main            lbsr    kb_get
                beq     idle
                sta     <k_lastkey
                lbsr    con_out
                lda     <k_lastkey
                ldu     #SCREEN+4*256+11
                lbsr    prhex
                bra     main

idle            ldd     <k_ticks
                cmpd    <k_shown
                beq     blink
                std     <k_shown
                ldu     #SCREEN+3*256+8
                lbsr    prnum
blink           lda     <k_ticks+1      ; cursor on for 16 frames, off for 16
                anda    #$10
                beq     want_off
                tst     <tx_curon
                bne     main
                lbsr    cur_toggle
                bra     main
want_off        tst     <tx_curon
                beq     main
                lbsr    cur_toggle
                bra     main

;----------------------------------------------------------------------
; Interrupts
;----------------------------------------------------------------------
k_irq           lda     PIA0_CB         ; VSYNC flag?
                bpl     ki_other
                lda     PIA0_DB         ; acknowledge
                ldd     <k_ticks
                addd    #1
                std     <k_ticks
                lbsr    kb_scan
k_rti           rti
ki_other        lda     PIA0_DA         ; clear any HSYNC flag
                rti

;----------------------------------------------------------------------
; Test screen
;----------------------------------------------------------------------
TOP_ROW         equ     7
BOT_ROW         equ     21

scr_init        ldx     #SCREEN         ; all white
                ldd     #$FFFF
si_clr          std     ,x++
                cmpx    #SCREEN+SCREEN_SIZE
                blo     si_clr
                clra                    ; black bars, top and bottom
                clrb
                lbsr    fill_row
                ldb     #23
                lbsr    fill_row
                ldx     #SCREEN+5*256+3*32   ; rule under the status lines
                ldd     #0
si_rule         std     ,x++
                cmpx    #SCREEN+5*256+4*32
                blo     si_rule

                lda     #1
                sta     <tx_inv
                leax    s_title,pcr
                lda     #1
                clrb
                lbsr    print
                leax    s_help,pcr
                clra
                ldb     #23
                lbsr    print
                clr     <tx_inv

                leax    s_cold,pcr      ; how we started
                lda     <k_howstart
                beq     si_how
                leax    s_warm,pcr
                cmpa    #1
                beq     si_how
                leax    s_land,pcr
si_how          lda     #1
                ldb     #2
                lbsr    print
                leax    s_frames,pcr
                lda     #1
                ldb     #3
                lbsr    print
                leax    s_resets,pcr
                lda     #16
                ldb     #3
                lbsr    print
                ldd     <k_resets
                ldu     #SCREEN+3*256+23
                lbsr    prnum
                leax    s_key,pcr
                lda     #1
                ldb     #4
                lbsr    print
                lda     <k_lastkey
                ldu     #SCREEN+4*256+11
                lbsr    prhex

                lda     #TOP_ROW
                sta     <tx_top
                lda     #BOT_ROW
                sta     <tx_bot
                lbsr    con_clear
                ldd     <k_ticks
                std     <k_shown
                ldu     #SCREEN+3*256+8
                lbra    prnum

s_title         fcn     "COCO GEOS KERNAL 0.1  PHASE 1"
s_help          fcn     "TYPE, CLEAR TO WIPE, PRESS RESET"
s_cold          fcn     "COLD START"
s_warm          fcn     "WARM START AFTER RESET"
s_land          fcn     "WARM START AFTER RESET (PAD)"
s_frames        fcn     "FRAMES"
s_resets        fcn     "RESETS"
s_key           fcn     "LAST KEY $"

;----------------------------------------------------------------------
; Modules
;----------------------------------------------------------------------
                include "hw.asm"
                include "kbd.asm"
                include "text.asm"

font            include "font8.inc"

;----------------------------------------------------------------------
; Reset landing pad at Color BASIC's reset address (see BASIC_RESET)
;----------------------------------------------------------------------
                ifgt    *-BASIC_RESET
                error   "Kernal code has grown into the reset landing pad at $A027"
                endc
                fill    $12,BASIC_RESET-*       ; NOPs
                orcc    #CC_I|CC_F
                lds     #STACK_TOP
                lbra    k_land
kernal_end      equ     *
