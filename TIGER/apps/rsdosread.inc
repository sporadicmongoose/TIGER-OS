; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; rsdos.asm - reading RS-DOS disks (2026-11-02: files from
; outside GEOS shown as their own system's; RS-DOS is "very rudimentary"
; and easy to recognise). Read-only for now: listing, finding, free space.
;
; An RS-DOS disk: 35 tracks, one side, 18 sectors. Track 17 holds the
; file allocation table (sector 2: one byte per 2304-byte granule, 68 of
; them: $FF free, 0-67 the next granule, $C0+n the last, n sectors used)
; and the directory (sectors 3-11: 72 entries of 32 bytes: name 8, ext 3,
; type 0 BASIC / 1 data / 2 machine language / 3 text, ASCII flag $FF,
; first granule, bytes in the last sector; first byte 0 deleted, $FF end).
;
; rbf_mount takes a disk whose LSN 0 is not an RBF descriptor as RS-DOS
; (rs_fs); OpenDisk checks its table (rs_check). Entries come back as
; FindFile's do: type NOT_GEOS, CBM type $83, OFF_GSTRUC_TYPE = the RS-DOS
; type (+$80 when ASCII), the size in sectors. Writes are refused
; (WR_PR_ON, in rbf_write_lsn) until RS-DOS writing exists.
;----------------------------------------------------------------------
RS_FATLSN       equ     17*18+1         ; track 17, sector 2
RS_DIRLSN       equ     17*18+2         ; track 17, sectors 3-11
RS_GRANS        equ     68
RS_NENT         equ     72

; rs_check: the allocation table into rs_fat, checked. Carry set, X =
; the error (INCOMPATIBLE: not an RS-DOS disk either).
rs_check        ldd     #RS_FATLSN
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     rsc_x
                ldx     #diskBlkBuf
                ldy     #rs_fat
rsc_l           lda     ,x+
                sta     ,y+
                cmpa    #$FF            ; free
                beq     rsc_n
                cmpa    #RS_GRANS       ; the next granule
                blo     rsc_n
                cmpa    #$C0            ; the last: $C0-$C9
                blo     rsc_bad
                cmpa    #$C9
                bhi     rsc_bad
rsc_n           cmpy    #rs_fat+RS_GRANS
                blo     rsc_l
                ldx     #0
                andcc   #~CC_C
rsc_x           rts
rsc_bad         ldx     #INCOMPATIBLE
                orcc    #CC_C
                rts

; rs_free (CalcBlksFree): r4 = free sectors, r3 = the disk's total
rs_free         ldx     #rs_fat
                ldd     #0
                std     <r4
rsf_l           lda     ,x+
                cmpa    #$FF
                bne     rsf_n
                ldd     <r4
                addd    #9
                std     <r4
rsf_n           cmpx    #rs_fat+RS_GRANS
                blo     rsf_l
                ldd     #RS_GRANS*9
                std     <r3
                ldx     #0
                andcc   #~CC_C
                rts

; rs_first / rs_next (Get1stDirEntry / GetNxtDirEntry): r5 = dirEntryBuf
; and Y = 0, or Y = $FF at the end; carry set on a disk error
rs_first        bsr     rs_check
                bcs     rsc_x
                clr     rs_ix
rs_next         lda     rs_ix
                cmpa    #RS_NENT
                lbhs    rsn_end
                lsra                    ; its sector
                lsra
                lsra
                tfr     a,b
                clra
                addd    #RS_DIRLSN
                std     rs_lsn
                ldx     #diskBlkBuf
                lbsr    rbf_read_lsn
                bcs     rsc_x
                lda     rs_ix           ; its place in the sector
                anda    #7
                ldb     #32
                mul
                ldx     #diskBlkBuf
                abx
                inc     rs_ix
                lda     ,x
                beq     rs_next         ; deleted
                cmpa    #$FF
                lbeq    rsn_end         ; the end
                stx     rs_ent
                ldy     #dirEntryBuf
                ldb     #30
rsn_c           clr     ,y+
                decb
                bne     rsn_c
                lda     #$83
                sta     dirEntryBuf+OFF_CFILE_TYPE
                lda     11,x            ; the type, +$80 when ASCII
                anda    #3
                tst     12,x
                beq     rsn_t
                ora     #$80
rsn_t           sta     dirEntryBuf+OFF_GSTRUC_TYPE
                ldy     #dirEntryBuf+OFF_FNAME ; "NAME.EXT", spaces trimmed
                ldb     #8
                bsr     rs_cp
                lda     8,x
                cmpa    #' '
                beq     rsn_p           ; no extension
                lda     #'.
                sta     ,y+
                leax    8,x
                ldb     #3
                bsr     rs_cp
rsn_p           lda     #$A0            ; padded as GEOS pads names
rsn_pl          cmpy    #dirEntryBuf+OFF_FNAME+16
                bhs     rsn_tr
                sta     ,y+
                bra     rsn_pl
rsn_tr          ldd     rs_lsn          ; track/sector: its directory sector
                lbsr    f_lsn_to_geos
                sta     dirEntryBuf+OFF_DE_TR_SC
                stb     dirEntryBuf+OFF_DE_TR_SC+1
                ldx     rs_ent          ; the size: its granules' chain
                ldb     13,x
                ldy     #0
                lda     #RS_GRANS       ; (a damaged chain ends anyway)
                sta     rs_g
rsz_l           cmpb    #RS_GRANS
                bhs     rsz_x
                ldx     #rs_fat
                lda     b,x
                cmpa    #$C0
                bhs     rsz_last
                cmpa    #RS_GRANS
                bhs     rsz_x
                leay    9,y
                tfr     a,b
                dec     rs_g
                bne     rsz_l
                bra     rsz_x
rsz_last        anda    #$1F
                leay    a,y
rsz_x           sty     dirEntryBuf+OFF_SIZE
                ldd     #dirEntryBuf
                std     <r5
                ldy     #0
                ldx     #0
                andcc   #~CC_C
                rts
rsn_end         ldy     #$FF
                ldx     #0
                andcc   #~CC_C
                rts

; B characters from X to Y, trailing spaces dropped; X kept
rs_cp           pshs    x
                pshs    y
rcp_l           lda     ,x+
                sta     ,y+
                decb
                bne     rcp_l
rcp_t           cmpy    ,s
                bls     rcp_x
                lda     -1,y
                cmpa    #' '
                bne     rcp_x
                leay    -1,y
                bra     rcp_t
rcp_x           leas    2,s
                puls    x,pc

; rs_find (FindFile): r6 = the name. dirEntryBuf, r5 and r1 as FindFile's;
; carry set, X = FILE_NOT_FOUND if none
rs_find         lbsr    rs_first
rsfd_l          bcs     rsfd_x
                cmpy    #0
                bne     rsfd_no
                ldx     <r6
                ldy     #dirEntryBuf+OFF_FNAME
rsfd_c          lda     ,x+
                beq     rsfd_e          ; the name's end: the entry's too?
                cmpa    ,y+
                bne     rsfd_n
                cmpy    #dirEntryBuf+OFF_FNAME+16
                blo     rsfd_c
                tst     ,x
                beq     rsfd_ok
                bra     rsfd_n
rsfd_e          cmpy    #dirEntryBuf+OFF_FNAME+16
                beq     rsfd_ok
                lda     ,y
                cmpa    #$A0
                beq     rsfd_ok
rsfd_n          lbsr    rs_next
                bra     rsfd_l
rsfd_ok         lda     dirEntryBuf+OFF_DE_TR_SC
                sta     <r1L
                lda     dirEntryBuf+OFF_DE_TR_SC+1
                sta     <r1H
                ldx     #0
                andcc   #~CC_C
rsfd_x          rts
rsfd_no         ldx     #FILE_NOT_FOUND
                orcc    #CC_C
                rts

; rs_ro: carry set, X = WR_PR_ON, if the mounted disk is RS-DOS (the calls
; that change a disk refuse before they start)
rs_ro           tst     rs_fs
                beq     rsr_x
                ldx     #WR_PR_ON
                orcc    #CC_C
                rts
rsr_x           andcc   #~CC_C
                rts

rs_fs           fcb     0               ; the mounted disk is RS-DOS
rs_ix           fcb     0
rs_g            fcb     0
rs_lsn          fdb     0
rs_ent          fdb     0
rs_fat          zmb     RS_GRANS
s_rsdos         fcs     "RS-DOS"
