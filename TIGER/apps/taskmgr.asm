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
SER             equ     HN+3            ; a series: the two that left last, HN,
S_PCT           equ     HN              ;   the newest as a percent
JIT             equ     3               ; rows a line holds still for (a 60th of
                                        ;   a second, the CPU's measure, is one)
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

; what is used most, in the application's direct-page registers a3-a11
; (shorter and faster). The program under this one has its own there: they
; are kept in zpsv and put back
ZP0             equ     a3
gp              equ     ZP0+0           ; what is being drawn
gd              equ     ZP0+2           ; the graph
tt              equ     ZP0+4           ; a task's entry
gi              equ     ZP0+6
gx              equ     ZP0+7
gn              equ     ZP0+8
rmin            equ     ZP0+9           ; a strip's rows (these two together)
rmax            equ     ZP0+10
ti              equ     ZP0+11          ; a task's number
sel             equ     ZP0+12          ; the row chosen (negative: none)
row             equ     ZP0+13          ; the baseline text goes on
page            equ     ZP0+14
top             equ     ZP0+15          ; the first row showing
cnt             equ     ZP0+16          ; how many the page has
step            equ     ZP0+17          ; the second's drawing: the next step
ZPN             equ     18
; and what lives only while something is drawn: the sector buffer (nothing
; is read then) and, for halo, the registers the lists' drawing starts with
halo_zp         equ     gd              ; (10)
halo_buf        equ     diskBlkBuf      ; (161)
blk             equ     diskBlkBuf      ; Performance's strip: its lines (15),
gbuf            equ     diskBlkBuf+16   ;   its rows (56)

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

da_start        ldx     #ZP0            ; the program's registers kept
                leau    zpsv,pcr
                ldb     #ZPN
ds_z            lda     ,x+
                sta     ,u+
                decb
                bne     ds_z
                lda     #PSTEPS
                sta     <step
                leax    hc-2,pcr        ; no samples yet
                ldb     #SER*4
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
                ifdef   DIVIDED         ; (2026-12-28; tools/mkprog.py) asked every
                resident tick           ;   pass of the main loop: no far call
                endc
tick            lda     seconds
                cmpa    lastsec,pcr
                beq     tk_st
                sta     lastsec,pcr
                tst     paused,pcr
                bne     tk_x
tk_f            lda     <step        ; (a second not all drawn yet: now, as
                cmpa    #PSTEPS         ;   the next is told from it)
                bhs     tk_s
                lbsr    pf_step
                bra     tk_f
tk_s            lbsr    sample
                lda     <page
                beq     tk_t
                deca
                bne     tk_x
                clr     <step
tk_x            rts
tk_st           lda     <step
                cmpa    #PSTEPS
                lblo    pf_step
                rts
tk_t            bsr     t_sig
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
ck_tp           cmpa    <page
                lbeq    ck_x
                lbra    go_page
ck_1            cmpa    #FY
                lbhi    ck_foot
                ldb     <page
                cmpb    #1
                beq     ck_pf
ck_sb           lda     <page        ; the scroll bar
                cmpa    #1
                lbeq    ck_x
                ldb     <cnt         ; (none on a short page)
                subb    #ROWS
                bls     ck_row
                pshs    b
                UI      UI_PGHIT
                puls    b
                pshs    b               ; (a place it has: with no room for
                cmpa    ,s+             ;   the UI Library, A is anything)
                bhi     ck_row
                cmpa    <top
                lbeq    ck_x
                sta     <top
                lbra    pg_draw
ck_row          tst     <mouseData
                bmi     ck_x
                lda     <page        ; a row (Tasks, Devices)
                bita    #1
                bne     ck_x
                ldd     <mouseXPos
                cmpd    #LR
                bhi     ck_x
                lda     <mouseYPos
                suba    #ROW0-8
                blo     ck_x
                ldb     <top
ck_r            suba    #RH
                blo     ck_r1
                incb
                bra     ck_r
ck_r1           cmpb    <cnt
                bhs     ck_x
                cmpb    <sel
                beq     ck_x
                pshs    b
                lbsr    inv_sel         ; the old one back, the new one
                puls    b
                stb     <sel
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
                tst     <page        ; "Switch to": back to what runs
                bne     ck_x
                bsr     sel_kind
                beq     ck_x
                cmpa    #KD_DESK
                bls     quit
ck_x            rts
ck_b2           lda     <page
                beq     end_task
                deca
                bne     ck_x
                com     paused,pcr      ; "Pause", "Resume"
                bne     ck_pz
                lbsr    cpu_take        ; (what was counted meanwhile: gone)
ck_pz           lbra    foot
quit            ldx     #ZP0            ; the program's registers back
                leau    zpsv,pcr
                ldb     #ZPN
qu_z            lda     ,u+
                sta     ,x+
                decb
                bne     qu_z
                jmp     RstrAppl

; sel_kind: A = the chosen row's kind (Z: none)
sel_kind        clra
                ldb     <sel
                bmi     sk_x
                leax    kinds,pcr
                lda     b,x
sk_x            tsta
                rts

; inv_sel: the chosen row reversed, if it shows
inv_sel         lda     <sel
                bmi     sk_x
                suba    <top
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
end_task        bsr     sel_kind
                bmi     et_task
                cmpa    #KD_PRG
                bne     sk_x
                leax    pname,pcr
                bsr     et_ask
                bne     sk_x
                lda     #SC_LIST        ; its own tasks end with it
                jsr     Sched
                bcs     et_go
                sta     tsz,pcr
                stb     tn,pcr
                clr     <ti
et_l            stx     <tt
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
et_k            ldb     <ti
                lda     #SC_KILL
                jsr     Sched
et_n            ldx     <tt
                lda     tsz,pcr
                leax    a,x
                inc     <ti
                dec     tn,pcr
                bne     et_l
et_go           inc     vidQuit         ; the next frame: vid_exit
                andcc   #~CC_I
et_w            bra     et_w
et_task         anda    #$7F
                sta     <ti
                bsr     task_at         ; X = its entry
                ldx     TR_NAME,x
                bsr     et_ask
                bne     et_x
                ldb     <ti
                lda     #SC_KILL
                jsr     Sched
                lda     #$FF
                sta     <sel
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
go_page         sta     <page
                clr     <top
                lda     #$FE            ; (Tasks: the program, once found)
                sta     <sel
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
                clr     <gi
                lda     #4
                sta     <gx
                leax    s_tabs,pcr
tb_l            stx     <gp
                clr     <currentMode
                lbsr    twidth          ; D = its width
                addb    #10
                addb    <gx
                leau    tabx,pcr
                lda     <gi
                lsla
                leau    a,u
                lda     <gx
                std     ,u
                pshs    b
                clra
                std     <r4
                ldb     <gx
                std     <r3
                lda     #TBT
                sta     <r2L
                lda     #TBB
                sta     <r2H
                clrb
                ldx     <gp
                UI      UI_LBTN
                lda     <gi
                cmpa    <page
                bne     tb_n
                bsr     tb_inv
tb_n            puls    a
                adda    #2
                sta     <gx
                ldx     <gp
tb_s            lda     ,x+
                bne     tb_s
                inc     <gi
                lda     <gi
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
                lda     <gi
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
                sta     <step
                clra                    ; the page's area white
                jsr     SetPattern
                lda     #PT+1
                sta     <r2L
                lda     #FY-1
                sta     <r2H
                bsr     r_inside
                lda     <page
                cmpa    #1
                beq     pd_all
                ldd     #LR             ; (a list: up to the scroll bar)
                std     <r4
pd_all          jsr     Rectangle
                clr     <cnt
                lda     #FY
                lbsr    rule
                lda     <page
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
                ldb     <cnt
                cmpb    <sel         ; (the row chosen is gone: none)
                bhi     pd_l1
                lda     #$FF
                sta     <sel
pd_l1                                   ; the scroll bar, if it's longer
                subb    #ROWS
                bhs     pd_sb
                clrb
pd_sb           lda     <top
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
                sta     <row
                lda     <page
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
                ldb     <sel
                lda     #3
                mul
                leax    dinf,pcr
                leax    b,x
                stx     <gp
                ldd     #5
                std     <r11
                lda     1,x
                beq     ftd_f
                tfr     a,b
                clra
                lbsr    putn
                leax    f_trk,pcr
                lbsr    putsh
                ldx     <gp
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
ftd_fl          ldu     <gp          ; X = a flag's word, A = its bit:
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
item            ldb     <cnt
                leau    kinds,pcr
                sta     b,u
                inc     <cnt
                subb    <top
                blo     it_h
                cmpb    #ROWS
                bhs     it_h
                lda     #RH
                mul
                addb    #ROW0
                stb     <row
                rts
it_h            lda     #255
                sta     <row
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
                lda     <row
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

; state: X = a state's word; st_run, st_load: those
st_run          leax    s_run,pcr
                bra     state
st_load         leax    s_load,pcr
state           ldd     #196
                lbra    puts

; d_row: X = a module's descriptor, Y = its name, U = its level (0: none):
; a row if it is loaded, or always for the Modules page (U = 0)
d_row           stx     dvp,pcr
                sty     <gp
                stu     gq,pcr
                bne     dr_t
                bsr     part            ; (Modules: a part on its tree)
                bra     dr_s
dr_t            lda     MD_H,x
                cmpa    #$FF
                beq     sz_x
                clra
                lbsr    item
                ldx     <gp
                lbsr    puts5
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
                ldx     <gp
                lbsr    puts
                lda     <row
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
mgr             stx     <gp
                lda     #1
                sta     fst,pcr
                inc     mgrs,pcr
                clra
                lbsr    item
                lda     #SET_BOLD
                sta     <currentMode
                ldx     <gp
                lbsr    puts5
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
                lbsr    st_run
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
                lbsr    st_load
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
                lda     <cnt         ; the program: chosen at first
                ldb     <sel
                cmpb    #$FE
                bne     pt_p
                sta     <sel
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
                lbsr    st_run
pt_tm           clra                    ; this accessory
                lbsr    item
                leax    s_title,pcr
                leay    l_acc,pcr
                lbsr    nm_lv
                lda     da_h
                lbsr    hpages
                lbsr    size
                lbsr    st_run
                lda     #SC_LIST        ; the Scheduler's tasks
                jsr     Sched
                bcs     pt_y
                stx     <tt
                stb     tn,pcr
                sta     tsz,pcr
                clr     <ti
pt_t            ldx     <tt
                lda     TR_STATE,x      ; (0: free)
                beq     pt_tn
                lda     <ti
                ora     #KD_TASK
                lbsr    item
                ldx     <tt
                ldx     TR_NAME,x
                leay    l_back,pcr
                lbsr    nm_lv
                ldd     #1              ; (its stack's page)
                lbsr    size
                ldx     <tt
                lda     TR_STATE,x
                leax    s_run,pcr       ; 1 ready, 2 asleep
                cmpa    #1
                beq     pt_ts
                leax    s_slp,pcr
pt_ts           lbsr    state
pt_tn           ldx     <tt
                lda     tsz,pcr
                leax    a,x
                stx     <tt
                inc     <ti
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
                lbsr    puts5
                puls    x
                ldd     #100
                lbra    puts

;----------------------------------------------------------------------
; Devices: each by its name, what it is, the volume in it, read now (the
; I/O Library's IO_DEVINFO: its first sector)
;----------------------------------------------------------------------
pg_dev          leax    h_dev,pcr
                lbsr    heads
                lda     <sel         ; (the first one, at first)
                cmpa    #$FE
                bne     pdv_0
                clr     <sel
pdv_0           lda     devTab
                lbeq    pdv_no
                clrb
                tfr     d,x
                ldd     DTH_MAGIC,x
                cmpd    #$5444
                lbne    pdv_no
                clr     <gi
pdv_l           lda     <gi          ; each device in use
                IO      IO_DEVLIST
                lbcs    pdv_x
                sta     <gi
                leau    vbuf,pcr        ; (0.734) its volume's name copied
                stu     dvp,pcr         ;   here (on a MOOH or Color Computer
                IO      IO_DEVINFO      ;   3, Y's memory is gone after)
                lbcs    pdv_n
                stx     <gp
                lda     <cnt         ; what the foot shows of it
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
                ldx     <gp
                leax    DE_SNAME,x
                lbsr    puts5
                leax    s_colon,pcr
                lbsr    putsh
                clr     <currentMode
                ldx     <gp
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
                ldx     <gp          ; the volume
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
pdv_n           inc     <gi
                lda     <gi
                cmpa    #DEV_MAX
                lblo    pdv_l
pdv_x           ldx     #io_desc        ; (2026-12-28: in the pool on a stock
                jmp     md_free         ;   64K: no room for the UI Library after
                                        ;   it, and the next click closed this)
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
                bsr     p_row
                leax    m_io,pcr        ; the I/O Manager
                lbsr    mgr
                leax    p_blk,pcr       ;   its block layer (0.726)
                stx     <gp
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
                stx     <gp
                lbsr    part
                ldd     #1
                lbsr    size
                lbsr    st_load
pm_t            clr     <gi          ;   the drivers, each once
pm_d            ldb     <gi
                lslb
                ldx     #dv_tab
                ldd     b,x
                std     dvp,pcr
                clr     bi,pcr          ; seen before?
pm_e            lda     bi,pcr
                cmpa    <gi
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
                stx     <gp
                lbsr    part
                ldx     <gp          ; "Floppy driver"
                ldd     #16
                lbsr    puts
                leax    s_drv,pcr
                lbsr    putsh
                ldd     #0
                lbsr    size
                lbsr    st_load
pm_dn           inc     <gi
                lda     <gi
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
; Performance: three graphs that scroll left, the newest sample at the
; right. The picture isn't moved: each second, for each byte column, only the
; rows that change are made and drawn (g_strip). Above a line it is blank
; and below it dotted, the same wherever the line goes, so a level graph
; costs next to nothing
;----------------------------------------------------------------------
G_SER           equ     0               ; a graph: its samples (from hc),
G_X             equ     1               ;   its first byte column, samples a
G_W             equ     2               ;   byte, how many bytes, its top and
G_N             equ     3               ;   bottom rows (55 of them),
G_T             equ     4
G_B             equ     5
G_FL            equ     6               ;   its frame's left, right,
G_FR            equ     7
G_OFF           equ     8               ;   the oldest sample it has room for,
G_DOT           equ     9               ;   the dotted lines under it, a byte
G_SIZE          equ     10
graphs          fcb     0,1,2,30,44,98,3,251,0,$80
                fcb     SER,1,4,14,115,169,3,124,HN-56,$A0
                fcb     SER*2,17,4,14,115,169,130,251,HN-56,$A0
STRIPS          equ     30+14+14

pg_perf         clr     <currentMode
                lbsr    g_first         ; the frames
pp_f            clra                    ; its frame: the corners rounded
                ldb     G_FL,u
                addb    #2
                std     <r3
                ldb     G_FR,u
                subb    #2
                std     <r4
                lda     G_T,u
                deca
                lbsr    pp_h
                lda     G_B,u
                inca
                lbsr    pp_h
                ldb     G_FL,u          ; down its sides, the corners' dots
                lbsr    pp_v
                ldb     G_FL,u
                incb
                lbsr    pp_d
                ldb     G_FR,u
                lbsr    pp_v
                ldb     G_FR,u
                decb
                lbsr    pp_d
                lbsr    g_next
                bne     pp_f
                lda     #SET_BOLD       ; the names
                sta     <currentMode
                lda     #40
                sta     <row
                leax    s_cpu,pcr
                ldd     #4
                lbsr    puts
                lda     #111
                sta     <row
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
                sta     <row
                leax    f_ktime,pcr
                ldd     #52
                lbsr    puts
                lbsr    pf_figs
                clr     <gi          ; every strip, whole
                lda     #1
                sta     force,pcr
pp_g            lda     <gi
                lbsr    g_strip
                inc     <gi
                lda     <gi
                cmpa    #STRIPS
                blo     pp_g
                clr     force,pcr
                lbra    foot

pp_h            sta     <r11L           ; A = a row: across
                lda     #$FF
                jsr     HorizontalLine
                ldu     <gd
                rts
pp_v            lda     G_T,u           ; B = an x: down
                inca
                sta     <r3L
                lda     G_B,u
                deca
                sta     <r3H
                bra     pp_l
pp_d            lda     G_T,u           ; B = an x: the dots by its corners
                sta     <r3L
                sta     <r3H
                pshs    b
                bsr     pp_l
                puls    b
                lda     G_B,u
                sta     <r3L
                sta     <r3H
pp_l            clra
                std     <r4
                lda     #$FF
                jsr     VerticalLine
                ldu     <gd
                rts

; g_first, g_next: U = gd = the first graph, the next (Z: no more)
g_first         leau    graphs,pcr
                lda     #3
                sta     <gn
                stu     <gd
                rts
g_next          leau    G_SIZE,u
                stu     <gd
                dec     <gn
                rts

; pf_step: the second's drawing, from step: the next strip that changed, or
; a figure that did
PSTEPS          equ     STRIPS+3
pf_step         lda     <step
                cmpa    #PSTEPS
                bhs     ps_x
                inc     <step
                cmpa    #STRIPS
                bhs     ps_f
                bsr     g_strip
                bcc     pf_step
                rts
ps_f            beq     ps_f0
                cmpa    #STRIPS+1
                beq     ps_f1
                ldx     slu,pcr         ; swap: moved?
                ldd     slt,pcr
                cmpx    lsw,pcr
                bne     ps_f2
                cmpd    lsw+2,pcr
                beq     ps_x
ps_f2           lbra    pf_fig2
ps_f1           ldd     usedp,pcr       ; memory
                cmpd    lmem,pcr
                beq     ps_x
                lbra    pf_fig1
ps_f0           leax    hk,pcr          ; the CPU
                lda     S_PCT,x
                leax    hc,pcr
                ldb     S_PCT,x
                cmpd    lcpu,pcr
                beq     ps_x
                std     lcpu,pcr
                lbra    pf_fig0
ps_x            rts

; g_strip: A = a strip (a byte column of one of the graphs): its rows that
; differ from a second ago (force: all) drawn. C set: something was
g_strip         leau    graphs,pcr
gs_g            cmpa    G_N,u
                blo     gs_1
                suba    G_N,u
                leau    G_SIZE,u
                bra     gs_g
gs_1            stu     <gd
                tfr     a,b
                addb    G_X,u
                stb     <gx
                ldb     G_W,u
                mul
                addb    G_OFF,u
                leax    hc-1,pcr        ; from the sample before its first: what
                abx                     ;   a place showed is to its left now
                ldb     G_SER,u
                abx                     ; X = that sample (kept as it goes)
                ldb     G_W,u
                incb
                stb     <gn
                tst     force,pcr       ; all level here, and before: nothing
                bne     gs_go           ;   to draw
                leay    -1,x
                lda     ,y+
gs_q            cmpa    ,y+
                bne     gs_go
                decb
                bne     gs_q
                tst     ktime,pcr
                beq     gs_no
                tst     G_SER,u
                bne     gs_no
                ldb     <gn
                leay    (hk-hc)-1,x
                lda     ,y+
gs_qk           cmpa    ,y+
                bne     gs_go
                decb
                bne     gs_qk
gs_no           andcc   #~CC_C
                rts
gs_go           ldy     #blk
gs_b            leax    -1,x            ; each one's line: its rows, from the
                lbsr    g_row           ;   sample before's to its own
                pshs    a
                leax    1,x
                lbsr    g_row
                puls    b
                cmpa    #$FF
                beq     gs_n
                cmpb    #$FF
                bne     gs_b1
gs_n            tfr     a,b
gs_b1           pshs    b
                cmpa    ,s+
                bls     gs_b2
                exg     a,b
gs_b2           std     ,y++
                lda     #$FF            ; (0.729) the Kernal's part of the
                tst     ktime,pcr       ;   CPU: black from here down
                beq     gs_b3
                tst     G_SER,u
                bne     gs_b3
                leax    hk-hc,x
                bsr     g_row
                leax    hc-hk,x
                cmpa    G_B,u
                bne     gs_b3
                lda     #$FF
gs_b3           sta     ,y+
                leax    1,x
                dec     <gn
                bne     gs_b
                lda     G_T,u           ; the rows to draw: all,
                ldb     G_B,u
                tst     force,pcr
                bne     gs_r
                lda     G_W,u           ;   or those that changed
                sta     <gn
                ldd     #$FF00
                std     <rmin
                ldy     #blk
gs_c            ldd     ,y
                cmpd    3,y
                beq     gs_c1
                bsr     gs_mm
                ldd     3,y
                bsr     gs_mm
gs_c1           lda     2,y
                cmpa    5,y
                beq     gs_c2
                tfr     a,b
                bsr     gs_mm
                lda     5,y
                tfr     a,b
                bsr     gs_mm
gs_c2           leay    3,y
                dec     <gn
                bne     gs_c
                ldd     <rmin
                cmpa    #$FF
                bne     gs_r
                andcc   #~CC_C          ; (nothing did)
                rts
gs_r            cmpb    G_B,u
                bls     gs_r1
                ldb     G_B,u
gs_r1           std     <rmin
                bra     g_make
; gs_mm: rows A to B are among those
gs_mm           cmpa    <rmin
                bhs     gm_1
                sta     <rmin
gm_1            cmpb    <rmax
                bls     gm_2
                stb     <rmax
gm_2            rts

; g_row: X = a sample -> A = its row; $FF: none. U = the graph, kept
g_row           lda     ,x
                bmi     gr_x
                nega
                adda    G_B,u
gr_x            rts

; g_make: the strip's rows rmin to rmax made (gbuf) and drawn
g_make          ldy     #gbuf
                sty     <r0
                subb    <rmin
                incb
                stb     <r2H
                orb     #$80            ; (that many bytes as they are)
                stb     ,y+
                lda     <rmin
                sta     <r1H
                ldb     <r2H            ; blank,
gk_c            clr     ,y+
                decb
                bne     gk_c
                ldu     <gd          ;   the grid's rows, fourteen apart,
                lda     G_T,u
                adda    #13
gk_g            pshs    a
                ldb     #$88
                bsr     gk_dot
                puls    a
                adda    #14
                cmpa    G_B,u
                blo     gk_g
                leax    gm_cpu,pcr      ;   and each sample's part of it:
                lda     G_W,u
                cmpa    #4
                bne     gk_3
                leax    gm_sml,pcr
gk_3            ldu     #blk+3
gk_s            ldb     ,x+
                beq     gk_n
                stb     gdt,pcr
                ldd     ,u              ; its line,
                cmpa    #$FF            ;   (none here)
                beq     gk_k2
                bsr     gk_run
                pshs    x               ;   the dotted line under it, every
                ldx     <gd          ;   other row, down to the foot or the
                lda     G_DOT,x         ;   Kernal's part,
                puls    x
                anda    gdt,pcr
                beq     gk_k
                sta     gdo,pcr
                lda     1,u
                inca
                ldb     2,u
                decb
                bsr     gk_dts
gk_k            lda     2,u             ;   and that, under the line
                cmpa    1,u
                bhi     gk_k1
                lda     1,u
gk_k1           ldb     #$FF
                bsr     gk_run
gk_k2           leau    3,u
                bra     gk_s
gk_n            equ     *
                lda     <gx
                sta     <r1L
                lda     #1
                sta     <r2L
                jsr     BitmapUp
                orcc    #CC_C
                rts
; gk_at: Y = the made row of row A
gk_at           suba    <rmin
                ldy     #gbuf+1
                leay    a,y
                rts
; gk_dot: B's dots on row A, if it is among them
gk_dot          cmpa    <rmin
                blo     gk_x
                cmpa    <rmax
                bhi     gk_x
                bsr     gk_at
                orb     ,y
                stb     ,y
gk_x            rts
; gk_lim: rows A to B, those there are: B = how many, Y the first; Z: none
gk_lim          cmpb    <rmax
                bls     gl_1
                ldb     <rmax
gl_1            cmpa    <rmin
                bhs     gl_2
                lda     <rmin
gl_2            pshs    a
                subb    ,s+
                bcs     gl_0
                incb
                bsr     gk_at
                tstb
                rts
gl_0            clrb
                rts
; gk_run: rows A to B black in the sample's part (gdt)
gk_run          bsr     gk_lim
                beq     gk_x
gr_l            lda     ,y
                ora     gdt,pcr
                sta     ,y+
                decb
                bne     gr_l
                rts
; gk_dts: rows A to B dotted (gdo), the even ones
gk_dts          cmpa    <rmin
                bhs     gd_1
                lda     <rmin
gd_1            inca
                anda    #$FE
                bsr     gk_lim
                beq     gk_x
gd_l            lda     ,y
                ora     gdo,pcr
                sta     ,y++
                subb    #2
                bhi     gd_l
                rts
gm_cpu          fcb     $F0,$0F,0
gm_sml          fcb     $C0,$30,$0C,$03,0

; the figures over the graphs
pf_figs         bsr     pf_fig0
                bsr     pf_fig1
                bra     pf_fig2
pf_fig0         clra                    ; the CPU: the Kernal's part (if
                jsr     SetPattern      ;   shown), all
                lda     #33
                ldb     #42
                ldx     #126
                ldy     #250
                lbsr    f_clr
                lda     #40
                sta     <row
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
pf_fig1         ldd     usedp,pcr       ; memory
                std     lmem,pcr
                ldx     #76
                bsr     f_place
                ldd     usedp,pcr
                ldx     totp,pcr
                bra     f_uof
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
                bsr     f_clr
                puls    x
                stx     <r11
                lda     #111
                sta     <row
                rts
pf_fig2         ldd     slu,pcr         ; swap
                std     lsw,pcr
                ldd     slt,pcr
                std     lsw+2,pcr
                ldx     #198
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
                bsr     kb_here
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
f_pct           ldb     S_PCT,x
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
sample          bsr     cpu_take
                ldd     cpu_c+2,pcr     ; all: idle + Kernal + programs
                addd    cpu_c+4,pcr
                std     pu,pcr
                addd    cpu_c,pcr
                tfr     d,x
                pshs    x
                ldd     pu,pcr          ; in use: Kernal + programs
                bsr     pct
                leax    hc,pcr
                bsr     push
                puls    x
                ldd     cpu_c+2,pcr     ; the Kernal's
                bsr     pct
                leax    hk,pcr
                bsr     push
                jsr     VMInfo          ; r0 pool free, r1 pool size, r2 VM
                ldd     <r1             ;   slots, r3 slots free
                std     totp,pcr
                ldd     <r0
                std     freep,pcr
                ldd     <r1
                subd    <r0
                std     usedp,pcr
                ldx     totp,pcr
                bsr     pct
                leax    hm,pcr
                bsr     push
                ldd     <r2
                std     slt,pcr
                subd    <r3
                std     slu,pcr
                ldx     slt,pcr
                bsr     pct
                leax    hs,pcr
; push: A into history X (the oldest goes)
push            sta     S_PCT,x         ; all of them one to the left, in
                pshs    x               ;   order (0.729: a ring), then the new
                leax    -2,x            ;   one, as rows up from the foot (v x
                ldb     #HN+1           ;   139 / 256: 100 -> 54); one that
pu_l            lda     1,x             ;   hardly moves stays, so a level line
                sta     ,x+             ;   isn't drawn again and again
                decb
                bne     pu_l
                ldx     ,s
                lda     S_PCT,x
                ldb     #139
                mul
                ldb     HN-2,x
                bmi     pu_2            ; (the first)
                pshs    a
                subb    ,s+
                bpl     pu_1
                negb
pu_1            cmpb    #JIT
                bhi     pu_2
                lda     HN-2,x
pu_2            sta     HN-1,x
                puls    x,pc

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
puts5           ldd     #5              ; (at x = 5, a list's first column)
puts            std     <r11
putsh           stx     <r0
                lda     <row
                cmpa    #WB             ; (scrolled out: nothing)
                bhi     pt_skip
                sta     <r1H
                jmp     PutString
pt_skip         rts
; putn: D = a number, at r11 (left-aligned, no leading zeroes)
putn            std     <r0
                lda     <row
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

sig             fcb     0
tsum            fcb     0
paused          fcb     0
ktime           fcb     0               ; Kernal time shown (an option)
mgrs            fcb     0
parts           fcb     0
fst             fcb     0               ; the next part is its manager's first
lastsec         fcb     0
szx             fcb     0               ; the size column's left
bi              fcb     0
gdt             fcb     0
gdo             fcb     0
force           fcb     0
gy              fcb     0
lcpu            fdb     0               ; the figures showing
lmem            fdb     0
lsw             fdb     0,0
gq              fdb     0
tn              fcb     0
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
zpsv            zmb     ZPN
kinds           zmb     MAXI            ; the rows' kinds
dinf            zmb     DEV_MAX*3       ; the devices' flags, tracks, sides
vbuf            zmb     33              ; (0.734) a volume's name
pname           equ     vbuf            ;   (Tasks: the program's name)
                zmb     2               ; the series: a ring of a minute, before
hc              zmb     SER             ;   it the two gone last: (0.729) the
hm              zmb     SER             ;   CPU in use; memory; swap; the
hs              zmb     SER             ;   Kernal's share of the CPU
hk              zmb     SER-2
ui_rec          zmb     UR_SIZE

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
