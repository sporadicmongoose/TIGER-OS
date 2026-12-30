; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; boing3.asm - "Boing Ball 3" (2026-12-29): the ball on a Color Computer 3,
; 320 x 225 in 16 colours, only through the Display Manager's calls.
;
; The ball is one picture: its dots name their place round the ball (12 of
; the 16 colours), and the palette turns it. Colours 0-3 are the wall, its
; lines, and both in the shadow. A box round the ball is made in memory
; (only what isn't ball: tools/mkboing3.py's runs) and put on the screen
; with one DM_BLIT. (2026-12-30) On two screens, where there is memory for
; them: drawn on the hidden one, then DM_FLIP, so no picture is ever seen
; half drawn. Keys: M the sound, SPACE holds, Q the deskTop.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "iolib.inc"
                include "displib.inc"
                include "soundlib.inc"

k_ticks         equ     $40
WALL_T          equ     8               ; the wall's first and last lines
WALL_B          equ     184
PLAIN           equ     8               ; the wall put back so many lines at once
X_MIN           equ     4*256           ; the box's left side, in bytes (8.8)
X_MAX           equ     106*256         ; (106 + BX_W = the screen's 160)
Y_MAX           equ     WALL_B-BA_H     ; the ball's top on the floor
GRAV            equ     11              ; lines / 256 a 60th, a 60th
BOUNCE          equ     -800            ; the speed it leaves the floor with

                org     0
d_vert          rmb     160             ; the wall's two kinds of row
d_horz          rmb     160
d_line          rmb     160             ; a row on its way to the screen
d_plain         rmb     BX_W*PLAIN      ; the wall where the ball was
d_size          equ     *

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     d_size
mod_name        fcs     "Boing Ball 3"

app_start       leau    mod_end,pcr     ; (M_MEM: the memory after the module)
                stu     v_data,pcr
                lda     mmuKind
                cmpa    #2
                lbne    no_full
                lda     #$24            ; 320 x 225 x 16
                ldb     #$82            ; two screens; or one
                sta     v_two,pcr
                DM      DM_FULL
                bcc     as_1
                clr     v_two,pcr
                lda     #$24
                ldb     #2
                DM      DM_FULL
                lbcs    no_full
as_1            lbsr    palette
                lbsr    rows
                lbsr    wall
                tst     v_two,pcr
                beq     as_2
                DM      DM_FLIP
                lbsr    rows            ; (d_line is the floor's now)
                lbsr    wall
as_2
                ldd     <k_ticks
                std     v_last,pcr
main            jsr     GetNextChar
                tsta
                beq     m_go
                anda    #$DF
                cmpa    #'Q'
                beq     quit
                cmpa    #'M'
                bne     m_1
                com     v_mute,pcr
                bra     m_go
m_1             tsta                    ; SPACE
                bne     m_go
                com     v_hold,pcr
m_go            tst     v_two,pcr       ; (DM_FLIP waits for the frame)
                bne     m_go1
                DM      DM_VSYNC
m_go1
                ldd     <k_ticks        ; the 60ths since the last picture
                tfr     d,x
                subd    v_last,pcr
                stx     v_last,pcr
                tsta
                bne     m_most
                cmpb    #6              ; (more would leave the box)
                bls     m_n
m_most          ldb     #6
m_n             tst     v_hold,pcr
                lbne    main
                stb     v_n,pcr
                lda     v_oldy1,pcr     ; where it is on the screen drawn on:
                tst     v_two,pcr       ;   the picture before the last, or the
                bne     m_two           ;   last
                lda     v_y,pcr
m_two           sta     v_oldy,pcr
                lda     v_y,pcr
                sta     v_oldy1,pcr
m_step          bsr     move
                dec     v_n,pcr
                bne     m_step
                lbsr    compose
                tst     v_two,pcr
                bne     m_flip
                lbsr    palette
                lbsr    show
                bra     m_end
m_flip          lbsr    show
                DM      DM_FLIP
                lbsr    palette
m_end           lbra    main
quit            DM      DM_GUI
                jmp     EnterDeskTop
no_full         leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

;----------------------------------------------------------------------
; move: one 60th
;----------------------------------------------------------------------
move            ldd     v_x,pcr
                addd    v_vx,pcr
                std     v_x,pcr
                cmpd    #X_MIN
                bls     mv_wall
                cmpd    #X_MAX
                blo     mv_y
mv_wall         ldd     #0              ; a side: back, and turning the other way
                subd    v_vx,pcr
                std     v_vx,pcr
                addd    v_x,pcr
                std     v_x,pcr
                neg     v_spin,pcr
                bsr     boing
mv_y            ldd     v_vy,pcr
                addd    #GRAV
                std     v_vy,pcr
                addd    v_y,pcr
                std     v_y,pcr
                cmpa    #Y_MAX
                blo     mv_t
                ldd     #Y_MAX*256
                std     v_y,pcr
                ldd     #BOUNCE
                std     v_vy,pcr
                bsr     boing
mv_t            com     v_half,pcr      ; the ball turns every other 60th
                beq     mv_x
                lda     v_turn,pcr
                adda    v_spin,pcr
                bpl     mv_1
                lda     #11
mv_1            cmpa    #12
                blo     mv_2
                clra
mv_2            sta     v_turn,pcr
mv_x            rts
boing           tst     v_mute,pcr
                bne     mv_x
                SOUND   SN_BEEP
                rts

;----------------------------------------------------------------------
; compose: the box round the ball where it is now: all but the ball itself
;----------------------------------------------------------------------
compose         lda     v_y,pcr
                sta     v_line,pcr
                leay    b_box,pcr
                lda     #BA_H
                sta     v_k,pcr
                clra
co_row          sta     v_r,pcr
                ldb     v_line,pcr      ; what is behind it
                lbsr    rowat
                inc     v_line,pcr
                leax    b_ops,pcr
                tfr     a,b
                clra
                aslb
                rola
                ldd     d,x
                leax    d,x
co_op           lda     ,x+
                beq     co_end
                bmi     co_hi
                bita    #$40
                bne     co_sh
                lsra                    ; the wall as it is
                bcc     co_w
                ldb     ,u+
                stb     ,y+
                tsta
                beq     co_op
co_w            pshs    a
co_w1           ldd     ,u++
                std     ,y++
                dec     ,s
                bne     co_w1
                leas    1,s
                bra     co_op
co_sh           anda    #$3F            ; the wall in the shadow
                lsra
                bcc     co_s2
                ldb     ,u+
                orb     #$22
                stb     ,y+
                tsta
                beq     co_op
co_s2           pshs    a
co_s1           ldd     ,u++
                ora     #$22
                orb     #$22
                std     ,y++
                dec     ,s
                bne     co_s1
                leas    1,s
                bra     co_op
co_hi           bita    #$40
                bne     co_skip
                anda    #$3F            ; the ball's edges
                pshs    a
co_e1           lda     ,u+
                anda    ,x+
                ora     ,x+
                sta     ,y+
                dec     ,s
                bne     co_e1
                leas    1,s
                bra     co_op
co_skip         anda    #$3F            ; the ball: there already
                leau    a,u
                leay    a,y
                bra     co_op
co_end          lda     v_r,pcr
                inca
                dec     v_k,pcr
                lbne    co_row
                rts

; show: the box on the screen, then the wall where the ball was above or
; below it
show            leax    b_box,pcr
                lda     v_y,pcr
                ldb     #BA_H
                lbsr    put
                lda     v_oldy,pcr
                cmpa    v_y,pcr
                blo     sh_dn
                beq     sh_x
                suba    v_y,pcr         ; it went up: its old last rows
                sta     v_k,pcr
                lda     v_y,pcr
                adda    #BA_H
                bra     sh_l
sh_dn           nega                    ; it went down: its old first rows
                adda    v_y,pcr
                sta     v_k,pcr
                lda     v_oldy,pcr
sh_l            sta     v_line,pcr      ; those lines made, then put at once
                sta     v_r,pcr
                ldy     v_data,pcr
                leay    d_plain,y
                pshs    y
                clr     v_n,pcr
sh_r            ldb     v_line,pcr
                bsr     rowat
                inc     v_line,pcr
                lda     #BX_W/2
                pshs    a
sh_c            ldd     ,u++
                std     ,y++
                dec     ,s
                bne     sh_c
                leas    1,s
                inc     v_n,pcr
                dec     v_k,pcr
                beq     sh_p
                lda     v_n,pcr
                cmpa    #PLAIN
                blo     sh_r
sh_p            puls    x
                lda     v_r,pcr
                ldb     v_n,pcr
                bsr     put
                lda     v_line,pcr
                tst     v_k,pcr
                bne     sh_l
sh_x            rts
; rowat: B = a line of the wall -> U = its dots at the box. A, X, Y kept
rowat           ldu     v_data,pcr
                andb    #15
                cmpb    #WALL_T
                beq     ra_h
                leau    d_vert,u
                bra     ra_x
ra_h            leau    d_horz,u
ra_x            ldb     v_x,pcr
                leau    b,u             ; (b < 128)
                rts
; put: X = rows of BX_W bytes, A = the first line, B = how many: at the box
put             sta     <r2L
                stb     <r1H
                lda     #BX_W
                sta     <r1L
                ldb     v_x,pcr
                clra
                aslb
                rola
                std     <r3
                clra
                clrb
                std     <r5
                DM      DM_BLIT
                rts
;----------------------------------------------------------------------
; palette: colours 4-15 where the ball has turned to
;----------------------------------------------------------------------
palette         leay    v_pal+4,pcr
                leax    p_ball,pcr
                lda     v_turn,pcr
                leax    a,x
                ldb     #12
pa_1            lda     ,x+
                sta     ,y+
                decb
                bne     pa_1
                leax    v_pal,pcr
                lda     #$FF
                DM      DM_PALETTE
                rts
v_pal           fcb     %111000,%101000,%000111,%000101 ; light grey, purple; in the shadow
                zmb     12
                                        ; RGB codes, R1 G1 B1 R0 G0 B0: red, a
p_ball          fcb     $24,$24,$24,$24,$24,$3C,$3F,$3F,$3F,$3F,$3F,$3C ; pink edge, white
                fcb     $24,$24,$24,$24,$24,$3C,$3F,$3F,$3F,$3F,$3F,$3C

;----------------------------------------------------------------------
; rows: the wall's rows
;----------------------------------------------------------------------
rows            ldu     v_data,pcr
                ldb     #160
                leax    ,u
ro_1            clr     d_line,x        ; (for the lines above the wall)
                clr     d_vert,x
                clr     d_horz,x
                leax    1,x
                decb
                bne     ro_1
                leax    16,u            ; the wall: bytes 16 to 143, a line
                ldb     #128            ;   down every 8, and the last
ro_2            lda     #$11
                sta     d_horz,x
                bitb    #7
                bne     ro_3
                lda     #$10
                sta     d_vert,x
ro_3            leax    1,x
                decb
                bne     ro_2
                lda     #$10
                sta     d_vert,x
                sta     d_horz,x
                rts

; wall: the wall and the floor on the screen, a row at a time
wall            clr     v_line,pcr
wa_1            lda     v_line,pcr
                ldx     v_data,pcr
                cmpa    #WALL_T
                blo     wa_l
                anda    #15
                cmpa    #WALL_T
                beq     wa_h
                leax    d_vert,x
                bra     wa_o
wa_h            leax    d_horz,x
                bra     wa_o
wa_l            leax    d_line,x
wa_o            lbsr    oneline
                lda     v_line,pcr
                cmpa    #WALL_B
                blo     wa_1
; the floor: 17 lines spreading from the wall to the front, a row at a time
; (dots x 128: the row's first, and the step to the next)
                ldd     #32*128
                std     v_fx,pcr
                ldd     #16*128
                std     v_fs,pcr
wa_2            ldy     v_data,pcr
                leay    d_line,y
                ldb     #160            ; the row empty, or for a line across
wa_3            clr     ,y+             ;   (b_across) all of it
                decb
                bne     wa_3
                leay    -160,y
                clr     v_n,pcr
                leax    b_across,pcr
wa_a            lda     ,x+
                beq     wa_b
                cmpa    v_line,pcr
                bne     wa_a
                inc     v_n,pcr
wa_b            ldu     #17
                ldd     v_fx,pcr
wa_4            pshs    d
                aslb                    ; / 128: the dot
                rola
                tfr     a,b
                lda     #0
                rola
                lsra                    ; / 2: the byte, C = its right dot
                rorb
                lda     #$10
                bcc     wa_5
                lda     #$01
wa_5            leax    b,y             ; (b < 128, or beyond)
                tstb
                bpl     wa_6
                leax    256,x
wa_6            ora     ,x
                sta     ,x
                puls    d
                addd    v_fs,pcr
                leau    -1,u
                cmpu    #0
                bne     wa_4
                tst     v_n,pcr
                beq     wa_8
wa_7            lda     ,y              ; across: from the first line
                bne     wa_7a
                leay    1,y
                bra     wa_7
wa_7a           lda     #$11            ;   to the last (X: its byte)
                pshs    x
wa_7b           sta     ,y+
                cmpy    ,s
                bls     wa_7b
                leas    2,s
wa_8            ldx     v_data,pcr
                leax    d_line,x
                bsr     oneline
                ldd     v_fx,pcr
                subd    #96
                std     v_fx,pcr
                ldd     v_fs,pcr
                addd    #12
                std     v_fs,pcr
                lda     v_line,pcr
                cmpa    #WALL_B+33
                lblo    wa_2
                rts
b_across        fcb     WALL_B,WALL_B+3,WALL_B+8,WALL_B+16,WALL_B+32,0
oneline         lda     #160
                sta     <r1L
                lda     #1
                sta     <r1H
                lda     v_line,pcr
                sta     <r2L
                clra
                clrb
                std     <r3
                std     <r5
                DM      DM_BLIT
                inc     v_line,pcr
                rts

dlg             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,24
                fdb     s_no
                fcb     DBTXTSTR,8,40
                fdb     s_no2
                fcb     OK,2,72
                fcb     0
s_no            fcn     "Boing Ball 3 needs a Color"
s_no2           fcn     "Computer 3 with 512K."

v_data          fdb     0
v_x             fdb     20*256          ; the box's left side, bytes (8.8)
v_vx            fdb     110
v_y             fdb     16*256          ; the ball's top, lines (8.8)
v_vy            fdb     0
v_oldy          fcb     16
v_oldy1         fcb     16
v_two           fcb     0
v_spin          fcb     1
v_turn          fcb     0
v_half          fcb     0
v_mute          fcb     0
v_hold          fcb     0
v_last          fdb     0
v_n             fcb     0
v_k             fcb     0
v_r             fcb     0
v_line          fcb     0
v_fx            fdb     0
v_fs            fdb     0
                include "boing3.inc"
                fcb     0,0,0
mod_end         equ     *
