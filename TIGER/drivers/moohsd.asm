; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; moohsd.asm - the MOOH's SD card (0.666; 2026-11-18 ...
; "let's do it before the boot disk"). A driver file in System ("MOOH SD",
; kind 6), loaded at start-up by apps/drivers.asm for the drives whose kind
; is MOOH SD: an OS-9 module, position-independent (tools/piccheck.py).
;
; The hardware: Tormod Volden's MOOH memory board carries, beside its 512K,
; a 65SPI/B SPI interface with a microSD socket on its first device select:
;   $FF6C data: a write sends a byte and clocks one in; a read returns it
;         (and, with FRX set in the control register, starts the next)
;   $FF6D control (write) / status (read): bit 7 TC, the transfer done;
;         bit 4 FRX
;   $FF6E the clock divider
;   $FF6F the device selects (bits 0-3, low = selected): $0E the card
; The card is spoken to in SPI mode as every SD card allows (the SD
; Association's simplified physical layer: CMD0, CMD8, ACMD41, CMD58, then
; CMD17 to read a 512-byte block, CMD24 to write one), standard and high
; capacity cards both (CMD58's CCS: a block number, else a byte address).
;
; The card's layout: one TIGER sector (256 bytes) in each 512-byte block,
; the block's second half unused, as the IDE driver keeps a sector in each
; IDE sector: so a write is one block, never a read of the other half
; first. LSN n is block n from the card's start. tools/mksdimg.py makes
; the card's image from TIGER's hard drive image (tigerhd.vhd); written to
; the card as it is (dd, Etcher, ...). The card's sectors past the image are
; never touched.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "geosvars.inc"
                include "dvsyms.inc"
                include "module.inc"
                include "drvif.inc"

SPI_DATA        equ     $FF6C
SPI_CTRL        equ     $FF6D           ; (write; read: the status)
SPI_CLK         equ     $FF6E
SPI_SS          equ     $FF6F
SPI_TC          equ     $80
SS_CARD         equ     $0E             ; the card selected (device 0 low)
SS_NONE         equ     $0F
CLK_SLOW        equ     $03             ; (the card's start: under 400 kHz)
CLK_FAST        equ     $00

        ifdef   HDBOOT                  ; (2026-12-26) the boot driver of a
                org     DRV_AREA        ;   hard drive that starts by itself
dv_head         DRV_HEAD
                fcb     0
dv_flags        fcb     DVF_HDA
                fcn     "MOOH SD card"
                include "hdboot.inc"
        else
                ifndef  DVORG
DVORG           equ     0
                endc
                org     DVORG
mod_start       fdb     M_SYNC
                fdb     mod_end-mod_start
                fdb     mod_name-mod_start
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     dv_exp-mod_start
                fdb     0
        ifdef   WHOLE
mod_name        fcs     "MOOH SD 512"
        else
mod_name        fcs     "MOOH SD"
        endc
dv_exp          fdb     dv_head-mod_start
dv_head         DRV_HEAD
                fcb     0               ; DV_LIVE
                fcb     0               ; DV_FLAGS
                fcn     "MOOH SD card"  ; DV_NAME
        endc

ms_ok           fcb     0               ; the card answered and is ready
ms_hc           fcb     0               ; a high capacity card: block numbers
ms_try          fcb     0
ms_cmd          zmb     6               ; a command frame

;----------------------------------------------------------------------
; dk_init: the card started (in SPI mode, ready for blocks). ms_ok says
; if it answered; no card, or no MOOH, leaves it 0 and every sector then
; fails with DEV_NOT_FOUND.
;----------------------------------------------------------------------
dk_init         clr     dk_wr
        ifdef   HDBOOT
                lbsr    hdb_ini
        endc
                clr     ms_ok,pcr
                pshs    cc,x,y
                orcc    #CC_I|CC_F
                lda     #CLK_SLOW
                sta     SPI_CLK
                clr     SPI_CTRL        ; (FRX off)
                lda     #SS_NONE        ; 80 clocks with the card not
                sta     SPI_SS          ;   selected: into SPI mode
                ldb     #10
mi_80           lbsr    ms_ff
                decb
                bne     mi_80
                lda     #SS_CARD
                sta     SPI_SS
                leax    c_cmd0,pcr      ; CMD0: idle (R1 = 1)
                lbsr    ms_cmdx
                cmpa    #1
                lbne    mi_no
                leax    c_cmd8,pcr      ; CMD8: a version 2 card answers 1
                lbsr    ms_cmdx         ;   and four bytes (an old one: 5)
                cmpa    #1
                bne     mi_v1
                ldb     #4
mi_r7           lbsr    ms_ff
                decb
                bne     mi_r7
                ldy     #$40            ; ACMD41 with HCS
                bra     mi_41
mi_v1           ldy     #0              ; ACMD41 without
mi_41           ldx     #0              ; (some 65,536 tries: about a second
mi_41l          pshs    x               ;   and more)
                leax    c_cmd55,pcr
                lbsr    ms_cmdx
                tfr     y,d             ; ACMD41's argument's first byte
                stb     c_a41+1,pcr
                leax    c_a41,pcr
                lbsr    ms_cmdx
                puls    x
                tsta
                beq     mi_rd           ; 0: ready
                cmpa    #1
                bne     mi_no
                leax    -1,x
                bne     mi_41l
                bra     mi_no
mi_rd           clr     ms_hc,pcr
                cmpy    #0              ; an old card: byte addresses
                beq     mi_blk
                leax    c_cmd58,pcr     ; CMD58: the OCR, its CCS bit (bit 30)
                lbsr    ms_cmdx
                tsta
                bne     mi_no
                lbsr    ms_ff
                bita    #$40
                beq     mi_o3
                inc     ms_hc,pcr
mi_o3           ldb     #3
mi_ol           lbsr    ms_ff
                decb
                bne     mi_ol
mi_blk          tst     ms_hc,pcr       ; a standard card: blocks of 512
                bne     mi_ok
                leax    c_cmd16,pcr
                lbsr    ms_cmdx
                tsta
                bne     mi_no
mi_ok           inc     ms_ok,pcr
mi_no           lbsr    ms_end
                lda     #CLK_FAST
                sta     SPI_CLK
                puls    cc,x,y,pc

c_cmd0          fcb     $40,0,0,0,0,$95
c_cmd8          fcb     $48,0,0,1,$AA,$87
c_cmd55         fcb     $77,0,0,0,0,$01
c_a41           fcb     $69,0,0,0,0,$01
c_cmd58         fcb     $7A,0,0,0,0,$01
c_cmd16         fcb     $50,0,0,2,0,$01

dk_on
dk_off
hdb_rts         rts

; dk_lim: as the SDC driver: the tracks from driveType (not used for an
; image: the LSN goes as it is)
dk_lim          pshs    a,x
                ldb     curDrive
                andb    #3
                ldx     #driveType
                ldb     b,x
                andb    #DRV_TRACKS
                leax    dk_ntrk,pcr
                ldb     b,x
                puls    a,x,pc
dk_ntrk         fcb     0,35,40,80

k_WriteTrack    ldx     #INCOMPATIBLE
                orcc    #CC_C
                rts

k_NewDisk       jsr     dk_stx
                lda     #$C0
                sta     ,x
                ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; dk_rw: one sector, dv_lsn, r4 the buffer, dk_wr nonzero to write.
; Carry set, X = DEV_NOT_FOUND (no card) or DAT_CHKSUM_ERR (the card
; refused the block, after a second try).
;----------------------------------------------------------------------
dk_rw
        ifdef   HDBOOT
                lbsr    hdb_chk
                lbcs    hdb_rts
        endc
                tst     ms_ok,pcr
                bne     mr_y
                ldx     #DEV_NOT_FOUND
                orcc    #CC_C
                rts
mr_y            tst     dk_wr           ; a write: this drive's cached
                beq     mr_0            ;   sectors may be stale now
                jsr     xc_wdk
mr_0            pshs    cc,y,u
                orcc    #CC_I|CC_F
                lda     #2
                sta     ms_try,pcr
mr_again        leax    ms_cmd,pcr      ; the command: CMD17 or CMD24, the
                lda     #$51            ;   block (LSN) or its byte address
                tst     dk_wr           ;   (LSN x 512)
                beq     mr_c
                lda     #$58
mr_c            sta     ,x
                ldd     dv_alsn+1       ; (0.747: 24 bits, the partition's
                tst     ms_hc,pcr       ;   start added by the Kernal)
                beq     mr_ba
                clr     1,x             ; a block number: 0, then 24 bits
                std     3,x
                lda     dv_alsn
                sta     2,x
                bra     mr_crc
mr_ba           lslb                    ; a byte address: LSN << 9 (32 bits:
                rola                    ;   an SDSC card is 2GB at most)
                std     2,x
                lda     dv_alsn
                rola
                sta     1,x
                clr     4,x
mr_crc          lda     #$01            ; (no CRC in SPI mode)
                sta     5,x
                lda     #SS_CARD
                sta     SPI_SS
                lbsr    ms_cmdx
                tsta
                lbne    mr_fail
                ldx     <r4
                tst     dk_wr
                bne     mr_w
                ldy     #0              ; a read: the data token ($FE)
mr_tk           lbsr    ms_ff
                cmpa    #$FE
                beq     mr_rd
                leay    -1,y
                bne     mr_tk
                bra     mr_fail
mr_rd
        ifdef   WHOLE                   ; (2026-12-28) all 512 bytes
                bsr     mr_256
        endc
                bsr     mr_256          ; the sector: the block's first 256
                lda     #$FF            ; its second half and the CRC: past
                bsr     ms_skip
                bra     mr_done
mr_256          ldb     #0
mr_rl           lda     #$FF
                sta     SPI_DATA
mr_rw           lda     SPI_CTRL
                bpl     mr_rw
                lda     SPI_DATA
                sta     ,x+
                decb
                bne     mr_rl
                rts
; A sent over and over, what comes back not kept: a block's second half and
; its CRC, 258 bytes (2026-12-28: more than half of a sector's time went here,
; through ms_put)
ms_skip
        ifdef   WHOLE
                ldy     #1              ; (the CRC alone)
        else
                ldy     #129
        endc
mss_l
                sta     SPI_DATA
mss_1           ldb     SPI_CTRL
                bpl     mss_1
                ldb     SPI_DATA
                sta     SPI_DATA
mss_2           ldb     SPI_CTRL
                bpl     mss_2
                ldb     SPI_DATA
                leay    -1,y
                bne     mss_l
                rts

mr_w            lbsr    ms_ff           ; a write: a gap, the data token
                lda     #$FE
                lbsr    ms_put
        ifdef   WHOLE
                bsr     mr_w256
        endc
                bsr     mr_w256         ; the sector
                clra                    ; the block's other half (0) and a
                bsr     ms_skip         ;   CRC (not checked)
                lbsr    ms_ff           ; the data response: xxx0 0101 taken
                anda    #$1F
                cmpa    #$05
                bne     mr_fail
                ldy     #0              ; busy (0) until written
mr_wb           lbsr    ms_ff
                tsta
                bne     mr_done
                leay    -1,y
                bne     mr_wb
                bra     mr_fail
mr_done         lbsr    ms_end          ; (the bus free)
                puls    cc,y,u
                ldx     #0
                andcc   #~CC_C
                rts
mr_fail         lbsr    ms_end
                dec     ms_try,pcr      ; once more
                lbne    mr_again
                ldx     #DAT_CHKSUM_ERR
                puls    cc,y,u
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; the SPI
;----------------------------------------------------------------------
; ms_put: A sent; A = the byte clocked in
ms_put          sta     SPI_DATA
msp_w           tst     SPI_CTRL
                bpl     msp_w
                lda     SPI_DATA
                rts
; ms_ff: a byte clocked in ($FF sent)
ms_ff           lda     #$FF
                bra     ms_put
; mr_w256: 256 bytes from X sent
mr_w256         ldb     #0
mrw_l           lda     ,x+
                sta     SPI_DATA
mrw_w           lda     SPI_CTRL
                bpl     mrw_w
                lda     SPI_DATA
                decb
                bne     mrw_l
                rts
; ms_cmdx: X = a 6-byte command frame, sent; A = the R1 answer (the
; first byte not $FF, within 16; $FF none)
ms_cmdx         pshs    b,x
                bsr     ms_ff           ; (a byte between)
                ldb     #6
msc_l           lda     ,x+
                bsr     ms_put
                decb
                bne     msc_l
                ldb     #16
msc_r           bsr     ms_ff
                cmpa    #$FF
                bne     msc_x
                decb
                bne     msc_r
msc_x           puls    b,x,pc
; ms_end: the card let go, a byte clocked after (it frees the bus)
ms_end          pshs    a
                lda     #SS_NONE
                sta     SPI_SS
                bsr     ms_ff
                puls    a,pc

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
