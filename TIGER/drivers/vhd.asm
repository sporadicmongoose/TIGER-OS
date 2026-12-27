; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vhd.asm - the virtual hard disk driver (0.738, 2026-12-13). A driver
; file in System ("Virtual HD", kind 7), loaded at start-up by
; apps/drivers.asm for the drives whose kind is the virtual hard disk: an
; OS-9 module, position-independent (tools/piccheck.py checks it).
;
; The hardware: the virtual hard disk the Color Computer emulators give
; (VCC's hard disk, MAME's coco_vhd; NitrOS-9's EmuDsk driver), a .vhd
; image of 256-byte sectors on the computer running the emulator:
;   $FF80-$FF82 the sector (logical record number, high byte first)
;   $FF83       the command (0 read, 1 write, 2 flush), then its status
;               (0 done; 2 or 4 no image; 5 the image is read-only; $FE an
;               unknown command; $FF nothing done since power-on)
;   $FF84-$FF85 the buffer's address, in the CPU's memory as mapped now
;   $FF86 (VCC) the image: 0 or 1; so the second drive of the kind is the
;   emulator's second hard disk
; The emulator moves the 256 bytes before the command write returns: no
; waiting. The buffer must not cross an 8K block boundary on a Color
; Computer 3 (the emulator copies through the MMU a byte at a time, so it
; does not matter there either, but a real one could). No Multi-Pak slot
; switching: $FF80 is not in the SCS area.
;
; The image: TIGERHD.VHD as for IDE, DriveWire and the CoCo SDC. The
; partitions as IDE's: an LSN is 16 bits, so a TIGER volume is up to
; 65,536 sectors (16MB); the first drive of this kind is the image's first
; 16MB, the next its second 16MB (the sector's high byte), and so on.
;----------------------------------------------------------------------

                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "drvif.inc"
                include "geosvars.inc"
                include "dvsyms.inc"
                include "module.inc"

VHD_LRN         equ     $FF80           ; the sector: $FF80 high, $FF82 low
VHD_CMD         equ     $FF83           ; command (write), status (read)
VHD_BUF         equ     $FF84           ; the buffer's address
VHD_SEL         equ     $FF86           ; (VCC) which image: 0 or 1
VHD_RD          equ     0
VHD_WR          equ     1
VHD_OFF         equ     $FF             ; the status at power-on

        ifdef   HDBOOT                  ; (2026-12-26) the boot driver of a
                org     DRV_AREA        ;   hard drive that starts by itself
dv_head         DRV_HEAD
                fcb     0
dv_flags        fcb     DVF_HDA
                fcn     "Virtual HD"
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
mod_name        fcs     "Virtual HD"
dv_exp          fdb     dv_head-mod_start
dv_head         DRV_HEAD
                fcb     0               ; DV_LIVE (the Kernal's dk_live)
                fcb     0               ; DV_FLAGS (the drive checks its own)
                fcn     "Virtual HD"    ; DV_NAME
        endc

; nothing to find or to turn on: the emulator answers at $FF80 or not
dk_init
        ifdef   HDBOOT
                lbsr    hdb_ini
        endc
dk_on
dk_off
hdb_rts         rts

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

; WriteTrack: a hard disk has no tracks to write
k_WriteTrack    ldx     #INCOMPATIBLE
                orcc    #CC_C
                rts

; NewDisk: the disk is always there; reading its LSN 0 says if it answers
k_NewDisk       jsr     dk_stx          ; (jsr: the Kernal, from a module anywhere)
                lda     #$C0
                sta     ,x
                ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; dk_rw: one sector, dv_lsn, r4 the buffer, dk_wr nonzero to write.
; Carry set, X = DEV_NOT_FOUND (no emulator's disk: no image, or none
; there) or WR_PR_ON (the image is read-only).
;----------------------------------------------------------------------
dk_rw
        ifdef   HDBOOT
                lbsr    hdb_chk
                lbcs    hdb_rts
        endc
                tst     dk_wr           ; a write: this drive's cached
                beq     vr_0            ;   sectors may be stale now
                jsr     xc_wdk
vr_0            pshs    cc
                orcc    #CC_I|CC_F
                clra                    ; the emulator's drive (0 or 1): how
                ldb     curDrive        ;   many drives of this kind come
                                        ;   before this one
                andb    #3
                ldx     #driveType
vr_p            decb
                bmi     vr_pd
                pshs    a
                lda     b,x
                anda    #DRV_KIND
                cmpa    #DRK_VHD
                puls    a
                bne     vr_p
                inca
                bra     vr_p
vr_pd           anda    #1
                sta     VHD_SEL         ; (VCC: $FF86; MAME has one drive)
                lda     dv_alsn         ; the sector: 24 bits (0.747: the
                sta     VHD_LRN         ;   partition's start and the LSN)
                ldd     dv_alsn+1
                std     VHD_LRN+1
                ldd     <r4
                std     VHD_BUF
                lda     #VHD_RD
                tst     dk_wr
                beq     vr_c
                lda     #VHD_WR
vr_c            sta     VHD_CMD         ; (done when the write returns)
                lda     VHD_CMD
                beq     vr_ok
                ldx     #WR_PR_ON
                cmpa    #5              ; read-only
                beq     vr_x
                ldx     #DEV_NOT_FOUND  ; no image ($02/$04), no emulator's disk
vr_x            puls    cc              ;   (the bus: $FF), or anything else
                orcc    #CC_C
                rts
vr_ok           puls    cc
                ldx     #0
                andcc   #~CC_C
                rts

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
