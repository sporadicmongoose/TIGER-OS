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
                include "module.inc"
                include "kvars.inc"
                include "geosregs.inc"
                include "geosconst.inc"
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
JT_CONOUT       rts                     ; $9809 was the Phase 1 test console
                fill    $12,2           ;   (removed); slot kept so the table is fixed
                fill    $12,GEOS_JT-*   ; pad to the GEOS jump table

;----------------------------------------------------------------------
; GEOS jump table: official order and names (geosRoutines), fixed address
;----------------------------------------------------------------------
                ifne    *-GEOS_JT
                error   "GEOS jump table is not at GEOS_JT"
                endc
                include "geosjt.inc"
GEOS_JT_END     equ     *

; Calls not written yet: return with carry set and an error code in X
; (GEOS reports disk errors in X; $0D = UNKNOWN_ERROR is not standard,
; so use $FF here) so callers fail safely instead of crashing.
k_unimpl        ldx     #$00FF
                orcc    #CC_C
                rts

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

k_start         ldx     #SYS_TABLES     ; clear the Kernal's tables, vectors
ks_clr          clr     ,x+             ;   and process table ($0130-$027F)
                cmpx    #STACK_BASE
                blo     ks_clr
                lbsr    hw_init
                lbsr    mm_init         ; page allocator, before anything allocates
                lbsr    reset_hook
                lbsr    kb_init
                lbsr    scr_init
                lda     #$C0            ; GEOS default: front and back screens
                sta     <dispBufferOn
                clra
                jsr     SetPattern
                lbsr    t_init
                lbsr    m_init
                lbsr    hi_init
                lbsr    dk_init
                lbsr    gtest
                ldx     #SCREEN         ; back screen = the start-up screen
bk_cp           ldd     ,x
                std     BACKBUF-SCREEN,x
                leax    2,x
                cmpx    #SCREEN+SCREEN_SIZE
                blo     bk_cp
                clr     <dlg_on
                clr     ov_on
                lbsr    vsync_on
                andcc   #~CC_I          ; IRQ on (FIRQ stays masked)
                lbra    app_start       ; the test app; it ends in MainLoop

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
                lbsr    k_InterruptMain ; dispatch frame interrupt
                lbsr    p_tick
                lbsr    ic_tick
                lbsr    sl_tick
k_rti           rti
ki_other        lda     PIA0_DA         ; clear any HSYNC flag
                rti

;----------------------------------------------------------------------
; InterruptMain ($C100): GEOS frame/timer interrupt routine
;----------------------------------------------------------------------
k_InterruptMain
                lbsr    m_irq
                ; advance random seed
                ldd     random
                lsra
                rorb
                eora    #$B4
                std     random
                rts

;----------------------------------------------------------------------
; FirstInit ($C271): Part of GEOS bootup process
;----------------------------------------------------------------------
k_FirstInit     lbsr    hw_init
                lbsr    kb_init
                lbsr    scr_init
                jsr     OpenDisk
                rts

;----------------------------------------------------------------------
; ToBasic ($C241): Return to Color BASIC
;----------------------------------------------------------------------
k_ToBasic       orcc    #CC_I|CC_F      ; disable interrupts
                lda     PIA1_DB
                anda    #^VDG_MASK
                sta     PIA1_DB
                sta     SAM_V0C
                sta     SAM_V1C
                sta     SAM_V2C
                sta     SAM_F0C
                sta     SAM_F1S
                sta     SAM_F2C
                sta     SAM_F3C
                sta     SAM_F4C
                sta     SAM_F5C
                sta     SAM_F6C
                sta     SAM_TYC         ; map type 0: BASIC ROM
                jmp     BASIC_RESET

;----------------------------------------------------------------------
; Panic ($C2C2): Draw system error alert with calling address and halt
;----------------------------------------------------------------------
k_Panic         orcc    #CC_I|CC_F
                ldd     ,s              ; return address
                subd    #3
                leax    panic_addr,pcr
                bsr     panic_fmt_hex
                leax    dlg_panic,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     k_warm

panic_fmt_hex   pshs    d
                tfr     a,b
                bsr     pfh_byte
                puls    d
                tfr     b,a
                tfr     a,b
                bsr     pfh_byte
                rts

pfh_byte        pshs    b
                lsrb
                lsrb
                lsrb
                lsrb
                bsr     pfh_nibble
                puls    b
                andb    #$0F
                bsr     pfh_nibble
                rts

pfh_nibble      cmpb    #9
                bls     pfn_dig
                addb    #'A'-'0'-10
pfn_dig         addb    #'0
                stb     ,x+
                rts

dlg_panic       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,36
                fdb     panic_str
                fcb     OK,16,70
                fcb     0

panic_str       fcb     BOLDON
                fcc     "System error near $"
panic_addr      fcc     "0000"
                fcb     0

;----------------------------------------------------------------------
; Test screen
;----------------------------------------------------------------------
scr_init        ldx     #SCREEN         ; all white; the deskTop draws the rest
                ldd     #$FFFF
si_clr          std     ,x++
                cmpx    #SCREEN+SCREEN_SIZE
                blo     si_clr
                rts

; stamp: button test. First click opens a "dialog" at the pointer, drawn
; on the front screen only; the next click closes it with RecoverRectangle.
stamp           tst     <mouseData      ; GEOS calls us on release too
                bpl     st_go
                rts
st_go           tst     <dlg_on
                bne     st_close
st_open         tst     <dlg_on
                beq     st_o2
                rts
st_o2
                lda     #$80            ; front screen only, as GEOS dialogs
                sta     <dispBufferOn
                ldb     <mouseYPos      ; box 72 x 30, kept on the screen
                cmpb    #SCR_HEIGHT-31
                bls     st_y
                ldb     #SCR_HEIGHT-31
st_y            stb     <r2L
                addb    #29
                stb     <r2H
                ldd     <mouseXPos
                cmpd    #SCR_WIDTH-73
                bls     st_x
                ldd     #SCR_WIDTH-73
st_x            std     <r3
                addd    #71
                std     <r4
                clra                    ; white box, black frame
                jsr     SetPattern
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                ldd     <r3
                addd    #6
                std     <r11
                lda     <r2L
                adda    #12
                sta     <r1H
                leax    s_dlg1,pcr
                stx     <r0
                jsr     PutString
                ldd     <r3
                addd    #6
                std     <r11
                lda     <r2L
                adda    #23
                sta     <r1H
                leax    s_dlg2,pcr
                stx     <r0
                jsr     PutString
                ldd     <r2             ; remember the box
                std     dlg_box
                ldd     <r3
                std     dlg_box+2
                ldd     <r4
                std     dlg_box+4
                lbsr    ov_set          ; protect it while it is open
                lda     #$C0
                sta     <dispBufferOn
                lda     #1
                sta     <dlg_on
                rts
st_close        tst     <dlg_on
                bne     st_c2
                rts
st_c2           ldd     dlg_box
                std     <r2
                ldd     dlg_box+2
                std     <r3
                ldd     dlg_box+4
                std     <r4
                lbsr    ov_clear
                jsr     RecoverRectangle
                clr     <dlg_on
                rts

s_dlg1          fcc     "A dialog box"
                fcb     0
s_dlg2          fcc     "Click to close"
                fcb     0


;----------------------------------------------------------------------
; Modules
;----------------------------------------------------------------------
                include "hw.asm"
                include "kbd.asm"

;----------------------------------------------------------------------
; Reset landing pad ($A027). On reset the CPU always takes its vector
; from the ROM, which points at Color BASIC's reset routine. If the SAM
; keeps all-RAM mode through the reset, that address is RAM, so the CPU
; runs whatever the Kernal has there. This JMP catches it and warm-starts
; through k_land instead of executing mid-instruction. The fill fails the
; build if the modules above ever grow past the pad.
; Kept unconditional by the user's decision (2026-10-29). On a standard
; board the reset circuit clears the SAM control register and releases SAM
; reset before the MPU ("The FACTS", SAM External Reset, diode D3), so map
; type returns to 0 and $A027 is ROM again; the pad is for modified boards
; and turns a hard crash into a clean warm start either way.
;----------------------------------------------------------------------
                fill    $12,BASIC_RESET-*   ; pad up to the landing pad
landing_pad     equ     *                   ; must = BASIC_RESET (kcheck.py)
                jmp     k_land

                include "memory.asm"
                include "module.asm"
                include "graph.asm"
                include "font.asm"
                include "mouse.asm"
                include "filedup.asm"
                include "dt_dialogs_low.asm"
kernal_lo_end   equ     *               ; must stay below BUS_HOLE (kcheck.py)

;----------------------------------------------------------------------
; The $BFE0-$BFFF bus hole: padding in the image, never used. The high
; part of the Kernal continues at $C000 (up to $FEFF).
;----------------------------------------------------------------------
                fill    $FF,BUS_HOLE_END-*
kernal_hi       equ     *               ; = $C000
sysfont         include "tiger8.inc"
                include "graph2.asm"
                include "util.asm"
                include "disk.asm"
                include "rbf.asm"
                include "files.asm"
                include "mainloop.asm"
                include "menu.asm"
                include "icon.asm"
                include "dlgbox.asm"
                include "getstr.asm"
                include "desktop.asm"

kernal_end      equ     *
