; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; start.asm - start-up only: the CoCo 3 found, the boot disk's kind
; (in the low part: the high part is full)
;----------------------------------------------------------------------
;----------------------------------------------------------------------
; cc3_init (from mooh_init): mmuKind 2 and moohN, moohB0 set on a CoCo 3
cc3_init
                lda     GIME_PAL0       ; a CoCo 3: its RAM past the 64K is
                pshs    a               ;   used as a MOOH's would be (the
                lda     #$15            ;   user, 2026-11-03); its palette
                sta     GIME_PAL0       ;   registers answer (on a CoCo 2
                lda     GIME_PAL0       ;   nothing does)
                anda    #$3F
                cmpa    #$15
                bne     c3_no
                lda     #$2A
                sta     GIME_PAL0
                lda     GIME_PAL0
                anda    #$3F
                cmpa    #$2A
                bne     c3_no
                puls    a
                sta     GIME_PAL0
                bra     c3_go
c3_no           puls    a
                sta     GIME_PAL0
                rts

; a CoCo 3: the 64K as BASIC maps it (blocks $38-$3F, task 0), and the rest
; of its RAM for virtual memory: 128K (block numbers' top bits ignored:
; block $00 is block $30) gives $30-$37, 512K gives $00-$37. Tested through
; segment 3 ($6000, the free pool) with interrupts off.
c3_go           sta     SAM_R1S         ; double speed, 1.79 MHz (
                                        ;   2026-11-03: by default on a CoCo 3)
                lda     #GIME_INIT0
                sta     MOOH_INIT0
                ldx     #MOOH_TR0
                lda     #GIME_OWN
c3_t            sta     ,x+
                inca
                cmpx    #MOOH_TR0+8
                blo     c3_t
                clr     MOOH_TASK
                lda     #$30
                sta     MOOH_TR0+3
                lda     #$A5
                sta     $6000
                clr     MOOH_TR0+3
                lda     #$5A
                sta     $6000
                lda     #$30
                sta     MOOH_TR0+3
                ldb     $6000
                lda     #GIME_OWN+3
                sta     MOOH_TR0+3
                lda     #$38            ; 512K: 56 blocks from $00
                cmpb    #$5A
                bne     c3_n
                lda     #$30            ; 128K: 8 from $30
                sta     moohB0
                lda     #8
c3_n            sta     moohN
                lda     #2
                sta     mmuKind
                rts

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
                clr     vidFull         ;   utilDrive, garbage: 0 files)
                clr     vidQuit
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
; tick_detect (start-up, interrupts off): NTSC or PAL, by timing one frame:
; the CPU cycles between two vertical syncs (the VDG's field sync flag,
; PIA0 CB1; only read, nothing written). 13 cycles a turn: NTSC 60 Hz at
; 0.895 MHz ~1,147 turns, PAL 50 Hz ~1,367; a CoCo 3 still at double speed
; (a warm start) twice that, halved. Unsure: NTSC (2026-11-07:
; NTSC first).
;----------------------------------------------------------------------
tick_detect     lda     PIA0_DB         ; (the flag cleared)
td_w            lda     PIA0_CB         ; a frame's start
                bpl     td_w
                lda     PIA0_DB
                ldx     #0
td_l            leax    1,x             ; 5
                lda     PIA0_CB         ; 5
                bpl     td_l            ; 3
                lda     PIA0_DB
                tfr     x,d
                cmpd    #2000           ; double speed: half
                blo     td_1
                lsra
                rorb
td_1            std     platSpeed       ; (2026-12-23: as at .89 MHz)
                ldx     #60
                cmpd    #1257           ; between NTSC's and PAL's
                blo     td_2
                ldx     #50
td_2            tfr     x,d
                stb     tickRate
                rts


; (0.675: ks_clock, the Clock panel at a cold start, is in apps/startup.asm)

;----------------------------------------------------------------------
; fc_map / fc_unmap (0.684, in-memory VLIR): the far calls' segments. On a
; MOOH or CoCo 3 a page that lives in a block (VMBlock) is mapped straight
; into the paging window as win3 (code there may call the window
; libraries: wl_go, the fonts, the save-under and mooh_xfer put win3 back),
; no RAM frame; else VMMap/VMUnmap's frames as before. A = handle, B =
; page -> Y = where (fc_map), carry set: X the error.
;----------------------------------------------------------------------
fc_map          tst     mmuKind
                beq     fcm_f
                pshs    d
                bsr     fc_blk          ; (0.688) the Kernal's own lookup first
                bcc     fcm_b
                ldd     ,s
                lbsr    k_VMBlock
                bcs     fcm_p
fcm_b
                sta     win3
                sta     WIN_TR
                leas    2,s
                ldy     #WIN_ADDR
                ldx     #0
                andcc   #~CC_C
                rts
fcm_p           puls    d
fcm_f           lbra    k_VMMap
fc_unmap        tst     mmuKind
                beq     fcu_f
                pshs    d
                bsr     fc_blk
                bcc     fcu_b
                ldd     ,s
                lbsr    k_VMBlock
                bcs     fcu_p
fcu_b
                lda     wl_own          ; (nothing to let go: the window
                sta     win3            ;   shows the CoCo's own RAM again)
                sta     WIN_TR
                puls    d
                andcc   #~CC_C
                rts
fcu_p           puls    d
fcu_f           lbra    k_VMUnmap
; fc_blk (0.688, the applications' note: a far call needed the VM Manager, 12
; pool pages, which a big program leaves no room for): A = handle, B = page
; -> A = the MOOH/CoCo 3 block holding it, carry clear; carry set if it is
; anywhere else (a RAM frame, a swap slot past the blocks, never written):
; then the VM Manager's VMBlock. Read straight from its tables (fixed RAM:
; VM_OBJ, VM_PT), as vm_block does.
fc_blk          cmpa    #16             ; (VM_OBJS)
                bhs     fcb_n
                ldx     #VM_OBJ
                lsla
                leax    a,x
                tst     1,x             ; its pages: none, or past them
                beq     fcb_n
                cmpb    1,x
                bhs     fcb_n
                addb    ,x
                ldx     #VM_PT
                abx
                abx
                lda     ,x              ; a swap copy, not in a frame, in a
                bita    #$40            ;   block (VP_RAM, VP_SWAP, VP_HI)
                bne     fcb_n
                bita    #$20
                beq     fcb_n
                bita    #$03
                bne     fcb_n
                ldb     1,x
                cmpb    moohN
                bhs     fcb_n
                tfr     b,a
                adda    moohB0
                andcc   #~CC_C
                rts
fcb_n           orcc    #CC_C
                rts
