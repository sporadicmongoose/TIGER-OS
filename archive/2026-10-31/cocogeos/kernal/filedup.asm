;----------------------------------------------------------------------
; filedup.asm - File duplicate operation for TIGER DeskTop
; Low kernal module ($9800-$BFE0)
;----------------------------------------------------------------------

; dt_duplicate_file: Duplicates file at dt_name_buf to nm_buf.
; Returns carry clear on success, carry set on error.
dt_duplicate_file
                pshs    u,y
                ldx     #dt_name_buf
                stx     <r6
                lbsr    k_FindFile
                lbcs    ddf_err

                ; Read source FD into rbf_scratch
                ldd     f_cur_fd
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                lbcs    ddf_err

                ; Cache file attributes and segment info
                ldd     rbf_scratch+RBF_FD_SIZ+2
                std     ddf_sz
                ldd     rbf_scratch+RBF_FD_SEG+1
                std     ddf_src_lsn
                ldd     rbf_scratch+RBF_FD_SEG+3
                std     ddf_cnt
                lda     f_is_geos
                sta     ddf_is_geos

                ; Allocate 1 sector for new FD
                clr     <r3L
                lbsr    k_SetNextFree
                lbcs    ddf_err
                lda     <r3L
                deca
                ldb     <r3H
                std     ddf_new_fd

                ; Allocate sectors for file data and copy them
                clr     ddf_idx
                clr     ddf_idx+1
ddf_lp          ldd     ddf_idx
                cmpd    ddf_cnt
                bhs     ddf_data_done

                ; Allocate next sector
                lbsr    k_SetNextFree
                lbcs    ddf_err
                lda     <r3L
                deca
                ldb     <r3H
                std     ddf_cur_lsn

                ; If first sector, save start LSN
                ldd     ddf_idx
                bne     ddf_rd
                ldd     ddf_cur_lsn
                std     ddf_new_start

ddf_rd          ; Read source sector: ddf_src_lsn + ddf_idx
                ldd     ddf_src_lsn
                addd    ddf_idx
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                lbcs    ddf_err

                ; If sector 0 of GEOS file, update name in Block 0
                ldd     ddf_idx
                bne     ddf_wr
                tst     ddf_is_geos
                beq     ddf_wr

                ; Update GEOS directory entry name in diskBlkBuf+GEO_HDR_OFF+3
                ldx     #nm_buf
                ldy     #diskBlkBuf+GEO_HDR_OFF+3
                ldb     #16
ddf_gn_lp       lda     ,x+
                beq     ddf_gn_pad
                sta     ,y+
                decb
                bne     ddf_gn_lp
                bra     ddf_wr
ddf_gn_pad      lda     #$A0
                sta     ,y+
                decb
                bne     ddf_gn_pad

ddf_wr          ; Write to new sector: ddf_cur_lsn
                ldd     ddf_cur_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_write_lsn
                lbcs    ddf_err

                ldd     ddf_idx
                addd    #1
                std     ddf_idx
                bra     ddf_lp

ddf_data_done   ; Read source FD into diskBlkBuf to preserve permissions, dates, etc.
                ldd     f_cur_fd
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                lbcs    ddf_err

                ; Update segment start and count
                ldd     ddf_new_start
                std     diskBlkBuf+RBF_FD_SEG+1
                ldd     ddf_cnt
                std     diskBlkBuf+RBF_FD_SEG+3

                ; Write new FD sector to ddf_new_fd
                ldd     ddf_new_fd
                ldx     #diskBlkBuf
                lbsr    rbf_write_lsn
                lbcs    ddf_err

                ; Create entry in root directory
                lbsr    k_GetFreeDirBlk
                lbcs    ddf_err

                ; r5 points to free 32-byte slot in diskBlkBuf
                ldx     <r5
                ldb     #32
ddf_clr_de      clr     ,x+
                decb
                bne     ddf_clr_de

                ; Copy name from nm_buf (up to 28 chars) into slot
                ldx     #nm_buf
                ldy     <r5
                ldb     #28
ddf_cp_nm       lda     ,x+
                beq     ddf_nm_end
                sta     ,y+
                decb
                bne     ddf_cp_nm
ddf_nm_end      lda     -1,y
                ora     #$80            ; bit 7 on last char
                sta     -1,y

                ; Store FD LSN at byte 29..31 (3 bytes BE)
                ldy     <r5
                clr     29,y
                lda     ddf_new_fd
                sta     30,y
                lda     ddf_new_fd+1
                sta     31,y

                ; Write directory sector back to disk
                lda     <r1L
                ldb     <r1H
                lbsr    f_geos_to_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_write_lsn
                lbcs    ddf_err

                ldx     #0
                andcc   #~CC_C
                puls    y,u,pc

ddf_err         orcc    #CC_C
                puls    y,u,pc

ddf_sz          fdb     0
ddf_src_lsn     fdb     0
ddf_cnt         fdb     0
ddf_is_geos     fcb     0
ddf_new_fd      fdb     0
ddf_cur_lsn     fdb     0
ddf_new_start   fdb     0
ddf_idx         fdb     0
