; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; clip.asm - cut, copy and paste of a file or a folder in the deskTop's
; window (2026-12-29; docs/clipboard.md, CBK_FILES). What was cut or copied is
; kept here (dt_cb) and put on the clipboard: there it is found again when the
; deskTop was let go for a program. With no MMU the clipboard is not asked: it
; has no room beside the deskTop, and trying moves the Display Manager to where
; the UI Library's pages in a row were (windows without frames). There a cut or
; copy lasts until the deskTop is let go, or something else is copied.
;
; Nothing happens to the file before it is pasted, into the folder of the
; window in front:
;   the folder it is in     a copy: "copy of ..." (File Name); a cut: taken back
;   another, same drive     cut: MoveFile; a copy: File Copy
;   another drive           File Copy; it deletes the cut file once its copy
;                           is whole
;----------------------------------------------------------------------
dt_cb           fcb     0               ; 0 copied, 1 cut
dt_cb_dv        fcb     0               ; its drive
dt_cb_d0        fcb     0               ; its folder (24 bits, for later)
dt_cb_dir       fdb     0
dt_cb_nm        zmb     17              ; its name (empty: nothing to paste)
dt_cb_e         fcb     0               ; (no more files)
DT_CB_LEN       equ     *-dt_cb
dt_cbs          fdb     0               ; cbSeq, as dt_cb was last like it

act_copy        clrb
                bra     acu_1
act_cut         ldb     #1
acu_1           pshs    b
                jsr     GotoFirstMenu
                puls    b
                lda     dt_selected,pcr
                cmpa    #$FF
                lbeq    dt_no_sel
                pshs    b
                lbsr    dt_get_selected_name
                puls    b
                stb     dt_cb,pcr
                lda     dt_cur_drive,pcr
                sta     dt_cb_dv,pcr
                jsr     GetCurDir
                std     dt_cb_dir,pcr
                leax    dt_name_buf,pcr
                leay    dt_cb_nm,pcr
acu_2           lda     ,x+
                sta     ,y+
                bne     acu_2
                clr     ,y              ; (the list's end)
                tst     moohN
                beq     dt_cb_new
                lda     #CBK_FILES
                leax    dt_cb,pcr
                ldy     #DT_CB_LEN
                lbsr    clip_put        ; (no room: it is kept here)
dt_cb_new       ldd     cbSeq
                std     dt_cbs,pcr
                lbra    dt_redraw_canvas ; (a cut icon is grey, one before it
                                        ;   no more)

; the clipboard changed: files on it?
dt_cb_read      clr     dt_cb_nm,pcr
                clr     dt_cb,pcr
                tst     moohN
                beq     dcr_1
                lda     #CBK_FILES
                leax    dt_cb,pcr
                ldy     #DT_CB_LEN
                lbsr    clip_get
                bcs     dcr_0
                cmpd    #7              ; (the shortest: a name of 1)
                bhs     dcr_1
dcr_0           clr     dt_cb_nm,pcr
                clr     dt_cb,pcr
dcr_1           clr     dt_cb_nm+16,pcr
                tst     dt_win_open,pcr
                bne     dt_cb_new
                ldd     cbSeq
                std     dt_cbs,pcr
                rts

; BREAK: a cut taken back
act_uncut       tst     dt_cb,pcr
                beq     auc_x
                bsr     dt_cb_clr
                lbra    dt_redraw_canvas
auc_x           rts
dt_cb_clr       clr     dt_cb,pcr
                clr     dt_cb_nm,pcr
                tst     moohN           ; (never on the clipboard)
                beq     auc_x
                clrb
                ldx     #0
                CLIP    CB_CLEAR
                ldd     cbSeq
                std     dt_cbs,pcr
                rts

; the slot being drawn (its name in dt_name_buf, r2-r4 round its icon): grey if
; it is the file that was cut
dt_cut_grey     tst     dt_cb,pcr
                beq     auc_x
                lda     dt_cur_drive,pcr
                cmpa    dt_cb_dv,pcr
                bne     auc_x
                jsr     GetCurDir
                cmpd    dt_cb_dir,pcr
                bne     auc_x
                leax    dt_name_buf,pcr
                leay    dt_cb_nm,pcr
dcg_l           lda     ,x+
                cmpa    ,y+
                bne     auc_x
                tsta
                bne     dcg_l
                lda     #TDS_GREY
                jmp     TigerDraw

act_paste       jsr     GotoFirstMenu
                tst     dt_cb_nm,pcr
                beq     apa_x
                tst     dt_win_open,pcr
                beq     apa_x
                tst     dt_in_trash,pcr
                bne     apa_x
                leax    dt_cb_nm,pcr
                ldy     #utilName
apa_1           lda     ,x+
                sta     ,y+
                bne     apa_1
                jsr     GetCurDir       ; the folder it goes to
                std     trashLsn
                ldb     dt_cb_dv,pcr
                cmpb    dt_cur_drive,pcr
                bne     apa_fc
                ldd     dt_cb_dir,pcr
                cmpd    trashLsn
                bne     apa_2
                tst     dt_cb,pcr       ; where it is already
                lbne    act_uncut
                lda     #FN_COPYOF
                lbra    dt_name_acc
apa_x           rts
apa_2           tst     dt_cb,pcr
                beq     apa_fc
                jsr     SetCurDir       ; moved: from its folder
                bcs     apa_e
                ldx     #utilName
                stx     <r6
                ldd     trashLsn
                jsr     MoveFile
apa_e           pshs    cc,x
                ldd     trashLsn        ; (the window's folder again)
                jsr     SetCurDir
                puls    cc,x
                bcs     apa_err
                lbsr    dt_cb_clr
                inc     dt_ap_dirty,pcr ; (it may be a program)
                lda     #$FF
                sta     dt_selected,pcr
                lbra    ado_go
apa_err         ldy     #utilName
                jmp     ErrorBox
; File Copy: utilCmd 1 to copy, 2 to move; utilDest the drive it comes from,
; whose folder is the one it is in; trashLsn the folder it goes to
apa_fc          lda     dt_cb,pcr
                inca
                sta     utilCmd
                lda     dt_cb_dv,pcr
                sta     utilDest
                jsr     SetDevice
                jsr     OpenDisk
                bcs     apa_fe
                ldd     dt_cb_dir,pcr
                jsr     SetCurDir
                bcs     apa_fe
                leax    s_dt_fcopy,pcr
                ldb     #1
                lbsr    dt_run_sys      ; (back here: it could not start)
                bra     apa_fb
apa_fe          pshs    x
                bsr     apa_fb
                puls    x
                bra     apa_err
apa_fb          clr     utilCmd
                lda     dt_cur_drive,pcr
                jsr     SetDevice
                ldd     trashLsn
                jmp     SetCurDir
FN_COPYOF       equ     4               ; (apps/fname.asm)

                include "../clipstub.asm"
