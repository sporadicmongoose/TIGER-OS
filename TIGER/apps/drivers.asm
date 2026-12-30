; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; drivers.asm - "Drivers" (0.544; 2026-11-09: drivers out of the
; Kernal, loaded as needed from the system disk): run once at start-up by
; the Kernal (dv_start) when a drive's kind names a driver other than the
; boot disk's (driveType bits 4-6, Settings > Drives), then let go. For each
; such drive it loads that driver's file from the System folder (once for
; all the drives it serves: an OS-9 module, position-independent, in pages
; of its own that stay), starts it (DV_INIT) and makes it the drive's
; (the Kernal's dv_tab). A driver that cannot be loaded leaves its drive
; on the boot disk's driver.
;   kind 1 "DriveWire" (the bit banger), 2 "Becker", 3 "IDE", 5 "SDC",
;   6 "MOOH SD" (0.666), 7 "Virtual HD" (0.738)
;   (2026-12-19) kind 9, any hard drive: dr_auto tries the virtual hard
;   disk, IDE, the MOOH's SD card, the SDC and the Becker port, else
;   DriveWire on the serial port; the drive becomes the first that answers
;   (one launch disk for them all)
;   (0.616; kind 4, a hard drive image on the boot driver, has no file)
; (0.546) The letters as DOS has them: floppies first, a hard drive at C
; (dr_order). A hard drive with System on it (its DESK TOP) becomes the
; system drive (sysDrv): TIGER runs from it, its TIGER Prefs read, and the
; boot floppy is only the launch disk (drive A a floppy like any other).
; (0.545) A hard drive (the first IDE drive): its swap file is the only one
; used, at any size, and the floppies' are ignored (2026-11-09):
; swOnly names it for the Kernal's SwapScan, and its swap file is looked at
; now, so virtual memory has it before the hard drive is ever opened.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "ksyms.inc"
                include "geosapi.inc"
                include "drvif.inc"
                include "hw.inc"

MD_H            equ     0               ; (kernal/modstub.asm's descriptor)
MD_NAME         equ     2
MD_VEC          equ     4
KINDS           equ     8               ; (4: no file, its slot unused; 7: 0.738;
                                        ;   8: 0.746, PSG RAM)
SWW_PG          equ     6               ; (0.674) Swap Windows' pages
DR_PSG          equ     3               ; (0.746) PSG RAM's pages
DR_HYFS         equ     22              ; (2026-12-26) the HyFS module: 11 pages,
                                        ;   twice while ld_res loads and copies it
DR_TOP          equ     3               ; pages kept at the pool's top for a
                                        ;   driver (DriveWire 3, Becker 2, IDE 3)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     dr_exports
                fdb     0
mod_name        fcs     "Drivers"
dr_exports      fdb     dr_main

dr_main         lbsr    dr_6309         ; (Kernal 0.972) a 6309's patches
                lbsr    dr_auto         ; (2026-12-19) a hard drive found
                lbsr    dr_hda          ; (0.695) a hard drive image booted
                ldx     #driveType      ; (0.972: run on every start-up now:
                ldb     #4              ;   a drive whose kind names a driver,
drm_any         lda     ,x+             ;   or nothing more to do; the Kernal
                bita    #DRV_KIND       ;   looked before)
                bne     drm_go
                decb
                bne     drm_any
                lbra    dr_wd           ; (0.707) the watchdog, last
drm_go          leax    dr_desc,pcr     ; the descriptors: none loaded, their
                leay    dr_names,pcr    ;   names' addresses
                ldb     #KINDS
drm_i           lda     #$FF
                sta     MD_H,x
                lda     #1
                sta     MD_H+1,x
                sty     MD_NAME,x
drm_n           tst     ,y+             ; (the next name)
                bne     drm_n
                leax    6,x
                decb
                bne     drm_i
                ldd     dv_tab          ; the boot driver (drive A's, always)
                std     dr_boot,pcr
                clr     dr_fill,pcr     ; the drivers at the pool's top (0.548:
                clr     dr_t,pcr        ;   below them, this module's pages
                ldb     #DRK_DW         ;   left free when it goes, a hole the
drm_k           ldx     #driveType      ;   deskTop and the dialogs' save-under
                lda     #4              ;   could not use: Settings on a hard
drm_k2          pshs    a               ;   drive's system broke): DR_TOP
                lda     ,x+             ;   pages for each kind named
                anda    #DRV_KIND
                pshs    a
                cmpb    ,s+
                puls    a
                beq     drm_k3
                deca
                bne     drm_k2
                bra     drm_k4
drm_k3          lda     dr_t,pcr
                adda    #DR_TOP
                cmpb    #DRK_PSG        ; (0.746) PSG RAM: 5 (its empty
                bne     drm_k5          ;   volume with it)
                adda    #DR_PSG-DR_TOP
drm_k5          sta     dr_t,pcr
drm_k4          addb    #DRK_DW
                cmpb    #DRK_HD         ; (no file for kind 4)
                beq     drm_k4
                cmpb    #DRK_PSG        ; (0.666: to the MOOH's SD card;
                bls     drm_k           ;   0.738: the virtual hard disk;
                                        ;   0.746: the CoCoPSG's RAM disk)
                ldx     bv_fs           ; (2026-12-27: started from a HyFS volume,
                bne     drm_ky          ;   drive A itself: always)
                lda     dr_t,pcr        ; (2026-12-26) a drive of another kind
                beq     drm_kh          ;   than a floppy: the HyFS module's
drm_ky          lda     dr_t,pcr
                adda    #DR_HYFS        ;   pages too, as it is loaded now
                sta     dr_t,pcr        ;   before the system drive is looked
drm_kh                                  ;   for (dr_hyfs)
                lda     dr_t,pcr        ; (0.674) and Swap Windows' pages, if
                ldb     mmuKind         ;   it may be wanted (dr_swin: not on
                bne     drm_kd          ;   a MOOH or CoCo 3, 0.680)
                adda    #SWW_PG
drm_kd          sta     dr_t,pcr
                jsr     mm_free_pages   ; (at most 88: B)
                subb    dr_t,pcr
                bls     drm_nf
                stb     dr_fill,pcr     ; the pool held but those, released
                jsr     mm_alloc        ;   at the end
                stx     dr_fx,pcr
                clr     dr_sx,pcr       ; (0.693) Swap Windows' pages held
                clr     dr_sx+1,pcr     ;   next, below the drivers: unused,
                tst     mmuKind         ;   they join the pool beside the rest
                bne     drm_nf          ;   (above the drivers they were left a
                ldb     #SWW_PG         ;   hole at the top: Music's file box,
                jsr     mm_alloc        ;   2026-11-22)
                bcs     drm_nf
                stx     dr_sx,pcr
drm_nf
                lbsr    dr_order        ; the letters, as DOS has them
                lbsr    dr_assign       ; the drivers
                lbsr    dr_hdm          ; (0.695) the booted image now C
                lda     swOnly          ; (2026-12-26) the install disk in
                bmi     drm_ni          ;   drive A: it is the system, and the
                clra                    ;   hard drive, which it may erase, is
                lbsr    dr_open         ;   neither that nor the swap drive,
                bcs     drm_ni          ;   nor shown through HyFS's view
                leax    s_inst,pcr
                stx     <r6
                jsr     FindFile
                bcs     drm_ni
                lda     #$FF
                sta     swOnly
                lbra    drm_x
drm_ni
                lbsr    dr_hyfs         ; (2026-12-26: before the system drive
                                        ;   and its swap file are looked for, so
                                        ;   a HyFS hard drive can hold the
                                        ;   system: HyFS as the default)
                lda     swOnly          ; a hard drive: the system on it?
                lbmi    drm_x
                lbsr    dr_open
                bcs     drm_sw
                leax    s_desk,pcr      ; (FindFile: System after the root)
                stx     <r6
                jsr     FindFile
                bcs     drm_sw          ; no System there: drive A stays
                lda     swOnly
                sta     sysDrv
                ldx     #numDrives      ; (0.560) the drives stay the launch
                leau    dr_sv,pcr       ;   disk's, the machine booted (one
                lbsr    dr_cp5          ;   image serves IDE and DriveWire:
                jsr     cf_load         ;   2026-11-10); its TIGER
                leax    dr_sv,pcr       ;   Prefs: the other settings from
                ldu     #numDrives      ;   now on
                lbsr    dr_cp5
                lbsr    dr_order        ; (and its drives, lettered and
                lbsr    dr_assign       ;   driven again)
                jsr     k_InpApply
                lda     swOnly          ; (still a hard drive there?)
                bpl     drm_s
                clr     sysDrv          ; no: drive A after all
                bra     drm_x
drm_s           sta     sysDrv
drm_sw          lda     swOnly          ; its swap file into the pool now
                lbsr    dr_open
                bcs     drm_x
                ldb     dr_fill,pcr     ; (0.743: SwapScan is File Tools', which
                beq     drm_ss          ;   needs room: the pool held below the
                ldx     dr_fx,pcr       ;   drivers let go while it runs, then
                jsr     mm_rel          ;   held again, as dsw_p does)
drm_ss          jsr     SwapScan
                ldb     dr_fill,pcr
                beq     drm_x
                bsr     dr_hold
                bra     drm_x
; the pool held again, B pages. (2026-12-30) No such run any more: nothing is held.
; It was not looked at, and what X was then, 55 pages in the Kernal, was "given
; back" at the end: free in the memory's map
dr_hold         jsr     mm_alloc
                bcc     drh_1
                clr     dr_fill,pcr
drh_1           stx     dr_fx,pcr
                rts
drm_x           lbsr    dr_swin         ; (0.674) Memory stage 2
                lda     sysDrv          ; the system drive current, opened
                beq     drm_a
                lbsr    dr_open
                bcs     drm_z
                leax    s_user,pcr      ; the home, as on a boot disk:
                stx     <r6             ;   the deskTop opens USER
                jsr     FindFile
                bcs     drm_z
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                bra     drm_z
drm_a           lbsr    dr_open
drm_z           lbsr    dr_sxr          ; (0.693) Swap Windows' unused: back
                ldb     dr_fill,pcr     ; the pool held for the drivers: back
                beq     drm_zz
                ldx     dr_fx,pcr
                jsr     mm_rel
drm_zz          lbsr    dr_lend         ; (2026-12-27) the lending code
                lbsr    dr_low          ; (0.691) a MOOH: a driver out of the pool
                lbsr    dr_up           ; (2026-12-27) a stock 64K: up beside HyFS
                lda     #$FF            ; (0.554) the search path found again
                sta     sp_drv          ;   (File Tools, with the pool free and
                lbra    dr_wd           ;   from the system drive now); (0.707)
                                        ;   the watchdog, last (after every
                                        ;   patch: 6309, Swap Windows)

;----------------------------------------------------------------------
; dr_lend (2026-12-27): the pages lent to File Tools and HyFS Write on a stock
; 64K (drivers/hyborrow.asm): none yet; its two pieces into sectors 254 and
; 255 of the system volume's bootstrap area, written only if others are there
;----------------------------------------------------------------------
dr_lend         ldd     #0
                std     bw_lsn
                clr     bw_n
                lda     #208
                sta     bw_cnt
                ldx     #bw_tab
                ldd     #$FF00
                std     ,x++
                std     ,x++
                std     ,x
                ldu     bv_fs
                lbeq    dbw_x
                tst     23,u
                lbne    dbw_x
                lda     sysDrv
                jsr     20,u
                lbcs    dbw_x
                stx     bw_lsn
                leax    254,x
                stx     dbw_l,pcr
                leay    dbw_c,pcr
                bsr     dbw_1
                ldx     dbw_l,pcr       ; (253)
                leax    -1,x
                stx     dbw_l,pcr
                leay    dbw_c+256,pcr
                bsr     dbw_1
                ldx     dbw_l,pcr       ; (255)
                leax    2,x
                stx     dbw_l,pcr
                leay    dbw_c+512,pcr
                bsr     dbw_1
                ldx     dbw_l,pcr       ; (2026-12-28: 206, 207: a window's
                leax    -49,x           ;   picture)
                stx     dbw_l,pcr
                leay    dbw_c+768,pcr
                bsr     dbw_1
                ldx     dbw_l,pcr
                leax    1,x
                stx     dbw_l,pcr
                leay    dbw_c+1024,pcr
dbw_1           pshs    y               ; Y = one piece, dbw_l its sector
                ldy     #diskBlkBuf
                ldb     #11             ; (rv_rawr)
                bsr     dbw_io
                puls    y
                bcs     dbw_x
                ldx     #diskBlkBuf
                pshs    y
                clrb
dbw_v           lda     ,y+
                cmpa    ,x+
                bne     dbw_w
                decb
                bne     dbw_v
                puls    y,pc
dbw_w           puls    y
                ldb     #14             ; (rv_raww)
dbw_io          ldu     bv_fs
                leau    b,u
                stu     dbw_v2,pcr
                ldx     dbw_l,pcr
                ldu     #1
                lda     sysDrv
                clrb
                jmp     [dbw_v2,pcr]
dbw_x           rts
dbw_l           fdb     0
dbw_v2          fdb     0
dbw_c           includebin "hyborrow.bin"

;----------------------------------------------------------------------
; dr_low (0.691; the Kernal list, item 2): on a MOOH or CoCo 3 with
; its four snapshot blocks, the first loaded driver of 3 pages or less (the
; hard drive's: IDE, the SDC, the MOOH's SD, DriveWire) copied down to
; DR_LOW ($1D00-$1FFF), out of the pool: a program gets the whole $4000-
; $7FFF (64 pages, was 61). The save-under area, there below the paging
; window, ends at DR_LOW instead (its larger saves go to the snapshot
; blocks; the small part keeps their entries and the menus' small ones):
; its three limits patched as mw_init patches them. A driver is position-
; independent and its table is its entry (dv_tab: its address), so it runs
; where it is put; its pool pages are let go, its descriptor kept ($FE).
;----------------------------------------------------------------------
DR_LOW          equ     $1D00
DR_LOWSZ        equ     $0300
dr_low          lda     mmuKind
                lbeq    dlo_x
                cmpa    #2              ; (2026-12-30) not under the Color
                bne     dlo_0           ;   Computer 3's own color screens (GIME
                lda     vidCfg          ;   Screen): what draws there has its
                cmpa    #5              ;   variables at $1D00. dr_up takes the
                lbhs    dlo_x           ;   driver to the top of the pool
dlo_0           equ     *
                lda     sv_nbk
                cmpa    #4
                lblo    dlo_x
                leau    dr_desc,pcr
                ldb     #KINDS
dlo_l           pshs    b
                lda     MD_H,u          ; loaded, in the pool?
                cmpa    #$80
                lbhs    dlo_n
                ldd     MD_VEC,u        ; its start: the page its table is in,
                clrb                    ;   or one before (the header)
                tfr     d,y
                lda     #3
dlo_f           ldx     ,y
                cmpx    #M_SYNC
                beq     dlo_g
                leay    -256,y
                deca
                bne     dlo_f
                bra     dlo_n
dlo_g           ldd     M_SIZE,y
                addd    M_MEM,y
                cmpd    #DR_LOWSZ
                bhi     dlo_n
                pshs    cc              ; (no interrupt while it moves)
                orcc    #$50
                tfr     d,x             ; copied down
                sty     dlo_st,pcr      ; (its start, kept)
                pshs    y
                ldy     #DR_LOW
dlo_c           lda     [,s]
                sta     ,y+
                pshs    x
                ldx     2,s
                leax    1,x
                stx     2,s
                puls    x
                leax    -1,x
                bne     dlo_c
                leas    2,s
                ldd     MD_VEC,u        ; its table there: start - DR_LOW off
                subd    dlo_st,pcr
                addd    #DR_LOW
                pshs    d               ; (new)
                ldx     #dv_tab         ; every drive it served: there
                lda     #4
dlo_t           ldy     ,x
                cmpy    MD_VEC,u
                bne     dlo_t2
                ldy     ,s
                sty     ,x
dlo_t2          leax    2,x
                deca
                bne     dlo_t
                tfr     u,x             ; its pool pages back
                jsr     md_free
                puls    d
                std     MD_VEC,u
                lda     #$FE            ; (kept: not the pool's)
                sta     MD_H,u
                ldd     #DR_LOW         ; the save-under area ends below it
                std     svp_1+2
                std     svp_2+2
                ldd     #DR_LOW-9
                std     sv_pool+1
                puls    cc
                puls    b,pc
dlo_n           puls    b
                leau    6,u
                decb
                lbne    dlo_l
dlo_x           rts
dlo_st          fdb     0

;----------------------------------------------------------------------
; dr_up (2026-12-27): on a stock 64K with a HyFS volume, the drivers loaded
; before the HyFS module were left at the bottom of the pages it was loaded
; through, 13 pages below the rest: the pool in two pieces, neither with
; room for the UI Library's 15 beside the deskTop (its boxes had no frames,
; its menu bar no clock). Each is copied to the highest free pages, as
; dr_low copies one down, and its old pages let go.
; (2026-12-30: or with the system on a hard drive in RBF, started from the
; launch floppy: its driver was left in the middle, 11 pages on each side.)
;----------------------------------------------------------------------
dr_up           lda     mmuKind
                beq     dru_64
                cmpa    #2              ; (2026-12-30) and under the Color
                lbne    dlo_x           ;   Computer 3's own color screens, where
                lda     vidCfg          ;   dr_low leaves it: in the middle it
                cmpa    #5              ;   split the pool in 26 pages and 14
                lblo    dlo_x
                inc     du_lo,pcr       ; (not into the cache)
                bra     dru_0
dru_64          lda     dr_hf,pcr
                ora     sysDrv
                bne     dru_0
                inc     du_lo,pcr       ; (2026-12-30) the system on a floppy: its
                                        ;   cache stays. The install disk: 17
                                        ;   and 9 pages, File Tools wants 19
dru_0           leau    dr_desc,pcr
                ldb     #KINDS
dru_l           pshs    b,u
                lda     MD_H,u          ; loaded, in the pool?
                lbmi    dru_n
                ldb     #4              ; its handle's entry: page, pages
                mul
                addd    #HANDLE_TAB
                tfr     d,x
                ldd     ,x
                std     du_pg,pcr
                lda     #DU_LOW/256     ; (one of 512 bytes or less: into the
                sta     mm_start        ;   disk cache's last two sectors, out
                lda     #$FE            ;   of the pool: a hard drive needs no
                cmpb    #2              ;   cache of three)
                bne     dru_p
                tst     du_lo,pcr
                bne     dru_p
                inc     du_lo,pcr
                sta     du_h,pcr
                ldy     bv_rd           ; the cache: one sector, emptied
                lda     #1
                sta     -1,y
                jsr     [bv_dci]
                lda     mm_start
                bra     dru_m
dru_p           jsr     mm_newtop       ; (A: the new pages' handle)
                bcs     dru_n
                sta     du_h,pcr
                lda     mm_start
                cmpa    du_pg,pcr
                blo     dru_f           ; (no higher: as it is)
dru_m           pshs    cc              ; (no interrupt while it moves)
                orcc    #$50
                clrb
                tfr     d,y             ; Y: where to
                lda     du_pg,pcr
                tfr     d,x             ; X: from
dru_c           ldd     ,x++
                std     ,y++
                tfr     y,d
                tstb
                bne     dru_c
                dec     du_pg+1,pcr
                bne     dru_c
                ldx     #dv_tab         ; its table there; every drive it
                lda     mm_start        ;   serves
                suba    du_pg,pcr
                clrb
                addd    MD_VEC,u
dru_t           ldy     ,x++
                cmpy    MD_VEC,u
                bne     dru_t2
                std     -2,x
dru_t2          cmpx    #dv_tab+2*4
                blo     dru_t
                std     MD_VEC,u
                puls    cc
                lda     MD_H,u          ; the old pages back, the new its own
                ldb     du_h,pcr
                stb     MD_H,u
                bra     dru_g
dru_f           lda     du_h,pcr
dru_g           jsr     mm_dispose
dru_n           puls    b,u
                leau    6,u
                decb
                lbne    dru_l
                rts
du_pg           fcb     0,0             ; its page, its pages
du_h            fcb     0
du_lo           fcb     0
DU_LOW          equ     DC_DATA+$100
dr_hf           fcb     0               ; the HyFS module was loaded

;----------------------------------------------------------------------
; dr_swin (0.674, Memory stage 2): the Memory page's "On the hard drive"
; choices (TIGER Prefs byte 47: 1 a faster disk, 2 more for programs) with
; the swap file on a hard drive: Swap Windows loaded, beside the drivers,
; and started (it patches the Kernal; apps/swapwin.asm). Nothing otherwise.
;----------------------------------------------------------------------
dr_swin         lda     swOnly          ; a hard drive's swap file
                lbmi    dsw_x
                lda     mmuKind         ; (0.680) a MOOH or CoCo 3: the paging
                lbne    dsw_x           ;   window's blocks keep the windows'
                                        ;   pictures, faster than the disk
                lda     sysDrv          ; the choice, from the system drive's
                lbsr    dr_open         ;   TIGER Prefs
                lbcs    dsw_x
                leax    s_pref,pcr
                stx     <r6
                jsr     FindFile
                lbcs    dsw_x
                ldd     #48
                std     <r2
                ldx     #fileHeader
                stx     <r7
                jsr     ReadFile
                lbcs    dsw_x
                lda     fileHeader
                cmpa    #'T
                lbne    dsw_x
                lda     fileHeader+47
                lbeq    dsw_x
                cmpa    #3
                lbhs    dsw_x
                sta     dr_mem,pcr
                ldb     dr_fill,pcr     ; (0.675: it is in System/Drivers: the
                beq     dsw_p           ;   system drive's search path, which
                ldx     dr_fx,pcr       ;   File Tools makes, needs room: the
                jsr     mm_rel          ;   pool held below the drivers let go
dsw_p           lda     #$FF            ;   while it is made, then held again,
                sta     sp_drv          ;   the same pages, so Swap Windows
                leax    s_swin,pcr      ;   still goes beside the drivers)
                stx     <r6
                jsr     FindFile
                pshs    cc
                ldb     dr_fill,pcr
                beq     dsw_q
                lbsr    dr_hold
dsw_q           puls    cc
                lbcs    dsw_x
                lbsr    dr_sxr          ; (0.693) its pages free: it goes there
                leax    dr_swd,pcr
                lda     #$FF
                sta     MD_H,x
                lda     #1
                sta     MD_H+1,x
                leay    s_swin,pcr
                sty     MD_NAME,x
                stx     mdl_d
                jsr     md_load
                lbcs    dsw_x
                lda     dr_mem,pcr
                ldb     swOnly
                jsr     [dr_swd+MD_VEC,pcr]
                lbcc    dsw_x
                leax    dr_swd,pcr      ; not put in: its pages back
                jsr     md_free
dsw_x           rts
dr_mem          fcb     0
dr_swd          zmb     6
s_pref          fcn     "TIGER Prefs"
s_swin          fcn     "Swap Windows"

;----------------------------------------------------------------------
; dr_hda (0.695; 2026-11-22: the booted .vhd "move the HDD image
; to drive C"): a boot driver whose DV_FLAGS say DVF_HDA (the CoCo SDC's,
; TIGER started from the hard drive image in its drive 0) has drive A the
; hard drive: A becomes kind 4 (a hard drive image on the boot driver), so
; dr_order letters it C and dr_assign makes it the hard drive (its swap
; file, the system drive); DVF_MOVED tells the driver (which then serves
; the kind-4 drive, and gives the floppy letters no disk). A kind-4 drive
; already in TIGER Prefs (saved after an earlier start) is the same image:
; dropped first.
;----------------------------------------------------------------------
dr_hda          clr     dr_hd,pcr
                ldu     dv_tab          ; (drive A's: the boot driver's table)
                lda     DV_FLAGS,u
                bita    #DVF_HDA
                beq     dh_x
                bita    #DVF_MOVED
                bne     dh_x
                ldx     #driveType
                ldb     #1
dh_l            cmpb    numDrives
                bhs     dh_a
                lda     b,x
                anda    #DRV_KIND
                cmpa    #DRK_HD
                bne     dh_n
                pshs    b               ; dropped: the ones after it moved up
dh_s            cmpb    #3
                bhs     dh_z
                incb
                lda     b,x
                decb
                sta     b,x
                incb
                bra     dh_s
dh_z            clr     3,x
                dec     numDrives
                puls    b
                bra     dh_l
dh_n            incb
                bra     dh_l
dh_a            lda     ,x              ; drive A: kind 4
                anda    #~DRV_KIND
                ora     #DRK_HD
                sta     ,x
                inc     dr_hd,pcr
                ldd     dv_part         ; (2026-12-26) where its volume starts:
                std     dr_bp,pcr       ;   the boot track set it (a partition)
                lda     dv_part+2
                sta     dr_bp+2,pcr
dh_x            rts
; dr_hdm: the driver told, once the drivers are loaded (they are read from
; the image while it is still drive A); from now on it is drive C
dr_hdm          tst     dr_hd,pcr
                beq     dhm_x
                ldu     dr_boot,pcr     ; (the boot driver's table)
                lda     DV_FLAGS,u
                ora     #DVF_MOVED
                sta     DV_FLAGS,u
dhm_x           rts
dr_hd           fcb     0
dr_bp           fcb     0,0,0

dr_cp5          ldb     #5              ; numDrives, driveType: X to U
dcp_l           lda     ,x+
                sta     ,u+
                decb
                bne     dcp_l
                rts

dr_open         adda    #8
                jsr     SetDevice
                jmp     OpenDisk

;----------------------------------------------------------------------
; dr_order: the drive letters as DOS has them (2026-11-09): the
; floppies first (kind 0, in their order), then the others (a hard drive,
; DriveWire) from C on, or from the first letter after the floppies; a
; floppy letter left between is a standard drive (DOS's B). Four letters
; in all: floppies past them are left out while the others are there.
;----------------------------------------------------------------------
dr_order        clrb
                clr     dr_nf,pcr
                clr     dr_no,pcr
dro_l           cmpb    numDrives
                bhs     dro_d
                ldx     #driveType
                lda     b,x
                beq     dro_n
                pshs    b
                bita    #DRV_KIND
                bne     dro_o
                leax    dr_flp,pcr      ; a floppy
                ldb     dr_nf,pcr
                inc     dr_nf,pcr
                bra     dro_s
dro_o           leax    dr_oth,pcr      ; another kind
                ldb     dr_no,pcr
                inc     dr_no,pcr
dro_s           sta     b,x
                puls    b
dro_n           incb
                cmpb    #4
                blo     dro_l
dro_d           lda     dr_no,pcr       ; floppies only: as they are
                beq     dro_x
                lda     dr_nf,pcr       ; the others' first letter: C, or
                cmpa    #2              ;   the one after the floppies
                bhs     dro_h
                lda     #2
dro_h           adda    dr_no,pcr       ; (past D: fewer floppy letters)
                cmpa    #4
                bls     dro_h2
                lda     #4
dro_h2          suba    dr_no,pcr
                sta     dr_h,pcr
                ldx     #driveType
                clrb
dro_w           cmpb    dr_h,pcr        ; the floppies' letters
                bhs     dro_wo
                lda     #DRV_SS35       ;   (one between: a standard drive)
                cmpb    dr_nf,pcr
                bhs     dro_ws
                leay    dr_flp,pcr
                lda     b,y
dro_ws          sta     b,x
                incb
                bra     dro_w
dro_wo          leay    dr_oth,pcr      ; then the others'
                lda     dr_no,pcr
                sta     dr_t,pcr
dro_wl          lda     ,y+
                sta     b,x
                incb
                dec     dr_t,pcr
                bne     dro_wl
                stb     numDrives
dro_z           cmpb    #4              ; the rest: none
                bhs     dro_x
                clr     b,x
                incb
                bra     dro_z
dro_x           rts

;----------------------------------------------------------------------
; dr_assign: each drive its driver (dv_tab): its kind's file from System,
; loaded once for all the drives it serves and started; the boot driver
; for the floppies (and a driver that could not be loaded). swOnly: the
; first IDE drive ($FF none).
;----------------------------------------------------------------------
dr_assign       lda     #$FF
                sta     swOnly
                clr     dr_d,pcr
dra_l           ldb     dr_d,pcr
                cmpb    numDrives
                lbhs    dra_b
                ldx     #driveType
                lda     b,x
                anda    #DRV_KIND
                lbeq    dra_b
                cmpa    #DRK_HD         ; (0.560) a hard drive image on the
                bne     dra_k           ;   boot driver (DriveWire): the hard
                lda     swOnly          ;   drive, if none came first
                lbpl    dra_b
                ldb     dr_d,pcr
                stb     swOnly
                lbra    dra_b
dra_k           lsra                    ; the kind (1-3): its descriptor
                lsra
                lsra
                lsra
                cmpa    #KINDS
                bhi     dra_b
                deca
                ldb     #6
                mul
                leax    dr_desc,pcr
                leax    d,x
                stx     dr_dp,pcr
                lda     MD_H,x          ; loaded for another drive already?
                cmpa    #$FF
                bne     dra_set
                stx     mdl_d           ; no: its file into pages of its own
                jsr     md_load
                bcs     dra_b
                ldx     dr_dp,pcr       ; started
                ldx     MD_VEC,x
                leay    dr_abi,pcr      ; (2026-12-23) Y = the Kernal's
                jsr     DV_INIT,x       ;   addresses for it (drvif.inc DA_)
dra_set         ldy     dr_dp,pcr
                ldd     MD_VEC,y
                bsr     dra_put
                leax    dr_desc+6*7,pcr ; (0.746) RAM0: the swap drive, before
                cmpx    dr_dp,pcr       ;   any hard drive (RAM is fastest)
                bne     dra_hd
                lda     dr_d,pcr
                sta     swOnly
                bra     dra_n
dra_hd
                leax    dr_desc+6*2,pcr ; a hard drive (IDE, or 0.616 an SDC
                cmpx    dr_dp,pcr       ;   image), the first
                beq     dra_h
                leax    dr_desc+6*4,pcr
                cmpx    dr_dp,pcr
                beq     dra_h
                leax    dr_desc+6*5,pcr ; (0.666) or the MOOH's SD card
                cmpx    dr_dp,pcr
                beq     dra_h
                leax    dr_desc+6*6,pcr ; (0.739) or the emulator's virtual
                cmpx    dr_dp,pcr       ;   hard disk
                bne     dra_n
dra_h
                lda     swOnly
                bpl     dra_n
                lda     dr_d,pcr
                sta     swOnly
                bra     dra_n
dra_b           ldd     dr_boot,pcr     ; the boot driver
                bsr     dra_put
dra_n           inc     dr_d,pcr
                lda     dr_d,pcr
                cmpa    #4
                lblo    dra_l
                lbra    dr_ptab         ; (0.748) then their partitions
dra_put         pshs    d
                ldb     dr_d,pcr
                lslb
                ldx     #dv_tab
                abx
                puls    d
                std     ,x
                rts

; dr_hyfs (2026-12-20): a drive (not a floppy) holding a HyFS volume
; (its LSN 0 marked "HyFS", docs/hyfs.md): the "HyFS" module (drivers/
; hyfsview.asm) at the pool's top, kept, and started; it shows such volumes
; to the Kernal as RBF ones. None: nothing loaded (its 8 pages kept free).
dr_hyfs         lda     curDrive
                pshs    a
                clr     dr_d,pcr
                ldx     bv_fs           ; (2026-12-27) started from a HyFS volume:
                beq     drf_l           ;   its starter's reader is at work, and
                lda     swOnly          ;   the modules are on that drive, whose
                bmi     drf_y           ;   letter may be another by now
                lbsr    dr_open
                bra     drf_y
drf_l           ldb     dr_d,pcr
                cmpb    numDrives
                bhs     drf_x
                ldx     #driveType
                lda     b,x
                bita    #DRV_KIND
                beq     drf_n
                tfr     b,a
                adda    #8
                jsr     k_SetDevice
                bcs     drf_n
                ldd     #0
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                bcs     drf_n
                ldd     diskBlkBuf
                cmpd    #$4879          ; "Hy"
                bne     drf_n
                ldd     diskBlkBuf+2
                cmpd    #$4653          ; "FS"
                bne     drf_n
drf_y           lbsr    dr_bank         ; (2026-12-27) a MOOH, a Color Computer
                bcc     drf_x           ;   3: in a block of its own
                ldx     #rb_desc        ; one is enough: loaded
                jsr     ld_res
                bcs     drf_x
                inc     dr_hf,pcr
                jsr     ,x
                bra     drf_x
drf_n           inc     dr_d,pcr
                bra     drf_l
drf_x           puls    a
                adda    #8
                jmp     k_SetDevice

; dr_bank (2026-12-27): "HyFS" and "HyFS Write" read into the pool one after
; the other and copied into the last block of extended RAM; "HyFS Gate"
; (drivers/hyfsgate.asm) kept in the pool. Carry set: not done (a stock
; machine, few blocks, no room, not on the disk), nothing changed.
dr_bank         lda     mmuKind
                beq     dbk_no
                lda     moohN
                cmpa    #5              ; (2026-12-28: was 4: a 128K Color
                blo     dbk_no          ;   Computer 3's are the deskTop's)
                deca
                adda    moohB0
                sta     dr_bb,pcr
                ldd     #WIN_ADDR
                std     dr_bt,pcr
                ldx     #rb_desc        ; the gate, by the reader's descriptor
                ldd     MD_NAME,x
                pshs    d
                leay    s_gate,pcr
                sty     MD_NAME,x
                jsr     ld_res
                puls    d
                std     rb_desc+MD_NAME ; (the carry survives these)
                bcs     dbk_no
                stx     dr_bg,pcr       ; (its start; its copying too)
                lda     ld_h
                sta     dr_bh,pcr
                ldx     #rb_desc
                bsr     dbk_ld
                bcs     dbk_ng
                std     dr_bs,pcr       ; the reader's start
                ldx     #hw_desc
                bsr     dbk_ld
                bcs     dbk_ng
                std     dr_bw,pcr       ; the writer's routine
                dec     moohN           ; the block is ours
                lda     dr_bb,pcr
                ldx     dr_bw,pcr
                ldy     dr_bs,pcr
                ldu     #0
                jsr     [dr_bg,pcr]
                andcc   #$FE
                rts
dbk_ng          lda     dr_bh,pcr       ; the gate goes again
                jsr     mm_dispose
dbk_no          orcc    #1
                rts
; X = a module's descriptor: into the block at dr_bt (moved past it) -> D =
; its routine there. Carry set: not.
dbk_ld          stx     mdl_d
                pshs    x
                jsr     md_load
                bcs     dbk_x
                ldx     mdl_base
                ldd     M_SIZE,x
                addd    dr_bt,pcr
                cmpd    #WIN_ADDR+$2000
                bhi     dbk_f
                std     dr_be,pcr
                lda     dr_bb,pcr
                ldy     dr_bt,pcr
                ldu     dr_be,pcr
                jsr     [dr_bg,pcr]
                ldx     ,s
                ldd     MD_VEC,x
                subd    mdl_base
                addd    dr_bt,pcr
                pshs    d
                ldd     dr_be,pcr
                std     dr_bt,pcr
                jsr     md_free
                puls    d
                andcc   #$FE
dbk_x           puls    x,pc
dbk_f           ldx     ,s
                jsr     md_free
                orcc    #1
                puls    x,pc
dr_bt           fdb     0
dr_be           fdb     0
dr_bs           fdb     0
dr_bw           fdb     0
dr_bg           fdb     0
dr_bb           fcb     0
dr_bh           fcb     0
s_gate          fcn     "HyFS Gate"

dr_abi          fdb     DA_MAGIC,DA_MAGIC2
                fcb     4
                fdb     dv_alsn,dk_wr,xc_wdk,dk_live
s_desk          fcn     "DESK TOP"
s_inst          fcn     "Install TIGER"
s_user          fcn     "User"
dr_names        fcn     "DriveWire"
                fcn     "Becker"
                fcn     "IDE"
                fcn     ""              ; (kind 4: none)
                fcn     "SDC"
                fcn     "MOOH SD"       ; (0.666)
                fcn     "Virtual HD"    ; (0.738)
                fcn     "PSG RAM"       ; (0.746) RAM0
dr_d            fcb     0
;----------------------------------------------------------------------
; dr_6309 (Kernal 0.972; 2026-11-18: 6309 support, stage 1): a
; Hitachi 6309 found (COMD complements both halves of D; on a 6809 the
; $10 is a prefix it ignores and only A is complemented), the 6309 patches
; (build/p6309.inc, tools/mk6309.py) put over the Kernal's copy and fill
; loops: TFM in place of a byte loop. Every patch's old bytes are checked
; first: if any differ (a Kernal they were not made for), none is put in.
; Nothing on a 6809. The flag d63_is says what was found.

;----------------------------------------------------------------------
; dr_auto (2026-12-19): each drive whose kind is DRK_AUTO becomes the kind
; of the first hard drive that answers: an emulator's virtual hard disk
; (an unknown command at $FF83 answered $FE), IDE (two registers read back
; as written, on any Multi-Pak slot), the MOOH's SD card (a MOOH), the CoCo
; SDC (in its command mode $FF4A does not read back as written, on any
; slot), the Becker port (DriveWire's OP_TIME answered); none of those:
; DriveWire on the serial port (a FujiNet, or a PC's DriveWire server),
; which cannot be asked without its timing, so it is last. The drivers
; themselves look again when started.
;----------------------------------------------------------------------
dr_auto         clr     dr_d,pcr
dau_l           ldb     dr_d,pcr
                cmpb    numDrives
                bhs     dau_x
                ldx     #driveType
                lda     b,x
                anda    #DRV_KIND
                cmpa    #DRK_AUTO
                bne     dau_n
                lbsr    da_find         ; A = the kind found (0: none)
                ldb     dr_d,pcr
                ldx     #driveType
                pshs    a
                lda     b,x
                anda    #~DRV_KIND
                ora     ,s+
                sta     b,x
                anda    #DRV_KIND
                bne     dau_n
                incb                    ; none: the last drive dropped
                cmpb    numDrives
                bne     dau_n
                dec     numDrives
dau_n           inc     dr_d,pcr
                bra     dau_l
dau_x           rts

da_find         pshs    cc
                orcc    #CC_I|CC_F
                lda     #$55            ; the virtual hard disk: an unknown
                sta     $FF83           ;   command, answered $FE
                lda     $FF83
                cmpa    #$FE
                bne     daf_i
                lda     #DRK_VHD
                puls    cc,pc
daf_i           leay    da_ide,pcr      ; IDE, on any slot
                lbsr    da_slots
                bcs     daf_m
                lda     #DRK_IDE
                puls    cc,pc
daf_m           lda     mmuKind         ; a MOOH: its SD card
                cmpa    #1
                bne     daf_s
                lda     #DRK_MSD
                puls    cc,pc
daf_s           leay    da_sdc,pcr      ; the SDC, on any slot
                lbsr    da_slots
                bcs     daf_b
                lda     #DRK_SDC
                puls    cc,pc
daf_b           lda     #$23            ; the Becker port (an emulator's
                sta     $FF42           ;   DriveWire): OP_TIME answered
                ldx     #20000          ;   with 6 bytes
dab_w           lda     $FF41
                bita    #$02
                bne     dab_y
                leax    -1,x
                bne     dab_w
                lda     dskReg          ; (no: $FF42 was the floppy latch's
                anda    #$7F            ;   mirror: put back)
                sta     $FF40
                lda     #DRK_DW         ; none of them: DriveWire on the
                puls    cc,pc           ;   serial port (a FujiNet, or a PC)
dab_y           ldb     #6              ; (the time read and dropped)
dab_r           ldx     #2000
dab_r2          lda     $FF41
                bita    #$02
                bne     dab_g
                leax    -1,x
                bne     dab_r2
                bra     dab_d
dab_g           lda     $FF42
                decb
                bne     dab_r
dab_d           lda     #DRK_BK
                puls    cc,pc

; da_slots: Y = a probe (carry clear: there): tried with SCS on each
; Multi-Pak slot, the one selected last; the slots put back. Carry clear:
; found (without a Multi-Pak $FF7F is nothing: no harm in the writes)
da_slots        lda     MPI_SLOT
                sta     da_mpi,pcr
                clrb
das_l           tfr     b,a
                eora    da_mpi,pcr
                anda    #3
                beq     das_n
                bsr     das_t
                bcc     das_y
das_n           incb
                cmpb    #4
                blo     das_l
                ldb     da_mpi,pcr
                andb    #3
                bsr     das_t
das_y           pshs    cc
                lda     da_mpi,pcr
                sta     MPI_SLOT
                puls    cc,pc
das_t           pshs    b,y
                lda     da_mpi,pcr
                anda    #$F0
                ora     ,s
                sta     MPI_SLOT
                jsr     ,y
                puls    b,y,pc

da_ide          lda     #$12            ; two of its registers as written
                sta     $FF53
                lda     #$21
                sta     $FF54
                lda     $FF53
                cmpa    #$12
                bne     dai_n
                lda     $FF54
                cmpa    #$21
                bne     dai_n
                andcc   #$FE
                rts
dai_n           orcc    #1
                rts

da_sdc          lda     $FF41           ; (2026-12-27) as drivers/sdc.asm's: two
                bita    #$FD            ;   bits of $FF43 follow the flash's data
                beq     dai_n           ;   register (0 or 2 here: a Becker port)
                clr     $FF42
                lda     $FF43
                ldb     #$64
                stb     $FF42
                eora    $FF43
                clr     $FF42
                cmpa    #$60
                bne     dai_n
                andcc   #$FE
                rts
da_mpi          fcb     0

;----------------------------------------------------------------------
dr_6309         clr     d63_is,pcr
                clrb
                fdb     $1043           ; COMD (6309) / COMA (6809)
                tstb
                beq     d63_x
                inc     d63_is,pcr
                leax    p6309_tab,pcr   ; all as the Kernal has them?
d63_c           ldy     ,x++
                beq     d63_w
                ldb     ,x+
                pshs    b
d63_cl          lda     ,x+
                cmpa    ,y+
                bne     d63_no
                decb
                bne     d63_cl
                puls    b
                abx                     ; (past the new bytes)
                bra     d63_c
d63_no          puls    b,pc
d63_w           pshs    cc              ; yes: put them in, interrupts off
                orcc    #$50
                leax    p6309_tab,pcr
d63_wl          ldy     ,x++
                beq     d63_d
                ldb     ,x+
                abx                     ; (past the old bytes)
d63_wb          lda     ,x+
                sta     ,y+
                decb
                bne     d63_wb
                bra     d63_wl
d63_d           inc     d63_is,pcr      ; 2: patched
                puls    cc
d63_x           rts
d63_is          fcb     0               ; 0 a 6809, 1 a 6309 not patched, 2 patched

;----------------------------------------------------------------------
; dr_ptab (0.748; docs/partitions.md, tools/mkpart.py): each drive's
; partition from its device's table, its sector 0 read through the drive's
; driver: "TPT1", then 32-byte entries from $20 (type, flags, start (3),
; size (3), ID, name). A drive of IDE or the MOOH's SD card (one device,
; every drive of the kind on it) gets the device's first TIGER or NitrOS-9
; partition, the next drive of the kind the next one; a drive of the other
; kinds (an image, or a server's drive, of its own) its first. No table: as
; dr_parts left it. Floppies and RAM disks have none.
; (2026-12-27) A table with no volume for the drive, a GPT ("EFI PART" in
; sector 1) or a FAT volume instead of a table: the drive is other systems'. Its start is made $FF0000, and the
; Kernal's dk_rw refuses it. It was left the whole device before: Install
; TIGER offered to erase it. The Partitions tool still reads the table (it
; sets the start to 0 meanwhile).
;----------------------------------------------------------------------
dr_ptab         lbsr    dr_parts        ; (the letters settled: the old
                lda     curDrive        ;   layout first, then the tables)
                pshs    a
                clr     dp_d,pcr
dpt_l           ldb     dp_d,pcr
                cmpb    #4
                lbhs    dpt_x
                ldx     #driveType
                lda     b,x
                anda    #DRV_KIND
                lbeq    dpt_n           ; (a floppy, the boot disk's)
                cmpa    #DRK_PSG
                lbhs    dpt_n           ; (a RAM disk)
                cmpa    #DRK_HD         ; (2026-12-26) the drive started from:
                bne     dpt_k           ;   known already
                tst     dr_hd,pcr
                lbne    dpt_n
dpt_k
                sta     dp_k,pcr
                clr     dp_i,pcr        ; which of its kind's partitions:
                cmpa    #DRK_IDE        ;   for IDE and the MOOH's SD, the
                beq     dpt_c           ;   drives of the kind before it
                cmpa    #DRK_MSD
                bne     dpt_r
dpt_c           tstb
                beq     dpt_r
                decb
                lda     b,x
                anda    #DRV_KIND
                cmpa    dp_k,pcr
                bne     dpt_c
                inc     dp_i,pcr
                bra     dpt_c
dpt_r           ldb     dp_d,pcr        ; the device's sector 0
                stb     curDrive
                ldd     #0
dpt_rs          std     dv_alsn+1       ; (again with 1: a GPT's header)
                clr     dv_alsn
                lbsr    dpt_rd
                lbcs    dpt_n
                ldd     ,x              ; the mark
                tst     dv_alsn+2       ; (sector 1: "EFI "?)
                bne     dpt_g
                cmpd    #$5450          ; "TP"
                bne     dpt_1
                ldd     2,x
                cmpd    #$5431          ; "T1"
                beq     dpt_t
dpt_1           cmpa    #$EB            ; a FAT volume over all of the drive (its
                beq     dpt_no          ;   first sector starts with a jump; no
                cmpa    #$E9            ;   volume of TIGER's has that many
                beq     dpt_no          ;   sectors)
                ldd     #1
                bra     dpt_rs
dpt_g           cmpd    #$4546          ; "EF"
                bne     dpt_w0
                ldd     2,x
                cmpd    #$4920          ; "I "
                beq     dpt_no
dpt_w0          leau    dp_0,pcr        ; no table: the device's own start
                lbra    dpt_w
dpt_t           ldb     5,x             ; its entries
                beq     dpt_no
                leax    $20,x
                lda     dp_i,pcr
dpt_e           pshs    b
                ldb     ,x
                cmpb    #PT_TIGER
                beq     dpt_v
                cmpb    #PT_NITROS
                bne     dpt_s
dpt_v           tsta                    ; a volume: this drive's?
                beq     dpt_f
                deca
dpt_s           puls    b
                leax    32,x
                decb
                bne     dpt_e
dpt_no          lbsr    dpt_pt          ; none for this drive: not TIGER's
                ldd     #$FF00
                std     ,u
                stb     2,u
                lbra    dpt_n
dpt_f           puls    b
                lbsr    dpt_pt          ; found: its start, the drive's
                ldd     2,x
                std     ,u
                lda     4,x
                sta     2,u
; (0.8.34) A packed OS-9 volume (docs/gpt-standard.md, 3: both halves of each
; sector used, as NitrOS-9's llide does) at U's start: TIGER's drivers see the
; even sectors of it only, the first of them good, so it would open, and be
; written to in the wrong places. The root's descriptor (DD.DIR) or, if that
; is an odd sector, its first directory sector is then at half its number.
dpt_w           lda     dp_k,pcr        ; (the two that use half sectors)
                cmpa    #DRK_IDE
                beq     dpt_w1
                cmpa    #DRK_MSD
                bne     dpt_n
dpt_w1          ldd     ,u              ; the volume's sector 0
                std     dv_alsn
                std     dp_b,pcr
                lda     2,u
                sta     dv_alsn+2
                sta     dp_b+2,pcr
                bsr     dpt_rd
                bcs     dpt_n
                ldd     9,x             ; (DD.DIR + 1) / 2
                addd    #1
                std     dp_w,pcr
                pshs    d
                lda     8,x
                adca    #0
                lsra
                ror     ,s
                ror     1,s
                pshs    a
                ldd     dp_b+1,pcr
                addd    1,s
                std     dv_alsn+1
                lda     dp_b,pcr
                adca    ,s
                sta     dv_alsn
                leas    3,s
                bsr     dpt_rd
                bcs     dpt_n
                ldd     ,x
                cmpd    #$2EAE          ; ".." first, or second: a directory's
                lbeq    dpt_no          ;   sector (NitrOS-9's, TIGER's)
                ldu     32,x
                cmpu    #$2EAE
                lbeq    dpt_no
                tsta                    ; or a directory's descriptor whose
                bpl     dpt_n           ;   first sector is the next one
                ldd     $11,x
                cmpd    dp_w,pcr
                lbeq    dpt_no
dpt_n           inc     dp_d,pcr
                lbra    dpt_l
dpt_x           puls    a
                sta     curDrive
                rts
dpt_pt          ldb     dp_d,pcr        ; U = the drive's dv_part
                lda     #3
                mul
                ldu     #dv_part
                leau    d,u
                rts
dpt_rd          clr     dk_wr           ; sector dv_alsn of drive dp_d read to
                ldd     #diskBlkBuf     ;   diskBlkBuf (X); C: not read
                std     <r4
                clr     diskBlkBuf      ; (nothing read: no mark)
                ldx     #dv_tab
                ldb     dp_d,pcr        ; its driver
                lslb
                ldx     b,x
                pshs    x
                jsr     DV_ON,x
                ldx     ,s
                jsr     DV_RW,x
                puls    x
                pshs    cc
                jsr     DV_OFF,x
                ldx     #diskBlkBuf
                puls    cc,pc
dp_0            fcb     0,0,0
dp_b            fcb     0,0,0           ; the volume's start
dp_w            fdb     0               ; its DD.DIR + 1
dp_d            fcb     0               ; the drive
dp_k            fcb     0               ; its kind
dp_i            fcb     0               ; the volume wanted, of the table's
PT_TIGER        equ     $54             ; (docs/partitions.md)
PT_NITROS       equ     $4F

; dr_parts (0.747): the Kernal's dv_part, each drive's partition start (24
; bits; the drivers get its sum with the LSN, dv_alsn). Until the partition
; table: 0, the whole device, but for IDE, whose drives are the hard
; drive's 16MB slices in order (the first IDE drive at 0, the next at
; 65,536...), as before
dr_parts        ldx     #dv_part
                ldb     #3*4
drp_z           clr     ,x+
                decb
                bne     drp_z
                ldx     #dv_part
                ldu     #driveType
                clrb                    ; (B: the IDE drives so far)
drp_l           lda     ,u+
                anda    #DRV_KIND
                cmpa    #DRK_HD         ; (2026-12-26) the drive started from
                bne     drp_i
                tst     dr_hd,pcr
                beq     drp_n
                pshs    d
                ldd     dr_bp,pcr
                std     ,x
                lda     dr_bp+2,pcr
                sta     2,x
                puls    d
                bra     drp_n
drp_i           cmpa    #DRK_IDE
                bne     drp_n
                stb     ,x
                incb
drp_n           leax    3,x
                cmpx    #dv_part+3*4
                blo     drp_l
                rts
                include "p6309.inc"

;----------------------------------------------------------------------
; dr_wd (0.707; docs/separate-maps.md section 10; 2026-11-28): the 6809 cannot stop a program writing over
; the Kernal or the MMU's registers, so TIGER notices instead. Put in last
; at every start-up, on every machine: WD_PG pool pages at the pool's top
; (mm_newtop: below the drivers, so the pool stays in one piece; at its
; bottom, the Drivers module's own pages left a hole under them and VM Test
; no longer loaded) with the code
; below, run first in the 60 Hz IRQ (then the Kernal's handler):
; - on a MOOH or CoCo 3, the system map's segments 4-7 (the Kernal's
;   blocks) checked against their values at start-up, every tick;
; - the Kernal's code summed, a 64-byte block a tick, the blocks
;   tools/mkwdmap.py found to be code only (build/wdmap.inc: about 15K
;   of the 26K, no data, nothing the Kernal writes); a sum per four blocks,
;   recorded the first time round (7 s), compared after.
; Something changed: the program is stopped (vidQuit: the IRQ returns to
; vid_exit, the deskTop, as CLEAR+BREAK does). On a MOOH or CoCo 3 with
; 12 blocks or more, the Kernal's $9800-$FEFF is copied into 4 blocks at
; start-up and the watched code put back from them first, the MMU's
; registers from their copy; the watchdog stays on. On a stock 64K there
; is no copy: the program is stopped and the watchdog goes off (the
; damage stays until TIGER is started again). Not while a disk driver
; waits for a sector (dk_live: its timing).
;----------------------------------------------------------------------
WD_PG           equ     3
; (2026-12-27) Nor on a stock 64K with a HyFS volume: it can only stop a
; program there, not repair, and the deskTop needs its pages.
dr_wd           lda     mmuKind
                bne     dwd_y
                tst     dr_hf,pcr
                lbne    dwd_x
dwd_y           ldb     #WD_PG          ; at the pool's top, below the drivers
                jsr     mm_newtop       ;   (the pool kept in one piece)
                lbcs    dwd_x
                lda     mm_start
                clrb
                std     dr_wx,pcr
                tfr     d,x
                leau    wd_beg,pcr
                ldd     #wd_end-wd_beg
dwd_cp          pshs    d
                lda     ,u+
                sta     ,x+
                puls    d
                subd    #1
                bne     dwd_cp
                ldu     dr_wx,pcr       ; U: the copy
                ldd     SV_IRQ+1        ; the Kernal's handler, after it
                std     wd_jmp+1-wd_beg,u
                clr     wd_mmu-wd_beg,u
                clr     wd_cp-wd_beg,u
                lda     mmuKind
                beq     dwd_go
                inc     wd_mmu-wd_beg,u ; the Kernal's segments, as now
                ldx     #MOOH_TR0+4
                leay    wd_tr-wd_beg,u
                ldb     #4
dwd_tr          lda     ,x+
                anda    #$3F
                sta     ,y+
                decb
                bne     dwd_tr
                lda     moohN           ; a copy of the Kernal: 4 blocks off
                cmpa    #12             ;   the top
                blo     dwd_go
                suba    #4
                sta     moohN
                adda    moohB0
                sta     wd_rb-wd_beg,u
                ldx     #$9800
                clr     dr_wi,pcr
dwd_cb          orcc    #CC_I|CC_F
                lda     wd_rb-wd_beg,u
                adda    dr_wi,pcr
                sta     WIN_TR
                ldy     #WIN_ADDR
dwd_cy          lda     ,x+
                sta     ,y+
                cmpx    #$FF00
                beq     dwd_ce
                cmpy    #WIN_ADDR+$2000
                blo     dwd_cy
                lda     win3
                sta     WIN_TR
                andcc   #~(CC_I|CC_F)
                inc     dr_wi,pcr
                bra     dwd_cb
dwd_ce          lda     win3
                sta     WIN_TR
                andcc   #~(CC_I|CC_F)
                inc     wd_cp-wd_beg,u
dwd_go          lda     #1
                sta     wd_lrn-wd_beg,u ; the first time round: recorded
                sta     wd_on-wd_beg,u
                ldd     #0
                std     wd_i-wd_beg,u
                clr     wd_acc-wd_beg,u
                orcc    #CC_I|CC_F
                leax    wd_irq-wd_beg,u
                stx     SV_IRQ+1
                andcc   #~(CC_I|CC_F)
dwd_x           andcc   #$FE
                rts
dr_wx           fdb     0
dr_wi           fcb     0

; The watchdog: copied into pool pages, position-independent
wd_beg
wd_irq          tst     dk_live         ; (a driver's sector wait: at once)
                lbne    wd_jmp
                tst     wd_on,pcr
                lbeq    wd_jmp
                tst     wd_mmu,pcr      ; the Kernal's segments
                beq     wd_c
                ldx     #MOOH_TR0+4
                leay    wd_tr,pcr
                ldb     #4
wd_m            lda     ,x+
                anda    #$3F
                cmpa    ,y+
                lbne    wd_hit
                decb
                bne     wd_m
wd_c            ldb     wd_i+1,pcr      ; block i watched? (wd_map bit i)
                andb    #7
                lda     #$80
wd_sh           tstb
                beq     wd_b
                lsra
                decb
                bra     wd_sh
wd_b            pshs    a
                ldd     wd_i,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                leax    wd_map,pcr
                abx
                lda     ,x
                anda    ,s+
                beq     wd_g
                ldd     wd_i,pcr        ; its 64 bytes into the group's sum
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                addd    #$9800
                tfr     d,x
                lda     wd_acc,pcr
                ldb     #64
wd_s            adda    ,x+
                rola
                decb
                bne     wd_s
                sta     wd_acc,pcr
wd_g            lda     wd_i+1,pcr      ; a group's last block: its sum
                anda    #3
                cmpa    #3
                bne     wd_nx
                ldd     wd_i,pcr
                lsra
                rorb
                lsra
                rorb
                leax    wd_sum,pcr
                abx
                lda     wd_acc,pcr
                tst     wd_lrn,pcr
                beq     wd_cmp
                sta     ,x
                bra     wd_cl
wd_cmp          cmpa    ,x
                bne     wd_hit
wd_cl           clr     wd_acc,pcr
wd_nx           ldd     wd_i,pcr
                addd    #1
                cmpd    #WD_NB
                blo     wd_st
                ldd     #0
                clr     wd_lrn,pcr
wd_st           std     wd_i,pcr
wd_jmp          jmp     $FFFF           ; (the Kernal's handler: set at start)
; something changed: put back (with the copy), the program stopped
wd_hit          tst     wd_mmu,pcr      ; the MMU's registers first
                beq     wh_1
                ldx     #MOOH_TR0+4
                leay    wd_tr,pcr
                ldb     #4
wh_m            lda     ,y+
                sta     ,x+
                decb
                bne     wh_m
wh_1            tst     wd_cp,pcr
                lbeq    wh_off
                lda     WIN_TR          ; every watched block from the copy
                anda    #$3F
                pshs    a
                ldd     #0
                std     wd_i,pcr
wh_l            ldb     wd_i+1,pcr
                andb    #7
                lda     #$80
wh_sh           tstb
                beq     wh_b
                lsra
                decb
                bra     wh_sh
wh_b            pshs    a
                ldd     wd_i,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                leax    wd_map,pcr
                abx
                lda     ,x
                anda    ,s+
                beq     wh_n
                ldd     wd_i,pcr        ; D = its offset from $9800
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                pshs    d
                lsra                    ; its copy's block: offset / 8K
                lsra
                lsra
                lsra
                lsra
                adda    wd_rb,pcr
                sta     WIN_TR
                ldd     ,s
                anda    #$1F
                addd    #WIN_ADDR
                tfr     d,y
                puls    d
                addd    #$9800
                tfr     d,x
                ldb     #64
wh_c            lda     ,y+
                sta     ,x+
                decb
                bne     wh_c
wh_n            ldd     wd_i,pcr
                addd    #1
                std     wd_i,pcr
                cmpd    #WD_NB
                blo     wh_l
                puls    a
                sta     WIN_TR
                ldd     #0              ; the sums go on (recorded again)
                std     wd_i,pcr
                clr     wd_acc,pcr
                inc     wd_lrn,pcr
                bra     wh_q
wh_off          clr     wd_on,pcr       ; (no copy: off)
wh_q            inc     vidQuit         ; the program stopped: the deskTop
                lbra    wd_jmp
wd_on           fcb     0
wd_mmu          fcb     0
wd_cp           fcb     0
wd_lrn          fcb     0
wd_rb           fcb     0               ; the copy's first block (register)
wd_tr           zmb     4               ; the Kernal's segments 4-7
wd_i            fdb     0
wd_acc          fcb     0
                include "wdmap.inc"
wd_sum          equ     *               ; (a byte a group of 4: after the copy)
wd_end          equ     *
WD_NG           equ     (WD_NB+3)/4

dr_dp           fdb     0
dr_boot         fdb     0
; dr_sxr (0.693): Swap Windows' pages, if still held, let go
dr_sxr          ldx     dr_sx,pcr
                beq     dsx_x
                ldb     #SWW_PG
                jsr     mm_rel
                clr     dr_sx,pcr
                clr     dr_sx+1,pcr
dsx_x           rts
dr_sx           fdb     0
dr_fill         fcb     0               ; pages held below the drivers
dr_fx           fdb     0
dr_nf           fcb     0               ; floppies, others (dr_order)
dr_no           fcb     0
dr_h            fcb     0               ; the others' first letter
dr_t            fcb     0
dr_flp          zmb     4
dr_oth          zmb     4
dr_desc         zmb     6*KINDS
dr_sv           zmb     5               ; the launch disk's drives (0.560)

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
