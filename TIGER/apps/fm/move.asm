; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
dt_fold_err     pshs    x
                ldx     #s_fe_full     
                cmpx    #0
                ldd     ,s
                std     <a2
                puls    x
                ldx     #dlg_ferr      
                stx     <r0
                jmp     DoDlgBox

; a file dropped on a folder in the window (or on the up-arrow box): moved
; into it (MoveFile). Z clear: it was not one
dt_drop_fold    lda     <mouseYPos      ; the up-arrow box: the folder above
                cmpa    #15+11          ; (0.677: where the box is, as the
                blo     ddf_g           ;   deskTop's click on it: the folder
                cmpa    #15+20          ;   line, DT_WT+11..+20, x up to
                bhi     ddf_g           ;   DT_WL+13; it said 17-27, the
                ldd     <mouseXPos      ;   title bar)
                cmpd    #DT_WL+13
                bhi     ddf_no
                jsr     GetCurDir       ; (at the top: nowhere)
                pshs    y
                cmpd    ,s++
                beq     ddf_no
                ldd     #$FFFF          ; the parent: its FD from ".." -
                jsr     SetCurDir       ;   in and out again for it
                bcs     ddf_no
                jsr     GetCurDir
                std     dt_mv_to       
                ldd     dt_mv_here     
                jsr     SetCurDir
                bra     ddf_mv
ddf_g           jsr     dt_slot_at           ; a slot with a folder, not itself
                bcs     ddf_no
                cmpa    dt_dg_slot     
                beq     ddf_no
                jsr     dt_slot_fidx   
                ldx     #dt_ftype      
                ldb     a,x
                cmpb    #FOLDER
                bne     ddf_no
                ldb     #17             ; its FD: FindFile on its name
                mul
                ldx     #dt_names      
                leax    d,x
                lbsr    dt_nm_buf2
                ldx     #dt_name_buf2  
                stx     <r6
                jsr     FindFile
                bcs     ddf_no
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     dt_mv_to       
ddf_mv          jsr     dt_get_selected_name ; the dragged one
                ldx     #dt_name_buf   
                stx     <r6
                ldd     dt_mv_to       
                jsr     MoveFile
                bcs     ddf_err
                jsr     ado_go         
                clra                    ; Z set: done
                rts
ddf_err         ldx     #dt_name_buf   
                lbsr    dt_fold_err
                clra
                rts
ddf_no          lda     #1              ; Z clear
                rts

; X = a dt_names entry: into dt_name_buf2, zero-terminated
dt_nm_buf2      ldy     #dt_name_buf2  
                ldb     #16
dnb_l           lda     ,x+             ; (0.677: the loop, left behind in the
                beq     dnb_e           ;   deskTop when this moved in 0.650:
                cmpa    #$A0            ;   the routine fell into act_delete,
                beq     dnb_e           ;   so a file dropped on a folder went
                sta     ,y+             ;   to the Trash)
                decb
                bne     dnb_l
dnb_e           clr     ,y
                rts
