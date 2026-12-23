; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tigerpaint.asm - TigerPAINT, a full-screen paint program for TIGER (from the
; imported 2026-11-21; renamed 0.674: TIGER names, not GEOS's)
;
; Full-screen paint program with both PMODE 4 artifact-color swatches
; and classic GEOS B/W pattern swatches:
;   - Left Tool Palette (Pencil, Brush, Eraser, Spray, Line, Circle,
;     Rect, FillRect, Text, Undo)
;   - 8 Artifact Color Swatches (Black, White, Orange, Blue, Dark/Light
;     Orange, Dark/Light Blue) + Swap Phase
;   - 8 B/W Pattern Swatches (Solid, 50% Grey, 25%, 75%, H/V/Diag)
;   - Toggle button ("CLR" / "B/W") right below the swatches
;   - 1-level 6K Undo buffer, New/Open/Save/Save Wallpaper (USER/ .scr),
;     Clear, Invert, and keyboard shortcuts (1-8 tools, Z=Undo, C=Clr/BW,
;     P=Phase, Q/Esc=Quit)
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"    ; (2026-12-20) File Tools' gate: a new picture file
                include "iolib.inc"
                include "displib.inc"

PIC_BPR         equ     32              ; the picture: 256 x 192, 1 bit a dot
PIC_H           equ     192             ;   (6K, as SCREEN_SIZE)

SCR_W           equ     256
SCR_H           equ     192
MB_H            equ     13

PAL_W           equ     26              ; left palette width (x = 0..25)
CAN_X0          equ     26              ; canvas left edge
CAN_Y0          equ     13              ; canvas top edge
CAN_X1          equ     255
CAN_Y1          equ     191

; Tools (0..9)
TL_PENCIL       equ     0
TL_BRUSH        equ     1
TL_ERASER       equ     2
TL_SPRAY        equ     3
TL_LINE         equ     4
TL_CIRCLE       equ     5
TL_RECT         equ     6
TL_FRECT        equ     7
TL_TEXT         equ     8
TL_UNDO         equ     9               ; instant action button

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     gp_start
                fdb     ws_end-mod_end
mod_name        fcs     "TigerPAINT"

;----------------------------------------------------------------------
; Startup & Main Entry
;----------------------------------------------------------------------
gp_start        jsr     UseSystemFont
                lda     #$C0
                sta     <dispBufferOn

                lbsr    ws_init
                lbsr    clear_menubar
                lbsr    clear_canvas
                lbsr    save_undo
                lbsr    draw_chrome

                leax    gp_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu

                leax    gp_click,pcr
                stx     otherPressVec
                leax    gp_tick,pcr
                stx     appMain
                leax    gp_key,pcr
                stx     keyVector

                jmp     MainLoop

ws_init         leax    ws_start,pcr
                ldd     #ws_end-ws_start
wsi_l           clr     ,x+
                subd    #1
                bne     wsi_l
                lda     #2              ; default swatch 2 (Orange in Color mode)
                sta     cur_swatch,pcr
                ldd     #$53A9
                std     rng_seed,pcr
                rts

;----------------------------------------------------------------------
; Menu Tables & Handlers
;----------------------------------------------------------------------
gp_menu         fcb     0,12
                fdb     0,95
                fcb     HORIZONTAL|4
                fdb     mt_tiger
                fcb     SUB_MENU
                fdb     m_tiger
                fdb     mt_file
                fcb     SUB_MENU
                fdb     m_file
                fdb     mt_edit
                fcb     SUB_MENU
                fdb     m_edit
                fdb     mt_opts
                fcb     SUB_MENU
                fdb     m_opts

m_tiger         fcb     12,34
                fdb     0,95
                fcb     VERTICAL|2
                fdb     mi_about
                fcb     MENU_ACTION
                fdb     act_about
                fdb     mi_help
                fcb     MENU_ACTION
                fdb     act_help

m_file          fcb     12,67
                fdb     16,89
                fcb     VERTICAL|5
                fdb     mi_new
                fcb     MENU_ACTION
                fdb     act_new
                fdb     mi_open
                fcb     MENU_ACTION
                fdb     act_open
                fdb     mi_save
                fcb     MENU_ACTION
                fdb     act_save
                fdb     mi_wall
                fcb     MENU_ACTION
                fdb     act_wall
                fdb     mi_quit
                fcb     MENU_ACTION
                fdb     act_quit

m_edit          fcb     12,45
                fdb     35,104
                fcb     VERTICAL|3
                fdb     mi_undo
                fcb     MENU_ACTION
                fdb     act_undo
                fdb     mi_clear
                fcb     MENU_ACTION
                fdb     act_clear
                fdb     mi_invert
                fcb     MENU_ACTION
                fdb     act_invert

m_opts          fcb     12,45
                fdb     57,140
                fcb     VERTICAL|3
                fdb     mi_art
                fcb     MENU_ACTION
                fdb     act_art
                fdb     mi_bw
                fcb     MENU_ACTION
                fdb     act_bw
                fdb     mi_phase
                fcb     MENU_ACTION
                fdb     act_phase

mt_tiger        fcb     127,0
mt_file         fcn     "file"
mt_edit         fcn     "edit"
mt_opts         fcn     "options"
mi_about        fcn     "About TigerPAINT"
mi_help         fcn     "Help"
mi_new          fcn     "New"
mi_open         fcn     "Open..."
mi_save         fcn     "Save..."
mi_wall         fcn     "Save Wallpaper"
mi_quit         fcn     "Quit"
mi_undo         fcn     "Undo"
mi_clear        fcn     "Clear Canvas"
mi_invert       fcn     "Invert Canvas"
mi_art          fcn     "Artifact Swatches"
mi_bw           fcn     "B/W Patterns"
mi_phase        fcn     "Swap Phase"

act_about       jsr     GotoFirstMenu
                lbsr    box_prep
                leax    s_about1,pcr
                stx     <r5
                leax    s_about2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_help        jsr     GotoFirstMenu
                lbsr    box_prep
                leax    s_help1,pcr
                stx     <r5
                leax    s_help2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_new
act_clear       jsr     GotoFirstMenu
                lbsr    save_undo
                lbsr    clear_canvas
                rts

act_undo        jsr     GotoFirstMenu
                lbra    do_undo

act_invert      jsr     GotoFirstMenu
                lbsr    save_undo
                jsr     TempHideMouse
                lda     #CAN_Y0
                sta     <r2L
                lda     #CAN_Y1
                sta     <r2H
                ldd     #CAN_X0
                std     <r3
                ldd     #CAN_X1
                std     <r4
                jmp     InvertRectangle

act_art         jsr     GotoFirstMenu
                clr     pal_mode,pcr
                lbra    draw_palette

act_bw          jsr     GotoFirstMenu
                lda     #1
                sta     pal_mode,pcr
                lbra    draw_palette

act_phase       jsr     GotoFirstMenu
                lda     art_phase,pcr
                eora    #1
                sta     art_phase,pcr
                lbra    draw_palette

act_quit        jsr     GotoFirstMenu
                jmp     EnterDeskTop

act_open        jsr     GotoFirstMenu
                leax    s_open_ttl,pcr
                lbsr    ask_filename
                bcs     ao_x
                lbsr    open_user_dir
                bcs     ao_err
                leax    fname_buf,pcr
                stx     <r6
                jsr     FindFile
                bcs     ao_err
                leax    fname_buf,pcr   ; (2026-12-20: a picture is a record
                stx     <r0             ;   file, as TigerWRITE's documents)
                jsr     OpenRecordFile
                bcs     ao_err
                clra
                jsr     PointRecord
                bcs     ao_cl
                ; (2026-12-19: no direct screen access) the file read into
                ; the undo buffer, then swapped with the screen through the
                ; Display manager: the picture shown, the old one kept
                ; for Undo
                leax    undo_buf,pcr
                stx     <r7
                ldd     #SCREEN_SIZE
                std     <r2
                jsr     ReadRecord
ao_cl           pshs    cc
                jsr     CloseRecordFile
                puls    cc
                bcs     ao_err
                lbsr    pic_flip        ; (the file: as the screen keeps it)
                lbsr    pic_swap
                lbsr    draw_chrome
                jsr     ReDoMenu
ao_x            rts
ao_err
                leax    pt_recover,pcr  ; (loading File Tools may have cleared it)
                stx     recoverVector
                leax    s_ioerr,pcr
                stx     <r5
                leax    fname_buf,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_wall
act_save        jsr     GotoFirstMenu
                lbsr    save_undo       ; the picture read back before the
                                        ;   boxes (Undo then gives it as saved)
                leax    s_save_ttl,pcr
                lbsr    ask_filename
                bcs     ao_x
                lbsr    open_user_dir
                bcs     ao_err
                leax    fname_buf,pcr
                stx     <r0
                jsr     DeleteFile      ; replace if exists
                leax    fname_buf,pcr   ; (2026-12-20: the old SaveFile wrote
                stx     <r0             ;   a GEOS block chain, which an RBF
                leax    pt_hdr,pcr      ;   disk has no room for: "disk I/O
                stx     <r1             ;   error", or nothing found again;
                lda     #APPL_DATA      ;   now File Tools' new record file,
                sta     <r2L            ;   written as TigerWRITE's)
                lbsr    pt_ft
                lbcs    ao_err
                leax    fname_buf,pcr
                stx     <r0
                jsr     OpenRecordFile
                lbcs    ao_err
                lbsr    pic_flip        ; (the file: as the screen keeps it;
                clra                    ;   save_undo read the screen in)
                jsr     PointRecord
                bcs     as_cl
                leax    undo_buf,pcr
                stx     <r7
                ldd     #SCREEN_SIZE
                std     <r2
                jsr     WriteRecord
as_cl           pshs    cc
                jsr     CloseRecordFile
                lbsr    pic_flip        ; (the buffer as it was)
                puls    cc
                lbcs    ao_err
                rts

; File Tools' routine 8, as the Kernal's own entries call it (the gate
; takes the registers from the stack)
pt_ft           leas    -2,s
                pshs    d,x,y,u
                ldb     #8*3
                jmp     ftg_ix

; a picture file's header block: the kinds, its class, VLIR
pt_hdr          fcb     $44,3,$83,APPL_DATA,1
                fcb     $4D,16
                fcc     "TigerPaint V1.0 "
                fcb     0

open_user_dir   ldd     #0
                jsr     SetCurDir
                bcs     oud_x
                leax    s_userdir,pcr
                stx     <r6
                jsr     FindFile
                bcs     oud_ok          ; stay at root if no USER dir
                lda     <r1L
                deca
                ldb     <r1H
                jsr     SetCurDir
oud_ok          andcc   #~1
oud_x           rts

; (2026-12-20: on a 64K Color Computer 2 the box found no room to keep the
; picture under it and, as this program had no way to redraw it, was refused:
; no Save or Open box at all) the picture is copied to the undo buffer first
; and whatever the box could not keep is redrawn from that copy
ask_filename    stx     <r6
                lbsr    box_prep
                leax    fname_buf,pcr
                stx     <r5
                clr     fname_buf,pcr
                leax    dlg_fname,pcr
                stx     <r0
                jsr     DoDlgBox        ; (recoverVector stays: the error box after
                lda     sysDBData       ;   it needs it too; the screen has not
                                        ;   changed since the copy)
                cmpa    #OK             ; (2026-12-20: ENTER in the name's field
                beq     af_ok           ;   ends the box as DBGETSTRING, not OK,
                cmpa    #DBGETSTRING    ;   and was taken for Cancel: nothing was
                bne     af_can          ;   saved)
af_ok           tst     fname_buf,pcr
                beq     af_can
                andcc   #~1
                rts
af_can          orcc    #1
                rts

box_prep        lbsr    save_undo
                leax    pt_recover,pcr
                stx     recoverVector
                rts

; recoverVector: rows r2L..r2H, dot columns r3..r4 of the screen back from
; the undo buffer's copy
pt_recover      pshs    d,x,y,u
                ldd     <r3
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                pshs    b               ; the first byte column
                ldd     <r4
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                subb    ,s
                incb
                pshs    b               ; how many columns (1,s: the first)
                lda     <r2L
ptr_row         pshs    a
                ldb     #32
                mul
                addb    2,s
                adca    #0
                leax    undo_buf,pcr
                leax    d,x
                ldu     #SCREEN
                leau    d,u
                ldb     1,s
ptr_b           lda     ,x+
                sta     ,u+
                decb
                bne     ptr_b
                puls    a
                cmpa    <r2H
                beq     ptr_x
                inca
                bra     ptr_row
ptr_x           leas    2,s
                ldd     <r2             ; rows r2L to r2H (A = r2H here)
                exg     a,b
                lbsr    pt_dirty
                puls    d,x,y,u,pc

dlg_two         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,24,r5
                fcb     DBVARSTR,12,40,r6
                fcb     OK,2,72
                fcb     0

dlg_fname       fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,20,r6
                fcb     DBGETSTRING,12,38,r5,16
                fcb     OK,2,72
                fcb     CANCEL,12,72
                fcb     0

;----------------------------------------------------------------------
; Undo Buffer (6,144 bytes = full SCREEN snapshot)
;----------------------------------------------------------------------
; (2026-12-19) through the Display manager: DM_READ and DM_BLIT, never the
; screen's memory. The buffer is in GEOS's polarity (a set bit black); the
; picture files keep the screen's own (inverted): pic_flip turns one into
; the other.
save_undo       jsr     TempHideMouse
                bsr     pic_regs
                DM      DM_READ
                rts

do_undo         jsr     TempHideMouse
                bsr     pic_regs
                ldb     #0
                DM      DM_BLIT
                lbsr    draw_chrome
                jsr     ReDoMenu
                rts

; (2026-12-20: the deskTop's "view disk options" and the date stayed to the
; right of this program's menus) the menu bar's row white to the screen's
; right edge, as TigerWRITE does
clear_menubar   jsr     TempHideMouse
                clra
                jsr     SetPattern
                clr     <r2L
                lda     #MB_H-2
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jmp     Rectangle

; the whole picture: X = undo_buf, r1L/r1H its size, at (0, 0), no clip
pic_regs        leax    undo_buf,pcr
                lda     #PIC_BPR
                sta     <r1L
                lda     #PIC_H
                sta     <r1H
                ldd     #0
                std     <r3
                std     <r5
                clr     <r2L
                rts

; every byte of the undo buffer inverted (file <-> GEOS polarity)
pic_flip        pshs    d,x
                leax    undo_buf,pcr
                ldd     #SCREEN_SIZE
pf_l            com     ,x+
                subd    #1
                bne     pf_l
                puls    d,x,pc

; the screen and the undo buffer swapped, a row at a time through pic_row
pic_swap        jsr     TempHideMouse
                pshs    d,x,y,u
                leay    undo_buf,pcr
                lda     #PIC_BPR
                sta     <r1L
                lda     #1
                sta     <r1H
                ldd     #0
                std     <r3
                std     <r5
                clr     <r2L
ps_l            leax    pic_row,pcr     ; this row of the screen kept
                DM      DM_READ
                tfr     y,x             ; the buffer's row drawn
                clrb
                DM      DM_BLIT
                leax    pic_row,pcr     ; the kept row into the buffer
                ldb     #PIC_BPR
ps_c            lda     ,x+
                sta     ,y+
                decb
                bne     ps_c
                inc     <r2L
                lda     <r2L
                cmpa    #PIC_H
                blo     ps_l
                puls    d,x,y,u,pc

clear_canvas    jsr     TempHideMouse
                clra
                jsr     SetPattern
                lda     #CAN_Y0
                sta     <r2L
                lda     #CAN_Y1
                sta     <r2H
                ldd     #CAN_X0
                std     <r3
                ldd     #CAN_X1
                std     <r4
                jsr     Rectangle
                rts

;----------------------------------------------------------------------
; Chrome: Left Tool Strip + Artifact / B/W Palette Swatches
;----------------------------------------------------------------------
draw_chrome     jsr     TempHideMouse
                ; Clear left strip (x=0..25, y=13..191)
                clra
                jsr     SetPattern
                lda     #CAN_Y0
                sta     <r2L
                lda     #CAN_Y1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #PAL_W-1
                std     <r4
                jsr     Rectangle

                ; Vertical separator at x=25
                lda     #1
                jsr     SetPattern
                lda     #CAN_Y0
                sta     <r2L
                lda     #CAN_Y1
                sta     <r2H
                ldd     #PAL_W-1
                std     <r3
                std     <r4
                jsr     Rectangle

                ; Top menu divider at y=12 across full width
                lda     #MB_H-1
                sta     <r2L
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jsr     Rectangle

                lbsr    draw_tools
                lbsr    draw_palette
                rts

; Draw 10 tool buttons in 2 cols x 5 rows (x=1..12, 13..24; y=15..84, step 14)
draw_tools      clrb
dt_lp           stb     tmp_i,pcr
                lbsr    tool_rect       ; sets r2L..r4
                clra
                jsr     SetPattern
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                ; Draw 8x8 icon centered at (r3+2, r2L+3)
                ldb     tmp_i,pcr
                lda     #8
                mul
                leax    tool_icons,pcr
                leax    d,x
                ldd     <r3
                addd    #2
                lda     <r2L
                adda    #3
                lbsr    draw_icon_8x8
                ; Highlight if active tool
                lda     tmp_i,pcr
                cmpa    cur_tool,pcr
                bne     dt_nx
                lbsr    tool_rect
                jsr     InvertRectangle
dt_nx           ldb     tmp_i,pcr
                incb
                cmpb    #10
                blo     dt_lp
                rts

tool_rect       pshs    b
                tfr     b,a
                lsra                    ; row = i / 2
                ldb     #14
                mul
                addb    #15
                stb     <r2L
                addb    #12
                stb     <r2H
                puls    b
                bitb    #1
                bne     tr_r
                ldd     #1
                std     <r3
                ldd     #12
                std     <r4
                rts
tr_r            ldd     #13
                std     <r3
                ldd     #24
                std     <r4
                rts

; Draw 8 palette swatches (2x4 grid, y=90..145, step 14) + CLR/B/W toggle at y=150..162
draw_palette    jsr     TempHideMouse
                clrb
dp_lp           stb     tmp_i,pcr
                lbsr    swatch_rect     ; sets r2L..r4
                ; Clear & frame
                clra
                jsr     SetPattern
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle

                ; Fill interior (r2L+2..r2H-2, r3+2..r4-2) with swatch pattern
                inc     <r2L
                inc     <r2L
                dec     <r2H
                dec     <r2H
                ldd     <r3
                addd    #2
                std     <r3
                ldd     <r4
                subd    #2
                std     <r4
                ldb     tmp_i,pcr
                lbsr    fill_swatch_rect

                ; Highlight active swatch with extra outer/inner marker
                lda     tmp_i,pcr
                cmpa    cur_swatch,pcr
                bne     dp_nx
                lbsr    swatch_rect
                inc     <r2L
                dec     <r2H
                ldd     <r3
                addd    #1
                std     <r3
                ldd     <r4
                subd    #1
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
dp_nx           ldb     tmp_i,pcr
                incb
                cmpb    #8
                blo     dp_lp

                ; Draw mode toggle button ("CLR" / "B/W") at y=152..165, x=1..24
                clra
                jsr     SetPattern
                lda     #152
                sta     <r2L
                lda     #165
                sta     <r2H
                ldd     #1
                std     <r3
                ldd     #24
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                jsr     UseSystemFont
                leax    s_clr_btn,pcr
                tst     pal_mode,pcr
                beq     dp_bt
                leax    s_bw_btn,pcr
dp_bt           stx     <r0
                ldd     #4
                std     <r11
                lda     #162
                sta     <r1H
                jsr     PutString
                rts

swatch_rect     pshs    b
                tfr     b,a
                lsra                    ; row = i / 2
                ldb     #14
                mul
                addb    #90
                stb     <r2L
                addb    #12
                stb     <r2H
                puls    b
                bitb    #1
                bne     sr_r
                ldd     #1
                std     <r3
                ldd     #12
                std     <r4
                rts
sr_r            ldd     #13
                std     <r3
                ldd     #24
                std     <r4
                rts

; Fill r2L..r2H, r3..r4 using swatch B (0..7) in pal_mode
fill_swatch_rect
                pshs    b
                lda     <r2L
                sta     tmp_y,pcr
fsr_row         lda     tmp_y,pcr
                cmpa    <r2H
                bhi     fsr_done
                ldb     ,s              ; swatch idx
                lbsr    get_swatch_byte ; A = screen byte for row tmp_y
                sta     tmp_pat,pcr
                ldd     <r3
                std     tmp_x,pcr
fsr_px          ldd     tmp_x,pcr
                cmpd    <r4
                bhi     fsr_nr
                lda     tmp_y,pcr
                lbsr    plot_pat_px     ; plot pixel (D, A) from tmp_pat
                ldd     tmp_x,pcr
                addd    #1
                std     tmp_x,pcr
                bra     fsr_px
fsr_nr          inc     tmp_y,pcr
                bra     fsr_row
fsr_done        puls    b,pc

; Return A = screen byte pattern for swatch B (0..7) at row tmp_y
get_swatch_byte tst     pal_mode,pcr
                bne     gsb_bw
                ; Artifact Color Swatches (0..7):
                ; 0=Black($00), 1=White($FF), 2=Orange($AA), 3=Blue($55),
                ; 4=DkOrg($AA/$00), 5=LtOrg($AA/$FF), 6=DkBlu($55/$00), 7=LtBlu($55/$FF)
                cmpb    #0
                bne     ga_1
                clra
                rts
ga_1            cmpb    #1
                bne     ga_2
                lda     #$FF
                rts
ga_2            cmpb    #2
                bne     ga_3
                bra     ga_org
ga_3            cmpb    #3
                bne     ga_4
                bra     ga_blu
ga_4            cmpb    #4
                bne     ga_5
                lda     tmp_y,pcr
                lsra
                bcc     ga_org
                clra
                rts
ga_5            cmpb    #5
                bne     ga_6
                lda     tmp_y,pcr
                lsra
                bcc     ga_org
                lda     #$FF
                rts
ga_6            cmpb    #6
                bne     ga_7
                lda     tmp_y,pcr
                lsra
                bcc     ga_blu
                clra
                rts
ga_7            lda     tmp_y,pcr
                lsra
                bcc     ga_blu
                lda     #$FF
                rts
ga_org          lda     #$AA
                tst     art_phase,pcr
                beq     ga_ox
                lda     #$55
ga_ox           rts
ga_blu          lda     #$55
                tst     art_phase,pcr
                beq     ga_bx
                lda     #$AA
ga_bx           rts

gsb_bw          ; B/W Pattern Swatches (0..7), 8-row tables
                lslb
                lslb
                lslb                    ; B * 8
                lda     tmp_y,pcr
                anda    #7
                pshs    a
                addb    ,s+
                leax    bw_pats,pcr
                lda     b,x
                rts

; Plot single pixel (x=tmp_x, y=A) using bit (x&7) of tmp_pat (as the
; screen keeps it: a set bit white), with DrawPoint (2026-12-19: no direct
; screen access; carry set draws black, clear white)
plot_pat_px     pshs    a,b,x,y
                ldx     <r3             ; (r3, r11 the caller's: kept)
                ldb     <r11L
                pshs    b,x
                sta     <r11L
                ldd     tmp_x,pcr
                std     <r3
                lda     tmp_x+1,pcr
                anda    #7
                leax    bit_masks,pcr
                lda     a,x
                anda    tmp_pat,pcr
                bne     ppp_w
                andcc   #$F7            ; black: N clear, carry set
                orcc    #$01
                bra     ppp_d
ppp_w           andcc   #$F6            ; white: N and carry clear
ppp_d           jsr     DrawPoint
                puls    b,x
                stb     <r11L
                stx     <r3
                puls    a,b,x,y,pc

;----------------------------------------------------------------------
; Keyboard & Mouse Input
;----------------------------------------------------------------------
gp_key          lda     keyData
                cmpa    #KEY_ESC
                lbeq    act_quit
                cmpa    #'a'
                blo     gk_u
                cmpa    #'z'
                bhi     gk_u
                suba    #32
gk_u            cmpa    #'Q'
                lbeq    act_quit
                cmpa    #'Z'
                lbeq    do_undo
                cmpa    #'C'
                beq     gk_togpal
                cmpa    #'P'
                beq     gk_phase
                cmpa    #'1'
                blo     gk_x
                cmpa    #'8'
                bhi     gk_x
                suba    #'1'
                sta     cur_tool,pcr
                lbra    draw_tools
gk_togpal       lda     pal_mode,pcr
                eora    #1
                sta     pal_mode,pcr
                lbra    draw_palette
gk_phase        lda     art_phase,pcr
                eora    #1
                sta     art_phase,pcr
                lbra    draw_palette
gk_x            rts

gp_click        tst     <mouseData
                lbmi    gc_rel

                ; Press
                lda     <mouseYPos
                cmpa    #CAN_Y0
                blo     gk_x
                ldd     <mouseXPos
                cmpd    #CAN_X0
                bhs     gc_canvas

                ; Clicked left palette (x = 0..24)
                cmpa    #85
                blo     gc_tool
                cmpa    #90
                blo     gk_x
                cmpa    #146
                blo     gc_swatch
                cmpa    #152
                blo     gk_x
                cmpa    #165
                bhi     gk_x
                ; Toggle CLR / B/W mode
                lda     pal_mode,pcr
                eora    #1
                sta     pal_mode,pcr
                lbra    draw_palette

gc_tool         suba    #15
                bcs     gk_x
                clrb
gct_d           cmpa    #14
                blo     gct_r
                suba    #14
                incb
                bra     gct_d
gct_r           lslb                    ; row * 2
                ldx     <mouseXPos
                cmpx    #13
                blo     gct_ok
                incb
gct_ok          cmpb    #TL_UNDO
                bne     gct_set
                lbra    do_undo
gct_set         stb     cur_tool,pcr
                lbra    draw_tools

gc_swatch       suba    #90
                bcs     gk_x
                clrb
gcs_d           cmpa    #14
                blo     gcs_r
                suba    #14
                incb
                bra     gcs_d
gcs_r           lslb
                ldx     <mouseXPos
                cmpx    #13
                blo     gcs_ok
                incb
gcs_ok          cmpb    #8
                bhs     gk_x
                stb     cur_swatch,pcr
                lbra    draw_palette

gc_canvas       ; Press inside canvas (x >= CAN_X0, y >= CAN_Y0)
                lda     cur_tool,pcr
                cmpa    #TL_TEXT
                lbeq    do_text_tool

                lbsr    save_undo
                ldd     <mouseXPos
                std     start_x,pcr
                std     prev_x,pcr
                lda     <mouseYPos
                sta     start_y,pcr
                sta     prev_y,pcr
                lda     #1
                sta     is_drawing,pcr

                lda     cur_tool,pcr
                cmpa    #TL_SPRAY
                bhi     gc_x            ; Line/Circle/Rect/FRect draw on release
                lbsr    draw_brush_at
gc_x            rts

gc_rel          tst     is_drawing,pcr
                beq     gc_x
                clr     is_drawing,pcr
                lda     cur_tool,pcr
                cmpa    #TL_LINE
                lbeq    draw_line_shape
                cmpa    #TL_CIRCLE
                lbeq    draw_circle_shape
                cmpa    #TL_RECT
                lbeq    draw_rect_shape
                cmpa    #TL_FRECT
                lbeq    draw_frect_shape
                rts

; Continuous freehand / spray while button held
gp_tick         tst     is_drawing,pcr
                beq     gc_x
                lda     cur_tool,pcr
                cmpa    #TL_SPRAY
                bhi     gc_x
                lda     <mouseYPos
                cmpa    #CAN_Y0
                blo     gc_x
                ldd     <mouseXPos
                cmpd    #CAN_X0
                blo     gc_x
                cmpa    #TL_SPRAY
                beq     gt_spray
                cmpd    prev_x,pcr
                bne     gt_mv
                lda     <mouseYPos
                cmpa    prev_y,pcr
                beq     gc_x
gt_mv           ldd     prev_x,pcr
                std     line_x0,pcr
                lda     prev_y,pcr
                sta     line_y0,pcr
                ldd     <mouseXPos
                std     line_x1,pcr
                std     prev_x,pcr
                lda     <mouseYPos
                sta     line_y1,pcr
                sta     prev_y,pcr
                lbra    stroke_segment
gt_spray        lbra    draw_spray_at

;----------------------------------------------------------------------
; Canvas Drawing Primitives (respect Artifact Color & B/W Swatches)
;----------------------------------------------------------------------
; Plot brush stamp at (<mouseXPos, <mouseYPos)
draw_brush_at   ldd     <mouseXPos
                std     cur_px,pcr
                lda     <mouseYPos
                sta     cur_py,pcr
stamp_at        jsr     TempHideMouse
                lda     cur_tool,pcr
                cmpa    #TL_PENCIL
                beq     st_pencil
                cmpa    #TL_ERASER
                beq     st_eraser
                ; Brush: 4x4 stamp
                lda     #4
                bra     st_box
st_eraser       ; Eraser: 6x6 white stamp
                lda     #6
                sta     tmp_cnt,pcr
                ldb     #6
                bra     st_er_l
st_pencil       ; Pencil: 2x2 in Artifact mode (keeps color pure), 1x1 in B/W
                tst     pal_mode,pcr
                bne     st_p1
                lda     #2
                bra     st_box
st_p1           ldd     cur_px,pcr
                lda     cur_py,pcr
                lbra    plot_swatch_px

st_box          sta     tmp_cnt,pcr
                sta     tmp_cnt2,pcr
                lda     cur_py,pcr
                sta     tmp_y,pcr
stb_r           lda     tmp_y,pcr
                cmpa    #CAN_Y1
                bhi     stb_x
                ldd     cur_px,pcr
                std     tmp_x,pcr
                ldb     tmp_cnt2,pcr
stb_c           pshs    b
                ldd     tmp_x,pcr
                cmpd    #CAN_X0
                blo     stb_sk
                cmpd    #CAN_X1
                bhi     stb_sk
                lda     tmp_y,pcr
                lbsr    plot_swatch_px_xy
stb_sk          ldd     tmp_x,pcr
                addd    #1
                std     tmp_x,pcr
                puls    b
                decb
                bne     stb_c
                inc     tmp_y,pcr
                dec     tmp_cnt,pcr
                bne     stb_r
stb_x           rts

st_er_l         lda     cur_py,pcr
                sta     tmp_y,pcr
ste_r           lda     tmp_y,pcr
                cmpa    #CAN_Y1
                bhi     stb_x
                ldd     cur_px,pcr
                std     tmp_x,pcr
                ldb     #6
ste_c           pshs    b
                ldd     tmp_x,pcr
                cmpd    #CAN_X0
                blo     ste_sk
                cmpd    #CAN_X1
                bhi     ste_sk
                lda     #$FF
                sta     tmp_pat,pcr
                lda     tmp_y,pcr
                lbsr    plot_pat_px
ste_sk          ldd     tmp_x,pcr
                addd    #1
                std     tmp_x,pcr
                puls    b
                decb
                bne     ste_c
                inc     tmp_y,pcr
                dec     tmp_cnt,pcr
                bne     ste_r
                rts

; Spray 6 random dots in 9x9 around mouse
draw_spray_at   jsr     TempHideMouse
                lda     #6
                sta     tmp_cnt,pcr
dsa_l           lbsr    next_rnd
                anda    #7
                suba    #4
                sex
                addd    <mouseXPos
                cmpd    #CAN_X0
                blo     dsa_n
                cmpd    #CAN_X1
                bhi     dsa_n
                std     tmp_x,pcr
                lbsr    next_rnd
                anda    #7
                suba    #4
                adda    <mouseYPos
                cmpa    #CAN_Y0
                blo     dsa_n
                cmpa    #CAN_Y1
                bhi     dsa_n
                sta     tmp_y,pcr
                lbsr    plot_swatch_px_xy
dsa_n           dec     tmp_cnt,pcr
                bne     dsa_l
                rts

next_rnd        ldd     rng_seed,pcr
                lsra
                rorb
                bcc     nr_x
                eora    #$B4
nr_x            std     rng_seed,pcr
                tfr     b,a
                rts

; Plot pixel at (D, A) using cur_swatch
plot_swatch_px  std     tmp_x,pcr
                sta     tmp_y,pcr
plot_swatch_px_xy
                pshs    a,b
                ldb     cur_swatch,pcr
                lbsr    get_swatch_byte
                sta     tmp_pat,pcr
                lda     tmp_y,pcr
                lbsr    plot_pat_px
                puls    a,b,pc

; Bresenham segment from (line_x0, line_y0) to (line_x1, line_y1)
stroke_segment  jsr     TempHideMouse
                ldd     line_x0,pcr
                std     cur_px,pcr
                lda     line_y0,pcr
                sta     cur_py,pcr
                ; dx = abs(x1 - x0), sx = +1/-1
                ldd     line_x1,pcr
                subd    line_x0,pcr
                bpl     ss_dxp
                nega
                negb
                sbca    #0
                std     br_dx,pcr
                ldd     #-1
                bra     ss_sxs
ss_dxp          std     br_dx,pcr
                ldd     #1
ss_sxs          std     br_sx,pcr
                ; dy = -abs(y1 - y0), sy = +1/-1
                lda     line_y1,pcr
                suba    line_y0,pcr
                bhs     ss_dyp
                nega
                ldb     #-1
                bra     ss_sys
ss_dyp          ldb     #1
ss_sys          stb     br_sy,pcr
                clrb
                exg     a,b
                coma
                comb
                addd    #1              ; D = -abs(dy)
                std     br_dy,pcr
                addd    br_dx,pcr
                std     br_err,pcr

ss_lp           lbsr    stamp_at
                ldd     cur_px,pcr
                cmpd    line_x1,pcr
                bne     ss_step
                lda     cur_py,pcr
                cmpa    line_y1,pcr
                beq     ss_done
ss_step         ldd     br_err,pcr
                aslb
                rola                    ; e2 = 2 * err
                std     br_e2,pcr
                cmpd    br_dy,pcr
                blt     ss_y
                ldd     br_err,pcr
                addd    br_dy,pcr
                std     br_err,pcr
                ldd     cur_px,pcr
                addd    br_sx,pcr
                std     cur_px,pcr
ss_y            ldd     br_e2,pcr
                cmpd    br_dx,pcr
                bgt     ss_lp
                ldd     br_err,pcr
                addd    br_dx,pcr
                std     br_err,pcr
                lda     cur_py,pcr
                adda    br_sy,pcr
                sta     cur_py,pcr
                bra     ss_lp
ss_done         rts

draw_line_shape ldd     start_x,pcr
                std     line_x0,pcr
                lda     start_y,pcr
                sta     line_y0,pcr
                ldd     <mouseXPos
                std     line_x1,pcr
                lda     <mouseYPos
                sta     line_y1,pcr
                lbra    stroke_segment

; Normalize box (start_x, start_y) .. (<mouseXPos, <mouseYPos) into r2L..r4
norm_box        ldd     start_x,pcr
                cmpd    <mouseXPos
                bls     nb_xok
                ldd     <mouseXPos
                std     <r3
                ldd     start_x,pcr
                std     <r4
                bra     nb_y
nb_xok          std     <r3
                ldd     <mouseXPos
                std     <r4
nb_y            ldd     <r3
                cmpd    #CAN_X0
                bhs     nb_x0
                ldd     #CAN_X0
                std     <r3
nb_x0           lda     start_y,pcr
                cmpa    <mouseYPos
                bls     nb_yok
                lda     <mouseYPos
                sta     <r2L
                lda     start_y,pcr
                sta     <r2H
                rts
nb_yok          sta     <r2L
                lda     <mouseYPos
                sta     <r2H
                rts

draw_rect_shape lbsr    norm_box
                jsr     TempHideMouse
                ; Top & bottom edges
                lda     <r2L
                sta     tmp_y,pcr
                lbsr    hline_swatch
                lda     <r2H
                sta     tmp_y,pcr
                lbsr    hline_swatch
                ; Left & right edges
                ldd     <r3
                std     tmp_x,pcr
                lbsr    vline_swatch
                ldd     <r4
                std     tmp_x,pcr
                lbra    vline_swatch

hline_swatch    ldd     <r3
                std     tmp_x,pcr
hls_l           ldd     tmp_x,pcr
                cmpd    <r4
                bhi     hls_x
                lda     tmp_y,pcr
                lbsr    plot_swatch_px_xy
                ldd     tmp_x,pcr
                addd    #1
                std     tmp_x,pcr
                bra     hls_l
hls_x           rts

vline_swatch    lda     <r2L
                sta     tmp_y,pcr
vls_l           lda     tmp_y,pcr
                cmpa    <r2H
                bhi     hls_x
                lbsr    plot_swatch_px_xy
                inc     tmp_y,pcr
                bra     vls_l

draw_frect_shape
                lbsr    norm_box
                jsr     TempHideMouse
                ldb     cur_swatch,pcr
                lbra    fill_swatch_rect

; Midpoint circle centered at (start_x, start_y), radius = max(|dx|,|dy|)
draw_circle_shape
                jsr     TempHideMouse
                ldd     <mouseXPos
                subd    start_x,pcr
                bpl     dcs_ax
                nega
                negb
                sbca    #0
dcs_ax          std     br_dx,pcr
                lda     <mouseYPos
                suba    start_y,pcr
                bhs     dcs_ay
                nega
dcs_ay          clrb
                exg     a,b
                cmpd    br_dx,pcr
                bhs     dcs_r
                ldd     br_dx,pcr
dcs_r           tstb
                beq     dcs_x
                cmpb    #80
                bls     dcs_ok
                ldb     #80
dcs_ok          stb     cir_r,pcr       ; r (1..80)
                clra
                sta     cir_x,pcr
                stb     cir_y,pcr
                lda     #1
                suba    cir_r,pcr
                sex
                std     br_err,pcr
dcs_lp          lbsr    plot_octants
                lda     cir_x,pcr
                cmpa    cir_y,pcr
                bhs     dcs_x
                inc     cir_x,pcr
                ldd     br_err,pcr
                bpl     dcs_ge
                ldb     cir_x,pcr
                clra
                aslb
                rola
                addd    #1
                addd    br_err,pcr
                std     br_err,pcr
                bra     dcs_lp
dcs_ge          dec     cir_y,pcr
                ldb     cir_x,pcr
                subb    cir_y,pcr
                sex
                aslb
                rola
                addd    #1
                addd    br_err,pcr
                std     br_err,pcr
                bra     dcs_lp
dcs_x           rts

plot_octants    lda     cir_x,pcr
                ldb     cir_y,pcr
                bsr     po_4
                lda     cir_y,pcr
                ldb     cir_x,pcr
po_4            sta     tmp_ox,pcr
                stb     tmp_oy,pcr
                ; (+ox,+oy), (-ox,+oy), (+ox,-oy), (-ox,-oy)
                ldb     tmp_ox,pcr
                sex
                addd    start_x,pcr
                std     tmp_x,pcr
                lda     start_y,pcr
                adda    tmp_oy,pcr
                bsr     po_pt
                lda     start_y,pcr
                suba    tmp_oy,pcr
                bsr     po_pt
                ldd     start_x,pcr
                pshs    d
                ldb     tmp_ox,pcr
                sex
                std     tmp_dx,pcr
                puls    d
                subd    tmp_dx,pcr
                std     tmp_x,pcr
                lda     start_y,pcr
                adda    tmp_oy,pcr
                bsr     po_pt
                lda     start_y,pcr
                suba    tmp_oy,pcr
po_pt           cmpa    #CAN_Y0
                blo     po_x
                cmpa    #CAN_Y1
                bhi     po_x
                pshs    a
                ldd     tmp_x,pcr
                cmpd    #CAN_X0
                blo     po_x2
                cmpd    #CAN_X1
                bhi     po_x2
                puls    a
                lbra    plot_swatch_px_xy
po_x2           puls    a
po_x            rts

; Text tool: click canvas, type string with GetNextChar
do_text_tool    lbsr    save_undo
                jsr     UseSystemFont
                ldd     <mouseXPos
                std     <r11
                lda     <mouseYPos
                sta     <r1H
dtt_lp          jsr     GetNextChar
                tsta
                beq     dtt_lp
                cmpa    #CR
                beq     dtt_x
                cmpa    #KEY_ESC
                beq     dtt_x
                cmpa    #$20
                blo     dtt_lp
                cmpa    #$7E
                bhi     dtt_lp
                sta     tmp_ch,pcr
                clr     tmp_ch+1,pcr
                leax    tmp_ch,pcr
                stx     <r0
                jsr     PutString
                bra     dtt_lp
dtt_x           rts

; Plot 1-bit 8x8 icon (B=x, A=y, X=8 bytes): black where set, through
; DM_BLIT (2026-12-19: no direct screen access)
draw_icon_8x8   pshs    d,x,y,u
                sta     <r2L
                clra
                std     <r3
                ldd     #$0108          ; (r1H first) 8 high, 1 byte wide
                stb     <r1H
                sta     <r1L
                ldd     #0
                std     <r5
                ldb     #1
                DM      DM_BLIT
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; Static Tables & Icons
;----------------------------------------------------------------------
; (0.789) rows A to B written straight to the screen: tell the video
; driver, so a colour desk on a Color Computer 3 shows them now (g_dirty
; is an RTS otherwise). IRQs held for the call, as it asks.
pt_dirall       ldd     #191
pt_dirty        pshs    cc
                orcc    #$50
                jsr     g_dirty
                puls    cc,pc

bit_masks       fcb     $80,$40,$20,$10,$08,$04,$02,$01

; 8x8 tool icons (Pencil, Brush, Eraser, Spray, Line, Circle, Rect, FillRect, Text, Undo)
tool_icons      ; 0: Pencil
                fcb     $06,$0E,$1C,$38,$70,$E0,$C0,$80
                ; 1: Brush
                fcb     $18,$3C,$7E,$7E,$3C,$18,$18,$18
                ; 2: Eraser
                fcb     $00,$3E,$7F,$7F,$7F,$7F,$3E,$00
                ; 3: Spray
                fcb     $42,$10,$84,$28,$00,$3C,$3C,$3C
                ; 4: Line
                fcb     $80,$40,$20,$10,$08,$04,$02,$01
                ; 5: Circle
                fcb     $3C,$42,$81,$81,$81,$81,$42,$3C
                ; 6: Rect
                fcb     $FF,$81,$81,$81,$81,$81,$81,$FF
                ; 7: FillRect
                fcb     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
                ; 8: Text
                fcb     $FF,$18,$18,$18,$18,$18,$18,$3C
                ; 9: Undo
                fcb     $10,$30,$7E,$FF,$71,$11,$02,$3C

; 8 B/W patterns (GEOS-style monochrome patterns, 0=white bit 1, 1=black bit 0)
bw_pats         ; 0: Solid Black
                fcb     $00,$00,$00,$00,$00,$00,$00,$00
                ; 1: Solid White
                fcb     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
                ; 2: 50% Grey
                fcb     $AA,$55,$AA,$55,$AA,$55,$AA,$55
                ; 3: 25% Light
                fcb     $FF,$DD,$FF,$77,$FF,$DD,$FF,$77
                ; 4: 75% Dark
                fcb     $00,$22,$00,$88,$00,$22,$00,$88
                ; 5: H-Stripe
                fcb     $00,$FF,$00,$FF,$00,$FF,$00,$FF
                ; 6: V-Stripe
                fcb     $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA
                ; 7: Diagonal
                fcb     $77,$BB,$DD,$EE,$77,$BB,$DD,$EE

s_clr_btn       fcn     "CLR"
s_bw_btn        fcn     "B/W"
s_about1        fcn     "TigerPAINT for TIGER"
s_about2        fcn     "Artifact Color & B/W Swatches"
s_help1         fcn     "Tools: 1-8  Z=Undo  C=Clr/BW"
s_help2         fcn     "P=Swap Phase  Q/Esc=Quit"
s_open_ttl      fcn     "Open Picture:"
s_save_ttl      fcn     "Save Picture:"
s_userdir       fcn     "USER"
s_ioerr         fcn     "Disk I/O error:"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace (allocated in RAM after mod_end via header M_MEM)
;----------------------------------------------------------------------
ws_start        equ     mod_end
cur_tool        equ     ws_start+0
cur_swatch      equ     cur_tool+1
pal_mode        equ     cur_swatch+1    ; 0=Artifact Color, 1=B/W
art_phase       equ     pal_mode+1
is_drawing      equ     art_phase+1
start_y         equ     is_drawing+1
prev_y          equ     start_y+1
cur_py          equ     prev_y+1
line_y0         equ     cur_py+1
line_y1         equ     line_y0+1
tmp_i           equ     line_y1+1
tmp_y           equ     tmp_i+1
tmp_pat         equ     tmp_y+1
tmp_a           equ     tmp_pat+1
tmp_cnt         equ     tmp_a+1
tmp_cnt2        equ     tmp_cnt+1
tmp_gbyte       equ     tmp_cnt2+1
cir_r           equ     tmp_gbyte+1
cir_x           equ     cir_r+1
cir_y           equ     cir_x+1
tmp_ox          equ     cir_y+1
tmp_oy          equ     tmp_ox+1
br_sy           equ     tmp_oy+1
tmp_ch          equ     br_sy+1         ; 2 bytes
rng_seed        equ     tmp_ch+2        ; 2 bytes
start_x         equ     rng_seed+2      ; 2 bytes
prev_x          equ     start_x+2       ; 2 bytes
cur_px          equ     prev_x+2        ; 2 bytes
tmp_x           equ     cur_px+2        ; 2 bytes
tmp_dx          equ     tmp_x+2         ; 2 bytes
line_x0         equ     tmp_dx+2        ; 2 bytes
line_x1         equ     line_x0+2       ; 2 bytes
br_dx           equ     line_x1+2       ; 2 bytes
br_dy           equ     br_dx+2         ; 2 bytes
br_sx           equ     br_dy+2         ; 2 bytes
br_err          equ     br_sx+2         ; 2 bytes
br_e2           equ     br_err+2        ; 2 bytes
fname_buf       equ     br_e2+2         ; 18 bytes
hdr_buf         equ     fname_buf+18    ; 256 bytes
undo_buf        equ     hdr_buf+256     ; 6144 bytes
pic_row         equ     undo_buf+SCREEN_SIZE ; 32: a row, for pic_swap
ws_end          equ     pic_row+PIC_BPR
