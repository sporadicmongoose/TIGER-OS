; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
dt_trash_need   ldd     dt_trash_lsn   
                bne     dtn_ok
                jsr     dt_trash_scan   ; (not looked for yet: no window has
                ldd     dt_trash_lsn    ;   read this disk)
                bne     dtn_ok
                jsr     GetCurDir
                std     dt_ts_cd       
                ldd     #0
                jsr     SetCurDir
                bcs     dtn_e
                ldx     #s_dt_dtrash   
                stx     <r0
                jsr     MakeDir
                pshs    cc,x
                ldd     dt_ts_cd       
                jsr     SetCurDir
                puls    cc,x
                bcs     dtn_e
                jsr     dt_trash_scan     ; (finds it now)
                ldd     dt_trash_lsn   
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
                ldx     #s_dt_trash    
                jsr     dt_path_push   
                lda     dt_cur_drive   
                sta     DT_PATHD
                andcc   #~CC_C          ; (0.737: the deskTop opens the window
                rts                     ;   once this module is let go)
dot_e           lbsr    dt_rdonly      
                orcc    #CC_C
                rts

; dt_to_trash: the file in dt_name_buf into the Trash (file > delete, or
; dropped on the waste basket). A name already in the Trash: this one
; becomes "name 2" ... "name 9" first.
dt_to_trash     lbsr    dt_trash_need
                lbcs    dtt_e
                std     dt_mv_to       
                ldx     #dt_name_buf    ; (the name as it is now)
                ldy     #dt_name_buf2  
dtt_cp          lda     ,x+
                sta     ,y+
                bne     dtt_cp
                lda     #'2
                sta     dt_tr_n        
dtt_mv          ldx     #dt_name_buf2  
                stx     <r6
                ldd     dt_mv_to       
                jsr     MoveFile
                bcc     dtt_ok
                cmpx    #NAME_EXISTS
                bne     dtt_back
                lda     dt_tr_n             ; taken: the next number
                cmpa    #'9
                bhi     dtt_back
                ldx     #dt_name_buf    ; "name n" (the name cut to 14)
                ldy     #nm_buf        
                ldb     #14
dtt_c2          lda     ,x+
                beq     dtt_c3
                sta     ,y+
                decb
                bne     dtt_c2
dtt_c3          lda     #$20
                sta     ,y+
                lda     dt_tr_n        
                sta     ,y+
                clr     ,y
                inc     dt_tr_n        
                ldx     #dt_name_buf2   ; renamed (from what it is now)
                stx     <r6
                ldx     #nm_buf        
                stx     <r0
                jsr     RenameFile
                bcs     dtt_mv0         ; (that name here too: the next)
                ldx     #nm_buf        
                ldy     #dt_name_buf2  
dtt_c4          lda     ,x+
                sta     ,y+
                bne     dtt_c4
                bra     dtt_mv
dtt_mv0         lda     dt_tr_n        
                cmpa    #'9
                bls     dtt_mv
dtt_back        pshs    x               ; could not: its own name back
                ldx     #dt_name_buf2  
                stx     <r6
                ldx     #dt_name_buf   
                stx     <r0
                jsr     RenameFile
                puls    x
dtt_e           lbsr    dt_rdonly      
                beq     dtt_x
                ldx     #dt_name_buf   
                lbra    dt_fold_err    
dtt_ok          lda     dt_trfull         ; the waste basket full
                bne     dtt_x
                inc     dt_trfull      
                jsr     dt_draw_trash  
dtt_x           rts

; trash > put back, empty trash: what the Trash accessory is asked (the
; deskTop runs it: dt_trash_call)
act_putback     jsr     GotoFirstMenu
                tst     dt_in_trash     ; (its shortcut outside the Trash:
                lbeq    dtt_x           ;   nothing)
                lda     dt_selected    
                cmpa    #$FF
                lbeq    dt_no_sel
                jsr     dt_get_selected_name
                ldx     #dt_name_buf   
                ldy     #utilName
apb_c           lda     ,x+
                sta     ,y+
                bne     apb_c
                lda     #TR_PUTBACK
                bra     dt_trash_acc
act_empty       jsr     GotoFirstMenu
                lda     #TR_EMPTY
dt_trash_acc    sta     utilCmd
                ldd     dt_trash_lsn    ; (where it is)
                std     trashLsn
                inc     dt_trgo         ; (run by the deskTop once this
                rts                     ;   module is let go: it frees it)

;----------------------------------------------------------------------
; disk > eject (0.6): before the disk comes out. Refused while memory pages
; are kept in its swap file (they would be lost, or written to the next
; disk); else the window closes, the drive forgets the disk (its icon
; shows "?"), the drive stops, and the user is told it can come out.
;----------------------------------------------------------------------
act_eject       jsr     GotoFirstMenu
                jsr     VMInfo          ; X = the pool table (8 bytes a drive:
                ldb     moohN           ;   drive, ID, LSN, slots, ...): B =
                lda     dt_cur_drive    ;  this drive's first slot, after the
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
aej_ok          tst     dt_win_open     ; free to go: the window closed,
                beq     aej_w           ;   the disk forgotten
                jsr     dt_close_win   
aej_w           orcc    #CC_C
                jsr     dt_keep_name       ; (its name: none, "?")
                clr     dt_loaded      
                ldd     #$FFFF          ; (another disk: the menus, the Trash)
                std     dt_ap_id       
                ldd     #0
                std     dt_trash_lsn   
                tst     dt_trfull      
                beq     aej_d
                clr     dt_trfull      
                jsr     dt_draw_trash  
aej_d           jsr     dt_draw_drives 
                jsr     DoneWithIO      ; (the drive stops)
                lda     dt_cur_drive    ; (0.740: "take it out of FD0: when
                sta     dt_mdrv         ;   it stops.", the device's name)
                ldy     #s_ej2
                ldu     #s_ej2b
                jsr     dt_dmsg
                tfr     x,y
                ldx     #s_ej1
                bra     aej_say
aej_no          ldx     #s_ejn1        
                ldy     #s_ejn2        
aej_say         stx     <a2
                sty     <a3
                ldx     #dlg_eject     
                stx     <r0
                jmp     DoDlgBox
