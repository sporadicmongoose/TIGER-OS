; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; X = why dt_name_buf's file could not be moved, deleted ...: ErrorBox says it
; (2026-12-28; it was "the name is in use, or the disk is full" for all)
dt_ferr         leay    dt_name_buf,pcr
                jmp     ErrorBox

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
                ldx     #dt_name_buf2
                stx     <r6
                jsr     FindFile
                bcs     ddf_no
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     dt_mv_to,pcr
ddf_mv          lbsr    dt_get_selected_name ; the dragged one
                bsr     dt_nmu
                stx     <r6
                ldd     dt_mv_to,pcr
                jsr     MoveFile
                bcs     ddf_err
                lbsr    ado_go
                clra                    ; Z set: done
                rts
ddf_err         lbsr    dt_ferr
                clra
                rts
ddf_no          lda     #1              ; Z clear
                rts

; dt_name_buf's name into utilName (dt_nmu), or Y -> X (Y used)
dt_nmu          ldy     #utilName
dt_nmy          leax    dt_name_buf,pcr
                pshs    y
dnu_l           lda     ,x+
                sta     ,y+
                bne     dnu_l
                puls    x,pc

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
