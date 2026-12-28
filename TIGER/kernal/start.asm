; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; start.asm - start-up only: the CoCo 3 found, the boot disk's kind
; (in the low part: the high part is full)
;----------------------------------------------------------------------
                include "hw_cc3.asm"

;----------------------------------------------------------------------
; mw_init (0.680; 2026-11-21): on a MOOH or a CoCo 3, $2000-$3FFF is the
; paging window (hw.inc WIN_), no one's else: the save-under area ends at
; $2000 (1K for menus and small boxes; a bigger one to its 8K block
; through the window), the pool starts at $4000. Before sv_init and
; mm_init, so nothing has been given out yet. A stock CoCo 2: as ever.
;----------------------------------------------------------------------
mw_init         clr     xc_on           ; (the disk cache: not started yet)
                tst     mmuKind
                beq     mwi_x
                lda     #WIN_ADDR/256+$20
                sta     mmp_1+1         ; the pool's first page (memory.asm)
                sta     mmp_2+1
                sta     mmp_3+1
                ldd     #MM_END_PG-(WIN_ADDR/256+$20)
                std     mmp_4+1         ;   and its size (VMInfo)
                ldd     #WIN_ADDR       ; the save-under area's end
                std     svp_1+2         ;   (cmpd #: two opcode bytes)
                std     svp_2+2
                ldd     #WIN_ADDR-9
                std     svp_3+1
                lda     mmuKind         ; (2026-12-23) a MOOH: the Display
                deca                    ;   Manager is a window library, in a
                bne     mwi_x           ;   block of its own (fontx.asm), so it
                lda     #WL_B           ;   takes no pool pages. Not on a Color
                sta     td_desc+MD_N    ;   Computer 3: its GIME modes map the
                                        ;   screen through the window
mwi_x           clr     sf_inb          ; (0.683) the system font in RAM
                ldd     #SYSFONT+8      ;   until fx_init finds a block
                std     sf_ix
                rts

;----------------------------------------------------------------------
; (0.683, the paging window's stage 3) the system font in the fonts' block
; 0, above the Font Library's fonts (GX_TOP $1D00), seen at SF_WIN through
; the window: its 3 pages at $7D00 go to the pool (to $7FFF). sf_inblk:
; from fx_init, the block known, before anything is allocated there.
;----------------------------------------------------------------------
SF_WIN          equ     WIN_ADDR+$1D00
sf_inb          fcb     0               ; the system font is in the block
sf_ix           fdb     SYSFONT+8       ; its index table (t_index)
sf_inblk        pshs    d               ; (fx_init's A and B kept)
                lda     #1
                sta     sf_inb
                ldd     #SF_WIN+8
                std     sf_ix
                lda     #$80            ; the pool's end: $8000
                sta     mme_1+1
                sta     mme_2+1
                sta     mme_3+1
                ldd     #$80-(WIN_ADDR/256+$20)
                std     mmp_4+1
                ldb     #SYSFONT/256    ; its pages free
sfb_l           lbsr    mm_pg_free
                incb
                cmpb    #$80
                blo     sfb_l
                puls    d,pc
; sf_map / sf_unmap: block 0 in the window (as win3, so a character drawn
; meanwhile puts it back) / the window as it was. A, B kept by sf_map.
sf_map          pshs    a
                lda     win3
                sta     sf_w3
                lda     fx_b0
                adda    moohB0
                sta     win3
                sta     WIN_TR
                puls    a,pc
sf_unmap        tst     sf_inb
                beq     sfu_x
                pshs    a
                lda     sf_w3
                sta     win3
                sta     WIN_TR
                puls    a
sfu_x           rts
sf_w3           fcb     0

;----------------------------------------------------------------------
; cf_boot (start-up): drive A's kind is the boot disk's (
; 2026-11-03: a 40-track double-sided disk showed as the 3 1/2" 80-track
; kind and did not read): LSN 0 is on track 0, side 0 whatever the kind,
; so the disk is opened as the widest kind, its kind worked out from
; DD.TOT and DD.FMT (sectors a side: 630 or fewer 35 tracks, 720 or fewer
; 40, else 80, taken as a 3 1/2" drive), and opened again with it; then
; TIGER Prefs, which cannot change drive A's kind.
;----------------------------------------------------------------------
cf_boot         ldx     #diskChanged    ; the utilities' hand-over and the
                ldb     #sysDrv-diskChanged+1 ; keyboard mouse: cleared (a CoCo
cb_c            clr     ,x+             ;   3's RAM does not start at 0: the
                decb                    ;   deskTop took diskChanged for a
                bne     cb_c            ;   utility's and opened drive
                clr     DTK_V           ; (0.558: the deskTop's menus not kept)
                clr     bw_lsn          ;   utilDrive, garbage: 0 files)
                clr     k2_src          ; (part 2's pieces: not found yet)
                clr     bw_lsn+1        ; (vidFull, vidQuit: vm_init)
                clr     curDrive
                lda     #DRV_T80|DRV_DS|DRV_35IN
                sta     driveType
                lbsr    k_OpenDisk
                bcs     cb_def          ; (not a TIGER disk: the standard)
                lda     curDirHead+RBF_DD_FMT
                anda    #1
                lsla
                lsla                    ; (DRV_DS)
                sta     cb_t
                ldd     curDirHead+RBF_DD_TOT+1 ; (double sided: a side's)
                tst     cb_t
                beq     cb_2
                lsra
                rorb
cb_2            cmpd    #35*18
                bhi     cb_3
                lda     #DRV_T35
                bra     cb_k
cb_3            cmpd    #40*18
                bhi     cb_4
                lda     #DRV_T40
                bra     cb_k
cb_4            lda     #DRV_T80|DRV_35IN
cb_k            ora     cb_t
                sta     cb_t
                bra     cb_go
cb_def          lda     #DRV_SS35
                sta     cb_t
cb_go           lda     cb_t
                sta     driveType
                lbsr    k_OpenDisk
                lbsr    cf_load
                lbsr    sf_load         ; (0.565) the system font, beside it
                lda     cb_t            ; (TIGER Prefs: not drive A's kind)
                cmpa    driveType
                beq     cb_u
                sta     driveType
                clr     curDrive
                lbsr    k_OpenDisk
cb_u            ldd     #s_fusr         ; the home: the deskTop opens
                lbsr    ff_sub          ;   USER if the disk has one (the
                bcs     cb_x            ;   user, 2026-11-03)
                pshs    d
                lbsr    cd_ent          ; (B: the drive)
                puls    d
                std     2,x
                std     rbf_dir
                ldd     curDirHead+RBF_DD_DSK
                std     ,x
cb_x            rts
cb_t            fcb     0

;----------------------------------------------------------------------
                include "hw_tick.asm"


; (0.675: ks_clock, the Clock panel at a cold start, is in apps/startup.asm)

