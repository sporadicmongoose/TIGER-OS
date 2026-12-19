; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; video.asm - the CoCo 2 video driver ("Video", docs/drivers.md;
; 2026-11-02). Loaded from the system disk on first use (Kernal modstub:
; VidSettings, VidApply, VidModes, VidFull, VidGUI, VidPhase); the CoCo 3
; gets its own driver with the same calls.
;
; GUI: PMODE 4, 256 x 192, black and buff or black and green (the colour
; set bit); no artifact colour (2026-11-07: PAL and NTSC alike).
; Full screen: PMODE 0-3, for games and the like only: nothing of GEOS
; shows; the program calls VidGUI to come back, and CLEAR+BREAK always does
; (the Kernal). The GUI screen is kept in the back screen and copied back.
;----------------------------------------------------------------------
                include "hw.inc"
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
                fdb     v_exports       ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Video"
v_exports       fdb     v_settings,v_apply,v_modes,v_full,v_gui,v_phase

;----------------------------------------------------------------------
; VidSettings: X = the settings table (the Display panel draws it)
v_settings      leax    v_tab,pcr
                andcc   #$FE
                rts

; the table (docs/drivers.md section 2): the settings' block in the
; Kernal, its place in TIGER Prefs and size, then the settings, then 0
ST_ONOFF        equ     1
ST_CHOICE       equ     2
ST_SWATCH       equ     5
ST_TILES        equ     6
ST_PICTURE      equ     8
ST_IF           equ     $80
v_tab           fdb     vidCfg
                fcb     24,8
                fcb     ST_CHOICE,0
                fcn     "Screen:"
                fcb     2               ; (2026-11-07: no artifact
                fcn     "Black and white" ;   colour; buff or green on black)
                fcn     "Green"
; (2026-12-19) the Color Computer 3's monitor, vidCfg+6: asked once after
; the start-up clock (apps/clock.asm mon_ask), changed here; shown only on
; a Color Computer 3 (vidCfg+7 = 3, set by Start-up)
                fcb     ST_CHOICE|ST_IF,6,7,3
                fcn     "Monitor:"
                fcb     2
                fcn     "RGB"
                fcn     "Composite"
; (the look, vidCfg+4: gone in 0.527: TIGER's UI is the only one)
; the desk's background (2026-11-02: tiles that wrap endlessly):
; GEOS patterns, 8 bytes each, already in the Kernal; the list must match the
; deskTop's (dt_bg_bw); its index in vidCfg+2
                fcb     ST_TILES,2
                fcn     "Background:"
                fcb     8
                fcb     7,2,5,3,15,17,19,0 ; (0.527: the light dots first)
; (0.646; 2026-11-15: wallpapers, the tiles kept) a picture over
; the tiles: "Wallpaper n" in System (art/wallpapers.py); its index in
; vidCfg+5 (0 none; the deskTop's dt_drect)
                fcb     ST_PICTURE,5    ; (0.653; 2026-11-15: a
                fcn     "Wallpaper:"    ;   sample, its name under it, < >)
                fcn     "Wallpaper "    ; (its file: "Wallpaper n")
                fcb     9
                fcn     "None"
                fcn     "Ripples"
                fcn     "Horizon"
                fcn     "Dusk"
                fcn     "Stripes"
                fcn     "Tora"
                fcn     "Lake"
                fcn     "Parrot"        ; (0.662; the picture, 2026-11-17:
                fcn     "Parrot B&W"    ;   art/photowall.py)
                fcb     0

; VidApply: A = a setting's place in vidCfg (0 the screen, 2 the background,
; 5 the wallpaper): its value into effect
v_apply         tsta                    ; the screen: Green is the VDG's other
                bne     va_1            ;   colour set (CSS 0: black and green,
                lda     PIA1_DB         ;   as DeskMate's green screen)
                ora     #VDG_CSS
                ldb     vidCfg          ; (1: Green)
                beq     va_c
                anda    #~VDG_CSS
va_c            sta     PIA1_DB
va_1            cmpa    #2              ; (0.673; 2026-11-21: the
                bne     va_2            ;   background "shouldn't be both, but
                ldb     vidCfg+2        ;   one or the other") a pattern
                cmpb    #8              ;   chosen: no wallpaper
                bhs     va_x
                clr     vidCfg+5
                bra     va_x
va_2            cmpa    #5              ; a wallpaper chosen: no pattern
                bne     va_x            ;   (8: none of the tiles shows as
                tst     vidCfg+5        ;   chosen; the deskTop's fallback,
                beq     va_x            ;   if the picture cannot be read,
                lda     #8              ;   is the first tile)
                sta     vidCfg+2
va_x            andcc   #$FE
                rts

;----------------------------------------------------------------------
; VidModes: X = the modes this driver can do: count, then for each: its
; number (VidFull's A; $80 and up: GUI modes), width (2), height, colours
v_modes         leax    v_mlist,pcr
                andcc   #$FE
                rts
v_mlist         fcb     5
                fcb     $80
                fdb     256
                fcb     192,2           ; GUI, black and white or green
                fcb     0
                fdb     128
                fcb     96,2            ; PMODE 0
                fcb     1
                fdb     128
                fcb     96,4            ; PMODE 1
                fcb     2
                fdb     128
                fcb     192,2           ; PMODE 2
                fcb     3
                fdb     128
                fcb     192,4           ; PMODE 3

;----------------------------------------------------------------------
; VidFull: A = PMODE 0-3, B = the colour set (0 or 1): that mode, the GUI
; hidden (no pointer, menus or dialogs). The screen memory is the GUI's
; ($0400, 6K); the GUI comes back from the back screen. Carry set if A is
; not a mode of this driver.
v_full          cmpa    #3
                bls     vf_ok
                ldx     #INV_PARAM
                orcc    #$01
                rts
vf_ok           pshs    a,b
                jsr     MouseOff
                lda     ,s              ; full-screen from now on
                inca
                sta     vidFull
                lda     ,s
                leax    v_vdg,pcr       ; the VDG's mode bits
                ldb     a,x
                tst     1,s
                beq     vf_c
                orb     #VDG_CSS
vf_c            pshs    b
                lda     PIA1_DB
                anda    #$07
                ora     ,s+
                sta     PIA1_DB
                lda     ,s              ; the SAM's: V0-V2
                leax    v_sam,pcr
                lda     a,x
                bsr     v_samv
                puls    a,b
                andcc   #$FE
                rts
; PMODE 0 RG2, 1 CG3, 2 RG3, 3 CG6: the VDG's AG and GM bits, the SAM's V
v_vdg           fcb     $B0,$C0,$D0,$E0
v_sam           fcb     3,4,5,6

; A = the SAM's video mode (V2 V1 V0)
v_samv          ldx     #SAM_V0C
                ldb     #3
vs_l            lsra
                bcc     vs_c
                sta     1,x             ; set
                bra     vs_n
vs_c            sta     ,x              ; clear
vs_n            leax    2,x
                decb
                bne     vs_l
                rts

; VidGUI: back to the GUI (PMODE 4, the screen from the back screen, the
; pointer back); nothing if not in a full-screen mode
v_gui           tst     vidFull
                beq     vg_x
                clr     vidFull
                lda     PIA1_DB
                anda    #$07
                ora     #VDG_PMODE4|VDG_CSS
                ldb     vidCfg          ; (Green, 1: the other colour set;
                beq     vg_c            ;   0.709: was 2, never matched)
                anda    #~VDG_CSS
vg_c            sta     PIA1_DB
                lda     #6              ; 256 x 192 x 1 bit
                bsr     v_samv
                clr     <r2L            ; the whole screen back
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     RecoverRectangle
                jsr     MouseUp
vg_x            andcc   #$FE
                rts

; VidPhase: A = 0 normal, 1 swapped: the artifact colours' phase (the
; running program's: it carries to the CoCo 3's driver)
v_phase         anda    #1
                sta     vidCfg+1
                jsr     ArtPhase
                andcc   #$FE
                rts

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
