; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; desktop.asm - TIGER DeskTop Application (Phase 3 Shell)
; CoCo 2 Level 1: 256x192 monochrome / artifact color
; Implementing the approved CoCo2-2line design canvas
;----------------------------------------------------------------------

                include "dticons.inc"
                include "dtdrive.inc"

; Patterns: black and white first (2026-10-31: 2-colour PMODE 4 is
; the default; artifact colour is an option). GEOS pattern numbers.
DT_PAT_DESK     equ     2               ; desk: GEOS's 50% grey (crisp in black and white;
                                        ;   composite turns it to colour: dt_pat_desk)
DT_PAT_SEL      equ     1               ; selected drive frame, logo: black
DT_PAT_OWN      equ     $80             ; the deskTop's 2x2 grey (kept for an
                                        ;   artifact-colour option; looked like
                                        ;   160x192 to 2026-11-01)
DT_PAT_TITLE    equ     9               ; window title bar: horizontal stripes
DT_PAT_BAR      equ     2               ; capacity bar, used part

; The window's record (0.649; docs/desktop-split.md, stage 4): every
; variable of the File Manager's window, in one block - kept together so
; it can be a window's own (several windows: one record each), and so the
; File Manager can take it over. Its groups as they were, in their order.
dt_wrec
dt_selected     fcb     $FF             ; $FF = none, 0..7 = selected slot
dt_file_count   fcb     0               ; number of files in dt_names
dt_cur_page     fcb     0               ; 0 = page 1
dt_cur_drive    fcb     $FF             ; 0 = A, 1 = B ($FF: the system drive)
dt_slot_x       fdb     0               ; the slot's centre x (icon and label)
dt_slot_y       fcb     0
dt_slot_col     fcb     0
dt_nodesk       fcb     0               ; (0.657) dt_draw_all: the desk just drawn
dt_win_open     fcb     0               ; the disk window is open (DT_WOPEN)
dt_ti           fcb     0
dt_rtag         fcb     $FF,$FF,$FF,$FF ; the row in each four places
dt_wn           fcb     0               ; files wanted:
dt_wi           zmb     8               ;   each one's number in the folder,
dt_ws           zmb     8               ;   its place ($FF: done)
dt_wb           fcb     0
dt_wx           fcb     0
dt_wc           fcb     0
dt_wk           fcb     0
dt_wnx           fcb     0               ; the walk: the next file's number
dt_wst          fcb     0               ;   (0: not started)
dt_wbad         fcb     0
dt_loaded       fcb     0               ; the list below is of a disk
dt_stamp        fdb     0               ;   (its DiskStamp, drive, name)
dt_ld_drive     fcb     0
dt_ld_name      zmb     16
dt_names        zmb     DT_MAXF*17      ; the file names (17 bytes each)

dt_ftype        zmb     DT_MAXF         ; per file: its GEOS type (OS-9: DT_OS9_*)
dt_icv          zmb     DT_MAXF         ; per file: 0 not read, 1 its header
                                        ;   icon cached, 2 none (built-in)
dt_hdr          zmb     DT_MAXF*2       ; per file: its header's track/sector
dt_fde          zmb     30              ; a directory entry for GetFHdrInfo
dt_drag         fcb     0               ; 0 none, 1 armed, 2 dragging
dt_dg_slot      fcb     0
dt_dg_x0        fdb     0               ; where the press was
dt_dg_y0        fcb     0
dt_dg_ix        fdb     0               ; the icon's top left
dt_dg_iy        fcb     0
dt_dg_lx        fdb     0               ; the pointer when last placed
dt_dg_ly        fcb     0
dt_slot_ic      zmb     16              ; each slot's icon (BitmapUp form)
dt_kb           fdb     0               ; the keys: their pages,
dt_kpg           fcb     0               ;   how many,
dt_ew           fcb     0               ;   a key's size
dt_kt           fcb     0
dt_gap          fcb     0
dt_view         fcb     0
dt_vn           fcb     0
dt_si           fcb     0
dt_sj           fcb     0
dt_sb           fcb     0
WR_SIZE         equ     *-dt_wrec       ; (its size)

; DeskTop variables
dt_ndrives      fcb     2               ; drives shown (numDrives)
dt_dkind        zmb     4               ; their kinds shown (driveType)
dt_clk_slot     fcb     0
dt_acd          fdb     0               ; the folder an accessory left behind
dt_name_buf     zmb     18
dt_files_buf    zmb     12
ui_rec          zmb     UR_SIZE         ; the UI Library's record (0.536)
dt_free_sec     fdb     0
dt_bar_l        fdb     0               ; footer: capacity bar left, right
dt_lw           fdb     0               ; a label's width
dt_dmode        fcb     0               ; nonzero: selection update of one slot
dt_total_sec    fdb     0               ; the disk's size, from CalcBlksFree
dt_dkptr        fdb     0               ; GetPtrCurDkNm's answer

; The module's entry (module header in apps/desktop.asm): draw the
; deskTop, make it the back screen too, then run (app_start).
; The deskTop is drawn out of sight (2026-11-01: the half-drawn
; screen showed during start-up, the menu missing): what is on the screen
; is copied to the background buffer and shown from there while the
; deskTop draws to the screen alone; app_start shows the screen once the
; menu is up.
dt_entry        lda     DTK_V           ; (0.638) a fresh start: no folder
                cmpa    #$5A            ;   names kept
                beq     de_k
                lda     #$FF
                sta     DT_PATHD
                clr     DT_WOPEN        ; (0.652) and no window: a bare desk
                sta     DT_CURDRV       ; (0.720) and the system drive
de_k            lda     DT_WOPEN        ;   (2026-11-15); after a
                sta     dt_win_open,pcr ;   program, as it was
                lda     DT_CURDRV       ; (0.720) the drive it was on (a tester:
                cmpa    numDrives       ;   a program opened from drive B came
                blo     de_kd           ;   back to drive A's window); one no
                lda     #$FF            ;   longer set up: the system drive
de_kd           sta     dt_cur_drive,pcr
                jsr     GetCurDir       ; a program went to another folder:
                std     dt_acd,pcr      ;   (2026-12-30: where Programs left it)
                cmpd    DT_PATHC        ;   the names not its (the top)
                beq     de_k2
                clr     DT_PATHN
de_k2           tst     diskChanged     ; a utility changed a disk: show
                beq     de_d            ;   that drive (Format, Erase: the
                lda     utilDrive       ;   user, 2026-11-01)
                sta     dt_cur_drive,pcr
                clr     dt_loaded,pcr
de_d            tst     diskChanged     ; (the menus and the Trash again)
                beq     de_d2
                inc     dt_ap_dirty,pcr
de_d2           clr     diskChanged
                lda     dt_cur_drive,pcr ; (first time: the system drive, 0.546:
                bpl     de_d3           ;   a hard drive with System on it)
                lda     sysDrv
                sta     dt_cur_drive,pcr
de_d3           lda     dt_cur_drive,pcr ; its drive again (an application may
                sta     DT_CURDRV       ;   have left another selected)
                jsr     SetDevice
                lda     numDrives       ; the drives configured (Settings)
                sta     dt_ndrives,pcr
                ldd     driveType
                std     dt_dkind,pcr
                ldd     driveType+2
                std     dt_dkind+2,pcr
                lda     DTK_V           ; (2026-12-28) a fresh start: where
                cmpa    #$5A            ;   the desk's icons were put
                beq     de_pl
                clra
                lbsr    fm_places
                clra
                clrb
                std     dt_wpy           ; (and the window at its first place)
                std     dt_wpx+1
de_pl
                bsr     dt_layout
                lda     #$80            ; (one screen since 0.525: drawn in
                sta     <dispBufferOn   ;   place)
                lda     #DT_PAT_DESK    ; the desk alone first, as C64 GEOS
                lbsr    dt_setpat       ;   shows before its deskTop; the
                clr     <r2L            ;   disk is read while only it shows,
                lda     dt_sbt,pcr       ;   then all is drawn at once (the
                sta     <r2H            ;   user, 2026-11-08: the window was
                ldd     #0              ;   seen empty while the disk was
                std     <r3             ;   read)
                ldd     dt_sr,pcr
                std     <r4
                lbsr    dt_drect
                tst     dt_win_open,pcr
                beq     de_ns
                lbsr    dt_load_files
                bra     de_dr
de_ns           ldb     dt_cur_drive,pcr ; (2026-12-31) a hard drive's name is on
                ldx     #driveType      ;   its icon from the start, not only once
                ldb     b,x             ;   it was opened
                bitb    #DRV_KIND
                beq     de_nn
                jsr     OpenDisk
                lbsr    dt_keep_name
de_nn           lbsr    dt_sysapps      ; (0.659) no window: the menus anyway
de_dr           inc     dt_nodesk,pcr   ; (0.657; 2026-11-17: at
                lbsr    dt_draw_all     ;   start-up the desk, a wallpaper read
                                        ;   from the disk, was drawn twice)
                lbsr    dt_menu_on
                lbra    app_start

; The whole screen again, menu bar included (the artifact colour choice
; redrew the desk without the bar: 2026-11-01). It is also the
; deskTop's recoverVector (0.525): what the save-under area could not
; keep, the deskTop draws again
dt_redraw_all   lbsr    dt_draw_all
                tst     barRows         ; (the task bar: the window drew it)
                bne     dtra_x
                jmp     ReDoMenu
dtra_x          rts

; Lay out what depends on the system font's widths (2026-11-01:
; the 2-pixel font is about a quarter wider): the menu bar is as wide as its
; titles (the Kernal gives each 4 + width + 3 pixels), and the clock box
; takes the rest of the top line
; (2026-12-19) the desk's edges from the screen's size (scrWidth,
; scrHeight): the drives' column and the Trash at the right, the Printer
; and the Trash at the bottom, the clock at the top right. Nothing grows: a
; bigger screen is more desk (as Windows 3.1 at 1024 x 768). The figures
; in the comments are 256 x 192's.
dt_layout       ldd     scrWidth
                subd    #1
                std     dt_sr,pcr       ; the right edge (255)
                subd    #1
                std     dt_bl_max,pcr   ; labels kept left of it (254)
                addd    #1
                subd    #31             ; the drives and the Trash: byte column 28
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     dt_trc,pcr
                lbsr    dt_bar_on       ; (2026-12-30) the task bar's rows at
                lda     scrHeight       ;   the foot aren't the desk's
                suba    barRows
                deca
                sta     dt_sbt,pcr       ; the bottom row (191)
                suba    #34
                sta     dt_iy,pcr       ; the lowest icons' top (157)
                tst     barRows         ; (2026-12-30: the task bar has the clock,
                beq     dly_t           ;   and each window its menus, as CUA has
                ldd     scrWidth        ;   it: no line at the top)
                std     dt_clk_l,pcr
                lbra    dt_menu_cut
dly_t           jsr     UseSystemFont
                ldd     #0
                std     dt_lw,pcr
                leax    app_menu,pcr
                ldb     6,x
                andb    #$1F            ; the number of titles
                leax    7,x
dly_lp          pshs    b,x
                ldd     ,x
                lbsr    dt_abs
                tfr     d,x
                lbsr    dt_strw
                addd    #7
                addd    dt_lw,pcr
                std     dt_lw,pcr
                puls    b,x
                leax    5,x
                decb
                bne     dly_lp
                ldx     thmPtr          ; (2026-12-20) the clock, an object of
                beq     dly_c           ;   its own: a theme may leave it out
                ldb     DT_THCLK,x      ;   (the bar then reaches the right
                bitb    #1              ;   edge, the box off the screen)
                beq     dly_c
                ldd     scrWidth
                subd    #1
                std     app_menu+4,pcr
                std     trash_menu+4,pcr
                addd    #3
                std     dt_clk_l,pcr
                rts
dly_c           ldd     scrWidth        ; (2026-12-19) the clock at the
                subd    #DT_CLKW+3      ;   right, sliding with the screen's
                cmpd    dt_lw,pcr       ;   width: the bar reaches it, or
                bhs     dly_w           ;   further if the titles need it
                ldd     dt_lw,pcr       ;   (the box then narrower: the UI
dly_w           std     app_menu+4,pcr  ;   Library shows less). The bar's
                                        ;   right edge
                std     trash_menu+4,pcr ; (the Trash's bar: the same)
                addd    #3              ; 2 pixels of desk, then the clock
                std     dt_clk_l,pcr
                rts

dt_clk_l        fdb     184             ; the clock box's left edge
DT_CLKW         equ     96              ; (2026-12-20) its widest: the date and
                                        ;   the time with AM or PM ("full", as
                                        ;   GEOS shows it)
DT_THCLK        equ     14              ; the theme's TH_CLOCK (include/theme.inc)
dt_sr           fdb     255             ; (2026-12-19, dt_layout) the desk's
                                        ;   right edge, the drives' and the
dt_trc          fcb     28              ;   Trash's byte column, the bottom
dt_sbt          fcb     191             ;   row, the lowest icons' top
dt_iy           fcb     157

; X = a label, A = 1 reversed (else plain), B = its baseline, dt_bl_cx =
; the x to centre it on -> drawn in a box sized to the text (the font's
; height), kept within x dt_bl_min..dt_bl_max
; (2026-12-27: in the names' font, dt_small; the system font after)
dt_lbl_at       lbsr    dt_small
                stx     dt_bl_s,pcr
                sta     dt_bl_rev,pcr
                stb     dt_bl_y,pcr
                clr     <currentMode
                lbsr    dt_strw
                std     dt_bl_w,pcr
                lsra
                rorb
                pshs    d
                ldd     dt_bl_cx,pcr
                subd    ,s++
                pshs    d
                addd    dt_bl_w,pcr
                cmpd    dt_bl_max,pcr
                puls    d
                ble     dla_1
                ldd     dt_bl_max,pcr
                subd    dt_bl_w,pcr
dla_1           cmpd    dt_bl_min,pcr
                bge     dla_2
                ldd     dt_bl_min,pcr
dla_2           std     dt_bl_x,pcr
                subd    #1
                std     <r3
                addd    dt_bl_w,pcr
                addd    #1
                std     <r4
                lda     dt_bl_y,pcr
                suba    <baselineOffset
                deca
                sta     <r2L
                adda    <curHeight
                inca
                sta     <r2H
                lda     dt_bl_rev,pcr
                lbsr    dt_setpat
                jsr     Rectangle
                ldd     dt_bl_x,pcr
                std     <r11
                lda     dt_bl_y,pcr
                sta     <r1H
                ldx     dt_bl_s,pcr
                stx     <r0
                lda     dt_bl_rev,pcr
                beq     dla_3
                lda     #SET_REVERSE
dla_3           sta     <currentMode
                jsr     PutString
                clr     <currentMode
                jmp     UseSystemFont
; the names' font from here on (every register and r0 kept): the system
; font, or TIGER 5 if Display's "Icon names" is Small (vidCfg+3)
dt_small        tst     vidCfg+3
                bne     dsm_5
                pshs    d,x,y,u
                jsr     UseSystemFont
                puls    d,x,y,u,pc
dsm_5           pshs    d,x,y,u
                ldd     <r0
                pshs    d
                leax    tiger5_rec,pcr
                stx     <r0
                jsr     LoadCharSet
                puls    d
                std     <r0
                puls    d,x,y,u,pc
dt_bl_s         fdb     0
dt_bl_cx        fdb     0
dt_bl_x         fdb     0
dt_bl_w         fdb     0
dt_bl_min       fdb     1
dt_bl_max       fdb     254
dt_bl_rev       fcb     0
dt_bl_y         fcb     0

; Draw the whole deskTop screen
dt_draw_all     clra                    ; (0.673) what is drawn now: the
                ldb     vidCfg          ;   screen, the background, the
                std     dt_vseen,pcr    ;   wallpaper (dt_tick then does not
                ldd     vidCfg+2        ;   draw it all again)
                std     dt_vseen+2,pcr
                ldd     vidCfg+4
                std     dt_vseen+4,pcr
                lda     #$FF            ; nothing selected on (re)entry: the
                sta     dt_selected,pcr ;   icon last opened came back selected
                ; 1. Desk surface: the desk pattern (not when just drawn)
                tst     dt_nodesk,pcr
                beq     dda_d
                clr     dt_nodesk,pcr
                bra     dda_t
dda_d           lda     #DT_PAT_DESK
                lbsr    dt_setpat
                clr     <r2L
                lda     dt_sbt,pcr
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     dt_sr,pcr
                std     <r4
                lbsr    dt_drect

dda_t           tst     barRows
                bne     dda_nt
                ; 2. The top line (TIGER's UI, 0.527): white across the
                ; screen with one line under it; the menu bar (the Kernal's)
                ; and the clock (no box) share it
                clra
                lbsr    dt_setpat
                clr     <r2L
                lda     #12
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     dt_sr,pcr
                std     <r4
                jsr     Rectangle
                lda     #12
                sta     <r11L
                lda     #$FF
                jsr     HorizontalLine

                lbsr    dt_clock_draw   ; the time (dt_clock_draw)
dda_nt

                ; 4. The desk's icons (2026-12-28: each where it was put): under
                ; the window, so all of them, covered or not
                inc     dt_objw,pcr
                ldb     #DO_LAST
dda_ob          pshs    b
                lbsr    dt_obj_draw
                puls    b
                decb
                bpl     dda_ob
                clr     dt_objw,pcr

                lbsr    dt_bar          ; the task bar

                ; 5. The disk window, when open
                tst     dt_win_open,pcr
                lbne    dt_draw_wins
                rts

; Two windows (2026-12-28), on a system that runs from a hard drive or a card:
; the front one is the window's record above; the one behind keeps only where
; it is and what it shows, and is read again when it comes to the front. Its
; picture stays on the screen meanwhile.
w2_on           fcb     0               ; there is one
w2_dv           fcb     0               ; its drive,
w2_dir          fdb     0               ;   folder (0 the top),
w2_vw           fcb     0               ;   view,
w2_pn           fcb     0               ;   the folders' names on the way down
w2_y            fcb     0               ;   its place (as dt_wpy, dt_wpx, dt_wpc)
w2_x            fdb     0
w2_c            fcb     0
w2_path         zmb     8*17
; all the windows, from the back
dt_draw_wins    tst     w2_on,pcr
                lbeq    dt_draw_window
                bsr     dt_w2front
; the one behind to the front
dt_w2front      bsr     dt_w2swap
                lbra    dt_draw_window
; the two change places
dt_w2swap       lda     dt_cur_drive,pcr
                lbsr    dt_setd
                jsr     GetCurDir
                ldx     w2_dir,pcr
                std     w2_dir,pcr
                pshs    x
                leax    dt_cur_drive,pcr
                leay    w2_dv,pcr
                bsr     dt_x1
                leax    dt_view,pcr
                leay    w2_vw,pcr
                bsr     dt_x1
                ldx     #DT_PATHN
                bsr     dt_x1           ; (w2_pn)
                ldx     #dt_wpy
                ldb     #4
                bsr     dt_xb           ; (w2_y, w2_x, w2_c)
                ldx     #DT_PATH
                ldb     #8*17
                bsr     dt_xb           ; (w2_path)
                clr     dt_loaded,pcr
                lda     #$FF
                sta     dt_selected,pcr
                lda     dt_cur_drive,pcr
                sta     DT_CURDRV
                sta     DT_PATHD
                bsr     dt_setd
                jsr     OpenDisk
                puls    d
                jmp     SetCurDir
dt_x1           ldb     #1
dt_xb           lda     ,x
                pshs    a
                lda     ,y
                sta     ,x+
                puls    a
                sta     ,y+
                decb
                bne     dt_xb
                rts
; A = a drive, the window open: a second one for it, a little down and to the
; right
dt_w2new        sta     w2_dv,pcr
                inc     w2_on,pcr
                ldd     #0
                std     w2_dir,pcr
                sta     w2_pn,pcr
                lda     dt_view,pcr
                sta     w2_vw,pcr
                lda     dt_wpy
                adda    #24
                ldb     dt_sbt,pcr      ; (its foot above the desk's: 66)
                subb    #DT_WB+1
                pshs    b
                cmpa    ,s+
                bls     dwn_y
                clra
dwn_y           sta     w2_y,pcr
                ldd     dt_wpx
                addd    #16
                cmpb    #40
                bls     dwn_x
                clrb
dwn_x           std     w2_x,pcr
                lsrb
                lsrb
                lsrb
                stb     w2_c,pcr
                lbra    dt_w2front
; the window's drive, for the disk calls
dt_setdev       lda     dt_cur_drive,pcr
dt_setd         adda    #8              ; (A = the drive)
                jmp     SetDevice
; carry set: the pointer is in the window behind
dt_inw2         tst     w2_on,pcr
                beq     diw_no
                ldd     <mouseXPos
                subd    w2_x,pcr
                subd    #DT_WL
                cmpd    #DT_WR+2-DT_WL
                bhs     diw_no
                lda     <mouseYPos
                suba    w2_y,pcr
; A = a row, less the window's place: carry set: in it
dt_yin          tst     barRows         ; (its title is higher, dt_up)
                bne     dyi_b
                suba    #DT_WT
                cmpa    #DT_WB+2-DT_WT
                rts
dyi_b           suba    #DT_WT-DT_MR
                cmpa    #DT_WB+2-DT_WT+DT_MR
                rts
diw_no          andcc   #~CC_C
                rts

; The disk window (TIGER's UI, 0.527; docs/ui-design.md): a rounded box
; x DT_WL..DT_WR, y DT_WT..DT_WB with a 1-pixel shadow.
;   y 16..25    the title bar: "B: DISKNAME" reversed on black; the close
;               box (an X) at the right
;   y 27..35    the folder line: the up button at the left, then the path
;               within the disk ("/USER/Letters"), cut from the left
;   y 38..111   the icons, two rows of four, names on one line
;   y 114..123  the status line: "n files  nnnK free", the pages "< 1/2 >"
; With the task bar (2026-12-30) the title is DT_MR rows higher, where the menu
; bar's line was, and the window's own menus have the rows between it and the
; folder line; from there down it is the same
DT_MR           equ     13
DT_WL           equ     3
DT_WT           equ     15
DT_WR           equ     214
DT_WB           equ     124
dt_draw_window
                lbsr    dt_wrect
                fcb     DT_WT,DT_WB,DT_WL,DT_WR
                lbsr    dt_up
                UI      UI_FRAME        ; (0.536: the UI Library)
                ldd     #(DT_WT+22)*256+2 ; (0.551) the scroll bar: from the
                adda    dt_wpy
                std     ui_rec+UR_PGT,pcr ;   folder line's rule; the track
                                        ;   turns 2 rows (a page)
                lda     #1              ; the rules (the up button: the UI
                lbsr    dt_setpat       ;   Library's path line, 0.542)
                leax    dt_wchrome,pcr
                bsr     dt_wrule
                bsr     dt_wrule
                lbsr    dt_load_files   ; (OpenDisk: the name as it is now,
                lbsr    dt_update_title_badge ; for the title and the
                lbsr    dt_draw_drives  ;   drive's label)
                lbsr    dt_draw_footer
                lbsr    dt_draw_grid
                tst     barRows
                beq     dt_wrl_x
                lbsr    dt_menu_on      ; its menus, on its own line
                lbra    dt_bar
dt_wrl_x        rts
dt_wrule        lbsr    dt_wrx
                pshs    x
                jsr     Rectangle
                puls    x,pc

DT_GRID_Y0      equ     DT_WT+23        ; the icon area's rows (38..111)
DT_GRID_Y1      equ     DT_WB-13
DT_ROW0_Y       equ     DT_WT+25        ; icon tops of the two rows: an icon
DT_ROW1_Y       equ     DT_WT+57        ;   (21) and its name (one line)
DT_LBL_W        equ     46              ; a name's widest (0.551: a slot is
                                        ;   48, the scroll bar at the right)
DT_SBX          equ     DT_WR-12        ; the scroll bar's line

dt_wchrome      fcb     DT_WT+22,DT_WT+22,DT_WL+1,DT_WR-1 ; under the folder line
                fcb     DT_WB-11,DT_WB-11,DT_WL+1,DT_WR-1 ; over the status line

; (2026-12-28) the window is DT_WL.. DT_WB moved by dt_wpx dots (a multiple of
; 8; dt_wpc: in bytes) and dt_wpy rows. dt_wrect: the four bytes after the call
; (top, bottom, left, right) -> r2L/r2H, r3/r4, moved with it. X is kept
dt_wrect        pshs    d,x
                ldx     4,s
                bsr     dt_wrx
                stx     4,s
                puls    d,x,pc
dt_wrx          ldd     ,x++
                adda    dt_wpy
                addb    dt_wpy
                sta     <r2L
                stb     <r2H
                clra
                ldb     ,x+
                addd    dt_wpx
                std     <r3
                clra
                ldb     ,x+
                addd    dt_wpx
                std     <r4
                rts
; the box in r2L up to the title, where that is higher
dt_up           tst     barRows
                beq     dup_x
                lda     <r2L
                suba    #DT_MR
                sta     <r2L
dup_x           rts
; the pointer in the window's own dots: D = x, A = y
dt_mx           ldd     <mouseXPos
                subd    dt_wpx
                rts
dt_my           lda     <mouseYPos
                suba    dt_wpy
                rts

; The task bar (2026-12-30): the emblem, that opens the start menu, and a button
; for each window. Drawn by its far part (apps/taskfar.asm) when a window
; opened, closed or came to the front; nothing of it stays in near memory.
; The windows are in the drives' order, so a button stays where it is
dt_bar          tst     barRows
                beq     dbr_x
                pshs    u
                leas    -7,s
                leau    ,s              ; U = the count of them,
                leax    1,s             ;   X = the next one's record
                clr     ,u
                tst     dt_win_open,pcr
                beq     dbr_go
                bsr     dbr_ord
                bcs     dbr_2
                bsr     dbr_f
                bsr     dbr_b
                bra     dbr_go
dbr_2           bsr     dbr_b
                bsr     dbr_f
dbr_go          leax    ,s
                ldd     #TB_PIECE*256+TF_DESK
                jsr     SysPiece
                leas    7,s
                puls    u
dbr_x           rts
; carry set: the window behind comes first
dbr_ord         tst     w2_on,pcr
                beq     dbr_no
                lda     w2_dv,pcr
                cmpa    dt_cur_drive,pcr
                rts
dbr_no          andcc   #~CC_C
                rts
dbr_f           lda     dt_cur_drive,pcr ; the front one's record to X
                ldb     #1
                bra     dbr_a
dbr_b           tst     w2_on,pcr       ; the one behind's
                beq     dbr_x
                lda     w2_dv,pcr
                clrb
dbr_a           stb     ,x+
                inc     ,u
                ldb     #17             ; its disk's name
                mul
                leay    dt_dnames,pcr
                leay    d,y
                sty     ,x++
                rts
; a press in it: the emblem, or the button of the one behind
dt_barclick     ldd     scrWidth        ; the clock
                subd    #CLKW
                cmpd    <mouseXPos
                lbls    dt_clock_info
                ldd     <mouseXPos
                subd    #FIRST-1
                bmi     dbk_men
                subd    #WIDEST
                bmi     dbk_1
                subd    #WIDEST
                bpl     dbr_x
                bsr     dbr_ord         ; the second button
                bcs     dbr_x
                bra     dbk_2
dbk_1           bsr     dbr_ord
                bcc     dbr_x
dbk_2           tst     w2_on,pcr
                lbne    dt_w2front
                rts
dbk_men         leax    s_dt_start,pcr
                lbra    dt_run_acc
s_dt_start      fcn     "Start Menu"
; is it here? If the user or the machine has it so, and its far part is there
dt_bar_on       clr     barRows
                lda     barStyle        ; (what the user chose: include/barstyle.inc)
                cmpa    #BS_TASK
                bne     dbo_x
                ldd     #TB_PIECE*256+TF_HERE
                jsr     SysPiece
                bcs     dbo_x
                lda     #ROWS
                sta     barRows
dbo_x           rts

; Close the window (its close box): the desk shows through; a click on a
; drive opens it again
dt_close_win    tst     w2_on,pcr       ; (2026-12-28) the one behind comes to
                beq     dcw_one         ;   the front
                bsr     dt_win_gone
                lbsr    dt_w2swap
                clr     w2_on,pcr
                lbra    dt_draw_window
dcw_one         clr     dt_win_open,pcr
                clr     DT_WOPEN        ; (0.652)
                clr     dt_file_count,pcr
                clr     dt_loaded,pcr   ; (0.536: read again when it opens;
                                        ;   the kept list had lost its count)
                lda     #$FF
                sta     dt_selected,pcr
                tst     barRows
                beq     dt_win_gone
                lbsr    dt_menu_on      ; (no window, no menus)
                lbsr    dt_bar
dt_win_gone     lda     #DT_PAT_DESK    ; the desk where the window is
                lbsr    dt_setpat
                lbsr    dt_wrect
                fcb     DT_WT,DT_WB+1,DT_WL,DT_WR+1
                lbsr    dt_up
                lbsr    dt_drect
                inc     dt_objw,pcr
                ldb     #DO_LAST        ; (2026-12-28) the icons it covered
dcl_l           pshs    b
                lbsr    dt_place
                bcs     dcl_n
                lbsr    dt_winreg
                bcc     dcl_n
                ldb     ,s
                lbsr    dt_obj_draw
dcl_n           puls    b
                decb
                bpl     dcl_l
                clr     dt_objw,pcr
                rts


; Draw centered window title badge with volume name or 'TIGER'
dt_update_title_badge
                bsr     dt_name_copy
                bra     dt_utb_draw
; the disk's name (GetPtrCurDkNm) into s_dt_diskname, "TIGER" if none
dt_name_copy    leax    dt_dkptr,pcr    ; GetPtrCurDkNm stores the pointer
                jsr     GetPtrCurDkNm   ;   at X
                ldy     dt_dkptr,pcr
                lda     ,y
                beq     dt_utb_tiger
                cmpa    #$A0
                beq     dt_utb_tiger
                leax    s_dt_diskname,pcr
                ldb     #12
dt_utb_cp       lda     ,y+
                beq     dt_utb_end
                cmpa    #$A0
                beq     dt_utb_end
                sta     ,x+
                decb
                bne     dt_utb_cp
dt_utb_end      clr     ,x
                rts
dt_utb_tiger    leax    s_dt_diskname,pcr
                ldd     #'T*256+'I
                std     ,x++
                ldd     #'G*256+'E
                std     ,x++
                lda     #'R
                sta     ,x+
                clr     ,x
                rts
; the title bar: "B: DISKNAME" (TitleBar: black, reversed), the close box;
; then the folder line: the path within the disk, "/" at its top, cut
; from the left a folder at a time with "..." (0.527)
dt_utb_draw     leax    s_dt_diskname,pcr ; (0.740: the volume's name alone;
                UI      UI_TITLE        ;   the device in the path line)
                ldx     #DT_TITLE       ; the path: HD0:/folder/folder
                lda     dt_cur_drive,pcr ;   (2026-12-20: no volume name in it;
                lbsr    dt_sname        ;   the device name stands for the
                tst     DT_PATHN        ;   volume, whose name is the title;
                bne     dut_f           ;   the top alone: "HD0:/")
                lda     #'/
                sta     ,x+
                clr     ,x
dut_f           clr     dt_ti,pcr
dut_lv          lda     dt_ti,pcr
                cmpa    DT_PATHN
                bhs     dut_w
                lda     #'/
                sta     ,x+
                lda     dt_ti,pcr
                ldb     #17
                mul
                ldy     #DT_PATH
                leay    d,y
                bsr     dt_cat
                inc     dt_ti,pcr
                bra     dut_lv
dut_w           ldx     #DT_TITLE
dut_cl          clr     <currentMode
                stx     dt_wp,pcr
                lbsr    dt_strw
                cmpd    #DT_WR-DT_WL-34
                bls     dut_one
dut_sk          ldx     dt_wp,pcr       ; too wide: a folder less, "..."
                leax    1,x
dut_sl          lda     ,x
                beq     dut_one
                cmpa    #'/
                beq     dut_sf
                leax    1,x
                bra     dut_sl
dut_sf          stx     dt_wp,pcr
                ldx     #DT_TITLE+80
                leay    s_dt_dots,pcr
                bsr     dt_cat
                ldy     dt_wp,pcr
                bsr     dt_cat
                ldx     #DT_TITLE+80
                lbsr    dt_strw
                cmpd    #DT_WR-DT_WL-34
                bhi     dut_sk
                ldx     #DT_TITLE+80
                bra     dut_dr
dut_one         ldx     dt_wp,pcr
dut_dr          lbsr    dt_wrect        ; the folder line (0.542: the UI
                fcb     DT_WT+12,DT_WT+20,DT_WL+3,DT_WR-1 ; Library's: up, folder, path)
                ldy     #0
                UI      UI_PATH
                rts

s_dt_user       fcn     "User"

; Y = a string: onto X, X left at its zero
dt_cat          lda     ,y+
                sta     ,x+
                bne     dt_cat
                leax    -1,x
                rts

; dt_sname (0.740): A = a drive (0-3): its device's name, "FD0:", onto X,
; X left at its zero (the I/O manager's device table: Start-up's; none:
; the legacy letter, "A:")
dt_sname        pshs    a,y
                lda     devTab
                beq     dtsn_l
                clrb
                tfr     d,y
                leay    DTH_SIZE,y
                ldb     #DEV_MAX
dtsn_f           lda     DE_KIND,y
                cmpa    #DK_DISK
                bne     dtsn_n
                lda     DE_UNIT,y
                cmpa    ,s
                beq     dtsn_c
dtsn_n           leay    DEV_SIZE,y
                decb
                bne     dtsn_f
dtsn_l           lda     ,s
                adda    #'A
                sta     ,x+
                bra     dtsn_k
dtsn_c           leay    DE_SNAME,y
                bsr     dt_cat
dtsn_k           lda     #':
                sta     ,x+
                clr     ,x
                puls    a,y,pc

; The folders (2026-11-01: RBF directories, as Apple II GEOS's
; folders): the Kernal keeps each drive's current directory (SetCurDir);
; the deskTop keeps the names on the way down, for the title
DT_PMAX         equ     8
; (0.638) the folders' count, drive and folder are kept out of the module,
; beside their names (DT_PATH): the deskTop read again after a program
; started in a folder knows where it was (2026-11-15 over
; the applications' icons). DTK_V not valid: a fresh start, none known.

; dt_path_push: X = a name (16): one folder deeper
dt_path_push    lda     DT_PATHN
                cmpa    #DT_PMAX
                blo     dpp_1
                dec     DT_PATHN    ; (deeper than 8: the last replaced)
dpp_1           lda     DT_PATHN
                ldb     #17
                mul
                ldy     #DT_PATH
                leay    d,y
                ldb     #16
dpp_c           lda     ,x+
                beq     dpp_e
                cmpa    #$A0
                beq     dpp_e
                sta     ,y+
                decb
                bne     dpp_c
dpp_e           clr     ,y
                inc     DT_PATHN
                rts

; folder > top: the disk's top; up: the folder above; the up-arrow box too
act_froot       jsr     GotoFirstMenu
                ldd     #0
                bra     dfu_go
act_fup         jsr     GotoFirstMenu
dt_up_folder    jsr     GetCurDir       ; at the top already: nothing
                bcs     dfu_x
                pshs    y
                cmpd    ,s++
                beq     dfu_x
                ldd     #$FFFF
dfu_go          jsr     SetCurDir
                bcs     dfu_x
                tst     DT_PATHN
                beq     dfu_r
                dec     DT_PATHN
dfu_r           tst     <r0L            ; (top: no names)
                ldd     #0
                jsr     GetCurDir
                pshs    y
                cmpd    ,s++
                bne     dfu_o
                clr     DT_PATHN
dfu_o           lbra    ado_go
dfu_x           rts

; folder > create, file > rename, file > duplicate: the File Name
; accessory asks for the name and does it (0.6, the deskTop split); the
; window again after
FN_RENAME       equ     1
FN_DUP          equ     2
FN_FOLDER       equ     3
act_fcreate     lda     #FN_FOLDER
                bra     dt_name_acc
act_rename      lda     #FN_RENAME
                bra     dt_name_sel
act_dup         lda     #FN_DUP
dt_name_sel     pshs    a               ; (these two need a file)
                jsr     GotoFirstMenu
                lda     dt_selected,pcr
                cmpa    #$FF
                puls    a
                lbeq    dt_no_sel
                pshs    a
                lbsr    dt_get_selected_name
                lda     ,s              ; (2026-12-28) a folder: not duplicated
                cmpa    #FN_DUP
                bne     dna_n
                lda     dt_selected,pcr
                lbsr    dt_slot_fidx
                leax    dt_ftype,pcr
                lda     a,x
                cmpa    #FOLDER
                bne     dna_n
                puls    a
                ldx     #IS_FOLDER
                lbra    dt_ferr
dna_n
                leax    dt_name_buf,pcr
                ldy     #utilName
dna_c           lda     ,x+
                sta     ,y+
                bne     dna_c
                puls    a
dt_name_acc     sta     utilCmd
                jsr     GetCurDir       ; (the folder it works in)
                std     trashLsn
                leax    s_dt_fnacc,pcr
                clrb
                lbsr    dt_run_sys
                lda     #$FF
                sta     dt_selected,pcr
                lbra    ado_go
s_dt_fnacc      fcn     "File Name"

                include "../fm/move.asm"
dt_mv_to        fdb     0
dt_mv_here      fdb     0
; the names a File Tools call reads are outside the program (2026-12-28): on
; a stock 64K nearly all its pages can be lent for the call then
; (drivers/hyborrow.asm), where one name in their middle left too few in a row
dt_name_buf2    equ     utilName

; dt_slot_at: the slot under the pointer, in A; carry set: none (no file)
dt_slot_at      lbsr    dt_mx
                cmpd    #DT_WL+1
                blo     dsa_no
                cmpd    #DT_SBX-1
                bhi     dsa_no
                lbsr    dt_my
                cmpa    #DT_GRID_Y0
                blo     dsa_no
                cmpa    #DT_GRID_Y1
                bhi     dsa_no
                lbsr    dt_mx
                clra
                cmpb    #52
                blo     dsa_c
                inca
                cmpb    #100
                blo     dsa_c
                inca
                cmpb    #148
                blo     dsa_c
                inca
dsa_c           tfr     a,b
                lbsr    dt_my
                suba    #DT_GRID_Y0
                cmpa    #DT_ROW1_Y-DT_GRID_Y0-2
                blo     dsa_r
                addb    #4
dsa_r           tfr     b,a
                pshs    a
                lbsr    dt_slot_fidx
                puls    a
                bhs     dsa_no
                andcc   #$FE
                rts
dsa_no          orcc    #1
                rts

; The window's info line (y 29..38): "n files" at the left, "n K bytes free"
; at the right, "n K bytes used" centred between them (as Apple II GEOS);
; and the bottom (y 120..137): the dog-ear and the page number, centred
dt_draw_footer
                clra                    ; the status line, white. Drawn here,
                lbsr    dt_setpat       ;   not by the UI Library (2026-12-13: no
                                        ;   room for it after the Trash on a 64K)
                lbsr    dt_wrect
                fcb     DT_WB-10,DT_WB-1,DT_WL+3,DT_WR-3
                jsr     Rectangle
                ; sizes from the GEOS call (CalcBlksFree: r4 = free,
                ; r3 = total, in 256-byte sectors: 4 to a K)
                jsr     CalcBlksFree
                ldd     <r4
                std     dt_free_sec,pcr
                ldd     <r3
                std     dt_total_sec,pcr
                lbsr    dt_files_text   ; "n files"
                leax    dt_files_buf,pcr
                stx     <r0
                ldd     #DT_WL+4
                addd    dt_wpx
                std     <r11
                lda     #DT_WB-3
                adda    dt_wpy
                sta     <r1H
                jsr     PutString
                ldd     <r11            ; then "nnnK free" (the Trash's:
                addd    #8              ;   "nnK in Trash")
                std     dt_bar_l,pcr
                bsr     dt_free_k
                leax    s_dt_kfree_s,pcr
                tst     dt_in_trash,pcr
                beq     dif_k
                bsr     dt_used_k
                leax    s_dt_ktrash,pcr
dif_k           bsr     dt_kstr
                stx     <r0
                ldd     dt_bar_l,pcr
                std     <r11
                lda     #DT_WB-3
                adda    dt_wpy
                sta     <r1H
                jsr     PutString
                lbsr    dt_last_page    ; "< 1/2 >" at the right (0.536:
                tfr     a,b             ;   the UI Library's pager)
                lda     dt_cur_page,pcr
                UI      UI_PAGER
                rts

; D = K used (in the Trash's window: K in the Trash), K free (4 sectors a K)
dt_used_k       tst     dt_in_trash,pcr
                beq     duk_d
                ldd     dt_tk,pcr
                bra     duk
duk_d           ldd     dt_total_sec,pcr
                subd    dt_free_sec,pcr
                bhs     duk
                ldd     #0
duk             lsra
                rorb
                lsra
                rorb
                rts
dt_free_k       ldd     dt_free_sec,pcr
                bra     duk
s_dt_ktrash     fcn     "K in Trash"

; D = a number, X = a suffix -> dt_info_buf holds the number in decimal
; (no leading zeroes) and the suffix; X = dt_info_buf
dt_kstr         pshs    x
                leau    dt_info_buf,pcr
                leay    dt_p10,pcr
                clr     dt_kz,pcr
dks_pow         ldx     ,y++
                beq     dks_last
                stx     dt_kp,pcr
                clr     dt_kd,pcr
dks_sub         cmpd    dt_kp,pcr
                blo     dks_dig
                subd    dt_kp,pcr
                inc     dt_kd,pcr
                bra     dks_sub
dks_dig         pshs    d
                lda     dt_kd,pcr
                bne     dks_put
                tst     dt_kz,pcr
                beq     dks_skip
dks_put         adda    #'0
                sta     ,u+
                inc     dt_kz,pcr
dks_skip        puls    d
                bra     dks_pow
dks_last        addb    #'0
                stb     ,u+
                puls    x
dks_cp          lda     ,x+
                sta     ,u+
                bne     dks_cp
                leax    dt_info_buf,pcr
                rts
dt_p10          fdb     10000,1000,100,10,0
dt_kp           fdb     0
dt_kd           fcb     0
dt_kz           fcb     0
dt_info_buf     zmb     24

DT_NUM_W        equ     24              ; pixels for up to four digits

; X = string -> D = its width in the current font (codes below $20
; take no room)
dt_strw         ldd     #0
                pshs    d
dsw_loop        lda     ,x+
                beq     dsw_x
                cmpa    #$20
                blo     dsw_loop
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     dsw_loop
dsw_x           puls    d,pc

; The desk's icons (2026-12-28; one table for drawing, clicks and drops): the
; drives, the waste basket and the Printer, each where the owner put it
; (DT_POS: a byte column and a top row; row 0, or off this screen: its own
; place - the drives down the right side, the waste basket and the Printer in
; the bottom corners). An icon's room is 36 x 34: x column*8-4..+31, y
; top-1..top+32. Kept in TIGER Prefs 64-75 (fm_places, apps/fm/places.asm).
DO_TRASH        equ     4               ; (0-3 the drives)
DO_PRN          equ     5
DO_LAST         equ     5
DT_DRV_Y0       equ     17              ; first drive icon's top row
DT_DRV_STEP     equ     34
DT_OW           equ     36              ; an icon's room
DT_NW           equ     45              ; its name's (2026-12-31: "TIGER OS")
dt_objw         fcb     0               ; not 0: drawn under the window too
dt_on           fcb     0               ; the one being drawn or dropped,
dt_oc           fcb     0               ;   its column
dt_oy           fcb     0               ;   and top row
dt_oredo        fcb     0
dt_dg_sx        fdb     0               ; the dragged copy's place
dt_dg_sy        fcb     0

; B = an object -> A = its byte column, B = its top row; carry set: it is
; not shown (X used)
dt_place        pshs    b
                cmpb    #DO_TRASH
                bhs     dpl_s
                cmpb    dt_ndrives,pcr
                bhs     dpl_no
                bsr     dt_dhid         ; (a floppy with no driver)
                bcs     dpl_no
dpl_s           ldx     #DT_POS
                ldb     ,s
                abx
                abx
                ldd     ,x
                tst     barRows         ; (no line at the top to keep off)
                bne     dpl_b
                cmpb    #DT_DRV_Y0-2
                blo     dpl_d
dpl_b
                cmpb    dt_iy,pcr
                bhi     dpl_d
                cmpa    dt_trc,pcr
                bhi     dpl_d
                tsta
                bne     dpl_ok
dpl_d           ldb     ,s              ; its own place
                cmpb    #DO_TRASH
                blo     dpl_v
                lda     dt_trc,pcr
                ldb     dt_iy,pcr
                bra     dpl_c
dpl_v           lda     #DT_DRV_Y0      ; a drive: under those shown before it
                tst     barRows
                beq     dpl_v1
                suba    #DT_MR
dpl_v1
                pshs    a
                clrb
dpl_l           cmpb    1,s
                beq     dpl_e
                bsr     dt_dhid
                bcs     dpl_n
                lda     ,s
                adda    #DT_DRV_STEP
                sta     ,s
dpl_n           incb
                bra     dpl_l
dpl_e           puls    b
                lda     dt_trc,pcr
                bra     dpl_ok
dpl_c           pshs    b
                ldb     1,s
                cmpb    #DO_PRN         ; (the Printer: x 8)
                puls    b
                bne     dpl_ok
                lda     #1
dpl_ok          andcc   #~CC_C
                leas    1,s
                rts
dpl_no          orcc    #CC_C
                puls    b,pc

; dt_dhid: B = a drive -> carry set: it has no driver. A floppy's letter left
; on the boot driver when that is a hard drive's, moved to its own letter.
; B kept. (Here until a floppy driver can be loaded beside the hard drive's.)
DRV_FLG         equ     22              ; drvif.inc's DV_FLAGS and DVF_MOVED (its
DRV_MOVED       equ     4               ;   DV_NAME is another's here)
dt_dhid         ldx     #driveType
                lda     b,x
                anda    #DRV_KIND
                bne     ddh_ok
                ldx     #dv_tab
                abx
                abx
                ldx     ,x
                lda     DRV_FLG,x
                bita    #DRV_MOVED
                beq     ddh_ok
                orcc    #CC_C
                rts
ddh_ok          andcc   #~CC_C
                rts

; A, B = a place -> carry set: the open window covers some of it (dt_winreg:
; or would, were it open). A, B kept
dt_winov        tst     dt_win_open,pcr
                beq     ddh_ok
                bsr     dt_winreg
                bcs     dwv_x
                tst     w2_on,pcr
                beq     dwv_x
                leax    w2_y,pcr
                bra     dwr_1
dwv_x           rts
dt_winreg       ldx     #dt_wpy
dwr_1           pshs    d
                suba    3,x
                adda    #3
                cmpa    #(DT_WR+1+4)/8+4
                bhs     dwr_no
                subb    ,x
                addb    #32-DT_WT
                tst     barRows
                bne     dwr_b
                cmpb    #DT_WB+1-DT_WT+34 ; (carry: under it)
                puls    d,pc
dwr_b           addb    #DT_MR
                cmpb    #DT_WB+1-DT_WT+34+DT_MR
                puls    d,pc
dwr_no          andcc   #~CC_C
                puls    d,pc

; carry set: the pointer is in the open window
dt_inwin        tst     dt_win_open,pcr
                beq     ddh_ok
                lbsr    dt_mx
                subd    #DT_WL
                cmpd    #DT_WR+2-DT_WL
                bhs     ddh_ok
                lbsr    dt_my
                lbra    dt_yin

; the pointer -> B = the object under it; carry set: none
dt_ohit         ldb     #DO_LAST
doh_l           pshs    b
                lbsr    dt_place
                bcs     doh_n
                stb     dt_oy,pcr
                ldb     #8
                mul
                pshs    d
                ldd     <mouseXPos
                addd    #4
                subd    ,s++
                cmpd    #DT_OW
                bhs     doh_n
                lda     <mouseYPos
                inca
                suba    dt_oy,pcr
                cmpa    #DT_DRV_STEP
                bhs     doh_n
                andcc   #~CC_C
                puls    b,pc
doh_n           puls    b
                decb
                bpl     doh_l
                orcc    #CC_C
                rts

; B = an object -> X = its icon (BitmapUp's form)
dt_oicon        andb    #$7F
                leax    dt_ic_printer,pcr
                cmpb    #DO_TRASH
                bhi     doi_x
                blo     doi_d
                leax    dt_ic_trash,pcr
                tst     dt_trfull,pcr   ; full: the lid off, paper in it (the
                beq     doi_x           ;   user, 2026-11-07); set by the
                leax    dt_ic_trashfull,pcr ; Trash code (0.6)
doi_x           rts
doi_d           pshs    b
                leax    dt_ic_drive,pcr ; 5 1/4", or 3 1/2" (DRV_35IN)
                ldy     #driveType      ;   (2026-11-01: an icon
                ldb     b,y             ;   for each kind of drive)
                bitb    #DRV_35IN
                beq     doi_h
                leax    dt_ic_d35,pcr
doi_h           andb    #DRV_KIND       ; a hard drive (0.546): IDE, or
                cmpb    #DRK_IDE        ;   (0.560) DRK_HD, its image served
                blo     doi_k           ;   by DriveWire
                leax    dt_ic_hdd,pcr
doi_k           puls    b,pc

dt_draw_drives  clrb
ddr_each        pshs    b
                bsr     dt_obj_draw
                puls    b
                incb
                cmpb    #DO_TRASH
                blo     ddr_each
ddo_x           rts

; B = an object: drawn, its room cleared to the desk first (not when the whole
; desk has just been drawn); one the open window covers is left for later
dt_obj_draw     stb     dt_on,pcr
                lbsr    dt_place
                bcs     ddo_x
                std     dt_oc,pcr
                tst     dt_objw,pcr
                bne     ddo_go
                lbsr    dt_winov
                bcs     ddo_x
                bsr     dt_obj_clr
ddo_go          ldb     dt_on,pcr
                bsr     dt_oicon
                stx     <r0
                lda     dt_oc,pcr
                sta     <r1L
                lda     dt_oy,pcr
                sta     <r1H
                ldd     #3*256+21
                sta     <r2L
                stb     <r2H
                lbsr    dt_tbmp         ; (transparent round the shape)
                lda     dt_oc,pcr       ; the name in a box under it, white, or
                ldb     #8              ;   black for the current drive (as
                mul                     ;   Apple II GEOS), kept over its room
                addd    #12
                std     dt_bl_cx,pcr
                subd    #27             ; (not off the screen at the left)
                bgt     ddo_mn
                ldd     #1
ddo_mn          std     dt_bl_min,pcr
                bsr     dt_oname
                clra
                ldb     dt_on,pcr
                cmpb    dt_cur_drive,pcr
                bne     ddo_pl
                inca
ddo_pl          ldb     dt_oy,pcr
                addb    #29
                lbsr    dt_lbl_at
                ldd     #1
                std     dt_bl_min,pcr
                clr     <currentMode
                rts

; dt_oc, dt_oy: that place cleared to the desk
dt_obj_clr      lda     #DT_PAT_DESK
                lbsr    dt_setpat
                lda     dt_oy,pcr
                deca
                sta     <r2L
                adda    #DT_DRV_STEP-1
                sta     <r2H
                lda     dt_oc,pcr
                ldb     #8
                mul
                subd    #16             ; (a name reaches further left than its
                bcc     doc_1           ;   icon, as the screen's edge is near)
                ldd     #0
doc_1           std     <r3
                addd    #DT_NW+3-1
                std     <r4
                lbra    dt_drect

; dt_on -> X = its name: the disk's in a drive, cut to fit
dt_oname        lda     dt_on,pcr
                leax    s_dt_trash,pcr
                cmpa    #DO_TRASH
                beq     don_x
                leax    s_dt_printer,pcr
                bhi     don_x
                ldb     #17             ; its disk's name (none read yet: the
                mul                     ;   device's)
                leax    dt_dnames,pcr
                leax    d,x
                tst     ,x
                beq     don_nd
                leay    dt_name_buf,pcr ; (2026-12-30) too long for its room: the
don_c           lda     ,x+             ;   device's name, not a cut one ("Hard
                sta     ,y+             ;   ..."); Computer shows it whole
                bne     don_c
                lbsr    dt_small        ; (measured in the names' font)
                leax    dt_name_buf,pcr
                lbsr    dt_strw
                cmpd    #DT_NW
                bls     don_ok
don_nd          leax    dt_name_buf,pcr ; no disk known: its device, "FD0:"
                lda     dt_on,pcr       ;   (0.740: drive letters are GEOS
                lbsr    dt_sname        ;   legacy only)
don_ok          leax    dt_name_buf,pcr
don_x           rts

; A desk object let go: it stays where it is dropped, unless that is under the
; open window or over another icon (it goes back then)
dt_obj_drop     ldd     dt_dg_sx,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; B = the byte column
                tstb
                bne     dod_1
                incb
dod_1           cmpb    dt_trc,pcr
                bls     dod_2
                ldb     dt_trc,pcr
dod_2           tfr     b,a
                ldb     dt_dg_sy,pcr
                cmpb    #DT_DRV_Y0-2
                bhs     dod_3
                ldb     #DT_DRV_Y0-2
dod_3           cmpb    dt_iy,pcr
                bls     dod_4
                ldb     dt_iy,pcr
dod_4           lbsr    dt_winov
                bcs     dod_x
                pshs    d
                ldb     #DO_LAST        ; the others
dod_l           pshs    b
                orb     #$80
                cmpb    dt_dg_slot,pcr
                beq     dod_n
                andb    #$7F
                lbsr    dt_place
                bcs     dod_n
                suba    1,s             ; within 6 columns and 34 rows: over it
                adda    #5
                cmpa    #11
                bhs     dod_n
                subb    2,s
                bcc     dod_a
                negb
dod_a           cmpb    #DT_DRV_STEP
                bhs     dod_n
                leas    3,s
dod_x           rts
dod_n           puls    b
                decb
                bpl     dod_l
                ldb     dt_dg_slot,pcr  ; its old place cleared (all drawn again
                andb    #$7F            ;   if the window covered some of it)
                stb     dt_on,pcr
                lbsr    dt_place
                std     dt_oc,pcr
                clr     dt_oredo,pcr
                lbsr    dt_winov
                bcc     dod_c
                inc     dt_oredo,pcr
                bra     dod_p
dod_c           lbsr    dt_obj_clr
dod_p           ldx     #DT_POS
                ldb     dt_on,pcr
                abx
                abx
                puls    d
                std     ,x
                tst     dt_oredo,pcr
                beq     dod_d
                lbsr    dt_redraw_all
                bra     dt_pl_save
dod_d           ldb     dt_on,pcr
                lbsr    dt_obj_draw
dt_pl_save      lda     #1              ; kept in TIGER Prefs
                lbra    fm_places

; Select drive A (A=0), B (A=1), C (A=2), D (A=3)
dt_select_drive
                cmpa    dt_cur_drive,pcr ; another drive: is there a disk in
                lbeq     dtd_chk         ;   it? (2026-11-02: an
                pshs    a               ;   empty drive B froze TIGER)
                lbsr    dt_setd
                jsr     OpenDisk
                puls    a
                lbcc     dtd_chk
                sta     dt_mdrv,pcr     ; no: say why, stay where we are
                leay    s_dt_nod,pcr    ;   (0.740: the drive by its device's
                leau    s_dt_nul,pcr    ;   name, "FD1:")
                cmpx    #DEV_NOT_FOUND
                beq     dtd_m
                leay    s_dt_nul,pcr
                leau    s_dt_inc2,pcr
                cmpx    #INCOMPATIBLE
                bne     dtd_un
                tst     rs_fs           ; (0.678) an RS-DOS disk: offered to
                beq     dtd_m           ;   RS-DOS Disk (the Kernal opens
                leau    s_dt_rs1b,pcr   ;   TIGER disks only, as OS-9)
                bsr     dt_dmsg
                lbsr    dt_setdev
                leax    dlg_rsq,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     dt_mdrv,pcr
                ora     #$80            ; (utilCmd: bit 7, that drive)
                ldb     <r0L
                cmpb    #YES
                bne     dtd_rx
                sta     utilCmd
                leax    s_dt_rsacc,pcr
                clrb                    ; (a desk accessory)
                lbra    dt_run_sys
dtd_rx          rts
dtd_un          leay    s_dt_unr,pcr
                leau    s_dt_unr2,pcr
dtd_m           bsr     dt_dmsg
                stx     <a2
                lbsr    dt_setdev
                leax    dlg_nodisk,pcr
                stx     <r0
                jmp     DoDlgBox
; dt_dmsg (0.740): Y, the device's name (drive dt_mdrv), U: into dt_msg
; (X = it)
dt_dmsg         leax    dt_msg,pcr
                lbsr    dt_cat
                lda     dt_mdrv,pcr
                lbsr    dt_sname
                tfr     u,y
                lbsr    dt_cat
                leax    dt_msg,pcr
                rts
dt_mdrv         fcb     0
dt_msg          zmb     40
dtd_chk         tst     dt_win_open,pcr
                beq     dtd_open        ; closed: the drive's window opens
                tst     w2_on,pcr       ; (2026-12-28) two windows: one of this
                bne     dtd_two         ;   drive behind comes to the front
                ldx     #driveType      ; one: a second, if TIGER runs from a
                ldb     sysDrv          ;   hard drive or a card
                ldb     b,x
                bitb    #DRV_KIND
                lbne    dt_w2new
dtd_two         cmpa    w2_dv,pcr
                bne     dtd_1
                tst     w2_on,pcr
                lbne    dt_w2front
dtd_1
                cmpa    dt_cur_drive,pcr
                bne     dtd_sw
                tst     dt_in_trash,pcr ; (2026-12-23: its own drive clicked
                beq     dtd_done        ;   in the Trash: back to the top; the
                clr     DT_PATHN        ;   window stayed on the Trash)
                ldd     #0
                jsr     SetCurDir
                lbra    ado_go
dtd_sw          sta     dt_cur_drive,pcr
                sta     DT_CURDRV       ; (0.720) kept outside the module
                lbsr    dt_setd
                jsr     OpenDisk
dtd_nodisk      ldb     #DO_LAST        ; (2026-12-28) a drive partly under the
dtd_ov          pshs    b               ;   window: all of it drawn again
                lbsr    dt_place
                bcs     dtd_on
                lbsr    dt_winov
dtd_on          puls    b
                bcs     dtd_all
                decb
                bpl     dtd_ov
                lbsr    dt_load_files   ; (OpenDisk: the names as they are)
                lbsr    dt_draw_drives
                lbsr    dt_update_title_badge
                lbsr    dt_draw_footer
                lda     #$FF
                sta     dt_selected,pcr
                lbsr    dt_redraw_canvas
dtd_done        rts
dtd_all         lda     #$FF
                sta     dt_selected,pcr
                lbra    dt_redraw_all
dtd_open        inc     dt_win_open,pcr
                inc     DT_WOPEN        ; (0.652) kept outside the module
                cmpa    dt_cur_drive,pcr
                beq     dtd_same
                sta     dt_cur_drive,pcr
                sta     DT_CURDRV       ; (0.720) kept outside the module
                lbsr    dt_setd
                jsr     OpenDisk
dtd_same        lbsr    dt_load_files   ; (0.652) read before the window is
                inc     dt_objw,pcr     ;   drawn, as at start-up: no empty
                lbsr    dt_draw_drives
                clr     dt_objw,pcr
                lda     #$FF            ;   window while the disk is read
                sta     dt_selected,pcr
                lbra    dt_draw_window

dlg_nodisk      fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,30
                fcb     a2
                fcb     OK,16,70
                fcb     0
s_dt_nod        fcn     "There is no disk in "
s_dt_nul        fcb     0
s_dt_inc2       fcn     " is not set up for this disk."
s_dt_unr        fcn     "The disk in "
s_dt_unr2       fcn     " cannot be read."
dlg_rsq         fcb     DEF_DB_POS|1    ; (0.678)
                fcb     DBTXTSTR,16,22
                fdb     dt_msg          ; (0.740: "FD1: holds ...", dt_dmsg)
                fcb     DBTXTSTR,16,36
                fdb     s_dt_rs2
                fcb     YES,4,52
                fcb     NO,16,52
                fcb     0
s_dt_rs1b       fcn     " holds an RS-DOS disk."
s_dt_rs2        fcn     "Show its files (RS-DOS Disk)?"
s_dt_rsacc      fcn     "RS-DOS Disk"

; dt_tbmp: a 24 x 21 desk icon (r0: its BitmapUp form, $80+63 then the rows;
; r1L byte column, r1H top) drawn TRANSPARENT, as GEOS shows icons on the
; desk (2026-11-02): on each row only the span from its first
; black pixel to its last is the icon's; the desk's pattern stays round it.
; White inside the shape stays white (the drawing's own). Both screens.
dt_tbmp         pshs    u
                lda     <r1H            ; the pointer off these rows (this
                tfr     a,b             ;   writes the screen itself)
                addb    #20
                jsr     MouseOff
                ldx     <r0
                leax    1,x
                ldb     <r1H            ; U -> the first row on the screen
                lda     #32
                mul
                addd    #SCREEN
                addb    <r1L
                adca    #0
                tfr     d,u
                lda     #21
                sta     dt_tb_n,pcr
tb_row          leay    dt_tb_m,pcr     ; the row's mask: from the left...
                clr     dt_tb_s,pcr
                clrb
tbl_l           lda     b,x
                tst     dt_tb_s,pcr
                bne     tbl_ff
                tsta
                beq     tbl_st
                bsr     tb_smr
                inc     dt_tb_s,pcr
                bra     tbl_st
tbl_ff          lda     #$FF
tbl_st          sta     b,y
                incb
                cmpb    #3
                blo     tbl_l
                clr     dt_tb_s,pcr     ; ...and from the right
                ldb     #2
tbr_l           lda     b,x
                tst     dt_tb_s,pcr
                bne     tbr_ff
                tsta
                beq     tbr_st
                bsr     tb_sml
                inc     dt_tb_s,pcr
                bra     tbr_st
tbr_ff          lda     #$FF
tbr_st          anda    b,y
                sta     b,y
                decb
                bpl     tbr_l
                bsr     tb_put          ; (the screen: there is only one)
                leau    32,u
                leax    3,x
                dec     dt_tb_n,pcr
                bne     tb_row
                lda     <r1H            ; (its rows to the video driver's
                tfr     a,b             ;   DvDirty: written)
                addb    #20
                jsr     g_dirty
                jsr     MouseUp
                puls    u,pc
tb_put          ldd     scrWidth        ; (2026-12-28) a screen that isn't the
                cmpd    #256            ;   1-bit one: through the Kernal, as
                lbne    tb_run          ;   lines
                clrb                    ; screen = screen outside the mask,
tbp_l           lda     b,x             ;   the icon inside (the screen's
                coma                    ;   1 is white: GEOS's 1 is black)
                anda    b,y
                pshs    a
                lda     b,y
                coma
                anda    b,u
                ora     ,s+
                sta     b,u
                incb
                cmpb    #3
                blo     tbp_l
                rts
tb_smr          pshs    a               ; A: every bit right of its first
                lsra                    ;   set bit set too
                ora     ,s
                sta     ,s
                lsra
                lsra
                ora     ,s
                sta     ,s
                lsra
                lsra
                lsra
                lsra
                ora     ,s
                leas    1,s
                rts
tb_sml          pshs    a               ; A: every bit left of its last
                lsla                    ;   set bit set too
                ora     ,s
                sta     ,s
                lsla
                lsla
                ora     ,s
                sta     ,s
                lsla
                lsla
                lsla
                lsla
                ora     ,s
                leas    1,s
                rts
; tb_run (2026-12-28): the row (X its 3 bytes, Y its mask) as lines of one
; colour, black where the icon has a dot, white elsewhere in the mask; every
; register and r3, r4, r11 kept
tb_run          ldd     <r3
                pshs    d,x,y
                ldd     <r4
                pshs    d
                ldd     <r11
                pshs    d
                lda     #21             ; its row
                suba    dt_tb_n,pcr
                adda    <r1H
                sta     <r11L
                ldd     ,x              ; the dots and the mask
                std     dt_tb_v,pcr
                lda     2,x
                sta     dt_tb_v+2,pcr
                ldd     ,y
                std     dt_tb_u,pcr
                lda     2,y
                sta     dt_tb_u+2,pcr
                lda     <r1L            ; its first dot
                ldb     #8
                mul
                std     <r3
                std     <r4
                lda     #1              ; (1: nothing yet; 0 white, $FF black)
                sta     dt_tb_p,pcr
                lda     #24
                sta     dt_tb_k,pcr
tbn_l           lsl     dt_tb_v+2,pcr   ; the next dot's colour in A
                rol     dt_tb_v+1,pcr
                rol     dt_tb_v,pcr
                lda     #0
                sbca    #0
                lsl     dt_tb_u+2,pcr
                rol     dt_tb_u+1,pcr
                rol     dt_tb_u,pcr
                bcs     tbn_1
                lda     #1
tbn_1           cmpa    dt_tb_p,pcr
                beq     tbn_n
                bsr     tbn_o           ; another colour: the line so far
                sta     dt_tb_p,pcr
                ldd     <r4
                std     <r3
tbn_n           ldd     <r4
                addd    #1
                std     <r4
                dec     dt_tb_k,pcr
                bne     tbn_l
                bsr     tbn_o
                puls    d
                std     <r11
                puls    d
                std     <r4
                puls    d,x,y
                std     <r3
                rts
; the line r3..r4 - 1 in the colour dt_tb_p; A, r4 kept
tbn_o           pshs    a
                lda     dt_tb_p,pcr
                deca
                beq     tbn_x
                ldd     <r4
                subd    #1
                std     <r4
                lda     dt_tb_p,pcr
                jsr     HorizontalLine
                ldd     <r4
                addd    #1
                std     <r4
tbn_x           puls    a,pc
dt_tb_m         zmb     3
dt_tb_s         fcb     0
dt_tb_n         fcb     0
dt_tb_v         zmb     3               ; (tb_run: dots, mask, colour, dots to go)
dt_tb_u         zmb     3
dt_tb_p         fcb     0
dt_tb_k         fcb     0

; Redraw window canvas
dt_redraw_canvas
                clra
                lbsr    dt_setpat
                lbsr    dt_wrect
                fcb     DT_GRID_Y0,DT_GRID_Y1,DT_WL+1,DT_SBX-1
                jsr     Rectangle
                lbra    dt_draw_grid

; The disk's GEOS files: names into dt_names (17 bytes each, as
; FindFTypes would give them) and each file's header icon into dt_icache
; (dt_icv: which have one), in one pass of Get1stDirEntry / GetNxtDirEntry
; and GetFHdrInfo, as GEOS's deskTop reads a disk. Turning pages and
; selection redraws then need no disk at all.
; Up to 64 files (8 pages, GDE_MAX; 2026-11-02, was 32): the icon cache
; ($8700, 2K) holds 32 icons, file i in place i & 31. The first 32 files'
; icons are read with the listing; a later file's when its page is first
; shown (its header's track/sector kept in dt_hdr), taking the place from
; the file 32 away, which reads its own again if shown again.
DT_MAXF         equ     16              ; (0.572) files held: four rows of four
DT_ICN          equ     16              ; icons cached (2 pages; the room past
                                        ;   them: the menus' names, DT_MNAMES)
DT_OS9_DATA     equ     $F0             ; dt_ftype for OS-9 files: data,
DT_OS9_PROG     equ     $F1             ;   a program module,
DT_OS9_MOD      equ     $F2             ;   any other module;
DT_RS_BAS       equ     $F4             ; RS-DOS: + its type (BASIC, data,
                                        ;   machine language, text)
dt_load_files   jsr     OpenDisk
                bcs     dlf_ns
                jsr     SwapScan        ; its swap file, if a new disk
dlf_ns          lbsr    dt_keep_name    ; (each drive's label: its own disk)
                lda     DT_PATHD ; the first time: the Kernal opened
                inca                    ;   the home, USER (
                bne     dlf_pd          ;   2026-11-03): its name the path's
                jsr     GetCurDir
                pshs    y
                cmpd    ,s++
                beq     dlf_t0
                leax    s_dt_user,pcr   ; (a fresh start: USER)
                lbsr    dt_path_push
                lda     dt_cur_drive,pcr
                sta     DT_PATHD
                bra     dlf_pk
dlf_pd          lda     dt_cur_drive,pcr ; the folder names belong to another
                cmpa    DT_PATHD ;   drive, or none are known: from
                bne     dlf_top         ;   the top
                jsr     GetCurDir
                pshs    y
                cmpd    ,s++
                beq     dlf_t0          ; at the top: no names
                tst     DT_PATHN
                bne     dlf_pk
dlf_top         ldd     #0
                jsr     SetCurDir
dlf_t0          clr     DT_PATHN
                lda     dt_cur_drive,pcr
                sta     DT_PATHD
dlf_pk          jsr     GetCurDir       ; (0.638) the folder the names are
                std     DT_PATHC        ;   for
                tst     dt_loaded,pcr   ; the deskTop started again with the
                beq     dlf_read        ;   list it had (it stays in memory,
                jsr     DiskStamp       ;   2026-11-01): nothing
                cmpd    dt_stamp,pcr    ;   written since and the same disk
                bne     dlf_read        ;   in the same drive: keep it
                lda     dt_cur_drive,pcr
                cmpa    dt_ld_drive,pcr
                bne     dlf_read
                leax    dt_ld_name,pcr
                ldy     dt_dkptr,pcr    ; (GetPtrCurDkNm, the title's)
                lbsr    dt_samename
                bne     dlf_read
                rts
dlf_read        clr     dt_loaded,pcr
                clr     dt_cur_page,pcr ; a fresh listing always starts at page 1
                clr     dt_file_count,pcr
                clra                    ; (0.572) only counted: the files
                ldb     #255            ;   themselves are read as their rows
                jsr     DirSeek         ;   are shown (dt_rows)
                bcs     dlf_x
                stb     dt_file_count,pcr
dlf_x           lbsr    dt_sort         ; (0.551) shown in the view's order
                jsr     DiskStamp       ; what this list is of
                std     dt_stamp,pcr
                lda     dt_cur_drive,pcr
                sta     dt_ld_drive,pcr
                leax    dt_dkptr,pcr
                jsr     GetPtrCurDkNm
                ldx     dt_dkptr,pcr
                leau    dt_ld_name,pcr
                ldb     #16
dlf_kn          lda     ,x+
                sta     ,u+
                decb
                bne     dlf_kn
                inc     dt_loaded,pcr
                lbsr    dt_name_copy    ; (renamed: the title follows)
                ldd     curDirHead+$0E  ; (DD.DSK) the appls and geos menus, the
                cmpd    dt_ap_id,pcr    ;   Trash's place and whether it holds
                bne     dlf_ap          ;   anything: again only for another
                lda     dt_ld_drive,pcr ;   disk or drive, or when a program
                cmpa    dt_ap_drv,pcr   ;   may have come or gone (dt_ap_dirty;
                bne     dlf_ap          ;   0.6, faster listings: FindFTypes
                tst     dt_ap_dirty,pcr ;   reads every program's descriptor
                lbeq    dt_trash_where  ;   and header, ~100 sectors, twice)
dlf_ap          clr     dt_cm,pcr       ; (0.558) a deskTop just read from the
                tst     dt_ap_dirty,pcr ;   disk (let go for an accessory, or
                bne     dlf_ap2         ;   an application quit) whose menus
                lda     DTK_V           ;   were made for this disk and drive,
                cmpa    #$5A            ;   the system drive: its names are
                bne     dlf_ap2         ;   still in DT_DANM and DT_APNM, so
                ldd     curDirHead+$0E  ;   the menus are made from them, the
                cmpd    DTK_ID          ;   folders not looked through again
                bne     dlf_ap2
                lda     dt_ld_drive,pcr
                cmpa    DTK_DRV
                bne     dlf_ap2
                cmpa    sysDrv
                bne     dlf_ap2
                inc     dt_cm,pcr
dlf_ap2         ldd     curDirHead+$0E
                std     dt_ap_id,pcr
                std     DTK_ID
                lda     dt_ld_drive,pcr
                sta     dt_ap_drv,pcr
                sta     DTK_DRV
                lda     #$5A            ; (kept: valid)
                sta     DTK_V
                clr     dt_ap_dirty,pcr
                lbsr    dt_trash_scan
                lbsr    dt_trash_where  ; the Trash window or not: its menus
                lbra    dt_mk_appls     ; and the appls menu from them

; A = the type of the file in dirEntryBuf (its GEOS type; not GEOS: DT_OS9_*
; or DT_RS_BAS + its RS-DOS type)
dt_typ          lda     dirEntryBuf+OFF_GFILE_TYPE
                bne     dty_x
                lda     dirEntryBuf     ; not GEOS: the Kernal's CBM type
                cmpa    #$83            ;   says whose: $83 RS-DOS, $82 an
                beq     dty_rs          ;   OS-9 module, $81 OS-9 data
                cmpa    #$82
                beq     dty_md
                lda     #DT_OS9_DATA
                rts
dty_rs          lda     dirEntryBuf+OFF_GSTRUC_TYPE ; RS-DOS: by its type
                anda    #3
                adda    #DT_RS_BAS
                rts
dty_md          lda     dirEntryBuf+OFF_GSTRUC_TYPE ; OS-9: by module type
                anda    #$F0
                suba    #$10            ; Prgrm: DT_OS9_PROG, else
                beq     dty_pg          ;   DT_OS9_MOD
                lda     #DT_OS9_MOD-DT_OS9_PROG
dty_pg          adda    #DT_OS9_PROG
dty_x           rts

; B = a place (0-15): the file in dirEntryBuf kept there (its name, type,
; header; its icon not read yet). B kept.
dt_put          pshs    b
                lda     #17
                mul
                leau    dt_names,pcr
                leau    d,u
                ldx     #dirEntryBuf+OFF_FNAME
                ldb     #16
dpu_n           lda     ,x+
                sta     ,u+
                decb
                bne     dpu_n
                clr     ,u
                bsr     dt_typ
                ldb     ,s
                leax    dt_ftype,pcr
                sta     b,x
                leax    dt_icv,pcr
                clr     b,x
                lslb
                leax    dt_hdr,pcr
                abx
                ldd     dirEntryBuf+OFF_GHDR_PTR
                std     ,x
                puls    b,pc
; B = a place: nothing there (a file that could not be read)
dt_blank        pshs    b
                lda     #17
                mul
                leau    dt_names,pcr
                clr     d,u
                ldb     ,s
                leax    dt_ftype,pcr
                clr     b,x
                leax    dt_icv,pcr
                lda     #2
                sta     b,x
                puls    b,pc

; dt_rows (0.572; 2026-11-11: a few files at a time, as GEOS's
; deskTop reads a disk, on every machine): the two rows on show are in the
; 16 places kept (file v of the view in place v & 15, a row of four tagged
; with its number in dt_rtag); a row that is not is read now, its files
; taken in the folder's order in one walk (DirSeek passes over the rest
; without reading them).
dt_rows         clr     dt_wn,pcr
                clrb
dro_k           pshs    b
                lda     dt_cur_page,pcr
                lsla
                lsla
                adda    ,s              ; the view's file v
                cmpa    dt_vn,pcr
                bhs     dro_kn
                tfr     a,b
                lsra
                lsra                    ; its row
                pshs    a
                anda    #3
                leax    dt_rtag,pcr
                lda     a,x
                cmpa    ,s+
                beq     dro_kn          ; here already
                leax    DT_ORD,pcr
                abx
                lda     ,x              ; the folder's file
                andb    #15             ; its place
                pshs    b
                ldb     dt_wn,pcr
                leax    dt_wi,pcr
                sta     b,x
                leax    dt_ws,pcr
                puls    a
                sta     b,x
                inc     dt_wn,pcr
dro_kn          puls    b
                incb
                cmpb    #8
                blo     dro_k
                tst     dt_wn,pcr
                lbeq    dro_x
                clr     dt_wst,pcr
                clr     dt_wbad,pcr
dro_l           lda     #$FF            ; the earliest in the folder of
                sta     dt_wb,pcr       ;   those still wanted
                clrb
dro_f           cmpb    dt_wn,pcr
                bhs     dro_fd
                leax    dt_ws,pcr
                lda     b,x
                cmpa    #$FF
                beq     dro_fn
                lda     dt_wb,pcr
                cmpa    #$FF
                beq     dro_fb
                leax    dt_wi,pcr
                lda     a,x
                cmpa    b,x
                bls     dro_fn
dro_fb          stb     dt_wb,pcr
dro_fn          incb
                bra     dro_f
dro_fd          ldb     dt_wb,pcr
                cmpb    #$FF
                beq     dro_t
                leax    dt_wi,pcr
                lda     b,x
                sta     dt_wx,pcr
                leax    dt_ws,pcr
                lda     b,x
                sta     dt_wc,pcr
                lda     #$FF
                sta     b,x
                tst     dt_wbad,pcr
                bne     dro_bl
                ldb     dt_wx,pcr       ; (0.573: to the file itself; the
                lda     #2              ;   Kernal's walk carries on if it can)
                stb     dt_wk,pcr
                jsr     DirSeek
                bcs     dro_bad
                cmpb    dt_wk,pcr
                bne     dro_bad
                jsr     GetNxtDirEntry
                bcs     dro_bad
                cmpy    #0
                bne     dro_bad
                lda     #1
                sta     dt_wst,pcr
                lda     dt_wx,pcr
                inca
                sta     dt_wnx,pcr
                ldb     dt_wc,pcr
                lbsr    dt_put
                lbra    dro_l
dro_bad         inc     dt_wbad,pcr
dro_bl          ldb     dt_wc,pcr
                lbsr    dt_blank
                lbra    dro_l
dro_t           lda     dt_cur_page,pcr ; both rows: here now
                leax    dt_rtag,pcr
                tfr     a,b
                andb    #3
                sta     b,x
                inca
                tfr     a,b
                andb    #3
                sta     b,x
dro_x           rts

; X, Y = two disk names (16 bytes): Z set if the same
dt_samename     ldb     #16
dsn_l           lda     ,x+
                cmpa    ,y+
                bne     dsn_x
                decb
                bne     dsn_l
dsn_x           rts


; B = a file: its header icon into the cache (place B & 31), dt_icv[B] 1;
; none (not a GEOS file, no icon, a disk error): 2. B kept.
dt_get_icon     pshs    b
                leax    dt_icv,pcr
                lda     #2              ; (none, unless found)
                sta     b,x
                lslb
                leax    dt_hdr,pcr
                ldd     b,x
                beq     dgi_x
                leax    dt_fde,pcr
                std     OFF_GHDR_PTR,x
                stx     <r9
                jsr     GetFHdrInfo
                bcs     dgi_x
                ldd     fileHeader+2    ; 3 bytes wide, 21 high, then $BF
                cmpd    #$0315          ;   and 63 bytes: GEOS's icon
                bne     dgi_x
                lda     fileHeader+4
                cmpa    #$BF
                bne     dgi_x
                ldb     ,s              ; its place; the files that had it
                andb    #DT_ICN-1       ;   (16 apart) read their own again
dgi_iv          cmpb    ,s
                beq     dgi_in
                cmpb    dt_file_count,pcr
                bhs     dgi_p
                leax    dt_icv,pcr
                lda     b,x
                cmpa    #1
                bne     dgi_in
                clr     b,x
dgi_in          addb    #DT_ICN
                cmpb    #DT_MAXF
                blo     dgi_iv
dgi_p           ldb     ,s
                andb    #DT_ICN-1
                lda     #64
                mul
                ldu     #DT_ICACHE
                leau    d,u
                ldx     #fileHeader+4
                ldb     #64
dgi_cp          lda     ,x+
                sta     ,u+
                decb
                bne     dgi_cp
                ldb     ,s
                leax    dt_icv,pcr
                lda     #1
                sta     b,x
dgi_x           puls    b,pc

; Drag and drop (2026-11-01), as GEOS's deskTop: a press on a
; file's icon arms a drag (dt_drag_arm); once the pointer has moved 3
; pixels with the button held, a copy of the icon follows it as sprite 1
; (DrawSprite / PosSprite / EnablSprite: the Kernal draws it in software,
; as GEOS 128's does on the VDC). On release: onto the wastebasket throws
; the file away (asking first, as File > delete); onto another drive will
; copy it (not yet: says so); anywhere else the copy just goes.
dt_drag_arm     pshs    a               ; A = slot
                bsr     dt_dg_at
                lda     ,s              ; the icon's top left: x = byte
                anda    #3              ;   column * 8, y = its row's
                bsr     dt_colx
                std     dt_dg_ix,pcr
                lda     #DT_ROW0_Y
                ldb     ,s
                cmpb    #4
                blo     dda_r
                lda     #DT_ROW1_Y
dda_r           adda    dt_wpy
                sta     dt_dg_iy,pcr
                puls    a,pc
; A = a slot's column (0-3) -> D = its icon's left (the window's columns are 6
; bytes apart from byte 2)
dt_colx         ldb     #48
                mul
                addd    #16
                addd    dt_wpx
                rts
; A = what is pressed (a slot, or $80 + a desk object): armed, from here
dt_dg_at        sta     dt_dg_slot,pcr
                ldd     <mouseXPos
                std     dt_dg_x0,pcr
                lda     <mouseYPos
                sta     dt_dg_y0,pcr
                lda     #1
                sta     dt_drag,pcr
                rts
; B = a desk object pressed: a drag may start; let go without one, a click
dt_obj_arm      tst     dt_dbl,pcr      ; (2026-12-28) the second press of a
                beq     doa_1           ;   double click on what one click opened
                clr     dblClickCount
                rts
doa_1           tfr     b,a
                ora     #$80
                pshs    b
                bsr     dt_dg_at
                puls    b
                lbsr    dt_place
                stb     dt_dg_iy,pcr
                ldb     #8
                mul
                std     dt_dg_ix,pcr
                rts

; (2026-12-28) the title bar pressed: the window's outline follows the
; pointer (dt_dg_slot $40), the window goes where it is let go
dt_win_arm      lda     #$40
                bsr     dt_dg_at
                ldd     dt_wpx
                std     dt_dg_ix,pcr
                lda     dt_wpy
                sta     dt_dg_iy,pcr
                rts
; its outline, inverted, at dt_dg_sx, dt_dg_sy (again: gone)
dt_wline        ldd     dt_wpx           ; (dt_wrect's, for there)
                ldy     dt_wpy
                pshs    d,y
                ldd     dt_dg_sx,pcr
                std     dt_wpx
                lda     dt_dg_sy,pcr
                sta     dt_wpy
                leax    dt_wlt,pcr
dwl_l           lbsr    dt_wrx
                lda     -4,x            ; (all but the lower edge: from the title)
                cmpa    #DT_WB
                beq     dwl_i
                lbsr    dt_up
                lda     -3,x
                cmpa    #DT_WT
                bne     dwl_i
                lda     <r2L            ; the upper edge: one row
                sta     <r2H
dwl_i           pshs    x
                jsr     InvertRectangle
                puls    x
                tst     ,x
                bne     dwl_l
                puls    d,y
                std     dt_wpx
                sty     dt_wpy
                rts
dt_wlt          fcb     DT_WT,DT_WT,DT_WL,DT_WR
                fcb     DT_WB,DT_WB,DT_WL,DT_WR
                fcb     DT_WT+1,DT_WB-1,DT_WL,DT_WL
                fcb     DT_WT+1,DT_WB-1,DT_WR,DT_WR
                fcb     0
dt_win_drop     bsr     dt_wline
                ldd     dt_dg_sx,pcr
                cmpd    dt_wpx
                bne     dwd_go
                lda     dt_dg_sy,pcr
                cmpa    dt_wpy
                beq     dwd_x
dwd_go          lbsr    dt_win_gone     ; the desk where it was, then the window
                ldd     dt_dg_sx,pcr
                std     dt_wpx
                lsra
                rorb
                lsrb
                lsrb
                stb     dt_wpc
                lda     dt_dg_sy,pcr
                sta     dt_wpy
                lbra    dt_draw_wins
dwd_x           rts

dt_drag_tick    lda     dt_drag,pcr
                lbeq    ddt_x
                tst     <mouseData      ; bit 7 set: the button is up
                lbmi    ddt_up
                cmpa    #2
                beq     ddt_mv
                ldd     <mouseXPos      ; armed: moved 3 pixels yet?
                subd    dt_dg_x0,pcr
                bpl     ddt_ax
                coma
                comb
                addd    #1
ddt_ax          cmpd    #3
                bhi     ddt_go
                lda     <mouseYPos
                suba    dt_dg_y0,pcr
                bpl     ddt_ay
                nega
ddt_ay          cmpa    #3
                lbls    ddt_x
ddt_go          lda     #2
                sta     dt_drag,pcr
                lda     dt_dg_slot,pcr
                cmpa    #$40
                bne     ddt_gs
                lbsr    dt_dg_pos
                lbra    dt_wline
ddt_gs          lda     #1              ; the copy: the slot's icon (skip its
                sta     <r3L            ;   BitmapUp count byte)
                ldb     dt_dg_slot,pcr
                bpl     ddt_gf
                lbsr    dt_oicon        ; (a desk object's)
                tfr     x,d
                bra     ddt_gi
ddt_gf          lslb
                leax    dt_slot_ic,pcr
                ldd     b,x
ddt_gi          addd    #1
                std     <r4
                jsr     DrawSprite
                bsr     dt_dg_pos
                lda     #1
                sta     <r3L
                jmp     EnablSprite
ddt_mv          ldd     <mouseXPos      ; dragging: follow the pointer
                cmpd    dt_dg_lx,pcr
                bne     ddt_mv2
                lda     <mouseYPos
                cmpa    dt_dg_ly,pcr
                beq     ddt_x
ddt_mv2         lda     dt_dg_slot,pcr
                cmpa    #$40
                bne     dt_dg_pos
                lbsr    dt_wline
                bsr     dt_dg_pos
                lbra    dt_wline
ddt_up          clr     dt_drag,pcr     ; released
                cmpa    #2
                bne     ddt_ck          ; (only armed: a plain click)
                lda     dt_dg_slot,pcr
                cmpa    #$40
                lbeq    dt_win_drop
                lda     #1
                sta     <r3L
                jsr     DisablSprite
                tst     dt_dg_slot,pcr
                lbmi    dt_obj_drop
                lbra    dt_drop
ddt_ck          lda     dt_dg_slot,pcr  ; a desk object clicked: a drive
                bpl     ddt_x           ; (a file, the title bar: nothing)
                bsr     ddt_op
                lda     dblClkTime      ; (dt_obj_arm)
                sta     dblClickCount
ddt_x           rts
ddt_op          anda    #$7F
                cmpa    #DO_TRASH
                lblo    dt_select_drive
                lbeq    dt_open_trash   ;   the waste basket: the Trash
                leax    s_dt_prnp,pcr   ;   the Printer: its panel
                lbra    dt_run_acc

; sprite 1 at the pointer, less where the icon was grabbed
dt_dg_pos       ldd     <mouseXPos
                std     dt_dg_lx,pcr
                lda     <mouseYPos
                sta     dt_dg_ly,pcr
                ldd     dt_dg_x0,pcr    ; x = pointer - (press - icon left)
                subd    dt_dg_ix,pcr
                pshs    d
                ldd     <mouseXPos
                subd    ,s++
                bpl     ddp_x
                ldd     #0
ddp_x           addd    #4              ; in 8-pixel steps across (0.6, the
                andb    #$F8            ;   drag flicker: no shifting, so the
                std     <r4             ;   icon is redrawn in far less time)
                std     dt_dg_sx,pcr
                lda     dt_dg_slot,pcr  ; (a window: kept on the screen)
                cmpa    #$40
                bne     ddp_y0
                ldd     scrWidth
                subd    #DT_WR+2
                andb    #$F8
                cmpd    <r4
                bhs     ddp_y0
                std     dt_dg_sx,pcr
ddp_y0          lda     dt_dg_y0,pcr    ; y likewise
                suba    dt_dg_iy,pcr
                pshs    a
                lda     <mouseYPos
                suba    ,s+
                bcc     ddp_y
                clra
ddp_y           sta     <r5L
                sta     dt_dg_sy,pcr
                ldb     dt_dg_slot,pcr
                cmpb    #$40
                bne     ddp_sp
                ldb     dt_sbt,pcr
                subb    #DT_WB+1
                pshs    b
                cmpa    ,s+
                bls     ddp_yx
                stb     dt_dg_sy,pcr
ddp_yx          rts
ddp_sp
                lda     #1
                sta     <r3L
                jmp     PosSprite

; the drop: what is under the pointer
dt_drop         jsr     GetCurDir       ; (where it is now: dt_drop_fold)
                std     dt_mv_here,pcr
                lbsr    dt_inwin        ; in the window: a folder there
                bcc     ddr_dsk
                lbra    dt_drop_fold
ddr_dsk         lbsr    dt_inw2         ; the window behind: into its folder
                bcc     ddr_dk2
                ldb     w2_dv,pcr
                cmpb    dt_cur_drive,pcr
                bne     ddr_cpy         ;   (another drive: copied)
                lbsr    dt_get_selected_name
                lbsr    dt_nmu
                stx     <r6
                ldd     w2_dir,pcr
                jsr     MoveFile
                lbcc    dt_w2front
                lbra    dt_ferr
ddr_dk2         lbsr    dt_ohit         ; on the desk: which icon
                bcs     ddr_none
                cmpb    #DO_TRASH       ; the wastebasket
                lbeq    act_delete
                bhi     ddr_none
                cmpb    dt_cur_drive,pcr
                beq     ddr_none        ; its own drive: nothing to do
ddr_cpy         clr     utilCmd         ; (into its top folder)
                stb     utilDest        ; another drive: File Copy, told (0.557:
                lbsr    dt_get_selected_name ;   a folder too) ; the file and the drive
                leax    dt_name_buf,pcr
                ldy     #utilName
                ldb     #17
ddr_fc          lda     ,x+
                sta     ,y+
                decb
                bne     ddr_fc
                leax    s_dt_fcopy,pcr
                ldb     #1
                lbra    dt_run_sys
ddr_none        rts
s_dt_fcopy      fcn     "File Copy"


; Draw the 8 file slots in the window
dt_draw_grid    lbsr    dt_rows         ; (0.572) the rows on show: read
                clr     dt_clk_slot,pcr
dt_dg_lp        lda     dt_clk_slot,pcr
                cmpa    #8
                lbhs    dt_dg_done
                lbsr    dt_slot_fidx    ; slot -> file index on this page
                lbhs    dt_dg_done

                ; Slot position: col = slot & 3, row = slot >> 2
                lda     dt_clk_slot,pcr ; (0.551: the slot, not the file:
                anda    #3              ;   the view's order maps them)
                pshs    a
                ldb     #6              ; its byte column, its centre
                mul
                addb    #2
                addb    dt_wpc
                stb     dt_slot_col,pcr
                puls    a
                lbsr    dt_colx
                addd    #12
                std     dt_slot_x,pcr
                lda     dt_clk_slot,pcr
                cmpa    #4
                lda     #DT_ROW0_Y
                blo     dt_dg_r1
                lda     #DT_ROW1_Y
dt_dg_r1        adda    dt_wpy
                sta     dt_slot_y,pcr
dt_c_set

                ; Fetch file name from dt_names (17 bytes per entry)
                lda     dt_clk_slot,pcr
                lbsr    dt_slot_fidx
                ldb     #17
                mul
                leau    dt_names,pcr
                leau    d,u

                ; Clean name into dt_name_buf
                leax    dt_name_buf,pcr
                ldb     #16
dt_cptxt        lda     ,u+
                beq     dt_cpt_end
                cmpa    #$A0
                beq     dt_cpt_end
                sta     ,x+
                decb
                bne     dt_cptxt
dt_cpt_end      clr     ,x

                ; The file's own icon from its GEOS header (dt_load_icons),
                ; as GEOS shows it; without one, a built-in icon by its type
                lda     dt_clk_slot,pcr ; the file's index
                lbsr    dt_slot_fidx
                tfr     a,b
                leax    dt_icv,pcr
                lda     b,x
                bne     dic_rd
                lbsr    dt_get_icon     ; a later page's: read it now
                leax    dt_icv,pcr
                lda     b,x
dic_rd          cmpa    #1
                bne     dic_name
                andb    #DT_ICN-1
                lda     #64
                mul
                ldx     #DT_ICACHE
                leax    d,x
                lbra    dt_ic_ok
dic_name        leax    dt_ftype,pcr    ; a folder: the folder icon
                lda     b,x
                cmpa    #FOLDER
                bne     dic_nm
                leax    dt_ic_folder,pcr
                lbra    dt_ic_ok
dic_nm          cmpa    #DT_RS_BAS      ; RS-DOS files: by type (icons
                blo     dic_o9          ;   in order, 64 bytes each)
                suba    #DT_RS_BAS
                ldb     #64
                mul
                leax    dt_ic_rsbas,pcr
                leax    d,x
                lbra    dt_ic_ok
dic_o9          leax    dt_ic_os9file,pcr ; OS-9 files: by kind (LEAX sets
                cmpa    #DT_OS9_DATA    ;   Z: compare after it)
                blo     dic_nm2
                beq     dic_dat
                leax    dt_ic_os9prog,pcr
                cmpa    #DT_OS9_PROG
                lbeq    dt_ic_ok
                leax    dt_ic_os9mod,pcr
                lbra    dt_ic_ok
; a data file: by its name's ending (2026-12-26): .SNG a song
dic_dat         leau    dt_name_buf,pcr
dda_e           lda     ,u+
                bne     dda_e
                ldd     -5,u
                andb    #$DF            ; (small letters too)
                cmpd    #'.*256+'S
                lbne    dt_ic_ok
                ldd     -3,u
                anda    #$DF
                andb    #$DF
                cmpd    #'N*256+'G
                lbne    dt_ic_ok
                leax    dt_ic_song,pcr
                lbra    dt_ic_ok
; GEOS's own files with no icon in their header: a program, or a document
; (it went by the name's first letter: C a calculator, N a note pad ...)
dic_nm2         leax    dt_ic_app,pcr
                cmpa    #APPLICATION
                lbeq    dt_ic_ok
                cmpa    #DESK_ACC
                lbeq    dt_ic_ok
dic_doc         leax    dt_ic_doc,pcr
                lbra    dt_ic_ok

; A name too wide for its slot (DT_LBL_W) is cut and ends in "..." (0.527:
; one line, as Apple II GEOS; it was two lines before). In: dt_name_buf.
; Out: dt_l1.
dt_wrap         lbsr    dt_small
                leax    dt_name_buf,pcr
                stx     dt_wp,pcr
                lbsr    dt_strw
                ldx     dt_wp,pcr
                leau    dt_l1,pcr
                cmpd    #DT_LBL_W
                bls     dwr_cp
                leax    s_dt_dots,pcr   ; as much as fits before "..."
                lbsr    dt_strw
                pshs    d
                ldd     #DT_LBL_W
                subd    ,s++
                std     dt_wl,pcr
                ldd     #0
                std     dt_ww,pcr
                ldx     dt_wp,pcr
                leau    dt_l1,pcr
dwr_tl          lda     ,x
                beq     dwr_td
                bsr     dt_chw
                addd    dt_ww,pcr
                cmpd    dt_wl,pcr
                bhi     dwr_td
                std     dt_ww,pcr
                lda     ,x+
                sta     ,u+
                bra     dwr_tl
dwr_td          lda     -1,u            ; (no space before the dots)
                cmpa    #' '
                bne     dwr_dt
                leau    -1,u
dwr_dt          leax    s_dt_dots,pcr
dwr_cp          lda     ,x+
                sta     ,u+
                bne     dwr_cp
                rts

; A = a character, X kept -> D = its width
dt_chw          pshs    x,u
                jsr     GetCharWidth
                tfr     a,b
                clra
                puls    x,u,pc

s_dt_dots       fcn     "..."
dt_l1           zmb     20
dt_ww           fdb     0
dt_wl           fdb     0
dt_wp           fdb     0

; The icon, and its name in a box under it. A selected file shows as Apple
; II GEOS shows it: the icon inverted and the name reversed (the bold name
; and dashed outline changed the label's width, and in the 2-pixel font a
; bold name ran into its neighbours: 2026-11-01). A selection
; update (dt_dmode) redraws the same: icon and box are the same size either
; way, so the old state is covered exactly.
dt_ic_ok        stx     <r0
                ldb     dt_clk_slot,pcr ; (the drag's copy uses the same)
                lslb
                leau    dt_slot_ic,pcr
                stx     b,u
                lda     dt_slot_col,pcr
                sta     <r1L
                lda     dt_slot_y,pcr
                sta     <r1H
                ldd     #3*256+21       ; 24 x 21, GEOS's icon size
                sta     <r2L
                stb     <r2H
                jsr     BitmapUp
                clr     dt_bl_rev,pcr
                lda     dt_slot_y,pcr   ; (the icon: r2-r4)
                sta     <r2L
                adda    #20
                sta     <r2H
                clra
                ldb     dt_slot_col,pcr
                lslb
                rola
                lslb
                rola
                lslb
                rola
                std     <r3
                addd    #23
                std     <r4
                lda     dt_clk_slot,pcr
                cmpa    dt_selected,pcr
                bne     dt_lbl_ct
                inc     dt_bl_rev,pcr   ; invert the icon
                jsr     InvertRectangle
dt_lbl_ct       tst     dt_cb,pcr       ; (nothing cut: its piece of code is not
                beq     dt_lbl_go       ;   fetched for every name on a stock 64K)
                lbsr    dt_cut_grey
dt_lbl_go       ldd     dt_slot_x,pcr   ; the name, centred under the icon,
                std     dt_bl_cx,pcr    ;   inside the window (x 2..215)
                ldd     #DT_WL+1
                addd    dt_wpx
                std     dt_bl_min,pcr
                addd    #DT_SBX-DT_WL-2
                std     dt_bl_max,pcr
                lbsr    dt_wrap         ; one line, cut with "..."
                leax    dt_l1,pcr
                lda     dt_bl_rev,pcr
                ldb     dt_slot_y,pcr
                addb    #28             ; baseline = top_y + 28
                lbsr    dt_lbl_at
                ldd     #1
                std     dt_bl_min,pcr
                ldd     dt_sr,pcr       ; (2026-12-19: the screen's right
                subd    #1              ;   less one)
                std     dt_bl_max,pcr

dt_dg_next      tst     dt_dmode,pcr    ; selection update: one slot only
                beq     dt_dg_inc
                rts
dt_dg_inc       inc     dt_clk_slot,pcr
                lbra    dt_dg_lp
dt_dg_done      rts

; DeskTop main application entry point
app_start
                ; The colour question: in color mode only (Display), once
                ; after every power-up or reset, when the phase changes
                ; (2026-11-02); black and white asks nothing.

                leax    dt_redraw_all,pcr ; what a closing box or accessory
                stx     recoverVector   ;   could not keep (0.525)
                leax    dt_tick,pcr     ; keep the clock current
                stx     appMain
                stx     inputVector
                stx     mouseFaultVec
                leax    dt_press,pcr
                stx     otherPressVec
                leax    app_key,pcr
                stx     keyVector

                ; Enable mouse pointer
                orcc    #CC_C
                ldd     <mouseXPos
                std     <r11
                ldy     #0
                ldb     <mouseYPos
                leay    b,y
                jsr     StartMouseMode
                lbsr    dt_menu_on      ; the menus on (drawn already, before
                                        ;   the copy: dt_entry)
                tst     <DT_HOWSTART    ; a cold start: the Clock panel offered
                bne     as_ml           ;   once, from the time last set (the
                tst     clkAsked        ;   CoCo has no clock:
                bne     as_ml           ;   2026-11-07)
                inc     clkAsked
                lda     #1
                sta     utilCmd
                leax    s_dt_clock,pcr
                lbsr    dt_run_acc
as_ml           jmp     MainLoop
DT_HOWSTART     equ     $6B             ; (the Kernal's k_howstart: 0 cold)
s_dt_clock      fcn     "Clock"

; Mouse click handler. dt_press stays in memory: whether this is the second
; press of a double click is noted before a piece of code is fetched (2026-12-30:
; on a stock 64K its time ran out meanwhile, and the file was only chosen)
                resident dt_press
dt_press        lda     dblClickCount
                sta     dt_dbl,pcr
                lbra    dt_click
dt_dbl          fcb     0
dt_click
                tst     <mouseData      ; button press? (bit 7 clear)
                bpl     dt_ck_pr
                tst     ui_rec+UR_PGD,pcr ; (0.551) a release: the scroll
                lbpl    dt_clk_done     ;   bar's thumb let go
                lbra    dt_pgclick
dt_ck_pr
                lda     <mouseYPos      ; the clock box: the full date and time
                cmpa    #12
                bhi     dt_ck_no
                ldd     <mouseXPos
                cmpd    dt_clk_l,pcr
                blo     dt_ck_no
                lbra    dt_clock_info
dt_ck_no        lda     <mouseYPos      ; the task bar
                cmpa    dt_sbt,pcr
                lbhi    dt_barclick

                lbsr    dt_inwin        ; the window, else the desk's icons
                bcs     dcw_w           ;   (2026-12-28: anywhere on it)
                lbsr    dt_inw2
                lbcs    dt_w2front
                lbsr    dt_ohit
                lbcs    dt_clk_done
                lbra    dt_obj_arm

dcw_w           tst     dt_win_open,pcr ; a closed window: nothing there
                lbeq    dt_clk_done
                lbsr    dt_my      ; the title bar: the close box
                tst     barRows
                beq     dcw_t
                adda    #DT_MR
                cmpa    #DT_WT+10
                bls     dcw_t1
                suba    #DT_MR
                cmpa    #DT_WT+11       ; (its menus: the Kernal's)
                bhi     dcw_fl
                rts
dcw_t           cmpa    #DT_WT+10
                bhi     dcw_fl
dcw_t1
                UI      UI_INCLOSE      ; (0.536: the UI Library)
                lbcs    dt_close_box
                lbra    dt_win_arm      ; else the window may be dragged
dcw_fl          cmpa    #DT_WT+20       ; the folder line: the up button
                bhi     dcw_body
                lbsr    dt_mx
                cmpd    #DT_WL+13
                lbls    dt_up_folder
                rts
dcw_body        cmpa    #DT_WB-11       ; the status line
                bhs     dcw_x
                lbsr    dt_mx      ; (0.551) the scroll bar
                cmpd    #DT_SBX
                blo     dcw_grid
                bra     dt_pgclick
dcw_x           rts
dcw_grid        lbsr    dt_slot_at      ; the icons (none: the choice undone)
                bcs     dt_clk_empty
                lbsr    dt_drag_arm     ; a drag may start from this press

                ; Check double click
                cmpa    dt_selected,pcr
                bne     dt_clk_new
                tst     dt_dbl,pcr
                beq     dt_set_dbl
                ; Double click on selected file!
                clr     dblClickCount
                lbra    act_open        ; open file picker / launch
dt_set_dbl      lda     dblClkTime     
                sta     dblClickCount
                rts

dt_clk_new      pshs    a               ; the double-click time from the press on
                lda     dblClkTime      ;   (2026-12-30: not from the end of the
                sta     dblClickCount   ;   redraw. The main loop knows when each
                puls    a               ;   press was made, and a second click a
                                        ;   second later opened the file)
                ldb     dt_selected,pcr ; redraw only the two slots involved
                sta     dt_selected,pcr ;   (the whole window took ~0.6 s)
                pshs    a
                tfr     b,a
                bsr     dt_upd_slot     ; the old one, now plain
                puls    a
                bra     dt_upd_slot     ; the new one, selected

; The close box: a press there closes the window
dt_close_box    lbra    dt_close_win

; The up-arrow: the parent folder. The deskTop shows a disk's root only
; (folders are still to come), which has no parent.

; The scroll bar (0.551; was "< 1/2 >"): a press or a release on it; the
; rows shown from the one it asks for (a row of four icons per arrow, two
; per press on the track, the thumb let go anywhere)
dt_pgclick      lbsr    dt_last_page
                tfr     a,b
                lda     dt_cur_page,pcr
                std     ui_rec+UR_PG,pcr
                UI      UI_PGHIT
                tsta
                bmi     ddg_x
                cmpa    dt_cur_page,pcr
                beq     ddg_x
                sta     dt_cur_page,pcr
                lbra    dt_page_redraw
ddg_x           rts

dt_clk_empty    lda     dt_selected,pcr
                ldb     #$FF
                stb     dt_selected,pcr
                bsr     dt_upd_slot
dt_clk_done     rts

; dt_upd_slot: A = slot ($FF: none) -> redraw its outline and label only
dt_upd_slot     cmpa    #$FF
                beq     dus_x
                sta     dt_clk_slot,pcr
                inc     dt_dmode,pcr
                lbsr    dt_dg_lp        ; one slot (dt_dg_next returns)
                clr     dt_dmode,pcr
                clr     <currentMode
dus_x           rts

; String constants
s_dt_diskname   fcc     "TIGER"
                zmb     13
s_dt_kfree_s    fcn     "K free"
; Each drive's disk name as last read (empty: none read, or no disk), for
; its label (2026-11-01: drive A showed drive B's disk's name)
dt_dnames       zmb     4*17

; dt_keep_name: after OpenDisk (carry: no disk), the current drive's name
dt_keep_name    pshs    cc
                lda     dt_cur_drive,pcr
                ldb     #17
                mul
                leay    dt_dnames,pcr
                leay    d,y
                clr     ,y
                puls    cc
                bcs     dkn_x
                leax    dt_dkptr,pcr
                jsr     GetPtrCurDkNm
                ldx     dt_dkptr,pcr
                ldb     #16
dkn_l           lda     ,x+
                beq     dkn_e
                cmpa    #$A0
                beq     dkn_e
                sta     ,y+
                decb
                bne     dkn_l
dkn_e           clr     ,y
dkn_x           rts

;----------------------------------------------------------------------
; Wallpapers (0.646; 2026-11-15,
; the tiles kept): Settings > Display's Wallpaper (vidCfg+5: 0 none, 1-4)
; (1-5) is "Wallpaper n" in System, a raw 256 x 192 screen (6144 bytes, 8 rows a
; sector; art/wallpapers.py). dt_drect fills the desk's area r2-r4 with its
; tiles, then the picture's rows and columns of that area over them, read a
; sector at a time into diskBlkBuf from the disk (no memory kept: on a 64K
; machine the deskTop is all that runs).
;----------------------------------------------------------------------
dt_drect        ldd     scrWidth        ; (2026-12-28: the wallpapers are for
                cmpd    #256            ;   the 1-bit screen; else the pattern)
                bne     dtdr_r
                lda     vidCfg+5        ; (0.657; 2026-11-17: the
                beq     dtdr_r           ;   desk's pattern flashed before the
                cmpa    #8              ;   wallpaper) a wallpaper: painted
                bhi     dtdr_r           ;   straight away; the pattern only if
                ldx     <r2             ;   it cannot be (no file, a disk
                ldy     <r3             ;   error), the area kept for it
                ldu     <r4
                pshs    x,y,u
                lbsr    fm_paper        ; (the painting: apps/fm/paper.asm)
                puls    x,y,u
                bcc     dtdr_x
                stx     <r2
                sty     <r3
                stu     <r4
dtdr_r           jmp     Rectangle
dtdr_x           rts
                include "../fm/paper.asm"
                include "../fm/places.asm"

; A = pattern: a GEOS pattern number, or DT_PAT_DESK for the deskTop's own
; grey. GEOS's 50% grey (pattern 2) alternates single pixels, which a
; composite CoCo 2 turns into orange and blue artifact colour; 2x2 blocks
; are too wide for that, so the grey stays grey (2026-11-01).
dt_setpat       cmpa    #DT_PAT_DESK    ; the desk: the background chosen in
                bne     dsp_n           ;   Display (2026-11-02:
                pshs    x               ;   tiles that wrap endlessly; artifact
                leax    dt_bg_bw,pcr    ;   colour gone, 2026-11-07)
                ldb     vidCfg+2
                cmpb    #8
                blo     dsp_i
                clrb
dsp_i           lda     b,x
                puls    x
                jmp     SetPattern
dt_bg_bw        fcb     2,7,5,3,15,17,19,0  ; (as the video driver's list; 2026-12-28:
                                        ;   GEOS's 50% grey first, then the light
                                        ;   dots)
dsp_n           cmpa    #DT_PAT_OWN     ; (a branch to SetPattern would be
                beq     dsp_own         ;   PC-relative from org 0: JMP)
                jmp     SetPattern
dsp_own         pshs    x
                leax    dt_pat_desk,pcr
                stx     <curPattern
                puls    x,pc
dt_pat_desk     fcb     $CC,$CC,$33,$33,$CC,$CC,$33,$33


;----------------------------------------------------------------------
; The clock (2026-11-01): GEOS's 40-column deskTop shows the date
; and time; at 256 wide the menu bar leaves the clock box 41 pixels, so it
; shows the time ("6:20 PM") and a click on it shows the full date and time.
; The Kernal counts the time (year...seconds, geosvars); appMain redraws it
; when the minute changes.
;----------------------------------------------------------------------
dt_tick         ldb     daReply         ; (0.606) an accessory answered
                beq     dtk_s           ;   after the deskTop was let go for
                clr     daReply         ;   it (Settings beside File Tools
                pshs    b               ;   and the UI Library: no room): the
                lda     sysDrv          ;   deskTop read again, the panel it
                jsr     SetDevice       ;   chose run now
                ldd     dt_acd,pcr      ; (2026-12-30: from the folder it was
                jsr     SetCurDir       ;   chosen in: a program in a folder of
                puls    b               ;   Applications was not found)
                ldx     #utilName
                decb
                lbra    dt_run_sys
dtk_s           tst     stLast          ; (2026-12-19) a panel opened from
                bpl     dtk_0           ;   Settings has closed: Settings
                lda     stLast          ;   again, on its category (one
                anda    #$7F            ;   control panel; its Close ends
                sta     stLast          ;   it)
                leax    s_dt_settings,pcr
                lbra    dt_run_acc
dtk_0           lbsr    dt_drag_tick
                ldd     cbSeq           ; (2026-12-29) something was copied:
                cmpd    dt_cbs,pcr      ;   files to paste?
                beq     dtk_cb
                lbsr    dt_cb_read
dtk_cb          lda     #MENU_ACTION|ITEM_DIM ; cut and copy, dimmed while no
                ldb     dt_selected,pcr ;   file is chosen,
                incb
                beq     dtk_c1
                lda     #MENU_ACTION
dtk_c1          sta     m_file+7+5*2+2,pcr
                sta     m_file+7+5*3+2,pcr
                lda     #MENU_ACTION|ITEM_DIM ; paste, while there is nothing,
                tst     dt_cb_nm,pcr    ;   or nowhere to put it
                beq     dtk_c2
                tst     dt_win_open,pcr
                beq     dtk_c2
                tst     dt_in_trash,pcr
                bne     dtk_c2
                lda     #MENU_ACTION
dtk_c2          sta     m_file+7+5*4+2,pcr
                clra                    ; the screen mode, the background or
                ldb     vidCfg          ;   the wallpaper changed (Display):
                cmpd    dt_vseen,pcr    ;   all drawn again, unless already
                bne     dtk_vr          ;   drawn since (dt_draw_all notes
                ldd     vidCfg+2        ;   what it drew: 0.673,
                cmpd    dt_vseen+2,pcr  ;   2026-11-21: a second redraw after
                bne     dtk_vr          ;   the panel closed)
                ldd     vidCfg+4
                cmpd    dt_vseen+4,pcr
                beq     dtk_v
dtk_vr          lbsr    dt_redraw_all
dtk_v
                tst     diskChanged     ; a utility changed the disk: read
                beq     dtk_dc0         ;   it again (disk > open)
                tst     mmuKind         ; (2026-12-31) a stock machine: from its start
                lbeq    dtk_new         ;   (dt_entry knows of the disk, and keeps the
                                        ;   window). What the utility used lies about
                                        ;   the pool, and the UI Library found no room:
                                        ;   a bare window after Rename
                clr     diskChanged
                inc     dt_ap_dirty,pcr ; (the menus and the Trash again)
                lbra    ado_go
dtk_dc0
                lda     numDrives       ; Settings changed the drives (how
                cmpa    dt_ndrives,pcr  ;   many, or their kinds): the
                bne     dtk_dc          ;   column again (the deskTop only
                ldd     driveType       ;   learns of it here)
                cmpd    dt_dkind,pcr
                bne     dtk_dc
                ldd     driveType+2
                cmpd    dt_dkind+2,pcr
                beq     dtk_d
dtk_dc          lda     numDrives
                sta     dt_ndrives,pcr
                ldd     driveType
                std     dt_dkind,pcr
                ldd     driveType+2
                std     dt_dkind+2,pcr
                lbsr    dt_redraw_all   ; (2026-12-28: they may be anywhere)
dtk_d
                lda     minutes
                cmpa    dt_last_min,pcr
                beq     dtk_x
                bra     dt_clock_draw
dtk_x           rts
dtk_new         lda     dt_win_open,pcr
                sta     DT_WOPEN
                jmp     EnterDeskTop

dt_clock_draw   lda     minutes         ; (0.580; 2026-11-11: the
                sta     dt_last_min,pcr ;   clock's drawing in the UI Library,
                tst     barRows
                beq     dcd_1
                ldd     #TB_PIECE*256+TF_CLOCK
                jmp     SysPiece
dcd_1           ldd     dt_clk_l,pcr    ;   for every program's menu bar)
                UI      UI_CLOCK
                rts

; the waste basket: empty or full (dt_trfull), its label under it
dt_draw_trash   ldb     #DO_TRASH
                lbra    dt_obj_draw

; the clock box clicked: Clock Info, the full date and time with an analog
; clock (a SYSTEM accessory since 0.6: the deskTop split; its Set Clock
; button answers through daReply, the Clock panel then run here)
dt_clock_info   leax    s_dt_ckinfo,pcr
; X = a deskTop accessory's name (TIGER Info, Clock Info, Settings): run
; it, then the panel it names in utilName, if it answers (daReply)
dt_run_acc      clr     daReply
                clrb
                lbsr    dt_run_sys
                leax    dt_tick,pcr     ; (the clock's hook off again)
                stx     appMain
                lda     #$FF            ; the clock drawn again after (the
                sta     dt_last_min,pcr ;   Clock panel may change it)
                ldb     daReply         ; (0.575: 1 an accessory, 2 an
                beq     dra_x           ;   application: Disk Utilities')
                clr     daReply
                ldx     #utilName
                decb
                lbra    dt_run_sys
dra_x           rts
s_dt_ckinfo     fcn     "Clock Info"
s_dt_prnp       fcn     "Printer"

dt_last_min     fcb     $FF
dt_vseen        fdb     $FFFF,$FFFF,$FFFF
                fcb     $FF     ; the phase, mode, backgrounds drawn with

; D = an offset in this module -> D = its address
dt_abs          pshs    x
                leax    mod_start,pcr
                pshs    x
                addd    ,s++
                puls    x,pc

s_dt_trash      fcn     "Trash"
s_dt_printer    fcn     "Printer"

; The menus: Apple II GEOS's set (2026-11-01), generated by
; tools/mkmenus.py with their CLEAR+key shortcuts (dt_keys)
                include "tiger5.inc"    ; TIGER 5, the names' font (art/tiger5.py)
                include "dtmenus.inc"
; (2026-12-28) the bar up the TIGER menu's side: TIGER OS, the stripes above
; it (art/menu_band.py). The Kernal calls it when it has drawn the menu. A
; menu too short for all of it shows TIGER alone, black above.
; Include dtband.inc: the picture, as code (far memory; data would be near)
dt_band         lda     <r2H            ; (r2, r3, r4: the menu's box)
                suba    #3              ; the last 3 rows: the corner is round
                sta     dbn_y,pcr
                suba    <r2L
                deca                    ; the rows between
                cmpa    #DT_BAND_H
                blo     dbn_1
                lda     #DT_BAND_H      ; (taller: black over the picture)
dbn_1           cmpa    #DT_BAND_F
                bhs     dbn_2
                cmpa    #DT_BAND_S
                lblo    dbn_x           ; no room: no bar
                lda     #DT_BAND_S
dbn_2           sta     dbn_h,pcr
                inc     <r2L            ; black behind it all
                dec     <r2H
                ldd     <r3
                pshs    d
                addd    #1
                std     <r3
                addd    #14
                std     <r4
                ldd     <curPattern
                pshs    d
                lda     #1
                jsr     SetPattern
                jsr     Rectangle
                puls    d
                std     <curPattern
                puls    d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     dbn_x0,pcr
                lda     dbn_y,pcr
                suba    dbn_h,pcr
                sta     dbn_y,pcr       ; the first row's place
                lda     #DT_BAND_H      ;   and the picture's rows before it
                suba    dbn_h,pcr
                sta     dbn_h,pcr
                include "dtband.inc"
dbn_x           rts
; D, X, Y, U = four rows of the picture: drawn at dbn_y, which goes down one
; for each; the first dbn_h are passed over
dbn_4           pshs    x,y,u
                bsr     dbn_row
                puls    d
                bsr     dbn_row
                puls    d
                bsr     dbn_row
                puls    d
dbn_row         tst     dbn_h,pcr
                beq     dbr_1
                dec     dbn_h,pcr
                rts
dbr_1           std     dbn_b+1,pcr
                leax    dbn_b,pcr
                stx     <r0
                lda     dbn_x0,pcr
                sta     <r1L
                lda     dbn_y,pcr
                sta     <r1H
                inc     dbn_y,pcr
                lda     #2
                sta     <r2L
                deca
                sta     <r2H
                jmp     BitmapUp
dbn_y           fcb     0
dbn_h           fcb     0
dbn_x0          fcb     0
dbn_b           fcb     130,0,0         ; (BitmapUp: 2 bytes as they are)
                include "trash.asm"

; (0.659; 2026-11-17) with no window
; open the appls and geos menus are made from the system drive: read from
; it the first time (dtApA 0), from the names kept after that
                include "../fm/appsmenu.asm"
dml_n           fcb     0
dml_dv          fcb     0
dml_p           fdb     0
dt_apbuf        fdb     DT_APNM         ; where dt_apda adds its names
dt_apnm2        zmb     (DT_APPL_MAX+1)*17
dt_apcd         fdb     0
s_dt_apps       fcn     "Applications"
dt_nfnd         fcb     0
dt_ap_id        fdb     $FFFF           ; the disk the menus were made for
dt_ap_drv       fcb     $FF             ;   (its ID, its drive)
dt_ap_dirty     fcb     0               ; a program may have come or gone
dt_cm           fcb     0               ; (0.558) the menus from the kept names
dt_trfull       fcb     0               ; the Trash has something in it

; D = an address -> D = its offset from this module (the menus want those)
dt_rel          pshs    x
                leax    mod_start,pcr
                pshs    x
                subd    ,s++
                puls    x,pc

; the desk accessories (GEOS type DESK_ACC) as items of the geos menu
; after its fixed ones, as GEOS lists them
                include "../fm/appsdas.asm"
act_da          suba    #DT_GEOS_N
                pshs    a
                jsr     GotoFirstMenu
                puls    a
                cmpa    dt_nda,pcr
                bhs     ada_x
                ldb     #17
                mul
                ldx     #DT_DANM
                leax    d,x
                leau    dt_name_buf,pcr
                ldb     #16
ada_cp          lda     ,x+
                beq     ada_e
                cmpa    #$A0
                beq     ada_e
                sta     ,u+
                decb
                bne     ada_cp
ada_e           clr     ,u
                leax    dt_name_buf,pcr
                stx     <r6
                jsr     GetFile         ; (comes back when it closes)
                bcc     ada_x
                tfr     x,y             ; (0.745: the error)
                leax    dt_name_buf,pcr
                lbra    dt_load_err
ada_x           rts
dt_nda          fcb     0

; appls > an application: A = the item. One on another drive (drive A's,
; listed while another is open): that drive first, and back if it fails
act_appl        pshs    a
                jsr     GotoFirstMenu
                puls    b
                cmpb    dt_napp,pcr
                beq     act_allp        ; (0.685) the last: All programs...
                bhi     aap_x
                leax    dt_appl_dv,pcr
                lda     b,x
                sta     aap_dv,pcr
                leax    dt_appl_p,pcr
                lslb
                ldx     b,x
                leau    dt_name_buf,pcr
                ldb     #16
aap_cp          lda     ,x+
                beq     aap_e
                cmpa    #$A0
                beq     aap_e
                sta     ,u+
                decb
                bne     aap_cp
aap_e           clr     ,u
                lda     aap_dv,pcr
                cmpa    dt_cur_drive,pcr
                lbeq    ao_launch
                jsr     GetCurDir       ; this drive's folder, for coming back
                std     aap_dir,pcr
                lda     aap_dv,pcr
                lbsr    dt_setd
                jsr     OpenDisk
                bcs     aap_bk
                lbsr    ao_launch       ; (an application does not come back)
aap_bk          lda     dt_cur_drive,pcr
                lbsr    dt_setd
                jsr     OpenDisk
                ldd     aap_dir,pcr
                jmp     SetCurDir
aap_x           rts
; (0.685) apps > All programs...: the launcher, a SYSTEM accessory; the
; program chosen in it is run after it (dt_run_acc, daReply)
act_allp        leax    s_dt_prog,pcr
                lbra    dt_run_acc
s_dt_prog       fcn     "Programs"
mi_allp         fcn     "All programs..."
aap_dv          fcb     0
aap_dir         fdb     0

dt_napp         fcb     0
dt_mai          fcb     0
dt_appl_p       zmb     (DT_APPL_MAX-1)*2 ; (0.685: 7, the 8th item the launcher)
dt_appl_dv      zmb     DT_APPL_MAX-1
dt_aptx         zmb     (DT_APPL_MAX-1)*20 ; (0.659) "A: name" items' texts

; items still to come: say so
; geos > Settings...: the Drives control panel for now (
; 2026-11-01: the drive setup first, the full Settings later). A desk
; accessory kept as a SYSTEM file, so it is not in the accessory list.
; geos > Settings...: the System Settings box (2026-11-02: one
; place for the settings panels), an icon for each panel; the one chosen
; is run after the box closes (each a desk accessory kept as a SYSTEM file)
; (2026-12-30) Computer: the drives and devices (apps/computer.asm). It answers
; 5 for a drive to be opened (dt_run_sys)
act_computer    jsr     GotoFirstMenu
                leax    s_dt_comp,pcr
                lbra    dt_run_acc
s_dt_comp       fcn     "Computer"
act_settings    jsr     GotoFirstMenu   ; (Settings: a SYSTEM accessory since
                leax    s_dt_settings,pcr ; 0.6, the deskTop split; the panel
                lbra    dt_run_acc      ;   chosen is run after it)
s_dt_settings   fcn     "Settings"
; geos > Task Manager (0.729): a SYSTEM accessory, run as Settings is
; disk > utilities (0.575; 2026-11-11: the disk menu's tools in
; one program): Disk Utilities, a SYSTEM accessory as Settings; the tool
; chosen in it is run after it (dt_run_acc)
act_dutil       leax    s_dt_du,pcr
                lbra    dt_run_acc
s_dt_du         fcn     "Disk Utilities"
; X = a SYSTEM file's name, B = 0: run it as a desk accessory, 1: as an
; application (the utilities and control panels: not in the menus' lists)
dt_run_sys      cmpb    #4              ; (5 less 1: Computer: a drive opened)
                bne     drs_1
                lda     utilDrive
                lbra    dt_select_drive
drs_1           pshs    b,x
                jsr     GotoFirstMenu
                lda     dt_cur_drive,pcr ; the utilities come from the system
                sta     utilDrive       ;   drive (A, or a hard drive: 0.546);
                lda     sysDrv          ;   they work on the deskTop's drive
                jsr     SetDevice       ;   (utilDrive)
                ldx     1,s
                stx     <r6
                jsr     FindFile
                puls    b,x
                bcs     ast_nod
                ldy     #dirEntryBuf
                sty     <r9
                pshs    x
                tstb
                bne     drs_app
                jsr     LdDeskAcc       ; (comes back when it closes)
                tfr     x,y             ; (0.745: the error)
                puls    x
                bcs     drs_err
                lda     dt_cur_drive,pcr ; (whatever drive it left)
                jmp     SetDevice
drs_err         pshs    x,y
                lda     dt_cur_drive,pcr
                jsr     SetDevice
                puls    x,y
                bra     dt_load_err
drs_app         jsr     LdApplic        ; (comes back only if it failed)
                tfr     x,y             ; (0.745: the error)
                puls    x
                pshs    x,y
                lda     dt_cur_drive,pcr
                jsr     SetDevice
                puls    x,y
; X = the name of what could not be opened, Y = the error (as the call
; returned it in X): ErrorBox's box (0.745; was one message for any error,
; "too little memory, or unreadable")
dt_load_err     exg     x,y
                jmp     ErrorBox
ast_nod         pshs    x               ; not on drive A
                lda     dt_cur_drive,pcr
                jsr     SetDevice
                puls    x
ast_no          stx     <a2
                leax    dlg_nodrv,pcr
                stx     <r0
                jmp     DoDlgBox
dlg_nodrv       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,24
                fdb     s_nodrv1
                fcb     DBVARSTR,8,38
                fcb     a2
                fcb     OK,16,70
                fcb     0
s_nodrv1        fcn     "The system disk does not have"

act_notyet      jsr     GotoFirstMenu
                leax    dlg_notyet,pcr
                stx     <r0
                jmp     DoDlgBox
dlg_notyet      fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_ny1
                fcb     DBTXTSTR,16,38
                fdb     s_ny2
                fcb     OK,16,70
                fcb     0
s_ny1           fcn     "This is not ready yet."
s_ny2           fcn     "It comes in a later TIGER."

; disk > open: read the disk again (the window opens if closed)
act_dopen       jsr     GotoFirstMenu
                ldd     #0              ; (from the top)
                jsr     SetCurDir
                clr     DT_PATHN
ado_go          clr     dt_loaded,pcr   ; read the disk again, whatever
                tst     dt_win_open,pcr ; (0.534) an open window stays as it
                lbne    dtd_nodisk      ;   is until the folder is read: no
ado_o           lda     dt_cur_drive,pcr ;   blank window, no missing title
                lbra    dt_select_drive
; disk > close: the window closes
act_dclose      jsr     GotoFirstMenu
                tst     dt_win_open,pcr
                beq     adc_x
                lbra    dt_close_win
adc_x           rts

; geos > deskTop info
act_dtinfo      jsr     GotoFirstMenu
                leax    dlg_dtinfo,pcr
                stx     <r0
                jmp     DoDlgBox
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

; the desk accessory of dt_name_buf is run, or its error said
dt_run_nm       leax    dt_name_buf,pcr
                stx     <r6
                jsr     GetFile         ; (it comes back when it closes)
                bcc     dnm_x
                tfr     x,y             ; (0.745: the error)
                leax    dt_name_buf,pcr
                lbra    dt_load_err
dnm_x           rts

; file > info: the selected file's name, type and class (its header)
; file > info: the File Info panel (a desk accessory kept as a SYSTEM file;
; 2026-11-02: RBF's attributes, owner and dates shown), told the
; file's name in utilName
act_info        jsr     GotoFirstMenu
                lda     dt_selected,pcr
                cmpa    #$FF
                lbeq    dt_no_sel
                lbsr    dt_get_selected_name
                leax    dt_name_buf,pcr
                ldy     #utilName
                ldb     #16
ain_c           lda     ,x+
                beq     ain_e
                cmpa    #$A0
                beq     ain_e
                sta     ,y+
                decb
                bne     ain_c
ain_e           clr     ,y
                leax    s_dt_finfo,pcr
                clrb
                lbra    dt_run_sys
s_dt_finfo      fcn     "File Info"

; view > clean up: every icon of the desk to its own place
act_clean       jsr     GotoFirstMenu
                ldx     #DT_POS
                ldb     #2*(DO_LAST+1)
acl_l           clr     ,x+
                decb
                bne     acl_l
                lbsr    dt_redraw_all
                lbra    dt_pl_save

; A = slot 0..7 -> A = the file's place in dt_names (0.572: 0-15, file v
; of the view in place v & 15; dt_rows has read it). Returns the flags of
; a compare with the view's count: BLO = a real file, BHS = this slot is
; past the end of the list. B is preserved.
dt_slot_fidx    pshs    b
                ldb     dt_cur_page,pcr
                lslb
                lslb                    ; B = the first row * 4 (0.551: rows
                                        ;   scroll, dt_cur_page the first)
                pshs    a
                addb    ,s+             ; + slot
                tfr     b,a
                cmpa    dt_vn,pcr       ; (0.551: those the view shows)
                bhs     dsf_x
                anda    #15             ; (carry kept)
dsf_x           puls    b,pc            ; PULS without CC keeps the flags

; "<n> files" into dt_files_buf: up to 255 (0.572)
dt_files_text   leax    dt_files_buf,pcr
                lda     dt_vn,pcr       ; (0.551: those in view)
                clr     dt_fz,pcr
                ldb     #'0-1
dft_h           incb
                suba    #100
                bhs     dft_h
                adda    #100
                cmpb    #'0
                beq     dft_t0
                stb     ,x+
                inc     dt_fz,pcr
dft_t0          ldb     #'0-1
dft_t           incb
                suba    #10
                bhs     dft_t
                adda    #10
                tst     dt_fz,pcr
                bne     dft_tp
                cmpb    #'0
                beq     dft_ones
dft_tp          stb     ,x+
dft_ones        adda    #'0
                sta     ,x+
                leay    s_files_sfx,pcr
                lda     dt_vn,pcr       ; "1 file", not "1 files"
                cmpa    #1
                bne     dft_cp
                leay    s_file_sfx,pcr
dft_cp          lda     ,y+
                sta     ,x+
                bne     dft_cp
                rts
s_files_sfx     fcn     " files"
s_file_sfx      fcn     " file"
dt_fz           fcb     0

; The view (0.551; 2026-11-09): view > by icon (the folder's
; own order), by size (largest first), by type, by date (newest first), by
; name, and only the applications or only the desk accessories. DT_ORD
; holds the files shown, in order (dt_vn of them); dt_slot_fidx goes
; through it, so the names, icons and types stay where they were read.
DT_ORD          equ     mod_end         ; 255: the files in view order
DT_XDATA        equ     256
DV_ICON         equ     0
DV_SIZE         equ     1
DV_TYPE         equ     2
DV_DATE         equ     3
DV_NAME         equ     4
DV_APPL         equ     5
DV_DACC         equ     6
act_vicon       lda     #DV_ICON
                bra     av_set
act_vsize       lda     #DV_SIZE
                bra     av_set
act_vtype       lda     #DV_TYPE
                bra     av_set
act_vdate       lda     #DV_DATE
                bra     av_set
act_vname       lda     #DV_NAME
                bra     av_set
act_vappl       lda     #DV_APPL
                bra     av_set
act_vdacc       lda     #DV_DACC
                include "../fm/sort.asm"

; A = the last first row (0.551: rows of four scroll; 0 for 8 files or
; fewer): the rows, less the two showing
dt_last_page    lda     dt_vn,pcr
                lsra                    ; (0.572: up to 255 files)
                lsra
                ldb     dt_vn,pcr
                andb    #3
                beq     dlp_r
                inca
dlp_r
                suba    #2
                bhi     dlp_x
dlp_zero        clra
dlp_x           rts

; Clear the window interior (y 29..125, x 3..216: below the title bar's
; rule, above the footer) and draw the current page into it.
dt_page_redraw  lda     #$FF            ; the page's files are different ones
                sta     dt_selected,pcr
                clra                    ; pattern 0 = white
                lbsr    dt_setpat
                lbsr    dt_wrect
                fcb     DT_GRID_Y0,DT_GRID_Y1,DT_WL+1,DT_SBX-1
                jsr     Rectangle
                lbsr    dt_draw_footer
                lbra    dt_draw_grid

; A = the first row to show
anp_go          pshs    a
                bsr     dt_last_page
                cmpa    ,s
                bls     anp_l
                lda     ,s
anp_l           leas    1,s
                cmpa    dt_cur_page,pcr
                beq     anp_no
                sta     dt_cur_page,pcr
                bra     dt_page_redraw
anp_no          rts

act_reset       jsr     GotoFirstMenu
                jmp     JT_WARM         ; the Kernal's fixed warm-start entry ($9803)

; options > shut down (2026-12-30; BASIC until then): asked first, then out to
; RS-DOS by a cold start of the ROMs, when the machine can be switched off.
; Nothing waits to be written by then: sectors go to the drive at once (the
; Disk Cache writes through), and the tasks ended when the deskTop came
; (EnterDeskTop). What a later version keeps back is to be written here.
act_shut        jsr     GotoFirstMenu
                leax    dlg_shut,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                bne     ash_x
                jsr     DoneWithIO      ; (the drive in use: finished with)
                jsr     ToBasic         ; (the Kernal's way out: motors off, a
                                        ;   MOOH's MMU off, BASIC's own start)
ash_x           rts
dlg_shut        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,22
                fdb     s_shut1
                fcb     DBTXTSTR,8,36
                fdb     s_shut2
                fcb     YES,4,52
                fcb     NO,16,52
                fcb     0
s_shut1         fcn     "Shut down TIGER, to RS-DOS?"
s_shut2         fcn     "Save your work first."

; Helper: Get null-terminated name of selected file into dt_name_buf
dt_get_selected_name
                lda     dt_selected,pcr
                cmpa    #$FF
                beq     dgsn_none
                lbsr    dt_slot_fidx
                ldb     #17
                mul
                leau    dt_names,pcr
                leau    d,u
                leax    dt_name_buf,pcr
                ldb     #16
dgsn_lp         lda     ,u+
                beq     dgsn_end
                cmpa    #$A0
                beq     dgsn_end
                sta     ,x+
                decb
                bne     dgsn_lp
dgsn_end        clr     ,x
dgsn_none       rts

; File > open: Open selected file or show file picker
act_open        lda     dt_selected,pcr
                cmpa    #$FF
                beq     aop_pick
                lbra    ao_have_sel     ; a file selected: open it
aop_pick        jsr     GotoFirstMenu
                leax    open_buf,pcr
                stx     <r5
                ldd     #15*256+$FF     ; every file ($FF), up to 15
                std     <r7
                ldd     #0              ; any class
                std     <r10
                lda     curDrive        ; where the deskTop is (the selector
                sta     ao_drv,pcr      ;   can go to other folders and
                jsr     GetCurDir       ;   drives: put back afterwards, as
                std     ao_dir,pcr      ;   the window still shows this one)
                leax    dlg_file_picker,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OPEN
                bne     aop_x
                leax    open_buf,pcr    ; the name picked
                leay    dt_name_buf,pcr
                ldb     #16
aop_c           lda     ,x+
                sta     ,y+
                decb
                bne     aop_c
                clr     ,y
                lbsr    ao_launch       ; (an application does not come back)
                lda     ao_drv,pcr
                cmpa    curDrive
                beq     aop_d
                lbsr    dt_setd
                jsr     OpenDisk
aop_d           ldd     ao_dir,pcr
                jmp     SetCurDir
aop_x           rts
                include "../fm/open.asm"
ao_drv          fcb     0
ao_dir          fdb     0
ao_n            fcb     0
open_bufs       zmb     4*17
ao_dd           fcb     0
open_cls        zmb     20
dlg_noopen      fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBTXTSTR,16,38
                fdb     s_noopen
                fcb     OK,16,70
                fcb     0
s_noopen        fcn     "is not a program or document."
                include "../fm/delete.asm"
                include "../fm/clip.asm"
dlg_file_picker fcb     DEF_DB_POS|1
                fcb     DBGETFILES,4,4
                fcb     OPEN,17,8
                fcb     CANCEL,17,40
                fcb     0
dlg_throw       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,22
                fdb     dt_throw_msg
                fcb     DBTXTSTR,16,36
                fdb     s_undone
                fcb     YES,4,52
                fcb     NO,16,52
                fcb     0
dlg_noapp       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_noapp1
                fcb     DBTXTSTR,16,38
                fdb     s_noapp2
                fcb     OK,10,54
                fcb     0

dlg_nosel       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,28
                fdb     s_nosel
                fcb     OK,10,50
                fcb     0

s_throw_pre     fcn     'Throw away "'
s_undone        fcn     "This can't be undone."
s_noapp1        fcn     "Application not found"
s_noapp2        fcn     "for this document."
s_nosel         fcn     "Please select a file first."

open_buf        zmb     18
nm_buf          equ     open_buf        ; (2026-12-29: never both at once)
dt_throw_msg    equ     dt_msg          ; (as nm_buf; 40)

; Typing handler. The Phase 1 console is gone, so nothing is echoed to the
; screen; k_lastkey ($6A) is what simboot reports as "last key", and the
; automated tests read it from RAM, not from the display.
; keys: CLEAR+letter (the key's code + $80, from the Kernal) runs that
; menu item, from dt_keys
app_key         lda     keyData
                sta     <k_lastkey
                bpl     ak_plain
                cmpa    #$80+KEY_UP     ; CLEAR+UP: the disk's top (Apple
                lbeq    act_froot       ;   II GEOS's open-apple + up)
                leax    dt_keys,pcr
ak_lp           ldb     ,x
                beq     ak_x
                cmpb    keyData
                beq     ak_go
                leax    3,x
                bra     ak_lp
ak_go           ldd     1,x             ; an offset in this module
                lbsr    dt_abs
                tfr     d,x
                jmp     ,x
ak_x            rts

; ak_mv (2026-12-19): B = the step (1, -1, 4, -4): the selection that far
; through the window's files (nothing selected: the first in view); the
; view scrolls a row at a time to keep it in sight; past either end: no move
ak_mv           pshs    b               ; 1,s the step (after the push below)
                lda     dt_cur_page,pcr ; the first row shown * 4
                lsla
                lsla
                ldb     dt_selected,pcr
                cmpb    #$FF
                bne     akm_1
                clr     ,s              ; (none: the first in view)
                clrb
akm_1           pshs    b
                adda    ,s              ; A = the selected file's number
                sta     ,s
                ldb     1,s
                sex                     ; D = the step
                addb    ,s
                adca    #0              ; D = the file to go to
                bne     akm_x           ; (before the first, or past 255)
                cmpb    dt_vn,pcr
                bhs     akm_x           ; (past the last)
                stb     ,s              ; ,s the file
                tfr     b,a
                lsra
                lsra                    ; A = its row
                pshs    a
                suba    dt_cur_page,pcr
                puls    a
                blo     akm_s           ; above the view: that row first
                suba    dt_cur_page,pcr
                cmpa    #1
                bls     akm_in          ; in the view (two rows)
                adda    dt_cur_page,pcr
                deca                    ; below it: that row last
akm_s           sta     dt_cur_page,pcr
                lbsr    dt_page_redraw
akm_in          lda     dt_cur_page,pcr
                lsla
                lsla
                nega
                adda    ,s              ; A = the slot
                leas    2,s
                lbra    dt_clk_new
akm_x           leas    2,s
                rts

; Apple II GEOS's deskTop keys (2026-11-01): A-D a drive, 1-9 that page,
; UP (nothing selected) the folder above; (2026-12-19) the arrows move the
; selection and ENTER opens it (they turned the pages before)
ak_plain        cmpa    #KEY_CLEAR      ; (2026-12-30) CLEAR with no window, so no
                bne     ak_p0           ;   menus of one (the Kernal would have
                tst     barRows         ;   taken it): the start menu
                lbne    dbk_men
ak_p0           cmpa    #KEY_STOP       ; BREAK: what was cut is not
                lbeq    act_uncut
                cmpa    #KEY_F2         ; F2 (CLEAR+2): rename; DELETE
                lbeq    act_rename
                cmpa    #KEY_DELETE     ;   (SHIFT+left): delete
                lbeq    act_delete
                cmpa    #'a
                blo     ak_p1
                cmpa    #'d
                bhi     ak_p1
                suba    #'a
                cmpa    dt_ndrives,pcr
                lbhs    ak_x
                tfr     a,b
                lbsr    dt_dhid
                lbcs    ak_x
                tfr     b,a
                lbra    dt_select_drive
ak_p1           tst     dt_win_open,pcr
                bne     ak_w
                cmpa    #CR             ; (2026-12-19) no window: ENTER
                lbeq    act_dopen       ;   opens the selected disk
                rts
ak_w
                cmpa    #CR             ; (2026-12-19) ENTER opens what is
                lbeq    act_open        ;   selected, as in Windows and KDE
                ldb     #1              ; the arrows move the selection
                cmpa    #KEY_RIGHT      ;   (a page scrolls with it)
                lbeq    ak_mv
                ldb     #-1
                cmpa    #KEY_LEFT
                lbeq    ak_mv
                ldb     #4
                cmpa    #KEY_DOWN
                lbeq    ak_mv
                cmpa    #KEY_UP
                bne     ak_p2
                ldb     #-4
                lda     dt_selected,pcr ; nothing selected: UP is the
                cmpa    #$FF            ;   folder above, as before
                lbeq    dt_up_folder
                lbra    ak_mv
ak_p2           cmpa    #'1
                blo     ak_r
                cmpa    #'9
                bhi     ak_r
                suba    #'1             ; (0.551: page n = row 2n-2)
                lsla
                lbra    anp_go
ak_r            rts
