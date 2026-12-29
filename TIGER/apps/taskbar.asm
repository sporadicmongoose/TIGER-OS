; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; taskbar.asm - "Task Bar" (2026-12-29): turns the task bar on, or off if it is
; on. The bar is the piece from tb_bar to tb_end, copied into pages of the pool
; that are no program's: it stays when programs come and go. The main loop calls
; it (barVec, memmap.inc). Machines with extended RAM only: on a stock 64K a
; program with windows needs the pages.
;
; The bar shows while a program with windows is in front (the Window Manager is
; loaded): the emblem (the Task Manager, until the menu is there) and a button
; for each window. Black: the front one; no outline: minimized. A click: to the
; front, back from minimized, or minimized if it is in front (WF_MIN).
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
                include "winlib.inc"

ROWS            equ     13              ; the bar's rows, its line with them
FIRST           equ     14              ; the first button
WIDEST          equ     70

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     0
mod_name        fcs     "Task Bar"

app_start       ldx     barVec
                beq     as_on
                ldd     #0              ; off: its pages back
                std     barVec
                sta     barRows
                ldb     #TB_PAGES
                jsr     mm_rel
                bra     as_x
as_on           tst     mmuKind
                bne     as_ram
                leax    as_box,pcr
                stx     <r0
                jsr     DoDlgBox
                bra     as_x
as_ram
                ldb     #TB_PAGES
                jsr     mm_alloc
                bcc     as_1
                ldx     #NO_MEMORY
as_err          jsr     ErrorBox
as_x            jmp     EnterDeskTop
as_box          fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     as_t1
                fcb     DBTXTSTR,16,38
                fdb     as_t2
                fcb     OK,17,72
                fcb     0
as_t1           fcn     "The task bar needs more memory"
as_t2           fcn     "than the 64K of this computer."
as_1            pshs    x
                leau    tb_bar,pcr
                ldy     #tb_end-tb_bar
as_2            lda     ,u+
                sta     ,x+
                leay    -1,y
                bne     as_2
                lda     #ROWS
                sta     barRows
                puls    x
                stx     barVec
                bra     as_x

;----------------------------------------------------------------------
; the bar. A = 0: once a pass; 1: the button. Carry set: it was the bar's
;----------------------------------------------------------------------
tb_bar          tsta
                bne     tb_btn
                lda     <k_ticks+1      ; four times a second is enough
                suba    b_last,pcr
                cmpa    #15
                blo     tb_x
                lda     <k_ticks+1
                sta     b_last,pcr
                lbsr    b_hid
                bcc     tb_1
                clr     b_drawn,pcr     ; (drawn anew when it shows again)
                bra     tb_x
tb_1            lbsr    b_list          ; D = a sum over all that shows
                cmpd    b_sum,pcr
                bne     tb_2
                tst     b_drawn,pcr
                bne     tb_x
tb_2            std     b_sum,pcr
                lbsr    b_draw
                lda     #1
                sta     b_drawn,pcr
tb_x            andcc   #$FE
                rts

tb_btn          tst     <mouseData
                bpl     tb_prs
                lda     b_took,pcr      ; let go: ours if the press was
                beq     tb_x
                clr     b_took,pcr
                lbra    tb_mine
tb_prs          clr     b_took,pcr
                ldb     scrHeight
                subb    #ROWS
                cmpb    <mouseYPos
                bhi     tb_x
                lbsr    b_hid
                bcs     tb_x
                inc     b_took,pcr
                ldd     <mouseXPos
                subd    #FIRST-1
                bpl     tb_w
                inc     tmReq           ; the emblem
                bra     tb_mine
tb_w            pshs    d               ; which button?
                clra                    ; (none while a box must be answered)
                WM      WM_NEXT
                bcs     tb_no
                tsta
                beq     tb_all
                leax    b_ws,pcr
                WM      WM_GET
                lda     WS_FLAGS,x
                bita    #WF_MODAL
                beq     tb_all
                lda     WS_STATE,x
                bita    #WSS_MIN
                beq     tb_no
tb_all          puls    d
                leau    b_hnd,pcr
tb_f            tst     ,u
                beq     tb_mine
                subd    b_wide,pcr
                blt     tb_got
                leau    1,u
                bra     tb_f
tb_got          lda     ,u
                leax    b_ws,pcr
                WM      WM_GET
                bcs     tb_mine
                ldb     WS_STATE,x
                bitb    #WSS_MIN
                beq     tb_g1
                ldx     #WSV_NORMAL
                bra     tb_set
tb_g1           bitb    #WSS_FRONT
                beq     tb_g2
                ldb     WS_FLAGS,x
                bitb    #WF_MIN
                beq     tb_mine
                ldx     #WSV_MIN
                bra     tb_set
tb_g2           ldx     #WSV_FRONT
tb_set          ldb     #WSET_STATE
                WM      WM_SET
                lda     <k_ticks+1      ; to be seen at once
                suba    #15
                sta     b_last,pcr
tb_mine         orcc    #1
                rts
tb_no           puls    d
                bra     tb_mine

; carry set: the bar doesn't show now: no windows, or something lies over the
; screen that will put back what was under it
b_hid           lda     wm_desc
                inca
                beq     bh_y
                lda     da_h
                inca
                bne     bh_y
                lda     db_on
                ora     menuNumber
                bne     bh_y
                andcc   #$FE
                rts
bh_y            orcc    #1
                rts

; the windows with a button into b_hnd (0-ended), their number b_n
b_list          leau    b_hnd,pcr
                ldd     #0
                std     b_new,pcr
                clr     b_n,pcr
                lda     #1
bl_1            leax    b_ws,pcr
                WM      WM_GET
                bcs     bl_n
                ldb     WS_FLAGS,x
                bitb    #WF_PANEL|WF_NOTASK
                bne     bl_n
                sta     ,u+
                inc     b_n,pcr
                pshs    a
                ldb     WS_STATE,x      ; the sum: its handle, state and title
                andb    #WSS_MIN|WSS_FRONT
                leax    WS_TITLE,x
bl_2            pshs    b
                ldd     b_new,pcr
                aslb
                rola
                adcb    #0
                eorb    ,s+
                addb    ,s
                adca    #0
                std     b_new,pcr
                ldb     ,x+
                bne     bl_2
                puls    a
bl_n            inca
                cmpa    #16
                bls     bl_1
                clr     ,u
                ldd     b_new,pcr
                rts

; all of it
b_draw          leau    b_gc,pcr
                DRAW    DR_INIT
                lda     #15
                sta     GC_BG,u
                ldb     scrHeight
                subb    #ROWS
                clra
                std     GC_Y,u
                ldd     scrWidth
                leax    b_box,pcr
                std     BX_W,x
                std     BX_SIZE+BX_W,x
                ldb     #1
                DRAW    DR_CLEAR
                leax    BX_SIZE,x       ; its line
                ldb     #1
                DRAW    DR_FILL
                leax    b_logo,pcr
                leay    b_at,pcr
                ldd     #2
                std     ,y
                clrb
                DRAW    DR_TEXT
                tst     b_n,pcr
                lbeq    bd_x
                ldd     scrWidth        ; how wide: as many as there are, or
                subd    #FIRST+2        ;   the widest
                pshs    d
                ldx     #0
bd_1            leax    1,x             ; (a small number: subtracting does)
                ldb     b_n,pcr
                clra
                pshs    d
                ldd     2,s
                subd    ,s++
                std     ,s
                bpl     bd_1
                puls    d
                leax    -1,x
                cmpx    #WIDEST
                bls     bd_2
                ldx     #WIDEST
bd_2            stx     b_wide,pcr
                ldd     #FIRST
                std     b_x,pcr
                leay    b_hnd,pcr
bd_3            lda     ,y+
                beq     bd_x
                pshs    y
                bsr     b_one
                puls    y
                ldd     b_x,pcr
                addd    b_wide,pcr
                std     b_x,pcr
                bra     bd_3
bd_x            rts

; the button of window A at b_x
b_one           leax    b_ws,pcr
                WM      WM_GET
                bcs     bd_x
                clr     GC_FG,u
                lda     #15
                sta     GC_BG,u
                ldd     b_x,pcr
                std     GC_X,u
                ldd     b_wide,pcr      ; (two dots between them)
                subd    #3
                std     b_r,pcr         ; its last dot
                lda     b_ws+WS_STATE,pcr
                bita    #WSS_FRONT
                beq     bo_t
                leax    b_full,pcr
                ldd     b_r,pcr
                addd    #1
                std     BX_SIZE+BX_W,x
                subd    #2
                std     BX_W,x
                ldb     #2
                DRAW    DR_FILL
                lda     #15
                sta     GC_FG,u
                clr     GC_BG,u
bo_t            ldd     GC_R,u          ; its title, as much as fits
                pshs    d
                ldd     b_x,pcr
                addd    b_r,pcr
                subd    #2
                std     GC_R,u
                leax    b_ws+WS_TITLE,pcr
                leay    b_at,pcr
                ldd     #4
                std     ,y
                clrb
                DRAW    DR_TEXT
                puls    d
                std     GC_R,u
                lda     b_ws+WS_STATE,pcr
                bita    #WSS_FRONT|WSS_MIN
                bne     bo_x
                leax    b_segs,pcr      ; an outline without its corners,
                                        ;   after the text, which clears its rows
                ldd     b_r,pcr
                std     24,x            ; the right side
                std     28,x
                subd    #1
                std     4,x             ; above, below
                std     20,x
                ldb     #4
                DRAW    DR_SEGS
bo_x            rts

b_last          fcb     0
b_drawn         fcb     0
b_took          fcb     0
b_n             fcb     0
b_sum           fdb     0
b_new           fdb     0
b_wide          fdb     WIDEST
b_x             fdb     0
b_r             fdb     0
b_box           fdb     0,0,0,ROWS
                fdb     0,0,0,1
b_segs          fdb     1,2,0,2         ; above, left, below, right (b_one)
                fdb     0,3,0,10
                fdb     1,11,0,11
                fdb     0,3,0,10
b_full          fdb     1,2,0,10
                fdb     0,3,0,8
b_at            fdb     0,9
b_logo          fcb     127,0
b_hnd           zmb     17
b_gc            zmb     GC_SIZE
b_ws            zmb     WS_LEN
tb_end
TB_PAGES        equ     (tb_end-tb_bar+255)/256

                fcb     0,0,0           ; (the module's CRC)
mod_end         equ     *
