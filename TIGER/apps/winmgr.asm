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
W_LEN           equ     57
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
                lda     #3
                mul
                leau    wm_tab,pcr
                leau    d,u
                stu     wm_op,pcr
                ldd     1,s
                jsr     [wm_op,pcr]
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

wm_tab          lbra    w_open
                lbra    w_close
                lbra    w_dirty
                lbra    w_begin
                lbra    w_end
                lbra    w_get
                lbra    w_set
                lbra    w_next
                lbra    w_area
                lbra    w_none          ; WM_POPUP
                lbra    w_metrics
WM_N            equ     (*-wm_tab)/3

w_none          ldx     #NOT_AVAILABLE
                orcc    #1
w_end_x         rts
; the program may have drawn over the grip
w_end           lda     wb_h,pcr
                beq     we_x
                clr     wb_h,pcr
                lbsr    w_find
                bcs     we_x
                leax    W_IN,y
                leau    wm_d,pcr
                lbsr    r_copy
                tfr     u,x
                leau    wm_area,pcr
                lbsr    r_cut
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
; X = a box, U = another: do they meet? Carry set: no. Registers kept but D
r_meet          ldd     R_L,x
                cmpd    R_R,u
                bgt     rc_n
                ldd     R_L,u
                cmpd    R_R,x
                bgt     rc_n
                ldd     R_T,x
                cmpd    R_B,u
                bgt     rc_n
                ldd     R_T,u
                cmpd    R_B,x
                bgt     rc_n
                andcc   #$FE
                rts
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

; the pieces: U = a box taken away from all of them (U kept)
rg_sub          ldb     rg_n,pcr
rs_l            decb
                lbmi    rs_x
                stb     rs_i,pcr
                lbsr    rg_at           ; X = piece B
                bsr     r_meet
                bcs     rs_n
                lda     rg_n,pcr        ; four more at most: is there room?
                cmpa    #MAXR-3
                bls     rs_1
                inc     rg_over,pcr     ; (no: it stays whole)
                bra     rs_n
rs_1            pshs    u
                leau    rs_r,pcr        ; the piece, out of the list: the last
                bsr     r_copy          ;   one takes its place
                pshs    x
                dec     rg_n,pcr
                ldb     rg_n,pcr
                bsr     rg_at
                ldu     ,s
                bsr     r_copy
                puls    x
                puls    u
                leax    rs_r,pcr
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
                ldx     #WIN_BAD
                orcc    #1
                rts
; Y = a window: X = its outside (wm_o). Y, U kept
w_out           leax    wm_o,pcr
w_outx          pshs    u
                tfr     x,u
                leax    W_IN,y
                lbsr    r_copy
                tfr     u,x
                puls    u
                ldd     R_L,x
                subd    #1
                std     R_L,x
                ldd     R_R,x
                addd    #1
                std     R_R,x
                ldd     R_B,x
                addd    #1
                std     R_B,x
                ldd     R_T,x
                subd    #1
                pshs    d
                lda     W_FLAGS,y
                bita    #WF_PANEL
                puls    d
                bne     wou_1
                subd    #TITLE-1
wou_1           std     R_T,x
                rts
; Y = a window, X = a box on the screen: that part of it is out of date. The
; box is kept
w_mark          pshs    x,u
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     wk_x
                leau    wm_k,pcr
                lbsr    r_copy
                leax    wm_k2,pcr
                bsr     w_outx
                tfr     x,u
                leax    wm_k,pcr
                lbsr    r_cut
                bcs     wk_x
                leau    wm_area,pcr
                lbsr    r_cut
                bcs     wk_x
                tst     W_DFLAG,y
                bne     wk_1
                leau    W_DIRTY,y
                lbsr    r_copy
                inc     W_DFLAG,y
                bra     wk_x
wk_1            tfr     x,u
                leax    W_DIRTY,y
                lbsr    r_join
wk_x            puls    x,u,pc
; Y = a window: all of it
w_mark_all      lbsr    w_out
                bra     w_mark
; X = a box on the screen: everything there is out of date, the desk too
s_mark          pshs    x,y,u
                leau    wm_k,pcr
                lbsr    r_copy
                tfr     u,x
                leau    wm_area,pcr
                lbsr    r_cut
                bcs     sm_x
                leau    dk_dirty,pcr
                tst     dk_flag,pcr
                bne     sm_1
                lbsr    r_copy
                inc     dk_flag,pcr
                bra     sm_2
sm_1            exg     x,u
                lbsr    r_join
sm_2            clrb                    ; the windows, by their order
sm_l            cmpb    wm_n,pcr
                bhs     sm_x
                pshs    b
                bsr     z_at
                ldx     1,s
                lbsr    w_mark
                puls    b
                incb
                bra     sm_l
sm_x            puls    x,y,u,pc
; B = a place in the order (0 the front): A = the handle, Y = the window
z_at            leay    wm_z,pcr
                lda     b,y
                lbra    w_find

; the screen's part for windows
w_setarea       ldd     #0
                std     wm_area+R_L,pcr
                ldd     #TOPROW
                std     wm_area+R_T,pcr
                ldd     scrWidth
                subd    #1
                std     wm_area+R_R,pcr
                ldb     scrHeight
                clra
                subd    #1
                std     wm_area+R_B,pcr
                rts

;----------------------------------------------------------------------
; WM_OPEN
;----------------------------------------------------------------------
w_open          tst     wm_on,pcr
                bne     wo_1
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
                lbsr    w_setarea
                pshs    x               ; the desk: all of it, once
                leax    wm_area,pcr
                lbsr    s_mark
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
                ldd     WN_MENU,x
                std     W_MENU,y
                ldd     WN_MINW,x
                cmpd    #MINW
                bge     wo_m1
                ldd     #MINW
wo_m1           std     W_MINW,y
                lda     WN_MINH,x
                cmpa    #MINH
                bhs     wo_m2
                lda     #MINH
wo_m2           sta     W_MINH,y
                lda     WN_OWNER,x
                sta     W_OWNER,y
                ldd     WN_EVENT,x
                addd    appBase
                std     W_EVENT,y
                ldd     #$FFFF-WEM_MOVE
                pshs    d
                lda     WN_SIZE,x
                cmpa    #WN_LEN
                puls    d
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
                deca
                ldb     #14
                mul
                addd    #16
                std     W_IN+R_L,y
                lda     W_HND,y
                deca
                ldb     #13
                mul
                addd    #TOPROW+TITLE+5
                std     W_IN+R_T,y
                bra     wo_9
wo_8            std     W_IN+R_L,y
                clra
                ldb     WN_Y,x
                std     W_IN+R_T,y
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
                lbsr    w_max
wo_a            leax    wm_z,pcr        ; at the end of the order, then in front
                ldb     wm_n,pcr
                lda     W_HND,y
                sta     b,x
                inc     wm_n,pcr
                pshs    a
                lbsr    w_front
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
                lbsr    t_mark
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
                bsr     t_mark
                pshs    y
                ldd     W_MENU,y        ; its menu
                beq     wfr_3
                std     <r0
                clra
                jsr     DoMenu
wfr_3           puls    y
                lda     W_STATE,y
                bita    #1
                bne     wfr_5
                ora     #1              ; (bit 0: it has been shown)
                sta     W_STATE,y
                lbsr    w_mark_all
wfr_5           lda     #WE_FRONT
                lbsr    w_ev
wfr_x           rts
; Y = a window: its title is out of date
t_mark          lbsr    w_out
                ldd     W_IN+R_T,y
                subd    #1
                std     R_B,x
                lbra    w_mark

;----------------------------------------------------------------------
; WM_CLOSE
;----------------------------------------------------------------------
w_close         lbsr    w_find
                lbcs    wc_x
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
                bsr     dr_stop
                pshs    y
                lbsr    w_out
                puls    y
                pshs    x
                clr     W_STATE,y       ; gone
                bsr     z_out
                dec     wm_n,pcr
                stb     was_f,pcr
                puls    x
                lbsr    s_mark
                ldb     wm_n,pcr
                bne     wc_3
                inc     wm_quit,pcr     ; the last one: the program ends
                bra     wc_ok
wc_3            tst     was_f,pcr       ; it wasn't in front: the front stays
                beq     wc_ok
                lbsr    w_new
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
zo_0            pshs    b
                ldb     wm_n,pcr
zo_1            cmpa    ,u+
                bne     zo_1
zo_2            lda     ,u
                sta     -1,u
                leau    1,u
                decb
                bne     zo_2
                puls    b,pc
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
                bsr     dr_stop
                pshs    y
                lbsr    w_out
                ldy     ,s
                lda     W_STATE,y
                ora     #WSS_MIN
                sta     W_STATE,y
                clr     W_DFLAG,y
                pshs    x
                bsr     z_out
                stb     was_f,pcr
                ldb     wm_n,pcr
                decb
                leau    wm_z,pcr
                lda     W_HND,y
                sta     b,u
                puls    x
                lbsr    s_mark
                tst     was_f,pcr
                beq     wmi_1
                lda     #WE_BACK
                lbsr    w_ev
                bsr     w_new
wmi_1           puls    y
                lda     #WE_HIDDEN
                lbra    w_ev

; the first in the order is the front window now, if it isn't minimized
w_new           clrb
                lbsr    z_at
                bcs     ds_x
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     ds_x
                lbsr    t_mark
                ldd     W_MENU,y
                beq     wc_4
                pshs    y
                std     <r0
                clra
                jsr     DoMenu
                puls    y
wc_4            lda     #WE_FRONT
                lbra    w_ev

;----------------------------------------------------------------------
; WM_DIRTY, WM_BEGIN
;----------------------------------------------------------------------
w_dirty         pshs    b
                lbsr    w_find
                puls    b
                bcs     wd_x
                leax    wm_d,pcr
                leau    W_IN,y
                pshs    b
                exg     x,u
                lbsr    r_copy
                exg     x,u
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
                lbsr    w_covered
                bcs     wb_c
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     wb_c
                leax    wm_d,pcr
                leau    W_IN,y
                exg     x,u
                lbsr    r_copy
                tfr     u,x
                leau    wm_area,pcr
                lbsr    r_cut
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

w_set           stx     ws_v,pcr
                stb     ws_f,pcr
                lbsr    w_find
                bcs     wg_x
                ldx     ws_v,pcr
                ldb     ws_f,pcr
                cmpb    #WSET_TITLE
                bne     wst_1
                lbsr    w_title
                lbsr    t_mark
                lbra    wst_ok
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
                leax    wm_n8,pcr       ; a new place or size
                leau    W_IN,y
                exg     x,u
                lbsr    r_copy
                tfr     u,x
                ldu     ws_v,pcr
                lda     ws_f,pcr
                cmpa    #WSET_W
                bne     wst_5
                tfr     u,d
                addd    R_L,x
                subd    #1
                std     R_R,x
                bra     wst_g
wst_5           cmpa    #WSET_H
                bne     wst_6
                tfr     u,d
                addd    R_T,x
                subd    #1
                std     R_B,x
                bra     wst_g
wst_6           cmpa    #WSET_X
                bne     wst_7
                tfr     u,d             ; (a move: both edges)
                subd    R_L,x
                pshs    d
                addd    R_R,x
                std     R_R,x
                puls    d
                addd    R_L,x
                std     R_L,x
                bra     wst_g
wst_7           tfr     u,d
                subd    R_T,x
                pshs    d
                addd    R_B,x
                std     R_B,x
                puls    d
                addd    R_T,x
                std     R_T,x
wst_g           lbsr    w_place
wst_ok          andcc   #$FE
                rts
wst_no          ldx     #NOT_AVAILABLE
                orcc    #1
                rts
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

w_next          tsta
                bne     wx_1
                lda     wm_z,pcr
                tst     wm_n,pcr
                bne     wx_ok
                clra
wx_ok           andcc   #$FE
                rts
wx_1            leax    wm_z,pcr
                ldb     wm_n,pcr
wx_2            decb
                bmi     wx_bad
                beq     wx_l
                cmpa    ,x+
                bne     wx_2
                lda     ,x
                bra     wx_ok
wx_l            cmpa    ,x
                bne     wx_bad
                clra
                bra     wx_ok
wx_bad          ldx     #WIN_BAD
                orcc    #1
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
                lda     #WC_MOVE
                andcc   #$FE
                rts

w_metrics       lda     #TITLE
                sta     WT_TITLE,x
                clr     WT_MENU,x
                lda     #14
                sta     WT_ITEM,x
                lda     #8
                sta     WT_SCROLL,x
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
                leax    W_IN,y
                leau    W_OLD,y
                lbsr    r_copy
                lda     W_STATE,y
                ora     #WSS_MAX
                sta     W_STATE,y
                bsr     max_box
                bra     w_place
wtm_x           rts
w_tonorm        lda     W_STATE,y
                bita    #WSS_MAX
                beq     wtm_x
                anda    #~WSS_MAX&$FF
                sta     W_STATE,y
                leax    W_OLD,y
                leau    wm_n8,pcr
                lbsr    r_copy
                tfr     u,x
                bra     w_place
; (WM_OPEN, before it is shown)
w_max           pshs    x
                leax    W_IN,y
                leau    W_OLD,y
                lbsr    r_copy
                lda     W_STATE,y
                ora     #WSS_MAX
                sta     W_STATE,y
                bsr     max_box
                leau    W_IN,y
                lbsr    r_copy
                puls    x,pc
; X = the inside of a maximized window
max_box         leax    wm_area,pcr
                leau    wm_n8,pcr
                lbsr    r_copy
                tfr     u,x
                ldd     R_L,x
                addd    #1
                std     R_L,x
                ldd     R_R,x
                subd    #1
                std     R_R,x
                ldd     R_B,x
                subd    #1
                std     R_B,x
                ldd     R_T,x
                addd    #TITLE
                std     R_T,x
                rts

;----------------------------------------------------------------------
; events. Y = a window, A = the kind: sent if it is wanted. Carry: the
; routine's (clear if it wasn't sent). Y kept
;----------------------------------------------------------------------
w_ev            pshs    a,y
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
ev_bits         fdb     0,0,0,WEM_PRESS,WEM_PRESS,WEM_MENU,WEM_KEY,0
                fdb     WEM_FRONT,WEM_FRONT,WEM_SHOWN,WEM_SHOWN,WEM_MOVE
; Y = a window: the pointer in its dots, into the record
ev_mouse        ldd     mouseXPos
                subd    W_IN+R_L,y
                std     we_rec+WE_X,pcr
                ldb     mouseYPos
                clra
                subd    W_IN+R_T,y
                std     we_rec+WE_Y,pcr
                rts

;----------------------------------------------------------------------
; the main loop: what is out of date is drawn, then the program's appMain
;----------------------------------------------------------------------
v_main          lbsr    v_drag
                lbsr    v_move
                lbsr    wm_update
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
v_key           clrb
                tst     wm_n,pcr
                beq     vm_x
                lbsr    z_at
                bcs     vm_x
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     vm_x
                lda     keyData
                sta     we_rec+WE_B,pcr
                lda     #WE_KEY
                lbra    w_ev

;----------------------------------------------------------------------
; drawing. The desk first, then the windows from the back, so that joined
; pieces (rg_over) come right too: those in front are drawn after them
;----------------------------------------------------------------------
wm_update       tst     dr_h,pcr        ; (an outline is on the screen)
                bne     vm_x
                tst     dk_flag,pcr
                beq     wu_w
                clr     dk_flag,pcr
                leax    dk_dirty,pcr
                bsr     rg_one
                ldb     wm_n,pcr
                lbsr    rg_front
                lbsr    dk_draw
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
                lbsr    z_at
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     rgf_n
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

; the desk, in the pieces
dk_draw         leau    dc_sys,pcr
                DRAW    DR_INIT
                lda     #3              ; the desk's color, a checkerboard
                sta     GC_FG,u         ;   with two
                clrb
dk_1            cmpb    rg_n,pcr
                bhs     rgf_x
                pshs    b
                lbsr    rg_at
                leau    dc_sys,pcr
                lbsr    dc_box
                leax    bx_all,pcr
                ldb     #1
                DRAW    DR_FILL
                puls    b
                incb
                bra     dk_1

; X = a box: it is the record U's clip box
dc_box          ldd     R_L,x
                std     GC_L,u
                ldd     R_R,x
                std     GC_R,u
                ldd     R_T,x
                std     GC_T,u
                ldd     R_B,x
                std     GC_B,u
                rts
; X = a box, Y = a window: the lent record for that part of its inside
dc_lend         leau    dc_in,pcr
                DRAW    DR_INIT
                bsr     dc_box
                lda     #15
                sta     GC_BG,u
dc_org          ldd     W_IN+R_L,y
                std     GC_X,u
                ldd     W_IN+R_T,y
                std     GC_Y,u
                rts

; the window Y, in the pieces
w_draw          clrb
wdr_l           cmpb    rg_n,pcr
                bhs     rgf_x
                pshs    b
                lbsr    rg_at
                leau    wm_p,pcr        ; the piece
                lbsr    r_copy
                ldd     wm_p+R_T,pcr    ; any of the frame in it?
                cmpd    W_IN+R_T,y
                blt     wdr_f
                ldd     wm_p+R_L,pcr
                cmpd    W_IN+R_L,y
                blt     wdr_f
                ldd     wm_p+R_R,pcr
                cmpd    W_IN+R_R,y
                bgt     wdr_f
                ldd     wm_p+R_B,pcr
                cmpd    W_IN+R_B,y
                ble     wdr_i
wdr_f           lbsr    w_frame
wdr_i           leax    wm_p,pcr
                leau    W_IN,y
                lbsr    r_cut
                bcs     wdr_n
                bsr     dc_lend
                leax    wm_p,pcr
                ldd     R_L,x
                subd    W_IN+R_L,y
                std     we_rec+WE_L,pcr
                ldd     R_R,x
                subd    W_IN+R_L,y
                std     we_rec+WE_R,pcr
                ldd     R_T,x
                subd    W_IN+R_T,y
                stb     we_rec+WE_T,pcr
                ldd     R_B,x
                subd    W_IN+R_T,y
                stb     we_rec+WE_BOT,pcr
                leau    dc_in,pcr
                stu     we_rec+WE_DC,pcr
                pshs    y               ; white first
                ldd     #0
                leax    bx_w,pcr
                std     BX_X,x
                std     BX_Y,x
                ldd     W_IN+R_R,y
                subd    W_IN+R_L,y
                addd    #1
                std     BX_W,x
                ldd     W_IN+R_B,y
                subd    W_IN+R_T,y
                addd    #1
                std     BX_H,x
                ldb     #1
                DRAW    DR_CLEAR
                puls    y
                lda     #WE_DRAW
                lbsr    w_ev
                leax    wm_p,pcr
                bsr     w_grip
wdr_n           puls    b
                incb
                lbra    wdr_l

; Y = a window, X = a part of its inside: the grip, if the window has one there
w_grip          lbsr    s_can
                bcs     wgr_x
                ldd     W_IN+R_R,y
                subd    #GRIP-1
                cmpd    R_R,x
                bgt     wgr_x
                ldd     W_IN+R_B,y
                subd    #GRIP-1
                cmpd    R_B,x
                bgt     wgr_x
                leau    dc_sys,pcr
                DRAW    DR_INIT
                lbsr    dc_box
                ldd     W_IN+R_R,y      ; (its last dot is 0,0 here)
                std     GC_X,u
                ldd     W_IN+R_B,y
                std     GC_Y,u
                lda     #15
                sta     GC_BG,u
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
; Y = a window: A = the edges the pointer is at, E_ (0 none). The border and
; three dots outside it, below the title; the corners are longer; the grip
s_zone          bsr     s_can
                lbcs    sz_0
                ldb     mouseYPos
                clra
                std     sz_y,pcr
                subd    W_IN+R_T,y
                blt     sz_0
                ldd     sz_y,pcr
                subd    W_IN+R_B,y
                std     sz_y,pcr        ; rows below the last one
                cmpd    #4
                bgt     sz_0
                ldd     mouseXPos
                subd    W_IN+R_L,y
                std     sz_l,pcr        ; dots from the left
                cmpd    #-4
                blt     sz_0
                ldd     mouseXPos
                subd    W_IN+R_R,y
                std     sz_x,pcr        ; dots past the right one
                cmpd    #4
                bgt     sz_0
                clrb
                pshs    b
                ldd     sz_x,pcr
                ble     sz_1
                ldb     #E_R
                stb     ,s
sz_1            ldd     sz_l,pcr
                bge     sz_2
                ldb     #E_L
                stb     ,s
sz_2            ldd     sz_y,pcr
                ble     sz_3
                ldb     #E_B
                orb     ,s
                stb     ,s
sz_3            ldd     sz_y,pcr        ; the corners
                cmpd    #1-GRIP
                blt     sz_x1
                ldd     sz_x,pcr
                cmpd    #1-GRIP
                blt     sz_4
                ldb     #E_R|E_B
                stb     ,s
                bra     sz_x1
sz_4            ldb     ,s              ; (the left one has no grip inside)
                beq     sz_x1
                ldd     sz_l,pcr
                cmpd    #GRIP
                bge     sz_x1
                ldb     #E_L|E_B
                stb     ,s
sz_x1           puls    a,pc
sz_0            clra
                rts

; the frame and the title of the window Y, in the piece wm_p
w_frame         leau    dc_sys,pcr
                DRAW    DR_INIT
                leax    wm_p,pcr
                lbsr    dc_box
                lbsr    dc_org
                ldd     W_IN+R_R,y      ; the inside's size and two more
                subd    W_IN+R_L,y
                addd    #3
                std     f_w,pcr
                ldd     W_IN+R_B,y
                subd    W_IN+R_T,y
                addd    #3
                std     f_h,pcr
                leax    bx_w,pcr
                ldd     #-1
                std     BX_X,x
                std     BX_Y,x
                ldd     f_w,pcr
                std     BX_W,x
                ldd     f_h,pcr
                std     BX_H,x
                ldb     #1
                DRAW    DR_RECTS
                lda     W_FLAGS,y
                bita    #WF_PANEL
                lbne    wfm_x
                ldd     wm_p+R_T,pcr    ; none of the title in this piece?
                cmpd    W_IN+R_T,y
                lbge    wfm_x
                ldd     #-TITLE         ; the title: a box above it
                std     BX_Y,x
                ldd     #TITLE
                std     BX_H,x
                ldb     #1
                DRAW    DR_RECTS
                ldd     #0              ; its ground: black in front, white else
                std     BX_X,x
                ldd     #1-TITLE
                std     BX_Y,x
                ldd     f_w,pcr
                subd    #2
                std     BX_W,x
                ldd     #TITLE-2
                std     BX_H,x
                lda     W_HND,y
                cmpa    wm_z,pcr
                bne     wfm_b
                ldb     #1
                DRAW    DR_FILL
                lda     #15             ; TIGER's stripes, before the close box
                sta     GC_FG,u
                clr     GC_BG,u
                ldd     f_w,pcr
                subd    #28
                std     st_0,pcr
                lbsr    stripes
                bsr     cb_place        ; the close box
                DRAW    DR_FILL
                clr     GC_FG,u
                bra     wfm_c
wfm_b           lda     #15
                sta     GC_BG,u
                ldb     #1
                DRAW    DR_CLEAR
                bsr     cb_place
                DRAW    DR_RECTS
wfm_c           leax    x_seg,pcr       ; its X
                ldd     f_w,pcr
                subd    #15
                std     ,x
                std     12,x
                addd    #4
                std     4,x
                std     8,x
                ldb     #2
                DRAW    DR_SEGS
                lda     W_HND,y
                cmpa    wm_z,pcr
                bne     wfm_d
                lda     #15             ; white letters on black
                sta     GC_FG,u
                clr     GC_BG,u
wfm_d           ldd     W_IN+R_R,y      ; the title ends before the close box
                subd    #18
                cmpd    GC_R,u
                bge     wfm_e
                std     GC_R,u
wfm_e           leax    W_TITLE,y
                clrb
                pshs    y
                leay    pt_t,pcr
                DRAW    DR_TEXT
                puls    y
wfm_x           rts
; X = the close box, one of them (B)
cb_place        leax    bx_x,pcr
                ldd     f_w,pcr
                subd    #17
                std     BX_X,x
                ldb     #1
                rts
; slanted white bands, five at most, the last one's right edge at st_0; only as
; many as there is room for after the title
stripes         pshs    x,y
                leax    W_TITLE,y
                clrb
                DRAW    DR_WIDTH        ; D = its dots
                addd    #8+4+12
                pshs    d
                ldd     st_0,pcr
                subd    ,s++
                bmi     str_no
                ldx     #0              ; one, and one more for each 7
str_0           leax    1,x
                cmpx    #5
                beq     str_n
                subd    #7
                bpl     str_0
str_n           tfr     x,d
                bsr     str_1
str_no          puls    x,y,pc
str_1           pshs    b
                leax    st_box,pcr
                ldd     st_0,pcr
                std     12,x            ; bottom right
                subd    #3
                std     8,x             ; bottom left
                subd    #9
                std     4,x             ; top left
                addd    #3
                std     ,x              ; top right
                ldd     #1-TITLE
                std     2,x
                std     6,x
                ldd     #-2
                std     10,x
                std     14,x
                ldb     #4
                DRAW    DR_POLY
                ldd     st_0,pcr
                subd    #7
                std     st_0,pcr
                puls    b
                decb
                bne     str_1
                rts

;----------------------------------------------------------------------
; the button (otherPressVec): what the menus and icons didn't take
;----------------------------------------------------------------------
v_press         tst     mouseData
                bmi     vp_rel
                clrb                    ; the front one: some have a say first
                tst     wm_n,pcr
                lbeq    vp_old
                lbsr    z_at
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     vp_0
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
                lbsr    m_in
                bcc     vp_0
                lda     #$FF            ; (nor its release)
                sta     gr_h,pcr
                lda     W_FLAGS,y
                anda    #WF_PANEL|WF_STAY
                cmpa    #WF_PANEL
                bne     vp_rx
                clr     we_rec+WE_B,pcr
                lda     #WE_CLOSE
                lbsr    w_ev
                bcs     vp_rx
                lda     W_HND,y
                lbra    w_close
vp_0            clrb                    ; which window? The front one first
vp_1            cmpb    wm_n,pcr
                lbhs    vp_old          ; (the desk: the program's)
                pshs    b
                lbsr    z_at
                lda     W_STATE,y
                bita    #WSS_MIN
                bne     vp_2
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
vp_r1           lda     gr_h,pcr        ;   or in a window: the one that got
                beq     vp_old          ;   the press
                clr     gr_h,pcr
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
                clr     dbl,pcr         ; a second click, soon and in the same?
                ldd     <k_ticks
                subd    last_t,pcr
                cmpd    #DBLTICKS
                bhi     vph_1
                lda     W_HND,y
                cmpa    last_h,pcr
                bne     vph_1
                inc     dbl,pcr
vph_1           ldd     <k_ticks
                std     last_t,pcr
                lda     W_HND,y
                sta     last_h,pcr
                lbsr    w_front
                lda     dbl,pcr
                bne     vph_i
                lbsr    s_zone
                tsta
                bne     vp_s
vph_i           leax    W_IN,y
                bsr     m_in
                bcs     vph_t
                lda     W_HND,y         ; inside: the program's
                sta     gr_h,pcr
                lbsr    ev_mouse
                lda     dbl,pcr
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
                blt     vph_m
                clr     we_rec+WE_B,pcr ; the close box: may it?
                lda     #WE_CLOSE
                lbsr    w_ev
                lbcs    vp_rx
                lda     W_HND,y
                lbra    w_close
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
                leau    dr_box,pcr
                lbsr    r_copy
                lda     W_HND,y
                sta     dr_h,pcr
                lbra    dr_line

; dragging: the outline follows
v_drag          tst     dr_h,pcr
                lbeq    vd_x
                ldd     mouseXPos
                subd    dr_x,pcr
                std     dr_dx,pcr
                ldb     mouseYPos
                clra
                subd    dr_y,pcr
                std     dr_dy,pcr
                lda     dr_e,pcr
                bne     vd_s
                ldd     dr_box+R_T,pcr  ; not above the area,
                addd    dr_dy,pcr
                cmpd    #TOPROW
                bge     vd_1
                ldd     #TOPROW
                subd    dr_box+R_T,pcr
                std     dr_dy,pcr
vd_1            ldd     dr_dx,pcr
                bne     vd_2
                ldd     dr_dy,pcr
                beq     vd_x
vd_2            lbsr    dr_line         ; the old outline off
                leax    dr_box,pcr
                ldd     R_L,x
                addd    dr_dx,pcr
                std     R_L,x
                ldd     R_R,x
                addd    dr_dx,pcr
                std     R_R,x
                ldd     R_T,x
                addd    dr_dy,pcr
                std     R_T,x
                ldd     R_B,x
                addd    dr_dy,pcr
                std     R_B,x
vd_a            ldd     dr_x,pcr
                addd    dr_dx,pcr
                std     dr_x,pcr
                ldd     dr_y,pcr
                addd    dr_dy,pcr
                std     dr_y,pcr
                lbsr    dr_line
vd_x            rts
; sizing: only its edges, and not too small. dr_dx, dr_dy = how far they really
; go, so that the pointer meets the edge again where it left it
vd_s            lda     dr_h,pcr
                lbsr    w_find
                bcs     vd_x
                leax    dr_box,pcr
                leau    wm_n8,pcr
                lbsr    r_copy
                lda     dr_e,pcr
                bita    #E_R
                beq     vs_1
                ldd     R_L,x           ; the right edge: at least
                addd    W_MINW,y
                addd    #1
                std     sz_x,pcr
                ldd     R_R,x
                addd    dr_dx,pcr
                cmpd    sz_x,pcr
                bge     vs_0
                ldd     sz_x,pcr
vs_0            std     R_R,u
                subd    R_R,x
                bra     vs_3
vs_1            bita    #E_L
                beq     vs_2
                ldd     R_R,x           ; the left one: at most
                subd    W_MINW,y
                subd    #1
                std     sz_x,pcr
                ldd     R_L,x
                addd    dr_dx,pcr
                cmpd    sz_x,pcr
                ble     vs_4
                ldd     sz_x,pcr
vs_4            std     R_L,u
                subd    R_L,x
                bra     vs_3
vs_2            ldd     #0
vs_3            std     dr_dx,pcr
                lda     dr_e,pcr
                bita    #E_B
                beq     vs_6
                ldb     W_MINH,y        ; the lower one: at least
                clra
                addd    #TITLE
                addd    R_T,x
                std     sz_y,pcr
                ldd     R_B,x
                addd    dr_dy,pcr
                cmpd    sz_y,pcr
                bge     vs_5
                ldd     sz_y,pcr
vs_5            std     R_B,u
                subd    R_B,x
                bra     vs_7
vs_6            ldd     #0
vs_7            std     dr_dy,pcr
                bne     vs_8
                ldd     dr_dx,pcr
                lbeq    vd_x
vs_8            bsr     dr_line
                leax    wm_n8,pcr
                leau    dr_box,pcr
                lbsr    r_copy
                lbra    vd_a
; the outline, inverted: the same again takes it off
dr_line         leau    dc_sys,pcr
                DRAW    DR_INIT
                lda     #GXF_INVERT
                sta     GC_FUNC,u
                leax    wm_area,pcr
                lbsr    dc_box
                leax    dr_box,pcr
                leau    bx_w,pcr
                ldd     R_L,x
                std     BX_X,u
                ldd     R_T,x
                std     BX_Y,u
                ldd     R_R,x
                subd    R_L,x
                addd    #1
                std     BX_W,u
                ldd     R_B,x
                subd    R_T,x
                addd    #1
                std     BX_H,u
                tfr     u,x
                leau    dc_sys,pcr
                ldb     #1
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
                lbsr    r_copy
                tfr     u,x
                ldd     R_L,x           ; its inside
                addd    #1
                std     R_L,x
                ldd     R_R,x
                subd    #1
                std     R_R,x
                ldd     R_B,x
                subd    #1
                std     R_B,x
                ldd     R_T,x
                addd    #TITLE
                std     R_T,x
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

; the pointer moved: to the window that has the button, or the front one
; when the pointer is in it
v_move          tst     dr_h,pcr
                lbne    vd_x
                ldd     mouseXPos
                cmpd    mv_x,pcr
                bne     vv_1
                lda     mouseYPos
                cmpa    mv_y,pcr
                lbeq    vd_x
vv_1            ldd     mouseXPos
                std     mv_x,pcr
                lda     mouseYPos
                sta     mv_y,pcr
                lda     gr_h,pcr
                bne     vv_2
                tst     wm_n,pcr
                lbeq    vd_x
                clrb
                lbsr    z_at
                lda     W_STATE,y
                bita    #WSS_MIN
                lbne    vd_x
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
bx_x            fdb     0,-10,9,8       ; the close box and its X
x_seg           fdb     0,-8,0,-4,0,-8,0,-4
pt_t            fdb     8,-4            ; the title's base line

wm_op           fdb     0
wm_on           fcb     0
wm_quit         fcb     0
wm_n            fcb     0               ; how many, and their order from the front
wm_z            zmb     MAXW+2
old_main        fdb     0
old_press       fdb     0
wm_area         zmb     R_SIZE
wm_o            zmb     R_SIZE
wm_k            zmb     R_SIZE
wm_k2           zmb     R_SIZE
wm_d            zmb     R_SIZE
wm_n8           zmb     R_SIZE
wm_p            zmb     R_SIZE
rs_r            zmb     R_SIZE
rs_i            fcb     0
rg_n            fcb     0
rg_over         fcb     0
dk_flag         fcb     0
dk_dirty        zmb     R_SIZE
ws_v            fdb     0
ws_f            fcb     0
f_w             fdb     0
f_h             fdb     0
st_0            fdb     0
st_box          zmb     16
bx_w            zmb     BX_SIZE
we_rec          zmb     WE_LEN
was_f           fcb     0
wb_h            fcb     0               ; WM_BEGIN's window
sz_x            fdb     0
sz_y            fdb     0
sz_l            fdb     0
dr_e            fcb     0               ; the edges that move, 0 all
dr_h            fcb     0               ; dragging: the window,
dr_box          zmb     R_SIZE          ;   its outline,
dr_x            fdb     0               ;   the pointer at that
dr_y            fdb     0
dr_dx           fdb     0
dr_dy           fdb     0
gr_h            fcb     0               ; the window that got the press
dbl             fcb     0
last_t          fdb     0
last_h          fcb     0
mv_x            fdb     0
mv_y            fcb     0
dc_sys          zmb     GC_SIZE
dc_in           zmb     GC_SIZE
                fcb     0,0,0           ; (the module's CRC)
mod_end         equ     *
