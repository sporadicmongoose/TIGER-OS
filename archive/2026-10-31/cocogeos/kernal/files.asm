;----------------------------------------------------------------------
; files.asm - GEOS file management on RBF (high part)
;
; Implements the GEOS file system calls on top of OS-9 RBF:
;   FindFile, FindFTypes, GetFHdrInfo, ReadFile, WriteFile, SaveFile,
;   DeleteFile, FastDelFile, FreeFile, RenameFile,
;   OpenRecordFile, CloseRecordFile, NextRecord, PreviousRecord,
;   PointRecord, DeleteRecord, InsertRecord, AppendRecord, ReadRecord,
;   WriteRecord, UpdateRecordFile, GetFile, LdFile, LdApplic, LdDeskAcc,
;   RstrAppl, StartAppl, EnterDeskTop, GetFreeDirBlk, BldGDirEntry,
;   SetGDirEntry, FollowChain, ReadByte.
;
; Format details: cocogeos/docs/geos-on-rbf.md
; Registers: U is preserved across all calls.
; Returns: Carry clear and X = 0 on success; Carry set and X = error.
;----------------------------------------------------------------------

; GEO container header offsets (Block 0)
GEO_MAGIC_0     equ     'G'
GEO_MAGIC_1     equ     'E'
GEO_MAGIC_2     equ     'O'
GEO_VER         equ     1
GEO_HDR_OFF     equ     $05             ; offset of 30-byte GEOS dir entry in block 0
GEO_LNM_LEN     equ     $23             ; long name length
GEO_LNM_TXT     equ     $24             ; long name text

; Module state variables
f_cur_fd        fdb     0               ; LSN of current file's FD
f_cur_dir_lsn   fdb     0               ; LSN of directory sector holding current entry
f_cur_dir_off   fcb     0               ; byte offset in directory sector
f_is_geos       fcb     0               ; $FF = GEOS file, 0 = plain RBF
f_vlir_open     fcb     0               ; $FF if a VLIR file is currently open
f_vlir_fd       fdb     0               ; FD LSN of open VLIR file
f_vlir_cnt      fcb     0               ; active record count
f_byte_ptr      fdb     0               ; stream pointer for ReadByte
f_byte_left     fdb     0               ; bytes remaining in ReadByte buffer

;----------------------------------------------------------------------
; k_FindFile (1-325): Searches root directory for file matching name at r6.
; On success: returns r5 = #dirEntryBuf, r1 = FD LSN (track/sector),
; dirEntryBuf filled, Carry clear, X = 0.
; On failure: Carry set, X = FILE_NOT_FOUND (5).
; Preserves U and r6.
;----------------------------------------------------------------------
k_FindFile      pshs    u
                lbsr    rbf_mount
                bcs     ff_err

                ; Read root dir FD to find directory data sectors
                ldd     rbf_root_fd
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     ff_err

                ; Get root dir data segment: start LSN and sector count
                ldd     rbf_scratch+RBF_FD_SEG+1 ; start LSN (low 16 bits)
                std     f_scan_lsn
                ldd     rbf_scratch+RBF_FD_SEG+3 ; sector count
                beq     ff_notfound
                std     f_scan_left

ff_sec_loop     ldd     f_scan_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     ff_err

                ; 8 entries of 32 bytes per sector
                ldy     #0
ff_ent_loop     sty     f_cur_off
                lda     diskBlkBuf,y
                beq     ff_next_ent     ; empty entry

                ; Compare RBF name (up to 29 bytes, bit 7 on last char) with r6
                ldx     <r6             ; target name
                lbsr    f_cmp_name
                beq     ff_hit          ; found matching directory entry!

ff_next_ent     leay    RBF_DIR_ENT,y
                cmpy    #256
                blo     ff_ent_loop

                ; Advance to next directory sector
                ldd     f_scan_lsn
                addd    #1
                std     f_scan_lsn
                ldd     f_scan_left
                subd    #1
                std     f_scan_left
                bne     ff_sec_loop

ff_notfound     ldx     #FILE_NOT_FOUND
                ldb     #FILE_NOT_FOUND
                orcc    #CC_C
                puls    u,pc

ff_err          puls    u,pc

; Matching RBF entry found at diskBlkBuf + Y
ff_hit          ldd     f_scan_lsn
                std     f_cur_dir_lsn
                ldb     f_cur_off+1
                stb     f_cur_dir_off

                ; Fetch FD LSN (offset 29 in 32-byte directory entry)
                ldd     diskBlkBuf+RBF_DIR_FD+1,y ; low 16 bits of FD LSN
                std     f_cur_fd

                ; Read FD sector into rbf_scratch
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     ff_err

                ; Read Block 0 (first sector of file) into diskBlkBuf
                ldd     rbf_scratch+RBF_FD_SEG+1 ; block 0 LSN
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     ff_err

                ; Check for "GEO" container magic
                lda     diskBlkBuf
                cmpa    #GEO_MAGIC_0
                bne     ff_plain
                lda     diskBlkBuf+1
                cmpa    #GEO_MAGIC_1
                bne     ff_plain
                lda     diskBlkBuf+2
                cmpa    #GEO_MAGIC_2
                bne     ff_plain

                ; It is a GEOS file! Copy 30-byte dir entry from diskBlkBuf+GEO_HDR_OFF
                lda     #$FF
                sta     f_is_geos
                ldx     #diskBlkBuf+GEO_HDR_OFF
                ldy     #dirEntryBuf
                ldb     #30
ff_cp_geos      lda     ,x+
                sta     ,y+
                decb
                bne     ff_cp_geos

                ; Set OFF_DE_TR_SC = FD LSN in logical (track, sector)
                ldd     f_cur_fd
                lbsr    f_lsn_to_geos
                sta     dirEntryBuf+OFF_DE_TR_SC
                stb     dirEntryBuf+OFF_DE_TR_SC+1
                sta     <r1L
                stb     <r1H

                ; Set OFF_GHDR_PTR = Block 1 LSN (header block)
                ; Block 1 is block 0 LSN + 1
                ldd     rbf_scratch+RBF_FD_SEG+1
                addd    #1
                lbsr    f_lsn_to_geos
                sta     dirEntryBuf+OFF_GHDR_PTR
                stb     dirEntryBuf+OFF_GHDR_PTR+1

                bra     ff_done

; Non-GEOS plain RBF file: build synthetic 30-byte entry
ff_plain        clr     f_is_geos
                ldx     #dirEntryBuf
                ldb     #30
ff_clr_de       clr     ,x+
                decb
                bne     ff_clr_de

                lda     #$82            ; CBM PRG
                sta     dirEntryBuf+OFF_CFILE_TYPE

                ldd     f_cur_fd
                lbsr    f_lsn_to_geos
                sta     dirEntryBuf+OFF_DE_TR_SC
                stb     dirEntryBuf+OFF_DE_TR_SC+1
                sta     <r1L
                stb     <r1H

                ; Copy name from directory entry to OFF_FNAME, padded with $A0
                ldy     f_cur_dir_lsn   ; re-read directory sector if needed
                ; The directory entry is in diskBlkBuf... wait, diskBlkBuf was overwritten
                ; by block 0! Re-read directory sector into rbf_scratch:
                ldd     f_cur_dir_lsn
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                clra
                ldb     f_cur_dir_off
                ldx     #rbf_scratch
                leax    d,x             ; X -> directory entry
                ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
ff_nm_pl        lda     ,x+
                bita    #$80
                bne     ff_nm_pl_last
                tsta
                beq     ff_nm_pad
                sta     ,y+
                decb
                bne     ff_nm_pl
                bra     ff_nm_done
ff_nm_pl_last   anda    #$7F
                sta     ,y+
                decb
                beq     ff_nm_done
ff_nm_pad       lda     #$A0
ff_pad_lp       sta     ,y+
                decb
                bne     ff_pad_lp
ff_nm_done      equ     *

                ; OFF_GSTRUC_TYPE = SEQUENTIAL (0)
                ; OFF_GFILE_TYPE = NOT_GEOS (0)
                ; Calculate size in blocks
                ldd     rbf_scratch+RBF_FD_SIZ+2 ; file size low 16 bits
                addd    #255
                tfr     a,b
                clra
                std     dirEntryBuf+OFF_SIZE

ff_done         ldx     #dirEntryBuf
                stx     <r5
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

; Temporary variables for directory scan
f_scan_lsn      fdb     0
f_scan_left     fdb     0
f_cur_off       fdb     0

;----------------------------------------------------------------------
; f_cmp_name: compares RBF directory name at diskBlkBuf+Y with GEOS name at X.
; RBF name has bit 7 set on last char. GEOS name is null-terminated or
; padded with $A0 / space.
; Returns Z set if matched.
;----------------------------------------------------------------------
f_cmp_name      pshs    u,x,y
                ldu     #diskBlkBuf
                tfr     y,d
                leau    d,u
f_cn_lp         lda     ,u+
                ldb     ,x+
                tsta
                beq     f_cn_fail       ; empty RBF char
                bita    #$80            ; last char in RBF name?
                bne     f_cn_last

                ; Loose character match: case-insensitive, space == '_'
                lbsr    f_norm_char_a
                exg     a,b
                lbsr    f_norm_char_a
                exg     a,b
                pshs    b
                cmpa    ,s+
                bne     f_cn_fail
                bra     f_cn_lp

f_cn_last       anda    #$7F            ; strip bit 7
                lbsr    f_norm_char_a
                exg     a,b
                lbsr    f_norm_char_a
                exg     a,b
                pshs    b
                cmpa    ,s+
                bne     f_cn_fail

                ; At end of RBF name: next char of GEOS name should be null or $A0
                ldb     ,x
                beq     f_cn_match
                cmpb    #$A0
                beq     f_cn_match
                cmpb    #' '
                beq     f_cn_match
                ; If GEOS name was exactly 16 characters and reached end
                bra     f_cn_match

f_cn_fail       puls    u,x,y
                andcc   #~CC_Z          ; Z clear = not equal
                rts

f_cn_match      puls    u,x,y
                orcc    #CC_Z           ; Z set = match
                rts

f_norm_char_a   cmpa    #'a'
                blo     f_nc_1
                cmpa    #'z'
                bhi     f_nc_1
                suba    #$20            ; uppercase
f_nc_1          cmpa    #' '
                bne     f_nc_done
                lda     #'_'            ; space -> underscore
f_nc_done       rts

; Convert 16-bit LSN in D to GEOS logical track (A) / sector (B)
f_lsn_to_geos   inca                    ; track = (LSN / 256) + 1
                rts

; Convert GEOS logical track (A) / sector (B) to 16-bit LSN in D
f_geos_to_lsn   deca                    ; LSN = (track - 1) * 256 + sector
                rts

;----------------------------------------------------------------------
; k_FindFTypes (1-326): Scans directory, filters by GEOS file type in r7L
; and class in r10, copies 16-character names into r6 buffer.
; Inputs: r6 = dest buffer, r7L = type filter (0 = all), r7H = max count,
; r10 = class string ptr (0 = any).
; Outputs: A = number of matching files, Carry clear.
;----------------------------------------------------------------------
k_FindFTypes    pshs    u
                lbsr    rbf_mount
                lbcs    fft_err

                clr     fft_count
                tst     <r7H
                lbeq    fft_exit

                ; Read root dir FD
                ldd     rbf_root_fd
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                lbcs    fft_err

                ldd     rbf_scratch+RBF_FD_SEG+1
                std     f_scan_lsn
                ldd     rbf_scratch+RBF_FD_SEG+3
                lbeq    fft_exit
                std     f_scan_left

fft_sec_lp      ldd     f_scan_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                lbcs    fft_err

                ldy     #0
fft_ent_lp      lda     diskBlkBuf,y
                lbeq    fft_nxt_ent

                ; Fetch FD LSN
                ldd     diskBlkBuf+RBF_DIR_FD+1,y
                pshs    y
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                puls    y
                lbcs    fft_nxt_ent

                ; Read Block 0 into rbf_scratch
                ldd     rbf_scratch+RBF_FD_SEG+1
                std     fft_b0_lsn
                pshs    y
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                puls    y
                bcs     fft_nxt_ent

                ; Check for "GEO" magic
                lda     rbf_scratch
                cmpa    #GEO_MAGIC_0
                bne     fft_nxt_ent
                lda     rbf_scratch+1
                cmpa    #GEO_MAGIC_1
                bne     fft_nxt_ent
                lda     rbf_scratch+2
                cmpa    #GEO_MAGIC_2
                bne     fft_nxt_ent

                ; Check GEOS file type against r7L
                lda     <r7L
                beq     fft_type_ok     ; 0 = match all GEOS files
                cmpa    rbf_scratch+GEO_HDR_OFF+OFF_GFILE_TYPE
                bne     fft_nxt_ent

fft_type_ok     ; Check class string at r10 if specified
                ldx     <r10
                beq     fft_class_ok
                ; Class string is in Block 1 (header block = Block 0 LSN + 1)
                ; Read Block 1 into diskBlkBuf
                pshs    y
                ldd     fft_b0_lsn
                addd    #1
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                puls    y
                bcs     fft_nxt_ent

                ; Compare class string at diskBlkBuf + O_GHCLASS ($4D)
                ldx     <r10
                leay    diskBlkBuf+O_GHCLASS,pcr
fft_cls_lp      lda     ,x+
                beq     fft_class_ok
                cmpa    ,y+
                bne     fft_nxt_ent
                bra     fft_cls_lp

fft_class_ok    ; Copy 16-char name to (r6) + null
                ldu     <r6
                leax    rbf_scratch+GEO_HDR_OFF+OFF_FNAME,pcr
                ldb     #16
fft_cp_nm       lda     ,x+
                sta     ,u+
                decb
                bne     fft_cp_nm
                clr     ,u+             ; null terminate (17 bytes total)
                stu     <r6

                inc     fft_count
                dec     <r7H
                beq     fft_exit

fft_nxt_ent     leay    RBF_DIR_ENT,y
                cmpy    #256
                lblo    fft_ent_lp

                ldd     f_scan_lsn
                addd    #1
                std     f_scan_lsn
                ldd     f_scan_left
                subd    #1
                std     f_scan_left
                lbne    fft_sec_lp

fft_exit        lda     fft_count
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

fft_err         puls    u,pc

fft_count       fcb     0
fft_b0_lsn      fdb     0

;----------------------------------------------------------------------
; k_GetFHdrInfo (1-327): Reads file header block into fileHeader ($8100).
; Inputs: r9 = pointer to directory entry.
; Outputs: fileHeader loaded, fileTrScTab[0..1] = header track/sector,
; r1 = first data block (OFF_DE_TR_SC), r7 = fileHeader + O_GHST_ADDR,
; Carry clear, X = 0.
;----------------------------------------------------------------------
k_GetFHdrInfo   pshs    u
                ldu     <r9             ; directory entry pointer
                lda     OFF_GHDR_PTR,u  ; header track
                beq     gfhi_notgeos    ; track 0 = not a GEOS file
                sta     <r1L
                sta     fileTrScTab
                ldb     OFF_GHDR_PTR+1,u ; header sector
                stb     <r1H
                stb     fileTrScTab+1

                ldx     #fileHeader
                stx     <r4
                lbsr    k_GetBlock
                bcs     gfhi_err

                ; Set r1 to OFF_DE_TR_SC
                lda     OFF_DE_TR_SC,u
                sta     <r1L
                ldb     OFF_DE_TR_SC+1,u
                stb     <r1H

                ; Set r7 to start load address inside fileHeader (little-endian on disk)
                lda     fileHeader+O_GHST_ADDR+1
                ldb     fileHeader+O_GHST_ADDR
                std     <r7

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

gfhi_notgeos    ldx     #NOT_GEOS
                ldb     #NOT_GEOS
                orcc    #CC_C
gfhi_err        puls    u,pc

;----------------------------------------------------------------------
; k_ReadFile (1-328): Reads data into memory.
; Inputs: r1 = track/sector to read from (FD LSN or record start LSN),
; r2 = byte count limit ($FFFF = whole file/record),
; r7 = destination memory address.
; Outputs: data read into (r7), fileTrScTab updated, r5L = bytes in last sector.
;----------------------------------------------------------------------
k_ReadFile      pshs    u
                ; Convert r1 (GEOS track/sector) to 16-bit LSN
                lda     <r1L
                ldb     <r1H
                lbsr    f_geos_to_lsn
                std     rf_cur_lsn

                ; Check if r1 is an FD LSN (e.g. matches f_cur_fd)
                cmpd    f_cur_fd
                lbne    rf_record_read

                ; Reading from FD: read FD sector into rbf_scratch
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                lbcs    rf_err

                ; Calculate file data size
                ldd     rbf_scratch+RBF_FD_SIZ+2 ; low 16 bits of size
                tst     f_is_geos
                beq     rf_calc_sz
                subd    #512            ; subtract block 0 (meta) and block 1 (hdr)
rf_calc_sz      ; If r2 < file data size, limit to r2
                cmpd    <r2
                blo     rf_sz_ok
                ldd     <r2
rf_sz_ok        std     rf_bytes_left

                ; Segment list in rbf_scratch+RBF_FD_SEG
                ; Block 0 and 1 are skipped for GEOS file
                lda     #2
                tst     f_is_geos
                bne     rf_skp_blk
                clra
rf_skp_blk      sta     rf_skip_blks

                ldy     #rbf_scratch+RBF_FD_SEG
                ldu     <r7             ; destination
                ldx     #fileTrScTab

rf_seg_lp       ldd     3,y             ; segment sector count
                lbeq    rf_done         ; end of segment list
                std     rf_seg_count
                ldd     1,y             ; segment start LSN (low 16 bits)
                std     rf_seg_lsn
                leay    5,y             ; advance segment pointer

rf_blk_lp       tst     rf_skip_blks
                beq     rf_read_act
                dec     rf_skip_blks
                bra     rf_nxt_blk

rf_read_act     ; Check if remaining bytes == 0
                ldd     rf_bytes_left
                lbeq    rf_done

                ; Read sector rf_seg_lsn
                ldd     rf_seg_lsn
                pshs    x,y,u
                cmpd    #256
                blo     rf_read_direct
                ; If partial last sector, read into diskBlkBuf first
                ldd     rf_bytes_left
                cmpd    #256
                blo     rf_read_buf

rf_read_direct  ldd     rf_seg_lsn
                tfr     u,x             ; read directly to destination!
                lbsr    rbf_read_lsn
                puls    x,y,u
                lbcs    rf_err

                ; Record (track, sector) in fileTrScTab
                ldd     rf_seg_lsn
                lbsr    f_lsn_to_geos
                sta     ,x+
                stb     ,x+

                leau    256,u
                ldd     rf_bytes_left
                subd    #256
                std     rf_bytes_left
                bra     rf_nxt_blk

rf_read_buf     ldd     rf_seg_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                puls    x,y,u
                lbcs    rf_err

                ; Record in fileTrScTab
                ldd     rf_seg_lsn
                lbsr    f_lsn_to_geos
                sta     ,x+
                stb     ,x+

                ; Copy partial bytes
                pshs    x,y
                ldx     #diskBlkBuf
                ldb     rf_bytes_left+1
                stb     <r5L            ; r5L = bytes in last sector
rf_cp_part      lda     ,x+
                sta     ,u+
                decb
                bne     rf_cp_part
                puls    x,y
                clr     rf_bytes_left
                clr     rf_bytes_left+1
                bra     rf_done

rf_nxt_blk      ldd     rf_seg_lsn
                addd    #1
                std     rf_seg_lsn
                ldd     rf_seg_count
                subd    #1
                std     rf_seg_count
                lbne    rf_blk_lp
                lbra    rf_seg_lp

; Reading record blocks directly by LSN
rf_record_read  ldu     <r7
                ldx     #fileTrScTab
                ldd     rf_cur_lsn
rf_rec_lp       pshs    x,u
                tfr     u,x
                lbsr    rbf_read_lsn
                puls    x,u
                bcs     rf_err

                ldd     rf_cur_lsn
                lbsr    f_lsn_to_geos
                sta     ,x+
                stb     ,x+

                leau    256,u
                ldd     rf_cur_lsn
                addd    #1
                std     rf_cur_lsn

                ldd     <r2
                cmpd    #256
                bls     rf_done
                subd    #256
                std     <r2
                bra     rf_rec_lp

rf_done         ; Terminate fileTrScTab with track 0
                clr     ,x+
                lda     <r5L
                sta     ,x
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

rf_err          puls    u,pc

rf_cur_lsn      fdb     0
rf_bytes_left   fdb     0
rf_skip_blks    fcb     0
rf_seg_lsn      fdb     0
rf_seg_count    fdb     0

;----------------------------------------------------------------------
; k_WriteFile (1-329): Writes memory to sectors in r6 track/sector table.
; Inputs: r6 = track/sector table (terminated by track 0), r7 = data ptr.
;----------------------------------------------------------------------
k_WriteFile     pshs    u
                ldu     <r6             ; table pointer
                ldy     <r7             ; data pointer
wf_loop         lda     ,u+             ; track
                beq     wf_last
                sta     <r1L
                ldb     ,u+             ; sector
                stb     <r1H
                sty     <r4             ; buffer pointer
                lbsr    k_WriteBlock
                bcs     wf_err
                leay    256,y
                bra     wf_loop

wf_last         ldb     ,u              ; byte count in last sector
                beq     wf_ok
                ; Write last block from Y
                sty     <r4
                lbsr    k_WriteBlock
                bcs     wf_err

wf_ok           ldx     #0
                andcc   #~CC_C
                puls    u,pc

wf_err          puls    u,pc

;----------------------------------------------------------------------
; k_SaveFile (1-330): Saves file to disk.
; Inputs: r9 = pointer to fileHeader (or r0 parameter block).
;----------------------------------------------------------------------
k_SaveFile      pshs    u
                ; Copy fileHeader from r9 to fileHeader buffer
                ldx     <r9
                ldy     #fileHeader
                ldb     #0
sf_cp_hdr       lda     ,x+
                sta     ,y+
                decb
                bne     sf_cp_hdr

                ; Calculate file size in bytes
                ldd     fileHeader+O_GHEND_ADDR
                subd    fileHeader+O_GHST_ADDR
                addd    #$FE
                std     <r2

                ; Allocate blocks for file: 2 header sectors + data sectors
                addd    #512+255
                tfr     a,b
                clra                    ; D = total 256-byte blocks needed
                std     sf_total_blks

                ldx     #fileTrScTab
                stx     <r6
                lda     #1
                sta     <r3L            ; track 1
                clr     <r3H            ; sector 0
                lbsr    k_BlkAlloc
                bcs     sf_err

                ; Write Block 1 (file header)
                ldd     fileTrScTab+2   ; block 1 (track, sector)
                std     <r1
                ldx     #fileHeader
                stx     <r4
                lbsr    k_PutBlock
                bcs     sf_err

                ; Write file data
                ldx     #fileTrScTab+4
                stx     <r6
                ldx     fileHeader+O_GHST_ADDR
                stx     <r7
                lbsr    k_WriteFile
                bcs     sf_err

                ; Create directory entry
                lbsr    k_SetGDirEntry
                bcs     sf_err

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

sf_err          puls    u,pc

sf_total_blks   fdb     0

;----------------------------------------------------------------------
; k_SetGDirEntry (1-331): Writes dirEntryBuf to disk.
;----------------------------------------------------------------------
k_SetGDirEntry  pshs    u
                lbsr    k_GetFreeDirBlk
                bcs     sgde_err
                ; r5 points to directory entry slot in diskBlkBuf
                ldx     <r5
                ldy     #dirEntryBuf
                ldb     #30
sgde_cp         lda     ,y+
                sta     ,x+
                decb
                bne     sgde_cp

                ; Write directory sector back to disk
                ldx     #diskBlkBuf
                stx     <r4
                lbsr    k_PutBlock
                bcs     sgde_err

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

sgde_err        puls    u,pc

;----------------------------------------------------------------------
; k_BldGDirEntry (1-332): Formats dirEntryBuf from fileHeader.
;----------------------------------------------------------------------
k_BldGDirEntry  pshs    u
                ldx     #dirEntryBuf
                ldb     #30
bgde_clr        clr     ,x+
                decb
                bne     bgde_clr

                lda     #$82            ; CBM PRG
                sta     dirEntryBuf+OFF_CFILE_TYPE

                ; Copy name from fileHeader + O_GHFNAME
                ldx     #fileHeader+O_GHFNAME
                ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
bgde_cp_nm      lda     ,x+
                sta     ,y+
                decb
                bne     bgde_cp_nm

                lda     fileHeader+O_GHSTR_TYPE
                sta     dirEntryBuf+OFF_GSTRUC_TYPE
                lda     fileHeader+O_GHGEOS_TYPE
                sta     dirEntryBuf+OFF_GFILE_TYPE

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

;----------------------------------------------------------------------
; k_GetFreeDirBlk (1-333): Finds a free 32-byte slot in root directory.
; Returns r1 = (track, sector) of directory block, r5 = slot pointer in diskBlkBuf.
;----------------------------------------------------------------------
k_GetFreeDirBlk pshs    u
                ldd     rbf_root_fd
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     gfdb_err

                ldd     rbf_scratch+RBF_FD_SEG+1
                std     <r1             ; directory sector LSN
                lbsr    f_lsn_to_geos
                sta     <r1L
                stb     <r1H

                ldx     #diskBlkBuf
                stx     <r4
                lbsr    k_GetBlock
                bcs     gfdb_err

                ; Scan for slot with byte 0 == 0
                ldy     #0
gfdb_lp         lda     diskBlkBuf,y
                beq     gfdb_found
                leay    RBF_DIR_ENT,y
                cmpy    #256
                blo     gfdb_lp

                ; Directory full
                ldx     #DIR_FULL
                ldb     #DIR_FULL
                orcc    #CC_C
                puls    u,pc

gfdb_found      leax    diskBlkBuf,y
                stx     <r5
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

gfdb_err        puls    u,pc

;----------------------------------------------------------------------
; k_DeleteFile / k_FastDelFile (1-334, 1-335): Deletes file by name at r0.
;----------------------------------------------------------------------
k_DeleteFile
k_FastDelFile   pshs    u
                ldx     <r0
                stx     <r6
                lbsr    k_FindFile
                bcs     df_err

                ; Re-read directory sector to mark entry empty
                ldd     f_cur_dir_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     df_err

                clra
                ldb     f_cur_dir_off
                ldx     #diskBlkBuf
                leax    d,x
                clr     ,x              ; set first byte to 0 = empty
                ldd     f_cur_dir_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_write_lsn
                bcs     df_err

                ; Free blocks if GEOS file
                ldx     #dirEntryBuf
                stx     <r9
                lbsr    k_FreeFile

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

df_err          puls    u,pc

;----------------------------------------------------------------------
; k_FreeFile (1-336): Frees blocks associated with directory entry at r9.
;----------------------------------------------------------------------
k_FreeFile      pshs    u
                ldu     <r9
                ; Free data sectors from segment 0
                ldd     rbf_scratch+RBF_FD_SEG+3
                beq     ff_no_seg
                std     ff_del_cnt
                ldd     rbf_scratch+RBF_FD_SEG+1
                std     ff_del_lsn
ff_del_lp       ldd     ff_del_lsn
                lbsr    f_lsn_to_geos
                sta     <r6L
                stb     <r6H
                lbsr    k_FreeBlock
                ldd     ff_del_lsn
                addd    #1
                std     ff_del_lsn
                ldd     ff_del_cnt
                subd    #1
                std     ff_del_cnt
                bne     ff_del_lp

ff_no_seg       ; Free header block if present
                lda     OFF_GHDR_PTR,u
                beq     ff_no_hdr
                sta     <r6L
                ldb     OFF_GHDR_PTR+1,u
                stb     <r6H
                lbsr    k_FreeBlock

ff_no_hdr       ; Free FD block
                lda     OFF_DE_TR_SC,u
                beq     ff_done_free
                sta     <r6L
                ldb     OFF_DE_TR_SC+1,u
                stb     <r6H
                lbsr    k_FreeBlock

ff_done_free    ldx     #0
                andcc   #~CC_C
                puls    u,pc

ff_del_cnt      fdb     0
ff_del_lsn      fdb     0

;----------------------------------------------------------------------
; k_RenameFile (1-337): Renames file r6 to new name at r0.
;----------------------------------------------------------------------
k_RenameFile    pshs    u
                lbsr    k_FindFile
                bcs     rn_err

                ; Update name in directory sector
                ldd     f_cur_dir_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     rn_err

                clra
                ldb     f_cur_dir_off
                ldy     #diskBlkBuf
                leay    d,y             ; Y -> directory entry name
                ldx     <r0             ; new name
                ldb     #28
rn_cp           lda     ,x+
                beq     rn_last
                sta     ,y+
                decb
                bne     rn_cp
rn_last         lda     -1,y
                ora     #$80            ; bit 7 on last char
                sta     -1,y

                ldd     f_cur_dir_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_write_lsn
                bcs     rn_err

                ; If GEOS file, also update name in Block 0 container
                tst     f_is_geos
                beq     rn_ok
                ldd     rbf_scratch+RBF_FD_SEG+1 ; block 0 LSN
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     rn_ok
                ldx     <r0             ; new name
                ldy     #diskBlkBuf+GEO_HDR_OFF+3
                ldb     #16
rn_gcp          lda     ,x+
                beq     rn_gpad
                sta     ,y+
                decb
                bne     rn_gcp
                bra     rn_gwr
rn_gpad         lda     #$A0
                sta     ,y+
                decb
                bne     rn_gpad
rn_gwr          ldd     rbf_scratch+RBF_FD_SEG+1
                ldx     #diskBlkBuf
                lbsr    rbf_write_lsn

rn_ok           ldx     #0
                andcc   #~CC_C
                puls    u,pc

rn_err          puls    u,pc

;----------------------------------------------------------------------
; VLIR File Operations
;----------------------------------------------------------------------

; k_OpenRecordFile (1-338): Opens VLIR file whose name is in r0.
k_OpenRecordFile
                pshs    u
                ldx     <r0
                stx     <r6
                lbsr    k_FindFile
                lbcs    orf_err

                ; Check structure type == VLIR (1)
                lda     dirEntryBuf+OFF_GSTRUC_TYPE
                cmpa    #VLIR
                lbne    orf_notvlir

                ldd     rbf_scratch+RBF_FD_SEG+1 ; base LSN of file
                std     f_vlir_base

                ; Read Block 2 into rbf_scratch
                addd    #2              ; Block 2 LSN
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                lbcs    orf_err

                ldd     f_cur_fd
                std     f_vlir_fd
                lda     #$FF
                sta     f_vlir_open
                clr     curRecord
                clr     fileWritten
                clr     usedRecords

                ; Initialize fileHeader with 0, $FF then zeroes
                ldx     #fileHeader
                clr     ,x+
                lda     #$FF
                sta     ,x+
                clra
                ldb     #254
orf_clr         sta     ,x+
                decb
                bne     orf_clr

                ; Translate up to 64 records from Block 2
                ; Each RBF entry is 4 bytes: 2B rel block (LE), 2B length
                ldy     #0              ; record index = 0
orf_tr_lp       tfr     y,d
                lslb
                rola
                lslb
                rola                    ; D = Y * 4 (offset in rbf_scratch)
                ldx     #rbf_scratch
                leax    d,x
                ; Rel block is little-endian on disk: 1,x is high, ,x is low
                lda     1,x
                ldb     ,x              ; D = 16-bit relative block number
                std     orf_tmp
                beq     orf_empty_rec

                ; Record has data: compute LSN
                ldd     orf_tmp
                addd    f_vlir_base
                lbsr    f_lsn_to_geos   ; A = track, B = sector
                pshs    a,b
                tfr     y,d
                lslb
                rola
                addd    #2              ; offset = 2 + 2*Y in fileHeader
                ldx     #fileHeader
                leax    d,x
                puls    a,b
                sta     ,x
                stb     1,x

                ; Update usedRecords to Y + 1
                tfr     y,d
                incb
                stb     usedRecords

orf_empty_rec   leay    1,y
                cmpy    #64
                blo     orf_tr_lp

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

orf_notvlir     ldx     #STRUCT_MISMAT
                ldb     #STRUCT_MISMAT
                orcc    #CC_C
orf_err         puls    u,pc

f_vlir_base     fdb     0
orf_tmp         fdb     0

; k_CloseRecordFile (1-339): Closes currently open VLIR file.
k_CloseRecordFile
                pshs    u
                tst     f_vlir_open
                beq     crf_notopen

                tst     fileWritten
                beq     crf_done

                ; Flush VLIR record table back to disk
                lbsr    k_UpdateRecordFile
                bcs     crf_err

crf_done        clr     f_vlir_open
                clr     fileWritten
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

crf_notopen     ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
crf_err         puls    u,pc

; k_UpdateRecordFile (1-340): Flushes VLIR record table to disk.
k_UpdateRecordFile
                pshs    u
                tst     f_vlir_open
                beq     urf_notopen

                ; Re-read FD to get Block 2 LSN
                ldd     f_vlir_fd
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     urf_err

                ldd     rbf_scratch+RBF_FD_SEG+1
                addd    #2              ; Block 2 LSN
                ldx     #fileHeader
                lbsr    rbf_write_lsn
                bcs     urf_err

                clr     fileWritten
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

urf_notopen     ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
urf_err         puls    u,pc

; k_PointRecord (1-341): Sets current record pointer to A (0..126).
k_PointRecord   tst     f_vlir_open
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

; k_NextRecord / k_PreviousRecord (1-342, 1-343)
k_NextRecord    lda     curRecord
                inca
                lbra    k_PointRecord

k_PreviousRecord
                lda     curRecord
                beq     pr_invrec
                deca
                lbra    k_PointRecord

; k_ReadRecord (1-344): Reads current record into r7 up to r2 bytes.
k_ReadRecord    pshs    u
                tst     f_vlir_open
                beq     rr_notopen

                lda     curRecord
                lsla
                adda    #2
                ldx     #fileHeader
                leax    a,x
                lda     ,x
                beq     rr_null
                sta     <r1L
                ldb     1,x
                stb     <r1H

                lbsr    k_ReadFile
                puls    u,pc

rr_null         ldx     #NULL
                andcc   #~CC_C
                puls    u,pc

rr_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
                puls    u,pc

; k_WriteRecord (1-345): Writes r2 bytes from r7 into current record.
k_WriteRecord   pshs    u
                tst     f_vlir_open
                beq     wr_notopen

                ; Mark file modified
                lda     #$FF
                sta     fileWritten

                ; Allocate blocks for record
                ldd     <r2
                addd    #255
                tfr     a,b
                clra
                std     wr_blks

                ldx     #fileTrScTab
                stx     <r6
                lda     #1
                sta     <r3L
                clr     <r3H
                lbsr    k_BlkAlloc
                bcs     wr_err

                ; Record first block in fileHeader
                lda     curRecord
                lsla
                ldx     #fileHeader
                leax    a,x
                lda     fileTrScTab
                sta     ,x
                lda     fileTrScTab+1
                sta     1,x

                ; Write data
                ldx     #fileTrScTab
                stx     <r6
                lbsr    k_WriteFile
                puls    u,pc

wr_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
wr_err          puls    u,pc

wr_blks         fdb     0

; k_DeleteRecord (1-346): Deletes current record.
k_DeleteRecord  pshs    u
                tst     f_vlir_open
                beq     dr_notopen

                lda     curRecord
                lsla
                ldx     #fileHeader
                leax    a,x
                clr     ,x
                clr     1,x
                lda     #$FF
                sta     fileWritten

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

dr_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
                puls    u,pc

; k_InsertRecord (1-347): Shifts records from curRecord up by 1.
k_InsertRecord  pshs    u
                tst     f_vlir_open
                beq     ir_notopen

                lda     #$FF
                sta     fileWritten

                ; Shift records from 125 down to curRecord
                ldb     #125
ir_sh_lp        cmpb    curRecord
                blo     ir_clr_cur
                tfr     b,a
                lsla
                ldx     #fileHeader
                leax    a,x
                ldd     ,x
                std     2,x
                decb
                bra     ir_sh_lp

ir_clr_cur      lda     curRecord
                lsla
                ldx     #fileHeader
                leax    a,x
                clr     ,x
                clr     1,x

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

ir_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
                puls    u,pc

; k_AppendRecord (1-348): Appends record after last record.
k_AppendRecord  pshs    u
                tst     f_vlir_open
                beq     ar_notopen

                ; Find first empty record
                ldb     #0
ar_lp           tfr     b,a
                lsla
                ldx     #fileHeader
                leax    a,x
                lda     ,x
                ora     1,x
                beq     ar_found
                incb
                cmpb    #127
                blo     ar_lp

                ldx     #BFR_OVERFLOW
                ldb     #BFR_OVERFLOW
                orcc    #CC_C
                puls    u,pc

ar_found        stb     curRecord
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

ar_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
                puls    u,pc

;----------------------------------------------------------------------
; Application Loaders & Exec
;----------------------------------------------------------------------

; k_GetFile (1-349): Loads and starts/executes file by name at r6.
k_GetFile       pshs    u
                lbsr    k_FindFile
                bcs     gf_err

                ldx     #dirEntryBuf
                stx     <r9
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #DESK_ACC
                beq     gf_da
                cmpa    #APPLICATION
                beq     gf_app
                cmpa    #AUTO_EXEC
                beq     gf_app
                puls    u
                lbra    k_LdFile

gf_da           puls    u
                lbra    k_LdDeskAcc

gf_app          puls    u
                lbra    k_LdApplic

gf_err          puls    u,pc

; k_LdFile (1-350): Loads file into memory.
k_LdFile        pshs    u
                lbsr    k_GetFHdrInfo
                bcs     lf_err

                ; If VLIR, read first record
                lda     fileHeader+O_GHSTR_TYPE
                cmpa    #VLIR
                bne     lf_seq
                ; Read record table to get record 0
                ldd     fileTrScTab+2   ; block 2
                std     <r1
                ldx     #diskBlkBuf
                stx     <r4
                lbsr    k_GetBlock
                bcs     lf_err
                lda     diskBlkBuf
                sta     <r1L
                ldb     diskBlkBuf+1
                stb     <r1H

lf_seq          ldd     #$FFFF          ; read whole file
                std     <r2
                lbsr    k_ReadFile
                puls    u,pc

lf_err          puls    u,pc

; k_LdApplic (1-351): Loads application and runs it.
k_LdApplic      lbsr    k_LdFile
                bcs     la_err
                lda     fileHeader+O_GHST_VEC+1
                ldb     fileHeader+O_GHST_VEC
                std     <r7
                lbra    k_StartAppl
la_err          rts

; k_StartAppl (1-352): Prepares machine and jumps to application start at r7.
k_StartAppl     orcc    #CC_I|CC_F      ; mask interrupts during re-init
                lds     #STACK_TOP      ; reset system stack
                clra
                tfr     a,dp            ; direct page = 0
                lbsr    k_UseSystemFont
                andcc   #~CC_I          ; enable IRQ
                ldx     <r7
                jmp     ,x              ; start application!

; k_LdDeskAcc (1-353): Loads desk accessory.
k_LdDeskAcc     lbsr    k_LdFile
                bcs     lda_err
                lda     fileHeader+O_GHST_VEC+1
                ldb     fileHeader+O_GHST_VEC
                std     <r7
                ldx     <r7
                jsr     ,x              ; call DA
                ldx     #0
                andcc   #~CC_C
                rts
lda_err         rts

; k_RstrAppl (1-354): Restores application after DA closes.
k_RstrAppl      lbsr    k_UseSystemFont
                ldx     #0
                andcc   #~CC_C
                rts

; k_EnterDeskTop (1-355): Returns to DeskTop application.
k_EnterDeskTop  lds     #STACK_TOP
                leax    s_desktop_nm,pcr
                stx     <r6
                lbsr    k_FindFile
                bcs     edt_notfound
                lbra    k_LdApplic

edt_notfound    ; If DeskTop not found, warm restart Kernal
                lbra    k_warm

s_desktop_nm    fcc     "DESK TOP"
                fcb     0

;----------------------------------------------------------------------
; Stream / Chain Helpers
;----------------------------------------------------------------------

; k_FollowChain (1-356): Resolves block chain from r1 into r3 buffer.
k_FollowChain   pshs    u
                ldx     <r3             ; buffer destination
                ldd     <r1
                sta     ,x+
                stb     ,x+
                clr     ,x              ; terminate
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

; k_ReadByte (1-357): Reads single byte from current file stream.
; Returns byte in A, Carry clear; Carry set on EOF.
k_ReadByte      ldd     f_byte_left
                beq     rb_eof
                subd    #1
                std     f_byte_left
                ldx     f_byte_ptr
                lda     ,x+
                stx     f_byte_ptr
                andcc   #~CC_C
                rts

rb_eof          ldx     #BFR_OVERFLOW
                orcc    #CC_C
                rts
