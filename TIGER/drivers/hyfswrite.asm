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
; (2026-12-26) and HyFS's own calls, from File Tools through the HyFS
; module's rv_hy: A = 4 HyTemp, 5 HyGrow, 6 HyRuns, 7 HyDel (hy_*,
; below): memory backed by temporary files (docs/hyfs.md).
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
C_PB            equ     14              ; (2026-12-26) rv_hy's caller's registers
DS_TC           equ     16              ; (2026-12-26) 1: temporary files emptied

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     hw_exports
                fdb     0
                ifdef   HYMEM
mod_name        fcs     "HyFS Memory"
                else
mod_name        fcs     "HyFS Write"
                endc
hw_exports      fdb     hw_main

; hw_main: the context taken; the sector sorted (as the HyFS module's
; rv_write did before 0.782's split), then written
hw_main         tsta                    ; (A = 0: the load alone)
                bne     hm_go
                andcc   #$FE
                rts
hm_go           sta     hm_op,pcr
                ldd     C_LSN,u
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
                lda     hm_op,pcr       ; (2026-12-26) HyFS's own calls: the
                cmpa    #4              ;   "HyFS Memory" module (this source,
                                        ;   HYMEM: the temporary files' calls
                                        ;   alone, so the writer stays small
                                        ;   for a 64K machine)
                ifdef   HYMEM
                lbhs    hy_go
                lbra    rvw_ro
                else
                lbhs    rvw_ro
                endc
                ifndef  HYMEM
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
                leax    rw2,pcr         ; (as it is on the disk: in_rng)
                jsr     [w_inrw,pcr]
                lbcc    wd_dir          ; a folder's block (U its range)
wd_raw          ldd     wv_lsn,pcr      ; data: as it is
                ldx     wv_buf,pcr
                jmp     [wv_wr,pcr]
                endc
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

                ifndef  HYMEM
;----------------------------------------------------------------------
; wd_fd: an RBF FD (wv_buf) over a HyFS descriptor (rw2): its size, times
; and record 0 brought up to date; a folder's blocks remembered again
;----------------------------------------------------------------------
wd_fd           ldx     wv_buf,pcr      ; (2026-12-29) a folder where a file was, or
                lda     rw2+3,pcr       ;   the other way: an old descriptor whose
                eora    #2              ;   mark was left (all but the first 2048
                beq     wdf_d           ;   clusters', until 0.8.59): as it is, and
                lda     #$80            ;   its entry makes it a new one
wdf_d           eora    FD_ATT,x
                bpl     wd_raw
                lda     rw2+$27,pcr     ; (index blocks: not written yet;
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
; (2026-12-28) its last block, if it is empty (one just added to the
; folder: RBF's side cleared it as data): sealed as a folder's block, so
; the volume is sound whatever comes next
                ldx     wv_buf,pcr
                lbsr    nsegs           ; Y: past its last segment
                tstb
                lbeq    wv_ok
                ldd     -4,y
                addd    -2,y
                subd    #1
                pshs    d
                leax    rw3,pcr
                lbsr    raw_at
                bcs     wdf_e
                tst     rw3,pcr
                bne     wdf_n
                leax    rw3,pcr
                lbsr    zero
                leax    rw3,pcr
                ldd     ,s
                lbsr    wseal
                bcs     wdf_e
wdf_n           leas    2,s
                lbra    wv_ok
wdf_e           leas    2,s
                rts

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
                leax    a,x             ; (2026-12-29: A was the cluster's high
                puls    d               ;   byte by then: remembered only below
                std     ,x              ;   cluster 2048, else a byte pair spoilt)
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
                ldx     wv_buf,pcr      ; (2026-12-26: unsigned; b,x was signed)
                ldb     wm_i,pcr
                abx
                ora     ,x
                ldx     wv_buf,pcr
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

                endc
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
wtk_b           pshs    b               ; (2026-12-26: b,x is signed: bytes
                abx                     ;   128-255 were read from before the
                lda     ,x              ;   buffer; the byte, unsigned)
                leax    rw4,pcr
                puls    b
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
w_kbit          ldd     wt_c,pcr        ; the Kernal's map sector: its LSN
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
                ifndef  HYMEM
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
                leax    w_nul,pcr       ; (only if remembered)
                jsr     [w_inrw,pcr]
                bcs     wf_n1
                clr     ,u
wf_n1           ldd     wf_c,pcr
                addd    #1
                std     wf_c,pcr
                lsr     wm_b,pcr
                lbne     wf_l1
                rts

                endc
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

                ifdef   HYMEM
;----------------------------------------------------------------------
; (2026-12-26) HyFS's own calls: memory backed by temporary files
; (docs/hyfs.md, "Temporary files"). hy_pb -> the caller's registers as
; PSHS D,X,Y,U left them: 0 A, 1 B, 2 X, 4 Y, 6 U (read, and written
; back for the results). A descriptor is B:X (a cluster: B 0 while
; volumes are 16MB at most). Temporary files keep their records in the
; descriptor (0-6). Carry set, X = the error.
;   4 HyTemp   -> B:X = a new temporary file (kind 4, in no folder, first
;              in the header's chain at $10); the first call after a
;              start-up empties the chain (a crash leaves nothing behind)
;   5 HyGrow   A = a record, B:X, Y = clusters: the record (made if not
;              there) given Y more clusters, not written (its extents
;              marked unwritten: they read as zeros); a run next to the
;              last unwritten extent extends it
;   6 HyRuns   A = a record, B:X, Y = a buffer, U = its room in runs ->
;              U = the runs: 6 bytes each, the first LSN (3) and the
;              sectors (3, bit 23 unwritten), in the record's order
;   7 HyDel    B:X: deleted at once (no Trash): out of the chain, every
;              cluster freed
; A page written back is a raw sector write (the HyFS module's rv_raww):
; none of this runs then.
;----------------------------------------------------------------------
hy_go           ldd     C_PB,u
                std     hy_pb,pcr
                lda     #$FF
                sta     hy_cur,pcr
                lda     hm_op,pcr
                cmpa    #4
                lbeq    hy_temp
                cmpa    #5
                lbeq    hy_grow
                cmpa    #6
                lbeq    hy_runs
                cmpa    #7
                lbeq    hy_del
hy_bad          ldx     #STRUCT_MISMAT
                orcc    #1
                rts
hy_inv          ldx     #INV_RECORD
                orcc    #1
                rts
hy_ok           ldx     #0
                andcc   #$FE
                rts

; hy_dl: D = a cluster -> D = its first sector (S = 0)
hy_dl           ldu     rv_ds,pcr
                addd    DS_ZS,u
                rts
; hy_rdd: D = a temporary file's descriptor -> rw3 (hy_a); kind 4, its
; table in it
hy_rdd          std     hy_a,pcr
                bsr     hy_dl
                leax    rw3,pcr
                lbsr    raw_at
                bcs     hrd_x
                leax    rw3,pcr
                lbsr    isdesc
                bcs     hy_bad
                lda     rw3+3,pcr
                cmpa    #4
                bne     hy_bad
                tst     rw3+$27,pcr
                bne     hy_bad
                andcc   #$FE
hrd_x           rts
; hy_wrd: rw3 sealed and written to hy_a's sector
hy_wrd          ldd     hy_a,pcr
                bsr     hy_dl
                leax    rw3,pcr
                lbra    wseal
; hy_rdh: the header -> rw4 (sound)
hy_rdh          ldd     #0
                leax    rw4,pcr
                lbsr    raw_at
                bcs     hrh_x
                leax    rw4,pcr
                lbsr    crc_ok
                bcs     hy_bad
hrh_x           rts
; hy_wrh: rw4 sealed, written as the header and its copy
hy_wrh          leax    rw4,pcr
                ldd     #0
                lbsr    wseal
                bcs     hrh_x
                ldu     rv_ds,pcr
                ldd     DS_NS,u
                subd    #1
                leax    rw4,pcr
                lbra    wraw
; hy_ent: hy_r -> X = its entry in rw3 (hy_e)
hy_ent          lda     hy_r,pcr
                ldb     #24
                mul
                addd    #$40
                leax    rw3,pcr
                leax    d,x
                stx     hy_e,pcr
                rts
; hy_rec: the caller's A (a record, 0-6) and B:X (the descriptor read)
hy_rec          ldx     hy_pb,pcr
                lda     ,x
                cmpa    #6
                bhi     hrc_i
                sta     hy_r,pcr
                tst     1,x
                bne     hrc_b
                ldd     2,x
                lbsr    hy_rdd
                bcs     hrc_x
                bsr     hy_ent
                andcc   #$FE
hrc_x           rts
hrc_i           leas    2,s
                lbra    hy_inv
hrc_b           leas    2,s
                lbra    hy_bad

;----------------------------------------------------------------------
; 4 HyTemp
hy_temp         ldu     rv_ds,pcr       ; the first since start-up: the
                tst     DS_TC,u         ;   chain emptied
                bne     hte_go
hte_cl          bsr     hy_rdh
                lbcs    hte_x
                ldd     rw4+$12,pcr
                beq     hte_cd
                lbsr    hy_delc
                bcc     hte_cl
                lbsr    hy_rdh          ; (damaged: the chain let go, its
                lbcs    hte_x           ;   clusters left for a check)
                ldd     #0
                std     rw4+$10,pcr
                std     rw4+$12,pcr
                lbsr    hy_wrh
                lbcs    hte_x
hte_cd          ldu     rv_ds,pcr
                lda     #1
                sta     DS_TC,u
hte_go          lbsr    w_take          ; its descriptor's cluster
                bcs     hte_x
                std     hy_a,pcr
                lbsr    hy_rdh
                bcs     hte_x
                leax    rw3,pcr
                lbsr    zero
                ldd     #$5244          ; "RD", version 1, kind 4
                std     rw3,pcr
                ldd     #$0104
                std     rw3+2,pcr
                ldd     #$0180          ; read and write for its owner
                std     rw3+6,pcr
                lda     #$03            ; hidden, system
                sta     rw3+8,pcr
                ldd     rw4+$0C,pcr     ; its folder: the root (in none)
                std     rw3+$20,pcr
                ldd     rw4+$0E,pcr
                std     rw3+$22,pcr
                ldd     rw4+$10,pcr     ; the next: the chain's first
                std     rw3+$38,pcr
                ldd     rw4+$12,pcr
                std     rw3+$3A,pcr
                lbsr    hy_wrd          ; the descriptor, then the header
                bcs     hte_x
                ldd     #0
                std     rw4+$10,pcr
                ldd     hy_a,pcr
                std     rw4+$12,pcr
                lbsr    hy_wrh
                bcs     hte_x
                ldx     hy_pb,pcr
                clr     1,x
                ldd     hy_a,pcr
                std     2,x
                lbra    hy_ok
hte_x           rts

;----------------------------------------------------------------------
; 7 HyDel
hy_del          ldx     hy_pb,pcr
                tst     1,x
                lbne    hy_bad
                ldd     2,x
; hy_delc: D = a temporary file: deleted
hy_delc         std     hy_d,pcr
                ldd     #0
                std     wm_df,pcr
                ldd     hy_d,pcr
                lbsr    hy_rdd
                lbcs    hdl_x
                lbsr    hy_rdh          ; out of the chain
                lbcs    hdl_x
                ldd     rw4+$12,pcr
                cmpd    hy_a,pcr
                bne     hdl_w
                ldd     rw3+$38,pcr     ; the first: the header names the next
                std     rw4+$10,pcr
                ldd     rw3+$3A,pcr
                std     rw4+$12,pcr
                lbsr    hy_wrh
                lbcs    hdl_x
                bra     hdl_fr
hdl_w           ldx     #0              ; (a loop guard)
                stx     hy_cnt,pcr
hdl_wl          cmpd    #0
                lbeq    hy_bad          ; not in the chain
                std     hy_p,pcr
                lbsr    hy_dl
                leax    rw1,pcr
                lbsr    raw_at
                lbcs    hdl_x
                leax    rw1,pcr
                lbsr    isdesc
                lbcs    hy_bad
                ldd     hy_cnt,pcr
                addd    #1
                std     hy_cnt,pcr
                cmpd    #$1000
                lbhs    hy_bad
                ldd     rw1+$3A,pcr
                cmpd    hy_a,pcr
                bne     hdl_wl
                ldd     rw3+$38,pcr     ; the one before names the next
                std     rw1+$38,pcr
                ldd     rw3+$3A,pcr
                std     rw1+$3A,pcr
                ldd     hy_p,pcr
                lbsr    hy_dl
                leax    rw1,pcr
                lbsr    wseal
                lbcs    hdl_x
hdl_fr          clr     hy_r,pcr        ; each record's clusters freed
hdl_r           lbsr    hy_ent
                lda     9,x
                anda    #1
                beq     hdl_rn
                lda     8,x
                beq     hdl_rn
                cmpa    #$80
                beq     hdl_xb
                leay    10,x
                lbsr    hy_fext
                lbcs    hdl_x
                ldx     hy_e,pcr
                lda     8,x
                cmpa    #2
                bne     hdl_rn
                leay    16,x
                lbsr    hy_fext
                lbcs    hdl_x
                bra     hdl_rn
hdl_xb          ldd     11,x            ; an extent block chain
hdl_bl          std     hy_bx,pcr
                beq     hdl_rn
                lbsr    hy_dl
                leax    rw4,pcr
                lbsr    raw_at
                lbcs    hdl_x
                lda     rw4+2,pcr
                sta     hy_k,pcr
                leay    rw4+8,pcr
hdl_be          tst     hy_k,pcr
                beq     hdl_bn
                pshs    y
                lbsr    hy_fext
                puls    y
                bcs     hdl_x
                leay    6,y
                dec     hy_k,pcr
                bra     hdl_be
hdl_bn          ldd     rw4+4,pcr       ; the next block; this one freed
                pshs    d
                ldd     hy_bx,pcr
                std     hy_c0,pcr
                ldd     #1
                std     hy_ln,pcr
                lbsr    hy_frun
                puls    d
                bcs     hdl_x
                bra     hdl_bl
hdl_rn          inc     hy_r,pcr
                lda     hy_r,pcr
                cmpa    #7
                lblo    hdl_r
                leax    rw1,pcr         ; the descriptor cleared ("RD" gone),
                lbsr    zero            ;   then freed
                ldd     hy_a,pcr
                lbsr    hy_dl
                leax    rw1,pcr
                lbsr    wraw
                bcs     hdl_x
                ldd     hy_a,pcr
                std     hy_c0,pcr
                ldd     #1
                std     hy_ln,pcr
                lbsr    hy_frun
                bcs     hdl_x
                lbsr    hy_ffl
                bcs     hdl_x
                lbsr    w_hdr
                bcs     hdl_x
                lbra    hy_ok
hdl_x           rts
; hy_fext: Y = an extent (cluster 3, count 3): its clusters freed
hy_fext         ldd     1,y
                std     hy_c0,pcr
                ldd     4,y
                std     hy_ln,pcr
; hy_frun: hy_ln clusters from hy_c0 freed (the map sector in rw2 kept
; while they are in its group: hy_cur; hy_ffl writes it)
hy_frun         ldd     hy_ln,pcr
                beq     hfr_ok
                ldd     hy_c0,pcr       ; its group
                lsra
                lsra
                lsra
                cmpa    hy_cur,pcr
                beq     hfr_b
                pshs    a
                bsr     hy_ffl
                puls    a
                bcs     hfr_x
                sta     hy_cur,pcr
                tfr     a,b
                clra
                ldu     rv_ds,pcr
                addd    DS_MP,u
                leax    rw2,pcr
                lbsr    raw_at
                bcs     hfr_x
hfr_b           ldd     hy_c0,pcr       ; its byte: (c / 8) mod 256
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                leax    rw2,pcr
                abx
                lda     hy_c0+1,pcr
                lbsr    w_mask
                coma
                anda    ,x
                sta     ,x
                ldd     hy_c0,pcr       ; the Kernal's copy
                std     wt_c,pcr
                clr     wt_op,pcr
                lbsr    w_kbit
                ldd     hy_c0,pcr
                addd    #1
                std     hy_c0,pcr
                ldd     hy_ln,pcr
                subd    #1
                std     hy_ln,pcr
                bra     hy_frun
hfr_ok          andcc   #$FE
hfr_x           rts
; hy_ffl: the map sector in rw2 (group hy_cur; $FF none) written and its
; group summarised (wm_df)
hy_ffl          lda     hy_cur,pcr
                cmpa    #$FF
                beq     hfr_ok
                sta     wm_j,pcr
                leax    rw2,pcr
                stx     wm_mb,pcr
                lda     #$FF
                sta     hy_cur,pcr
                lbra    wm_fl

;----------------------------------------------------------------------
; hy_take: hy_want clusters wanted -> hy_c0, hy_ln (1 to hy_want) taken:
; the first group whose longest free run holds them all, else the
; longest run there is; its map sector (rw2) written, the group
; summarised (rw1, wm_df), the Kernal's copy kept. Carry set: none free.
hy_take         ldu     rv_ds,pcr       ; the group table (32 groups at most)
                ldd     DS_MP,u
                addd    DS_GR,u
                leax    rw1,pcr
                lbsr    raw_at
                lbcs    htk_x
                ldd     #0
                std     hy_bl,pcr
                clr     hy_g,pcr
htk_l           ldu     rv_ds,pcr
                ldb     hy_g,pcr
                clra
                cmpd    DS_GR,u
                bhs     htk_e
                lslb
                lslb
                leax    rw1,pcr
                abx
                ldd     2,x             ; its longest run
                cmpd    hy_want,pcr
                bhs     htk_f
                cmpd    hy_bl,pcr
                bls     htk_n
                std     hy_bl,pcr
                lda     hy_g,pcr
                sta     hy_bg,pcr
htk_n           inc     hy_g,pcr
                bra     htk_l
htk_f           ldd     hy_want,pcr
                std     hy_ln,pcr
                lda     hy_g,pcr
                sta     hy_bg,pcr
                bra     htk_m
htk_e           ldd     hy_bl,pcr
                bne     htk_s
                ldx     #INSUFF_SPACE
                orcc    #1
                rts
htk_s           std     hy_ln,pcr
htk_m           ldb     hy_bg,pcr       ; its map sector
                clra
                ldu     rv_ds,pcr
                addd    DS_MP,u
                leax    rw2,pcr
                lbsr    raw_at
                lbcs    htk_x
                ldd     #0              ; the first free run of hy_ln
                std     hy_i,pcr
                std     hy_cnt,pcr
                leax    rw2,pcr
                lda     #$80
                sta     hy_m,pcr
hts_l           lda     ,x
                anda    hy_m,pcr
                bne     hts_u
                ldd     hy_cnt,pcr
                bne     hts_c
                ldd     hy_i,pcr
                std     hy_st,pcr
hts_c           ldd     hy_cnt,pcr
                addd    #1
                std     hy_cnt,pcr
                cmpd    hy_ln,pcr
                beq     hts_f
                bra     hts_n
hts_u           ldd     #0
                std     hy_cnt,pcr
hts_n           ldd     hy_i,pcr
                addd    #1
                std     hy_i,pcr
                cmpd    #2048
                beq     hts_bad
                lsr     hy_m,pcr
                bne     hts_l
                lda     #$80
                sta     hy_m,pcr
                leax    1,x
                bra     hts_l
hts_bad         ldx     #BAD_BAM        ; (the summary was wrong)
                orcc    #1
                rts
hts_f           ldb     hy_bg,pcr       ; its first cluster: g x 2048 + st
                clra
                tfr     b,a
                clrb
                lsla
                lsla
                lsla
                addd    hy_st,pcr
                std     hy_c0,pcr
                ldd     hy_st,pcr       ; its bits set
                std     hy_i,pcr
                ldd     hy_ln,pcr
                std     hy_cnt,pcr
htm_l           ldd     hy_i,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                leax    rw2,pcr
                leax    d,x
                lda     hy_i+1,pcr
                lbsr    w_mask
                ora     ,x
                sta     ,x
                ldd     hy_i,pcr
                addd    #1
                std     hy_i,pcr
                ldd     hy_cnt,pcr
                subd    #1
                std     hy_cnt,pcr
                bne     htm_l
                lda     hy_bg,pcr       ; written, summarised
                sta     wm_j,pcr
                leax    rw2,pcr
                stx     wm_mb,pcr
                lbsr    wm_fl
                bcs     htk_x
                ldd     hy_c0,pcr       ; the Kernal's copy
                std     hy_i,pcr
                ldd     hy_ln,pcr
                std     hy_cnt,pcr
htk_k           ldd     hy_i,pcr
                std     wt_c,pcr
                lda     #1
                sta     wt_op,pcr
                lbsr    w_kbit
                ldd     hy_i,pcr
                addd    #1
                std     hy_i,pcr
                ldd     hy_cnt,pcr
                subd    #1
                std     hy_cnt,pcr
                bne     htk_k
                ldd     hy_c0,pcr
                andcc   #$FE
htk_x           rts

;----------------------------------------------------------------------
; 5 HyGrow
hy_grow         ldd     #0
                std     wm_df,pcr
                ldx     hy_pb,pcr
                ldd     4,x
                lbeq    hy_ok
                std     hy_n,pcr
                std     hy_add,pcr
                lbsr    hy_rec
                bcs     hgr_x
                lda     9,x             ; a new record: an empty entry
                anda    #1
                bne     hgr_l
                ldb     #23
hgr_z           clr     b,x
                decb
                bpl     hgr_z
                lda     #1
                sta     9,x
hgr_l           ldd     hy_n,pcr
                beq     hgr_d
                std     hy_want,pcr
                lbsr    hy_take
                bcs     hgr_x
                lbsr    hy_app
                bcs     hgr_x
                ldd     hy_n,pcr
                subd    hy_ln,pcr
                std     hy_n,pcr
                bra     hgr_l
hgr_d           ldx     hy_e,pcr        ; its size: + clusters x 256
                ldd     1,x
                addd    hy_add,pcr
                std     1,x
                bcc     hgr_s
                inc     ,x
hgr_s           ldd     rw3+$2C,pcr     ; the file's size too
                addd    hy_add,pcr
                std     rw3+$2C,pcr
                bcc     hgr_t
                inc     rw3+$2B,pcr
hgr_t           lda     hy_r,pcr        ; records: one more than the highest
                inca
                cmpa    rw3+$26,pcr
                bls     hgr_w
                sta     rw3+$26,pcr
hgr_w           lbsr    hy_wrd
                bcs     hgr_x
                lbsr    w_hdr
                bcs     hgr_x
                lbra    hy_ok
hgr_x           rts

; hy_app: the run hy_c0, hy_ln (unwritten) put after the record's
; extents (hy_e): one or two in the entry, then an extent block chain
hy_app          ldx     hy_e,pcr
                lda     8,x
                beq     hap_0
                cmpa    #1
                beq     hap_1
                cmpa    #2
                beq     hap_2
                cmpa    #$80
                lbeq    hap_b
                lbra    hy_bad
hap_0           inc     8,x
                leay    10,x
                lbra    hy_put
hap_1           leay    10,x
                lbsr    hy_mrg
                lbcc    hap_ok
                ldx     hy_e,pcr
                inc     8,x
                leay    16,x
                lbra    hy_put
hap_2           leay    16,x
                lbsr    hy_mrg
                bcc     hap_ok
                ldd     hy_c0,pcr       ; a third: the entry's two and it
                pshs    d               ;   into an extent block
                ldd     hy_ln,pcr
                pshs    d
                ldd     #1
                std     hy_want,pcr
                lbsr    hy_take
                puls    x,y             ; (X = the run's length, Y its start)
                bcs     hap_x
                stx     hy_ln,pcr
                sty     hy_c0,pcr
                std     hy_bx,pcr
                leax    rw4,pcr
                lbsr    zero
                ldd     #$5258          ; "RX", 3 extents
                std     rw4,pcr
                lda     #3
                sta     rw4+2,pcr
                ldx     hy_e,pcr
                leax    10,x
                leay    rw4+8,pcr
                ldb     #12
hap_c           lda     ,x+
                sta     ,y+
                decb
                bne     hap_c
                leay    rw4+20,pcr
                bsr     hy_put
                bsr     hap_wb
                bcs     hap_x
                ldx     hy_e,pcr        ; the entry: $80, the block
                lda     #$80
                sta     8,x
                clr     10,x
                ldd     hy_bx,pcr
                std     11,x
                ldb     #13
hap_z           clr     b,x
                incb
                cmpb    #22
                blo     hap_z
hap_ok          andcc   #$FE
hap_x           rts
; hap_wb: rw4 sealed, written to block hy_bx
hap_wb          ldd     hy_bx,pcr
                lbsr    hy_dl
                leax    rw4,pcr
                lbra    wseal
; hy_put: Y -> an extent: hy_c0, hy_ln, unwritten
hy_put          clr     ,y
                ldd     hy_c0,pcr
                std     1,y
                lda     #$80
                sta     3,y
                ldd     hy_ln,pcr
                std     4,y
                andcc   #$FE
                rts
; hy_mrg: Y -> an extent: carry clear if the run (hy_c0, hy_ln) follows
; it and it is unwritten (it is extended)
hy_mrg          lda     3,y
                cmpa    #$80
                bne     hmg_n
                tst     ,y
                bne     hmg_n
                ldd     1,y
                addd    4,y
                bcs     hmg_n
                cmpd    hy_c0,pcr
                bne     hmg_n
                ldd     4,y
                addd    hy_ln,pcr
                bcs     hmg_n
                std     4,y
                andcc   #$FE
                rts
hmg_n           orcc    #1
                rts
; hap_b: an extent block chain: to its last block
hap_b           ldd     11,x
hab_l           std     hy_bx,pcr
                lbsr    hy_dl
                leax    rw4,pcr
                lbsr    raw_at
                bcs     hap_x
                ldd     rw4+4,pcr
                bne     hab_l
                lda     rw4+2,pcr       ; its last extent
                beq     hab_a
                deca
                ldb     #6
                mul
                addd    #8
                leay    rw4,pcr
                leay    d,y
                bsr     hy_mrg
                bcc     hap_wb
hab_a           lda     rw4+2,pcr       ; room for one more?
                cmpa    #NX
                bhs     hab_n
                ldb     #6
                mul
                addd    #8
                leay    rw4,pcr
                leay    d,y
                lbsr    hy_put
                inc     rw4+2,pcr
                lbra    hap_wb
hab_n           ldd     hy_c0,pcr       ; a new block after it
                pshs    d
                ldd     hy_ln,pcr
                pshs    d
                ldd     #1
                std     hy_want,pcr
                lbsr    hy_take
                puls    x,y
                lbcs    hap_x
                stx     hy_ln,pcr
                sty     hy_c0,pcr
                pshs    d               ; the new block's cluster
                clr     rw4+3,pcr
                std     rw4+4,pcr
                lbsr    hap_wb          ; the last one names it
                puls    d
                lbcs    hap_x
                std     hy_bx,pcr
                leax    rw4,pcr
                lbsr    zero
                ldd     #$5258
                std     rw4,pcr
                lda     #1
                sta     rw4+2,pcr
                leay    rw4+8,pcr
                lbsr    hy_put
                lbra    hap_wb

;----------------------------------------------------------------------
; 6 HyRuns
hy_runs         ldx     hy_pb,pcr
                ldd     4,x
                std     hy_out,pcr
                ldd     6,x
                std     hy_max,pcr
                ldd     #0
                std     hy_cnt,pcr
                lbsr    hy_rec
                bcs     hru_x
                lda     9,x
                anda    #1
                lbeq    hy_inv          ; no such record
                lda     8,x
                beq     hru_d
                cmpa    #$80
                beq     hru_b
                leay    10,x
                bsr     hy_emit
                bcs     hru_d
                ldx     hy_e,pcr
                lda     8,x
                eora    #2              ; (2026-12-27: was CMPA, which set the
                bne     hru_d           ;   carry for one extent: an error)
                leay    16,x
                bsr     hy_emit
                bra     hru_d
hru_b           ldd     11,x
hru_bl          std     hy_bx,pcr
                beq     hru_d
                lbsr    hy_dl
                leax    rw4,pcr
                lbsr    raw_at
                bcs     hru_x
                lda     rw4+2,pcr
                sta     hy_k,pcr
                leay    rw4+8,pcr
hru_be          tst     hy_k,pcr
                beq     hru_bn
                bsr     hy_emit
                bcs     hru_d
                leay    6,y
                dec     hy_k,pcr
                bra     hru_be
hru_bn          ldd     rw4+4,pcr
                bra     hru_bl
hru_d           pshs    cc,x            ; U = the runs given
                ldx     hy_pb,pcr
                ldd     hy_cnt,pcr
                std     6,x
                puls    cc,x
                bcs     hru_x
                lbra    hy_ok
hru_x           rts
; hy_emit: Y -> an extent: a run (its first LSN, its sectors) given, if
; there is room (else carry set, X BFR_OVERFLOW). Y kept.
hy_emit         ldd     hy_cnt,pcr
                cmpd    hy_max,pcr
                bhs     hem_f
                addd    #1
                std     hy_cnt,pcr
                ldx     hy_out,pcr
                ldd     1,y
                ldu     rv_ds,pcr
                addd    DS_ZS,u
                std     1,x
                lda     ,y
                adca    #0
                sta     ,x
                ldd     3,y
                std     3,x
                lda     5,y
                sta     5,x
                leax    6,x
                stx     hy_out,pcr
                andcc   #$FE
                rts
hem_f           ldx     #BFR_OVERFLOW
                orcc    #1
                rts

                endc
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
crc_c           pshs    x               ; (2026-12-27: a byte at a time, by MUL; a
                leas    -3,s            ;   bit at a time it took 0.1 s a sector)
                ldd     #254*256+$FF
                sta     2,s             ; the bytes left
                lda     #$FF            ; D = the CRC
cr_byte         stb     1,s
                eora    ,x+             ; t = its high byte EOR this one,
                sta     ,s              ;   EOR a 16th of that
                lsra
                lsra
                lsra
                lsra
                eora    ,s
                sta     ,s
                ldb     #32             ; the CRC = its low byte * 256
                mul                     ;   EOR t EOR t * 32 EOR t * 4096
                eorb    ,s
                eora    1,s
                sta     1,s
                lda     ,s
                lsla
                lsla
                lsla
                lsla
                eora    1,s
                dec     2,s
                bne     cr_byte
                std     cr_v,pcr
                leas    3,s
                puls    x,pc

;----------------------------------------------------------------------
; data
;----------------------------------------------------------------------
wv_lsn          fdb     0
hm_op           fcb     0               ; (2026-12-26) the call (A)
hy_pb           fdb     0               ; HyFS's own calls (hy_*)
hy_a            fdb     0
hy_d            fdb     0
hy_p            fdb     0
hy_r            fcb     0
hy_e            fdb     0
hy_n            fdb     0
hy_add          fdb     0
hy_want         fdb     0
hy_c0           fdb     0
hy_ln           fdb     0
hy_st           fdb     0
hy_i            fdb     0
hy_cnt          fdb     0
hy_bl           fdb     0
hy_bg           fcb     0
hy_g            fcb     0
hy_m            fcb     0
hy_k            fcb     0
hy_cur          fcb     $FF
hy_bx           fdb     0
hy_out          fdb     0
hy_max          fdb     0
wv_buf          fdb     0
wv_wr           fdb     0
w_rd            fdb     0
rv_ds           fdb     0
w_rngw          fdb     0
w_inrw          fdb     0
w_nul           fcb     0
w_b4            fdb     0               ; (2026-12-22) the HyFS module's rw1:
                                        ;   a buffer it doesn't use while
                                        ;   writing (a page less here)
cr_v            fdb     0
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
