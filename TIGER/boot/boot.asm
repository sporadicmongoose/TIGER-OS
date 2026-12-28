; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; boot.asm - TIGER boot loader (track 34)
;
; Disk BASIC 1.1's DOS command loads this track at $2600 and runs it after
; the "OS" signature (confirmed in Phase 0). It then:
;
;   1. shows "TIGER BOOT" centred on the 32x16 text screen, in homage to
;      OS-9's "OS9 BOOT", with a dot for each track it loads centred
;      underneath
;   2. checks its own track arrived whole (checksum)
;   3. finds the Kernal ON THE RBF FILE SYSTEM, by name, and reads it in:
;      identification sector (LSN 0) for DD.SPT and the root directory's
;      descriptor, that descriptor's first segment for the directory data,
;      a scan of the directory for the name, then that file's descriptor
;      and its segment list. Sectors come in through Disk BASIC's DSKCON
;      and are copied into place at $9800 with the SAM briefly in all-RAM
;      mode (the ROM still runs DSKCON between sectors, so the ROM must
;      stay mapped while reading)
;   4. checks the Kernal's checksum, switches to all-RAM mode for good and
;      jumps to the Kernal's cold-start entry
;
; TIGER disks are RBF volumes (refs/nitros9/rbf.d for the structures,
; tools/mkrbf.py writes them), so this is the loader that proves the
; format works. Track 34 is reserved in the allocation bitmap, which is
; how OS-9 does it, so nothing is ever written over this code.
;
; The file to load is f_name below; tools/mkdsk.py must add the Kernal to
; the root directory under the same name. The rest of the boot descriptor
; at offset 4 is filled in by mkdsk.py.

                pragma  6809
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"

; Disk BASIC disk I/O (DSKCON) and its parameter block in the direct page
DSKCON          equ     $C004           ; holds the address of DSKCON
DCOPC           equ     $EA             ; operation: 2 = read sector
DCDRV           equ     $EB             ; drive
DCTRK           equ     $EC             ; track
DSEC            equ     $ED             ; sector (1-18)
DCBPT           equ     $EE             ; buffer address (16-bit)
DCSTA           equ     $F0             ; status, 0 = OK

SECBUF          equ     $0E00           ; one-sector buffer in low RAM
FDBUF           equ     $0F00           ; the file descriptor's segment list,
                                        ;   copied out before SECBUF is reused
TXT             equ     SCREEN          ; BASIC's 32x16 text screen
TITLE_ROW       equ     7               ; "TIGER BOOT" at columns 11-20
DOTS_ROW        equ     9
MSG_ROW         equ     11
RETRIES         equ     3
        ifdef   DRAGON                  ; (0.669) the Dragon's: DragonDOS's
BEND            equ     BOOT_LOAD+16*256 ;  BOOT reads track 0, sectors 3-18
        else
BEND            equ     BOOT_END
        endc

        ifdef   HDBOOT
                include "drvif.inc"
                include "geosregs.inc"
                include "geosvars.inc"
                include "dvsyms.inc"
                include "thistle.inc"
        endc
                org     BOOT_LOAD
                fcc     "OS"
                bra     start

; Boot descriptor (big-endian), written by mkdsk.py
d_count         fdb     0               ; number of 256-byte sectors
d_load          fdb     0               ; load address
d_entry         fdb     0               ; cold-start entry
d_csum          fdb     0               ; 16-bit sum of all count*256 bytes
                                        ;   (0.718: with the boot driver in place)
d_dload         fdb     0               ; (0.718) the boot driver: where it goes
d_dname         zmb     24              ;   (DRV_AREA) and its file's name in
                                        ;   System/Drivers (or System); none: the
                                        ;   Kernal carries its own (older disks)

        ifdef   HDBOOT
;----------------------------------------------------------------------
; (2026-12-26) A hard drive's own boot track: -DHDBOOT. Whatever starts it
; (Thistle, HDB-DOS's or SDC-DOS's DOS command) only has to load these 18
; sectors at $2600 and jump past the "OS": the drive's own boot driver is at
; the track's end and reads the rest, in all-RAM mode, by LSN, so no ROM's
; disk routines are used and one loader serves every kind of drive. The
; driver stays for the Kernal. The volume may be a partition: d_base is
; where it starts on the device. LSN 0's DD.BT says where the track is.
; tools/mkboothd.py makes the tracks; d_csum is the sum of .KERNAL's bytes.
;----------------------------------------------------------------------
d_base          fcb     0,0,0           ; (offset 38) the volume's first sector
d_blob          fdb     0               ; (offset 41) the driver's bytes; 0: a
                                        ;   table of them, for every kind of
                                        ;   drive (hd_drv)
        endc

; RBF structure offsets (refs/nitros9/rbf.d)
DD_DIR          equ     $08             ; sector 0: root directory's descriptor
DD_FMT          equ     $10             ; sector 0: format, bit 0 double sided
DD_SPT          equ     $11             ; sector 0: sectors a track
FD_SIZ          equ     $09             ; (0.718) descriptor: the file's size (4 bytes)
FD_SEG          equ     $10             ; descriptor: start of the segment list
SEG_SZ          equ     5               ;   3-byte starting LSN + 2-byte count
DIR_SZ          equ     32              ; directory entry: 29-byte name ...
DIR_FD          equ     29              ;   ... then its descriptor's LSN

; Loader variables (kept in the boot track: BASIC's own direct-page and
; low-memory variables must survive while DSKCON is in use)
v_trk           fcb     0
v_sec           fcb     0
v_lsn           fdb     0               ; the sector rdlsn will fetch
v_sptw          fdb     18              ; DD.SPT, until sector 0 says otherwise
v_buf           fdb     0               ; where rdlsn puts it
v_dirn          fdb     0               ; directory sectors left to scan
v_seg           fdb     0               ; walk position in the segment list
v_left          fdb     0               ; sectors left in this segment
v_dest          fdb     0
v_end           fdb     0
v_tries         fcb     0
v_col           fcb     0
v_dcnt          fcb     0               ; sectors since the last dot
v_ds            fcb     0               ; double sided (DD.FMT bit 0)
v_root          fdb     0               ; (0.718) a folder's descriptor, kept
v_name          fdb     0               ; the name lookup wants
v_fend          fdb     0               ; where the file being read ends
        ifdef   HDBOOT
v_sum           fdb     0               ; the sum of the bytes read
        endc

;----------------------------------------------------------------------
start
        ifdef   HDBOOT
                orcc    #CC_I|CC_F
                lds     #BOOT_LOAD-16
                clra
                tfr     a,dp
        endc
                sta     SAM_V0C         ; make sure we are in text mode
                sta     SAM_V1C
                sta     SAM_V2C
                lda     PIA1_DB
                anda    #$07
                sta     PIA1_DB
                ldx     #TXT            ; clear the text screen
                ldd     #$6060
cls             std     ,x++
                cmpx    #TXT+512
                blo     cls
                leax    s_boot,pcr      ; "TIGER BOOT", centred
                ldu     #TXT+TITLE_ROW*32+11
                lbsr    tprint

                ; whole boot track present? (before any variable is written)
                ldx     #BOOT_LOAD
                ldu     #0
bck             ldb     ,x+
                clra
                leau    d,u
                cmpx    #BEND-2
                blo     bck
                cmpu    BEND-2
                beq     load
                leax    s_bootbad,pcr
                lbra    fail

;----------------------------------------------------------------------
; Load the Kernal
;----------------------------------------------------------------------
load
        ifdef   HDBOOT
                lbsr    hd_drv          ; the drive's driver in place, started
                jsr     DRV_AREA+DV_INIT
                jsr     DRV_AREA+DV_ON
        endc
                ldd     d_count,pcr     ; dots = tracks touched = (count-1)/18+1
                subd    #1
                lda     #32             ; first dot column = (32 - dots) / 2
dcount          deca
                subb    #18
                bcc     dcount
                lsra
                sta     v_col,pcr

        ifdef   HYBOOT
;----------------------------------------------------------------------
; (2026-12-27) -DHDBOOT -DHYBOOT: a HyFS volume's (docs/hyfs.md, "Starting
; from a HyFS volume"). No folder is read: this track, the Kernal and the
; starter (drivers/hystart.asm: d_dload its sectors) are one file, in one
; piece from sector HY_LSN.
;----------------------------------------------------------------------
HY_LSN          equ     612
HY_STAGE        equ     $6000
                ldd     #HY_LSN+18
                std     v_lsn,pcr
                ldd     #$FFFF
                std     v_fend,pcr
                ldx     #FDBUF          ; (no segment after)
                stx     v_seg,pcr
                clr     SEG_SZ-2,x
                clr     SEG_SZ-1,x
                ldd     d_load,pcr
                std     v_dest,pcr
                ldd     d_count,pcr
                std     v_left,pcr
                lbsr    sg_sec
                ldd     #HY_STAGE
                std     v_dest,pcr
                ldd     d_dload,pcr
                std     v_left,pcr
                lbsr    sg_sec
                lbra    loaded
        endc
                ldx     #SECBUF         ; LSN 0: the identification sector
                stx     v_buf,pcr
                ldd     #0
                std     v_lsn,pcr
                lbsr    rdlsn
                ldd     SECBUF+DD_SPT   ; how the disk is laid out
                std     v_sptw,pcr
                lda     SECBUF+DD_FMT
                anda    #1
                sta     v_ds,pcr
                ldx     #SECBUF+DD_DIR  ; the root directory's descriptor
                lbsr    lsn3
                ldd     v_lsn,pcr
                std     v_root,pcr
                leay    f_name,pcr      ; the Kernal, by name
                lbsr    lookup
                lbne    nofile
                ldd     d_load,pcr
                std     v_dest,pcr
                lbsr    ldfile
        ifdef   HDBOOT
                lbra    loaded
        endc
                tst     d_dname,pcr     ; (0.718; 2026-12-07: the
                lbeq    loaded         ;   drivers out of the Kernal) the boot
                ldd     v_root,pcr      ;   driver, a file of its own in
                std     v_lsn,pcr       ;   System/Drivers (a launch disk:
                leay    s_sys,pcr       ;   System)
                lbsr    lookup
                bne     nodrv
                ldd     v_lsn,pcr
                std     v_root,pcr
                leay    s_drv,pcr
                lbsr    lookup
                bne     ld_sy
                ldx     #SECBUF         ; a folder? (a launch disk's System has
                stx     v_buf,pcr       ;   the Drivers module, a file, by that
                lbsr    rdlsn           ;   name: then System itself)
                tst     SECBUF          ; (FD.ATT bit 7: a folder)
                bmi     ld_dv
ld_sy           ldd     v_root,pcr
                std     v_lsn,pcr
ld_dv           leay    d_dname,pcr
                lbsr    lookup
                bne     nodrv
                ldd     d_dload,pcr
                std     v_dest,pcr
                lbsr    ldfile
                lbra    loaded
nodrv           leax    s_nodrv,pcr
                lbra    fail
nofile          leax    s_nofile,pcr
                lbra    fail

;----------------------------------------------------------------------
; lookup (0.718): v_lsn = a folder's descriptor, Y = a name. Its first
; segment is scanned (a boot loader need not follow a second). A = 0 and
; v_lsn = the file's descriptor: found; A not 0: not there.
;----------------------------------------------------------------------
lookup          sty     v_name,pcr
                ldx     #SECBUF
                stx     v_buf,pcr
                lbsr    rdlsn
                ldx     #SECBUF+FD_SEG
                lbsr    lsn3
                ldd     SECBUF+FD_SEG+3
                std     v_dirn,pcr
lk_sec          ldd     v_dirn,pcr
                beq     lk_no
                ldx     #SECBUF
                stx     v_buf,pcr
                lbsr    rdlsn
                ldx     #SECBUF
                ldb     #256/DIR_SZ
lk_ent          pshs    b,x
                lbsr    cmpnam
                puls    b,x
                tsta
                beq     lk_yes
                leax    DIR_SZ,x
                decb
                bne     lk_ent
                ldd     v_dirn,pcr
                subd    #1
                std     v_dirn,pcr
                ldd     v_lsn,pcr
                addd    #1
                std     v_lsn,pcr
                bra     lk_sec
lk_yes          leax    DIR_FD,x
                lbsr    lsn3
                clra
                rts
lk_no           lda     #1
                rts

;----------------------------------------------------------------------
; ldfile: v_lsn = a file's descriptor, v_dest = where it goes. Read in
; segment by segment, its own bytes only (FD.SIZ: a driver's last sector
; would run past the driver area), with ROMs out for the copy.
;----------------------------------------------------------------------
ldfile          ldx     #SECBUF
                stx     v_buf,pcr
                lbsr    rdlsn
                ldd     SECBUF+FD_SIZ+2 ; its size (under 64K)
                addd    v_dest,pcr
                std     v_fend,pcr
                ldx     #SECBUF+FD_SEG  ; the segment list, copied out before
                ldy     #FDBUF          ;   SECBUF is used for the data
                ldb     #256-FD_SEG
fd_cp           lda     ,x+
                sta     ,y+
                decb
                bne     fd_cp
                ldx     #FDBUF
                stx     v_seg,pcr
seg             ldx     v_seg,pcr
                ldd     SEG_SZ-2,x      ; the segment's sector count
        ifdef   HDBOOT
                lbeq    lf_x
        else
                beq     lf_x            ; a zero entry ends the list
        endc
                std     v_left,pcr
                lbsr    lsn3            ; X still points at its starting LSN
                ldx     v_seg,pcr
                leax    SEG_SZ,x
                stx     v_seg,pcr
sg_sec          ldd     v_left,pcr
                beq     seg
                ldx     #SECBUF
                stx     v_buf,pcr
                lbsr    rdlsn
                pshs    cc              ; copy into place with ROMs out
                orcc    #CC_I|CC_F
                sta     SAM_TYS
                ldx     #SECBUF
                ldy     v_dest,pcr
copy            cmpy    v_fend,pcr      ; (its own bytes only)
                bhs     copy_x
        ifdef   HDBOOT
                ldb     ,x+
                pshs    b
                clra
                addd    v_sum,pcr
                std     v_sum,pcr
                puls    a
                cmpy    #DRV_AREA       ; the driver in use is not written over
                blo     hd_st
                cmpy    #DRV_END
                bhs     hd_st
                leay    1,y
                bra     hd_nx
hd_st           sta     ,y+
hd_nx
        else
                lda     ,x+
                sta     ,y+
        endc
                cmpx    #SECBUF+256
                blo     copy
copy_x          sty     v_dest,pcr
        ifndef  HDBOOT
                sta     SAM_TYC
        endc
                puls    cc
                ldd     v_lsn,pcr       ; next sector of the segment
                addd    #1
                std     v_lsn,pcr
                ldd     v_left,pcr
                subd    #1
                std     v_left,pcr
                inc     v_dcnt,pcr      ; a dot for each track's worth
                lda     v_dcnt,pcr
                cmpa    #18
                blo     sg_sec
                clr     v_dcnt,pcr
                lbsr    dot
                bra     sg_sec
lf_x            rts

;----------------------------------------------------------------------
; rdlsn: read the sector at v_lsn into v_buf.
; RBF counts sectors from 0 across the disk; DSKCON wants a track and a
; sector within it, so track = LSN / DD.SPT and sector = LSN % DD.SPT + 1.
; Repeated subtraction is plenty: 35 turns at worst on a 35-track disk.
;----------------------------------------------------------------------
rdlsn
        ifdef   HDBOOT
                lda     #RETRIES
                sta     v_tries,pcr
                bra     rl_try
        endc
        ifdef   SDCBOOT                 ; (0.694) the LSN as it is: no tracks
                lda     #RETRIES
                sta     v_tries,pcr
                bra     rl_try
        endc
                ldd     v_lsn,pcr
                clr     v_trk,pcr
rl_d            subd    v_sptw,pcr
                bcs     rl_rem
                inc     v_trk,pcr
                bra     rl_d
rl_rem          addd    v_sptw,pcr      ; put the last subtraction back
                incb                    ; sectors are numbered from 1
                stb     v_sec,pcr
                tst     v_ds,pcr        ; double sided (the 720K disk): logical
                beq     rl_ss           ;   track t is cylinder t/2, side t%2;
                lsr     v_trk,pcr       ;   DSKCON reaches side 0 only, so
                bcc     rl_ss           ;   mkdsk keeps what this reads there
                leax    s_side1,pcr
                lbra    fail
rl_ss
                lda     #RETRIES
                sta     v_tries,pcr
        ifdef   HDBOOT
rl_try          lbsr    hd_rd           ; the drive's own driver
                bcc     rl_ok
        else
        ifdef   SDCBOOT
rl_try          lbsr    sb_rd           ; (0.694) the SDC's own command mode
                beq     rl_ok
        else
        ifdef   DRAGON
rl_try          lbsr    fd_rd           ; (0.669) the WD2797 itself
                beq     rl_ok
        else
rl_try          lda     #2              ; read sector
                sta     >DCOPC
                clr     >DCDRV
                lda     v_trk,pcr
                sta     >DCTRK
                lda     v_sec,pcr
                sta     >DSEC
                ldx     v_buf,pcr
                stx     >DCBPT
                jsr     [DSKCON]
                tst     >DCSTA
                beq     rl_ok
        endc
        endc
        endc
                dec     v_tries,pcr
                bne     rl_try
                leax    s_readerr,pcr
                lbra    fail
rl_ok           rts

;----------------------------------------------------------------------
; lsn3: take the 3-byte LSN at X into v_lsn. A 35-track disk never needs
; the top byte, and a loader that silently read the wrong sector would be
; worse than one that stops.
;----------------------------------------------------------------------
lsn3            lda     ,x
                bne     ls_big
                ldd     1,x
                std     v_lsn,pcr
                rts
ls_big          leax    s_toobig,pcr
                lbra    fail

;----------------------------------------------------------------------
; cmpnam: X -> a directory entry. A = 0 when its name is f_name.
; OS-9 marks the END of a name by setting bit 7 on its last character, so
; the name is not zero-terminated on the disk; an entry whose first byte
; is zero is an empty slot.
;----------------------------------------------------------------------
cmpnam          pshs    x,y
                ldy     v_name,pcr
cn_l            lda     ,x+
                beq     cn_no           ; empty slot
                tfr     a,b
                andb    #$7F
                cmpb    ,y+
                bne     cn_no
                bita    #$80            ; the entry's last character?
                beq     cn_l
                lda     ,y              ; then ours must end here too
                bne     cn_no
                clra
                puls    x,y,pc
cn_no           lda     #1
                puls    x,y,pc

;----------------------------------------------------------------------
; Verify and start the Kernal
;----------------------------------------------------------------------
loaded          lbsr    dot
        ifdef   HDBOOT
                jsr     DRV_AREA+DV_OFF
                ldd     v_sum,pcr       ; every byte of the file as it was
                cmpd    d_csum,pcr
                lbne    hd_bad
                clr     dk_wr           ; what the driver was asked with: as
                ldd     #0              ;   the Kernal had it
                std     dv_alsn
                sta     dv_alsn+2
                lbsr    hd_drv          ; the driver afresh
                ldd     d_base,pcr      ; the volume's start: the Kernal's
                std     dv_part         ;   drive A
                lda     d_base+2,pcr
                sta     dv_part+2
                jmp     [d_entry,pcr]
hd_bad          leax    s_kernbad,pcr
                lbra    fail
; hd_drv: the driver at the track's end into its place. (2026-12-27) d_blob
; 0: several drivers (the hard drive image is one for all kinds of drive):
; entries of 5 bytes, the kind as Thistle numbers it (THB_KIND), the driver's
; offset from hd_blob, its bytes; the last one, kind 0, is taken if Thistle
; did not start this or named no kind here
hd_drv          sta     SAM_TYS
                leax    hd_blob,pcr
                ldu     d_blob,pcr
                bne     hdd_go
                clrb                    ; B: the kind
                ldy     #THB_AT
                ldu     ,y
                cmpu    #$5448          ; "THST"
                bne     hdd_k
                ldu     2,y
                cmpu    #$5354
                bne     hdd_k
                ldb     THB_KIND,y
hdd_k           lda     ,x
                beq     hdd_f
                cmpb    ,x
                beq     hdd_f
                leax    5,x
                bra     hdd_k
hdd_f           ldu     3,x
                ldd     1,x
                leax    hd_blob,pcr
                leax    d,x
hdd_go          ldy     #DRV_AREA
hdd_l           lda     ,x+
                sta     ,y+
                leau    -1,u
                cmpu    #0
                bne     hdd_l
                ldd     #0
                std     mpiCfg          ; (no slots chosen yet)
                sta     curDrive
                sta     driveType
                sta     dk_wr
                rts
; hd_rd: the sector v_lsn of the volume into v_buf; carry set: not read
hd_rd           ldd     d_base+1,pcr
                addd    v_lsn,pcr
                std     dv_alsn+1
                lda     d_base,pcr
                adca    #0
                sta     dv_alsn
                clr     dk_wr
                ldd     v_buf,pcr
                std     <r4
                jmp     DRV_AREA+DV_RW
DRV_END         equ     $FEEE           ; (the driver area's end)
        else
                orcc    #CC_I|CC_F      ; BASIC's interrupt handlers go away now
                sta     SAM_TYS
                clr     DSKREG          ; drive motor off
                ldd     d_load,pcr
                adda    d_count+1,pcr   ; end = load + count * 256
                std     v_end,pcr
                ldx     d_load,pcr
                ldu     #0
kck             cmpx    #BUS_HOLE       ; skip $BFE0-$BFFF: not readable RAM
                bne     kck_b
                ldx     #BUS_HOLE_END
kck_b           ldb     ,x+
                clra
                leau    d,u
                cmpx    v_end,pcr
                blo     kck
                cmpu    d_csum,pcr
                beq     go
                leax    s_kernbad,pcr
                bra     fail
go              jmp     [d_entry,pcr]
        endc

;----------------------------------------------------------------------
; fail: X = message; print it centred below the dots and stop
;----------------------------------------------------------------------
fail            tfr     x,y             ; centre it: column = (32 - length) / 2
                clrb
fl_len          tst     ,y+
                beq     fl_go
                incb
                bra     fl_len
fl_go           negb
                addb    #32
                lsrb
                ldu     #TXT+MSG_ROW*32
                leau    b,u
                lbsr    tprint
hang            bra     hang

; dot: print "." at v_col on the dots row
dot             pshs    d,u
                ldu     #TXT+DOTS_ROW*32
                ldb     v_col,pcr
                leau    b,u
                lda     #'.+$40
                sta     ,u
                inc     v_col,pcr
                puls    d,u,pc

; tprint: X = zero-terminated string, U = text screen address
tprint          lda     ,x+
                beq     tp_done
                cmpa    #$40            ; VDG: $40-$7F dark on green;
                bhs     tp_put          ; space, digits, punctuation +$40
                adda    #$40
tp_put          sta     ,u+
                bra     tprint
tp_done         rts

s_boot          fcn     "TIGER BOOT"
s_bootbad       fcn     "BOOT TRACK DAMAGED"
s_readerr       fcn     "DISK READ ERROR"
s_kernbad       fcn     "KERNAL CHECKSUM BAD"
s_nofile        fcn     "KERNAL NOT ON DISK"
s_nodrv         fcn     "DRIVER NOT ON DISK"
s_sys           fcn     "System"
s_drv           fcn     "Drivers"
s_toobig        fcn     "DISK TOO LARGE"
s_side1         fcn     "KERNAL ON SIDE 1"

; The file the loader looks for, in the root directory. tools/mkdsk.py
; must add the Kernal under this name.
f_name          fcn     ".KERNAL"        ; (hidden: a dot name; 0.718: the
                                        ;   Dragon's too, its driver apart)


        ifdef   SDCBOOT
;----------------------------------------------------------------------
; sb_rd (0.694; 2026-11-22: the hard drive image bootable from
; the CoCo SDC): the sector at v_lsn of the SDC's drive 0 into v_buf, by
; its number (the SDC's command mode, drivers/sdc.asm), so the image can
; be any size and laid out as a hard drive. SDC-DOS's DOS read this track
; as track 34 of drive 0 (an image not a floppy's size: LSN 612 on).
; Z set (A = 0): read cleanly.
;----------------------------------------------------------------------
SB_LATCH        equ     $FF40
SB_ST           equ     $FF48
SB_P1           equ     $FF49
SB_P2           equ     $FF4A
SB_P3           equ     $FF4B
sb_rd           pshs    cc
                orcc    #CC_I|CC_F
                lda     #$43            ; command mode
                sta     SB_LATCH
                bsr     sb_idle
                bcs     sb_bad
                clr     SB_P1           ; the LSN
                ldd     v_lsn,pcr
                sta     SB_P2
                stb     SB_P3
                lda     #$80            ; read a sector, drive 0
                sta     SB_ST
                lda     #10             ; (0.717) 20 us before the status
sbr_d           deca                    ;   is read (the SDC's guide): a
                bne     sbr_d           ;   status too soon read a stale READY
                ldx     #0
sbr_w           lda     SB_ST           ; the sector there (or a failure)
                bmi     sb_bad
                bita    #2
                bne     sbr_go
                leax    -1,x
                bne     sbr_w
                bra     sb_bad
sbr_go          ldx     v_buf,pcr
                ldy     #128            ; two bytes at a time
sbr_l           ldd     SB_P2
                std     ,x++
                leay    -1,y
                bne     sbr_l
                bsr     sb_idle
                bcs     sb_bad
                bita    #$80
                bne     sb_bad
                clr     SB_LATCH        ; command mode off
                puls    cc
                clra
                rts
sb_bad          clr     SB_LATCH
                puls    cc
                lda     #1
                rts
sb_idle         ldx     #0              ; not busy; A = the status
sbi_l           lda     SB_ST
                bita    #1
                beq     sbi_ok
                leax    -1,x
                bne     sbi_l
                orcc    #CC_C
                rts
sbi_ok          andcc   #~CC_C
                rts
        endc

        ifdef   DRAGON
;----------------------------------------------------------------------
; fd_rd (0.669; 2026-11-18): the
; Dragon has no DSKCON, so the loader reads DragonDOS's WD2797 itself:
; drive 0, v_trk, v_sec into v_buf. Each byte waited for by SYNC on the
; cartridge line (DRQ, PIA1 CB1), the command's end by NMI (INTRQ, the
; latch's bit 5), as DragonDOS does. Z set (A = 0): read cleanly.
;----------------------------------------------------------------------
fd_rd           tst     v_on,pcr
                bne     fr_on
                lda     #DK_MOTOR       ; drive 0, its motor
                sta     DSKREG
                ldx     #0              ; spin up (about 0.4 s)
fr_sp           leax    -1,x
                bne     fr_sp
                lda     #FDC_RESTORE+3  ; track 0 (the slowest step: any drive)
                lbsr    fr_cmd
                clr     v_ct,pcr
                inc     v_on,pcr
fr_on           lda     v_trk,pcr
                cmpa    v_ct,pcr
                beq     fr_rd
                sta     FDC_DAT
                lda     v_ct,pcr
                sta     FDC_TRK
                lda     #FDC_SEEK+3
                lbsr    fr_cmd
                lda     v_trk,pcr
                sta     v_ct,pcr
fr_rd           lda     v_trk,pcr
                sta     FDC_TRK
                lda     v_sec,pcr
                sta     FDC_SEC
                ldx     v_buf,pcr
                pshs    cc
                orcc    #CC_I|CC_F
                lda     PIA0_CB         ; the frame interrupt off, the
                sta     v_p,pcr         ;   cartridge line on (rising)
                anda    #$FE
                sta     PIA0_CB
                lda     PIA0_CA
                sta     v_p+1,pcr
                anda    #$FE
                sta     PIA0_CA
                lda     PIA1_CB
                sta     v_p+2,pcr
                ora     #$03
                sta     PIA1_CB
                lda     PIA1_DB
                ldd     SV_NMI          ; the NMI ours meanwhile
                std     v_nv,pcr
                lda     SV_NMI+2
                sta     v_nv+2,pcr
                lda     #OP_JMP
                sta     SV_NMI
                leau    fr_nmi,pcr
                stu     SV_NMI+1
                sts     v_sp,pcr
                lda     FDC_CMD         ; (INTRQ cleared first)
                lda     #DK_MOTOR|DK_NMI
                sta     DSKREG
                lda     #FDC_READ|FDC_IBM
                sta     FDC_CMD
fr_l            sync
                lda     FDC_DAT
                ldb     PIA1_DB
                sta     ,x+
                bra     fr_l
fr_nmi          lds     v_sp,pcr
                lda     #DK_MOTOR
                sta     DSKREG
                ldd     v_nv,pcr
                std     SV_NMI
                lda     v_nv+2,pcr
                sta     SV_NMI+2
                lda     v_p,pcr
                sta     PIA0_CB
                lda     v_p+1,pcr
                sta     PIA0_CA
                lda     v_p+2,pcr
                sta     PIA1_CB
                lda     PIA1_DB
                puls    cc
                bsr     fr_w
                anda    #FDS_NOTRDY|FDS_RNF|FDS_CRC|FDS_LOST
                rts
fr_cmd          sta     FDC_CMD
fr_w            ldb     #20             ; (the status is good a little after)
fr_d            decb
                bne     fr_d
fr_b            lda     FDC_CMD
                bita    #FDS_BUSY
                bne     fr_b
                rts
v_on            fcb     0
v_ct            fcb     0
v_p             fcb     0,0,0
v_nv            fcb     0,0,0
v_sp            fdb     0
        endc

        ifdef   HDBOOT
hd_blob         equ     *               ; (tools/mkboothd.py: the driver here)
        endc
; (mkdsk.py checks that the loader fits the track)
