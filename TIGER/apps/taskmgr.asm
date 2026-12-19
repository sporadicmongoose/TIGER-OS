; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; taskmgr.asm - the Task Manager (0.725; a system tool, the system's own:
; docs/TIGER-Design-Document.md, "The Task Manager"). A desk accessory
; over whatever runs, the whole screen, its pages on the OS's notebook
; tabs (uitabs.inc, as System Info and Swap Files):
;   Tasks        the program, this accessory and TIGER's own parts, each
;                with its state and its memory
;   Performance  memory and swap: small live graphs at the left, the one
;                chosen large at the right over 60 seconds, its figures
;                under it (CPU and disk come with the scheduler and the
;                block layer: step 1 of the manager plan)
;   Devices      the I/O manager's device table (include/devtab.inc)
;   Modules      the Kernal, the drivers and the libraries loaded
; It samples once a second (appMain, on the clock's second) and redraws
; only the Performance page's live parts. Modelled on KDE Task Manager
; (a Windows 11-style task manager for Plasma) and Windows' own; TIGER's
; own code.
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
PT              equ     26              ; the page's area, under the tabs
PB              equ     188
NPAGES          equ     4
HN              equ     60              ; samples kept: a minute
GX              equ     84              ; the large graph: inner left,
GW              equ     120             ;   width (2 pixels a sample),
GT              equ     41              ;   top and bottom rows (80 tall)
GB              equ     120
BXL             equ     4               ; the small graphs' boxes
BXR             equ     76
BY0             equ     34              ;   the first one's top
BYH             equ     34              ;   one under the next
MD_H            equ     0               ; (kernal/modstub.asm's descriptor)
MD_NAME         equ     2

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

da_start        clr     page,pcr
                clr     sel,pcr
                lbsr    sample          ; a first sample
                lbsr    w_draw
                lda     seconds
                sta     lastsec,pcr
                leax    tick,pcr
                stx     appMain
                leax    click,pcr
                stx     otherPressVec
                rts

;----------------------------------------------------------------------
; once a second: a sample; the Performance page's live parts again
;----------------------------------------------------------------------
tick            lda     seconds
                cmpa    lastsec,pcr
                beq     tk_x
                sta     lastsec,pcr
                lbsr    sample
                lda     page,pcr
                cmpa    #1
                bne     tk_x
                lbra    pf_upd
tk_x            rts

;----------------------------------------------------------------------
; a press: the close box, a tab, or (Performance) a small graph
;----------------------------------------------------------------------
click           tst     <mouseData
                bmi     ck_x            ; (presses only)
                UI      UI_INCLOSE
                bcs     quit
                ldb     #NPAGES
                leax    s_tabs,pcr
                lbsr    p_tabhit
                tsta
                bmi     ck_pf
                cmpa    page,pcr
                beq     ck_x
                sta     page,pcr
                lbsr    tabs
                lbra    pg_draw
ck_pf           lda     page,pcr
                cmpa    #1
                bne     ck_x
                tst     sel,pcr         ; (0.729) CPU: "Show Kernal time"
                bne     ck_bx
                ldd     <mouseXPos
                cmpd    #GX
                blo     ck_bx
                cmpd    #GX+110
                bhi     ck_bx
                lda     <mouseYPos
                adda    #8
                suba    krow,pcr
                cmpa    #10
                bhs     ck_bx
                com     ktime,pcr
                lbra    pg_draw
ck_bx
                ldd     <mouseXPos
                cmpd    #BXR
                bhi     ck_x
                lda     <mouseYPos
                suba    #BY0
                bcs     ck_x
                clrb                    ; which box: (y - BY0) / BYH
ck_b            cmpa    #BYH
                blo     ck_s
                suba    #BYH
                incb
                bra     ck_b
ck_s            cmpb    #3              ; (CPU, memory, swap)
                bhs     ck_x
                cmpb    sel,pcr
                beq     ck_x
                stb     sel,pcr
                lbra    pg_draw
ck_x            rts
quit            jmp     RstrAppl

;----------------------------------------------------------------------
; the window, the tabs, the page
;----------------------------------------------------------------------
w_draw          lda     #WT
                sta     <r2L
                lda     #WB
                sta     <r2H
                ldd     #WL
                std     <r3
                ldd     #WR
                std     <r4
                leax    s_title,pcr
                UI      UI_WIN
                lda     #WT+10          ; (the title bar's bottom line)
                sta     ui_rec+UR_PGT,pcr
                bsr     tabs
                bra     pg_draw
tabs            lda     page,pcr
                ldb     #NPAGES
                leax    s_tabs,pcr
                lbra    p_tabs

pg_draw         clra                    ; the page's area white
                jsr     SetPattern
                lda     #PT
                sta     <r2L
                lda     #PB
                sta     <r2H
                ldd     #WL+2
                std     <r3
                ldd     #WR-3
                std     <r4
                jsr     Rectangle
                lda     page,pcr
                lbeq    pg_task
                deca
                lbeq    pg_perf
                deca
                lbeq    pg_dev
                lbra    pg_mod

;----------------------------------------------------------------------
; Tasks: name, state, memory
;----------------------------------------------------------------------
pg_task         lbsr    heads3
                lda     #PT+25
                sta     row,pcr
                leax    g_prog,pcr      ; Programs
                ldd     #6
                lbsr    puts
                lbsr    nl
                lda     app_h           ; the program running under this:
                cmpa    #$FF            ;   its pages (none: the deskTop's)
                bne     pt_a
                lda     dt_h
pt_a            sta     ph,pcr
                ldx     #0
                cmpa    #32
                bhs     pt_b
                ldx     #HANDLE_TAB     ; its module: at its first page
                lsla
                lsla
                lda     a,x             ; (MM_H_PAGE)
                clrb
                tfr     d,x
pt_b            lbsr    modname         ; (none found: "DESK TOP")
                ldd     #14
                lbsr    puts
                lbsr    t_run
                lda     ph,pcr
                cmpa    #32
                bhs     pt_n
                lbsr    hpages
                lbsr    t_kb
pt_n
                lbsr    nl
                leax    mod_name0,pcr   ; this one, an accessory
                ldd     #14
                lbsr    puts
                lbsr    t_run
                lda     da_h
                lbsr    hpages
                lbsr    t_kb
                lbsr    nl
                lbsr    nl
                leax    g_sys,pcr       ; TIGER's own
                ldd     #6
                lbsr    puts
                lbsr    nl
                leax    s_kern,pcr
                ldd     #14
                lbsr    puts
                leax    s_res,pcr
                ldd     #120
                lbsr    puts
                ldd     #(KERNAL_END-MM_BASE)/256
                lbsr    t_kb
                lda     devTab          ; the device table (0.722)
                beq     pt_c
                lbsr    nl
                leax    s_devt,pcr
                ldd     #14
                lbsr    puts
                leax    s_res,pcr
                ldd     #120
                lbsr    puts
                ldd     #1
                lbsr    t_kb
pt_c            tst     xc_on           ; the disk cache in extended RAM
                beq     pt_x
                lbsr    nl
                leax    s_xc,pcr
                ldd     #14
                lbsr    puts
                lbsr    t_run
pt_x            lda     #4              ; (0.733) the Scheduler's tasks
                jsr     Sched
                bcs     pt_y
                stx     tt,pcr
                stb     tn,pcr
                sta     tsz,pcr
                clr     tg,pcr          ; (the group's head: with the first)
pt_t            ldx     tt,pcr
                lda     ,x              ; TR_STATE: 0 free
                beq     pt_tn
                tst     tg,pcr
                bne     pt_th
                inc     tg,pcr
                lbsr    nl
                lbsr    nl
                leax    g_task,pcr
                ldd     #6
                lbsr    puts
pt_th           lbsr    nl
                ldx     tt,pcr
                ldx     2,x             ; TR_NAME
                ldd     #14
                lbsr    puts
                ldx     tt,pcr
                lda     ,x
                leax    s_run,pcr       ; 1 ready: Running; 2 Asleep
                cmpa    #1
                beq     pt_ts
                leax    s_slp,pcr
pt_ts           ldd     #120
                lbsr    puts
pt_tn           ldx     tt,pcr
                ldb     tsz,pcr
                abx
                stx     tt,pcr
                dec     tn,pcr
                bne     pt_t
pt_y            rts
tt              fdb     0
tn              fcb     0
tsz             fcb     0
tg              fcb     0
t_run           leax    s_run,pcr
                ldd     #120
                lbra    puts
; t_kb: D = pages: "nK" in the memory column (a quarter K a page)
t_kb            addd    #3
                lsra
                rorb
                lsra
                rorb
                pshs    d
                ldd     #190
                std     <r11
                puls    d
                lbsr    putn
                leax    s_k,pcr
                lbra    putsh

; the three columns' heads and the rule under them
heads3          lda     #PT+10
                sta     row,pcr
                leax    h_name,pcr
                ldd     #6
                lbsr    puts
                leax    h_state,pcr
                ldd     #120
                lbsr    puts
                leax    h_mem,pcr
                ldd     #190
                lbsr    puts
                lda     #PT+13
                lbra    rule

;----------------------------------------------------------------------
; Performance: the small graphs, the large one, the figures
;----------------------------------------------------------------------
; (0.725) drawn whole once; after, each second, only what changed: a
; column of a graph whose value moved, a figure that moved (a whole
; redraw took most of a second on a CoCo 2 and lost clicks)
pg_perf         lbsr    pf_titles
                lda     #$FF            ; nothing drawn yet: all of it
                leax    dg,pcr          ; (to the shown copies' end)
                leau    dg_end,pcr
                stu     gp,pcr
pp_f            sta     ,x+
                cmpx    gp,pcr
                blo     pp_f
                ldd     #$FFFF
                std     lfig,pcr
                std     lfig+2,pcr
                lbsr    pf_boxes
                lbsr    pf_graph
                lbra    pf_figs
pf_upd          lbsr    pf_boxes
                lbsr    pf_graph
                lbra    pf_figs

pf_titles       lda     #PT+11          ; the chosen one's name, the scale
                sta     row,pcr
                lda     sel,pcr
                lbsr    ser_of
                ldx     nm_l,pcr        ; (its long name)
pft_n           ldd     #GX
                lbsr    puts
                lda     #GT+5
                sta     row,pcr
                leax    s_100,pcr
                ldd     #GX+GW+4
                lbsr    puts
                lda     #(GT+GB)/2+3
                sta     row,pcr
                leax    s_50,pcr
                ldd     #GX+GW+4
                lbsr    puts
                lda     #GB+1
                sta     row,pcr
                leax    s_0p,pcr
                ldd     #GX+GW+4
                lbsr    puts
                lda     #GB+11
                sta     row,pcr
                leax    s_60s,pcr
                ldd     #GX
                lbsr    puts
                lda     #GT-1           ; the frame
                sta     <r2L
                lda     #GB+1
                sta     <r2H
                ldd     #GX-1
                std     <r3
                ldd     #GX+GW
                std     <r4
                lda     #$FF
                jmp     FrameRectangle

; the small graphs: memory, swap; the chosen one reversed. Drawn whole
; when their record says nothing is drawn (ds0/ds1 $FF); after, only the
; percent and the sparkline's columns that changed
pf_boxes        clr     bi,pcr
pfb_l           lda     bi,pcr
                ldb     #BYH
                mul
                addb    #BY0
                stb     by,pcr
                lda     bi,pcr          ; its series and what shows of it
                lbsr    ser_of
pfb_y           sty     gp,pcr
                stu     gq,pcr
                lda     ,u              ; (nothing shows: the box whole)
                cmpa    #$FF
                lbne    pfb_u
                clra
                jsr     SetPattern
                lbsr    b_rect
                jsr     Rectangle
                lbsr    b_rect
                lda     #$FF
                jsr     FrameRectangle
                lda     by,pcr
                adda    #9
                sta     row,pcr
                lda     bi,pcr
                lbsr    ser_of
                ldx     nm_s,pcr        ; (its short name)
pfb_n           ldd     #BXL+3
                lbsr    puts
                lbsr    b_sel           ; reversed if chosen
                ldu     gq,pcr          ; the percent: to be drawn
                lda     #$FE
                sta     HN,u
pfb_u           ldx     gp,pcr          ; the percent, if it moved
                ldu     gq,pcr
                ldb     rp,pcr
                lda     b,x
                cmpa    HN,u
                beq     pfb_s0
                sta     HN,u
                clra                    ; its place cleared
                jsr     SetPattern
                lda     by,pcr
                inca
                sta     <r2L
                adda    #10
                sta     <r2H
                ldd     #BXL+44
                std     <r3
                ldd     #BXR-1
                std     <r4
                jsr     Rectangle
                lda     by,pcr
                adda    #9
                sta     row,pcr
                ldx     gp,pcr
                lbsr    lastv
                clra
                pshs    d
                ldd     #BXL+48
                std     <r11
                puls    d
                lbsr    putn
                leax    s_pc,pcr
                lbsr    putsh
                lbsr    b_inv           ; (reversed if chosen)
pfb_s0          clr     gi,pcr          ; the sparkline: a pixel a sample,
pfb_s           ldx     gp,pcr          ;   14 rows; a column again only
                ldu     gq,pcr          ;   when its value moved
                ldb     gi,pcr
                lbsr    vat
                cmpa    b,u
                lbeq    pfb_z
                sta     b,u
                ldb     #36             ; (v x 36 / 256: 100 -> 14)
                mul
                sta     bh,pcr
                clra                    ; the column cleared
                jsr     SetPattern
                lda     by,pcr
                adda    #14
                sta     <r2L
                adda    #13
                sta     <r2H
                ldb     gi,pcr
                clra
                addd    #BXL+8
                std     <r3
                std     <r4
                jsr     Rectangle
                lda     bh,pcr          ; its bar
                beq     pfb_v
                lda     #1
                jsr     SetPattern
                lda     by,pcr
                adda    #27
                sta     <r2H
                suba    bh,pcr
                inca
                sta     <r2L
                jsr     Rectangle
pfb_v           lda     bi,pcr          ; reversed if chosen
                cmpa    sel,pcr
                bne     pfb_z
                lda     by,pcr
                adda    #14
                sta     <r2L
                adda    #13
                sta     <r2H
                ldb     gi,pcr
                clra
                addd    #BXL+8
                std     <r3
                std     <r4
                jsr     InvertRectangle
pfb_z           inc     gi,pcr
                lda     gi,pcr
                cmpa    #HN
                lblo    pfb_s
                inc     bi,pcr
                lda     bi,pcr
                cmpa    #3
                lblo    pfb_l
                rts
; the chosen box: its inside reversed (b_sel), or the percent's place (b_inv)
b_sel           lda     bi,pcr
                cmpa    sel,pcr
                bne     bs_x
                lbsr    b_rect
                inc     <r2L
                dec     <r2H
                ldd     <r3
                addd    #1
                std     <r3
                ldd     <r4
                subd    #1
                std     <r4
                jmp     InvertRectangle
bs_x            rts
b_inv           lda     bi,pcr
                cmpa    sel,pcr
                bne     bs_x
                lda     by,pcr
                inca
                sta     <r2L
                adda    #10
                sta     <r2H
                ldd     #BXL+44
                std     <r3
                ldd     #BXR-1
                std     <r4
                jmp     InvertRectangle
b_rect          lda     by,pcr
                sta     <r2L
                adda    #29
                sta     <r2H
                ldd     #BXL
                std     <r3
                ldd     #BXR
                std     <r4
                rts

; the large graph: the grid dotted, a bar a sample (grey, its top black);
; a column drawn again only when its value moved (dg: what shows)
pf_graph        lda     sel,pcr
                lbsr    ser_of
pfg_s           sty     gp,pcr
                clr     gi,pcr
pfg_l           lbsr    g_kern          ; (the Kernal's part: kv, 0 if none)
                ldx     gp,pcr
                leau    dg,pcr
                ldb     gi,pcr
                lbsr    vat
                cmpa    b,u
                bne     pfg_ch
                leau    dgk,pcr         ; (the bar's the same: its Kernal
                lda     kv,pcr          ;   part?)
                cmpa    b,u
                lbeq    pfg_n
pfg_ch          leau    dgk,pcr
                lda     kv,pcr
                sta     b,u
                leau    dg,pcr
                lbsr    vat
                sta     b,u
                ldb     #205            ; (v x 205 / 256: 100 -> 80)
                mul
                sta     bh,pcr
                ldb     gi,pcr          ; the column's x
                clra
                lslb
                rola
                addd    #GX
                std     gx,pcr
                clra                    ; cleared
                jsr     SetPattern
                lda     #GT
                sta     <r2L
                lda     #GB
                sta     <r2H
                ldd     gx,pcr
                std     <r3
                addd    #1
                std     <r4
                jsr     Rectangle
                lda     #GT+20          ; the grid's dots across it
pfg_h           sta     <r11L
                ldd     gx,pcr
                std     <r3
                addd    #1
                std     <r4
                lda     #$88
                jsr     HorizontalLine
                lda     <r11L
                adda    #20
                cmpa    #GB
                blo     pfg_h
                ldd     gx,pcr          ; a grid line up and down in it?
                subd    #GX
                andb    #$FE
pfg_m           cmpb    #20
                blo     pfg_q
                subb    #20
                bra     pfg_m
pfg_q           tstb
                bne     pfg_b
                ldd     gx,pcr
                cmpd    #GX
                beq     pfg_b
                std     <r4
                lda     #GT
                sta     <r3L
                lda     #GB
                sta     <r3H
                lda     #$88
                jsr     VerticalLine
pfg_b           lda     bh,pcr          ; the bar
                beq     pfg_n
                lda     #9              ; grey
                jsr     SetPattern
                lda     #GB
                sta     <r2H
                suba    bh,pcr
                inca
                sta     <r2L
                ldd     gx,pcr
                std     <r3
                addd    #1
                std     <r4
                jsr     Rectangle
                lda     <r2L            ; its top black
                sta     <r11L
                lda     #$FF
                jsr     HorizontalLine
                lda     kv,pcr          ; (0.729) the Kernal's part, black,
                ldb     #205            ;   at its foot
                mul
                tsta
                beq     pfg_k
                pshs    a
                lda     #1
                jsr     SetPattern
                lda     #GB
                sta     <r2H
                suba    ,s+
                inca
                sta     <r2L
                ldd     gx,pcr
                std     <r3
                addd    #1
                std     <r4
                jsr     Rectangle
pfg_k           lda     #9
                jsr     SetPattern
pfg_n           inc     gi,pcr
                lda     gi,pcr
                cmpa    #HN
                lblo    pfg_l
                rts

;----------------------------------------------------------------------
; ser_of (0.729): A = a graph (0 CPU, 1 memory, 2 swap) -> Y = its series,
; U = what shows of it (the small graph's copy), nm_s and nm_l its names
ser_of          pshs    a
                ldb     #HN
                mul
                leay    hc,pcr          ; (hc, hm, hs one after the other)
                leay    d,y
                lda     ,s
                ldb     #HN+1
                mul
                leau    ds0,pcr         ; (ds0, ds1, ds2 the same)
                leau    d,u
                puls    a
                pshs    y,u
                leax    s_cpu,pcr
                leay    s_pcpu,pcr
                tsta
                beq     so_x
                leax    s_mem,pcr
                leay    s_pmem,pcr
                deca
                beq     so_x
                leax    s_swp,pcr
                leay    s_pswp,pcr
so_x            stx     nm_s,pcr
                sty     nm_l,pcr
                puls    y,u,pc
; g_kern: kv = the Kernal's part of column gi (CPU, with Kernal time on);
; else 0
g_kern          clr     kv,pcr
                tst     sel,pcr
                bne     gk_x
                tst     ktime,pcr
                beq     gk_x
                leax    hk,pcr
                ldb     gi,pcr
                lbsr    vat
                sta     kv,pcr
gk_x            rts
; vat (0.729): X = a series (a ring of HN), B = a column -> A = its value:
; 0 for the gap ahead of the newest (the sweep), the sample there else
vat             pshs    b
                lda     rp,pcr
                inca
                cmpa    #HN
                blo     vt_1
                clra
vt_1            cmpa    ,s
                beq     vt_0
                lda     b,x
                puls    b,pc
vt_0            clra
                puls    b,pc
; lastv: X = a series -> B = its newest sample
lastv           ldb     rp,pcr
                ldb     b,x
                rts

; the figures under it
pf_figs         lda     sel,pcr         ; (only when a figure moved)
                bne     pff_m
                leax    hk,pcr          ; CPU: its use, the Kernal's part,
                lbsr    lastv           ;   the option
                pshs    b
                leax    hc,pcr
                lbsr    lastv
                puls    a
                tfr     d,x
                lda     ktime,pcr
                clrb
                bra     pff_q
pff_m           ldd     usedp,pcr
                ldx     slu,pcr
                deca
                beq     pff_q
                ldd     slu,pcr
                ldx     slt,pcr
pff_q           cmpd    lfig,pcr
                bne     pff_g
                cmpx    lfig+2,pcr
                bne     pff_g
                rts
pff_g           std     lfig,pcr
                stx     lfig+2,pcr
                clra
                jsr     SetPattern
                lda     #GB+14
                sta     <r2L
                lda     #PB
                sta     <r2H
                ldd     #GX
                std     <r3
                ldd     #WR-3
                std     <r4
                jsr     Rectangle
                lda     #GB+26
                sta     row,pcr
                lda     sel,pcr
                lbeq    pff_cpu
                deca
                lbne    pff_s
                leax    f_use,pcr       ; memory: in use, free, the space
                ldd     #GX
                lbsr    puts
                ldd     usedp,pcr
                lbsr    kb_here
                leax    f_free,pcr
                ldd     #GX+84
                lbsr    puts
                ldd     freep,pcr
                lbsr    kb_here
                lbsr    nl
                leax    f_space,pcr
                ldd     #GX
                lbsr    puts
                ldd     totp,pcr
                lbsr    kb_here
                lbsr    nl
                leax    f_cpu,pcr       ; the processor (as System Info)
                ldd     #GX
                lbsr    puts
                leax    s_6809,pcr
                ldd     #$FFFF
                fcb     $10,$43         ; COMD (6309) / COMA (6809)
                tstb
                bne     pff_c
                leax    s_6309,pcr
pff_c           lbra    putsh
pff_cpu         leax    f_use,pcr       ; (0.729) CPU: in use, the Kernal's
                ldd     #GX             ;   part, the processor, the option
                lbsr    puts
                leax    hc,pcr
                lbsr    lastv
                clra
                lbsr    putn
                leax    s_pc,pcr
                lbsr    putsh
                leax    f_kern,pcr
                ldd     #GX+84
                lbsr    puts
                leax    hk,pcr
                lbsr    lastv
                clra
                lbsr    putn
                leax    s_pc,pcr
                lbsr    putsh
                lbsr    nl
                leax    f_cpu,pcr
                ldd     #GX
                lbsr    puts
                leax    s_6809,pcr
                ldd     #$FFFF
                fcb     $10,$43         ; COMD (6309) / COMA (6809)
                tstb
                bne     pfc_c
                leax    s_6309,pcr
pfc_c           lbsr    putsh
                lbsr    nl
                lda     row,pcr         ; the option: a box, ticked when on
                sta     krow,pcr
                suba    #7
                sta     <r2L
                adda    #6
                sta     <r2H
                ldd     #GX
                std     <r3
                ldd     #GX+6
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                tst     ktime,pcr
                beq     pfc_t
                lda     #1
                jsr     SetPattern
                inc     <r2L
                inc     <r2L
                dec     <r2H
                dec     <r2H
                ldd     #GX+2
                std     <r3
                ldd     #GX+4
                std     <r4
                jsr     Rectangle
pfc_t           leax    f_ktime,pcr
                ldd     #GX+10
                lbra    puts
pff_s           leax    f_use,pcr       ; swap: in use, of all, areas
                ldd     #GX
                lbsr    puts
                ldd     slu,pcr
                lbsr    putn
                leax    f_of,pcr
                lbsr    putsh
                ldd     slt,pcr
                lbsr    putn
                leax    f_slots,pcr
                lbsr    putsh
                lbsr    nl
                leax    f_areas,pcr     ; swap files in use
                ldd     #GX
                lbsr    puts
                ldx     #sw_tab
                clra
                ldb     #4
pff_a           tst     SW_DRV,x
                bmi     pff_b
                inca
pff_b           leax    SW_ENT,x
                decb
                bne     pff_a
                tfr     a,b
                clra
                lbsr    putn
                lbsr    nl
                leax    f_xram,pcr      ; extra RAM blocks
                ldd     #GX
                lbsr    puts
                ldb     moohN
                clra
                lbra    putn
kb_here         addd    #3              ; D pages, as nK, here
                lsra
                rorb
                lsra
                rorb
                lbsr    putn
                leax    s_k,pcr
                lbra    putsh

;----------------------------------------------------------------------
; Devices: the device table
;----------------------------------------------------------------------
; (0.725) no drive letters: each device by its name ("FD0", "HD0") and
; the volume in it, read now (the I/O Library's IO_DEVINFO: its first
; sector), or "no disk"; its kind; under, its size as set and its flags
pg_dev          lda     #PT+10
                sta     row,pcr
                leax    h_dev,pcr
                ldd     #6
                lbsr    puts
                leax    h_vol,pcr
                ldd     #44
                lbsr    puts
                leax    h_kind,pcr
                ldd     #150
                lbsr    puts
                lda     #PT+13
                lbsr    rule
                lda     #PT+25
                sta     row,pcr
                lda     devTab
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
                ldx     gp,pcr          ; "FD0:", as the Amiga's "DF0:"
                leax    DE_SNAME,x
                ldd     #6
                lbsr    puts
                leax    s_colon,pcr
                lbsr    putsh
                ldx     gp,pcr          ; (2026-12-19) not a disk: the
                lda     DE_KIND,x       ;   printer, one line
                cmpa    #DK_DISK
                beq     pdv_dk
                leax    s_prn,pcr
                ldd     #44
                lbsr    puts
                lbsr    nl
                lbsr    nl
                lbra    pdv_n
pdv_dk          ldx     gp,pcr          ; the volume, or none
                lda     DE_FLAGS,x
                sta     dfl,pcr
                bita    #DF_MEDIA
                bne     pdv_v
                leax    s_nodisk,pcr
                bra     pdv_w
pdv_v           ldx     dvp,pcr
                tst     ,x
                bne     pdv_w
                leax    s_other,pcr     ; (a disk, not TIGER's)
pdv_w           ldd     #44
                lbsr    puts
                ldx     gp,pcr          ; its driver's kind
                ldb     DE_DRV,x
                cmpb    #DVK_VHD
                bls     pdv_k
                ldb     #DVK_VHD+1
pdv_k           lslb
                leax    kinds,pcr
                ldd     b,x
                leax    mod_start,pcr
                leax    d,x
                ldd     #150
                lbsr    puts
                lbsr    nl              ; under: its size as set, its flags
                ldd     #20
                std     <r11
                ldx     gp,pcr
                lda     DE_TRK,x
                beq     pdv_f
                tfr     a,b
                clra
                lbsr    putn
                leax    f_trk,pcr
                lbsr    putsh
                ldx     gp,pcr
                ldb     DE_SIDES,x
                clra
                lbsr    putn
                leax    f_sides,pcr
                lbsr    putsh
pdv_f           leax    fl_sys,pcr
                lda     #DF_SYS
                bsr     pdv_fl
                leax    fl_rem,pcr
                lda     #DF_REM
                bsr     pdv_fl
                leax    fl_swp,pcr
                lda     #DF_SWAP
                bsr     pdv_fl
                lbsr    nl
                lbsr    nl
pdv_n           inc     gi,pcr
                lda     gi,pcr
                cmpa    #DEV_MAX
                lblo    pdv_l
pdv_x           rts
pdv_no          leax    s_notab,pcr
                ldd     #6
                lbra    puts
pdv_fl          bita    dfl,pcr         ; X = a flag's word, A = its bit:
                beq     pdf_x           ;   written after the last, if set
                lbsr    putsh
pdf_x           rts

;----------------------------------------------------------------------
; Modules: the Kernal, the drivers, the libraries loaded
;----------------------------------------------------------------------
;----------------------------------------------------------------------
; Modules (0.727): by manager, each with its parts under it (only the
; parts loaded): the Kernal; the Memory Manager (virtual memory); the I/O
; Manager (its block layer, its calls, the device table, the drivers);
; the UI Manager (its calls, the Font Manager, the Toolkit, File Tools);
; the Sound Manager (its calls). Today's libraries are the managers' parts
; until the managers take them in
;----------------------------------------------------------------------
pg_mod          lbsr    heads3
                lda     #PT+24
                sta     row,pcr
                leax    s_kern,pcr      ; the Kernal
                ldd     #6
                lbsr    puts
                leax    s_res,pcr
                ldd     #120
                lbsr    puts
                ldd     #(KERNAL_END-MM_BASE)/256
                lbsr    t_kb
                leax    m_mem,pcr       ; the Memory Manager
                lbsr    pm_mgr
                ldx     #vm_desc
                leay    p_vm,pcr
                lbsr    pm_part
                leax    m_io,pcr        ; the I/O Manager
                lbsr    pm_mgr
                lbsr    nl              ;   its block layer (0.726)
                leax    p_blk,pcr
                ldd     #14
                lbsr    puts
                leax    s_res,pcr
                ldd     bv_rd
                cmpd    #rd_raw
                bne     pm_b
                leax    s_notl,pcr
pm_b            ldd     #120
                lbsr    puts
                ldx     #io_desc        ;   its calls
                leay    p_iocall,pcr
                lbsr    pm_part
                lda     devTab          ;   the device table
                beq     pm_t
                lbsr    nl
                leax    s_devt,pcr
                ldd     #14
                lbsr    puts
                leax    s_res,pcr
                ldd     #120
                lbsr    puts
                ldd     #1
                lbsr    t_kb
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
pm_new          lbsr    nl
                ldx     dvp,pcr
                leax    DV_NAME,x
                ldd     #14
                lbsr    puts
                leax    s_drv,pcr
                lbsr    putsh
                leax    s_res,pcr       ; the boot driver, in the Kernal's
                ldd     dvp,pcr         ;   room; the others in pages
                cmpd    #DRV_AREA
                beq     pm_r
                leax    s_load,pcr
pm_r            ldd     #120
                lbsr    puts
pm_dn           inc     gi,pcr
                lda     gi,pcr
                cmpa    #4
                blo     pm_d
                leax    m_ui,pcr        ; the UI Manager
                lbsr    pm_mgr
                ldx     #ui_desc
                leay    p_uicall,pcr
                lbsr    pm_part
                ldx     #fn_desc
                leay    p_font,pcr
                lbsr    pm_part
                ldx     #tk_desc
                leay    p_tk,pcr
                lbsr    pm_part
                ldx     #ft_desc
                leay    p_ft,pcr
                lbsr    pm_part
                leax    m_snd,pcr       ; the Sound Manager
                lbsr    pm_mgr
                ldx     #sn_desc
                leay    p_sncall,pcr
                lbra    pm_part

; pm_mgr: X = a manager's name, on a line of its own
pm_mgr          pshs    x
                lbsr    nl
                puls    x
                ldd     #6
                lbra    puts

; pm_part: X = a module's descriptor, Y = the part's name: a line under its
; manager when it is loaded (its state, its size)
pm_part         lda     MD_H,x
                cmpa    #$FF
                beq     pmp_x
                stx     dvp,pcr
                pshs    y
                lbsr    nl
                puls    x
                ldd     #14
                lbsr    puts
                ldx     dvp,pcr
                lda     MD_H,x
                cmpa    #$A0            ; in a block of extended RAM
                blo     pmp_p
                leax    s_xram,pcr
                ldd     #120
                lbra    puts
pmp_p           leax    s_load,pcr
                ldd     #120
                lbsr    puts
                ldx     dvp,pcr
                lda     MD_H,x
                lbsr    hpages
                lbra    t_kb
pmp_x           rts
m_mem           fcn     "Memory Manager"
m_io            fcn     "I/O Manager"
m_ui            fcn     "UI Manager"
m_snd           fcn     "Sound Manager"
p_vm            fcn     "Virtual memory"
p_blk           fcn     "Block layer"
p_iocall        fcn     "I/O calls"
p_uicall        fcn     "UI calls"
p_font          fcn     "Font Manager"
p_tk            fcn     "Toolkit"
p_ft            fcn     "File Tools"
p_sncall        fcn     "Sound calls"
s_drv           fcn     " driver"
s_notl          fcn     "Not loaded"

;----------------------------------------------------------------------
; the numbers: VMInfo once a second, into the histories (percent)
;----------------------------------------------------------------------
sample          lda     rp,pcr          ; (0.729) the next place in the rings
                inca
                cmpa    #HN
                blo     sm_r
                clra
sm_r            sta     rp,pcr
                pshs    cc              ; the CPU: the Kernal's
                orcc    #CC_I           ;   samples since the last, taken
                ldx     #cpu_s          ;   and cleared together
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
                puls    cc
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
                cmpa    #PB             ; (past the page's foot: nothing)
                bhi     pt_skip
                sta     <r1H
                jmp     PutString
pt_skip         rts
; putn: D = a number, at r11 (left-aligned, no leading zeroes)
putn            std     <r0
                lda     row,pcr
                cmpa    #PB
                bhi     pt_skip
                sta     <r1H
                lda     #$C0
                jmp     PutDecimal
nl              lda     row,pcr
                adda    #11
                sta     row,pcr
                rts
; rule: A = the row: a line across the page
rule            sta     <r11L
                ldd     #WL+4
                std     <r3
                ldd     #WR-5
                std     <r4
                lda     #$FF
                jmp     HorizontalLine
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
modname         leay    nmbuf,pcr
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
                leax    nmbuf,pcr
                rts
mn_q            leax    s_dtop,pcr      ; (no module there: the deskTop)
mn_ql           lda     ,x+
                sta     ,y+
                bne     mn_ql
                leax    nmbuf,pcr
                rts

                include "uitabs.inc"

;----------------------------------------------------------------------
s_title         fcn     "Task Manager"
mod_name0       fcn     "Task Manager"
s_tabs          fcn     "Tasks"
                fcn     "Performance"
                fcn     "Devices"
                fcn     "Modules"
h_name          fcn     "Name"
h_state         fcn     "State"
h_mem           fcn     "Memory"
h_dev           fcn     "Device"
h_vol           fcn     "Volume"
h_kind          fcn     "Kind"
g_prog          fcn     "Programs"
g_sys           fcn     "TIGER"
g_task          fcn     "Background tasks"
s_slp           fcn     "Asleep"
s_run           fcn     "Running"
s_res           fcn     "Resident"
s_load          fcn     "Loaded"
s_xram          fcn     "Extended RAM"
s_kern          fcn     "Kernal"
s_dtop          fcn     "DESK TOP"
s_devt          fcn     "Device table"
s_xc            fcn     "Disk cache"
s_k             fcn     "K"
s_colon         fcn     ":"
s_pc            fcn     "%"
s_mem           fcn     "Memory"
s_cpu           fcn     "CPU"
s_pcpu          fcn     "CPU use"
s_swp           fcn     "Swap"
s_pmem          fcn     "Memory use"
s_pswp          fcn     "Swap use"
s_100           fcn     "100%"
s_50            fcn     "50%"
s_0p            fcn     "0%"
s_60s           fcn     "60 seconds"
f_use           fcn     "In use: "
f_kern          fcn     "Kernal: "
f_ktime         fcn     "Show Kernal time"
f_free          fcn     "Free: "
f_space         fcn     "Programs' space: "
f_cpu           fcn     "Processor: "
f_of            fcn     " of "
f_slots         fcn     " pages"
f_areas         fcn     "Swap files: "
f_xram          fcn     "Extra RAM blocks: "
f_trk           fcn     " tracks, "
f_sides         fcn     " sides"
fl_sys          fcn     "   system"
fl_rem          fcn     "   removable"
fl_swp          fcn     "   swap"
s_nodisk        fcn     "(no disk)"
s_prn           fcn     "Printer (serial port)"
s_other         fcn     "(not a TIGER disk)"
s_notab         fcn     "No device table"
s_6809          fcn     "6809"
s_6309          fcn     "6309"
kinds           fdb     k_fd,k_dw,k_bk,k_ide,k_hd,k_sdc,k_msd,k_vhd,k_unk
k_fd            fcn     "Floppy"
k_dw            fcn     "DriveWire"
k_bk            fcn     "Becker"
k_ide           fcn     "IDE"
k_hd            fcn     "Hard drive image"
k_sdc           fcn     "CoCo SDC"
k_msd           fcn     "MOOH SD card"
k_vhd           fcn     "Virtual hard disk"
k_unk           fcn     "?"

page            fcb     0
sel             fcb     0
lastsec         fcb     0
row             fcb     0
bi              fcb     0
by              fcb     0
gi              fcb     0
dfl             fcb     0
kv              fcb     0
rp              fcb     HN-1            ; the rings' newest place
krow            fcb     0               ; the option's row (its click)
ktime           fcb     0               ; Kernal time shown (an option)
nm_s            fdb     0
nm_l            fdb     0
cpu_c           fdb     0,0,0           ; the samples taken: idle, Kernal,
                                        ;   programs
bh              fcb     0
gx              fdb     0
gq              fdb     0
lfig            fdb     0,0
ph              fcb     0
gp              fdb     0
dvp             fdb     0
vbuf            zmb     33              ; (0.734) a volume's name
totp            fdb     0
freep           fdb     0
usedp           fdb     0
slt             fdb     0
slu             fdb     0
pu              fdb     0
pa              fdb     0
pacc            fdb     0
pcnt            fcb     0
nmbuf           zmb     26
hc              zmb     HN              ; (0.729) the CPU in use, a minute
hm              zmb     HN              ; memory, a minute of it
hs              zmb     HN              ; swap
dg              zmb     HN              ; what shows: the large graph,
ds0             zmb     HN+1            ;   the small ones (and their
ds1             zmb     HN+1            ;   percents), $FF: not drawn
ds2             zmb     HN+1
dgk             zmb     HN              ; the CPU bars' Kernal parts shown
dg_end
hk              zmb     HN              ; the Kernal's share of the CPU
ui_rec          zmb     UR_SIZE

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
