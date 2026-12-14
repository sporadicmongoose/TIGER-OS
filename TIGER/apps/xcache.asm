; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; xcache.asm - "Disk Cache" (0.519): the disk's sectors kept in extended
; RAM (a MOOH cartridge, a CoCo 3's own), so what has been read once is
; never read from the floppy again (2026-11-08). Loaded at
; start-up by the Kernal (kernal/xcstub.asm) into pages it keeps; the
; Kernal calls it on each sector read and write.
;
; Its RAM: the top blocks of the extended RAM, taken from virtual memory's
; (moohN) before anything uses them: one block of tags, then D blocks of
; sectors (D = 32 with 48 blocks or more, 16 with 24, 4 with 8: 256K,
; 128K or 32K of sectors). Direct mapped: sector LSN goes to slot
; LSN mod (32 D); a slot's tag (3 bytes) holds the drive, the drive's
; disk number (changed when another disk is seen) and the LSN.
;
; A block is seen through an 8K window: a segment of the pool ($2000,
; $4000 or $6000) that holds neither the caller's buffer nor this
; module, mapped with interrupts held and given back at once.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosvars.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     xc_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Disk Cache"
xc_exports      fdb     xc_init,xc_get,xc_put,xc_forget

;----------------------------------------------------------------------
; Its variables, through U (V_ offsets from xv)
V_B0            equ     0               ; its first block (the tags)
V_MASK          equ     1               ; slots - 1
V_GEN           equ     22              ; each drive's disk number (4)
V_TAG           equ     6               ; the tag wanted: its drive byte,
V_LSN           equ     7               ;   then the LSN (written as they are)
V_BUF           equ     9
V_SLOT          equ     11
V_BLK           equ     13              ; the slot's block
V_MOD           equ     14              ; the segments the module is in
V_FORB          equ     15              ;   and those not to use now
V_SEGN          equ     16              ; the window: its segment,
V_W             equ     17              ;   its address,
V_TR            equ     19              ;   its task register
V_BITS          equ     26              ; 1, 2, 4 ... 128
V_ZERO          equ     34              ; 8 zeros

; xc_init: its blocks taken; the tags cleared. Carry set if too little RAM.
xc_init         leau    xv,pcr
                lda     moohN
                ldb     #32
                cmpa    #48
                bhs     xi_d
                ldb     #16
                cmpa    #24
                bhs     xi_d
                ldb     #4
                cmpa    #8
                bhs     xi_d
                orcc    #CC_C
                rts
xi_d            pshs    b
                incb                    ; D + 1 blocks off the top
                pshs    b
                suba    ,s+
                sta     moohN
                sta     V_B0,u          ; the tag block (then the sectors)
                puls    b               ; slots - 1 = 32 D - 1
                lda     #32
                mul
                subd    #1
                std     V_MASK,u
                clr     V_FORB,u        ; the segments this module is in:
                leay    mod_start,pcr   ;   never a window
                tfr     y,d
                bsr     xw_bit
                leay    mod_end-1,pcr
                tfr     y,d
                bsr     xw_bit
                lda     V_FORB,u
                sta     V_MOD,u
                clra                    ; every drive's disk number 0 and
                clrb                    ;   every tag cleared
                std     V_GEN,u
                std     V_GEN+2,u
; xc_clear: every tag cleared (the tag block zeroed, 8 bytes at a time
; from V_ZERO through xc_wr)
xc_clear        ldx     #0              ; (no buffer to keep clear of)
                bsr     xc_win
                bcs     xcl_x
                pshs    cc
                orcc    #CC_I|CC_F
                ldy     V_W,u
xcl_l           leax    V_ZERO,u
                lda     #8
                pshs    y
                lbsr    xc_wr0
                puls    y
                leay    8,y
                tfr     y,d
                subd    V_W,u
                cmpa    #$20
                blo     xcl_l
                puls    cc
xcl_x           andcc   #~CC_C
                rts

; xw_bit: A = an address's top byte: its segment's bit into V_FORB
xw_bit          lsra
                lsra
                lsra
                lsra
                lsra
                leay    V_BITS,u
                lda     a,y
                ora     V_FORB,u
                sta     V_FORB,u
                rts

; xc_where: D = LSN, X = buffer: the slot, the tag wanted and a window;
; carry set if no window will do
xc_where        std     V_LSN,u
                stx     V_BUF,u
                anda    V_MASK,u        ; slot = LSN AND (slots - 1)
                andb    V_MASK+1,u
                std     V_SLOT,u
                lda     curDrive        ; the tag: valid, the drive, its
                anda    #3              ;   disk number
                leay    V_GEN,u
                ldb     a,y
                lsla
                lsla
                lsla
                lsla
                lsla
                ora     #$80
                pshs    b
                ora     ,s+
                sta     V_TAG,u
; xc_win: X = a buffer of 256 bytes (0: none): V_W = a window's start and
; V_TR its task register, a segment of 1-3 holding neither the buffer
; nor this module
xc_win          lda     V_MOD,u
                sta     V_FORB,u
                cmpx    #0
                beq     xw_s
                tfr     x,d
                bsr     xw_bit
                leay    255,x
                tfr     y,d
                bsr     xw_bit
xw_s            lda     #1
xw_l            sta     V_SEGN,u
                leay    V_BITS,u
                ldb     a,y
                andb    V_FORB,u
                beq     xw_ok
                inca
                cmpa    #4
                blo     xw_l
                orcc    #CC_C
                rts
xw_ok           ldb     #$20            ; its address: n x $2000
                mul
                tfr     b,a
                clrb
                std     V_W,u
                ldd     #MOOH_TR0
                addb    V_SEGN,u
                std     V_TR,u
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
; xc_get: D = LSN, X = buffer: the sector, if kept (carry clear)
xc_get          leau    xv,pcr
                bsr     xc_where        ; (and the window: carry if none)
                bcs     xg_x
                pshs    cc
                orcc    #CC_I|CC_F
                bsr     xc_tagp         ; its tag
                lda     ,y
                cmpa    V_TAG,u
                bne     xg_no
                ldd     1,y
                cmpd    V_LSN,u
                bne     xg_no
                bsr     xc_datp         ; kept: copied out
                tfr     y,x
                ldy     V_BUF,u
                lbsr    xc_cp
                lbsr    xc_unmap
                puls    cc
                andcc   #~CC_C
                rts
xg_no           lbsr    xc_unmap
                puls    cc
                orcc    #CC_C
xg_x            rts

; xc_put: D = LSN, X = buffer: kept (whatever its slot held goes)
xc_put          leau    xv,pcr
                lbsr    xc_where
                bcs     xp_x
                pshs    cc
                orcc    #CC_I|CC_F
                lbsr    xc_datp         ; the sector (Y; the block mapped)
                lbsr    xc_unmap
                ldx     V_BUF,u
                ldb     #32
xp_l            pshs    b
                lda     V_BLK,u
                lbsr    xc_wr8
                puls    b
                decb
                bne     xp_l
                lbsr    xc_tagp         ; its tag: the drive's byte, the LSN
                lbsr    xc_unmap
                leax    V_TAG,u         ;   (V_TAG, V_LSN follow each other)
                lda     V_B0,u
                ldb     #3
                lbsr    xc_wr
xp_c            puls    cc
xp_x            rts

; xc_forget: curDrive's sectors forgotten (its disk number moves on; after
; 32 numbers every tag is cleared, so an old one never matches again)
xc_forget       leau    xv,pcr
                lda     curDrive
                anda    #3
                leax    V_GEN,u
                ldb     a,x
                incb
                andb    #31
                stb     a,x
                lbeq    xc_clear
                rts

; xc_tagp: the tag block mapped, Y -> the slot's tag (slot x 3)
xc_tagp         lda     V_B0,u
                bsr     xc_map
                ldd     V_SLOT,u
                pshs    d
                lslb
                rola
                addd    ,s++
                ldy     V_W,u
                leay    d,y
                rts
; xc_datp: the slot's block mapped (1 + slot / 32), Y -> its sector
xc_datp         ldd     V_SLOT,u
                lslb                    ; A = slot / 32
                rola
                lslb
                rola
                lslb
                rola
                inca
                adda    V_B0,u
                sta     V_BLK,u
                bsr     xc_map
                ldb     V_SLOT+1,u      ; the sector in it: slot AND 31
                andb    #31
                tfr     b,a
                clrb
                ldy     V_W,u
                leay    d,y
                rts
; xc_cp: 256 bytes from X to Y
xc_cp           ldb     #128
                pshs    u
xcp_l           ldu     ,x++
                stu     ,y++
                decb
                bne     xcp_l
                puls    u,pc

; xc_wr8: 8 bytes; xc_wr: B bytes (1-8); xc_wr0: A bytes from X with A =
; the block in V_BLK... : X -> the bytes, Y -> where in the window, A = the
; block (from 0), the window unmapped: written, and the CoCo's own RAM
; under them as it was (a CoCo 2's SAM writes its own RAM even when the
; MOOH supplies the byte: XRoar's model, as the hardware; seen
; the deskTop's code overwritten, 2026-11-08). X and Y advanced.
xc_wr0          tfr     a,b             ; (clear: A bytes, block V_B0)
                lda     V_B0,u
                bra     xc_wr
xc_wr8          ldb     #8
xc_wr           pshs    a,b
                leas    -8,s            ; the CoCo's own bytes kept
                pshs    x
                leax    2,s
xr_s            lda     ,y+
                sta     ,x+
                decb
                bne     xr_s
                puls    x
                ldb     9,s
                negb
                leay    b,y             ; (back to the first)
                lda     8,s
                bsr     xc_map
                ldb     9,s
                pshs    y
xw_w            lda     ,x+
                sta     ,y+
                decb
                bne     xw_w
                puls    y
                bsr     xc_unmap
                pshs    x
                leax    2,s
                ldb     11,s
xw_r            lda     ,x+
                sta     ,y+
                decb
                bne     xw_r
                puls    x
                leas    10,s
                rts

; xc_map: A = one of its blocks (from 0) into the window; xc_unmap: the
; CoCo's own RAM back there (interrupts are held by the caller)
xc_map          adda    moohB0          ; (X and Y kept)
                sta     [V_TR,u]
                rts
xc_unmap        pshs    b
                lda     win3            ; (0.680: the window: what it showed,
                ldb     V_SEGN,u        ;   a window library's block maybe)
                cmpb    #WIN_SEG
                beq     xu_1
                lda     #MOOH_SYS       ; a MOOH: $37 + the segment (0.709)
                adda    V_SEGN,u
                ldb     mmuKind
                cmpb    #2
                bne     xu_1
                inca                    ; a CoCo 3: $38 + the segment
xu_1            sta     [V_TR,u]
                puls    b,pc

xv              zmb     V_BITS
                fcb     1,2,4,8,16,32,64,128
                zmb     8

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
