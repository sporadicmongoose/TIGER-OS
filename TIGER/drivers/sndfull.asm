; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sndfull.asm - the sound devices' full parts (2026-12-30; include/driver.inc;
; docs/driver-standard.md), one source, a module for each device: -DDEV=1
; "Sound.SSC", 2 "Sound.O90", 3 "Sound.GMC", 4 "Sound.Computer" (sndCfg's
; numbers). What Settings > Sound shows for the device: who it is, how it is
; and only the settings it has. Which device plays is the page's own
; question (apps/sndset.asm), not a device's. No hardware here.
;
; The settings are of the page's copy of sndCfg, SNP_ in panels.inc: the page
; puts them where the Sound Library reads them.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "panels.inc"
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
                fcb     MC_SOUND,0
                ifeq    DEV-1
card            DRIVER_CARD MC_SOUND,1,DRM_CC2+DRM_CC3+DRM_DRAGON,DRF_FULL,DRB_CART
                fcn     "Sound.SSC"
mod_name        fcs     "Sound.SSC"
                endc
                ifeq    DEV-2
card            DRIVER_CARD MC_SOUND,2,DRM_CC2+DRM_CC3+DRM_DRAGON,DRF_FULL+DRF_WAITS,DRB_CART
                fcn     "Sound.O90"
mod_name        fcs     "Sound.O90"
                endc
                ifeq    DEV-3
card            DRIVER_CARD MC_SOUND,3,DRM_CC2+DRM_CC3+DRM_DRAGON,DRF_FULL,DRB_CART
                fcn     "Sound.GMC"
mod_name        fcs     "Sound.GMC"
                endc
                ifeq    DEV-4
card            DRIVER_CARD MC_SOUND,4,DRM_CC2+DRM_CC3+DRM_DRAGON,DRF_FULL,DRB_BUILTIN
                fcn     "Sound.Computer"
mod_name        fcs     "Sound.Computer"
                endc
x_exports       fdb     x_features,x_apply,x_info,x_none,x_status,x_none

x_apply         andcc   #$FE            ; (the page does it: apps/sndset.asm)
                rts
x_none          ldx     #INV_PARAM
                orcc    #$01
                rts
x_features      leay    v_tab,pcr
                pshs    d
                ldd     #tab_end-v_tab
                std     dr_n,pcr
                puls    d
                bsr     drv_answer
                bcs     xf_x
                leay    v_pages-v_tab,x
xf_x            rts
x_info          leay    v_info,pcr
                pshs    d
                ldd     #in_end-v_info
                bra     xm_1
x_status        leay    v_stat,pcr
                pshs    d
                ldd     #st_end-v_stat
                ifeq    DEV-3
                pshs    b               ; (the slot the user gave; no
                lda     sndCfg+1        ;   Multi-Pak: no such line)
                beq     xst_n
                adda    #'0
                sta     v_slot,pcr
                puls    b
                clra
                bra     xm_1
xst_n           puls    b
                subb    #v_voc-v_stat
                leay    v_voc-v_stat,y
                clra
                endc
xm_1            std     dr_n,pcr
                puls    d
                include "drvfull.inc"   ; (falls into drv_answer)

; how it is
v_stat          equ     *
                ifne    DEV-4
                fcn     "Slot"
v_slot          fcn     "?"             ; (it can't be told: the standard's "?")
                endc
v_voc           fcn     "Voices"
                ifne    DEV-4
                fcn     "3, and noise"
                else
                fcn     "none: a tone"
                endc
                fcn     "Speech"
                ifeq    DEV-1
                fcn     "its own voice"
                endc
                ifeq    DEV-2
                fcn     "TIGER's voice"
                endc
                ifge    DEV-3
                fcn     "none"
                endc
                fcb     0
st_end          equ     *

; who it is (DRI_)
v_info          fdb     in_name-v_info
                ifeq    DEV-3
                fdb     0               ; (its maker: not said)
                else
                fdb     in_maker-v_info
                endc
                fdb     in_text-v_info
                fdb     in_icon-v_info,0,0
                fcb     0
                ifeq    DEV-1
in_name         fcn     "Speech/Sound Cartridge"
in_maker        fcn     "Tandy"
in_text         fcn     "Plays and speaks by itself, while programs go on."
                endc
                ifeq    DEV-2
in_name         fcn     "Orchestra-90"
in_maker        fcn     "Tandy"
in_text         fcn     "Stereo. The computer makes its sound, and waits while it plays."
                endc
                ifeq    DEV-3
in_name         fcn     "Games Master Cartridge"
in_text         fcn     "Its sound chip plays by itself, while programs go on."
                endc
                ifeq    DEV-4
in_name         fcn     "The computer's own sound"
in_maker        fcn     "Tandy"
in_text         fcn     "Beeps and tones. Music and speech need a sound cartridge."
                endc
                ifeq    DEV-4
in_icon         fcb     3,18            ; a loudspeaker
                fcb     $00,$60,$00,$00,$E0,$10,$01,$E0,$08,$03,$61,$04
                fcb     $06,$60,$84,$FC,$60,$42,$F8,$62,$42,$C0,$61,$22
                fcb     $C0,$61,$22,$C0,$61,$22,$C0,$61,$22,$F8,$62,$42
                fcb     $FC,$60,$42,$06,$60,$84,$03,$61,$04,$01,$E0,$08
                fcb     $00,$E0,$10,$00,$60,$00
                else
in_icon         fcb     3,18            ; a cartridge with a note
                fcb     $7F,$FF,$FE,$80,$00,$01,$80,$00,$01,$80,$3F,$01
                fcb     $80,$3F,$01,$80,$21,$01,$80,$21,$01,$80,$21,$01
                fcb     $80,$E7,$01,$81,$EF,$01,$80,$C6,$01,$80,$00,$01
                fcb     $80,$00,$01,$FF,$FF,$FF,$15,$55,$54,$15,$55,$54
                fcb     $15,$55,$54,$1F,$FF,$FC
                endc
in_end          equ     *

; its settings; the places are SNP_'s
v_tab           fdb     0               ; (the page's copy)
                fcb     42,4
                fcb     ST_CAPTION,1
                fcn     "Off"
                fcn     "Loud"
                fcb     ST_SCALE,SNP_LEVEL
                fcn     "Volume:"
                fcb     6
                ifeq    DEV-2           ; TIGER's own voice (0.612); the speed
                                        ;   first: it goes to the next page,
                                        ;   and the voice with it
                fcb     ST_CHOICE,SNP_SPEED
                fcn     "TIGER speaks:"
                fcb     3
                fcn     "Normal"
                fcn     "Slower"
                fcn     "Faster"
                fcb     ST_CHOICE,SNP_VOICE
                fcn     "with a voice:"
                fcb     2
                fcn     "Male"
                fcn     "Female"
                endc
                ifeq    DEV-3
                fcb     ST_CHOICE,SNP_SLOT
                fcn     "It is in:"
                fcb     5
                fcn     "the computer, no Multi-Pak"
                fcn     "Slot 1"
                fcn     "Slot 2"
                fcn     "Slot 3"
                fcn     "Slot 4"
                endc
                fcb     0
v_pages         fcn     "Output"        ; (one more than it has: past them the
                ifeq    DEV-3           ;   control panel's own, About)
                fcn     "Slot"
                else
                fcn     "Voice"
                endc
                fcn     "More"
tab_end         equ     *
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
