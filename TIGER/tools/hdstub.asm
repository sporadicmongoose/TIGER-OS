; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; hdstub.asm (2026-12-26) - a test's stand-in for a boot manager: a floppy
; with nothing on it but this, started by DOS, loads the hard drive's own
; boot track (18 sectors at $2600) and jumps past its "OS". One IDE sector
; holds one of 256 bytes. STUBLBA: where the track is; tools/check_install.py.
                ifndef  STUBLBA
STUBLBA         equ     612
                endc
                org     $2600
                fcc     "OS"
                orcc    #$50
                leax    go,pcr
                ldy     #$1000
c               lda     ,x+
                sta     ,y+
                cmpy    #$1000+goe-go
                blo     c
                jmp     $1000
go              ldx     #$2600
                ldy     #STUBLBA
                clrb                    ; the slot the drive answers on
f               stb     $FF7F
                lda     #$12
                sta     $FF53
                lda     #$21
                sta     $FF54
                lda     $FF53
                cmpa    #$12
                bne     fn
                lda     $FF54
                cmpa    #$21
                beq     s
fn              incb
                cmpb    #4
                blo     f
                bra     *
s               lda     $FF57
                bmi     s
                lda     #$E0
                sta     $FF56
                lda     #1
                sta     $FF52
                tfr     y,d
                stb     $FF53
                sta     $FF54
                clr     $FF55
                lda     #$20
                sta     $FF57
w               lda     $FF57
                bmi     w
                bita    #8
                beq     w
                ldb     #128
r               lda     $FF50
                sta     ,x+
                lda     $FF58
                sta     ,x+
                decb
                bne     r
                ldb     #128
z               lda     $FF50
                decb
                bne     z
                leay    1,y
                cmpx    #$2600+18*256
                bne     s
                lda     #$33            ; the slots as at power-on
                sta     $FF7F
                jmp     $2602
goe             equ     *
