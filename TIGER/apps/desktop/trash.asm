;----------------------------------------------------------------------
; trash.asm - the Trash (the user, 2026-11-07; docs/boot-and-drivers.md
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
dt_trash_need   ldd     dt_trash_lsn,pcr
                bne     dtn_ok
                jsr     GetCurDir
                std     dt_ts_cd,pcr
                ldd     #0
                jsr     SetCurDir
                bcs     dtn_e
                leax    s_dt_dtrash,pcr
                stx     <r0
                jsr     MakeDir
                pshs    cc,x
                ldd     dt_ts_cd,pcr
                jsr     SetCurDir
                puls    cc,x
                bcs     dtn_e
                lbsr    dt_trash_scan   ; (finds it now)
                ldd     dt_trash_lsn,pcr
                bne     dtn_ok
                ldx     #FILE_NOT_FOUND
dtn_e           orcc    #CC_C
                rts
dtn_ok          andcc   #~CC_C
                rts

; the waste basket clicked: the Trash in the window
dt_open_trash   lbsr    dt_trash_need
                bcs     dot_e
                jsr     SetCurDir
                bcs     dot_e
                clr     DT_PATHN    ; its title: /disk/Trash
                leax    s_dt_trash,pcr
                lbsr    dt_path_push
                lda     dt_cur_drive,pcr
                sta     DT_PATHD
                lbra    ado_go
dot_e           lbra    dt_rdonly

; dt_to_trash: the file in dt_name_buf into the Trash (file > delete, or
; dropped on the waste basket). A name already in the Trash: this one
; becomes "name 2" ... "name 9" first.
dt_to_trash     lbsr    dt_trash_need
                lbcs    dtt_e
                std     dt_mv_to,pcr
                leax    dt_name_buf,pcr ; (the name as it is now)
                leay    dt_name_buf2,pcr
dtt_cp          lda     ,x+
                sta     ,y+
                bne     dtt_cp
                lda     #'2
                sta     dt_tr_n,pcr
dtt_mv          leax    dt_name_buf2,pcr
                stx     <r6
                ldd     dt_mv_to,pcr
                jsr     MoveFile
                bcc     dtt_ok
                cmpx    #NAME_EXISTS
                bne     dtt_back
                lda     dt_tr_n,pcr     ; taken: the next number
                cmpa    #'9
                bhi     dtt_back
                leax    dt_name_buf,pcr ; "name n" (the name cut to 14)
                leay    nm_buf,pcr
                ldb     #14
dtt_c2          lda     ,x+
                beq     dtt_c3
                sta     ,y+
                decb
                bne     dtt_c2
dtt_c3          lda     #$20
                sta     ,y+
                lda     dt_tr_n,pcr
                sta     ,y+
                clr     ,y
                inc     dt_tr_n,pcr
                leax    dt_name_buf2,pcr ; renamed (from what it is now)
                stx     <r6
                leax    nm_buf,pcr
                stx     <r0
                jsr     RenameFile
                bcs     dtt_mv0         ; (that name here too: the next)
                leax    nm_buf,pcr
                leay    dt_name_buf2,pcr
dtt_c4          lda     ,x+
                sta     ,y+
                bne     dtt_c4
                bra     dtt_mv
dtt_mv0         lda     dt_tr_n,pcr
                cmpa    #'9
                bls     dtt_mv
dtt_back        pshs    x               ; could not: its own name back
                leax    dt_name_buf2,pcr
                stx     <r6
                leax    dt_name_buf,pcr
                stx     <r0
                jsr     RenameFile
                puls    x
dtt_e           lbsr    dt_rdonly
                beq     dtt_x
                leax    dt_name_buf,pcr
                lbra    dt_fold_err
dtt_ok          lda     dt_trfull,pcr   ; the waste basket full
                bne     dtt_x
                inc     dt_trfull,pcr
                lbsr    dt_draw_trash
dtt_x           rts

; trash > put back, empty trash: the Trash accessory, then the window again
act_putback     jsr     GotoFirstMenu
                tst     dt_in_trash,pcr ; (its shortcut outside the Trash:
                lbeq    dtt_x           ;   nothing)
                lda     dt_selected,pcr
                cmpa    #$FF
                lbeq    dt_no_sel
                lbsr    dt_get_selected_name
                leax    dt_name_buf,pcr
                ldy     #utilName
apb_c           lda     ,x+
                sta     ,y+
                bne     apb_c
                lda     #TR_PUTBACK
                bra     dt_trash_acc
act_empty       jsr     GotoFirstMenu
                lda     #TR_EMPTY
dt_trash_acc    sta     utilCmd
                ldd     dt_trash_lsn,pcr ; (where it is)
                std     trashLsn
                leax    s_dt_trashacc,pcr
                clrb
                lbsr    dt_run_sys
                lda     #$FF
                sta     dt_selected,pcr
                inc     dt_ap_dirty,pcr ; (the Trash looked at again)
                lbra    ado_go

;----------------------------------------------------------------------
; disk > eject (0.6): before the disk comes out. Refused while memory pages
; are kept in its swap file (they would be lost, or written to the next
; disk); else the window closes, the drive forgets the disk (its icon
; shows "?"), the drive stops, and the user is told it can come out.
;----------------------------------------------------------------------
act_eject       jsr     GotoFirstMenu
                jsr     VMInfo          ; X = the pool table (8 bytes a drive:
                ldb     moohN           ;   drive, ID, LSN, slots, ...): B =
                lda     dt_cur_drive,pcr ;  this drive's first slot, after the
                pshs    a               ;   MOOH's and those before it
aej_l           tst     ,s
                beq     aej_h
                tst     ,x
                bmi     aej_n
                addb    5,x
aej_n           leax    8,x
                dec     ,s
                bra     aej_l
aej_h           leas    1,s
                tst     ,x              ; a swap file on this disk?
                bmi     aej_ok
                lda     5,x             ; A = its slots
                beq     aej_ok
aej_c           pshs    a,b             ; slot B in use (VM_SB, a bit each)?
                tfr     b,a
                lsra
                lsra
                lsra
                ldx     #VM_SB
                lda     a,x
                andb    #7
aej_s           beq     aej_t
                lsla
                decb
                bra     aej_s
aej_t           tsta
                puls    a,b
                bmi     aej_no
                incb
                deca
                bne     aej_c
aej_ok          tst     dt_win_open,pcr ; free to go: the window closed,
                beq     aej_w           ;   the disk forgotten
                lbsr    dt_close_win
aej_w           orcc    #CC_C
                lbsr    dt_keep_name    ; (its name: none, "?")
                clr     dt_loaded,pcr
                ldd     #$FFFF          ; (another disk: the menus, the Trash)
                std     dt_ap_id,pcr
                ldd     #0
                std     dt_trash_lsn,pcr
                tst     dt_trfull,pcr
                beq     aej_d
                clr     dt_trfull,pcr
                lbsr    dt_draw_trash
aej_d           lbsr    dt_draw_drives
                jsr     DoneWithIO      ; (the drive stops)
                lda     dt_cur_drive,pcr
                adda    #'A
                sta     s_ej2+21,pcr
                leax    s_ej1,pcr
                leay    s_ej2,pcr
                bra     aej_say
aej_no          leax    s_ejn1,pcr
                leay    s_ejn2,pcr
aej_say         stx     <a2
                sty     <a3
                leax    dlg_eject,pcr
                stx     <r0
                jmp     DoDlgBox
dlg_eject       fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBVARSTR,16,38
                fcb     a3
                fcb     OK,16,70
                fcb     0
s_ej1           fcn     "The disk can come out:"
s_ej2           fcn     "take it out of drive A when it stops."
s_ejn1          fcn     "Memory is kept on this disk (its"
s_ejn2          fcn     "swap file): it cannot come out now."
