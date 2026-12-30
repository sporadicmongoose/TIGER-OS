; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fulltest.asm - "Full Test" (2026-12-30; on the test disk only): a square that
; moves, in a window or on the whole screen. The example for WM_FULL, on a
; Color Computer 2 and 3 alike: CTRL+ENTER (Color Computer 3) or CLEAR+ENTER,
; or F, goes there and back. And for a window's range: from 96 x 48 to 200 x 110.
;
; What a program needs: WEM_FULL among its window's events, and e_full below.
;----------------------------------------------------------------------
                include "config.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "displib.inc"
                include "draw.inc"
                include "winlib.inc"

SIDE            equ     24              ; the square, dots; it moves 4 at a time
STEP            equ     4

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     0
mod_name        fcs     "Full Test"

app_start       leax    main,pcr        ; before the first window: the Window
                stx     appMain         ;   Manager calls it after its own work
                leau    v_gc,pcr        ; (only borrowed here)
                DRAW    DR_INIT
                bcs     fail
                leax    w_rec,pcr
                WM      WM_OPEN
                bcs     fail
                sta     v_win,pcr
                ldd     #120            ; the room: the window's inside
                std     v_w,pcr
                lda     #64
                sta     v_h,pcr
                jmp     MainLoop
fail            jsr     ErrorBox
                jmp     EnterDeskTop

;----------------------------------------------------------------------
; what the window is told
;----------------------------------------------------------------------
event           cmpa    #WE_FULL
                beq     e_full
                cmpa    #WE_KEY
                beq     e_key
                cmpa    #WE_RESIZE
                beq     e_size
                cmpa    #WE_DRAW
                lbne    e_ok
                ldu     WE_DC,x
                leax    b_new,pcr
                ldb     #1
                DRAW    DR_FILL
e_ok            andcc   #$FE
                rts
e_key           lda     WE_B,x
                ora     #$20
                cmpa    #'f'
                lbne    e_ok
                lda     v_win,pcr       ; the same by a call, as from a menu
                ldb     #2
                WM      WM_FULL
                lbra    e_ok
e_size          ldd     WE_R,x
                addd    #1
                std     v_ww,pcr
                lda     WE_BOT,x
                inca
                sta     v_wh,pcr
                tst     v_full,pcr
                lbne    e_ok
                bra     e_win

; WE_FULL. B = 1: a mode this machine has, and its picture. Carry set: none
e_full          lda     WE_B,x
                beq     e_back
                ldd     #$2402          ; 320 x 225 in 16 colors: a Color Computer 3
                DM      DM_FULL
                bcc     ef_1
                ldd     #$0300          ; 128 x 192 in 4 colors: all
                DM      DM_FULL
                bcs     ef_x            ; (it stays a window)
ef_1            ldd     DMR_WIDTH,x
                std     v_w,pcr
                lda     DMR_LINES+1,x
                sta     v_h,pcr
                inc     v_full,pcr
                lbsr    start
                clr     <r2L            ; the whole screen in one color
                lda     v_h,pcr
                deca
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     v_w,pcr
                subd    #1
                std     <r4
                leax    p_back,pcr
                DM      DM_FILL
                andcc   #$FE
ef_x            rts
; B = 0: the GUI is back already
e_back          clr     v_full,pcr
e_win           ldd     v_ww,pcr
                std     v_w,pcr
                lda     v_wh,pcr
                sta     v_h,pcr
                lbsr    start
                lbra    e_ok
start           ldd     #0              ; from the corner
                std     b_new+BX_X,pcr
                std     b_new+BX_Y,pcr
                rts

;----------------------------------------------------------------------
; once a pass: every fourth 60th a step
;----------------------------------------------------------------------
main            lda     <k_ticks+1
                suba    v_last,pcr
                cmpa    #4
                blo     m_x
                adda    v_last,pcr
                sta     v_last,pcr
                leax    b_new,pcr
                leau    b_old,pcr
                ldd     ,x
                std     ,u
                ldd     2,x
                std     2,u
                ldd     v_w,pcr
                std     v_most,pcr
                leay    v_dx,pcr
                bsr     move
                clra
                ldb     v_h,pcr
                std     v_most,pcr
                leax    2,x
                leay    2,y
                bsr     move
                tst     v_full,pcr
                bne     m_full
                lda     v_win,pcr       ; in the window
                WM      WM_BEGIN
                bcs     m_dirty         ; (covered: the system draws what shows)
                tfr     x,u
                leax    b_old,pcr
                ldb     #1
                DRAW    DR_CLEAR
                leax    b_new,pcr
                ldb     #1
                DRAW    DR_FILL
                lda     v_win,pcr
                WM      WM_END
m_x             rts
m_dirty         lda     v_win,pcr
                clrb
                WM      WM_DIRTY
                rts
m_full          DM      DM_VSYNC        ; on the whole screen
                leay    b_old,pcr
                leax    p_back,pcr
                bsr     fill
                leay    b_new,pcr
                leax    p_ball,pcr
fill            ldd     BX_X,y
                std     <r3
                addd    #SIDE-1
                std     <r4
                lda     BX_Y+1,y
                sta     <r2L
                adda    #SIDE-1
                sta     <r2H
                DM      DM_FILL
                rts
; X = a place, Y = its step, v_most = the room: the next place. X, Y kept
move            ldd     ,x
                addd    ,y
                bmi     mo_t
                std     ,x
                addd    #SIDE
                cmpd    v_most,pcr
                bls     mo_x
                ldd     ,x              ; (out at the far edge: back)
                subd    ,y
                std     ,x
                ldd     #-STEP
                bra     mo_s
mo_t            ldd     #STEP
mo_s            std     ,y
mo_x            rts

w_rec           fcb     WN_LEN2,WF_SIZE|WF_MIN
                fdb     60
                fcb     50,64
                fdb     120,96
                fcb     48,0
                fdb     t_title,0,event,0,0,WEM_KEY|WEM_FULL
                fdb     200             ; its largest size
                fcb     110,0
t_title         fcn     "Full Test"
p_back          fcb     $55,$55,$55,$55,$55,$55,$55,$55
p_ball          fcb     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
v_win           fcb     0
v_full          fcb     0
v_last          fcb     0
v_w             fdb     0               ; the room now
v_h             fcb     0
v_ww            fdb     120             ; the window's
v_wh            fcb     64
v_most          fdb     0
v_dx            fdb     STEP,STEP       ; (and v_dy)
b_old           fdb     0,0,SIDE,SIDE
b_new           fdb     0,0,SIDE,SIDE
v_gc            zmb     GC_SIZE
mod_end         equ     *
