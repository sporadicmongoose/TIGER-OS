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

;----------------------------------------------------------------------
; rbf_mount: reads LSN 0 into curDirHead ($8200) and caches volume metadata.
; Called by OpenDisk and whenever volume state is needed.
;----------------------------------------------------------------------
rbf_mount       pshs    u
                ldd     #0              ; LSN 0 = Identification Sector
                ldx     #curDirHead
                lbsr    rbf_read_lsn
                bcs     rbf_m_err
                ldd     curDirHead+RBF_DD_TOT+1 ; total sectors (low 16 bits)
                std     rbf_total
                ldd     curDirHead+RBF_DD_MAP   ; bitmap bytes
                std     rbf_map_sz
                ldd     curDirHead+RBF_DD_DIR+1 ; root dir FD LSN (low 16 bits)
                std     rbf_root_fd
                ldb     curDirHead+RBF_DD_SPT+1 ; sectors per track
                stb     rbf_spt
                lda     #1
                sta     rbf_mounted
                ldx     #0
                andcc   #~CC_C
                puls    u,pc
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
                leax    curDirHead+RBF_DD_NAM,pcr ; source
                ldb     #16             ; max 16 chars for GEOS disk name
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
                addd    #DrACurDkNm
                std     ,x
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
; CalcBlksFree (1-322): Counts free sectors from RBF allocation bitmap (LSN 1).
; In RBF: 0 = free, 1 = in use.
; Returns free sector count in r4.
;----------------------------------------------------------------------
k_CalcBlksFree  pshs    u,y
                ldd     #1              ; LSN 1 = Allocation Bitmap
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                bcs     cbf_err
                ldd     #0
                std     <r4             ; free count = 0
                ldy     rbf_total       ; total sectors to scan (e.g. 630)
                bne     cbf_has_tot
                ldy     #630
cbf_has_tot     ldx     #0              ; sector index = 0
cbf_lp          cmpx    rbf_total
                bhs     cbf_done
                ; check bit in bitmap: byte = X >> 3, bit = 0x80 >> (X & 7)
                tfr     x,d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; B = byte index
                leau    rbf_scratch,pcr
                leau    b,u
                lda     ,u              ; bitmap byte
                tfr     x,d
                andb    #7              ; bit offset
                leay    cbf_bits,pcr
                lda     b,y             ; bit mask
                bita    ,u              ; test bit: 0 = free, 1 = in use
                bne     cbf_next
                ldd     <r4             ; bit is 0: increment free count
                addd    #1
                std     <r4
cbf_next        leax    1,x
                bra     cbf_lp
cbf_done        ldx     #0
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
snf_start       pshs    d               ; save LSN to check
                ldd     #1              ; read bitmap if not in memory
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                puls    x               ; X = LSN to check
                bcs     snf_err
snf_lp          cmpx    rbf_total
                bhs     snf_full
                ; check if sector X is free (bit is 0)
                tfr     x,d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; D = byte offset in bitmap
                leau    rbf_scratch,pcr
                leau    d,u
                tfr     x,d
                andb    #7
                leay    cbf_bits,pcr
                lda     b,y             ; bit mask
                bita    ,u
                beq     snf_found       ; bit is 0 -> FREE!
                leax    1,x
                bra     snf_lp
snf_found       ora     ,u              ; mark allocated: set bit to 1
                sta     ,u
                pshs    x               ; save allocated LSN
                ; write bitmap back
                ldd     #1
                ldx     #rbf_scratch
                lbsr    rbf_write_lsn
                puls    x               ; restore allocated LSN
                bcs     snf_err
                ; convert X (LSN) -> (r3L, r3H)
                tfr     x,d             ; D = LSN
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
                ldd     #1              ; read bitmap
                ldx     #rbf_scratch
                lbsr    rbf_read_lsn
                puls    d
                bcs     fb_out
                pshs    d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; D = byte offset
                leau    rbf_scratch,pcr
                leau    d,u
                puls    d
                andb    #7
                leax    cbf_bits,pcr
                lda     b,x             ; bit mask
                coma                    ; inverted mask
                anda    ,u              ; clear bit (mark free)
                sta     ,u
                ldd     #1              ; flush bitmap
                ldx     #rbf_scratch
                lbsr    rbf_write_lsn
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
                lbra    k_SetDevice

; RBF state variables
rbf_mounted     fcb     0
rbf_spt         fcb     18
rbf_total       fdb     630
rbf_map_sz      fdb     79
rbf_root_fd     fdb     2
rbf_tmp_ptr     fdb     0
rbf_scratch     zmb     256
