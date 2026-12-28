; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; video.asm - the video driver ("Video", docs/drivers.md section 3), for
; every machine. (2026-12-20) The Color Computer 3's GIME screens are in a
; second module, "GIME Video" (drivers/video3.asm), which this one loads
; when such a screen is asked for and lets go when the GUI comes back, so a
; Color Computer 2 or MOOH carries none of it.
;
; The driver is the hardware layer under the Display manager (2026-12-19:
; no direct screen access). Programs never call it and never see where the
; screen is: the Display manager calls VidFull, VidGUI and the Dv* calls,
; which take buffers in the caller's memory and draw them.
;
; The GUI stays 256 x 192 x 1 (on a Color Computer 3 through the GIME's
; Color Computer 2 mode). Full-screen modes (VidFull):
;   0-4   the VDG's graphics modes (the MC6847's names), every machine:
;         0 RG2 128 x 96 x 2, 1 CG3 128 x 96 x 4, 2 RG3 128 x 192 x 2,
;         3 CG6 128 x 192 x 4, 4 RG6 256 x 192 x 2 (the GUI's own);
;   4     RG6 (256 x 192, 1 bit a dot): the VDG's; on a Color Computer
;         3 a GIME screen with the artifact pairs turned into colours (00
;         black, 01 blue, 10 orange, 11 white);
;   $10-$24 the GIME's graphics modes, Color Computer 3 only (B = the
;         lines: 0 192, 1 200, 2 225); the list in v_mlist.
; B + $80: two screens, drawn one while the other shows (DvFlip); GIME
; screens (and mode 4 on a Color Computer 3) only.
;
; VidFull answers X = the mode's record (V3_*): mode, width, lines,
; colours, bytes a row and size, as a program's buffers are packed for it
; (mode 4, RG6: 1 bit a dot, 32 bytes a row, on every machine). No addresses.
;
; The Dv* calls (exports 8-16; a GIME screen only, carry set otherwise):
;   DvInfo    X = the record.
;   DvBlit    r0 = the source, r1 = its bytes a row, r2 = width, r3 =
;             height, r4 = x, r5 = y (dots). A + $80: the source is in the
;             VM handle X, r0 its place there. A = the format: 0 the mode's
;             own packing (mode 4: 1 bit, translated); 1 one bit a dot, B's
;             high nibble the colour of set dots, its low nibble of clear
;             ones; 2 one bit a dot by artifact pairs (4-colour modes only).
;             x is taken back to a whole byte of the screen (format 0) or
;             to 8 dots (1, 2). Clipped at the screen's edges.
;   DvFill    r2-r5 as DvBlit, A's low nibble the colour, its high nibble
;             the colour of a pattern's clear dots, X = 8 pattern bytes
;             (one a line, set dots in the colour) or 0 for solid.
;   DvScroll  r2-r5 as DvBlit, A = lines (signed: + up), B = 0 clears the
;             lines left behind (colour 0), 1 leaves them.
;   DvFlip    two screens: the one drawn on is shown from the next frame,
;             and drawing goes to the other.
;   DvPalette as VidPalette (6).
;   DvSave    r2-r5 as DvBlit (x to a whole screen byte): that part of the
;             screen packed into X, a buffer of Y bytes (A + $80: the VM
;             handle X, Y the room in it). D = its size; carry set if it
;             did not fit (X = INSUFF_SPACE, D the size it needs).
;   DvRestore r2-r5 the same rectangle, X the packed data (A + $80: in the
;             VM handle X): put back. drivers/video3.asm has the packing.
;   DvDirty: not yet (carry set).
;   VidMap    (7; 2026-12-26: again) D = a byte's place in the GIME screen
;             drawn on: Y = where it is now (a screen in blocks put in the
;             paging window, kept there through win3), X = the bytes from
;             there in the same 8K. For the Display Manager, which draws
;             into the screen through it (apps/iodisp.asm).
;
; The palette: the driver owns it and never reads it back. A program's
; colours are RGB codes (R1 G1 B1 R0 G0 B0), whatever the monitor (on a
; composite one GIME Video writes the nearest composite codes).
; VidPalette: A = 0-15 and B = a code; A = $FF and X = 16 codes; A = $FE
; and X = 16 bytes for the program's palette; a GIME screen only. The
; GUI's palette is this driver's table for the monitor, written by VidGUI
; and when VidApply is told of a new monitor.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "ksyms.inc"
                include "gimedesk.inc"

GIME_PAL        equ     $FFB0
GIME_INIT0R     equ     $FF90
GIME_VMODE      equ     $FF98           ; bit 7 graphics, bit 3 50 Hz; then VRES
GIME_BRDR       equ     $FF9A
GIME_VSC        equ     $FF9C
GIME_HOFF       equ     $FF9F
GIME_VOFF       equ     $FF9D           ; (2) the start: physical address / 8
GUI_VOFF        equ     $E000           ; $70000 / 8: the 64K's first block
SCR_BASE        equ     $0400           ; the GUI's screen
V3_COUNT        equ     21              ; the GIME's modes in v_mlist
; a mode's record (VidFull's X, DvInfo's X)
V3_MODE         equ     0               ; its number
V3_WIDTH        equ     1               ; (2) dots
V3_SIZE         equ     10
; kernal/modstub.asm's module descriptor
MD_H            equ     0               ; its pages ($FF: not loaded)
MD_N            equ     1               ; routines
MD_NAME         equ     2
MD_VEC          equ     4
G_N             equ     10              ; GIME Video's routines (2026-12-26:
                                        ;   DvSave and DvRestore went to GIME
                                        ;   Save, the desks to GIME Desk)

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
                fdb     v_palette,d_map
                fdb     d_info,d_blit,d_fill,d_scroll,d_flip,v_palette
                fdb     v_none,d_save,d_rest
                                        ; 6 VidPalette; 7 VidMap (2026-12-26:
                                        ;   again, for the Display Manager);
                                        ;   8 DvInfo, 9 DvBlit, 10 DvFill,
                                        ;   11 DvScroll, 12 DvFlip, 13 DvPalette,
                                        ;   14 DvDirty, 15 DvSave, 16 DvRestore
v_none          ldx     #INV_PARAM
                orcc    #$01
                rts

;----------------------------------------------------------------------
; VidPalette and the Dv calls: GIME Video's, when a GIME screen is on
v_palette       bsr     v_gq
                jmp     [v_gd+MD_VEC+2*2,pcr]
d_map           bsr     v_gq            ; (2026-12-26: VidMap again)
                jmp     [v_gd+MD_VEC+2*9,pcr]
d_info          bsr     v_gq
                jmp     [v_gd+MD_VEC+2*4,pcr]
d_blit          bsr     v_gq
                jmp     [v_gd+MD_VEC+2*5,pcr]
d_fill          bsr     v_gq
                jmp     [v_gd+MD_VEC+2*6,pcr]
d_scroll        bsr     v_gq
                jmp     [v_gd+MD_VEC+2*7,pcr]
d_flip          bsr     v_gq
                jmp     [v_gd+MD_VEC+2*8,pcr]
d_save          bsr     v_gq            ; (2026-12-26: through GIME Save,
                pshs    d,x,y,u         ;   loaded for the call, linked to
                clrb                    ;   GIME Video, let go after)
                bra     dsr_go
d_rest          bsr     v_gq
                pshs    d,x,y,u
                ldb     #2
dsr_go          stb     v_sx,pcr
                lbsr    v_sload
                bcs     dsr_e
                ldx     v_gd+MD_VEC,pcr ; (GIME Video's export 0)
                jsr     [v_sd+MD_VEC+4,pcr]
                leax    v_sd+MD_VEC,pcr
                ldb     v_sx,pcr
                ldd     b,x
                std     v_sj,pcr
                puls    d,x,y,u
                jsr     [v_sj,pcr]
                pshs    cc,d,x,y,u
                leax    v_sd,pcr
                jsr     md_free
                puls    cc,d,x,y,u,pc
dsr_e           stx     2,s             ; (no room, or no file: md_load's error)
                puls    d,x,y,u
                orcc    #$01
                rts
; v_gq: back if GIME Video is loaded (every register kept); else the
; call is refused (carry set, X = INV_PARAM)
v_gq            pshs    a
                lda     v_gd+MD_H,pcr
                inca
                puls    a
                beq     vgq_no
                rts
vgq_no          leas    2,s
                lbra    v_none

; v_gload: GIME Video loaded (the caller's r0-r15 kept). Carry set, X =
; the error (FILE_NOT_FOUND, INSUFF_SPACE).
v_gload         leax    v_gd,pcr
                lda     #G_N
                leay    s_gime,pcr
vgl_d           pshs    a               ; (2026-12-26: X its descriptor, A its
                lda     #$FF            ;   routines, Y its name: GIME Desk's
                sta     MD_H,x          ;   too, v_kload)
                puls    a
                sta     MD_N,x
                sty     MD_NAME,x
                ldy     #r0
                ldb     #16
vgl_s           ldu     ,y++
                pshs    u
                decb
                bne     vgl_s
                stx     mdl_d
                jsr     md_load
                ldy     #r0+32          ; (the carry survives these)
                ldb     #16
vgl_r           puls    u
                stu     ,--y
                decb
                bne     vgl_r
                rts
; v_gfree: GIME Video's pages back
v_gfree         leax    v_gd,pcr
                jmp     md_free
v_gd            fcb     $FF,G_N         ; GIME Video's descriptor
                fdb     0
                zmb     2*G_N
s_gime          fcn     "GIME Video"
; v_kload (2026-12-26): GIME Desk loaded, as v_gload; v_kfree: let go
v_kload         leax    v_kd,pcr
                lda     #1
                leay    s_gdesk,pcr
                bra     vgl_d
v_kfree         leax    v_kd,pcr
                jmp     md_free
v_kd            fcb     $FF,1           ; GIME Desk's descriptor
                fdb     0
                fdb     0
s_gdesk         fcn     "GIME Desk"
; v_sload (2026-12-26): GIME Save loaded, as v_gload
v_sload         leax    v_sd,pcr
                lda     #3
                leay    s_gsave,pcr
                lbra    vgl_d
v_sd            fcb     $FF,3           ; GIME Save's descriptor
                fdb     0
                zmb     2*3
v_sx            fcb     0               ; its routine: 0 DvSave, 2 DvRestore
v_sj            fdb     0
s_gsave         fcn     "GIME Save"

;----------------------------------------------------------------------
; VidSettings, VidApply: as the Color Computer 2's (the GUI is the same)
v_settings      leax    v_tab,pcr
                andcc   #$FE
                rts

ST_CHOICE       equ     2
ST_TILES        equ     6
ST_PICTURE      equ     8
ST_IF           equ     $80             ; (2026-12-19) + kind: shown only if
v_tab           fdb     vidCfg
                fcb     24,8
                fcb     ST_CHOICE|ST_IF,0,7,0
                fcn     "Look:"         ; (2026-12-27) one 2-colour screen, two
                fcb     2               ;   looks: only the VDG's CSS differs
                fcn     "White"
                fcn     "Green (clearer on a TV)"
; (2026-12-22) on a Color Computer 3, a third: Colour, the four-colour desk
; (GIME Video's g_desk: artifact colour on any monitor)
; (2026-12-22, stage C1) and the GIME's own 640 x 225 and 320 x 225 (2
; colours): the 1-bit screen dot for dot (2 or 1 wide), sharp, in the middle
                fcb     ST_CHOICE|ST_IF,0,7,3
                fcn     "Screen:"
                fcb     5
                fcn     "Black and white"
                fcn     "Green"
                fcn     "Colour"
                fcn     "640 x 225"
                fcn     "320 x 225"
; (2026-12-19) the Color Computer 3's monitor, vidCfg+6: asked once after
; the start-up clock (apps/clock.asm mon_ask), changed here; shown only on
; a Color Computer 3 (vidCfg+7 = 3, set by Start-up)
                fcb     ST_CHOICE|ST_IF,6,7,3
                fcn     "Monitor:"
                fcb     2
                fcn     "RGB"
                fcn     "Composite"
                fcb     ST_CHOICE,3     ; (2026-12-27) the names under icons: the
                fcn     "Icon names:"   ;   system font, or TIGER 5 (the deskTop)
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

; v_css: A = PIA1 B: the GUI's CSS in it (white, or green), to the VDG
v_css           ora     #VDG_CSS
                ldb     vidCfg
                beq     va_c
                anda    #~VDG_CSS
va_c            sta     PIA1_DB
                rts
v_apply         tsta
                bne     va_1
                lbsr    v_desk          ; (Colour: the four-colour desk; no room:
                lda     PIA1_DB         ;   black and white)
                bsr     v_css
                lbsr    v_gset          ; (a Color Computer 3: the GIME's own)
                clra
va_1            cmpa    #2
                bne     va_2
                ldb     vidCfg+2
                cmpb    #8
                bhs     va_x
                clr     vidCfg+5        ; (on: A is neither 5 nor 6)
va_2            cmpa    #5
                bne     va_6
                tst     vidCfg+5
                beq     va_x
                lda     #8
                sta     vidCfg+2
va_6            cmpa    #6              ; the monitor: the colours again
                bne     va_x
                lbsr    v_repal
                lbsr    v_dfind         ; (and the desk's)
                lbcc    v_desk
va_x            andcc   #$FE
                rts

;----------------------------------------------------------------------
; VidModes: X = the modes: a count, then 6 bytes each: its number
; (VidFull's A), width (2), lines, colours, flags (bit 7 a GUI mode,
; 5 artifact pairs turned into colours, 4 the lines a choice: VidFull's B,
; listed at 225). Without the GIME, the GUI and the VDG modes 0-4 only.
v_modes         leax    v_mlist,pcr
                lda     #6
                clrb
                bsr     v_c3
                bne     vm_n
                lda     #6+V3_COUNT+1   ; (+1: the four-colour desk, last)
                ldb     #$20
vm_n            sta     ,x
                stb     1+5*6+5,x       ; (RG6's flags)
                andcc   #$FE
                rts

; v_c3: equal (Z) on a Color Computer 3 (mmuKind 2); every register kept
v_c3            pshs    a
                lda     mmuKind
                cmpa    #2
                puls    a,pc

v_mlist         fcb     6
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
                fcb     192,2,0             ; 4 RG6 (flags: v_modes)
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

; the VDG modes' records' tail: width, lines, colours, bytes a row, size
v_ptab          fdb     128,96
                fcb     2
                fdb     16,1536
                fdb     128,96
                fcb     4
                fdb     32,3072
                fdb     128,192
                fcb     2
                fdb     16,3072
                fdb     128,192
                fcb     4
                fdb     32,6144
                fdb     256,192
                fcb     2
                fdb     32,6144
v_vdg           fcb     $B0,$C0,$D0,$E0,$F0
v_sam           fcb     3,4,5,6,6

; the GUI's colours on a Color Computer 3 (written as they are: the
; monitor's own codes; the Color Computer 2 mode uses 8 and 9 for green, 10
; and 11 for black and white)
v_gpalr         fcb     18,36,11,7,63,31,9,38,0,18,0,63,0,18,0,38
v_gpalc         fcb     18,54,9,36,63,27,45,38,0,18,0,63,0,18,0,38

;----------------------------------------------------------------------
; VidFull: A = the mode, B = the lines (GIME modes) + $80 for two screens:
; that mode, the GUI hidden; X = its record. Carry set, X = INV_PARAM: no
; such mode here (or one already on); INSUFF_SPACE: no room for its
; screen; or GIME Video could not be loaded (md_load's error).
v_full          stb     v_bin,pcr
                cmpa    #4
                bhi     vf_g
                bne     vf_vdg          ; 0-3: the VDG's (the SAM's)
                lbsr    v_c3            ; RG6 on a Color Computer 3: a GIME
                beq     vf_g            ;   screen, the pairs turned into colours
vf_vdg          tst     v_bin,pcr       ; (no two screens there)
                bmi     vf_bad
                pshs    a               ; (a GIME screen on: it goes first)
                lda     v_gd+MD_H,pcr
                inca
                puls    a
                beq     vf_pm
vf_bad          lbra    v_none
vf_g            lbsr    v_c3            ; a GIME screen: a Color Computer 3,
                bne     vf_bad          ;   none on yet
                tst     vidFull
                bne     vf_bad
                pshs    a
                lbsr    v_gload
                puls    a
                bcs     vf_x            ; (X: md_load's error)
                ldb     v_bin,pcr
                jsr     [v_gd+MD_VEC,pcr]
                bcc     vf_x
                pshs    x               ; not shown: GIME Video let go
                lbsr    v_gfree
                puls    x
                orcc    #$01
vf_x            rts

; the VDG modes 0-4 (RG2 CG3 RG3 CG6 RG6) through the VDG and SAM
vf_pm           pshs    a
                lbsr    v_c3            ; (a Color Computer 3: the GIME as the
                bne     vf_pm1          ;   Color Computer 2 mode has it, the
                lbsr    v_dfind         ;   GUI's colours, for the VDG)
                bcs     vf_pm0
                jsr     DK_HIDE,x
vf_pm0          lbsr    v_gcc2
                bsr     v_gpout
vf_pm1          jsr     MouseOff
                lda     ,s
                inca
                sta     vidFull
                lda     ,s
                leax    v_vdg,pcr
                ldb     a,x
                lda     v_bin,pcr       ; (the colour set)
                beq     vf_c
                orb     #VDG_CSS
vf_c            pshs    b
                lda     PIA1_DB
                anda    #$07
                ora     ,s+
                sta     PIA1_DB
                lda     ,s
                leax    v_sam,pcr
                lda     a,x
                lbsr    v_samv
                puls    a               ; its record
                leax    v_rec,pcr
                sta     V3_MODE,x
                ldb     #9
                mul
                leau    v_ptab,pcr
                leau    d,u
                leay    V3_WIDTH,x
                ldb     #9
vf_pr           lda     ,u+
                sta     ,y+
                decb
                bne     vf_pr
                andcc   #$FE
                rts

; v_gpout: the GUI's colours for the monitor to the GIME
v_gpout         leay    v_gpalr,pcr
                tst     vidCfg+6
                beq     vgo_1
                leay    v_gpalc,pcr
vgo_1           ldx     #GIME_PAL
                ldb     #16
vgo_l           lda     ,y+
                sta     ,x+
                decb
                bne     vgo_l
                rts
; v_repal: the monitor changed (VidApply 6): the colours showing again
v_repal         lbsr    v_c3
                bne     vgs_x
                lda     v_gd+MD_H,pcr   ; a GIME screen: the program's colours
                inca
                beq     vr_g
                jmp     [v_gd+MD_VEC+2*3,pcr]
vr_g            bsr     v_gpout         ; else the GUI's, and v_gset's own

; v_gset (2026-12-27): a Color Computer 3's 256 x 192 screen, black and
; white or green, in the GIME's own mode: 2 colours, 32 bytes a row, the
; same screen at SCR_BASE, so nothing is copied and nothing else changes.
; Not with a colour desk or a full-screen mode on. A, B, X, Y lost
v_gset          lbsr    v_c3
                bne     vgs_x
                tst     vidFull
                bne     vgs_x
                lbsr    v_dfind
                bcc     vgs_x
                ldd     #$003F          ; black, white
                tst     vidCfg
                beq     vgs_g
                ldb     #$12            ; (or green)
vgs_g           pshs    cc
                orcc    #CC_I|CC_F
                std     GIME_PAL
                stb     GIME_BRDR
                clr     GIME_VSC
                clr     GIME_HOFF
                ldd     #$8008          ; graphics (50 Hz: bit 3); 192 lines, 32
                ldx     #GUI_VOFF+SCR_BASE/8 ; bytes a row, 2 colours
                stx     GIME_VOFF
                std     GIME_VMODE
                ldb     tickRate
                cmpb    #55
                bhs     vgs_60
                ora     #$08
                sta     GIME_VMODE
vgs_60          equ     *
                lda     gimeNat
                ora     #$80
                bra     vgm_go
; v_gcc2: the GIME as the Color Computer 2 mode has it, for the VDG's modes
v_gcc2          pshs    cc
                orcc    #CC_I|CC_F
                ldd     #0
                std     GIME_VMODE
                lda     #GUI_VOFF/256
                std     GIME_VOFF
                lda     gimeNat
                anda    #$7F
vgm_go          sta     gimeNat         ; (INIT0's other bits kept)
                eora    #GIME_INIT0
                sta     GIME_INIT0R
                puls    cc
vgs_x           rts

; A = the SAM's video mode (V2 V1 V0)
v_samv          ldx     #SAM_V0C
                ldb     #3
vs_l            lsra
                bcc     vs_cc
                sta     1,x
                bra     vs_n
vs_cc           sta     ,x
vs_n            leax    2,x
                decb
                bne     vs_l
                rts

; VidGUI: back to the GUI (RG6, the screen from the back screen, the
; pointer back); nothing if not in a full-screen mode. From a GIME screen
; GIME Video puts the GIME back and is let go, and the GUI's colours are
; written first.
v_gui           tst     vidFull
                beq     vg_x
                lda     v_gd+MD_H,pcr
                inca
                beq     vg_pm
                jsr     [v_gd+MD_VEC+2*1,pcr]
                lbsr    v_gfree
                lbsr    v_gpout         ; its colours
vg_pm           clr     vidFull
                lda     PIA1_DB
                anda    #$07
                ora     #VDG_RG6
                lbsr    v_css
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
                lbsr    v_gset          ; (a Color Computer 3's: the GIME's own)
                bsr     v_dfind         ; (the four-colour desk shown again)
                bcs     vg_m
                jsr     DK_SHOW,x
vg_m            jsr     MouseUp
vg_x            andcc   #$FE
                rts

; VidPhase: A = 0 normal, 1 swapped: the artifact colours' phase
v_phase         anda    #1
                sta     vidCfg+1
                jsr     ArtPhase
                bsr     v_dfind         ; (the desk's blue and orange)
                bcc     v_desk
                andcc   #$FE
                rts

; v_desk (2026-12-22): the four-colour desk on (vidCfg 2 on a Color
; Computer 3) or off (else), through GIME Desk's g_desk; on already: its
; colours again. GIME Desk is loaded for it and let go after (2026-12-26:
; split from GIME Video): the desk's own part is resident.
; Every register kept; no room: the Screen setting back to black and white.
v_desk          pshs    d,x,y,u
                lbsr    v_c3
                bne     vdk_x
                lda     vidCfg
                cmpa    #2
                bhs     vdk_on
                bsr     v_dfind         ; off: only if it is on
                bcs     vdk_x
                clra
                bra     vdk_go
vdk_on          deca                    ; (the kind: Screen 2-4 -> 1-3)
vdk_go          pshs    a
                lbsr    v_kload         ; (2026-12-26: GIME Desk, on its own)
                puls    a
                bcs     vdk_f
                jsr     [v_kd+MD_VEC,pcr]
                pshs    cc
                lbsr    v_kfree
                puls    cc
                bcc     vdk_x
vdk_f           bsr     v_dfind         ; no room, or no file. (2026-12-28) On
                bcs     vdk_f1          ;   already: it stays, its colours put
                jsr     DK_SHOW,x       ;   back (128K, HyFS and Set Up), and
                lda     DK_KIND,x       ;   the setting says which it is, not
                inca                    ;   the one asked for
                fcb     $21             ; (BRN: over the next byte)
vdk_f1          clra                    ; (none: black and white)
                sta     vidCfg
vdk_x           puls    d,x,y,u
                andcc   #$FE
                rts
; v_dfind: X = the desk's resident part, carry clear if it is on (found
; from the Kernal's g_dirty: a JMP to it, "DS" of "DSK3" before it)
v_dfind         pshs    d
                lda     g_dirty
                cmpa    #$7E
                bne     vdf_n
                ldx     g_dirty+1
                leax    -DK_MARK,x
                ldd     DK_MAG,x
                cmpd    #$4453
                bne     vdf_n
                puls    d
                andcc   #$FE
                rts
vdf_n           puls    d
                orcc    #$01
                rts

v_rec           zmb     V3_SIZE         ; the mode on
v_bin           fcb     0               ; VidFull's B
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
