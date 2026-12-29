; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hyfsview.asm - "HyFS" (2026-12-20): TIGER's first reader of HyFS volumes
; (docs/hyfs.md, "TIGER's RBF view"). Until the Kernal's file calls have
; a HyFS path of their own, a HyFS volume is shown to them as an RBF
; volume, sector by sector, under the I/O Manager's ReadLSN (bv_fs: the
; I/O Manager calls here first when this is loaded):
;
;   LSN 0                an RBF identification sector, made from the header
;   LSN 1 .. sectors/2048  an RBF allocation map, a bit a sector, from the
;                          HyFS map (the metadata and the header's copy used)
;   below the clusters   zeros
;   a descriptor's sector  an RBF file descriptor: its record 0's extents as
;                          RBF segments; a folder's, its blocks
;   the sector after it  (512-byte clusters and up) a small file's bytes, or
;                          a small folder's entries, kept in the descriptor
;   a folder's blocks    RBF folder sectors: 8 entries of 32 bytes
;   anything else        as it is on the disk (files' data)
;
; Read only: WriteLSN on a HyFS volume answers WR_PR_ON. Loaded by the
; Drivers module (apps/drivers.asm) into pages of its own when a drive of
; another kind than a floppy is set up; never let go. A drive's LSN 0 read
; tells it whether the drive holds a HyFS volume (its "HyFS" mark, format
; 1, clusters of 512 bytes or more, 65535 sectors at most).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosvars.inc"
                include "rbsyms.inc"
                include "geosapi.inc"   ; (2026-12-26) SetDevice

; a drive's state (dv_ent: 12 bytes each)
DS_ON           equ     0               ; 1: a HyFS volume
DS_ZS           equ     1               ; its clusters' first sector
DS_SH           equ     3               ; S (2^S sectors a cluster)
DS_NC           equ     4               ; clusters
DS_NS           equ     6               ; sectors
DS_RM           equ     8               ; the RBF map's last sector (LSN)
DS_T            equ     10              ; the sectors shown used: all but the
                                        ;   free ones, at the end
DS_MP           equ     12              ; (2026-12-21) the HyFS map's first
                                        ;   sector
DS_GR           equ     14              ; its groups (the group table follows)
DS_TC           equ     16              ; (2026-12-26) 1: its temporary files
                                        ;   emptied since start-up (HyFS
                                        ;   Write's first HyTemp does it)
DS_BL           equ     17              ; (2026-12-26) the bootstrap area's
DS_BN           equ     19              ;   first LSN and sectors (0: none)
DS_SZ           equ     21
NRANGE          equ     16              ; folders' blocks remembered
RG_SZ           equ     7               ;   (drive + 1, first LSN, sectors,
                                        ;   the folder's descriptor)
; RBF
FD_ATT          equ     $00
FD_OWN          equ     $01
FD_DAT          equ     $03
FD_LNK          equ     $08
FD_SIZ          equ     $09
FD_DCR          equ     $0D
FD_SEG          equ     $10
FD_NSEG         equ     48

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     rv_exports
                fdb     0
mod_name        fcs     "HyFS"
rv_exports      fdb     rv_start

; its start: the I/O Manager's hook to the table below
rv_start        leax    rv_tab,pcr
                stx     bv_fs
                rts
rv_tab          lbra    rv_read        ; D = LSN, X = buffer, Y = the plain
                lbra    rv_write        ;   read (write): the I/O Manager's
                lbra    rv_isw          ; (2026-12-21) File Tools': a drive
                                        ;   to write to?
hw_ptr          fdb     0               ; +9: the writer's descriptor, File
                                        ;   Tools' (0 none), set there
                lbra    rv_rawr         ; +11 (2026-12-26) raw sectors for the
                lbra    rv_raww         ; +14   memory manager, past the view
                lbra    rv_hy           ; +17 HyFS's own calls (File Tools')
                lbra    rv_boot         ; +20 (2026-12-26) the bootstrap area
                fcb     0               ; +23 (2026-12-27) 1: the writer is always
                                        ;   there (drivers/hyfsgate.asm's table)

;----------------------------------------------------------------------
; rv_boot (2026-12-26): A = a drive -> B:X = its HyFS volume's bootstrap
; area's first LSN (B 0 while sector numbers are 16 bits), Y = its sectors
; (256: 64K). The memory manager pages $010000-$01FFFF of the 24-bit space
; to it through rv_rawr/rv_raww from start-up, before anything can be
; allocated (docs/hyfs.md). Carry set, X = INSUFF_SPACE: not a mounted
; HyFS volume, or none (an older volume: hyfs.py boot adds one).
;----------------------------------------------------------------------
rv_boot         pshs    u
                leau    dv_ent,pcr
                anda    #3
                ldb     #DS_SZ
                mul
                leau    d,u
                lda     DS_ON,u
                deca
                bne     rb_no
                ldy     DS_BN,u
                beq     rb_no
                ldx     DS_BL,u
                clrb
                andcc   #$FE
                puls    u,pc
rb_no           ldx     #INSUFF_SPACE
                orcc    #1
                puls    u,pc

;----------------------------------------------------------------------
; (2026-12-26) memory backed by HyFS files (docs/hyfs.md, "Temporary
; files"): no swap file, no swap partition.
; rv_rawr, rv_raww: A = a drive, B:X = its first LSN (24 bits; B must be 0
; while the Kernal's sector numbers are 16 bits), Y = the buffer, U = the
; sectors: read (written) as they are on the disk, past the view: no HyFS
; Write, no load, no allocation, a page's bytes never taken for a
; descriptor. Carry set, X = the error. The drive and its folder kept.
;----------------------------------------------------------------------
rv_rawr         clr     rr_op,pcr
                bra     rr_go
rv_raww         pshs    a
                lda     #1
                sta     rr_op,pcr
                puls    a
rr_go           tstb
                bne     rr_big
                pshs    a,x,y,u         ; 0 drive, 1 LSN, 3 buffer, 5 sectors
                lda     curDrive
                sta     rr_dr,pcr
                lda     ,s
                cmpa    curDrive
                beq     rr_l
                jsr     SetDevice
                bcs     rr_e
rr_l            ldd     5,s             ; sectors left
                beq     rr_ok
                subd    #1
                std     5,s
                ldd     1,s
                ldx     3,s
                lbsr    rr_one
                bcs     rr_e
                ldd     1,s
                addd    #1
                std     1,s
                ldd     3,s
                addd    #256
                std     3,s
                bra     rr_l
rr_ok           andcc   #$FE
rr_e            pshs    cc,x
                lda     rr_dr,pcr
                cmpa    curDrive
                beq     rr_x
                jsr     SetDevice
rr_x            puls    cc,x
                leas    7,s
                rts
rr_big          ldx     #INSUFF_SPACE   ; (past 16MB: the Kernal's 24-bit path)
                orcc    #1
                rts
; rr_one: D = LSN, X = buffer: one sector, rr_op 0 read, 1 write, past the
; view (rv_pass)
rr_one          tst     rr_op,pcr
                bne     pr_wr
; pr_rd, pr_wr: D = LSN, X = buffer: read (written) plainly through the
; Kernal's ReadLSN (WriteLSN), the view standing aside (rv_pass)
pr_rd           inc     rv_pass,pcr
                jsr     rbf_read_lsn
                bra     pr_x
pr_wr           inc     rv_pass,pcr
                jsr     rbf_write_lsn
pr_x            pshs    cc
                dec     rv_pass,pcr
                puls    cc,pc
rr_op           fcb     0
rr_dr           fcb     0
rv_pass         fcb     0

;----------------------------------------------------------------------
; rv_hy (2026-12-26): HyFS's own calls, from File Tools (curDrive, the
; writer loaded: hw_ptr): A = the call (4 HyTemp, 5 HyGrow, 6 HyRuns,
; 7 HyDel), X = the caller's registers as PSHS D,X,Y,U left them (read
; and written back: drivers/hyfswrite.asm, hy_*). Carry set, X = the
; error.
;----------------------------------------------------------------------
rv_hy           pshs    a
                lbsr    ds_cur
                stu     rv_ds,pcr
                lda     DS_ON,u         ; HyFS, 256-byte clusters
                deca
                bne     rh_ro
                tst     DS_SH,u
                bne     rh_ro
                stx     hy_pb,pcr
                leax    pr_wr,pcr       ; the writer's plain read and write:
                stx     wv_wr,pcr       ;   the view standing aside
                leax    pr_rd,pcr
                stx     rv_rd,pcr
                ldx     hw_ptr,pcr
                beq     rh_ro
                lda     ,x
                cmpa    #$FF
                beq     rh_ro
                puls    a
                leau    wv_ctx,pcr
                jmp     [4,x]
rh_ro           puls    a
                ldx     #WR_PR_ON
                orcc    #1
                rts

;----------------------------------------------------------------------
; WriteLSN (2026-12-21): written through the view (docs/hyfs.md, "Writing
; through the view"): each RBF sector the Kernal writes is turned back
; into HyFS. 256-byte clusters only; volumes with larger ones, LSN 0 and
; the header's copy are read only (WR_PR_ON).
;   the RBF map           wm_map: into the HyFS map, the groups, the header
;   a HyFS descriptor     wd_fd: its size, times and record 0's extents
;   a folder's block      wd_dir: HyFS entries (an FD not yet one made one)
;   anything else         as it is (data, or an FD not yet in a folder)
;----------------------------------------------------------------------
rv_write        tst     rv_pass,pcr     ; (2026-12-26) raw: as it is
                beq     rvw_0
                jmp     ,y
rvw_0           std     wv_lsn,pcr
                stx     wv_buf,pcr
                sty     wv_wr,pcr
                lbsr    ds_cur
                stu     rv_ds,pcr
                tst     DS_ON,u
                bne     rvw_h
                ldd     wv_lsn,pcr      ; not HyFS: as it is
                ldx     wv_buf,pcr
                jmp     ,y
rvw_h           ldx     hw_ptr,pcr      ; the writer: loaded by File Tools for
                beq     rvw_ro          ;   its calls (hw_ptr, +9), or not at
                lda     ,x              ;   all: it sorts the sector and
                cmpa    #$FF            ;   writes it
                beq     rvw_ro
                lda     #1              ; (A = 1: a write; 0 the load alone)
                leau    wv_ctx,pcr      ; (U = this module's part)
                jmp     [4,x]
rvw_ro          ldx     #WR_PR_ON
                orcc    #1
wv_x            rts

;----------------------------------------------------------------------
; rv_isw, hw_ptr (2026-12-21): File Tools' calls (apps/filetools.asm):
; rv_isw: Z set if the current drive is HyFS with 256-byte clusters (a
; writer wanted); hw_ptr (rv_tab+9): the writer's descriptor ("HyFS Write",
; drivers/hyfswrite.asm, loaded by File Tools), 0 none. Registers kept.
;----------------------------------------------------------------------
rv_isw          pshs    d,x,u
                lbsr    ds_cur
                lda     DS_ON,u         ; (1: on)
                deca
                bne     rvi_x
                tst     DS_SH,u
rvi_x           puls    d,x,u,pc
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
; rv_rngw (the writer's): X = a folder's RBF FD, D = its LSN: its
; sectors remembered as its blocks
rv_rngw         std     rv_lsn,pcr
                stx     rv_buf,pcr
                bsr     nsegs
                stb     mf_ns,pcr
                lbra    rng_fd
; rv_inrw (the writer's): D = an LSN, X = its sector as it is on the disk:
; carry clear if a folder's block,
; U its entry (5,u its folder's FD)
rv_inrw         std     rv_lsn,pcr
                lbra    in_rng

;----------------------------------------------------------------------
; ReadLSN
;----------------------------------------------------------------------
rv_read         tst     rv_pass,pcr     ; (2026-12-26) raw: as it is
                beq     rvr_0
                jmp     ,y
rvr_0           std     rv_lsn,pcr
                stx     rv_buf,pcr
                sty     rv_rd,pcr
                lbsr    ds_cur          ; U = the drive's state
                stu     rv_ds,pcr
                ldd     rv_lsn,pcr
                lbeq    rv_lsn0
                tst     DS_ON,u
                bne     rvr_v
                ldx     rv_buf,pcr      ; not HyFS: as it is
                jmp     [rv_rd,pcr]
rvr_v           cmpd    DS_RM,u         ; the RBF map
                lbls    rv_map
                cmpd    DS_ZS,u         ; below the clusters: zeros
                bhs     rvr_c
                ldx     rv_buf,pcr
                lbsr    zero
                lbra    ok
rvr_c           lbsr    raw             ; the sector itself
                lbcs    rv_x
                ldu     rv_ds,pcr       ; its place in its cluster
                ldd     rv_lsn,pcr
                subd    DS_ZS,u
                pshs    b
                ldb     DS_SH,u
                lbsr    lmask           ; A = 2^S - 1
                anda    ,s+
                bne     rvr_2
                ldx     rv_buf,pcr      ; a cluster's first: a descriptor?
                lbsr    isdesc
                bcs     rvr_fb
                lbsr    cp_w1           ; yes: an RBF FD in its place
                lbra    mk_fd
rvr_2           cmpa    #1              ; the second: a small one's bytes?
                bne     rvr_fb
                ldd     rv_lsn,pcr
                subd    #1
                leax    rw1,pcr
                lbsr    raw_at
                bcs     rvr_fb0
                leax    rw1,pcr
                lbsr    isdesc
                bcs     rvr_fb0
                lda     rw1+$27,pcr
                cmpa    #2              ; (kept in the descriptor)
                bne     rvr_fb0
                lbra    mk_inl
rvr_fb0
rvr_fb          ldx     rv_buf,pcr
                lbsr    in_rng          ; a folder's block?
                lbcs    ok
                ldx     rv_buf,pcr      ; yes: as an RBF folder sector
                lbsr    cp_w1
                leax    rw1,pcr
                ldb     #$FE
                lbsr    dir_sec
                lbra    ok

;----------------------------------------------------------------------
; LSN 0: read; a HyFS header makes the drive HyFS and becomes an RBF
; identification sector; anything else, the drive not HyFS
;----------------------------------------------------------------------
rv_lsn0         lbsr    raw
                lbcs    rv_x
                ldu     rv_ds,pcr
                clr     DS_ON,u
                lbsr    rng_clr
                ldx     rv_buf,pcr
                ldd     ,x
                cmpd    #$4879          ; "Hy"
                bne     rvl_no
                ldd     2,x
                cmpd    #$4653          ; "FS"
                bne     rvl_no
                lda     4,x             ; format 1
                cmpa    #1
                bne     rvl_no
                lda     6,x             ; S 0-7 (2026-12-21: 0 too, TIGER's
                cmpa    #7              ;   format; its map shown exactly)
                lbhi    ok
                ldd     8,x             ; 65535 sectors at most
                bne     rvl_no
                lda     7,x             ; one zone
                cmpa    #1
rvl_no          lbne    ok
                ldu     rv_ds,pcr
                lda     6,x
                sta     DS_SH,u
                ldd     10,x
                std     DS_NS,u
                ldd     $80+2,x         ; zone 0: its first sector (low word)
                std     DS_ZS,u
                ldd     $80+5,x         ; its clusters (low word)
                std     DS_NC,u
                ldd     $80+12,x        ; its map's first sector (low word)
                std     DS_MP,u
                ldd     $80+14,x        ; its groups
                std     DS_GR,u
                clr     DS_BN,u         ; (2026-12-26) the bootstrap area: the
                clr     DS_BN+1,u       ;   header's $28 (cluster) and $2C
                tst     DS_SH,u         ;   (clusters); 256-byte clusters only
                bne     l0_nb
                ldd     $28,x
                bne     l0_nb
                tst     $2C,x
                bne     l0_nb
                ldd     $2D,x
                beq     l0_nb
                std     DS_BN,u
                ldd     $2A,x
                addd    DS_ZS,u
                std     DS_BL,u
l0_nb           ldd     $80+8,x         ; its free clusters (low word)
                std     DS_T,u          ;   x 2^S: free sectors
                ldb     DS_SH,u
                stb     cl_k,pcr
                beq     l0_f0           ; (S = 0: sectors = clusters)
l0_f            ldd     DS_T,u
                lslb
                rola
                std     DS_T,u
                dec     cl_k,pcr
                bne     l0_f
l0_f0           ldd     DS_NS,u         ; T = sectors - free ones
                subd    DS_T,u
                std     DS_T,u
                ldd     DS_NS,u         ; the RBF map: sectors / 2048, up
                lsra
                lsra
                lsra
                tfr     a,b
                clra
                std     DS_RM,u
                ldd     DS_NS,u
                anda    #7
                bne     l0_r1
                tstb
                beq     l0_r2
l0_r1           ldd     DS_RM,u
                addd    #1
                std     DS_RM,u
l0_r2           inc     DS_ON,u
                lbsr    cp_w1           ; the header, then the RBF sector
                ldx     rv_buf,pcr
                lbsr    zero
                ldu     rv_ds,pcr
                ldd     DS_NS,u
                std     $01,x           ; DD.TOT
                lda     #18             ; DD.TKS
                sta     $03,x
                ldd     DS_NS,u         ; DD.MAP: bytes (sectors / 8, up)
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                std     $04,x
                lda     DS_NS+1,u
                anda    #7
                beq     l0_m
                ldd     $04,x
                addd    #1
                std     $04,x
l0_m
                ldd     #1              ; DD.BIT
                std     $06,x
                ldd     rw1+$0E,pcr      ; DD.DIR: the root's descriptor
                lbsr    c2lsn
                std     $09,x
                ldd     rw1+$25,pcr      ; DD.DSK: the volume's ID
                std     $0E,x
                lda     #18             ; DD.SPT
                sta     $12,x
                lda     #$FF            ; DD.ATT
                sta     $0D,x
                leay    rw1+$1B,pcr      ; DD.DAT: made
                leau    $1A,x
                lbsr    rtime
                leay    rw1+$40,pcr      ; DD.NAM
                leau    $1F,x
                ldb     #32
                lbsr    rname
                lbra    ok

;----------------------------------------------------------------------
; the RBF map: sector rv_lsn - 1, a bit a sector, 1 used. Read only, it
; need only count right (CalcBlksFree): the volume's free sectors shown at
; its end, every sector before them used
;----------------------------------------------------------------------
rv_map          ldu     rv_ds,pcr       ; (2026-12-21) S = 0: exactly
                tst     DS_SH,u
                beq    xm_map
                ldd     rv_lsn,pcr
                subd    #1
                tfr     b,a             ; its first sector: (n - 1) x 2048
                clrb
                lsla
                lsla
                lsla
                std     mp_n,pcr
                ldx     rv_buf,pcr
mp_l            ldu     rv_ds,pcr
                ldd     DS_T,u          ; T - n: the used ones left
                subd    mp_n,pcr
                bls     mp_0            ; (none: free)
                cmpd    #8
                bhs     mp_ff
                lda     #0              ; 1-7: the top B bits
mp_p            lsra
                ora     #$80
                decb
                bne     mp_p
                bra     mp_s
mp_ff           lda     #$FF
                bra     mp_s
mp_0            clra
mp_s            sta     ,x+
                ldd     mp_n,pcr
                addd    #8
                std     mp_n,pcr
                tfr     x,d
                subd    rv_buf,pcr
                cmpd    #256
                blo     mp_l
                lbra    ok

;----------------------------------------------------------------------
; xm_map (2026-12-21): the RBF map exactly, for 256-byte clusters: map
; byte g (LSNs 8g-8g+7) is $FF below the zone (its first sector a
; multiple of 8) and past its clusters, else the HyFS map's byte g - zs/8
;----------------------------------------------------------------------
xm_map          lda     #$FF            ; (no HyFS map sector in rw1 yet)
                sta     xm_s,pcr
                ldd     rv_lsn,pcr      ; g = (n - 1) x 256
                subd    #1
                tfr     b,a
                clrb
                std     mp_n,pcr
                ldx     rv_buf,pcr
xm_l            ldu     rv_ds,pcr
                ldd     DS_ZS,u         ; k = g - zs / 8
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                pshs    d
                ldd     mp_n,pcr
                subd    ,s++
                blo     xm_ff           ; below the zone
                pshs    d               ; past the clusters: k >= nc / 8
                ldd     DS_NC,u
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                cmpd    ,s
                bhi     xm_in
                bne     xm_ff2
                lda     DS_NC+1,u       ; (k = nc / 8: a part byte?)
                anda    #7
                beq     xm_ff2
xm_in           puls    d               ; the HyFS map sector of k
                pshs    b
                cmpa    xm_s,pcr
                beq     xm_g
                sta     xm_s,pcr
                pshs    x
                tfr     a,b
                clra
                addd    DS_MP,u
                leax    rw1,pcr
                lbsr    raw_at
                bcs     xm_e
                puls    x
xm_g            puls    b
                clra                    ; (B unsigned)
                leau    rw1,pcr
                leau    d,u
                lda     ,u
                bra     xm_s0
xm_ff2          leas    2,s
xm_ff           lda     #$FF
xm_s0           sta     ,x+
                ldd     mp_n,pcr
                addd    #1
                std     mp_n,pcr
                tfr     x,d
                subd    rv_buf,pcr
                cmpd    #256
                blo     xm_l
                lbra    ok
xm_e            leas    3,s             ; (X = the error, carry set)
                rts

;----------------------------------------------------------------------
; mk_fd: rw1 = a descriptor: an RBF FD of it into rv_buf
;----------------------------------------------------------------------
mk_fd           lda     rw1+3,pcr       ; (its kind kept: rw1 is used for
                sta     mf_kd,pcr       ;   its index and extent blocks)
                ldx     rv_buf,pcr
                lbsr    zero
                lda     #$3F            ; a file: read, write, execute
                ldb     rw1+3,pcr
                cmpb    #2
                bne     mf_a
                ldd     rw1+$22,pcr     ; a folder: the one it is in, which HyFS
                lbsr    clsn            ;   keeps in no ".." entry: its LSN in the
                std     $FC,x           ;   last segment's place (its count 0;
                                        ;   2026-12-29)
                lda     #$BF
mf_a            sta     FD_ATT,x
                ldd     rw1+4,pcr
                std     FD_OWN,x
                lda     #1
                sta     FD_LNK,x
                leay    rw1+$11,pcr      ; modified
                leau    FD_DAT,x
                lbsr    rtime
                leay    rw1+$0A,pcr      ; created: its date
                leau    FD_DCR,x
                lbsr    rtime3
                leau    FD_SEG,x
                stu     mf_seg,pcr
                clr     mf_ns,pcr
                lda     rw1+$27,pcr
                cmpa    #2              ; kept in the descriptor: the next
                bne     mf_t            ;   sector holds them
                ldd     rv_lsn,pcr
                addd    #1
                ldx     #1
                lbsr    seg_add
                ldx     rv_buf,pcr
                lda     rw1+3,pcr
                cmpa    #2
                bne     mf_if
                ldd     #256            ; a folder: one sector of 8
                bra     mf_is
mf_if           ldd     rw1+$2D,pcr      ; a file: its size
mf_is           std     FD_SIZ+2,x
                lbra    ok
mf_t            lbsr    rec0            ; record 0's entry into rent
                lbcs    ok              ; (none: an empty file)
                ldx     rv_buf,pcr
                ldd     rent+2,pcr      ; its size (65535 at most here)
                std     FD_SIZ+2,x
                ldd     rent,pcr
                std     FD_SIZ,x
                lda     rent+8,pcr      ; its extents
                beq     mf_x
                bmi     mf_xb
                leay    rent+10,pcr
                bsr     ext_add
                lda     rent+8,pcr
                cmpa    #2
                bne     mf_x
                leay    rent+16,pcr
                bsr     ext_add
                bra     mf_x
mf_xb           ldd     rent+11,pcr     ; in extent blocks
mf_bl           std     mf_c,pcr
                beq     mf_x
                lbsr    clsn
                leax    rw1,pcr
                lbsr    raw_at
                bcs     mf_x
                ldd     rw1,pcr
                cmpd    #$5258          ; "RX"
                bne     mf_x
                leay    rw1+8,pcr
                ldb     rw1+2,pcr
                stb     mf_k,pcr
mf_be           tst     mf_k,pcr
                beq     mf_bn
                pshs    y
                bsr     ext_add
                puls    y
                leay    6,y
                dec     mf_k,pcr
                bra     mf_be
mf_bn           ldd     rw1+4,pcr        ; the next block
                bra     mf_bl
mf_x            lda     mf_kd,pcr       ; a folder: its blocks remembered
                cmpa    #2
                bne     mf_xo
                lbsr    rng_fd
mf_xo           lbra    ok

; Y -> an extent (3: cluster, 3: count): an RBF segment
ext_add         pshs    y
                ldd     1,y             ; its cluster (low word) -> LSN
                lbsr    clsn
                pshs    d
                ldy     2,s
                ldd     4,y             ; its count (low word) x 2^S
                ldu     rv_ds,pcr
                ldb     DS_SH,u
                pshs    b
                ldd     4,y
ea_s            tst     ,s
                beq     ea_d
                lslb
                rola
                dec     ,s
                bra     ea_s
ea_d            leas    1,s
                tfr     d,x
                puls    d
                bsr     seg_add
                puls    y,pc
; D = first LSN, X = sectors: one more segment in the FD
seg_add         pshs    d
                lda     mf_ns,pcr
                cmpa    #FD_NSEG
                bhs     sa_x
                inc     mf_ns,pcr
                ldu     mf_seg,pcr
                clr     ,u
                puls    d
                std     1,u
                stx     3,u
                leau    5,u
                stu     mf_seg,pcr
                rts
sa_x            puls    d
                rts

; rec0: record 0's entry (rw1, a descriptor with a table) into rent;
; carry set if it has none
rec0            lda     rw1+$27,pcr
                bne     r0_i
                leay    rw1+$40,pcr      ; in the descriptor
                bra     r0_c
r0_i            ldd     rw1+$29,pcr      ; in the first index block
                lbsr    clsn
                leax    rw1,pcr
                lbsr    raw_at
                bcs     r0_n
                ldd     rw1,pcr
                cmpd    #$5249          ; "RI", records from 0
                bne     r0_n
                tst     rw1+2,pcr
                bne     r0_n
                leay    rw1+8,pcr
r0_c            leax    rent,pcr
                ldb     #24
r0_l            lda     ,y+
                sta     ,x+
                decb
                bne     r0_l
                lda     rent+9,pcr      ; in use?
                lsra
                bcc     r0_n
                andcc   #$FE
                rts
r0_n            orcc    #1
                rts

;----------------------------------------------------------------------
; mk_inl: rw1 = a descriptor keeping its bytes: the sector after it, as a
; file's bytes or a folder's RBF sector
;----------------------------------------------------------------------
mk_inl          ldx     rv_buf,pcr
                lbsr    zero
                lda     rw1+3,pcr
                cmpa    #2
                beq     mi_d
                ldb     rw1+$2E,pcr      ; a file: its bytes (190 at most)
                leay    rw1+$40,pcr
mi_c            tstb
                lbeq    ok
                lda     ,y+
                sta     ,x+
                decb
                bra     mi_c
mi_d            leax    rw1+$40,pcr      ; a folder: its entries
                ldb     rw1+$2E,pcr      ;   (as long as its size)
                bsr     dir_sec
                lbra    ok

;----------------------------------------------------------------------
; dir_sec: X = HyFS folder entries, B = their bytes at most: as an RBF
; folder sector (8 entries of 32 bytes) into rv_buf
;----------------------------------------------------------------------
dir_sec         stx     ds_p,pcr
                stb     ds_n,pcr
                ldx     rv_buf,pcr
                lbsr    zero
                stx     ds_o,pcr
                clr     ds_k,pcr
ds_l            lda     ds_k,pcr
                cmpa    #8
                bhs     ds_x
                tst     ds_n,pcr
                beq     ds_x
                ldx     ds_p,pcr
                lda     ,x              ; its length; 0: no more
                beq     ds_x
                cmpa    ds_n,pcr        ; (past the bytes given: no more)
                bhi     ds_x
                ldd     4,x             ; a free entry
                bne     ds_u
                ldd     6,x
                beq     ds_nx
ds_u            lda     9,x             ; in the Trash: not shown
                lsra
                bcs     ds_nx
                ldu     ds_o,pcr        ; its name, 29 at most, the last
                leay    15,x            ;   with bit 7 (bytes over 127 and
                ldb     1,x             ;   "/": _)
                beq     ds_nx
                cmpb    #29
                bls     ds_nm
                ldb     #29
ds_nm           lda     ,y+
                bpl     ds_ok
                lda     #'_
ds_ok           decb
                beq     ds_last
                sta     ,u+
                bra     ds_nm
ds_last         ora     #$80
                sta     ,u
                ldd     6,x             ; its descriptor (low word): LSN
                lbsr    c2lsn
                ldu     ds_o,pcr
                clr     $1D,u
                std     $1E,u
                leau    32,u
                stu     ds_o,pcr
                inc     ds_k,pcr
ds_nx           ldx     ds_p,pcr
                ldb     ,x
                pshs    b
                abx
                stx     ds_p,pcr
                ldb     ds_n,pcr        ; (the bytes left)
                subb    ,s+
                stb     ds_n,pcr
                bra     ds_l
ds_x            rts

;----------------------------------------------------------------------
; the folders' blocks remembered (NRANGE: drive, first LSN, sectors)
;----------------------------------------------------------------------
rng_fd          ldx     rv_buf,pcr      ; the FD just made: its segments
                leax    FD_SEG,x
                ldb     mf_ns,pcr
rf_l            tstb
                beq     rf_x
                pshs    b
                ldd     rv_lsn,pcr      ; (its folder's descriptor)
                pshs    d
                ldd     1,x
                std     rv_lsn,pcr
                bsr     ir_s            ; (2026-12-28) here already: the same
                bcc     rf_h            ;   place (one folder read again and
                pshs    a               ;   again pushed all others out)
                lda     rg_nx,pcr       ; the next place, round
                inca
                anda    #NRANGE-1
                sta     rg_nx,pcr
                ldb     #RG_SZ
                mul
                leau    -NRANGE*RG_SZ,u ; (ir_s: past the table's end)
                leau    d,u
                puls    a               ; (and the drive + 1)
                sta     ,u
rf_h            ldd     1,x
                std     1,u
                ldd     3,x
                std     3,u
                puls    d
                std     rv_lsn,pcr
                std     5,u
                puls    b
                leax    5,x
                decb
                bra     rf_l
rf_x            rts
; X = the sector rv_lsn as it is on the disk: carry clear if it is in one
; (U: its entry; 5,u its folder's FD)
in_rng          bsr     ir_s
                bcs     ir_z
                rts
ir_s            leau    rg_tab,pcr
                ldb     #NRANGE
                lda     curDrive
                anda    #3
                inca
ir_l            cmpa    ,u
                bne     ir_n
                pshs    a,b
                ldd     rv_lsn,pcr
                subd    1,u
                blo     ir_n2
                cmpd    3,u
                blo     ir_y
ir_n2           puls    a,b
ir_n            leau    RG_SZ,u
                decb
                bne     ir_l
                orcc    #1
                rts
ir_y            puls    a,b
                andcc   #$FE
                rts
; (2026-12-27) forgotten since (another drive's LSN 0 read, or a module
; loaded: other folders took its place)? The deskTop then had the block raw
; as an RBF one, and the writer took it for data and wrote RBF's bytes over
; it. A block says what it is: its first entry (length = the name's + 15,
; an address below 64K) and its CRC; the first file's descriptor says whose
; it is ($20). Remembered again.
ir_z            ldu     rv_ds,pcr
                tst     DS_SH,u
                bne     ir_no
                lda     ,x
                suba    #15
                bls     ir_no
                cmpa    1,x
                bne     ir_no
                ldd     4,x
                bne     ir_no
                lbsr    crc_ok
                bcs     ir_no
                tfr     x,y
ir_f            clra                    ; the first entry in use
                ldb     ,y
                beq     ir_no
                ldu     6,y
                bne     ir_g
                leay    d,y
                bra     ir_f
ir_g            stx     rv_buf,pcr      ; (X, the sector's buffer: the
                tfr     u,d             ;   folder's FD is made in it, then
                bsr     ir_rd           ;   the sector read again)
                bcs     ir_no
                ldd     rw1+$22,pcr     ; its folder: does it have this block?
                bsr     ir_rd           ;   (a freed one, now a file's data,
                bcs     ir_no           ;   can look the same)
                lda     rw1+3,pcr
                cmpa    #2
                bne     ir_no
                ldx     rv_lsn,pcr
                pshs    x
                ldd     ir_d,pcr
                std     rv_lsn,pcr
                lbsr    mk_fd           ; (its blocks remembered: rng_fd)
                puls    d
                std     rv_lsn,pcr
                lbsr    raw
                bcs     ir_no
                lbra    ir_s
; D = a cluster: its descriptor into rw1 (ir_d its LSN); carry set: none
ir_rd           lbsr    c2lsn
                std     ir_d,pcr
                leax    rw1,pcr
                lbsr    raw_at
                bcs     ir_rx
                leax    rw1,pcr
                lbra    isdesc
ir_rx           rts
ir_d            fdb     0
ir_no           orcc    #1
                rts
; the drive's forgotten
rng_clr         leau    rg_tab,pcr
                ldb     #NRANGE
                lda     curDrive
                anda    #3
                inca
rc_l            cmpa    ,u
                bne     rc_n
                clr     ,u
rc_n            leau    RG_SZ,u
                decb
                bne     rc_l
                rts

;----------------------------------------------------------------------
; helpers
;----------------------------------------------------------------------
ok              ldd     rv_lsn,pcr      ; (D as it came: callers count on it)
                ldx     #0
                andcc   #$FE
rv_x            rts
; the sector rv_lsn into rv_buf, plainly
raw             ldd     rv_lsn,pcr
                ldx     rv_buf,pcr
; D = LSN, X = buffer: read plainly (the I/O Manager's own)
raw_at          jmp     [rv_rd,pcr]
; U = the current drive's state
ds_cur          leau    dv_ent,pcr
                lda     curDrive
                anda    #3
                ldb     #DS_SZ
                mul
                leau    d,u
                rts
; D = a cluster (zone 0) -> D = its first sector (U changed)
c2lsn
clsn            ldu     rv_ds,pcr
                pshs    a
                lda     DS_SH,u
                sta     cl_k,pcr
                puls    a
cl_l            tst     cl_k,pcr
                beq     cl_d
                lslb
                rola
                dec     cl_k,pcr
                bra     cl_l
cl_d            addd    DS_ZS,u
                rts
; B = S -> A = 2^S - 1
lmask           lda     #1
lm_l            tstb
                beq     lm_x
                lsla
                decb
                bra     lm_l
lm_x            deca
                rts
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
; X = a sector -> rw1, X kept
cp_w1           leau    rw1,pcr
cp_go           pshs    x
                ldb     #128
cp_l            ldy     ,x++
                sty     ,u++
                decb
                bne     cp_l
                puls    x,pc
; Y -> a HyFS time (7) -> U: RBF's YY MM DD HH MM (5)
rtime           bsr     rtime3
                ldd     4,y
                std     3,u
                rts
rtime3          ldd     ,y              ; the year: 0 not known
                beq     rt_0
                subd    #1900
rt_0            stb     ,u
                ldd     2,y
                std     1,u
                rts
; Y -> a 0-ended UTF-8 name, U -> RBF's, B = its room: the last byte with
; bit 7 (bytes over 127: _)
rname           stb     rn_n,pcr
                tst     ,y              ; (none: "-")
                bne     rn_l
                lda     #'-|$80
                sta     ,u
                rts
rn_l            lda     ,y+
                beq     rn_e
                bpl     rn_a
                lda     #'_
rn_a            sta     ,u+
                dec     rn_n,pcr
                bne     rn_l
rn_e            lda     -1,u
                ora     #$80
                sta     -1,u
                rts

;----------------------------------------------------------------------
; data
;----------------------------------------------------------------------
rv_lsn          fdb     0
rv_buf          fdb     0
mp_n            fdb     0
xm_s            fcb     0               ; the HyFS map sector in rw1 ($FF none)
mf_seg          fdb     0
mf_ns           fcb     0
mf_c            fdb     0
mf_k            fcb     0
mf_kd           fcb     0
ds_p            fdb     0
ds_o            fdb     0
ds_n            fcb     0
ds_k            fcb     0
rn_n            fcb     0
cl_k            fcb     0
cr_v            fdb     0
rg_nx           fcb     0
rg_tab          zmb     RG_SZ*NRANGE
dv_ent          zmb     DS_SZ*4
rent            zmb     24
rw1             zmb     256
; (2026-12-21) the writer's context: hyfswrite.asm's C_* (this order)
wv_ctx
wv_lsn          fdb     0               ; C_LSN    the sector written
wv_buf          fdb     0               ; C_BUF    its bytes (RBF's)
wv_wr           fdb     0               ; C_WR     the plain write
rv_rd           fdb     0               ; C_RD     the plain read
rv_ds           fdb     0               ; C_DS     the drive's state
                fdb     rv_rngw-wv_ctx  ; C_RNGW   (offsets from here)
                fdb     rv_inrw-wv_ctx  ; C_INRW
hy_pb           fdb     0               ; C_PB     (2026-12-26) rv_hy's
                                        ;   caller's registers
                                        ; (rw1, just before: the writer's
                                        ;   too; not used here then)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
