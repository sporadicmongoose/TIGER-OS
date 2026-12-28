; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
dt_trash_need   ldd     dt_trash_lsn,pcr
                bne     dtn_ok
                lbsr    dt_trash_scan   ; (not looked for yet: no window has
                ldd     dt_trash_lsn,pcr ;   read this disk)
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
                lbsr    dt_trash_scan     ; (finds it now)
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
dot_e           lbsr    dt_rdonly      
                orcc    #CC_C
                rts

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
                lda     dt_tr_n,pcr         ; taken: the next number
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
dtt_ok          lda     dt_trfull,pcr     ; the waste basket full
                bne     dtt_x
                inc     dt_trfull,pcr
                lbsr    dt_draw_trash
dtt_x           rts

; trash > put back, empty trash: what the Trash accessory is asked, and it run
; (dt_trash_go)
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
                lbra    dt_trash_go

;----------------------------------------------------------------------
; disk > eject (0.6): before the disk comes out. Refused while memory pages
; are kept in its swap file (they would be lost, or written to the next
; disk); else the window closes, the drive forgets the disk (its icon
; shows "?"), the drive stops, and the user is told it can come out.
;----------------------------------------------------------------------
act_eject       jsr     GotoFirstMenu
                lda     dt_cur_drive,pcr ; (2026-12-28) TIGER's own disk: with no
                cmpa    sysDrv          ;   MMU this program's code is read from
                bne     aej_1           ;   it as it is wanted
                tst     moohN
                lbeq    aej_no
aej_1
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
                lbsr    dt_keep_name       ; (its name: none, "?")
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
                lda     dt_cur_drive,pcr ; (0.740: "take it out of FD0: when
                sta     dt_mdrv,pcr     ;   it stops.", the device's name)
                leay    s_ej2,pcr
                leau    s_ej2b,pcr
                lbsr    dt_dmsg
                tfr     x,y
                leax    s_ej1,pcr
                bra     aej_say
aej_no          leax    s_ejn1,pcr
                leay    s_ejn2,pcr
aej_say         stx     <a2
                sty     <a3
                leax    dlg_eject,pcr
                stx     <r0
                jmp     DoDlgBox
