; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; ide.asm - the IDE driver (0.545; 2026-11-09; drivers out of the Kernal, loaded as
; needed from System). A driver file in System ("IDE", kind 3), loaded at
; start-up by apps/drivers.asm for the drives whose kind is IDE: an OS-9
; module, position-independent (tools/piccheck.py checks it).
;
; The hardware: an IDE interface at $FF50 (Glenside IDE, Cloud-9's
; SuperIDE and their compact-flash adapters; XRoar's "ide" cartridge):
;   $FF50 data (low byte)   $FF51 error / features   $FF52 sector count
;   $FF53-$FF55 LBA 0-23    $FF56 drive and head (LBA 24-27)
;   $FF57 status / command  $FF58 the data latch (high byte)
; A 16-bit data word: reading $FF50 gives its low byte and latches its high
; byte at $FF58; writing $FF58 first sets the high byte, then writing $FF50
; sends the word.
;
; The layout: one 256-byte sector in each 512-byte IDE sector (its first
; half, the low and high bytes of the first 128 words; the rest zero), the
; way HDB-DOS and NitrOS-9's IDE drivers keep a CoCo disk on a hard drive
; or a compact-flash card. XRoar's .vhd images hold just those halves:
; a 15MB TIGER volume is a 15MB file.
;
; The partitions: the sector comes from the Kernal as 24 bits (dv_alsn,
; 0.747: the drive's partition start + the volume's LSN; LBA up to 16M
; sectors). Until the partition table, Drivers starts the first drive of
; kind IDE at the hard drive's first 16MB (LBA 0-65535), the next at its
; second 16MB (LBA 65536-...), and so on: the master drive (one hard drive).
;----------------------------------------------------------------------

                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "drvif.inc"
                include "geosvars.inc"
                include "dvsyms.inc"
                include "module.inc"

IDE_DATA        equ     $FF50
IDE_CNT         equ     $FF52
IDE_LBA0        equ     $FF53
IDE_LBA1        equ     $FF54
IDE_LBA2        equ     $FF55
IDE_HEAD        equ     $FF56
IDE_ST          equ     $FF57           ; status (read), command (write)
IDE_LATCH       equ     $FF58
IDE_CMD_RD      equ     $20             ; READ SECTORS
IDE_CMD_WR      equ     $30             ; WRITE SECTORS
IDE_LBA         equ     $E0             ; LBA addressing, the master drive
ST_BSY          equ     $80
ST_DRQ          equ     $08
ST_ERR          equ     $01
IDE_TMO         equ     4               ; x 65,536 rounds (~1 s each)

        ifdef   HDBOOT                  ; (2026-12-26) the boot driver of a
                org     DRV_AREA        ;   hard drive that starts by itself
dv_head         DRV_HEAD
                fcb     0
dv_flags        fcb     DVF_HDA
                fcn     "IDE"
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
mod_name        fcs     "IDE 512"
        else
mod_name        fcs     "IDE"
        endc
dv_exp          fdb     dv_head-mod_start
dv_head         DRV_HEAD
                fcb     0               ; DV_LIVE (the Kernal's dk_live)
                fcb     0               ; DV_FLAGS (the drive checks its own)
                fcn     "IDE"           ; DV_NAME
        endc

; dk_init: finds the interface's Multi-Pak slot. Its registers at $FF50-
; $FF58 are in the SCS area ($FF40-$FF5F), where the floppy controller
; answers too (its registers again, $FF50 as $FF40...: a write there can
; halt the CPU, as its DSKREG): the slot that SCS selects is switched to
; the interface for each sector and back after. The slot selected at
; start-up is the floppy's (the boot); the others are tried first, by
; writing two of the interface's registers and reading them back (values
; that, written to a floppy controller's DSKREG, select no motor and no
; halt), then that one (a DriveWire boot: the interface may be the one
; selected). Without a Multi-Pak $FF7F is nothing: no harm in the writes.
dk_init         clr     dk_wr
        ifdef   HDBOOT
                lbsr    hdb_ini
        endc
                lda     MPI_SLOT        ; the slots as at start-up
                sta     ide_mpi,pcr
                clrb
idi_l           tfr     b,a
                eora    ide_mpi,pcr     ; (the one selected: last)
                anda    #3
                beq     idi_n
                bsr     idi_try
                bcc     idi_ok
idi_n           incb
                cmpb    #4
                blo     idi_l
                ldb     ide_mpi,pcr
                andb    #3
                bsr     idi_try
                bcc     idi_ok
                ldb     #$FF            ; not found: no switching
idi_ok          stb     ide_sel,pcr
                lda     ide_mpi,pcr     ; back as it was
                sta     MPI_SLOT
dk_on
dk_off
hdb_rts         rts
idi_try         pshs    b               ; SCS on slot B (CTS as it was)
                lda     ide_mpi,pcr
                anda    #$F0
                ora     ,s
                sta     MPI_SLOT
                lda     #$12
                sta     IDE_LBA0
                lda     #$21
                sta     IDE_LBA1
                lda     IDE_LBA0
                cmpa    #$12
                bne     idt_no
                lda     IDE_LBA1
                cmpa    #$21
                bne     idt_no
                andcc   #~CC_C
                puls    b,pc
idt_no          orcc    #CC_C
                puls    b,pc

; ide_on / ide_off: the interface's slot selected (SCS) / back
; (0.548: the slot the user placed it in, Settings > Multi-Pak, before the
; one found by trying)
ide_on          ldb     mpiCfg+1
                beq     ido_f
                decb
                bra     ido_s
ido_f           ldb     ide_sel,pcr
                bmi     ido_x
ido_s           lda     ide_mpi,pcr
                anda    #$F0
                pshs    b
                ora     ,s+
                sta     MPI_SLOT
ido_x           rts
ide_off         pshs    a
                lda     mpiCfg+1
                bne     idf_b
                lda     ide_sel,pcr
                bmi     idf_x
idf_b
                lda     ide_mpi,pcr
                sta     MPI_SLOT
idf_x           puls    a,pc

ide_try         fcb     0
ide_mpi         fcb     0               ; $FF7F at start-up
ide_sel         fcb     $FF             ; the interface's slot ($FF: none)

; dk_lim: B = how many tracks curDrive has (its driveType), as the
; floppy driver reports it (RBF reads it for double stepping, which does
; not apply here: the LSN goes as it is)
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

; WriteTrack: a hard drive has no tracks to write
k_WriteTrack    ldx     #INCOMPATIBLE
                orcc    #CC_C
                rts

; NewDisk: the drive is always there; reading its LSN 0 says if it answers
k_NewDisk       jsr     dk_stx          ; (jsr: the Kernal, from a module anywhere)
                lda     #$C0
                sta     ,x
                ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; dk_rw: one sector, dv_lsn, r4 the buffer, dk_wr nonzero to write.
; Carry set, X = DEV_NOT_FOUND (no drive answered) or DAT_CHKSUM_ERR (the
; drive reported an error, after a second try).
;----------------------------------------------------------------------
dk_rw
        ifdef   HDBOOT
                lbsr    hdb_chk
                lbcs    hdb_rts
        endc
                tst     dk_wr           ; a write: this drive's cached
                beq     ir_0            ;   sectors may be stale now
                jsr     xc_wdk
ir_0            pshs    cc,y,u
                orcc    #CC_I|CC_F
                lbsr    ide_on          ; (0.747: the sector, partition and
                                        ;   all, is the Kernal's dv_alsn)
                lda     #2
                sta     ide_try,pcr
ir_again        lda     #IDE_LBA        ; the master, by LBA
                sta     IDE_HEAD
                lbsr    ide_ready
                lbcs    ir_nd
                lda     #1
                sta     IDE_CNT
                ldd     dv_alsn+1       ; (24 bits: LBA 0-2; LBA 3 is 0, in
                stb     IDE_LBA0        ;   IDE_HEAD's low bits)
                sta     IDE_LBA1
                lda     dv_alsn
                sta     IDE_LBA2        ; (IDE_HEAD: written above)
                ldx     <r4
                tst     dk_wr
                bne     ir_w
                lda     #IDE_CMD_RD     ; a read
                sta     IDE_ST
                lbsr    ide_drq
                bcs     ir_fail
        ifdef   WHOLE                   ; (2026-12-28) all 512 bytes
                ldy     #64
        else
                ldy     #32             ; the sector: the first 128 words, four
        endc                            ;   a turn (2026-12-28: a quarter less
ir_rl                                   ;   time a sector, with what follows)
                lda     IDE_DATA
                ldb     IDE_LATCH
                std     ,x++
                lda     IDE_DATA
                ldb     IDE_LATCH
                std     ,x++
                lda     IDE_DATA
                ldb     IDE_LATCH
                std     ,x++
                lda     IDE_DATA
                ldb     IDE_LATCH
                std     ,x++
                leay    -1,y
                bne     ir_rl
        ifndef  WHOLE
                ldb     #64             ; the rest: not ours
ir_rz           lda     IDE_DATA
                lda     IDE_DATA
                decb
                bne     ir_rz
        endc
                bra     ir_end

ir_w            lda     #IDE_CMD_WR     ; a write
                sta     IDE_ST
                lbsr    ide_drq
                bcs     ir_fail
        ifdef   WHOLE
                clrb                    ; (256 words)
        else
                ldb     #128
        endc
ir_wl           lda     1,x
                sta     IDE_LATCH
                lda     ,x
                sta     IDE_DATA
                leax    2,x
                decb
                bne     ir_wl
        ifndef  WHOLE
                clra                    ; the rest: zeros
                sta     IDE_LATCH
                ldb     #128
ir_wz           sta     IDE_DATA
                decb
                bne     ir_wz
        endc

ir_end          lbsr    ide_ready       ; done, and well?
                bcs     ir_nd
                bita    #ST_ERR
                bne     ir_fail
                lbsr    ide_off
                puls    cc,y,u
                ldx     #0
                andcc   #~CC_C
                rts
ir_fail         dec     ide_try,pcr     ; an error: once more
                lbne    ir_again
                ldx     #DAT_CHKSUM_ERR
                bra     ir_x
ir_nd           ldx     #DEV_NOT_FOUND  ; no drive answered
ir_x            lbsr    ide_off
                puls    cc,y,u
                orcc    #CC_C
                rts

; ide_ready: waits for the drive not busy; A = its status. Carry set: it
; stayed busy (no drive: the bus floats busy)
ide_ready       pshs    x,b
                ldb     #IDE_TMO
                ldx     #0
idr_l           lda     IDE_ST
                bpl     idr_ok
                leax    -1,x
                bne     idr_l
                decb
                bne     idr_l
                orcc    #CC_C
                puls    b,x,pc
idr_ok          andcc   #~CC_C
                puls    b,x,pc

; ide_drq: after a command, waits for the drive to want the data (DRQ).
; Carry set: it reported an error, or never asked
ide_drq         pshs    x,b
                ldb     #IDE_TMO
                ldx     #0
idq_l           lda     IDE_ST
                bmi     idq_n           ; (busy: the other bits mean nothing)
                bita    #ST_ERR|ST_DRQ
                bne     idq_s
idq_n           leax    -1,x
                bne     idq_l
                decb
                bne     idq_l
idq_e           orcc    #CC_C
                puls    b,x,pc
idq_s           bita    #ST_ERR
                bne     idq_e
                andcc   #~CC_C
                puls    b,x,pc

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
