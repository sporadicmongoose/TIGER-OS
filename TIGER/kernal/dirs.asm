; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; dirs.asm - part 2 of the Kernal, piece 1 (kernal/k2.asm; 2026-12-28, out of
; files.asm and rbf.asm): walking a folder, a disk's allocation map,
; and reading record files.
; Its variables are in k2.asm: a piece keeps none of its own.
;----------------------------------------------------------------------
k2_t1           lbra    p_Get1stDirEntry
                lbra    p_GetNxtDirEntry
                lbra    p_DirSeek
                lbra    p_GetDirHead
                lbra    p_PutDirHead
                lbra    p_CalcBlksFree
                lbra    p_FindBAMBit
                lbra    p_SetNextFree
                lbra    p_FreeBlock
                lbra    p_BlkAlloc
                lbra    p_NxtBlkAlloc
                lbra    p_OpenRecordFile
                lbra    p_CloseRecordFile
                lbra    p_UpdateRecordFile
                lbra    p_PointRecord
                lbra    p_NextRecord
                lbra    p_PreviousRecord
                lbra    p_ReadRecord
                lbra    p_mapb
                lbra    p_mapw

;----------------------------------------------------------------------
; Get1stDirEntry / GetNxtDirEntry (TIGER table; GEOS 2.0's disk-driver
; calls of those names): walk the current directory: GEOS files, folders
; and plain OS-9 files (type NOT_GEOS; see gnd_pl).
; Out: r5 = dirEntryBuf holding the file's 30-byte GEOS entry (header
; pointer and track/sector filled in, as FindFile's), Y = 0; Y = $FF at the
; end of the directory. Carry set on a disk error (X = its code).
; Get1stDirEntry reads the directory sectors once and keeps where each
; entry's descriptor is (up to GDE_MAX), so GetNxtDirEntry does not go back
; to the directory: the deskTop gets every name and header icon in one
; pass, the head moving outward only (2026-11-01: header icons).
;----------------------------------------------------------------------
GDE_MAX         equ     64
; (0.569) Past GDE_MAX the table is filled again from where the scan
; stopped (gde_more), so a folder's files have no limit here; and an entry
; is found with LEAX D,X: ABX added only the product's low byte, so from
; the 52nd entry (5 x 52 = 260) they wrapped onto the first ones.
p_Get1stDirEntry clra
                clrb
                bsr     p_DirSeek
                bcs     gde_err
                lbra    p_GetNxtDirEntry
gde_err         rts

; DirSeek (TIGER, 0.572; the deskTop reads a folder a few files at a time):
; A = 0: from the folder's start, 1: from where the walk is; B = entries
; to pass over, their descriptors not read -> B = those passed (fewer: the
; folder ended), carry set on a disk error. GetNxtDirEntry gives the next.
; A = 2 (0.573): to the folder's entry B, counted from 0, from where the
; walk is when that is the same folder of the same disk, nothing written
; since, and not past B; else from the start -> B = the entry reached.
p_DirSeek       pshs    u
                stb     gds_n
                clr     gds_c
                sta     gds_m
                cmpa    #1
                lbeq    gds_lp
                lbsr    rbf_mount
                lbcs    gds_e
                lda     gds_m
                beq     gds_new
                tst     gde_ok
                beq     gds_new
                lda     curDrive
                cmpa    gde_drv
                bne     gds_new
                ldd     curDirHead+RBF_DD_DSK
                cmpd    gde_did
                bne     gds_new
                ldd     rbf_dir
                cmpd    gde_dir
                bne     gds_new
                lda     gde_pos         ; (0.620) an entry still in the table
                suba    gde_i           ;   (its first: A): no disk at all,
                ldb     gds_n           ;   backwards too (the deskTop's list
                pshs    a               ;   scrolled back up read the folder
                subb    ,s+             ;   again from its start)
                blo     gds_new
                cmpb    gde_n
                bhs     gds_fw
                stb     gde_i
                ldb     gds_n           ; (the walk now at it)
                stb     gde_pos
                clr     gds_n
                bra     gds_lp
gds_fw          ldb     gds_n
                subb    gde_pos
                blo     gds_new
                stb     gds_n           ; that many more
                bra     gds_lp
gds_new         clr     gde_n
                clr     gde_i
                clr     gde_more
                clr     gde_pos
                clr     gde_ok
gds_rbf         ldd     rbf_dir         ; the current directory
                std     gde_dir
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     gds_e
                ldd     rbf_scratch+RBF_FD_SEG+1
                std     gde_sl
                ldd     rbf_scratch+RBF_FD_SEG+3
                std     gde_sn
                lda     #5              ; (0.620) the next segment's place
                sta     gde_seg
                clr     gde_ry
                bsr     gde_fill
                bcs     gds_e
                lda     curDrive
                sta     gde_drv
                ldd     curDirHead+RBF_DD_DSK
                std     gde_did
                inc     gde_ok
gds_lp          lda     gds_c
                cmpa    gds_n
                bhs     gds_ok
                ldb     gde_i
                cmpb    gde_n
                blo     gds_1
                tst     gde_more
                beq     gds_ok
                bsr     gde_fill
                bcs     gds_e
                bra     gds_lp
gds_1           inc     gde_i
                inc     gde_pos
gds_2           inc     gds_c
                bra     gds_lp
gds_ok          ldb     gds_c
                lda     gds_m           ; (to an entry: where the walk is)
                cmpa    #2
                bne     gds_k1
                ldb     gde_pos
gds_k1          andcc   #~CC_C
                puls    u,pc
gds_e           clr     gde_ok
                ldb     gds_c
                orcc    #CC_C
                puls    u,pc

; gde_tab from the directory at sector gde_sl (gde_sn left), entry offset
; gde_ry: up to GDE_MAX entries; gde_more set if it stopped short
gde_fill        clr     gde_n
                clr     gde_i
                clr     gde_more
gdf_sec         ldd     gde_sn
                bne     gdf_rd
                bsr     gde_nseg        ; (0.620) the folder's next segment:
                bcs     gdf_e           ;   only its first was read, so a big
                ldd     gde_sn          ;   folder's later files were missing
                beq     gdf_x
gdf_rd          ldd     gde_sl
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     gdf_e
                ldb     gde_ry
                clra
                tfr     d,y
gdf_ent         lda     diskBlkBuf,y    ; a used entry
                beq     gdf_nx
                anda    #$7F            ; "." and "..": not listed
                cmpa    #'.
                beq     gdf_nx
                ldb     gde_n
                cmpb    #GDE_MAX
                bhs     gdf_full
                lda     #5              ; its FD, its directory sector and
                mul                     ;   offset (a folder's name is there)
                ldx     #gde_tab
                leax    d,x
                ldd     diskBlkBuf+RBF_DIR_FD+1,y
                std     ,x
                ldd     gde_sl
                std     2,x
                tfr     y,d
                stb     4,x
                inc     gde_n
gdf_nx          leay    32,y
                cmpy    #256
                blo     gdf_ent
                clr     gde_ry
                ldd     gde_sl
                addd    #1
                std     gde_sl
                ldd     gde_sn
                subd    #1
                std     gde_sn
                bra     gdf_sec
gdf_full        tfr     y,d             ; (the next scan starts here)
                stb     gde_ry
                inc     gde_more
gdf_x           andcc   #~CC_C
gdf_e           rts
; gde_nseg: gde_sl, gde_sn from the folder's segment at gde_seg (its
; descriptor read again; none left: gde_sn 0); carry set on a disk error
gde_nseg        ldb     gde_seg
                cmpb    #48*5
                bhs     gns_x
                ldd     gde_dir
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     gns_e
                ldx     #diskBlkBuf+RBF_FD_SEG
                ldb     gde_seg
                abx
                addb    #5
                stb     gde_seg
                ldd     1,x
                std     gde_sl
                ldd     3,x
                std     gde_sn
                andcc   #~CC_C
                bne     gns_e
gns_x           lda     #48*5           ; (a count of 0: the list's end)
                sta     gde_seg
                andcc   #~CC_C
gns_e           rts

p_GetNxtDirEntry pshs   u
gnd_lp          ldb     gde_i
                cmpb    gde_n
                blo     gnd_has
                tst     gde_more        ; (0.569) more: the table again
                lbeq    gnd_end
                lbsr    gde_fill
                lbcs    gnd_end
                bra     gnd_lp
gnd_has         inc     gde_i
                inc     gde_pos
                lda     #5
                mul
                ldx     #gde_tab
                leax    d,x             ; (0.569: not ABX)
                stx     gde_p
                ldd     ,x
                std     f_cur_fd
                ldx     #rbf_scratch    ; its descriptor
                lbsr    rbf_read_lsn
                bcs     gnd_lp
                tst     rbf_scratch+RBF_FD_ATT ; a directory: a FOLDER
                bmi     gnd_fold
                ldd     rbf_scratch+RBF_FD_SEG+1 ; block 0: the GEOS entry
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     gnd_lp
                lda     diskBlkBuf      ; a GEOS file?
                cmpa    #GEO_MAGIC_0
                bne     gnd_pl
                lda     diskBlkBuf+1
                cmpa    #GEO_MAGIC_1
                bne     gnd_pl
                lda     diskBlkBuf+2
                cmpa    #GEO_MAGIC_2
                bne     gnd_pl
                ldx     #diskBlkBuf+GEO_HDR_OFF
                ldy     #dirEntryBuf
                ldb     #30
gnd_cp          lda     ,x+
                sta     ,y+
                decb
                bne     gnd_cp
                ldd     f_cur_fd        ; track/sector: the descriptor
                lbsr    f_lsn_to_geos
                sta     dirEntryBuf+OFF_DE_TR_SC
                stb     dirEntryBuf+OFF_DE_TR_SC+1
                lbsr    f_hdrp          ; the header: block 1
                ldd     #dirEntryBuf
                std     <r5
                ldy     #0
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
; an OS-9 file (no GEOS header; 2026-11-02: shown, with OS-9's
; own kinds): type NOT_GEOS, CBM type $82 for an OS-9 module ($87 $CD at
; its start; OFF_GSTRUC_TYPE = the module's type/language byte) or $81 for
; data, the date from its descriptor, its size in blocks
gnd_pl          ldd     #$8100
                ldx     diskBlkBuf
                cmpx    #$87CD
                bne     gnp_d
                lda     #$82
                ldb     diskBlkBuf+6
gnp_d           std     gde_k
                clr     gde_ty
                bra     gnd_nm
; a folder: its name from its directory entry, type FOLDER, the FD as
; its track/sector, no header
gnd_fold        lda     #FOLDER
                sta     gde_ty
gnd_nm          ldx     gde_p
                ldd     2,x
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                lbcs    gnd_lp
                ldx     #dirEntryBuf
                ldb     #30
gnf_c           clr     ,x+
                decb
                bne     gnf_c
                lda     gde_ty
                sta     dirEntryBuf+OFF_GFILE_TYPE
                bne     gnf_f
                ldd     gde_k           ; an OS-9 file's kind, date, size
                sta     dirEntryBuf+OFF_CFILE_TYPE
                stb     dirEntryBuf+OFF_GSTRUC_TYPE
                ldx     #rbf_scratch+RBF_FD_DAT
                ldy     #dirEntryBuf+OFF_YEAR
                ldb     #5
gnf_dt          lda     ,x+
                sta     ,y+
                decb
                bne     gnf_dt
                ldd     rbf_scratch+RBF_FD_SIZ+1
                tst     rbf_scratch+RBF_FD_SIZ+3
                beq     gnf_sz
                addd    #1
gnf_sz          std     dirEntryBuf+OFF_SIZE
gnf_f
                ldx     gde_p
                ldb     4,x
                ldx     #diskBlkBuf
                abx
                ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
gnf_n           lda     ,x+
                pshs    a
                anda    #$7F
                sta     ,y+
                decb
                puls    a
                beq     gnf_x           ; (16 characters)
                tsta
                bpl     gnf_n
                lda     #$A0            ; padded as GEOS pads names
gnf_p           sta     ,y+
                decb
                bne     gnf_p
gnf_x           ldd     f_cur_fd
                lbsr    f_lsn_to_geos
                sta     dirEntryBuf+OFF_DE_TR_SC
                stb     dirEntryBuf+OFF_DE_TR_SC+1
                ldd     #dirEntryBuf
                std     <r5
                ldy     #0
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
gnd_end         ldy     #$FF
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

;----------------------------------------------------------------------
; GetDirHead / PutDirHead (1-308, 1-309): reads or writes LSN 0 into
; curDirHead ($8200). Returns r1L = 1, r1H = 0, r4 = curDirHead.
;----------------------------------------------------------------------
p_GetDirHead    pshs    u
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

p_PutDirHead    pshs    u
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
; CalcBlksFree (1-322): Counts free sectors from the allocation map.
; Returns free sector count in r4, the disk's total in r3.
;----------------------------------------------------------------------
p_CalcBlksFree  pshs    u,y
                lda     #$FF
                sta     rbf_msec
                ldd     #0
                std     <r4             ; free count = 0
                ldy     #0
cbf_lp          cmpy    rbf_total
                bhs     cbf_done
                tfr     y,d
                lbsr    p_mapb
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

;----------------------------------------------------------------------
; FindBAMBit (1-316): Checks if sector r6L (track) / r6H (sector) is in use.
; Translates (r6L, r6H) -> LSN.
; Returns: Z set if in use (allocated), Z clear if free.
;          X = index into bitmap buffer, r8H = bit mask.
;----------------------------------------------------------------------
p_FindBAMBit    pshs    d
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
p_SetNextFree   pshs    u,y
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
                lbsr    p_mapb
                bcs     snf_err
                bita    ,u
                beq     snf_found       ; bit is 0 -> FREE!
                leay    1,y
                bra     snf_lp
snf_found       ora     ,u              ; mark allocated: set bit to 1
                sta     ,u
                lbsr    p_mapw        ; write the map sector back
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
p_FreeBlock     pshs    u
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
                lbsr    p_mapb
                bcs     fb_out
                coma                    ; clear its bit (free)
                anda    ,u
                sta     ,u
                lbsr    p_mapw
fb_out          puls    u,pc
fb_bad          ldx     #BAD_BAM
                orcc    #CC_C
                puls    u,pc

;----------------------------------------------------------------------
; BlkAlloc / NxtBlkAlloc (1-318, 1-319): Allocates blocks for r2 bytes.
; Fills buffer at r6 with (track, sector) pairs.
; Terminates with track = 0, sector = byte count in last block.
;----------------------------------------------------------------------
p_BlkAlloc      lda     #1
                sta     <r3L
                clr     <r3H
p_NxtBlkAlloc   pshs    u,y
                ldy     <r6             ; destination buffer for track/sector list
                ldd     <r2             ; byte count
                beq     ba_zero
ba_lp           cmpd    #254
                bls     ba_last
                subd    #254
                pshs    d
                lbsr    p_SetNextFree
                bcs     ba_fail
                lda     <r3L
                sta     ,y+
                lda     <r3H
                sta     ,y+
                puls    d
                bra     ba_lp
ba_last         pshs    b               ; last block bytes
                lbsr    p_SetNextFree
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
; Record files (VLIR): files.asm has what writes them
;----------------------------------------------------------------------
; p_OpenRecordFile (1-338): Opens VLIR file whose name is in r0.
p_OpenRecordFile
                pshs    u
                ldx     <r0
                stx     <r6
                lbsr    k_FindFile
                lbcs    orf_err

                ; Check structure type == VLIR (1)
                lda     dirEntryBuf+OFF_GSTRUC_TYPE
                cmpa    #VLIR
                lbne    orf_notvlir

                ldd     f_cur_fd        ; (0.579: its descriptor stays in
                std     f_vlir_fd       ;   rbf_scratch: every block found
                lda     #$FF            ;   through its segments, vr_map;
                sta     f_vlir_open     ;   all 127 records, both sectors of
                clr     curRecord       ;   the table)
                clr     fileWritten
                clr     usedRecords
                ldx     #fileHeader     ; the index: 0, $FF, then a pair a
                clr     ,x+             ;   record (its first sector)
                lda     #$FF
                sta     ,x+
                clra
                ldb     #254
orf_clr         sta     ,x+
                decb
                bne     orf_clr
                ldy     #0              ; the record
orf_sec         ldd     #2
                cmpy    #64
                blo     orf_s1
                incb
orf_s1          lbsr    vr_map
                bcs     orf_err
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     orf_err
orf_tr_lp       tfr     y,d
                andb    #63
                lslb
                lslb
                ldx     #diskBlkBuf
                abx
                lda     1,x             ; (low byte first on the disk)
                ldb     ,x
                beq     orf_z
orf_nz          lbsr    vr_map
                bcs     orf_empty_rec   ; (past the file's end: no record)
                lbsr    f_lsn_to_geos
                pshs    d
                tfr     y,d
                lslb
                addb    #2
                ldx     #fileHeader
                abx
                puls    d
                std     ,x
                tfr     y,d
                incb
                stb     usedRecords
                bra     orf_empty_rec
orf_z           tsta
                bne     orf_nz
orf_empty_rec   leay    1,y
                cmpy    #64
                beq     orf_sec
                cmpy    #127
                blo     orf_tr_lp
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

orf_notvlir     ldx     #STRUCT_MISMAT
                ldb     #STRUCT_MISMAT
                orcc    #CC_C
orf_err         puls    u,pc

; p_CloseRecordFile (1-339): Closes currently open VLIR file.
p_CloseRecordFile
                pshs    u
                tst     f_vlir_open
                beq     crf_notopen

                tst     fileWritten
                beq     crf_done

                ; Flush VLIR record table back to disk
                bsr     p_UpdateRecordFile
                bcs     crf_err

                ldd     f_vlir_fd       ; written to: its date
                lbsr    f_stamp
crf_done        clr     f_vlir_open
                clr     fileWritten
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

crf_notopen     ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
crf_err         puls    u,pc

; p_UpdateRecordFile (1-340): Flushes VLIR record table to disk.
p_UpdateRecordFile
                pshs    u
                tst     f_vlir_open
                beq     urf_notopen

                ; (0.579: the table is written with each record)
                clr     fileWritten
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

urf_notopen     ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
urf_err         puls    u,pc

; p_PointRecord (1-341): Sets current record pointer to A (0..126).
p_PointRecord   tst     f_vlir_open
                beq     pr_notopen
                cmpa    #127
                bhs     pr_invrec
                sta     curRecord

                ; Check if record exists
                lsla                    ; A * 2
                adda    #2              ; offset = 2 + 2*A
                ldx     #fileHeader
                leax    a,x
                lda     ,x
                ora     1,x
                beq     pr_nullrec      ; 0,0 = empty record
                ldx     #0
                andcc   #~CC_C
                rts

pr_nullrec      ldx     #NULL
                andcc   #~CC_C
                rts

pr_invrec       ldx     #INV_RECORD
                ldb     #INV_RECORD
                orcc    #CC_C
                rts

pr_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
                rts

; p_NextRecord / p_PreviousRecord (1-342, 1-343)
p_NextRecord    lda     curRecord
                inca
                bra     p_PointRecord

p_PreviousRecord
                lda     curRecord
                beq     pr_invrec
                deca
                bra     p_PointRecord

; p_ReadRecord (1-344): Reads current record into r7 up to r2 bytes.
p_ReadRecord    pshs    y,u
                tst     f_vlir_open
                lbeq    vr_notopen
                lbsr    vr_ent
                lbcs    vr_x
                ldd     vr_rel
                beq     rr_null
                lbsr    vr_map
                bcs     vr_x 
                std     vr_lsn
                ldd     vr_len          ; its length, or what was asked for
                cmpd    <r2             ;   if that is less
                bls     rr_1
                ldd     <r2
rr_1            std     vr_n
                ldu     <r7
rr_l            ldd     vr_n
                beq     rr_ok
                cmpd    #256
                blo     rr_p
                subd    #256
                std     vr_n
                ldd     vr_lsn
                tfr     u,x
                pshs    u
                lbsr    rbf_read_lsn
                puls    u
                bcs     vr_x
                leau    256,u
                ldd     vr_lsn
                addd    #1
                std     vr_lsn
                bra     rr_l
rr_p            ldd     vr_lsn          ; the last, part of a sector
                ldx     #diskBlkBuf
                pshs    u
                lbsr    rbf_read_lsn
                puls    u
                bcs     vr_x
                ldx     #diskBlkBuf
                ldb     vr_n+1
rr_c            lda     ,x+
                sta     ,u+
                decb
                bne     rr_c
rr_ok           stu     <r7             ; (as GEOS: past the last byte)
                ldx     #0
                andcc   #~CC_C
                puls    y,u,pc
rr_null         ldx     #NULL
                andcc   #~CC_C
                puls    y,u,pc
vr_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
vr_x            puls    y,u,pc

;----------------------------------------------------------------------
; The allocation map (LSN 1 on): one bit a sector, bit 7 of the first byte
; = LSN 0, 1 = in use. A 720K disk's map is 2 sectors (360 bytes), so the
; calls below go through rbf_mapb, which keeps one map sector in MAPBUF
; (rbf_msec = which; $FF = none, as each call starts).
;----------------------------------------------------------------------
; p_mapb (rbf_mapb: File Tools calls it too): D = an LSN -> U = its byte in MAPBUF, A = its bit (the sector
; holding it read first unless it is there). Carry set: the read failed.
p_mapb          pshs    d,x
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

; p_mapw (rbf_mapw): MAPBUF back to its map sector
p_mapw          lda     rbf_msec
                inca
                tfr     a,b
                clra
                ldx     #MAPBUF
                lbra    rbf_write_lsn

cbf_bits        fcb     $80,$40,$20,$10,$08,$04,$02,$01


k2_end1         equ     *
                zmb     K2_FRAME+K2_SIZE-2-*
                fcb     'K,1
