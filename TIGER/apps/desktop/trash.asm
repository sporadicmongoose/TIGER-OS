; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; trash.asm - the Trash (2026-11-07; docs/boot-and-drivers.md
; section 10): one hidden /.Trash in each disk's root. Delete moves a file
; there (MoveFile, which stamps the folder it came from in the entry, for
; Put Back); the waste basket shows full or empty and opens the Trash
; window, which has its own menu bar (geos apps file trash): Put Back,
; Delete (for good), Empty Trash. Put Back and Empty Trash are the Trash
; accessory's (apps/trash.asm, a SYSTEM file: the deskTop split), told
; the file in utilName and what to do in utilCmd.
;----------------------------------------------------------------------
TR_PUTBACK      equ     1               ; utilCmd for the Trash accessory
TR_EMPTY        equ     2

dt_trash_lsn    fdb     0               ; this disk's /.Trash (FD LSN), 0 none
dt_in_trash     fcb     0               ; the window shows the Trash
dt_ts_cd        fdb     0
dt_tr_n         fcb     0
s_dt_dtrash     fcn     ".Trash"
s_dt_trashacc   fcn     "Trash"

; dt_trash_scan: the disk's /.Trash: where it is and whether anything is in
; it (dt_trfull; the waste basket drawn again if that changed)
dt_trash_scan   lda     dt_trfull,pcr
                pshs    a
                clr     dt_trfull,pcr
                ldd     #0
                std     dt_trash_lsn,pcr
                jsr     GetCurDir
                std     dt_ts_cd,pcr
                ldd     #0              ; the top
                jsr     SetCurDir
                bcs     dts_b
                leax    s_dt_dtrash,pcr
                stx     <r6
                jsr     FindFile
                bcs     dts_b
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     dts_b
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     dt_trash_lsn,pcr
                jsr     SetCurDir
                bcs     dts_b
                jsr     Get1stDirEntry  ; anything in it?
                bcs     dts_b
                cmpy    #0
                bne     dts_b
                inc     dt_trfull,pcr
dts_b           ldd     dt_ts_cd,pcr
                jsr     SetCurDir
                puls    a
                cmpa    dt_trfull,pcr
                lbne    dt_draw_trash
                rts

; dt_trash_where: is the window showing the Trash? Its menu bar if that
; changed
dt_trash_where  jsr     GetCurDir
                ldx     dt_trash_lsn,pcr
                beq     dtw_0
                cmpd    dt_trash_lsn,pcr
                bne     dtw_0
                lda     #1
                bra     dtw_s
dtw_0           clra
dtw_s           pshs    a
                tsta                    ; the Trash: how much it holds
                beq     dtw_1
                bsr     dt_trash_k
dtw_1           puls    a
                cmpa    dt_in_trash,pcr
                beq     dtw_x
                sta     dt_in_trash,pcr
                bra     dt_menu_on
dtw_x           rts

; dt_trash_k: dt_tk = the sectors the Trash's files take, from their file
; descriptors (a folder counts its own directory, not what is in it)
dt_trash_k      ldd     #0
                std     dt_tk,pcr
                jsr     Get1stDirEntry
dtq_l           bcs     dtq_x
                cmpy    #0
                bne     dtq_x
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                ldx     #fileHeader
                jsr     ReadLSN
                bcs     dtq_n
                ldd     fileHeader+$0A  ; FD.SIZ (9-12): bytes / 256,
                tst     fileHeader+$0C  ;   rounded up
                beq     dtq_a
                addd    #1
dtq_a           addd    dt_tk,pcr
                std     dt_tk,pcr
dtq_n           jsr     GetNxtDirEntry
                bra     dtq_l
dtq_x           rts
dt_tk           fdb     0

; the menu bar for where the window is: the Trash's or the folders'
dt_menu_on      leax    app_menu,pcr
                tst     dt_in_trash,pcr
                beq     dmo_1
                leax    trash_menu,pcr
dmo_1           stx     <r0
                clra
                jmp     DoMenu

; dt_trash_need: D = the disk's /.Trash, made if it has none; carry set,
; X = the error, if it cannot be (a disk TIGER only reads)
; (0.737) moved to the File Manager: apps/fm/trash.asm (tools/fmcut.py)
act_eject       ldb     #FM_ACT_EJECT
                lbra    fm_call
act_empty       ldb     #FM_ACT_EMPTY
                bra     dt_trash_call
act_putback     ldb     #FM_ACT_PUTBACK
dt_trash_call   clr     dt_trgo,pcr     ; (the accessory is run from here:
                lbsr    fm_call         ;   running it frees the module)
                tst     dt_trgo,pcr
                beq     dtc_x
                leax    s_dt_trashacc,pcr
                clrb
                lbsr    dt_run_sys
                lda     #$FF
                sta     dt_selected,pcr
                inc     dt_ap_dirty,pcr ; (the Trash looked at again)
                lbra    ado_go
dtc_x           rts
dt_trgo         fcb     0
dt_open_trash   ldb     #FM_DT_OPEN_TRASH ; (0.737) the Trash set up by the
                lbsr    fm_call         ;   File Manager; its window opened here,
                bcs     dot_x           ;   once the module is let go (on a 64K
                lbsr    dt_fmfree       ;   machine the window needs its pages)
                lbra    ado_go
dot_x           rts
dt_trash_need   ldb     #FM_DT_TRASH_NEED
                lbra    fm_call
dlg_eject       fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBVARSTR,16,38
                fcb     a3
                fcb     OK,16,70
                fcb     0
s_ej1           fcn     "The disk can come out:"
s_ej2           fcn     "take it out of "
s_ej2b          fcn     " when it stops."
s_ejn1          fcn     "Memory is kept on this disk (its"
s_ejn2          fcn     "swap file): it cannot come out now."
