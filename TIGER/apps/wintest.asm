; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; wintest.asm - "Window Test" (2026-12-29; on the test disk only): three
; windows that lie over one another. The counter counts clicks; "Shapes"
; draws lines to its size; "Dots" leaves a dot at each click. The last one
; closed: the deskTop. Keys: M minimizes the front window, R shows it again,
; P opens a panel (a click outside closes it), D a box that must be closed first.
;----------------------------------------------------------------------
                include "config.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "draw.inc"
                include "winlib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     0
mod_name        fcs     "Window Test"

app_start       leau    l_dots,pcr          ; the Draw Library before the Window
                DRAW    DR_INIT         ;   Manager: on a stock 64K both fit so.
                bcs     fail            ;   (l_dots is only borrowed here. This
                                        ;   program must stay within 3 pages)
                leax    w_shapes,pcr
                WM      WM_OPEN
                bcs     fail
                leax    w_dots,pcr
                WM      WM_OPEN
                bcs     fail
                leax    w_count,pcr
                WM      WM_OPEN
                bcs     fail
                jmp     MainLoop
fail            jsr     ErrorBox
                jmp     EnterDeskTop

; a key, for any window: X = the event
k_any           lda     WE_B,x
                ora     #$20
                cmpa    #'m'
                beq     k_min
                cmpa    #'r'
                beq     k_back
                cmpa    #'p'
                beq     k_panel
                cmpa    #'d'
                bne     k_x
                lda     WE_WIN,x        ; it belongs to this window
                sta     w_box+WN_OWNER,pcr
                leax    w_box,pcr
                bra     k_open
k_panel         leax    w_panel,pcr
k_open          WM      WM_OPEN
k_x             andcc   #$FE
                rts
k_min           lda     WE_WIN,x
                sta     last,pcr
                ldb     #WSET_STATE
                ldx     #WSV_MIN
                WM      WM_SET
                bra     k_x
k_back          lda     last,pcr
                ldb     #WSET_STATE
                ldx     #WSV_NORMAL
                WM      WM_SET
                bra     k_x

; the panel and the box
e_note          cmpa    #WE_DRAW
                bne     k_x
                ldu     WE_DC,x
                tfr     y,d             ; its text (WN_USER, an offset)
                leax    mod_start,pcr
                leax    d,x
                clrb
                leay    p_1,pcr
                DRAW    DR_TEXT
                rts

; the counter
e_count         cmpa    #WE_KEY
                lbeq    k_any
                cmpa    #WE_DRAW
                beq     c_draw
                cmpa    #WE_PRESS
                beq     c_add
                andcc   #$FE
                rts
c_add           ldd     count,pcr
                addd    #1
                std     count,pcr
                lda     WE_WIN,x
                clrb
                WM      WM_DIRTY
                rts
c_draw          ldu     WE_DC,x
                leax    t_click,pcr
                clrb
                leay    p_1,pcr
                DRAW    DR_TEXT
                ldx     count,pcr
                ldb     #SET_SUPRESS|SET_LEFTJUST
                leay    p_2,pcr
                DRAW    DR_NUMBER
                rts

; the shapes
e_shapes        cmpa    #WE_KEY
                lbeq    k_any
                cmpa    #WE_DRAW
                beq     s_draw
                andcc   #$FE
                rts
s_draw          ldu     WE_DC,x
                leax    l_star,pcr
                ldb     #5
                DRAW    DR_POLY
                leax    l_ring,pcr
                ldb     #1
                DRAW    DR_ARCS
                leax    l_fan,pcr
                ldb     #4
                DRAW    DR_SEGS
                leax    t_line,pcr
                clrb
                leay    p_3,pcr
                DRAW    DR_TEXT
                rts

; the dots
e_dots          cmpa    #WE_KEY
                lbeq    k_any
                cmpa    #WE_DRAW
                beq     d_draw
                cmpa    #WE_PRESS
                beq     d_add
                andcc   #$FE
                rts
d_add           ldb     n_dots,pcr
                cmpb    #8
                bhs     d_x
                inc     n_dots,pcr
                lda     #BX_SIZE
                mul
                leay    l_dots,pcr
                leay    d,y
                ldd     WE_X,x
                subd    #2
                std     BX_X,y
                ldd     WE_Y,x
                subd    #2
                std     BX_Y,y
                ldd     #5
                std     BX_W,y
                std     BX_H,y
                lda     WE_WIN,x        ; at once, if nothing is over it
                pshs    a,y
                WM      WM_BEGIN
                bcs     d_late
                tfr     x,u
                ldx     1,s
                ldb     #1
                DRAW    DR_FILL
                lda     ,s
                WM      WM_END
                puls    a,y,pc
d_late          puls    a,y
                clrb
                WM      WM_DIRTY
d_x             rts
d_draw          ldu     WE_DC,x
                leax    l_dots,pcr
                ldb     n_dots,pcr
                DRAW    DR_FILL
                rts

w_shapes        fcb     WN_LEN,WF_SIZE|WF_MIN
                fdb     16
                fcb     36,100
                fdb     120,0
                fcb     0,0
                fdb     t_shapes,0,e_shapes,0,0,WEM_KEY
w_dots          fcb     WN_LEN,WF_SIZE|WF_MIN
                fdb     100
                fcb     60,90
                fdb     120,0
                fcb     0,0
                fdb     t_dots,0,e_dots,0,0,WEM_PRESS|WEM_KEY
w_count         fcb     WN_LEN,WF_MIN
                fdb     60
                fcb     100,40
                fdb     90,0
                fcb     0,0
                fdb     t_count,0,e_count,0,0,WEM_PRESS|WEM_KEY
w_panel         fcb     WN_LEN,WF_PANEL
                fdb     120
                fcb     20,24
                fdb     120,0
                fcb     0,0
                fdb     0,0,e_note,t_panel,0,0
w_box           fcb     WN_LEN,WF_MODAL
                fdb     70
                fcb     80,26
                fdb     120,0
                fcb     0,0
                fdb     t_box,0,e_note,t_first,0,0
last            fcb     0
t_box           fcn     "Question"
t_panel         fcn     "Click outside of me"
t_first         fcn     "Close me first"
t_shapes        fcn     "Shapes"
t_dots          fcn     "Dots"
t_count         fcn     "Counter"
t_click         fcn     "Clicks:"
t_line          fcn     "Behind and in front"
p_1             fdb     8,16
p_2             fdb     48,16
p_3             fdb     6,94
l_star          fdb     30,6,48,54,4,24,56,24,12,54
l_ring          fdb     62,8,50,40
                fcb     0,0
l_fan           fdb     4,80,116,62,4,80,116,70,4,80,116,78,4,80,116,84
count           fdb     0
n_dots          fcb     0
l_dots          zmb     8*BX_SIZE
                fcb     0,0,0
mod_end         equ     *
