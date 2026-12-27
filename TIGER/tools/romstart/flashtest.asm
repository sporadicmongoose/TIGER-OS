; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; flash test cartridge: starts by itself, runs from RAM, counts its starts in
; flash sector $7F000 (bank 63, $F000): erase, then program count+1 and "OK"
        org $C000
start   orcc #$50
        lds #$3F00
        ldx #code
        ldy #$2000
c1      lda ,x+
        sta ,y+
        cmpx #cend
        blo c1
        jmp $2000
code    equ *
        lda #63
        sta $FF5B       ; bank 1 = last flash bank
        lda $F000
        inca
        sta $3F10
        lda #8
        sta $FF5D
        ldb #$80
        bsr cmd
        lda #$AA
        ldx #$D555
        bsr cmd2
        lda #$30
        sta $F000
w1      lda $F000
        cmpa $F000
        bne w1
        lda $F000
        sta $3F11       ; erased?
        lda $3F10
        ldx #$F000
        bsr prog
        lda #$5A
        ldx #$F001
        bsr prog
        ; without write enable nothing changes
        clr $FF5D
        lda #$00
        ldx #$F002
        bsr prog0
        lda $F002
        sta $3F12
        ldd $F000
        std $3F13
        lda #$A5
        sta $3F15
        lda $3F10       ; the count on the screen
        adda #$70
        sta $400
h       bra h
prog    pshs a
        lda #8
        sta $FF5D
        puls a
prog0   pshs a,x
        ldb #$A0
        bsr cmd
        puls a,x
        sta ,x
p1      lda ,x
        cmpa ,x
        bne p1
        rts
; $AA,$55,B: $5555 = bank 2 offset $1555, $2AAA = bank 1 offset $0AAA
cmd     pshs b
        lda #8
        tst $3F11
        nop
        lda #$AA
        bsr cmd2
        lda #2
        sta $FF5A
        puls a
        sta $D555
        rts
cmd2    ldb #2
        stb $FF5A
        sta $D555
        ldb #1
        stb $FF5A
        lda #$55
        sta $CAAA
        rts
cend    equ *
