; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; thset.asm - "Thistle", a page of Settings (2026-12-28; drawn by
; art/look_setpages.py thistle()): what TIGER takes at each start from the
; boot manager Thistle, a check box each (docs/install.md, "With Thistle").
; All drives follow Thistle: no box. What Thistle keeps back itself (block
; byte 45) has a dotted, empty box and "Not shared".
;
; Kept in TIGER Prefs 62 (a bit each, 1 off), used by Set Up at the next
; start (apps/setup.asm, th_in). One switched on again loses its bit in 63
; too ("put in place"), so that Thistle's value is taken anew and what TIGER
; has now is not read as the user's change.
;
; Keys: 1 to 6 the boxes; UP and DOWN the category; ENTER OK, BREAK Cancel.
; Another category chosen: what was changed is kept, as on the other pages.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"
                include "thistle.inc"
                include "aksyms.inc"    ; (appBase, th_blk)

P_THSW          equ     62              ; TIGER Prefs
P_THAP          equ     63
NBOX            equ     6
BY              equ     SF_PT+19        ; the first box's baseline
BH              equ     12
RY              equ     147             ; the line under them

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     256             ; TIGER Prefs' sector
mod_name        fcs     "Thistle"
                fcc     "TW"            ; (Settings' window: setframe.inc)
                fcb     191,13
                fdb     0,255

da_start        clr     daReply
                clr     here,pcr
                clr     held,pcr
                ldx     #th_blk         ; did Thistle start TIGER?
                ldd     ,x
                cmpd    #$5448          ; "TH"
                bne     ds_1
                inc     here,pcr
                ldd     THB_ID,x
                std     id,pcr
                ldd     THB_ID+2,x
                std     id+2,pcr
                lda     THB_SKIP,x      ; what it keeps back: bit 0 the first,
                clrb                    ;   1 the second, 2 the other four
                bita    #1
                beq     ds_h1
                orb     #1
ds_h1           bita    #2
                beq     ds_h2
                orb     #2
ds_h2           bita    #4
                beq     ds_h3
                orb     #$3C
ds_h3           stb     held,pcr
ds_1            lda     curDrive
                sta     p_drv,pcr
                lbsr    rd_prefs
                bcs     ds_2            ; (none: all on)
                lda     mod_end+P_THSW,pcr
                sta     sw,pcr
ds_2            lda     sw,pcr
                sta     sw0,pcr
                lbsr    drv_back
                lbsr    sf_who
                lbsr    sf_draw
                lda     sf_c,pcr
                lbsr    sf_name
                lbsr    sf_head
                ldb     here,pcr
                lbsr    sf_foot
                bsr     page
                leax    p_click,pcr
                stx     otherPressVec
                leax    p_key,pcr
                stx     keyVector
                rts

page            tst     here,pcr
                bne     pg_1
                leax    s_no1,pcr
                lda     #SF_PT+9
                bsr     say
                leax    s_no2,pcr
                lda     #SF_PT+23
; say: X = a string, A = its baseline, at the page's left
say             ldy     #SF_PX
say_y           sty     <r11
                sta     <r1H
                stx     <r0
                jmp     PutString
pg_1            leax    s_take,pcr
                lda     #SF_PT+6
                bsr     say
                clra
pg_l            pshs    a
                bsr     item
                puls    a
                inca
                cmpa    #NBOX
                blo     pg_l
                lda     #RY-5
                ldx     #SF_PX
                ldy     #SF_PR
                lbsr    sf_line
                leax    s_all,pcr
                lda     #RY+4
                bsr     say
                ldd     id,pcr          ; the disk's ID, if it has one
                bne     pg_id
                ldd     id+2,pcr
                beq     pg_x
pg_id           leay    s_id+3,pcr
                leau    id,pcr
                ldb     #4
pg_h            lda     ,u
                lsra
                lsra
                lsra
                lsra
                bsr     hex
                lda     ,u+
                anda    #15
                bsr     hex
                decb
                bne     pg_h
                leax    s_id,pcr
                lda     #RY+20
                bra     say
pg_x            rts
hex             adda    #'0
                cmpa    #'9
                bls     hx_1
                adda    #7
hx_1            sta     ,y+
                rts

; item: A = 0-5: its box, its name
item            sta     n,pcr
                ldb     #BH
                mul
                addb    #BY-8
                stb     y0,pcr
                bsr     box
                leax    s_items,pcr
                lda     n,pcr
it_n            beq     it_s
it_c            tst     ,x+
                bne     it_c
                deca
                bra     it_n
it_s            ldy     #SF_PX+14
                lda     y0,pcr
                adda    #8
                lbsr    say_y
                bsr     bit
                bitb    held,pcr
                beq     pg_x
                leax    s_not,pcr       ; at the right
                lbsr    sf_tw
                pshs    d
                ldd     #SF_PR+1
                subd    ,s++
                tfr     d,y
                leax    s_not,pcr
                lda     y0,pcr
                adda    #8
                lbra    say_y
; bit: B = box n's bit
bit             lda     n,pcr
                ldb     #1
bt_l            tsta
                beq     bt_x
                lslb
                deca
                bra     bt_l
bt_x            rts
; box: box n at y0: its edge (dotted if it is held back), a tick if it is on
box             clra
                jsr     SetPattern
                lda     y0,pcr
                sta     <r2L
                adda    #8
                sta     <r2H
                ldd     #SF_PX
                std     <r3
                ldd     #SF_PX+8
                std     <r4
                jsr     Rectangle
                bsr     bit
                bitb    held,pcr
                beq     bx_1
                lda     #$AA
                jmp     FrameRectangle
bx_1            lda     #$FF
                jsr     FrameRectangle
                bsr     bit
                bitb    sw,pcr
                bne     bt_x
                lda     #1              ; the tick: 7 columns, 2 dots each
                jsr     SetPattern
                leau    tk_y,pcr
                ldx     #SF_PX+1
bx_t            lda     ,u+
                bmi     bt_x
                adda    y0,pcr
                pshs    x,u
                sta     <r2L
                inca
                sta     <r2H
                stx     <r3
                stx     <r4
                jsr     Rectangle
                puls    x,u
                leax    1,x
                bra     bx_t
tk_y            fcb     3,4,5,6,4,3,2,$FF

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
p_click         tst     <mouseData      ; (presses only)
                bmi     pc_x
                UI      UI_INCLOSE
                lbcs    p_cancel
                lbsr    sf_hit
                cmpa    #$FF
                lbne    p_goto
                lbsr    sf_fhit
                deca
                lbeq    p_foot1
                deca
                lbeq    p_ok
                tst     here,pcr
                beq     pc_x
                ldd     <mouseXPos      ; a box, or its name
                cmpd    #SF_PX
                blo     pc_x
                cmpd    #SF_PR
                bhi     pc_x
                lda     <mouseYPos
                suba    #BY-9
                blo     pc_x
                clrb
pc_l            suba    #BH
                blo     pc_b
                incb
                bra     pc_l
pc_b            cmpb    #NBOX
                bhs     pc_x
                tfr     b,a
; flip: A = 0-5: on or off
flip            sta     n,pcr
                lbsr    bit
                bitb    held,pcr        ; (held back: nothing to switch)
                bne     pc_x
                eorb    sw,pcr
                stb     sw,pcr
                lda     n,pcr
                ldb     #BH
                mul
                addb    #BY-8
                stb     y0,pcr
                lbra    box
pc_x            rts

p_key           lda     keyData
                anda    #$7F
                cmpa    #CR
                beq     p_ok
                cmpa    #KEY_STOP
                beq     p_cancel
                cmpa    #KEY_ESC
                beq     p_cancel
                ldb     #1
                cmpa    #KEY_DOWN
                beq     pk_go
                ldb     #-1
                cmpa    #KEY_UP
                beq     pk_go
                suba    #'1
                blo     pc_x
                cmpa    #NBOX
                bhs     pc_x
                tst     here,pcr
                bne     flip
                rts
pk_go           tfr     b,a
                lbsr    sf_step
                beq     pc_x
p_goto          cmpa    sf_c,pcr
                beq     pc_x
                sta     go,pcr
                bsr     save
                lda     go,pcr
                lbsr    sf_goto         ; (back: its file is not there)
                bra     p_cancel
p_foot1         tst     here,pcr        ; (Close alone: no Cancel)
                beq     pc_x
                bra     p_cancel
p_ok            bsr     save
p_cancel        jmp     RstrAppl

;----------------------------------------------------------------------
; TIGER Prefs on the system drive
;----------------------------------------------------------------------
save            lda     sw,pcr
                cmpa    sw0,pcr
                beq     pc_x
                bsr     rd_prefs
                bcs     sv_e
                lda     fileTrScTab
                beq     sv_e
                leay    d_wt,pcr        ; its sector, for WriteFile
                sta     ,y
                lda     fileTrScTab+1
                sta     1,y
                clr     2,y
                clr     3,y
                lda     sw,pcr
                ldb     mod_end+P_THSW,pcr
                sta     mod_end+P_THSW,pcr
                coma                    ; on now, off before
                pshs    b
                anda    ,s+
                coma
                anda    mod_end+P_THAP,pcr
                sta     mod_end+P_THAP,pcr
                leax    d_wt,pcr
                stx     <r6
                leax    mod_end,pcr
                stx     <r7
                jsr     WriteFile
                bcs     sv_e
drv_back        lda     p_drv,pcr
                adda    #8
                jmp     SetDevice
sv_e            pshs    x
                bsr     drv_back
                puls    x
                leay    s_file,pcr
                jmp     ErrorBox

rd_prefs        lda     sysDrv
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
                jsr     ReadFile
rp_x            rts

s_no1           fcn     "TIGER was not started by Thistle."
s_no2           fcn     "It uses its own settings."
s_take          fcn     "At each start, take from Thistle:"
s_items         fcn     "Date and time"
                fcn     "Cartridges"
                fcn     "Printer and serial port"
                fcn     "Sound"
                fcn     "Joystick or mouse"
                fcn     "Monitor"
s_not           fcn     "Not shared"
s_all           fcn     "All drives always follow Thistle."
s_id            fcn     "ID 00000000"
s_file          fcn     "TIGER Prefs"
here            fcb     0               ; Thistle started TIGER
held            fcb     0               ; kept back there: a bit a box
sw              fcb     0               ; off here
sw0             fcb     0               ;   as it was
go              fcb     0
n               fcb     0
y0              fcb     0
p_drv           fcb     0
id              zmb     4
d_wt            zmb     4
ui_rec          zmb     UR_SIZE

                include "setframe.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
