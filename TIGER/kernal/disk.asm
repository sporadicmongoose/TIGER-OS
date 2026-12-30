; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; disk.asm - GEOS's block calls (high part), above the disk driver.
;
; The disk driver (0.543; 2026-11-09: drivers out of the Kernal,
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
dk_init         lbsr    bv_reset        ; (0.726) the plain block layer
                ldx     #DRV_AREA       ; start-up, warm start: every drive the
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
dk_rw           lbsr    dv_sum          ; (0.747) dv_alsn: module.asm
                bsr     dv_e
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
dv_start        ldx     #im_desc        ; (0.726) the I/O Manager first: the
                bsr     ld_res          ;   block layer (drivers/iomgr.asm;
                bcs     dvs_s           ;   it sets bk_vec)
                jsr     ,x
dvs_s                                   ; (0.736: the Scheduler, when first
                                        ;   asked for: sc_load)
                ldx     #dl_desc
                bsr     dvs_r
                ldx     #kp_desc        ; (2026-12-28) and, the drives known and
                                        ;   that one's pages free again, the
                                        ;   place of part 2's pieces (k2.asm)
                bsr     dvs_r
                ldx     #sy_desc        ; (2026-12-30) and the system's own
; X = a descriptor: its module loaded, run and let go
dvs_r           stx     mdl_d
                pshs    x
                lbsr    md_load
                bcs     dvs_x
                ldx     ,s
                jsr     [MD_VEC,x]
                ldx     ,s
                lbsr    md_free
dvs_x           puls    x,pc
; ld_res: X = a manager module's descriptor: loaded, copied to pages of its
; own at the pool's top (as the drivers'), its load pages given back.
; X = its start, moved with it; carry set: not loaded (none, or no room).
ld_res          stx     mdl_d
                pshs    x
                lbsr    md_load
                bcs     ldr_x
                ldd     la_hdr+M_SIZE
                addd    #255
                tfr     a,b
                lbsr    mm_newtop
                bcs     ldr_f
                sta     ld_h            ; (its handle: sc_load keeps it)
                lda     mm_start
                clrb
                tfr     d,u
                pshs    u
                ldx     mdl_base
                ldy     la_hdr+M_SIZE
ldr_c           lda     ,x+
                sta     ,u+
                leay    -1,y
                bne     ldr_c
                ldx     2,s
                ldd     MD_VEC,x
                subd    mdl_base
                addd    ,s++
                pshs    d
                lbsr    md_free
                puls    x
                andcc   #~CC_C
                puls    d,pc
ldr_f           ldx     ,s
                lbsr    md_free
                orcc    #CC_C
ldr_x           puls    x,pc
dl_desc         fcb     $FF,1
                fdb     s_dlmod
                fdb     0
s_dlmod         fcn     "Drivers"
kp_desc         fcb     $FF,1
                fdb     s_kpmod
                fdb     0
s_kpmod         fcn     "Kernal Part 2"
sy_desc         fcb     $FF,1
                fdb     s_symod
                fdb     0
s_symod         fcn     "System Pieces"
im_desc         fcb     $FF,1
                fdb     s_immod
                fdb     0
s_immod         fcn     "I/O Manager"
rb_desc         fcb     $FF,1           ; (2026-12-20: the Drivers module's
                                        ;   dr_hyfs loads it, ld_res, when a
                                        ;   drive holds a HyFS volume)
                fdb     s_rbmod
                fdb     0
s_rbmod         fcn     "HyFS"
sc_desc         fcb     $FF,1
                fdb     s_scmod
                fdb     0
s_scmod         fcn     "Scheduler"
s_sc3mod        fcn     "Scheduler 3"
; (0.733) the scheduler's two vectors: Sched's functions (none: carry set,
; X = $FF) and the main loop's pass over the tasks (none: returns); set by
; the Scheduler module (drivers/sched.asm)
sc_vec          fdb     sc_load
sc_lpv          fdb     sc_rts
k_Sched         jmp     [sc_vec]
; (0.736) the Scheduler is loaded only when a task is first started (Spawn):
; until then it takes no memory (2 pages, which a 64K Color Computer 2's
; window library needs). Its start sets both vectors; the call goes on.
sc_load         tsta                    ; (any other function: none yet)
                bne     k_unimpl
                pshs    d,x,y,u
                ldx     #s_scmod        ; (2026-12-22) a Color Computer 3: its
                lda     mmuKind         ;   own, on the GIME timer
                cmpa    #2              ;   (drivers/sched3.asm)
                bne     scl_n
                ldx     #s_sc3mod
scl_n           stx     sc_desc+2
                ldx     #sc_desc
                lbsr    ld_res
                bcs     scl_no
                lda     ld_h            ; (2026-12-27: sc_off gives it back)
                sta     sc_h
                jsr     ,x
                puls    d,x,y,u
                jmp     [sc_vec]
scl_no          puls    d,x,y,u
                bra     k_unimpl
; sc_off (2026-12-27, EnterDeskTop): the program's tasks end with it, whose
; code is about to be given back, and so does the Scheduler: on a Color
; Computer 3 its 11 pages left the deskTop no room. The next Spawn loads it.
sc_off          lda     sc_h
                cmpa    #$FF
                beq     sc_rts
                lda     #7              ; (End: both Schedulers' own)
                jsr     [sc_vec]
                lda     sc_h
                lbsr    mm_dispose
                lda     #$FF
                sta     sc_h
                ldx     #sc_load
                stx     sc_vec
                ldx     #sc_rts
                stx     sc_lpv
                rts
sc_h            fcb     $FF             ; the Scheduler's pages (none)
ld_h            fcb     0
; (moved from the low part, 0.733) calls not written yet: carry set, X = $FF
k_unimpl        ldx     #$00FF
                orcc    #CC_C
sc_rts          rts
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
                ldx     #-1
                cmpd    #160*DK_SPT     ; (2026-12-27: past any floppy, a hard
                bhs     l2p_done        ;   drive's: it takes dv_lsn, and this took
l2p_lp          leax    1,x             ;   60 ms a sector, 3,300 turns, at 15MB)
                subd    #DK_SPT
                bhs     l2p_lp
l2p_done        addb    #DK_SPT+1       ; B = sector (1..18)
                pshs    b               ; A = track (0..79): X's low byte
                tfr     x,d             ;   (not TFR X,A: a 6309 gives A the
                tfr     b,a             ;   high byte, a 6809 the low: on a
                puls    b,x,pc          ;   6309 every track was 0; 0.6)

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
; ReadLSN / WriteLSN (TIGER, 2026-11-01: for the disk
; utilities): the same as calls - D = a logical sector of the disk in
; curDrive, laid out as OpenDisk last found it (sides, double stepping),
; X = a 256-byte buffer. Carry set, X = the error, when it failed. Y and U
; are kept (the transfer loop uses both).
; (0.726) the disk cache, the cached ReadLSN and WriteLSN, the writes'
; checks and the GEOS write calls are the I/O Manager's (drivers/
; iomgr.asm), a module loaded at start-up (dv_start) into pages of its own
; at the pool's top; the Kernal reaches them through bk_vec (below). Until
; it is loaded (start-up's first reads) ReadLSN and WriteLSN go straight to
; the driver, uncached.

rrl_1           pshs    d
                ldd     <r1
                pshs    d
                ldd     <r4
                pshs    d
                stx     <r4
                ldd     4,s             ; LSN
                bsr     lsn_to_dphys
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
                bsr     lsn_to_dphys
                sta     <r1L
                stb     <r1H
                lda     #1
                sta     dk_wr
                lbsr    dk_rw
                bcs     rwl_err
                jsr     [bv_ver]        ; (0.726) the I/O Manager's check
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
                bsr     geos_to_phys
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

;----------------------------------------------------------------------
; GetBlock / PutBlock (1-310, 1-311): the same with the drive set up
; first, which is how most GEOS code reads and writes a sector. PutBlock
; writes and then verifies, as the reference describes.
;----------------------------------------------------------------------
k_GetBlock      lbsr    k_EnterTurbo
                bcs     dkgb_x
                bra     k_ReadBlock
dkgb_x          rts

;----------------------------------------------------------------------
; Driver state. The GEOS-visible curDrive and driveStatus live in the
; cleared table area (kvars.inc); these are the driver's own.
;----------------------------------------------------------------------
dk_wr           fcb     0               ; nonzero: this command writes
dv_lsn          fdb     0               ; (0.543) the sector's LSN, for drivers

                                        ;   that take it (DriveWire, IDE)
dk_side         fcb     0               ; the side of the next sector (0, 1)
dk_dstep        fcb     0               ; nonzero: step twice a track


;----------------------------------------------------------------------
; (0.726) bk_vec: the block layer's routines, the I/O Manager's once it is
; loaded (drivers/iomgr.asm sets them); until then, and on a disk without
; it, the plain ones here. dk_init puts the plain ones back at every start.
; The Kernal's own names stay (the drivers and the jump tables call them).
;----------------------------------------------------------------------
bk_vec
bv_rd           fdb     rd_raw          ; ReadLSN
bv_wr           fdb     wr_raw          ; WriteLSN
bv_ver          fdb     dk_noerr        ; a written sector checked (rwl_1)
bv_dcin         fdb     bv_rts          ; dc_inval: the small cache forgets
bv_xcin         fdb     bv_rts          ; xc_inval: both caches forget
bv_wdk          fdb     bv_rts          ; xc_wdk: a driver wrote a sector
bv_dci          fdb     bv_rts          ; dc_init: the small cache emptied
bv_wb           fdb     bv_no           ; WriteBlock
bv_vwb          fdb     bv_no           ; VerWriteBlock
bv_pb           fdb     bv_no           ; PutBlock
bv_fs           fdb     0               ; (2026-12-20) the HyFS module's table
                                        ;   (drivers/hyfsview.asm): the I/O
                                        ;   Manager's ReadLSN and WriteLSN go
                                        ;   there first; 0 none
BV_N            equ     *-bk_vec
bv_dflt         fdb     rd_raw,wr_raw,dk_noerr,bv_rts,bv_rts,bv_rts,bv_rts,bv_no,bv_no,bv_no,0
bv_reset        ldx     #bv_dflt
                ldu     #bk_vec
                ldb     #BV_N
bvr_l           lda     ,x+
                sta     ,u+
                decb
                bne     bvr_l
bv_rts          rts
k_ReadLSN
rbf_read_lsn    jmp     [bv_rd]
k_WriteLSN
rbf_write_lsn   jmp     [bv_wr]
dc_inval        jmp     [bv_dcin]
xc_inval        jmp     [bv_xcin]
xc_wdk          jmp     [bv_wdk]
dc_init         jmp     [bv_dci]
k_WriteBlock    jmp     [bv_wb]
k_VerWriteBlock jmp     [bv_vwb]
k_PutBlock      jmp     [bv_pb]
bv_no           ldx     #DEV_NOT_FOUND  ; (no I/O Manager: no GEOS writes)
                orcc    #CC_C
                rts
rd_raw          pshs    y,u             ; plain: straight to the driver
                lbsr    rrl_1
                puls    y,u,pc
wr_raw          clr     gde_ok          ; (0.573: a folder may change)
                pshs    y,u
                lbsr    rwl_1
                puls    y,u,pc

;----------------------------------------------------------------------
; DiskStamp (TIGER): D = how many sectors have been written since start-up
; (any drive). Unchanged since you last read a disk: nothing on it changed,
; so what you know of it holds (the deskTop keeps its file list when it is
; started again: 2026-11-01).
;----------------------------------------------------------------------
k_DiskStamp     ldd     dk_wgen
                rts
dk_wgen         fdb     0
