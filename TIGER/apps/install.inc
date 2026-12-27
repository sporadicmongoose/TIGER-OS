; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; install.inc - Install TIGER (2026-12-26): the install disk's program, put
; around File Copy's copy engine (apps/filecopy.asm -DINSTALL). The install
; disk starts it by itself (Autostart); while it is on drive A no hard
; drive is taken as the system drive (apps/drivers.asm).
;
; 1. Which hard drive: each one that answers is offered in turn. A drive
;    with TIGER on it can be updated (its other files kept) or erased.
; 2. Erased: an empty RBF volume over all the drive, or over the partition
;    TIGER gives it (at most 65,528 sectors, 16MB): how much there is is
;    found by reading. The two boot track places are kept free, LSN 612 and
;    1224 (track 34 of a drive read as 18 sectors a track, one side or two),
;    and LSN 0's DD.BT says so.
; 3. The boot tracks (file "Boot Tracks", tools/mkboothd.py): the drive then
;    starts by itself, from whatever loads that track and jumps to it.
; 4. .KERNAL, a swap file (1MB, or an eighth of a smaller drive), and the
;    folders System, Applications, USER and Storage. The new system becomes
;    the system drive: the install disk may be taken out.
; 5. More disks (Applications, Extras), as many as there are.
;----------------------------------------------------------------------
BTLSN           equ     612             ; the boot track, and its other place
BTLSN2          equ     1224
                ifndef  INMORE          ; the drive the next disks go in (a
INMORE          equ     0               ;   test that cannot change disks: 1)
                endc
NROOT           equ     8               ; the root directory's sectors
MINTOT          equ     4096            ; the smallest drive: 1MB
SWSLOTS         equ     128             ; the swap file: 1MB
INROOM          equ     17              ; pages left for the libraries
BPG             equ     18              ; "Boot Tracks" in memory: pages

app_start       clr     in_d,pcr        ; the drives: any that is no floppy
in_nx           inc     in_d,pcr
                lda     in_d,pcr
                cmpa    numDrives
                lbhs    in_none
                ldx     #driveType
                lda     a,x
                anda    #DRV_KIND
                beq     in_nx
                sta     in_kind,pcr
                lda     in_d,pcr
                leax    in_nm,pcr       ; "HD0:"
                lbsr    sn_put
                lda     in_d,pcr
                jsr     SetDevice
                lda     in_d,pcr        ; does it answer?
                sta     utilDest
                clr     utilDrive
                ldd     #0
                lbsr    in_rd
                bcs     in_nx
                lbsr    in_cap          ; how big: f_tot
                ldd     f_tot,pcr
                cmpd    #MINTOT
                blo     in_nx
                inc     in_any,pcr
                leax    s_q1,pcr        ; "Install TIGER on HD0:?"
                leay    in_t1,pcr
                lbsr    in_msg
                ldd     f_tot,pcr       ; "It holds 15M."
                addd    #2048
                lsra
                lsra
                lsra
                lsra
                leax    s_q2,pcr
                leay    in_t2,pcr
                lbsr    in_num
                leax    dlg_pick,pcr
                lbsr    in_ask
                cmpa    #CANCEL
                lbeq    in_quit
                cmpa    #YES
                lbne    in_nx
                clr     in_upd,pcr      ; TIGER on it already?
                lda     in_d,pcr
                lbsr    open
                bcs     in_er
                leax    s_kern,pcr
                stx     <r6
                jsr     FindFile
                bcs     in_er
                leax    s_has,pcr
                stx     <a2
                leax    dlg_upd,pcr
                lbsr    dlg
                cmpa    #CANCEL
                lbeq    in_quit
                cmpa    #YES
                bne     in_er
                inc     in_upd,pcr
                bra     in_go
in_er           leax    s_all,pcr       ; "Everything on HD0: is erased."
                leay    in_t1,pcr
                lbsr    in_msg
                leax    dlg_erase,pcr
                lbsr    in_ask
                cmpa    #OK
                lbne    in_quit

in_go           lbsr    in_libs         ; (2026-12-27) the UI Library high in the
                lbsr    in_uil          ;   pool: where the start-up box had left
                clr     in_hp,pcr       ;   it, it cut the free pages in two, and
                ldb     #28             ;   the libraries were read again for each
                jsr     mm_alloc        ;   file. These pages held while it loads
                bcs     ig_b
                stx     in_hp,pcr
ig_b            leax    s_prep,pcr
                lbsr    in_box
                ldx     in_hp,pcr
                beq     ig_c
                ldb     #28
                jsr     mm_rel
ig_c
                tst     in_upd,pcr
                bne     in_tr
                lbsr    in_vol
                lbcs    in_ewr
in_tr           lbsr    in_boot         ; its boot tracks
                lbcs    in_ewr
                lbsr    in_getm         ; the turns' memory
                lbcs    in_emem
                lda     in_d,pcr
                sta     utilDest
                leax    s_kern,pcr      ; the Kernal
                stx     in_fp,pcr
                lbsr    in_name
                clr     c_dir,pcr
                clr     c_dir+1,pcr
                leax    copy1,pcr
                lbsr    in_do
                lbcs    in_quit
                lbsr    in_swap         ; the swap file
                lbcs    in_ewr
                lbsr    in_disk         ; the folders
                lbcs    in_quit
                lda     in_d,pcr        ; the system is there now: this disk
                sta     sysDrv          ;   may go
                lda     #$FF
                sta     sp_drv
in_more         lda     in_d,pcr
                lbsr    open
                leax    dlg_more,pcr    ; the next disk?
                lbsr    dlg
                cmpa    #OK
                bne     in_done
                lda     #INMORE
                sta     utilDrive
                lbsr    open            ; (none in the drive: asked again)
                bcs     in_more
                lbsr    in_disk
                bra     in_more
in_done         tst     in_nob,pcr      ; it does not start by itself
                beq     in_dn2
                leax    dlg_nob,pcr
                lbsr    in_ask
in_dn2          leax    s_dn1,pcr
                leay    in_t1,pcr
                lbsr    in_msg
                leax    dlg_done,pcr
                tst     th_blk          ; (2026-12-27) Thistle started this:
                beq     in_dn3          ;   what to choose there
                leax    dlg_dnth,pcr
in_dn3          lbsr    in_ask
in_quit         tst     in_gm,pcr
                beq     in_q1
                ldx     in_mp,pcr
                ldb     in_gm,pcr
                jsr     mm_rel
in_q1           lda     sysDrv
                jsr     SetDevice
                jsr     OpenDisk
                jmp     EnterDeskTop
in_none         leax    dlg_none,pcr
                tst     in_any,pcr      ; (all of them passed over: no box)
                bne     in_quit
                lbsr    dlg
                bra     in_quit
in_ewr          leax    s_ewr,pcr
                bra     in_e
in_emem         leax    s_emem,pcr
in_e            stx     <a2
                leax    dlg_ierr,pcr
                lbsr    dlg
                bra     in_quit

; in_getm: memory for the copy's turns: up to 32 pages in a piece, what the
; UI Library, File Tools and a dialog box need left free (a stock 64K has
; no room for the I/O Library beside this program; it gets 8 or so). Carry
; set: not even 2. in_rds, in_wrs: a turn's sector D from, to the LSN Y
in_getm         bsr     in_libs
                ldb     #32
                tst     mmuKind         ; (2026-12-27) no extended RAM: 12, so
                bne     igm_l           ;   File Tools (15 pages) stays beside
                ldb     #12             ;   it: with all of them it was read
                                        ;   again for each file
igm_l           pshs    b
                jsr     mm_free_pages   ; (D)
                tsta
                bne     igm_t
                subb    #INROOM
                bls     igm_n
                cmpb    ,s
                blo     igm_n
igm_t           ldb     ,s
                jsr     mm_alloc
                bcc     igm_g
igm_n           puls    b
                subb    #2
                bne     igm_l
                orcc    #1
                rts
igm_g           puls    b
                stx     in_mp,pcr
                stb     in_gm,pcr
                clra
                std     c_cap,pcr
                andcc   #$FE
                rts
; in_libs: the Display Manager and the Text Box module let go (loaded again
; if wanted): room for the boot tracks and the turns
in_libs         jsr     td_evict
                ldx     #gs_desc
                jmp     md_free
; in_uil: the UI Library let go
in_uil          lda     ui_desc
                bmi     iu_x
                ldx     #ui_desc
                jsr     md_free
iu_x            rts
in_rds          bsr     in_slot
                jmp     ReadLSN
in_wrs          bsr     in_slot
                jmp     WriteLSN
in_slot         exg     a,b             ; (a page a sector)
                addd    in_mp,pcr
                tfr     d,x
                tfr     y,d
                rts

; in_disk: the folders of the disk in drive A across. Carry set: stopped
in_disk         leay    in_fold,pcr
idk_l           sty     in_fp,pcr
                tst     ,y
                beq     idk_z
                tfr     y,x
                lbsr    in_name
                lda     utilDrive
                lbsr    open
                bcs     idk_e
                ldd     #0              ; (from its top folder)
                jsr     SetCurDir
                ldx     #utilName
                stx     <r6
                jsr     FindFile
                bcs     idk_n           ; (not on this disk)
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     idk_n
                leax    fc_fold,pcr
                bsr     in_do
                bcs     idk_x
idk_n           ldy     in_fp,pcr
idk_s           tst     ,y+
                bne     idk_s
                bra     idk_l
idk_e           orcc    #1
                rts
idk_z           andcc   #$FE            ; (every folder done)
idk_x           rts
in_fold         fcn     "System"
                fcn     "Applications"
                fcn     "USER"
                fcn     "Storage"
                fcb     0

; in_do: X = a part of the copy engine, run; it ends at quit (in_ret), an
; error's box shown. Carry set: it stopped
in_do           clr     in_bad,pcr
                sts     in_sp,pcr
                jsr     ,x
in_ret          lds     in_sp,pcr       ; (quit comes here from any depth)
                clr     c_odir,pcr
                clr     c_odir+1,pcr
                lda     in_bad,pcr
                nega                    ; (carry: not 0)
                rts

; in_have: the copy finds a file of that name there: Z set: replace it, Z
; clear: keep it. USER's files and TIGER Prefs are the owner's.
in_have         ldx     in_fp,pcr
                lda     ,x
                cmpa    #'U             ; (USER)
                beq     ihv_k
                leax    s_prefs,pcr
                ldy     #utilName
ihv_l           lda     ,x+
                cmpa    ,y+
                bne     ihv_r
                tsta
                bne     ihv_l
ihv_k           lda     #1
                rts
ihv_r           clra
                rts

; in_skip: X = a directory entry: Z set if it is Install TIGER or Boot
; Tracks, which stay on this disk (X kept)
in_skip         pshs    x
                leay    s_self,pcr
                bsr     isk_c
                beq     isk_x
                ldx     ,s
                leay    s_btf,pcr
                bsr     isk_c
isk_x           puls    x,pc            ; (the flags as they were)
isk_c           lda     ,x+
                pshs    a
                anda    #$7F
                cmpa    ,y+
                puls    a
                bne     isk_r
                tsta
                bpl     isk_c
                tst     ,y              ; (both end here)
isk_r           rts

; in_file: a file has been copied. TIGER Prefs: the drives as a hard drive
; that starts by itself has them (one drive; Drivers finds the rest)
in_file         leax    s_prefs,pcr
                ldy     #utilName
ifl_l           lda     ,x+
                cmpa    ,y+
                bne     ifl_x
                tsta
                bne     ifl_l
                ldd     mod_end+DFDO+FD_SEG+1,pcr ; its third sector (after
                addd    #2              ;   the two header blocks)
                std     f_l,pcr
                lbsr    in_rd
                bcs     ifl_x
                leax    mod_end+DIRO,pcr
                ldd     ,x
                cmpd    #$5402          ; "T", 2
                bne     ifl_x
                lda     #1
                sta     2,x
                clr     4,x
                clr     5,x
                clr     6,x
                ldd     f_l,pcr
                lbsr    in_wr
ifl_x           rts

; in_cap: f_tot = how many sectors the drive holds (a multiple of 8, 65,528
; at most): the last one that can be read, by halves
in_cap          ldd     #65527          ; all of them?
                std     f_l,pcr
                lbsr    in_rd
                bcc     icp_x
                ldd     #0
                std     f_lo,pcr        ; (this one reads)
                ldd     #65527
                std     f_hi,pcr        ; (this one does not)
icp_l           ldd     f_hi,pcr
                subd    f_lo,pcr
                cmpd    #1
                bls     icp_y
                lsra
                rorb
                addd    f_lo,pcr
                std     f_l,pcr
                lbsr    in_rd
                bcs     icp_n
                ldd     f_l,pcr
                std     f_lo,pcr
                bra     icp_l
icp_n           ldd     f_l,pcr
                std     f_hi,pcr
                bra     icp_l
icp_y           ldd     f_lo,pcr
                std     f_l,pcr
icp_x           lbsr    in_ptot         ; (its partition may be smaller)
                ldd     f_l,pcr
                addd    #1
                andb    #$F8
                std     f_tot,pcr
                rts
; in_ptot: f_l no further than the end of the partition the drive is given
in_ptot         lda     in_d,pcr
                ldb     #3
                mul
                ldx     #dv_part
                abx
                stx     f_pp,pcr
                ldd     ,x
                std     in_base,pcr
                lda     2,x
                sta     in_base+2,pcr
                ora     in_base,pcr
                ora     in_base+1,pcr
                beq     ipt_x           ; (no table, or all of the drive)
                clr     ,x              ; the device's sector 0
                clr     1,x
                clr     2,x
                ldd     #0
                lbsr    in_rd
                pshs    cc
                ldx     f_pp,pcr
                ldd     in_base,pcr
                std     ,x
                lda     in_base+2,pcr
                sta     2,x
                jsr     xc_inval
                puls    cc
                bcs     ipt_x
                leax    mod_end+DIRO+$20,pcr
                ldb     #7
ipt_l           pshs    b
                ldd     2,x
                cmpd    in_base,pcr
                bne     ipt_n
                lda     4,x
                cmpa    in_base+2,pcr
                bne     ipt_n
                puls    b
                tst     5,x             ; over 65,535 sectors: as read
                bne     ipt_x
                ldd     6,x
                subd    #1
                cmpd    f_l,pcr
                bhs     ipt_x
                std     f_l,pcr
ipt_x           rts
ipt_n           puls    b
                leax    32,x
                decb
                bne     ipt_l
                rts

; in_vol: an empty volume of f_tot sectors. Carry set: a disk error
in_vol          ldd     f_tot,pcr       ; the map's bytes, its sectors
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                std     f_mapb,pcr
                addd    #255
                sta     f_maps,pcr
                tfr     a,b
                clra
                addd    #1
                std     f_root,pcr      ; the root's descriptor after them
                lbsr    in_clr          ; LSN 0
                ldd     f_tot,pcr
                std     1,x             ; DD.TOT
                lda     #18
                sta     3,x             ; DD.TKS
                ldd     f_mapb,pcr
                std     4,x             ; DD.MAP
                ldd     #1
                std     6,x             ; DD.BIT
                ldd     f_root,pcr
                std     9,x             ; DD.DIR
                lda     #$FF
                sta     $0D,x           ; DD.ATT
                ldd     k_ticks
                std     $0E,x           ; DD.DSK
                ldd     #18
                std     $11,x           ; DD.SPT
                ldd     #BTLSN          ; DD.BT, DD.BSZ
                std     $16,x
                ldd     #18*256
                std     $18,x
                leay    $1A,x           ; DD.DAT
                lbsr    in_date
                leay    $1F,x           ; DD.NAM
                leau    s_vname,pcr
ivl_n           lda     ,u+
                sta     ,y+
                bpl     ivl_n
                ldd     #0
                lbsr    in_wr
                lbcs    ivl_x
                clr     f_k,pcr         ; the map: free up to its end
ivl_m           lbsr    in_clr
                clrb
ivl_mb          lda     f_k,pcr
                cmpd    f_mapb,pcr
                blo     ivl_mf
                lda     #$FF
                pshs    x
                abx
                sta     ,x
                puls    x
ivl_mf          incb
                bne     ivl_mb
                lda     f_k,pcr
                inca
                tfr     a,b
                clra
                lbsr    in_wr
                lbcs    ivl_x
                inc     f_k,pcr
                lda     f_k,pcr
                cmpa    f_maps,pcr
                blo     ivl_m
                lbsr    in_mapi         ; what is in use: LSN 0, the map, the
                ldd     f_root,pcr      ;   root
                addd    #1+NROOT
                std     f_n,pcr
                ldd     #0
                lbsr    in_res
                lbcs    ivl_x
                ldd     #18             ; the boot track's two places
                std     f_n,pcr
                ldd     #BTLSN
                lbsr    in_res
                lbcs    ivl_x
                ldd     #18
                std     f_n,pcr
                ldd     #BTLSN2
                lbsr    in_res
                lbcs    ivl_x
                lbsr    mapflush
                lbcs    ivl_x
                lbsr    in_clr          ; the root's descriptor
                lda     #$BF
                sta     ,x
                leay    3,x
                lbsr    in_date
                lda     #1
                sta     8,x
                lda     #64             ; (. and ..)
                sta     12,x
                ldd     f_root,pcr
                addd    #1
                std     $11,x
                ldd     #NROOT
                std     $13,x
                ldd     f_root,pcr
                lbsr    in_wr
                bcs     ivl_x
                lbsr    in_clr          ; its sectors
                lda     #$AE
                sta     ,x
                ldd     f_root,pcr
                std     30,x
                ldd     #$2EAE
                std     32,x
                ldd     f_root,pcr
                std     32+30,x
                addd    #1
                std     f_l,pcr
                lda     #NROOT
                sta     f_k,pcr
ivl_d           ldd     f_l,pcr
                lbsr    in_wr
                bcs     ivl_x
                lbsr    in_clr
                ldd     f_l,pcr
                addd    #1
                std     f_l,pcr
                dec     f_k,pcr
                bne     ivl_d
                jsr     xc_inval
                lda     in_d,pcr
                lbsr    open
ivl_x           rts

; in_mapi: the engine's map of a volume of f_tot sectors, none held
in_mapi         ldd     f_tot,pcr
                std     c_tot,pcr
                lda     #$FF
                sta     c_msec,pcr
                clr     c_mdirty,pcr
                rts
; in_res: f_n sectors from D marked in use. Carry set: one was in use (or
; an error)
in_res          std     f_l,pcr
irs_l           ldd     f_l,pcr
                std     c_l,pcr
                lbsr    nextfree
                bcs     irs_x
                cmpd    f_l,pcr
                bne     irs_n
                addd    #1
                std     f_l,pcr
                ldd     f_n,pcr
                subd    #1
                std     f_n,pcr
                bne     irs_l
                andcc   #$FE
irs_x           rts
irs_n           orcc    #1
                rts

; in_boot: the boot tracks. On an updated volume they are written only
; where LSN 0 says one is, or both places are free and can be kept. Carry
; set: a disk error. in_nob: none written (no room, or no driver)
in_boot         clr     in_nob,pcr
                tst     in_upd,pcr
                beq     ibt_w
                ldd     #0
                lbsr    in_rd
                lbcs    ibt_x
                ldd     mod_end+DIRO+1,pcr
                std     f_tot,pcr
                ldd     mod_end+DIRO+$16,pcr
                cmpd    #BTLSN
                beq     ibt_w
                lbsr    in_mapi         ; free? (the map is written only if
                ldd     #18             ;   both are)
                std     f_n,pcr
                ldd     #BTLSN
                lbsr    in_res
                lbcs    ibt_no
                ldd     #18
                std     f_n,pcr
                ldd     #BTLSN2
                lbsr    in_res
                lbcs    ibt_no
                lbsr    mapflush
                lbcs    ibt_x
                ldd     #0
                lbsr    in_rd
                lbcs    ibt_x
                leax    mod_end+DIRO,pcr
                ldd     #BTLSN
                std     $16,x
                ldd     #18*256
                std     $18,x
                ldd     #0
                lbsr    in_wr
                lbcs    ibt_x
ibt_w           lbsr    in_libs
                ldb     #BPG            ; the file, in memory
                jsr     mm_alloc
                bcc     ibt_m
                lbsr    in_uil          ; (no room: the UI Library goes)
                ldb     #BPG
                jsr     mm_alloc
                lbcs    ibt_no
ibt_m
                stx     f_bp,pcr
                clra
                lbsr    open
                leax    s_btf,pcr
                stx     <r6
                jsr     FindFile
                bcs     ibt_f
                ldd     #BPG*256
                std     <r2
                ldx     f_bp,pcr
                stx     <r7
                jsr     ReadFile
                bcs     ibt_f
                lda     in_d,pcr
                lbsr    open
                ldy     f_bp,pcr        ; "TBT1", the loader's size, the kinds
                ldd     ,y
                cmpd    #$5442          ; "TB"
                bne     ibt_f
                ldb     6,y
                leax    7,y
ibt_k           lda     ,x
                cmpa    in_kind,pcr
                beq     ibt_g
                leax    5,x
                decb
                bne     ibt_k
ibt_f           bsr     ibt_rel         ; (no file, no driver of its kind)
ibt_no          lda     #1
                sta     in_nob,pcr
                lda     #$FF            ; (what was marked: not written)
                sta     c_msec,pcr
                clr     c_mdirty,pcr
                lda     in_d,pcr
                lbsr    open
                andcc   #$FE
ibt_x           rts
ibt_rel         ldx     f_bp,pcr
                ldb     #BPG
                jmp     mm_rel
ibt_g           ldd     3,x             ; the driver's bytes, where
                std     f_dn,pcr
                ldd     1,x
                leau    d,y
                stu     f_dp,pcr
                ldb     6,y             ; the loader after the list
                lda     #5
                mul
                addd    #7
                leax    d,y
                stx     f_sp,pcr
                ldd     4,y
                std     f_ln,pcr
                ldd     in_base,pcr     ; the volume's start, the driver's
                std     38,x            ;   length (tools/mkboothd.py)
                lda     in_base+2,pcr
                sta     40,x
                ldd     f_dn,pcr
                std     41,x
                ldd     #0
                std     f_sum,pcr
                clr     f_k,pcr
ibt_s           lbsr    in_clr          ; 18 sectors, made as they go
ibt_c           ldd     f_ln,pcr        ; the loader, then the driver
                beq     ibt_c2
                subd    #1
                std     f_ln,pcr
                ldu     f_sp,pcr
                lda     ,u+
                stu     f_sp,pcr
                bra     ibt_p
ibt_c2          ldd     f_dn,pcr
                beq     ibt_z
                std     f_ln,pcr
                ldd     #0
                std     f_dn,pcr
                ldd     f_dp,pcr
                std     f_sp,pcr
                bra     ibt_c
ibt_p           sta     ,x+
                tfr     a,b
                clra
                addd    f_sum,pcr
                std     f_sum,pcr
                pshs    x
                leay    mod_end+DIRO+256,pcr
                cmpy    ,s++
                bne     ibt_c
ibt_z           lda     f_k,pcr         ; the last: the sum at its end
                cmpa    #17
                bne     ibt_z2
                ldd     f_sum,pcr
                std     mod_end+DIRO+254,pcr
ibt_z2          ldb     f_k,pcr
                clra
                addd    #BTLSN
                lbsr    in_wr
                bcs     ibt_e
                ldb     f_k,pcr
                clra
                addd    #BTLSN2
                lbsr    in_wr
                bcs     ibt_e
                inc     f_k,pcr
                lda     f_k,pcr
                cmpa    #18
                lblo    ibt_s
                bsr     ibt_rel2
                andcc   #$FE
                rts
ibt_e           bsr     ibt_rel2
                orcc    #1
                rts
ibt_rel2        lbra    ibt_rel

; in_swap: the swap file, on a new volume. Carry set: a disk error
in_swap         tst     in_upd,pcr
                lbne    isw_ok          ; (the drive's own is kept)
                lda     in_d,pcr
                lbsr    open
                lbsr    in_mapi
                ldd     f_tot,pcr       ; its slots: an eighth of the drive
                tfr     a,b
                cmpb    #SWSLOTS
                bls     isw_1
                ldb     #SWSLOTS
isw_1           stb     f_k,pcr
                lda     #32             ; its sectors
                mul
                addd    #1
                std     f_n,pcr
                std     f_hi,pcr
                ldd     #0              ; its descriptor
                std     c_l,pcr
                lbsr    nextfree
                lbcs    isw_x
                std     c_fd,pcr
                ldd     #0              ; its first sector, then the rest
                std     c_l,pcr         ;   after it (past the boot tracks)
                ldd     #BTLSN2+18
                std     f_lo,pcr
                lbsr    in_res
                lbcs    isw_x
                lbsr    in_clr
                leau    s_swp,pcr       ; its header
                ldb     #9
isw_h           lda     ,u+
                sta     ,x+
                decb
                bne     isw_h
                clra
                ldb     f_k,pcr
                std     ,x
                ldd     f_lo,pcr
                lbsr    in_wr
                lbcs    isw_x
                lbsr    in_clr          ; its descriptor
                lda     #$1B
                sta     ,x
                leay    3,x
                bsr     in_date
                lda     #1
                sta     8,x
                ldb     f_k,pcr         ; its size: 8K a slot, 256 more
                lda     #32
                mul                     ; (D x 256 + 256: bytes 1-3)
                addd    #1
                std     10,x
                ldd     f_lo,pcr
                std     $11,x
                ldd     f_hi,pcr
                std     $13,x
                ldd     c_fd,pcr
                bsr     in_wr
                lbcs    isw_x
                ldd     f_root,pcr      ; its name in the root
                std     c_root,pcr
                leax    s_swf,pcr
                lbsr    in_name
                lbsr    direntry
                lbcs    isw_x
                lbsr    mapflush
                lbcs    isw_x
isw_ok          andcc   #$FE
isw_x           rts

; in_rd, in_wr: D = an LSN of the drive chosen, the sector buffer. in_clr: X
; -> it, cleared. in_date: Y -> 5 bytes, now
in_rd           leax    mod_end+DIRO,pcr
                jmp     ReadLSN
in_wr           leax    mod_end+DIRO,pcr
                jmp     WriteLSN
in_clr          leax    mod_end+DIRO,pcr
                clrb
icl_l           clr     ,x+
                decb
                bne     icl_l
                leax    mod_end+DIRO,pcr
                rts
in_date         lda     year
                adda    #100
                sta     ,y+
                ldd     month
                std     ,y++
                ldd     #0
                std     ,y++
                rts

; in_name: X = a name: utilName
in_name         ldy     #utilName
inm_l           lda     ,x+
                sta     ,y+
                bne     inm_l
                rts
; in_msg: X = a line with "~" where the drive's name goes, Y = where
in_msg          lda     ,x+
                cmpa    #'~
                beq     ims_d
                sta     ,y+
                bne     in_msg
                rts
ims_d           pshs    x
                leax    in_nm,pcr
ims_l           lda     ,x+
                beq     ims_e
                sta     ,y+
                bra     ims_l
ims_e           puls    x
                bra     in_msg
; in_num: the same, A = a number (0-99) at the "~"
in_num          clr     in_nm2,pcr
                pshs    a
inu_c           lda     ,x+
                cmpa    #'~
                beq     inu_d
                sta     ,y+
                bra     inu_c
inu_d           puls    a
                clrb
inu_t           cmpa    #10
                blo     inu_u
                suba    #10
                incb
                bra     inu_t
inu_u           tstb
                beq     inu_o
                addb    #'0
                stb     ,y+
inu_o           adda    #'0
                sta     ,y+
                bra     in_msg
; in_ask: X = a dialog whose lines are in_t1 and in_t2
in_ask          leay    in_t1,pcr
                sty     <a2
                leay    in_t2,pcr
                sty     <a3
                lbra    dlg
; in_box: X = the progress box's second line
in_box          pshs    x
                leax    s_inst,pcr
                puls    y
                UI      UI_PBOX
                rts
; in_show: the file being copied, in the box (scr_draw's, by the engine)
in_show         ldx     #utilName
                leay    s_inst,pcr
                UI      UI_PBOX
                rts

dlg_pick        fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBVARSTR,16,38
                fcb     a3
                fcb     YES,1,72
                fcb     NO,9,72
                fcb     CANCEL,17,72
                fcb     0
dlg_upd         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,20
                fcb     a2
                fcb     DBTXTSTR,16,34
                fdb     s_up2
                fcb     DBTXTSTR,16,46
                fdb     s_up3
                fcb     YES,1,72
                fcb     NO,9,72
                fcb     CANCEL,17,72
                fcb     0
dlg_erase       fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBTXTSTR,16,38
                fdb     s_sure
                fcb     OK,1,72
                fcb     CANCEL,17,72
                fcb     0
dlg_more        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_mo1
                fcb     DBTXTSTR,16,34
                fdb     s_mo2
                fcb     DBTXTSTR,16,46
                fdb     s_mo3
                fcb     OK,1,72
                fcb     CANCEL,17,72
                fcb     0
dlg_done        fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBTXTSTR,16,38
                fdb     s_dn2
                fcb     DBTXTSTR,16,50
                fdb     s_dn3
                fcb     OK,17,72
                fcb     0
dlg_dnth        fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBTXTSTR,16,38
                fdb     s_dt2
                fcb     DBTXTSTR,16,50
                fdb     s_dt3
                fcb     OK,17,72
                fcb     0
dlg_nob         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_nb1
                fcb     DBTXTSTR,16,38
                fdb     s_nb2
                fcb     OK,17,72
                fcb     0
dlg_none        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_no1
                fcb     DBTXTSTR,16,38
                fdb     s_no2
                fcb     OK,17,72
                fcb     0
dlg_ierr        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_ie
                fcb     DBVARSTR,16,38
                fcb     a2
                fcb     OK,17,72
                fcb     0

s_q1            fcn     "Install TIGER on ~?"
s_q2            fcn     "It holds ~M."
s_has           fcn     "TIGER is already on it."
s_up2           fcn     "Yes: update it, keep my files"
s_up3           fcn     "No: erase it first"
s_all           fcn     "Everything on ~ is erased."
s_sure          fcn     "Go on?"
s_mo1           fcn     "Another disk to install?"
s_mo2           fcn     "OK: with it in the drive"
s_mo3           fcn     "Cancel: no more"
s_dn1           fcn     "TIGER is on ~ now."
s_dn2           fcn     "Take out the disk, then"
s_dn3           fcn     "restart from the hard drive."
s_dt2           fcn     "Restart, and in Thistle's menu"
s_dt3           fcn     "choose Hard drive."
s_nb1           fcn     "It cannot start by itself:"
s_nb2           fcn     "keep using a launch disk."
s_no1           fcn     "No hard drive answers, or it"
s_no2           fcn     "has no 1M space for TIGER."
s_ie            fcn     "The installation stopped:"
s_ewr           fcn     "the drive could not be written."
s_inst          fcn     "Installing TIGER"
s_prep          fcn     "Preparing the drive"
s_kern          fcn     ".KERNAL"
s_prefs         fcn     "TIGER Prefs"
s_btf           fcn     "Boot Tracks"
in_hp           fdb     0
s_self          fcn     "Install TIGER"
s_swf           fcn     ".swap"
s_swp           fcc     "TIGERSWP"
                fcb     1
s_vname         fcs     "HARD DISK"

in_t1           zmb     40
in_t2           zmb     24
in_nm           zmb     8
in_nm2          fcb     0
in_d            fcb     0               ; the drive, its kind
in_kind         fcb     0
in_any          fcb     0
in_upd          fcb     0               ; an update
in_nob          fcb     0
in_gm           fcb     0               ; the turns' pages, where
in_mp           fdb     0
in_bad          fcb     0
in_sp           fdb     0
in_fp           fdb     0               ; the folder being copied
in_base         fcb     0,0,0           ; its partition's first sector
f_tot           fdb     0
f_mapb          fdb     0
f_maps          fcb     0
f_root          fdb     0
f_l             fdb     0
f_lo            fdb     0
f_hi            fdb     0
f_n             fdb     0
f_k             fcb     0
f_pp            fdb     0
f_bp            fdb     0
f_dn            fdb     0
f_dp            fdb     0
f_sp            fdb     0
f_ln            fdb     0
f_sum           fdb     0
