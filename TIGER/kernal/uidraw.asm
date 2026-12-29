; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; uidraw.asm - TIGER's UI (0.525; docs/ui-design.md): the shapes every
; box is drawn with. (0.713) TigerDraw (docs/tigerdraw.md): the shapes are
; scripts - GraphicsString with TIGER's commands - in the theme (thmPtr),
; else the Kernal's own (td_k*, plain and square, before Start-up loads
; the theme).
;
; RoundBox (TIGER): r2L/r2H rows, r3/r4 columns: a white box with a black
; frame; A bit 0 set: its shadow, right and below. Script TDS_BOX with
; flags A. r2-r4 and the pattern are kept.
;----------------------------------------------------------------------
k_RoundBox      pshs    a
                tfr     a,b
                lda     #TDS_BOX
                bsr     k_TigerDraw
                puls    a,pc

;----------------------------------------------------------------------
; TigerDraw (TIGER, 0.713): A = a script (TDS_*), B = its flags (what its
; TD_IF commands test), r2L/r2H rows, r3/r4 columns = the box its
; coordinates are measured from. r0, r2-r4 and the pattern are kept.
; (2026-12-20) The scripts' interpreter is the "TigerDraw" module
; (apps/tdraw.asm), loaded on the first box and kept (in the pool, let go
; only when room is wanted: dt_evict, after the deskTop); if it cannot
; be loaded, a box is drawn plain (white, a black frame) and the other
; scripts not at all: then carry set (2026-12-22: the caller can draw its
; own plain shape; md_load never lets the UI Library go for it).
;----------------------------------------------------------------------
k_TigerDraw     pshs    d
                bsr     tdk_go
                bcs     tdk_f
                puls    d,pc
tdk_go          pshs    d,x,y,u         ; (md_go's stack: the caller's
                lda     #$FF            ; (2026-12-22: the Display Manager
tdk_g1          sta     tkIx            ;   module: $FF a script, $FE load
                clrb                    ;   Display Calls; registers, return)
                ldx     #td_desc
                lbra    md_go
tdk_g2          pshs    d,x,y,u
                bra     tdk_g1
tdk_f           puls    d
                tsta                    ; TDS_BOX: plain
                bne     tdk_x
                ldx     <curPattern
                pshs    x
                clra
                lbsr    k_SetPattern
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                puls    x
                stx     <curPattern
tdk_x           rts
td_desc         fcb     $FF,1           ; (2026-12-22: the pool; 2026-12-23: a
                fdb     s_tdmod         ;   MOOH makes it a window library,
                                        ;   start.asm; td_evict lets a pool
                                        ;   copy go)
                fdb     0
s_tdmod         fcn     "Display Manager"

; sv_try (0.719; 2026-12-07: a full 6K box on a stock 64K, as
; GEOS's 6+6K; borrowed, not kept): db_fits, a box bigger than the 3K area
; and no extended RAM block free. Carry clear: it may open - what the area
; cannot hold (its rows that fit go there first) fits in free pages of the
; program pool now (a trial: taken and given back; sv_pool takes them for
; real as the box opens), or the program under it can redraw (recoverVector).
; Carry set: refused.
sv_try          ldd     sv_nb           ; the box's bytes
                subd    #SV_END-9       ;   less what the area has left
                addd    sv_sp
                addd    #255+32         ;   (a page's rounding, a row's slack)
                tfr     a,b             ; B: the pages
                pshs    b               ; (mm_alloc changes B)
                lbsr    mm_alloc
                puls    b               ;   (CC as mm_alloc left it)
                bcs     svt_rv
                lbsr    mm_rel
                andcc   #$FE
                rts
svt_rv          ldx     recoverVector
                bne     svt_ok
                orcc    #1
                rts
svt_ok          andcc   #$FE
                rts

; sv_pool (0.535; saveunder.asm's sv_push): an area too big for the 3K
; area and no extended RAM free: the rows that fit go there, the others
; into pages of the program pool, if they are free (Notepad and the panels
; beside the deskTop on a stock CoCo 2). X = the entry's start -> carry
; clear, B = 3, X = where its trailer goes; carry set: no pages
sv_pool         ldd     #SV_END-9       ; k: the rows that fit here
svp_3           equ     sv_pool         ; (0.680: mw_init)
                pshs    x
                subd    ,s++
                clr     sv_k
svp_k           subb    sv_nw
                sbca    #0
                bcs     svp_n
                inc     sv_k
                bra     svp_k
svp_n           lda     <r2H            ; the others' pages
                suba    <r2L
                inca
                suba    sv_k
                ldb     sv_nw
                mul
                addd    #255
                tfr     a,b
                pshs    b,x
                lbsr    mm_alloc
                bcs     svp_f
                ldu     1,s             ; the entry: the pages' address, count
                stx     ,u
                lda     ,s
                sta     2,u
                lda     <r2H
                pshs    a
                lda     <r2L
                adda    sv_k
                pshs    a               ; ,s the first pool row, 1,s r2H
                tst     sv_k
                beq     svp_p
                deca
                sta     <r2H            ; the first k rows here
                pshs    x
                leax    3,u
                lbsr    sv_rows
                stx     5,s             ; (where k goes)
                puls    x
                bra     svp_q
svp_p           leau    3,u
                stu     3,s
svp_q           lda     ,s              ; the others there
                ldb     <r2L
                pshs    b
                sta     <r2L
                lda     2,s
                sta     <r2H
                lbsr    sv_rows
                puls    b
                stb     <r2L
                puls    d               ; (the first pool row, r2H)
                stb     <r2H
                puls    b,x             ; X: where k goes
                lda     sv_k
                sta     ,x+
                ldb     #3
                andcc   #$FE
                rts
svp_f           puls    b,x,pc
