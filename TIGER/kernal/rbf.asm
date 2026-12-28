; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; rbf.asm - RBF file system & GEOS disk management (high part)
;
; Implements the RBF volume layer and GEOS disk calls:
;   OpenDisk, GetDirHead, PutDirHead, GetPtrCurDkNm, ChkDkGEOS, SetGEOSDisk,
;   CalcBlksFree, FindBAMBit, SetNextFree, FreeBlock, BlkAlloc, NxtBlkAlloc,
;   SetDevice, ChangeDiskDevice.
;
; Underneath: OS-9 RBF volume format (LSN 0 descriptor, LSN 1 bitmap,
; root directory FD, 32-byte directory entries, segment lists).
;
; Above: GEOS calls see (track, sector) where:
;   track = (LSN / 256) + 1         sector = LSN mod 256
;   LSN   = (track - 1) * 256 + sector
;
; Registers: A, B, X, Y may be changed; U is preserved.
; Returns: Carry clear and X = 0 on success; Carry set and X = error.
;----------------------------------------------------------------------

; RBF offsets
RBF_DD_TOT      equ     $00             ; 3 bytes: total sectors
RBF_DD_TKS      equ     $03             ; 1 byte: track size
RBF_DD_MAP      equ     $04             ; 2 bytes: allocation bitmap bytes
RBF_DD_BIT      equ     $06             ; 2 bytes: sectors per bit
RBF_DD_DIR      equ     $08             ; 3 bytes: root dir FD LSN
RBF_DD_FMT      equ     $10             ; 1 byte: format (bit 0 double sided)
RBF_DD_DSK      equ     $0E             ; 2 bytes: the disk's ID
RBF_DD_SPT      equ     $11             ; 2 bytes: sectors per track
RBF_DD_NAM      equ     $1F             ; 32 bytes: volume name (bit 7 on last char)

RBF_FD_ATT      equ     $00             ; attributes (bit 7 = directory)
RBF_FD_OWN      equ     $01             ; owner
RBF_FD_DAT      equ     $03             ; date YY,MM,DD,HH,MM
RBF_FD_LNK      equ     $08             ; link count
RBF_FD_SIZ      equ     $09             ; 4 bytes BE: file size
RBF_FD_SEG      equ     $10             ; segment list: 3B start LSN + 2B count

RBF_DIR_ENT     equ     32              ; directory entry size
RBF_DIR_NM      equ     $00             ; 29 bytes: name (bit 7 on last char)
RBF_DIR_FD      equ     $1D             ; 3 bytes: FD LSN
RBF_DIR_ORG     equ     $1B             ; 2 bytes (TIGER): MoveFile's origin folder (Put Back)

;----------------------------------------------------------------------
; rbf_mount: reads LSN 0 into curDirHead ($8200) and caches volume metadata.
; Called by OpenDisk and whenever volume state is needed.
;----------------------------------------------------------------------
rbf_mount       pshs    u
                lda     #1              ; LSN 0 is on side 0 either way
                sta     rbf_sides
                clr     rbf_dstep       ;   and track 0 either way
                ldd     #0              ; LSN 0 = Identification Sector
                ldx     #curDirHead
                lbsr    rbf_read_lsn
                lbcs    rbf_m_err
                clr     rs_fs           ; an RBF descriptor? (18 sectors a
                ldd     curDirHead+RBF_DD_SPT ;   track, both counts) If not:
                cmpd    #18             ;   RS-DOS (rsdos.asm)
                bne     rbf_m_rs
                lda     curDirHead+RBF_DD_TKS
                cmpa    #18
                bne     rbf_m_rs
                ldd     curDirHead+RBF_DD_TOT+1 ; total sectors (low 16 bits)
                std     rbf_total
                ldd     curDirHead+RBF_DD_MAP   ; bitmap bytes
                std     rbf_map_sz
                ldd     curDirHead+RBF_DD_DIR+1 ; root dir FD LSN (low 16 bits)
                std     rbf_root_fd
                std     rbf_dir         ; the current directory: this drive's
                lbsr    cd_ent          ;   folder if it is the same disk
                ldd     ,x              ;   (DD.DSK), else the root
                cmpd    curDirHead+RBF_DD_DSK
                bne     rbf_m_cd
                ldd     2,x
                beq     rbf_m_cd
                std     rbf_dir
rbf_m_cd
                ldb     curDirHead+RBF_DD_SPT+1 ; sectors per track
                stb     rbf_spt
                lda     curDirHead+RBF_DD_FMT   ; bit 0: double sided
                anda    #1
                beq     rbf_m_ss
                ldb     curDrive        ; a double-sided disk needs a
                andb    #3              ;   double-sided drive (driveType)
                ldx     #driveType
                ldb     b,x
                bitb    #DRV_DS
                beq     rbf_m_inc
                lda     #2
                sta     rbf_sides
rbf_m_ss        clr     rbf_dstep       ; a disk of 42 tracks or fewer in
                lbsr    dk_lim          ;   an 80-track drive: double step
                cmpb    #80             ;   (2026-11-01)
                blo     rbf_m_ok
                ldx     #42*18          ; 42 x 18 a side
                lda     rbf_sides
                cmpa    #2
                bne     rbf_m_1
                ldx     #42*18*2
rbf_m_1         cmpx    rbf_total
                blo     rbf_m_ok
                inc     rbf_dstep
rbf_m_ok        tst     rs_fs           ; (0.678) not a TIGER disk: its sectors
                bne     rbf_m_inc       ;   readable (RS-DOS's geometry), no more
                lda     #1
                sta     rbf_mounted
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
rbf_m_rs        inc     rs_fs           ; not RBF: an RS-DOS disk's geometry,
                                        ;   35 x 18, one side (0.678: the
                                        ;   Kernal reads TIGER disks only, as
                                        ;   OS-9; RS-DOS files are the RS-DOS
                                        ;   Disk accessory's: apps/rsdos.asm)
                ldd     #35*18
                std     rbf_total
                ldb     #18
                stb     rbf_spt
                bra     rbf_m_ss
rbf_m_inc       ldx     #INCOMPATIBLE
                orcc    #CC_C
rbf_m_err       clr     rbf_mounted
                orcc    #CC_C
                puls    u,pc

;----------------------------------------------------------------------
; OpenDisk (1-303): opens current drive, reads volume descriptor, copies
; disk name into current drive buffer (18 bytes, padded with $A0), sets
; isGEOS = $FF.
;----------------------------------------------------------------------
k_OpenDisk      pshs    u
                lda     #1              ; track 1 (physical track 0)
                sta     <r1L
                lbsr    k_NewDisk
                bcs     od_err
                lbsr    rbf_mount
                bcs     od_err
                ; copy volume name from curDirHead+RBF_DD_NAM ($1F) to drive buffer
                ldx     #rbf_tmp_ptr
                lbsr    k_GetPtrCurDkNm ; X receives pointer in rbf_tmp_ptr
                ldy     rbf_tmp_ptr     ; destination
                ldx     #curDirHead+RBF_DD_NAM ; source
                ldb     #16             ; max 16 chars for GEOS disk name
                                        ;   (0.545: for an RBF disk too: B
                                        ;   was what came, and a hard
                                        ;   drive's name padded 200 bytes)
od_nm_lp        lda     ,x+
                beq     od_pad
                bita    #$80            ; last char in OS-9 name?
                bne     od_last
                sta     ,y+
                decb
                bne     od_nm_lp
                bra     od_done
od_last         anda    #$7F
                sta     ,y+
                decb
                beq     od_done
od_pad          lda     #$A0            ; shifted space padding
od_pad_lp       sta     ,y+
                decb
                bne     od_pad_lp
od_done         lda     #0
                sta     ,y+             ; terminate 18-byte buffer
                sta     ,y
                lda     #$FF
                sta     isGEOS
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
od_err          clr     isGEOS
                orcc    #CC_C
                puls    u,pc

;----------------------------------------------------------------------
; GetDirHead / PutDirHead (1-308, 1-309): reads or writes LSN 0 into
; curDirHead ($8200). Returns r1L = 1, r1H = 0, r4 = curDirHead.
;----------------------------------------------------------------------
k_GetDirHead    pshs    u
                ldd     #0              ; LSN 0
                ldx     #curDirHead
                lbsr    rbf_read_lsn
                bcs     gdh_err
                lda     #1              ; GEOS track 1 (LSN 0)
                sta     <r1L
                clr     <r1H            ; sector 0
                ldx     #curDirHead
                stx     <r4
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
gdh_err         puls    u,pc

k_PutDirHead    pshs    u
                ldd     #0              ; LSN 0
                ldx     #curDirHead
                lbsr    rbf_write_lsn
                bcs     pdh_err
                lda     #1
                sta     <r1L
                clr     <r1H
                ldx     #curDirHead
                stx     <r4
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
pdh_err         puls    u,pc

;----------------------------------------------------------------------
; GetPtrCurDkNm (1-315): X = direct-page or memory address where the
; 16-bit pointer to the current drive's disk name should be written.
;----------------------------------------------------------------------
k_GetPtrCurDkNm pshs    d
                lda     curDrive
                anda    #3
                ldb     #18
                mul
                addd    #DrACurDkNm     ; A, B: $841E, $8430 (GEOS's); C, D:
                cmpd    #DrBCurDkNm     ;   $8465, $8477 (0.545: after the
                bls     gpn_x           ;   data names, as GEOS 2 keeps its
                addd    #DrCCurDkNm-DrACurDkNm-36 ; C and D apart)
gpn_x           std     ,x
                ldx     #0
                andcc   #~CC_C
                puls    d,pc

;----------------------------------------------------------------------
; ChkDkGEOS (1-321): Checks if disk is GEOS format.
; On TIGER every RBF volume carries GEOS metadata, so returns A = $FF,
; isGEOS = $FF, Z clear, X = 0.
;----------------------------------------------------------------------
k_ChkDkGEOS     lda     #$FF
                sta     isGEOS
                andcc   #~CC_Z
                ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; SetGEOSDisk (1-320): Stamps volume. Returns success.
;----------------------------------------------------------------------
k_SetGEOSDisk   lda     #$FF
                sta     isGEOS
                ldx     #0
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; The allocation map (LSN 1 on): one bit a sector, bit 7 of the first byte
; = LSN 0, 1 = in use. A 720K disk's map is 2 sectors (360 bytes), so the
; calls below go through rbf_mapb, which keeps one map sector in MAPBUF
; (rbf_msec = which; $FF = none, as each call starts).
;----------------------------------------------------------------------
; rbf_mapb: D = an LSN -> U = its byte in MAPBUF, A = its bit (the sector
; holding it read first unless it is there). Carry set: the read failed.
rbf_mapb        pshs    d,x
                lsra                    ; map sector = LSN / 2048
                lsra
                lsra
                cmpa    rbf_msec
                beq     mb_h
                sta     rbf_msec
                inca
                tfr     a,b
                clra
                ldx     #MAPBUF
                lbsr    rbf_read_lsn
                bcc     mb_h
                lda     #$FF
                sta     rbf_msec
                orcc    #CC_C
                puls    d,x,pc
mb_h            ldd     ,s              ; byte = (LSN / 8) mod 256
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                clra
                addd    #MAPBUF
                tfr     d,u
                ldb     1,s             ; bit = $80 >> (LSN mod 8)
                andb    #7
                leax    cbf_bits,pcr
                lda     b,x
                sta     ,s
                andcc   #~CC_C
                puls    d,x,pc

; rbf_mapw: MAPBUF back to its map sector
rbf_mapw        lda     rbf_msec
                inca
                tfr     a,b
                clra
                ldx     #MAPBUF
                lbra    rbf_write_lsn

;----------------------------------------------------------------------
; CalcBlksFree (1-322): Counts free sectors from the allocation map.
; Returns free sector count in r4, the disk's total in r3.
;----------------------------------------------------------------------
k_CalcBlksFree  pshs    u,y
                lda     #$FF
                sta     rbf_msec
                ldd     #0
                std     <r4             ; free count = 0
                ldy     #0
cbf_lp          cmpy    rbf_total
                bhs     cbf_done
                tfr     y,d
                bsr     rbf_mapb
                bcs     cbf_err
                ldb     #1              ; sectors this round
                cmpa    #$80            ; (0.545) a map byte's first: all 8
                bne     cbf_1           ;   free or all used at once (a 15MB
                ldb     ,u              ;   hard drive, sector by sector,
                beq     cbf_8           ;   took 13 s to open)
                incb
                bne     cbf_m
                leay    8,y
                bra     cbf_lp
cbf_8           ldb     #8
                bra     cbf_1
cbf_m           ldb     #1
cbf_1           leay    b,y
                bita    ,u              ; 0 = free
                bne     cbf_lp
                clra
                addd    <r4
                std     <r4
                bra     cbf_lp
cbf_done        ldd     rbf_total       ; GEOS: r3 = the disk's total blocks
                std     <r3
                ldx     #0
                andcc   #~CC_C
                puls    y,u,pc
cbf_err         puls    y,u,pc

cbf_bits        fcb     $80,$40,$20,$10,$08,$04,$02,$01

;----------------------------------------------------------------------
; FindBAMBit (1-316): Checks if sector r6L (track) / r6H (sector) is in use.
; Translates (r6L, r6H) -> LSN.
; Returns: Z set if in use (allocated), Z clear if free.
;          X = index into bitmap buffer, r8H = bit mask.
;----------------------------------------------------------------------
k_FindBAMBit    pshs    d
                lda     <r6L            ; track 1-based
                beq     fbb_bad
                deca
                ldb     <r6H            ; D = 16-bit LSN
                cmpd    rbf_total
                bhs     fbb_bad
                ; bitmask: 0x80 >> (LSN & 7)
                pshs    b
                andb    #7
                leax    cbf_bits,pcr
                lda     b,x
                sta     <r8H
                puls    b
                ; byte index: LSN >> 3
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; D = byte offset
                tfr     d,x
                lda     curDirHead,x    ; or bitmap buffer
                bita    <r8H            ; 1 = in use (Z clear from BITA? In GEOS Z set = in use!)
                ; GEOS spec: "Z flag set if the sector is in use."
                ; So if bit is 1 (in use), we set Z flag!
                bne     fbb_inuse
                andcc   #~CC_Z          ; sector is free -> Z clear
                puls    d,pc
fbb_inuse       orcc    #CC_Z           ; sector is in use -> Z set
                puls    d,pc
fbb_bad         orcc    #CC_Z
                puls    d,pc

;----------------------------------------------------------------------
; SetNextFree (1-317): Scans RBF bitmap from (r3L, r3H) for next free sector.
; Marks it allocated (sets bit to 1) and updates (r3L, r3H).
;----------------------------------------------------------------------
k_SetNextFree   pshs    u,y
                lda     <r3L            ; starting track
                beq     snf_t1
                deca
                ldb     <r3H            ; D = starting LSN
                bra     snf_start
snf_t1          ldd     #4              ; start after system sectors
snf_start       tfr     d,y
                lda     #$FF
                sta     rbf_msec
snf_lp          cmpy    rbf_total
                bhs     snf_full
                tfr     y,d
                lbsr    rbf_mapb
                bcs     snf_err
                bita    ,u
                beq     snf_found       ; bit is 0 -> FREE!
                leay    1,y
                bra     snf_lp
snf_found       ora     ,u              ; mark allocated: set bit to 1
                sta     ,u
                lbsr    rbf_mapw        ; write the map sector back
                bcs     snf_err
                tfr     y,d             ; D = LSN -> (r3L, r3H)
                inca                    ; track = (LSN / 256) + 1
                sta     <r3L
                stb     <r3H            ; sector = LSN mod 256
                ldx     #0
                andcc   #~CC_C
                puls    y,u,pc
snf_full        ldx     #INSUFF_SPACE
                orcc    #CC_C
                puls    y,u,pc
snf_err         puls    y,u,pc

;----------------------------------------------------------------------
; FreeBlock (1-323): Clears bit in RBF bitmap for sector (r6L, r6H).
;----------------------------------------------------------------------
k_FreeBlock     pshs    u
                lda     <r6L
                beq     fb_bad
                deca
                ldb     <r6H            ; D = LSN
                cmpd    rbf_total
                bhs     fb_bad
                pshs    d
                lda     #$FF
                sta     rbf_msec
                puls    d
                lbsr    rbf_mapb
                bcs     fb_out
                coma                    ; clear its bit (free)
                anda    ,u
                sta     ,u
                lbsr    rbf_mapw
fb_out          puls    u,pc
fb_bad          ldx     #BAD_BAM
                orcc    #CC_C
                puls    u,pc

;----------------------------------------------------------------------
; BlkAlloc / NxtBlkAlloc (1-318, 1-319): Allocates blocks for r2 bytes.
; Fills buffer at r6 with (track, sector) pairs.
; Terminates with track = 0, sector = byte count in last block.
;----------------------------------------------------------------------
k_BlkAlloc      lda     #1
                sta     <r3L
                clr     <r3H
k_NxtBlkAlloc   pshs    u,y
                ldy     <r6             ; destination buffer for track/sector list
                ldd     <r2             ; byte count
                beq     ba_zero
ba_lp           cmpd    #254
                bls     ba_last
                subd    #254
                pshs    d
                lbsr    k_SetNextFree
                bcs     ba_fail
                lda     <r3L
                sta     ,y+
                lda     <r3H
                sta     ,y+
                puls    d
                bra     ba_lp
ba_last         pshs    b               ; last block bytes
                lbsr    k_SetNextFree
                bcs     ba_fail
                lda     <r3L
                sta     ,y+
                lda     <r3H
                sta     ,y+
                clr     ,y+             ; track 0 = end of list
                puls    b
                stb     ,y+             ; bytes in last sector
                ldx     #0
                andcc   #~CC_C
                puls    y,u,pc
ba_zero         clr     ,y+
                clr     ,y+
                ldx     #0
                andcc   #~CC_C
                puls    y,u,pc
ba_fail         puls    d               ; clean stack
                puls    y,u,pc

;----------------------------------------------------------------------
; SetDevice / ChangeDiskDevice (1-301, 1-302): Sets current drive.
;----------------------------------------------------------------------
k_SetDevice     cmpa    #8
                blo     sd_coco
                suba    #8              ; 8..11 -> 0..3
sd_coco         anda    #3
                cmpa    curDrive
                beq     sd_done
                pshs    a
                lbsr    k_ExitTurbo
                puls    a
                sta     curDrive
                adda    #8
                sta     curDevice
sd_done         ldx     #0
                andcc   #~CC_C
                rts

k_ChangeDiskDevice
                pshs    a
                lbsr    k_EnterTurbo
                puls    a
                bra     k_SetDevice

; RBF state variables
rbf_mounted     fcb     0
rbf_spt         fcb     18
rbf_sides       fcb     1               ; the mounted disk's sides (DD.FMT)
rbf_msec        fcb     $FF             ; the map sector in MAPBUF ($FF: none)
rbf_dir         fdb     2               ; the current directory's FD (FindFile ...)
cd_tab          zmb     4*4             ; per drive: disk ID, its folder's FD

;----------------------------------------------------------------------
; Folders (2026-11-01: RBF directories, as Apple II GEOS's
; folders). Each drive has a current directory, kept with its disk's ID
; so another disk in the drive starts at its root. FindFile, FindFTypes,
; Get1stDirEntry and the directory slot calls work in it.
; SetCurDir (TIGER): D = a directory's FD LSN; 0 the root; $FFFF its
; parent (the folder's ".."). GetCurDir (TIGER): D = the current one,
; Y = the root's. Carry set, X = the error (not a directory: STRUCT_MISMAT).
;----------------------------------------------------------------------
cd_ent          ldb     curDrive        ; X -> this drive's cd_tab entry
                andb    #3
                lslb
                lslb
                ldx     #cd_tab
                abx
                rts

k_GetCurDir     lbsr    rbf_mount
                bcs     gcd_x
                ldd     rbf_dir
                ldy     rbf_root_fd
                ldx     #0
gcd_x           rts

k_SetCurDir     pshs    d
                lbsr    rbf_mount
                bcs     scd_e
                ldd     ,s
                bne     scd_1
                ldd     rbf_root_fd     ; 0: the root
                bra     scd_set
scd_1           cmpd    #$FFFF          ; $FFFF: the parent, from ".." (the
                bne     scd_2           ;   second entry of its first sector)
                ldd     rbf_dir
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     scd_e
                ldd     rbf_scratch+RBF_FD_SEG+1
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     scd_e
                ldd     rbf_scratch+RBF_DIR_ENT+RBF_DIR_FD+1
scd_2           std     ,s              ; a directory?
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     scd_e
                lda     rbf_scratch+RBF_FD_ATT
                bpl     scd_nd
                ldd     ,s
scd_set         std     rbf_dir
                std     ,s
                bsr     cd_ent
                ldd     curDirHead+RBF_DD_DSK
                std     ,x
                ldd     ,s
                cmpd    rbf_root_fd
                bne     scd_3
                ldd     #0
scd_3           std     2,x
                puls    d
                ldx     #0
                andcc   #~CC_C
                rts
scd_nd          ldx     #STRUCT_MISMAT
                orcc    #CC_C
scd_e           leas    2,s
                rts
rbf_dstep       fcb     0               ; 40-track disk, 80-track drive
rbf_total       fdb     630
rbf_map_sz      fdb     79
rbf_root_fd     fdb     2
rbf_tmp_ptr     fdb     0

; a sector's buffer. (2026-12-28) Until the first disk call it holds code run
; once, first of all at a cold start (k_cold), never at a reset
rbf_scratch     equ     *
; th_get (2026-12-27; include/thistle.inc), at a cold start, before the tables
; are cleared over it: the block of the boot manager Thistle, if it started
; TIGER, kept in th_blk (its first byte 0: none)
th_get          clr     th_blk
                ldx     #THB_AT
                ldd     ,x
                cmpd    #$5448          ; "TH"
                bne     thg_x
                clra
                ldb     #THB_SIZE
thg_s           adda    ,x+             ; (all of it sums to 0)
                decb
                bne     thg_s
                tsta
                bne     thg_x
                ldx     #THB_AT
                ldy     #th_blk
                ldb     #THB_KEEP
thg_c           lda     ,x+
                sta     ,y+
                decb
                bne     thg_c
thg_x           rts
                zmb     256-(*-rbf_scratch)
