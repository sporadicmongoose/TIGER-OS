; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; autostart cartridge: starts the operating system of an installed IDE drive
; (the interface in the Multi-Pak's slot 3; docs/install.md)
        org $C000
        orcc #$50
        lds #$5F00
        ldx #code
        ldu #$4000
c1      lda ,x+
        sta ,u+
        cmpx #cend
        blo c1
        jmp $4000
buf     equ $4400
code    equ *
        lda $FF7F
        sta $4300
        lda #$02
        sta $FF7F
        ldd #0
        ldx #0
        std $4302
        clr $4304
        ldx #buf
        bsr rd
        ldd buf+$16
        std $4303
        lda buf+$15
        sta $4302
        ldx #$2600
        lda #18
l1      pshs a
        bsr rd
        inc $4304
        bne l2
        inc $4303
l2      puls a
        deca
        bne l1
        lda $4300
        sta $FF7F
        ldd $2600
        cmpd #$4F53
h       bne h
        jmp $2602
rd      bsr rdy
        lda #$E0
        sta $FF56
        lda #1
        sta $FF52
        lda $4304
        sta $FF53
        lda $4303
        sta $FF54
        lda $4302
        sta $FF55
        lda #$20
        sta $FF57
        bsr rdy
        ldb #128
r1      lda $FF50
        sta ,x+
        lda $FF58
        sta ,x+
        decb
        bne r1
        ldb #128
r2      lda $FF50
        decb
        bne r2
        rts
rdy     lda $FF57
        bmi rdy
        rts
cend    equ *
