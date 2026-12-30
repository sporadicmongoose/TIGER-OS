; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vidfull.asm - the video drivers' full parts (2026-12-28; include/driver.inc;
; docs/driver-standard.md): "Display.VDG", the 256 x 192 screen's, and, with
; -DGIME=1, "Display.GIME", the Color Computer 3's. The low part is "Video"
; (drivers/video.asm), which opens the one its machine has. In an 8K block
; of far memory on a MOOH and a Color Computer 3; on a stock 64K read into
; the pool for the call. Here is what Settings > Display shows, and only what
; this screen can do. No hardware here.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "driver.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_DRIVR|ML_6809
                fcb     $81
                fcb     0
                fdb     x_exports
                fdb     0
                fcb     MC_DISPLAY,0
                ifdef   GIME
card            DRIVER_CARD MC_DISPLAY,1,DRM_CC3,DRF_FULL,DRB_BUILTIN
                fcn     "Display.GIME"
mod_name        fcs     "Display.GIME"
                else
card            DRIVER_CARD MC_DISPLAY,0,DRM_CC2+DRM_DRAGON,DRF_FULL,DRB_BUILTIN
                fcn     "Display.VDG"
mod_name        fcs     "Display.VDG"
                endc
x_exports       fdb     x_features,x_apply,x_info,x_panel,x_status,x_none,x_modes

x_apply         jmp     VidApply        ; (the low part does it all)

x_features      equ     *
                ifndef  GIME
                pshs    d               ; (2026-12-30) red and blue as they are
                lda     #$FF            ;   now: start-up's question may have
                jsr     ArtPhase        ;   been answered since
                tsta
                bmi     xf_1            ; (not known: as saved)
                sta     vidCfg+1
xf_1            puls    d
                endc
                leay    v_tab,pcr
                pshs    d
                ldd     #tab_end-v_tab
                std     dr_n,pcr
                puls    d
                lbsr    drv_answer
                bcs     xf_x
                leay    v_pages-v_tab,x
xf_x            rts
x_panel         equ     *
x_none          ldx     #INV_PARAM      ; (none of its own: the system draws it)
                orcc    #$01
                rts
; DRX_STATUS: the screen in use
x_status        pshs    d,x,u
                leax    v_stat,pcr      ; (its size: by the setting)
                ifdef   GIME
                ldd     scrWidth        ; (2026-12-30) a screen of its own: that
                cmpd    #640
                beq     xst_6
                cmpd    #320
                beq     xst_3
                leay    s_256,pcr       ; a desk: by the setting
                ldb     vidCfg
                cmpb    #3
                blo     xst_1
                leay    s_640,pcr       ; (LEAY sets Z itself: compared again)
                cmpb    #3
                beq     xst_1
                leay    s_320,pcr
                bra     xst_1
xst_6           leay    s_640,pcr
                bra     xst_4
xst_3           leay    s_320,pcr
xst_4           ldb     scrHeight       ; (225 rows or 200)
                cmpb    #200
                bne     xst_1
                leay    s_62-s_640,y    ; (s_322 as far behind s_320)
xst_1           ldb     #10
                leax    v_stsz-v_stat,x
xst_2           lda     ,y+
                sta     ,x+
                decb
                bne     xst_2
                endc
                puls    d,x,u
                leay    v_stat,pcr
                pshs    d
                ldd     #st_end-v_stat
                bra     xm_1
x_info          leay    v_info,pcr
                pshs    d
                ldd     #in_end-v_info
                bra     xm_1
x_modes         leay    v_mlist,pcr
                pshs    d
                ldd     #ml_end-v_mlist
xm_1            std     dr_n,pcr
                puls    d
                include "drvfull.inc"   ; (falls into drv_answer)

v_stat          fcn     "Screen now"
v_stsz          fcn     "256 x 192"
                fcb     0
st_end          equ     *
                ifdef   GIME
s_256           fcn     "256 x 192"
s_320           fcn     "320 x 225"
s_640           fcn     "640 x 225"
s_322           fcn     "320 x 200"
s_62            fcn     "640 x 200"
                endc

; who it is, for the control panel (DRI_)
v_info          fdb     in_name-v_info,in_maker-v_info,in_text-v_info
                fdb     in_icon-v_info,0,0
                fcb     0
                ifdef   GIME
in_name         fcn     "GIME video"
in_maker        fcn     "Tandy"
in_text         fcn     "The Color Computer 3's own screens, up to 640 x 225."
                else
in_name         fcn     "VDG video"
in_maker        fcn     "Motorola MC6847"
in_text         fcn     "The 256 x 192 screen, in black and white or green."
                endc
in_icon         fcb     3,18            ; a monitor, 24 x 18
                fcb     $7F,$FF,$FE,$80,$00,$01,$8F,$FF,$F1,$90,$00,$09
                fcb     $90,$00,$09,$91,$C0,$09,$91,$00,$09,$90,$00,$09
                fcb     $90,$00,$09,$90,$00,$09,$90,$00,$09,$8F,$FF,$F1
                fcb     $80,$00,$01,$7F,$FF,$FE,$00,$3C,$00,$00,$3C,$00
                fcb     $03,$FF,$C0,$03,$FF,$C0
in_end          equ     *

; the modes: a count, then 6 bytes each: its number (VidFull's A), width (2),
; lines, colours, flags (bit 7 a GUI mode, 5 artifact pairs turned into
; colours, 4 the lines a choice: VidFull's B, listed at 225)
v_mlist         equ     *
                ifdef   GIME
                fcb     6+21+1          ; (+1: the four-colour desk, last)
                else
                fcb     6
                endc
                fcb     $80
                fdb     256
                fcb     192,2,$80           ; the GUI
                fcb     0
                fdb     128
                fcb     96,2,0             ; 0 RG2
                fcb     1
                fdb     128
                fcb     96,4,0             ; 1 CG3
                fcb     2
                fdb     128
                fcb     192,2,0             ; 2 RG3
                fcb     3
                fdb     128
                fcb     192,4,0             ; 3 CG6
                fcb     4
                fdb     256
                ifdef   GIME
                fcb     192,2,$20       ; 4 RG6, the pairs turned into colours
                else
                fcb     192,2,0         ; 4 RG6
                endc
                ifdef   GIME
                fcb     $10
                fdb     128
                fcb     225,2,$10
                fcb     $11
                fdb     160
                fcb     225,2,$10
                fcb     $12
                fdb     256
                fcb     225,2,$10
                fcb     $13
                fdb     320
                fcb     225,2,$10
                fcb     $14
                fdb     512
                fcb     225,2,$10
                fcb     $15
                fdb     640
                fcb     225,2,$10
                fcb     $16
                fdb     64
                fcb     225,4,$10
                fcb     $17
                fdb     80
                fcb     225,4,$10
                fcb     $18
                fdb     128
                fcb     225,4,$10
                fcb     $19
                fdb     160
                fcb     225,4,$10
                fcb     $1A
                fdb     256
                fcb     225,4,$10
                fcb     $1B
                fdb     320
                fcb     225,4,$10
                fcb     $1C
                fdb     512
                fcb     225,4,$10
                fcb     $1D
                fdb     640
                fcb     225,4,$10
                fcb     $1E
                fdb     40
                fcb     225,16,$10
                fcb     $1F
                fdb     64
                fcb     225,16,$10
                fcb     $20
                fdb     80
                fcb     225,16,$10
                fcb     $21
                fdb     128
                fcb     225,16,$10
                fcb     $22
                fdb     160
                fcb     225,16,$10
                fcb     $23
                fdb     256
                fcb     225,16,$10
                fcb     $24
                fdb     320
                fcb     225,16,$10
                fcb     $81             ; (2026-12-22) the GUI in four colours:
                fdb     256             ;   the desk (Display's Screen: Colour),
                fcb     192,4,$A0       ;   artifact pairs as colours
                endc
ml_end          equ     *

ST_CHOICE       equ     2
ST_DROP         equ     10
ST_TILES        equ     6
ST_CAPTION      equ     7
ST_PICTURE      equ     8
ST_SWATCH       equ     5
v_tab           fdb     vidCfg          ; the settings' block; its place and size
                fcb     24,8            ;   in TIGER Prefs
                ifdef   GIME
                fcb     ST_DROP,0       ; (2026-12-30: a drop-down list)
                fcn     "Screen:"
                fcb     9
                fcn     "256 x 192, 2 colors"
                fcn     "256 x 192, green"
                fcn     "256 x 192, 4 colors"
                fcn     "640 x 225, 2 colors"
                fcn     "320 x 225, 2 colors"
                fcn     "320 x 225, 16 colors*" ; (5, 6: from the next start, 512K)
                fcn     "640 x 225, 4 colors*"
                fcn     "320 x 200, 16 colors*" ; (7, 8: the same with 200 rows)
                fcn     "640 x 200, 4 colors*"
                fcb     ST_CAPTION,0
                fcn     "* at next start,"
                fcn     " 512K"
                fcb     ST_CHOICE,6
                fcn     "Monitor:"
                fcb     2
                fcn     "RGB"
                fcn     "Composite"
                else
                fcb     ST_CHOICE,0
                fcn     "Look:"         ; (one 2-colour screen, two looks: only
                fcb     2               ;   the VDG's CSS differs)
                fcn     "White"
                fcn     "Green (clearer on a TV)"
                fcb     ST_SWATCH,1     ; (2026-12-30) the artifact colors' phase: it
                fcn     "This box is:"  ;   differs from one power-on to the next.
                fcb     $AA,2           ;   The box's dots stay, the user says what
                fcn     "Red"           ;   it looks like, as at start-up: Blue swaps
                fcn     "Blue"          ;   the two
                endc
                fcb     ST_CHOICE,3     ; the names under icons: the system font,
                fcn     "Icon names:"   ;   or TIGER 5 (the deskTop)
                fcb     2
                fcn     "Normal"
                fcn     "Small"
                fcb     ST_TILES,2
                fcn     "Background:"
                fcb     8
                fcb     2,7,5,3,15,17,19,0
                fcb     ST_PICTURE,5
                fcn     "Wallpaper:"
                fcn     "Wallpaper "
                fcb     9
                fcn     "None"
                fcn     "Ripples"
                fcn     "Horizon"
                fcn     "Dusk"
                fcn     "Stripes"
                fcn     "Tora"
                fcn     "Lake"
                fcn     "Parrot"
                fcn     "Parrot B&W"
                fcb     0
v_pages         fcn     "Screen"
                fcn     "Desk"
                fcn     "More"
tab_end         equ     *
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
