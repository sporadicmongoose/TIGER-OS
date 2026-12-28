; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
dt_fold_err     pshs    x
                leax    s_fe_full,pcr
                cmpx    #0
                ldd     ,s
                std     <a2
                puls    x
                leax    dlg_ferr,pcr
                stx     <r0
                jmp     DoDlgBox

; a file dropped on a folder in the window (or on the up-arrow box): moved
; into it (MoveFile). Z clear: it was not one
dt_drop_fold    lbsr    dt_my      ; the up-arrow box: the folder above
                cmpa    #15+11          ; (0.677: where the box is, as the
                blo     ddf_g           ;   deskTop's click on it: the folder
                cmpa    #15+20          ;   line, DT_WT+11..+20, x up to
                bhi     ddf_g           ;   DT_WL+13; it said 17-27, the
                lbsr    dt_mx      ;   title bar)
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
                std     dt_mv_to,pcr
                ldd     dt_mv_here,pcr
                jsr     SetCurDir
                bra     ddf_mv
ddf_g           lbsr    dt_slot_at           ; a slot with a folder, not itself
                bcs     ddf_no
                cmpa    dt_dg_slot,pcr
                beq     ddf_no
                lbsr    dt_slot_fidx
                leax    dt_ftype,pcr
                ldb     a,x
                cmpb    #FOLDER
                bne     ddf_no
                ldb     #17             ; its FD: FindFile on its name
                mul
                leax    dt_names,pcr
                leax    d,x
                lbsr    dt_nm_buf2
                leax    dt_name_buf2,pcr
                stx     <r6
                jsr     FindFile
                bcs     ddf_no
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     dt_mv_to,pcr
ddf_mv          lbsr    dt_get_selected_name ; the dragged one
                leax    dt_name_buf,pcr
                stx     <r6
                ldd     dt_mv_to,pcr
                jsr     MoveFile
                bcs     ddf_err
                lbsr    ado_go
                clra                    ; Z set: done
                rts
ddf_err         leax    dt_name_buf,pcr
                lbsr    dt_fold_err
                clra
                rts
ddf_no          lda     #1              ; Z clear
                rts

; X = a dt_names entry: into dt_name_buf2, zero-terminated
dt_nm_buf2      leay    dt_name_buf2,pcr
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
