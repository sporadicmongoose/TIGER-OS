; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sysinfo.asm - System Info (2026-11-02: a panel of its own,
; reached from geos > TIGER info). A desk accessory of its own (
; 2026-11-03: it grows; listed in the geos menu, once a SYSTEM file):
; the computer, the CPU and its speed, the RAM and what is free of it, the
; extended memory (swap; none until the swap files arrive), the drives and
; the screen, in one box.
;
; CPU: $10 $43 is COMD on a Hitachi 6309 and COMA on a 6809 (which ignores
; the prefix), so D tells them apart. Speed: a loop of known length timed
; in frames (0.89 MHz or 1.79 MHz). CoCo 3: its MMU registers read back
; (the low 6 bits of $FFA7); writing them changes nothing while the MMU is
; off, which it is under TIGER Level 1, and a CoCo 2 has nothing there.
;----------------------------------------------------------------------
                include "hw.inc"
                include "version.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "drvif.inc"
                include "dvsyms.inc"
                include "devtab.inc"    ; (0.740) sname.inc

POOL_PG0        equ     FREE_POOL/256
POOL_PGN        equ     (FREE_POOL_END-FREE_POOL)/256

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     16
mod_name        fcs     "System Info"

; (0.549) "TW": a window of 8 pixels in the box's corner, kept by the
; Kernal while it is open, in place of the whole screen, which does not fit
; the save-under area on a 64K CoCo and so was redrawn by the deskTop when
; this closed (2026-11-09: the screen redrew several times). The
; box keeps what it covers itself (DoDlgBox), so nothing is redrawn.
                fcc     "TW"
                fcb     191,191
                fdb     0,7

da_start        leax    l_comp,pcr      ; the computer (the labels are the
                leay    s_coco2,pcr     ;   dialog's own, colons aligned)
                lda     mmuKind         ; (the Kernal found it: a CoCo 3's
                cmpa    #2              ;   GIME)
                bne     dc_m
                leay    s_coco3,pcr
dc_m            ldd     kbDrvV          ; (0.671) a Dragon: its boot driver
                cmpd    #$F000          ;   put in the Dragon's keyboard (the
                blo     dc_d            ;   driver area, the Kernal's top;
                leay    s_dragon,pcr    ;   the CoCo's matrix is the Kernal's)
dc_d            lbsr    cat

                leax    l_cpu,pcr       ; the CPU
                leay    s_6809,pcr
                ldd     #$FFFF
                fcb     $10,$43         ; COMD (6309) / COMA (6809)
                tstb
                bne     dp_1            ; B untouched: a 6809
                leay    s_6309,pcr
dp_1            lbsr    cat
                lbsr    speed
                lbsr    cat

                leax    l_ram,pcr       ; the RAM (a CoCo 3: all of its own,
                leay    s_ram,pcr       ;   128K or 512K)
                lda     mmuKind
                cmpa    #2
                bne     dr_6
                ldb     #64             ; (0.712) all of it: 64 blocks less
                subb    moohB0          ;   the first (a 128K one: from $30),
                clra                    ;   not moohN, which shrinks as the
                lbsr    kb8             ;   system takes blocks off the top
                bra     dr_7
dr_6            lbsr    cat
dr_7            leax    l_work,pcr      ; the program space apart (
                lbsr    freepg          ;   2026-11-03
                                        ;   did not add up at a glance)
                lsra
                lsra                    ; in K
                lbsr    dec
                leay    s_free,pcr
                lbsr    cat
                pshs    x               ; (0.674) the pool's size from VMInfo:
                jsr     VMInfo          ;   8 pages more with the Memory
                puls    x               ;   page's "more for programs"
                lda     <r1L
                lsra
                lsra
                lbsr    dec
                leay    s_k,pcr
                lbsr    cat

                leax    l_xram,pcr      ; extra RAM (2026-11-03: a
                lda     moohN           ;   MOOH's RAM is RAM, apart from the
                bne     dx_m            ;   swap files on the disks)
                leay    s_none,pcr
                lbsr    cat
                bra     dx_x
dx_m            ldb     #64             ; its K, then the part free: blocks
                subb    moohB0          ;   not holding a page (their bits
                lda     mmuKind         ;   in VM_SB: slots 0 to moohN-1).
                cmpa    #2              ;   (0.712) Its size: all 64 blocks
                bne     dx_k            ;   (a MOOH's 512K), a Color Computer
                subb    #8              ;   3's less its own 64K; was moohN,
dx_k            clra                    ;   after the system's blocks (fonts,
                lbsr    kb8             ;   libraries, snapshots): "256K"
                leay    s_sep,pcr
                lda     mmuKind         ; (a CoCo 3's: its own, past the 64K)
                cmpa    #2
                bne     dx_c
                leay    s_int,pcr
dx_c            lbsr    cat
                pshs    x
                ldx     #VM_SB
                clrb                    ; B = blocks in use
                clra                    ; A = the block
dx_l            pshs    a
                lsra
                lsra
                lsra
                lda     a,x
                pshs    a
                lda     1,s
                anda    #7
dx_s            beq     dx_t
                lsl     ,s
                deca
                bra     dx_s
dx_t            puls    a
                tsta
                bpl     dx_f
                incb
dx_f            puls    a
                inca
                cmpa    moohN
                blo     dx_l
                puls    x
                negb
                addb    moohN
                clra
                lbsr    kb8
                leay    s_xfree,pcr
                lbsr    cat
dx_x
                leax    l_ext,pcr       ; swap: the swap files on the disks,
                pshs    x               ;   their total and each drive's
                jsr     VMInfo
                stx     <r4             ; (the pool table)
                puls    x
                ldd     <r2
                subb    moohN           ; (VMInfo counts the MOOH's too)
                sbca    #0
                cmpd    #0              ; (0.574; 2026-11-11) no
                bne     de_some         ;   swap file: no "Swap:" line
                clr     ,x
                bra     de_none
de_some         lbsr    kb8             ; slots * 8 K
                clr     <r5L            ; (0.743: the drive, by its device's
                                        ;   name: " HD0: 1024K")
                ldb     #4
                stb     <r5H
de_l            ldu     <r4
                lda     ,u              ; this drive: a swap file?
                bmi     de_n
                leay    s_sep,pcr       ; " FD0:", " HD0:", ...
                lbsr    cat
                lda     <r5L
                lbsr    sn_put
                clra
                ldb     5,u
                lbsr    kb8
de_n            ldd     <r4
                addd    #8
                std     <r4
                inc     <r5L
                dec     <r5H
                bne     de_l
de_none

                leax    l_free,pcr      ; free in all (2026-11-03:
                lbsr    freepg          ;   as OS-9 Level 2 counts its pools
                lsra                    ;   together): the pool's K, plus 8K
                lsra                    ;   for each free extended-RAM block
                tfr     a,b             ;   or swap slot (VMInfo: r2 slots,
                clra                    ;   r3 free)
                pshs    d
                pshs    x
                jsr     VMInfo
                puls    x
                ldd     <r3             ; (free slots)
                lslb
                rola
                lslb
                rola
                lslb
                rola
                addd    ,s++
                lbsr    dec16
                lda     #'K
                sta     ,x+
                leay    s_inall,pcr
                lbsr    cat

                lbsr    drv_page        ; the drives: a page of their own

                leax    l_p2,pcr        ; page 2, the hardware attached (the
                stx     <r6             ;   user, 2026-11-03: a page of its
                lda     #P2N            ;   own; a Multi-Pak with each slot's
                sta     <r7L            ;   cartridge; the printer to come)
                clr     mpi,pcr
                lda     $FF7F           ; a Multi-Pak: its slot register
                bita    #$CC            ;   reads back (two 2-bit slots;
                bne     dh_one          ;   nothing there reads $FF, or
                inc     mpi,pcr         ;   the bus's last byte, $7F)
                clrb                    ; each slot (0.549: "Multi-Pak" in
                                        ;   the page's title, not a line)
dh_sl           pshs    b
                leay    s_slot,pcr      ; "  Slot n: "
                lbsr    hw_add
                ldb     ,s
                addb    #'1
                stb     -3,x
                ldb     ,s              ; (0.548) a cartridge the user placed
                incb                    ;   here (Settings > Multi-Pak): it,
                leay    s_ides,pcr      ;   else what answers
                cmpb    mpiCfg+1
                beq     dh_s2
                leay    s_mooh,pcr
                cmpb    mpiCfg
                beq     dh_s2
                decb
                lbsr    slot_desc
                bra     dh_s3
dh_s2           lbsr    cat
dh_s3           puls    b
                incb
                cmpb    #4
                blo     dh_sl
                bra     dh_m
dh_one          leay    s_cart,pcr      ; no Multi-Pak: the one cartridge
                lbsr    hw_add
                clrb
                lbsr    slot_desc
dh_m            tst     mpiCfg+1        ; an IDE interface (0.546), when not
                bne     dh_m2           ;   placed in its slot
                lbsr    ide_in
                bcs     dh_m2
                leay    s_ide,pcr
                lbsr    hw_add
dh_m2           lda     mmuKind         ; the MOOH: with a Multi-Pak in its
                cmpa    #1
                bne     dh_x            ;   list, "Slot ?" (it answers
                tst     mpi,pcr         ;   whichever slot is chosen, so
                beq     dh_mn           ;   which is its own cannot be told;
                tst     mpiCfg          ;   0.548: unless the user placed it)
                bne     dh_x
                leay    s_slotq,pcr
                lbsr    hw_add
                leay    s_mooh,pcr
                lbsr    cat
                bra     dh_x
dh_mn           leay    s_mooh,pcr
                lbsr    hw_add
dh_x
                lda     #P2N            ; (0.549) the box as tall as the most
                suba    <r7L            ;   lines a page has (
                cmpa    numDrives       ;   2026-11-09: not one size)
                bhs     dz_1
                lda     numDrives
dz_1            cmpa    #5              ; (pages 1 and 2: 5)
                bhs     dz_2
                lda     #5
dz_2            ldb     #12             ; (0.554: 20 + 12 a line, no OK row;
                mul                     ;   0.626: 12 more, the tabs' row;
                addb    #36             ;   0.629: 4 more below the last line,
                cmpb    #BHMAX          ;   no more than the 3K takes)
                bls     dz_3
                ldb     #BHMAX
dz_3
                stb     bh,pcr
                addb    #BY
                stb     dlg_info+2,pcr  ; its bottom

                leax    dlg_info,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     RstrAppl

; Y = a line of page 2: into the next (r6 it, r7L how many are left), X
; left at its zero
hw_add          tst     <r7L
                beq     hwa_x
                dec     <r7L
                ldx     <r6
                lbsr    cat
                pshs    x
                ldx     <r6
                leax    P2W,x
                stx     <r6
                puls    x
hwa_x           rts

; B = a slot (0-3; without a Multi-Pak, the cartridge): what is in it onto
; X (its ROM, and the floppy controller if it answers there)
slot_desc       pshs    b
                pshs    x
                lbsr    rom_id          ; (into ri_txt)
                puls    x
                leay    ri_txt,pcr
                lbsr    cat
                ldb     ,s
                lbsr    fdc_in
                bcs     sd_x
                leay    s_wd,pcr
                lbsr    cat
sd_x            puls    b,pc

; the slot chosen for $FF40-$FF5F (P2) or $C000-$DFFF (CTS): A = the
; Multi-Pak's register with B's slot in the bits A's mask (in mpi_m) does
; not keep; nothing without a Multi-Pak
mpi_sel         tst     mpi,pcr
                beq     ms_x
                lda     $FF7F
                sta     ri_sv,pcr
                anda    mpi_m,pcr       ; the half kept
                tst     mpi_m,pcr       ; ($F0 kept: P2, the low bits)
                bmi     ms_p
                lslb                    ; ($0F kept: CTS, the high bits)
                lslb
                lslb
                lslb
ms_p            pshs    b
                ora     ,s+
                sta     $FF7F
ms_x            rts
mpi_back        tst     mpi,pcr
                beq     mb_x
                lda     ri_sv,pcr
                sta     $FF7F
mb_x            rts

; B = a slot: carry clear if a floppy controller answers there (the
; WD1793's track register written and read back, then put back; with
; interrupts off)
fdc_in          pshs    a,b,cc
                orcc    #$50
                lda     #$F0            ; P2: the low bits
                sta     mpi_m,pcr
                lbsr    mpi_sel
                lda     $FF49
                pshs    a
                lda     #$5A
                sta     $FF49
                ldb     $FF49
                puls    a
                cmpb    #$5A
                bne     fi_no
                sta     $FF49
                lbsr    mpi_back
                puls    a,b,cc
                andcc   #$FE
                rts
fi_no           lbsr    mpi_back
                puls    a,b,cc
                orcc    #1
                rts

; the drives' page (0.546; 2026-11-09: the drives on a page of
; their own): a line a drive, its letter, what it is, the system drive
drv_page        leax    l_pd,pcr
                stx     <r6
                lda     #PDN
                sta     <r7L
                clr     dv_i,pcr        ; (0.549: "Drives" the page's title)
dvp_l           lda     dv_i,pcr
                cmpa    numDrives
                lbhs    dvp_x
                leay    s_ind,pcr       ; (0.740: "FD0: ", the device's
                lbsr    hw_add          ;   name)
                lda     dv_i,pcr
                lbsr    sn_put
                lda     #32
                sta     ,x+
                clr     ,x
                ldy     #driveType
                ldb     dv_i,pcr
                lda     b,y
                sta     dv_t,pcr
                anda    #DRV_KIND
                beq     dvp_f
                leay    s_kdw,pcr       ; another driver's: its kind
                cmpa    #DRK_DW
                beq     dvp_c
                leay    s_kbk,pcr
                cmpa    #DRK_BK
                beq     dvp_c
                leay    s_kide,pcr
                cmpa    #DRK_IDE
                beq     dvp_c
                leay    s_khd,pcr       ; (0.560) the hard drive image served
                cmpa    #DRK_HD         ;   by DriveWire (FujiNet)
                beq     dvp_c
                leay    s_ksdc,pcr      ; (0.616) an image on the CoCo SDC
                cmpa    #DRK_SDC
                beq     dvp_c
                leay    s_kmsd,pcr      ; (0.666) the MOOH's SD card
                cmpa    #DRK_MSD
                beq     dvp_c
                leay    s_kvhd,pcr      ; (0.739) an emulator's virtual disk
                cmpa    #DRK_VHD
                beq     dvp_c
                leay    s_kpsg,pcr      ; (0.746) RAM0
                cmpa    #DRK_PSG
                beq     dvp_c
                leay    s_kunk,pcr
dvp_c           lbsr    cat
                lbra    dvp_s
dvp_f           ldy     #DRV_AREA+DV_NAME ; the boot driver's: a floppy, or
                lda     ,y              ;   (a DriveWire boot) its name
                cmpa    #'F
                beq     dvp_fl
                lbsr    cat
                bra     dvp_s
dvp_fl          leay    s_525,pcr       ; 5.25" or 3.5", tracks, sides
                lda     dv_t,pcr
                bita    #DRV_35IN
                beq     dvp_1
                leay    s_35,pcr
dvp_1           lbsr    cat
                lda     dv_t,pcr
                anda    #DRV_TRACKS
                leay    s_t35,pcr
                cmpa    #DRV_T35
                beq     dvp_2
                leay    s_t40,pcr
                cmpa    #DRV_T40
                beq     dvp_2
                leay    s_t80,pcr
dvp_2           lbsr    cat
                leay    s_ss,pcr
                lda     dv_t,pcr
                bita    #DRV_DS
                beq     dvp_3
                leay    s_ds,pcr
dvp_3           lbsr    cat
dvp_s           lda     dv_i,pcr        ; the system drive
                cmpa    sysDrv
                bne     dvp_n
                leay    s_sysd,pcr
                lbsr    cat
dvp_n           inc     dv_i,pcr
                lbra    dvp_l
dvp_x           rts

; carry clear if an IDE interface answers at $FF50 (its LBA registers
; written and read back, with the floppy's slot not chosen for $FF40-$FF5F
; - the floppy controller answers there too: the values written select no
; motor and no halt, as drivers/ide.asm does)
ide_in          pshs    cc
                orcc    #$50
                ldb     #3              ; a slot without the floppy controller
ii_s            lbsr    fdc_in
                bcs     ii_go
                decb
                bpl     ii_s
                puls    cc
                orcc    #1
                rts
ii_go           lda     #$F0
                sta     mpi_m,pcr
                lbsr    mpi_sel
                lda     #$12
                sta     $FF53
                lda     #$21
                sta     $FF54
                ldb     #1              ; (B: 1 not found)
                lda     $FF53
                cmpa    #$12
                bne     ii_x
                lda     $FF54
                cmpa    #$21
                bne     ii_x
                clrb
ii_x            lbsr    mpi_back
                puls    cc
                lsrb                    ; carry: B's bit 0
                rts

; B = a slot: its ROM named into ri_txt. The ROM is seen with the SAM in
; map type 0 (the ROMs in, the Kernal's $8000-$FEFF out): interrupts off,
; this code and its data in the free pool, no Kernal call until map type 1
; again. A ROM naming a DOS ("HDB-DOS 1.1D", "SDC-DOS 1.75": three letters,
; "-DOS") is called that, else Disk BASIC's "BASIC 1.x", else "DK" at its
; start: a disk ROM; sixteen equal bytes: empty.
rom_id          pshs    b,cc
                orcc    #$50
                lda     #$0F            ; CTS: the high bits
                sta     mpi_m,pcr
                lbsr    mpi_sel
                clr     ri_ver,pcr
                clr     ri_name,pcr
                sta     SAM_TYC         ; the ROMs in
                ldx     #$C000
                ldd     ,x
                std     ri_dk,pcr
                lda     ,x+             ; sixteen equal bytes: nothing there
                ldb     #15
ri_e            cmpa    ,x+
                bne     ri_s
                decb
                bne     ri_e
                lda     #1
                sta     ri_ver,pcr      ; (1: empty)
                bra     ri_end
ri_s            ldx     #$C000
ri_l            lda     ,x+
                cmpa    #'B
                bne     ri_m
                leay    s_asic,pcr      ; "BASIC 1.x"
                lbsr    ri_cmp
                bne     ri_n
                lda     7,x
                sta     ri_ver,pcr
                bra     ri_n
ri_m            cmpa    #'-
                bne     ri_n
                leay    s_dosp,pcr      ; "xxx-DOS ..."
                lbsr    ri_cmp
                bne     ri_n
                tst     ri_name,pcr
                bne     ri_n
                pshs    x
                leax    -4,x
                leay    ri_name,pcr
                ldb     #16
ri_c            lda     ,x+
                cmpa    #$20
                blo     ri_ce
                cmpa    #$7E
                bhi     ri_ce
                sta     ,y+
                decb
                bne     ri_c
ri_ce           clr     ,y
                puls    x
ri_n            cmpx    #$E000
                blo     ri_l
ri_end          sta     SAM_TYS         ; the Kernal back
                lbsr    mpi_back
                puls    b,cc            ; (interrupts as they were)
                leax    ri_txt,pcr      ; the name
                leay    ri_name,pcr
                tst     ,y
                bne     ri_t
                lda     ri_ver,pcr
                cmpa    #1
                bne     ri_b
                leay    s_empty,pcr
                bra     ri_t
ri_b            tsta
                beq     ri_k
                leay    s_dbas,pcr      ; "Disk BASIC 1."
                lbsr    cat
                lda     ri_ver,pcr
                sta     ,x+
                clr     ,x
                rts
ri_k            ldd     ri_dk,pcr
                leay    s_rom,pcr
                cmpd    #$444B          ; "DK"
                bne     ri_t
                leay    s_dkrom,pcr
ri_t            lbra    cat
; Y = a pattern, X = where: Z set if it is there (X kept)
ri_cmp          pshs    x
ric_l           lda     ,y+
                beq     ric_x
                cmpa    ,x+
                beq     ric_l
ric_x           puls    x,pc

mpi             fcb     0
mpi_m           fcb     0
ri_sv           fcb     0
ri_ver          fcb     0
ri_dk           fdb     0
ri_name         zmb     17
ri_txt          zmb     24
s_asic          fcn     "ASIC 1."
s_dosp          fcn     "DOS"
s_dbas          fcn     "Disk BASIC 1."
s_dkrom         fcn     "Disk ROM"
s_rom           fcn     "ROM"
s_empty         fcn     "empty"
s_wd            fcn     ", floppy"
s_ide           fcn     "IDE hard drive interface ($FF50)"
s_ides          fcn     "IDE hard drive interface"
s_drvh          fcn     "Drives:"
s_ind           fcb     0               ; (0.740: the line starts with sn_put)
s_kdw           fcn     "DriveWire"
s_kbk           fcn     "DriveWire (Becker)"
s_kide          fcn     "hard drive (IDE)"
s_khd           fcn     "hard drive (DriveWire)"
s_ksdc          fcn     "CoCo SDC image"
s_kmsd          fcn     "MOOH SD card"
s_kvhd          fcn     "virtual hard disk"
s_kpsg          fcn     "CoCoPSG RAM disk"
s_kunk          fcn     "?"
s_525           fcn     /5.25" floppy, /
s_35            fcn     /3.5" floppy, /
s_t35           fcn     "35 tracks"
s_t40           fcn     "40 tracks"
s_t80           fcn     "80 tracks"
s_ss            fcn     ""
s_ds            fcn     ", 2 sides"
s_sysd          fcn     " (system)"
dv_i            fcb     0
dv_t            fcb     0

;----------------------------------------------------------------------
; The pages (2026-11-03: paged as the deskTop's window, "< 1/2 >"):
; 1 the system, 2 the hardware. The box's text is drawn here, not by the
; dialog's own strings, so a page can be changed in place.
;----------------------------------------------------------------------
BX              equ     16              ; the box (0.629, 2026-11-14 :
BW              equ     224
BHMAX           equ     102             ;   224 wide, centred (was 192), so the drives'
                                        ;   lines do not wrap; (102+2) rows x 29 byte
                                        ;   columns = 3016, within SV_FIT's 3030)
VX              equ     79              ; the values' column (labels end
                                        ;   before it, right-aligned)
BY              equ     32              ; (0.549: lower, the box shorter)
NPAGES          equ     4               ; (0.546: the system, memory, the
P2N             equ     6               ;   drives, the hardware;
P2W             equ     48              ;   2026-11-09: text was cut off)
PDN             equ     6               ; the drives' page: lines

pg_draw         leax    s_title,pcr     ; the title bar (0.530: as a window's;
                                        ;   0.626: the pages are tabs)
pgd_t           lda     #BY             ; (0.554) the title bar and close box,
                adda    bh,pcr          ;   as a window's: no OK (
                ldb     #BY             ;   2026-11-09)
                std     ui_rec+UR_B,pcr
                ldd     #BX
                std     ui_rec+UR_L,pcr
                ldd     #BX+BW-1
                std     ui_rec+UR_R,pcr
                UI      UI_TITLE
                clra                    ; the page's area white
                jsr     SetPattern
                lda     #BY+24
                sta     <r2L
                lda     #BY-3           ; (0.554: to the bottom; a longer
                adda    bh,pcr          ;   page's last line was left below
                sta     <r2H            ;   it: 2026-11-09)
                ldd     #BX+2
                std     <r3
                ldd     #BX+BW-3        ; (0.626: no scroll bar)
                std     <r4
                jsr     Rectangle
                leau    p1_tab,pcr      ; page 1: labels and values
                lda     page,pcr
                beq     pd_1
                leau    pm_tab,pcr      ; page 2: the memory's
                deca
                beq     pd_1
                leau    l_pd,pcr        ; page 3: the drives' lines
                ldb     #PDN
                deca
                beq     pd_2
                leau    l_p2,pcr        ; page 4: the hardware's
                ldb     #P2N
                bra     pd_2
pd_1            lda     #BY+36
                sta     row,pcr
pd_l            ldb     ,u+             ; (any non-zero: an entry)
                lbeq    pd_e
                ldd     2,u             ; (0.574) nothing to say: no line
                leax    mod_start,pcr
                tst     d,x
                bne     pd_d
                leau    4,u
                bra     pd_l
pd_d
                ldd     ,u              ; the label, its colon at BX+VX-4
                leax    mod_start,pcr
                leax    d,x
                ldd     #BX+VX-3
pd_w            pshs    d
                lda     ,x+
                beq     pd_wx
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                pshs    d
                ldd     2,s
                subd    ,s++
                leas    2,s
                bra     pd_w
pd_wx           puls    d
                std     <r11
                ldd     ,u++
                lbsr    pd_put
                ldd     #BX+VX
                std     <r11
                ldd     ,u++
                lbsr    pd_put
                lda     <r1H            ; (a value may have taken two lines;
                adda    #11             ;   11 lines a page: 11 apart, within
                sta     row,pcr         ;   the area a page turn clears)
                bra     pd_l
pd_2            lda     #BY+36          ; a page of lines: U them, B how many
                sta     row,pcr
pd_2l           pshs    b
                tst     ,u              ; (the lines in use)
                beq     pd_2n
                ldd     #BX+12
                std     <r11
                pshs    u               ; (a line too long goes on below,
                ldx     #BX+12+16       ;   indented under its text: past
pd_sp           lda     ,u+             ;   its leading spaces, + 16)
                cmpa    #' '
                bne     pd_se
                pshs    x
                jsr     GetCharWidth
                puls    x
                leax    a,x
                bra     pd_sp
pd_se           stx     <r12
                puls    u
                stu     <r0
                lda     row,pcr
                sta     <r1H
                jsr     PutWrap
                lda     <r1H
                adda    #12
                sta     row,pcr
pd_2n           leau    P2W,u
                puls    b
                decb
                bne     pd_2l
pd_e            lda     #BY+10          ; (0.551) the pages: the scroll bar
                sta     ui_rec+UR_PGT,pcr ;   down the right, from the title
                lda     #BY             ;   bar to the box's bottom (was
                adda    bh,pcr          ;   "< 1/4 >" at the bottom left)
                sta     ui_rec+UR_PGB,pcr
                ldd     #BX+BW-1
                std     ui_rec+UR_PGR,pcr
                clra                    ; (0.626) no scroll bar: tabs
                clrb
                UI      UI_PAGER
                lda     page,pcr
                ldb     #NPAGES
                leax    s_tabs,pcr
                lbra    p_tabs
s_tabs          fcn     "System"
                fcn     "Memory"
                fcn     "Drives"
                fcn     "Devices"
; D = a string (an offset in this module): drawn at r11, row
pd_put          leay    mod_start,pcr
                leay    d,y
                sty     <r0
                lda     row,pcr
                sta     <r1H
                ldd     <r11            ; (wrapped at the box's edge, the
                addd    #8              ;   next line indented)
                std     <r12
                ldd     #BX+BW-4        ; (0.626: the box's right, no bar)
                std     <rightMargin
                jmp     PutWrap

; a press on the scroll bar, or its thumb let go: the page it asks for
pg_click        tst     <mouseData
                bpl     pc_c
                tst     ui_rec+UR_PGD,pcr
                bpl     pc_x
                bra     pc_p
pc_c            UI      UI_INCLOSE      ; the close box: closed
                bcc     pc_p
                lda     #CANCEL
                sta     sysDBData
                jmp     RstrFrmDialogue
pc_p            ldb     #NPAGES         ; (0.626) a tab
                leax    s_tabs,pcr
                lbsr    p_tabhit
                tsta
                bmi     pc_x
                cmpa    page,pcr
                beq     pc_x
                sta     page,pcr
                lbra    pg_draw
pc_x            rts
                include "uitabs.inc"
                include "sname.inc"

page            fcb     0
row             fcb     0
; page 1: the label's x (from the box), the label, the value
p1_tab          fcb     21
                fdb     s_lsystem,s_sys
                fcb     24
                fdb     s_lkernal,s_kern
                fcb     12
                fdb     s_lcomputer,l_comp
                fcb     35
                fdb     s_lcpu,l_cpu
                fcb     22
                fdb     s_lscreen,s_scr
                fcb     0
; page 2: the memory
pm_tab          fcb     33
                fdb     s_lram,l_ram
                fcb     1
                fdb     s_lwork,l_work
                fcb     8
                fdb     s_lxram,l_xram
                fcb     29
                fdb     s_lswap,l_ext
                fcb     1
                fdb     s_lfree,l_free
                fcb     0

; how fast: 20000 rounds of 8 cycles (160000 cycles) timed in frames:
; about 11 at 0.89 MHz (the interrupt's share included), 6 at 1.79 MHz
speed           ldd     <k_ticks        ; from the start of a frame
sp_w            cmpd    <k_ticks
                beq     sp_w
                ldd     <k_ticks
                pshs    d
                ldy     #20000
sp_l            leay    -1,y
                bne     sp_l
                ldd     <k_ticks
                subd    ,s++
                leay    s_089,pcr
                cmpd    #8
                bhs     sp_x
                leay    s_179,pcr
sp_x            rts

; A = free pages in the free pool (bit clear in ALLOC_MAP)
freepg          pshs    x
                clra
                ldb     #POOL_PG0-8     ; (0.674: from $2000, the save-under
                pshs    a,b             ;   area's pages, given to the pool by
                                        ;   Swap Windows; else marked in use)
                                        ; ,s count  1,s page
fp_l            ldb     1,s
                lsrb
                lsrb
                lsrb
                ldx     #ALLOC_MAP
                abx
                ldb     1,s
                andb    #7
                lda     #$80
fp_s            tstb
                beq     fp_t
                lsra
                decb
                bra     fp_s
fp_t            anda    ,x
                bne     fp_n
                inc     ,s
fp_n            inc     1,s
                lda     1,s
                cmpa    #POOL_PG0+POOL_PGN
                blo     fp_l
                puls    a,b,x,pc

; D = 8K slots: "nK" onto X (up to 65535 K), X left at the zero
kb8             lslb
                rola
                lslb
                rola
                lslb
                rola
                lbsr    dec16
                lda     #'K
                sta     ,x+
                clr     ,x
                rts

; D = 0..65535 in decimal onto X, X left at its zero
dec16           pshs    d
                clr     ,-s             ; a digit printed yet
                leau    p10,pcr
d16_p           ldd     1,s
                clr     ,-s             ; the digit
d16_l           cmpd    ,u
                blo     d16_e
                subd    ,u
                inc     ,s
                bra     d16_l
d16_e           std     2,s
                puls    a
                tsta
                bne     d16_w
                tst     ,s
                beq     d16_s
d16_w           adda    #'0
                sta     ,x+
                sta     ,s
d16_s           leau    2,u
                ldd     ,u
                cmpd    #1
                bne     d16_p
                ldd     1,s             ; the units
                addb    #'0
                stb     ,x+
                clr     ,x
                leas    3,s
                rts
p10             fdb     10000,1000,100,10,1

; Y = a string: onto X, X left at its zero
cat             lda     ,y+
                sta     ,x+
                bne     cat
                leax    -1,x
                rts

; A = 0..255 in decimal onto X (zero after it), X left at the zero
dec             clr     ,-s             ; digits printed yet
                ldb     #100
                bsr     dg
                ldb     #10
                bsr     dg
                adda    #'0
                sta     ,x+
                clr     ,x
                leas    1,s
                rts
dg              pshs    b               ; one digit: A / B, A = the rest
                clrb
dg_l            cmpa    ,s
                blo     dg_e
                suba    ,s
                incb
                bra     dg_l
dg_e            leas    1,s
                tstb
                bne     dg_p
                tst     2,s             ; leading zero: skip
                beq     dg_x
dg_p            addb    #'0
                stb     ,x+
                stb     2,s
dg_x            rts

dlg_info        fcb     1               ; shadow; position follows
                fcb     BY,BY+176
                fdb     BX,BX+BW-1
                fcb     DB_USR_ROUTINE
                fdb     pg_draw
                fcb     DBOPVEC
                fdb     pg_click
                fcb     0
bh              fcb     176             ; the box's height (set)

s_title         fcn     "System Info"
s_tmem          fcn     "System Info: Memory"
s_tdrv          fcn     "System Info: Drives"
s_thw           fcn     "System Info: Hardware"
s_thwm          fcn     "Hardware: Multi-Pak Interface"
s_sys           fcc     "TIGER "        ; (0.671: no "Level I")
                VER_TIGER
                fcb     0
s_kern          VER_KERNAL
                fcb     0
s_lsystem       fcn     "System:"
s_coco2         fcn     "Color Computer 1/2"
s_coco3         fcn     "Color Computer 3"
s_dragon        fcn     "Dragon 64"
s_6809          fcn     "MC6809 at "
s_6309          fcn     "HD6309 at "
s_089           fcn     "0.89 MHz"
s_179           fcn     "1.79 MHz"
s_ram           fcn     "64K"
s_free          fcn     "K free of "
s_k             fcn     "K"
s_sep           fcn     ", "
s_int           fcn     " internal, "
s_scr           fcn     "256 x 192, PMODE 4"
s_lkernal       fcn     "Kernal:"
s_lcomputer     fcn     "Computer:"
s_lcpu          fcn     "CPU:"
s_lram          fcn     "RAM:"
s_lswap         fcn     "Swap:"
s_ldrives       fcn     "Drives:"
s_lscreen       fcn     "Screen:"
s_lxram         fcn     "Extended RAM:"
s_lfree         fcn     "Free:"
s_lwork         fcn     "Workspace:"
s_inall         fcn     " in all"
s_lhw           fcn     "Hardware:"
s_none          fcn     "none"
s_xfree         fcn     " free"
s_fdc           fcn     "Floppy controller"
s_mpi           fcn     "Multi-Pak Interface:"
s_slot          fcn     "Slot  : "
s_cart          fcn     "Cartridge: "
s_slotq         fcn     "Slot ?: "
s_mooh          fcn     "MOOH memory cartridge, 512K"


l_comp          zmb     32
l_cpu           zmb     32
l_ram           zmb     32
l_pd            zmb     PDN*P2W
l_ext           zmb     48
l_xram          zmb     32
l_free          zmb     40
l_work          zmb     24
l_p2            zmb     P2N*P2W

ui_rec          zmb     UR_SIZE         ; the UI Library's record (include/uilib.inc)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
