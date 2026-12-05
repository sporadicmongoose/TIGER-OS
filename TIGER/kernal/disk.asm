;----------------------------------------------------------------------
; disk.asm - GEOS's block calls (high part), above the disk driver.
;
; The disk driver (0.543; the user, 2026-11-09: drivers out of the Kernal,
; loaded as needed) is no longer part of the Kernal: it sits in the driver
; area right after it (DRV_AREA = kernal_end), put there with the Kernal by
; the boot loader (tools/mkkimg.py adds the disk's own driver to the
; Kernal's image): the floppy controller's (drivers/floppy.asm), DriveWire's
; (drivers/dw.asm: the bit banger or the Becker port), later IDE's. The
; Kernal reaches it through its jump table (include/drvif.inc); everything
; here (LSNs and tracks, the disk cache, GetBlock ...) is the same for all.
;
; Errors come back in X with the carry set, as k_unimpl does; carry clear
; and X = 0 when the call worked. The codes are GEOS's (geosconst.inc).
;----------------------------------------------------------------------
                include "drvif.inc"
; (0.544) a driver per drive: dv_tab holds each drive's driver (its table);
; all are the boot driver until the Drivers module (apps/drivers.asm) loads
; others at start-up (a drive's kind: driveType bits 4-6)
dk_init         ldx     #DRV_AREA       ; start-up, warm start: every drive the
                stx     dv_tab          ;   boot driver's (others are loaded
                stx     dv_tab+2        ;   again: their pages are gone)
                stx     dv_tab+4
                stx     dv_tab+6
                jmp     DRV_AREA+DV_INIT
dk_on           bsr     dv_e            ; (each: the entry inline)
                fcb     DV_ON
dk_off          bsr     dv_e
                fcb     DV_OFF
dk_lim          bsr     dv_e
                fcb     DV_LIM
dk_rw           bsr     dv_e
                fcb     DV_RW
k_NewDisk       bsr     dv_e
                fcb     DV_NEWDISK
k_WriteTrack    bsr     dv_e
                fcb     DV_WTRACK
; the entry (after the BSR): curDrive's driver's, every register as the
; caller left it
dv_e            pshs    d,x
                ldb     [4,s]
                pshs    b
                bsr     dv_base
                ldb     ,s+
                abx
                stx     dv_jmp
                puls    d,x
                leas    2,s
                jmp     [dv_jmp]
; dv_flags: A = curDrive's driver's flags
dv_flags        bsr     dv_base
                lda     DV_FLAGS,x
                rts
; X = curDrive's driver (its table)
dv_base         ldx     #dv_tab
                ldb     curDrive
                andb    #3
                lslb
                ldx     b,x
                rts
; dv_start (start-up, after TIGER Prefs): the Drivers module (apps/
; drivers.asm) run, then let go: it loads the drivers that drives whose kind
; names another (driveType bits 4-6) need, and (Kernal 0.972) on a 6309
; puts its patches over the Kernal's busiest loops (tools/mk6309.py); it
; looks at the kinds itself, so it is run on every start-up
dv_start        ldx     #dl_desc
                stx     mdl_d
                lbsr    md_load
                bcs     dvs_x
                jsr     [dl_desc+MD_VEC]
                ldx     #dl_desc
                lbra    md_free
dvs_x           rts
dl_desc         fcb     $FF,1
                fdb     s_dlmod
                fdb     0
s_dlmod         fcn     "Drivers"
dv_tab          fdb     DRV_AREA,DRV_AREA,DRV_AREA,DRV_AREA
dv_jmp          fdb     0
dk_live         fcb     0               ; a driver waiting for a sector with
                                        ;   interrupts on (the clock's IRQ)

; dk_stx: X -> curDrive's GEOS status byte (for the drivers too)
dk_stx          ldb     curDrive
                andb    #3
                ldx     #driveStatus
                abx
                rts

DK_TRACKS       equ     35              ; tracks on a standard CoCo disk
DK_SPT          equ     18              ; sectors a track, numbered 1-18
DK_TRIES        equ     5               ; attempts at a sector before giving up
DK_VTRIES       equ     5               ; VerWriteBlock rounds (1-314)
DK_SPINUP       equ     56000           ; ~0.5 s at 8 cycles a turn
DK_WOUTER       equ     4               ; dk_wait timeout, ~3.8 s in all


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
                bsr     dk_stx
                lda     #$C0
                sta     ,x
                bra     dk_noerr

k_ExitTurbo     bsr     dk_stx
                lda     ,x
                anda    #$BF            ; still loaded, no longer running
                sta     ,x
                lbsr    dk_off
                bra     dk_noerr

k_PurgeTurbo    bsr     dk_stx
                clr     ,x
                lbsr    dk_off
                bra     dk_noerr

;----------------------------------------------------------------------
; LSN <-> Physical track and sector
; LSN = phys_track * 18 + (phys_sector - 1)
;----------------------------------------------------------------------
lsn_to_phys     std     dv_lsn          ; (0.543: for the drivers that take it)
                pshs    x
                ldx     #0
l2p_lp          cmpd    #DK_SPT
                blo     l2p_done
                subd    #DK_SPT
                leax    1,x
                bra     l2p_lp
l2p_done        incb                    ; B = sector (1..18)
                pshs    b               ; A = track (0..79): X's low byte
                tfr     x,d             ;   (not TFR X,A: a 6309 gives A the
                tfr     b,a             ;   high byte, a 6809 the low: on a
                puls    b,x,pc          ;   6309 every track was 0; 0.6)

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
; lsn_to_dphys: the same on the mounted disk: double sided (rbf_sides 2),
; logical track t is cylinder t/2, side t%2 (OS-9's order)
lsn_to_dphys    bsr     lsn_to_phys
                clr     dk_side
                pshs    a
                lda     rbf_dstep       ; (double stepping: rbf_mount)
                sta     dk_dstep
                puls    a
                pshs    b
                ldb     rbf_sides
                cmpb    #2
                puls    b
                bne     l2d_x
                lsra
                bcc     l2d_x
                inc     dk_side
l2d_x           rts

geos_to_phys    lda     <r1L            ; (GEOS's block numbers are LSNs:
                beq     g2p_bad         ;   track = LSN / 256 + 1, sector =
                deca                    ;   LSN mod 256; laid out as the
                ldb     <r1H            ;   disk OpenDisk last found: sides,
                cmpd    rbf_total       ;   double stepping, 720K)
                bhs     g2p_bad
                bsr     lsn_to_dphys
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
; ReadLSN / WriteLSN (TIGER, the user, 2026-11-01: for the disk
; utilities): the same as calls - D = a logical sector of the disk in
; curDrive, laid out as OpenDisk last found it (sides, double stepping),
; X = a 256-byte buffer. Carry set, X = the error, when it failed. Y and U
; are kept (the transfer loop uses both).
;----------------------------------------------------------------------
; The disk cache (the user, 2026-11-02: the spare RAM at $9200): the
; sectors read most recently by LSN (directories, descriptors, the map),
; per drive (3 since the memory manager took half the room). LSN 0 is
; always read from the disk: when its disk ID differs from the one the
; drive had, that drive's sectors are forgotten (another disk is in it;
; the CoCo cannot tell otherwise). Any write to a drive forgets its
; sectors. It is a plain sector buffer: every LSN read goes through it,
; swap I/O included (the user, 2026-11-02).
;----------------------------------------------------------------------
DC_N            equ     3
dc_init         ldx     #DC_TAG         ; nothing cached, no IDs seen (the
dci_l           clr     ,x+             ;   tags and the IDs only: the
                cmpx    #DC_TAG+12      ;   window registers' state lies
                blo     dci_l           ;   between them, 2026-11-03)
                ldx     #DC_ID
dci_i           clr     ,x+
                cmpx    #DC_CLK+1
                blo     dci_i
                ldx     #DC_TAG
                ldb     #DC_N
dci_t           lda     #$FF
                sta     ,x
                leax    4,x
                decb
                bne     dci_t
                rts

; forget the current drive's sectors
dc_inval        pshs    d,x
                lda     curDrive
                anda    #3
                ldx     #DC_TAG
                ldb     #DC_N
dcv_l           cmpa    ,x
                bne     dcv_n
                clr     1,x             ; (and its drive below)
                pshs    a
                lda     #$FF
                sta     ,x
                puls    a
dcv_n           leax    4,x
                decb
                bne     dcv_l
                puls    d,x,pc

; D = LSN -> U = its tag, Y = its sector, carry clear; carry set: none
dc_find         std     dc_lsn
                lda     curDrive
                anda    #3
                ldu     #DC_TAG
                ldy     #DC_DATA
                ldb     #DC_N
dcf_l           cmpa    ,u
                bne     dcf_n
                pshs    d
                ldd     1,u
                cmpd    dc_lsn
                puls    d
                beq     dcf_y
dcf_n           leau    4,u
                leay    256,y
                decb
                bne     dcf_l
                orcc    #CC_C
                rts
dcf_y           andcc   #~CC_C
                rts

; -> U = a tag to fill (an empty one, else the one used longest ago), Y
; its sector
dc_slot         ldu     #DC_TAG
                ldy     #DC_DATA
                clr     dc_best
                ldb     #DC_N
dcs_l           lda     ,u
                cmpa    #$FF
                beq     dcs_x
                lda     DC_CLK          ; age = now - when
                suba    3,u
                cmpa    dc_best
                blo     dcs_n
                sta     dc_best
                stu     dc_bu
                sty     dc_by
dcs_n           leau    4,u
                leay    256,y
                decb
                bne     dcs_l
                ldu     dc_bu
                ldy     dc_by
dcs_x           rts

; copy 256 bytes from Y to X
dc_copy         ldb     #128
dcc_l           ldu     ,y++
                stu     ,x++
                decb
                bne     dcc_l
                rts

k_ReadLSN
rbf_read_lsn    pshs    y,u
                bsr     rrl_c
                puls    y,u,pc
rrl_c           cmpd    #0
                beq     rrl_0
                tst     xc_on           ; (0.683) the extended-RAM cache runs:
                lbne    xc_rrl          ;   this one's room holds its code
                pshs    d,x
                lbsr    dc_find
                bcs     rrc_miss
                ldx     2,s             ; cached: a copy, no disk
                pshs    u
                bsr     dc_copy
                puls    u
                inc     DC_CLK
                lda     DC_CLK
                sta     3,u
                puls    d,x
                ldx     #0
                andcc   #~CC_C
                rts
rrc_miss        ldd     ,s
                ldx     2,s
                lbsr    xc_rrl
                bcs     rrc_err
                bsr     dc_slot         ; kept for next time
                ldd     ,s
                std     1,u
                lda     curDrive
                anda    #3
                sta     ,u
                inc     DC_CLK
                lda     DC_CLK
                sta     3,u
                tfr     y,x             ; buffer -> the cache
                ldy     2,s
                bsr     dc_copy
                puls    d,x
                ldx     #0
                andcc   #~CC_C
                rts
rrc_err         leas    4,s
                rts
rrl_0           pshs    x               ; LSN 0: from the disk, and its ID
                bsr     rrl_1           ;   tells whether the drive's disk
                puls    y               ;   is the one cached
                bcs     rr0_x
                lda     curDrive
                anda    #3
                lsla
                ldx     #DC_ID
                leax    a,x
                ldd     RBF_DD_DSK,y
                cmpd    ,x
                beq     rr0_ok
                std     ,x
                lbsr    xc_inval
rr0_ok          ldx     #0
                andcc   #~CC_C
rr0_x           rts
dc_lsn          fdb     0
dc_best         fcb     0
dc_bu           fdb     0
dc_by           fdb     0

rrl_1           pshs    d
                ldd     <r1
                pshs    d
                ldd     <r4
                pshs    d
                stx     <r4
                ldd     4,s             ; LSN
                lbsr    lsn_to_dphys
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

k_WriteLSN
rbf_write_lsn   clr     gde_ok          ; (0.573: a folder may change)
                pshs    y,u
                lbsr    xc_rwl
                puls    y,u,pc
rwl_1           pshs    d
                ldd     dk_wgen         ; one more write (DiskStamp)
                addd    #1
                std     dk_wgen
                ldd     <r1
                pshs    d
                ldd     <r4
                pshs    d
                stx     <r4
                ldd     4,s             ; LSN
                lbsr    lsn_to_dphys
                sta     <r1L
                stb     <r1H
                lda     #1
                sta     dk_wr
                lbsr    dk_rw
                bcs     rwl_err
                bsr     dk_ver_write
rwl_err         puls    d
                std     <r4
                puls    d
                std     <r1
                leas    2,s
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
                bsr     dk_ver_write
                puls    d
                std     <r1
                rts
kvwb_err        puls    d
                std     <r1
                orcc    #CC_C
                rts

dk_ver_write    lbsr    dv_flags        ; (0.543) a driver whose transfers
                bita    #DVF_RBACK      ;   are checked (DriveWire's sum):
                bne     dkv_go          ;   nothing to read back
                ldx     #0
                andcc   #~CC_C
                rts
dkv_go          pshs    u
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
                bsr     dk_ver_write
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
dk_wr           fcb     0               ; nonzero: this command writes
dv_lsn          fdb     0               ; (0.543) the sector's LSN, for drivers
                                        ;   that take it (DriveWire, IDE)
dk_vtry         fcb     0               ; VerWriteBlock rounds left
dk_side         fcb     0               ; the side of the next sector (0, 1)
dk_dstep        fcb     0               ; nonzero: step twice a track


;----------------------------------------------------------------------
; DiskStamp (TIGER): D = how many sectors have been written since start-up
; (any drive). Unchanged since you last read a disk: nothing on it changed,
; so what you know of it holds (the deskTop keeps its file list when it is
; started again: the user, 2026-11-01).
;----------------------------------------------------------------------
k_DiskStamp     ldd     dk_wgen
                rts
dk_wgen         fdb     0
