; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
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
; Format details: TIGER/docs/geos-on-rbf.md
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
                bcs     ff_ret
ff_rbf          lbsr    sp_get          ; (0.554) the search path, resolved
                ldd     rbf_dir         ; the current folder first
                lbsr    ff_dir
                bcc     ff_ret
                cmpx    #FILE_NOT_FOUND
                bne     ff_ret
                clr     sp_i            ; then the path: System, its
ff_pl           ldb     sp_i            ;   Libraries, Drivers and Fonts,
                cmpb    #SP_N           ;   USER, Applications, USER's
                bhs     ff_pnf          ;   Applications, the folders USER/
                inc     sp_i            ;   .profile names (
                lslb                    ;   2026-11-09: the order built in,
                ldx     #ffs_tab         ;   the own path after it)
                ldd     b,x
                beq     ff_pl
                cmpd    rbf_dir
                beq     ff_pl
                lbsr    ff_dir
                bcs     ff_pe
                lda     dirEntryBuf+OFF_GFILE_TYPE ; (a folder on the path is
                cmpa    #FOLDER         ;   passed over: System/Fonts is not
                beq     ff_pl           ;   the Fonts accessory)
                andcc   #~CC_C
                bra     ff_ret
ff_pe
                cmpx    #FILE_NOT_FOUND
                beq     ff_pl
                bra     ff_ret
ff_pnf          ldd     #s_fsys         ; (System, while the path is being
                tst     sp_busy         ;   found, or when it could not be)
                bne     ff_pp
                ldx     ffs_tab
                bne     ff_root
ff_pp
                bsr     ff_path
ff_ret          puls    u,pc
ff_root         ldd     rbf_root_fd     ; (0.577) last, the disk's top folder:
                bsr     ff_pfd          ;   a runtime disk keeps its program
                puls    u,pc            ;   there, and with a USER folder on
                                        ;   it the program was not found
ff_path         bsr     ff_sub          ; D = a root folder's name: r6 in it
                bcs     ff_nf2
ff_pfd          cmpd    rbf_dir         ; (not the folder already looked at)
                beq     ff_nf2
                lbra    ff_dir
ff_nf2          ldx     #FILE_NOT_FOUND
                orcc    #CC_C
                rts

; ff_sub: D = a folder's name: its FD LSN (D) if the root holds it; carry
; set if not (r6 kept)
ff_sub          ldx     rbf_root_fd
ff_in           pshs    x               ; X = a folder's FD (D the name): in
                ldx     <r6             ;   that folder instead
                stx     ff_sv
                std     <r6
                puls    d
                lbsr    ff_dir
                ldy     ff_sv           ; (X: the error, if any)
                sty     <r6
                bcs     ffs_x
                ldd     f_cur_fd
ffs_x           rts
ff_sv           fdb     0
s_fsys          fcn     "System"
s_fapp          fcn     "Applications"
s_fusr          fcn     "USER"

; sp_get (0.554): the search path's folders as FD LSNs (0: none), found
; once for each disk (DD.DSK) and drive by File Tools' routine 3 (apps/
; filetools.asm: System, its Libraries, Drivers and Fonts, USER,
; Applications, USER's Applications, and on the system drive the folders
; USER/.profile names). Not while it is being found (File Tools itself is
; loaded through FindFile: the current folder and System then)
SP_N            equ     10
; (2026-12-29) Two are kept, the one in use in ffs_tab and another drive's
; (sp_alt), the system drive's always: it was made again at each change of the
; drive, by File Tools, 19 pages. With a floppy's window on a stock 64K there
; was no room for them, the system's path stayed empty, and the UI Library was
; not found (no window frame). sp_drv = $FF: neither holds any more
sp_is           lda     curDrive        ; Z set: ffs_tab is this disk's
                cmpa    sp_drv
                bne     spi_x
                ldd     curDirHead+RBF_DD_DSK
                cmpd    sp_id
spi_x           rts
sp_xch          pshs    u               ; the two change places
                ldx     #ffs_tab
                ldu     #sp_alt
                ldb     #SP_N
spx_l           pshs    b
                ldd     ,x
                pshs    d
                ldd     ,u
                std     ,x++
                puls    d
                std     ,u++
                puls    b
                decb
                bne     spx_l
                ldx     sp_id
                ldd     sp_aid
                std     sp_id
                stx     sp_aid
                lda     sp_drv
                ldb     sp_adrv
                stb     sp_drv
                sta     sp_adrv
                puls    u,pc
sp_get          tst     sp_busy
                lbne    spg_x
                bsr     sp_is
                lbeq    spg_x
                lda     sp_drv
                inca
                bne     spg_o
                                        ; (neither: the other one as well)
                deca
                sta     sp_adrv
                bra     spg_n
spg_o           bsr     sp_xch
                bsr     sp_is
                lbeq    spg_x
                lda     sp_drv          ; (the system's stays, the other goes)
                cmpa    sysDrv
                bne     spg_n
                bsr     sp_xch
spg_n           lda     curDrive
                sta     sp_drv
                ldd     curDirHead+RBF_DD_DSK
                std     sp_id
                ldx     #ffs_tab
                ldb     #SP_N*2
spg_c           clr     ,x+
                decb
                bne     spg_c
                inc     sp_busy
                pshs    u
                ldx     tk_cur          ; (0.564) this can come inside a
                ldu     mdl_d           ;   module's load (md_load's FindFile
                ldy     mdl_cd          ;   on another drive): that load's
                ldb     tkIx            ;   module, folder and drive and the
                lda     mdl_drv         ;   call it is for are kept across
                pshs    d,x,y,u         ;   this one (File Copy's MakeSubDir
                bsr     sp_bld          ;   on a hard drive jumped wild)
                tst     ft_busy         ; (2026-12-22: not from under a File
                bne     spg_k           ;   Tools call: MakeDir's entry write
                ldx     #ft_desc        ;   built the path, freed File Tools
                lbsr    md_free         ;   and returned into its next copy,
                                        ;   which emptied a HyFS volume)
                ; (no File Tools otherwise, as on a launch disk: System
                ;   alone; its pages back at once: kept, they left too
                ;   little for a desk accessory beside the deskTop)
spg_k           puls    d,x,y,u
                sta     mdl_drv
                stb     tkIx
                stx     tk_cur
                sty     mdl_cd
                stu     mdl_d
                puls    u
                clr     sp_busy
spg_x           rts
sp_bld          leas    -2,s            ; (as if from a jump-table entry)
                pshs    d,x,y,u
                ldb     #3*3
                lbra    ftg_ix
sp_busy         fcb     0
sp_drv          fcb     $FF
sp_id           fdb     0
sp_adrv         fcb     $FF
sp_aid          fdb     0
sp_alt          zmb     SP_N*2
sp_i            fcb     0

; ff_dir: D = a folder's FD LSN: the entry named r6 in it (as FindFile)
ff_dir          ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     ff_err

                ; each of its segments: start LSN and sector count
                ldx     #rbf_scratch+RBF_FD_SEG
ff_seg          stx     f_scan_seg      ; (2026-12-26: all of them; only the
                ldd     1,x             ;   first was searched, so a folder
                std     f_scan_lsn      ;   that had grown hid its later files)
                ldx     3,x
                beq     ff_notfound
                stx     f_scan_left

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
                ldx     f_scan_lsn
                leax    1,x
                stx     f_scan_lsn
                ldx     f_scan_left
                leax    -1,x
                stx     f_scan_left
                bne     ff_sec_loop
                ldx     f_scan_seg
                leax    5,x
                cmpx    #rbf_scratch+256-5
                bls     ff_seg

ff_notfound     ldx     #FILE_NOT_FOUND
                ldb     #FILE_NOT_FOUND
                orcc    #CC_C
ff_err          rts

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

                lbsr    f_hdrp          ; OFF_GHDR_PTR = block 1 (the header)

                lbra    ff_done

; Non-GEOS plain RBF file: build synthetic 30-byte entry
ff_plain        clr     f_is_geos
                ldd     #$8100          ; as GetNxtDirEntry: $82 and the
                ldx     diskBlkBuf      ;   module type for an OS-9 module,
                cmpx    #$87CD          ;   $81 for data
                bne     ffp_k
                lda     #$82
                ldb     diskBlkBuf+6
ffp_k           std     gde_k
                ldx     #dirEntryBuf
                ldb     #30
ff_clr_de       clr     ,x+
                decb
                bne     ff_clr_de

                ldd     gde_k
                sta     dirEntryBuf+OFF_CFILE_TYPE
                stb     dirEntryBuf+OFF_GSTRUC_TYPE
                tst     rbf_scratch+RBF_FD_ATT ; an RBF directory: a FOLDER
                bpl     ff_pl1
                lda     #FOLDER
                sta     dirEntryBuf+OFF_GFILE_TYPE
ff_pl1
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
                rts

; Temporary variables for directory scan
f_scan_lsn      fdb     0
f_scan_left     fdb     0
f_scan_seg      fdb     0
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
                bsr     f_norm_char_a
                exg     a,b
                bsr     f_norm_char_a
                exg     a,b
                pshs    b
                cmpa    ,s+
                bne     f_cn_fail
                bra     f_cn_lp

f_cn_last       anda    #$7F            ; strip bit 7
                bsr     f_norm_char_a
                exg     a,b
                bsr     f_norm_char_a
                exg     a,b
                pshs    b
                cmpa    ,s+
                bne     f_cn_fail

                ; At end of RBF name: next char of GEOS name should be null or $A0
                ldb     ,x
                beq     f_cn_match
                cmpb    #$A0
                beq     f_cn_match
                cmpb    #' '            ; spaces: padding only if nothing but
                bne     f_cn_16         ;   padding follows ("Clock" matched
f_cn_sp         tfr     x,d             ;   "Clock Info": 0.6)
                subd    ,s
                cmpd    #16
                bhs     f_cn_match
                ldb     ,x+
                beq     f_cn_match
                cmpb    #$A0
                beq     f_cn_match
                cmpb    #' '
                beq     f_cn_sp
                bra     f_cn_fail
f_cn_16         tfr     x,d             ; else only a full 16-character GEOS
                subd    ,s              ;   name may end here: "." must not
                cmpd    #16             ;   match ".swap", nor "Letter"
                bhs     f_cn_match      ;   "Letters" (it did: a prefix match)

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

; f_hdrp (2026-12-27): rbf_scratch = a GEOS file's descriptor: where its
; header, block 1, is, into dirEntryBuf. It is the next sector only if the
; first segment has two or more; else it is the second segment's first (the
; sector taken was another file's: its header was read, and freed)
f_hdrp          ldd     rbf_scratch+RBF_FD_SEG+1
                addd    #1
                ldx     rbf_scratch+RBF_FD_SEG+3
                leax    -1,x
                bne     fhp_1
                ldd     rbf_scratch+RBF_FD_SEG+6
fhp_1           bsr     f_lsn_to_geos
                sta     dirEntryBuf+OFF_GHDR_PTR
                stb     dirEntryBuf+OFF_GHDR_PTR+1
                rts

; Convert GEOS logical track (A) / sector (B) to 16-bit LSN in D
f_geos_to_lsn   deca                    ; LSN = (track - 1) * 256 + sector
                rts

;----------------------------------------------------------------------
; k_FindFTypes (1-326): File Tools' routine 11 since 0.600 (room in the
; Kernal for the library window): apps/filetools.asm.
;----------------------------------------------------------------------
k_FindFTypes    pshs    x               ; (the search path found first, here:
                lbsr    rbf_mount       ;   finding it lets File Tools go, so
                bcs     kft_e           ;   not from inside File Tools)
                lbsr    sp_get
                puls    x
                leas    -2,s
                pshs    d,x,y,u
                ldb     #11*3
                lbra    ftg_ix
kft_e           leas    2,s
                rts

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
                bsr     f_geos_to_lsn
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
                pshs    x,y,u
                ; If partial last sector, read into diskBlkBuf first
                ; (whatever the LSN: a partial sector read straight to the
                ; destination would write past the bytes asked for)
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
rf_rec_lp       ldd     rf_cur_lsn      ; (each time: D held the count after
                pshs    x,u             ;   the first, 2026-11-03)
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
                pshs    y,u             ; (WriteBlock uses both)
                lbsr    k_WriteBlock
                puls    y,u
                bcs     wf_err
                leay    256,y
                bra     wf_loop

wf_last         ldb     ,u              ; byte count in last sector
                beq     wf_ok
                ; Write last block from Y
                sty     <r4
                lbsr    k_WriteBlock
                bcs     wf_err

wf_ok           ldd     f_cur_fd        ; the file's "changed" date: now
                bsr     f_stamp         ;   (2026-11-01: the clock
                ldx     #0              ;   on files)
                andcc   #~CC_C
                puls    u,pc

wf_err          puls    u,pc

; f_stamp: D = a descriptor's LSN (0: none): FD.DAT set to the clock's date
; and time. Errors are ignored (the data is written already).
f_stamp         cmpd    #0
                beq     fst_x
                pshs    d
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     fst_e
                ldx     #rbf_scratch+RBF_FD_DAT
                lbsr    md_date
                puls    d
                ldx     #rbf_scratch
                lbra    rbf_write_lsn
fst_e           puls    d
fst_x           rts

;----------------------------------------------------------------------
; k_SaveFile (1-330), k_SetGDirEntry (1-331): File Tools' routine 13 since
; 2026-12-28 (A = 1, 0), which HyFS's writer is loaded for. r7, r2 = the
; data, for the pages lent (drivers/hyborrow.asm).
;----------------------------------------------------------------------
k_SaveFile      ldx     <r9
                ldd     O_GHST_ADDR,x
                std     <r7
                ldd     O_GHEND_ADDR,x
                subd    <r7
                std     <r2
                lda     #1
                fcb     $21             ; (brn: over the clra)
k_SetGDirEntry  clra
                leas    -2,s
                pshs    d,x,y,u
                ldb     #13*3
                lbra    ftg_ix

;----------------------------------------------------------------------
; k_BldGDirEntry (1-332), k_GetFreeDirBlk (1-333): File Tools' routines 14
; and 15 since 0.600 (room in the Kernal for the window libraries).
;----------------------------------------------------------------------
k_BldGDirEntry  leas    -2,s
                pshs    d,x,y,u
                ldb     #14*3
                lbra    ftg_ix
k_GetFreeDirBlk leas    -2,s
                pshs    d,x,y,u
                ldb     #15*3
                lbra    ftg_ix

;----------------------------------------------------------------------
; k_DeleteFile / k_FastDelFile (1-334, 1-335), k_FreeFile (1-336): File
; Tools' routines 9 and 10 since 0.598 (room in the Kernal for fonts in
; extended RAM, kernal/fontx.asm): apps/filetools.asm.
;----------------------------------------------------------------------
k_DeleteFile
k_FastDelFile   leas    -2,s
                pshs    d,x,y,u
                ldb     #9*3
                lbra    ftg_ix
k_FreeFile      leas    -2,s
                pshs    d,x,y,u
                ldb     #10*3
                lbra    ftg_ix

;----------------------------------------------------------------------
; k_RenameFile (1-337): Renames file r6 to new name at r0.
;----------------------------------------------------------------------
k_RenameFile    leas    -2,s            ; (0.544) File Tools' routine 2, to
                pshs    d,x,y,u         ;   make room for the per-drive
                ldb     #2*3            ;   drivers
                lbra    ftg_ix

;----------------------------------------------------------------------
; VLIR File Operations
;----------------------------------------------------------------------

; (2026-12-28: opening, pointing, reading: dirs.asm)
;----------------------------------------------------------------------
; Record files on RBF, read and written (0.579; TigerWRITE saves a page:
; docs/geos-on-rbf.md). A record is whole sectors in a row; the file may
; be in several segments (it grows by a run of sectors at its end when a
; record no longer fits where it is). The record table (blocks 2-3 of
; the file: a block number in the file and a length, 4 bytes a record)
; is read and written a sector at a time, with each call; fileHeader
; keeps the index GEOS programs expect (each record's first sector).
;----------------------------------------------------------------------
; D = a block of the file whose descriptor is in rbf_scratch -> D = its
; sector; carry set: past the file's end
vr_map          ldx     #rbf_scratch+RBF_FD_SEG
vm_l            ldu     3,x
                beq     vm_no
                cmpd    3,x
                blo     vm_y
                subd    3,x
                leax    5,x
                cmpx    #rbf_scratch+RBF_FD_SEG+48*5
                blo     vm_l
vm_no           ldx     #INV_RECORD
                orcc    #CC_C
                rts
vm_y            addd    1,x
                andcc   #~CC_C
                rts
; the open file's descriptor into rbf_scratch, the current record's
; table sector into diskBlkBuf (its sector vr_tl): vr_rel, vr_len from
; its entry
vr_ent          ldd     f_vlir_fd
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     vre_x
                ldd     #2
                tst     curRecord
                bpl     vre_1           ; (0-126: bit 6 = the second sector)
vre_1           lda     curRecord
                cmpa    #64
                blo     vre_2
                incb
vre_2           clra
                bsr     vr_map
                bcs     vre_x
                std     vr_tl
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     vre_x
                bsr     vr_ep
                lda     1,x
                ldb     ,x
                std     vr_rel
                lda     3,x
                ldb     2,x
                std     vr_len
                andcc   #~CC_C
vre_x           rts
vr_ep           ldb     curRecord       ; X = the record's entry in diskBlkBuf
                andb    #63
                lslb
                lslb
                ldx     #diskBlkBuf
                abx
                rts

; k_WriteRecord (1-345): File Tools' routine 7 (0.579: written for RBF)
k_WriteRecord   leas    -2,s
                pshs    d,x,y,u
                ldb     #7*3
                lbra    ftg_ix
vr_tl           fdb     0               ; the record's table sector
vr_rel          fdb     0               ; its block in the file
vr_len          fdb     0               ; its length
vr_lsn          fdb     0
vr_l0           fdb     0
vr_n            fdb     0
vr_ob           fcb     0
vr_nb           fcb     0
vr_rs           fdb     0

; DeleteRecord, InsertRecord, AppendRecord (1-346..348): File Tools'
; routines 4-6 since 0.554 (room for the search path)
k_DeleteRecord  leas    -2,s
                pshs    d,x,y,u
                ldb     #4*3
                lbra    ftg_ix
k_InsertRecord  leas    -2,s
                pshs    d,x,y,u
                ldb     #5*3
                lbra    ftg_ix
k_AppendRecord  leas    -2,s
                pshs    d,x,y,u
                ldb     #6*3
                lbra    ftg_ix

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
                bra     k_LdFile

gf_da           puls    u
                lbra    k_LdDeskAcc

gf_app          puls    u
                bra     k_LdApplic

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
; A TIGER application is an OS-9 program module (coding rules 7-9): the
; file's data starts with the $87CD sync marker. It is read into pages from
; the memory manager, wherever they are, and started at its M$Exec entry
; with appBase = its first byte, so the offsets in its tables resolve.
; Any other file loads at its header's load address and starts at the
; header's start vector, as in GEOS.
k_LdApplic      lbsr    k_GetFHdrInfo   ; r1 = first data block
                lbcs    la_err
                ldd     <r1
                std     la_r1
                ldx     #la_hdr         ; peek at the first bytes
                stx     <r7
                ldd     #M_PRGSIZE      ; (through its data size)
                std     <r2
                lbsr    k_ReadFile
                lbcs    la_err
                ldd     la_hdr+M_ID
                cmpd    #M_SYNC
                lbne    la_geos
                lda     dt_h            ; (2026-12-27) no deskTop in memory:
                inca                    ;   nothing left at the pool's bottom,
                bne     la_sz           ;   which split it under the one read
                lbsr    lda_fu
la_sz           ldd     la_hdr+M_SIZE   ; pages = (size + data + 255) / 256:
                addd    la_hdr+M_MEM    ;   the data memory it asks for
                addd    #255            ;   follows it (as OS-9's)
                tfr     a,b
                stb     la_pages
                bsr     la_pg           ; A = handle. The running app (the
                bcc     la_got          ;   deskTop) stays until the new
                ldx     #ui_desc        ; (0.681, from the applications side) no room:
                lbsr    md_free         ;   the UI Library goes first, as for a
                bsr     la_pg           ;   module (it never calls the program;
                bcc     la_got          ;   read again when next used)
                lbsr    dt_evict        ;   one is in. No room: the resident
                bcs     la_mem          ;   deskTop goes, then try again
                bsr     la_pg
                lbcs    la_nomem
la_got          sta     la_new          ;   one is in, so a failed load
                lbsr    mm_lock         ;   returns to it. X = base
                bcs     la_free
                stx     la_base
                stx     <r7
                ldd     la_r1
                std     <r1
                ldd     la_hdr+M_SIZE
                std     <r2
                lbsr    k_ReadFile
                bcs     la_free
                ldx     la_base
                lbsr    md_valid        ; Y = entry, as an address
                bcs     la_bad
                lda     app_h           ; now the old app's pages go, unless
                cmpa    #$FF            ;   it is the deskTop: that stays in
                beq     la_none         ;   memory while there is room, so
                cmpa    dt_h            ;   EnterDeskTop need not read it
                beq     la_none         ;   again (2026-11-01)
                lbsr    mm_dispose
la_none         lda     la_new
                sta     app_h
                tst     edt_ld          ; loading the deskTop itself: its
                beq     la_nd           ;   pages are kept from now on
                sta     dt_h
                clr     edt_ld
                ldd     la_r1           ; (2026-12-28: its file, for its code
                std     dt_r1           ;   when it is started in memory)
la_nd
                ldd     la_base
                std     appBase
                sty     <r7
                lbsr    vm_gone         ; (2026-12-28: the program before it
                lbra    k_StartAppl     ;   ran from banks: the deskTop)
la_bad          ldx     #STRUCT_MISMAT  ; not a sound module after all
                bra     la_fail
; (2026-12-29) la_pages for the program: the highest run there is, so what is
; free stays in one piece below it for the libraries it calls (Window Test on
; a stock 64K: 43 pages free, in pieces of 22, 7 and 14). The deskTop itself at
; the bottom: it stays under the programs it starts
la_pg           ldb     la_pages
                tst     edt_ld
                lbeq    mm_newtop
                lbra    mm_new
la_mem          ldx     #NO_MEMORY      ; (2026-12-29: INSUFF_SPACE is a full disk)
                orcc    #CC_C
                rts
la_free         ldx     #NO_MEMORY
la_fail         pshs    x
                lda     la_new
                lbsr    mm_dispose
                puls    x
                lda     app_h           ; (2026-12-28: the deskTop went for it:
                inca                    ;   nothing to return to)
                beq     la_nomem
                orcc    #CC_C
la_err          rts
la_geos         lda     app_h           ; a GEOS-style file: its own address,
                cmpa    #$FF            ;   which may be where the running
                beq     la_g1           ;   app (the deskTop) is, so that
                lbsr    mm_dispose      ;   goes first; a failed load then
                lda     #$FF            ;   has nothing to return to and
                sta     app_h           ;   goes back to the deskTop
la_g1           bsr     dt_evict        ; (the resident deskTop too)
                ldd     #0
                std     appBase
                lbsr    k_LdFile
                lbcs    la_say
                lda     fileHeader+O_GHST_VEC+1
                ldb     fileHeader+O_GHST_VEC
                std     <r7
                lbra    k_StartAppl

; no room even without the deskTop: the deskTop's pages are gone, so the
; deskTop must be read again, after a box that says why (2026-12-29: it went
; back without a word). X = the error; the program's name on the stack, as the
; box's module is read over the folder's entry
la_nomem        ldx     #NO_MEMORY      ; (the deskTop itself: its own box,
                tst     edt_ld          ;   edt_notfound)
                bne     la_ec
la_say          lds     #STACK_TOP-17
                lbsr    sc_off          ; (its tasks: their code is gone)
                ldy     <r9
                leay    OFF_FNAME,y
                leau    ,s
                ldb     #16
las_l           lda     ,y+
                sta     ,u+
                decb
                bne     las_l
                clr     ,u
                leay    ,s
                jsr     ErrorBox
                lbra    k_EnterDeskTop
la_ec           orcc    #CC_C
                rts

; dt_evict: the resident deskTop's pages go (or, none, TigerDraw's;
; carry set if there were
; none). If it was the running app, nothing runs now: callers either load
; another app or go to EnterDeskTop.
dt_evict        lda     dt_h
                cmpa    #$FF
                beq     dte_no
                lbsr    mm_dispose
                cmpa    app_h
                bne     dte_1
                ldb     #$FF
                stb     app_h
                ldd     #0              ; (0.568) its recoverVector goes
                std     recoverVector   ;   with it (a desk accessory's box
                tst     VM_SHARE+9      ; (2026-12-28; cd_d) its code's pieces and
                bne     dte_1           ;   what brings them in too, unless an
                lbsr    vm_gone         ;   accessory runs from banks as well
dte_1           lda     #$FF            ;   would call into freed pages)
                sta     dt_h
                andcc   #~CC_C
                rts
dte_no                                  ; (2026-12-21: td_evict, md_load's too)
td_evict        tst     vidFull         ; (2026-12-22: not while a full-screen
                bne     dte_n2          ;   mode is on: its state is there)
                tst     td_busy         ; (2026-12-26: nor while it runs: its
                bne     dte_n2          ;   DM_FULL loads Video and GIME Video,
                                        ;   which were read in over it)
                lda     td_desc+MD_H    ; (2026-12-20) no deskTop: TigerDraw's
                cmpa    #WL_H           ;   pages, if it is in the pool (it is
                bhs     dte_n2          ;   kept there until room is wanted;
                ldx     #td_desc        ;   loaded again at the next box)
                lbsr    md_free
                ldx     #dc_desc        ; (2026-12-28: "Display Calls", its other
                lbsr    md_free         ;   half, with it)
                andcc   #~CC_C
                rts
dte_n2          orcc    #CC_C
                rts
td_busy         fcb     0               ; (2026-12-26) the Display Manager is
                                        ;   in a call that loads (DM_FULL)

dt_h            fcb     $FF             ; the resident deskTop's pages
edt_ld          fcb     0               ; EnterDeskTop is loading it
la_pages        fcb     0
la_r1           fdb     0
dt_r1           fdb     0
la_base         fdb     0
la_new          fcb     $FF             ; the module being loaded
app_h           fcb     $FF             ; the running app's pages, $FF none

; k_StartAppl (1-352): Prepares machine and jumps to application start at r7.
k_StartAppl     orcc    #CC_I|CC_F      ; mask interrupts during re-init
                lds     #STACK_TOP      ; reset system stack
                clra
                tfr     a,dp            ; direct page = 0
                lbsr    k_UseSystemFont
                lbsr    sv_reset        ; nothing saved under (0.525)
                ldx     #0              ; (0.578) a clean environment, as
                stx     appMain         ;   GEOS's: the program before (the
                stx     keyVector       ;   deskTop, still in memory) left
                stx     inputVector     ;   its hooks, menus and icons on,
                stx     mouseFaultVec   ;   and its clock and drive icons
                stx     otherPressVec   ;   were drawn over the new program
                stx     StringFaultVec
                stx     recoverVector
                stx     textTo          ;   (text on the screen)
                ldx     ffs_tab         ; (2026-12-29: no path found: no room for
                bne     sta_1           ;   File Tools then, or no system disk:
                lda     #$FF            ;   looked for again)
                sta     sp_drv
sta_1
                clr     NumTimers
                lda     <mouseOn
                anda    #~(SET_MENUON|SET_ICONSON)
                sta     <mouseOn
                andcc   #~CC_I          ; enable IRQ
                ldx     #MainLoop       ; as GEOS: the program's start-up
                pshs    x               ;   ends with RTS, into MainLoop
                ldx     <r7
                jmp     ,x              ; start application!

; k_LdDeskAcc (1-353): Loads desk accessory.
; A TIGER desk accessory is an OS-9 program module, like an app: it is read
; into pages of its own, so the running application stays where it is. The
; application's state is saved (vectors, font, pointer, icons, screen
; choice, processes, pattern, appBase), the accessory drawn on the front
; screen only (the back keeps the application's picture) and run by the
; MainLoop; it ends with RstrAppl, which gives its pages back, restores all
; that, recovers the whole screen from the back and returns from
; LdDeskAcc (as GEOS: the caller carries on after the call). A GEOS-style
; file (not a module) loads at its header's address and is called.
; File Tools' pages and the UI Library's back
lda_fu          ldx     #ft_desc
                lbsr    md_free
                ldx     #ui_desc
                lbra    md_free
k_LdDeskAcc     sts     da_sp           ; RstrAppl returns from here
                lbsr    k_GetFHdrInfo   ; r9: its directory entry
                lbcs    lda_err
                ldd     <r1
                std     la_r1
                ldx     #la_hdr
                stx     <r7
                ldd     #M_PRGSIZE      ; (through its data size)
                std     <r2
                lbsr    k_ReadFile
                lbcs    lda_err
                ldd     la_hdr+M_ID
                cmpd    #M_SYNC
                lbne    lda_geos
                ldd     la_hdr+M_SIZE   ; module + its data memory
                addd    la_hdr+M_MEM
                addd    #255
                tfr     a,b
                clr     da_evdt
                pshs    b
                bsr     lda_fu          ; (0.644) File Tools (the deskTop's)
                                        ;   and the UI Library let go first: the
                                        ;   accessory then sits low, beside the
                                        ;   deskTop, with room above it for what
                                        ;   it loads; not above them in the
                                        ;   pool's middle, where it split the
                                        ;   room a library it loads needs (the
                                        ;   Speech Library: 52 pages in a run;
                                        ;   2026-11-15). The UI is
                                        ;   read again when next used.
                ldb     ,s
                lbsr    lda_new         ; (0.608: kernal.asm)
                bcc     lda_got
                lda     dt_h            ; no room: the deskTop, if it is the
                cmpa    #$FF            ;   one running, goes (and is read
                beq     lda_td          ;   again when the accessory ends:
                cmpa    app_h           ;   2026-11-02, no room
                bne     lda_td          ;   for the Calculator). 2026-12-29: idle
                                        ;   under a program, it just goes
                inc     da_evdt
lda_td          lbsr    dt_evict        ; (2026-12-27: with no deskTop, an idle
                bcs     lda_nm          ;   Display Manager)
                ldb     ,s
                lbsr    mm_newtop
                bcc     lda_got
lda_nm          leas    1,s
                lbra    lda_none
lda_got         leas    1,s
                sta     da_h
                lbsr    mm_lock
                lbcs    lda_free
                stx     da_base
                stx     <r7
                ldd     la_r1
                std     <r1
                ldd     la_hdr+M_SIZE
                std     <r2
                lbsr    k_ReadFile
                lbcs    lda_free
                ldx     da_base
                lbsr    md_valid        ; Y = its entry
                lbcs    lda_free
                sty     da_entry
                ldd     -8,y            ; (0.699) "TM": its window any size,
                cmpd    #$544D          ;   for a MOOH or CoCo 3 only: not
                bne     lda_mo          ;   started on a stock CoCo 2 (not
                tst     mmuKind         ;   enough memory)
                lbeq    lda_free
lda_mo
                ldx     #appMain        ; save the application's state
                ldu     #da_sv_vec
                ldb     #16
                lbsr    db_copy
                ldx     #baselineOffset
                ldu     #da_sv_font
                ldb     #16
                lbsr    db_copy
                lda     <mouseOn
                sta     da_sv_mon
                ldd     iconTab
                std     da_sv_itab
                lda     <dispBufferOn
                sta     da_sv_dbo
                ldd     <curPattern
                std     da_sv_pat
                lda     iconSelFlag
                sta     da_sv_isf
                lda     NumTimers
                sta     da_sv_nt
                ldd     appBase
                std     da_sv_base
                ldx     #v0             ; its stream and window registers
                ldu     #da_sv_vreg     ;   (TIGER's, beside r0-r15)
                ldb     #12
                lbsr    db_copy
                ldx     #0              ; a clean environment
                stx     appMain
                stx     keyVector
                stx     inputVector
                stx     mouseFaultVec
                stx     otherPressVec
                stx     StringFaultVec
                clr     NumTimers
                lda     <mouseOn
                anda    #~(SET_MENUON|SET_ICONSON)
                sta     <mouseOn
                lbsr    sv_full         ; the screen kept (0.525: the save-
                ldx     da_entry        ;   under area, extended RAM, or
                ldd     -8,x            ;   the program redraws it); 0.532:
                andb    #$DF            ; ("Tw": see below)
                cmpd    #$5457          ;   "TW" before its start: only its
                beq     lda_tw          ;   window (fcb bottom, top; fdb
                cmpd    #$544D          ;   left, right, the shadow in it);
                bne     lda_sv          ;   (0.699) "TM": the same, for a
lda_tw          ldd     -6,x            ;   MOOH or CoCo 3 only (lda_mo)
                std     <r2
                ldd     -4,x
                std     <r3
                ldd     -2,x
                std     <r4
                lda     #$40            ; (0.535: its window may use the pool)
                ldb     -7,x            ; (2026-12-27: "Tw", an accessory in
                bitb    #$20            ;   banks: not when the program can
                beq     lda_p           ;   redraw; its code needs the pool)
                ldx     recoverVector
                beq     lda_p
                lda     #$20            ; (2026-12-28: on the drive it may)
                fcb     $21             ; (brn: over the clra)
lda_sv          clra
lda_p           lbsr    sv_push
                lbsr    k_UseSystemFont
                clr     <currentMode
                ldd     da_base
                std     appBase
                ldx     da_entry
                jsr     ,x              ; its start: draws, sets its vectors
                jmp     MainLoop
lda_free        lda     da_h
                lbsr    mm_dispose
                lda     #$FF
                sta     da_h
lda_none        tst     da_evdt         ; the deskTop was let go: there is
                lbne    k_EnterDeskTop  ;   nothing to return to but it, anew
                ldx     #NO_MEMORY
                orcc    #CC_C
lda_err         rts
lda_geos        lbsr    k_LdFile        ; GEOS-style: its own address
                bcs     lda_err
                lda     fileHeader+O_GHST_VEC+1
                ldb     fileHeader+O_GHST_VEC
                tfr     d,x
                jsr     ,x
                ldx     #0
                andcc   #~CC_C
                rts

; k_RstrAppl (1-354): the desk accessory is done: back to the application
k_RstrAppl      lda     da_h
                cmpa    #$FF
                lbeq    ra_none
                lbsr    mm_dispose      ; its pages
                lda     #$FF
                sta     da_h
                ldx     #pe_desc        ; (0.541) and the modules only an
                lbsr    md_free         ;   accessory loads, so the next one
                ldx     #sp_desc        ;   has room without the deskTop
                lbsr    md_free         ;   going (Panels, Sprites, Speech)
                ldx     #ps_desc
                lbsr    md_free
                tst     da_evdt         ; the deskTop made room for it: read
                beq     ra_1            ;   the deskTop again
                clr     da_evdt
                lbra    k_EnterDeskTop
ra_1
                ldd     da_sv_base      ; the application's state again
                std     appBase
                ldx     #da_sv_vreg
                ldu     #v0
                ldb     #12
                lbsr    db_copy
                ldx     #da_sv_vec
                ldu     #appMain
                ldb     #16
                lbsr    db_copy
                ldx     #da_sv_font
                ldu     #baselineOffset
                ldb     #16
                lbsr    db_copy
                ldd     da_sv_itab
                std     iconTab
                lda     da_sv_dbo
                sta     <dispBufferOn
                ldd     da_sv_pat
                std     <curPattern
                lda     da_sv_isf
                sta     iconSelFlag
                lda     da_sv_nt
                sta     NumTimers
                bsr     sv_full         ; its picture back (sv_pop)
                lbsr    sv_pop
                lda     da_sv_mon       ; menus and icons back on
                sta     <mouseOn
                bita    #SET_MENUON     ; a menu bar is drawn on the front
                beq     ra_nm           ;   screen only: draw it again
                lbsr    k_ReDoMenu
ra_nm           lds     da_sp           ; return from LdDeskAcc
                ldx     #0
                andcc   #~CC_C
                rts
; r2-r4: the whole screen
sv_full         clr     <r2L
                lda     <scrYMax
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     <scrXMax
                std     <r4
                rts
ra_none         lbsr    k_UseSystemFont
                ldx     #0
                andcc   #~CC_C
                rts

da_sp           fdb     0
da_h            fcb     $FF             ; the accessory's pages, $FF none
da_evdt         fcb     0               ; the deskTop was evicted for it
da_base         fdb     0
da_entry        fdb     0
da_sv_mon       fcb     0
da_sv_itab      fdb     0
da_sv_dbo       fcb     0
da_sv_pat       fdb     0
da_sv_isf       fcb     0
da_sv_nt        fcb     0
da_sv_base      fdb     0

; k_EnterDeskTop (1-355): Returns to DeskTop application. Also how the
; Kernal starts: the deskTop is an ordinary application module, the file
; "DESK TOP" on the system disk. If it is not there (a data disk in the
; drive, or a single-drive user who swapped disks), ask for the system
; disk and try again, as GEOS does.
k_EnterDeskTop  lds     #STACK_TOP
                lbsr    sc_off          ; its tasks, while their code is there
                lda     app_h           ; the app is finished: give its pages
                cmpa    #$FF            ;   back (not the deskTop's), and the
                beq     edt_nb          ;   Kernal's own tables are absolute
                cmpa    dt_h            ;   again
                beq     edt_nb
                lbsr    mm_dispose
edt_nb          lbsr    tk_unload       ; its virtual memory, the video driver
                lbsr    sv_reset
                lda     #$FF
                sta     app_h
                ldd     #0
                std     appBase
                lda     dt_h            ; still in memory: start it there,
                cmpa    #$FF            ;   no disk (2026-11-01)
                beq     edt_try
                lbsr    mm_lock         ; X = its pages
                bcs     edt_gone
                pshs    x
                lbsr    md_valid        ; still a sound module? Y = entry
                puls    x
                bcs     edt_gone
                lda     dt_h
                sta     app_h
                stx     appBase
                sty     <r7
                ldd     dt_r1           ; (2026-12-28) its code is in its file
                std     la_r1
                lda     sysDrv
                lbsr    k_SetDevice
                lbra    k_StartAppl
edt_gone        lbsr    dt_evict        ; damaged: read it again
                ldd     #0
                std     appBase
edt_try         lbsr    as_load         ; an Autostart program first (0.523)
                lda     td_desc+MD_H    ; (2026-12-29) the Display Manager, idle in
                lbsr    mm_ent          ;   the pool's middle (it came in while an
                bcs     edt_t1          ;   accessory had the top), goes: the deskTop
                ldd     ,u              ;   and its code frames would lie round it
                pshs    b               ;   and leave the UI Library no room (no
                adda    ,s+             ;   window frames after Verify). At the top
                tfr     a,b             ;   the page above it is in use
                lbsr    mm_pg_test
                bne     edt_t1
                lbsr    td_evict
edt_t1
                lda     sysDrv          ; from the system drive (0.546)
                lbsr    k_SetDevice
                lda     #1
                sta     edt_ld
                leax    s_desktop_nm,pcr
                stx     <r6
                lbsr    k_GetFile       ; returns only if it failed
edt_notfound    lds     #STACK_TOP
                stx     edt_er          ; (2026-12-27: which box, below)
                ldd     #0
                std     appBase
                clr     <dlg_on
                orcc    #CC_C           ; pointer where it is
                ldd     <mouseXPos
                std     <r11
                ldb     <mouseYPos
                clra
                tfr     d,y
                lbsr    k_StartMouseMode
                leax    dlg_sysdisk,pcr
                ldd     edt_er          ; no room is not a missing disk
                cmpd    #NO_MEMORY
                bne     edt_dl
                leax    dlg_nomem,pcr
edt_dl          stx     <r0
                lbsr    k_DoDlgBox
                lbsr    k_OpenDisk      ; the disk may have changed
                bra     edt_try

dlg_sysdisk     fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_sysd1
                fcb     DBTXTSTR,16,38
                fdb     s_sysd2
                fcb     OK,16,70
                fcb     0
dlg_nomem       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_nomem1
                fcb     DBTXTSTR,16,38
                fdb     s_nomem2
                fcb     OK,16,70
                fcb     0
s_nomem1        fcb     BOLDON
                fcc     "Not enough memory"
                fcb     PLAINTEXT,0
s_nomem2        fcn     "to load the deskTop."
edt_er          fdb     0
s_sysd1         fcb     BOLDON
                fcc     "Please insert the"
                fcb     PLAINTEXT,0
s_sysd2         fcn     "TIGER system disk."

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

;----------------------------------------------------------------------
; MakeDir (TIGER): r0 = a name (zero-terminated, up to 28): a folder in
; the current directory - an RBF directory: its descriptor (attributes
; $BF, owner 0, dated by the clock) and 4 sectors, the first holding "."
; (itself) and ".." (the current directory). Carry set, X = the error
; (NAME_EXISTS, DIR_FULL, INSUFF_SPACE, a disk error).
;----------------------------------------------------------------------
; tk_init (start-up): no Toolkit loaded, then virtual memory's state
tk_init         lda     #$FF
                sta     tk_desc+MD_H
                ldx     #kd_tab         ; (0.656: the rest in one loop)
tki_l           sta     ,x
                leax    6,x
                cmpx    #kd_end
                blo     tki_l
                clr     fn_buf
                clr     fn_buf+1
                clr     xc_on           ; (and no disk cache until xc_start)
                lbra    vm_init
; tk_unload (EnterDeskTop): the Toolkit's pages back, then the others'
tk_unload       ldx     #0              ; (0.701) the ambient sound stops
                lbsr    am_set
                lda     fh_desc+MD_H    ; (2026-12-29: the program's open files
                inca                    ;   closed first)
                beq     tku_h
                jsr     k_TTYCall
                fcb     FH_END
tku_h           ldu     #tku_tab        ; the libraries in the pool
tku_l           ldx     ,u++
                beq     tku_t
                pshs    u
                lbsr    md_free
                puls    u
                bra     tku_l
; (2026-12-29: the Math and the Draw Library too: on a stock 64K they kept
; their 16 pages under the deskTop)
tku_tab         fdb     tk_desc,gs_desc,ft_desc,ui_desc,io_desc,pr_desc,hw_desc
                fdb     ma_desc,dw_desc,fh_desc,tt_desc,wm_desc,cb_desc,0
tku_t
                tst     <t_fblk         ; (0.952: a font in extended RAM: the
                beq     tku_s           ;   system font again)
                lbsr    k_UseSystemFont
tku_s           lda     sn_desc+MD_H    ; (0.599: the Sound Library's: the
                cmpa    #$FF            ;   cartridge quiet first)
                beq     tku_n
                jsr     k_IOCall
                fcb     $C3
                ldx     #sn_desc
                lbsr    md_free
tku_n           ldx     #fn_desc        ; (0.951: the Font Library's, and the
                lbsr    md_free         ;   fonts it holds)
                ldx     fn_buf
                beq     tku_f
                ldb     fn_pg
                lbsr    mm_rel
                clr     fn_buf
                clr     fn_buf+1
tku_f           lda     vm_desc+MD_H    ; (2026-12-27: before the window's go: on
                inca                    ;   a MOOH or Color Computer 3 it was
                beq     tku_w           ;   skipped, the handles never freed)
                lbsr    k_vmrst         ; its vm_reset: frames freed
tku_w           lbsr    wl_release      ; (0.600: the window's pages back)
                ldx     #pe_desc
                lbsr    md_free
                ldx     #sp_desc
                lbsr    md_free
                ldx     #ps_desc
                lbsr    md_free
                lbra    md_unload_all

                include "hw_beep.asm"
                include "hw_blank.asm"

; (0.656) the modules' descriptors side by side: tk_init sets them all
; not loaded in one loop (the Toolkit's is in toolstub.asm); gs_desc: the
; Text Box module, GetString (out of the Toolkit: on a MOOH beside
; TigerWRITE the Toolkit's 12 pages did not fit, the Text Box's 2 do)
kd_tab
ft_desc         fcb     $FF,WL_A
                fdb     s_ftmod
                fdb     0
ui_desc         fcb     $FF,WL_B
                fdb     s_uimod
                fdb     0
pe_desc         fcb     $FF,1
                fdb     s_pemod
                fdb     0
sp_desc         fcb     $FF,1
                fdb     s_spmod
                fdb     0
ps_desc         fcb     $FF,1
                fdb     s_psmod
                fdb     0
io_desc         fcb     $FF,WL_A
                fdb     s_iomod
                fdb     0
fn_desc         fcb     $FF,WL_A
                fdb     s_fnmod
                fdb     0
sn_desc         fcb     $FF,$E1         ; (0.693: block D of its own: $E0+1)
                fdb     s_snmod
                fdb     0
gs_desc         fcb     $FF,1
                fdb     s_gsmod
                fdb     0
hw_desc         fcb     $FF,1           ; (2026-12-22) HyFS Write: File Tools
                fdb     s_hwmod         ;   loads it for a call on a HyFS
                fdb     0               ;   drive and lets it go after
pr_desc         fcb     $FF,1           ; (2026-12-22) Print Library: pool
                fdb     s_prmod
                fdb     0
ma_desc         fcb     $FF,WL_A        ; (2026-12-23) Math Library: the window
                fdb     s_mamod         ;   on a MOOH or Color Computer 3, the
                fdb     0               ;   pool on a stock machine
dw_desc         fcb     $FF,WL_B        ; (2026-12-29) Draw Library: as the Math
                fdb     s_dwmod         ;   Library
                fdb     0
fh_desc         fcb     $FF,$E1         ; (2026-12-29) Handles: files, terminals
                fdb     s_fhmod         ;   and pipes (include/tty.inc, file.inc):
                fdb     0               ;   beside the Sound Library, else the pool
wm_desc         fcb     $FF,1           ; (2026-12-29) Window Manager: pool pages
                fdb     s_wmmod         ;   while the program runs: its windows
                fdb     0               ;   and the vectors' routines are in it
cb_desc         fcb     $FF,$E1         ; (2026-12-29) Clip Library: block D, beside
                fdb     s_cbmod         ;   the Sound Library; else the pool, and let
                fdb     0               ;   go after each call
tt_desc         fcb     $FF,$E1         ; (2026-12-29) Terminal: the terminals'
                fdb     s_ttmod         ;   part of Handles, for programs that
                fdb     0               ;   have one: block D if there is room
kd_end
s_ftmod         fcn     "File Tools"
tk_cur          fdb     0               ; the module being called, then its
                                        ;   routine
ftg_ix          ldx     #ft_desc
                lbra    tkg_d
; (2026-12-15) File Tools' routines running (counted by its ft_main):
; mm_noft never lets it go then (a disk read inside SwapScan loaded a
; module over it on a 64K machine with a hard disk: the stack ran away)
ft_busy         fcb     0

; UICall (TIGER, 0.536): JSR UICall / FCB n, U = the program's UI record:
; the UI Library's routine n (apps/uilib.asm, include/uilib.inc), loaded
; the first time as the Toolkit is; every register as the caller left it
s_uimod         fcn     "UI Library"
; (0.541) a number with bit 7 set: the Panels module's routine (apps/
; panels.asm: settings panels drawn from a table)
s_pemod         fcn     "Panels"
s_spmod         fcn     "Sprites"
s_psmod         fcn     "Speech"
; IOCall (TIGER, 0.570): JSR IOCall / FCB n: the I/O Library's routine n
; (apps/iolib.asm, include/iolib.inc), as UICall is the UI Library's
s_iomod         fcn     "I/O Library"
s_prmod         fcn     "Print Library"
s_mamod         fcn     "Math Library"
s_dwmod         fcn     "Draw Library"
s_wmmod         fcn     "Window Manager"
s_fhmod         fcn     "Handles"
s_ttmod         fcn     "Terminal"
s_cbmod         fcn     "Clip Library"
s_hwmod         fcn     "HyFS Write"
k_IOCall        leas    -2,s
                pshs    d,x,y,u
                ldx     10,s            ; the routine's number, inline
                ldb     ,x+
                stx     10,s
                ldx     #io_desc
                tstb                    ; (0.951) $80-$BF: the Font
                bpl     ioc_p           ;   Library's (apps/fontlib.asm,
                ldx     #fn_desc        ;   include/fontlib.inc); (0.599)
                bitb    #$40            ;   $C0 up: the Sound Library's
                beq     ioc_f           ;   (apps/soundlib.asm,
                ldx     #sn_desc        ;   include/soundlib.inc)
                cmpb    #SN_CLS         ; (0.696) SN_CLOSE, the library in
                lbeq    ioc_c           ;   pool pages: let go after it
ioc_f           andb    #$3F
ioc_g           lbra    tkg_d
ioc_p           cmpb    #96             ; (2026-12-22) 96-125: the Display
                blo     ioc_q           ;   Manager's: "Display Calls", with the
                lda     dc_desc         ;   number as it is (2026-12-29: straight,
                inca                    ;   not through apps/tdraw.asm: with that
                bne     ioc_dc          ;   one's block in the window it didn't
                pshs    b               ;   see a buffer of the caller's in the
                lda     #$FE            ;   caller's block). The first time the
                lbsr    tdk_g2          ;   Display Manager loads it
                puls    b
                lbcs    tkg_e
ioc_dc          ldx     #dc_desc
                bra     ioc_g
ioc_q           cmpb    #64             ; (2026-12-29) 64-95: the Draw Library's
                blo     ioc_q1          ;   (apps/drawlib.asm, include/draw.inc)
                subb    #64
                ldx     #dw_desc
                cmpb    #16             ; (2026-12-29) 80-95: the window
                blo     ioc_g           ;   manager's (apps/winmgr.asm)
                subb    #16
                ldx     #wm_desc
                bra     ioc_g
ioc_q1          cmpb    #42             ; (2026-12-22) 42-57, printing: the
                blo     ioc_g           ;   Print Library's (apps/printer.asm)
                cmpb    #57
                bhi     ioc_cb
                subb    #42
                ldx     #pr_desc
                bra     ioc_g
; (2026-12-29) 58-61: the clipboard's (apps/clipbd.asm, include/clip.inc). In
; the pool it goes again after each call: programs have nothing to let go of
ioc_cb          subb    #58
                stb     cb_ix
                puls    d,x,y,u
                leas    2,s
                bsr     cbc_go
                pshs    cc,d,x,y,u
                ldx     #cb_desc
                lbsr    md_free         ; (in its block: it stays)
                puls    cc,d,x,y,u,pc
cbc_go          leas    -2,s
                pshs    d,x,y,u
                ldb     cb_ix
                ldx     #cb_desc
                bra     ioc_g
cb_ix           fcb     0
; MACall (2026-12-23): JSR MACall / FCB n: the Math Library's routine n,
; tkIx = n (include/mathlib.inc); loaded on the first call, as the I/O
; Library is
k_MACall        leas    -2,s
                pshs    d,x,y,u
                ldu     #ma_desc
mac_go          bsr     mac_n
mac_t           tfr     u,x
                lbra    tkg_d
mac_n           ldx     12,s            ; the routine's number, inline
                ldb     ,x+
                stx     12,s
                rts
; TTYCall (2026-12-29): JSR TTYCall / FCB n: Handles' routine n, the same way.
; Its open files are in it, so it stays until the program ends; FH_END, the
; Kernal's own then, closes them all
FH_END          equ     102
k_TTYCall       leas    -2,s
                pshs    d,x,y,u
                ldu     #fh_desc
                tst     [10,s]          ; 128 up: "Terminal"'s routine n - 128
                bpl     mac_go          ;   (Handles calls it so, and only it)
                ldu     #tt_desc
                bsr     mac_n
                andb    #$7F
                bra     mac_t
; (0.696; the applications' note: Music's file box after a song,
; the Sound Library's 32 pages still held) SN_CLOSE lets the Sound Library
; go when it is in the pool (a stock CoCo 2: read again at the next call;
; in its own block on a MOOH or CoCo 3 it stays)
SN_CLS          equ     $C3
ioc_c           lda     MD_H,x
                lbmi    ioc_f           ; (not loaded, or in its block)
                ldb     #3
                stb     tkIx
                ldd     MD_VEC,x
                std     tk_cur
                puls    d,x,y,u
                leas    2,s
                jsr     [tk_cur]
                pshs    cc,d,x,y,u
                ldx     #sn_desc
                lbsr    md_free
                puls    cc,d,x,y,u,pc
s_fnmod         fcn     "Font Library"
s_snmod         fcn     "Sound Library"
fn_buf          fdb     0               ; its fonts: pool pages (0: none),
fn_pg           fcb     0               ;   how many
k_UICall        leas    -2,s            ; (as if from a Toolkit entry)
                pshs    d,x,y,u
                ldx     10,s            ; the routine's number, inline
                ldb     ,x+
                stx     10,s
                ldx     #ui_desc
                tstb
                bpl     uic_g
                ldx     #pe_desc
                bitb    #$40            ; ($C0 and up: Sprites'; 0.612: $E0
                beq     uic_p           ;   up the Speech Library's)
                ldx     #sp_desc
                bitb    #$20
                beq     uic_p
                ldx     #ps_desc
                andb    #$1F
uic_p           andb    #$3F
uic_g           lbra    tkg_d

; mm_newtop (0.693; the applications' note: Music's file box): as mm_new, B pages, but the highest run
; that is free: a desk accessory at the pool's top (below the drivers), the
; deskTop at its bottom, so what the accessory loads (the Sound Library, the
; File Selector, the UI Library) finds the room between them in one piece.
mm_newtop       pshs    u,x
                stb     mm_want
                ldx     #HANDLE_TAB
                clra
mnt_f           ldb     2,x             ; (MM_H_FLAGS)
                bpl     mnt_g           ; (MM_F_USED: bit 7)
                leax    4,x
                inca
                cmpa    #32             ; (MM_HANDLES)
                blo     mnt_f
mnt_no          puls    x,u
                orcc    #CC_C
                rts
mnt_nm          ldd     #mm_newtop      ; no room: idle code goes, then again
                lbra    fcg_go
mnt_g           sta     mm_hnd
                stx     mm_entp
                lda     mme_2+1         ; the pool's end (a MOOH's: patched)
                suba    mm_want
                bcs     mnt_nm
                sta     mm_start
mnt_t           lda     mm_start        ; a run from mm_start: all free?
                cmpa    mmp_2+1         ; (below the pool's start: none)
                blo     mnt_nm
                ldb     mm_want
mnt_c           pshs    a,b
                tfr     a,b
                lbsr    mm_pg_test
                puls    a,b
                bne     mnt_n
                inca
                decb
                bne     mnt_c
                lda     mm_start        ; taken
                ldb     mm_want
mnt_k           pshs    a,b
                tfr     a,b
                lbsr    mm_pg_use
                puls    a,b
                inca
                decb
                bne     mnt_k
                ldu     mm_entp
                lda     mm_start
                sta     ,u              ; (MM_H_PAGE)
                ldb     mm_want
                stb     1,u             ; (MM_H_COUNT)
                lda     #$80
                sta     2,u
                lda     mm_hnd
                puls    x,u
                andcc   #~CC_C
                rts
mnt_n           dec     mm_start
                bra     mnt_t

k_MakeDir       leas    -2,s            ; (0.535) in the File Tools module
                pshs    d,x,y,u         ;   now, to make room for the UI
                clrb                    ;   (2026-11-08)
                lbra    ftg_ix

; X = 256 bytes: cleared
md_clr          clrb
mdc_l           clr     ,x+
                decb
                bne     mdc_l
                rts
; X = 5 bytes: the OS-9 date and time (years since 1900) from the clock
md_date         lda     year
                adda    #100
                sta     ,x+
                lda     month
                sta     ,x+
                lda     day
                sta     ,x+
                lda     hour
                sta     ,x+
                lda     minutes
                sta     ,x
                rts

; f_put_ent: X = a name, D = its descriptor's LSN: an entry in the current
; directory (GetFreeDirBlk's slot), written. Carry set: the error in X
f_put_ent       std     md_fd
                stx     md_name
                lbsr    k_GetFreeDirBlk
                bcs     fpe_x
                ldx     <r5
                ldb     #RBF_DIR_ENT
fpe_c           clr     ,x+
                decb
                bne     fpe_c
                ldx     md_name
                ldy     <r5
                ldb     #28
fpe_n           lda     ,x+
                beq     fpe_ne
                sta     ,y+
                decb
                bne     fpe_n
fpe_ne          lda     -1,y
                ora     #$80
                sta     -1,y
                ldy     <r5
                ldd     md_fd
                std     RBF_DIR_FD+1,y
                ldd     mv_org          ; MoveFile: the folder it came from,
                std     RBF_DIR_ORG,y   ;   in the entry's spare bytes (GEOS
                clr     mv_org          ;   names end by byte 16): Put Back
                clr     mv_org+1        ;   reads it in .Trash (0.6)
                lda     <r1L
                ldb     <r1H
                lbsr    f_geos_to_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_write_lsn
fpe_x           rts

md_name         fdb     0
md_fd           fdb     0
mv_org          fdb     0               ; MoveFile's origin, for f_put_ent

;----------------------------------------------------------------------
; MoveFile (TIGER): r6 = a name in the current directory, D = a directory's
; FD LSN: its entry moved there (the file itself stays where it is). A
; folder moved gets its ".." pointed at its new place; a folder cannot go
; into itself. Carry set, X = the error (NAME_EXISTS, DIR_FULL, ...).
;----------------------------------------------------------------------
k_MoveFile      leas    -2,s            ; (0.535) File Tools' routine 1
                pshs    d,x,y,u
                ldb     #1*3
                lbra    ftg_ix
mv_to           fdb     0
mv_from         fdb     0
mv_sec          fdb     0
mv_off          fcb     0
mv_t            fdb     0
