; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: CC0-1.0
;----------------------------------------------------------------------
; ide.asm - real hardware: an IDE interface at $FF50 (Glenside's and
; those like it). It shows what most devices need: finding the cartridge in
; a Multi-Pak, waiting with a limit, trying again, and moving the bytes.
;   $FF50 data (even bytes)   $FF53-$FF55 the sector, low byte first
;   $FF52 how many sectors    $FF56 which drive, and the addressing
;   $FF57 write: a command; read: the status    $FF58 data (odd bytes)
; A disk sector is 512 bytes; TIGER uses the first 256 of each.
;----------------------------------------------------------------------
DRV_NAME        macro
                \1     "IDE"
                endm

IDE_DATA        equ     $FF50
IDE_CNT         equ     $FF52
IDE_LBA         equ     $FF53
IDE_HEAD        equ     $FF56
IDE_ST          equ     $FF57           ; bit 7 busy, 3 wants data, 0 an error
IDE_ODD         equ     $FF58
MPAK            equ     $FF7F           ; the Multi-Pak's slot, bits 0-1

                include "diskdrv.inc"

;---- finding it: two registers that keep what is written, slot by slot.
; The slot chosen at start-up is the floppy's: tried last. (Without a
; Multi-Pak the writes to $FF7F do nothing.)
dev_find        lda     MPAK
                sta     mpak,pcr
                clr     slot,pcr
df_l            lda     slot,pcr
                eora    mpak,pcr
                anda    #3
                beq     df_n
                bsr     df_try
                bcc     df_x
df_n            inc     slot,pcr
                lda     slot,pcr
                cmpa    #4
                blo     df_l
                lda     mpak,pcr
                anda    #3
                sta     slot,pcr
                bsr     df_try
df_x            pshs    cc
                bsr     slot_off
                puls    cc,pc
df_try          bsr     slot_on
                ldd     #$1221
                std     IDE_LBA
                cmpd    IDE_LBA
                beq     df_ok
                orcc    #1
                rts
df_ok           andcc   #$FE
                rts

; the interface's slot chosen for $FF40-$FF5F, and the old one back. The
; floppy controller answers there too, so never leave yours chosen.
slot_on         pshs    a
                lda     mpak,pcr
                anda    #$F0
                ora     slot,pcr
                sta     MPAK
                puls    a,pc
slot_off        pshs    a
                lda     mpak,pcr
                sta     MPAK
                puls    a,pc

;---- a sector. The unit is not used: with one drive on the interface,
; TIGER's partitions already make every sector's number different.
dev_read        ldb     #$20
                bra     do_it
dev_write       ldb     #$30
do_it           pshs    a,b,x,y         ; 0 high byte, 1 command, 2 low, 4 bytes
                bsr     slot_on
                lda     #2              ; two tries
                sta     tries,pcr
do_l            lbsr    ready_w
                bcs     do_nd
                ldd     #$01E0          ; one sector; the first drive, by number
                sta     IDE_CNT
                stb     IDE_HEAD
                ldd     2,s
                stb     IDE_LBA
                sta     IDE_LBA+1
                lda     ,s
                sta     IDE_LBA+2
                ldy     4,s
                lda     1,s
                sta     IDE_ST
                bsr     data_w
                bcs     do_f
                ldb     #128
                lda     1,s
                cmpa    #$30
                beq     do_w
do_r1           lda     IDE_DATA
                sta     ,y+
                lda     IDE_ODD
                sta     ,y+
                decb
                bne     do_r1
                ldb     #128            ; the half nobody uses
do_r2           lda     IDE_DATA
                decb
                bne     do_r2
                bra     do_end
do_w            lda     1,y             ; (the odd byte first: writing the
                sta     IDE_ODD         ;   even one sends both)
                lda     ,y++
                sta     IDE_DATA
                decb
                bne     do_w
                clra
                sta     IDE_ODD
                ldb     #128
do_w2           sta     IDE_DATA
                decb
                bne     do_w2
do_end          lbsr    ready_w
                bcs     do_nd
                bita    #1
                beq     do_ok
do_f            dec     tries,pcr
                bne     do_l
                ldx     #DAT_CHKSUM_ERR ; it says the sector is bad
                bra     do_e
do_nd           ldx     #DEV_NOT_FOUND  ; no answer
do_e            lbsr    slot_off
                leas    6,s
                orcc    #1
                rts
do_ok           lbsr    slot_off
                leas    6,s
                andcc   #$FE
                rts

;---- waiting, about 3 seconds at most. ready_w: until it is not busy;
; A = the status. data_w: until it wants the data moved; carry set: an
; error, or never.
ready_w         pshs    b,x
                ldb     #4
                ldx     #0
rd_l            lda     IDE_ST
                bpl     rd_ok
                leax    -1,x
                bne     rd_l
                decb
                bne     rd_l
                orcc    #1
                puls    b,x,pc
rd_ok           andcc   #$FE
                puls    b,x,pc
data_w          pshs    b,x
                ldb     #4
                ldx     #0
dt_l            lda     IDE_ST
                bmi     dt_n            ; (busy: the other bits mean nothing)
                bita    #9
                bne     dt_x
dt_n            leax    -1,x
                bne     dt_l
                decb
                bne     dt_l
dt_e            orcc    #1
                puls    b,x,pc
dt_x            bita    #1
                bne     dt_e
                andcc   #$FE
                puls    b,x,pc

mpak            fcb     0               ; $FF7F as it was
slot            fcb     0               ; the interface's slot
tries           fcb     0

                DRV_END
