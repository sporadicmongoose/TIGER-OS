; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; setup.asm - "Set Up" (2026-12-27; drawn by art/look_setup.py): the one box
; at start-up, in place of up to four in a row (the first account's, the
; Clock's, the monitor's or the red or blue question's).
;
; The first start: "Set up TIGER", its steps at the left with a tick by
; each one done, Back, Next, Finish:
;   Account     only with a registry (the system drive not a floppy) that
;               has no account: a name; the account made is an admin
;   Date, time  the fields (typed), the date's order, 12 or 24 hours
;   Screen      the 2-colour screen's look, White or Green (only the VDG's
;               CSS differs: it changes at once), and colour fills, off
;               unless ticked, with the red or blue question they need;
;               on a Color Computer 3 the monitor, RGB or composite
; It is the first start when there is no account to be had, no time was ever
; set (TIGER Prefs 32) or a Color Computer 3's monitor is not known.
; Later starts: "Date and time" only; with colour fills on, the red or blue
; question under it (the phase changes at each power-on).
;
; Run by Start-up (ks_clock): utilCmd 1; 3 if the time is known already
; (Thistle's): then a later start with nothing to ask shows no box, and a
; first one starts at the Screen page (Back: the date). Without
; this file (a disk with no room for it) Start-up runs the Clock panel.
;
; TIGER takes Thistle's settings, if it started TIGER (th_in): the
; printer's, the drives', the pointer's, the sound's, the monitor's.
;
; Kept: the clock and clkFmt; vidCfg 0 (the look), 1 (the phase), 6 (the
; monitor); uiNoAsk bit 1 (the monitor answered), bit 2 (colour fills on);
; all of them in TIGER Prefs, and by name in the registry.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "iolib.inc"
                include "drvif.inc"
                include "devtab.inc"
                include "thistle.inc"
                include "susyms.inc"    ; (the Kernal's th_blk)

X0              equ     24              ; the box; with its shadow 26 bytes by
Y0              equ     38              ;   116 rows
X1              equ     229
Y1              equ     151
SIDE            equ     X0+66           ; the steps' right edge
PX              equ     SIDE+8          ; the page
PR              equ     X1-8
BL              equ     Y0+25           ; its heading's baseline
FX              equ     PX+30           ; the date's and time's fields
NLEN            equ     15              ; an account's name
UF_ADMIN        equ     $01             ; (apps/users.asm)
P_TIME          equ     32              ; TIGER Prefs: the time last set
P_THS           equ     52              ;   (1), then Thistle's settings as TIGER
TH_N            equ     9               ;   saw them last, TH_N bytes
P_THSW          equ     62              ;   what is not taken from Thistle: TS_
P_THAP          equ     63              ;   what was put in place from it: TS_
TS_CLK          equ     $01             ; the date and time
TS_CART         equ     $02             ; the cartridges
TS_PRN          equ     $04             ; the printer and the serial port
TS_SND          equ     $08
TS_PTR          equ     $10             ; the joystick or mouse
TS_MON          equ     $20
NA_MON          equ     $02             ; uiNoAsk
NA_FILL         equ     $04
PG_ACC          equ     0               ; the pages
PG_DT           equ     1
PG_SCR          equ     2

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     256             ; TIGER Prefs' sector
mod_name        fcs     "Set Up"

                fcc     "TW"            ; its window (0.532)
                fcb     Y1+2,Y0
                fdb     X0,X1+2
da_start        lda     utilCmd
                clr     utilCmd
                clr     daReply
                sta     st,pcr
                lda     curDrive
                sta     p_drv,pcr
                lda     clkFmt
                sta     fmt,pcr
                lda     vidCfg
                sta     look,pcr
                lda     vidCfg+6
                sta     mon,pcr
                lda     uiNoAsk
                anda    #NA_FILL
                sta     fills,pcr
                lda     #$FF            ; (the phase as it is)
                jsr     ArtPhase
                anda    #1
                sta     phase,pcr
                clr     first,pcr
                clr     acc,pcr
                clr     cc3,pcr
                clr     thc,pcr
                clr     thd,pcr
                clr     thp,pcr
                lda     mmuKind
                cmpa    #2
                bne     ds_th
                inc     cc3,pcr
ds_th           lbsr    rd_prefs
                tfr     cc,a
                sta     rp_cc,pcr
                bcs     ds_nt
                lbsr    th_in
ds_nt           lbsr    ds_back
                tst     cc3,pcr
                beq     ds_r
                lda     uiNoAsk         ; the monitor never told
                bita    #NA_MON
                bne     ds_r
                inc     first,pcr
ds_r            lda     sysDrv          ; a registry with no account
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                beq     ds_t
                lbsr    any_acc
                bcs     ds_t
                inc     acc,pcr
                inc     first,pcr
ds_t            lda     rp_cc,pcr       ; the time: Thistle's, or the one
                tfr     a,cc            ;   last set
                bcs     ds_now
                lda     mod_end+P_TIME,pcr
                beq     ds_f            ; (never set: the first start)
                cmpa    #12
                bhi     ds_f
                lda     st,pcr
                cmpa    #3
                beq     ds_now
                leax    mod_end+P_TIME,pcr
                bra     ds_c0
ds_f            inc     first,pcr
ds_now          ldx     #month          ; (month, day, year, hour, minutes:
                pshs    cc              ;   one moment)
                orcc    #$10
                lda     month
                sta     v,pcr
                lda     day
                sta     v+1,pcr
                lda     year
                sta     v+2,pcr
                lda     hour
                sta     v+3,pcr
                lda     minutes
                sta     v+4,pcr
                puls    cc
                bra     ds_v
ds_c0           leay    v,pcr
                ldb     #5
ds_c            lda     ,x+
                sta     ,y+
                decb
                bne     ds_c
ds_v            lbsr    mk_date
                lbsr    mk_time
                tst     first,pcr
                bne     ds_1
                lda     st,pcr          ; a later start: nothing to ask
                cmpa    #3
                bne     ds_l
                tst     fills,pcr
                beq     ds_no
                tst     look,pcr
                bne     ds_no
                tst     cc3,pcr
                beq     ds_l
ds_no           tst     thc,pcr         ; (Thistle's settings: new ones kept)
                beq     ds_nx
                lbsr    save
                lbsr    ds_back
ds_nx           jmp     RstrAppl
ds_l            lda     #PG_DT
                bra     ds_p
ds_1            clra                    ; PG_ACC
                tst     acc,pcr
                bne     ds_p
                inca                    ; PG_DT
                ldb     st,pcr
                cmpb    #3
                bne     ds_p
                inca                    ; PG_SCR: the time is known
                tst     cc3,pcr
                beq     ds_p
                ldb     uiNoAsk         ; the monitor too: nothing to ask
                bitb    #NA_MON
                bne     ds_no
ds_p            sta     pg,pcr
                lda     #1
                sta     fresh,pcr
                clr     foc,pcr
                lbsr    draw_all
                leax    p_click,pcr
                stx     otherPressVec
                leax    p_key,pcr
                stx     keyVector
                rts
ds_back         lda     p_drv,pcr       ; the drive as it was
                adda    #8
                jmp     SetDevice

; any_acc: carry set if the registry has an account
any_acc         lda     #'1
                sta     k_num,pcr
an_l            leax    k_user,pcr
                leay    u_val,pcr
                ldb     #NLEN+2
                IO      IO_RGET
                bcc     an_y
                inc     k_num,pcr
                lda     k_num,pcr
                cmpa    #'9
                bls     an_l
                andcc   #~1
                rts
an_y            orcc    #1
                rts

;----------------------------------------------------------------------
; drawing
;----------------------------------------------------------------------
draw_all        lda     #Y1             ; the box's foot: a short box when
                tst     first,pcr       ;   only the time is asked
                bne     da_h
                lbsr    ask_ph
                bcs     da_h
                lda     #Y0+58
da_h            sta     yb,pcr
                adda    #2              ; the shadow
                sta     sr,pcr
                lda     #Y0+2
                sta     sr+1,pcr
                ldd     #X0+2
                std     sr+2,pcr
                ldd     #X1+2
                std     sr+4,pcr
                lda     #2
                jsr     SetPattern
                lbsr    shape
                lda     yb,pcr          ; the box
                ldb     #Y0
                std     sr,pcr
                ldd     #X0
                std     sr+2,pcr
                ldd     #X1
                std     sr+4,pcr
                lbsr    rbox
                leax    s_title,pcr
                tst     first,pcr
                bne     da_t
                leax    s_dt,pcr
da_t            ldy     #X0+8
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
                lda     yb,pcr          ; the foot's line
                suba    #18
                ldx     #X0
                ldy     #X1
                lbsr    hline
                tst     first,pcr
                beq     draw_pg
                lda     #1              ; the line right of the steps
                jsr     SetPattern
                lda     #Y0+12
                ldb     #Y1-19
                ldx     #SIDE
                ldy     #SIDE
                lbsr    rect

; draw_pg: the steps, the page pg, the foot's buttons
draw_pg         clra
                jsr     SetPattern
                tst     first,pcr
                lbeq    later
                lda     #Y0+12          ; the steps
                ldb     #Y1-19
                ldx     #X0+1
                ldy     #SIDE-1
                lbsr    rect
                lda     #Y0+12          ; the page
                ldb     #Y1-19
                ldx     #SIDE+1
                ldy     #X1-1
                lbsr    rect
                clr     i,pcr
                lda     #Y0+17
                sta     ty,pcr
dp_s            lda     i,pcr           ; a step's row
                bne     dp_s1
                tst     acc,pcr         ; (no account to make: not shown)
                beq     dp_sn
dp_s1           leax    s_steps,pcr
                lda     i,pcr
                lbsr    nth
                ldy     #X0+15
                lda     ty,pcr
                adda    #8
                lbsr    text
                lda     i,pcr
                cmpa    pg,pcr
                bhi     dp_sm
                beq     dp_si
                ldx     #X0+4           ; done: a tick
                lda     ty,pcr
                adda    #2
                lbsr    tick
                bra     dp_sm
dp_si           lda     ty,pcr          ; this one: reversed
                tfr     a,b
                addb    #11
                ldx     #X0+1
                ldy     #SIDE-1
                lbsr    rset
                jsr     InvertRectangle
dp_sm           lda     ty,pcr
                adda    #15
                sta     ty,pcr
dp_sn           inc     i,pcr
                lda     i,pcr
                cmpa    #3
                blo     dp_s
                lbsr    foot
                lda     pg,pcr
                lbeq    pg_acc
                deca
                lbeq    pg_dt
                lbra    pg_scr

; foot: Back (not on the first page), Next or Finish; OK later
foot            clra
                jsr     SetPattern
                lda     yb,pcr
                suba    #17
                ldb     yb,pcr
                subb    #2
                ldx     #X0+4
                ldy     #X1-4
                lbsr    rect
                bsr     at_first
                beq     ft_n
                leax    s_back,pcr
                ldy     #PX
                ldd     #44
                bsr     btn
ft_n            leax    s_ok,pcr
                tst     first,pcr
                beq     ft_b
                leax    s_next,pcr
                lda     pg,pcr
                cmpa    #PG_SCR
                bne     ft_b
                leax    s_fin,pcr
ft_b            ldy     #X1-58
                ldd     #52
                bsr     btn
                lbsr    rb_in           ; the one ENTER takes: solid
                ldx     #InvertRectangle
                lbra    shape_x
; Z set if pg is the first page there is
at_first        tst     first,pcr
                beq     af_x
                lda     pg,pcr
                adda    acc,pcr
                cmpa    #1              ; (1 + 0, or 0 + 1)
af_x            rts

; btn: X = its name, Y = its left, D = its width: a button in the foot
btn             pshs    x
                sty     sr+2,pcr
                leay    d,y
                sty     sr+4,pcr
                lda     yb,pcr
                suba    #15
                sta     sr+1,pcr
                adda    #12
                sta     sr,pcr
                lbsr    rbox
                ldx     ,s              ; centred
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
                lda     yb,pcr
                suba    #7
                lbra    text

; head: X = the page's heading, a line under it
head            ldy     #PX
                lda     #BL
                lbsr    text
                lda     #BL+4
                ldx     #PX
                ldy     #PR
                lbra    hline

pg_acc          leax    s_acc,pcr
                bsr     head
                leax    s_name,pcr
                ldy     #PX
                lda     #BL+18
                lbsr    text
                leax    s_acc1,pcr
                ldy     #PX
                lda     #BL+47
                lbsr    text
                leax    s_acc2,pcr
                ldy     #PX
                lda     #BL+57
                lbsr    text
                clra
                lbra    field

pg_dt           leax    s_dt,pcr
                bsr     head
                leax    s_date,pcr
                ldy     #PX
                lda     #BL+16
                lbsr    text
                leax    s_time,pcr
                ldy     #PX
                lda     #BL+31
                lbsr    text
                leax    s_order,pcr
                ldy     #PX
                lda     #BL+46
                lbsr    text
                clra
                lbsr    field
                lda     #1
                lbsr    field
                ldd     #FX             ; the order: a click takes the next
                std     sr+2,pcr
                ldd     #FX+66
                std     sr+4,pcr
                lda     #BL+49
                ldb     #BL+37
                std     sr,pcr
                lbsr    rbox
                leax    s_ords,pcr
                lbsr    ordn
                lbsr    nth
                ldy     #FX+5
                lda     #BL+46
                lbsr    text
                lda     #1
                jsr     SetPattern
                lda     #BL+42          ; (its arrow)
                tfr     a,b
                ldx     #FX+56
                ldy     #FX+60
                lbsr    rect
                lda     #BL+43
                tfr     a,b
                ldx     #FX+57
                ldy     #FX+59
                lbsr    rect
                lda     #BL+44
                tfr     a,b
                ldx     #FX+58
                ldy     #FX+58
                lbsr    rect
                ldb     fmt,pcr
                andb    #CLK_24H
                eorb    #CLK_24H
                ldx     #PX
                lda     #BL+61
                leay    s_12,pcr
                lbsr    radio
                ldb     fmt,pcr
                andb    #CLK_24H
                ldx     #PX+58
                lda     #BL+61
                leay    s_24,pcr
                lbra    radio

pg_scr          tst     cc3,pcr
                lbne    pg_mon
                leax    s_look,pcr
                lbsr    head
                ldb     look,pcr
                eorb    #1
                ldx     #PX
                lda     #BL+15
                leay    s_white,pcr
                lbsr    radio
                ldb     look,pcr
                ldx     #PX
                lda     #BL+27
                leay    s_green,pcr
                lbsr    radio
                tst     look,pcr
                bne     ps_x
                lda     #BL+33
                ldx     #PX
                ldy     #PR
                lbsr    hline
                lda     #BL+36          ; the check box
                ldb     #BL+44
                ldx     #PX
                ldy     #PX+8
                lbsr    rset
                lda     #$FF
                jsr     FrameRectangle
                leax    s_fill,pcr
                ldy     #PX+12
                lda     #BL+44
                lbsr    text
                tst     fills,pcr
                beq     ps_x
                ldx     #PX+1
                lda     #BL+37
                lbsr    tick
                leax    s_this,pcr
                ldy     #PX
                lda     #BL+55
                lbsr    text
                ldx     #PX
                lda     #BL+66
                bsr     redblue
                ldx     #X1-38
                lda     #BL+48
                bra     swatch
ps_x            rts

pg_mon          leax    s_mon,pcr
                lbsr    head
                ldb     mon,pcr
                eorb    #1
                ldx     #PX
                lda     #BL+17
                leay    s_rgb,pcr
                lbsr    radio
                ldb     mon,pcr
                ldx     #PX
                lda     #BL+30
                leay    s_comp,pcr
                lbsr    radio
                leax    s_mon1,pcr
                ldy     #PX
                lda     #BL+49
                lbsr    text
                leax    s_mon2,pcr
                ldy     #PX
                lda     #BL+59
                lbra    text

; redblue: X, A = a baseline: Red and Blue, the phase's one on
redblue         pshs    a,x
                ldb     phase,pcr
                eorb    #1
                leay    s_red,pcr
                lbsr    radio
                puls    a,x
                leax    40,x
                ldb     phase,pcr
                leay    s_blue,pcr
                lbra    radio
; swatch: X = left, A = top: alternate dots, red or blue on a colour TV
swatch          stx     sr+2,pcr
                leax    29,x
                stx     sr+4,pcr
                sta     sr+1,pcr
                adda    #19
                sta     sr,pcr
                lbsr    rbox
                lda     #34             ; (the Clock's sample was this one)
                jsr     SetPattern
                lda     sr+1,pcr
                adda    #2
                ldb     sr,pcr
                subb    #2
                ldy     sr+4,pcr
                leay    -2,y
                ldx     sr+2,pcr
                leax    2,x
                lbra    rect

; later: "Date and time" on one row; with colour fills, the question
later           lda     #Y0+12
                ldb     yb,pcr
                subb    #19
                ldx     #X0+1
                ldy     #X1-1
                lbsr    rect
                lbsr    foot
                leax    s_date,pcr
                ldy     #X0+10
                lda     #Y0+27
                lbsr    text
                leax    s_time,pcr
                ldy     #X0+106
                lda     #Y0+27
                lbsr    text
                clra
                lbsr    field
                lda     #1
                lbsr    field
                bsr     ask_ph
                bcc     lt_x
                lda     #Y0+38
                ldx     #X0+8
                ldy     #X1-8
                lbsr    hline
                leax    s_what,pcr
                ldy     #X0+10
                lda     #Y0+54
                lbsr    text
                ldx     #X0+10
                lda     #Y0+69
                lbsr    redblue
                ldx     #X1-42
                lda     #Y0+46
                lbra    swatch
lt_x            rts
; ask_ph: carry set if the red or blue question is for a later start:
; colour fills on, the White look, not a Color Computer 3
ask_ph          tst     fills,pcr
                beq     ap_n
                tst     look,pcr
                bne     ap_n
                tst     cc3,pcr
                bne     ap_n
                orcc    #1
                rts
ap_n            andcc   #~1
                rts

;----------------------------------------------------------------------
; the fields: A = 0 or 1 on the page (the name; the date, the time)
;----------------------------------------------------------------------
; f_at: A -> sr = its frame, U = its text (A kept)
f_at            pshs    a
                leau    t_name,pcr
                ldd     #PX
                std     sr+2,pcr
                ldd     #PR
                std     sr+4,pcr
                ldb     #BL+32
                lda     pg,pcr
                beq     fa_y
                leau    t_date,pcr
                tst     first,pcr
                beq     fa_l
                ldd     #FX
                std     sr+2,pcr
                ldd     #FX+50
                std     sr+4,pcr
                ldb     #BL+16
                tst     ,s
                beq     fa_y
                leau    t_time,pcr
                ldb     #BL+31
                bra     fa_y
fa_l            ldd     #X0+40
                tst     ,s
                beq     fa_1
                leau    t_time,pcr
                ldd     #X0+136
fa_1            std     sr+2,pcr
                addd    #52
                std     sr+4,pcr
                ldb     #Y0+27
fa_y            stb     f_bl,pcr
                tfr     b,a
                adda    #3
                subb    #9
                std     sr,pcr
                puls    a,pc

; field: A = one: its frame, its text, the caret if it has the keys
field           bsr     f_at
                pshs    a,u
                lbsr    rbox
                puls    a,u
                bra     fi_t
; f_text: A = one: only what is in it (a key typed)
f_text          bsr     f_at
                pshs    a
                clra
                jsr     SetPattern
                lda     sr+1,pcr
                inca
                ldb     sr,pcr
                decb
                ldy     sr+4,pcr
                leay    -3,y
                ldx     sr+2,pcr
                leax    3,x
                pshs    u
                lbsr    rect
                puls    u
                puls    a
fi_t            pshs    a
                ldy     sr+2,pcr
                leay    5,y
                tfr     u,x
                lda     f_bl,pcr
                lbsr    text
                puls    a
                cmpa    foc,pcr
                bne     fi_x
                lda     #1              ; the caret, after its last letter
                jsr     SetPattern
                ldx     <r11
                tfr     x,y
                lda     f_bl,pcr
                tfr     a,b
                suba    #7
                incb
                lbra    rect
fi_x            rts

;----------------------------------------------------------------------
; keys
;----------------------------------------------------------------------
p_key           lda     keyData
                cmpa    #CR
                lbeq    p_next
                cmpa    #KEY_STOP
                lbeq    p_back
                cmpa    #KEY_ESC
                lbeq    p_back
                ldb     pg,pcr
                cmpb    #PG_SCR
                lbeq    k_scr
                cmpa    #KEY_TAB
                lbeq    k_tab
                cmpa    #KEY_DOWN
                lbeq    k_tab
                cmpa    #KEY_UP
                lbeq    k_tab
                cmpa    #KEY_RIGHT
                lbeq    k_tab
                cmpa    #BACKSPACE
                beq     k_bs
                cmpa    #KEY_DELETE
                beq     k_bs
                cmpa    #' '
                blo     k_x
                cmpa    #'~
                bhi     k_x
                tst     first,pcr       ; a later start's question: R, B (no
                bne     k_ch            ;   date or time has them)
                pshs    a
                anda    #$DF
                cmpa    #'R
                puls    a
                lbeq    s_r
                pshs    a
                anda    #$DF
                cmpa    #'B
                puls    a
                lbeq    s_b
k_ch            pshs    a
                lda     foc,pcr
                lbsr    f_at            ; U = its text
                tst     pg,pcr
                beq     kt_f
                tst     fresh,pcr       ; the first key in a date or a time
                beq     kt_f            ;   starts it anew
                clr     ,u
kt_f            clr     fresh,pcr
                bsr     f_len           ; B = its length
                lda     #NLEN
                tst     pg,pcr
                beq     kt_m
                lda     #8
kt_m            pshs    a
                cmpb    ,s+
                puls    a
                bhs     k_x
                leau    b,u
                sta     ,u
                clr     1,u
k_txt           lda     foc,pcr
                lbra    f_text
k_bs            clr     fresh,pcr
                lda     foc,pcr
                lbsr    f_at
                bsr     f_len
                tstb
                beq     k_x
                decb
                clr     b,u
                bra     k_txt
k_x             rts
k_tab           tst     pg,pcr
                beq     k_x
                lda     foc,pcr
                eora    #1
; to_f: A = the field that gets the keys
to_f            pshs    a
                lda     foc,pcr
                ldb     ,s
                stb     foc,pcr
                ldb     #1
                stb     fresh,pcr
                lbsr    f_text
                puls    a
                lbra    f_text
f_len           ldb     #$FF
fl_l            incb
                tst     b,u
                bne     fl_l
                rts
; the Screen page's: W, G, C (colour fills), R, B; on a Color Computer 3
; R (RGB), C (composite)
k_scr           anda    #$DF
                tst     cc3,pcr
                bne     ks_3
                cmpa    #'W
                beq     s_w
                cmpa    #'G
                beq     s_g
                cmpa    #'C
                beq     s_c
                cmpa    #'R
                beq     s_r
                cmpa    #'B
                beq     s_b
                rts
ks_3            cmpa    #'R
                beq     s_r
                cmpa    #'C
                beq     s_b
                rts
s_w             clra
                bra     s_l
s_g             lda     #1
s_l             cmpa    look,pcr
                beq     k_x
                sta     look,pcr
                sta     vidCfg          ; at once: only the VDG's CSS bit
                clra
                jsr     VidApply
                lbra    draw_pg
s_c             tst     look,pcr
                bne     k_x
                lda     fills,pcr
                eora    #NA_FILL
                sta     fills,pcr
                lbra    draw_pg
s_r             clra
                bra     s_p
s_b             lda     #1
s_p             tst     cc3,pcr
                beq     s_p1
                sta     mon,pcr
                lbra    draw_pg
s_p1            tst     fills,pcr       ; (not asked: nothing)
                beq     s_px
                sta     phase,pcr
                lbra    draw_pg
s_px            rts

;----------------------------------------------------------------------
; clicks
;----------------------------------------------------------------------
p_click         tst     <mouseData      ; presses only
                bmi     pc_x
                leau    z_foot,pcr
                tst     first,pcr
                bne     pc_f
                lda     <mouseYPos      ; OK
                ldb     yb,pcr
                subb    #15
                pshs    b
                cmpa    ,s+
                blo     pc_l
                ldd     <mouseXPos
                cmpd    #X1-58
                lbhs    p_next
pc_x            rts
pc_l            leau    z_later,pcr
                bsr     pc_z
                lbsr    ask_ph
                bcc     pc_x
                leau    z_lph,pcr
                bra     pc_z
pc_f            bsr     pc_z            ; Back, Next
                lda     pg,pcr
                leau    z_dt,pcr
                cmpa    #PG_DT
                beq     pc_z
                blo     pc_x
                leau    z_mon,pcr
                tst     cc3,pcr
                bne     pc_z
                leau    z_scr,pcr
                bsr     pc_z
                tst     look,pcr
                bne     pc_x
                leau    z_fl,pcr
                bsr     pc_z
                tst     fills,pcr
                beq     pc_x
                leau    z_ph,pcr
; pc_z: U = places (top, bottom, left, right, a routine from mod_start;
; 0 at the end): the one under the pointer done, once a press
pc_z            lda     <mouseXPos      ; (a page that a click changed is not
                bne     pz_x            ;   looked at again: z_done)
pz_l            lda     ,u
                beq     pz_x
                lda     <mouseYPos
                cmpa    ,u
                blo     pz_n
                cmpa    1,u
                bhi     pz_n
                lda     <mouseXPos+1
                cmpa    2,u
                blo     pz_n
                cmpa    3,u
                bhi     pz_n
                ldd     4,u
                leax    mod_start,pcr
                leas    2,s             ; (not back to p_click)
                jmp     d,x
pz_n            leau    6,u
                bra     pz_l
pz_x            rts
z_foot          fcb     Y1-15,Y1-3,X1-58,X1-6
                fdb     p_next
                fcb     Y1-15,Y1-3,PX,PX+44
                fdb     p_back
                fcb     0
z_dt            fcb     BL+7,BL+19,FX,FX+50
                fdb     c_f0
                fcb     BL+22,BL+34,FX,FX+50
                fdb     c_f1
                fcb     BL+37,BL+49,FX,FX+66
                fdb     c_ord
                fcb     BL+53,BL+63,PX,PX+50
                fdb     c_12
                fcb     BL+53,BL+63,PX+58,PX+108
                fdb     c_24
                fcb     0
z_later         fcb     Y0+18,Y0+30,X0+40,X0+92
                fdb     c_f0
                fcb     Y0+18,Y0+30,X0+136,X0+188
                fdb     c_f1
                fcb     0
z_lph           fcb     Y0+61,Y0+71,X0+10,X0+40
                fdb     s_r
                fcb     Y0+61,Y0+71,X0+50,X0+84
                fdb     s_b
                fcb     0
z_scr           fcb     BL+7,BL+17,PX,PR
                fdb     s_w
                fcb     BL+19,BL+29,PX,PR
                fdb     s_g
                fcb     0
z_fl            fcb     BL+35,BL+46,PX,PR
                fdb     s_c
                fcb     0
z_ph            fcb     BL+57,BL+68,PX,PX+32
                fdb     s_r
                fcb     BL+57,BL+68,PX+40,PX+76
                fdb     s_b
                fcb     0
z_mon           fcb     BL+9,BL+19,PX,PR
                fdb     s_r
                fcb     BL+22,BL+32,PX,PR
                fdb     s_b
                fcb     0
c_f0            clra
                bra     c_f
c_f1            lda     #1
c_f             cmpa    foc,pcr
                lbne    to_f
                rts
; the order or the hours changed: what is typed is read first (as it was
; if it can't be)
c_ord           lbsr    rd_date
                ldb     fmt,pcr
                andb    #CLK_DMY|CLK_YMD
                lda     #CLK_DMY
                tstb
                beq     co_s
                lda     #CLK_YMD
                cmpb    #CLK_DMY
                beq     co_s
                clra
co_s            ldb     fmt,pcr
                andb    #CLK_24H
                pshs    b
                ora     ,s+
                sta     fmt,pcr
                lbsr    mk_date
                lbra    draw_pg
c_12            lbsr    rd_time
                lda     fmt,pcr
                anda    #~CLK_24H
                bra     ch_s
c_24            lbsr    rd_time
                lda     fmt,pcr
                ora     #CLK_24H
ch_s            sta     fmt,pcr
                lbsr    mk_time
                lbra    draw_pg

;----------------------------------------------------------------------
; Next, Finish, OK; Back
;----------------------------------------------------------------------
p_back          lbsr    at_first
                beq     pb_x            ; (BREAK on a later start: as OK)
                dec     pg,pcr
                bra     pn_go
pb_x            tst     first,pcr
                beq     p_done
                rts
p_next          lda     pg,pcr
                cmpa    #PG_DT
                blo     pn_n
                bhi     pn_fin
                lbsr    rd_date         ; the date and the time: right?
                ldb     #0
                bcs     pn_bad
                lbsr    rd_time
                ldb     #1
                bcs     pn_bad
                lbsr    mk_date         ; (as they were understood)
                lbsr    mk_time
                tst     first,pcr
                beq     pn_fin
pn_n            inc     pg,pcr
                lda     st,pcr          ; (the time is known: past its page,
                cmpa    #3              ;   the first time)
                bne     pn_go
                lda     pg,pcr
                cmpa    #PG_DT
                bne     pn_go
                inc     pg,pcr
pn_go           clr     foc,pcr
                lda     #1
                sta     fresh,pcr
                lbra    draw_pg
pn_bad          tfr     b,a             ; said in the foot; that field gets
                pshs    a               ;   the keys
                lbsr    to_f
                puls    a
                leax    s_bad,pcr
                lbsr    nth
                ldy     #X0+8
                lda     yb,pcr
                suba    #7
                lbra    text
pn_fin          bsr     set_all
                bsr     save
                tst     acc,pcr
                beq     p_done
                lbsr    mk_acc
p_done          lbsr    ds_back
                jmp     RstrAppl

; set_all: everything into effect
set_all         pshs    cc
                orcc    #$50
                lda     v,pcr
                sta     month
                lda     v+1,pcr
                sta     day
                lda     v+2,pcr
                sta     year
                lda     v+3,pcr
                sta     hour
                lda     v+4,pcr
                sta     minutes
                clr     seconds
                puls    cc
                lda     fmt,pcr
                sta     clkFmt
                lda     uiNoAsk
                anda    #~NA_FILL
                ora     fills,pcr
                tst     cc3,pcr
                beq     sa_1
                tst     first,pcr
                beq     sa_1
                ora     #NA_MON
                ldb     mon,pcr
                stb     vidCfg+6
sa_1            sta     uiNoAsk
                tst     cc3,pcr
                bne     sa_x
                lda     phase,pcr       ; (the Kernal keeps it to power-off)
                jmp     ArtPhase
sa_x            lda     #6              ; the monitor: into effect
                jmp     VidApply

; save: TIGER Prefs, and the registry by name. A disk that can't be written:
; kept until power-off
save            lbsr    rd_prefs
                bcs     sv_x
                lda     fileTrScTab
                beq     sv_x
                leay    d_wt,pcr        ; its sector, for WriteFile
                sta     ,y
                lda     fileTrScTab+1
                sta     1,y
                clr     2,y
                clr     3,y
                lda     fmt,pcr
                sta     mod_end+7,pcr
                lda     vidCfg
                sta     mod_end+24,pcr
                lda     vidCfg+1
                sta     mod_end+25,pcr
                lda     vidCfg+6
                sta     mod_end+30,pcr
                lda     uiNoAsk
                sta     mod_end+46,pcr
                tst     thc,pcr
                beq     sv_n
                lbsr    th_put
sv_n            leax    v,pcr
                leay    mod_end+P_TIME,pcr
                ldb     #5
sv_t            lda     ,x+
                sta     ,y+
                decb
                bne     sv_t
                leax    d_wt,pcr
                stx     <r6
                leax    mod_end,pcr
                stx     <r7
                jsr     WriteFile
                bcs     sv_x
                lda     sysDrv          ; (a floppy system: no registry)
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                beq     sv_x
                IO      IO_RSYNC
sv_x            rts

; mk_acc: the first account, an admin; no name typed: "User"
mk_acc          leax    t_name,pcr
                tst     ,x
                bne     ma_1
                leax    s_dflt,pcr
ma_1            leay    u_name,pcr
ma_c            lda     ,x+
                sta     ,y+
                bne     ma_c
                lda     #1
                ldb     #UF_ADMIN
                lbsr    store
                bcs     ma_x
                lbsr    mkhome
                lda     #1
                lbra    signin
ma_x            rts

rd_prefs        leax    mod_end,pcr     ; (a short, older file: no time kept)
                ldb     #64
rp_z            clr     ,x+
                decb
                bne     rp_z
                lda     sysDrv
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                bcs     rp_x
                leax    s_file,pcr
                stx     <r6
                jsr     FindFile
                bcs     rp_x
                ldd     #256
                std     <r2
                leax    mod_end,pcr
                stx     <r7
                jmp     ReadFile
rp_x            rts

;----------------------------------------------------------------------
; Thistle's settings (include/thistle.inc), taken at every start. Each item
; has a switch in TIGER (Prefs P_THSW, a bit each, 0 on); one changed in
; TIGER since it was put in place (P_THAP) is switched off: the user's last
; word. Held back in Thistle (THB_SKIP) or never saved there (THB_SAVED 0):
; not given; the monitor's is then where the question starts. The floppy
; drives have no switch.
;----------------------------------------------------------------------
; th_in: TIGER Prefs are at mod_end. Sets the Kernal's copies; thc: something
; to keep (th_put, by save), thd the drives, thp the printer among it
th_in           ldx     #th_blk
                ldd     ,x
                cmpd    #$5448          ; "TH"
                beq     ti_0
                rts
ti_0            lda     mod_end+P_THSW,pcr
                sta     sw,pcr
                bita    #TS_CLK         ; the clock's switch: ask
                beq     ti_c
                lda     #1
                sta     st,pcr
ti_c            lda     mod_end+P_THAP,pcr
                sta     ap,pcr
                clr     tg,pcr
                ldb     uiNoAsk         ; the monitor's page starts at this
                bitb    #NA_MON
                bne     ti_1
                lda     THB_MON,x
                anda    #1
                sta     mon,pcr
ti_1            lda     THB_SAVED,x
                bne     ti_2
                rts
ti_2            lbsr    t_drv
                lda     THB_SKIP,x
                bita    #4              ; (its settings)
                beq     ti_3
                rts
ti_3            inc     tg,pcr
                leay    mod_end+P_THS+1,pcr ; Y: the values as last seen

                lda     #TS_PRN         ; the printer
                lbsr    it_on
                bcs     ti_pt
                lbsr    t_prn
                bcs     ti_pt
                tstb
                beq     ti_p3
                lda     ,y              ; changed in TIGER?
                beq     ti_p1
                cmpa    #5
                bhi     ti_p1
                deca
                cmpa    DE_PBAUD,u
                bne     ti_p2
ti_p1           lda     1,y
                beq     ti_p3
                tst     DE_PMODEL,u
                beq     ti_p3
ti_p2           lbsr    it_off
                bra     ti_pt
ti_p3           lbsr    it_ap
                lda     THB_BAUD,x      ; its speed: 600 up (300: TIGER's
                beq     ti_p4           ;   have none)
                cmpa    #5
                bhi     ti_p4
                deca
                sta     DE_PBAUD,u
ti_p4           lda     THB_PORT,x      ; the serial port: something else on
                beq     ti_pt           ;   it, or nothing: no printer
                cmpa    #3
                bhi     ti_pt
                clr     DE_PMODEL,u     ; (PM_NULL)

ti_pt           lda     #TS_PTR         ; the pointer
                lbsr    it_on
                bcs     ti_sn
                tstb
                beq     ti_t2
                lda     THB_PTR-THB_BAUD,y
                lbsr    pt_map
                bcs     ti_t2
                lda     inpCfg+13
                cmpa    #8
                bhs     ti_t1
                anda    #$FE            ; (left or right: TIGER's)
ti_t1           pshs    b
                cmpa    ,s+
                beq     ti_t2
                cmpb    #6              ; (the CoCo Max: 6 or 8, the machine
                blo     ti_t0           ;   may have changed)
                cmpa    #6
                bhs     ti_t2
ti_t0           lbsr    it_off
                bra     ti_sn
ti_t2           lbsr    it_ap
                lda     THB_PTR,x
                lbsr    pt_map
                bcs     ti_sn
                cmpb    #8
                bhs     ti_t3
                lda     inpCfg+13       ; the port, left or right, stays
                cmpa    #8
                bhs     ti_t3
                anda    #1
                pshs    a
                orb     ,s+
ti_t3           cmpb    inpCfg+13
                beq     ti_sn
                stb     inpCfg+13
                pshs    x,y
                jsr     InpApply
                puls    x,y

ti_sn           lda     #TS_SND         ; the sound
                lbsr    it_on
                bcs     ti_mo
                tstb
                beq     ti_s2
                lda     THB_SND-THB_BAUD,y
                lbsr    sn_map
                bcs     ti_s2
                cmpa    sndCfg
                beq     ti_s2
                lbsr    it_off
                bra     ti_mo
ti_s2           lbsr    it_ap
                lda     THB_SND,x
                lbsr    sn_map
                bcs     ti_mo
                sta     sndCfg
                cmpa    #3              ; the Games Master's slot
                bne     ti_mo
                leau    THB_SLOTS,x
                clrb
ti_s3           lda     b,u
                incb
                cmpa    #8
                beq     ti_s4
                cmpb    #4
                blo     ti_s3
                bra     ti_mo           ; (not known: as it was)
ti_s4           stb     sndCfg+1

ti_mo           tst     cc3,pcr         ; the monitor
                beq     ti_e
                lda     #TS_MON
                lbsr    it_on
                bcs     ti_e
                tstb
                beq     ti_m1
                lda     THB_MON-THB_BAUD-2,y ; (24 and 25 are not kept)
                cmpa    #1
                bhi     ti_m1
                cmpa    vidCfg+6
                beq     ti_m1
                lbsr    it_off
                bra     ti_e
ti_m1           lbsr    it_ap
                lda     THB_MON,x
                cmpa    #1
                bhi     ti_e
                ldb     uiNoAsk
                bitb    #NA_MON
                beq     ti_m2
                cmpa    vidCfg+6
                beq     ti_e
ti_m2           sta     vidCfg+6
                sta     mon,pcr
                orb     #NA_MON
                stb     uiNoAsk
                inc     thc,pcr
                pshs    x,y
                lda     #6
                jsr     VidApply
                puls    x,y

ti_e            leau    th_src,pcr      ; another value than last time: kept
                ldb     #TH_N
ti_l            lda     ,u+
                lda     a,x
                cmpa    ,y+
                beq     ti_s
                inc     thc,pcr
ti_s            decb
                bne     ti_l
                rts

; it_on: A = an item's bit: carry set if it is off; B: not 0 if it was put
; in place at an earlier start
it_on           sta     bt,pcr
                ldb     ap,pcr
                andb    bt,pcr
                bita    sw,pcr
                bne     io_n
                andcc   #~1
                rts
io_n            orcc    #1
                rts
it_off          lda     sw,pcr          ; changed in TIGER: off from now on
                ora     bt,pcr
                sta     sw,pcr
                inc     thc,pcr
                rts
it_ap           lda     ap,pcr          ; put in place
                bita    bt,pcr
                bne     ip_x
                ora     bt,pcr
                sta     ap,pcr
                inc     thc,pcr
ip_x            rts
; pt_map: A = Thistle's pointer: B = Settings > Joystick's number (right);
; carry set: not known
pt_map          cmpa    #3
                bhi     io_n
                leau    th_ptr,pcr
                ldb     a,u
                cmpb    #8              ; (the CoCo Max: a cartridge, on a
                bne     pm_x            ;   Color Computer 3 the Max 3's
                tst     cc3,pcr         ;   adapter)
                beq     pm_x
                ldb     #6
pm_x            andcc   #~1
                rts
; sn_map: A = Thistle's sound: Settings > Sound's number; the same
sn_map          cmpa    #3
                bhi     io_n
                tsta
                bne     pm_x
                lda     #4              ; (the computer's own)
                bra     pm_x

; t_prn: U = the printer's descriptor (A, X kept); carry set: none
t_prn           pshs    a,b
                lda     devTab
                beq     tp_n
                clrb
                tfr     d,u
                ldd     DTH_MAGIC,u
                cmpd    #$5444
                bne     tp_n
                leau    DTH_SIZE,u
                ldb     #DEV_MAX
tp_l            lda     DE_KIND,u
                cmpa    #DK_CHAR
                bne     tp_s
                lda     DE_DRV,u
                cmpa    #DCK_SPRN
                beq     tp_y
tp_s            leau    DEV_SIZE,u
                decb
                bne     tp_l
tp_n            orcc    #1
                puls    a,b,pc
tp_y            stu     thu,pcr
                inc     thp,pcr
                andcc   #~1
                puls    a,b,pc

; t_drv: the floppy drives after the first, whose kind is its disk's: as
; many as Thistle says, of its kind; those with a driver of their own (a
; hard drive's) stay, letters too. Only with TIGER on a floppy it started
; from: else a drive with no driver of its own can be the hard drive's
t_drv           pshs    x
                tst     sysDrv
                lbne    td_x
                lda     THB_KIND,x      ; (0 not said, 1 the disk ROM's)
                cmpa    #1
                lbhi    td_x
                lda     THB_TRKS,x
                cmpa    #2
                lbhi    td_x
                ldb     THB_NDRV,x
                cmpb    #3
                lbhi    td_x
                inca                    ; (DRV_T35, T40, T80)
                cmpa    #DRV_T80
                bne     td_1
                ora     #DRV_35IN
td_1            tst     THB_SIDES,x
                beq     td_2
                ora     #DRV_DS
                cmpb    #3              ; (4 drives: none double sided)
                blo     td_2
                decb
td_2            sta     w,pcr           ; their kind
                incb
                stb     w+1,pcr         ; how many
                clrb                    ; (drive A a floppy's driver's?)
                lbsr    t_dev
                lbcs    td_x
                lda     DE_DRV,u
                lbne    td_x
                ldx     #numDrives      ; (as they were)
                leau    od,pcr
                ldb     #5
td_o            lda     ,x+
                sta     ,u+
                decb
                bne     td_o
                ldx     #driveType
                ldb     #1
td_l            cmpb    numDrives
                bhs     td_a
                lda     b,x             ; one there: a floppy's kind
                bita    #DRV_KIND
                bne     td_n
                cmpb    w+1,pcr
                bhs     td_n
                bra     td_s
td_a            cmpb    w+1,pcr         ; one more
                bhs     td_e
                inc     numDrives
td_s            lda     w,pcr
                sta     b,x
td_n            incb
                cmpb    #4
                blo     td_l
td_e            ldb     numDrives       ; too many: the last ones go
                decb
                beq     td_v
                cmpb    w+1,pcr
                blo     td_v
                lda     b,x
                bita    #DRV_KIND
                bne     td_v
                clr     b,x
                stb     numDrives
                bra     td_e
td_v            ldx     #numDrives      ; as before: nothing to do
                leau    od,pcr
                ldb     #5
td_w            lda     ,x+
                cmpa    ,u+
                bne     td_y
                decb
                bne     td_w
                puls    x,pc
td_y            inc     thd,pcr
                inc     thc,pcr
                ldb     #1              ; the device table (Start-up made it
tv_l            stb     w+1,pcr         ;   before): each drive's place
                lbsr    t_dev
                bcs     tv_no
                cmpb    numDrives
                blo     tv_t
                clr     DE_KIND,u       ; gone
                bra     tv_n
tv_no           cmpb    numDrives
                bhs     tv_n
                lbsr    t_new           ; a new one
                bcs     tv_n
tv_t            lda     DE_DRV,u        ; a floppy's: its kind
                bne     tv_n
                ldx     #driveType
                lda     b,x
                bita    #DRV_KIND
                bne     tv_n
                tfr     a,b
                ldx     #DI_FLOPPY*256+35 ; its icon, its tracks
                anda    #DRV_TRACKS
                cmpa    #DRV_T40
                blo     tv_k
                ldx     #DI_FLOPPY*256+40
                cmpa    #DRV_T40
                beq     tv_k
                ldx     #DI_FLOPPY*256+80
                bitb    #DRV_35IN
                beq     tv_k
                ldx     #DI_FLOPPY35*256+80
tv_k            pshs    x
                puls    a
                sta     DE_ICON,u
                puls    a
                sta     DE_TRK,u
                lda     #1
                bitb    #DRV_DS
                beq     tv_s
                inca
tv_s            sta     DE_SIDES,u
tv_n            ldb     w+1,pcr
                incb
                cmpb    #4
                blo     tv_l
td_x            puls    x,pc

; t_dev: B = a drive: U = its descriptor (B kept); carry set: none
t_dev           lda     devTab
                beq     tw_n
                pshs    b
                clrb
                tfr     d,u
                puls    b
                leau    DTH_SIZE,u
                lda     #DEV_MAX
tw_l            pshs    a
                lda     DE_KIND,u
                cmpa    #DK_DISK
                bne     tw_s
                cmpb    DE_UNIT,u
                beq     tw_y
tw_s            leau    DEV_SIZE,u
                puls    a
                deca
                bne     tw_l
tw_n            orcc    #1
                rts
tw_y            puls    a
                andcc   #~1
                rts
; t_new: B = a floppy drive not in the table (kept): U = its descriptor, made
; from drive 0's in the first free place; carry set: no room
t_new           pshs    b
                clrb
                bsr     t_dev
                bcs     tn_x
                tfr     u,y             ; (Y: drive 0's)
                lda     devTab
                clrb
                tfr     d,x             ; (X: the table)
                leau    DTH_SIZE,x
                ldd     #$3000+DEV_MAX  ; A: "0", and one for each "FD"
tn_l            tst     DE_KIND,u
                beq     tn_f
                pshs    d
                ldd     DE_SNAME,u
                cmpd    #$4644          ; "FD"
                puls    d
                bne     tn_s
                inca
tn_s            leau    DEV_SIZE,u
                decb
                bne     tn_l
                orcc    #1
tn_x            puls    b,pc
tn_f            pshs    a
                negb                    ; the places in use
                addb    #DEV_MAX+1
                cmpb    DTH_N,x
                bls     tn_c
                stb     DTH_N,x
tn_c            clrb
tn_cl           lda     b,y             ; as drive 0's, but for its disk's
                cmpb    #DE_ID
                blo     tn_c1
                cmpb    #DE_TRK
                bhs     tn_c1
                clra
tn_c1           sta     b,u
                incb
                cmpb    #DEV_SIZE
                blo     tn_cl
                puls    a
                sta     DE_SNAME+2,u
                clr     DE_SNAME+3,u
                lda     DE_FLAGS,u
                anda    #~(DF_BOOT|DF_SYS)
                sta     DE_FLAGS,u
                ldb     ,s
                stb     DE_UNIT,u
                addb    #'A
                stb     DE_LTR,u
                subb    #'A
                aslb
                ldx     #dv_tab
                ldd     b,x
                std     DE_DRVA,u
                andcc   #~1
                puls    b,pc

; th_put: into TIGER Prefs at mod_end: what was taken, and Thistle's values
; as they are now, to know the next change by
th_put          tst     thd,pcr
                beq     tu_i
                ldx     #numDrives      ; (driveType after it)
                ldd     #2*256+5
                bsr     tu_c
tu_i            tst     tg,pcr
                beq     tu_s
                ldx     #inpCfg
                ldd     #8*256+16
                bsr     tu_c
tu_s            tst     tg,pcr
                beq     tu_p
                ldx     #sndCfg
                ldd     #42*256+4
                bsr     tu_c
tu_p            tst     thp,pcr
                beq     tu_t
                ldx     thu,pcr
                leax    DE_PMODEL,x
                ldd     #48*256+4
                bsr     tu_c
tu_t            lda     sw,pcr
                sta     mod_end+P_THSW,pcr
                lda     ap,pcr
                sta     mod_end+P_THAP,pcr
                tst     tg,pcr          ; (not given: the last ones stay)
                beq     tu_x
                leau    th_src,pcr
                leay    mod_end+P_THS,pcr
                ldx     #th_blk
                lda     #1
                sta     ,y+
                ldb     #TH_N
tu_l            lda     ,u+
                lda     a,x
                sta     ,y+
                decb
                bne     tu_l
tu_x            rts
; X = bytes, A = their place in TIGER Prefs, B = how many
tu_c            leay    mod_end,pcr
                leay    a,y
tu_cl           lda     ,x+
                sta     ,y+
                decb
                bne     tu_cl
                rts
th_src          fcb     THB_BAUD,THB_PORT,THB_STEP,THB_TRKS,THB_SIDES
                fcb     THB_NDRV,THB_PTR,THB_SND,THB_MON
th_ptr          fcb     0,4,2,8         ; Settings > Joystick's numbers

                include "accounts.inc"

;----------------------------------------------------------------------
; the date and the time as text, and back
;----------------------------------------------------------------------
; ordn: A = the date order's number (0 MDY, 1 DMY, 2 YMD; X kept)
ordn            lda     fmt,pcr
                anda    #CLK_DMY|CLK_YMD
                lsra
                rts
; the places in v of each order's numbers
o_tab           fcb     0,1,2,1,0,2,2,0,1

mk_date         bsr     ordn
                ldb     #3
                mul
                leau    o_tab,pcr
                leau    b,u
                leay    v,pcr
                leax    t_date,pcr
                bsr     md_n
                bsr     md_s
                bsr     md_n
                bsr     md_s
                bsr     md_n
                clr     ,x
                rts
md_n            lda     ,u+
                lda     a,y
                bra     dec2
md_s            ldb     fmt,pcr
                lda     #'/
                bitb    #CLK_YMD
                beq     mds_1
                lda     #'-
mds_1           sta     ,x+
                rts

mk_time         leax    t_time,pcr
                lda     v+3,pcr
                ldb     fmt,pcr
                bitb    #CLK_24H
                bne     mt_2
                cmpa    #12
                blo     mt_1
                suba    #12
mt_1            tsta
                bne     mt_3
                lda     #12
mt_3            cmpa    #10
                bhs     mt_2
                adda    #'0
                sta     ,x+
                bra     mt_4
mt_2            bsr     dec2
mt_4            lda     #':
                sta     ,x+
                lda     v+4,pcr
                bsr     dec2
                ldb     fmt,pcr
                bitb    #CLK_24H
                bne     mt_e
                ldd     #' *256+'A
                std     ,x++
                lda     v+3,pcr
                cmpa    #12
                blo     mt_am
                lda     #'P
                sta     -1,x
mt_am           lda     #'M
                sta     ,x+
mt_e            clr     ,x
                rts
; A = 0-99 as two digits at X
dec2            pshs    b
                ldb     #'0-1
d2_l            incb
                suba    #10
                bhs     d2_l
                adda    #10+'0
                stb     ,x+
                sta     ,x+
                puls    b,pc

; num: X -> text: skips to a number, reads it: A, X past it; carry set:
; none, or over 99
num             lda     ,x+
                beq     nm_no
                suba    #'0
                blo     num
                cmpa    #9
                bhi     num
nm_l            ldb     ,x
                subb    #'0
                blo     nm_y
                cmpb    #9
                bhi     nm_y
                leax    1,x
                cmpa    #10
                bhs     nm_no
                pshs    b
                ldb     #10
                mul
                addb    ,s+
                tfr     b,a
                bra     nm_l
nm_y            andcc   #~1
                rts
nm_no           leax    -1,x
                orcc    #1
                rts

; rd_date: t_date into v; carry set (v as it was) if it is not one
rd_date         lbsr    ordn
                ldb     #3
                mul
                leau    o_tab,pcr
                leau    b,u
                leax    t_date,pcr
                leay    w,pcr
                lda     #3
                sta     i,pcr
rd_l            bsr     num
                bcs     rd_x
                ldb     ,u+
                sta     b,y
                dec     i,pcr
                bne     rd_l
                lda     ,y              ; the month
                beq     rd_no
                cmpa    #12
                bhi     rd_no
                leax    m_days-1,pcr
                ldb     a,x
                cmpa    #2
                bne     rd_1
                lda     2,y             ; (2000-2099)
                anda    #3
                bne     rd_1
                incb
rd_1            lda     1,y
                beq     rd_no
                pshs    b
                cmpa    ,s+
                bhi     rd_no
                ldd     ,y
                std     v,pcr
                lda     2,y
                sta     v+2,pcr
                andcc   #~1
rd_x            rts
rd_no           orcc    #1
                rts
m_days          fcb     31,28,31,30,31,30,31,31,30,31,30,31

; rd_time: t_time into v: hour, minutes, then A or P if there is one
rd_time         leax    t_time,pcr
                lbsr    num
                bcs     rd_x
                sta     w,pcr
                lbsr    num
                bcs     rd_x
                sta     w+1,pcr
                cmpa    #59
                bhi     rd_no
                clrb                    ; an A or a P after it
rt_l            lda     ,x+
                beq     rt_e
                anda    #$DF
                cmpa    #'A
                beq     rt_ap
                cmpa    #'P
                bne     rt_l
rt_ap           tfr     a,b
rt_e            lda     w,pcr
                cmpa    #23
                bhi     rd_no
                tstb
                beq     rt_s
                cmpa    #12             ; (15:12 PM: as it is)
                bhi     rt_s
                bne     rt_1
                clra
rt_1            cmpb    #'P
                bne     rt_s
                adda    #12
rt_s            sta     v+3,pcr
                lda     w+1,pcr
                sta     v+4,pcr
                andcc   #~1
                rts

;----------------------------------------------------------------------
; helpers
;----------------------------------------------------------------------
; nth: X = strings one after another, A = which: X = it
nth             tsta
                beq     nt_x
nt_l            tst     ,x+
                bne     nt_l
                deca
                bra     nth
nt_x            rts
; radio: X = its left, A = its text's baseline, Y = the text, B = on
radio           exg     d,x             ; (the button is at a byte column:
                andb    #$F8            ;   its text is placed from there)
                exg     d,x
                pshs    a,x,y
                suba    #7
                UI      UI_RADIO
                puls    a,x,y
                exg     x,y
                leay    11,y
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

s_title         fcn     "Set up TIGER"
s_steps         fcn     "Account"
                fcn     "Date, time"
                fcn     "Screen"
s_acc           fcn     "Create your account"
s_name          fcn     "Name:"
s_acc1          fcn     "This account manages"
s_acc2          fcn     "this computer."
s_dt            fcn     "Date and time"
s_date          fcn     "Date:"
s_time          fcn     "Time:"
s_order         fcn     "Order:"
s_ords          fcn     "MM/DD/YY"
                fcn     "DD/MM/YY"
                fcn     "YY-MM-DD"
s_12            fcn     "12-hour"
s_24            fcn     "24-hour"
s_look          fcn     "Choose a look"
s_white         fcn     "White"
s_green         fcn     "Green (clearer on a TV)"
s_fill          fcn     "Color fills (color TV)"
s_this          fcn     "This box is:"
s_what          fcn     "What color is this box?"
s_red           fcn     "Red"
s_blue          fcn     "Blue"
s_mon           fcn     "Which monitor?"
s_rgb           fcn     "RGB monitor"
s_comp          fcn     "Composite or TV"
s_mon1          fcn     "Change it later in"
s_mon2          fcn     "Settings > Display."
s_back          fcn     "Back"
s_next          fcn     "Next"
s_fin           fcn     "Finish"
s_ok            fcn     "OK"
s_bad           fcn     "Check date"
                fcn     "Check time"
s_file          fcn     "TIGER Prefs"
s_dflt          fcn     "User"
s_user          fcn     "USER"
s_doc           fcn     "Documents"
s_pic           fcn     "Pictures"
s_dl            fcn     "Downloads"
k_user          fcc     "Users/"
k_num           fcb     '1,0
k_sess          fcn     "Session/User"

st              fcb     0
first           fcb     0               ; the first start
acc             fcb     0               ; an account to make
cc3             fcb     0
pg              fcb     0
foc             fcb     0               ; the field with the keys
fresh           fcb     0               ; nothing typed in it yet
fmt             fcb     0
look            fcb     0
fills           fcb     0               ; 0 or NA_FILL
phase           fcb     0
mon             fcb     0
yb              fcb     0               ; the box's bottom row
i               fcb     0
ty              fcb     0
f_bl            fcb     0
p_drv           fcb     0
sr              zmb     6
v               zmb     5               ; month, day, year, hour, minutes
w               zmb     3
d_wt            zmb     4
u_cd            fdb     0
thc             fcb     0               ; Thistle's settings: some to keep
thd             fcb     0               ;   the drives among them
thp             fcb     0               ;   the printer's
thu             fdb     0               ;   its descriptor
tg              fcb     0               ;   given by Thistle
sw              fcb     0               ;   the switches (P_THSW)
ap              fcb     0               ;   P_THAP
bt              fcb     0
od              zmb     5               ; the drives before
rp_cc           fcb     0               ; TIGER Prefs read?
t_name          zmb     NLEN+1
t_date          zmb     10
t_time          zmb     10
u_name          zmb     NLEN+1
u_val           zmb     NLEN+3
ui_rec          zmb     UR_SIZE

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
