; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; rename.asm - Rename Disk (disk > rename on the deskTop;
; 2026-11-01: the OS utilities). A desk accessory kept as a SYSTEM file:
; asks for the new name of the disk in the current drive, with the old one
; to edit, and writes it into LSN 0 (DD.NAM: OS-9 name, bit 7 on its last
; character). diskChanged tells the deskTop to read the disk again.
; On a HyFS drive LSN 0 is only a view of the volume's header: there the name
; goes into the header itself and its copy in the last sector (2026-12-31;
; docs/hyfs.md), past the view, sealed with a new CRC.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "tmsyms.inc"    ; bv_fs

DD_NAM          equ     $1F
HY_NS           equ     $08             ; HyFS's header: the volume's sectors (4),
HY_NAM          equ     $40             ;   its name (64, 0-ended), the CRC
HY_CRC          equ     $FE
RV_RAWR         equ     11              ; the HyFS module's raw sectors
RV_RAWW         equ     14
NLEN            equ     16              ; a GEOS disk name

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     256             ; LSN 0
mod_name        fcs     "Rename Disk"

; (0.549) "TW" with one byte: nothing of the screen kept for it but its
; dialog boxes' own (the whole screen does not fit the save-under area on a
; 64K CoCo, so the deskTop redrew it when this closed: 2026-11-09)
                fcc     "TW"
                fcb     191,191
                fdb     0,7
da_start        lda     utilDrive       ; the deskTop's drive (it was loaded
                jsr     SetDevice       ;   from drive A)
                jsr     OpenDisk
                lbcs    r_err
                ldd     #0              ; the name now
                leax    mod_end,pcr
                jsr     ReadLSN
                lbcs    r_err
                leax    mod_end+DD_NAM,pcr
                leay    r_name,pcr
                ldb     #NLEN
rn_l            lda     ,x+
                beq     rn_e
                pshs    a
                anda    #$7F
                sta     ,y+
                puls    a
                tsta
                bmi     rn_e
                decb
                bne     rn_l
rn_e            clr     ,y
                leax    r_name,pcr      ; the new one, the old to edit
                stx     <a2
                leax    dlg_ren,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #CANCEL
                lbeq    r_x
                tst     r_name,pcr      ; nothing typed: no change
                lbeq    r_x
                lbsr    hyfs
                lbcs    r_err
                beq     r_ok
                leax    mod_end+DD_NAM,pcr ; DD.NAM: the name, bit 7 on its
                ldb     #32             ;   last character, zeroes after
rc_c            clr     ,x+
                decb
                bne     rc_c
                leax    r_name,pcr
                leay    mod_end+DD_NAM,pcr
rc_l            lda     ,x+
                beq     rc_e
                sta     ,y+
                bra     rc_l
rc_e            lda     -1,y
                ora     #$80
                sta     -1,y
                ldd     #0
                leax    mod_end,pcr
                jsr     WriteLSN
                lbcs    r_err
r_ok            lda     #1              ; the deskTop: read it again
                sta     diskChanged
                tst     mmuKind         ; a stock machine: the deskTop starts again
                bne     r_x             ;   (it shows this drive), its code from the
                inc     da_evdt         ;   pool's bottom: left where this program
r_x             jmp     RstrAppl        ;   was, it split the UI Library's room

r_err           leax    dlg_err,pcr
                stx     <r0
                jsr     DoDlgBox
                bra     r_x

;----------------------------------------------------------------------
; hyfs: on a HyFS drive r_name put in the volume's header: Z set. Z clear: it is
; not one. Carry set: the disk couldn't be read or written
;----------------------------------------------------------------------
hyfs            ldd     bv_fs           ; (no HyFS module: no such drive)
                beq     hf_no
                ldx     #0
                lda     #RV_RAWR
                bsr     raw
                bcs     hf_x
                ldd     mod_end,pcr
                cmpd    #$4879          ; "HyFS"
                bne     hf_no
                ldd     mod_end+2,pcr
                cmpd    #$4653
                bne     hf_no
                bsr     crc             ; (a damaged header: left alone)
                cmpd    mod_end+HY_CRC,pcr
                orcc    #1
                bne     hf_x
                leax    mod_end+HY_NAM,pcr
                ldb     #64
hf_c            clr     ,x+
                decb
                bne     hf_c
                leax    r_name,pcr
                leay    mod_end+HY_NAM,pcr
hf_l            lda     ,x+
                sta     ,y+
                bne     hf_l
                bsr     crc
                std     mod_end+HY_CRC,pcr
                ldx     mod_end+HY_NS+2,pcr
                leax    -1,x            ; the copy first: the header itself is
                lda     #RV_RAWW        ;   whole at every moment
                bsr     raw
                bcs     hf_x
                ldx     #0
                lda     #RV_RAWW
                bsr     raw
                bcs     hf_x
                orcc    #4
hf_x            rts
hf_no           andcc   #~5
                lda     #1
                rts

; raw: A = RV_RAWR or RV_RAWW, X = the sector: mod_end read or written
raw             tfr     a,b
                clra
                addd    bv_fs
                pshs    d
                leay    mod_end,pcr
                ldu     #1
                lda     utilDrive
                clrb
                jsr     [,s]
                leas    2,s             ; (the carry kept)
                rts

; crc: mod_end's first 254 bytes -> D: CRC-16/CCITT
crc             leax    mod_end,pcr
                ldd     #$FFFF
cr_1            eora    ,x+
                pshs    x
                ldx     #8
cr_2            aslb
                rola
                bcc     cr_3
                eora    #$10
                eorb    #$21
cr_3            leax    -1,x
                bne     cr_2
                puls    x
                pshs    d
                leay    mod_end+HY_CRC,pcr
                pshs    y
                cmpx    ,s++
                puls    d
                bne     cr_1
                rts

dlg_ren         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_ask
                fcb     DBGETSTRING,16,34
                fcb     a2,NLEN
                fcb     OK,1,72
                fcb     CANCEL,17,72
                fcb     0
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_err1
                fcb     DBTXTSTR,16,38
                fdb     s_err2
                fcb     OK,17,72
                fcb     0

s_ask           fcn     "The disk's new name:"
s_err1          fcn     "The disk could not be"
s_err2          fcn     "read or written."
r_name          zmb     NLEN+1

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
