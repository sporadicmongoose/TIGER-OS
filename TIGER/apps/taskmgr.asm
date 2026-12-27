; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; taskmgr.asm - the Task Manager (0.725; 2026-12-27: to the Look Book's
; drawings, art/look_users.py taskmgr_*). A desk accessory over whatever
; runs, the whole screen, four pages chosen by the buttons at the top:
;   Tasks        what is in memory and running: its name, level, size and
;                state; "Switch to" and "End task" for the row chosen
;   Performance  the CPU, memory and swap over the last minute: a line with
;                a light grey under it over a dotted grid; "Pause"
;   Devices      the I/O manager's device table; the row chosen: its size
;                as set and its flags, at the foot
;   Modules      the managers, each with its parts on a tree
; It samples once a second (appMain, on the clock's second) and draws only
; the graphs' columns that moved. A page longer than the window scrolls.
;
; End task: a background task ends by the Scheduler's Kill. The program ends
; as by SHIFT+CLEAR+BREAK twice (vidQuit: the next frame's interrupt goes to
; the Kernal's vid_exit, which gives this accessory's pages and the
; program's back and starts the deskTop), its own tasks ended first, as
; their code goes with it. Both ask before. TIGER's own parts can't be ended.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "drvif.inc"
                include "devtab.inc"
                include "tmsyms.inc"
                include "iolib.inc"

WT              equ     0               ; the window: the whole screen
WB              equ     190             ;   (its shadow to 191, 255)
WL              equ     0
WR              equ     254
TBT             equ     14              ; the page buttons' rows
TBB             equ     25
PT              equ     28              ; the line over the page
FY              equ     172             ; the line over the foot
LR              equ     WR-8            ; the lists' right edge (the scroll
                                        ;   bar's line is at WR-7)
ROW0            equ     49              ; the first row's baseline
RH              equ     11              ; a row's height
ROWS            equ     11              ; rows showing
FB              equ     FY+12           ; the foot's baseline
BT              equ     FY+3            ; the foot's buttons: top, bottom,
BB              equ     FY+15
B1L             equ     132             ;   the left one, the right one
B1R             equ     188
B2L             equ     192
B2R             equ     248
NPAGES          equ     4
HN              equ     60              ; samples kept: a minute
MAXI            equ     32              ; rows a page may have
KD_PRG          equ     1               ; a row's kind: the program,
KD_DESK         equ     2               ;   the deskTop, running
KD_DEV          equ     3               ;   a device
KD_TASK         equ     $80             ;   a background task (+ its number)
MD_H            equ     0               ; (kernal/modstub.asm's descriptor)
SC_LIST         equ     4               ; Sched's functions
SC_KILL         equ     5
TR_STATE        equ     0               ; a task's entry (drivers/sched.asm)
TR_LEVEL        equ     1
TR_NAME         equ     2

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     16
mod_name        fcs     "Task Manager"

; "TW": the window TIGER keeps while it is open: the whole screen
                fcc     "TW"
                fcb     191,0
                fdb     0,255

da_start        leax    hc,pcr          ; no samples yet
                ldb     #HN*4
                lda     #$FF
ds_l            sta     ,x+
                decb
                bne     ds_l
                lbsr    cpu_take        ; (what was counted before: gone)
                lbsr    sample
                lda     #WT
                sta     <r2L
                lda     #WB
                sta     <r2H
                ldd     #WL
                std     <r3
                ldd     #WR
                std     <r4
                leax    s_title,pcr
                UI      UI_WIN
                lda     #PT             ; the scroll bar: between the lines
                sta     ui_rec+UR_PGT,pcr
                lda     #FY
                sta     ui_rec+UR_PGB,pcr
                lda     #ROWS-1
                sta     ui_rec+UR_PGD,pcr
                clra
                lbsr    go_page
                lda     seconds
                sta     lastsec,pcr
                leax    tick,pcr
                stx     appMain
                leax    click,pcr
                stx     otherPressVec
                rts

;----------------------------------------------------------------------
; once a second: a sample, the graphs; the Tasks page again if a task
; started, slept or ended. The graphs' second is drawn a step a pass of the
; main loop (a column, a figure): a press as short as a tenth of a second
; must not fall between two passes
;----------------------------------------------------------------------
tick            lda     seconds
                cmpa    lastsec,pcr
                beq     tk_st
                sta     lastsec,pcr
                tst     paused,pcr
                bne     tk_x
                lbsr    sample
                lda     page,pcr
                beq     tk_t
                deca
                bne     tk_x
                clr     step,pcr
tk_x            rts
tk_st           lda     step,pcr
                cmpa    #PSTEPS
                bhs     tk_x
                inc     step,pcr
                lbra    pf_step
tk_t            lbsr    t_sig
                cmpa    sig,pcr
                beq     tk_x
                lbra    pg_draw

; t_sig: A = the tasks' states in one byte
t_sig           clr     tsum,pcr
                lda     #SC_LIST
                jsr     Sched
                bcs     ts_x
                sta     tsz,pcr
ts_l            lda     tsum,pcr
                lsla
                adca    ,x
                sta     tsum,pcr
                lda     tsz,pcr
                leax    a,x
                decb
                bne     ts_l
ts_x            lda     tsum,pcr
                rts

;----------------------------------------------------------------------
; a press: the close box, a page's button, the scroll bar, a row, the foot
;----------------------------------------------------------------------
click           tst     <mouseData      ; (a release: the scroll bar's thumb)
                bmi     ck_sb
                UI      UI_INCLOSE
                lbcs    quit
                lda     <mouseYPos
                cmpa    #TBT
                lblo    ck_x
                cmpa    #TBB
                bhi     ck_1
                ldb     <mouseXPos+1    ; the page's button
                leax    tabx,pcr
                clra
ck_t            cmpb    ,x
                lblo    ck_x
                cmpb    1,x
                bls     ck_tp
                leax    2,x
                inca
                cmpa    #NPAGES
                blo     ck_t
                rts
ck_tp           cmpa    page,pcr
                lbeq    ck_x
                lbra    go_page
ck_1            cmpa    #FY
                lbhi    ck_foot
                ldb     page,pcr
                cmpb    #1
                beq     ck_pf
ck_sb           lda     page,pcr        ; the scroll bar
                cmpa    #1
                lbeq    ck_x
                ldb     cnt,pcr         ; (none on a short page)
                subb    #ROWS
                bls     ck_row
                pshs    b
                UI      UI_PGHIT
                puls    b
                pshs    b               ; (a place it has: with no room for
                cmpa    ,s+             ;   the UI Library, A is anything)
                bhi     ck_row
                cmpa    top,pcr
                lbeq    ck_x
                sta     top,pcr
                lbra    pg_draw
ck_row          tst     <mouseData
                lbmi    ck_x
                lda     page,pcr        ; a row (Tasks, Devices)
                bita    #1
                bne     ck_x
                ldd     <mouseXPos
                cmpd    #LR
                bhi     ck_x
                lda     <mouseYPos
                suba    #ROW0-8
                blo     ck_x
                ldb     top,pcr
ck_r            suba    #RH
                blo     ck_r1
                incb
                bra     ck_r
ck_r1           cmpb    cnt,pcr
                bhs     ck_x
                cmpb    sel,pcr
                beq     ck_x
                pshs    b
                bsr     inv_sel         ; the old one back, the new one
                puls    b
                stb     sel,pcr
                bsr     inv_sel
                lbra    foot
ck_pf           cmpa    #42             ; "Kernal time"
                bhi     ck_x
                ldd     <mouseXPos
                cmpd    #40
                blo     ck_x
                cmpd    #120
                bhi     ck_x
                com     ktime,pcr
                lbra    pg_draw
ck_foot         cmpa    #BT
                blo     ck_x
                cmpa    #BB
                bhi     ck_x
                ldd     <mouseXPos
                cmpd    #B2R
                bhi     ck_x
                cmpd    #B2L
                bhs     ck_b2
                cmpd    #B1L
                blo     ck_x
                cmpd    #B1R
                bhi     ck_x
                tst     page,pcr        ; "Switch to": back to what runs
                bne     ck_x
                lbsr    sel_kind
                beq     ck_x
                cmpa    #KD_DESK
                bls     quit
ck_x            rts
ck_b2           lda     page,pcr
                lbeq    end_task
                deca
                bne     ck_x
                com     paused,pcr      ; "Pause", "Resume"
                bne     ck_pz
                lbsr    cpu_take        ; (what was counted meanwhile: gone)
ck_pz           lbra    foot
quit            jmp     RstrAppl

; sel_kind: A = the chosen row's kind (Z: none)
sel_kind        clra
                ldb     sel,pcr
                bmi     sk_x
                leax    kinds,pcr
                lda     b,x
sk_x            tsta
                rts

; inv_sel: the chosen row reversed, if it shows
inv_sel         lda     sel,pcr
                bmi     sk_x
                suba    top,pcr
                blo     sk_x
                cmpa    #ROWS
                bhs     sk_x
                ldb     #RH
                mul
                addb    #ROW0-8
                stb     <r2L
                addb    #RH-1
                stb     <r2H
                ldd     #WL+1
                std     <r3
                ldd     #LR
                std     <r4
                jmp     InvertRectangle

;----------------------------------------------------------------------
; End task
;----------------------------------------------------------------------
end_task        lbsr    sel_kind
                bmi     et_task
                cmpa    #KD_PRG
                bne     sk_x
                leax    pname,pcr
                lbsr    et_ask
                bne     sk_x
                lda     #SC_LIST        ; its own tasks end with it
                jsr     Sched
                bcs     et_go
                sta     tsz,pcr
                stb     tn,pcr
                clr     ti,pcr
et_l            stx     tt,pcr
                lda     TR_STATE,x
                beq     et_n
                lda     TR_LEVEL,x      ; (a program's level, or its name is
                cmpa    #2              ;   in the program's pages)
                beq     et_k
                lda     app_h
                cmpa    #32
                bhs     et_n
                ldu     #HANDLE_TAB
                lsla
                lsla
                leau    a,u
                lda     TR_NAME,x
                suba    ,u              ; (MM_H_PAGE)
                blo     et_n
                cmpa    1,u             ; (MM_H_COUNT)
                bhs     et_n
et_k            ldb     ti,pcr
                lda     #SC_KILL
                jsr     Sched
et_n            ldx     tt,pcr
                lda     tsz,pcr
                leax    a,x
                inc     ti,pcr
                dec     tn,pcr
                bne     et_l
et_go           inc     vidQuit         ; the next frame: vid_exit
                andcc   #~CC_I
et_w            bra     et_w
et_task         anda    #$7F
                sta     ti,pcr
                lbsr    task_at         ; X = its entry
                ldx     TR_NAME,x
                bsr     et_ask
                bne     et_x
                ldb     ti,pcr
                lda     #SC_KILL
                jsr     Sched
                lda     #$FF
                sta     sel,pcr
                lbra    pg_draw
et_x            rts
; et_ask: X = a name: End it? Z set: yes
et_ask          stx     <a2
                leax    dlg_end,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                rts
; task_at: A = a task's number -> X = its entry
task_at         sta     tn,pcr
                lda     #SC_LIST
                jsr     Sched
                ldb     tn,pcr
                mul
                leax    d,x
                rts

dlg_end         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_end1
                fcb     DBVARSTR,16,36
                fcb     a2
                fcb     DBTXTSTR,16,54
                fdb     s_end2
                fcb     YES,1,72
                fcb     NO,17,72
                fcb     0

;----------------------------------------------------------------------
; a page: A = which
;----------------------------------------------------------------------
go_page         sta     page,pcr
                clr     top,pcr
                lda     #$FE            ; (Tasks: the program, once found)
                sta     sel,pcr
                bsr     tabs
                lbra    pg_draw

; the pages' buttons, the one shown reversed; where each is, for click
tabs            clra
                jsr     SetPattern
                lda     #TBT-2
                sta     <r2L
                lda     #FY-1           ; (and all of the old page)
                sta     <r2H
                lbsr    r_inside
                jsr     Rectangle
                lda     #PT
                lbsr    rule
                clr     gi,pcr
                lda     #4
                sta     gx,pcr
                leax    s_tabs,pcr
tb_l            stx     gp,pcr
                clr     <currentMode
                lbsr    twidth          ; D = its width
                addb    #10
                addb    gx,pcr
                leau    tabx,pcr
                lda     gi,pcr
                lsla
                leau    a,u
                lda     gx,pcr
                std     ,u
                pshs    b
                clra
                std     <r4
                ldb     gx,pcr
                std     <r3
                lda     #TBT
                sta     <r2L
                lda     #TBB
                sta     <r2H
                clrb
                ldx     gp,pcr
                UI      UI_LBTN
                lda     gi,pcr
                cmpa    page,pcr
                bne     tb_n
                bsr     tb_inv
tb_n            puls    a
                adda    #2
                sta     gx,pcr
                ldx     gp,pcr
tb_s            lda     ,x+
                bne     tb_s
                inc     gi,pcr
                lda     gi,pcr
                cmpa    #NPAGES
                blo     tb_l
                rts

; tb_inv: the button gi solid black, its name white: reversed row by row to
; its corners' shape (top, bottom, how far in from its sides)
tb_inv          leau    tb_shp,pcr
ti_l            lda     ,u
                beq     ti_x
                sta     <r2L
                lda     1,u
                sta     <r2H
                leax    tabx,pcr
                lda     gi,pcr
                lsla
                leax    a,x
                clra
                ldb     ,x
                addb    2,u
                std     <r3
                ldb     1,x
                subb    2,u
                std     <r4
                leau    3,u
                pshs    u
                jsr     InvertRectangle
                puls    u
                bra     ti_l
ti_x            rts
tb_shp          fcb     TBT+1,TBT+1,3
                fcb     TBT+2,TBT+2,2
                fcb     TBT+3,TBB-3,1
                fcb     TBB-2,TBB-2,2
                fcb     TBB-1,TBB-1,3
                fcb     0

pg_draw         lda     #PSTEPS         ; (all of it is drawn: no steps left)
                sta     step,pcr
                clra                    ; the page's area white
                jsr     SetPattern
                lda     #PT+1
                sta     <r2L
                lda     #FY-1
                sta     <r2H
                bsr     r_inside
                lda     page,pcr
                cmpa    #1
                beq     pd_all
                ldd     #LR             ; (a list: up to the scroll bar)
                std     <r4
pd_all          jsr     Rectangle
                clr     cnt,pcr
                lda     #FY
                lbsr    rule
                lda     page,pcr
                cmpa    #1
                lbeq    pg_perf
                tsta
                bne     pd_1
                lbsr    pg_task
                bra     pd_l
pd_1            cmpa    #2
                bne     pd_2
                lbsr    pg_dev
                bra     pd_l
pd_2            lbsr    pg_mod
pd_l            clr     <currentMode
                ldb     cnt,pcr
                cmpb    sel,pcr         ; (the row chosen is gone: none)
                bhi     pd_l1
                lda     #$FF
                sta     sel,pcr
pd_l1                                   ; the scroll bar, if it's longer
                subb    #ROWS
                bhs     pd_sb
                clrb
pd_sb           lda     top,pcr
                UI      UI_PAGER
                lbsr    inv_sel
                bra     foot

r_inside        ldd     #WL+1           ; r3, r4: inside the window
                std     <r3
                ldd     #WR-1
                std     <r4
                rts

;----------------------------------------------------------------------
; the foot: a line of text, the page's buttons
;----------------------------------------------------------------------
foot            clr     <currentMode
                clra
                jsr     SetPattern
                lda     #FY+1
                sta     <r2L
                lda     #WB-2
                sta     <r2H
                bsr     r_inside
                ldd     #WL+3           ; (clear of the round corners)
                std     <r3
                ldd     #WR-3
                std     <r4
                jsr     Rectangle
                lda     #FB
                sta     row,pcr
                lda     page,pcr
                beq     ft_task
                deca
                beq     ft_perf
                deca
                lbeq    ft_dev
                ldd     #5              ; Modules: how many
                std     <r11
                ldb     mgrs,pcr
                clra
                lbsr    putn
                leax    f_mgrs,pcr
                lbsr    putsh
                ldb     parts,pcr
                clra
                lbsr    putn
                leax    f_parts,pcr
                lbra    putsh
ft_task         ldd     #5              ; Tasks: memory; the buttons
                std     <r11
                ldd     freep,pcr
                lbsr    kb_here
                leax    f_of,pcr
                lbsr    putsh
                ldd     totp,pcr
                lbsr    kb_here
                leax    f_free,pcr
                lbsr    putsh
                lbsr    sel_kind        ; (dotted: not to be had)
                ldb     #2
                tsta
                beq     ftt_1
                cmpa    #KD_DESK
                bhi     ftt_1
                clrb
ftt_1           leax    s_switch,pcr
                bsr     f_b1
                lbsr    sel_kind
                bmi     ftt_2
                cmpa    #KD_PRG
                beq     ftt_2
                ldb     #2
                bra     ftt_3
ftt_2           clrb
ftt_3           leax    s_endt,pcr
                bra     f_b2
ft_perf         leax    s_6809,pcr      ; Performance: the processor
                ldd     #$FFFF
                fcb     $10,$43         ; COMD (6309) / COMA (6809)
                tstb
                bne     ftp_c
                leax    s_6309,pcr
ftp_c           ldd     #5
                lbsr    puts
                leax    f_xram,pcr
                lbsr    putsh
                ldb     moohN
                clra
                lbsr    putn
                leax    s_pause,pcr
                tst     paused,pcr
                beq     ftp_p
                leax    s_resum,pcr
ftp_p           clrb
; f_b1, f_b2: X = a label, B as UI_LBTN's: the foot's left, right button
f_b2            pshs    b
                ldd     #B2L
                std     <r3
                ldd     #B2R
                bra     f_b
f_b1            pshs    b
                ldd     #B1L
                std     <r3
                ldd     #B1R
f_b             std     <r4
                lda     #BT
                sta     <r2L
                lda     #BB
                sta     <r2H
                puls    b
                UI      UI_LBTN
                rts
ft_dev          lbsr    sel_kind        ; Devices: the row's size, its flags
                cmpa    #KD_DEV
                bne     ftd_x
                ldb     sel,pcr
                lda     #3
                mul
                leax    dinf,pcr
                leax    b,x
                stx     gp,pcr
                ldd     #5
                std     <r11
                lda     1,x
                beq     ftd_f
                tfr     a,b
                clra
                lbsr    putn
                leax    f_trk,pcr
                lbsr    putsh
                ldx     gp,pcr
                ldb     2,x
                clra
                lbsr    putn
                leax    f_sides,pcr
                lbsr    putsh
ftd_f           leax    fl_sys,pcr
                lda     #DF_SYS
                bsr     ftd_fl
                leax    fl_rem,pcr
                lda     #DF_REM
                bsr     ftd_fl
                leax    fl_swp,pcr
                lda     #DF_SWAP
ftd_fl          ldu     gp,pcr          ; X = a flag's word, A = its bit:
                bita    ,u              ;   written after the last, if set
                beq     ftd_x
                lbra    putsh
ftd_x           rts

;----------------------------------------------------------------------
; the lists: heads, a row
;----------------------------------------------------------------------
; heads: X = the columns: x, name (0-ended) ..., x = 0: the end: bold on
; a grey strip, a halo round the letters
heads           lda     #PT+1
                lbra    halo

; item: A = its kind: the next row begins (row: its baseline; 255, which
; puts and putn skip, when it is scrolled out)
item            ldb     cnt,pcr
                leau    kinds,pcr
                sta     b,u
                inc     cnt,pcr
                subb    top,pcr
                blo     it_h
                cmpb    #ROWS
                bhs     it_h
                lda     #RH
                mul
                addb    #ROW0
                stb     row,pcr
                rts
it_h            lda     #255
                sta     row,pcr
                rts

; size: D = pages: "nK" (a quarter K a page; 0: "-"), right-aligned
size            cmpd    #0
                beq     sz_0
                addd    #3
                lsra
                rorb
                lsra
                rorb
                std     <r0
                ldb     szx,pcr
                clra
                std     <r11
                lda     row,pcr
                cmpa    #FY-1
                bhi     sz_x
                sta     <r1H
                lda     #$40+18         ; (18 wide, no zeros in front)
                jsr     PutDecimal
                leax    s_k,pcr
                lbra    putsh
sz_0            ldb     szx,pcr
                addb    #19
                clra
                leax    s_dash,pcr
                lbra    puts
sz_x            rts

; state: X = a state's word
state           ldd     #196
                lbra    puts

; d_row: X = a module's descriptor, Y = its name, U = its level (0: none):
; a row if it is loaded, or always for the Modules page (U = 0)
d_row           stx     dvp,pcr
                sty     gp,pcr
                stu     gq,pcr
                bne     dr_t
                bsr     part            ; (Modules: a part on its tree)
                bra     dr_s
dr_t            lda     MD_H,x
                cmpa    #$FF
                beq     sz_x
                clra
                lbsr    item
                ldx     gp,pcr
                ldd     #5
                lbsr    puts
                ldx     gq,pcr
                ldd     #100
                lbsr    puts
dr_s            ldx     dvp,pcr
                lda     MD_H,x
                cmpa    #$FF
                bne     dr_1
                ldd     #0
                lbsr    size
                leax    s_disk,pcr
                bra     state
dr_1            cmpa    #$A0            ; in a block of extended RAM
                blo     dr_2
                ldd     #0
                lbsr    size
                leax    s_xram,pcr
                bra     state
dr_2            lbsr    hpages
                lbsr    size
                leax    s_load,pcr
                bra     state

; part: gp = a part's name: its row, on the tree
part            inc     parts,pcr
                clra
                lbsr    item
                ldd     #16
                ldx     gp,pcr
                lbsr    puts
                lda     row,pcr
                cmpa    #FY-1
                lbhi    sz_x
                suba    #4              ; its branch: down, then across
                sta     <r11L
                sta     <r3H
                suba    #RH-1           ; (from the branch above; under a
                tst     fst,pcr         ;   manager, clear of its name)
                beq     pr_v
                adda    #5
pr_v            sta     <r3L
                clr     fst,pcr
                ldd     #8
                std     <r4
                lda     #$FF
                jsr     VerticalLine
                ldd     #8
                std     <r3
                ldd     #12
                std     <r4
                lda     #$FF
                jmp     HorizontalLine

; mgr: X = a manager's name: its row, bold
mgr             stx     gp,pcr
                lda     #1
                sta     fst,pcr
                inc     mgrs,pcr
                clra
                lbsr    item
                lda     #SET_BOLD
                sta     <currentMode
                ldx     gp,pcr
                ldd     #5
                lbsr    puts
                clr     <currentMode
                ldd     #0
                lbsr    size
                leax    s_run,pcr
                lbra    state

;----------------------------------------------------------------------
; Tasks
;----------------------------------------------------------------------
pg_task         lbsr    t_sig
                sta     sig,pcr
                leax    h_task,pcr
                lbsr    heads
                lda     #152
                sta     szx,pcr
                clra                    ; the Kernal
                lbsr    item
                leax    s_kern,pcr
                leay    s_kern,pcr
                lbsr    nm_lv
                ldd     #(KERNAL_END-MM_BASE)/256
                lbsr    size
                leax    s_run,pcr
                lbsr    state
                ldd     bv_rd           ; the I/O Manager (no size kept)
                cmpd    #rd_raw
                beq     pt_io
                clra
                lbsr    item
                leax    m_io,pcr
                leay    s_kern,pcr
                lbsr    nm_lv
                ldd     #0
                lbsr    size
                leax    s_load,pcr
                lbsr    state
pt_io           lda     app_h           ; is a program running under this?
                cmpa    #$FF
                beq     pt_dk
                cmpa    dt_h
                beq     pt_dk
                clra                    ; the deskTop: put aside
                lbsr    item
                lbsr    desk_nm
                lda     dt_h
                lbsr    hpages
                pshs    d
                lbsr    size
                puls    d
                leax    s_wait,pcr
                cmpd    #0
                bne     pt_d1
                leax    s_disk,pcr
pt_d1           lbsr    state
                lbsr    pt_ui
                lda     cnt,pcr         ; the program: chosen at first
                ldb     sel,pcr
                cmpb    #$FE
                bne     pt_p
                sta     sel,pcr
pt_p            lda     #KD_PRG
                lbsr    item
                lda     app_h           ; its module: at its first page
                ldx     #0
                cmpa    #32
                bhs     pt_b
                ldx     #HANDLE_TAB
                lsla
                lsla
                lda     a,x             ; (MM_H_PAGE)
                clrb
                tfr     d,x
pt_b            lbsr    modname         ; pname
                leay    l_prog,pcr
                lbsr    nm_lv
                lda     app_h
                lbsr    hpages
                bra     pt_e
pt_dk           lda     #KD_DESK        ; the deskTop is what runs
                lbsr    item
                lbsr    desk_nm
                lda     dt_h
                lbsr    hpages
                pshs    d
                lbsr    size
                puls    d
                leax    s_run,pcr       ; (on 64K, out while this is open)
                cmpd    #0
                bne     pt_d2
                leax    s_disk,pcr
pt_d2           lbsr    state
                lbsr    pt_ui
                bra     pt_tm
pt_e            lbsr    size
                leax    s_run,pcr
                lbsr    state
pt_tm           clra                    ; this accessory
                lbsr    item
                leax    s_title,pcr
                leay    l_acc,pcr
                lbsr    nm_lv
                lda     da_h
                lbsr    hpages
                lbsr    size
                leax    s_run,pcr
                lbsr    state
                lda     #SC_LIST        ; the Scheduler's tasks
                jsr     Sched
                bcs     pt_y
                stx     tt,pcr
                stb     tn,pcr
                sta     tsz,pcr
                clr     ti,pcr
pt_t            ldx     tt,pcr
                lda     TR_STATE,x      ; (0: free)
                beq     pt_tn
                lda     ti,pcr
                ora     #KD_TASK
                lbsr    item
                ldx     tt,pcr
                ldx     TR_NAME,x
                leay    l_back,pcr
                lbsr    nm_lv
                ldd     #1              ; (its stack's page)
                lbsr    size
                ldx     tt,pcr
                lda     TR_STATE,x
                leax    s_run,pcr       ; 1 ready, 2 asleep
                cmpa    #1
                beq     pt_ts
                leax    s_slp,pcr
pt_ts           lbsr    state
pt_tn           ldx     tt,pcr
                lda     tsz,pcr
                leax    a,x
                stx     tt,pcr
                inc     ti,pcr
                dec     tn,pcr
                bne     pt_t
pt_y            leau    s_kern,pcr      ; the rest of TIGER's own, as loaded
                ldx     #io_desc
                leay    p_iol,pcr
                lbsr    d_row
                leau    s_kern,pcr
                ldx     #vm_desc
                leay    p_vm,pcr
                lbsr    d_row
                leau    l_back,pcr
                ldx     #sn_desc
                leay    m_snd,pcr
                lbsr    d_row
                leau    l_gui,pcr
                ldx     #fn_desc
                leay    p_font,pcr
                lbsr    d_row
                leau    l_gui,pcr
                ldx     #tk_desc
                leay    p_tk,pcr
                lbsr    d_row
                leau    s_kern,pcr
                ldx     #ft_desc
                leay    p_ft,pcr
                lbra    d_row
pt_ui           leau    l_gui,pcr
                ldx     #ui_desc
                leay    m_ui,pcr
                lbra    d_row
desk_nm         leax    s_dtop,pcr
                leay    l_gui,pcr
; nm_lv: X = a name, Y = a level
nm_lv           pshs    y
                ldd     #5
                lbsr    puts
                puls    x
                ldd     #100
                lbra    puts

;----------------------------------------------------------------------
; Devices: each by its name, what it is, the volume in it, read now (the
; I/O Library's IO_DEVINFO: its first sector)
;----------------------------------------------------------------------
pg_dev          leax    h_dev,pcr
                lbsr    heads
                lda     sel,pcr         ; (the first one, at first)
                cmpa    #$FE
                bne     pdv_0
                clr     sel,pcr
pdv_0           lda     devTab
                lbeq    pdv_no
                clrb
                tfr     d,x
                ldd     DTH_MAGIC,x
                cmpd    #$5444
                lbne    pdv_no
                clr     gi,pcr
pdv_l           lda     gi,pcr          ; each device in use
                IO      IO_DEVLIST
                lbcs    pdv_x
                sta     gi,pcr
                leau    vbuf,pcr        ; (0.734) its volume's name copied
                stu     dvp,pcr         ;   here (on a MOOH or Color Computer
                IO      IO_DEVINFO      ;   3, Y's memory is gone after)
                lbcs    pdv_n
                stx     gp,pcr
                lda     cnt,pcr         ; what the foot shows of it
                ldb     #3
                mul
                leau    dinf,pcr
                leau    b,u
                lda     DE_FLAGS,x
                sta     ,u
                clr     1,u
                lda     DE_KIND,x
                cmpa    #DK_DISK
                bne     pdv_i
                lda     DE_TRK,x
                sta     1,u
                lda     DE_SIDES,x
                sta     2,u
pdv_i           lda     #KD_DEV
                lbsr    item
                lda     #SET_BOLD       ; "FD0:"
                sta     <currentMode
                ldx     gp,pcr
                leax    DE_SNAME,x
                ldd     #5
                lbsr    puts
                leax    s_colon,pcr
                lbsr    putsh
                clr     <currentMode
                ldx     gp,pcr
                lda     DE_KIND,x       ; (not a disk: the printer)
                cmpa    #DK_DISK
                beq     pdv_dk
                leax    k_prn,pcr
                ldd     #44
                lbsr    puts
                leax    s_idle,pcr
                bra     pdv_s
pdv_dk          ldb     DE_DRV,x        ; its driver's kind
                cmpb    #DVK_PSG
                bls     pdv_k
                ldb     #DVK_PSG+1
pdv_k           lslb
                leax    dkinds,pcr
                ldd     b,x
                leax    mod_start,pcr
                leax    d,x
                ldd     #44
                lbsr    puts
                ldx     gp,pcr          ; the volume
                lda     DE_FLAGS,x
                bita    #DF_MEDIA
                bne     pdv_v
                leax    s_empty,pcr
                bra     pdv_s
pdv_v           ldx     dvp,pcr
                tst     ,x
                bne     pdv_w
                leax    s_other,pcr     ; (a disk, not TIGER's)
pdv_w           ldd     #124
                lbsr    puts
                leax    s_ready,pcr
pdv_s           lbsr    state
pdv_n           inc     gi,pcr
                lda     gi,pcr
                cmpa    #DEV_MAX
                lblo    pdv_l
pdv_x           rts
pdv_no          clra
                lbsr    item
                leax    s_notab,pcr
                ldd     #5
                lbra    puts

;----------------------------------------------------------------------
; Modules (0.727): by manager, each with its parts under it: the Memory
; Manager; the I/O Manager; the UI Manager; the Sound Manager. Today's
; libraries are the managers' parts until the managers take them in
;----------------------------------------------------------------------
pg_mod          leax    h_mod,pcr
                lbsr    heads
                lda     #160
                sta     szx,pcr
                clr     mgrs,pcr
                clr     parts,pcr
                leax    m_mem,pcr       ; the Memory Manager
                lbsr    mgr
                ldx     #vm_desc
                leay    p_vm,pcr
                lbsr    p_row
                leax    m_io,pcr        ; the I/O Manager
                lbsr    mgr
                leax    p_blk,pcr       ;   its block layer (0.726)
                stx     gp,pcr
                lbsr    part
                ldd     #0
                lbsr    size
                leax    s_load,pcr
                ldd     bv_rd
                cmpd    #rd_raw
                bne     pm_b
                leax    s_disk,pcr
pm_b            lbsr    state
                ldx     #io_desc        ;   its calls
                leay    p_iocall,pcr
                bsr     p_row
                lda     devTab          ;   the device table
                beq     pm_t
                leax    s_devt,pcr
                stx     gp,pcr
                lbsr    part
                ldd     #1
                lbsr    size
                leax    s_load,pcr
                lbsr    state
pm_t            clr     gi,pcr          ;   the drivers, each once
pm_d            ldb     gi,pcr
                lslb
                ldx     #dv_tab
                ldd     b,x
                std     dvp,pcr
                clr     bi,pcr          ; seen before?
pm_e            lda     bi,pcr
                cmpa    gi,pcr
                bhs     pm_new
                lsla
                ldx     #dv_tab
                ldd     a,x
                cmpd    dvp,pcr
                beq     pm_dn
                inc     bi,pcr
                bra     pm_e
p_row           ldu     #0              ; (a part's row)
                lbra    d_row
pm_new          ldx     dvp,pcr
                leax    DV_NAME,x
                stx     gp,pcr
                lbsr    part
                ldx     gp,pcr          ; "Floppy driver"
                ldd     #16
                lbsr    puts
                leax    s_drv,pcr
                lbsr    putsh
                ldd     #0
                lbsr    size
                leax    s_load,pcr
                lbsr    state
pm_dn           inc     gi,pcr
                lda     gi,pcr
                cmpa    #4
                blo     pm_d
                leax    m_ui,pcr        ; the UI Manager
                lbsr    mgr
                ldx     #ui_desc
                leay    p_uicall,pcr
                bsr     p_row
                ldx     #fn_desc
                leay    p_font,pcr
                bsr     p_row
                ldx     #tk_desc
                leay    p_tk,pcr
                bsr     p_row
                ldx     #ft_desc
                leay    p_ft,pcr
                bsr     p_row
                leax    m_snd,pcr       ; the Sound Manager
                lbsr    mgr
                ldx     #sn_desc
                leay    p_sncall,pcr
                bra     p_row

;----------------------------------------------------------------------
; Performance: three graphs. The samples are rings: the newest sweeps
; across, a gap ahead of it, so a second draws three columns of each
;----------------------------------------------------------------------
G_SER           equ     0               ; a graph: its samples (from hc),
G_X             equ     1               ;   the first column's x, a column's
G_W             equ     2               ;   width, its top and bottom rows
G_T             equ     3
G_B             equ     4               ;   (55 rows)
G_FL            equ     5               ;   its frame's left, right
G_FR            equ     6
G_SIZE          equ     7
graphs          fcb     0,7,4,44,98,3,250
                fcb     HN,4,2,115,169,3,124
                fcb     HN*2,130,2,115,169,129,250

pg_perf         clr     <currentMode
                lbsr    g_first         ; the frames
pp_f            lda     G_T,u
                deca
                sta     <r2L
                lda     G_B,u
                inca
                sta     <r2H
                clra
                ldb     G_FL,u
                std     <r3
                ldb     G_FR,u
                std     <r4
                pshs    u
                lda     #$FF
                jsr     FrameRectangle
                puls    u
                lbsr    g_next
                bne     pp_f
                lda     #SET_BOLD       ; the names
                sta     <currentMode
                lda     #40
                sta     row,pcr
                leax    s_cpu,pcr
                ldd     #4
                lbsr    puts
                lda     #111
                sta     row,pcr
                leax    s_mem,pcr
                ldd     #4
                lbsr    puts
                leax    s_swp,pcr
                ldd     #130
                lbsr    puts
                clr     <currentMode
                lda     #34             ; the option: a box, ticked when on
                sta     <r2L
                lda     #40
                sta     <r2H
                ldd     #42
                std     <r3
                ldd     #48
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                tst     ktime,pcr
                beq     pp_t
                lda     #1
                jsr     SetPattern
                lda     #36
                sta     <r2L
                lda     #38
                sta     <r2H
                ldd     #44
                std     <r3
                ldd     #46
                std     <r4
                jsr     Rectangle
pp_t            lda     #40
                sta     row,pcr
                leax    f_ktime,pcr
                ldd     #52
                lbsr    puts
                lbsr    pf_figs
                bsr     g_first         ; every column
pp_g            clr     gi,pcr
pp_c            lbsr    g_col
                inc     gi,pcr
                lda     gi,pcr
                cmpa    #HN
                blo     pp_c
                ldu     gd,pcr
                bsr     g_next
                bne     pp_g
                lbra    foot

; g_first, g_next: U = gd = the first graph, the next (Z: no more)
g_first         leau    graphs,pcr
                lda     #3
                sta     gn,pcr
                stu     gd,pcr
                rts
g_next          leau    G_SIZE,u
                stu     gd,pcr
                dec     gn,pcr
                rts

; pf_step: A = a step of the second's: 0-8 a graph's newest column, the
; gap, the one after; 9-11 the figures
PSTEPS          equ     12
pf_step         cmpa    #9
                bhs     ps_f
                leau    graphs,pcr
                clrb
ps_g            cmpa    #3              ; the graph, its column
                blo     ps_c
                suba    #3
                leau    G_SIZE,u
                bra     ps_g
ps_c            stu     gd,pcr
                adda    rp,pcr
                cmpa    #HN
                blo     ps_d
                suba    #HN
ps_d            sta     gi,pcr
                bra     g_col
ps_f            beq     ps_f0
                cmpa    #10
                lbeq    pf_fig1
                lbra    pf_fig2
ps_f0           lbra    pf_fig0

; g_col: the graph gd's column gi
g_col           ldu     gd,pcr
                lda     gi,pcr
                ldb     G_W,u
                mul
                addb    G_X,u
                clra
                std     <r3
                addb    G_W,u
                decb
                std     <r4
                lda     G_T,u
                sta     <r2L
                lda     G_B,u
                sta     <r2H
                clra                    ; cleared
                jsr     SetPattern
                jsr     Rectangle
                ldu     gd,pcr          ; the grid's dots across it
                lda     G_T,u
                adda    #13
gc_h            sta     <r11L
                lda     #$88
                jsr     HorizontalLine
                ldu     gd,pcr
                lda     <r11L
                adda    #14
                cmpa    G_B,u
                blo     gc_h
                lda     gi,pcr          ; its value: none, no more
                lbsr    g_val
                lbmi    gc_x
                lbsr    g_y             ; A = its line's row
                sta     gy,pcr
                cmpa    G_B,u
                bhs     gc_l
                inca                    ; under it, a light grey
                sta     <r2L
                lda     #5
                jsr     SetPattern
                jsr     Rectangle
                ldu     gd,pcr
                tst     ktime,pcr       ; (0.729) the Kernal's part of the
                beq     gc_l            ;   CPU, black, at its foot
                tst     G_SER,u
                bne     gc_l
                leax    hk,pcr
                lda     gi,pcr
                lda     a,x
                bsr     g_y
                cmpa    G_B,u
                bhs     gc_l
                sta     <r2L
                lda     #1
                jsr     SetPattern
                jsr     Rectangle
gc_l            lda     gy,pcr          ; the line
                sta     <r11L
                lda     #$FF
                jsr     HorizontalLine
                lda     gi,pcr          ; up or down from the one before
                beq     gc_x
                deca
                bsr     g_val
                bmi     gc_x
                bsr     g_y
                ldb     gy,pcr
                pshs    b
                cmpa    ,s
                bls     gc_v
                exg     a,b
gc_v            leas    1,s
                pshs    a,b             ; (the upper row, the lower)
                ldu     gd,pcr
                lda     gi,pcr
                ldb     G_W,u
                mul
                addb    G_X,u
                clra
                std     <r4
                puls    a,b
                sta     <r3L
                stb     <r3H
                lda     #$FF
                jmp     VerticalLine
gc_x            rts
; g_val: A = a column -> A = the graph's sample there, negative: none, or
; the gap ahead of the newest. U = the graph
g_val           ldu     gd,pcr
                ldb     rp,pcr
                incb
                cmpb    #HN
                blo     gv_1
                clrb
gv_1            pshs    b
                cmpa    ,s+
                beq     gv_g
                leax    hc,pcr
                ldb     G_SER,u
                abx
                lda     a,x
                rts
gv_g            lda     #$FF
                rts
; g_y: A = a percent -> A = its row (100: the top, 0: the bottom)
g_y             ldb     #139            ; (v x 139 / 256: 100 -> 54)
                mul
                ldu     gd,pcr
                nega
                adda    G_B,u
                rts

; the figures over the graphs
pf_figs         bsr     pf_fig0
                bsr     pf_fig1
                lbra    pf_fig2
pf_fig0         clra                    ; the CPU: the Kernal's part (if
                jsr     SetPattern      ;   shown), all
                lda     #33
                ldb     #42
                ldx     #126
                ldy     #250
                lbsr    f_clr
                lda     #40
                sta     row,pcr
                tst     ktime,pcr
                beq     pff_1
                leax    f_kern,pcr
                ldd     #134
                lbsr    puts
                leax    hk,pcr
                lbsr    f_pct
pff_1           leax    f_use,pcr
                ldd     #196
                lbsr    puts
                leax    hc,pcr
                lbra    f_pct
pf_fig1         ldx     #62             ; memory
                bsr     f_place
                ldd     usedp,pcr
                ldx     totp,pcr
                lbra    f_uof
; f_place: X = where a small graph's figures start: cleared, r11 there
f_place         pshs    x
                clra
                jsr     SetPattern
                ldx     ,s
                ldy     #125
                cmpx    #125
                blo     fp_1
                ldy     #250
fp_1            lda     #104
                ldb     #112
                lbsr    f_clr
                puls    x
                stx     <r11
                lda     #111
                sta     row,pcr
                rts
pf_fig2         ldx     #178            ; swap
                bsr     f_place
                ldd     slt,pcr         ; (VMInfo: blocks of 8K, extended
                beq     pff_n           ;   RAM's too)
                lslb
                rola
                lslb
                rola
                lslb
                rola
                pshs    d
                ldd     slu,pcr
                lslb
                rola
                lslb
                rola
                lslb
                rola
                bsr     k_here
                leax    s_sl,pcr
                lbsr    putsh
                puls    d
                bra     k_here
pff_n           leax    s_none,pcr
                lbra    putsh
; f_uof: D, X = pages: "nK / nK"
f_uof           pshs    x
                lbsr    kb_here
                leax    s_sl,pcr
                lbsr    putsh
                puls    d
; kb_here: D = pages, as nK, here
kb_here         addd    #3
                lsra
                rorb
                lsra
                rorb
k_here          lbsr    putn
                leax    s_k,pcr
                lbra    putsh
; f_pct: X = a series: its newest as n%
f_pct           ldb     rp,pcr
                ldb     b,x
                clra
                lbsr    putn
                leax    s_pc,pcr
                lbra    putsh
; f_clr: rows A-B, x X-Y cleared
f_clr           sta     <r2L
                stb     <r2H
                stx     <r3
                sty     <r4
                jmp     Rectangle

;----------------------------------------------------------------------
; the numbers: VMInfo once a second, into the histories (percent)
;----------------------------------------------------------------------
; cpu_take: the Kernal's CPU samples since the last, taken and cleared
cpu_take        pshs    cc
                orcc    #CC_I
                ldx     #cpu_s
                ldd     ,x
                std     cpu_c,pcr
                ldd     2,x
                std     cpu_c+2,pcr
                ldd     4,x
                std     cpu_c+4,pcr
                ldd     #0
                std     ,x
                std     2,x
                std     4,x
                puls    cc,pc
sample          lda     rp,pcr          ; (0.729) the next place in the rings
                inca
                cmpa    #HN
                blo     sm_r
                clra
sm_r            sta     rp,pcr
                bsr     cpu_take
                ldd     cpu_c+2,pcr     ; all: idle + Kernal + programs
                addd    cpu_c+4,pcr
                std     pu,pcr
                addd    cpu_c,pcr
                tfr     d,x
                pshs    x
                ldd     pu,pcr          ; in use: Kernal + programs
                lbsr    pct
                leax    hc,pcr
                lbsr    push
                puls    x
                ldd     cpu_c+2,pcr     ; the Kernal's
                lbsr    pct
                leax    hk,pcr
                lbsr    push
                jsr     VMInfo          ; r0 pool free, r1 pool size, r2 VM
                ldd     <r1             ;   slots, r3 slots free
                std     totp,pcr
                ldd     <r0
                std     freep,pcr
                ldd     <r1
                subd    <r0
                std     usedp,pcr
                ldx     totp,pcr
                lbsr    pct
                leax    hm,pcr
                bsr     push
                ldd     <r2
                std     slt,pcr
                subd    <r3
                std     slu,pcr
                ldx     slt,pcr
                lbsr    pct
                leax    hs,pcr
; push: A into history X (the oldest goes)
push            ldb     rp,pcr          ; (0.729: a ring, the newest at rp;
                sta     b,x             ;   the graphs sweep across, one
                rts                     ;   column a second to draw)

; pct: D = used, X = all -> A = used as a percent (0-100)
pct             std     pu,pcr
                stx     pa,pcr
                beq     pc_z
pc_s            ldd     pa,pcr          ; (all within 655, so x100 fits)
                cmpd    #655
                bls     pc_m
                lsr     pa,pcr
                ror     pa+1,pcr
                lsr     pu,pcr
                ror     pu+1,pcr
                bra     pc_s
pc_m            lda     pu+1,pcr
                ldb     #100
                mul
                std     pacc,pcr
                lda     pu,pcr
                ldb     #100
                mul
                addb    pacc,pcr
                stb     pacc,pcr
                clr     pcnt,pcr
                ldd     pacc,pcr
pc_d            subd    pa,pcr
                bcs     pc_e
                inc     pcnt,pcr
                bra     pc_d
pc_e            lda     pcnt,pcr
                cmpa    #100
                bls     pc_x
                lda     #100
pc_x            rts
pc_z            clra
                rts

;----------------------------------------------------------------------
; small helpers
;----------------------------------------------------------------------
; puts: X = a string (0-ended), D = x, at the baseline row; putsh: at r11
puts            std     <r11
putsh           stx     <r0
                lda     row,pcr
                cmpa    #WB             ; (scrolled out: nothing)
                bhi     pt_skip
                sta     <r1H
                jmp     PutString
pt_skip         rts
; putn: D = a number, at r11 (left-aligned, no leading zeroes)
putn            std     <r0
                lda     row,pcr
                cmpa    #WB
                bhi     pt_skip
                sta     <r1H
                lda     #$C0
                jmp     PutDecimal
; rule: A = the row: a line across the window
rule            sta     <r11L
                lbsr    r_inside
                lda     #$FF
                jmp     HorizontalLine
; twidth: X = a string -> D = its width in the current style
twidth          ldd     #0
                pshs    d
tw_l            lda     ,x+
                beq     tw_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     tw_l
tw_x            puls    d,pc
; hpages: A = a handle -> D = its pages (0: none, or not a page handle)
hpages          cmpa    #32
                bhs     hp_0
                ldx     #HANDLE_TAB
                lsla
                lsla
                leax    a,x
                ldb     1,x             ; (MM_H_COUNT)
                clra
                rts
hp_0            ldd     #0
                rts
; modname: X = a module's start -> X = its name (fcs) copied, 0-ended
modname         leay    pname,pcr
                cmpx    #0
                beq     mn_q
                ldd     ,x              ; (a module: its sync bytes)
                cmpd    #M_SYNC
                bne     mn_q
                ldd     4,x
                leax    d,x
                ldb     #24
mn_l            lda     ,x+
                bmi     mn_e
                sta     ,y+
                decb
                bne     mn_l
                bra     mn_z
mn_e            anda    #$7F
                sta     ,y+
mn_z            clr     ,y
                leax    pname,pcr
                rts
mn_q            leax    s_prog,pcr      ; (no module there)
mn_ql           lda     ,x+
                sta     ,y+
                bne     mn_ql
                leax    pname,pcr
                rts

                include "halo.inc"
                include "tmhalo.inc"

;----------------------------------------------------------------------
s_title         fcn     "Task Manager"
s_tabs          fcn     "Tasks"
                fcn     "Performance"
                fcn     "Devices"
                fcn     "Modules"
h_task          fcb     5
                fcn     "Name"
                fcb     100
                fcn     "Level"
                fcb     156
                fcn     "Size"
                fcb     196
                fcn     "State"
                fcb     0
h_dev           fcb     5
                fcn     "Device"
                fcb     44
                fcn     "Kind"
                fcb     124
                fcn     "Volume"
                fcb     196
                fcn     "State"
                fcb     0
h_mod           fcb     5
                fcn     "Module"
                fcb     164
                fcn     "Size"
                fcb     196
                fcn     "State"
                fcb     0
l_prog          fcn     "program"
l_acc           fcn     "accessory"
l_back          fcn     "background"
l_gui           fcn     "GUI"
m_mem           fcn     "Memory Manager"
m_io            fcn     "I/O Manager"
m_ui            fcn     "UI Manager"
m_snd           fcn     "Sound Manager"
p_vm            fcn     "Virtual memory"
p_blk           fcn     "Block layer"
p_iocall        fcn     "I/O calls"
p_iol           fcn     "I/O Library"
p_uicall        fcn     "UI calls"
p_font          fcn     "Font Manager"
p_tk            fcn     "Toolkit"
p_ft            fcn     "File Tools"
p_sncall        fcn     "Sound calls"
s_drv           fcn     " driver"
s_run           fcn     "running"
s_wait          fcn     "waiting"
s_slp           fcn     "asleep"
s_load          fcn     "loaded"
s_disk          fcn     "on disk"
s_xram          fcn     "ext. RAM"
s_ready         fcn     "ready"
s_empty         fcn     "empty"
s_idle          fcn     "idle"
s_kern          fcn     "Kernal"
s_dtop          fcn     "deskTop"
s_prog          fcn     "Program"
s_devt          fcn     "Device table"
s_k             fcn     "K"
s_dash          fcn     "-"
s_colon         fcn     ":"
s_pc            fcn     "%"
s_sl            fcn     " / "
s_none          fcn     "none"
s_cpu           fcn     "CPU"
s_mem           fcn     "Memory"
s_swp           fcn     "Swap"
s_switch        fcn     "Switch to"
s_endt          fcn     "End task"
s_pause         fcn     "Pause"
s_resum         fcn     "Resume"
s_end1          fcn     "End this task?"
s_end2          fcn     "Work not saved is lost."
f_use           fcn     "In use "
f_kern          fcn     "Kernal "
f_ktime         fcn     "Kernal time"
f_of            fcn     " of "
f_free          fcn     " free"
f_mgrs          fcn     " managers, "
f_parts         fcn     " parts"
f_xram          fcn     "    Extra RAM blocks: "
f_trk           fcn     " tracks, "
f_sides         fcn     " sides"
fl_sys          fcn     "   system"
fl_rem          fcn     "   removable"
fl_swp          fcn     "   swap"
s_other         fcn     "(not TIGER's)"
s_notab         fcn     "No device table"
s_6809          fcn     "6809"
s_6309          fcn     "6309"
dkinds          fdb     k_fd,k_dw,k_bk,k_ide,k_hd,k_sdc,k_msd,k_vhd,k_psg,k_unk
k_fd            fcn     "floppy"
k_dw            fcn     "DriveWire"
k_bk            fcn     "Becker"
k_ide           fcn     "IDE"
k_hd            fcn     "hard drive"
k_sdc           fcn     "SDC"
k_msd           fcn     "SD card"
k_vhd           fcn     "virtual drive"
k_psg           fcn     "RAM"
k_unk           fcn     "?"
k_prn           fcn     "printer"

page            fcb     0
top             fcb     0               ; the first row showing
cnt             fcb     0               ; how many the page has
sel             fcb     0               ; the row chosen (negative: none)
sig             fcb     0
tsum            fcb     0
paused          fcb     0
step            fcb     PSTEPS          ; the second's drawing: the next step
ktime           fcb     0               ; Kernal time shown (an option)
mgrs            fcb     0
parts           fcb     0
fst             fcb     0               ; the next part is its manager's first
lastsec         fcb     0
row             fcb     0
szx             fcb     0               ; the size column's left
bi              fcb     0
gi              fcb     0
gn              fcb     0
gx              fcb     0
gy              fcb     0
gd              fdb     0
gp              fdb     0
gq              fdb     0
rp              fcb     HN-1            ; the rings' newest place
tt              fdb     0
tn              fcb     0
ti              fcb     0
tsz             fcb     0
dvp             fdb     0
cpu_c           fdb     0,0,0           ; the samples taken: idle, Kernal,
                                        ;   programs
totp            fdb     0
freep           fdb     0
usedp           fdb     0
slt             fdb     0
slu             fdb     0
pu              fdb     0
pa              fdb     0
pacc            fdb     0
pcnt            fcb     0
tabx            zmb     NPAGES*2        ; the pages' buttons: left, right
; these share halo's rows: each is filled after the heads are drawn, and
; the next heads come only with a new page
kinds           equ     hl_1            ; the rows' kinds (MAXI: 32)
dinf            equ     hl_2            ; the devices' flags, tracks, sides
vbuf            equ     hl_m            ; (0.734) a volume's name (33)
pname           equ     hl_o            ; the program's name (26)
hc              zmb     HN              ; (0.729) the CPU in use, a minute;
hm              zmb     HN              ;   memory;
hs              zmb     HN              ;   swap;
hk              zmb     HN              ;   the Kernal's share of the CPU
ui_rec          zmb     UR_SIZE

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
