; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; test_fdc.asm - drive the simulator's floppy controller (tools/wd1793.py)
; the way the Kernal's own driver will have to, once the boot loader has
; switched to all-RAM mode and taken Disk BASIC's DSKCON with it.
;
; The transfer is HALT paced and counted: DSKREG bit 7 lets the controller
; freeze the CPU until each byte is ready, so the loop needs no DRQ poll,
; and bit 7 goes on only AFTER the command is written and comes off again
; before the status is read - the HALT line has no "a command is running"
; term, so arming it round anything else freezes the machine until reset,
; and the counter ends it without the NMI scheme RS-DOS uses (tools/wd1793.py
; says why that one is not the thing to build on first). A byte arrives every
; 28 cycles at double density and the loop spends 19 of them, so it keeps up;
; the same loop with HALT off does not, and must come back with Lost Data.
;
; Results go to RESULT for tools/test_fdc.py to check.

        include hw.inc

BUF     equ     $2000           ; track 34 sector 5, HALT paced
BUF2    equ     $2200           ; track 34 sector 5 again, read too fast
WBUF    equ     $2400           ; the pattern written to track 20 sector 6
BUF3    equ     $2600           ; track 20 sector 6 read back

RESULT  equ     $1F00           ; 0 read status      1 slow-read status
                                ; 2 write status     3 read-back status
                                ; 4 track register   5 status after an RNF
                                ; 6-7 X after the read
                                ; 8-9 X after the write

DR_ON   equ     $29             ; drive 0, motor on, double density
DR_HALT equ     $A9             ; the same, plus HALT ENABLE

        org     $1000

start   lds     #$1F00
        lda     #DR_ON
        sta     DSKREG
        ldb     #$00            ; restore: step to track 0, 6 ms a step
        lbsr    type1
        lda     #34             ; the boot track: real data to read
        lbsr    seek
        lda     FDC_TRK
        sta     RESULT+4

; ---- the read the driver will use: HALT paced, counted ---------------
        lda     #5
        sta     FDC_SEC
        ldx     #BUF
        ldy     #256
        lda     #$80            ; read sector, single record
        sta     FDC_CMD
        lda     #DR_HALT        ; arm HALT only now: with the chip idle the
        sta     DSKREG          ;   line would freeze us for good
rd      lda     FDC_DAT         ; 5   held here until the byte is ready
        sta     ,x+             ; 6
        leay    -1,y            ; 5
        bne     rd              ; 3   19 cycles of the 28 a byte takes
        stx     RESULT+6
        lda     #DR_ON          ; drop HALT before reading the status, which
        sta     DSKREG          ;   clears INTRQ and would arm the line again
        lbsr    wait            ; Busy drops once the CRC has gone by
        sta     RESULT+0

; ---- the same read with nothing to pace it ---------------------------
        lda     #5
        sta     FDC_SEC
        ldx     #BUF2
        ldy     #256
        lda     #DR_ON          ; no HALT: the loop outruns the drive
        sta     DSKREG
        lda     #$80
        sta     FDC_CMD
slow    lda     FDC_DAT
        sta     ,x+
        leay    -1,y
        bne     slow
        lbsr    wait
        sta     RESULT+1

; ---- a sector write, then read it back -------------------------------
        ldx     #WBUF
        ldy     #256
        clrb
fill    stb     ,x+
        incb
        leay    -1,y
        bne     fill

        lda     #20             ; free space, well away from the Kernal
        lbsr    seek
        lda     #6
        sta     FDC_SEC
        ldx     #WBUF
        ldy     #256
        lda     #$A0            ; write sector, single record
        sta     FDC_CMD
        lda     #DR_HALT
        sta     DSKREG
wr      lda     ,x+
        sta     FDC_DAT
        leay    -1,y
        bne     wr
        stx     RESULT+8
        lda     #DR_ON
        sta     DSKREG
        lbsr    wait
        sta     RESULT+2

        lda     #6
        sta     FDC_SEC
        ldx     #BUF3
        ldy     #256
        lda     #$80
        sta     FDC_CMD
        lda     #DR_HALT
        sta     DSKREG
rb      lda     FDC_DAT
        sta     ,x+
        leay    -1,y
        bne     rb
        lda     #DR_ON
        sta     DSKREG
        lbsr    wait
        sta     RESULT+3

; ---- a sector that is not there --------------------------------------
        lda     #30             ; only 1-18 exist
        sta     FDC_SEC
        lda     #DR_ON          ; no HALT: do not freeze for the whole search
        sta     DSKREG
        lda     #$80
        sta     FDC_CMD
        lbsr    wait
        sta     RESULT+5
        swi

; ---- seek to the track in A ------------------------------------------
seek    sta     FDC_DAT
        ldb     #$10            ; seek, 6 ms a step
; ---- run the Type I command in B and wait for it ---------------------
type1   stb     FDC_CMD
; ---- wait for Busy to drop; returns the status in A -------------------
wait    lda     FDC_CMD
        bita    #$01
        bne     wait
        rts
