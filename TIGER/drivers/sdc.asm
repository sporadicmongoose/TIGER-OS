; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sdc.asm - the CoCo SDC driver (0.616; 2026-11-14). A driver
; file in System ("SDC", kind 5), loaded at start-up by apps/drivers.asm
; for the drives whose kind is SDC: an OS-9 module, position-independent
; (tools/piccheck.py checks it).
;
; The hardware: Darren Atkinson's CoCo SDC, whose SD card holds disk
; images. Its floppy side (a WD1793 as the CoCo's own, at $FF40-$FF4B) is
; read by TIGER's floppy driver as any floppy: a TIGER boot disk in the
; SDC's drive 0 boots and runs as it does from a real drive. This driver
; is its other side, the command mode, which reads and writes an image's
; sectors by their number, so an image of any size (to 16MB, TIGER's
; LSNs) is a drive, a hard drive of the own:
;   $FF40 the latch: $43 enters command mode, any other value leaves it
;         (the floppy side's DSKREG then: the floppy driver's value is put
;         back, dskReg, so a floppy on the same cartridge goes on as it was)
;   $FF48 status (read): bit 0 busy, bit 1 ready (data wanted / waiting),
;         bit 7 failed; command (write): $80+n read a sector of drive n,
;         $A0+n write one
;   $FF49-$FF4B the LSN, its high, middle and low bytes; then $FF4A and
;         $FF4B the data, two bytes at a time (ldd / std)
; The image: 256-byte sectors one after another; TIGER's hard drive image
; (tigerhd.vhd, IDE's and DriveWire's too) is that already, and the SDC
; mounts a .VHD as it is.
;
; The drives: the SDC has two (0 and 1). The first TIGER drive of kind SDC
; is the SDC's drive 1 (its drive 0 holds the boot disk, read as a floppy);
; a second is its drive 0 (TIGER started from somewhere else). The SDC is
; the disk cartridge: with a Multi-Pak, the slot selected at start-up
; (SCS). (0.670) Or another slot: on a Dragon the SDC sits in a Multi-Pak
; beside DragonDOS's controller (2026-11-18: the Dragon's hard
; drive, "why not both"), whose slot is the one selected; the SDC's slot is
; found at start-up (the other slots first, as the IDE driver finds its
; own) and SCS switched to it for each sector and back after.
;----------------------------------------------------------------------

                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "drvif.inc"
                include "geosvars.inc"
                include "dvsyms.inc"
        ifndef  SDCBOOT
                include "module.inc"
        endc

SDC_LATCH       equ     $FF40
SDC_ST          equ     $FF48           ; status (read), command (write)
SDC_P1          equ     $FF49           ; the LSN: high
SDC_P2          equ     $FF4A           ;   middle, then data
SDC_P3          equ     $FF4B           ;   low, then data
SDC_CMDM        equ     $43             ; command mode on
SDC_RD          equ     $80             ; + the drive
SDC_WR          equ     $A0
ST_BUSY         equ     $01
ST_READY        equ     $02
ST_FAIL         equ     $80
SDC_TMO         equ     4               ; x 65,536 rounds (~1 s each)

        ifdef   SDCBOOT                 ; (0.694; 2026-11-22: the
                org     DRV_AREA        ;   hard drive image bootable from the
dv_head         DRV_HEAD                ;   SDC) the boot driver: drive A the
                fcb     0               ;   SDC's drive 0, the image TIGER
dv_flags        fcb     DVF_HDA         ;   started from (boot/boot.asm
                fcn     "CoCo SDC"      ;   -DSDCBOOT)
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
mod_name        fcs     "SDC"
dv_exp          fdb     dv_head-mod_start
dv_head         DRV_HEAD
                fcb     0               ; DV_LIVE (the Kernal's dk_live)
                fcb     0               ; DV_FLAGS (the SDC checks its own)
                fcn     "CoCo SDC"      ; DV_NAME
        endc

; dk_init: is there an SDC? In its command mode $FF4A reads back its
; response, not what was written there; a floppy controller (the drive
; set to kind SDC by mistake) reads back its sector register, as written:
; then no sector is asked of it here (a command written to $FF48 would be
; the floppy controller's, and its end an NMI)
dk_init         clr     dk_wr
        ifdef   SDCBOOT                 ; (0.695) the drives as at start-up:
                lda     dv_flags,pcr    ;   drive A the image until Drivers
                anda    #~DVF_MOVED     ;   moves it to C
                sta     dv_flags,pcr
        endc
                pshs    cc
                orcc    #CC_I|CC_F
                clr     sdc_ok,pcr
                lda     MPI_SLOT        ; (0.670) the slots as at start-up
                sta     sdc_mpi,pcr
                clrb
dki_l           tfr     b,a             ; the other slots first, the one
                eora    sdc_mpi,pcr     ;   selected last
                anda    #3
                beq     dki_n
                bsr     dki_try
                bne     dki_y           ; (Z clear: an SDC answered)
dki_n           incb
                cmpb    #4
                blo     dki_l
                ldb     sdc_mpi,pcr
                andb    #3
                bsr     dki_try
                beq     dki_x
dki_y           inc     sdc_ok,pcr
dki_x           lda     sdc_mpi,pcr
                sta     MPI_SLOT
                puls    cc,pc
dki_try         stb     sdc_sel,pcr     ; (the slot tried: kept if it answers)
                lda     sdc_mpi,pcr     ; SCS on slot B: an SDC there? (Z set)
                anda    #$F0
                pshs    b
                ora     ,s+
                sta     MPI_SLOT
                lda     $FF41           ; (2026-12-27) SDC-DOS's own test: two bits
                bita    #$FD            ;   of $FF43 follow the flash's data
                beq     dkt_n           ;   register, $FF42. Before, an empty slot
                clr     $FF42           ;   passed for an SDC (it doesn't read back
                lda     $FF43           ;   what was written either). $FF41 0 or 2:
                ldb     #$64            ;   a Becker port, whose data $FF42 is
                stb     $FF42
                eora    $FF43
                clr     $FF42
                cmpa    #$60            ; bits 5 and 6, only they
                beq     dkt_y
dkt_n           clra                    ; (Z set: not one)
                rts
dkt_y           lda     #1              ; (Z clear: an SDC)
                rts
sdc_mpi         fcb     0
sdc_sel         fcb     0
dk_on
dk_off          rts

sdc_try         fcb     0
sdc_ok          fcb     0               ; an SDC answered (dk_init)

; dk_lim: B = how many tracks curDrive has (its driveType), as the floppy
; driver reports it (RBF reads it for double stepping, which does not
; apply here: the LSN goes as it is)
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

; WriteTrack: an image has no tracks to write
k_WriteTrack    ldx     #INCOMPATIBLE
                orcc    #CC_C
                rts

; NewDisk: the image is always there; reading its LSN 0 says if it answers
k_NewDisk       jsr     dk_stx          ; (jsr: the Kernal, from a module anywhere)
                lda     #$C0
                sta     ,x
                ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; dk_rw: one sector, dv_lsn, r4 the buffer, dk_wr nonzero to write.
; Carry set, X = DEV_NOT_FOUND (no SDC answered, or no image in its drive)
; or DAT_CHKSUM_ERR (a sector the SD card could not read or write, after a
; second try).
;----------------------------------------------------------------------
dk_rw           tst     sdc_ok,pcr      ; no SDC: no drive
                bne     sr_y
                ldx     #DEV_NOT_FOUND
                orcc    #CC_C
                rts
sr_y            tst     dk_wr           ; a write: this drive's cached
                beq     sr_0            ;   sectors may be stale now
                jsr     xc_wdk
sr_0            pshs    cc,y,u
                orcc    #CC_I|CC_F
        ifdef   SDCBOOT                 ; the boot driver: the SDC's drive 0
                clra                    ;   is drive A until Drivers has made
                ldb     curDrive        ;   it the hard drive (kind 4, drive
                andb    #3              ;   C: 0.695), then that drive; any
                ldx     #driveType      ;   other left on this driver (a
                lda     dv_flags,pcr    ;   floppy's letter: there is no
                bita    #DVF_MOVED      ;   floppy driver here) has no disk
                beq     sr_pd1
                lda     b,x
                anda    #DRV_KIND
                cmpa    #DRK_HD
                bne     sr_pnd
                clra
                bra     sr_pd0
sr_pd1          clra
                tstb
                beq     sr_pd0
sr_pnd          puls    cc,y,u
                ldx     #DEV_NOT_FOUND
                orcc    #CC_C
                rts
sr_pd0          pshs    a
        else
                clra                    ; the SDC's drive: how many SDC
                ldb     curDrive        ;   drives come before this one
                andb    #3
                ldx     #driveType
sr_p            decb
                bmi     sr_pd
                pshs    a
                lda     b,x
                anda    #DRV_KIND
                cmpa    #DRK_SDC
                puls    a
                bne     sr_p
                inca
                bra     sr_p
sr_pd           eora    #1              ; the first: drive 1, the next: 0
                anda    #1
                pshs    a               ; (0,s: the drive)
        endc
                lda     #2
                sta     sdc_try,pcr
sr_again        lda     sdc_mpi,pcr     ; (0.670) SCS on the SDC's slot
                anda    #$F0
                ora     sdc_sel,pcr
                sta     MPI_SLOT
                lda     #SDC_CMDM       ; command mode
                sta     SDC_LATCH
                lbsr    sdc_idle        ; (not busy from before)
                bcs     sr_nd
                lda     dv_alsn         ; the LSN: 24 bits (0.747: the
                sta     SDC_P1          ;   partition's start and the LSN)
                ldd     dv_alsn+1
                sta     SDC_P2
                stb     SDC_P3
                ldx     <r4
                tst     dk_wr
                bne     sr_w
                lda     ,s              ; a read
                ora     #SDC_RD
                sta     SDC_ST
                bsr     sdc_wait        ; (0.717) 20 us before any register
                lbsr    sdc_ready
                bcs     sr_fail
                ldb     #128            ; the sector, two bytes at a time
                pshs    b
sr_rl           ldd     SDC_P2
                std     ,x++
                dec     ,s
                bne     sr_rl
                leas    1,s
                bra     sr_end

sr_w            lda     ,s              ; a write
                ora     #SDC_WR
                sta     SDC_ST
                bsr     sdc_wait        ; (0.717) 20 us before any register
                bsr     sdc_ready
                bcs     sr_fail
                ldb     #128
                pshs    b
sr_wl           ldd     ,x++
                std     SDC_P2
                dec     ,s
                bne     sr_wl
                leas    1,s

sr_end          lbsr    sdc_idle        ; done, and well?
                bcs     sr_nd
                bita    #ST_FAIL
                bne     sr_fail
                bsr     sdc_off         ; command mode off
                leas    1,s
                puls    cc,y,u
                ldx     #0
                andcc   #~CC_C
                rts
sr_fail         bsr     sdc_off
                dec     sdc_try,pcr     ; an error: once more
                lbne    sr_again
                ldx     #DAT_CHKSUM_ERR
                bra     sr_x
sr_nd           bsr     sdc_off         ; no SDC answered
                ldx     #DEV_NOT_FOUND
sr_x            leas    1,s
                puls    cc,y,u
                orcc    #CC_C
                rts

; sdc_off: command mode off, the latch as the floppy driver left it (its
; drive selected and spinning: dskReg, its shadow; HALT never armed)
sdc_off         bsr     sdc_off0
                pshs    a               ; (0.670) and SCS back
                lda     sdc_mpi,pcr
                sta     MPI_SLOT
                puls    a,pc
sdc_off0        pshs    a
                lda     dskReg
                anda    #$7F
                sta     SDC_LATCH
                puls    a,pc

; sdc_wait (0.717; 2026-12-07: SDC testers saw parts of the
; screen load wrongly): the SDC's guide asks for 20 us after a command is
; written before any of its registers is touched; a status read sooner
; can show the last command's READY, and the sector was read before the
; SDC had it. 10 rounds: 50 cycles, 28 us on a CoCo 3 at double speed
sdc_wait        pshs    a
                lda     #10
sdw_l           deca
                bne     sdw_l
                puls    a,pc

; sdc_ready: after a command, waits for the SDC to have the sector (a
; read) or to want it (a write). Carry set: it failed (no image in that
; drive, a sector past its end), or never answered
sdc_ready       pshs    x,b
                ldb     #SDC_TMO
                ldx     #0
sdy_l           lda     SDC_ST
                bmi     sdy_e           ; failed
                bita    #ST_READY
                bne     sdy_ok
                leax    -1,x
                bne     sdy_l
                decb
                bne     sdy_l
sdy_e           orcc    #CC_C
                puls    b,x,pc
sdy_ok          andcc   #~CC_C
                puls    b,x,pc

; sdc_idle: waits for the SDC not busy; A = its status. Carry set: it
; stayed busy (no SDC: nothing answers in command mode)
sdc_idle        pshs    x,b
                ldb     #SDC_TMO
                ldx     #0
sdi_l           lda     SDC_ST
                bita    #ST_BUSY
                beq     sdi_ok
                leax    -1,x
                bne     sdi_l
                decb
                bne     sdi_l
                orcc    #CC_C
                puls    b,x,pc
sdi_ok          andcc   #~CC_C
                puls    b,x,pc

        ifndef  SDCBOOT
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
        endc
