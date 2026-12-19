; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; iolprn.asm - the printing API (2026-12-19; docs/printing.md), part of the
; I/O Library (apps/iolib.asm). A program never names a printer: it opens
; "the printer", sends text and GEOS-style graphics rows, and closes; the
; printer chosen in Settings > Printer (TIGER Prefs 48-51, put in the device
; table's SP0 descriptor by Start-up) decides what goes out.
;
; The port: the Color Computer's serial (bit banger) port, as Color BASIC's
; LLIST uses it: RS-232 out on PIA1 A bit 1, the printer's busy line on PIA1
; B bit 0; 1 start bit, 8 data bits, 2 stop bits. A parallel printer works
; through a serial-to-parallel converter on that port.
;
; The printers (DE_PMODEL):
;   PM_NULL   takes everything and sends nothing (to try printing out)
;   PM_TEXT   any printer: text only (graphics rows are left out)
;   PM_EPSON  Epson ESC/P 8-pin (FX-80 and its many compatibles; most
;             parallel printers of the time, the Tandy DMPs in their
;             IBM/Epson mode): text, and graphics at 80 dots an inch
;             (ESC * 4), as GEOS's Epson driver prints
;----------------------------------------------------------------------

; PR_OPEN: the printer opened: A = its model, B = its flags. Carry set: no
; printer set (X = DEV_NOT_FOUND)
io_propen       lbsr    pr_desc
                bcs     pro_x
                lda     DE_PMODEL,x
                sta     pr_mod,pcr
                clra                    ; the flags (PF_)
                tst     DE_PNOBUSY,x
                bne     pro_f
                ora     #PF_BUSY
pro_f           tst     DE_PLF,x
                beq     pro_g
                ora     #PF_LF
pro_g           sta     pr_flg,pcr
                ldb     DE_PBAUD,x      ; the bit's length, in 8-cycle steps
                cmpb    #4
                bls     pro_b
                clrb
pro_b           leay    pr_bauds,pcr
                lda     mmuKind         ; (a CoCo 3 runs at 1.79 MHz)
                cmpa    #2
                bne     pro_s
                leay    5*2,y
pro_s           lslb
                ldd     b,y
                std     pr_dly,pcr
                clr     pr_gm,pcr
                lda     PIA1_DA         ; the line idle (marking) a while
                ora     #$02
                sta     PIA1_DA
                ldx     #2000
pro_i           leax    -1,x
                bne     pro_i
                lda     pr_mod,pcr
                cmpa    #PM_EPSON
                bne     pro_ok
                lda     #27             ; ESC @: the printer as at power-up
                lbsr    pr_put
                bcs     pro_x
                lda     #'@
                lbsr    pr_put
                bcs     pro_x
pro_ok          lda     pr_mod,pcr
                ldb     pr_flg,pcr
                andcc   #$FE
pro_x           rts

; PR_CLOSE: the printer as it was found (line spacing back)
io_prclose      lbsr    pr_txtm
                andcc   #$FE
                rts

; PR_PAGE: the page out (a form feed)
io_prpage       lbsr    pr_txtm
                bcs     prp_x
                lda     #12
                lbsr    pr_put
prp_x           rts

; PR_TEXT: X = text, 0 at its end: printed. CR ends a line (with a line
; feed after it if the printer is set to need one)
io_prtext       lbsr    pr_txtm
                bcs     prt_x
prt_l           lda     ,x+
                beq     prt_ok
                lbsr    pr_put
                bcs     prt_x
                cmpa    #13
                bne     prt_l
                lda     pr_flg,pcr
                bita    #PF_LF
                beq     prt_l
                lda     #10
                lbsr    pr_put
                bcc     prt_l
                rts
prt_ok          andcc   #$FE
prt_x           rts

; PR_GFX: X = a row of 8 lines of 640 dots (GEOS's print buffer: 8 lines of
; 80 bytes, the top line first, a byte's bit 7 its leftmost dot): printed,
; and the paper moved on 8 dots. A text-only printer leaves it out
io_prgfx        lda     pr_mod,pcr
                cmpa    #PM_EPSON
                lbne    prg_ok
                stx     pr_buf,pcr
                tst     pr_gm,pcr       ; line spacing 8/72": ESC A 8
                bne     prg_h
                lda     #27
                lbsr    pr_put
                lbcs    prg_x
                lda     #'A
                lbsr    pr_put
                lbcs    prg_x
                lda     #8
                lbsr    pr_put
                lbcs    prg_x
                inc     pr_gm,pcr
prg_h           leax    pr_esc,pcr      ; ESC * 4 640: 640 columns at 80 dpi
                ldb     #5
prg_e           lda     ,x+
                lbsr    pr_put
                lbcs    prg_x
                decb
                bne     prg_e
                clr     pr_col,pcr      ; each byte's column of 8 lines
prg_c           ldx     pr_buf,pcr
                ldb     pr_col,pcr
                abx
                leay    pr_8,pcr        ; the 8 bytes, a line each
                ldb     #8
prg_g           lda     ,x
                sta     ,y+
                leax    80,x
                decb
                bne     prg_g
                lda     #8              ; its 8 columns, left first: a
                sta     pr_n,pcr        ;   column's top dot its bit 7
prg_k           leay    pr_8,pcr
                ldb     #8
                clra
prg_b           lsl     ,y+
                rola
                decb
                bne     prg_b
                lbsr    pr_put
                bcs     prg_x
                dec     pr_n,pcr
                bne     prg_k
                inc     pr_col,pcr
                lda     pr_col,pcr
                cmpa    #80
                blo     prg_c
                lda     #13             ; the next row
                lbsr    pr_put
                bcs     prg_x
                lda     #10
                lbsr    pr_put
                bcs     prg_x
prg_ok          andcc   #$FE
prg_x           rts

; PR_DIMS: A = the printer's model, B = its dots an inch across, X = dots
; across, Y = graphics rows (8 dots) a page (10 inches)
io_prdims       ldx     #640
                ldy     #90
                lda     pr_mod,pcr
                ldb     #80
                andcc   #$FE
                rts

; pr_txtm: the printer back to text line spacing (1/6") after graphics
pr_txtm         tst     pr_gm,pcr
                beq     ptm_ok
                clr     pr_gm,pcr
                lda     #27             ; ESC 2
                bsr     pr_put
                bcs     ptm_x
                lda     #'2
                bra     pr_put
ptm_ok          andcc   #$FE
ptm_x           rts

; pr_desc: X = the printer's descriptor (the device table's first
; character device that is a printer). Carry set: none (X = DEV_NOT_FOUND)
pr_desc         lda     devTab
                beq     prd_n
                clrb
                tfr     d,x
                leax    DTH_SIZE,x
                ldb     #DEV_MAX
prd_l           lda     DE_KIND,x
                cmpa    #DK_CHAR
                bne     prd_s
                lda     DE_DRV,x
                cmpa    #DCK_SPRN
                beq     prd_y
prd_s           leax    DEV_SIZE,x
                decb
                bne     prd_l
prd_n           ldx     #DEV_NOT_FOUND
                orcc    #1
                rts
prd_y           andcc   #$FE
                rts

; pr_put: A = a byte to the printer (kept). Carry set: X = DEV_TIMEOUT (the
; printer stayed busy about 10 seconds)
pr_put          pshs    d,x,y
                ldb     pr_mod,pcr
                beq     pp_ok           ; (PM_NULL: nothing)
                lda     pr_flg,pcr      ; wait while the printer is busy
                bita    #PF_BUSY
                beq     pp_go
                ldy     #12
pp_w0           ldx     #0
pp_w            lda     PIA1_DB
                lsra
                bcc     pp_go
                leax    -1,x
                bne     pp_w
                leay    -1,y
                bne     pp_w0
                ldx     #DEV_TIMEOUT
                stx     2,s
                puls    d,x,y
                orcc    #1
                rts
pp_go           ldb     ,s              ; the frame: a start bit (0), the 8
                clra                    ;   bits, 2 stop bits (1), from bit
                lslb                    ;   0 of B
                rola
                ora     #$06
                std     pr_fr,pcr
                pshs    cc
                orcc    #$50            ; (the timing: no interrupts)
                ldy     #11
pp_b            ldd     pr_fr,pcr       ; the next bit, low first
                lsra
                rorb
                std     pr_fr,pcr
                lda     PIA1_DA         ; RS-232 out (bit 1) to it
                anda    #$FD
                bcc     pp_0
                ora     #$02
pp_0            sta     PIA1_DA
                ldx     pr_dly,pcr      ; a bit's time
pp_d            leax    -1,x
                bne     pp_d
                leay    -1,y
                bne     pp_b
                puls    cc
pp_ok           puls    d,x,y
                andcc   #$FE
                rts

; a bit's time in 8-cycle steps, less the loop's own (58 cycles): 600,
; 1200, 2400, 4800, 9600 baud at 0.89 MHz, then at 1.79 MHz (9600 on a
; CoCo 2: 90 cycles for 93, 3% fast, within what a receiver takes)
pr_bauds        fdb     179,86,39,16,4
                fdb     366,179,86,39,16
pr_esc          fcb     27,'*',4,128,2  ; ESC * 4, 640 columns

pr_mod          fcb     0               ; the printer's model (PM_)
pr_flg          fcb     0               ; its flags (PF_)
pr_dly          fdb     180
pr_gm           fcb     0               ; graphics line spacing set
pr_fr           fdb     0
pr_buf          fdb     0
pr_col          fcb     0
pr_n            fcb     0
pr_8            zmb     8
