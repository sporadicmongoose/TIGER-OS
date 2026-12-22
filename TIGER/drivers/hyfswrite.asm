; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hyfswrite.asm - "HyFS Write" (2026-12-21): the HyFS module's writing
; (docs/hyfs.md, "Writing through the view"). The HyFS module (drivers/
; hyfsview.asm) sorts each sector the Kernal writes to a HyFS volume of
; 256-byte clusters and calls here, A = what it is:
;   1  an RBF map sector     into the HyFS map, its groups, the headers
;   2  an FD over a HyFS descriptor  its size, times, record 0
;   3  a folder's block      RBF entries back into HyFS ones
; (0: nothing; the load alone). U = the HyFS module's context (C_*). Out
; as WriteLSN: carry set, X = the error.
; Loaded for File Tools' calls on such a drive (the HyFS module's
; rv_prep: md_go), let go after each on a 64K machine (rv_done); with no
; writer loaded those writes answer WR_PR_ON.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosvars.inc"
                include "tksyms.inc"    ; (2026-12-22) rbf_msec: the Kernal's
                                        ;   map sector in MAPBUF

; a drive's state (as hyfsview.asm's)
DS_ON           equ     0
DS_ZS           equ     1
DS_SH           equ     3
DS_NC           equ     4
DS_NS           equ     6
DS_RM           equ     8
DS_T            equ     10
DS_MP           equ     12
DS_GR           equ     14
; RBF
FD_ATT          equ     $00
FD_OWN          equ     $01
FD_DAT          equ     $03
FD_LNK          equ     $08
FD_SIZ          equ     $09
FD_DCR          equ     $0D
FD_SEG          equ     $10
FD_NSEG         equ     48
NX              equ     41              ; (2026-12-22) extents in one block
; the HyFS module's context (hyfsview.asm, wv_ctx)
C_LSN           equ     0
C_BUF           equ     2
C_WR            equ     4
C_RD            equ     6               ; (values)
C_DS            equ     8
C_RNGW          equ     10              ; (offsets from the context)
C_INRW          equ     12

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     hw_exports
                fdb     0
mod_name        fcs     "HyFS Write"
hw_exports      fdb     hw_main

; hw_main: the context taken; the sector sorted (as the HyFS module's
; rv_write did before 0.782's split), then written
hw_main         tsta                    ; (A = 0: the load alone)
                bne     hm_go
                andcc   #$FE
                rts
hm_go           ldd     C_LSN,u
                std     wv_lsn,pcr
                ldd     C_BUF,u
                std     wv_buf,pcr
                ldd     C_WR,u
                std     wv_wr,pcr
                ldd     C_RD,u
                std     w_rd,pcr
                ldd     C_DS,u
                std     rv_ds,pcr
                ldd     C_RNGW,u        ; (routines at offsets)
                leax    d,u
                stx     w_rngw,pcr
                ldd     C_INRW,u
                leax    d,u
                stx     w_inrw,pcr
                leax    -256,u          ; (the HyFS module's rw1, just before
                stx     w_b4,pcr        ;   its context)
                ldu     rv_ds,pcr       ; 256-byte clusters only; not LSN 0
                tst     DS_SH,u         ;   or the header's copy
                bne    rvw_ro
                ldd     wv_lsn,pcr
                beq    rvw_ro
                cmpd    DS_RM,u         ; the map
                lbls    wm_map
                cmpd    DS_ZS,u
                blo    rvw_ro
                addd    #1
                cmpd    DS_NS,u
                bhs    rvw_ro
                ldd     wv_lsn,pcr      ; what is there now
                leax    rw2,pcr
                bsr    raw_at
                bcs    wv_x
                leax    rw2,pcr
                lbsr    isdesc
                bcc    wd_fd           ; a descriptor
                ldd     wv_lsn,pcr
                jsr     [w_inrw,pcr]
                lbcc    wd_dir          ; a folder's block (U its range)
                ldd     wv_lsn,pcr      ; data: as it is
                ldx     wv_buf,pcr
                jmp     [wv_wr,pcr]
hm_x            ldx     #0
                andcc   #$FE
                rts

wv_ok           ldd     wv_lsn,pcr
                ldx     #0
                andcc   #$FE
                rts
rvw_ro          ldx     #WR_PR_ON
                orcc    #1
wv_x            rts
; D = LSN, X = a sector: written plainly
wraw            jmp     [wv_wr,pcr]
; X = a sector: sealed and written to LSN D
wseal           pshs    d
                lbsr    seal
                puls    d
                bra     wraw
; D = LSN, X = buffer: read plainly
raw_at          jmp     [w_rd,pcr]

;----------------------------------------------------------------------
; wd_fd: an RBF FD (wv_buf) over a HyFS descriptor (rw2): its size, times
; and record 0 brought up to date; a folder's blocks remembered again
;----------------------------------------------------------------------
wd_fd           lda     rw2+$27,pcr     ; (index blocks: not written yet;
                bne    rvw_ro          ;   2026-12-22: extent blocks are)
                ldx     wv_buf,pcr
                leau    rw2,pcr
                bsr    fd2d            ; size, times, record 0
                bcs    wv_x
                leax    rw2,pcr
                ldd     wv_lsn,pcr
                bsr     wseal
                bcs    wv_x
                ldd     wx_old,pcr      ; (2026-12-22) an extent block no
                beq     wdf_k           ;   longer used: freed
                lbsr    w_freec
                bcs     wv_x
wdf_k           lda     rw2+3,pcr       ; a folder: its blocks remembered
                cmpa    #2
                bne    wv_ok
                ldd     wv_lsn,pcr      ; (the view keeps them)
                ldx     wv_buf,pcr
                jsr     [w_rngw,pcr]
                bra    wv_ok

; nsegs: X = an RBF FD -> B = its segments (to the first empty one)
nsegs           leay    FD_SEG,x
                clrb
ns_l            ldu     3,y
                beq     ns_x
                incb
                leay    5,y
                cmpb    #FD_NSEG
                blo     ns_l
ns_x            rts

;----------------------------------------------------------------------
; fd2d: X = an RBF FD, U = a HyFS descriptor (record 0 at $40): its size
; (a folder's: its sectors x 256), modified and changed times and record
; 0's extents (2 at most here; carry set, X = INSUFF_SPACE, past that)
;----------------------------------------------------------------------
fd2d            stx     wf_fd,pcr
                stu     wf_d,pcr
                ldd     #0              ; (2026-12-22) its extent block now
                std     wx_old,pcr      ;   (0 none)
                tst     $48,u
                bpl     f2_o
                ldd     $4B,u
                std     wx_old,pcr
f2_o
                leay    FD_DAT,x        ; the times
                leax    $11,u
                lbsr    wtime
                leax    $18,u
                lbsr    wtime
                ldx     wf_fd,pcr       ; the segments as extents
                bsr    nsegs
                stb     wf_k,pcr
                clr     wf_ne,pcr
                ldd     #0
                std     wf_t,pcr
                leay    FD_SEG,x
f2_l            tst     wf_k,pcr
                beq     f2_e
                ldd     1,y             ; its cluster: LSN - the zone's
                ldu     rv_ds,pcr
                subd    DS_ZS,u
                std     wf_q,pcr
                ldd     3,y
                std     wf_n,pcr
                addd    wf_t,pcr
                std     wf_t,pcr
                lda     wf_ne,pcr       ; after the one before?
                beq     f2_nw
                deca
                lsla
                lsla
                leau    wf_e,pcr
                leau    a,u
                ldd     ,u
                addd    2,u
                cmpd    wf_q,pcr
                bne     f2_nw
                ldd     2,u             ; yes: longer
                addd    wf_n,pcr
                std     2,u
                bra     f2_nx
f2_nw           lda     wf_ne,pcr       ; a new extent
                cmpa    #NX
                bhs     f2_full
                lsla
                lsla
                leau    wf_e,pcr
                leau    a,u
                ldd     wf_q,pcr
                std     ,u
                ldd     wf_n,pcr
                std     2,u
                inc     wf_ne,pcr
f2_nx           leay    5,y
                dec     wf_k,pcr
                bra     f2_l
f2_full         ldx     #INSUFF_SPACE
                orcc    #1
                rts
f2_e            ldu     wf_d,pcr        ; record 0's entry
                ldx     wf_fd,pcr
                ldd     FD_SIZ,x        ; its size: a file's, the FD's
                std     $40,u
                ldd     FD_SIZ+2,x
                std     $42,u
                lda     3,u
                cmpa    #2
                bne     f2_s
                clr     $40,u           ; a folder's: its sectors x 256
                ldd     wf_t,pcr
                std     $41,u
                clr     $43,u
f2_s            ldd     $40,u           ; (the descriptor's size the same)
                std     $2B,u
                ldd     $42,u
                std     $2D,u
                leax    $4A,u           ; extents A and B cleared
                ldb     #12
f2_z            clr     ,x+
                decb
                bne     f2_z
                lda     wf_ne,pcr
                sta     $48,u
                cmpa    #2
                lbhi    f2_xb           ; (2026-12-22) more: an extent block
                tsta
                beq     f2_u
                ldd     wf_e,pcr
                std     $4B,u
                ldd     wf_e+2,pcr
                std     $4E,u
                lda     wf_ne,pcr
                cmpa    #2
                bne     f2_u
                ldd     wf_e+4,pcr
                std     $51,u
                ldd     wf_e+6,pcr
                std     $54,u
f2_u            lda     $48,u           ; in use: it has clusters or bytes
                bne     f2_iu
                ldd     $40,u
                bne     f2_iu
                ldd     $42,u
                bne     f2_iu
                clr     $49,u           ; (neither: no record 0)
                clr     $26,u
                andcc   #$FE
                rts
f2_iu           lda     #1
                sta     $49,u
                sta     $26,u
                andcc   #$FE
                rts

; f2_xb (2026-12-22): wf_ne (3-NX) extents into an extent block ("RX", the
; first sector of a cluster: the one it had, else one taken), written
; before the descriptor; record 0's entry then says $80, extent A's
; cluster the block's. The one it had is kept (wx_old: 0 after).
f2_xb           ldd     wx_old,pcr
                bne     fx_c
                lbsr    w_take
                bcs     fx_e
fx_c            std     wx_c,pcr
                ldd     #0
                std     wx_old,pcr
                leax    rw4,pcr
                lbsr    zero
                ldd     #$5258          ; "RX"
                std     ,x
                lda     wf_ne,pcr
                sta     2,x
                leay    wf_e,pcr        ; each: cluster (3), count (3)
                leax    8,x
                ldb     wf_ne,pcr
fx_l            pshs    b
                clr     ,x
                ldd     ,y
                std     1,x
                clr     3,x
                ldd     2,y
                std     4,x
                leax    6,x
                leay    4,y
                puls    b
                decb
                bne     fx_l
                leax    rw4,pcr
                ldd     wx_c,pcr
                ldu     rv_ds,pcr
                addd    DS_ZS,u
                lbsr    wseal
                bcs     fx_e
                ldu     wf_d,pcr
                lda     #$80
                sta     $48,u
                ldd     wx_c,pcr
                std     $4B,u
                lbra    f2_u
fx_e            rts

; wtime: Y -> RBF's YY MM DD HH MM, X -> a HyFS time (7): set (Y kept)
wtime           ldb     ,y              ; the year: 0 not known
                clra
                tstb
                beq     wt_0
                addd    #1900
wt_0            std     ,x
                ldd     1,y
                std     2,x
                ldd     3,y
                std     4,x
                clr     6,x
                rts

;----------------------------------------------------------------------
; wd_dir: an RBF folder sector (wv_buf) over a folder's block (rw2, U the
; remembered range: 5,u its folder's FD): the block made again, HyFS
; entries for RBF's. An entry kept (same descriptor, same name as shown)
; is copied; a new one is made from its descriptor (an FD not yet a
; descriptor made one first). Entries in the Trash are kept after.
;----------------------------------------------------------------------
wd_dir          ldd     5,u             ; the folder: its FD, its cluster
                std     wf_f,pcr
                ldu     rv_ds,pcr
                subd    DS_ZS,u
                std     wf_fc,pcr
                leax    rw3,pcr
                lbsr    zero
                stx     wf_o,pcr
                clr     wf_cn,pcr
                clr     wf_j,pcr
wdd_l           lda     wf_j,pcr        ; each RBF entry
                cmpa    #8
                lbhs    wdd_t
                ldb     #32
                mul
                addd    wv_buf,pcr
                tfr     d,x
                stx     wf_s,pcr
                lda     ,x
                beq    wdd_n           ; (empty)
                leau    wn,pcr          ; its name, bit 7 off
                clrb
wdd_nm          lda     ,x+
                pshs    a
                anda    #$7F
                sta     ,u+
                incb
                puls    a
                tsta
                bmi     wdd_ne
                cmpb    #29
                blo     wdd_nm
wdd_ne          stb     wnl,pcr
                lda     wn,pcr          ; "." and "..": not kept
                cmpa    #'.
                bne     wdd_fd
                cmpb    #2
                bhi    wdd_fd
                cmpb    #1
                beq    wdd_n
                lda     wn+1,pcr
                cmpa    #'.
                beq    wdd_n
wdd_fd          ldx     wf_s,pcr        ; its FD: a cluster
                ldd     $1E,x
                std     wf_l,pcr
                ldu     rv_ds,pcr
                subd    DS_ZS,u
                std     wf_c,pcr
                bsr    wo_find         ; kept as it was?
                bcs     wdd_mk
                lbsr    wput            ; yes: copied
                lbcs    wv_x
                bra     wdd_c
wdd_mk          lbsr    wmk             ; no: from its descriptor
                lbcs    wv_x
wdd_c           inc     wf_cn,pcr
wdd_n           inc     wf_j,pcr
                lbra    wdd_l
wdd_t           leay    rw2,pcr         ; the Trash's entries kept
wdd_tl          leax    rw2+254,pcr     ; (past the block: done)
                pshs    y
                cmpx    ,s++
                bls     wdd_w
                lda     ,y
                beq     wdd_w
                lda     9,y
                lsra
                bcc     wdd_tn
                ldd     4,y             ; (and in use)
                bne     wdd_tk
                ldd     6,y
                beq     wdd_tn
wdd_tk          pshs    y
                bsr    wput
                puls    y
                lbcs    wv_x
                inc     wf_cn,pcr
wdd_tn          ldb     ,y
                clra
                leay    d,y
                bra     wdd_tl
wdd_w           lbsr    worph           ; entries gone: their descriptors
                leax    rw3,pcr         ;   remembered
                ldd     wv_lsn,pcr
                lbsr    wseal
                lbcs    wv_x
                lbra    wv_ok

; wo_find: the old block (rw2): an entry for cluster wf_c whose name shows
; as wn (wnl bytes: over 127 shown as _, 29 at most) -> Y, carry clear
wo_find         leay    rw2,pcr
wof_l           leax    rw2+254,pcr
                pshs    y
                cmpx    ,s++
                bls     wof_n
                lda     ,y
                beq     wof_n
                ldd     4,y
                bne     wof_nx
                ldd     6,y
                cmpd    wf_c,pcr
                bne     wof_nx
                ldb     1,y             ; its name as shown: 29 at most
                cmpb    #29
                bls     wof_1
                ldb     #29
wof_1           cmpb    wnl,pcr
                bne     wof_nx
                leax    15,y
                leau    wn,pcr
wof_c           lda     ,x+
                bpl     wof_2
                lda     #'_
wof_2           cmpa    ,u+
                bne     wof_nx
                decb
                bne     wof_c
                andcc   #$FE            ; the same
                rts
wof_nx          ldb     ,y
                clra
                leay    d,y
                bra     wof_l
wof_n           orcc    #1
                rts

; wput: Y = an entry: copied to the new block (rw3); carry set, X =
; DIR_FULL if the block (254 bytes) has no room for it
wput            ldb     ,y
                clra
                addd    wf_o,pcr
                pshs    d
                leax    rw3+254,pcr
                cmpx    ,s++
                blo     wp_full
                ldx     wf_o,pcr
                ldb     ,y
wp_l            lda     ,y+
                sta     ,x+
                decb
                bne     wp_l
                stx     wf_o,pcr
                andcc   #$FE
                rts
wp_full         ldx     #DIR_FULL
                orcc    #1
                rts

; wmk: an entry made for name wn and the FD at wf_l (cluster wf_c),
; written to the new block. An RBF FD not yet a descriptor is made one
; (a folder's blocks emptied first: an RBF folder's "." and ".." go); a
; descriptor gets this folder as its own ($20), as a move needs.
wmk             ldd     wf_l,pcr
                leax    rw1,pcr
                lbsr    raw_at
                lbcs    wm_x
                leax    rw1,pcr
                lbsr    isdesc
                lbcc     wmk_d
                lda     rw1+FD_ATT,pcr  ; an RBF FD: a folder's blocks first
                bpl     wmk_f
                ldx     w_b4,pcr         ;   (empty and sealed)
                lbsr    zero
                lbsr    seal
                leax    rw1,pcr
                lbsr    nsegs
                stb     wf_k,pcr
                leay    rw1+FD_SEG,pcr
wmk_bl          tst     wf_k,pcr
                beq     wmk_f
                ldd     3,y
                std     wf_n,pcr
                ldd     1,y
wmk_bs          pshs    d,y
                ldx     w_b4,pcr
                lbsr    wraw
                puls    d,y
                lbcs    wm_x
                addd    #1
                pshs    d
                ldd     wf_n,pcr
                subd    #1
                std     wf_n,pcr
                puls    d
                bne     wmk_bs
                leay    5,y
                dec     wf_k,pcr
                bra     wmk_bl
wmk_f           ldx     w_b4,pcr         ; the descriptor
                lbsr    zero
                ldd     #$5244          ; "RD", version 1
                std     ,x
                lda     #1
                sta     2,x
                ldb     rw1+FD_ATT,pcr  ; kind: a folder or a file
                bpl     wmk_k
                inca
wmk_k           sta     3,x
                ldd     rw1+FD_OWN,pcr
                std     4,x
                ldd     #$01E8          ; rwxr-x--- (as tools/hyfs.py's)
                std     6,x
                leay    rw1+FD_DCR,pcr  ; created: its date
                ldb     ,y
                clra
                tstb
                beq     wmk_y
                addd    #1900
wmk_y           std     $0A,x
                ldd     1,y
                std     $0C,x
                ldu     w_b4,pcr
                leax    rw1,pcr
                lbsr    fd2d            ; size, times, record 0
                lbcs    wm_x
                ldy     w_b4,pcr        ; a file's first sector: TIGER's
                ldd     $4B,y           ;   block ("GEO"): its GEOS type and
                beq     wmk_w           ;   structure
                lda     3,y
                cmpa    #1
                bne     wmk_w
                ldd     $4B,y
                ldu     rv_ds,pcr
                addd    DS_ZS,u
                leax    rw1,pcr
                lbsr    raw_at
                lbcs    wm_x
                ldd     rw1,pcr
                cmpd    #$4745          ; "GE"
                bne     wmk_w
                lda     rw1+2,pcr
                cmpa    #'O
                bne     wmk_w
                ldy     w_b4,pcr
                lda     rw1+5+22,pcr
                sta     $24,y
                lda     rw1+5+21,pcr
                sta     $25,y
wmk_w           ldx     w_b4,pcr         ; in this folder
                ldd     wf_fc,pcr
                std     $22,x
                ldd     wf_l,pcr
                lbsr    wseal
                bcs    wm_x
                ldy     w_b4,pcr
                bra     wmk_e
wmk_d           leay    rw1,pcr         ; a descriptor: in this folder
                ldd     $20,y
                bne     wmk_m
                ldd     $22,y
                cmpd    wf_fc,pcr
                beq     wmk_e
wmk_m           clr     $20,y
                clr     $21,y
                ldd     wf_fc,pcr
                std     $22,y
                pshs    y
                tfr     y,x
                ldd     wf_l,pcr
                lbsr    wseal
                puls    y
                bcs    wm_x
wmk_e           ldb     wnl,pcr         ; the entry: 15 + its name
                addb    #15
                clra
                addd    wf_o,pcr
                pshs    d
                leax    rw3+254,pcr
                cmpx    ,s++
                bhs    wmk_ok
                ldx     #DIR_FULL
                orcc    #1
wm_x            rts
wmk_ok          ldx     wf_o,pcr
                ldb     wnl,pcr
                addb    #15
                stb     ,x
                ldb     wnl,pcr
                stb     1,x
                pshs    x,y
                bsr    whash
                puls    x,y
                std     2,x
                clr     4,x
                clr     5,x
                ldd     wf_c,pcr
                std     6,x
                lda     3,y             ; kind, flags, GEOS type, size
                sta     8,x
                clr     9,x
                lda     $24,y
                sta     10,x
                ldd     $2B,y
                std     11,x
                ldd     $2D,y
                std     13,x
                leax    15,x
                leau    wn,pcr
                ldb     wnl,pcr
wmk_n           lda     ,u+
                sta     ,x+
                decb
                bne     wmk_n
                stx     wf_o,pcr
                andcc   #$FE
                rts

; whash: wn (wnl bytes) -> D = its HyFS hash: for each byte, case-folded
; (a-z as A-Z; $E0-$FE but $F7 as $C0-$DE), h = h rotated left 5, XOR it
whash           ldd     #0
                std     wf_h,pcr
                leau    wn,pcr
                lda     wnl,pcr
                sta     wf_k,pcr
wh_l            ldd     wf_h,pcr
                ldx     #5
wh_r            lslb
                rola
                adcb    #0
                leax    -1,x
                bne     wh_r
                std     wf_h,pcr
                lda     ,u+
                cmpa    #'a
                blo     wh_x
                cmpa    #'z
                bls     wh_f
                cmpa    #$E0
                blo     wh_x
                cmpa    #$F7
                beq     wh_x
                cmpa    #$FF
                beq     wh_x
wh_f            suba    #$20
wh_x            eora    wf_h+1,pcr
                sta     wf_h+1,pcr
                dec     wf_k,pcr
                bne     wh_l
                ldd     wf_h,pcr
                rts

; worph: the old block's entries not in the new one: their descriptors
; remembered (cleared when the map frees them); the folder's count of
; entries changed by the difference
worph           clr     wf_k,pcr        ; the old block's entries in use
                leay    rw2,pcr
wo_l            leax    rw2+254,pcr
                pshs    y
                cmpx    ,s++
                bls     wo_c
                lda     ,y
                beq     wo_c
                ldd     4,y
                bne     wo_u
                ldd     6,y
                beq     wo_n
wo_u            inc     wf_k,pcr
                ldd     6,y             ; in the new block?
                bsr    wo_in
                bcc     wo_n
                ldd     6,y             ; no: remembered
                pshs    d
                lda     wo_nx,pcr
                inca
                anda    #7
                sta     wo_nx,pcr
                lsla
                leax    wo_tab,pcr
                puls    d
                std     a,x
wo_n            ldb     ,y
                clra
                leay    d,y
                bra     wo_l
wo_c            ldb     wf_cn,pcr       ; the folder's count: + new - old
                subb    wf_k,pcr
                beq     wo_x
                sex
                std     wf_n,pcr
                ldd     wf_f,pcr
                leax    rw1,pcr
                lbsr    raw_at
                bcs     wo_x
                leax    rw1,pcr
                lbsr    isdesc
                bcs     wo_x
                ldd     rw1+$3A,pcr
                addd    wf_n,pcr
                std     rw1+$3A,pcr
                leax    rw1,pcr
                ldd     wf_f,pcr
                lbsr    wseal
wo_x            rts
; wo_in: D = a cluster: carry clear if the new block (rw3) has it
wo_in           std     wf_c,pcr
                leau    rw3,pcr
wi_l            leax    rw3+254,pcr
                pshs    u
                cmpx    ,s++
                bls     wi_n
                lda     ,u
                beq     wi_n
                ldd     4,u
                bne     wi_nx
                ldd     6,u
                cmpd    wf_c,pcr
                beq     wi_y
wi_nx           ldb     ,u
                clra
                leau    d,u
                bra     wi_l
wi_n            orcc    #1
                rts
wi_y            andcc   #$FE
                rts

;----------------------------------------------------------------------
; wm_map: an RBF map sector (wv_buf, LSN n: map bytes (n - 1) x 256 on)
; into the HyFS map (its bytes g - zs / 8), each HyFS map sector changed
; written and its group summarised; the zone's free count in both
; headers. A cluster freed that was a descriptor remembered (its entry
; gone) loses its "RD" mark; a folder's blocks freed are forgotten.
;----------------------------------------------------------------------
wm_map          ldd     wv_lsn,pcr      ; g0
                subd    #1
                tfr     b,a
                clrb
                std     wm_g,pcr
                lda     #$FF
                sta     wm_j,pcr
                ldd     #0
                std     wm_df,pcr
                clr     wm_i,pcr
                leax    rw2,pcr         ; (wm_fl's map sector: here rw2)
                stx     wm_mb,pcr
wmm_l           ldu     rv_ds,pcr       ; k = g - zs / 8
                ldd     DS_ZS,u
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                pshs    d
                ldd     wm_g,pcr
                subd    ,s++
                lblo    wmm_n           ; below the zone
                std     wm_k,pcr
                ldd     DS_NC,u         ; past its clusters?
                addd    #7
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                cmpd    wm_k,pcr
                lbls    wmm_n
                lda     wm_k,pcr        ; its HyFS map sector
                cmpa    wm_j,pcr
                beq     wmm_h
                lbsr    wm_fl
                lbcs    wv_x
                lda     wm_k,pcr
                sta     wm_j,pcr
                tfr     a,b
                clra
                ldu     rv_ds,pcr
                addd    DS_MP,u
                leax    rw2,pcr
                lbsr    raw_at
                lbcs    wv_x
wmm_h           ldx     wv_buf,pcr      ; the new byte
                ldb     wm_i,pcr
                abx
                lda     ,x
                ldu     rv_ds,pcr       ; (the last, part byte: past the
                ldx     DS_NC,u         ;   end used)
                leax    7,x
                tfr     x,d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                subd    #1
                cmpd    wm_k,pcr
                bne     wmm_b
                ldb     DS_NC+1,u
                andb    #7
                beq     wmm_b
                lda     #$FF            ; $FF >> (nc mod 8)
wmm_sh          lsra
                decb
                bne     wmm_sh
                ldx     wv_buf,pcr
                ldb     wm_i,pcr
                ora     b,x
                bra     wmm_s
wmm_b           ldx     wv_buf,pcr
                ldb     wm_i,pcr
                abx
                lda     ,x
wmm_s           leax    rw2,pcr         ; old -> new; the bits freed
                ldb     wm_k+1,pcr
                abx
                ldb     ,x
                sta     ,x
                coma
                pshs    a
                andb    ,s+
                stb     wm_fr,pcr
                beq     wmm_n
                lbsr    wm_free
wmm_n           ldd     wm_g,pcr
                addd    #1
                std     wm_g,pcr
                inc     wm_i,pcr
                lbne    wmm_l
                lbsr    wm_fl           ; the last sector, the headers
                lbcs    wv_x
                lbsr    w_hdr
                lbcs    wv_x
wmm_ok          lbra    wv_ok

; w_hdr: wm_df (signed) added to the zone's free clusters in both headers
; (rw4; a header not sound: left alone)
w_hdr           ldd     wm_df,pcr
                beq     wh_ok
                ldd     #0
                leax    rw4,pcr
                lbsr    raw_at
                bcs     wh_e
                leax    rw4,pcr
                lbsr    crc_ok
                bcs     wh_ok
                ldb     rw4+$87,pcr     ; the zone's free clusters (3)
                clra
                pshs    d               ;   (24 bits + 16, signed)
                ldd     rw4+$88,pcr
                addd    wm_df,pcr
                std     rw4+$88,pcr
                puls    d
                adcb    #0
                tst     wm_df,pcr
                bpl     wh_p
                decb
wh_p            stb     rw4+$87,pcr
                leax    rw4,pcr
                ldd     #0
                lbsr    wseal
                bcs     wh_e
                ldu     rv_ds,pcr
                ldd     DS_NS,u
                subd    #1
                leax    rw4,pcr
                lbsr    wraw
                bcs     wh_e
wh_ok           andcc   #$FE
wh_e            rts

;----------------------------------------------------------------------
; (2026-12-22) a cluster taken or freed outside the Kernal's map writes
; (an extent block's): its bit in the HyFS map, the group summarised, the
; headers' free count, and the Kernal's map sector in MAPBUF too when it
; holds it (else the Kernal's next write of that sector would undo it)
;----------------------------------------------------------------------
; w_take: -> D = a free cluster, taken. Carry set: none (X INSUFF_SPACE)
w_take          clr     wt_g,pcr
wtk_g           ldu     rv_ds,pcr       ; past the last group?
                ldd     DS_NC,u
                subd    #1
                cmpa    #0
                lsra
                lsra
                lsra
                cmpa    wt_g,pcr
                blo     wtk_no
                ldb     wt_g,pcr
                clra
                addd    DS_MP,u
                leax    rw4,pcr
                lbsr    raw_at
                bcs     wtk_e
                leax    rw4,pcr
                clrb
wtk_b           lda     b,x
                coma
                bne     wtk_f
                incb
                bne     wtk_b
                inc     wt_g,pcr
                bra     wtk_g
wtk_f           pshs    b               ; a byte with a 0 bit: which
                clrb
wtk_bt          lsla
                bcs     wtk_h
                incb
                bra     wtk_bt
wtk_h           stb     wt_b,pcr        ; cluster = g x 2048 + byte x 8 + bit
                puls    b
                clra
                lslb
                rola
                lslb
                rola
                lslb
                rola
                addb    wt_b,pcr
                pshs    d
                lda     wt_g,pcr
                lsla
                lsla
                lsla
                adda    ,s
                sta     ,s
                ldu     rv_ds,pcr       ; within the zone's clusters?
                ldd     ,s
                cmpd    DS_NC,u
                bhs     wtk_n2
                lda     #1
                sta     wt_op,pcr
                puls    d
                pshs    d
                bsr     w_bit
                puls    d
                rts
wtk_n2          leas    2,s
wtk_no          ldx     #INSUFF_SPACE
                orcc    #1
wtk_e           rts
; w_freec: D = a cluster: freed
w_freec         clr     wt_op,pcr
; w_bit: D = a cluster, wt_op 1 take, 0 free (its map sector in rw4)
w_bit           std     wt_c,pcr
                lsra                    ; its group: c / 2048
                lsra
                lsra
                sta     wm_j,pcr
                tfr     a,b
                clra
                ldu     rv_ds,pcr
                addd    DS_MP,u
                leax    rw4,pcr
                lbsr    raw_at
                bcs     wb_e
                ldd     wt_c,pcr        ; its byte: (c / 8) mod 256
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                leax    rw4,pcr
                abx
                lda     wt_c+1,pcr
                bsr     w_mask          ; A = its bit
                tst     wt_op,pcr
                beq     wb_f
                ora     ,x
                bra     wb_s
wb_f            coma
                anda    ,x
wb_s            sta     ,x
                leax    rw4,pcr
                stx     wm_mb,pcr
                ldd     #0
                std     wm_df,pcr
                lbsr    wm_fl
                bcs     wb_e
                lbsr    w_hdr
                bcs     wb_e
                ldd     wt_c,pcr        ; the Kernal's map sector: its LSN
                ldu     rv_ds,pcr       ;   zs + c, sector LSN / 2048
                addd    DS_ZS,u
                std     wt_c,pcr
                lsra
                lsra
                lsra
                cmpa    rbf_msec
                bne     wb_ok
                ldd     wt_c,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                clra
                addd    #MAPBUF
                tfr     d,x
                lda     wt_c+1,pcr
                bsr     w_mask
                tst     wt_op,pcr
                beq     wb_kf
                ora     ,x
                bra     wb_ks
wb_kf           coma
                anda    ,x
wb_ks           sta     ,x
wb_ok           andcc   #$FE
wb_e            rts
; w_mask: A (low 3 bits) -> A = $80 >> it
w_mask          anda    #7
                pshs    a
                lda     #$80
wm_ml           tst     ,s
                beq     wm_mx
                lsra
                dec     ,s
                bra     wm_ml
wm_mx           leas    1,s
                rts
; w_rxq: the extent blocks queued by wm_free (descriptors gone) freed
w_rxq           ldb     wq_n,pcr
                beq     wq_x
                decb
                stb     wq_n,pcr
                lslb
                leax    wq_tab,pcr
                ldd     b,x
                lbsr    w_freec
                bcc     w_rxq
                rts
wq_x            andcc   #$FE
                rts

; wm_free: wm_fr = the bits freed in HyFS map byte wm_k: each cluster
; checked (a remembered descriptor's mark cleared, a folder forgotten)
wm_free         ldd     wm_k,pcr        ; the first: k x 8
                lslb
                rola
                lslb
                rola
                lslb
                rola
                std     wf_c,pcr
                lda     #$80
                sta     wm_b,pcr
wf_l1           lda     wm_fr,pcr
                anda    wm_b,pcr
                lbeq    wf_n1
                ldd     wf_c,pcr        ; remembered?
                leax    wo_tab,pcr
                ldb     #8
                pshs    b
wf_t1           ldd     ,x
                cmpd    wf_c,pcr
                beq     wf_y1
                leax    2,x
                dec     ,s
                bne     wf_t1
                leas    1,s
                bra     wf_r1
wf_y1           leas    1,s
                ldd     #0              ; yes: forgotten, its mark cleared
                std     ,x
                ldd     wf_c,pcr
                ldu     rv_ds,pcr
                addd    DS_ZS,u
                std     wf_l,pcr
                leax    rw1,pcr
                lbsr    raw_at
                bcs     wf_r1
                ldd     rw1,pcr
                cmpd    #$5244          ; "RD"
                bne     wf_r1
                tst     rw1+$48,pcr     ; (2026-12-22) record 0 in an
                bpl     wf_nq           ;   extent block: its cluster freed
                ldb     wq_n,pcr        ;   after the map (w_rxq)
                cmpb    #4
                bhs     wf_nq
                inc     wq_n,pcr
                lslb
                leax    wq_tab,pcr
                ldy     rw1+$4B,pcr
                sty     b,x
wf_nq           ldd     #0
                std     rw1,pcr
                leax    rw1,pcr
                ldd     wf_l,pcr
                lbsr    wraw
wf_r1           ldd     wf_c,pcr        ; a folder's block: forgotten
                ldu     rv_ds,pcr
                addd    DS_ZS,u
                jsr     [w_inrw,pcr]
                bcs     wf_n1
                clr     ,u
wf_n1           ldd     wf_c,pcr
                addd    #1
                std     wf_c,pcr
                lsr     wm_b,pcr
                lbne     wf_l1
                rts

; wm_fl: the HyFS map sector in rw2 (wm_j; $FF none) written, and its
; group summarised: free clusters and the longest free run, into the
; group table; the change in free clusters added to wm_df
wm_fl           lda     wm_j,pcr
                cmpa    #$FF
                lbeq     wfl_x
                tfr     a,b
                clra
                ldu     rv_ds,pcr
                addd    DS_MP,u
                ldx     wm_mb,pcr       ; (rw2, or rw4: w_bit's)
                lbsr    wraw
                lbcs     wfl_e
                ldd     #0              ; count: free and the longest run
                std     wm_fc,pcr
                std     wm_rn,pcr
                std     wm_bs,pcr
                ldx     wm_mb,pcr
wfl_by          lda     ,x+
                ldb     #8
wfl_bi          lsla
                bcs     wfl_us
                pshs    d
                ldd     wm_fc,pcr
                addd    #1
                std     wm_fc,pcr
                ldd     wm_rn,pcr
                addd    #1
                std     wm_rn,pcr
                cmpd    wm_bs,pcr
                bls     wfl_nb
                std     wm_bs,pcr
wfl_nb          puls    d
                bra     wfl_nx
wfl_us          pshs    d
                ldd     #0
                std     wm_rn,pcr
                puls    d
wfl_nx          decb
                bne     wfl_bi
                tfr     x,d
                pshs    d
                ldx     wm_mb,pcr
                leax    256,x
                cmpx    ,s
                puls    x
                bhi     wfl_by
                ldb     wm_j,pcr        ; its entry: table sector j / 64,
                clra                    ;   offset (j mod 64) x 4
                lsrb
                lsrb
                lsrb
                lsrb
                lsrb
                lsrb
                ldu     rv_ds,pcr
                addd    DS_MP,u
                addd    DS_GR,u
                std     wm_gl,pcr
                leax    rw1,pcr
                lbsr    raw_at
                bcs     wfl_e
                ldb     wm_j,pcr
                andb    #63
                lslb
                lslb
                leax    rw1,pcr
                abx
                ldd     wm_fc,pcr       ; the change in free clusters
                subd    ,x
                addd    wm_df,pcr
                std     wm_df,pcr
                ldd     wm_fc,pcr
                std     ,x
                ldd     wm_bs,pcr
                std     2,x
                leax    rw1,pcr
                ldd     wm_gl,pcr
                lbsr    wraw
                bcs     wfl_e
wfl_x           andcc   #$FE
wfl_e           rts

; (as hyfsview.asm's)
; X = 256 bytes: zeros (X kept)
zero            pshs    x,b
                ldb     #128
z_l             clr     ,x+
                clr     ,x+
                decb
                bne     z_l
                puls    x,b,pc
; X = a sector: carry clear if it is a sound HyFS descriptor
isdesc          ldd     ,x
                cmpd    #$5244          ; "RD"
                bne     id_n
                lda     2,x
                cmpa    #1
                bne     id_n
                bsr     crc_ok
                rts
id_n            orcc    #1
                rts
; X = a sector: carry clear if its CRC-16 (bytes 0-253) is bytes 254-255
crc_ok          bsr     crc_c
                ldd     254,x
                cmpd    cr_v,pcr
                bne     cr_bad
                andcc   #$FE
                rts
cr_bad          orcc    #1
                rts
; seal (2026-12-21): X = a sector: its CRC-16 into bytes 254-255 (X kept)
seal            bsr     crc_c
                ldd     cr_v,pcr
                std     254,x
                rts
; crc_c: X = a sector -> cr_v = the CRC-16 of bytes 0-253 (X kept)
crc_c           pshs    x
                ldd     #$FFFF
                std     cr_v,pcr
                ldb     #254
                stb     cr_n,pcr
cr_byte         lda     ,x+
                eora    cr_v,pcr
                sta     cr_v,pcr
                ldb     #8
cr_bit          lsl     cr_v+1,pcr
                rol     cr_v,pcr
                bcc     cr_nx
                lda     cr_v,pcr
                eora    #$10
                sta     cr_v,pcr
                lda     cr_v+1,pcr
                eora    #$21
                sta     cr_v+1,pcr
cr_nx           decb
                bne     cr_bit
                dec     cr_n,pcr
                bne     cr_byte
                puls    x,pc

;----------------------------------------------------------------------
; data
;----------------------------------------------------------------------
wv_lsn          fdb     0
wv_buf          fdb     0
wv_wr           fdb     0
w_rd            fdb     0
rv_ds           fdb     0
w_rngw          fdb     0
w_inrw          fdb     0
w_b4            fdb     0               ; (2026-12-22) the HyFS module's rw1:
                                        ;   a buffer it doesn't use while
                                        ;   writing (a page less here)
cr_v            fdb     0
cr_n            fcb     0
wf_fd           fdb     0
wf_d            fdb     0
wf_k            fcb     0
wf_ne           fcb     0
wf_t            fdb     0
wf_c            fdb     0
wf_q            fdb     0
wf_n            fdb     0
wf_e            zmb     NX*4            ; (2026-12-22) up to NX extents
wf_f            fdb     0
wf_fc           fdb     0
wf_o            fdb     0
wf_cn           fcb     0
wf_j            fcb     0
wf_s            fdb     0
wf_l            fdb     0
wf_h            fdb     0
wn              zmb     30
wnl             fcb     0
wo_tab          zmb     16              ; descriptors whose entries went
wo_nx           fcb     0
wm_g            fdb     0
wm_k            fdb     0
wm_j            fcb     0
wm_i            fcb     0
wm_df           fdb     0
wm_fr           fcb     0
wm_b            fcb     0
wm_fc           fdb     0
wm_rn           fdb     0
wm_bs           fdb     0
wm_gl           fdb     0
wm_mb           fdb     0               ; (2026-12-22) wm_fl's map sector
wt_g            fcb     0
wt_b            fcb     0
wt_op           fcb     0
wt_c            fdb     0
wq_n            fcb     0
wq_tab          zmb     8
wx_old          fdb     0               ; the extent block it had (0 none)
wx_c            fdb     0               ; the one written
rw1             zmb     256
rw2             zmb     256
rw3             zmb     256
rw4             zmb     256             ; (2026-12-22) clusters taken and freed,
                                        ;   the header, an extent block: the
                                        ;   folder path keeps rw1-rw3 busy

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
