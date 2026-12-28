; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
act_delete      jsr     GotoFirstMenu
                lda     dt_selected,pcr
                cmpa    #$FF
                lbeq    dt_no_sel
                lbsr    dt_get_selected_name
                lda     dt_selected,pcr ; a program: the menus again after
                lbsr    dt_slot_fidx
                leax    dt_ftype,pcr
                lda     a,x
                cmpa    #APPLICATION
                beq     adt_p
                cmpa    #DESK_ACC
                bne     adt_np
adt_p           inc     dt_ap_dirty,pcr
adt_np          tst     dt_in_trash,pcr ; in the Trash: for good, asked first;
                bne     adt_good        ;   anywhere else: into the Trash
                lbsr    dt_to_trash    ;   (2026-11-07)
                bra     adt_ok
adt_good        lbsr    dt_prep_throw_msg ; (before: the box is fitted to it)
                leax    dlg_throw,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                bne     adt_done
                leax    dt_name_buf,pcr
                stx     <r0
                jsr     DeleteFile
                bcc     adt_ok
                lbsr    dt_rdonly       ; a read-only disk (RS-DOS): said
                beq     adt_done
                cmpx    #DIR_NOT_EMPTY  ; a folder with files: kept
                bne     adt_ok
                leax    dlg_notempty,pcr
                stx     <r0
                jmp     DoDlgBox
adt_ok          lda     #$FF
                sta     dt_selected,pcr
                lbsr    dt_load_files
                lbsr    dt_draw_footer
                lbsr    dt_redraw_canvas
adt_done        rts

; X = an error: WR_PR_ON (a disk TIGER can only read, as RS-DOS for now)
; is said, Z set; anything else: Z clear, X kept
dt_rdonly       cmpx    #WR_PR_ON
                bne     drd_x
                pshs    x
                leax    dlg_rdonly,pcr
                stx     <r0
                jsr     DoDlgBox
                puls    x
                clra                    ; Z set
drd_x           rts


dt_no_sel       leax    dlg_nosel,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

; Dialog box definitions


dt_prep_throw_msg
                leax    dt_throw_msg,pcr
                leay    s_throw_pre,pcr
dpt_lp1         lda     ,y+
                beq     dpt_nm
                sta     ,x+
                bra     dpt_lp1
dpt_nm          leay    dt_name_buf,pcr
dpt_lp2         lda     ,y+
                beq     dpt_suf
                sta     ,x+
                bra     dpt_lp2
dpt_suf         lda     #'"
                sta     ,x+
                lda     #'?
                sta     ,x+
                clr     ,x+
                rts

