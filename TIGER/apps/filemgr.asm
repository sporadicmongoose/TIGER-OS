; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; filemgr.asm - the File Manager: the deskTop's window, files and folders,
; a module of its own (2026-11-15; docs/desktop-split.md).
;
; The deskTop (the shell) loads it from System on first use (its own
; descriptor, the Kernal's md_load) and calls its routines through the
; export table below (apps/desktop/desktop.asm fm_call: B = the routine).
; For the length of a call the Kernal's appBase is this module's base, so
; its tables (dialog boxes and their strings) are offsets from mod_start,
; as a program's are. U = the window's record (docs/desktop-split.md);
; its pages go with the deskTop's (the Kernal's dt_evict: FM_H).
;
; Stage 1 (0.640): the gate and the first routines moved.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "version.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"    ; (appBase)
                include "fmsyms.inc"    ; (0.643) the deskTop's labels:
                                        ;   SHB+offset (tools/fmsyms.py)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     fm_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "File Manager"

fm_exports      fdb     fm_main

; fm_main: B = the routine (FM_* in apps/desktop/desktop.asm); A, X, Y, U
; as the routine takes them; it returns A, B, X, Y and the carry. appBase
; is this module's for the call (its tables are offsets from mod_start).
fm_main         pshs    d,x,y,u         ; (0.643) the deskTop's addresses
                ldd     FM_SB           ;   in this code put right, if the
                subd    fm_sb,pcr       ;   deskTop is not where they point
                beq     fmm_r           ;   (tools/fmlink.py: fm_rel)
                std     fm_dl,pcr       ; how far it moved
                leau    mod_start,pcr
                leax    fm_rel,pcr
fmm_l           ldd     ,x++            ; each place: an offset in this module
                beq     fmm_d
                leay    d,u
                ldd     ,y
                addd    fm_dl,pcr
                std     ,y
                bra     fmm_l
fmm_d           ldd     FM_SB
                std     fm_sb,pcr
fmm_r           lda     fm_desc         ; (its handle, for the Kernal's
                bmi     fmm_w           ;   dt_evict: $E0 up in the window;
                ora     #$40            ;   0.741: in the pool, bit 6 while it
fmm_w           sta     FM_H            ;   runs: not evicted then)
                puls    d,x,y,u
                pshs    d,x             ; (0.645: appBase stays the deskTop's:
                leax    fm_tab,pcr      ;   moved code uses the deskTop's tables;
                lslb                    ;   a routine with its own swaps it)
                ldd     b,x
                leax    mod_start,pcr
                leax    d,x
                stx     fm_t,pcr
                puls    d,x             ; (A as the caller gave it)
                jmp     [fm_t,pcr]
fm_ab           fdb     0
fm_t            fdb     0
fm_sb           fdb     0               ; the deskTop's address its words have
fm_dl           fdb     0

; the routines, by number
fm_tab          fdb     fm_dtinfo       ; 0 FM_DTINFO: geos > deskTop info
                fdb     av_set          ; 1 FM_AVSET: view > a view (A)
                fdb     dt_sort         ; 2 FM_SORT: the files in the view's order
                fdb     fm_paper        ; 3 FM_PAPER: the wallpaper over r2-r4 (A: it)
                fdb     dt_drop_fold    ; 4 FM_DT_DROP_FOLD (move)
                fdb     dt_fold_err     ; 5 FM_DT_FOLD_ERR (move)
                fdb     act_delete      ; 6 FM_ACT_DELETE (delete)
                fdb     dt_no_sel       ; 7 FM_DT_NO_SEL (delete)
                fdb     dt_rdonly       ; 8 FM_DT_RDONLY (delete)
                fdb     act_open        ; 9 FM_ACT_OPEN (open)
                fdb     ao_launch       ; 10 FM_AO_LAUNCH (open)
                fdb     fm_nop          ; 11 FM_NOP (0.659: loaded early)
                fdb     act_eject       ; 12 FM_ACT_EJECT (trash)
                fdb     act_empty       ; 13 FM_ACT_EMPTY (trash)
                fdb     act_putback     ; 14 FM_ACT_PUTBACK (trash)
                fdb     dt_open_trash   ; 15 FM_DT_OPEN_TRASH (trash)
                fdb     dt_trash_need   ; 16 FM_DT_TRASH_NEED (trash)
                fdb     dt_mk_das       ; 17 FM_DT_MK_DAS (appsdas)
                fdb     dt_mk_appls     ; 18 FM_DT_MK_APPLS (appsmenu)
                fdb     dt_sysapps      ; 19 FM_DT_SYSAPPS (appsmenu)
                fdb     fm_places       ; 20 FM_PLACES (places)

;----------------------------------------------------------------------
; FM_DTINFO: geos > deskTop info (from the deskTop, 0.640)
;----------------------------------------------------------------------
fm_dtinfo       ldx     appBase         ; (its own table: appBase this
                pshs    x               ;   module's while the box is up)
                leax    mod_start,pcr
                stx     appBase
                leax    dlg_dtinfo,pcr
                stx     <r0
                jsr     DoDlgBox
                puls    x
                stx     appBase
                rts
dlg_dtinfo      fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,0,8    ; (the title bar: 0.530)
                fdb     s_dti1
                fcb     DBTXTSTR,16,32
                fdb     s_dti2
                fcb     DBTXTSTR,16,46
                fdb     s_dti3
                fcb     OK,16,70
                fcb     0
s_dti1          fcn     "TIGER deskTop"
s_dti2          fcc     "TIGER "        ; (fits the box: the computer is
                VER_TIGER               ;   System Info's)
                fcc     ", Kernal "
                VER_KERNAL
                fcb     0
s_dti3          fcn     "GEOS-inspired"

; (0.659) nothing: the deskTop calls it first at entry, so the File
; Manager's pages follow the deskTop's and the pool's free pages stay in one
; run (the UI Library needs 17: a File Manager loaded later, between, split
; them - the window without its frame, 2026-11-17)
fm_nop          rts

                include "fm/sort.asm"   ; (0.645) the view and its sort
                include "fm/paper.asm"  ; (0.646) the wallpaper painted
                include "fm/move.asm" ; (0.650)
                include "fm/delete.asm" ; (0.651)
                include "fm/open.asm" ; (0.652)
                include "fm/trash.asm" ; (0.737)
                include "fm/appsdas.asm" ; (0.741)
                include "fm/appsmenu.asm" ; (0.741)
                include "fm/places.asm" ; (2026-12-28)
                include "fmrel.inc"     ; (0.643) last: tools/fmlink.py
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
