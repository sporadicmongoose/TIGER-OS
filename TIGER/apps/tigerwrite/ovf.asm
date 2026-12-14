; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; overlay F (TigerWRITE 0.036; item 4): the font menu,
; built as it opens (DYN_SUB_MENU): "system", then the fonts on the disk
; (FN_LIST); each a submenu of its point sizes, read from its file as it
; opens (FN_SIZES). A size chosen: overlay G applies it (ap_*). The menus'
; text is here, so F stays in while they are open (only F's own routines
; run from them).
;----------------------------------------------------------------------
o_gw_fmenu      leax    fm_nm,pcr
                leau    fm_id,pcr
                FONT    FN_LIST
                pshs    a,cc
                lbsr    fm_vl
                puls    a,cc
                bcc     fmu_1
                clra
fmu_1           cmpa    #FN_F
                bls     fmu_2
                lda     #FN_F
fmu_2           sta     fm_n,pcr
                inca                    ; and "system"
                pshs    a
                ora     #VERTICAL
                sta     fm_menu+6,pcr
                puls    a
                ldb     #11
                mul
                addb    #12
                stb     fm_menu+1,pcr
                leax    fm_menu,pcr
                stx     <r0
                rts
; a font pointed at (A = its item, 1..): its sizes' menu
o_gw_fsize      lda     ov_arg,pcr
                deca
                sta     fm_cur,pcr
                lsla
                leax    fm_id,pcr
                ldd     a,x
                std     fm_cid,pcr
                leax    fm_sz,pcr
                FONT    FN_SIZES
                pshs    a,cc
                lbsr    fm_vl
                puls    a,cc
                bcc     fsz_1
                clra
fsz_1           cmpa    #8
                bls     fsz_2
                lda     #8
fsz_2           sta     fm_zn,pcr
                bne     fsz_3
                inca                    ; (none: one item, "-")
fsz_3           pshs    a
                ora     #VERTICAL
                sta     fs_menu+6,pcr
                lda     fm_cur,pcr      ; beside its font's row
                inca
                ldb     #11
                mul
                addb    #12
                stb     fs_menu,pcr
                puls    a
                pshs    b
                ldb     #11
                mul
                addb    ,s+
                stb     fs_menu+1,pcr
                leau    fm_zs,pcr       ; the sizes as text, "nn",0, 4 apart
                ldd     #$2D00          ; (none: "-")
                std     ,u
                leay    fm_sz,pcr
                ldb     fm_zn,pcr
                beq     fsz_x
fsz_l           pshs    b,u
                lda     ,y+
                clrb
fsz_t           cmpa    #10
                blo     fsz_u
                suba    #10
                incb
                bra     fsz_t
fsz_u           tstb
                beq     fsz_1d
                addb    #'0'
                stb     ,u+
fsz_1d          adda    #'0'
                sta     ,u+
                clr     ,u
                puls    b,u
                leau    4,u
                decb
                bne     fsz_l
fsz_x           leax    fs_menu,pcr
                stx     <r0
                rts
; a size chosen (A = its item): that font and size
o_gw_fpick      lda     ov_arg,pcr
                cmpa    fm_zn,pcr
                bhs     fpk_x
                leax    fm_sz,pcr
                ldb     a,x
                clra
                addd    fm_cid,pcr
                std     ap_fid,pcr
fpk_go          clr     ap_op,pcr
                inc     ap_pend,pcr     ; (applied from gw_tick, out of the
                jmp     GotoFirstMenu   ;   menus: G is read over F, where
                                        ;   they are)
fpk_x           jmp     GotoFirstMenu
o_gw_fsys       ldd     #9              ; the system font
                std     ap_fid,pcr
                bra     fpk_go
; (reading a font's file closes the document's record file: noted)
fm_vl           tst     f_vlir_open
                bne     fvl_x
                clr     gw_vl,pcr
fvl_x           rts

fm_menu         fcb     12,23
                fdb     GW_FONT_L,GW_FONT_L+100
                fcb     VERTICAL|1
                fdb     fm_sys
                fcb     MENU_ACTION
                fdb     gw_fsys
                fdb     fm_nm+0
                fcb     DYN_SUB_MENU
                fdb     gw_fsize
                fdb     fm_nm+17
                fcb     DYN_SUB_MENU
                fdb     gw_fsize
                fdb     fm_nm+34
                fcb     DYN_SUB_MENU
                fdb     gw_fsize
                fdb     fm_nm+51
                fcb     DYN_SUB_MENU
                fdb     gw_fsize
                fdb     fm_nm+68
                fcb     DYN_SUB_MENU
                fdb     gw_fsize
                fdb     fm_nm+85
                fcb     DYN_SUB_MENU
                fdb     gw_fsize
                fdb     fm_nm+102
                fcb     DYN_SUB_MENU
                fdb     gw_fsize
                fdb     fm_nm+119
                fcb     DYN_SUB_MENU
                fdb     gw_fsize
fs_menu         fcb     12,23
                fdb     GW_FONT_L+101,GW_FONT_L+126
                fcb     VERTICAL|1
                fdb     fm_zs+0
                fcb     MENU_ACTION
                fdb     gw_fpick
                fdb     fm_zs+4
                fcb     MENU_ACTION
                fdb     gw_fpick
                fdb     fm_zs+8
                fcb     MENU_ACTION
                fdb     gw_fpick
                fdb     fm_zs+12
                fcb     MENU_ACTION
                fdb     gw_fpick
                fdb     fm_zs+16
                fcb     MENU_ACTION
                fdb     gw_fpick
                fdb     fm_zs+20
                fcb     MENU_ACTION
                fdb     gw_fpick
                fdb     fm_zs+24
                fcb     MENU_ACTION
                fdb     gw_fpick
                fdb     fm_zs+28
                fcb     MENU_ACTION
                fdb     gw_fpick
fm_sys          fcn     "system"
fm_nm           rmb     FN_F*17
fm_id           rmb     FN_F*2
fm_n            fcb     0
fm_cur          fcb     0
fm_cid          fdb     0
fm_zn           fcb     0
fm_sz           rmb     16
fm_zs           fcc     "-"
                rmb     8*4-1
