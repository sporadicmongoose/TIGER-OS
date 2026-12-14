; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; bootl.asm - BOOT.BIN on every launch disk (TIGER 0.668;
; 2026-11-17/18: the launch disks start three ways, the Boot disk retired).
;
; Disk BASIC 1.0 has no DOS command: RUN"TIGER" (TIGER.BAS: LOADM"BOOT":
; EXEC) loads this at $0E00, in the graphics pages Disk BASIC keeps, and
; it does what DOS does: this disk's start-up track (track 34, sectors
; 1-18) read to $2600 with Disk BASIC's own DSKCON, the "OS" signature
; checked, then $2602. TIGER then starts as if DOS had been typed. The
; drive is BASIC's default drive (DRIVE n), the one TIGER.BAS came from.
;----------------------------------------------------------------------
                pragma  6809

CHROUT          equ     $A002           ; A to the screen
DSKCON          equ     $C004
DCOPC           equ     $EA
DCDRV           equ     $EB
DCTRK           equ     $EC
DSEC            equ     $ED
DCBPT           equ     $EE
DCSTA           equ     $F0
DEFDRV          equ     $095A           ; Disk BASIC's default drive
LOAD            equ     $2600

                org     $0E00
start           leax    s_load,pcr
                bsr     puts
                ldx     #LOAD           ; track 34, sectors 1-18, to $2600
                ldb     #1
rd              stx     <DCBPT
                stb     <DSEC
                lda     #2
                sta     <DCOPC
                lda     DEFDRV
                sta     <DCDRV
                lda     #34
                sta     <DCTRK
                pshs    b,x
                jsr     [DSKCON]
                puls    b,x
                tst     <DCSTA
                bne     err
                leax    256,x
                incb
                cmpb    #18
                bls     rd
                ldd     LOAD            ; a TIGER start-up track?
                cmpd    #$4F53          ; "OS"
                bne     notsys
                jmp     LOAD+2
err             leax    s_err,pcr
                bra     puts
notsys          leax    s_not,pcr
; X = text, 0 at its end, to the screen (and back to BASIC after an error)
puts            lda     ,x+
                beq     px
                pshs    x
                jsr     [CHROUT]
                puls    x
                bra     puts
px              rts

s_load          fcc     "LOADING TIGER..."
                fcb     13,0
s_err           fcc     "THE DISK COULD NOT BE READ."
                fcb     13,0
s_not           fcc     "THIS IS NOT A TIGER DISK."
                fcb     13,0
