; kvars.inc - Kernal variables in the direct page ($40-$FF)
;
; $00-$1F are r0-r15 and $20-$3F a0-a15 (calling convention); the Kernal's
; own working variables start at $40.

k_ticks         equ     $40             ; 16-bit, +1 every VSYNC (60 Hz)
k_resets        equ     $42             ; 16-bit, warm starts after reset
k_tmp           equ     $44             ; 16-bit scratch
k_digit         equ     $46

kb_head         equ     $48             ; keyboard ring buffer: write index
kb_tail         equ     $49             ;                       read index
kb_shift        equ     $4A             ; nonzero while SHIFT is held
kb_jmask        equ     $4B             ; rows pulled low by joystick buttons
kb_prev         equ     $50             ; 8 bytes: previous scan, one per column
kb_cur          equ     $58             ; 8 bytes: current scan

tx_col          equ     $60             ; text cursor, 8x8 cells
tx_row          equ     $61
tx_top          equ     $62             ; first row of the typing area
tx_bot          equ     $63             ; last row of the typing area
tx_curon        equ     $64             ; cursor currently drawn
k_coldflag      equ     $65             ; $A5 once a cold start has run
tx_inv          equ     $66             ; nonzero: white text on black
kb_row          equ     $67             ; scan loop row counter
k_shown         equ     $68             ; 16-bit, frame count last displayed
k_lastkey       equ     $6A             ; last key code read
k_howstart      equ     $6B             ; 0 cold, 1 warm via BASIC's reset hook,
                                        ; 2 warm via the $A027 landing pad

; Kernal version
KV_MAJOR        equ     0
KV_MINOR        equ     1
