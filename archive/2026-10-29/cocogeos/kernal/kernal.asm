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
JT_CONOUT       lbra    con_out         ; $9809 show A on the test console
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
                lbsr    m_irq
                lbsr    p_tick
                lbsr    ic_tick
                lbsr    sl_tick
k_rti           rti
ki_other        lda     PIA0_DA         ; clear any HSYNC flag
                rti

;----------------------------------------------------------------------
; Test screen
;----------------------------------------------------------------------
TOP_ROW         equ     21
BOT_ROW         equ     22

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

s_title         fcn     "TIGER KERNAL 0.2  PHASE 2"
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
                include "graph.asm"
                include "font.asm"
                include "mouse.asm"
font            include "font8.inc"
kernal_lo_end   equ     *               ; must stay below BUS_HOLE (kcheck.py)

;----------------------------------------------------------------------
; The $BFE0-$BFFF bus hole: padding in the image, never used. The high
; part of the Kernal continues at $C000 (up to $FEFF).
;----------------------------------------------------------------------
                fill    $FF,BUS_HOLE_END-*
kernal_hi       equ     *               ; = $C000
sysfont         include "tiger8.inc"
                include "graph2.asm"
                include "mainloop.asm"
                include "menu.asm"
                include "icon.asm"
                include "dlgbox.asm"
                include "getstr.asm"
                include "gtest.asm"

kernal_end      equ     *
