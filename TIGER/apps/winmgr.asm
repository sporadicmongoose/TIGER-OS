; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; winmgr.asm - TIGER's Window Manager (2026-12-29): include/winlib.inc.
; Called through IOCall (80-95; tkIx = the call's number / 3). It stays in the
; pool while the program runs: the windows are in it, and appMain,
; otherPressVec and keyVector (if the program has none) point into it, the
; program's own routines called after.
;
; What is seen of a window is a list of boxes: its outside less those in front
; of it. Nothing is kept of what is covered: the part is drawn again, the
; frame here, the inside by the program (WE_DRAW), piece by piece, each with
; its clip box. Drawing waits for the main loop (wm_update).
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "draw.inc"
                include "displib.inc"
                include "winlib.inc"
                include "taskbar.inc"

MAXW            equ     8
MAXR            equ     12              ; pieces
TOPROW          equ     13              ; the menu bar's rows above the windows
TITLE           equ     12              ; a title's rows, its lines with it
DBLTICKS        equ     30

; a box: four signed words, screen dots, the last ones in it
R_L             equ     0
R_T             equ     2
R_R             equ     4
R_B             equ     6
R_SIZE          equ     8

; a window
W_STATE         equ     0               ; $80 in use, WSS_MIN, WSS_MAX
W_FLAGS         equ     1
W_IN            equ     2               ; (8) the inside
W_OLD           equ     10              ; (8) before it was maximized
W_DIRTY         equ     18              ; (8) what is out of date, on the screen
W_DFLAG         equ     26
W_HND           equ     27
W_EVENT         equ     28              ; (2)
W_USER          equ     30              ; (2)
W_MENU          equ     32              ; (2) as the program has it (an offset)
W_MASK          equ     34              ; (2)
W_TITLE         equ     36              ; (17)
W_MINW          equ     53              ; (2) sized with the pointer: not smaller
W_MINH          equ     55
W_OWNER         equ     56              ; the window it belongs to
W_MAXW          equ     57              ; (2) nor larger: 0 as the screen has it
W_MAXH          equ     59
W_LEN           equ     60
GRIP            equ     8               ; the corner to size it by: dots each way
MINW            equ     48              ; never smaller than this
MINH            equ     12
E_L             equ     1               ; sizing: which edges move
E_R             equ     2
E_B             equ     8

; after the module: its memory
V_WIN           equ     0
V_REG           equ     V_WIN+MAXW*W_LEN
V_DATA          equ     V_REG+MAXR*R_SIZE

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     wm_exports      ; (the "entry": the export table)
                fdb     V_DATA
mod_name        fcs     "Window Manager"
wm_exports      fdb     wm_main

; A and X are the call's answer; the others as the caller left them
wm_main         pshs    d,x,y,u
                ldb     tkIx
                cmpb    #WM_N
                bhs     wmm_no
                pshs    b
                aslb
                leau    <wm_tab,pcr
                ldd     b,u
                leau    d,u
                ldd     1,s
                jsr     ,u
                puls    b
                bcs     wmm_e
                cmpb    #WM_BEGIN/3
                bne     wmm_1
                stx     2,s
wmm_1           cmpb    #WM_OPEN/3
                beq     wmm_a
                cmpb    #WM_NEXT/3
                beq     wmm_a
                cmpb    #WM_AREA/3
                bne     wmm_x
wmm_a           sta     ,s
wmm_x           puls    d,x,y,u
                andcc   #$FE
                rts
wmm_no          ldx     #NOT_AVAILABLE
wmm_e           stx     2,s
                puls    d,x,y,u
                orcc    #1
                rts

wm_tab          fdb     w_open-wm_tab,w_close-wm_tab,w_dirty-wm_tab
                fdb     w_begin-wm_tab,w_end-wm_tab,w_get-wm_tab
                fdb     w_set-wm_tab,w_next-wm_tab,w_area-wm_tab
                fdb     w_none-wm_tab,w_metrics-wm_tab ; (w_none: WM_POPUP)
                fdb     w_full-wm_tab
WM_N            equ     (*-wm_tab)/2

w_none          ldx     #NOT_AVAILABLE
                orcc    #1
w_end_x         rts
; the program may have drawn over the grip
w_end           lda     wb_h,pcr
                beq     we_x
                clr     wb_h,pcr
                lbsr    w_find
                bcs     we_x
                lbsr    w_vis
                bcs     we_x
                lbsr    w_grip
we_x            andcc   #$FE
                rts

;----------------------------------------------------------------------
; boxes
;----------------------------------------------------------------------
; X = a box, U = another: X's cut to U's. Carry set: nothing left. X, Y, U kept
r_cut           ldd     R_L,u
                cmpd    R_L,x
                ble     rc_1
                std     R_L,x
rc_1            ldd     R_T,u
                cmpd    R_T,x
                ble     rc_2
                std     R_T,x
rc_2            ldd     R_R,u
                cmpd    R_R,x
                bge     rc_3
                std     R_R,x
rc_3            ldd     R_B,u
                cmpd    R_B,x
                bge     rc_4
                std     R_B,x
rc_4            ldd     R_L,x
                cmpd    R_R,x
                bgt     rc_n
                ldd     R_T,x
                cmpd    R_B,x
                bgt     rc_n
                andcc   #$FE
                rts
rc_n            orcc    #1
                rts
wm_area         zmb     R_SIZE
wm_d            zmb     R_SIZE
; X = a box, U = another: do they meet? Carry set: no. Registers kept but D
r_meet          pshs    x,u
                leau    rs_t,pcr
                bsr     r_cpx
                ldu     2,s
                bsr     r_cut
                puls    x,u,pc
; r_copy, and X = the copy
r_cpx           bsr     r_copy
                tfr     u,x
                rts
; X = a box: its left, upper, right and lower edge moved by the four signed
; bytes that follow the call. X, Y, U kept
r_edge          pshs    x,u
                ldu     4,s
red_1           ldb     ,u+
                sex
                addd    ,x
                std     ,x++
                tfr     x,d
                subd    ,s
                cmpb    #R_SIZE
                bne     red_1
                stu     4,s
                puls    x,u,pc
; X = a box -> X = bx_w, the same with width and height; B = 1. Y, U kept
r_bx            pshs    u
                leau    bx_w,pcr
                bsr     r_cpx
                ldd     BX_W,x
                subd    BX_X,x
                addd    #1
                std     BX_W,x
                ldd     BX_H,x
                subd    BX_Y,x
                addd    #1
                std     BX_H,x
                ldb     #1
                puls    u,pc
; Y = a window: X = wm_d, what the screen has of its inside. Carry set: nothing
w_vis           leax    W_IN,y
                leau    <wm_d,pcr
                bsr     r_cpx
; X = a box: cut to the room for windows
r_cuta          leau    <wm_area,pcr
                lbra    r_cut
; 8 bytes from X to U. X and U kept
r_copy          pshs    x,u
                ldb     #4
rcp_1           pshs    b
                ldd     ,x++
                std     ,u++
                puls    b
                decb
                bne     rcp_1
                puls    x,u,pc
; U = what is out of date, a box and its flag (W_DIRTY, W_DFLAG): X's box too
r_add           lda     R_SIZE,u
                bne     rj_0
                inc     R_SIZE,u
                bra     r_copy
rj_0            exg     x,u
; the box X grown to hold U's
r_join          ldd     R_L,u
                cmpd    R_L,x
                bge     rj_1
                std     R_L,x
rj_1            ldd     R_T,u
                cmpd    R_T,x
                bge     rj_2
                std     R_T,x
rj_2            ldd     R_R,u
                cmpd    R_R,x
                ble     rj_3
                std     R_R,x
rj_3            ldd     R_B,u
                cmpd    R_B,x
                ble     rj_4
                std     R_B,x
rj_4            rts

; (variables lie beside the code that uses them most: shorter addresses)
rs_i            fcb     0
rg_n            fcb     0
rg_over         fcb     0
rs_r            zmb     R_SIZE
rs_t            zmb     R_SIZE

; the pieces: U = a box taken away from all of them (U kept)
rg_sub          ldb     <rg_n,pcr
rs_l            decb
                lbmi    rs_x
                stb     <rs_i,pcr
                bsr     rg_at           ; X = piece B
                lbsr    r_meet
                bcs     rs_n
                lda     <rg_n,pcr        ; four more at most: is there room?
                cmpa    #MAXR-3
                bls     rs_1
                inc     <rg_over,pcr     ; (no: it stays whole)
                bra     rs_n
rs_1            pshs    u
                leau    <rs_r,pcr        ; the piece, out of the list: the last
                bsr     r_copy          ;   one takes its place
                pshs    x
                dec     <rg_n,pcr
                ldb     <rg_n,pcr
                bsr     rg_at
                ldu     ,s
                lbsr    r_copy
                puls    x
                puls    u
                leax    <rs_r,pcr
                ldd     R_T,x           ; what is above U,
                cmpd    R_T,u
                bge     rs_2
                bsr     rg_new
                ldd     R_T,u
                subd    #1
                std     R_B,y
                ldd     R_T,u
                std     R_T,x
rs_2            ldd     R_B,x           ;   below it,
                cmpd    R_B,u
                ble     rs_3
                bsr     rg_new
                ldd     R_B,u
                addd    #1
                std     R_T,y
                ldd     R_B,u
                std     R_B,x
rs_3            ldd     R_L,x           ;   and at its sides
                cmpd    R_L,u
                bge     rs_4
                bsr     rg_new
                ldd     R_L,u
                subd    #1
                std     R_R,y
rs_4            ldd     R_R,x
                cmpd    R_R,u
                ble     rs_n
                bsr     rg_new
                ldd     R_R,u
                addd    #1
                std     R_L,y
rs_n            ldb     rs_i,pcr
                lbra    rs_l
rs_x            rts
; X = piece B
rg_at           lda     #R_SIZE
                mul
                leax    mod_end+V_REG,pcr
                leax    d,x
                rts
; one more piece, as the box X: Y = it. X and U kept
rg_new          pshs    x,u
                ldb     rg_n,pcr
                inc     rg_n,pcr
                bsr     rg_at
                tfr     x,y
                tfr     x,u
                ldx     ,s
                lbsr    r_copy
                puls    x,u,pc

;----------------------------------------------------------------------
; windows
;----------------------------------------------------------------------
; A = a handle -> Y = the window. Carry set, X = WIN_BAD: there is none
w_find          pshs    a
                deca
                cmpa    #MAXW
                bhs     wf_n
                ldb     #W_LEN
                mul
                leay    mod_end+V_WIN,pcr
                leay    d,y
                tst     W_STATE,y
                bpl     wf_n
                puls    a
                andcc   #$FE
                rts
wf_n            puls    a
wf_b            ldx     #WIN_BAD
                orcc    #1
                rts
wm_n            fcb     0               ; how many, and their order from the front
wm_z            zmb     MAXW+2
wm_o            zmb     R_SIZE
wm_k            zmb     R_SIZE
wm_k2           zmb     R_SIZE
dk_dirty        zmb     R_SIZE          ; (the flag right after it)
dk_flag         fcb     0
; Y = a window: X = its outside (wm_o). Y, U kept
w_out           leax    <wm_o,pcr
w_outx          pshs    u
                tfr     x,u
                leax    W_IN,y
                lbsr    r_cpx
                puls    u
                lbsr    r_edge
                fcb     -1,-1,1,1
                lda     W_FLAGS,y
                bita    #WF_PANEL
                bne     wou_1
                ldd     R_T,x
                subd    #TITLE-1
                std     R_T,x
wou_1           rts
; Y = a window, X = a box on the screen: that part of it is out of date. The
; box is kept
w_mark          pshs    x,u
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     wk_x
                leau    <wm_k,pcr
                lbsr    r_copy
                leax    <wm_k2,pcr
                bsr     w_outx
                tfr     x,u
                leax    <wm_k,pcr
                lbsr    r_cut
                bcs     wk_x
                lbsr    r_cuta
                bcs     wk_x
                leau    W_DIRTY,y
                lbsr    r_add
wk_x            puls    x,u,pc
; Y = a window: all of it
w_mark_all      bsr     w_out
                bra     w_mark
; X = a box on the screen: everything there is out of date, the desk too
s_mark          pshs    x,y,u
                leau    <wm_k,pcr
                lbsr    r_cpx
                lbsr    r_cuta
                bcs     sm_x
                leau    <dk_dirty,pcr
                lbsr    r_add
sm_2            clrb                    ; the windows, by their order
sm_l            cmpb    wm_n,pcr
                bhs     sm_x
                pshs    b
                bsr     z_at
                bcs     sm_y            ; (one has just been taken out)
                ldx     1,s
                bsr     w_mark
                puls    b
                incb
                bra     sm_l
sm_y            puls    b
sm_x            puls    x,y,u,pc
; B = a place in the order (0 the front): A = the handle, Y = the window
z_at            leay    wm_z,pcr
                lda     b,y
                lbra    w_find

; the front window: Y. Carry set: there is none, or it is minimized
z_front         clrb
z_show          bsr     z_at            ; (the one at place B)
                bcs     zf_x
                lda     W_STATE,y
                bita    #WSS_MIN
                beq     zf_x
                orcc    #1
zf_x            rts

; the screen's part for windows
w_setarea       ldd     #TOPROW         ; (the left edge stays 0)
                std     wm_area+R_T,pcr
                ldd     scrWidth
                subd    #1
                std     wm_area+R_R,pcr
                ldb     scrHeight
                subb    barRows         ; (the task bar's)
                decb
                clra
                std     wm_area+R_B,pcr
                rts

;----------------------------------------------------------------------
; WM_OPEN
;----------------------------------------------------------------------
w_open          tst     wm_on,pcr
                lbne    wo_1
                pshs    x               ; all that draws is brought in now: no
                leau    dc_sys,pcr      ;   room is an error here, not windows
                DRAW    DR_INIT         ;   that can't be seen
                bcs     wo_nm
                clra
                ldb     #2
                ldx     #15
                DM      DM_COLOR
                bcc     wo_rm
wo_nm           leas    2,s
                orcc    #1
                rts
wo_rm           puls    x
                inc     wm_on,pcr
                leau    mod_end+V_WIN,pcr ; no windows: a module's own memory
                clrb                    ;   starts with whatever was there
wo_c            clr     ,u+             ; (512 bytes)
                clr     ,u+
                decb
                bne     wo_c
                pshs    x,y,u           ; (2026-12-30) the task bar, if it is
                lda     barStyle        ;   wanted and its far part is to be had
                beq     wo_b            ; (BS_MENU: no rows)
                ldd     #TB_PIECE*256+TF_HERE
                jsr     SysPiece
                lda     #ROWS
                bcc     wo_b
                clra
wo_b            sta     barRows
                puls    x,y,u
                bsr     w_setarea
                pshs    x               ; the desk: all of it, once, and the
                leax    wm_area,pcr     ;   menu bar's rows (dk_dirty, dk_flag)
                leau    dk_dirty,pcr
                lbsr    r_add
                clr     dk_dirty+R_T+1,pcr
                puls    x
                ldd     appMain         ; the vectors
                std     old_main,pcr
                ldd     otherPressVec
                std     old_press,pcr
                leau    v_main,pcr
                stu     appMain
                leau    v_press,pcr
                stu     otherPressVec
                ldd     keyVector
                bne     wo_1
                leau    v_key,pcr
                stu     keyVector
wo_1            leay    mod_end+V_WIN,pcr
                ldb     #1
wo_2            tst     W_STATE,y
                bpl     wo_3
                leay    W_LEN,y
                incb
                cmpb    #MAXW
                bls     wo_2
                ldx     #WIN_FULL
                orcc    #1
                rts
wo_3            pshs    y
                lda     #W_LEN
wo_4            clr     ,y+
                deca
                bne     wo_4
                puls    y
                stb     W_HND,y
                lda     WN_FLAGS,x
                sta     W_FLAGS,y
                ldd     WN_USER,x
                std     W_USER,y
                lda     WN_SIZE,x
                cmpa    #WN_LEN2
                blo     wo_m0
                ldd     WN_MAXW,x
                std     W_MAXW,y
                lda     WN_MAXH,x
                sta     W_MAXH,y
wo_m0           ldd     WN_MENU,x
                std     W_MENU,y
                ldd     WN_MINW,x
                cmpd    #MINW
                bge     wo_m1
                ldd     #MINW
wo_m1           pshs    d               ; (a range for a wider screen: here it ends
                ldd     scrWidth        ;   at this one's)
                subd    #2
                cmpd    ,s
                bge     wo_m3
                std     ,s
wo_m3           puls    d
                std     W_MINW,y
                lda     WN_MINH,x
                cmpa    #MINH
                bhs     wo_m2
                lda     #MINH
wo_m2           pshs    a
                ldd     wm_area+R_B,pcr
                subd    wm_area+R_T,pcr
                subb    #TITLE          ; (less than 256 rows)
                cmpb    ,s
                bhs     wo_m4
                stb     ,s
wo_m4           puls    a
                sta     W_MINH,y
                lda     WN_OWNER,x
                sta     W_OWNER,y
                ldd     WN_EVENT,x
                addd    appBase
                std     W_EVENT,y
                lda     WN_SIZE,x
                cmpa    #WN_LEN         ; (WN_EVENTS is there)
                ldd     #$FFFF-WEM_MOVE-WEM_FULL ; (the carry stays)
                blo     wo_5
                ldd     WN_EVENTS,x
wo_5            std     W_MASK,y
                ldd     WN_TITLE,x      ; its title, 16 letters at most
                beq     wo_7
                addd    appBase
                pshs    x
                tfr     d,x
                bsr     w_title
                puls    x
wo_7            ldd     WN_X,x          ; the place
                cmpd    #WN_AUTO
                bne     wo_8
                lda     W_HND,y         ; anywhere: each a step further
                ldb     #14
                mul
                addd    #2
                std     W_IN+R_L,y
                addd    #TOPROW+TITLE-11
                bra     wo_y
wo_8            std     W_IN+R_L,y
                clra
                ldb     WN_Y,x
wo_y            std     W_IN+R_T,y
wo_9            ldd     WN_W,x
                addd    W_IN+R_L,y
                subd    #1
                std     W_IN+R_R,y
                clra
                ldb     WN_H,x
                addd    W_IN+R_T,y
                subd    #1
                std     W_IN+R_B,y
                lda     #$80
                sta     W_STATE,y
                ldb     W_FLAGS,y
                bitb    #WF_MAX
                beq     wo_a
                pshs    x
                lbsr    w_big
                leau    W_IN,y
                lbsr    r_copy
                puls    x
wo_a            leax    wm_z,pcr        ; at the end of the order, then in front
                ldb     wm_n,pcr
                lda     W_HND,y
                sta     b,x
                inc     wm_n,pcr
                pshs    a
                bsr     w_front
                puls    a
                andcc   #$FE
                rts
; X = a text: Y's title
w_title         leau    W_TITLE,y
                ldb     #16
wt_1            lda     ,x+
                sta     ,u+
                beq     wt_2
                decb
                bne     wt_1
                clr     ,u
wt_2            rts

;----------------------------------------------------------------------
; Y = a window: to the front, if it isn't there
;----------------------------------------------------------------------
w_front         lda     W_STATE,y
                bita    #WSS_MIN
                beq     wfr_a
                anda    #~(WSS_MIN|1)&$FF ; (all of it out of date, below)
                sta     W_STATE,y
                bsr     wfr_a
                lda     #WE_SHOWN
                lbra    w_ev
wfr_a           lda     W_HND,y
                leax    wm_z,pcr
                ldb     wm_n,pcr
                cmpa    ,x
                bne     wfr_0
                lda     W_STATE,y       ; there already: is it shown?
                bita    #1
                bne     wfr_x
                bra     wfr_new
wfr_0
                pshs    y               ; the one that was in front
                lda     ,x
                lbsr    w_find
                lda     W_STATE,y       ; (all were minimized: none was)
                bita    #WSS_MIN
                bne     wfr_b
                bsr     t_mark
                lda     #WE_BACK
                lbsr    w_ev
wfr_b           puls    y
                clrb                    ; its place in the order
wfr_1           leax    wm_z,pcr
                lda     b,x
                cmpa    W_HND,y
                beq     wfr_2
                incb
                bra     wfr_1
wfr_2           tstb
                beq     wfr_new
                decb
                pshs    a,b,y           ; each one before it a place back, and
                leax    wm_z,pcr        ;   what it covered is out of date
                lda     b,x
                incb
                sta     b,x
                lbsr    w_find
                lbsr    w_out
                ldy     2,s
                lbsr    w_mark
                puls    a,b,y
                bra     wfr_2
wfr_new         lda     W_HND,y
                sta     wm_z,pcr
                lda     W_STATE,y
                bita    #1
                bne     w_new1
                ora     #1              ; (bit 0: it has been shown)
                sta     W_STATE,y
                lbsr    w_mark_all
w_new1          bsr     t_mark
                ldd     W_MENU,y        ; its menu
                beq     wfr_5
                addd    appBase
                pshs    y
                std     <r0
                clra
                jsr     DoMenu
                puls    y
wfr_5           lda     #WE_FRONT
                lbra    w_ev
wfr_x           rts
; Y = a window: its title is out of date
t_mark          bsr     t_box
                lbra    w_mark
; Y = a window: X = wm_o, its title with the lines round it
t_box           lbsr    w_out
                ldd     W_IN+R_T,y
                subd    #1
                std     R_B,x
                rts

;----------------------------------------------------------------------
; WM_CLOSE
;----------------------------------------------------------------------
w_close         lbsr    w_find
                bcs     wc_x
                cmpa    f_h,pcr         ; it has the whole screen: the GUI first
                bne     wc_f
                pshs    a
                lbsr    f_back
                puls    a
wc_f
                clrb                    ; those that belong to it first
wc_o            incb
                cmpb    #MAXW
                bhi     wc_o2
                pshs    a,b
                tfr     b,a
                lbsr    w_find
                puls    a,b
                bcs     wc_o
                cmpa    W_OWNER,y
                bne     wc_o
                pshs    a,b
                tfr     b,a
                bsr     w_close
                puls    a,b
                bra     wc_o
wc_o2           lbsr    w_find
                clra
                bsr     w_gone
                dec     wm_n,pcr
                bne     wc_3
                inc     wm_quit,pcr     ; the last one: the program ends
                bra     wc_ok
wc_3            tst     was_f,pcr       ; it wasn't in front: the front stays
                beq     wc_ok
                bsr     w_new
wc_ok           andcc   #$FE
wc_x            rts

; Y = a window: out of the order (it leaves the last place free). B = 1: it was
; in front
z_out           lda     W_HND,y
                leau    wm_z,pcr
                clrb
                cmpa    ,u
                bne     zo_0
                incb
zo_0            cmpa    ,u+
                bne     zo_0
zo_1            lda     ,u+             ; (the order ends with a 0)
                sta     -2,u
                bne     zo_1
                rts
; Y = a window: if it is being dragged, that ends
dr_stop         lda     W_HND,y
                cmpa    dr_h,pcr
                bne     ds_x
                pshs    y
                lbsr    dr_line
                puls    y
                clr     dr_h,pcr
ds_x            rts

;----------------------------------------------------------------------
; Y = a window: minimized. It goes to the end of the order
;----------------------------------------------------------------------
w_min           lda     W_STATE,y
                bita    #WSS_MIN
                bne     ds_x
                ora     #WSS_MIN
                bsr     w_gone
                clr     W_DFLAG,y
                ldb     wm_n,pcr
                decb
                leau    wm_z,pcr
                lda     W_HND,y
                sta     b,u
                tst     was_f,pcr
                beq     wmi_1
                pshs    y
                lda     #WE_BACK
                lbsr    w_ev
                bsr     w_new
                puls    y
wmi_1           lda     #WE_HIDDEN
                lbra    w_ev
; Y = a window that goes away, A = its state from now on: out of the order,
; what was under it is out of date
w_gone          pshs    a
                bsr     dr_stop
                lbsr    w_out
                puls    a
                sta     W_STATE,y
                bsr     z_out
                stb     was_f,pcr
                lbra    s_mark

; the first in the order is the front window now, if it isn't minimized
w_new           lbsr    z_front
                bcs     ds_x
                lbra    w_new1

;----------------------------------------------------------------------
; WM_DIRTY, WM_BEGIN
;----------------------------------------------------------------------
w_dirty         pshs    b
                lbsr    w_find
                puls    b
                bcs     wd_x
                pshs    b
                leax    W_IN,y
                leau    wm_d,pcr
                lbsr    r_cpx
                puls    b
                tstb
                beq     wd_1
                ldd     <r3
                addd    W_IN+R_L,y
                std     R_L,x
                ldd     <r4
                addd    W_IN+R_L,y
                std     R_R,x
                clra
                ldb     <r2L
                addd    W_IN+R_T,y
                std     R_T,x
                clra
                ldb     <r2H
                addd    W_IN+R_T,y
                std     R_B,x
                leau    W_IN,y
                lbsr    r_cut
                bcs     wd_ok
wd_1            lbsr    w_mark
wd_ok           andcc   #$FE
wd_x            rts

w_begin         lbsr    w_find
                bcs     wb_x
                tst     f_h,pcr         ; (a program has the whole screen)
                bne     wb_c
                bsr     w_covered
                bcs     wb_c
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     wb_c
                lbsr    w_vis
                bcs     wb_c
                lda     W_HND,y
                sta     wb_h,pcr
                lbsr    dc_lend
                leax    dc_in,pcr
                andcc   #$FE
wb_x            rts
wb_c            ldx     #WIN_COVERED
                orcc    #1
                rts
; Y = a window: carry set, a window in front covers a part of its inside
w_covered       pshs    y
                clrb
wcv_1           pshs    b
                lbsr    z_at
                puls    b
                cmpy    ,s
                beq     wcv_n
                pshs    b
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     wcv_2
                lbsr    w_out
                ldu     1,s
                leau    W_IN,u
                lbsr    r_meet
                bcc     wcv_y
wcv_2           puls    b
                incb
                bra     wcv_1
wcv_y           puls    b
                puls    y
                orcc    #1
                rts
wcv_n           puls    y
                andcc   #$FE
                rts

;----------------------------------------------------------------------
; WM_GET, WM_SET, WM_NEXT, WM_AREA, WM_METRICS
;----------------------------------------------------------------------
w_get           pshs    x
                lbsr    w_find
                puls    u
                bcs     wg_x
                lda     W_FLAGS,y
                sta     WS_FLAGS,u
                lda     W_STATE,y
                anda    #WSS_MIN|WSS_MAX
                ldb     wm_z,pcr
                cmpb    W_HND,y
                bne     wg_1
                bita    #WSS_MIN
                bne     wg_1
                ora     #WSS_FRONT
wg_1            sta     WS_STATE,u
                pshs    u
                bsr     w_covered
                puls    u
                bcc     wg_2
                lda     WS_STATE,u
                ora     #WSS_COVERED
                sta     WS_STATE,u
wg_2            lda     W_IN+R_T+1,y
                sta     WS_Y,u
                ldd     W_IN+R_L,y
                std     WS_X,u
                ldd     W_IN+R_R,y
                subd    W_IN+R_L,y
                addd    #1
                std     WS_W,u
                ldd     W_IN+R_B,y
                subd    W_IN+R_T,y
                incb
                stb     WS_H,u
                clr     WS_TASK,u
                leax    W_TITLE,y
                leau    WS_TITLE,u
                ldb     #17
wg_3            lda     ,x+
                sta     ,u+
                decb
                bne     wg_3
                andcc   #$FE
wg_x            rts

ws_v            fdb     0
ws_f            fcb     0
w_set           stx     <ws_v,pcr
                stb     <ws_f,pcr
                lbsr    w_find
                bcs     wg_x
                ldx     <ws_v,pcr
                ldb     <ws_f,pcr
                cmpb    #WSET_TITLE
                bne     wst_1
                lbsr    w_title
                lbsr    t_mark
                bra     wst_ok
wst_1           cmpb    #WSET_MENU
                bne     wst_2
                stx     W_MENU,y
                bra     wst_ok
wst_2           cmpb    #WSET_USER
                bne     wst_3
                stx     W_USER,y
                bra     wst_ok
wst_3           cmpb    #WSET_EVENTS
                bne     wst_4
                stx     W_MASK,y
                bra     wst_ok
wst_4           cmpb    #WSET_STATE
                beq     wst_s
                cmpb    #WSET_W
                blo     wst_no
                cmpb    #WSET_Y
                bhi     wst_no
                leax    W_IN,y          ; a new place or size
                leau    wm_n8,pcr
                lbsr    r_cpx
                ldb     <ws_f,pcr        ; U = the left or upper edge, the other
                bitb    #1              ;   one 4 bytes on (WSET_W, WSET_X: odd)
                bne     wst_5
                leau    2,u
wst_5           cmpb    #WSET_X
                bhs     wst_6
                ldd     <ws_v,pcr
                addd    ,u
                subd    #1
                bra     wst_7
wst_6           ldd     <ws_v,pcr        ; (a move: both edges)
                subd    ,u
                addd    4,u
                pshs    d
                ldd     <ws_v,pcr
                std     ,u
                puls    d
wst_7           std     4,u
wst_g           lbsr    w_place
wst_ok          andcc   #$FE
                rts
wst_no          lbra    w_none
wst_s           ldd     ws_v,pcr
                cmpb    #WSV_FRONT
                bne     wst_8
                lbsr    w_front
                bra     wst_ok
wst_8           cmpb    #WSV_MAX
                bne     wst_9
                bsr     wst_v
                lbsr    w_tomax
                bra     wst_ok
wst_9           cmpb    #WSV_NORMAL
                bne     wst_a
                lda     W_STATE,y       ; minimized: as it was, maximized or not
                bita    #WSS_MIN
                bne     wst_b
                lbsr    w_tonorm
                bra     wst_ok
wst_b           bsr     wst_v
                bra     wst_ok
wst_a           cmpb    #WSV_MIN
                bne     wst_no
                lbsr    w_min
                bra     wst_ok
; Y = a window: shown again, if it is minimized
wst_v           lda     W_STATE,y
                bita    #WSS_MIN
                beq     wst_x
                pshs    y
                lbsr    w_front
                puls    y
wst_x           rts

w_next          leax    wm_z,pcr        ; (it ends with a 0)
                tsta
                beq     wx_2
wx_1            tst     ,x
                lbeq    wf_b
                cmpa    ,x+
                bne     wx_1
wx_2            lda     ,x
                andcc   #$FE
                rts

w_area          lbsr    w_setarea
                ldd     wm_area+R_L,pcr
                std     <r3
                ldd     wm_area+R_R,pcr
                std     <r4
                lda     wm_area+R_T+1,pcr
                sta     <r2L
                lda     wm_area+R_B+1,pcr
                sta     <r2H
                lda     #WC_MOVE        ; (the carry is clear: w_setarea)
                rts

w_metrics       ldd     #TITLE*256      ; (WT_TITLE, WT_MENU)
                std     WT_TITLE,x
                ldd     #14*256+8       ; (WT_ITEM, WT_SCROLL)
                std     WT_ITEM,x
                andcc   #$FE
                rts

;----------------------------------------------------------------------
; Y = a window, X = its new inside: put there, what it leaves drawn again
;----------------------------------------------------------------------
w_place         pshs    x
                lbsr    w_out
                lbsr    s_mark          ; where it was
                puls    x
                ldd     R_R,x           ; another size?
                subd    R_L,x
                addd    W_IN+R_L,y
                subd    W_IN+R_R,y
                pshs    d
                ldd     R_B,x
                subd    R_T,x
                addd    W_IN+R_T,y
                subd    W_IN+R_B,y
                ora     ,s+
                orb     ,s+
                pshs    d
                leau    W_IN,y
                lbsr    r_copy
                ldd     ,s++
                beq     wpl_1
                ldd     W_IN+R_R,y
                subd    W_IN+R_L,y
                std     we_rec+WE_R,pcr
                ldd     W_IN+R_B,y
                subd    W_IN+R_T,y
                stb     we_rec+WE_BOT,pcr
                lda     #WE_RESIZE
                lbsr    w_ev
wpl_1           lbra    w_mark_all

w_tomax         lda     W_STATE,y
                bita    #WSS_MAX
                bne     wtm_x
                bsr     w_big
                bra     w_place
wtm_x           rts
w_tonorm        lda     W_STATE,y
                bita    #WSS_MAX
                beq     wtm_x
                anda    #~WSS_MAX&$FF
                sta     W_STATE,y
                leax    W_OLD,y
                leau    wm_n8,pcr
                lbsr    r_cpx
                bra     w_place
; Y = a window: marked as maximized, its place kept; X = its inside then
w_big           leax    W_IN,y
                leau    W_OLD,y
                lbsr    r_copy
                lda     W_STATE,y
                ora     #WSS_MAX
                sta     W_STATE,y
                leax    wm_area,pcr
                leau    wm_n8,pcr
                lbsr    r_cpx
                lbsr    r_edge
                fcb     1,TITLE,-1,-1
                ldd     W_MAXW,y        ; not larger than its largest: then where
                bsr     wbg_1           ;   it was, or as far as it fits
                leax    2,x
                clra
                ldb     W_MAXH,y
                bsr     wbg_1
                leax    -2,x
                rts
; X = a pair of edges (0 and 4) of all the room, D = the most between them, 0
; any; the old ones are W_OLD's. X, Y kept
wbg_1           std     sz_m,pcr
                beq     wbg_x
                ldd     4,x             ; the furthest left (or up) it can be
                subd    sz_m,pcr
                addd    #1
                cmpd    ,x
                ble     wbg_x           ; (all the room is no more than that)
                pshs    d,x
                leau    wm_n8,pcr       ; its old edge
                tfr     x,d
                pshs    u
                subd    ,s++
                leau    W_OLD,y
                ldd     d,u
                puls    u               ; (the furthest)
                pshs    u
                cmpd    ,s++
                ble     wbg_2
                tfr     u,d
wbg_2           puls    x
                cmpd    ,x
                blt     wbg_3
                std     ,x
wbg_3           ldd     ,x
                addd    sz_m,pcr
                subd    #1
                std     4,x
wbg_x           rts

;----------------------------------------------------------------------
we_rec          zmb     WE_LEN
; events. Y = a window, A = the kind: sent if it is wanted. Carry: the
; routine's (clear if it wasn't sent). Y kept
;----------------------------------------------------------------------
w_ev            pshs    a,y
                cmpa    #WE_MOVE
                bhi     ev_go
                leax    ev_bits,pcr
                asla
                leax    a,x
                ldd     ,x
                beq     ev_go           ; (always)
                anda    W_MASK,y
                andb    W_MASK+1,y
                pshs    b
                ora     ,s+
                beq     ev_no
ev_go           lda     ,s
                leax    we_rec,pcr
                sta     WE_KIND,x
                ldb     W_HND,y
                stb     WE_WIN,x
                ldu     W_EVENT,y
                ldy     W_USER,y
                jsr     ,u
                puls    a,y,pc
ev_no           andcc   #$FE
                puls    a,y,pc
; (the kinds after WE_MOVE: always)
ev_bits         fdb     0,0,0,WEM_PRESS,WEM_PRESS,WEM_MENU,WEM_KEY,0
                fdb     WEM_FRONT,WEM_FRONT,WEM_SHOWN,WEM_SHOWN,WEM_MOVE
; Y = a window: the pointer in its dots, into the record
ev_mouse        ldd     mouseXPos
                subd    W_IN+R_L,y
                std     <we_rec+WE_X,pcr
                ldb     mouseYPos
                clra
                subd    W_IN+R_T,y
                std     <we_rec+WE_Y,pcr
                rts

;----------------------------------------------------------------------
; the main loop: what is out of date is drawn, then the program's appMain
;----------------------------------------------------------------------
v_main          tst     f_h,pcr         ; a program has the whole screen: only it
                bne     vm_1
                lda     dr_h,pcr        ; while a window is dragged: only that
                beq     vm_n
                tst     mouseData       ; (let go, and nobody said so: the
                bmi     vm_d            ;   release was lost)
                lbsr    v_drag
                bra     vm_1
vm_d            lbsr    dr_drop
vm_n            lbsr    v_move
                lbsr    wm_update
                clra                    ; the task bar
                lbsr    tb_bar
                tst     wm_quit,pcr
                beq     vm_1
                tst     wm_n,pcr
                bne     vm_0            ; (another one was opened meanwhile)
                jmp     EnterDeskTop
vm_0            clr     wm_quit,pcr
vm_1            ldx     old_main,pcr
                beq     vm_x
                jmp     ,x
vm_x            rts

; a key: to the front window
v_key           lbsr    z_front
                bcs     vm_x
                lda     keyData
                cmpa    #KEY_FULL       ; its window or the whole screen: only
                bne     vk_1            ;   if the program says that it can
                ldb     W_MASK,y
                bitb    #WEM_FULL/256
                bne     vk_f
vk_1            sta     we_rec+WE_B,pcr
                lda     #WE_KEY
                lbra    w_ev
vk_f            lda     W_HND,y
                ldb     #2              ; (and on into w_full: no answer here)

;----------------------------------------------------------------------
; WM_FULL (2026-12-30): A = a window, B = 1 the whole screen, 0 its window, 2
; the other one. The program does DM_FULL itself, in WE_FULL; the way back
; is done here, so that it is the same however it came about
;----------------------------------------------------------------------
w_full          pshs    b
                lbsr    w_find
                puls    b
                bcs     fu_x
                cmpb    #2
                blo     fu_1
                ldb     #1
                cmpa    f_h,pcr
                bne     fu_1
                clrb
fu_1            tstb
                beq     fu_0
                cmpa    f_h,pcr         ; (it has it)
                beq     fu_ok
                ldb     f_h,pcr         ; one at a time, not in the middle of a
                orb     dr_h,pcr        ;   drag, and only who can
                bne     fu_no
                ldb     W_MASK,y
                bitb    #WEM_FULL/256
                beq     fu_no
                pshs    a,y
                lbsr    w_front
                puls    a,y
                ldx     #dw_desc
                bsr     f_away
                ldb     #1
                bsr     f_ev
                bcs     fu_r
                lda     W_HND,y
                sta     f_h,pcr
                lda     <mouseOn        ; the menus and icons aren't there
                sta     f_mo,pcr
                anda    #~(SET_MENUON|SET_ICONSON)&$FF
                sta     <mouseOn
fu_ok           andcc   #$FE
fu_x            rts
fu_r            pshs    x               ; no such mode, no room: X is its error
                ldx     #vid_desc
                bsr     f_away
                orcc    #1
                puls    x,pc
fu_no           lbra    w_none
fu_0            cmpa    f_h,pcr         ; (it is a window)
                bne     fu_ok
; the GUI is back, Y = the window that had the screen. Y kept
f_back          clr     f_h,pcr
                pshs    y
                DM      DM_GUI
                ldx     #vid_desc
                bsr     f_away
                puls    y
                lda     f_mo,pcr
                anda    #SET_MENUON|SET_ICONSON
                ora     <mouseOn
                sta     <mouseOn
                leax    wm_area,pcr     ; all is drawn again: there may have been no
                lbsr    s_mark          ;   room to keep the screen
                clr     dk_dirty+R_T+1,pcr ; (the menu bar's rows with it)
                clr     b_vars+V_DRAWN,pcr
                clrb
                bsr     f_ev
                bra     fu_ok
; without an MMU there isn't room for both: X = the Draw Library goes while the
; video driver is wanted, and the other way round. Each comes by itself
f_away          tst     mmuKind
                bne     fu_ok
                pshs    y
                jsr     md_free
                puls    y,pc
f_ev            stb     we_rec+WE_B,pcr
                lda     #WE_FULL
                lbra    w_ev
f_h             fcb     0               ; the window with the whole screen, 0
f_mo            fcb     0               ; mouseOn before

;----------------------------------------------------------------------
; drawing. The desk first, then the windows from the back, so that joined
; pieces (rg_over) come right too: those in front are drawn after them
;----------------------------------------------------------------------
wm_update       leax    dk_dirty,pcr    ; (never while an outline is on the screen)
                tst     R_SIZE,x
                beq     wu_w
                clr     R_SIZE,x
                bsr     rg_one
                ldb     wm_n,pcr
                bsr     rg_front
                bsr     dk_draw
                tst     dk_dirty+R_T+1,pcr
                bne     wu_w
                ldb     <mouseOn        ; the menu bar's rows too, the first time:
                lslb                    ;   if there is a menu (SET_MENUON), it is
                bpl     wu_w            ;   drawn over the desk again
                jsr     ReDoMenu
wu_w            ldb     wm_n,pcr
wu_l            decb
                bmi     wu_x
                pshs    b
                lbsr    z_at
                tst     W_DFLAG,y
                beq     wu_n
                clr     W_DFLAG,y
                lbsr    w_out           ; (it may be smaller or elsewhere now)
                tfr     x,u
                leax    W_DIRTY,y
                lbsr    r_cut
                bcs     wu_n
                bsr     rg_one
                ldb     ,s
                pshs    y
                bsr     rg_front
                puls    y
                lbsr    w_draw
wu_n            puls    b
                bra     wu_l
wu_x            rts
; the pieces: the box X alone
rg_one          clr     rg_over,pcr
                clr     rg_n,pcr
                pshs    y
                lbsr    rg_new
                puls    y,pc
; the windows before place B taken from it
rg_front        decb
                bmi     rgf_x
                pshs    b
                lbsr    z_show
                bcs     rgf_n
                lbsr    w_out
                tfr     x,u
                pshs    y
                lbsr    rg_sub
                puls    y
                tst     rg_over,pcr     ; pieces joined: this one is drawn over,
                beq     rgf_n           ;   so again after it
                lbsr    w_mark_all
rgf_n           puls    b
                bra     rg_front
rgf_x           rts

; the desk, in the pieces: the background chosen in Display, as the deskTop's
; (2026-12-30; a color until then: on the color screens magenta)
dk_draw         ldd     <curPattern
                pshs    d
                ldb     vidCfg+2
                cmpb    #8
                blo     dk_0
                clrb
dk_0            leax    dk_pats,pcr
                lda     b,x
                jsr     SetPattern
                clrb
dk_1            cmpb    rg_n,pcr
                bhs     dk_x
                pshs    b
                lbsr    rg_at
                ldb     R_T+1,x         ; (a piece is on the screen, whole)
                stb     <r2L
                ldb     R_B+1,x
                stb     <r2H
                ldd     R_L,x
                std     <r3
                ldd     R_R,x
                std     <r4
                jsr     Rectangle
                puls    b
                incb
                bra     dk_1
dk_x            puls    d
                std     <curPattern
                rts
dk_pats         fcb     2,7,5,3,15,17,19,0 ; (desktop.asm dt_bg_bw)

; X = a box: U = the system's own record, new, with that clip box, black on
; white; its 0,0 is the screen's. Y kept
dc_new          leau    dc_sys,pcr
dc_box          DRAW    DR_INIT         ; (the same for the record U)
                ldd     R_L,x
                std     GC_L,u
                ldd     R_R,x
                std     GC_R,u
                ldd     R_T,x
                std     GC_T,u
                ldd     R_B,x
                std     GC_B,u
                lda     #15
                sta     GC_BG,u
                rts
; X = a box, Y = a window: the lent record for that part of its inside
dc_lend         leau    dc_in,pcr
                bsr     dc_box
dc_org          ldd     W_IN+R_L,y
                std     GC_X,u
dc_top          ldd     W_IN+R_T,y
                std     GC_Y,u
                rts

; the window Y, in the pieces
w_draw          clrb
wdr_l           cmpb    rg_n,pcr
                bhs     rgf_x
                pshs    b
                lbsr    rg_at
                leau    <wm_p,pcr        ; the piece
                lbsr    r_copy
                lbsr    w_frame         ; (what isn't in the piece is clipped off)
                leax    <wm_p,pcr
                leau    W_IN,y
                lbsr    r_cut
                bcs     wdr_n
                leau    dc_in,pcr
                bsr     dc_box
                leax    W_IN,y          ; white first
                lbsr    r_bx
                DRAW    DR_CLEAR
                bsr     dc_org
                stu     we_rec+WE_DC,pcr
                leax    <wm_p,pcr
                leau    we_rec+WE_L,pcr
                bsr     wdr_c           ; (WE_L and WE_T, then WE_R and WE_BOT)
                stb     WE_T-WE_R,u
                bsr     wdr_c
                stb     WE_BOT-WE_R-2,u
                lda     #WE_DRAW
                lbsr    w_ev
                leax    <wm_p,pcr
                bsr     w_grip
wdr_n           puls    b
                incb
                bra     wdr_l

; X = a corner on the screen: at U its dot across, B = its row, as the window
; Y counts them. X and U past it
wdr_c           ldd     ,x++
                subd    W_IN+R_L,y
                std     ,u++
                ldd     ,x++
                subd    W_IN+R_T,y
                rts

wm_p            zmb     R_SIZE
; Y = a window, X = a part of its inside: the grip, if the window has one there
w_grip          bsr     s_can
                bcs     wgr_x
                ldd     W_IN+R_R,y
                subd    #GRIP-1
                cmpd    R_R,x
                bgt     wgr_x
                ldd     W_IN+R_B,y
                subd    #GRIP-1
                cmpd    R_B,x
                bgt     wgr_x
                lbsr    dc_new
                ldd     W_IN+R_R,y      ; (its last dot is 0,0 here)
                std     GC_X,u
                ldd     W_IN+R_B,y
                std     GC_Y,u
                leax    gr_box,pcr
                ldb     #1
                DRAW    DR_CLEAR
                leax    gr_seg,pcr
                ldb     #3
                DRAW    DR_SEGS
wgr_x           rts
; Y = a window: carry clear, it can be sized with the pointer. X kept
s_can           lda     W_FLAGS,y
                anda    #WF_SIZE|WF_PANEL
                cmpa    #WF_SIZE
                bne     sc_n
                lda     W_STATE,y
                bita    #WSS_MAX|WSS_MIN
                bne     sc_n
                andcc   #$FE
                rts
sc_n            orcc    #1
                rts
sz_x            fdb     0
sz_m            fdb     0               ;   and the most
sz_y            fdb     0
sz_l            fdb     0
; Y = a window: A = the edges the pointer is at, E_ (0 none). The border and
; three dots outside it, below the title; the corners are longer; the grip
s_zone          bsr     s_can
                bcs     sz_0
                ldb     mouseYPos
                clra
                std     <sz_y,pcr
                subd    W_IN+R_T,y
                blt     sz_0
                ldd     <sz_y,pcr
                subd    W_IN+R_B,y
                std     <sz_y,pcr        ; rows below the last one
                cmpd    #4
                bgt     sz_0
                ldd     mouseXPos
                subd    W_IN+R_L,y
                std     <sz_l,pcr        ; dots from the left
                cmpd    #-4
                blt     sz_0
                ldd     mouseXPos
                subd    W_IN+R_R,y
                std     <sz_x,pcr        ; dots past the right one
                cmpd    #4
                bgt     sz_0
                clr     ,-s
                ldd     <sz_x,pcr
                ble     sz_1
                ldb     #E_R
                stb     ,s
sz_1            ldd     <sz_l,pcr
                bge     sz_2
                ldb     #E_L
                stb     ,s
sz_2            ldd     <sz_y,pcr
                ble     sz_3
                ldb     #E_B
                orb     ,s
                stb     ,s
sz_3            ldd     <sz_y,pcr        ; the corners
                cmpd    #1-GRIP
                blt     sz_x1
                ldd     <sz_x,pcr
                cmpd    #1-GRIP
                blt     sz_4
                ldb     #E_R|E_B
                bra     sz_5
sz_4            ldb     ,s              ; (the left one has no grip inside)
                beq     sz_x1
                ldd     <sz_l,pcr
                cmpd    #GRIP
                bge     sz_x1
                ldb     #E_L|E_B
sz_5            stb     ,s
sz_x1           puls    a,pc
sz_0            clra
                rts

; the frame and the title of the window Y, in the piece wm_p
w_frame         leax    wm_p,pcr
                lbsr    dc_new
                lbsr    w_out           ; the line round all of it
                lbsr    r_bx
                DRAW    DR_RECTS
                lda     W_FLAGS,y
                bita    #WF_PANEL
                bne     wfm_x
                ldd     wm_p+R_T,pcr    ; none of the title in this piece?
                cmpd    W_IN+R_T,y
                bge     wfm_x
                lbsr    t_box           ; the title: a box of its own
                lbsr    r_bx
                DRAW    DR_RECTS
                leax    wm_o,pcr        ; its ground: black in front, white else
                lbsr    r_edge
                fcb     1,1,-1,-1
                lbsr    r_bx
                lda     W_HND,y
                cmpa    wm_z,pcr
                bne     wfm_b
                DRAW    DR_FILL
                bsr     t_org
                lda     #15             ; TIGER's stripes, before the close box
                sta     GC_FG,u
                clr     GC_BG,u
                bsr     stripes
                lda     #15             ; the close box's X and the letters: white
                sta     GC_FG,u         ;   on black (2026-12-30: no box round it)
                bra     wfm_c
wfm_b           DRAW    DR_CLEAR
                bsr     t_org
wfm_c           bsr     t_x
wfm_d           ldd     W_IN+R_R,y      ; the title ends before the close box
                subd    #18
                cmpd    GC_R,u
                bge     wfm_e
                std     GC_R,u
wfm_e           lbsr    dc_org
                leax    W_TITLE,y
                clrb
                pshs    y
                leay    pt_t,pcr
                DRAW    DR_TEXT
                puls    y
wfm_x           rts
t_x             leax    x_seg,pcr
                ldb     #2
                DRAW    DR_SEGS
                rts
; the record's 0,0: the right dot of the inside, its upper row
t_org           ldd     W_IN+R_R,y
                std     GC_X,u
                lbra    dc_top
; slanted white bands, five at most, the last one's right edge 25 dots from
; the right; only as many as there is room for after the title
stripes         leax    W_TITLE,y
                clrb
                DRAW    DR_WIDTH        ; D = its dots
                addd    #8+4+12+25
                addd    W_IN+R_L,y
                pshs    d
                ldd     W_IN+R_R,y
                subd    ,s++            ; the room left of the first one
                bmi     str_no
                ldx     GC_X,u
                pshs    d,x
                lda     #5
str_1           pshs    a
                leax    st_pol,pcr
                ldb     #4
                DRAW    DR_POLY
                ldd     GC_X,u
                subd    #7
                std     GC_X,u
                ldd     1,s
                subd    #7
                std     1,s
                puls    a               ; (keeps the flags)
                bmi     str_2
                deca
                bne     str_1
str_2           puls    d,x
                stx     GC_X,u
str_no          rts

;----------------------------------------------------------------------
; the button (otherPressVec): what the menus and icons didn't take
;----------------------------------------------------------------------
v_press         tst     f_h,pcr         ; (the whole screen: the program's)
                lbne    vp_old
                lda     #1              ; the task bar's?
                lbsr    tb_bar
                lbcs    vd_x
                tst     mouseData
                bmi     vp_rel
                lbsr    z_front         ; the front one: some have a say first
                bcs     vp_0
                lbsr    s_zone          ; its edges reach a little outside
                tsta
                lbne    vp_s
                lda     W_FLAGS,y       ; a panel closes, a box that must be
                bita    #WF_MODAL       ;   answered stays: the press outside
                bne     vp_m            ;   is for nobody
                anda    #WF_PANEL|WF_STAY
                cmpa    #WF_PANEL
                bne     vp_0
vp_m            lbsr    w_out
                bsr     m_in
                bcc     vp_0
                lda     #$FF            ; (nor its release)
                sta     <gr_h,pcr
                lda     W_FLAGS,y
                anda    #WF_PANEL|WF_STAY
                cmpa    #WF_PANEL
                bne     vp_rx
vp_c            clr     we_rec+WE_B,pcr ; may it close?
                lda     #WE_CLOSE
                lbsr    w_ev
                bcs     vp_rx
                lda     W_HND,y
                lbra    w_close
vp_0            clrb                    ; which window? The front one first
vp_1            cmpb    wm_n,pcr
                bhs     vp_old          ; (the desk: the program's)
                pshs    b
                lbsr    z_show
                bcs     vp_2
                lbsr    w_out
                bsr     m_in
                bcc     vp_hit
vp_2            puls    b
                incb
                bra     vp_1
vp_rel          lda     dr_h,pcr        ; let go: of a title,
                beq     vp_r1
                lbsr    dr_drop
                bra     vp_rx
vp_r1           lda     <gr_h,pcr        ;   or in a window: the one that got
                beq     vp_old          ;   the press
                clr     <gr_h,pcr
                lbsr    w_find
                bcs     vp_rx
                lbsr    ev_mouse
                clr     we_rec+WE_B,pcr
                lda     #WE_RELEASE
                lbra    w_ev
vp_rx           rts
vp_old          ldx     old_press,pcr
                beq     vp_rx
                jmp     ,x
gr_h            fcb     0               ; the window that got the press
dbl             fcb     0
last_t          fdb     0
last_h          fcb     0
; X = a box: carry clear, the pointer is in it
m_in            ldd     mouseXPos
                cmpd    R_L,x
                blt     mi_n
                cmpd    R_R,x
                bgt     mi_n
                ldb     mouseYPos
                clra
                cmpd    R_T,x
                blt     mi_n
                cmpd    R_B,x
                bgt     mi_n
                andcc   #$FE
                rts
mi_n            orcc    #1
                rts
vp_hit          puls    b
                clr     <dbl,pcr         ; a second click, soon and in the same?
                ldd     <k_ticks
                subd    <last_t,pcr
                cmpd    #DBLTICKS
                bhi     vph_1
                lda     W_HND,y
                cmpa    <last_h,pcr
                bne     vph_1
                inc     <dbl,pcr
vph_1           ldd     <k_ticks
                std     <last_t,pcr
                lda     W_HND,y
                sta     <last_h,pcr
                lbsr    w_front
                lda     <dbl,pcr
                bne     vph_i
                lbsr    s_zone
                tsta
                bne     vp_s
vph_i           leax    W_IN,y
                bsr     m_in
                bcs     vph_t
                lda     W_HND,y         ; inside: the program's
                sta     <gr_h,pcr
                lbsr    ev_mouse
                lda     <dbl,pcr
                sta     we_rec+WE_B,pcr
                lda     #WE_PRESS
                lbra    w_ev
vph_t           lda     W_FLAGS,y       ; the title
                bita    #WF_PANEL
                lbne    vp_rx
                ldb     mouseYPos
                clra
                cmpd    W_IN+R_T,y
                lbge    vp_rx           ; (the frame's other sides)
                ldd     mouseXPos
                subd    W_IN+R_R,y
                cmpd    #-18
                lbge    vp_c            ; the close box
vph_m           tst     dbl,pcr         ; twice: as large as it goes, or back
                beq     vph_d
                lda     W_FLAGS,y
                bita    #WF_SIZE
                beq     vph_d
                clr     last_h,pcr
                lda     W_STATE,y
                bita    #WSS_MAX
                lbne    w_tonorm
                lbra    w_tomax
vph_d           lda     W_STATE,y       ; moved, unless it is maximized
                bita    #WSS_MAX
                lbne    vp_rx
                clra
; A = the edges that move (0 all: a move)
vp_s            sta     dr_e,pcr
                beq     vp_s1
                clr     last_h,pcr      ; (no double click)
vp_s1           pshs    y
                lbsr    wm_update       ; (the screen right before the outline)
                puls    y
                ldd     mouseXPos
                std     dr_x,pcr
                ldb     mouseYPos
                clra
                std     dr_y,pcr
                lbsr    w_out
                leau    <dr_box,pcr
                lbsr    r_copy
                lda     W_HND,y
                sta     <dr_h,pcr
                lbra    dr_line

; dragging: the outline follows
v_drag          ldd     mouseXPos
                subd    <dr_x,pcr
                std     <dr_dx,pcr
                ldb     mouseYPos
                clra
                subd    <dr_y,pcr
                std     <dr_dy,pcr
                lda     <dr_e,pcr
                bne     vd_s
                ldd     <dr_box+R_T,pcr  ; not above the area,
                addd    <dr_dy,pcr
                cmpd    #TOPROW
                bge     vd_1
                ldd     #TOPROW
                subd    <dr_box+R_T,pcr
                std     <dr_dy,pcr
vd_1            ldd     <dr_dx,pcr
                bne     vd_2
                ldd     <dr_dy,pcr
                beq     vd_x
vd_2            lbsr    dr_line         ; the old outline off
                leax    <dr_box,pcr
                bsr     vd_m
                leax    4,x
                bsr     vd_m
vd_a            ldd     <dr_x,pcr
                addd    <dr_dx,pcr
                std     <dr_x,pcr
                ldd     <dr_y,pcr
                addd    <dr_dy,pcr
                std     <dr_y,pcr
                lbsr    dr_line
vd_x            rts
vd_m            ldd     ,x
                addd    <dr_dx,pcr
                std     ,x
                ldd     2,x
                addd    <dr_dy,pcr
                std     2,x
                rts
dr_e            fcb     0               ; the edges that move, 0 all
dr_h            fcb     0               ; dragging: the window,
dr_box          zmb     R_SIZE          ;   its outline,
dr_x            fdb     0               ;   the pointer at that
dr_y            fdb     0
dr_dx           fdb     0
dr_dy           fdb     0
; sizing: only its edges, and not too small. dr_dx, dr_dy = how far they really
; go, so that the pointer meets the edge again where it left it
vd_s            lda     <dr_h,pcr
                lbsr    w_find
                bcs     vd_x
                leax    <dr_box,pcr
                leau    wm_n8,pcr
                lbsr    r_cpx
                ldd     W_MINW,y        ; across: the width changes by dr_dx, by
                addd    #1              ;   -dr_dx at the left edge
                std     sz_x,pcr
                ldd     W_MAXW,y
                addd    #1
                lbsr    vs_most
                lda     <dr_e,pcr
                bita    #E_L
                beq     vs_1
                ldd     <dr_dx,pcr
                lbsr    vs_neg
                bsr     vs_min
                lbsr    vs_neg
                std     <dr_dx,pcr
                addd    ,x
                std     ,x
                bra     vs_3
vs_1            bita    #E_R
                beq     vs_2
                ldd     <dr_dx,pcr
                bsr     vs_min
                std     <dr_dx,pcr
                addd    4,x
                std     4,x
                bra     vs_3
vs_2            ldd     #0
                std     <dr_dx,pcr
vs_3            leax    2,x             ; down
                ldb     W_MINH,y
                clra
                addd    #TITLE
                std     sz_x,pcr
                ldb     W_MAXH,y
                clra
                addd    #1
                bsr     vs_most
                cmpd    #$7FFF
                beq     vs_4
                addd    #TITLE-1
                std     sz_m,pcr
vs_4            lda     dr_e,pcr
                anda    #E_B
                beq     vs_6            ; (D: 0 in A; B below)
                ldd     dr_dy,pcr
                bsr     vs_min
                bra     vs_7
vs_6            clrb
vs_7            std     dr_dy,pcr
                addd    4,x
                std     4,x
                ldd     dr_dy,pcr
                bne     vs_8
                ldd     dr_dx,pcr
                lbeq    vd_x
vs_8            bsr     dr_line
                leax    wm_n8,pcr
                leau    dr_box,pcr
                lbsr    r_copy
                lbra    vd_a
; X = a pair of edges (0 and 4), D = how far they go apart: D = how far they
; may, sz_x at least between them
vs_min          addd    4,x
                subd    ,x
                cmpd    sz_x,pcr
                bge     vs_m
                ldd     sz_x,pcr
vs_m            cmpd    sz_m,pcr
                ble     vs_m2
                ldd     sz_m,pcr
vs_m2           subd    4,x
                addd    ,x
                rts
; D = the most, 1 more: sz_m, and 1 is any
vs_most         cmpd    #1
                bne     vs_mo
                ldd     #$7FFF
vs_mo           std     sz_m,pcr
                rts
vs_neg          coma
                negb
                sbca    #-1
                rts
; the outline, inverted: the same again takes it off
dr_line         leax    wm_area,pcr
                lbsr    dc_new
                lda     #GXF_INVERT
                sta     GC_FUNC,u
                leax    dr_box,pcr
                lbsr    r_bx
                DRAW    DR_RECTS
                rts
; let go: the window goes there
dr_drop         pshs    a
                bsr     dr_line
                puls    a
                clr     dr_h,pcr
                lbsr    w_find
                lbcs    vd_x
                leax    dr_box,pcr
                leau    wm_n8,pcr
                lbsr    r_cpx
                lbsr    r_edge          ; its inside
                fcb     1,TITLE,-1,-1
                leau    W_IN,y          ; the same as before?
                ldb     #4
                pshs    x
dd_1            pshs    b
                ldd     ,x++
                cmpd    ,u++
                puls    b
                bne     dd_2
                decb
                bne     dd_1
                puls    x,pc
dd_2            puls    x
                lbra    w_place

mv_x            fdb     0
mv_y            fcb     0
; the pointer moved: to the window that has the button, or the front one
; when the pointer is in it
v_move          ldd     mouseXPos
                cmpd    <mv_x,pcr
                bne     vv_1
                lda     mouseYPos
                cmpa    <mv_y,pcr
                lbeq    vd_x
vv_1            ldd     mouseXPos
                std     <mv_x,pcr
                lda     mouseYPos
                sta     <mv_y,pcr
                lda     gr_h,pcr
                bne     vv_2
                lbsr    z_front
                lbcs    vd_x
                leax    W_IN,y
                lbsr    m_in
                lbcs    vd_x
                bra     vv_3
vv_2            lbsr    w_find
                lbcs    vd_x
vv_3            lbsr    ev_mouse
                lda     #WE_MOVE
                lbra    w_ev

gr_box          fdb     1-GRIP,1-GRIP,GRIP,GRIP
gr_seg          fdb     -6,0,0,-6,-4,0,0,-4,-2,0,0,-2
bx_all          fdb     0,0,1023,255
                include "tasknear.inc"
x_seg           fdb     -13,-9,-7,-3,-7,-9,-13,-3 ; the close box's X
st_pol          fdb     -34,1-TITLE,-37,1-TITLE,-28,-2,-25,-2
pt_t            fdb     8,-4            ; the title's base line

wm_on           fcb     0
wm_quit         fcb     0
old_main        fdb     0
old_press       fdb     0
wm_n8           zmb     R_SIZE
bx_w            zmb     BX_SIZE
was_f           fcb     0
wb_h            fcb     0               ; WM_BEGIN's window
dc_sys          zmb     GC_SIZE
dc_in           zmb     GC_SIZE
                fcb     0,0,0           ; (the module's CRC)
mod_end         equ     *
