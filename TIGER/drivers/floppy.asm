;----------------------------------------------------------------------
; floppy.asm - the floppy driver (0.543: out of the Kernal; it was the first
; half of kernal/disk.asm): the CoCo's controller, DSKREG  (drive
; select, motor, density, HALT enable) and the WD1793 at -.
; Put after the Kernal by the boot loader on floppy disks (tools/mkkimg.py).
; tools/wd1793.py models the controller.
;
; PACING. At double density - which an 18 x 256 CoCo disk is - a byte
; arrives every 32 us, 28 cycles at 0.895 MHz. The transfer loop below is
; 19 of them and is paced by DSKREG bit 7: with HALT ENABLE set the
; controller freezes the CPU until each byte is ready, so the loop needs
; neither a DRQ poll nor the NMI scheme RS-DOS uses. Nothing else may run
; between bytes, so IRQs are masked for the transfer. The wait for the
; sector (head settle, rotational latency: up to 0.2 s) is not halted: the
; first DRQ is polled with interrupts live and HALT armed only then.
;
; ARMING HALT. The controller computes the line as
;     HALT = HALT ENABLE and not DRQ and not INTRQ
; with no term for whether a command is running. So DSKREG bit 7 must go
; on only AFTER the command has been written, or the CPU halts on the spot
; and can never reach the instruction that would start it. For the same
; reason HALT comes off before the status register is read at the end: that
; read clears INTRQ, which would arm the line again (a freeze on real
; hardware on 2026-10-29).
;
; NMI. On the Tandy controller INTRQ may reach NMI while DSKREG bit 7 is
; set. The loop counts its bytes instead of ending on the NMI the way RS-DOS
; does; hw_init points the NMI vector at a bare RTI.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "drvif.inc"
                include "geosvars.inc"
                include "dvsyms.inc"

DK_TRACKS       equ     35              ; tracks on a standard CoCo disk
DK_SPT          equ     18              ; sectors a track, numbered 1-18
DK_TRIES        equ     5               ; attempts at a sector before giving up
DK_SPINUP       equ     56000           ; ~0.5 s at 8 cycles a turn
DK_WOUTER       equ     4               ; dk_wait timeout, ~3.8 s in all

                org     DRV_AREA
                DRV_HEAD
                fcb     0               ; DV_LIVE (the Kernal's dk_live)
                fcb     DVF_RBACK       ; DV_FLAGS
                fcn     "Floppy"        ; DV_NAME

;----------------------------------------------------------------------
; dk_init: called from k_start. The variables below are assembled as zero
; and a cold start never changes them, but a warm start after reset runs
; through here with the controller in an unknown state.
;----------------------------------------------------------------------
dk_init
        ifdef   DRAGON                  ; (0.669) the Dragon's keyboard: its
                leax    kb_dscan,pcr    ;   rows turned into the CoCo's (the
                stx     kbDrvV          ;   Kernal's kb_init ran before this)
        endc
                clr     dk_reg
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

        ifdef   DRAGON
dk_selbits      fcb     0,1,2,3         ; (the Dragon's latch: a number)
        else
dk_selbits      fcb     %00000001,%00000010,%00000100,DK_DRIVE3
        endc

;----------------------------------------------------------------------
; dk_on: select curDrive, motor on, and wait for it to come up to speed
; if it was not already running. Nothing happens when it was.
; dk_off: motor off. Where the head sits is then unknown.
;----------------------------------------------------------------------
dk_on           bsr     dk_sel
                ora     #DK_MOTOR|DK_DENSITY
                tst     dk_side         ; side 1 of a double-sided drive:
                beq     dkon_s0         ;   bit 6 (drive 3's line)
                ora     #DK_DRIVE3
dkon_s0         pshs    a
                eora    dk_reg          ; only the side differs (or nothing):
                anda    #~DK_DRIVE3     ;   the same drive, already spinning
                puls    a
                beq     dkon_same
                sta     dk_reg
                sta     DSKREG
                clr     dk_homed        ; a drive that just started: home it,
                lda     #1              ;   and see that a disk turns in it
                sta     dk_chk          ;   before the first transfer
                bra     dk_spin
dkon_same       cmpa    dk_reg
                beq     dkon_x
                tst     dk_reg          ; (nothing was on: drive 3 vs off)
                beq     dkon_x
                sta     dk_reg
                sta     DSKREG
dkon_x          rts

; dk_lim: B = how many tracks curDrive has (its driveType; 0: none)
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

dk_off          clr     dk_reg
                clr     DSKREG
                clr     dk_homed
                rts

dk_spin         pshs    y,a
                lda     mmuKind         ; (a CoCo 3 runs at double speed:
                lsra                    ;   twice round, 2 -> 1)
dksp_o          ldy     #DK_SPINUP
dksp_l          leay    -1,y
                bne     dksp_l
                deca
                bpl     dksp_o
                puls    y,a,pc

;----------------------------------------------------------------------
; dk_wait: wait for Busy to drop; A = the status. The chip always
; finishes - a sector that is not there takes five revolutions - but a
; dead controller would hang the machine, so the wait is bounded and ends
; in a forced interrupt and a Not Ready status.
;----------------------------------------------------------------------
        ifdef   DRAGON
                include "dgkbd.inc"
        endc

; dk_settle: (0.717) the status is good only a while after a command is
; written: up to 32 us on a WD1773 (the FD-502's) and on the CoCo SDC's
; emulated controller, whose busy bit may not be up yet. 12 rounds: 60
; cycles, 34 us on a CoCo 3 at double speed, 67 us on a CoCo 2
dk_settle       pshs    a
                lda     #12
dks_d           deca
                bne     dks_d
                puls    a,pc

dk_wait         bsr     dk_settle       ; (0.717: a Type I command just given)
                pshs    x,b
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
                bsr     dk_wait
                bita    #FDS_NOTRDY
                bne     dkhm_nr
                bita    #FDS_TRK0       ; the head really is on track 0
                beq     dkhm_se
                bsr     dk_trkx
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


;----------------------------------------------------------------------
; dk_seek: A = the track wanted. The chip steps from its own track
; register towards the data register, so the register has to be loaded
; from what we believe first; it is also what a Read or Write compares
; against the ID field on the disk, so it is set here either way.
;----------------------------------------------------------------------
dk_seek         lbsr    dk_lim
                pshs    b
                cmpa    ,s+
                blo     dksk_ok
                ldx     #INV_TRACK
                orcc    #CC_C
                rts
dksk_ok         pshs    a               ; (the disk's track, for the ID)
                tst     dk_dstep        ; a 40-track disk in an 80-track
                beq     dksk_1          ;   drive: every other track, as a
                lsla                    ;   PC does (dk_trk is the head's
dksk_1          pshs    a               ;   own position)
                tst     dk_homed
                bne     dksk_have
                bsr     dk_home
                bcs     dksk_err
dksk_have       bsr     dk_trkx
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
                bsr     dk_trkx
                lda     ,s
                sta     ,x
dksk_done       puls    a
                puls    a               ; the track register: what the ID
                sta     FDC_TRK         ;   field on the disk says
                bra     dkst_ok
dksk_nr         leas    2,s             ; (0.654: dk_home's exits, for room)
                bra     dkhm_nr
dksk_se         leas    2,s             ; (the head is somewhere unknown now:
                bra     dkhm_se         ;   dk_homed cleared there)
dksk_err        leas    2,s             ; (dk_home said why, carry set)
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

        ifdef   DRAGON
;----------------------------------------------------------------------
; (0.669) The Dragon: DragonDOS's way. DRQ reaches the CPU only as the
; cartridge line (PIA1 CB1), so each byte is waited for by SYNC with that
; line enabled and every other interrupt source in the PIAs switched off
; (SYNC wakes on any line, masked or not); the flag is cleared by reading
; PIA1 port B. The command's end is INTRQ, sent to NMI by the latch: the
; NMI handler (dx_nmi) unwinds to the saved stack. 23 cycles a byte of the
; 28 at double density. Interrupts are masked from the command on (the
; frame's flag waits in the PIA: no tick lost, at most one late).
;----------------------------------------------------------------------
dk_xfer         lda     <r1H
                sta     FDC_SEC
                ldx     <r4
                ldb     #FDC_READ|FDC_IBM
                tst     dk_wr
                beq     dx_rc
                ldb     #FDC_WRITE|FDC_IBM
dx_rc           tst     dk_side
                beq     dx_go
                orb     #FDC_SIDE1
; dx_go: B = the command, X = the bytes; A = its status at the end
dx_go           pshs    cc,u            ; (U kept: the CoCo's path keeps it)
                orcc    #CC_I|CC_F
                inc     dk_live
                lda     PIA0_CB         ; the frame interrupt off (PIA0 A's
                sta     dx_p,pcr        ;   and PIA1 A's are never on: hw_init)
                anda    #$FE            ;   and the cartridge line on (rising:
                sta     PIA0_CB         ;   DRQ)
                lda     PIA1_CB
                sta     dx_p+1,pcr
                ora     #$03
                sta     PIA1_CB
                lda     PIA1_DB         ; (a flag left over: cleared)
                ldu     SV_NMI+1        ; the NMI: ours for the command (its
                stu     dx_v,pcr        ;   JMP is hw_init's)
                leau    dx_nmi,pcr
                stu     SV_NMI+1
                sts     dx_sp,pcr
                lda     FDC_CMD         ; (INTRQ cleared before NMI is let in)
                lda     dk_reg
                ora     #DK_NMI
                sta     DSKREG
                stb     FDC_CMD
                tst     dk_wr
                bne     dx_wl
dx_rl           sync                    ;    a byte ready
                lda     FDC_DAT         ; 5
                ldb     PIA1_DB         ; 5  (the flag cleared)
                sta     ,x+             ; 6
                bra     dx_rl           ; 3  (+ SYNC: 23 of 28)
dx_wl           sync
                lda     ,x+
                sta     FDC_DAT
                ldb     PIA1_DB
                bra     dx_wl
dx_nmi          lds     dx_sp,pcr       ; the command is over (INTRQ)
                lda     dk_reg          ; NMI off
                sta     DSKREG
                ldu     dx_v,pcr
                stu     SV_NMI+1
                lda     dx_p,pcr
                sta     PIA0_CB
                lda     dx_p+1,pcr
                sta     PIA1_CB
                lda     PIA1_DB
                clr     dk_live
                lbsr    dk_wait         ; the status (INTRQ cleared)
                sta     dk_st
                puls    cc,u
                lda     dk_st
                lbra    dk_status
dx_p            fcb     0,0
dx_v            fdb     0
dx_sp           fdb     0

; WriteTrack (the Dragon's): as the CoCo's below, by dx_go (Y unused: the
; index pulse ends the command)
k_WriteTrack    pshs    x,y,u
                clr     rs_fs
                lbsr    xc_inval
                stb     dk_side
                clr     dk_dstep
                pshs    a
                lbsr    dk_on
                puls    a
                lbsr    dk_seek
                bcs     wt_x
                lbsr    dk_turns
                bcs     wt_x
                lda     #1
                sta     dk_wr
                ldx     ,s
                ldb     #FDC_WRTRACK
                tst     dk_side
                beq     wt_s
                orb     #FDC_SIDE1
wt_s            lbsr    dx_go
wt_x            bcs     wt_e
                puls    x,y,u
                ldx     #0
                andcc   #~CC_C
                rts
wt_e            leas    2,s             ; (X: the error)
                puls    y,u
                orcc    #CC_C
                rts

        else
;----------------------------------------------------------------------
; dk_xfer: issue the command for r1H on the current track and move the
; 256 bytes to or from r4. (0.717; the user, 2026-12-07: CoCo SDC testers
; saw parts of the screen load wrongly) STATUS POLLING, no HALT: each byte
; is taken when the status shows DRQ, as SDC-DOS 1.75 does. A CPU held by
; HALT lets go of its address and R/W lines, which a CoCo 1 or 2 has no
; pull-ups on: a long hold (the SDC's emulated controller can take its
; time between bytes) may write a stray byte anywhere. The controller's
; registers are read by their full address (the direct page stays the
; Kernal's: the frame interrupt, live while the sector is waited for, uses
; it): 26 cycles a byte to read; writes two bytes a round, 25 a byte; of
; the 28 a double-density byte allows. DRQ is answered 25 cycles after it
; rises at the latest. The first try waits for the sector with interrupts
; on (the clock and pointer go on: the user, 2026-11-02) and masks them
; after the first byte; a retry masks them from the command on.
;----------------------------------------------------------------------
FDP_CMD         equ     FDC_CMD&$FF     ; (WriteTrack: the direct page $FF)
FDP_DAT         equ     FDC_DAT&$FF
dk_xfer         lda     <r1H
                sta     FDC_SEC
                ldx     <r4
                pshs    cc
                inc     dk_live
                lda     dk_try          ; a retry: masked from the command on
                cmpa    #DK_TRIES
                beq     dkx_1
                orcc    #CC_I|CC_F
dkx_1           tst     dk_wr
                bne     dkx_write
                ldb     #255            ; the bytes after the first (B counts)
                lda     #FDC_READ
                sta     FDC_CMD
                lbsr    dk_settle
dkx_rf          lda     FDC_CMD         ; 5  the first byte
                bita    #FDS_DRQ        ; 2
                bne     dkx_r1          ; 3
                lsra                    ; 2  busy: wait; neither: over
                bcs     dkx_rf          ; 3
                bra     dkx_end
dkx_r1          lda     FDC_DAT         ; 5
                orcc    #CC_I|CC_F      ; 3  (the second byte read 24 cycles
                sta     ,x+             ; 6    after the first: it must be,
dkx_rl          lda     FDC_CMD         ; 5    before the third, due 56 after
                                        ;      the first's DRQ)
                bita    #FDS_DRQ        ; 2
                beq     dkx_rn          ; 3
                lda     FDC_DAT         ; 5
                sta     ,x+             ; 6
                decb                    ; 2
                bne     dkx_rl          ; 3  26
                bra     dkx_end
dkx_rn          lsra                    ; busy: wait for DRQ; else over
                bcs     dkx_rl
                bra     dkx_end
dkx_write       lda     #FDC_WRITE
                sta     FDC_CMD
                ldy     #256            ; (counted in pairs)
                ldb     ,x+             ; (the byte ready in B)
                lbsr    dk_settle
dkx_wf          lda     FDC_CMD         ; the first byte (none: a protected
                bita    #FDS_DRQ        ;   disk, over at once)
                bne     dkx_w1
                lsra
                bcs     dkx_wf
                bra     dkx_end
dkx_w1          stb     FDC_DAT
                orcc    #CC_I|CC_F
                ldb     ,x+
                bra     dkx_w2          ; (the first of its pair)
dkx_wl          lda     FDC_CMD         ; 5
                bita    #FDS_DRQ        ; 2
                beq     dkx_wn1         ; 3
                stb     FDC_DAT         ; 5
                ldb     ,x+             ; 6
dkx_w2          lda     FDC_CMD         ; 5
                bita    #FDS_DRQ        ; 2
                beq     dkx_wn2         ; 3
                stb     FDC_DAT         ; 5
                ldb     ,x+             ; 6
                leay    -2,y            ; 5
                bne     dkx_wl          ; 3  50 a pair
                bra     dkx_end
dkx_wn1         lsra
                bcs     dkx_wl
                bra     dkx_end
dkx_wn2         lsra
                bcs     dkx_w2
dkx_end         clr     dk_live
                lda     FDC_CMD         ; (0.654; the user, 2026-11-17: VCC's
                bita    #FDS_DRQ        ;   FD-502 never booted) a byte still
                beq     dkx_n           ;   asked for after the 256th: VCC's
                ldx     #FDC_DAT        ;   model ends a sector only on one
                tst     dk_wr           ;   more read or write (Disk BASIC's
                beq     dkx_r           ;   loop makes one), else Lost Data.
                sta     ,x              ;   A WD1793 asks for none. (cmpx #:
                fcb     $8C             ;   skips the read after a write)
dkx_r           lda     ,x
dkx_n           lbsr    dk_wait
                sta     dk_st
                puls    cc              ; interrupts back on
                lda     dk_st
                lbra    dk_status

;----------------------------------------------------------------------
; WriteTrack (TIGER, the user, 2026-11-01: for Format): A = the drive's own
; track (cylinder; no double stepping), B = the side, X = the raw track
; (WD1793 Write Track bytes: $F5 writes an A1 sync, $F7 the 2-byte CRC),
; Y = its length, more than a track holds: the controller starts at the
; index pulse and stops at the next; what is left is fed to nothing.
; Carry set, X = the error (WR_PR_ON for a protected disk). (0.717) Polled
; as dk_xfer, no HALT.
;----------------------------------------------------------------------
k_WriteTrack    pshs    x,y,u
                clr     rs_fs           ; (Format: whatever was there goes)
                lbsr    xc_inval
                stb     dk_side
                clr     dk_dstep
                pshs    a
                lbsr    dk_on
                puls    a
                lbsr    dk_seek
                bcs     wt_x
                lbsr    dk_turns
                bcs     wt_x
                lda     #1
                sta     dk_wr
                ldx     ,s
                ldy     2,s
                pshs    cc,dp
                orcc    #CC_I|CC_F
                lda     #$FF
                tfr     a,dp
                lda     #FDC_WRTRACK
                sta     <FDP_CMD
                ldb     ,x+
                lbsr    dk_settle
wt_l            lda     <FDP_CMD        ; 4  until the index pulse ends it
                bita    #FDS_DRQ        ; 2
                beq     wt_n            ; 3
                stb     <FDP_DAT        ; 4
                ldb     ,x+             ; 6
                leay    -1,y            ; 5
                bne     wt_l            ; 3
                bra     wt_d
wt_n            lsra
                bcs     wt_l
wt_d            puls    cc,dp
                lbsr    dk_wait
                sta     dk_st
                lbsr    dk_status
wt_x            bcs     wt_e
                puls    x,y,u
                ldx     #0
                andcc   #~CC_C
                rts
wt_e            leas    2,s             ; (X: the error)
                puls    y,u
                orcc    #CC_C
                rts

        endc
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
                lbsr    dk_lim          ; within this drive's tracks
                lda     <r1L
                pshs    b
                cmpa    ,s+
                blo     dkrw_go
                ldx     #INV_TRACK
                bra     dkrw_bad
dkrw_nosec      ldx     #DBLK_NOT_THERE
dkrw_bad        orcc    #CC_C
                rts

dkrw_go         tst     dk_wr           ; a write: this drive's cached
                beq     dkrw_g1         ;   sectors may be stale now
                lbsr    xc_wdk  
dkrw_g1         lda     #DK_TRIES
                sta     dk_try
dkrw_try        lbsr    dk_on
                lda     <r1L
                lbsr    dk_seek
                bcs     dkrw_chk
                bsr     dk_turns        ; no disk: no transfer (it would hang)
                bcs     dkrw_chk
                lbsr    dk_xfer
                bcc     dkrw_ok
dkrw_chk        cmpx    #WR_PR_ON
                beq     dkrw_fail
                cmpx    #DEV_NOT_FOUND
                beq     dkrw_fail
                cmpx    #BYTE_DEC_ERR   ; a lost byte (the frame interrupt on
                beq     dkrw_n          ;   the first): the head is right
                clr     dk_homed        ; find track 0 again and retry
dkrw_n
                dec     dk_try
                bne     dkrw_try
dkrw_fail       orcc    #CC_C
                rts
dkrw_ok         ldx     #0
                andcc   #~CC_C
                rts
;----------------------------------------------------------------------
; NewDisk (1-304): make sure the drive is running and put the head over
; r1L (GEOS track 1..35).
;----------------------------------------------------------------------
; dk_index: is there a disk turning in the drive? Its index pulses show in
; the Type I status (bit 1); an empty drive gives none, and a sector read
; on it never ends: the WD1793 gives up only after 5 index pulses, and the
; CPU is HALTed meanwhile, so the machine froze (the user, 2026-11-02, Swap
; Files with drive B empty). Up to about 0.7 s (3 turns) for the bit to
; change. Carry set, X = DEV_NOT_FOUND: no disk.
; dk_turns: dk_index once after the drive starts (dk_on sets dk_chk), so a
; spinning drive costs nothing; while there is no disk, every try checks.
dk_turns        tst     dk_chk
                beq     dkt_x
                bsr     dk_index
                bcs     dkt_e
                clr     dk_chk
dkt_x           andcc   #~CC_C
dkt_e           rts
dk_chk          fcb     0

dk_index        lda     #FDC_FORCEINT   ; the Type I status
                sta     FDC_CMD
                ldx     #8
dki_d           leax    -1,x            ; (the chip takes a few cycles)
                bne     dki_d
                lda     FDC_CMD
                anda    #FDS_INDEX
                pshs    a
                ldx     #30000          ; 30000 rounds: about 0.7 s at 0.89 MHz
dki_l           lda     FDC_CMD         ; 5
                anda    #FDS_INDEX      ; 2
                cmpa    ,s              ; 4
                bne     dki_y           ; 3
                leax    -1,x            ; (5, 3: ~22 a round in all)
                bne     dki_l
                leas    1,s
                ldx     #DEV_NOT_FOUND
                orcc    #CC_C
                rts
dki_y           leas    1,s
                ldx     #0
                andcc   #~CC_C
                rts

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
; the driver's own state
;----------------------------------------------------------------------
dk_reg          equ     dskReg          ; DSKREG shadow: the latch is write only
                                        ;   (0.616: memmap.inc, shared with the SDC)
dk_homed        fcb     0               ; the current drive's head position is known
dk_trk          fcb     0,0,0,0         ; believed head position, per drive
dk_st           fcb     0               ; status the last command left
dk_try          fcb     0               ; attempts left at this sector

dv_end          equ     *
