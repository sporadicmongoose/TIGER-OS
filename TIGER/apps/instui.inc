; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; instui.inc - Install TIGER's window (2026-12-27), in the look of "Set up
; TIGER" (apps/setup.asm): the steps at the left with a tick by each one
; done, a page, the buttons in the foot. ENTER is the solid button, BREAK
; the other one, up and down choose, P opens Partitions, K keeps the files.
;
;   Drive    the hard drives that answer
;   Space    the TIGER partitions of the drive's table, or all of a drive
;            without one; Partitions... opens that tool and it comes back
;            here (utilCmd IU_RET both ways, utilDrive the drive)
;   Copy     what will happen, then the copy with its bar, then the next
;            disks: they are looked for in every floppy drive by their names
;   Finish
; The work itself: apps/install.inc, on File Copy's engine.
;----------------------------------------------------------------------
IU_RET          equ     $49             ; ("I")
X0              equ     16              ; the box
X1              equ     239
Y0              equ     28
Y1              equ     163
SIDE            equ     X0+56           ; the steps' right edge
PX              equ     SIDE+8          ; the page
PR              equ     X1-8
BL              equ     Y0+25           ; its heading's baseline
LY              equ     BL+9            ; its list: the first row's top
LH              equ     12
FY              equ     Y1-15           ; the foot's buttons
RX              equ     X1-58
PBY             equ     Y1-35           ; the Partitions button
BARW            equ     140
TGMAX           equ     5
TGSZ            equ     3+3+17          ; a place: start, size, name
NDISK           equ     3               ; the set's disks

S_DRV           equ     0               ; the states
S_SPC           equ     1
S_RDY           equ     2
S_CPY           equ     3
S_NXT           equ     4
S_FIN           equ     5

app_start       lda     utilCmd
                clr     utilCmd
                pshs    a
                clr     st,pcr
                leau    dl,pcr          ; the drives that are no floppy
                ldx     #driveType
                clrb
ia_l            cmpb    numDrives
                bhs     ia_d
                lda     b,x
                anda    #DRV_KIND
                beq     ia_n
                cmpa    #DRK_PSG
                bhs     ia_n
                stb     ,u+
                inc     nd,pcr
ia_n            incb
                bra     ia_l
ia_d            puls    a
                cmpa    #IU_RET         ; back from Partitions: the same drive
                bne     ia_s
                leau    dl,pcr
                clrb
ia_f            cmpb    nd,pcr
                bhs     ia_s
                lda     b,u
                cmpa    utilDrive
                beq     ia_g
                incb
                bra     ia_f
ia_g            stb     di,pcr
                lbsr    targets
                inc     st,pcr          ; (S_SPC)
ia_s            clr     utilDrive
                lbsr    draw_all
                leax    p_click,pcr
                stx     otherPressVec
                leax    p_key,pcr
                stx     keyVector
                rts

;----------------------------------------------------------------------
; drawing
;----------------------------------------------------------------------
draw_all        lda     #2
                jsr     SetPattern
                clra
                ldb     #191
                ldx     #0
                ldy     #255
                lbsr    rect
                lda     #Y1+2           ; the shadow
                ldb     #Y0+2
                std     sr,pcr
                ldd     #X0+2
                std     sr+2,pcr
                ldd     #X1+2
                std     sr+4,pcr
                lda     #1
                jsr     SetPattern
                lbsr    shape
                lda     #Y1
                ldb     #Y0
                std     sr,pcr
                ldd     #X0
                std     sr+2,pcr
                ldd     #X1
                std     sr+4,pcr
                lbsr    rbox
                leax    s_title,pcr
                ldy     #X0+8
                lda     #Y0+8
                lbsr    text
                lda     #Y0+3           ; the title: white on black
                ldb     #Y0+11
                ldx     #X0+1
                ldy     #X1-1
                lbsr    rset
                jsr     InvertRectangle
                lda     #Y0+1
                ldb     #Y0+2
                ldx     #X0+3
                ldy     #X1-3
                lbsr    rset
                jsr     InvertRectangle
                lda     #Y1-18
                ldx     #X0
                ldy     #X1
                lbsr    hline
                lda     #1
                jsr     SetPattern
                lda     #Y0+12
                ldb     #Y1-19
                ldx     #SIDE
                ldy     #SIDE
                lbsr    rect

; draw_pg: the steps, the state's page, the foot
draw_pg         clra
                jsr     SetPattern
                lda     #Y0+12
                ldb     #Y1-19
                ldx     #X0+1
                ldy     #SIDE-1
                lbsr    rect
                lbsr    clr_pg
                clr     i,pcr
                lda     #Y0+17
                sta     ty,pcr
dp_st            leax    s_steps,pcr
                lda     i,pcr
                lbsr    nth
                ldy     #X0+15
                lda     ty,pcr
                adda    #8
                lbsr    text
                bsr     step            ; A = the state's step
                cmpa    i,pcr
                blo     dp_nx
                bne     dp_tk
                lda     ty,pcr          ; this one: reversed
                tfr     a,b
                addb    #11
                ldx     #X0+1
                ldy     #SIDE-1
                lbsr    rset
                jsr     InvertRectangle
                bra     dp_nx
dp_tk            ldx     #X0+4           ; done: a tick
                lda     ty,pcr
                adda    #2
                lbsr    tick
dp_nx            lda     ty,pcr
                adda    #15
                sta     ty,pcr
                inc     i,pcr
                lda     i,pcr
                cmpa    #4
                blo     dp_st
                bsr     foot
                lda     st,pcr
                lsla
                leax    pages,pcr
                ldd     a,x
                leax    mod_start,pcr
                jmp     d,x
pages           fdb     pg_drv-mod_start,pg_spc-mod_start,pg_rdy-mod_start
                fdb     pg_cpy-mod_start,pg_nxt-mod_start,pg_fin-mod_start
step            ldb     st,pcr
                leax    stp_t,pcr
                lda     b,x
                rts
stp_t           fcb     0,1,2,2,2,3
clr_pg          clra
                jsr     SetPattern
                lda     #Y0+12
                ldb     #Y1-19
                ldx     #SIDE+1
                ldy     #X1-1
                lbra    rect

; foot: the state's two buttons (none while it copies)
foot            clra
                jsr     SetPattern
                lda     #Y1-17
                ldb     #Y1-2
                ldx     #X0+4
                ldy     #X1-4
                lbsr    rect
                leax    s_left,pcr
                lda     st,pcr
                lbsr    nth
                tst     ,x
                beq     ft_r
                ldy     #PX
                ldd     #44
                bsr     btn
ft_r            lbsr    can_r
                bcs     ft_x
                leax    s_right,pcr
                lda     st,pcr
                lbsr    nth
                tst     ,x
                beq     ft_x
                ldy     #RX
                ldd     #52
                bsr     btn
                lbsr    rb_in           ; the one ENTER takes: solid
                ldx     #InvertRectangle
                lbra    shape_x
ft_x            rts
; can_r: carry clear if there is something to go on with
can_r           lda     st,pcr
                bne     cr_1
                tst     nd,pcr
                beq     cr_n
cr_1            cmpa    #S_SPC
                bne     cr_y
                tst     tg_n,pcr
                beq     cr_n
cr_y            andcc   #$FE
                rts
cr_n            orcc    #1
                rts

; btn: X = its name, Y = its left, D = its width: a button in the foot;
; btn_a: at the top bt
btn             pshs    a
                lda     #FY
                sta     bt,pcr
                puls    a
btn_a           pshs    x
                sty     sr+2,pcr
                leay    d,y
                sty     sr+4,pcr
                lda     bt,pcr
                sta     sr+1,pcr
                adda    #12
                sta     sr,pcr
                lbsr    rbox
                ldx     ,s
                lbsr    strw
                pshs    d
                ldd     sr+2,pcr
                addd    sr+4,pcr
                addd    #2
                subd    ,s++
                lsra
                rorb
                tfr     d,y
                puls    x
                lda     bt,pcr
                adda    #8
                lbra    text

; head: X = the page's heading, a line under it
head            ldy     #PX
                lda     #BL
                lbsr    text
                lda     #BL+4
                ldx     #PX
                ldy     #PR
                lbra    hline
; para: X = strings one after another, an empty one last, from the baseline A
para            sta     ty,pcr
pa_l            tst     ,x
                beq     pa_x
                pshs    x
                ldy     #PX
                lda     ty,pcr
                lbsr    text
                lda     ty,pcr
                adda    #10
                sta     ty,pcr
                puls    x
pa_n            tst     ,x+
                bne     pa_n
                bra     pa_l
pa_x            rts
; say_err: what went wrong, if something did, over the foot's line
say_err         ldd     err,pcr
                beq     pa_x
                leax    mod_start,pcr
                leax    d,x
                ldy     #PX
                lda     #Y1-22
                lbra    text

; row: A = a row of the list, X -> its name, U -> its size (3 bytes), B not
; 0: the chosen one
row             pshs    a,b,u
                ldb     #LH
                mul
                addb    #LY
                stb     ry,pcr
                ldy     #PX+4
                lda     ry,pcr
                adda    #8
                lbsr    text
                puls    a,b,u
                pshs    b
                ldy     #PR-34
                lda     ry,pcr
                adda    #8
                lbsr    size
                puls    b
                tstb
                beq     pa_x
; inv_row: the list's row at ry
inv_row         lda     ry,pcr
                tfr     a,b
                addb    #LH-1
                ldx     #PX
                ldy     #PR
                lbsr    rset
                jmp     InvertRectangle

; size: U -> 3 bytes (sectors), Y = x, A = a baseline: "720K", "15M"
size            pshs    a,y
                ldd     ,u              ; / 4: K
                std     n3,pcr
                lda     2,u
                sta     n3+2,pcr
                bsr     half
                bsr     half
                leax    s_k,pcr
                tst     n3,pcr
                bne     sz_m
                ldd     n3+1,pcr
                cmpd    #4096
                blo     sz_p
sz_m            ldd     n3+1,pcr        ; / 1024, to the nearest
                addd    #512
                std     n3+1,pcr
                bcc     sz_m1
                inc     n3,pcr
sz_m1           ldb     #10
sz_d            bsr     half
                decb
                bne     sz_d
                leax    s_m,pcr
sz_p            puls    a,y
                pshs    x
                sty     <r11
                sta     <r1H
                ldd     n3+1,pcr
                std     <r0
                lda     #$C0
                jsr     PutDecimal
                puls    x
                stx     <r0
                jmp     PutString
half            lsr     n3,pcr
                ror     n3+1,pcr
                ror     n3+2,pcr
                rts

;----------------------------------------------------------------------
; the pages
;----------------------------------------------------------------------
pg_drv          leax    s_h1,pcr
                lbsr    head
                tst     nd,pcr
                bne     pd_1
                leax    s_none,pcr
                lda     #BL+20
                lbra    para
pd_1            clr     i,pcr
pd_l            ldb     i,pcr
                leax    dl,pcr
                lda     b,x
                pshs    a
                leax    in_nm,pcr       ; "HD0:"
                lbsr    sn_put
                puls    b
                ldx     #driveType      ; and its kind
                lda     b,x
                anda    #DRV_KIND
                lsra
                lsra
                lsra
                lsra
                leax    s_kinds,pcr
                lbsr    nth
                pshs    x
                lda     i,pcr
                ldb     #LH
                mul
                addb    #LY
                stb     ry,pcr
                leax    in_nm,pcr
                ldy     #PX+4
                lda     ry,pcr
                adda    #8
                lbsr    text
                puls    x
                ldy     #PX+40
                lda     ry,pcr
                adda    #8
                lbsr    text
                lda     i,pcr
                cmpa    di,pcr
                bne     pd_n
                lbsr    inv_row
pd_n            inc     i,pcr
                lda     i,pcr
                cmpa    nd,pcr
                blo     pd_l
                lbra    say_err

pg_spc          leax    s_h2,pcr        ; "Where on HD0:?"
                leay    in_t1,pcr
                lbsr    in_msg
                leax    in_t1,pcr
                lbsr    head
                tst     tg_n,pcr
                bne     ps_1
                leax    s_foreign,pcr
                tst     frn,pcr
                bne     ps_m
                leax    s_notig,pcr
ps_m            lda     #BL+18
                lbsr    para
                bra     ps_b
ps_1            clr     i,pcr
ps_l            bsr     tg_at           ; U -> place i
                leax    6,u
                leau    3,u
                clrb
                lda     i,pcr
                cmpa    ti,pcr
                bne     ps_2
                incb
ps_2            lbsr    row
                inc     i,pcr
                lda     i,pcr
                cmpa    tg_n,pcr
                blo     ps_l
ps_b            tst     frn,pcr
                bne     ps_e
                lda     #PBY
                sta     bt,pcr
                leax    s_parts2,pcr
                ldy     #PX
                ldd     #68
                lbsr    btn_a
ps_e            rts                     ; (an error: by p_next, in the foot)
; tg_at: U -> place i (tg_a: place A)
tg_at           lda     i,pcr
tg_a            ldb     #TGSZ
                mul
                leau    tg_t,pcr
                leau    d,u
                rts

pg_rdy          leax    s_h3,pcr
                lbsr    head
                lda     ti,pcr
                bsr     tg_a
                leax    6,u
                leau    3,u
                clra
                clrb
                lbsr    row
                tst     has,pcr
                bne     pr_h
                leax    s_erase,pcr
                lda     #BL+32
                lbsr    para
                lbra    say_err
pr_h            leax    s_has,pcr
                lda     #BL+32
                lbsr    para
                lda     #BL+47          ; the check box
                ldb     #BL+55
                ldx     #PX
                ldy     #PX+8
                lbsr    rset
                lda     #$FF
                jsr     FrameRectangle
                leax    s_keep,pcr
                ldy     #PX+12
                lda     #BL+55
                lbsr    text
                leax    s_kept,pcr
                tst     keep,pcr
                beq     pr_e
                pshs    x
                ldx     #PX+1
                lda     #BL+48
                lbsr    tick
                puls    x
                bra     pr_p
pr_e            leax    s_erase,pcr
pr_p            lda     #BL+69
                lbsr    para
                lbra    say_err

pg_cpy          leax    s_h4,pcr
                lbsr    head
                leax    s_prep,pcr
                ldy     #PX
                lda     #BL+20
                lbsr    text
                lda     #BL+30          ; the bar's frame
                ldb     #BL+40
                ldx     #PX
                ldy     #PX+BARW+3
                lbsr    rset
                lda     #$FF
                jsr     FrameRectangle
                leax    s_wait,pcr
                lda     #BL+58
                lbra    para

pg_nxt          leax    s_h5,pcr        ; "Put in disk 2"
                leay    in_t1,pcr
                lda     dn,pcr
                lbsr    in_num
                leax    in_t1,pcr
                lbsr    head
                leax    s_disks,pcr
                lda     dn,pcr
                suba    #2
                lbsr    nth
                ldy     #PX
                lda     #BL+20
                lbsr    text
                leax    s_any,pcr
                lda     #BL+36
                lbsr    para
                lbra    say_err

pg_fin          leax    s_dn1,pcr       ; "TIGER is on HD0:"
                leay    in_t1,pcr
                lbsr    in_msg
                leax    in_t1,pcr
                lbsr    head
                leax    s_nob,pcr
                tst     in_nob,pcr
                bne     pf_s
                leax    s_sdc,pcr
                lda     in_kind,pcr
                cmpa    #DRK_SDC
                beq     pf_s
                leax    s_this,pcr
pf_s            lda     #BL+20
                lbra    para

;----------------------------------------------------------------------
; the drive's places for TIGER: in_d = dl[di]; tg_t, tg_n; frn: another
; system's drive, left alone; its dv_part entry put back
;----------------------------------------------------------------------
targets         clr     tg_n,pcr
                clr     ti,pcr
                clr     frn,pcr
                ldb     di,pcr
                leax    dl,pcr
                lda     b,x
                sta     in_d,pcr
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                stb     in_kind,pcr
                leax    in_nm,pcr
                lbsr    sn_put
                lda     in_d,pcr
                jsr     SetDevice
                lbsr    part_x          ; X -> its dv_part entry
                ldd     ,x
                std     was,pcr
                lda     2,x
                sta     was+2,pcr
                clr     ,x
                clr     1,x
                clr     2,x
                ldd     #0
                lbsr    in_rd
                pshs    cc
                lbsr    part_x
                ldd     was,pcr
                std     ,x
                lda     was+2,pcr
                sta     2,x
                jsr     xc_inval
                puls    cc
                lbcs    tg_f            ; (it does not answer)
                leau    mod_end+DIRO,pcr
                ldd     ,u
                cmpd    #$5450          ; "TPT1"
                bne     tg_w
                ldd     2,u
                cmpd    #$5431
                bne     tg_w
                ldb     5,u             ; its TIGER partitions
                leau    $20,u
tg_l            tstb
                beq     tg_x
                pshs    b
                lda     ,u
                cmpa    #$54
                bne     tg_n1
                lda     tg_n,pcr
                cmpa    #TGMAX
                bhs     tg_n1
                pshs    u
                lbsr    tg_a
                tfr     u,y
                puls    u
                leax    2,u             ; its start and size
                ldb     #6
tg_c            lda     ,x+
                sta     ,y+
                decb
                bne     tg_c
                leax    $0C,u           ; its name
                ldb     #16
tg_c2           lda     ,x+
                sta     ,y+
                decb
                bne     tg_c2
                clr     ,y
                inc     tg_n,pcr
tg_n1           leau    32,u
                puls    b
                decb
                bra     tg_l
tg_w            lda     was,pcr         ; no table: another system's drive, or
                inca                    ;   all of it
                beq     tg_f
                lbsr    in_cap
                ldd     f_tot,pcr
                beq     tg_f
                leau    tg_t,pcr
                std     4,u
                clr     3,u
                ldd     was,pcr
                std     ,u
                lda     was+2,pcr
                sta     2,u
                leax    s_whole,pcr
                leay    6,u
tg_wn           lda     ,x+
                sta     ,y+
                bne     tg_wn
                inc     tg_n,pcr
tg_x            rts
tg_f            inc     frn,pcr
                rts
part_x          ldb     in_d,pcr
                lda     #3
                mul
                ldx     #dv_part
                leax    d,x
                rts

;----------------------------------------------------------------------
; keys and clicks
;----------------------------------------------------------------------
p_key           lda     keyData
                cmpa    #CR
                lbeq    p_right
                cmpa    #KEY_STOP
                lbeq    p_left
                cmpa    #KEY_ESC
                lbeq    p_left
                cmpa    #KEY_LEFT
                lbeq    p_left
                cmpa    #KEY_RIGHT
                lbeq    p_right
                cmpa    #KEY_UP
                beq     k_up
                cmpa    #KEY_DOWN
                beq     k_dn
                anda    #$DF
                cmpa    #'P
                lbeq    p_parts
                cmpa    #'K
                lbeq    p_keep
k_x             rts
k_up            bsr     list            ; X -> the choice, B = how many
                bcs     k_x
                lda     ,x
                beq     k_x
                deca
                bra     k_set
k_dn            bsr     list
                bcs     k_x
                lda     ,x
                inca
; k_set: A = the row chosen, X, B as list gives them
k_set           pshs    b
                cmpa    ,s+
                bhs     k_x
                cmpa    ,x
                beq     k_x
                sta     ,x
                lbra    draw_pg
list            leax    di,pcr
                ldb     nd,pcr
                lda     st,pcr
                beq     ls_y
                leax    ti,pcr
                ldb     tg_n,pcr
                cmpa    #S_SPC
                beq     ls_y
                orcc    #1
                rts
ls_y            andcc   #$FE
                rts

p_click         tst     <mouseData      ; presses only
                bmi     k_x
                lda     <mouseXPos
                bne     k_x
                lda     <mouseYPos
                ldb     <mouseXPos+1
                cmpa    #FY
                blo     pc_l
                cmpa    #FY+12
                bhi     k_x
                cmpb    #RX
                blo     pc_f
                cmpb    #RX+52
                lbls    p_right
                rts
pc_f            cmpb    #PX
                blo     k_x
                cmpb    #PX+44
                lbls    p_left
                rts
pc_l            cmpb    #PX
                blo     k_x
                ldb     st,pcr
                cmpb    #S_RDY          ; the check box and its text
                bne     pc_p
                cmpa    #BL+45
                blo     k_x
                cmpa    #BL+57
                bls     p_keep
                rts
pc_p            cmpb    #S_SPC
                bne     pc_r
                cmpa    #PBY
                blo     pc_r
                cmpa    #PBY+12
                lbhi    k_x
                ldb     <mouseXPos+1
                cmpb    #PX+68
                bls     p_parts
                rts
pc_r            suba    #LY             ; a row of the list
                lbcs    k_x
                clrb
pc_d            cmpa    #LH
                blo     pc_d2
                suba    #LH
                incb
                bra     pc_d
pc_d2           pshs    b
                lbsr    list
                puls    a               ; (the carry kept)
                lbcs    k_x
                lbra    k_set

p_keep          lda     st,pcr
                cmpa    #S_RDY
                lbne    k_x
                tst     has,pcr
                lbeq    k_x
                lda     keep,pcr
                eora    #1
                sta     keep,pcr
                lbra    draw_pg

; Partitions, for this drive: it comes back here
p_parts         lda     st,pcr
                cmpa    #S_SPC
                lbne    k_x
                tst     frn,pcr
                lbne    k_x
                clra
                lbsr    open
                leax    s_partf,pcr
                stx     <r6
                jsr     FindFile
                lbcs    k_x
                ldx     #dirEntryBuf
                stx     <r9
                clr     <r0L
                lda     in_d,pcr
                sta     utilDrive
                lda     #IU_RET
                sta     utilCmd
                lbsr    in_libs
                lbsr    in_uil
                lda     app_h           ; both don't fit in 64K: these pages go
                jsr     mm_dispose      ;   first (nothing here runs again; if
                lda     #$FF            ;   it can't start, the deskTop does)
                sta     app_h
                ldx     #EnterDeskTop
                pshs    x
                jmp     LdApplic

;----------------------------------------------------------------------
; the two buttons
;----------------------------------------------------------------------
p_left          bsr     no_err
                lda     st,pcr
                lbeq    in_quit         ; Quit
                cmpa    #S_NXT
                bhi     pl_x
                beq     pl_s
                cmpa    #S_CPY
                beq     pl_x
                dec     st,pcr          ; Back
                lbsr    part_x          ; (the drive's start as it was)
                ldd     was,pcr
                std     ,x
                lda     was+2,pcr
                sta     2,x
                jsr     xc_inval
                lbra    draw_pg
pl_s            lbsr    nx_disk         ; Skip
                lbra    draw_pg
pl_x            rts
no_err          clr     err,pcr
                clr     err+1,pcr
                rts
; set_err: X = a message, for the page drawn next
set_err         leay    mod_start,pcr
                pshs    y
                tfr     x,d
                subd    ,s++
                std     err,pcr
                rts

p_right         lbsr    can_r
                bcs     pl_x
                bsr     no_err
                lda     st,pcr
                beq     go_spc
                cmpa    #S_SPC
                beq     go_rdy
                cmpa    #S_RDY
                lbeq    go_cpy
                cmpa    #S_NXT
                lbeq    go_nxt
                cmpa    #S_FIN
                lbeq    in_quit
                rts

go_spc          lbsr    targets
                inc     st,pcr
                lbra    draw_pg

go_rdy          lda     ti,pcr          ; the drive's volume: this place
                lbsr    tg_a
                lbsr    part_x
                ldd     ,u
                std     ,x
                std     in_base,pcr
                lda     2,u
                sta     2,x
                sta     in_base+2,pcr
                jsr     xc_inval
                lda     in_d,pcr
                sta     utilDest
                jsr     SetDevice
                lbsr    in_cap
                clr     has,pcr
                ldd     f_tot,pcr
                cmpd    #MINTOT
                bhs     gr_1
                leax    s_small,pcr
                lbsr    part_x          ; (put back)
                ldd     was,pcr
                std     ,x
                lda     was+2,pcr
                sta     2,x
                jsr     xc_inval
                leax    s_small,pcr     ; said in the foot
                ldy     #X0+4
                lda     #Y1-22
                lbra    text
gr_1            lda     in_d,pcr        ; TIGER on it already?
                lbsr    open
                bcs     gr_2
                leax    s_kern,pcr
                stx     <r6
                jsr     FindFile
                bcs     gr_2
                inc     has,pcr
gr_2            lda     has,pcr
                sta     keep,pcr
                inc     st,pcr
                lbra    draw_pg

go_cpy          lda     has,pcr
                anda    keep,pcr
                sta     in_upd,pcr
                inc     st,pcr
                lbsr    draw_pg
                lbsr    in_first        ; the drive made ready, this disk
                bcc     gc_ok
                lda     #S_RDY
                sta     st,pcr
                lbra    draw_all
gc_ok           lda     #2
                sta     dn,pcr
                inc     st,pcr          ; (S_NXT)
                lbra    draw_pg

; the next disk: in any floppy drive
go_nxt          clr     i,pcr
gn_l            lda     i,pcr
                cmpa    numDrives
                bhs     gn_no
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                bne     gn_n
                lbsr    open
                bcs     gn_n
                ldd     #0
                lbsr    in_rd
                bcs     gn_n
                leax    mod_end+DIRO+$1F,pcr ; its name: "INSTALL DISK 2"
                leay    s_label,pcr
gn_c            lda     ,y+
                beq     gn_d
                cmpa    ,x+
                beq     gn_c
gn_n            inc     i,pcr
                bra     gn_l
gn_d            lda     ,x
                anda    #$7F
                suba    #'0
                cmpa    dn,pcr
                bne     gn_n
                lda     i,pcr
                sta     utilDrive
                dec     st,pcr          ; (S_CPY)
                lbsr    draw_pg
                lbsr    cp_disk
                bcs     gn_bad
                lda     #S_NXT
                sta     st,pcr
                bsr     nx_disk
                lbra    draw_pg
gn_bad          lda     #S_NXT
                sta     st,pcr
                lbra    draw_all
gn_no           leax    s_nodsk,pcr
                lbsr    set_err
                lbra    draw_pg
; nx_disk: on to the next disk, or the end
nx_disk         inc     dn,pcr
                lda     dn,pcr
                cmpa    #NDISK
                bls     nd_x
                lda     #S_FIN
                sta     st,pcr
nd_x            rts

;----------------------------------------------------------------------
; the copy's page: the file's name, the bar over all of the disk
;----------------------------------------------------------------------
; cp_tot: how much the disk in utilDrive holds, for the bar
cp_tot          ldd     #0
                std     c_n,pcr
                std     pr_d,pcr
                lda     utilDrive       ; what is on it: its sectors in use
                lbsr    open
                jsr     CalcBlksFree
                ldd     <r3
                subd    <r4
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                addd    #1
                std     pr_t,pcr
                rts
; cp_disk: that disk's folders across. Carry set: stopped
cp_disk         bsr     cp_tot
                lbra    in_disk
in_show         ldd     pr_d,pcr        ; (the last file: all of it)
                addd    c_n,pcr
                std     pr_d,pcr
                clra
                jsr     SetPattern
                lda     #BL+12
                ldb     #BL+23
                ldx     #PX
                ldy     #PR
                lbsr    rect
                ldx     #utilName
                ldy     #PX
                lda     #BL+20
                lbra    text
in_prog         ldd     c_n,pcr         ; done / all of it, by 8 sectors
                subd    c_left,pcr
                addd    pr_d,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lda     #BARW           ; (under 256)
                mul
                ldx     #0
ip_l            subd    pr_t,pcr
                bcs     ip_e
                leax    1,x
                cmpx    #BARW
                blo     ip_l
ip_e            cmpx    #0
                beq     ip_x
                leay    PX+1,x
                lda     #1
                pshs    y
                jsr     SetPattern
                puls    y
                lda     #BL+32
                ldb     #BL+38
                ldx     #PX+2
                lbra    rect
ip_x            rts

;----------------------------------------------------------------------
; small parts (as apps/setup.asm has them)
;----------------------------------------------------------------------
; nth: X -> strings, A = which: X -> it
nth             tsta
                beq     nt_x
nt_l            tst     ,x+
                bne     nt_l
                deca
                bne     nt_l
nt_x            rts
; text: Y = x, X = a string, A = its baseline
text            sty     <r11
                sta     <r1H
                stx     <r0
                jmp     PutString
; rset: A = top, B = bottom, X = left, Y = right into r2-r4
rset            sta     <r2L
                stb     <r2H
                stx     <r3
                sty     <r4
                rts
rect            bsr     rset
                jmp     Rectangle
hline           sta     <r11L
                stx     <r3
                sty     <r4
                lda     #$FF
                jmp     HorizontalLine
; tick: X = left, A = top: a tick, 7 x 6
tick            pshs    a,x
                lda     #1
                jsr     SetPattern
                leau    tk_y,pcr
                ldb     #7
tk_l            pshs    b,u
                ldb     ,u
                lda     3,s
                pshs    b
                adda    ,s+
                tfr     a,b
                incb
                ldx     4,s
                tfr     x,y
                bsr     rect
                puls    b,u
                leau    1,u
                ldx     1,s
                leax    1,x
                stx     1,s
                decb
                bne     tk_l
                puls    a,x,pc
tk_y            fcb     2,3,4,3,2,1,0
; rbox: sr = bottom, top, left, right: a white box, round corners, black edge
rbox            lda     #1
                jsr     SetPattern
                bsr     shape
                bsr     rb_in
                clra
                jsr     SetPattern
                bsr     shape
                ldd     sr,pcr          ; (sr as it was)
                inca
                decb
                std     sr,pcr
                ldd     sr+2,pcr
                subd    #1
                std     sr+2,pcr
                ldd     sr+4,pcr
                addd    #1
                std     sr+4,pcr
                rts
rb_in           ldd     sr,pcr
                deca
                incb
                std     sr,pcr
                ldd     sr+2,pcr
                addd    #1
                std     sr+2,pcr
                ldd     sr+4,pcr
                subd    #1
                std     sr+4,pcr
                rts
; shape: sr filled with the pattern, its corners round: rows from its top
; and its foot, then the middle
shape           ldx     #Rectangle
shape_x         stx     sh_f,pcr        ; (by X)
                leau    sh_t,pcr
sh_l            lda     sr+1,pcr
                adda    ,u
                ldb     sr+1,pcr
                addb    1,u
                bsr     sh_r
                lda     sr,pcr
                suba    1,u
                ldb     sr,pcr
                subb    ,u
                bsr     sh_r
                leau    3,u
                tst     2,u
                bne     sh_l
                lda     sr+1,pcr
                adda    ,u
                ldb     sr,pcr
                subb    ,u
sh_r            pshs    a,b
                clra
                ldb     2,u
                pshs    d
                addd    sr+2,pcr
                tfr     d,x
                ldd     sr+4,pcr
                subd    ,s++
                tfr     d,y
                puls    a,b
                pshs    u
                lbsr    rset
                jsr     [sh_f,pcr]
                puls    u,pc
sh_f            fdb     0
sh_t            fcb     0,0,3,1,2,1,3,3,0
; strw: X = a string -> D = its width
strw            ldd     #0
                pshs    d
sw_l            lda     ,x+
                beq     sw_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     sw_l
sw_x            puls    d,pc

s_title         fcn     "Install TIGER"
s_steps         fcn     "Drive"
                fcn     "Space"
                fcn     "Copy"
                fcn     "Finish"
s_left          fcn     "Quit"          ; by state
                fcn     "Back"
                fcn     "Back"
                fcb     0
                fcn     "Skip"
                fcb     0
s_right         fcn     "Next"
                fcn     "Next"
                fcn     "Install"
                fcb     0
                fcn     "Copy"
                fcn     "Finish"
s_h1            fcn     "Choose a hard drive"
s_none          fcn     "No hard drive answers."
                fcn     "Connect one, then start"
                fcn     "this disk again."
                fcb     0
s_kinds         fcb     0               ; by driveType's bits 4-6
                fcn     "DriveWire"
                fcn     "DriveWire (Becker)"
                fcn     "IDE"
                fcn     "Hard drive"
                fcn     "CoCo SDC"
                fcn     "MOOH SD card"
                fcn     "Virtual hard disk"
s_h2            fcn     "Where on ~?"
s_whole         fcn     "All of the drive"
s_parts2        fcn     "Partitions..."
s_partf         fcn     "Partitions"
s_foreign       fcn     "This drive holds another"
                fcn     "system, or doesn't answer."
                fcn     "TIGER leaves it alone."
                fcb     0
s_notig         fcn     "No TIGER partition is on it."
                fcn     "Make one with Partitions."
                fcb     0
s_small         fcn     "Too small: TIGER needs 1M."
s_h3            fcn     "Ready to install"
s_erase         fcn     "Everything there is erased."
                fcb     0
s_has           fcn     "TIGER is there already."
                fcb     0
s_keep          fcn     "Keep my files (update)"
s_kept          fcn     "Only TIGER's own files change."
                fcb     0
s_h4            fcn     "Copying"
s_wait          fcn     "Leave the disk in the drive."
                fcb     0
s_h5            fcn     "Put in disk ~"
s_disks         fcn     "Programs and games"
                fcn     "Wallpapers and fonts"
s_any           fcn     "Any floppy drive will do."
                fcn     "Skip: go on without it."
                fcb     0
s_nodsk         fcn     "That disk isn't in a drive."
s_this          fcn     "Take the disk out. The"
                fcn     "Thistle disk starts TIGER:"
                fcn     "choose Hard drive there."
                fcb     0
s_sdc           fcn     "Take the disk out. With the"
                fcn     "image in the SDC's drive 0,"
                fcn     "DOS starts TIGER."
                fcb     0
s_nob           fcn     "It can't start by itself:"
                fcn     "keep using a launch disk."
                fcb     0
s_dn1           fcn     "TIGER is on ~"
s_label         fcn     "INSTALL DISK "
s_k             fcn     "K"
s_m             fcn     "M"

st              fcb     0               ; the state
dl              zmb     4               ; the hard drives, how many, the choice
nd              fcb     0
di              fcb     0
tg_n            fcb     0               ; the places, the choice
ti              fcb     0
tg_t            zmb     TGSZ*TGMAX
frn             fcb     0
was             zmb     3               ; the drive's dv_part before
has             fcb     0
keep            fcb     0
dn              fcb     0               ; the disk wanted
err             fdb     0
pr_d            fdb     0
pr_t            fdb     0
i               fcb     0
ty              fcb     0
ry              fcb     0
bt              fcb     0
n3              zmb     3
sr              zmb     6
