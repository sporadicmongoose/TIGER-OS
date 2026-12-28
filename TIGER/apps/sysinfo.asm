; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sysinfo.asm - System Info (2026-11-02; 2026-12-26: a page of Settings'
; window, the Look Book's, art/settings_v4.py): a desk accessory of its own,
; run by Settings' list or from the geos menu. Three tabs:
;   General   the computer, TIGER's version, the CPU and its speed on a black
;             card; the memory and the system drive used, as bars
;   Memory    what programs can still use: main RAM, extended RAM, each swap
;             file (a line only for what is there; RAM and disk are never
;             added together); then what holds the main RAM
;   Devices   the screen, joystick, sound and printer; each drive; each
;             cartridge. A list, scrolled when it is long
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
                include "sisyms.inc"    ; the Kernal's tables of what is loaded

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

                fcc     "TW"            ; (Settings' window: setframe.inc)
                fcb     191,13
                fdb     0,255

LNW             equ     36              ; the Devices list: a line, how many,
LNN             equ     22              ;   how many show
LNS             equ     10
MD_H            equ     0               ; (kernal/modstub.asm's descriptor)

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

                leax    lines,pcr       ; the devices, a line each
                stx     <r6
                lda     #LNN
                sta     <r7L
                lbsr    own_dev
                clr     dv_i,pcr
                lbsr    dvp_l           ; the drives
                ; the cartridges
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
dh_x            lda     #LNN
                suba    <r7L
                sta     ln_n,pcr
                clr     daReply
                lbsr    sf_who
                pshs    a
                lbsr    sf_draw
                puls    a
                leax    sf_ttl2,pcr
                lbsr    sf_head
                clrb
                lbsr    sf_foot
                lbsr    memory          ; the figures (now, with the UI Library in)
                lbsr    pg_draw
                leax    pg_click,pcr
                stx     otherPressVec
                leax    pg_key,pcr
                stx     keyVector
                rts

; Y = a line of page 2: into the next (r6 it, r7L how many are left), X
; left at its zero
hw_add          tst     <r7L
                beq     hwa_x
                dec     <r7L
                ldx     <r6
                lbsr    cat
                pshs    x
                ldx     <r6
                leax    LNW,x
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

; the drives, a line each (a floppy two), from its first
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
                lbsr    dvp_sy
                leay    s_ind2,pcr      ; (its tracks and sides under it)
                lbsr    hw_add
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
                lbra    dvp_n
dvp_s           lbsr    dvp_sy
dvp_n           inc     dv_i,pcr
                lbra    dvp_l
dvp_x           rts

dvp_sy          lda     dv_i,pcr        ; the system drive: said so
                cmpa    sysDrv
                bne     dvp_x
                leay    s_sysd,pcr
                lbra    cat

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
s_ide           fcn     "IDE hard drive ($FF50)"
s_ides          fcn     "IDE hard drive"
s_drvh          fcn     "Drives:"
s_ind2          fcn     "        "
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
s_525           fcn     /5.25" floppy/
s_35            fcn     /3.5" floppy/
s_t35           fcn     "35 tracks"
s_t40           fcn     "40 tracks"
s_t80           fcn     "80 tracks"
s_ss            fcn     ""
s_ds            fcn     ", 2 sides"
s_sysd          fcn     " (system)"
dv_i            fcb     0
dv_t            fcb     0


;----------------------------------------------------------------------
; TIGER's own devices: the screen, the joystick, the sound, the printer
;----------------------------------------------------------------------
own_dev         leay    s_dscr,pcr
                lbsr    hw_add
                leay    s_vdg,pcr
                lda     mmuKind
                cmpa    #2
                bne     od_1
                leay    s_gime,pcr
od_1            lbsr    cat
                leay    s_djoy,pcr
                lbsr    hw_add
                lda     inpCfg+13       ; (Settings > Joystick's list)
                leay    s_joys,pcr
                ldb     #9
                bsr     od_nth
                leay    s_dsnd,pcr
                lbsr    hw_add
                lda     sndCfg          ; (Settings > Sound's)
                leay    s_snds,pcr
                ldb     #6
                bsr     od_nth
                lda     devTab          ; the printer: its descriptor's model
                beq     od_x
                clrb
                tfr     d,u
                leau    DTH_SIZE,u
                lda     #DEV_MAX
od_p            ldb     DE_KIND,u
                cmpb    #DK_CHAR
                bne     od_n
                ldb     DE_DRV,u
                cmpb    #DCK_SPRN
                beq     od_f
od_n            leau    DEV_SIZE,u
                deca
                bne     od_p
od_x            rts
od_f            lda     DE_PMODEL,u
                pshs    a
                leay    s_dprn,pcr
                lbsr    hw_add
                puls    a
                leay    s_prns,pcr
                ldb     #4
; od_nth: the Ath of the B strings at Y onto X (past them: the first)
od_nth          pshs    b
                cmpa    ,s+
                blo     od_a
                clra
od_a            tsta
                beq     od_c
od_s            tst     ,y+
                bne     od_s
                deca
                bra     od_a
od_c            lbra    cat

;----------------------------------------------------------------------
; the memory's figures, in K (words)
;----------------------------------------------------------------------
memory          lbsr    freepg          ; main RAM: free pages, all of them
                tfr     a,b
                clra
                std     m_free,pcr
                jsr     VMInfo
                ldd     <r1
                std     m_all,pcr
                clr     m_x,pcr         ; extended RAM: its 8K blocks not
                ldb     moohN           ;   holding a page (their bits in
                beq     mm_sw           ;   VM_SB: slots 0 to moohN-1)
                stb     m_x,pcr
                ldx     #VM_SB
                clra
                clrb
mm_l            pshs    a
                lsra
                lsra
                lsra
                lda     a,x
                pshs    a
                lda     1,s
                anda    #7
mm_s            beq     mm_t
                lsl     ,s
                deca
                bra     mm_s
mm_t            puls    a
                tsta
                bpl     mm_f
                incb
mm_f            puls    a
                inca
                cmpa    moohN
                blo     mm_l
                negb
                addb    moohN
                stb     m_xf,pcr
mm_sw           ldx     #sw_tab         ; the swap files: all of them, free
                clra
                clrb
                pshs    d
                lda     #4
mm_w            pshs    a
                tst     SW_DRV,x
                bmi     mm_wn
                ldb     5,x             ; (SW_SLOTS)
                clra
                addd    1,s
                std     1,s
mm_wn           leax    SW_ENT,x
                puls    a
                deca
                bne     mm_w
                puls    d
                std     m_s,pcr
                jsr     VMInfo          ; (r3: free slots, the extended RAM's
                ldb     m_xf,pcr        ;   too)
                tst     m_x,pcr
                bne     mm_w2
                clrb
mm_w2           clra
                pshs    d
                ldd     <r3
                subd    ,s++
                bcc     mm_w3
                clra
                clrb
mm_w3           std     m_sf,pcr
                leau    descs,pcr       ; the libraries loaded: their pages
                clra
                clrb
                std     m_lib,pcr
mm_d            ldx     ,u++
                beq     mm_v
                lda     MD_H,x
                cmpa    #32             ; (none, or in extended RAM)
                bhs     mm_d
                lsla
                lsla
                ldx     #HANDLE_TAB+1   ; (MM_H_COUNT)
                ldb     a,x
                clra
                addd    m_lib,pcr
                std     m_lib,pcr
                bra     mm_d
mm_v            clr     m_v,pcr         ; the system drive: only when it is
                clr     m_v+1,pcr       ;   the one in use now (no disk is
                lda     curDrive        ;   changed for this)
                cmpa    sysDrv
                bne     mm_x
                jsr     CalcBlksFree
                bcs     mm_x
                ldd     <r4
                std     m_vf,pcr
                ldd     <r3
                std     m_v,pcr
mm_x            rts
descs           fdb     ui_desc,io_desc,fn_desc,ft_desc,tk_desc,vm_desc,sn_desc,td_desc,0

;----------------------------------------------------------------------
; the pages
;----------------------------------------------------------------------
PY              equ     60              ; a page's first row, under the tabs
VX              equ     126             ; General's bars: left,
pg_draw         clra                    ; the page blank under its name
                jsr     SetPattern
                lda     #SF_TT
                sta     <r2L
                lda     #SF_FY-1
                sta     <r2H
                ldd     #SF_LX+1
                std     <r3
                ldd     #SF_R-1
                std     <r4
                jsr     Rectangle
                lda     page,pcr
                ldb     #3
                leax    s_tabs,pcr
                lbsr    sf_tabs
                lda     page,pcr
                beq     pg_gen
                deca
                lbeq    pg_mem
                lbra    pg_dev

pg_gen          lda     #SET_BOLD       ; General: the card, black
                sta     <currentMode
                leax    l_comp,pcr
                lda     #PY+13
                ldy     #SF_PX+6
                lbsr    text
                clr     <currentMode
                leax    s_sys,pcr
                lda     #PY+24
                ldy     #SF_PX+6
                lbsr    text
                leax    l_cpu,pcr
                lda     #PY+34
                ldy     #SF_PX+6
                lbsr    text
                lda     #PY+2
                sta     sf_r+1,pcr
                lda     #PY+38
                sta     sf_r,pcr
                ldd     #SF_PX
                std     sf_r+2,pcr
                ldd     #SF_PR
                std     sf_r+4,pcr
                ldx     #InvertRectangle
                lbsr    sf_shape
                lda     #PY+46          ; the memory in use: of 64K, what
                sta     row,pcr         ;   programs could still take left out
                ldd     m_free,pcr
                lbsr    kq
                pshs    d
                ldd     #64
                subd    ,s++
                std     b_u,pcr
                ldd     #64
                std     b_t,pcr
                leax    s_lmem,pcr
                bsr     usage
                ldd     m_v,pcr         ; the system drive
                beq     pg_gx
                subd    m_vf,pcr
                lbsr    kq
                std     b_u,pcr
                ldd     m_v,pcr
                lbsr    kq
                std     b_t,pcr
                leax    buf,pcr
                lda     sysDrv
                lbsr    sn_put
                leax    buf,pcr
                bra     usage
pg_gx           rts
; usage: X = a name: it, a bar b_u of b_t (K), and the figures under it; row
; goes on
usage           ldy     #SF_PX
                lda     row,pcr
                adda    #8
                lbsr    text
                ldd     #VX
                std     b_l,pcr
                ldd     #SF_PR
                std     b_r,pcr
                lbsr    bar
                bsr     fig
                lda     row,pcr
                adda    #18
                lbsr    text_r
                lda     row,pcr
                adda    #24
                sta     row,pcr
                rts
; fig: "b_u of b_t" in K into buf, X = buf
fig             leax    buf,pcr
                ldd     b_u,pcr
                bsr     fig_k
                leay    s_of,pcr
                lbsr    cat
                ldd     b_t,pcr
                bsr     fig_k
                leax    buf,pcr
                rts
fig_k           lbsr    dec16           ; D onto X, "K"
                lda     #'K
                sta     ,x+
                clr     ,x
                rts
; kq: D = 256-byte pages or sectors -> K
kq              lsra
                rorb
                lsra
                rorb
                rts

pg_mem          lda     #PY+12          ; Memory
                leax    s_mfree,pcr
                lbsr    bold
                lda     #PY+17
                sta     row,pcr
                ldd     #VX+6           ; (its bars: shorter, a figure beside)
                std     b_l,pcr
                ldd     #VX+48
                std     b_r,pcr
                ldd     m_free,pcr      ; main RAM
                bsr     kq
                std     b_u,pcr
                ldd     m_all,pcr
                bsr     kq
                std     b_t,pcr
                leax    s_main,pcr
                lbsr    mline
                ldb     m_x,pcr         ; extended RAM
                beq     pm_1
                lbsr    x8
                std     b_t,pcr
                ldb     m_xf,pcr
                lbsr    x8
                std     b_u,pcr
                leax    s_xram,pcr
                lbsr    mline
pm_1            ldd     m_s,pcr         ; swap
                beq     pm_2
                lbsr    x8w
                std     b_t,pcr
                ldd     m_sf,pcr
                lbsr    x8w
                std     b_u,pcr
                leax    s_swap,pcr
                lbsr    mline
pm_2            lda     row,pcr         ; and what holds the main RAM
                adda    #13
                leax    s_mused,pcr
                lbsr    bold
                lda     row,pcr
                adda    #24
                sta     row,pcr
                ldd     m_all,pcr       ; (all but the pool and the screen, so
                lbsr    kq              ;   the four lines make 64K)
                pshs    d
                ldd     #64-6
                subd    ,s++
                leax    s_kernl,pcr
                bsr     mfig
                ldd     #6
                leax    s_scrn,pcr
                bsr     mfig
                ldd     m_lib,pcr
                lbsr    kq
                leax    s_libs,pcr
                bsr     mfig
                ldd     m_lib,pcr       ; (the rest of the pool, in the K shown)
                lbsr    kq
                pshs    d
                ldd     m_free,pcr
                lbsr    kq
                addd    ,s++
                pshs    d
                ldd     m_all,pcr
                lbsr    kq
                subd    ,s++
                leax    s_prgs,pcr
; mfig: X = a name, D = K: a line, the figure at the right
mfig            pshs    d
                ldy     #SF_PX
                lda     row,pcr
                lbsr    text
                puls    d
                leax    buf,pcr
                lbsr    fig_k
                leax    buf,pcr
                lda     row,pcr
                bsr     text_r
                lda     row,pcr
                adda    #11
                sta     row,pcr
                rts
x8              clra
x8w             lslb
                rola
                lslb
                rola
                lslb
                rola
                rts
; mline: X = a name: b_u (free) of b_t, its bar the used part
mline           ldy     #SF_PX
                lda     row,pcr
                adda    #8
                bsr     text
                lbsr    fig
                lda     row,pcr
                adda    #8
                bsr     text_r
                ldd     b_t,pcr
                subd    b_u,pcr
                std     b_u,pcr
                bsr     bar
                lda     row,pcr
                adda    #12
                sta     row,pcr
                rts

bold            ldy     #SF_PX          ; X, A as text's, in bold
                ldb     #SET_BOLD
                stb     <currentMode
                bsr     text
                clr     <currentMode
                rts
; text: X = a string, Y = its x, A = its baseline; text_r: its end at SF_PR
text_r          pshs    a,x
                lbsr    sf_tw
                pshs    d
                ldd     #SF_PR
                subd    ,s++
                tfr     d,y
                puls    a,x
text            stx     <r0
                sty     <r11
                sta     <r1H
                jmp     PutString

; bar: at row, b_l to b_r, 9 rows: framed, b_u of b_t grey
bar             lda     row,pcr
                sta     <r2L
                adda    #8
                sta     <r2H
                ldd     b_l,pcr
                std     <r3
                ldd     b_r,pcr
                std     <r4
                clra
                jsr     SetPattern
                jsr     Rectangle
                ldd     b_t,pcr         ; the part used: b_u x the width / b_t,
                std     b_d,pcr         ;   both halved until b_t is a byte
                ldd     b_u,pcr
                std     b_n,pcr
ba_h            tst     b_d,pcr
                beq     ba_1
                lsr     b_d,pcr
                ror     b_d+1,pcr
                lsr     b_n,pcr
                ror     b_n+1,pcr
                bra     ba_h
ba_1            ldd     b_r,pcr
                subd    b_l,pcr
                decb
                lda     b_n+1,pcr
                mul
                ldx     #0
                tst     b_d+1,pcr
                beq     ba_f
ba_2            subd    b_d,pcr
                blo     ba_3
                leax    1,x
                bra     ba_2
ba_3            cmpx    #0
                beq     ba_f
                tfr     x,d
                addd    b_l,pcr
                std     <r4
                lda     #2
                jsr     SetPattern
                jsr     Rectangle
                ldd     b_r,pcr
                std     <r4
ba_f            lda     #$FF
                jsr     FrameRectangle
                lda     row,pcr         ; its corners off
                bsr     ba_c
                lda     row,pcr
                adda    #8
ba_c            sta     <r11L
                ldd     b_l,pcr
                bsr     ba_p
                ldd     b_r,pcr
ba_p            std     <r3
                std     <r4
                clra
                jmp     HorizontalLine

pg_dev          lda     #PY+10          ; Devices: LNS lines from the first
                sta     row,pcr         ;   showing
                lda     top,pcr
                ldb     #LNW
                mul
                leax    lines,pcr
                leax    d,x
                lda     #LNS
pv_l            pshs    a,x
                ldy     #SF_PX
                lda     row,pcr
                lbsr    text
                lda     row,pcr
                adda    #11
                sta     row,pcr
                puls    a,x
                leax    LNW,x
                deca
                bne     pv_l
                lda     #SF_TB+2        ; the scroll bar, if there are more
                sta     ui_rec+UR_PGT,pcr
                lda     #SF_FY
                sta     ui_rec+UR_PGB,pcr
                ldd     #SF_R
                std     ui_rec+UR_PGR,pcr
                lda     #LNS-1
                sta     ui_rec+UR_PGD,pcr
                bsr     ln_last
                beq     pv_x
                lda     top,pcr
                UI      UI_PAGER
pv_x            rts
ln_last         ldb     ln_n,pcr        ; B = the last first line (Z: all show)
                subb    #LNS
                bhi     ll_x
                clrb
ll_x            rts

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
pg_click        lda     page,pcr        ; the scroll bar (a release too: its
                cmpa    #2              ;   thumb)
                bne     pc_1
                bsr     ln_last
                beq     pc_1
                pshs    b
                UI      UI_PGHIT
                puls    b
                pshs    b
                cmpa    ,s+             ; (none, or no room for the library)
                bhi     pc_1
                cmpa    top,pcr
                beq     pc_x
                sta     top,pcr
                lbra    pg_draw
pc_1            tst     <mouseData
                bmi     pc_x
                UI      UI_INCLOSE
                bcs     pc_quit
                lbsr    sf_fhit
                cmpa    #2
                beq     pc_quit
                lbsr    sf_thit         ; a tab
                cmpa    #$FF
                beq     pc_2
pc_tab          cmpa    page,pcr
                beq     pc_x
                sta     page,pcr
                clr     top,pcr
                lbra    pg_draw
pc_2            lbsr    sf_hit          ; another category
                cmpa    #$FF
                beq     pc_x
pc_go           cmpa    sf_c,pcr
                beq     pc_x
                ldb     app_h           ; (only over the deskTop, which runs
                cmpb    #$FF            ;   it)
                beq     pc_g1
                cmpb    dt_h
                bne     pc_x
pc_g1           lbra    sf_goto
pc_x            rts
pc_quit         jmp     RstrAppl

pg_key          lda     keyData
                anda    #$7F
                cmpa    #CR
                beq     pc_quit
                cmpa    #KEY_STOP
                beq     pc_quit
                cmpa    #KEY_ESC
                beq     pc_quit
                ldb     page,pcr
                cmpa    #KEY_RIGHT
                bne     pk_1
                incb
                cmpb    #3
                bhs     pc_x
                tfr     b,a
                bra     pc_tab
pk_1            cmpa    #KEY_LEFT
                bne     pk_2
                tfr     b,a
                deca
                bpl     pc_tab
                rts
pk_2            ldb     #1
                cmpa    #KEY_DOWN
                beq     pk_3
                ldb     #-1
                cmpa    #KEY_UP
                bne     pc_x
pk_3            tfr     b,a
                lbsr    sf_step
                bne     pc_go
                rts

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


                include "sname.inc"
                include "setframe.inc"

sf_ttl2         fcn     "System Info"
s_tabs          fcn     "General"
                fcn     "Memory"
                fcn     "Devices"
s_sys           fcc     "TIGER "
                VER_TIGER
                fcc     "   Kernal "
                VER_KERNAL
                fcb     0
s_coco2         fcn     "Color Computer 1/2"
s_coco3         fcn     "Color Computer 3"
s_dragon        fcn     "Dragon 64"
s_6809          fcn     "MC6809 at "
s_6309          fcn     "HD6309 at "
s_089           fcn     "0.89 MHz"
s_179           fcn     "1.79 MHz"
s_lmem          fcn     "Memory"
s_of            fcn     " of "
s_mfree         fcn     "Free for programs"
s_main          fcn     "Main RAM"
s_xram          fcn     "Extended"
s_swap          fcn     "Swap"
s_mused         fcn     "Main RAM is used by"
s_kernl         fcn     "TIGER and drivers"
s_scrn          fcn     "The screen"
s_libs          fcn     "Libraries, as loaded"
s_prgs          fcn     "Programs and the rest"
s_dscr          fcn     "Screen: "
s_vdg           fcn     "VDG, 256 x 192"
s_gime          fcn     "GIME, 256 x 192"
s_djoy          fcn     "Joystick: "
s_joys          fcn     "right"
                fcn     "left"
                fcn     "right, hi-res"
                fcn     "left, hi-res"
                fcn     "right, mouse"
                fcn     "left, mouse"
                fcn     "right, CoCo Max 3"
                fcn     "left, CoCo Max 3"
                fcn     "CoCo Max cartridge"
s_dsnd          fcn     "Sound: "
s_snds          fcn     "found by TIGER"
                fcn     "Speech/Sound"
                fcn     "Orchestra-90"
                fcn     "Games Master"
                fcn     "built in"
                fcn     "Ad-hoc"
s_dprn          fcn     "Printer: "
s_prns          fcn     "none"
                fcn     "text only"
                fcn     "Epson ESC/P"
                fcn     "Tandy DMP"
s_slot          fcn     "Slot  : "
s_cart          fcn     "Cartridge: "
s_slotq         fcn     "Slot ?: "
s_mooh          fcn     "MOOH memory, 512K"

page            fcb     0
top             fcb     0
row             fcb     0
ln_n            fcb     0
m_free          fdb     0               ; pages
m_all           fdb     0
m_lib           fdb     0
m_x             fcb     0               ; 8K blocks: extended RAM's, free
m_xf            fcb     0
m_s             fdb     0               ;   the swap files', free
m_sf            fdb     0
m_v             fdb     0               ; the system drive's sectors (0: not
m_vf            fdb     0               ;   told), free
b_u             fdb     0
b_t             fdb     0
b_n             fdb     0
b_d             fdb     0
b_l             fdb     0
b_r             fdb     0
buf             zmb     20
l_comp          zmb     24
l_cpu           zmb     24
lines           zmb     LNN*LNW
                zmb     LNS*LNW         ; (blank lines after the last)
ui_rec          zmb     UR_SIZE

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
