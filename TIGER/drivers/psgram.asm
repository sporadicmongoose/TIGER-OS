; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; psgram.asm - RAM0:, the CoCoPSG's RAM disk (0.746). A driver file in
; System ("PSG RAM", kind 8, DRK_PSG: the first RAM disk kind, driveType
; bit 7 as GEOS marks a RAM drive), loaded by apps/drivers.asm for a drive
; set to it in Settings > Drives. Position-independent (tools/piccheck.py).
;
; The hardware (the CoCoPSG, its 512K static RAM in 64 banks of 8K):
;   $FF5A  bank register 0, the window at $C000-$DFFF: bit 7 the RAM
;          (else its flash), bits 0-5 the bank
;   $FF5D  control, write only: bit 3 writes allowed, bit 4 no autostart
;          (else its CART line would interrupt). Writes are allowed only
;          while a sector is copied: a '783 SAM gives the cartridge's
;          select for a write to $C000-$FEFF in all-RAM mode too, so the
;          Kernal's own writes there would reach the bank in the window
; The window is the cartridge ROM's: seen only in ROM mode (SAM TY clear,
; $FFDE), where $8000-$FEFF is ROM to a read and the cartridge's to a
; write (the RAM under it is not written: the SAM gives it no write
; strobe there). TIGER runs all-RAM with its Kernal at $9500-$FEEE, so
; the part that runs in ROM mode is 14 bytes put on the system stack
; ($0280-$03FF): 9 bytes, called for each byte, that turn ROM mode on,
; move the byte (A to or from the window) and turn it off, so the buffer
; may be anywhere (diskBlkBuf is at $8000). Interrupts are off meanwhile
; (in ROM mode the vectors are BASIC's). With a Multi-Pak the PSG's slot is
; selected for both its registers (SCS) and its window (CTS) and the old
; selection put back; the slot is found at the first use, by its RAM: a
; byte of bank 0 is turned over and read back (another cartridge's ROM
; does not change).
;
; The volume: 113 tracks of 18 sectors, 2,034 sectors (the Kernal's GEOS
; layer counts 18 a track); LSN n is bank n/32, byte (n mod 32)*256. At
; the first use after power-on (LSN 0 not this volume's: tools/
;
; mkpsgvol.py's PV_TOT and PV_ID), an empty one is written: a 256K swap
; file, the fastest swap there is (Drivers makes this drive
; the swap drive; the deskTop makes .Trash when it is needed). The RAM
; keeps it over a reset, not over power-off. The driver is 3 pages, as the
; other drivers: Drivers keeps no more for it on a 64K Color Computer.
;----------------------------------------------------------------------

                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "drvif.inc"
                include "geosvars.inc"
                include "dvsyms.inc"
                include "module.inc"

PSG_BANK        equ     $FF5A
PSG_CTRL        equ     $FF5D
PC_WE           equ     $08             ; writes allowed
PC_NOAUTO       equ     $10             ; no autostart (no CART interrupt)
PB_RAM          equ     $80
MPI_SEL         equ     $FF7F           ; the Multi-Pak: CTS bits 4-5, SCS 0-1
SAM_ROM         equ     $FFDE           ; SAM TY: ROM mode, and all-RAM
SAM_RAM         equ     $FFDF
WIN             equ     $C000
OP_RD           equ     $A6             ; lda ,u+
OP_WR           equ     $A7             ; sta ,u+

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
mod_name        fcs     "PSG RAM"
dv_exp          fdb     dv_head-mod_start
dv_head         DRV_HEAD
                fcb     0               ; DV_LIVE
                fcb     0               ; DV_FLAGS
                fcn     "CoCoPSG RAM"   ; DV_NAME

; the stub, run from the stack: a byte between A and the window (U)
pr_code         sta     SAM_ROM
                lda     ,u+             ; (OP_RD; OP_WR: sta ,u+)
                sta     SAM_RAM
                rts
PRC_LEN         equ     *-pr_code

pr_slot         fcb     $FF             ; the PSG's slot (0-3), $FF not found
pr_old          fcb     0               ; the Multi-Pak's selection before
pr_vol          fcb     0               ; the volume checked (or written)
pr_save         fcb     0,0             ; a slot's $FF5D and $FF5A before

; dk_init (start-up, a warm start): the slot found, the volume checked
dk_init         lbsr    pr_find
                bcs     dk_on
                lbsr    pr_check
dk_on
dk_off          rts

; dk_lim: B = the tracks, for RBF's double stepping (none here)
dk_lim          ldb     #113
                rts

k_WriteTrack    ldx     #INCOMPATIBLE
                bra     pr_err

; NewDisk: there if the PSG is
k_NewDisk       jsr     dk_stx
                lda     #$C0
                sta     ,x
                tst     pr_slot,pcr
                bpl     pr_ok
pr_nf           ldx     #DEV_NOT_FOUND
pr_err          orcc    #CC_C
                rts
pr_ok           ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; dk_rw: one sector, dv_lsn, r4 the buffer, dk_wr nonzero to write. Carry
; set, X = DEV_NOT_FOUND (no PSG) or INV_TRACK (past the volume).
;----------------------------------------------------------------------
dk_rw           tst     pr_vol,pcr      ; (the PSG found and its volume
                beq     pr_nf           ;   checked at start-up)
                ldd     dv_lsn
                cmpd    #PV_TOT
                bhs     drw_bad
                ldx     <r4
                lda     #OP_RD
                tst     dk_wr
                beq     pr_xfer
                jsr     xc_wdk          ; (this drive's cached sectors)
                ldx     <r4
                lda     #OP_WR
                bra     pr_xfer
drw_bad         ldx     #INV_TRACK
                bra     pr_err

;----------------------------------------------------------------------
; pr_xfer: the sector dv_lsn to X (A = OP_RD) or from it (OP_WR); the
; PSG's slot selected, its writes allowed, interrupts off meanwhile
;----------------------------------------------------------------------
pr_xfer         pshs    cc,a
                orcc    #CC_I|CC_F
                bsr     pr_mpi
                lda     #PC_NOAUTO|PC_WE
                sta     PSG_CTRL
                ldd     dv_alsn+1       ; the bank: LSN / 32 (the device's)
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                orb     #PB_RAM
                stb     PSG_BANK
                leas    -PRC_LEN,s      ; the stub onto the stack
                leau    pr_code,pcr
                pshs    x
                leax    2,s
                ldb     #PRC_LEN
prx_c           lda     ,u+
                sta     ,x+
                decb
                bne     prx_c
                puls    x
                lda     PRC_LEN+1,s     ; read or write
                sta     3,s
                lda     dv_alsn+2       ; U = $C000 + (LSN mod 32) * 256
                anda    #$1F
                adda    #WIN/256
                clrb
                tfr     d,u
                clrb                    ; 256 bytes
prx_l           lda     ,x              ; (a write: the byte to go)
                jsr     ,s
                sta     ,x+             ; (a read: the byte come)
                decb
                bne     prx_l
                leas    PRC_LEN,s
                lda     #PC_NOAUTO      ; writes stopped (a '783 SAM selects
                sta     PSG_CTRL        ;   the cartridge for the Kernal's
                lda     pr_old,pcr      ;   own writes at $C000 too)
                sta     MPI_SEL
                puls    cc,a
                lbra    pr_ok

; pr_mpi: the PSG's slot selected (SCS and CTS), the old selection kept
pr_mpi          lda     MPI_SEL
                sta     pr_old,pcr
                anda    #$CC
                ldb     pr_slot,pcr
                andb    #3
                pshs    b
                ora     ,s
                lsl     ,s
                lsl     ,s
                lsl     ,s
                lsl     ,s
                ora     ,s+
                sta     MPI_SEL
                rts

;----------------------------------------------------------------------
; pr_find: the PSG's slot (pr_slot); carry set if none answers. In each
; slot its bank register must read back, then LSN 0's first byte (in the
; RAM, bank 0) turned over and read back: RAM changes, a ROM does not. A
; slot that is not the PSG's gets its $FF5A and $FF5D back (the floppy
; controller's sector and track registers answer there).
;----------------------------------------------------------------------
pr_find         clr     pr_slot,pcr
prf_l           pshs    cc
                orcc    #CC_I|CC_F
                bsr     pr_mpi
                lda     PSG_CTRL
                sta     pr_save,pcr
                lda     PSG_BANK
                sta     pr_save+1,pcr
                lda     #PB_RAM
                sta     PSG_BANK
                ldb     PSG_BANK
                lda     pr_old,pcr
                sta     MPI_SEL
                puls    cc
                cmpb    #PB_RAM
                bne     prf_n
                ldd     #0
                std     dv_alsn+1
                ldx     #diskBlkBuf
                lda     #OP_RD
                lbsr    pr_xfer
                com     diskBlkBuf
                lda     diskBlkBuf
                pshs    a
                lda     #OP_WR
                bsr     prf_x
                lda     #OP_RD
                bsr     prf_x
                puls    a
                cmpa    diskBlkBuf      ; turned over: RAM
                pshs    cc
                com     diskBlkBuf      ; the byte as it was, back
                lda     #OP_WR
                bsr     prf_x
                puls    cc
                bne     prf_n
                inc     pr_vol,pcr      ; found: its volume next
                andcc   #~CC_C
                rts
prf_x           ldx     #diskBlkBuf
                lbra    pr_xfer
prf_n           pshs    cc              ; not here: its registers back
                orcc    #CC_I|CC_F
                lbsr    pr_mpi
                lda     pr_save,pcr
                sta     PSG_CTRL
                lda     pr_save+1,pcr
                sta     PSG_BANK
                lda     pr_old,pcr
                sta     MPI_SEL
                puls    cc
                inc     pr_slot,pcr
                lda     pr_slot,pcr
                cmpa    #4
                lblo    prf_l
                lda     #$FF
                sta     pr_slot,pcr
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; pr_check: LSN 0 read; not this volume (PV_TOT, PV_ID): the empty one
; written from pv_tab (runs of bytes, or of one byte, over a sector of 0s)
;----------------------------------------------------------------------
pr_check        ldd     #0
                std     dv_alsn+1
                ldx     #diskBlkBuf
                lda     #OP_RD
                lbsr    pr_xfer
                ldx     #diskBlkBuf
                ldd     1,x             ; DD.TOT's low two bytes
                cmpd    #PV_TOT
                bne     prc_w
                ldd     $0E,x           ; DD.DSK
                cmpd    #PV_ID
                beq     prc_x
prc_w           leay    pv_tab,pcr
prc_s           ldd     ,y++
                cmpd    #$FFFF
                beq     prc_x
                std     dv_alsn+1
                ldx     #diskBlkBuf
                clrb
prc_z           clr     ,x+
                decb
                bne     prc_z
prc_r           ldd     ,y++            ; a run: its offset (A), its length
                tstb
                beq     prc_p
                ldx     #diskBlkBuf
                exg     a,b
                abx
                tfr     a,b
                andb    #$7F
                tsta
                bpl     prc_rc
                lda     ,y+             ; a fill: one byte B times
prc_f           sta     ,x+
                decb
                bne     prc_f
                bra     prc_r
prc_rc          lda     ,y+
                sta     ,x+
                decb
                bne     prc_rc
                bra     prc_r
prc_p           ldx     #diskBlkBuf
                lda     #OP_WR
                lbsr    pr_xfer
                bra     prc_s
prc_x           rts

                include "psgvol.inc"

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
