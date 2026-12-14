;----------------------------------------------------------------------
; disk.asm - the floppy driver: GEOS's block calls on the WD1793 (high part)
;
; Once the boot loader switches the SAM to all-RAM mode the Disk BASIC ROM
; is gone and DSKCON with it, so the Kernal drives the controller itself:
; DSKREG $FF40 (drive select, motor, density, HALT enable) and the WD1793
; at $FF48-$FF4B. tools/wd1793.py models both; tools/test_disk.py calls
; every routine here through its real jump-table entry.
;
; Specs: ~/refs/geodocs/geotech.txt 1-304..1-314 (NewDisk, EnterTurbo,
; ExitTurbo, PurgeTurbo, GetBlock, PutBlock, ReadBlock, WriteBlock,
; VerWriteBlock) and 1-801, 1-802 (InitForIO, DoneWithIO).
;
; TRACK AND SECTOR ARE PHYSICAL here, in the CoCo's own numbering: track
; 0-34, sector 1-18, the way tools/mkdsk.py and tools/rbf.py count them.
; GEOS's C64 block numbering (track 1-35, sector 0-20, and the C64's
; varying sectors per track) is NOT translated at this level; that belongs
; to the RBF layer above, which is the next step. An app that calls
; ReadBlock itself is doing raw disk access, and on TIGER raw means the
; CoCo's geometry.
;
; Errors come back in X with the carry set, as k_unimpl does; carry clear
; and X = 0 when the call worked. The codes are GEOS's (geosconst.inc).
;
; PACING. At double density - which an 18 x 256 CoCo disk is - a byte
; arrives every 32 us, 28 cycles at 0.895 MHz. The transfer loop below is
; 19 of them and is paced by DSKREG bit 7: with HALT ENABLE set the
; controller freezes the CPU until each byte is ready, so the loop needs
; neither a DRQ poll nor the NMI scheme RS-DOS uses. Nothing else may run
; between bytes, so IRQs are masked for the whole command. HALT also holds
; the CPU through the head settle and up to a full revolution of
; rotational latency, so the machine stops for up to about 0.2 s a sector.
; RS-DOS behaves the same way. A later pass can poll the status for the
; first DRQ with interrupts still live and arm HALT only then, which would
; give the clock those ticks back.
;
; ARMING HALT. The controller computes the line as
;     HALT = HALT ENABLE and not DRQ and not INTRQ
; with no term for whether a command is running. So DSKREG bit 7 must go
; on only AFTER the command has been written, or the CPU halts on the spot
; and can never reach the instruction that would start it - a dead machine
; that only a reset recovers, because reset clears DSKREG. For the same
; reason HALT comes off before the status register is read at the end: that
; read clears INTRQ, which would arm the line again. This cost a freeze on
; real hardware on 2026-10-29; tools/wd1793.py modelled HALT as "only while
; a Type II command is busy" and let it through. The model is the plain
; gate now, so the simulator deadlocks the same way.
;
; NMI. On the Tandy controller INTRQ may reach NMI while DSKREG bit 7 is
; set (which controller bit arms it differs between them, so the model
; leaves it off by default - see tools/wd1793.py). The loop below does not
; care either way, which is why it counts its bytes instead of ending on
; the NMI the way RS-DOS does. INTRQ comes two byte times after the last
; data byte, by which point that byte is in A and the loop is halted on
; the STA that will store it; hw_init points the NMI vector at a bare RTI,
; which returns to exactly that STA with A intact. tools/test_disk.py
; checks a read and a write with the controller's NMI armed.
;----------------------------------------------------------------------

DK_TRACKS       equ     35              ; tracks on a standard CoCo disk
DK_SPT          equ     18              ; sectors a track, numbered 1-18
DK_TRIES        equ     5               ; attempts at a sector before giving up
DK_VTRIES       equ     5               ; VerWriteBlock rounds (1-314)
DK_SPINUP       equ     56000           ; ~0.5 s at 8 cycles a turn
DK_WOUTER       equ     4               ; dk_wait timeout, ~3.8 s in all

;----------------------------------------------------------------------
; dk_init: called from k_start. The variables below are assembled as zero
; and a cold start never changes them, but a warm start after reset runs
; through here with the controller in an unknown state.
;----------------------------------------------------------------------
dk_init         clr     dk_reg
                clr     dk_homed
                clr     dk_st
                clr     dk_wr
                ldx     #dk_trk
                clr     ,x+
                clr     ,x+
                clr     ,x+
                clr     ,x
                lda     #FDC_FORCEINT   ; stop anything the chip was doing
                sta     FDC_CMD
                lda     FDC_CMD         ; and clear its INTRQ
                clr     DSKREG
                rts

;----------------------------------------------------------------------
; dk_sel: A = the drive select bit for curDrive.
;----------------------------------------------------------------------
dk_sel          lda     curDrive
                anda     #3
                leax    dk_selbits,pcr
                lda     a,x
                rts

dk_selbits      fcb     %00000001,%00000010,%00000100,DK_DRIVE3

;----------------------------------------------------------------------
; dk_on: select curDrive, motor on, and wait for it to come up to speed
; if it was not already running. Nothing happens when it was.
; dk_off: motor off. Where the head sits is then unknown.
;----------------------------------------------------------------------
dk_on           lbsr    dk_sel
                ora     #DK_MOTOR|DK_DENSITY
                cmpa    dk_reg
                beq     dkon_x          ; this drive is already spinning
                sta     dk_reg
                sta     DSKREG
                clr     dk_homed        ; a drive that just started: home it
                lbsr    dk_spin
dkon_x          rts

dk_off          clr     dk_reg
                clr     DSKREG
                clr     dk_homed
                rts

dk_spin         pshs    y
                ldy     #DK_SPINUP
dksp_l          leay    -1,y
                bne     dksp_l
                puls    y,pc

;----------------------------------------------------------------------
; dk_wait: wait for Busy to drop; A = the status. The chip always
; finishes - a sector that is not there takes five revolutions - but a
; dead controller would hang the machine, so the wait is bounded and ends
; in a forced interrupt and a Not Ready status.
;----------------------------------------------------------------------
dk_wait         pshs    x,b
                ldb     #DK_WOUTER
dkw_o           ldx     #0
dkw_l           lda     FDC_CMD
                bita    #FDS_BUSY
                beq     dkw_x
                leax    -1,x
                bne     dkw_l
                decb
                bne     dkw_o
                lda     #FDC_FORCEINT   ; the chip is not answering
                sta     FDC_CMD
                lda     #FDS_NOTRDY
dkw_x           puls    b,x,pc

;----------------------------------------------------------------------
; dk_home: Restore - step the head out until it finds track 0.
;----------------------------------------------------------------------
dk_home         lda     #FDC_RESTORE
                sta     FDC_CMD
                lbsr    dk_wait
                bita    #FDS_NOTRDY
                bne     dkhm_nr
                bita    #FDS_TRK0       ; the head really is on track 0
                beq     dkhm_se
                lbsr    dk_trkx
                clr     ,x
                lda     #1
                sta     dk_homed
                ldx     #0
                andcc   #~CC_C
                rts
dkhm_nr         ldx     #DEV_NOT_FOUND
                bra     dkhm_err
dkhm_se         ldx     #HDR_NOT_THERE
dkhm_err        clr     dk_homed
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; dk_trkx: X -> this drive's believed head position.
; dk_stx:  X -> this drive's GEOS status byte.
;----------------------------------------------------------------------
dk_trkx         ldb     curDrive
                andb    #3
                leax    dk_trk,pcr
                abx
                rts

dk_stx          ldb     curDrive
                andb    #3
                ldx     #driveStatus
                abx
                rts

;----------------------------------------------------------------------
; dk_seek: A = the track wanted. The chip steps from its own track
; register towards the data register, so the register has to be loaded
; from what we believe first; it is also what a Read or Write compares
; against the ID field on the disk, so it is set here either way.
;----------------------------------------------------------------------
dk_seek         cmpa    #DK_TRACKS
                blo     dksk_ok
                ldx     #INV_TRACK
                orcc    #CC_C
                rts
dksk_ok         pshs    a
                tst     dk_homed
                bne     dksk_have
                lbsr    dk_home
                bcs     dksk_err
dksk_have       lbsr    dk_trkx
                lda     ,x
                sta     FDC_TRK
                lda     ,s
                cmpa    ,x
                beq     dksk_done       ; the head is already there
                sta     FDC_DAT
                lda     #FDC_SEEK
                sta     FDC_CMD
                lbsr    dk_wait
                bita    #FDS_NOTRDY
                bne     dksk_nr
                bita    #FDS_SEEKERR
                bne     dksk_se
                lbsr    dk_trkx
                lda     ,s
                sta     ,x
dksk_done       puls    a
                ldx     #0
                andcc   #~CC_C
                rts
dksk_nr         ldx     #DEV_NOT_FOUND
                bra     dksk_e2
dksk_se         ldx     #HDR_NOT_THERE
dksk_e2         clr     dk_homed        ; the head is somewhere unknown now
dksk_err        puls    a
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; dk_status: A = the Type II status the command left. Carry clear and
; X = 0 when it was clean, else carry set and X = the GEOS error.
; Status bit 6 (write protect) and bit 5 (write fault) only mean that on
; a write; on a read bit 5 is the deleted-data mark, which is not an error.
;----------------------------------------------------------------------
dk_status       bita    #FDS_NOTRDY
                bne     dkst_nr
                bita    #FDS_RNF
                bne     dkst_rnf
                bita    #FDS_CRC
                bne     dkst_crc
                bita    #FDS_LOST
                bne     dkst_lost
                tst     dk_wr
                beq     dkst_ok
                bita    #FDS_WPROT
                bne     dkst_wp
                bita    #FDS_WFAULT
                bne     dkst_wf
dkst_ok         ldx     #0
                andcc   #~CC_C
                rts
dkst_nr         ldx     #DEV_NOT_FOUND
                bra     dkst_err
dkst_rnf        ldx     #HDR_NOT_THERE
                bra     dkst_err
dkst_crc        ldx     #DAT_CHKSUM_ERR
                bra     dkst_err
dkst_lost       ldx     #BYTE_DEC_ERR
                bra     dkst_err
dkst_wp         ldx     #WR_PR_ON
                bra     dkst_err
dkst_wf         ldx     #WR_VER_ERR
dkst_err        orcc    #CC_C
                rts

;----------------------------------------------------------------------
; dk_xfer: issue the command for r1H on the current track and move the
; 256 bytes to or from r4. IRQs are masked for the whole of it: the loop
; has 9 spare cycles of the 28 a byte takes, nowhere near enough for the
; 60 Hz interrupt, and HALT does not help there - the CPU is running, not
; halted, at the moment the byte has to be taken.
;----------------------------------------------------------------------
dk_xfer         lda     <r1H
                sta     FDC_SEC
                ldx     <r4
                ldy     #256
                ldb     dk_reg          ; the value that arms HALT, held in B
                orb     #DK_HALT        ;   until the command is on its way
                pshs    cc
                orcc    #CC_I|CC_F
                tst     dk_wr
                bne     dkx_write
                lda     #FDC_READ
                sta     FDC_CMD
                stb     DSKREG          ; arm HALT only now: see below
dkx_rd          lda     FDC_DAT         ; 5  held here until the byte is ready
                sta     ,x+             ; 6
                leay    -1,y            ; 5
                bne     dkx_rd          ; 3  19 of the 28 cycles a byte takes
                bra     dkx_end
dkx_write       lda     #FDC_WRITE
                sta     FDC_CMD
                stb     DSKREG
dkx_wr          lda     ,x+             ; 6
                sta     FDC_DAT         ; 5
                leay    -1,y            ; 5
                bne     dkx_wr          ; 3
dkx_end         lda     dk_reg          ; drop HALT before the status read
                sta     DSKREG          ;   below, which clears INTRQ
                lbsr    dk_wait
                sta     dk_st
                puls    cc              ; interrupts back on
                lda     dk_st
                lbra    dk_status

;----------------------------------------------------------------------
; dk_rw: one sector with retries. r1L track, r1H sector, r4 buffer,
; dk_wr nonzero to write. A retry re-homes the head first, since a
; mispositioned head is the usual reason a sector cannot be found; a
; protected disk or a drive that is not there will not improve, so those
; two come straight back.
;----------------------------------------------------------------------
dk_rw           lda     <r1H            ; sectors are 1-18 on a CoCo disk
                beq     dkrw_nosec
                cmpa    #DK_SPT
                bhi     dkrw_nosec
                lda     <r1L
                cmpa    #DK_TRACKS
                blo     dkrw_go
                ldx     #INV_TRACK
                bra     dkrw_bad
dkrw_nosec      ldx     #DBLK_NOT_THERE
dkrw_bad        orcc    #CC_C
                rts

dkrw_go         lda     #DK_TRIES
                sta     dk_try
dkrw_try        lbsr    dk_on
                lda     <r1L
                lbsr    dk_seek
                bcs     dkrw_chk
                lbsr    dk_xfer
                bcc     dkrw_ok
dkrw_chk        cmpx    #WR_PR_ON
                beq     dkrw_fail
                cmpx    #DEV_NOT_FOUND
                beq     dkrw_fail
                clr     dk_homed        ; find track 0 again and retry
                dec     dk_try
                bne     dkrw_try
dkrw_fail       orcc    #CC_C
                rts
dkrw_ok         ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; InitForIO / DoneWithIO (1-801, 1-802). On the C64 these open and close
; serial communication; here they start and stop the drive, which is the
; same bracket around a run of block calls.
;----------------------------------------------------------------------
k_InitForIO     lbsr    dk_on
                bra     dk_noerr

k_DoneWithIO    lbsr    dk_off
dk_noerr        ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; EnterTurbo / ExitTurbo / PurgeTurbo (1-305..1-307). The C64's drive has
; a CPU of its own and GEOS downloads a fast loader into it; the CoCo's
; drive has no CPU, so "turbodos loaded and running" means no more than
; "this drive is selected and up to speed". The driveStatus bits are kept
; anyway, because apps read them: bit 7 loaded, bit 6 running.
;----------------------------------------------------------------------
k_EnterTurbo    lbsr    dk_on
                lbsr    dk_stx
                lda     #$C0
                sta     ,x
                bra     dk_noerr

k_ExitTurbo     lbsr    dk_stx
                lda     ,x
                anda    #$BF            ; still loaded, no longer running
                sta     ,x
                lbsr    dk_off
                bra     dk_noerr

k_PurgeTurbo    lbsr    dk_stx
                clr     ,x
                lbsr    dk_off
                bra     dk_noerr

;----------------------------------------------------------------------
; LSN <-> Physical track and sector
; LSN = phys_track * 18 + (phys_sector - 1)
;----------------------------------------------------------------------
lsn_to_phys     pshs    x
                ldx     #0
l2p_lp          cmpd    #DK_SPT
                blo     l2p_done
                subd    #DK_SPT
                leax    1,x
                bra     l2p_lp
l2p_done        tfr     x,a             ; A = track (0..34)
                incb                    ; B = sector (1..18)
                puls    x,pc

phys_to_lsn     decb                    ; 1..18 -> 0..17
                pshs    b
                ldb     #DK_SPT
                mul                     ; D = A * 18
                addb    ,s+
                adca    #0
                rts

; geos_to_phys: turns GEOS (r1L, r1H) into physical (r1L, r1H)
; Inputs: r1L (track 1..3), r1H (sector 0..255)
; Outputs: Carry clear, r1L = phys track (0..34), r1H = phys sector (1..18)
; On error: Carry set, X = INV_TRACK
geos_to_phys    lda     <r1L
                beq     g2p_bad         ; track 0 is invalid
                deca                    ; A = LSN high byte (0..2)
                cmpa    #2
                bhi     g2p_bad         ; track > 3 is invalid (> 630 sectors)
                ldb     <r1H            ; B = LSN low byte (0..255)
                cmpd    #DK_TRACKS*DK_SPT ; D < total volume sectors (630)?
                bhs     g2p_bad
                bsr     lsn_to_phys
                sta     <r1L
                stb     <r1H
                andcc   #~CC_C
                rts
g2p_bad         ldx     #INV_TRACK
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; rbf_read_lsn / rbf_write_lsn: read or write sector by 16-bit LSN in D,
; buffer in X. Preserves U and Y.
;----------------------------------------------------------------------
rbf_read_lsn    pshs    d
                ldd     <r1
                pshs    d
                ldd     <r4
                pshs    d
                stx     <r4
                ldd     4,s             ; LSN
                bsr     lsn_to_phys
                sta     <r1L
                stb     <r1H
                clr     dk_wr
                lbsr    dk_rw
                puls    d
                std     <r4
                puls    d
                std     <r1
                leas    2,s
                rts

rbf_write_lsn   pshs    d
                ldd     <r1
                pshs    d
                ldd     <r4
                pshs    d
                stx     <r4
                ldd     4,s             ; LSN
                bsr     lsn_to_phys
                sta     <r1L
                stb     <r1H
                lda     #1
                sta     dk_wr
                lbsr    dk_rw
                bcs     rwl_err
                lbsr    dk_ver_write
rwl_err         puls    d
                std     <r4
                puls    d
                std     <r1
                leas    2,s
                rts

;----------------------------------------------------------------------
; NewDisk (1-304): make sure the drive is running and put the head over
; r1L (GEOS track 1..35).
;----------------------------------------------------------------------
k_NewDisk       lbsr    dk_on
                lbsr    dk_stx
                lda     #$C0
                sta     ,x
                clr     dk_homed
                lda     <r1L
                beq     knd_bad         ; track 0 invalid
                deca                    ; 1..35 -> 0..34
                cmpa    #DK_TRACKS
                bhs     knd_bad
                lbra    dk_seek
knd_bad         ldx     #INV_TRACK
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; ReadBlock / WriteBlock (1-312, 1-313): r1L track, r1H sector, r4
; buffer. In GEOS logical numbering: track = (LSN/256) + 1, sector = LSN%256.
;----------------------------------------------------------------------
k_ReadBlock     ldd     <r1
                pshs    d
                lbsr    geos_to_phys
                bcs     krb_err
                clr     dk_wr
                lbsr    dk_rw
                puls    d
                std     <r1
                rts
krb_err         puls    d
                std     <r1
                orcc    #CC_C
                rts

k_WriteBlock    ldd     <r1
                pshs    d
                lbsr    geos_to_phys
                bcs     kwb_err
                lda     #1
                sta     dk_wr
                lbsr    dk_rw
                puls    d
                std     <r1
                rts
kwb_err         puls    d
                std     <r1
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; VerWriteBlock (1-314): read the sector back and compare it with the
; buffer, and write it again if it differs. Five rounds, then WR_VER_ERR.
; r4 and r1 are inputs, preserved on return.
;----------------------------------------------------------------------
k_VerWriteBlock ldd     <r1
                pshs    d
                lbsr    geos_to_phys
                bcs     kvwb_err
                lbsr    dk_ver_write
                puls    d
                std     <r1
                rts
kvwb_err        puls    d
                std     <r1
                orcc    #CC_C
                rts

dk_ver_write    pshs    u
                lda     #DK_VTRIES
                sta     dk_vtry
dkv_round       clr     dk_wr
                ldu     <r4             ; the caller's buffer
                ldx     #diskBlkBuf
                stx     <r4
                lbsr    dk_rw
                stu     <r4             ; r4 back as GEOS leaves it
                bcs     dkv_again
                ldx     #diskBlkBuf
                ldy     #256
dkv_cmp         lda     ,x+
                cmpa    ,u+
                bne     dkv_again
                leay    -1,y
                bne     dkv_cmp
                puls    u
                ldx     #0
                andcc   #~CC_C
                rts
dkv_again       ldu     <r4             ; restore caller's buffer pointer
                lda     #1              ; it differs, or would not read:
                sta     dk_wr           ;   put it back out and look again
                lbsr    dk_rw
                bcs     dkv_out
                dec     dk_vtry
                bne     dkv_round
                ldx     #WR_VER_ERR
dkv_out         puls    u
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; GetBlock / PutBlock (1-310, 1-311): the same with the drive set up
; first, which is how most GEOS code reads and writes a sector. PutBlock
; writes and then verifies, as the reference describes.
;----------------------------------------------------------------------
k_GetBlock      lbsr    k_EnterTurbo
                bcs     dkgb_x
                lbra    k_ReadBlock
dkgb_x          rts

k_PutBlock      lbsr    k_EnterTurbo
                bcs     dkpb_x
                ldd     <r1
                pshs    d
                lbsr    geos_to_phys
                bcs     dkpb_err
                lda     #1
                sta     dk_wr
                lbsr    dk_rw
                bcs     dkpb_err2
                lbsr    dk_ver_write
                puls    d
                std     <r1
                rts
dkpb_err2       puls    d
                std     <r1
                rts
dkpb_err        puls    d
                std     <r1
                orcc    #CC_C
dkpb_x          rts

;----------------------------------------------------------------------
; Driver state. The GEOS-visible curDrive and driveStatus live in the
; cleared table area (kvars.inc); these are the driver's own.
;----------------------------------------------------------------------
dk_reg          fcb     0               ; DSKREG shadow: the latch is write only
dk_homed        fcb     0               ; the current drive's head position is known
dk_trk          fcb     0,0,0,0         ; believed head position, per drive
dk_st           fcb     0               ; status the last command left
dk_wr           fcb     0               ; nonzero: this command writes
dk_try          fcb     0               ; attempts left at this sector
dk_vtry         fcb     0               ; VerWriteBlock rounds left

