; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: CC0-1.0
;----------------------------------------------------------------------
; virtualhd.asm - the simplest hardware there is: the virtual hard disk that
; Color Computer emulators give (VCC, MAME). It moves the 256 bytes itself.
;   $FF80-$FF82 the sector's number, high byte first
;   $FF83       write: 0 read, 1 write; read: 0 done, 5 read-only,
;               anything else: it is not there, or has no image
;   $FF84-$FF85 where the bytes are, or go
;   $FF86       which image, 0 or 1
; Take this one as your start if your hardware is quick and never keeps
; you waiting.
;----------------------------------------------------------------------
DRV_NAME        macro
                \1     "Virtual HD"
                endm

VHD_SEC         equ     $FF80
VHD_CMD         equ     $FF83
VHD_BUF         equ     $FF84
VHD_IMG         equ     $FF86

                include "diskdrv.inc"

; an unknown command is answered with $FE when it is there
dev_find        lda     #3
                sta     VHD_CMD
                lda     VHD_CMD
                cmpa    #$FE
                beq     df_ok
                orcc    #1
                rts
df_ok           andcc   #$FE
                rts

dev_read        pshs    a
                lda     #0
                bra     do_it
dev_write       pshs    a
                lda     #1
do_it           andb    #1
                stb     VHD_IMG
                puls    b
                stb     VHD_SEC
                stx     VHD_SEC+1
                sty     VHD_BUF
                sta     VHD_CMD         ; done when this returns
                lda     VHD_CMD
                bne     do_err
                andcc   #$FE
                rts
do_err          ldx     #WR_PR_ON
                cmpa    #5
                beq     do_e
                ldx     #DEV_NOT_FOUND
do_e            orcc    #1
                rts

                DRV_END
