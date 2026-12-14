; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; settings.asm - geos > Settings...: the System Settings box (
; 2026-11-02: one place for the settings panels), an icon for each panel.
; Out of the deskTop since 0.6 (2026-11-07: the deskTop split, so
; programs fit beside it on a 64K machine): a desk accessory kept as a
; SYSTEM file. The panel chosen: its name in utilName and daReply set; the
; deskTop runs it when this box has closed (one accessory at a time).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     16
mod_name        fcs     "Settings"

; (0.549) "TW": 8 pixels in the box's corner kept while it is open, not the
; whole screen (too big for the save-under area on a 64K CoCo: the deskTop
; redrew it when this closed); the box keeps what it covers itself
                fcc     "TW"
                fcb     191,191
                fdb     0,7

da_start        clr     daReply
                leax    s_snd,pcr       ; (0.606) the Sound panel: with its
                stx     <r6             ;   file in System (not on the 156K
                jsr     FindFile        ;   disk: no Sound Library there)
                bcc     ds_s
                leax    dlg_snd,pcr     ; no: its two entries nothing, the
                ldd     #s_none         ;   Multi-Pak's moved up into its
                std     3,x             ;   place
                std     8,x
                lda     #DBTXTSTR
                sta     ,x
                lda     #14
                sta     dlg_mpi+1,pcr
                lda     #104
                sta     dlg_mpi+6,pcr
                lda     #112
                sta     dlg_mpi+11,pcr
                inc     ds_nos,pcr
ds_s            lda     #DBUSRICON      ; (0.548) the Multi-Pak's panel: only
                sta     dlg_mpi,pcr     ;   with a Multi-Pak and its file in
                lda     $FF7F           ;   System (2026-11-09: a
                bita    #$CC            ;   driver pulled, its setting goes)
                bne     ds_nm           ;   (its register reads back)
                leax    s_mpi,pcr
                stx     <r6
                jsr     FindFile
                bcc     ds_m
ds_nm           clr     dlg_mpi,pcr     ; no: the box ends before it
ds_m            leax    dlg_settings,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L            ; an icon: its panel's name
                suba    #ST_DRIVES
                cmpa    #9
                bhs     ast_x
                leax    st_names,pcr
                tsta
                beq     ast_c
ast_n           tst     ,x+
                bne     ast_n
                deca
                bne     ast_n
ast_c           ldu     #utilName
ast_l           lda     ,x+
                sta     ,u+
                bne     ast_l
                inc     daReply
ast_x           jmp     RstrAppl

ST_DRIVES       equ     $21             ; what the icons answer, in the
ST_SWAP         equ     $22             ;   order of st_names
ST_INFO         equ     $23
ST_CLOCK        equ     $24
ST_DISPLAY      equ     $25
ST_INPUT        equ     $26
ST_JOY          equ     $27
ST_MPI          equ     $28
ST_SND          equ     $29
st_go9          lda     #ST_SND
                bra     st_ret
st_go8          lda     #ST_MPI
                bra     st_ret
st_go7          lda     #ST_JOY
                bra     st_ret
st_go6          lda     #ST_INPUT
                bra     st_ret
st_go5          lda     #ST_DISPLAY
                bra     st_ret
st_go4          lda     #ST_CLOCK
                bra     st_ret
st_go1          lda     #ST_DRIVES
                bra     st_ret
st_go2          lda     #ST_SWAP
                bra     st_ret
st_go3          lda     #ST_INFO
st_ret          sta     sysDBData
                jmp     RstrFrmDialogue
st_names        fcn     "Drives"
                fcn     "Swap Files"
                fcn     "System Info"
                fcn     "Clock"
                fcn     "Display"
                fcn     "Keyboard Mouse"
                fcn     "Joystick"
                fcn     "Multi-Pak"
                fcn     "Sound"

SB_B            equ     134             ; the box's bottom (0.554: no OK row)
dlg_settings    fcb     1               ; shadow; the box (two rows of four)
                fcb     24,SB_B
                fdb     32,223
                fcb     DB_USR_ROUTINE  ; (0.554: the title bar and close box,
                fdb     st_draw         ;   as a window's: no OK,
                fcb     DBOPVEC         ;   2026-11-09)
                fdb     st_click
                fcb     DBUSRICON,1,18  ; (0.606: System Info is in the geos
                fdb     st_ic1          ;   menu; its place here went to Sound)
                fcb     DBTXTSTR,7,48
                fdb     s_drives
                fcb     DBUSRICON,7,18
                fdb     st_ic2
                fcb     DBTXTSTR,52,48
                fdb     s_swap
                fcb     DBUSRICON,14,18
                fdb     st_ic4
                fcb     DBTXTSTR,110,48
                fdb     s_clock
                fcb     DBUSRICON,20,18
                fdb     st_ic5
                fcb     DBTXTSTR,153,48
                fdb     s_display
                fcb     DBUSRICON,1,55
                fdb     st_ic6
                fcb     DBTXTSTR,1,85
                fdb     s_kbm1
                fcb     DBTXTSTR,8,94
                fdb     s_kbm2
                fcb     DBUSRICON,7,55
                fdb     st_ic7
                fcb     DBTXTSTR,47,85
                fdb     s_joy
dlg_snd         fcb     DBUSRICON,14,55 ; (0.606; no Sound panel: nothing)
                fdb     st_ic9
                fcb     DBTXTSTR,109,85
                fdb     s_snd
dlg_mpi         fcb     DBUSRICON,20,55 ; (0: not shown, the box ends here;
                fdb     st_ic8          ;   in the Sound panel's place when
                fcb     DBTXTSTR,160,85 ;   that is not there)
                fdb     s_mpi1          ; ("Multi-Pak" on two lines, as
                fcb     DBTXTSTR,165,94 ;   "Keyboard Mouse")
                fdb     s_mpi2
                fcb     0
st_ic9          fdb     dt_ic_sound
                fcb     0,0,3,21
                fdb     st_go9
st_ic8          fdb     dt_ic_multipak
                fcb     0,0,3,21
                fdb     st_go8
st_ic1          fdb     dt_ic_drives
                fcb     0,0,3,21
                fdb     st_go1
st_ic2          fdb     dt_ic_swapset
                fcb     0,0,3,21
                fdb     st_go2
st_ic4          fdb     dt_ic_clockset
                fcb     0,0,3,21
                fdb     st_go4
st_ic5          fdb     dt_ic_display
                fcb     0,0,3,21
                fdb     st_go5
st_ic6          fdb     dt_ic_kbdmouse
                fcb     0,0,3,21
                fdb     st_go6
st_ic7          fdb     dt_ic_joystick
                fcb     0,0,3,21
                fdb     st_go7
s_st_title      fcn     "System Settings"
st_draw         lda     dlg_settings+2,pcr
                ldb     #24
                std     ui_rec+UR_B,pcr
                ldd     #32
                std     ui_rec+UR_L,pcr
                ldd     #223
                std     ui_rec+UR_R,pcr
                leax    s_st_title,pcr
                UI      UI_TITLE
                rts
st_click        tst     <mouseData      ; the close box: nothing chosen
                bmi     stc_x
                UI      UI_INCLOSE
                bcc     stc_x
                lda     #CANCEL
                sta     sysDBData
                jmp     RstrFrmDialogue
stc_x           rts
ui_rec          zmb     UR_SIZE
s_drives        fcn     "Drives"
s_swap          fcn     "Memory"        ; (0.672: Swap Files merged in; the file keeps its name)
s_info          fcn     "System Info"
s_clock         fcn     "Clock"
s_display       fcn     "Display"
s_kbm1          fcn     "Keyboard"
s_kbm2          fcn     "Mouse"
s_joy           fcn     "Joystick"
s_mpi           fcn     "Multi-Pak"
s_mpi1          fcn     "Multi-"
s_mpi2          fcn     "Pak"
s_snd           fcn     "Sound"
s_none          fcb     0
ds_nos          fcb     0               ; no Sound panel

                include "seticons.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
