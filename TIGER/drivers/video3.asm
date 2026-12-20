; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; video3.asm - the video driver ("Video", docs/drivers.md section 3), for
; every machine, with the Color Computer 3's GIME modes.
;
; The driver is the hardware layer under the Display manager (2026-12-19:
; no direct screen access). Programs never call it and never see where the
; screen is: the Display manager calls VidFull, VidGUI and the Dv* calls,
; which take buffers in the caller's memory and draw them.
;
; The GUI stays 256 x 192 x 1 (on a Color Computer 3 through the GIME's
; Color Computer 2 mode). Full-screen modes (VidFull):
;   0-3   PMODE 0-3, every machine;
;   4     PMODE 4 (256 x 192, 1 bit a dot). On a Color Computer 3 it is shown
;         in a GIME 256 x 192 4-colour mode, each pair of dots turned into
;         one colour as a Color Computer 2's artifact colours are seen with
;         its "Red" answer: 00 black, 01 blue, 10 orange, 11 white, on RGB
;         and composite alike;
;   $10-$24 the GIME's graphics modes, Color Computer 3 only (B = the
;         lines: 0 192, 1 200, 2 225):
;     2 colours  $10 128  $11 160  $12 256  $13 320  $14 512  $15 640
;     4 colours  $16 64   $17 80   $18 128  $19 160  $1A 256  $1B 320
;                $1C 512  $1D 640
;     16 colours $1E 40   $1F 64   $20 80   $21 128  $22 160  $23 256
;                $24 320
;   (The 32 x 16-colour mode is left out: the GIME shows only half of each
;   row in it. 1024 and 1280 dots are past the visible line.)
; B + $80: two screens, drawn one while the other shows (DvFlip); GIME
; screens (and mode 4 on a Color Computer 3) only.
;
; VidFull answers X = the mode's record (V3_*): mode, width, lines,
; colours, bytes a row and size, as a program's buffers are packed for it
; (mode 4: 1 bit a dot, 32 bytes a row, on every machine). No addresses.
;
; Where a GIME screen is (the driver's own business): 6K or less, in the
; GUI screen's memory at $0400 (one screen only); larger, or two screens,
; in whole 8K blocks next to each other, taken from virtual memory's free
; blocks (VM_SB, from the top) and given back by VidGUI. The screen
; starts cleared.
;
; The Dv* calls (exports 8-16; a GIME screen only, carry set otherwise):
;   DvInfo    X = the record.
;   DvBlit    r0 = the source, r1 = its bytes a row, r2 = width, r3 =
;             height, r4 = x, r5 = y (dots). A = the format: 0 the mode's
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
;   DvDirty, DvSave, DvRestore: not yet (carry set).
;
; The palette: the driver owns it and never reads it back. A program's
; colours are RGB codes (R1 G1 B1 R0 G0 B0), whatever the monitor; on a
; composite one (vidCfg+6 = 1) each is written as the composite code that
; looks nearest (v_cmp, tools/mkcmppal.py). VidPalette: A = 0-15 and B =
; a code; A = $FF and X = 16 codes; A = $FE and X = 16 bytes for the
; program's palette. The GUI's palette is the driver's table for the
; monitor, written by VidGUI and when VidApply is told of a new monitor.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"

GIME_INIT0R     equ     $FF90
GIME_VMODE      equ     $FF98           ; bit 7 graphics, bit 3 50 Hz
GIME_VRES       equ     $FF99           ; LPF (6-5), HRES (4-2), CRES (1-0)
GIME_BRDR       equ     $FF9A
GIME_VSC        equ     $FF9C
GIME_VOFF       equ     $FF9D           ; (2) the start: physical address / 8
GIME_HOFF       equ     $FF9F
GIME_PAL        equ     $FFB0
GUI_VOFF        equ     $E000           ; the Color Computer 2 mode's base ($70000;
                                        ;   the SAM gives the rest, $0400)
SCR_BASE        equ     $0400           ; the GUI screen's memory
SCR_SIZE        equ     6144
V3_FIRST        equ     $10             ; the first GIME mode's number
V3_COUNT        equ     21
ROWMAX          equ     164             ; a row's buffer

; a mode's record (VidFull's X, DvInfo's X)
V3_MODE         equ     0               ; its number
V3_WIDTH        equ     1               ; (2) dots
V3_LINES        equ     3               ; (2)
V3_COLS         equ     5               ; colours: 2, 4 or 16
V3_BPR          equ     6               ; (2) bytes a row of a program's buffer
V3_BYTES        equ     8               ; (2) a screen's size in that packing
V3_SIZE         equ     10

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
                fdb     v_palette,v_none
                fdb     dv_info,dv_blit,dv_fill,dv_scroll,dv_flip,v_palette
                fdb     v_none,v_none,v_none
                                        ; 6 VidPalette; 7 (VidMap: no longer a
                                        ;   call); 8 DvInfo, 9 DvBlit, 10 DvFill,
                                        ;   11 DvScroll, 12 DvFlip, 13 DvPalette,
                                        ;   14 DvDirty, 15 DvSave, 16 DvRestore
v_none          ldx     #INV_PARAM
                orcc    #$01
                rts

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
                fcb     ST_CHOICE,0
                fcn     "Screen:"
                fcb     2
                fcn     "Black and white"
                fcn     "Green"
; (2026-12-19) the Color Computer 3's monitor, vidCfg+6: asked once after
; the start-up clock (apps/clock.asm mon_ask), changed here; shown only on
; a Color Computer 3 (vidCfg+7 = 3, set by Start-up)
                fcb     ST_CHOICE|ST_IF,6,7,3
                fcn     "Monitor:"
                fcb     2
                fcn     "RGB"
                fcn     "Composite"
                fcb     ST_TILES,2
                fcn     "Background:"
                fcb     8
                fcb     7,2,5,3,15,17,19,0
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

v_apply         tsta
                bne     va_1
                lda     PIA1_DB
                ora     #VDG_CSS
                ldb     vidCfg
                beq     va_c
                anda    #~VDG_CSS
va_c            sta     PIA1_DB
va_1            cmpa    #2
                bne     va_2
                ldb     vidCfg+2
                cmpb    #8
                bhs     va_x
                clr     vidCfg+5
                bra     va_x
va_2            cmpa    #5
                bne     va_6
                tst     vidCfg+5
                beq     va_x
                lda     #8
                sta     vidCfg+2
va_6            cmpa    #6              ; the monitor: the colours again
                bne     va_x
                lbsr    v_repal
va_x            andcc   #$FE
                rts

;----------------------------------------------------------------------
; VidModes: X = the modes: a count, then 6 bytes each: its number
; (VidFull's A), width (2), lines, colours, flags (bit 7 a GUI mode,
; 5 artifact pairs turned into colours, 4 the lines a choice: VidFull's B,
; listed at 225). Without the GIME, the GUI and PMODE 0-4 only.
v_modes         lbsr    v_c3set
                leax    v_mlist,pcr
                lda     #6
                clrb
                tst     v_c3,pcr
                beq     vm_n
                lda     #6+V3_COUNT
                ldb     #$20
vm_n            sta     ,x
                stb     1+5*6+5,x       ; (PMODE 4's flags)
                andcc   #$FE
                rts

; v_c3: 1 on a Color Computer 3 (mmuKind 2)
v_c3            fcb     0
v_c3set         clr     v_c3,pcr
                lda     mmuKind
                cmpa    #2
                bne     vc3_x
                inc     v_c3,pcr
vc3_x           rts

v_mlist         fcb     6
                fcb     $80
                fdb     256
                fcb     192,2,$80           ; the GUI
                fcb     0
                fdb     128
                fcb     96,2,0             ; PMODE 0
                fcb     1
                fdb     128
                fcb     96,4,0             ; PMODE 1
                fcb     2
                fdb     128
                fcb     192,2,0             ; PMODE 2
                fcb     3
                fdb     128
                fcb     192,4,0             ; PMODE 3
                fcb     4
                fdb     256
                fcb     192,2,0             ; PMODE 4 (flags: v_modes)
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

; each GIME mode: VRES without the lines (HRES << 2 | CRES), bytes a row,
; width, colours
v_gtab          fcb     $00,16
                fdb     128
                fcb     2
                fcb     $04,20
                fdb     160
                fcb     2
                fcb     $08,32
                fdb     256
                fcb     2
                fcb     $0C,40
                fdb     320
                fcb     2
                fcb     $10,64
                fdb     512
                fcb     2
                fcb     $14,80
                fdb     640
                fcb     2
                fcb     $01,16
                fdb     64
                fcb     4
                fcb     $05,20
                fdb     80
                fcb     4
                fcb     $09,32
                fdb     128
                fcb     4
                fcb     $0D,40
                fdb     160
                fcb     4
                fcb     $11,64
                fdb     256
                fcb     4
                fcb     $15,80
                fdb     320
                fcb     4
                fcb     $19,128
                fdb     512
                fcb     4
                fcb     $1D,160
                fdb     640
                fcb     4
                fcb     $06,20
                fdb     40
                fcb     16
                fcb     $0A,32
                fdb     64
                fcb     16
                fcb     $0E,40
                fdb     80
                fcb     16
                fcb     $12,64
                fdb     128
                fcb     16
                fcb     $16,80
                fdb     160
                fcb     16
                fcb     $1A,128
                fdb     256
                fcb     16
                fcb     $1E,160
                fdb     320
                fcb     16
v_lpf           fcb     $00,192,$20,200,$60,225   ; LPF bits, lines (B = 0-2)

; the PMODE modes' records' tail: width, lines, colours, bytes a row, size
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

; colours (RGB codes): a program's 16 at first (0-3 the 640 screen's
; black, buff, light grey, orange; then white, red, green, blue, yellow,
; cyan, magenta, dark grey, brown, dark green, navy, sky blue)
v_pal16         fcb     $00,$3E,$38,$26,$3F,$24,$12,$09
                fcb     $36,$1B,$2D,$07,$22,$02,$01,$0B
; mode 4's: black, blue, orange, white (the artifact pairs 00 01 10 11)
v_palart        fcb     $00,$0B,$26,$3F,$3F,$24,$12,$09
                fcb     $36,$1B,$2D,$07,$22,$02,$01,$0B
; the GUI's (written as they are: the monitor's own codes; the Color
; Computer 2 mode uses 8 and 9 for green, 10 and 11 for black and white)
v_gpalr         fcb     18,36,11,7,63,31,9,38,0,18,0,63,0,18,0,38
v_gpalc         fcb     18,54,9,36,63,27,45,38,0,18,0,63,0,18,0,38
                include "video3cmp.inc"
; artifact pairs: a nibble (two pairs) -> a byte (two dots of each pair's
; colour, 2 bits a dot)
v_tart          fcb     $00,$05,$0A,$0F,$50,$55,$5A,$5F
                fcb     $A0,$A5,$AA,$AF,$F0,$F5,$FA,$FF

;----------------------------------------------------------------------
; VidFull: A = the mode, B = the lines (GIME modes) + $80 for two screens:
; that mode, the GUI hidden; X = its record. Carry set, X = INV_PARAM: no
; such mode here (or one already on); INSUFF_SPACE: no room for its
; screen.
v_full          stb     v_bin,pcr
                pshs    a
                lbsr    v_c3set
                puls    a
                cmpa    #4
                bhi     vf_g
                bne     vf_vdg          ; PMODE 0-3: the VDG's (the SAM's)
                tst     v_c3,pcr        ; PMODE 4 on a Color Computer 3: a GIME
                lbne    vf_m4           ;   screen, the pairs turned into colours
vf_vdg          tst     v_bin,pcr       ; (no two screens there)
                bmi     vf_bad
                pshs    a               ; (one on already: a GIME one first goes)
                lbsr    v_on
                puls    a
                bcc     vf_bad
                lbra    vf_pm
vf_g            tst     v_c3,pcr        ; a GIME mode: a Color Computer 3, none
                beq     vf_bad          ;   on yet
                tst     vidFull
                bne     vf_bad
                cmpa    #V3_FIRST
                blo     vf_bad
                cmpa    #V3_FIRST+V3_COUNT
                bhs     vf_bad
                ldb     v_bin,pcr
                andb    #$7F
                cmpb    #2
                bhi     vf_bad
                lbra    vf_gime
vf_bad          ldx     #INV_PARAM
                orcc    #$01
                rts

; PMODE 0-4 through the VDG
vf_pm           pshs    a
                jsr     MouseOff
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

; mode 4 on a Color Computer 3: the GIME's 256 x 192 x 4, the record a
; PMODE 4's
vf_m4           tst     vidFull
                bne     vf_bad
                leax    v_rec,pcr
                sta     V3_MODE,x
                leau    v_ptab+4*9,pcr
                leay    V3_WIDTH,x
                ldb     #9
vf_m4c          lda     ,u+
                sta     ,y+
                decb
                bne     vf_m4c
                lda     #$11            ; VRES: 192 lines, 64 bytes, 4 colours
                sta     v_vres,pcr
                lda     #64
                sta     v_ibpr,pcr
                lda     #192
                sta     v_ilin,pcr
                lda     #1              ; 2 bits a dot (log2), translated
                sta     v_lb,pcr
                sta     v_art,pcr
                leau    v_palart,pcr
                lbra    vf_scr

; a GIME mode: A = its number, B = the lines' choice
vf_gime         leax    v_rec,pcr
                sta     V3_MODE,x
                suba    #V3_FIRST
                ldb     #5
                mul
                leau    v_gtab,pcr
                leau    d,u             ; U = its v_gtab entry
                ldd     2,u
                std     V3_WIDTH,x
                lda     4,u
                sta     V3_COLS,x
                clr     v_lb,pcr        ; log2 of the bits a dot: 0, 1, 2
                cmpa    #2
                beq     vg_lb
                inc     v_lb,pcr
                cmpa    #4
                beq     vg_lb
                inc     v_lb,pcr
vg_lb           clra
                ldb     1,u
                std     V3_BPR,x
                stb     v_ibpr,pcr
                ldb     v_bin,pcr       ; the lines: LPF, count
                andb    #$7F
                lslb
                leay    v_lpf,pcr
                leay    b,y
                lda     ,u
                ora     ,y
                sta     v_vres,pcr
                ldb     1,y
                stb     v_ilin,pcr
                clra
                std     V3_LINES,x
                lda     V3_BPR+1,x      ; the size: bytes a row x lines
                mul
                std     V3_BYTES,x
                clr     v_art,pcr
                leau    v_pal16,pcr
; vf_scr: X = the record (filled), U = the colours; v_vres, v_ibpr, v_ilin,
; v_lb, v_art set: the screen's memory, then the GIME
vf_scr          pshs    u
                lda     v_ibpr,pcr      ; a screen: bytes a row x lines
                ldb     v_ilin,pcr
                mul
                std     v_isz,pcr
                lda     #1
                sta     v_pages,pcr
                tst     v_bin,pcr
                bpl     vs_1
                inc     v_pages,pcr
vs_1            clr     v_ppg,pcr       ; one small screen: the GUI's memory
                lda     v_pages,pcr
                cmpa    #1
                bne     vs_blk
                ldd     v_isz,pcr
                cmpd    #SCR_SIZE
                bls     vs_mem
vs_blk          ldd     v_isz,pcr       ; else blocks: (size + 8191) / 8192 a
                addd    #8191           ;   screen
                lsra
                lsra
                lsra
                lsra
                lsra
                sta     v_ppg,pcr
                ldb     v_pages,pcr
                mul
                stb     v_need,pcr
                lbsr    v_take
                bcc     vs_got
                puls    u
                clr     v_ppg,pcr
                ldx     #INSUFF_SPACE
                orcc    #$01
                rts
vs_got          sta     v_b0,pcr
vs_mem          jsr     MouseOff
                lda     v_rec+V3_MODE,pcr
                inca
                sta     vidFull
                lda     win3            ; the window's own, for afterwards
                sta     v_win,pcr
                clr     v_show,pcr
                clr     v_draw,pcr
                lda     v_pages,pcr     ; two: draw on the one not shown
                cmpa    #2
                bne     vs_c
                inc     v_draw,pcr
vs_c            lbsr    v_clear
                puls    u               ; a program's colours
                leay    v_ppal,pcr
                ldb     #16
vs_p            lda     ,u+
                sta     ,y+
                decb
                bne     vs_p
                pshs    cc
                orcc    #CC_I|CC_F
                lda     #GIME_INIT0&$7F ; the GIME's own modes
                sta     GIME_INIT0R
                lda     #$80            ; graphics (50 Hz: bit 3)
                ldb     tickRate
                cmpb    #55
                bhs     vs_60
                ora     #$08
vs_60           sta     GIME_VMODE
                sta     v_sh98,pcr
                lda     v_vres,pcr
                sta     GIME_VRES
                clr     GIME_BRDR
                clr     GIME_VSC
                clr     GIME_HOFF
                lda     v_show,pcr
                lbsr    v_voff
                lbsr    v_ppout         ; the program's colours to the GIME
                puls    cc
                leax    v_rec,pcr
                andcc   #$FE
                rts

; v_voff: A = a screen (0 or 1): the GIME shows it
v_voff          ldu     #GUI_VOFF+SCR_BASE/8
                tst     v_ppg,pcr
                beq     vo_s
                ldb     v_ppg,pcr       ; block b0 + A x blocks a screen: its
                mul                     ;   start / 8 = block x 1024
                addb    v_b0,pcr
                lda     #4
                mul
                exg     a,b
                clrb
                tfr     d,u
vo_s            stu     GIME_VOFF
                rts

; v_take: v_need blocks next to each other, free: A = the first, now taken
; (VM_SB); carry set if there are none. Slot s is block moohB0 + s; looked
; at from the top down (the VM Manager takes the lowest first).
v_take          ldb     moohN
                subb    v_need,pcr
                bcs     vt_no
vt_l            stb     v_s,pcr
                lda     v_need,pcr
                sta     v_k,pcr
vt_t            lbsr    v_bit
                bita    ,x
                bne     vt_n
                incb
                dec     v_k,pcr
                bne     vt_t
                ldb     v_s,pcr         ; all free: taken
                lda     v_need,pcr
                sta     v_k,pcr
vt_m            lbsr    v_bit
                ora     ,x
                sta     ,x
                incb
                dec     v_k,pcr
                bne     vt_m
                lda     v_s,pcr
                adda    moohB0
                andcc   #$FE
                rts
vt_n            ldb     v_s,pcr
                decb
                bpl     vt_l            ; (moohN is 56 at most)
vt_no           orcc    #$01
                rts
; v_give: the screens' blocks free again
v_give          lda     v_ppg,pcr
                beq     vgv_x
                ldb     v_pages,pcr
                mul
                stb     v_k,pcr
                ldb     v_b0,pcr
                subb    moohB0
vgv_l           lbsr    v_bit
                coma
                anda    ,x
                sta     ,x
                incb
                dec     v_k,pcr
                bne     vgv_l
                clr     v_ppg,pcr
vgv_x           rts
; v_bit: B = a slot -> X its byte in VM_SB, A its bit (B kept)
v_bit           pshs    b
                lsrb
                lsrb
                lsrb
                ldx     #VM_SB
                abx
                ldb     ,s
                andb    #7
                lda     #$80
vb_l            tstb
                beq     vb_x
                lsra
                decb
                bra     vb_l
vb_x            puls    b,pc

; v_clear: every screen, every byte 0
v_clear         tst     v_ppg,pcr
                bne     vc_b
                ldu     #SCR_BASE
                ldy     #SCR_SIZE/2
                bra     vc_f
vc_b            lda     v_ppg,pcr
                ldb     v_pages,pcr
                mul
                stb     v_k,pcr
                lda     v_b0,pcr
vc_l            sta     win3            ; (the window ours while it is filled:
                sta     WIN_TR          ;   an interrupt that uses it puts back
                ldu     #WIN_ADDR       ;   win3)
                ldy     #4096
                pshs    a
                bsr     vc_f
                puls    a
                inca
                dec     v_k,pcr
                bne     vc_l
                lbra    v_unmap
vc_f            ldd     #0
vc_fl           std     ,u++
                leay    -1,y
                bne     vc_fl
                rts

;----------------------------------------------------------------------
; the palette
; v_ppout: the program's colours (v_ppal, RGB codes) to the GIME, as the
; monitor wants them (shadowed in v_hpal)
v_ppout         leay    v_ppal,pcr
                ldx     #GIME_PAL
                leau    v_hpal,pcr
                ldb     #16
vpo_l           lda     ,y+
                anda    #$3F
                tst     vidCfg+6        ; composite: the nearest code
                beq     vpo_w
                pshs    x
                leax    v_cmp,pcr
                lda     a,x
                puls    x
vpo_w           sta     ,x+
                sta     ,u+
                decb
                bne     vpo_l
                rts
; v_gpout: the GUI's colours for the monitor to the GIME
v_gpout         leay    v_gpalr,pcr
                tst     vidCfg+6
                beq     vgo_1
                leay    v_gpalc,pcr
vgo_1           ldx     #GIME_PAL
                leau    v_hpal,pcr
                ldb     #16
vgo_l           lda     ,y+
                sta     ,x+
                sta     ,u+
                decb
                bne     vgo_l
                rts
; v_repal: the monitor changed (VidApply 6): the colours showing again
v_repal         pshs    a
                tst     v_c3,pcr        ; (v_c3 not set yet: look)
                bne     vr_1
                lbsr    v_c3set
                tst     v_c3,pcr
                beq     vr_x
vr_1            lbsr    v_on
                bcs     vr_g
                lbsr    v_ppout
                bra     vr_x
vr_g            lbsr    v_gpout
vr_x            puls    a,pc

; VidPalette: A = 0-15 and B = an RGB code; A = $FF and X = 16 codes; A =
; $FE and X = 16 bytes for the program's palette. A GIME screen only.
v_palette       pshs    d,x,y,u
                lbsr    v_on
                bcs     vpa_no
                lda     ,s
                cmpa    #$FE
                beq     vpa_get
                cmpa    #$FF
                beq     vpa_all
                cmpa    #15
                bhi     vpa_no
                leax    v_ppal,pcr
                andb    #$3F
                stb     a,x
                bra     vpa_w
vpa_all         ldx     2,s
                leay    v_ppal,pcr
                ldb     #16
vpa_l           lda     ,x+
                anda    #$3F
                sta     ,y+
                decb
                bne     vpa_l
vpa_w           lbsr    v_ppout
vpa_ok          puls    d,x,y,u
                andcc   #$FE
                rts
vpa_get         ldy     2,s
                leax    v_ppal,pcr
                ldb     #16
vpg_l           lda     ,x+
                sta     ,y+
                decb
                bne     vpg_l
                bra     vpa_ok
vpa_no          puls    d,x,y,u
                ldx     #INV_PARAM
                orcc    #$01
                rts

; v_on: carry clear if a GIME screen is on (a GIME mode, or mode 4 on a
; Color Computer 3)
v_on            lda     vidFull
                cmpa    #V3_FIRST+1
                bhs     von_y
                cmpa    #5
                bne     von_no
                tst     v_art,pcr
                beq     von_no
von_y           andcc   #$FE
                rts
von_no          orcc    #$01
                rts

;----------------------------------------------------------------------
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

; VidGUI: back to the GUI (PMODE 4, the screen from the back screen, the
; pointer back); nothing if not in a full-screen mode. From a GIME screen
; the GIME's Color Computer 2 mode, the GUI's colours, the window and the
; blocks are put back first.
v_gui           tst     vidFull
                lbeq    vg_x
                lbsr    v_on
                bcs     vg_pm
                pshs    cc
                orcc    #CC_I|CC_F
                lda     #GIME_INIT0     ; the Color Computer 2 mode
                sta     GIME_INIT0R
                clr     GIME_VMODE
                clr     v_sh98,pcr
                clr     GIME_VRES
                clr     GIME_VSC
                clr     GIME_HOFF
                ldd     #GUI_VOFF
                std     GIME_VOFF
                lbsr    v_gpout         ; its colours
                puls    cc
                lbsr    v_unmap
                lbsr    v_give          ; the blocks back
                clr     v_art,pcr
vg_pm           clr     vidFull
                lda     PIA1_DB
                anda    #$07
                ora     #VDG_PMODE4|VDG_CSS
                ldb     vidCfg
                beq     vg_c
                anda    #~VDG_CSS
vg_c            sta     PIA1_DB
                lda     #6              ; 256 x 192 x 1 bit
                lbsr    v_samv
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

; VidPhase: A = 0 normal, 1 swapped: the artifact colours' phase
v_phase         anda    #1
                sta     vidCfg+1
                jsr     ArtPhase
                andcc   #$FE
                rts

;----------------------------------------------------------------------
; the Dv calls
; DvInfo: X = the record
dv_info         lbsr    v_on
                bcs     dv_bad
                leax    v_rec,pcr
                rts
dv_bad          ldx     #INV_PARAM
                orcc    #$01
                rts

; d_geom: the rectangle in r2-r5 (dots) as the screen's bytes: v_xb (the
; first byte in a row), v_n (bytes a row), v_y (the first line), v_h
; (lines), all clipped; v_fmt says how x is taken back (format 0 to a byte
; of the screen, 1 and 2 to 8 dots). Carry set: nothing to draw.
d_geom          tst     <r5             ; y (< 256), on the screen
                lbne    dg_no
                lda     <r5+1
                cmpa    v_ilin,pcr
                lbhs    dg_no
                sta     v_y,pcr
                ldb     v_ilin,pcr      ; the lines: at most to the foot
                subb    v_y,pcr
                tst     <r3
                bne     dg_h
                cmpb    <r3+1
                bls     dg_h
                ldb     <r3+1
dg_h            stb     v_h,pcr
                lbeq    dg_no
                ldd     <r4             ; x as a byte of the screen
                tst     v_fmt,pcr
                beq     dg_x0
                andb    #$F8            ; (8 dots: whole source bytes)
dg_x0           pshs    d
                lda     #3              ; x >> (3 - log2 bits)
                suba    v_lb,pcr
                sta     v_k,pcr
                puls    d
dg_xs           lsra
                rorb
                dec     v_k,pcr
                bne     dg_xs
                tsta
                lbne    dg_no
                cmpb    v_ibpr,pcr
                bhs     dg_no
                stb     v_xb,pcr
                ldd     <r2             ; the width in screen bytes
                tst     v_fmt,pcr
                beq     dg_w0
                addd    #7              ; formats 1, 2: whole source bytes,
                lsra                    ;   each 8 dots = 2^lb screen bytes
                rorb
                lsra
                rorb
                lsra
                rorb
                tsta
                bne     dg_cl
                stb     v_in,pcr        ; (source bytes a row)
                lda     v_lb,pcr
                beq     dg_wd
dg_w1           lslb
                bcs     dg_cl
                deca
                bne     dg_w1
                bra     dg_wd
dg_w0           pshs    d               ; format 0: (w << lb + 7) >> 3
                lda     v_lb,pcr
                sta     v_k,pcr
                puls    d
                tst     v_k,pcr
                beq     dg_w2
dg_w3           lslb
                rola
                dec     v_k,pcr
                bne     dg_w3
dg_w2           addd    #7
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                tsta
                bne     dg_cl
                stb     v_in,pcr
                bra     dg_c
dg_wd           clra                    ; (B = the screen bytes, < 256 when
dg_c            tstb                    ;   it matters: clipped below)
                beq     dg_no
                pshs    b               ; clipped at the right edge
                ldb     v_ibpr,pcr
                subb    v_xb,pcr
                cmpb    ,s
                bhs     dg_ok
                stb     ,s
dg_ok           puls    b
                stb     v_n,pcr
                andcc   #$FE
                rts
dg_cl           ldb     #255            ; (very wide: clipped)
                stb     v_in,pcr
                bra     dg_c
dg_no           orcc    #$01
                rts

; DvBlit: see the header
dv_blit         pshs    d,x,y,u
                lbsr    v_on
                lbcs    db_bad
                lda     ,s              ; the format
                bmi     db_bad          ; (a VM source: not yet)
                anda    #3
                cmpa    #3
                beq     db_bad
                tst     v_art,pcr       ; mode 4: its own packing is pairs
                beq     db_f
                tsta
                bne     db_f
                lda     #2
db_f            sta     v_fmt,pcr
                cmpa    #2              ; pairs: 4 colours only
                bne     db_g
                ldb     v_lb,pcr
                cmpb    #1
                bne     db_bad
db_g            lbsr    d_geom
                bcs     db_ok
                ldb     1,s             ; (format 1's colours)
                lbsr    d_tab
                ldx     <r0             ; the source
                stx     v_src,pcr
d_rows          ldu     v_src,pcr       ; each line: made, then put
                lbsr    d_exp
                lbsr    d_off
                leau    v_row,pcr
                clr     v_dir,pcr
                lbsr    v_io
                ldd     v_src,pcr
                addd    <r1
                std     v_src,pcr
                inc     v_y,pcr
                dec     v_h,pcr
                bne     d_rows
                lbsr    v_unmap
db_ok           puls    d,x,y,u
                andcc   #$FE
                rts
db_bad          puls    d,x,y,u
                lbra    dv_bad

; d_off: v_off = v_y x bytes a row + v_xb
d_off           lda     v_y,pcr
                ldb     v_ibpr,pcr
                mul
                addb    v_xb,pcr
                adca    #0
                std     v_off,pcr
                rts

; d_tab: format 1's table for B (high nibble: set dots' colour, low:
; clear dots'): a nibble of the source -> its dots at 2 bits (1 byte) or
; 4 bits (2 bytes); at 1 bit, two masks
d_tab           lda     v_fmt,pcr
                cmpa    #1
                bne     dt_x
                stb     v_col,pcr
                lda     v_lb,pcr
                bne     dt_2
                clr     v_m1,pcr        ; 1 bit: set dots' and clear dots' masks
                clr     v_m0,pcr
                bitb    #$10
                beq     dt_1a
                com     v_m1,pcr
dt_1a           bitb    #$01
                beq     dt_x
                com     v_m0,pcr
dt_x            rts
dt_2            leau    v_tx,pcr
                clr     v_k,pcr         ; n = 0-15
dt_n            clra                    ; D: the dots made, left to right
                clrb
                pshs    d
                lda     #8              ; bits 3..0 (bit masks 8, 4, 2, 1)
dt_b            sta     v_s,pcr
                ldb     v_col,pcr       ; the colour: set or clear
                bita    v_k,pcr
                bne     dt_s
                andb    #$0F
                bra     dt_c
dt_s            lsrb
                lsrb
                lsrb
                lsrb
dt_c            lda     v_lb,pcr        ; 2 bits: shift in 2; 4 bits: 4
                cmpa    #1
                bne     dt_4
                andb    #3
                lda     1,s
                lsla
                lsla
                pshs    b
                ora     ,s+
                sta     1,s
                bra     dt_nx
dt_4            andb    #15
                pshs    b
                ldd     1,s
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                orb     ,s+
                std     ,s
dt_nx           lda     v_s,pcr
                lsra
                bne     dt_b
                puls    d               ; 2 bits: the byte in B; 4: the word
                pshs    a
                lda     v_lb,pcr
                cmpa    #1
                puls    a
                bne     dt_w
                stb     ,u+
                stb     ,u+             ; (a slot of 2 for both)
                bra     dt_nn
dt_w            std     ,u++
dt_nn           inc     v_k,pcr
                lda     v_k,pcr
                cmpa    #16
                blo     dt_n
                rts

; d_exp: U = a source row: v_row made (v_n screen bytes; a little more is
; fine) in the format
d_exp           leay    v_row,pcr
                lda     v_fmt,pcr
                bne     de_1
                ldb     v_n,pcr         ; 0: as it is
de_0            lda     ,u+
                sta     ,y+
                decb
                bne     de_0
                rts
de_1            ldb     v_n,pcr         ; source bytes for v_n screen bytes:
                lda     v_lb,pcr        ;   v_n >> lb, rounded up
                beq     de_c
                addb    #1
                lsrb
                cmpa    #1
                beq     de_c
                addb    #1
                lsrb
de_c            stb     v_k,pcr
                lda     v_fmt,pcr
                cmpa    #2
                beq     de_art
                lda     v_lb,pcr
                beq     de_b1
                cmpa    #1
                beq     de_b2
de_b4           lda     ,u              ; 4 bits: a nibble -> 2 bytes
                lsra
                lsra
                lsra
                lsra
                bsr     de_t4
                lda     ,u+
                anda    #$0F
                bsr     de_t4
                dec     v_k,pcr
                bne     de_b4
                rts
de_t4           lsla
                leax    v_tx,pcr
                ldd     a,x
                std     ,y++
                rts
de_b2           leax    v_tx,pcr        ; 2 bits: a nibble -> a byte
de_b2l          lda     ,u
                lsra
                lsra
                lsra
                lsra
                lsla
                ldb     a,x
                stb     ,y+
                lda     ,u+
                anda    #$0F
                lsla
                ldb     a,x
                stb     ,y+
                dec     v_k,pcr
                bne     de_b2l
                rts
de_b1           lda     ,u+             ; 1 bit: set dots one colour, clear
                pshs    a               ;   the other
                anda    v_m1,pcr
                sta     ,y
                puls    a
                coma
                anda    v_m0,pcr
                ora     ,y
                sta     ,y+
                dec     v_k,pcr
                bne     de_b1
                rts
de_art          leax    v_tart,pcr      ; pairs: a nibble -> a byte
de_al           lda     ,u
                lsra
                lsra
                lsra
                lsra
                ldb     a,x
                stb     ,y+
                lda     ,u+
                anda    #$0F
                ldb     a,x
                stb     ,y+
                dec     v_k,pcr
                bne     de_al
                rts

; DvFill: see the header
dv_fill         pshs    d,x,y,u
                lbsr    v_on
                lbcs    db_bad
                lda     #1              ; one bit a dot: colours by format 1,
                tst     v_art,pcr       ;   or mode 4's pairs
                beq     df_f
                lda     #2
df_f            sta     v_fmt,pcr
                lbsr    d_geom
                lbcs    db_ok
                lda     ,s              ; A: low nibble set dots, high clear:
                lsla                    ;   format 1 wants them the other way
                lsla
                lsla
                lsla
                ldb     ,s
                lsrb
                lsrb
                lsrb
                lsrb
                pshs    b
                ora     ,s+
                tfr     a,b
                lbsr    d_tab
df_r            ldx     2,s             ; this line's pattern byte, or solid
                beq     df_s
                lda     v_y,pcr
                anda    #7
                lda     a,x
                bra     df_b
df_s            lda     #$FF
                tst     v_art,pcr       ; (mode 4: colour 0 or 1)
                beq     df_b
                ldb     ,s
                bitb    #1
                bne     df_b
                clra
df_b            leau    v_srow,pcr      ; a source row of it
                ldb     #ROWMAX/2
df_bl           sta     ,u+
                decb
                bne     df_bl
                leau    v_srow,pcr
                lbsr    d_exp
                lbsr    d_off
                leau    v_row,pcr
                clr     v_dir,pcr
                lbsr    v_io
                inc     v_y,pcr
                dec     v_h,pcr
                bne     df_r
                lbsr    v_unmap
                lbra    db_ok

; DvScroll: see the header
dv_scroll       pshs    d,x,y,u
                lbsr    v_on
                lbcs    db_bad
                clr     v_fmt,pcr
                lbsr    d_geom
                lbcs    db_ok
                lda     ,s              ; lines: + up, - down
                lbeq    ds_x
                bpl     ds_up
                nega
                cmpa    v_h,pcr
                bhs     ds_clr
                sta     v_k2,pcr        ; down: from the foot, line y+i-n to
                lda     v_y,pcr         ;   y+i, i from h-1 to n
                adda    v_h,pcr
                deca
                sta     v_yd,pcr        ; (the line written)
                lda     v_h,pcr
                suba    v_k2,pcr
                sta     v_rows,pcr
ds_dl           lda     v_yd,pcr
                suba    v_k2,pcr
                lbsr    ds_get
                lda     v_yd,pcr
                lbsr    ds_put
                dec     v_yd,pcr
                dec     v_rows,pcr
                bne     ds_dl
                lda     v_y,pcr         ; the gap: y .. y+n-1
                sta     v_yd,pcr
                bra     ds_gap
ds_up           cmpa    v_h,pcr
                bhs     ds_clr
                sta     v_k2,pcr        ; up: line y+i+n to y+i, i from 0
                lda     v_y,pcr
                sta     v_yd,pcr
                lda     v_h,pcr
                suba    v_k2,pcr
                sta     v_rows,pcr
ds_ul           lda     v_yd,pcr
                adda    v_k2,pcr
                lbsr    ds_get
                lda     v_yd,pcr
                lbsr    ds_put
                inc     v_yd,pcr
                dec     v_rows,pcr
                bne     ds_ul
                bra     ds_gap          ; (the gap: from v_yd on)
ds_clr          lda     v_h,pcr         ; moved past its height: all a gap
                sta     v_k2,pcr
                lda     v_y,pcr
                sta     v_yd,pcr
ds_gap          tst     1,s             ; B = 1: left as it is
                bne     ds_x
                leau    v_row,pcr       ; else colour 0
                ldb     v_n,pcr
ds_z            clr     ,u+
                decb
                bne     ds_z
ds_gl           lda     v_yd,pcr
                lbsr    ds_put
                inc     v_yd,pcr
                dec     v_k2,pcr
                bne     ds_gl
ds_x            lbsr    v_unmap
                lbra    db_ok
; ds_get, ds_put: line A's part (v_xb, v_n) to and from v_row
ds_get          ldb     #1
                bra     ds_io
ds_put          clrb
ds_io           stb     v_dir,pcr
                ldb     v_ibpr,pcr
                mul
                addb    v_xb,pcr
                adca    #0
                std     v_off,pcr
                leau    v_row,pcr
                lbra    v_io

; DvFlip: two screens: the one drawn on shown from the next frame; drawing
; goes to the other
dv_flip         pshs    d,x,y,u
                lbsr    v_on
                lbcs    db_bad
                lda     v_pages,pcr
                cmpa    #2
                lbne    db_bad
                ldd     <k_ticks        ; the next frame (the 60 Hz tick)
dfp_w           cmpd    <k_ticks
                beq     dfp_w
                lda     v_draw,pcr
                sta     v_show,pcr
                lbsr    v_voff
                lda     v_draw,pcr
                eora    #1
                sta     v_draw,pcr
                lbra    db_ok

;----------------------------------------------------------------------
; v_io: v_n bytes between U and the drawn screen at v_off (v_dir 0: to the
; screen, 1: from it), across an 8K block's end too. The block is seen in
; the paging window (and win3, so an interrupt that uses the window puts
; it back); v_unmap when the call is done.
v_io            lda     v_n,pcr
                sta     v_left,pcr
                ldd     v_off,pcr
vio_l           std     v_cur,pcr
                tst     v_ppg,pcr
                beq     vio_m
                lsra                    ; its block: the drawn screen's first
                lsra                    ;   + offset / 8192
                lsra
                lsra
                lsra
                pshs    a
                lda     v_draw,pcr
                ldb     v_ppg,pcr
                mul
                addb    v_b0,pcr
                addb    ,s+
                stb     win3
                stb     WIN_TR
                ldd     v_cur,pcr
                anda    #$1F
                addd    #WIN_ADDR
                tfr     d,y
                ldd     #WIN_ADDR+$2000 ; bytes to the window's end
                pshs    y
                subd    ,s++
                tsta
                bne     vio_a
                cmpb    v_left,pcr
                bhs     vio_a
                stb     v_cnt,pcr
                bra     vio_c
vio_m           ldd     v_cur,pcr       ; the GUI screen's memory
                addd    #SCR_BASE
                tfr     d,y
vio_a           lda     v_left,pcr
                sta     v_cnt,pcr
vio_c           ldb     v_cnt,pcr
                tst     v_dir,pcr
                bne     vio_g
vio_p           lda     ,u+
                sta     ,y+
                decb
                bne     vio_p
                bra     vio_n
vio_g           lda     ,y+
                sta     ,u+
                decb
                bne     vio_g
vio_n           lda     v_left,pcr
                suba    v_cnt,pcr
                sta     v_left,pcr
                beq     vio_x
                ldd     v_cur,pcr
                addb    v_cnt,pcr
                adca    #0
                lbra    vio_l
vio_x           rts
; v_unmap: the window as it was before the screen's use
v_unmap         tst     v_ppg,pcr
                beq     vu_x
                lda     v_win,pcr
                sta     win3
                sta     WIN_TR
vu_x            rts

;----------------------------------------------------------------------
v_rec           zmb     V3_SIZE         ; the mode on
v_bin           fcb     0               ; VidFull's B
v_vres          fcb     0
v_ibpr          fcb     0               ; the screen's bytes a row
v_ilin          fcb     0               ;   its lines
v_isz           fdb     0               ;   a screen's size
v_lb            fcb     0               ; log2 of its bits a dot
v_art           fcb     0               ; 1: mode 4 on the GIME (pairs)
v_pages         fcb     1               ; screens: 1 or 2
v_ppg           fcb     0               ; blocks a screen (0: the GUI's memory)
v_b0            fcb     0               ; the first block
v_show          fcb     0               ; the screen shown
v_draw          fcb     0               ; the screen drawn on
v_win           fcb     0               ; win3 before the mode
v_ppal          zmb     16              ; the program's colours (RGB codes)
v_hpal          zmb     16              ; what the GIME's palette holds (shadow)
v_sh98          fcb     0               ; VMODE as written (shadow)
v_need          fcb     0
v_s             fcb     0
v_k             fcb     0
v_k2            fcb     0
v_fmt           fcb     0
v_col           fcb     0
v_m1            fcb     0
v_m0            fcb     0
v_xb            fcb     0
v_n             fcb     0
v_in            fcb     0
v_y             fcb     0
v_yd            fcb     0
v_h             fcb     0
v_cnt           fcb     0
v_rows          fcb     0
v_left          fcb     0
v_dir           fcb     0
v_off           fdb     0
v_cur           fdb     0
v_src           fdb     0
v_tx            zmb     32              ; format 1's table
v_row           zmb     ROWMAX          ; a line for the screen
v_srow          zmb     ROWMAX/2        ; a source line (DvFill)
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
