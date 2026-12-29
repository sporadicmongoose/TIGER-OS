; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; commander.asm - Commander (Norton/Midnight Commander work-a-like)
;                 for TIGER
;
; Runs in a bordered window (like TigerWRITE) with 62 columns total
; width in 4px TIGER 4 mode (30 + 2 + 30) or 40-column system font:
;   - Dual file panes (Left & Right), each independently browsable
;     across drives A:-D: and subdirectories
;   - Multi-file tagging (Space/Insert/A/U)
;   - Multi-file Copy (C) and Move (M) between drives via RBF ReadLSN/
;     WriteLSN, plus Delete (D/Del)
;   - Mouse + keyboard navigation (Tab, Arrows, Enter, 1-4, W, Q/Esc)
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "devtab.inc"    ; (0.740) sname.inc
                include "iolib.inc"     ; (2026-12-23) IO_DEVINFO: volume names

SCR_W           equ     256
SCR_H           equ     192
MB_H            equ     13

WIN_Y0          equ     13
WIN_Y1          equ     190
TTL_Y0          equ     14
TTL_Y1          equ     23
HDR_Y           equ     25
DIV1_Y          equ     35
LIST_Y          equ     37
ROW_H           equ     10
LIST_ROWS       equ     14              ; 14 * 10 = 140 px (37..176)
DIV2_Y          equ     178
FOOT_Y          equ     180

LP_X0           equ     4
LP_X1           equ     124
DIV_X           equ     127
RP_X0           equ     132
RP_X1           equ     251

MAX_FILES       equ     48
FD_SIZ          equ     9
FD_SEG          equ     $10
NSEG            equ     48
COPY_SECS       equ     8               ; 8 * 256 = 2 KB copy buffer

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     cmd_start
                fdb     ws_end-mod_end
mod_name        fcs     "Commander"

;----------------------------------------------------------------------
; Startup & Main Entry
;----------------------------------------------------------------------
cmd_start       lbsr    cm_names        ; (0.740) the drive menus' names
cm_go           jsr     UseSystemFont
                lda     #$C0
                sta     <dispBufferOn

                lbsr    ws_init

                ; Clear top bar & draw TigerWRITE-style bordered window
                clra
                jsr     SetPattern
                clr     <r2L
                lda     #SCR_H-1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     Rectangle

                lbsr    draw_frame

                leax    cmd_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu

                ; (2026-12-23) the disk devices, as many as there are:
                ; the left pane on the first, the right on the second (or
                ; the first again if there is only one)
                lbsr    dv_scan
                lda     d_unit,pcr
                sta     p_drive+0,pcr
                ldb     d_cnt,pcr
                cmpb    #2
                blo     cs_rdrv
                lda     d_unit+1,pcr
cs_rdrv         sta     p_drive+1,pcr
                clr     p_dir+0,pcr
                clr     p_dir+1,pcr
                clr     p_dir+2,pcr
                clr     p_dir+3,pcr

                clra
                lbsr    load_pane
                lda     #1
                lbsr    load_pane
                lbsr    draw_all

                leax    cmd_click,pcr
                stx     otherPressVec
                leax    cmd_key,pcr
                stx     keyVector

                jmp     MainLoop

ws_init         leax    ws_start,pcr
                ldd     #ws_end-ws_start
wsi_l           clr     ,x+
                subd    #1
                bne     wsi_l
                lda     #1
                sta     wide_mode,pcr   ; default 62-column mode (TIGER 4)
                rts

;----------------------------------------------------------------------
; Menu Tables & Handlers
;----------------------------------------------------------------------
cmd_menu        fcb     0,12
                fdb     0,105
                fcb     HORIZONTAL|5
                fdb     mt_tiger
                fcb     SUB_MENU
                fdb     m_tiger
                fdb     mt_file
                fcb     SUB_MENU
                fdb     m_file
                fdb     mt_left
                fcb     SUB_MENU
                fdb     m_left
                fdb     mt_right
                fcb     SUB_MENU
                fdb     m_right
                fdb     mt_view
                fcb     SUB_MENU
                fdb     m_view

m_tiger         fcb     12,34
                fdb     0,85
                fcb     VERTICAL|2
                fdb     mi_about
                fcb     MENU_ACTION
                fdb     act_about
                fdb     mi_help
                fcb     MENU_ACTION
                fdb     act_help

m_file          fcb     12,78
                fdb     16,90
                fcb     VERTICAL|6
                fdb     mi_copy
                fcb     MENU_ACTION
                fdb     act_copy
                fdb     mi_move
                fcb     MENU_ACTION
                fdb     act_move
                fdb     mi_del
                fcb     MENU_ACTION
                fdb     act_del
                fdb     mi_tagall
                fcb     MENU_ACTION
                fdb     act_tagall
                fdb     mi_untag
                fcb     MENU_ACTION
                fdb     act_untag
                fdb     mi_quit
                fcb     MENU_ACTION
                fdb     act_quit

m_left          fcb     12,67
                fdb     35,85
                fcb     VERTICAL|5
                fdb     mi_drva
                fcb     MENU_ACTION
                fdb     act_la
                fdb     mi_drvb
                fcb     MENU_ACTION
                fdb     act_lb
                fdb     mi_drvc
                fcb     MENU_ACTION
                fdb     act_lc
                fdb     mi_drvd
                fcb     MENU_ACTION
                fdb     act_ld
                fdb     mi_updir
                fcb     MENU_ACTION
                fdb     act_lup

m_right         fcb     12,67
                fdb     55,105
                fcb     VERTICAL|5
                fdb     mi_drva
                fcb     MENU_ACTION
                fdb     act_ra
                fdb     mi_drvb         ; (0.740: was fcb, the menu misread)
                fcb     MENU_ACTION
                fdb     act_rb
                fdb     mi_drvc
                fcb     MENU_ACTION
                fdb     act_rc
                fdb     mi_drvd
                fcb     MENU_ACTION
                fdb     act_rd
                fdb     mi_updir
                fcb     MENU_ACTION
                fdb     act_rup

m_view          fcb     12,34
                fdb     80,153
                fcb     VERTICAL|2
                fdb     mi_w62
                fcb     MENU_ACTION
                fdb     act_w62
                fdb     mi_w40
                fcb     MENU_ACTION
                fdb     act_w40

mt_tiger        fcb     127,0
mt_file         fcn     "file"
mt_left         fcn     "left"
mt_right        fcn     "right"
mt_view         fcn     "view"
mi_about        fcn     "About Commander"
mi_help         fcn     "Help"
mi_copy         fcn     "Copy Selected"
mi_move         fcn     "Move Selected"
mi_del          fcn     "Delete Selected"
mi_tagall       fcn     "Tag All"
mi_untag        fcn     "Untag All"
mi_quit         fcn     "Quit"
mi_drva         zmb     8               ; (0.740: each drive's device name,
mi_drvb         zmb     8               ;   "FD0:", cm_names at the start)
mi_drvc         zmb     8
mi_drvd         zmb     8
mi_updir        fcn     "Parent Dir"
mi_w62          fcn     "Width 62 (4px)"
mi_w40          fcn     "Width 40 (8px)"

act_about       jsr     GotoFirstMenu
                leax    s_about1,pcr
                stx     <r5
                leax    s_about2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_help        jsr     GotoFirstMenu
                leax    s_help1,pcr
                stx     <r5
                leax    s_help2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_copy        jsr     GotoFirstMenu
                lbra    do_copy_sel

act_move        jsr     GotoFirstMenu
                lbra    do_move_sel

act_del         jsr     GotoFirstMenu
                lbra    do_del_sel

act_tagall      jsr     GotoFirstMenu
                lbra    do_tag_all

act_untag       jsr     GotoFirstMenu
                lbra    do_untag_all

act_quit        jsr     GotoFirstMenu
                jmp     EnterDeskTop

act_la          clrb
                bra     act_ldrv
act_lb          ldb     #1
                bra     act_ldrv
act_lc          ldb     #2
                bra     act_ldrv
act_ld          ldb     #3
act_ldrv        jsr     GotoFirstMenu
                clra
                lbra    set_pane_drv

act_ra          clrb
                bra     act_rdrv
act_rb          ldb     #1
                bra     act_rdrv
act_rc          ldb     #2
                bra     act_rdrv
act_rd          ldb     #3
act_rdrv        jsr     GotoFirstMenu
                lda     #1
                lbra    set_pane_drv

act_lup         jsr     GotoFirstMenu
                clra
                lbra    pane_parent

act_rup         jsr     GotoFirstMenu
                lda     #1
                lbra    pane_parent

act_w62         jsr     GotoFirstMenu
                lda     #1
                sta     wide_mode,pcr
                lbra    draw_all

act_w40         jsr     GotoFirstMenu
                clr     wide_mode,pcr
                lbra    draw_all

dlg_two         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,24,r5
                fcb     DBVARSTR,12,40,r6
                fcb     OK,2,72
                fcb     0

dlg_yesno       fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,24,r5
                fcb     DBVARSTR,12,40,r6
                fcb     YES,2,72
                fcb     NO,16,72
                fcb     0

;----------------------------------------------------------------------
; Window Frame (TigerWRITE style, 62-col interior x=4..251)
;----------------------------------------------------------------------
draw_frame      jsr     TempHideMouse
                clra
                jsr     SetPattern
                lda     #WIN_Y0
                sta     <r2L
                lda     #WIN_Y1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle

                ; Black title bar
                lda     #1
                jsr     SetPattern
                lda     #TTL_Y0
                sta     <r2L
                lda     #TTL_Y1
                sta     <r2H
                ldd     #1
                std     <r3
                ldd     #SCR_W-2
                std     <r4
                jsr     Rectangle

                jsr     UseSystemFont
                leax    s_title,pcr
                stx     <r0
                ldd     #8
                std     <r11
                lda     #TTL_Y0+7
                sta     <r1H
                lda     #SET_REVERSE
                sta     <currentMode
                jsr     PutString
                clr     <currentMode

                ; Horizontal & vertical dividers
                lda     #1
                jsr     SetPattern
                lda     #DIV1_Y
                sta     <r2L
                sta     <r2H
                ldd     #1
                std     <r3
                ldd     #SCR_W-2
                std     <r4
                jsr     Rectangle

                lda     #DIV2_Y
                sta     <r2L
                sta     <r2H
                jsr     Rectangle

                lda     #TTL_Y1+1
                sta     <r2L
                lda     #DIV2_Y-1
                sta     <r2H
                ldd     #DIV_X
                std     <r3
                ldd     #DIV_X+1
                std     <r4
                jsr     Rectangle
                clra
                jmp     SetPattern

;----------------------------------------------------------------------
; Pane Drive / Directory Loading (A = pane 0 or 1)
;----------------------------------------------------------------------
; Switch pane A to the B-th disk device (0 ..; dv_scan's list)
set_pane_drv    cmpb    d_cnt,pcr
                bhs     spd_x
                leax    d_unit,pcr
                ldb     b,x
                pshs    a
                leax    p_drive,pcr
                stb     a,x
                lsla
                leax    p_dir,pcr
                clr     a,x
                inca
                clr     a,x             ; root dir (LSN 0)
                puls    a
                lbsr    load_pane
                lbra    draw_all
spd_x           rts

pane_parent     pshs    a
                lsla
                leax    p_dir,pcr
                ldd     a,x
                beq     pp_x
                clr     a,x
                inca
                clr     a,x
                puls    a
                lbsr    load_pane
                lbra    draw_all
pp_x            puls    a,pc

; Load directory of pane A into its tables
load_pane       sta     tmp_pane,pcr
                leax    p_drive,pcr
                lda     a,x
                jsr     SetDevice
                lbcs    lp_err
                jsr     OpenDisk
                lbcs    lp_err

                ; Set current dir for this pane
                lda     tmp_pane,pcr
                lsla
                leax    p_dir,pcr
                ldd     a,x
                jsr     SetCurDir
                lbcs    lp_err

                ; The volume's name: (2026-12-23) from its device
                ; (IO_DEVINFO), not a four-drive table; without the device
                ; table, from the Kernal's DrACurDkNm as before
                leay    p_vol,pcr
                lda     tmp_pane,pcr
                ldb     #18
                mul
                leay    d,y
                leax    p_drive,pcr
                lda     tmp_pane,pcr
                ldb     a,x
                lbsr    dv_idx
                leax    d_dev,pcr
                lda     b,x
                cmpa    #$FF
                beq     lp_leg
                pshs    y,u
                leas    -34,s           ; (2026-12-29: its volume's name copied
                leau    ,s              ;   here: Y's memory is gone after, on a
                IO      IO_DEVINFO      ;   MOOH or Color Computer 3, and U was
                leax    ,s              ;   anything)
                ldy     34,s
                bcs     lp_none
                ldb     #16
lp_vcp          lda     ,x+
                sta     ,y+
                beq     lp_vcx
                decb
                bne     lp_vcp
lp_none         clr     ,y
lp_vcx          leas    36,s
                puls    u
                bra     lp_vdn
lp_leg          lda     #18             ; (no device table: the unit's
                mul                     ;   DrACurDkNm entry; B = the unit)
                ldx     #DrACurDkNm
                leax    d,x
                ldb     #18
lp_vlg          lda     ,x+
                sta     ,y+
                decb
                bne     lp_vlg
lp_vdn

                ; Zero count, cur, top, tags
                lda     tmp_pane,pcr
                leax    p_cnt,pcr
                clr     a,x
                leax    p_cur,pcr
                clr     a,x
                leax    p_top,pcr
                clr     a,x

                ; Compute base pointers for names, types, sizes, tags, lsns
                lbsr    pane_ptrs

                ; If in a subdirectory (p_dir != 0), add ".." entry first
                lda     tmp_pane,pcr
                lsla
                leax    p_dir,pcr
                ldd     a,x
                beq     lp_walk
                ldx     pt_names,pcr
                lda     #'.'
                sta     ,x+
                sta     ,x+
                clr     ,x
                ldx     pt_types,pcr
                lda     #FOLDER
                sta     ,x
                ldx     pt_sizes,pcr
                clr     ,x+
                clr     ,x
                ldx     pt_tags,pcr
                clr     ,x
                ldx     pt_lsns,pcr
                clr     ,x+
                clr     ,x
                leax    p_cnt,pcr
                lda     tmp_pane,pcr
                inc     a,x

lp_walk         jsr     Get1stDirEntry
lp_loop         lbcs    lp_done
                cmpy    #$FF
                beq     lp_done
                leax    p_cnt,pcr
                lda     tmp_pane,pcr
                lda     a,x
                cmpa    #MAX_FILES
                bhs     lp_done

                ; Index A into pane arrays
                ldb     #17
                mul
                addd    pt_names,pcr
                tfr     d,y
                ldx     #dirEntryBuf+OFF_FNAME
                ldb     #16
lp_ncp          lda     ,x+
                cmpa    #$A0
                beq     lp_nend
                sta     ,y+
                decb
                bne     lp_ncp
lp_nend         clr     ,y

                leax    p_cnt,pcr
                lda     tmp_pane,pcr
                ldb     a,x             ; index
                ldx     pt_types,pcr
                lda     dirEntryBuf+OFF_GFILE_TYPE
                sta     b,x

                ldx     pt_tags,pcr
                clr     b,x

                ; Size (2 bytes)
                tfr     b,a
                lsla
                ldx     pt_sizes,pcr
                leax    a,x
                ldd     dirEntryBuf+OFF_SIZE
                std     ,x

                ; Store LSN of descriptor: (track-1)*256 + sector
                leax    p_cnt,pcr
                lda     tmp_pane,pcr
                lda     a,x
                lsla
                ldx     pt_lsns,pcr
                leax    a,x
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     ,x

                leax    p_cnt,pcr
                lda     tmp_pane,pcr
                inc     a,x
                jsr     GetNxtDirEntry
                lbra    lp_loop

lp_done         rts
lp_err          lda     tmp_pane,pcr
                leax    p_cnt,pcr
                clr     a,x
                rts

; Set pt_names, pt_types, pt_sizes, pt_tags, pt_lsns for pane tmp_pane
pane_ptrs       tst     tmp_pane,pcr
                bne     pp_r
                leax    l_names,pcr
                stx     pt_names,pcr
                leax    l_types,pcr
                stx     pt_types,pcr
                leax    l_sizes,pcr
                stx     pt_sizes,pcr
                leax    l_tags,pcr
                stx     pt_tags,pcr
                leax    l_lsns,pcr
                stx     pt_lsns,pcr
                rts
pp_r            leax    r_names,pcr
                stx     pt_names,pcr
                leax    r_types,pcr
                stx     pt_types,pcr
                leax    r_sizes,pcr
                stx     pt_sizes,pcr
                leax    r_tags,pcr
                stx     pt_tags,pcr
                leax    r_lsns,pcr
                stx     pt_lsns,pcr
                rts

;----------------------------------------------------------------------
; Rendering (62-col TIGER 4 or 40-col System Font inside bordered window)
;----------------------------------------------------------------------
draw_all        jsr     TempHideMouse
                clra
                lbsr    draw_pane
                lda     #1
                lbsr    draw_pane
                lbsr    draw_footer
                rts

draw_pane       sta     tmp_pane,pcr
                lbsr    pane_ptrs

                ; Determine X bounds: Left (4..124) or Right (132..251)
                ldd     #LP_X0
                tst     tmp_pane,pcr
                beq     dp_xb
                ldd     #RP_X0
dp_xb           std     pane_x0,pcr
                addd    #120
                tst     tmp_pane,pcr
                beq     dp_x1
                ldd     #RP_X1
dp_x1           std     pane_x1,pcr

                ; Clear header + list area of this pane
                clra
                jsr     SetPattern
                lda     #HDR_Y
                sta     <r2L
                lda     #DIV1_Y-1
                sta     <r2H
                ldd     pane_x0,pcr
                subd    #2
                std     <r3
                ldd     pane_x1,pcr
                addd    #2
                std     <r4
                jsr     Rectangle

                lda     #LIST_Y
                sta     <r2L
                lda     #DIV2_Y-1
                sta     <r2H
                jsr     Rectangle

                ; Draw header: "FD0: VolName"
                leax    p_drive,pcr
                lda     tmp_pane,pcr
                lda     a,x             ; (0.740: "FD0: VolName", the
                leax    line_buf,pcr    ;   device's name)
                lbsr    sn_put
                lda     #' '
                sta     ,x+
                tfr     x,y
                leax    p_vol,pcr
                lda     tmp_pane,pcr
                ldb     #18
                mul
                leax    d,x
                ldb     #16
dp_vh           lda     ,x+
                beq     dp_vhe
                cmpa    #$A0
                beq     dp_vhe
                sta     ,y+
                decb
                bne     dp_vh
dp_vhe          clr     ,y
                lbsr    set_pane_font
                leax    line_buf,pcr
                stx     <r0
                ldd     pane_x0,pcr
                std     <r11
                lda     #HDR_Y+7
                sta     <r1H
                jsr     PutString
                jsr     UseSystemFont

                ; Invert header if active pane
                lda     tmp_pane,pcr
                cmpa    active_pane,pcr
                bne     dp_rows
                lda     #HDR_Y
                sta     <r2L
                lda     #DIV1_Y-1
                sta     <r2H
                ldd     pane_x0,pcr
                subd    #2
                std     <r3
                ldd     pane_x1,pcr
                addd    #2
                std     <r4
                jsr     InvertRectangle

dp_rows         leax    p_cnt,pcr
                lda     tmp_pane,pcr
                lda     a,x
                sta     tmp_cnt,pcr
                bne     dp_rgo
                ; Empty directory notice
                lbsr    set_pane_font
                leax    s_empty,pcr
                stx     <r0
                ldd     pane_x0,pcr
                std     <r11
                lda     #LIST_Y+7
                sta     <r1H
                jsr     PutString
                jmp     UseSystemFont

dp_rgo          leax    p_top,pcr
                lda     tmp_pane,pcr
                lda     a,x
                sta     tmp_idx,pcr
                clr     tmp_row,pcr

dp_rlp          lda     tmp_row,pcr
                cmpa    #LIST_ROWS
                lbhs    dp_done
                lda     tmp_idx,pcr
                cmpa    tmp_cnt,pcr
                lbhs    dp_done

                ; Build formatted line into line_buf
                ; Format: "[*| ][>| ]filename" (+ size in 62-col mode)
                leay    line_buf,pcr
                ldx     pt_tags,pcr
                lda     tmp_idx,pcr
                lda     a,x
                beq     dp_notag
                lda     #'*'
                bra     dp_tset
dp_notag        lda     #' '
dp_tset         sta     ,y+
                ldx     pt_types,pcr
                lda     tmp_idx,pcr
                lda     a,x
                cmpa    #FOLDER
                bne     dp_nfold
                lda     #'/'
                bra     dp_fset
dp_nfold        lda     #' '
dp_fset         sta     ,y+

                lda     tmp_idx,pcr
                ldb     #17
                mul
                addd    pt_names,pcr
                tfr     d,x
                ldb     #16
dp_ncp          lda     ,x+
                beq     dp_npad
                sta     ,y+
                decb
                bne     dp_ncp
                bra     dp_sz
dp_npad         tst     wide_mode,pcr
                beq     dp_nend         ; 40-col: don't pad/append size
                lda     #' '
dp_np           sta     ,y+
                decb
                bne     dp_np

dp_sz           tst     wide_mode,pcr
                beq     dp_nend
                ; Append 4-digit block size or "<DIR>"
                lda     #' '
                sta     ,y+
                ldx     pt_types,pcr
                lda     tmp_idx,pcr
                lda     a,x
                cmpa    #FOLDER
                bne     dp_fnum
                leax    s_dirtag,pcr
                ldb     #5
dp_dcp          lda     ,x+
                sta     ,y+
                decb
                bne     dp_dcp
                bra     dp_nend
dp_fnum         lda     tmp_idx,pcr
                lsla
                ldx     pt_sizes,pcr
                ldd     a,x
                lbsr    fmt_u16_5
dp_nend         clr     ,y

                ; Compute row Y
                lda     tmp_row,pcr
                ldb     #ROW_H
                mul
                addb    #LIST_Y
                stb     tmp_ry,pcr
                addb    #7
                stb     <r1H
                ldd     pane_x0,pcr
                std     <r11

                lbsr    set_pane_font
                leax    line_buf,pcr
                stx     <r0
                jsr     PutString
                jsr     UseSystemFont

                ; Highlight cursor row in active pane
                lda     tmp_pane,pcr
                cmpa    active_pane,pcr
                bne     dp_nx
                leax    p_cur,pcr
                lda     a,x
                cmpa    tmp_idx,pcr
                bne     dp_nx
                lda     tmp_ry,pcr
                sta     <r2L
                adda    #ROW_H-1
                sta     <r2H
                ldd     pane_x0,pcr
                subd    #1
                std     <r3
                ldd     pane_x1,pcr
                addd    #1
                std     <r4
                jsr     InvertRectangle

dp_nx           inc     tmp_idx,pcr
                inc     tmp_row,pcr
                lbra    dp_rlp

dp_done         rts

set_pane_font   tst     wide_mode,pcr
                beq     spf_40
                leax    tiger4_rec,pcr
                stx     <r0
                jmp     LoadCharSet
spf_40          jmp     UseSystemFont

draw_footer     clra
                jsr     SetPattern
                lda     #FOOT_Y
                sta     <r2L
                lda     #WIN_Y1-1
                sta     <r2H
                ldd     #2
                std     <r3
                ldd     #SCR_W-3
                std     <r4
                jsr     Rectangle
                lbsr    set_pane_font
                leax    s_foot62,pcr
                tst     wide_mode,pcr
                bne     df_go
                leax    s_foot40,pcr
df_go           stx     <r0
                ldd     #LP_X0
                std     <r11
                lda     #FOOT_Y+7
                sta     <r1H
                jsr     PutString
                jmp     UseSystemFont

; Format D (0..65535) right-aligned in 5 chars at Y, advancing Y
fmt_u16_5       pshs    d,x
                leax    p10_tab,pcr
                clr     tmp_lz,pcr
fu_d            ldb     #'0'
fu_s            subd    ,x
                bcs     fu_n
                incb
                bra     fu_s
fu_n            addd    ,x++
                cmpb    #'0'
                bne     fu_w
                tst     tmp_lz,pcr
                bne     fu_w
                ldb     #' '
                bra     fu_st
fu_w            inc     tmp_lz,pcr
fu_st           stb     ,y+
                cmpx    #p10_tab+8
                blo     fu_d
                addb    #'0'
                stb     ,y+
                puls    d,x,pc

p10_tab         fdb     10000,1000,100,10

;----------------------------------------------------------------------
; Keyboard Handler
;----------------------------------------------------------------------
cmd_key         lda     keyData
                cmpa    #KEY_TAB
                lbeq    ck_tab
                cmpa    #KEY_LEFT
                lbeq    ck_left
                cmpa    #KEY_RIGHT
                lbeq    ck_right
                cmpa    #KEY_UP
                lbeq    ck_up
                cmpa    #KEY_DOWN
                lbeq    ck_dn
                cmpa    #CR
                lbeq    ck_enter
                cmpa    #' '
                lbeq    ck_tag
                cmpa    #KEY_INSERT
                lbeq    ck_tag
                cmpa    #KEY_DELETE
                lbeq    do_del_sel
                cmpa    #KEY_ESC
                lbeq    act_quit

                ; Uppercase letters
                cmpa    #'a'
                blo     ck_ch
                cmpa    #'z'
                bhi     ck_ch
                suba    #32
ck_ch           cmpa    #'K'
                lbeq    ck_up
                cmpa    #'J'
                lbeq    ck_dn
                cmpa    #'C'
                lbeq    do_copy_sel
                cmpa    #'M'
                lbeq    do_move_sel
                cmpa    #'D'
                lbeq    do_del_sel
                cmpa    #'A'
                lbeq    do_tag_all
                cmpa    #'U'
                lbeq    do_untag_all
                cmpa    #'W'
                beq     ck_wide
                cmpa    #'Q'
                lbeq    act_quit
                cmpa    #'1'            ; 1-8: the Nth disk device
                blo     ck_x
                cmpa    #'8'
                bhi     ck_x
                suba    #'1'
                tfr     a,b
                lda     active_pane,pcr
                lbra    set_pane_drv
ck_x            rts

ck_tab          lda     active_pane,pcr
                eora    #1
                sta     active_pane,pcr
                lbra    draw_all
ck_left         tst     active_pane,pcr
                beq     ck_x
                clr     active_pane,pcr
                lbra    draw_all
ck_right        tst     active_pane,pcr
                bne     ck_x
                lda     #1
                sta     active_pane,pcr
                lbra    draw_all

ck_wide         lda     wide_mode,pcr
                eora    #1
                sta     wide_mode,pcr
                lbra    draw_all

ck_up           lda     active_pane,pcr
                leax    p_cur,pcr
                ldb     a,x
                lbeq    ck_x
                decb
                stb     a,x
                leay    p_top,pcr
                cmpb    a,y
                bhs     ck_rp
                stb     a,y
ck_rp           jsr     TempHideMouse
                lda     active_pane,pcr
                lbra    draw_pane

ck_dn           lda     active_pane,pcr
                leax    p_cnt,pcr
                ldb     a,x
                lbeq    ck_x
                decb
                leax    p_cur,pcr
                cmpb    a,x
                bls     ck_x
                inc     a,x
                ldb     a,x
                leay    p_top,pcr
                pshs    a
                lda     a,y
                adda    #LIST_ROWS-1
                cmpb    #0
                pshs    a
                cmpb    ,s+
                bls     ck_rp2
                subb    #LIST_ROWS-1
                lda     ,s
                stb     a,y
ck_rp2          puls    a
                bra     ck_rp

ck_tag          lda     active_pane,pcr
                sta     tmp_pane,pcr
                leax    p_cnt,pcr
                ldb     a,x
                lbeq    ck_x
                leax    p_cur,pcr
                ldb     a,x
                lbsr    pane_ptrs
                ldx     pt_types,pcr
                lda     b,x
                cmpa    #FOLDER
                beq     ck_dn           ; don't tag folders
                ldx     pt_tags,pcr
                lda     b,x
                eora    #1
                sta     b,x
                bra     ck_dn

ck_enter        lda     active_pane,pcr
                sta     tmp_pane,pcr
                leax    p_cnt,pcr
                ldb     a,x
                lbeq    ck_x
                leax    p_cur,pcr
                ldb     a,x
                lbsr    pane_ptrs
                ldx     pt_types,pcr
                lda     b,x
                cmpa    #FOLDER
                bne     ck_tag
                ; Enter folder or ".."
                tfr     b,a
                lsla
                ldx     pt_lsns,pcr
                ldd     a,x             ; 0 if "..", else folder descriptor LSN
                pshs    d
                lda     tmp_pane,pcr
                lsla
                leax    p_dir,pcr
                puls    y
                sty     a,x
                lda     tmp_pane,pcr
                lbsr    load_pane
                lbra    draw_all

;----------------------------------------------------------------------
; Mouse Click Handler
;----------------------------------------------------------------------
cmd_click       tst     <mouseData
                lbmi    ck_x            ; presses only

                lda     <mouseYPos
                cmpa    #TTL_Y0
                lblo    ck_x
                cmpa    #TTL_Y1
                bhi     cc_body
                ldd     <mouseXPos
                cmpd    #10
                blo     cc_quit
                rts
cc_quit         jmp     EnterDeskTop

cc_body         ; Determine clicked pane: 0 if X < DIV_X, else 1
                clra
                ldx     <mouseXPos
                cmpx    #DIV_X
                blo     cc_p
                lda     #1
cc_p            sta     tmp_pane,pcr
                cmpa    active_pane,pcr
                beq     cc_act
                sta     active_pane,pcr
                lbsr    draw_all
                rts

cc_act          lda     <mouseYPos
                cmpa    #DIV1_Y
                bhs     cc_list
                ; Clicked pane header -> the next disk device
                lda     tmp_pane,pcr
                leax    p_drive,pcr
                ldb     a,x
                lbsr    dv_idx
                incb
                cmpb    d_cnt,pcr
                blo     cc_sd
                clrb
cc_sd           lbra    set_pane_drv

cc_list         cmpa    #LIST_Y
                lblo    ck_x
                cmpa    #DIV2_Y
                bhs     cc_foot
                suba    #LIST_Y
                ldb     #ROW_H
                ; A / 10
                clrb
cc_div          cmpa    #ROW_H
                blo     cc_row
                suba    #ROW_H
                incb
                bra     cc_div
cc_row          lda     tmp_pane,pcr
                leax    p_top,pcr
                addb    a,x
                leax    p_cnt,pcr
                cmpb    a,x
                lbhs    ck_x
                leax    p_cur,pcr
                cmpb    a,x
                beq     cc_2nd
                stb     a,x
                jsr     TempHideMouse
                lda     tmp_pane,pcr
                lbra    draw_pane
cc_2nd          lbra    ck_enter

cc_foot         cmpa    #FOOT_Y
                lblo    ck_x
                ldd     <mouseXPos
                cmpd    #64
                blo     cc_f1
                cmpd    #128
                blo     cc_f2
                cmpd    #192
                blo     cc_f3
                lbra    do_del_sel
cc_f1           lbra    ck_tab
cc_f2           lbra    do_copy_sel
cc_f3           lbra    do_move_sel

;----------------------------------------------------------------------
; Tagging & Multi-File Copy / Move / Delete
;----------------------------------------------------------------------
do_tag_all      lda     active_pane,pcr
                sta     tmp_pane,pcr
                lbsr    pane_ptrs
                leax    p_cnt,pcr
                ldb     tmp_pane,pcr
                ldb     b,x
                beq     dta_x
                clra
dta_l           pshs    a,b
                ldx     pt_types,pcr
                lda     a,x
                cmpa    #FOLDER
                beq     dta_nx
                lda     ,s
                ldx     pt_tags,pcr
                ldb     #1
                stb     a,x
dta_nx          puls    a,b
                inca
                decb
                bne     dta_l
                jsr     TempHideMouse
                lda     tmp_pane,pcr
                lbra    draw_pane
dta_x           rts

do_untag_all    lda     active_pane,pcr
                sta     tmp_pane,pcr
                lbsr    pane_ptrs
                leax    p_cnt,pcr
                ldb     tmp_pane,pcr
                ldb     b,x
                beq     dta_x
                ldx     pt_tags,pcr
dua_l           clr     ,x+
                decb
                bne     dua_l
                jsr     TempHideMouse
                lda     tmp_pane,pcr
                lbra    draw_pane

; Check if any file is tagged in active pane; if none, tag current non-folder
ensure_sel      lda     active_pane,pcr
                sta     tmp_pane,pcr
                lbsr    pane_ptrs
                leax    p_cnt,pcr
                ldb     tmp_pane,pcr
                ldb     b,x
                beq     es_none
                ldx     pt_tags,pcr
                clra
es_chk          tst     ,x+
                bne     es_ok
                inca
                decb
                bne     es_chk
                ; None tagged: use cursor item if not FOLDER
                leax    p_cur,pcr
                lda     tmp_pane,pcr
                ldb     a,x
                ldx     pt_types,pcr
                lda     b,x
                cmpa    #FOLDER
                beq     es_none
                ldx     pt_tags,pcr
                lda     #1
                sta     b,x
es_ok           andcc   #~1
                rts
es_none         orcc    #1
                rts

do_copy_sel     clr     is_move,pcr
                bra     do_xfer
do_move_sel     lda     #1
                sta     is_move,pcr

do_xfer         lbsr    ensure_sel
                lbcs    dx_x

                ; Check src and dst aren't identical (same drive AND same dir)
                lda     active_pane,pcr
                tfr     a,b
                eorb    #1
                leax    p_drive,pcr
                lda     a,x
                cmpa    b,x
                bne     dx_go
                lda     active_pane,pcr
                lsla
                tfr     a,b
                eorb    #2
                leax    p_dir,pcr
                ldd     a,x
                pshs    d
                lda     active_pane,pcr
                eora    #1
                lsla
                ldd     a,x
                cmpd    ,s++
                bne     dx_go
                leax    s_samedir,pcr
                stx     <r5
                leax    s_blank,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                lbra    draw_all

dx_go           lda     active_pane,pcr
                sta     src_pane,pcr
                eora    #1
                sta     dst_pane,pcr
                leax    p_drive,pcr
                ldb     src_pane,pcr
                lda     b,x
                sta     src_drv,pcr
                ldb     dst_pane,pcr
                lda     b,x
                sta     dst_drv,pcr

                lda     src_pane,pcr
                sta     tmp_pane,pcr
                lbsr    pane_ptrs
                leax    p_cnt,pcr
                lda     src_pane,pcr
                lda     a,x
                sta     xf_cnt,pcr
                clr     xf_idx,pcr

dx_loop         lda     xf_idx,pcr
                cmpa    xf_cnt,pcr
                bhs     dx_done
                ldx     pt_tags,pcr
                tst     a,x
                beq     dx_next

                ; Copy name[xf_idx] into xf_name
                ldb     #17
                mul
                addd    pt_names,pcr
                tfr     d,x
                leay    xf_name,pcr
dx_ncp          lda     ,x+
                sta     ,y+
                bne     dx_ncp

                lbsr    copy_one_file
                bcs     dx_err

                tst     is_move,pcr
                beq     dx_next
                ; Delete source file after successful copy
                lda     src_drv,pcr
                lbsr    open_pane_dir_src
                bcs     dx_err
                leax    xf_name,pcr
                stx     <r0
                jsr     DeleteFile
                bcs     dx_err

dx_next         inc     xf_idx,pcr
                bra     dx_loop

dx_done         lda     src_pane,pcr
                lbsr    load_pane
                lda     dst_pane,pcr
                lbsr    load_pane
                lbra    draw_all

dx_err          leax    s_copyerr,pcr
                stx     <r5
                leax    xf_name,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                bra     dx_done
dx_x            rts

do_del_sel      lbsr    ensure_sel
                bcs     dx_x
                leax    s_delq,pcr
                stx     <r5
                leax    s_blank,pcr
                stx     <r6
                leax    dlg_yesno,pcr
                stx     <r0
                jsr     DoDlgBox
                cmpa    #YES
                bne     dds_no

                lda     active_pane,pcr
                sta     src_pane,pcr
                sta     tmp_pane,pcr
                lbsr    pane_ptrs
                leax    p_drive,pcr
                lda     src_pane,pcr
                lda     a,x
                sta     src_drv,pcr
                lbsr    open_pane_dir_src
                bcs     dds_no

                leax    p_cnt,pcr
                lda     src_pane,pcr
                lda     a,x
                sta     xf_cnt,pcr
                clr     xf_idx,pcr
dds_lp          lda     xf_idx,pcr
                cmpa    xf_cnt,pcr
                bhs     dds_done
                ldx     pt_tags,pcr
                tst     a,x
                beq     dds_nx
                ldb     #17
                mul
                addd    pt_names,pcr
                tfr     d,x
                stx     <r0
                jsr     DeleteFile
dds_nx          inc     xf_idx,pcr
                bra     dds_lp
dds_done        lda     src_pane,pcr
                lbsr    load_pane
dds_no          lbra    draw_all

;----------------------------------------------------------------------
; RBF Sector-by-Sector File Copy (xf_name from src_drv -> dst_drv)
;----------------------------------------------------------------------
open_pane_dir_src
                lda     src_drv,pcr
                jsr     SetDevice
                bcs     opd_x
                jsr     OpenDisk
                bcs     opd_x
                lda     src_pane,pcr
                lsla
                leax    p_dir,pcr
                ldd     a,x
                jmp     SetCurDir
opd_x           rts

open_pane_dir_dst
                lda     dst_drv,pcr
                jsr     SetDevice
                bcs     opd_x
                jsr     OpenDisk
                bcs     opd_x
                lda     dst_pane,pcr
                lsla
                leax    p_dir,pcr
                ldd     a,x
                jmp     SetCurDir

copy_one_file   lbsr    open_pane_dir_src
                lbcs    cof_err
                leax    xf_name,pcr
                stx     <r6
                jsr     FindFile
                lbcs    cof_err
                lda     <r1L
                deca
                ldb     <r1H
                leax    sfd_buf,pcr
                jsr     ReadLSN
                lbcs    cof_err

                ; Count total data sectors
                ldd     #0
                std     c_n,pcr
                leax    sfd_buf+FD_SEG,pcr
csz_l           ldd     3,x
                beq     csz_x
                addd    c_n,pcr
                std     c_n,pcr
                leax    5,x
                pshs    x
                leay    sfd_buf+256,pcr
                cmpy    ,s++
                bhi     csz_l
csz_x
                lbsr    open_pane_dir_dst
                lbcs    cof_err
                jsr     GetCurDir
                lbcs    cof_err
                std     c_root,pcr

                ; If file already exists in destination dir, delete it first
                lbsr    dst_exists
                bcs     cof_new
                leax    xf_name,pcr
                stx     <r0
                jsr     DeleteFile
                lbcs    cof_err

cof_new         ldd     #0
                leax    dir_buf,pcr
                jsr     ReadLSN
                lbcs    cof_err
                ldd     dir_buf+1,pcr   ; DD.TOT low 16 bits
                std     c_tot,pcr
                lda     #$FF
                sta     c_msec,pcr
                clr     c_mdirty,pcr
                clr     c_ns,pcr

                ; Allocate descriptor sector
                ldd     #0
                std     c_l,pcr
                lbsr    nextfree
                lbcs    cof_err
                std     c_fd,pcr

                ; Copy descriptor header, clear segments
                leax    sfd_buf,pcr
                leay    dfd_buf,pcr
                clrb
cfd_cp          lda     ,x+
                sta     ,y+
                decb
                bne     cfd_cp
                leax    dfd_buf+FD_SEG,pcr
                ldb     #256-FD_SEG
cfd_cl          clr     ,x+
                decb
                bne     cfd_cl
                lda     #1
                sta     dfd_buf+8,pcr   ; FD.LNK = 1

                ; Allocate data sectors in segments
                leax    dfd_buf+FD_SEG-5,pcr
                stx     c_seg,pcr
                ldd     c_n,pcr
                std     c_left,pcr
cal_lp          ldd     c_left,pcr
                beq     cal_x
                lbsr    nextfree
                lbcs    cof_err
                std     c_t,pcr
                ldx     c_seg,pcr
                tst     c_ns,pcr
                beq     cal_new
                ldd     3,x
                addd    1,x
                cmpd    c_t,pcr
                bne     cal_new
                ldd     3,x
                addd    #1
                std     3,x
                bra     cal_nx
cal_new         leax    5,x
                pshs    x
                leay    dfd_buf+FD_SEG+NSEG*5,pcr
                cmpy    ,s++
                lbls    cof_err
                stx     c_seg,pcr
                inc     c_ns,pcr
                ldd     c_t,pcr
                std     1,x
                ldd     #1
                std     3,x
cal_nx          ldd     c_left,pcr
                subd    #1
                std     c_left,pcr
                bra     cal_lp
cal_x
                ; Copy sectors in chunks of COPY_SECS (8 sectors = 2 KB)
                leax    sfd_buf,pcr
                leau    cur_src,pcr
                lbsr    cur_init
                leax    dfd_buf,pcr
                leau    cur_dst,pcr
                lbsr    cur_init
                ldd     c_n,pcr
                std     c_left,pcr

ccp_lp          ldd     c_left,pcr
                beq     ccp_x
                lbsr    open_pane_dir_src
                lbcs    cof_err
                clr     c_rk,pcr
                leay    copy_buf,pcr
ccp_rd          lda     c_rk,pcr
                cmpa    #COPY_SECS
                bhs     ccp_w
                ldd     c_left,pcr
                beq     ccp_w
                subd    #1
                std     c_left,pcr
                pshs    y
                leau    cur_src,pcr
                lbsr    cur_next        ; D = LSN
                ldx     ,s
                jsr     ReadLSN
                puls    y
                lbcs    cof_err
                leay    256,y
                inc     c_rk,pcr
                bra     ccp_rd

ccp_w           lbsr    open_pane_dir_dst
                lbcs    cof_err
                clr     c_ri,pcr
                leay    copy_buf,pcr
ccp_wl          lda     c_ri,pcr
                cmpa    c_rk,pcr
                bhs     ccp_lp
                pshs    y
                leau    cur_dst,pcr
                lbsr    cur_next        ; D = LSN
                ldx     ,s
                jsr     WriteLSN
                puls    y
                lbcs    cof_err
                leay    256,y
                inc     c_ri,pcr
                bra     ccp_wl

ccp_x           ldd     c_fd,pcr
                leax    dfd_buf,pcr
                jsr     WriteLSN
                bcs     cof_err
                lbsr    add_direntry
                bcs     cof_err
                lbsr    mapflush
                rts
cof_err         orcc    #1
                rts

; Allocation map & segment helpers (from filecopy.asm)
nextfree        ldd     c_l,pcr
nf_l            cmpd    c_tot,pcr
                bhs     nf_no
                pshs    d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; D: A = map sector, B = byte? Wait: / 8 / 256!
                ; Total shift right by 11: LSN >> 11 = sector, (LSN >> 3) & $FF = byte
                puls    d
                pshs    d
                ; Recompute cleanly: sector = D >> 11, byte = (D >> 3) & $FF
                lsra
                lsra
                lsra                    ; A = LSN >> 11 (since 8+3 = 11!)
                pshs    a               ; save map sector
                ldd     1,s             ; D = LSN
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; B = (LSN >> 3) & $FF
                puls    a               ; A = map sector
                cmpa    c_msec,pcr
                beq     nf_in
                pshs    b
                lbsr    mapget
                puls    b
                bcs     nf_err
nf_in           leax    map_buf,pcr
                abx
                ldb     1,s
                andb    #7
                leay    bit_tab,pcr
                lda     b,y
                bita    ,x
                beq     nf_got
                puls    d
                addd    #1
                bra     nf_l
nf_got          ora     ,x
                sta     ,x
                sta     c_mdirty,pcr
                puls    d
                pshs    d
                addd    #1
                std     c_l,pcr
                puls    d
                andcc   #~1
                rts
nf_err          puls    d
nf_no           orcc    #1
                rts

mapget          pshs    a
                bsr     mapflush
                bcs     mg_x
                lda     #$FF
                sta     c_msec,pcr
                lda     ,s
                inca
                tfr     a,b
                clra
                leax    map_buf,pcr
                jsr     ReadLSN
                bcs     mg_x
                lda     ,s
                sta     c_msec,pcr
                andcc   #~1
mg_x            puls    a,pc

mapflush        tst     c_mdirty,pcr
                beq     mf_ok
                lda     c_msec,pcr
                inca
                tfr     a,b
                clra
                leax    map_buf,pcr
                jsr     WriteLSN
                bcs     mf_x
                clr     c_mdirty,pcr
mf_ok           andcc   #~1
mf_x            rts

cur_init        leax    FD_SEG,x
                stx     ,u
                ldd     #0
                std     2,u
                rts
cur_next        ldd     2,u
                bne     cn_have
                ldx     ,u
                ldd     1,x
                std     4,u
                ldd     3,x
                std     2,u
                leax    5,x
                stx     ,u
cn_have         ldd     2,u
                subd    #1
                std     2,u
                ldd     4,u
                addd    #1
                std     4,u
                subd    #1
                rts

add_direntry    ldd     c_root,pcr
                leax    sfd_buf,pcr
                jsr     ReadLSN
                bcs     ade_x
                ldd     #0
                std     c_t,pcr
                leax    sfd_buf+FD_SEG,pcr
ade_cnt         ldd     3,x
                beq     ade_c2
                addd    c_t,pcr
                std     c_t,pcr
                leax    5,x
                bra     ade_cnt
ade_c2          leax    sfd_buf,pcr
                leau    cur_src,pcr
                lbsr    cur_init
                ldd     #0
                std     c_off,pcr
ade_sec         ldd     c_t,pcr
                beq     ade_full
                subd    #1
                std     c_t,pcr
                leau    cur_src,pcr
                lbsr    cur_next
                std     c_dl,pcr
                leax    dir_buf,pcr
                jsr     ReadLSN
                bcs     ade_x
                clr     c_k,pcr
ade_ent         ldb     c_k,pcr
                leax    dir_buf,pcr
                abx
                tst     ,x
                beq     ade_put
                ldd     c_off,pcr
                addd    #32
                std     c_off,pcr
                lda     c_k,pcr
                adda    #32
                sta     c_k,pcr
                bne     ade_ent
                bra     ade_sec
ade_full        orcc    #1
ade_x           rts
ade_put         stx     c_seg,pcr
                ldb     #32
adp_c           clr     ,x+
                decb
                bne     adp_c
                ldx     c_seg,pcr
                leay    xf_name,pcr
adp_n           lda     ,y+
                beq     adp_ne
                sta     ,x+
                bra     adp_n
adp_ne          lda     -1,x
                ora     #$80
                sta     -1,x
                ldx     c_seg,pcr
                ldd     c_fd,pcr
                std     30,x
                ldd     c_dl,pcr
                leax    dir_buf,pcr
                jsr     WriteLSN
                bcs     ade_x
                ldd     c_off,pcr
                addd    #32
                cmpd    sfd_buf+FD_SIZ+2,pcr
                bls     ade_ok
                std     sfd_buf+FD_SIZ+2,pcr
                ldd     c_root,pcr
                leax    sfd_buf,pcr
                jsr     WriteLSN
                bcs     ade_x
ade_ok          andcc   #~1
                rts

dst_exists      ldd     c_root,pcr
                leax    dfd_buf,pcr
                jsr     ReadLSN
                bcs     dex_no
                ldd     dfd_buf+FD_SIZ+2,pcr
                addd    #255
                sta     c_k,pcr
                leax    dfd_buf,pcr
                leau    cur_dst,pcr
                lbsr    cur_init
dex_sec         tst     c_k,pcr
                beq     dex_no
                dec     c_k,pcr
                leau    cur_dst,pcr
                lbsr    cur_next
                leax    dir_buf,pcr
                jsr     ReadLSN
                bcs     dex_no
                leax    dir_buf,pcr
dex_ent         tst     ,x
                beq     dex_nx
                leay    xf_name,pcr
                pshs    x
dex_c           lda     ,x
                anda    #$7F
                bsr     dex_up
                pshs    a
                lda     ,y+
                bsr     dex_up
                cmpa    ,s+
                bne     dex_ne
                tst     ,x+
                bpl     dex_c
                tst     ,y
                bne     dex_ne
                puls    x
                andcc   #~1
                rts
dex_ne          puls    x
dex_nx          leax    32,x
                pshs    x
                leay    dir_buf+256,pcr
                cmpy    ,s++
                bhi     dex_ent
                bra     dex_sec
dex_no          orcc    #1
                rts
dex_up          cmpa    #'a'
                blo     dex_ux
                cmpa    #'z'
                bhi     dex_ux
                suba    #32
dex_ux          rts

;----------------------------------------------------------------------
; Strings & Font Data
;----------------------------------------------------------------------
bit_tab         fcb     $80,$40,$20,$10,$08,$04,$02,$01
s_title         fcn     "Commander"
s_empty         fcn     "(empty)"
s_dirtag        fcc     "<DIR>"
s_foot62        fcn     "Tab:Pane Spc:Tag C:Copy M:Move D:Del 1-8:Drv W:40/62 Q:Quit"
s_foot40        fcn     "Tab Spc=Tag C=Cp M=Mv D=Del Q=Quit"
s_about1        fcn     "TigerOS Dual-Pane Commander"
s_about2        fcn     "62/40-Col Multi-File Manager"
s_help1         fcn     "Tab=Pane Spc=Tag Ent=Dir 1-4=Drv"
s_help2         fcn     "C=Copy M=Move D=Del W=40/62 Q=Quit"
s_samedir       fcn     "Source and target are the same."
s_copyerr       fcn     "Transfer error on:"
s_delq          fcn     "Delete selected file(s)?"
s_blank         fcn     ""

; cm_names (0.740): the drive menus' items, by device name ("FD0:")
cm_names        leax    mi_drva,pcr
                clra
cmn_l           pshs    a,x
                lbsr    sn_put
                puls    a,x
                leax    8,x
                inca
                cmpa    #4
                blo     cmn_l
                rts
                include "sname.inc"

;----------------------------------------------------------------------
; (2026-12-23) The disk devices, from the I/O manager's device table: no
; four-drive limit and no drive letters (the design document, "Volumes and
; devices by name"). d_unit: each one's unit (for SetDevice), d_dev: its
; device number (for IO_DEVINFO; $FF: no table). Without the table: units
; 0 .. numDrives-1, as before.
;----------------------------------------------------------------------
dv_scan         clr     d_cnt,pcr
                ldb     devTab
                beq     dvs_leg
                tfr     b,a
                clrb
                tfr     d,y
                leay    DTH_SIZE,y
                clra                    ; A = the device number
dvs_l           ldb     DE_KIND,y
                cmpb    #DK_DISK
                bne     dvs_n
                ldb     d_cnt,pcr
                cmpb    #D_MAX
                bhs     dvs_n
                leax    d_dev,pcr
                sta     b,x
                pshs    a
                lda     DE_UNIT,y
                leax    d_unit,pcr
                sta     b,x
                puls    a
                inc     d_cnt,pcr
dvs_n           leay    DEV_SIZE,y
                inca
                cmpa    #DEV_MAX
                blo     dvs_l
                tst     d_cnt,pcr
                bne     dvs_x
dvs_leg         clrb
dvl_l           cmpb    numDrives
                bhs     dvl_x
                leax    d_unit,pcr
                stb     b,x
                leax    d_dev,pcr
                lda     #$FF
                sta     b,x
                incb
                cmpb    #D_MAX
                blo     dvl_l
dvl_x           stb     d_cnt,pcr
dvs_x           rts

; B = a unit -> B = its place in the list (0 if it isn't there)
dv_idx          pshs    a,x
                leax    d_unit,pcr
                clra
dvi_l           cmpa    d_cnt,pcr
                bhs     dvi_0
                cmpb    a,x
                beq     dvi_f
                inca
                bra     dvi_l
dvi_0           clra
dvi_f           tfr     a,b
                puls    a,x,pc
                include "tiger4.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace (allocated in RAM after mod_end via header M_MEM)
;----------------------------------------------------------------------
ws_start        equ     mod_end
wide_mode       equ     ws_start+0
active_pane     equ     wide_mode+1
tmp_pane        equ     active_pane+1
tmp_cnt         equ     tmp_pane+1
tmp_idx         equ     tmp_cnt+1
tmp_row         equ     tmp_idx+1
tmp_ry          equ     tmp_row+1
tmp_lz          equ     tmp_ry+1
is_move         equ     tmp_lz+1
src_pane        equ     is_move+1
dst_pane        equ     src_pane+1
src_drv         equ     dst_pane+1
dst_drv         equ     src_drv+1
xf_cnt          equ     dst_drv+1
xf_idx          equ     xf_cnt+1
c_msec          equ     xf_idx+1
c_mdirty        equ     c_msec+1
c_ns            equ     c_mdirty+1
c_rk            equ     c_ns+1
c_ri            equ     c_rk+1
c_k             equ     c_ri+1
pane_x0         equ     c_k+1           ; 2 bytes
pane_x1         equ     pane_x0+2       ; 2 bytes
pt_names        equ     pane_x1+2       ; 2 bytes
pt_types        equ     pt_names+2      ; 2 bytes
pt_sizes        equ     pt_types+2      ; 2 bytes
pt_tags         equ     pt_sizes+2      ; 2 bytes
pt_lsns         equ     pt_tags+2       ; 2 bytes
c_n             equ     pt_lsns+2       ; 2 bytes
c_root          equ     c_n+2           ; 2 bytes
c_tot           equ     c_root+2        ; 2 bytes
c_l             equ     c_tot+2         ; 2 bytes
c_fd            equ     c_l+2           ; 2 bytes
c_t             equ     c_fd+2          ; 2 bytes
c_left          equ     c_t+2           ; 2 bytes
c_seg           equ     c_left+2        ; 2 bytes
c_off           equ     c_seg+2         ; 2 bytes
c_dl            equ     c_off+2         ; 2 bytes
cur_src         equ     c_dl+2          ; 6 bytes
cur_dst         equ     cur_src+6       ; 6 bytes

p_drive         equ     cur_dst+6       ; 2 bytes
p_dir           equ     p_drive+2       ; 4 bytes (2 x 2)
p_cnt           equ     p_dir+4         ; 2 bytes
p_cur           equ     p_cnt+2         ; 2 bytes
p_top           equ     p_cur+2         ; 2 bytes
p_vol           equ     p_top+2         ; 36 bytes (2 x 18)

D_MAX           equ     8               ; (DEV_MAX is 7)
d_cnt           equ     p_vol+36        ; the disk devices: how many,
d_unit          equ     d_cnt+1         ;   D_MAX units
d_dev           equ     d_unit+D_MAX    ;   D_MAX device numbers
xf_name         equ     d_dev+D_MAX     ; 18 bytes
line_buf        equ     xf_name+18      ; 40 bytes

l_names         equ     line_buf+40     ; 48 * 17 = 816
l_types         equ     l_names+(MAX_FILES*17)
l_sizes         equ     l_types+MAX_FILES
l_tags          equ     l_sizes+(MAX_FILES*2)
l_lsns          equ     l_tags+MAX_FILES
r_names         equ     l_lsns+(MAX_FILES*2)
r_types         equ     r_names+(MAX_FILES*17)
r_sizes         equ     r_types+MAX_FILES
r_tags          equ     r_sizes+(MAX_FILES*2)
r_lsns          equ     r_tags+MAX_FILES

map_buf         equ     r_lsns+(MAX_FILES*2) ; 256
sfd_buf         equ     map_buf+256     ; 256
dfd_buf         equ     sfd_buf+256     ; 256
dir_buf         equ     dfd_buf+256     ; 256
copy_buf        equ     dir_buf+256     ; 8 * 256 = 2048
ws_end          equ     copy_buf+(COPY_SECS*256)
