; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; rename.asm - Rename Disk (disk > rename on the deskTop;
; 2026-11-01: the OS utilities). A desk accessory kept as a SYSTEM file:
; asks for the new name of the disk in the current drive, with the old one
; to edit, and writes it into LSN 0 (DD.NAM: OS-9 name, bit 7 on its last
; character). diskChanged tells the deskTop to read the disk again.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"

DD_NAM          equ     $1F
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
                bcs     r_err
                ldd     #0              ; the name now
                leax    mod_end,pcr
                jsr     ReadLSN
                bcs     r_err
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
                beq     r_x
                tst     r_name,pcr      ; nothing typed: no change
                beq     r_x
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
                bcs     r_err
                lda     #1              ; the deskTop: read it again
                sta     diskChanged
r_x             jmp     RstrAppl

r_err           leax    dlg_err,pcr
                stx     <r0
                jsr     DoDlgBox
                bra     r_x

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
