; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; trash.asm - the Trash accessory: Put Back and Empty Trash for the deskTop
; (2026-11-07; docs/boot-and-drivers.md section 10). A desk
; accessory kept as a SYSTEM file (the deskTop split). The deskTop tells it
; what to do in utilCmd (1 Put Back, 2 Empty Trash), the file in utilName,
; and where the disk's /.Trash is in trashLsn.
;
; Put Back: the folder a file came from is in its Trash entry's spare bytes
; ($1B-$1C, stamped by MoveFile). It is checked to be that folder still (a
; directory whose first entry, ".", points at itself); if not, or none was
; kept, the file goes to USER (the top, if the disk has no USER).
; Empty Trash: asked first, then everything in /.Trash deleted for good,
; folders and what is in them too.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"

TR_PUTBACK      equ     1
TR_EMPTY        equ     2
DIR_ORG         equ     $1B             ; an entry's origin folder (2 bytes)
DIR_FD          equ     $1D             ; its descriptor (3 bytes)
FD_ATT          equ     $00
FD_SEG          equ     $10             ; 3 bytes start, 2 bytes count, ...
B_FD            equ     0               ; (in the room after the module)
B_SEC           equ     256
B_NAMES         equ     512             ; Empty Trash: the folders gone into
DEPTH_MAX       equ     8

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     512+DEPTH_MAX*17
mod_name        fcs     "Trash"

; (0.549) "TW" with one byte: nothing of the screen kept for it but its
; dialog boxes' own (the whole screen does not fit the save-under area on a
; 64K CoCo, so the deskTop redrew it when this closed: 2026-11-09)
                fcc     "TW"
                fcb     191,191
                fdb     0,7
da_start        lda     utilDrive       ; the deskTop's drive
                jsr     SetDevice
                ldd     trashLsn        ; in the Trash
                jsr     SetCurDir
                bcs     da_x
                lda     utilCmd
                cmpa    #TR_PUTBACK
                lbeq    put_back
                cmpa    #TR_EMPTY
                lbeq    empty
da_x            jmp     RstrAppl

;----------------------------------------------------------------------
; Put Back
;----------------------------------------------------------------------
put_back        ldd     trashLsn        ; the Trash's descriptor: its sectors
                leax    mod_end+B_FD,pcr
                jsr     ReadLSN
                lbcs    pb_err
                leau    mod_end+B_FD+FD_SEG,pcr
pb_seg          ldd     3,u             ; each segment
                lbeq    pb_none
                std     cnt,pcr
                ldd     1,u
                std     lsn,pcr
pb_sec          ldd     lsn,pcr         ; each sector of it
                leax    mod_end+B_SEC,pcr
                pshs    u
                jsr     ReadLSN
                puls    u
                lbcs    pb_err
                leay    mod_end+B_SEC,pcr
pb_ent          lbsr    same_name       ; this entry?
                beq     pb_found
                leay    32,y
                pshs    y
                leax    mod_end+B_SEC+256,pcr
                cmpx    ,s++
                bhi     pb_ent
                ldd     lsn,pcr
                addd    #1
                std     lsn,pcr
                ldd     cnt,pcr
                subd    #1
                std     cnt,pcr
                bne     pb_sec
                leau    5,u
                bra     pb_seg
pb_found        ldd     DIR_ORG,y       ; where it came from
                std     org,pcr
                beq     pb_user
                leax    mod_end+B_FD,pcr ; still a folder, that folder?
                jsr     ReadLSN
                bcs     pb_user
                tst     mod_end+B_FD+FD_ATT,pcr
                bpl     pb_user
                ldd     mod_end+B_FD+FD_SEG+1,pcr
                leax    mod_end+B_SEC,pcr
                jsr     ReadLSN
                bcs     pb_user
                lda     mod_end+B_SEC,pcr ; its first entry: "." (with bit 7)
                cmpa    #'.+$80
                bne     pb_user
                ldd     mod_end+B_SEC+DIR_FD+1,pcr ; pointing at itself
                cmpd    org,pcr
                beq     pb_move
pb_user         ldd     #0              ; gone: USER (the top if none)
                jsr     SetCurDir
                leax    s_user,pcr
                stx     <r6
                jsr     FindFile
                bcs     pb_top
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     pb_top
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                bra     pb_u1
pb_top          jsr     GetCurDir       ; (the top: Y its own LSN)
                tfr     y,d
pb_u1           std     org,pcr
pb_u2           ldd     trashLsn
                jsr     SetCurDir
pb_move         ldx     #utilName
                stx     <r6
                ldd     org,pcr
                jsr     MoveFile
                bcs     pb_err
                jmp     RstrAppl
pb_none         ldx     #FILE_NOT_FOUND
pb_err          stx     err,pcr
                leax    s_pb1,pcr
                stx     <a2
                leax    dlg_err,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     RstrAppl

; Y = a directory entry: Z set if its name is utilName (letters in either
; case; the name's last character has bit 7 set)
same_name       pshs    x,y
                ldx     #utilName
sn_l            lda     ,y+
                beq     sn_no
                pshs    a
                anda    #$7F
                lbsr    up
                tfr     a,b
                lda     ,x+
                lbsr    up
                pshs    b
                cmpa    ,s+
                puls    a
                bne     sn_no
                tsta
                bpl     sn_l
                tst     ,x              ; both ended
                bne     sn_no
                clra                    ; Z set
                puls    x,y,pc
sn_no           lda     #1              ; Z clear
                puls    x,y,pc
up              cmpa    #'a
                blo     up_x
                cmpa    #'z
                bhi     up_x
                suba    #$20
up_x            rts

;----------------------------------------------------------------------
; Empty Trash: asked, then everything deleted, folders emptied first
;----------------------------------------------------------------------
empty           leax    dlg_empty,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                lbne    da_x
                clr     depth,pcr
em_l            jsr     Get1stDirEntry  ; the first thing here
                lbcs    em_err
                cmpy    #0
                bne     em_up           ; nothing: this folder is empty
                ldx     #dirEntryBuf+OFF_FNAME ; its name
                leay    name,pcr
                ldb     #16
em_n            lda     ,x+
                cmpa    #$A0
                beq     em_ne
                sta     ,y+
                decb
                bne     em_n
em_ne           clr     ,y
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     em_in
em_del          leax    name,pcr        ; a file (or an empty folder): gone
                stx     <r0
                jsr     DeleteFile
                bcs     em_err
                bra     em_l
em_in           lda     depth,pcr       ; a folder: into it (its name kept)
                cmpa    #DEPTH_MAX
                bhs     em_del          ; (too deep: DeleteFile will say)
                ldb     #17
                mul
                leay    mod_end+B_NAMES,pcr
                leay    d,y
                leax    name,pcr
em_c            lda     ,x+
                sta     ,y+
                bne     em_c
                inc     depth,pcr
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                bcs     em_err
                bra     em_l
em_up           tst     depth,pcr       ; the Trash itself empty: done
                beq     em_x
                ldd     #$FFFF          ; out of the folder, then it goes
                jsr     SetCurDir
                bcs     em_err
                dec     depth,pcr
                lda     depth,pcr
                ldb     #17
                mul
                leax    mod_end+B_NAMES,pcr
                leax    d,x
                leay    name,pcr
em_c2           lda     ,x+
                sta     ,y+
                bne     em_c2
                bra     em_del
em_err          stx     err,pcr
                leax    s_em1,pcr
                stx     <a2
                leax    dlg_err,pcr
                stx     <r0
                jsr     DoDlgBox
em_x            ldd     trashLsn
                jsr     SetCurDir
                jmp     RstrAppl

dlg_empty       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_e1
                fcb     DBTXTSTR,16,38
                fdb     s_e2
                fcb     YES,1,72
                fcb     NO,17,72
                fcb     0
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,8,24
                fcb     a2
                fcb     DBTXTSTR,8,38
                fdb     s_e3
                fcb     OK,16,72
                fcb     0

s_user          fcn     "USER"
s_e1            fcn     "Empty the Trash on this disk?"
s_e2            fcn     "Its files are deleted for good."
s_e3            fcn     "(no room there, or a disk error)"
s_pb1           fcn     "The file could not be put back."
s_em1           fcn     "The Trash could not be emptied."

lsn             fdb     0
cnt             fdb     0
org             fdb     0
err             fdb     0
depth           fcb     0
name            zmb     17

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
