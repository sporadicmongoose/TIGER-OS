; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; format.asm - Format (disk > format on the deskTop;
; 2026-11-01: the OS utilities). An application kept as a SYSTEM file (it
; needs a track's worth of memory). Acts on the current drive. (Erase was
; dropped, 2026-11-02: two commands confuse, and formatting is
; quick enough on the CoCo.)
;
; Format: every track written with WriteTrack, 18 sectors of 256 bytes,
; 2:1 interleave (the next sector is two places on, so a read that follows
; one does not wait a turn of the disk), as many tracks and sides as the
; drive is set up for (the Drives panel). Then an empty RBF volume: LSN 0,
; the allocation map, the root directory (descriptor and 4 sectors holding
; . and ..).
;
; A disk holding a .KERNAL (a TIGER system disk) is asked about twice. With
; the work done in drive A, the system disk must be back in drive A before
; the deskTop is read again.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "drvif.inc"
                include "aksyms.inc"
                include "devtab.inc"    ; (0.740) sname.inc

TLEN            equ     6800            ; the track buffer (a track: ~6250)
SECO            equ     TLEN            ; a sector
DATSZ           equ     TLEN+256
NSPT            equ     18
NDIR            equ     4               ; root directory sectors

DD_TOT          equ     $00
DD_TKS          equ     $03
DD_MAP          equ     $04
DD_BIT          equ     $06
DD_DIR          equ     $08
DD_ATT          equ     $0D
DD_DSK          equ     $0E
DD_FMT          equ     $10
DD_SPT          equ     $11
DD_DAT          equ     $1A
DD_NAM          equ     $1F

BX0             equ     40              ; the status box
BX1             equ     215
BY0             equ     70
BY1             equ     121

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     DATSZ
mod_name        fcs     "Format"

;----------------------------------------------------------------------
app_start       lda     utilDrive       ; the drive, its letter in the texts
                anda    #3
                sta     f_drv,pcr
                lbsr    wt_load         ; (0.721) its driver's WriteTrack
                lda     f_drv,pcr       ; (wt_load changes A: another drive was
                jsr     SetDevice       ;   formatted than the box named)
                lda     f_drv,pcr
                leax    s_fdrv,pcr      ; (0.740) the drive by its device's
                leay    s_fdrv0,pcr     ;   name: "Formatting FD0:"
                leau    s_nul,pcr
                lbsr    sn_msg
                lda     f_drv,pcr
                leax    s_fmt,pcr       ; "Format the disk in FD0:?"
                leay    s_fmt0,pcr
                leau    s_fmt1,pcr
                lbsr    sn_msg
                lbsr    scr_draw
                leax    s_dflt,pcr      ; the name: TIGER DATA
                leay    f_name,pcr
fn_c            lda     ,x+
                sta     ,y+
                bne     fn_c

                ldx     #driveType      ; the size: the drive's
                ldb     f_drv,pcr
                lda     b,x
                lbeq    e_nodrv
                tfr     a,b
                andb    #DRV_TRACKS
                leax    ntrk,pcr
                ldb     b,x
                stb     f_trk,pcr
                ldb     #1
                bita    #DRV_DS
                beq     sz_1
                incb
sz_1            stb     f_sides,pcr
                bra     ask
ask             leax    s_fmt,pcr       ; "Format the disk in drive A?"
                stx     <a2
                leax    f_name,pcr
                stx     <a3
                leax    dlg_ask,pcr
                lbsr    dlg
                cmpa    #CANCEL
                lbeq    quit
                tst     f_name,pcr
                lbeq    quit

                jsr     OpenDisk        ; a system disk? (if it can be read)
                bcs     go
                leax    s_kernal,pcr
                stx     <r6
                jsr     FindFile
                bcs     go
                leax    dlg_sys,pcr
                lbsr    dlg
                cmpa    #YES
                lbne    quit

go              lbsr    lowlevel        ; every track
                lbcs    e_write

                lbsr    volume          ; the empty volume
                lbcs    e_write
                lda     #1
                sta     diskChanged
                leax    s_dfmt,pcr      ; "The disk is formatted."
                stx     <a2
                leax    dlg_done,pcr
                lbsr    dlg
quit            lda     f_drv,pcr       ; the system drive: the system disk
                cmpa    sysDrv          ;   back (0.546: A, or a hard drive)
                bne     q_x
q_l             lda     sysDrv
                jsr     SetDevice
                jsr     OpenDisk
                bcs     q_ask
                leax    s_desk,pcr
                stx     <r6
                jsr     FindFile
                bcc     q_x
q_ask           leax    dlg_sysback,pcr
                lbsr    dlg
                bra     q_l
q_x             lbsr    wt_free         ; (0.721) the WriteTrack module goes
                lda     sysDrv
                jsr     SetDevice
                jmp     EnterDeskTop

e_nodrv         leax    s_enodrv,pcr
                bra     e_any
e_read          leax    s_eread,pcr
                bra     e_any
e_write         leax    s_ewrite,pcr
e_any           stx     <a2
                leax    dlg_err,pcr
                lbsr    dlg
                bra     quit

;----------------------------------------------------------------------
; (0.721) wt_load: the drive's driver's WriteTrack module ("Floppy Format",
; 0.724: one for the CoCo and the Dragon, "Dragon " left off the name of a
; Dragon build): its name + " Format", in System/Drivers), loaded
; while the system disk is still in; f_wt -> its routine. No module: the
; Kernal's WriteTrack (a driver that keeps its own, or none: INCOMPATIBLE).
; wt_free lets it go.
wt_load         ldx     #WriteTrack
                stx     f_wt,pcr
                ldx     #dv_tab         ; the driver's name
                ldb     f_drv,pcr
                lslb
                ldx     b,x
                leax    DV_NAME,x
                leay    s_wtdg,pcr      ; (0.724) "Dragon ...": a Dragon build
                pshs    x               ;   of a driver shares its module
wtl_d           lda     ,y+
                beq     wtl_dy
                cmpa    ,x+
                beq     wtl_d
                puls    x
                bra     wtl_cy
wtl_dy          leas    2,s             ; (X: past "Dragon ")
wtl_cy          leay    f_wtnm,pcr
wtl_c           lda     ,x+
                beq     wtl_s
                sta     ,y+
                bra     wtl_c
wtl_s           leax    s_wtsuf,pcr     ; + " Format"
wtl_t           lda     ,x+
                sta     ,y+
                bne     wtl_t
                lda     #$FF
                sta     f_wtd+MD_H,pcr
                leax    f_wtnm,pcr
                stx     f_wtd+MD_NAME,pcr
                leax    f_wtd,pcr
                stx     mdl_d
                jsr     md_load
                bcs     wtl_x           ; (none: the Kernal's)
                ldx     f_wtd+MD_VEC,pcr
                stx     f_wt,pcr
                inc     f_wtin,pcr
wtl_x           rts
wt_free         tst     f_wtin,pcr
                beq     wtf_x
                clr     f_wtin,pcr
                leax    f_wtd,pcr
                jsr     md_free
wtf_x           rts
MD_H            equ     0               ; (kernal/modstub.asm's descriptor)
MD_NAME         equ     2
MD_VEC          equ     4
s_wtsuf         fcn     " Format"
s_wtdg          fcn     "Dragon "
f_wt            fdb     0
f_wtin          fcb     0
f_wtd           fcb     $FF,1
                fdb     0
                fdb     0
f_wtnm          zmb     24

;----------------------------------------------------------------------
; lowlevel: every track, side by side, with WriteTrack
lowlevel        lbsr    template
                clr     f_cyl,pcr
ll_c            clr     f_side,pcr
ll_s            lbsr    ids             ; this track's ID fields
                lda     f_cyl,pcr
                ldb     f_side,pcr
                leax    mod_end,pcr
                ldy     #TLEN
                jsr     [f_wt,pcr]      ; (0.721) the module's, else the
                bcs     ll_x            ;   Kernal's (its driver's own)
                lbsr    progress
                inc     f_side,pcr
                lda     f_side,pcr
                cmpa    f_sides,pcr
                blo     ll_s
                inc     f_cyl,pcr
                lda     f_cyl,pcr
                cmpa    f_trk,pcr
                blo     ll_c
                andcc   #$FE
ll_x            rts

; the track: index gap, 18 x (ID field, gap, data field of $E5, gap), the
; rest gap; where each ID field's track byte is goes to f_idp
template        leax    mod_end,pcr
                ldd     #32*256+$4E
                bsr     put
                clr     f_k,pcr
tp_s            ldd     #12*256+$00
                bsr     put
                ldd     #3*256+$F5
                bsr     put
                lda     #$FE
                sta     ,x+
                lda     f_k,pcr         ; here: track, side, sector, 1
                lsla
                leay    f_idp,pcr
                stx     a,y
                leax    3,x
                lda     #1
                sta     ,x+
                lda     #$F7            ; the ID's CRC
                sta     ,x+
                ldd     #22*256+$4E
                bsr     put
                ldd     #12*256+$00
                bsr     put
                ldd     #3*256+$F5
                bsr     put
                lda     #$FB
                sta     ,x+
                clrb                    ; 256 x $E5
tp_d            lda     #$E5
                sta     ,x+
                decb
                bne     tp_d
                lda     #$F7
                sta     ,x+
                ldd     #24*256+$4E
                bsr     put
                inc     f_k,pcr
                lda     f_k,pcr
                cmpa    #NSPT
                blo     tp_s
tp_f            lda     #$4E            ; to the end of the buffer
                sta     ,x+
                pshs    x
                leay    mod_end+TLEN,pcr
                cmpy    ,s++
                bhi     tp_f
                rts
; A = how many, B = the byte, at X
put             stb     ,x+
                deca
                bne     put
                rts

; ids: the track's ID fields: f_cyl, f_side, and the sector by interleave
ids             clr     f_k,pcr
id_l            lda     f_k,pcr
                lsla
                leay    f_idp,pcr
                ldx     a,y
                lda     f_cyl,pcr
                sta     ,x
                lda     f_side,pcr
                sta     1,x
                lda     f_k,pcr
                leay    skew,pcr
                lda     a,y
                sta     2,x
                inc     f_k,pcr
                lda     f_k,pcr
                cmpa    #NSPT
                blo     id_l
                rts
skew            fcb     1,10,2,11,3,12,4,13,5,14,6,15,7,16,8,17,9,18

;----------------------------------------------------------------------
; volume: the empty RBF volume. LSN 0 first: OpenDisk then knows the
; disk's sides for the rest (WriteLSN lays sectors out by it)
volume          ldb     f_trk,pcr       ; total = tracks * 18 * sides
                lda     #NSPT
                mul
                pshs    a
                lda     f_sides,pcr
                cmpa    #2
                puls    a
                bne     vo_2
                lslb
                rola
vo_2            std     f_tot,pcr
                addd    #7              ; map bytes = (total + 7) / 8
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                std     f_mapb,pcr
                addd    #255            ; map sectors
                sta     f_maps,pcr
                inca                    ; root FD = 1 + map sectors
                tfr     a,b
                clra
                std     f_root,pcr
                addd    #1+NDIR+2       ; first free = root + 1 + NDIR, then
                std     f_used,pcr      ;   the swap stub's descriptor, header

                lbsr    sclr            ; LSN 0
                leax    mod_end+SECO,pcr
                ldd     f_tot,pcr
                std     DD_TOT+1,x
                lda     #NSPT
                sta     DD_TKS,x
                ldd     f_mapb,pcr
                std     DD_MAP,x
                ldd     #1
                std     DD_BIT,x
                ldd     f_root,pcr
                std     DD_DIR+1,x
                lda     #$FF
                sta     DD_ATT,x
                ldd     k_ticks         ; an ID for the disk
                std     DD_DSK,x
                lda     #2              ; MFM; double sided; 96 tpi
                ldb     f_sides,pcr
                cmpb    #2
                bne     vo_f1
                ora     #1
vo_f1           ldb     f_trk,pcr
                cmpb    #40
                bls     vo_f2
                ora     #4
vo_f2           sta     DD_FMT,x
                ldd     #NSPT
                std     DD_SPT,x
                leay    DD_DAT,x
                lbsr    date5
                leay    DD_NAM,x        ; the name, bit 7 on its last
                leau    f_name,pcr
vo_n            lda     ,u+
                beq     vo_ne
                sta     ,y+
                bra     vo_n
vo_ne           lda     -1,y
                ora     #$80
                sta     -1,y
                ldd     #0
                lbsr    wsec
                lbcs    vo_x
                jsr     OpenDisk        ; (mounted: sides known)
                lbcs    vo_x

                clr     f_k,pcr         ; the map, sector by sector
vo_m            lbsr    sclr
                clr     f_bi,pcr        ; each byte of it
vo_mb           lda     f_k,pcr         ; global byte g = k*256 + bi
                ldb     f_bi,pcr
                std     f_g,pcr
                cmpd    f_mapb,pcr      ; past the map: $FF
                bhs     vo_ff
                clr     f_v,pcr         ; its 8 sectors
                lda     #8
                sta     f_n,pcr
                ldd     f_g,pcr         ; first LSN = g * 8
                lslb
                rola
                lslb
                rola
                lslb
                rola
                std     f_l,pcr
vo_bit          lsl     f_v,pcr
                ldd     f_l,pcr
                cmpd    f_used,pcr      ; system sectors: in use
                blo     vo_set
                cmpd    f_tot,pcr       ; off the disk: in use
                blo     vo_nb
vo_set          inc     f_v,pcr
vo_nb           ldd     f_l,pcr
                addd    #1
                std     f_l,pcr
                dec     f_n,pcr
                bne     vo_bit
                lda     f_v,pcr
                bra     vo_st
vo_ff           lda     #$FF
vo_st           leax    mod_end+SECO,pcr
                ldb     f_bi,pcr
                abx
                sta     ,x
                inc     f_bi,pcr
                bne     vo_mb
                lda     f_k,pcr         ; written to LSN 1 + k
                inca
                tfr     a,b
                clra
                lbsr    wsec
                lbcs    vo_x
                inc     f_k,pcr
                lda     f_k,pcr
                cmpa    f_maps,pcr
                lblo    vo_m

                lbsr    sclr            ; the root directory's descriptor
                leax    mod_end+SECO,pcr
                lda     #$BF            ; directory, everyone may use it
                sta     ,x
                leay    3,x             ; FD.DAT
                lbsr    date5
                lda     #1              ; FD.LNK
                sta     8,x
                lda     #96             ; FD.SIZ: . and .. and .swap
                sta     12,x
                lda     year            ; FD.Creat: year, month, day
                adda    #100
                sta     13,x
                lda     month
                sta     14,x
                lda     day
                sta     15,x
                ldd     f_root,pcr      ; FD.SEG: the 4 sectors after it
                addd    #1
                std     $11,x
                ldd     #NDIR
                std     $13,x
                ldd     f_root,pcr
                lbsr    wsec
                lbcs    vo_x

                lbsr    sclr            ; its first sector: . and ..
                leax    mod_end+SECO,pcr
                lda     #$AE
                sta     ,x
                ldd     f_root,pcr
                std     30,x
                ldd     #$2EAE
                std     32,x
                ldd     f_root,pcr
                std     32+30,x
                ; .swap: the 0K stub every TIGER disk
                leay    mod_end+SECO+64,pcr ;   carries (2026-11-02:
                leau    s_swap,pcr      ;   its size changes later)
vo_sw           lda     ,u+
                sta     ,y+
                bpl     vo_sw
                leax    mod_end+SECO,pcr
                ldd     f_root,pcr
                addd    #1+NDIR
                std     64+30,x
                ldd     f_root,pcr
                addd    #1
                lbsr    wsec
                lbcs    vo_x

                lbsr    sclr            ; .swap's descriptor: one segment
                leax    mod_end+SECO,pcr ;   (its header sector)
                lda     #$03            ; owner read and write
                sta     ,x
                leay    3,x
                lbsr    date5
                lda     #1              ; FD.LNK
                sta     8,x
                sta     11,x            ; FD.SIZ = 256
                lda     year
                adda    #100
                sta     13,x
                lda     month
                sta     14,x
                lda     day
                sta     15,x
                ldd     f_root,pcr
                addd    #1+NDIR+1
                std     $11,x
                ldd     #1
                std     $13,x
                ldd     f_root,pcr
                addd    #1+NDIR
                lbsr    wsec
                lbcs    vo_x
                lbsr    sclr            ; its header: "TIGERSWP", 1, 0 slots
                leax    mod_end+SECO,pcr
                leau    s_swhdr,pcr
                ldb     #9
vo_sh           lda     ,u+
                sta     ,x+
                decb
                bne     vo_sh
                ldd     f_root,pcr
                addd    #1+NDIR+1
                lbsr    wsec
                lbcs    vo_x
                lbsr    sclr            ; the rest empty
                lda     #NDIR-1
                sta     f_n,pcr
                ldd     f_root,pcr
                addd    #2
vo_d            std     f_l,pcr
                lbsr    wsec
                lbcs    vo_x
                ldd     f_l,pcr
                addd    #1
                dec     f_n,pcr
                bne     vo_d
                andcc   #$FE
vo_x            rts

; the sector buffer cleared; D = an LSN: the buffer written there
sclr            leax    mod_end+SECO,pcr
                clrb
sc_l            clr     ,x+
                decb
                bne     sc_l
                rts
wsec            leax    mod_end+SECO,pcr
                jmp     WriteLSN

; Y = 5 bytes: the OS-9 date (years since 1900; TIGER's year is 2000+)
date5           lda     year
                adda    #100
                sta     ,y
                lda     month
                sta     1,y
                lda     day
                sta     2,y
                lda     hour
                sta     3,y
                lda     minutes
                sta     4,y
                rts

;----------------------------------------------------------------------
; X = a dialog: A = how it was closed
dlg             stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                rts

; the screen: the desk grey and a box with a bar, filled a track at a time
scr_draw        lda     #2
                jsr     SetPattern
                clr     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                leax    s_fdrv,pcr      ; "Formatting drive A" (0.536: the
                ldy     #0              ;   UI Library's progress box)
                UI      UI_PBOX
                rts

; the bar to (f_cyl + 1) / f_trk of its 154 pixels
progress        ldb     f_cyl,pcr       ; (0.536: the UI Library's bar)
                incb
                clra
                tfr     d,x
                ldb     f_trk,pcr
                tfr     d,y
                lda     #1
                UI      UI_PBAR
                rts

;----------------------------------------------------------------------
dlg_ask         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,16
                fcb     a2
                fcb     DBTXTSTR,16,28
                fdb     s_lost
                fcb     DBTXTSTR,16,44
                fdb     s_nm
                fcb     DBGETSTRING,46,39
                fcb     a3,16
                fcb     OK,1,72
                fcb     CANCEL,17,72
                fcb     0
dlg_sys         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_sys1
                fcb     DBTXTSTR,16,38
                fdb     s_sys2
                fcb     YES,1,72
                fcb     NO,17,72
                fcb     0
dlg_done        fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,30
                fcb     a2
                fcb     OK,17,72
                fcb     0
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_err
                fcb     DBVARSTR,16,38
                fcb     a2
                fcb     OK,17,72
                fcb     0
dlg_sysback     fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_back1
                fcb     DBTXTSTR,16,38
                fdb     s_back2
                fcb     OK,17,72
                fcb     0

s_fdrv          zmb     24              ; (0.740: built, sn_msg)
s_fmt           zmb     32
s_fdrv0         fcn     "Formatting "
s_fmt0          fcn     "Format the disk in "
s_fmt1          fcc     "?"
s_nul           fcb     0
                include "sname.inc"
s_lost          fcn     "Everything on it will be lost."
s_nm            fcn     "Name:"
s_dflt          fcn     "TIGER DATA"
s_swap          fcs     ".swap"
s_swhdr         fcc     "TIGERSWP"
                fcb     1
s_sys1          fcn     "This is a TIGER system disk."
s_sys2          fcn     "Format it anyway?"
s_dfmt          fcn     "The disk is formatted."
s_err           fcn     "This did not finish:"
s_enodrv        fcn     "The drive is not set up (see Settings)."
s_eread         fcn     "The disk could not be read."
s_ewrite        fcn     "The disk could not be written."
s_back1         fcn     "Put the TIGER system disk"
s_back2         fcn     "back in FD0:"
s_kernal        fcn     ".KERNAL"        ; (its name since 0.718; the box never came)
s_desk          fcn     "DESK TOP"
ntrk            fcb     0,35,40,80

f_drv           fcb     0
f_trk           fcb     0
f_sides         fcb     0
f_cyl           fcb     0
f_side          fcb     0
f_k             fcb     0
f_n             fcb     0
f_v             fcb     0
f_bi            fcb     0
f_tot           fdb     0
f_mapb          fdb     0
f_maps          fcb     0
f_root          fdb     0
f_used          fdb     0
f_g             fdb     0
f_l             fdb     0
f_idp           zmb     NSPT*2
f_name          zmb     17

ui_rec          zmb     UR_SIZE         ; the UI Library's record (0.536)
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
