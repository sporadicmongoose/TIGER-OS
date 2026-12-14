; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; ---------------------------------------------------------------------
; clockinfo.asm - Clock Info: the full date and time, with an analog
; clock, in a box (the deskTop's clock box clicked; 2026-11-01,
; the analog clock "a flex against the C64 and C128"). Out of the deskTop
; since 0.6 (2026-11-07: the deskTop split, so programs fit
; beside it on a 64K machine): a desk accessory kept as a SYSTEM file.
; Set Clock: daReply set and "Clock" in utilName, for the deskTop to run.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     16
mod_name        fcs     "Clock Info"

; (0.549) "TW" with one byte: nothing of the screen kept for it but its
; dialog boxes' own (the whole screen does not fit the save-under area on a
; 64K CoCo, so the deskTop redrew it when this closed: 2026-11-09)
                fcc     "TW"
                fcb     191,191
                fdb     0,7
da_start        clr     daReply
                lbsr    dt_long_date    ; "Sunday", "November 1, 2026"
                leax    dt_time_buf,pcr
                bsr     dt_fmt_time     ; "01:05 PM"
                leax    dlg_clock,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L            ; Set Clock pressed: the Clock panel
                cmpa    #DB_SETCLK      ;   next (the deskTop runs it)
                bne     dci_x
                leax    s_clock,pcr
                ldu     #utilName
dci_c           lda     ,x+
                sta     ,u+
                bne     dci_c
                inc     daReply
dci_x           jmp     RstrAppl
s_clock         fcn     "Clock"
DB_SETCLK       equ     $25
db_sc_go        lda     #DB_SETCLK
                sta     sysDBData
                jmp     RstrFrmDialogue
db_sc_icon      fdb     db_setclk
                fcb     0,0,db_setclk_w,16
                fdb     db_sc_go

dlg_clock       fcb     DEF_DB_POS|1
                fcb     DB_USR_ROUTINE
                fdb     dt_clock_face
                fcb     DBTXTSTR,12,20
                fdb     dt_dow_buf
                fcb     DBTXTSTR,12,32
                fdb     dt_date_buf
                fcb     DBTXTSTR,12,48
                fdb     dt_time_buf
                fcb     DBUSRICON,2,70
                fdb     db_sc_icon
                fcb     OK,16,70
                fcb     0

; X = buffer -> "hh:MM AM" (12-hour, two-digit hour, as GEOS's deskTop),
; or "hh:MM" with the 24-hour clock (Clock panel)
dt_fmt_time     bsr     dt_fmt_hm
                lda     clkFmt
                bita    #CLK_24H
                bne     dft_x
                lda     #$20
                sta     ,x+
                lda     #'A
                ldb     hour
                cmpb    #12
                blo     dft_am
                lda     #'P
dft_am          sta     ,x+
                lda     #'M
                sta     ,x+
                clr     ,x
dft_x           rts

; X = buffer -> "hh:MM" (12-hour, two-digit hour as C64 GEOS; or 00-23
; with the 24-hour clock); X at its end
dt_fmt_hm       ldb     clkFmt
                lda     hour
                bitb    #CLK_24H        ; (after the LDA: it sets Z)
                bne     dfh_1
                cmpa    #12
                blo     dfh_0
                suba    #12
dfh_0           tsta                    ; 0 -> 12
                bne     dfh_1
                lda     #12
dfh_1           bsr     dt_dec2
                lda     #':
                sta     ,x+
                lda     minutes
                bsr     dt_dec2
                clr     ,x
                rts



; A = 0-99 -> two ASCII digits at X+
dt_dec2         ldb     #'0-1
dd2_l           incb
                suba    #10
                bcc     dd2_l
                adda    #10+'0
                stb     ,x+
                sta     ,x+
                rts

; The weekday and the long date into dt_dow_buf and dt_date_buf. The
; weekday by Sakamoto's method; for the years 2000-2099 (the Kernal's year
; is 0-99) it reduces to (y + y/4 + t[m] + d) mod 7, y = year - 1 in
; January and February (-1 for 2000's), 0 = Sunday.
dt_long_date    ldb     year
                lda     month
                cmpa    #3
                bhs     dld_y
                decb                    ; Jan, Feb: the year before
dld_y           pshs    b
                asrb                    ; y / 4, floored (-1 -> -1)
                asrb
                addb    ,s+
                addb    #7              ; keeps -1 + -1 positive
                lda     month
                leax    dt_dow_t-1,pcr
                addb    a,x
                addb    day
dld_m7          cmpb    #7
                blo     dld_d
                subb    #7
                bra     dld_m7
dld_d           tfr     b,a
                leax    s_days,pcr
                bsr     dt_nth
                leau    dt_dow_buf,pcr
dld_c1          lda     ,x+
                sta     ,u+
                bne     dld_c1
                lda     month           ; "November 1, 2026"
                deca
                leax    s_months,pcr
                bsr     dt_nth
                leau    dt_date_buf,pcr
dld_c2          lda     ,x+
                beq     dld_c2x
                sta     ,u+
                bra     dld_c2
dld_c2x         tfr     u,x
                lda     #$20
                sta     ,x+
                lda     day
                cmpa    #10
                bhs     dld_d2
                adda    #'0
                sta     ,x+
                bra     dld_dd
dld_d2          bsr     dt_dec2
dld_dd          ldd     #',*256+$20     ; ", 20"
                std     ,x++
                ldd     #'2*256+'0
                std     ,x++
                lda     year
                lbsr    dt_dec2
                clr     ,x
                rts

; X = strings one after another, A = n -> X = the nth (from 0)
dt_nth          tsta
                beq     dnt_x
dnt_l           tst     ,x+
                bne     dnt_l
                deca
                bne     dnt_l
dnt_x           rts

dt_dow_t        fcb     0,3,2,5,0,3,5,1,4,6,2,4
s_days          fcn     "Sunday"
                fcn     "Monday"
                fcn     "Tuesday"
                fcn     "Wednesday"
                fcn     "Thursday"
                fcn     "Friday"
                fcn     "Saturday"
s_months        fcn     "January"
                fcn     "February"
                fcn     "March"
                fcn     "April"
                fcn     "May"
                fcn     "June"
                fcn     "July"
                fcn     "August"
                fcn     "September"
                fcn     "October"
                fcn     "November"
                fcn     "December"
dt_dow_buf      zmb     10

; The analog clock in the clock window (2026-11-01): a 60-sided
; circle, hour ticks and two hands, drawn with DrawLine from a quarter-sine
; table (no stored picture). The hands are two pixels wide.
DT_CK_X         equ     184             ; the face's centre (its radii:
DT_CK_Y         equ     70              ;   dtclock.inc)
dt_clock_face   lda     #1              ; black
                sta     dt_ckc,pcr
                leau    dt_ell,pcr      ; the ellipse: each point of the
dcf_e           lda     ,u+             ;   quadrant table, 4 ways
                cmpa    #$FF
                beq     dcf_ed
                ldb     ,u+
                pshs    u
                sta     dt_ex,pcr
                stb     dt_ey,pcr
                bsr     dcf_pt4
                puls    u
                bra     dcf_e
dcf_ed          bra     dcf_tk
dcf_pt4         ldd     dt_ex,pcr       ; (cx +- dx, cy +- dy)
                bsr     dcf_pt
                neg     dt_ex,pcr
                ldd     dt_ex,pcr       ; (A dx, B dy)
                bsr     dcf_pt
                neg     dt_ey,pcr
                ldd     dt_ex,pcr       ; (A dx, B dy)
                bsr     dcf_pt
                neg     dt_ex,pcr
                ldd     dt_ex,pcr       ; (A dx, B dy)
dcf_pt          pshs    a               ; A = dx, B = dy (signed)
                addb    #DT_CK_Y
                stb     <r11L
                puls    b
                sex
                addd    #DT_CK_X
                std     <r3
                andcc   #$F6
                orcc    #$01            ; black
                jmp     DrawPoint
dt_ex           fcb     0
dt_ey           fcb     0
dcf_tk
                clr     dt_ckm,pcr      ; the hour ticks
dcf_t           lda     dt_ckm,pcr
                ldb     #DT_CK_RY-4
                lbsr    dt_pt1
                lda     dt_ckm,pcr
                ldb     #DT_CK_RY
                lbsr    dt_pt2
                lbsr    dt_line
                lda     dt_ckm,pcr
                adda    #5
                sta     dt_ckm,pcr
                cmpa    #60
                blo     dcf_t
                bsr     dt_ck_calc      ; the hands, in black
                lda     #1
                sta     dt_ckc,pcr
                bsr     dt_ck_draw
                lda     seconds         ; the second hand, then kept moving
                sta     dt_ck_sp,pcr    ;   by appMain while the window is
                bsr     dt_ck_sec       ;   open (2026-11-01)
                leax    dt_ck_tick,pcr
                stx     appMain
                rts

; appMain while the clock window is open: on each new second the second
; hand moves (erased in white, drawn in black); on a new minute the hour and
; minute hands are erased and redrawn too; the hands always go back over
; the erased second hand. Drawn to the screen only (the dialog's area).
dt_ck_tick      lda     seconds
                cmpa    dt_ck_sp,pcr
                beq     dck_x
                lda     <dispBufferOn
                pshs    a
                lda     #$80
                sta     <dispBufferOn
                clr     dt_ckc,pcr      ; the old second hand off
                bsr     dt_ck_sec
                lda     minutes
                cmpa    dt_ck_mn,pcr
                beq     dck_keep
                bsr     dt_ck_draw      ; a new minute: the old hands off
                bsr     dt_ck_calc
dck_keep        inc     dt_ckc,pcr      ; the hands, then the new second
                bsr     dt_ck_draw
                lda     seconds
                sta     dt_ck_sp,pcr
                bsr     dt_ck_sec
                puls    a
                sta     <dispBufferOn
dck_x           rts

; the hands' positions from the time: minute = minutes, hour = (hour mod
; 12) * 5 + minutes / 12
dt_ck_calc      lda     minutes
                sta     dt_ck_mn,pcr
                sta     dt_ck_mp,pcr
                lda     hour
                cmpa    #12
                blo     dcc_h
                suba    #12
dcc_h           ldb     #5
                mul
                pshs    b
                lda     minutes
                ldb     #-1
dcc_h12         incb
                suba    #12
                bcc     dcc_h12
                addb    ,s+
                stb     dt_ck_hp,pcr
                rts
; the hour and minute hands at their positions, in colour dt_ckc
dt_ck_draw      lda     dt_ck_mp,pcr
                ldb     #DT_CK_RY-5
                bsr     dcf_hand
                lda     dt_ck_hp,pcr
                ldb     #DT_CK_RY-9
                bra     dcf_hand
; the second hand (1 pixel, inside the hour ticks) in colour dt_ckc
dt_ck_sec       lda     dt_ck_sp,pcr
                sta     dt_ckm,pcr
                clrb
                bsr     dt_pt1
                lda     dt_ckm,pcr
                ldb     #DT_CK_RY-5
                bsr     dt_pt2
                lbra    dt_line

dcf_hand        sta     dt_ckm,pcr      ; A = position 0-59, B = length:
                stb     dt_ckl,pcr      ;   centre to tip, twice (x, x + 1)
                clrb
                bsr     dt_pt1
                lda     dt_ckm,pcr
                ldb     dt_ckl,pcr
                bsr     dt_pt2
                lbsr    dt_line
                ldd     dt_lx1,pcr
                addd    #1
                std     dt_lx1,pcr
                ldd     dt_lx2,pcr
                addd    #1
                std     dt_lx2,pcr
                lbra    dt_line

; A = position 0-59 (0 at twelve), B = radius -> dt_lx1/ly1 (dt_pt1) or
; dt_lx2/ly2 (dt_pt2)
dt_pt1          sta     dt_pa,pcr
                bsr     dt_pt
                std     dt_lx1,pcr
                lda     dt_py,pcr
                sta     dt_ly1,pcr
                rts
dt_pt2          sta     dt_pa,pcr
                bsr     dt_pt
                std     dt_lx2,pcr
                lda     dt_py,pcr
                sta     dt_ly2,pcr
                rts
; -> D = x, dt_py = y. B is the radius in rows; across, it is 7/6 as many
; pixels (75/64), so the hands meet the ellipse. sin and cos from dt_sin
; (0-255), by quadrant: 0 dx = s, dy = -c; 1 dx = c, dy = s; 2 dx = -s,
; dy = c; 3 dx = -c, dy = -s.
dt_pt           stb     dt_pr,pcr
                lda     #75             ; rx = r * 75 / 64
                mul
                addd    #32
                lslb
                rola
                lslb
                rola
                sta     dt_prx,pcr
                lda     dt_pa,pcr
                clrb
dpt_q           cmpa    #15
                blo     dpt_k
                suba    #15
                incb
                bra     dpt_q
dpt_k           stb     dt_pq,pcr
                leax    dt_sin,pcr
                ldb     a,x
                stb     dt_ps,pcr       ; sin
                nega
                adda    #15
                ldb     a,x
                stb     dt_pc,pcr       ; cos
                lda     dt_pq,pcr       ; dx's and dy's magnitudes
                bita    #1
                bne     dpt_odd
                ldb     dt_ps,pcr       ; quadrants 0, 2: dx = s, dy = c
                lda     dt_pc,pcr
                bra     dpt_mg
dpt_odd         ldb     dt_pc,pcr       ; 1, 3: dx = c, dy = s
                lda     dt_ps,pcr
dpt_mg          pshs    a
                lda     dt_prx,pcr      ; dx = raw * rx / 256, rounded
                mul
                addd    #128
                sta     dt_pdx,pcr
                puls    b
                lda     dt_pr,pcr       ; dy = raw * r / 256, rounded
                mul
                addd    #128
                sta     dt_pdy,pcr
                lda     dt_pq,pcr       ; signs
                beq     dpt_s0
                cmpa    #2
                blo     dpt_sg          ; 1: +, +
                beq     dpt_s2
                neg     dt_pdx,pcr      ; 3: -, -
dpt_s0          neg     dt_pdy,pcr      ; 0: +, -
                bra     dpt_sg
dpt_s2          neg     dt_pdx,pcr      ; 2: -, +
dpt_sg          lda     dt_pdy,pcr
                adda    #DT_CK_Y
                sta     dt_py,pcr
                ldb     dt_pdx,pcr
                sex
                addd    #DT_CK_X
                rts
dt_pa           fcb     0
dt_prx          fcb     0
dt_ps           fcb     0
dt_pc           fcb     0
dt_pdx          fcb     0
dt_pdy          fcb     0

dt_line         ldd     dt_lx1,pcr      ; dt_lx1,ly1 - dt_lx2,ly2 in black
                std     <r3
                ldd     dt_lx2,pcr
                std     <r4
                lda     dt_ly1,pcr
                sta     <r11L
                lda     dt_ly2,pcr
                sta     <r11H
                andcc   #$F6            ; N clear (draw), C set black (dt_ckc
                tst     dt_ckc,pcr      ;   nonzero) or clear white
                beq     dln_w
                orcc    #$01
dln_w           jmp     DrawLine

dt_ckm          fcb     0
dt_ckc          fcb     1               ; drawing colour: 1 black, 0 white
dt_ck_sp        fcb     0               ; the positions drawn: second,
dt_ck_mp        fcb     0               ;   minute and hour hands, and the
dt_ck_hp        fcb     0               ;   minute they show
dt_ck_mn        fcb     0
dt_ckl          fcb     0
dt_pr           fcb     0
dt_pq           fcb     0
dt_py           fcb     0
dt_lx1          fdb     0
dt_lx2          fdb     0
dt_ly1          fcb     0
dt_ly2          fcb     0
dt_date_buf     zmb     24

dt_time_buf     zmb     16

                include "desktop/dtclock.inc"
                include "desktop/dtbutton.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
