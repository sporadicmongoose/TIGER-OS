; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; boottest.asm - TIGER Phase 0 test boot track
;
; Loaded by Disk BASIC 1.1's DOS command from track 34. It takes over the
; machine the way the real TIGER boot loader will, and reports what it
; finds on a PMODE 4 screen:
;
;   1. the whole boot track arrived (checksum over all 18 sectors)
;   2. it is running at the expected load address ($2600)
;   3. the SAM's all-RAM mode works (RAM test over $8000-$FEFF)
;   4. where the CPU takes its interrupt vectors from in all-RAM mode:
;      RAM at $BFF2-$BFFF, or still the BASIC ROM (which points at the
;      secondary vectors at $0100-$0111). Both are installed, each with
;      its own counter, so exactly one counter climbs.
;   5. PMODE 4 at $0400, plus an artifact-colour bar and dither swatches
;
; Items 1, 2 and 4 answer facts-to-verify checklist items 1 and 2.

                pragma  6809
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"

                ifne    SCREEN-$0400
                error   "boottest assumes the screen is at $0400"
                endc

; Direct-page variables (DP = 0)
v_cnt_ram       equ     $40             ; 16-bit: IRQs that came via RAM $BFF8
v_digit         equ     $42
v_tmp           equ     $43             ; 16-bit
v_w             equ     $45             ; fill width, bytes
v_h             equ     $46             ; fill height, lines
v_p0            equ     $47             ; pattern for even lines
v_p1            equ     $48             ; pattern for odd lines
v_bootok        equ     $49
v_ramerr        equ     $4A
v_cnt_rom       equ     $4B             ; 16-bit: IRQs that came via $010C

RESCOL          equ     26              ; column where results are printed

                org     BOOT_LOAD
                fcc     "OS"            ; Disk BASIC's DOS command requires this

;----------------------------------------------------------------------
; Take over the machine
;----------------------------------------------------------------------
entry           orcc    #CC_I|CC_F      ; nothing may interrupt the takeover
                lds     #STACK_TOP
                clra
                tfr     a,dp
                sta     DSKREG          ; drive motors off, no drive selected

                ; quiet all four PIA interrupt sources, clear pending flags
                lda     PIA0_CA
                anda    #$FE
                sta     PIA0_CA
                lda     PIA0_CB
                anda    #$FE
                sta     PIA0_CB
                lda     PIA1_CA
                anda    #$FE
                sta     PIA1_CA
                lda     PIA1_CB
                anda    #$FE
                sta     PIA1_CB
                lda     PIA0_DA
                lda     PIA0_DB
                lda     PIA1_DA
                lda     PIA1_DB

;----------------------------------------------------------------------
; "TIGER BOOT" on the 32x16 text screen, in homage to OS-9's "OS9 BOOT".
; In the real boot loader it stays up while the Kernal loads; here it is
; held for 90 frames (about 1.5 s), timed by polling the VSYNC flag.
;----------------------------------------------------------------------
                sta     SAM_V0C         ; SAM mode 0: alphanumeric
                sta     SAM_V1C
                sta     SAM_V2C
                sta     SAM_F0C         ; text screen at $0400
                sta     SAM_F1S
                sta     SAM_F2C
                sta     SAM_F3C
                sta     SAM_F4C
                sta     SAM_F5C
                sta     SAM_F6C
                lda     PIA1_DB
                anda    #$07            ; VDG text mode, normal colours
                sta     PIA1_DB
                ldx     #SCREEN         ; clear: $60 is a blank green cell
                ldd     #$6060
gb_clear        std     ,x++
                cmpx    #SCREEN+512
                blo     gb_clear
                ldx     #SCREEN
                leay    s_geosboot,pcr
gb_text         lda     ,y+
                beq     gb_wait
                cmpa    #$40            ; VDG codes: $40-$7F are dark on green;
                bhs     gb_put          ; punctuation, digits and space need +$40
                adda    #$40
gb_put          sta     ,x+
                bra     gb_text
gb_wait         ldb     #90
gb_frame        lda     PIA0_DB         ; clear the VSYNC flag
gb_poll         lda     PIA0_CB
                bpl     gb_poll         ; bit 7 = VSYNC has occurred
                decb
                bne     gb_frame

;----------------------------------------------------------------------
; 1. Did the whole track arrive? Sum every byte but the last two and
;    compare with the checksum mkdsk.py stored there.
;----------------------------------------------------------------------
                clr     <v_bootok
                ldx     #BOOT_LOAD
                ldu     #0
cs_loop         ldb     ,x+
                clra
                leau    d,u
                cmpx    #BOOT_END-2
                blo     cs_loop
                cmpu    BOOT_END-2
                bne     cs_done
                inc     <v_bootok
cs_done

;----------------------------------------------------------------------
; 3. Install vectors both ways, then switch the SAM to all-RAM mode.
;    - secondary vectors at $0100-$0111 (used if vectors still come
;      from the BASIC ROM)
;    - RAM vectors at $BFF2-$BFFF (used if the SAM fetches them from RAM)
;----------------------------------------------------------------------
                lda     #OP_JMP
                leax    rti_handler,pcr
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
                leax    irq_rom,pcr
                sta     SV_IRQ
                stx     SV_IRQ+1

                sta     SAM_TYS
                leax    irq_ram,pcr
                stx     VEC_IRQ
                leax    rti_handler,pcr
                stx     VEC_FIRQ
                stx     VEC_NMI
                stx     VEC_SWI
                stx     VEC_SWI2
                stx     VEC_SWI3

                ; RAM test: one byte in every page from $80 to $FE except
                ; $BF (which holds the vectors). Writes $55 then $AA and
                ; reads each back; ROM would fail.
                clr     <v_ramerr
                lda     #$80
rt_loop         cmpa    #$BF
                beq     rt_next
                pshs    a
                ldb     #$80
                tfr     d,x
                ldb     ,x
                pshs    b
                lda     #$55
                sta     ,x
                cmpa    ,x
                bne     rt_bad
                lda     #$AA
                sta     ,x
                cmpa    ,x
                beq     rt_ok
rt_bad          inc     <v_ramerr
rt_ok           puls    b
                stb     ,x
                puls    a
rt_next         inca
                cmpa    #$FF
                bne     rt_loop

;----------------------------------------------------------------------
; 5. PMODE 4 screen at $0400
;----------------------------------------------------------------------
                sta     SAM_V0C         ; SAM mode 110 = 256x192 x 1 bit
                sta     SAM_V1S
                sta     SAM_V2S
                sta     SAM_F0C         ; offset 2 x 512 = $0400
                sta     SAM_F1S
                sta     SAM_F2C
                sta     SAM_F3C
                sta     SAM_F4C
                sta     SAM_F5C
                sta     SAM_F6C
                lda     PIA1_DB
                anda    #$07            ; keep sound and serial bits
                ora     #VDG_PMODE4|VDG_CSS
                sta     PIA1_DB

                ; clear to white (CSS=1: 1 = buff/white, 0 = black)
                ldx     #SCREEN
                ldd     #$FFFF
clr_loop        std     ,x++
                cmpx    #SCREEN+SCREEN_SIZE
                blo     clr_loop

                lbsr    draw_frame
                lbsr    draw_tests
                lbsr    draw_text

;----------------------------------------------------------------------
; 4. Turn on the 60 Hz VSYNC interrupt (PIA0 CB1); show both counters.
;----------------------------------------------------------------------
                ldd     #0
                std     <v_cnt_ram
                std     <v_cnt_rom
                lda     PIA0_CB
                ora     #$01
                sta     PIA0_CB
                lda     PIA0_DB         ; clear a pending flag
                andcc   #~CC_I&$FF

main_loop       ldd     <v_cnt_ram
                ldu     #SCREEN+7*256+RESCOL-1
                lbsr    prnum
                ldd     <v_cnt_rom
                ldu     #SCREEN+8*256+RESCOL-1
                lbsr    prnum
                bra     main_loop

;----------------------------------------------------------------------
; Interrupt handlers: one per route, each with its own counter
;----------------------------------------------------------------------
irq_ram         lda     PIA0_DB         ; acknowledge VSYNC
                ldd     <v_cnt_ram
                addd    #1
                std     <v_cnt_ram
                rti
irq_rom         lda     PIA0_DB
                ldd     <v_cnt_rom
                addd    #1
                std     <v_cnt_rom
rti_handler     rti

;----------------------------------------------------------------------
; Screen drawing
;----------------------------------------------------------------------

; draw_frame: one-pixel black frame inset 8 pixels from each side
draw_frame      ldx     #SCREEN+4*32+1
                lbsr    hline
                ldx     #SCREEN+187*32+1
                lbsr    hline
                ldx     #SCREEN+4*32
                ldb     #184
df_loop         lda     1,x
                anda    #$7F            ; x = 8
                sta     1,x
                lda     30,x
                anda    #$FE            ; x = 247
                sta     30,x
                leax    32,x
                decb
                bne     df_loop
                rts

; hline: clear bytes 1-30 of the line at X (a black line, x = 8-247)
hline           ldb     #30
hl_loop         clr     ,x+
                decb
                bne     hl_loop
                rts

; draw_tests: artifact bar and dither swatches
draw_tests      ldx     #SCREEN+11*256+4    ; artifact bar, text rows 11-12
                lda     #24
                sta     <v_w
                lda     #16
                sta     <v_h
                lda     #$AA
                sta     <v_p0
                sta     <v_p1
                lbsr    fillblk

                lda     #6                  ; three dither swatches, rows 16-17
                sta     <v_w
                ldx     #SCREEN+16*256+4    ; 25% black
                lda     #16
                sta     <v_h
                lda     #$77
                sta     <v_p0
                lda     #$DD
                sta     <v_p1
                lbsr    fillblk
                ldx     #SCREEN+16*256+13   ; 50% black
                lda     #16
                sta     <v_h
                lda     #$AA
                sta     <v_p0
                lda     #$55
                sta     <v_p1
                lbsr    fillblk
                ldx     #SCREEN+16*256+22   ; 75% black
                lda     #16
                sta     <v_h
                lda     #$88
                sta     <v_p0
                lda     #$22
                sta     <v_p1
                lbsr    fillblk
                rts

; fillblk: X = top-left byte, v_w = width in bytes, v_h = height in lines,
;          v_p0 / v_p1 = patterns for alternate lines. Destroys v_h.
fillblk         pshs    d,x,y
fb_line         lda     <v_p0
                ldb     <v_h
                bitb    #1
                beq     fb_even
                lda     <v_p1
fb_even         ldb     <v_w
                tfr     x,y
fb_byte         sta     ,y+
                decb
                bne     fb_byte
                leax    32,x
                dec     <v_h
                bne     fb_line
                puls    d,x,y,pc

; draw_text: titles, labels and the results known so far
draw_text       leax    t_table,pcr
dt_loop         lda     ,x+                 ; column; $FF ends the table
                cmpa    #$FF
                beq     dt_results
                ldb     ,x+                 ; row
                lbsr    print               ; leaves X past the string
                bra     dt_loop

dt_results      leax    s_ok,pcr            ; boot track
                tst     <v_bootok
                bne     dr1
                leax    s_bad,pcr
dr1             lda     #RESCOL
                ldb     #4
                lbsr    print
                leax    s_ok,pcr            ; load address: we got here
                lda     #RESCOL
                ldb     #5
                lbsr    print
                leax    s_ok,pcr            ; all-RAM
                tst     <v_ramerr
                beq     dr2
                leax    s_bad,pcr
dr2             lda     #RESCOL
                ldb     #6
                lbsr    print
                rts

; Text table: column, row, zero-terminated string; $FF ends it.
t_table         fcb     11,1
                fcn     "TIGER"
                fcb     6,2
                fcn     "PHASE 0 - BOOT TEST"
                fcb     2,4
                fcn     "BOOT TRACK, 18 SECTORS"
                fcb     2,5
                fcn     "LOADED AT $2600"
                fcb     2,6
                fcn     "ALL-RAM MODE, 64K"
                fcb     2,7
                fcn     "IRQ VIA RAM $BFF8"
                fcb     2,8
                fcn     "IRQ VIA ROM TO $010C"
                fcb     7,9
                fcn     "(ONE OF THESE CLIMBS)"
                fcb     2,10
                fcn     "ARTIFACT BAR (NTSC):"
                fcb     2,13
                fcn     "ORANGE OR BLUE IS FINE"
                fcb     2,15
                fcn     "   25%      50%      75%"
                fcb     3,20
                fcn     "OK + ONE COUNTER CLIMBING"
                fcb     8,21
                fcn     "= PHASE 0 PASSED"
                fcb     $FF

s_geosboot      fcn     "TIGER BOOT"
s_ok            fcn     "OK  "
s_bad           fcn     "BAD "

;----------------------------------------------------------------------
; Text output
;----------------------------------------------------------------------

; print: X = zero-terminated string, A = column (0-31), B = row (0-23).
;        Returns with X just past the terminating zero.
print           pshs    d,u
                addb    #SCREEN/256         ; each text row is 256 bytes
                exg     a,b                 ; D = row:column
                tfr     d,u
pr_loop         lda     ,x+
                beq     pr_end
                lbsr    putch
                leau    1,u
                bra     pr_loop
pr_end          puls    d,u,pc

; putch: A = character, U = screen byte for the top row of the cell
putch           pshs    d,x,y,u
                cmpa    #'a
                blo     pc_upper
                suba    #32                 ; fold lower case to upper
pc_upper        suba    #32
                cmpa    #63
                bls     pc_ok
                clra                        ; anything else prints a space
pc_ok           ldb     #8
                mul
                leay    font,pcr
                leay    d,y
                ldb     #8
pc_loop         lda     ,y+
                coma                        ; ink = black on white
                sta     ,u
                leau    32,u
                decb
                bne     pc_loop
                puls    d,x,y,u,pc

; prnum: D = value, U = screen byte; prints 5 decimal digits
prnum           pshs    d,x,y,u
                leax    pow10,pcr
pn_next         ldy     ,x++
                beq     pn_done
                lda     #'0
                sta     <v_digit
                ldd     ,s
                sty     <v_tmp
pn_sub          cmpd    <v_tmp
                blo     pn_out
                subd    <v_tmp
                inc     <v_digit
                bra     pn_sub
pn_out          std     ,s
                lda     <v_digit
                lbsr    putch
                leau    1,u
                bra     pn_next
pn_done         puls    d,x,y,u,pc

pow10           fdb     10000,1000,100,10,1,0

font            include "font8.inc"

boot_used       equ     *-BOOT_LOAD
                ifgt    boot_used-(BOOT_SIZE-2)
                error   "boot test is larger than one track"
                endc
