; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; video3.asm - "GIME Video": the Color Computer 3's part of the video
; driver (2026-12-20: split from "Video", drivers/video.asm, so a Color
; Computer 2 loads none of it). "Video" loads it when a GIME screen is
; asked for (VidFull: a GIME mode, or mode 4 on a Color Computer 3) and
; lets it go when the GUI comes back (VidGUI); while it is loaded, Video's
; VidPalette and Dv* exports come here. Its exports are for Video alone:
;   0 g_full    VidFull for a GIME screen: A = the mode, B = the lines'
;               choice (+ $80 two screens) -> X = the record
;   1 g_gui     the GIME back to the Color Computer 2 mode, the screens'
;               blocks freed (Video then puts back the GUI's colours, the
;               VDG and the screen)
;   2 v_palette VidPalette
;   3 v_ppout   the program's colours again (the monitor changed)
;   4 DvInfo, 5 DvBlit, 6 DvFill, 7 DvScroll, 8 DvFlip, 9 DvSave,
;   10 DvRestore, 11 g_desk (the four-colour desk on or off: below)
; The calls themselves are as drivers/video.asm describes them.
;
; Full-screen GIME modes:
;   4     the VDG's RG6 (256 x 192, 1 bit a dot), shown in a GIME 256 x 192
;         4-colour mode, each pair of dots turned into one colour as a Color
;         Computer 2's artifact colours are seen with its "Red" answer: 00
;         black, 01 blue, 10 orange, 11 white, on RGB and composite alike;
;   $10-$24 the GIME's graphics modes, named by its video resolution
;         register's fields ($FF99): HRES (bytes a row), CRES (colours), and
;         LPF (lines, VidFull's B: 0 192, 1 200, 2 225):
;     CRES 0, 2 colours:  $10 HRES 0 (128)  $11 HRES 1 (160)
;                         $12 HRES 2 (256)  $13 HRES 3 (320)
;                         $14 HRES 4 (512)  $15 HRES 5 (640)
;     CRES 1, 4 colours:  $16 HRES 0 (64)   $17 HRES 1 (80)
;                         $18 HRES 2 (128)  $19 HRES 3 (160)
;                         $1A HRES 4 (256)  $1B HRES 5 (320)
;                         $1C HRES 6 (512)  $1D HRES 7 (640)
;     CRES 2, 16 colours: $1E HRES 1 (40)   $1F HRES 2 (64)
;                         $20 HRES 3 (80)   $21 HRES 4 (128)
;                         $22 HRES 5 (160)  $23 HRES 6 (256)
;                         $24 HRES 7 (320)
;     (the dots across in brackets)
;   (The 32 x 16-colour mode is left out: the GIME shows only half of each
;   row in it. 1024 and 1280 dots are past the visible line.)
; B + $80: two screens, drawn one while the other shows (DvFlip).
;
; Where a GIME screen is (the driver's own business): 6K or less, in the
; GUI screen's memory at $0400 (one screen only); larger, or two screens,
; in whole 8K blocks next to each other, taken from virtual memory's free
; blocks (VM_SB, from the top) and given back by g_gui. The screen starts
; cleared.
;
; The palette: the driver owns it and never reads it back. A program's
; colours are RGB codes (R1 G1 B1 R0 G0 B0), whatever the monitor; on a
; composite one (vidCfg+6 = 1) each is written as the composite code that
; looks nearest (v_cmp, tools/mkcmppal.py).
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "gimedesk.inc"
                include "v3k.inc"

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
                fdb     g_exports
                fdb     0
mod_name        fcs     "GIME Video"
g_exports       fdb     g_full,g_gui,v_palette,v_ppout
                fdb     dv_info,dv_blit,dv_fill,dv_scroll,dv_flip
                fdb     dv_save,dv_rest,g_desk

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

; mode 4's record's tail (RG6's): width, lines, colours, bytes a row,
; size
v_p4            fdb     256,192
                fcb     2
                fdb     32,6144

; colours (RGB codes): a program's 16 at first (0-3 the 640 screen's
; black, buff, light grey, orange; then white, red, green, blue, yellow,
; cyan, magenta, dark grey, brown, dark green, navy, sky blue)
v_pal16         fcb     $00,$3E,$38,$26,$3F,$24,$12,$09
                fcb     $36,$1B,$2D,$07,$22,$02,$01,$0B
; mode 4's: black, blue, orange, white (the artifact pairs 00 01 10 11)
v_palart        fcb     $00,$0B,$26,$3F,$3F,$24,$12,$09
                fcb     $36,$1B,$2D,$07,$22,$02,$01,$0B
                include "video3cmp.inc"
; artifact pairs: a nibble (two pairs) -> a byte (two dots of each pair's
; colour, 2 bits a dot)
v_tart          fcb     $00,$05,$0A,$0F,$50,$55,$5A,$5F
                fcb     $A0,$A5,$AA,$AF,$F0,$F5,$FA,$FF


;----------------------------------------------------------------------
; g_full: A = the mode (4, or $10-$24), B = the lines (GIME modes) + $80
; for two screens: that mode, the GUI hidden; X = its record. Carry set, X
; = INV_PARAM: no such mode (or one already on); INSUFF_SPACE: no room for
; its screen.
g_full          stb     v_bin,pcr
                tst     vidFull         ; none on yet
                bne     vf_bad
                cmpa    #4
                beq     vf_m4
                cmpa    #V3_FIRST
                blo     vf_bad
                cmpa    #V3_FIRST+V3_COUNT
                bhs     vf_bad
                andb    #$7F
                cmpb    #2
                bhi     vf_bad
                bra     vf_gime
vf_bad          ldx     #INV_PARAM
                orcc    #$01
                rts

; mode 4: the GIME's 256 x 192 x 4, the record an RG6's
vf_m4           leax    v_rec,pcr
                sta     V3_MODE,x
                leau    v_p4,pcr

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
                lbsr    v_fen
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
v_on            lbsr    v_cpu
                lda     vidFull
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
; v_fen: A = INIT0's value, its FIRQ enable added while GIME Sound plays
; (drivers/sound3.asm: "SND3" and its "on" byte just before the FIRQ's
; handler), so a full-screen mode leaves the background sound playing
v_fen           pshs    a,x
                ldx     SV_FIRQ+1
                lda     -8,x
                cmpa    #'S
                bne     vfe_x
                lda     -7,x
                cmpa    #'N
                bne     vfe_x
                lda     -6,x
                cmpa    #'D
                bne     vfe_x
                lda     -5,x
                cmpa    #'3
                bne     vfe_x
                tst     -1,x
                beq     vfe_x
                lda     ,s
                ora     #$10
                sta     ,s
vfe_x           puls    a,x,pc

;----------------------------------------------------------------------
; g_gui: the GIME back to the Color Computer 2 mode (the GUI's base), the
; window as it was, the screens' blocks free again
g_gui           pshs    cc
                orcc    #CC_I|CC_F
                lda     #GIME_INIT0     ; the Color Computer 2 mode
                lbsr    v_fen
                sta     GIME_INIT0R
                clr     GIME_VMODE
                clr     v_sh98,pcr
                clr     GIME_VRES
                clr     GIME_VSC
                clr     GIME_HOFF
                ldd     #GUI_VOFF
                std     GIME_VOFF
                puls    cc
                lbsr    v_unmap
                lbsr    v_give          ; the blocks back
                clr     v_art,pcr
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
                lda     win3            ; (the window as the caller has it,
                sta     v_win,pcr       ;   put back after: v_unmap)
                lbsr    v_on
                lbcs    db_bad
                clr     v_vm,pcr
                lda     ,s              ; the format (bit 7: the source is a
                bpl     db_m            ;   VM handle's, X)
                inc     v_vm,pcr
                ldb     3,s             ; (the handle: X's low byte)
                stb     v_vh,pcr
                anda    #$7F
db_m            anda    #3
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
                ldx     <r0             ; the source (VM: its place in the
                stx     v_src,pcr       ;   handle)
                ldx     <r1
                stx     v_pit,pcr
                tst     v_vm,pcr
                beq     d_rows
                lbsr    v_vin           ; (the caller's r0-r5 and v1 kept)
d_rows          ldu     v_src,pcr       ; each line: made, then put
                tst     v_vm,pcr
                beq     d_rw
                lbsr    d_vrow          ; (a VM source: the line read first)
                lbcs    db_ve
d_rw            lbsr    d_exp
                lbsr    d_off
                leau    v_row,pcr
                clr     v_dir,pcr
                lbsr    v_io
                ldd     v_src,pcr
                addd    v_pit,pcr
                std     v_src,pcr
                inc     v_y,pcr
                dec     v_h,pcr
                bne     d_rows
                lbsr    v_unmap
                lbsr    v_vout
db_ok           puls    d,x,y,u
                andcc   #$FE
                rts
db_bad          puls    d,x,y,u
                lbra    dv_bad
db_ve           stx     2,s             ; a VM read failed: its error
                lbsr    v_unmap
                lbsr    v_vout
                puls    d,x,y,u
                orcc    #$01
                rts

; d_vrow: a source line from the VM handle (v_vh, at v_src) into v_vbuf, as
; many bytes as d_exp takes; U = v_vbuf. Carry set: X = VRead's error.
d_vrow          lbsr    d_need
                clra
                std     <r1
                leax    v_vbuf,pcr
                stx     <r0
                lda     v_vh,pcr
                sta     <v1H
                clr     <v1P
                ldd     v_src,pcr
                std     <v1P+1
                ldx     #v1
                jsr     VRead
                leau    v_vbuf,pcr
                rts
; d_need: B = the source bytes a line takes (format 0: v_n; 1, 2: v_n
; screen bytes from v_n >> lb source bytes, rounded up)
d_need          ldb     v_n,pcr
                lda     v_fmt,pcr
                beq     dn_x
                lda     v_lb,pcr
                beq     dn_x
                addb    #1
                lsrb
                cmpa    #1
                beq     dn_x
                addb    #1
                lsrb
dn_x            rts
; v_vin: the caller's r0-r5 and stream register v1 kept (VM calls change
; them); v_vout: put back, v1's page let go first
v_vin           pshs    d,x,y
                ldx     #r0
                leay    v_rsv,pcr
                ldb     #12
vvi_l           lda     ,x+
                sta     ,y+
                decb
                bne     vvi_l
                ldd     <v1H
                std     v_v1s,pcr
                ldd     <v1P+1
                std     v_v1s+2,pcr
                puls    d,x,y,pc
v_vout          tst     v_vm,pcr
                beq     vvo_x
                pshs    cc,d,x,y
                ldx     #v1
                jsr     VFlush
                ldd     v_v1s,pcr
                std     <v1H
                ldd     v_v1s+2,pcr
                std     <v1P+1
                leax    v_rsv,pcr
                ldy     #r0
                ldb     #12
vvo_l           lda     ,x+
                sta     ,y+
                decb
                bne     vvo_l
                puls    cc,d,x,y
vvo_x           rts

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
                lda     win3            ; (the window as the caller has it,
                sta     v_win,pcr       ;   put back after: v_unmap)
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
                lda     win3            ; (the window as the caller has it,
                sta     v_win,pcr       ;   put back after: v_unmap)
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
                tst     v_63,pcr        ; (a 6309: TFM, about 3 cycles a byte
                beq     vio_8           ;   in place of 13; W kept)
                fcb     $10,$38         ; PSHSW
                clra
                pshs    d
                fcb     $10,$39         ; PULSW (W = the count)
                tst     v_dir,pcr
                bne     vio_6g
                fcb     $11,$38,$32     ; TFM U+,Y+
                bra     vio_6x
vio_6g          fcb     $11,$38,$23     ; TFM Y+,U+
vio_6x          fcb     $10,$39         ; PULSW
                bra     vio_n
vio_8           tst     v_dir,pcr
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
; DvSave: the rectangle r2-r5 (dots, as DvBlit's; x taken back to a whole
; screen byte) packed into X: a buffer of Y bytes in base memory, or with
; A's bit 7 set the VM handle X (from its start; Y the room in it).
; D = the bytes it takes; carry set if they are more than Y (X =
; INSUFF_SPACE; D still the whole size, for a second try) or a VM write
; failed (X = its error). The caller's r0-r5 and v1 are kept.
;
; The packing, in the screen's own bytes (any mode): 2 bytes the whole
; length, then the rectangle as screen bytes and lines (the first byte in a
; line, bytes a line, the first line, lines: 1 byte each), then each line:
;   $FF                 the same as the line above
;   or items until the line is full:
;     $00-$7F n         n + 1 bytes as they are, after it
;     $80-$FE n         n - $80 + 2 copies (2-128) of the byte after it
; A line of one colour costs 2 bytes; a line the same as the one above, 1.
dv_save         pshs    d,x,y,u
                lda     win3
                sta     v_win,pcr
                lbsr    v_on
                lbcs    db_bad
                clr     v_vm,pcr
                clr     v_serr,pcr
                lda     ,s
                bpl     dsv_b
                inc     v_vm,pcr
                ldb     3,s
                stb     v_vh,pcr
dsv_b           sty     v_room,pcr
                stx     v_outp,pcr
                ldd     #0
                std     v_used,pcr
                std     v_vpos,pcr
                clr     v_obn,pcr
                clr     v_fmt,pcr
                lbsr    d_geom
                bcc     dsv_g
                lbsr    v_none0         ; (nothing on the screen: an empty one)
dsv_g           tst     v_vm,pcr
                beq     dsv_h
                lbsr    v_vin
dsv_h           clra                    ; the length, written at the end
                lbsr    v_put
                lbsr    v_put
                lda     v_xb,pcr
                lbsr    v_put
                lda     v_n,pcr
                lbsr    v_put
                lda     v_y,pcr
                lbsr    v_put
                lda     v_h,pcr
                lbsr    v_put
                tsta
                beq     dsv_e
                lda     #1
                sta     v_frst,pcr
dsv_r           lbsr    d_off           ; a line from the screen
                leau    v_row,pcr
                lda     #1
                sta     v_dir,pcr
                lbsr    v_io
                tst     v_frst,pcr
                bne     dsv_c
                leax    v_row,pcr       ; the same as the one above?
                leay    v_prv,pcr
                ldb     v_n,pcr
dsv_m           lda     ,x+
                cmpa    ,y+
                bne     dsv_c
                decb
                bne     dsv_m
                lda     #$FF
                lbsr    v_put
                bra     dsv_n
dsv_c           clr     v_frst,pcr
                lbsr    v_code
                leax    v_row,pcr       ; kept, for the next
                leay    v_prv,pcr
                ldb     v_n,pcr
dsv_k           lda     ,x+
                sta     ,y+
                decb
                bne     dsv_k
dsv_n           inc     v_y,pcr
                dec     v_h,pcr
                bne     dsv_r
                lbsr    v_unmap
dsv_e           ldd     v_used,pcr      ; the length, at the start
                tst     v_vm,pcr
                beq     dsv_bm
                lbsr    v_oflush
                ldd     v_used,pcr
                cmpd    v_room,pcr
                bhi     dsv_v
                std     v_vbuf,pcr
                ldd     #0
                std     v_vpos,pcr
                lda     #2
                sta     v_obn,pcr
                lbsr    v_oflush
dsv_v           lbsr    v_vout
                bra     dsv_x
dsv_bm          cmpd    v_room,pcr
                bhi     dsv_x
                ldx     2,s
                std     ,x
dsv_x           ldd     v_used,pcr
                std     ,s
                tst     v_serr,pcr
                bne     dsv_er
                cmpd    v_room,pcr
                bhi     dsv_ov
                puls    d,x,y,u
                andcc   #$FE
                rts
dsv_ov          ldx     #INSUFF_SPACE
                stx     2,s
                puls    d,x,y,u
                orcc    #$01
                rts
dsv_er          ldx     v_serx,pcr
                stx     2,s
                puls    d,x,y,u
                orcc    #$01
                rts
; v_none0: an empty rectangle (nothing of it on the screen)
v_none0         clr     v_xb,pcr
                clr     v_n,pcr
                clr     v_y,pcr
                clr     v_h,pcr
                rts

; v_code: v_row's v_n bytes as items
v_code          leax    v_row,pcr
                ldb     v_n,pcr
                abx
                stx     v_end,pcr
                leax    v_row,pcr
vc_n            cmpx    v_end,pcr
                bhs     vcd_x
                lda     ,x              ; a run here: how long?
                leay    1,x
                ldb     #1
vcd_r           cmpy    v_end,pcr
                bhs     vcd_rx
                cmpa    ,y
                bne     vcd_rx
                cmpb    #128
                bhs     vcd_rx
                incb
                leay    1,y
                bra     vcd_r
vcd_rx          cmpb    #3
                blo     vcd_lit
                pshs    a               ; 3 or more: a run
                tfr     b,a
                adda    #$80-2
                bsr     v_put
                puls    a
                bsr     v_put
                tfr     y,x
                bra     vc_n
vcd_lit         stx     v_lst,pcr       ; else bytes as they are, up to a run
                clrb                    ;   of 3 (or 128 of them)
                tfr     x,y
vcl_l           cmpy    v_end,pcr
                bhs     vcl_x
                cmpb    #128
                bhs     vcl_x
                leau    2,y
                cmpu    v_end,pcr
                bhs     vcl_t
                lda     ,y
                cmpa    1,y
                bne     vcl_t
                cmpa    2,y
                beq     vcl_x
vcl_t           incb
                leay    1,y
                bra     vcl_l
vcl_x           tfr     b,a
                deca
                bsr     v_put
                ldx     v_lst,pcr
vcl_p           lda     ,x+
                bsr     v_put
                decb
                bne     vcl_p
                bra     vc_n
vcd_x           rts

; v_put: A, the packed data's next byte (counted; written while there is
; room); every register kept
v_put           pshs    d,x
                ldd     v_used,pcr
                addd    #1
                std     v_used,pcr
                cmpd    v_room,pcr
                bhi     vpt_x
                tst     v_vm,pcr
                bne     vpt_v
                ldx     v_outp,pcr
                lda     ,s
                sta     ,x+
                stx     v_outp,pcr
                bra     vpt_x
vpt_v           ldb     v_obn,pcr       ; VM: 128 at a time
                leax    v_vbuf,pcr
                abx
                lda     ,s
                sta     ,x
                incb
                stb     v_obn,pcr
                cmpb    #128
                blo     vpt_x
                bsr     v_oflush
vpt_x           puls    d,x,pc
; v_oflush: v_vbuf's v_obn bytes to the handle at v_vpos
v_oflush        pshs    d,x,y,u
                ldb     v_obn,pcr
                beq     vof_x
                clra
                std     <r1
                leax    v_vbuf,pcr
                stx     <r0
                lda     v_vh,pcr
                sta     <v1H
                clr     <v1P
                ldd     v_vpos,pcr
                std     <v1P+1
                ldx     #v1
                jsr     VWrite
                bcc     vof_k
                stx     v_serx,pcr
                lda     #1
                sta     v_serr,pcr
vof_k           ldd     v_vpos,pcr
                addb    v_obn,pcr
                adca    #0
                std     v_vpos,pcr
                clr     v_obn,pcr
vof_x           puls    d,x,y,u,pc

;----------------------------------------------------------------------
; DvRestore: packed data from DvSave put back: X its address in base
; memory, or with A's bit 7 set the VM handle X; r2-r5 the rectangle it
; was saved from. Carry set: X = INV_PARAM (not that rectangle, or not
; packed data), or a VM read's error. The caller's r0-r5 and v1 are kept.
dv_rest         pshs    d,x,y,u
                lda     win3
                sta     v_win,pcr
                lbsr    v_on
                lbcs    db_bad
                clr     v_vm,pcr
                lda     ,s
                bpl     drs_b
                inc     v_vm,pcr
                ldb     3,s
                stb     v_vh,pcr
drs_b           stx     v_inp,pcr
                ldd     #0
                std     v_vpos,pcr
                clr     v_ibn,pcr
                clr     v_ibi,pcr
                ldd     #2
                std     v_rem,pcr
                clr     v_fmt,pcr
                lbsr    d_geom
                bcc     drs_g
                lbsr    v_none0
drs_g           tst     v_vm,pcr
                beq     drs_h
                lbsr    v_vin
drs_h           lbsr    v_get           ; the length
                lbcs    drs_e
                sta     v_t,pcr
                lbsr    v_get
                lbcs    drs_e
                tfr     a,b
                lda     v_t,pcr
                subd    #6
                lbcs    drs_bad
                addd    #4
                std     v_rem,pcr
                lbsr    v_get           ; the rectangle: the same?
                lbcs    drs_e
                cmpa    v_xb,pcr
                lbne    drs_bad
                lbsr    v_get
                lbcs    drs_e
                cmpa    v_n,pcr
                lbne    drs_bad
                lbsr    v_get
                lbcs    drs_e
                cmpa    v_y,pcr
                lbne    drs_bad
                lbsr    v_get
                lbcs    drs_e
                cmpa    v_h,pcr
                lbne    drs_bad
                tsta
                lbeq    drs_x
drs_r           lbsr    v_get           ; a line
                lbcs    drs_e
                cmpa    #$FF
                beq     drs_p           ; (the same: v_row as it is)
                leay    v_row,pcr
                ldb     v_n,pcr
                stb     v_k,pcr
                bra     drs_i1
drs_i           lbsr    v_get
                lbcs    drs_e
drs_i1          tsta
                bmi     drs_run
                inca                    ; bytes as they are
                sta     v_k2,pcr
drs_l           lbsr    v_get
                lbcs    drs_e
                tst     v_k,pcr
                lbeq    drs_bad
                sta     ,y+
                dec     v_k,pcr
                dec     v_k2,pcr
                bne     drs_l
                bra     drs_c
drs_run         suba    #$80-2          ; a run
                sta     v_k2,pcr
                lbsr    v_get
                lbcs    drs_e
drs_rl          tst     v_k,pcr
                lbeq    drs_bad
                sta     ,y+
                dec     v_k,pcr
                dec     v_k2,pcr
                bne     drs_rl
drs_c           tst     v_k,pcr
                bne     drs_i
drs_p           lbsr    d_off           ; the line to the screen
                leau    v_row,pcr
                clr     v_dir,pcr
                lbsr    v_io
                inc     v_y,pcr
                dec     v_h,pcr
                lbne    drs_r
drs_x           lbsr    v_unmap
                lbsr    v_vout
                puls    d,x,y,u
                andcc   #$FE
                rts
drs_bad         ldx     #INV_PARAM
drs_e           stx     2,s
                lbsr    v_unmap
                lbsr    v_vout
                puls    d,x,y,u
                orcc    #$01
                rts

; v_get: A = the packed data's next byte (B, X, Y, U kept). Carry set: X =
; the error (a VM read's; INV_PARAM past the data's end)
v_get           tst     v_vm,pcr
                bne     vgt_v
                pshs    x
                ldx     v_inp,pcr
                lda     ,x+
                stx     v_inp,pcr
                puls    x
                andcc   #$FE
                rts
vgt_v           pshs    b,x,y,u
                ldb     v_ibi,pcr
                cmpb    v_ibn,pcr
                blo     vgt_h
                ldd     v_rem,pcr       ; read more: 128, or what is left
                beq     vgt_end
                cmpd    #128
                bls     vgt_n
                ldd     #128
vgt_n           stb     v_ibn,pcr
                std     <r1
                leax    v_vbuf,pcr
                stx     <r0
                lda     v_vh,pcr
                sta     <v1H
                clr     <v1P
                ldd     v_vpos,pcr
                std     <v1P+1
                ldx     #v1
                jsr     VRead
                bcs     vgt_e
                ldd     v_vpos,pcr
                addb    v_ibn,pcr
                adca    #0
                std     v_vpos,pcr
                ldd     v_rem,pcr
                subb    v_ibn,pcr
                sbca    #0
                std     v_rem,pcr
                clr     v_ibi,pcr
                clrb
vgt_h           leax    v_vbuf,pcr
                lda     b,x
                incb
                stb     v_ibi,pcr
                puls    b,x,y,u
                andcc   #$FE
                rts
vgt_end         ldx     #INV_PARAM
vgt_e           stx     1,s             ; (X: the error)
                puls    b,x,y,u
                orcc    #$01
                rts

;----------------------------------------------------------------------
; The four-colour desk (2026-12-22, export 11): the GUI's 1-bit screen
; ($0400) shown on a Color Computer 3 in the GIME's 256 x 192 x 4, each
; pair of dots in the colour a Color Computer 2's composite picture gives
; it (00 black, 01 blue, 10 orange, 11 white; the phase, vidCfg+1, swaps
; blue and orange): artifact colour on an RGB monitor too. Display's
; "Screen: Colour" (vidCfg 2).
;
; The Kernal keeps drawing into the 1-bit screen; every row it writes is
; named to the g_dirty hook (kernal/mouse.asm), which marks it. Each 60th
; the IRQ (chained in front of the Kernal's) turns up to DK_N marked rows
; into the GIME screen (two blocks of VM's, taken while the desk is on),
; through the paging window as win3; not while a disk waits for a sector
; (dk_live) or a full-screen mode is on (vidFull). A row takes about 1000
; cycles, so a whole screen shows in a fifth of a second.
;
; This part is resident: dk_beg to dk_end is copied into DK_PG pool pages
; (include/gimedesk.inc: its layout), with its 512-byte table after it,
; and stays there while the desk is on: GIME Video itself is let go.
;
; g_desk: A = 1: the desk on (on already: its colours again, for the
; monitor or the phase). A = 0: off, everything given back. Carry set, X
; = INSUFF_SPACE: no room for it.
; v_cpu (2026-12-22): v_63 = 1 on a 6309 (COMD there, COMA on a 6809):
; rows then copied (vio_p, vio_g) and the desks filled by TFM
v_cpu           pshs    d
                clr     v_63,pcr
                clrb
                fcb     $10,$43
                tstb
                beq     vcp_x
                inc     v_63,pcr
vcp_x           puls    d,pc

g_desk          pshs    d,x,y,u
                bsr     v_cpu
                lbsr    dk_find         ; X = the resident part, if it is on
                lda     ,s              ; (A: the kind, 1-3; 0 off)
                lbeq    gdk_off
                bcs     gdk_new
                cmpa    DK_KIND,x       ; on, the same kind: its colours again
                lbeq    gdk_pal
                lbsr    gdk_doff        ; another kind: off first
gdk_new         lda     ,s
                cmpa    #5
                lbhi    gdk_nr
                sta     v_dkk,pcr
                ldb     #2              ; its blocks: 2, or 5 (36000 bytes),
                cmpa    #1              ;   or 9 (kinds 4, 5: the 5 and the
                beq     gdk_nn          ;   1-bit screen's 4 after them)
                ldb     #5
                cmpa    #4
                blo     gdk_nn
                ldb     #9
gdk_nn          stb     v_need,pcr
                lbsr    v_take
                lbcs    gdk_nr
                sta     v_dkb,pcr
                ldb     #DK_PG          ; the pages: at the pool's top (below
                lda     v_dkk,pcr       ;   the drivers), so the pool stays in
                cmpa    #1              ;   one piece for the programs (kinds
                beq     gdk_np          ;   1 and 4: a 512-byte table)
                cmpa    #4
                beq     gdk_np
                ldb     #DK_PGW
gdk_np          jsr     mm_newtop
                lbcs    gdk_nb          ;   one piece for the programs
                sta     v_dkh,pcr
                jsr     mm_lock
                stx     v_dkx,pcr
                tfr     x,u             ; the code
                leay    dk_beg,pcr
                ldx     #dk_end-dk_beg
gdk_c           lda     ,y+
                sta     ,u+
                leax    -1,x
                bne     gdk_c
                ldx     v_dkx,pcr       ; the table: a byte of the 1-bit screen
                leax    dk_tab-dk_beg,x ;   -> its 8 dots as 4 pairs, each pair
                lda     v_dkk,pcr       ;   two dots of its colour
                cmpa    #4
                lbeq    gdk_4
                cmpa    #1
                lbne    gdk_w
                leay    v_tart,pcr
                clrb
gdk_t           pshs    b
                lsrb
                lsrb
                lsrb
                lsrb
                lda     b,y
                ldb     ,s
                andb    #15
                ldb     b,y
                std     ,x++
                puls    b
                incb
                bne     gdk_t
gdk_tx          ldx     v_dkx,pcr
                lda     v_dkk,pcr
                sta     DK_KIND,x
                ldb     #$11            ; VRES: 192 lines, 64 bytes, 4 colours
                cmpa    #1
                beq     gdk_v
                ldb     #$7D            ;   225 lines, 160 bytes, 4 colours
                cmpa    #2
                beq     gdk_v
                cmpa    #4
                beq     gdk_v
                ldb     #$7E            ;   225 lines, 160 bytes, 16 colours
gdk_v           stb     DK_VR,x
                ldb     v_need,pcr
                stb     DK_NB,x
                lda     v_dkb,pcr
                sta     DK_B0,x
                clr     DK_S0,x
                ldd     #191*256+24     ; 192 rows (the 1-bit screen at $0400)
                std     DK_LR,x
                ldb     #32
                lda     v_dkk,pcr
                cmpa    #4
                blo     gdk_sb
                ldd     #224*256+29     ; kinds 4, 5: 225 rows, the 1-bit
                std     DK_LR,x         ;   screen in the 4 blocks after the
                lda     #5              ;   GIME screen's 5
                sta     DK_NB,x
                adda    DK_B0,x
                sta     DK_S0,x
                ldb     #80
                lda     v_dkk,pcr
                cmpa    #4
                beq     gdk_sb
                ldb     #40
gdk_sb          stb     DK_SB,x
                lda     v_dkh,pcr
                sta     DK_HND,x
                lbsr    dk_pal
                lda     DK_B0,x         ; (the fill: the GIME screen's blocks)
                sta     dk_blk-dk_beg,x
                lda     DK_NB,x
                sta     dk_k-dk_beg,x
                lda     DK_KIND,x       ; kinds 2 and 3: the whole screen the
                cmpa    #1              ;   border's colour first (index 2)
                beq     gdk_in
                ldb     #$AA
                cmpa    #2
                beq     gdk_f
                ldb     #$22
                cmpa    #3
                beq     gdk_f
                lda     DK_S0,x         ; kinds 4, 5: the 1-bit screen white
                sta     dk_blk-dk_beg,x ;   (its rows turned when shown)
                lda     #4
                sta     dk_k-dk_beg,x
                ldb     #$FF
gdk_f           tfr     b,a
                tst     v_63,pcr        ; (a 6309: the fill by TFM)
                beq     gdk_f6
                inc     dk_63-dk_beg,x
gdk_f6          jsr     dk_fill-dk_beg,x
gdk_in          pshs    cc              ; in: the IRQ's handler and g_dirty
                orcc    #CC_I|CC_F
                ldd     SV_IRQ+1
                std     DK_OIRQ,x
                leay    dk_irq-dk_beg,x
                sty     SV_IRQ+1
                leay    DK_MARK,x
                sty     g_dirty+1
                lda     #$7E            ; (the JMP last: its address is there)
                sta     g_dirty
                puls    cc
                jsr     DK_SHOW,x
                bra     gdk_ok
gdk_pal         lbsr    dk_pal          ; on: the colours again
                tst     vidFull         ;   (shown now unless a full-screen
                bne     gdk_ok          ;   mode is: VidGUI shows them then)
                jsr     DK_SHOW,x
gdk_ok          puls    d,x,y,u
                andcc   #$FE
                rts
gdk_off         bcs     gdk_ok          ; (off already)
                lbsr    gdk_doff
                bra     gdk_ok
; the table for kinds 2 and 3: a nibble of the 1-bit screen (4 dots) -> 2
; bytes, each dot 4 bits: 0 -> 0 (index 0), 1 -> v_dkv (index 1: 2 dots of
; it at 2 bits, or one at 4)
gdk_w           ldb     #5
                cmpa    #2
                beq     gdk_w1
                ldb     #1
gdk_w1          stb     v_dkv,pcr
                clr     v_dkn,pcr
gdk_wl          ldd     #0
                std     v_dkw,pcr
                lda     v_dkn,pcr
                lsla
                lsla
                lsla
                lsla
                sta     v_dkm,pcr
                lda     #4
                sta     v_k2,pcr
gdk_wb          ldd     v_dkw,pcr
                aslb
                rola
                aslb
                rola
                aslb
                rola
                aslb
                rola
                lsl     v_dkm,pcr
                bcc     gdk_w0
                orb     v_dkv,pcr
gdk_w0          std     v_dkw,pcr
                dec     v_k2,pcr
                bne     gdk_wb
                std     ,x++
                inc     v_dkn,pcr
                lda     v_dkn,pcr
                cmpa    #16
                blo     gdk_wl
                lbra    gdk_tx
; the table for kind 4: a byte of the 1-bit screen (8 dots) -> 2 bytes,
; each dot 2 bits: 0 -> 0, 1 -> 1 (index 1, white)
gdk_4           clrb
gdk_4l          pshs    b               ; (and a copy to shift)
                pshs    b
                clra
                sta     v_dkw,pcr
                sta     v_dkw+1,pcr
                lda     #8
                sta     v_k2,pcr
gdk_4b          lsl     v_dkw+1,pcr     ; (two bits left)
                rol     v_dkw,pcr
                lsl     v_dkw+1,pcr
                rol     v_dkw,pcr
                lsl     ,s
                bcc     gdk_40
                inc     v_dkw+1,pcr
gdk_40          dec     v_k2,pcr
                bne     gdk_4b
                ldd     v_dkw,pcr
                std     ,x++
                leas    1,s
                puls    b
                incb
                bne     gdk_4l
                lbra    gdk_tx
; gdk_doff: X = the resident part: the desk off, everything given back
gdk_doff        pshs    cc
                orcc    #CC_I|CC_F
                lda     #$39            ; g_dirty an RTS again
                sta     g_dirty
                ldd     SV_IRQ+1        ; the IRQ's handler back, if it is
                leay    dk_irq-dk_beg,x ;   still ours
                pshs    y
                cmpd    ,s++
                bne     gdk_k
                ldd     DK_OIRQ,x
                std     SV_IRQ+1
                clr     DK_MAG,x
                puls    cc
                jsr     DK_HIDE,x
                lbsr    dk_give
                lda     DK_HND,x
                jmp     mm_dispose
gdk_k           clr     DK_MAG,x        ; (another chained after it: its pages
                puls    cc              ;   stay, the IRQ part passing on)
                jsr     DK_HIDE,x
                lbra    dk_give
gdk_nb          lda     v_dkb,pcr       ; (no pages: the blocks back)
                lbsr    dk_give1
gdk_nr          ldx     #INSUFF_SPACE
                stx     2,s
                puls    d,x,y,u
                orcc    #$01
                rts
; dk_give: X = the resident part: its blocks free again (dk_give1: A = the
; first block, v_need of them)
dk_give         lda     DK_B0,x
                ldb     DK_NB,x
                tst     DK_S0,x         ; (kinds 4, 5: the 1-bit screen's 4)
                beq     dk_gv
                addb    #4
                bra     dk_gv
dk_give1        ldb     v_need,pcr
dk_gv           pshs    d,x
dkg_l           lda     ,s
                suba    moohB0
                tfr     a,b
                lbsr    v_bit
                coma
                anda    ,x
                sta     ,x
                inc     ,s
                dec     1,s
                bne     dkg_l
                puls    d,x,pc
; dk_find: X = the desk's resident part (carry clear), from g_dirty's JMP
dk_find         lda     g_dirty
                cmpa    #$7E
                bne     dkf_n
                ldx     g_dirty+1
                leax    -DK_MARK,x
                ldd     DK_MAG,x
                cmpd    #$4453          ; "DS"
                bne     dkf_n
                ldd     DK_MAG+2,x
                cmpd    #$4B33          ; "K3"
                bne     dkf_n
                andcc   #$FE
                rts
dkf_n           orcc    #$01
                rts
; dk_pal: X = the resident part: its colours for the monitor and the phase
dk_pal          pshs    d,x,y,u
                leau    DK_PAL,x
                lda     DK_KIND,x       ; kinds 2 and 3: ink, paper, border
                cmpa    #1
                beq     dkp_a
                ldd     #$003F          ;   (black, white, dark grey; index 3
                std     ,u              ;   not used)
                ldd     #$0700
                std     2,u
                bra     dkp_m
dkp_a           leay    v_palart,pcr    ; black, blue, orange, white
                ldd     ,y
                std     ,u
                ldd     2,y
                std     2,u
                tst     vidCfg+1        ; the phase swapped: orange, blue
                beq     dkp_m
                lda     2,u
                ldb     1,u
                std     1,u
dkp_m           tst     vidCfg+6        ; composite: its codes
                beq     dkp_x
                leay    v_cmp,pcr
                ldb     #4
dkp_c           lda     ,u
                lda     a,y
                sta     ,u+
                decb
                bne     dkp_c
dkp_x           puls    d,x,y,u,pc

;----------------------------------------------------------------------
; The resident part (copied; position-independent; include/gimedesk.inc
; gives the offsets the code below must keep)
DK_N            equ     16              ; rows turned each 60th, at most
dk_beg          lbra    dk_show
                lbra    dk_hide
                fdb     0               ; DK_OIRQ
                fcb     0               ; DK_B0
                fcb     0               ; DK_ON
                zmb     4               ; DK_PAL
                fcb     0               ; DK_ANY
                fcb     0               ; DK_LAST
                zmb     32              ; DK_MAP
                fcc     "DSK3"          ; DK_MAG
                fcb     0               ; DK_HND
                fcb     0               ; DK_KIND
                fcb     0               ; DK_NB
                fcb     0               ; DK_VR
                fcb     191             ; DK_LR
                fcb     24              ; DK_MB
                fcb     0               ; DK_S0
                fcb     32              ; DK_SB
; g_dirty's routine: A = the first row, B = the last: marked (every
; register and CC kept)
dk_mark         pshs    cc,d,x,y,u
                orcc    #CC_I|CC_F
                cmpa    dk_beg+DK_LR,pcr ; (rows past its last: none)
                bhi     dkm_x
                cmpb    dk_beg+DK_LR,pcr
                bls     dkm_b
                ldb     dk_beg+DK_LR,pcr
dkm_b           stb     dk_beg+DK_LAST,pcr
                leau    dk_beg+DK_MAP,pcr
                leay    dk_bits,pcr
dkm_l           tfr     a,b
                lsrb
                lsrb
                lsrb
                leax    b,u
                tfr     a,b
                andb    #7
                ldb     b,y
                orb     ,x
                stb     ,x
                cmpa    dk_beg+DK_LAST,pcr
                bhs     dkm_d
                inca
                bra     dkm_l
dkm_d           lda     #1
                sta     dk_beg+DK_ANY,pcr
dkm_x           puls    cc,d,x,y,u,pc
dk_bits         fcb     $80,$40,$20,$10,$08,$04,$02,$01

; the IRQ: marked rows turned (and one row of the sweep), then the
; Kernal's (or whoever's) handler
dk_irq          tst     dk_beg+DK_ON,pcr
                beq     dki_x
                tst     >dk_live        ; (a disk waiting for a sector: not
                bne     dki_x           ;   now)
                tst     >vidFull        ; (a full-screen mode: not shown)
                bne     dki_x
                bsr     dk_conv
dki_x           jmp     [dk_beg+DK_OIRQ,pcr]

; dk_conv: up to DK_N marked rows turned (the window as win3, put back)
dk_conv         lda     >win3
                pshs    a
                lda     #1              ; (marked rows: always turned, the
                sta     dk_frc,pcr      ;   hash kept for the sweep)
                clr     dk_beg+DK_ANY,pcr
                lda     #DK_N
                sta     dk_n,pcr
                leau    dk_beg+DK_MAP,pcr
                clrb
dkc_b           lda     b,u             ; a byte of the map: rows marked?
                bne     dkc_r
dkc_nb          incb
                cmpb    dk_beg+DK_MB,pcr
                blo     dkc_b
                bra     dkc_x
dkc_r           pshs    b
                lda     #$80
                sta     dk_bit,pcr
                lslb
                lslb
                lslb
                stb     dk_rw,pcr
dkc_i           ldb     ,s
                lda     b,u
                bita    dk_bit,pcr
                beq     dkc_nx
                eora    dk_bit,pcr      ; (unmarked first: a mark while it is
                sta     b,u             ;   turned is kept)
                lda     dk_rw,pcr
                bsr     dk_row
                dec     dk_n,pcr
                beq     dkc_f
dkc_nx          inc     dk_rw,pcr
                lsr     dk_bit,pcr
                bne     dkc_i
                puls    b
                bra     dkc_nb
dkc_f           puls    b
                lda     #1              ; (more, perhaps: next time)
                sta     dk_beg+DK_ANY,pcr
dkc_x           clr     dk_frc,pcr      ; (the sweep: by the hash; every 16th
                lda     dk_rnd,pcr      ;   round whatever the hash)
                anda    #15
                bne     dkc_y
                inc     dk_frc,pcr
dkc_y           lda     dk_sw,pcr       ; and one row more each time, round
                bsr     dk_row          ;   the screen (3 s): what a program
                lda     dk_sw,pcr       ;   wrote itself, without DvDirty,
                inca                    ;   shown too (if its hash changed)
                cmpa    dk_beg+DK_LR,pcr
                bls     dkc_s
                inc     dk_rnd,pcr
                clra
dkc_s           sta     dk_sw,pcr
                puls    a
                sta     >win3
                sta     >WIN_TR
                rts

; dk_row: A = a row: its 32 bytes -> 64 on the GIME screen
dk_row          pshs    a,u
                ldb     dk_beg+DK_KIND,pcr
                cmpb    #4
                bhs     dkr_v
                ldb     #SCR_BPR
                mul
                addd    #SCR_BASE
                tfr     d,x
                bra     dkr_h
dkr_v           tfr     a,b             ; (kinds 4, 5: the row's block of the
                lsrb                    ;   1-bit screen in the window, the
                lsrb                    ;   row copied out to dk_buf: the
                lsrb                    ;   window then goes to the hashes and
                lsrb                    ;   the GIME screen)
                lsrb
                lsrb
                addb    dk_beg+DK_S0,pcr
                stb     >win3
                stb     >WIN_TR
                anda    #63
                ldb     #128
                mul
                addd    #WIN_ADDR
                tfr     d,x
                leau    dk_buf,pcr
                ldb     dk_beg+DK_SB,pcr
dkr_c           lda     ,x+
                sta     ,u+
                decb
                bne     dkr_c
                leax    dk_buf,pcr
dkr_h           lbsr    dk_same         ; (2026-12-22) the same as when last
                lbcc    dkr_s           ;   turned: nothing to do
                ldb     dk_beg+DK_KIND,pcr
                cmpb    #1
                bne     dk_rw2
                lda     ,s
                ldb     dk_beg+DK_B0,pcr
                tsta
                bpl     dkr_0           ; (rows 128-191: the second block)
                incb
dkr_0           stb     >win3
                stb     >WIN_TR
                anda    #$7F
                ldb     #64
                mul
                addd    #WIN_ADDR
                tfr     d,y
                leau    dk_tab,pcr
                lda     #8
                sta     dk_k,pcr
dkr_l           ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                dec     dk_k,pcr
                bne     dkr_l
                puls    a,u,pc
dkr_s           puls    a,u,pc
; kinds 2 and 3: the row at (row + 16) x 160 + 16 (the 1-bit screen in the
; middle of 160-byte rows, 225 lines); 4 bytes a source byte, never across
; a block's end (the offset is a multiple of 16), the next block mapped
; when one is full
dk_rw2          lda     ,s
                ldb     dk_beg+DK_KIND,pcr
                cmpb    #4
                bhs     dkw_f
                adda    #16
                ldb     #160
                mul
                addd    #16
                bra     dkw_o
dkw_f           ldb     #160            ; (kinds 4, 5: row x 160, no border)
                mul
dkw_o           pshs    d
                lsra
                lsra
                lsra
                lsra
                lsra
                adda    dk_beg+DK_B0,pcr
                sta     dk_blk,pcr
                sta     >win3
                sta     >WIN_TR
                puls    d
                anda    #$1F
                addd    #WIN_ADDR
                tfr     d,y
                leau    dk_tab,pcr
                lda     dk_beg+DK_KIND,pcr
                cmpa    #4
                beq     dkw_4
                lda     dk_beg+DK_SB,pcr ; (32, or 40 for kind 5)
                sta     dk_k,pcr
dkw_l           ldb     ,x+
                pshs    b
                lsrb
                lsrb
                lsrb
                lsrb
                lslb
                ldd     b,u
                std     ,y++
                puls    b
                andb    #15
                lslb
                ldd     b,u
                std     ,y++
                cmpy    #WIN_ADDR+$2000
                blo     dkw_n
                inc     dk_blk,pcr
                lda     dk_blk,pcr
                sta     >win3
                sta     >WIN_TR
                ldy     #WIN_ADDR
dkw_n           dec     dk_k,pcr
                bne     dkw_l
                puls    a,u,pc
; kind 4: a source byte -> 2 bytes (8 dots at 2 bits: 0 -> 0, 1 -> 1) by
; the 512-byte table; 80 bytes a row; a block's end only between pairs
dkw_4           lda     #80
                sta     dk_k,pcr
dk4_l           ldb     ,x+
                clra
                lslb
                rola
                ldd     d,u
                std     ,y++
                cmpy    #WIN_ADDR+$2000
                blo     dk4_n
                inc     dk_blk,pcr
                lda     dk_blk,pcr
                sta     >win3
                sta     >WIN_TR
                ldy     #WIN_ADDR
dk4_n           dec     dk_k,pcr
                bne     dk4_l
                puls    a,u,pc
; dk_same (2026-12-22): X = a row of the 1-bit screen (DK_SB bytes), the
; row in dk_row's frame: carry clear if it is the same as when it was
; last turned, so dk_row skips it; else carry set, the new hash kept. The
; hashes (2 bytes a row at $1000) and valid marks (a byte a row at $1200)
; are in the last GIME screen block, past what the GIME shows. A change
; in one word always gives a new hash: each step, an add and a 16-bit
; turn, is one to one on the 16 bits. dk_frc turns the row whatever its
; hash: rows g_dirty marked (always turned, their hash kept for the
; sweep) and every 16th round of the sweep. So the sweep, a row each
; 60th, costs a hash (about 250 cycles for 32 bytes) instead of a turn
; for a row that hasn't changed. Leaves the window on that block (dk_conv
; puts it back). Keeps X.
dk_same         pshs    x               ; the hash: its row's words, each
                lda     dk_beg+DK_SB,pcr ;  added, then the sum turned a bit
                lsra
                sta     dk_hk,pcr
                ldd     #$5AA5
dks_h           addd    ,x++            ; (2026-12-22: a 16-bit turn, not
                lslb                    ;   through the carry: with 17 bits
                rola                    ;   a change could end in the carry
                adcb    #0              ;   alone and the hash not change)
                dec     dk_hk,pcr
                bne     dks_h
                std     dk_hv,pcr
                lda     dk_beg+DK_B0,pcr ; the last screen block
                adda    dk_beg+DK_NB,pcr
                deca
                sta     >win3
                sta     >WIN_TR
                clra
                ldb     4,s             ; (the row: dk_row's A)
                lslb
                rola
                addd    #WIN_ADDR+$1000
                tfr     d,x
                clra
                ldb     4,s
                addd    #WIN_ADDR+$1200
                tfr     d,y
                tst     dk_frc,pcr
                bne     dks_n
                tst     ,y
                beq     dks_n
                ldd     ,x
                cmpd    dk_hv,pcr
                bne     dks_n
                puls    x               ; (carry clear: the same)
                andcc   #~CC_C
                rts
dks_n           ldd     dk_hv,pcr
                std     ,x
                lda     #1
                sta     ,y
                puls    x
                orcc    #CC_C
                rts
; dk_inv: IRQs held: no row's hash valid (every row turned again)
dk_inv          pshs    d,y
                lda     >win3
                pshs    a
                lda     dk_beg+DK_B0,pcr
                adda    dk_beg+DK_NB,pcr
                deca
                sta     >win3
                sta     >WIN_TR
                ldy     #WIN_ADDR+$1200
                ldb     #225
dki_l           clr     ,y+
                decb
                bne     dki_l
                puls    a
                sta     >win3
                sta     >WIN_TR
                puls    d,y,pc

; dk_fill (called by g_desk, IRQs on): A = a byte: dk_k blocks from dk_blk
; full of it (through the window, put back)
dk_fill         pshs    cc,d,x
                orcc    #CC_I|CC_F
                lda     >win3
                pshs    a
dkf_b           lda     dk_blk,pcr
                sta     >win3
                sta     >WIN_TR
                ldx     #WIN_ADDR
                lda     2,s
                tfr     a,b
                tst     dk_63,pcr       ; (2026-12-22, a 6309: TFM from the
                beq     dkf_l           ;   first byte to the rest, W kept)
                sta     ,x
                leay    1,x
                fcb     $10,$38         ; PSHSW
                fcb     $10,$86,$1F,$FF ; LDW #$1FFF
                fcb     $11,$3B,$12     ; TFM X,Y+
                fcb     $10,$39         ; PULSW
                bra     dkf_e
dkf_l           std     ,x++
                cmpx    #WIN_ADDR+$2000
                blo     dkf_l
dkf_e
                inc     dk_blk,pcr
                dec     dk_k,pcr
                bne     dkf_b
                puls    a
                sta     >win3
                sta     >WIN_TR
                puls    cc,d,x,pc

; DK_SHOW: the GIME on the desk's screen, its colours, every row marked
dk_show         pshs    cc,d,x
                orcc    #CC_I|CC_F
                lbsr    dk_inv          ; (every row turned again)
                lda     #GIME_INIT0&$7F ; the GIME's own modes
                lbsr    dk_fen
                sta     GIME_INIT0R
                lda     #$80            ; graphics (50 Hz where the ticks are)
                ldb     >tickRate
                cmpb    #55
                bhs     dks_6
                ora     #$08
dks_6           sta     GIME_VMODE
                lda     dk_beg+DK_VR,pcr ; (VRES for its kind)
                sta     GIME_VRES
                clra                    ; the border: black, or (kinds 2 and
                ldb     dk_beg+DK_KIND,pcr ;  3) its colour
                cmpb    #1
                beq     dks_b
                lda     dk_beg+DK_PAL+2,pcr
dks_b           sta     GIME_BRDR
                clr     GIME_VSC
                clr     GIME_HOFF
                lda     dk_beg+DK_B0,pcr ; its first block: address / 8
                lsla
                lsla
                clrb
                std     GIME_VOFF
                ldd     dk_beg+DK_PAL,pcr
                std     GIME_PAL
                ldd     dk_beg+DK_PAL+2,pcr
                std     GIME_PAL+2
                leax    dk_beg+DK_MAP,pcr
                ldb     dk_beg+DK_MB,pcr
                lda     #$FF
dks_m           sta     ,x+
                decb
                bne     dks_m
                lda     #1
                sta     dk_beg+DK_ON,pcr
                sta     dk_beg+DK_ANY,pcr
                puls    cc,d,x,pc
; DK_HIDE: the GIME as the Color Computer 2 mode has it (Video writes the
; GUI's colours after); nothing turned
dk_hide         pshs    cc,d
                orcc    #CC_I|CC_F
                clr     dk_beg+DK_ON,pcr
                lda     #GIME_INIT0
                bsr     dk_fen
                sta     GIME_INIT0R
                clr     GIME_VMODE
                clr     GIME_VRES
                clr     GIME_VSC
                clr     GIME_HOFF
                ldd     #GUI_VOFF
                std     GIME_VOFF
                puls    cc,d,pc
; dk_fen: A = INIT0's value, its FIRQ enable added while GIME Sound plays
; (as v_fen)
dk_fen          pshs    a,x
                ldx     SV_FIRQ+1
                ldd     -8,x
                cmpd    #$534E          ; "SN"
                bne     dkn_x
                ldd     -6,x
                cmpd    #$4433          ; "D3"
                bne     dkn_x
                tst     -1,x
                beq     dkn_x
                lda     ,s
                ora     #$10
                sta     ,s
dkn_x           puls    a,x,pc
dk_n            fcb     0
dk_bit          fcb     0
dk_rw           fcb     0
dk_k            fcb     0
dk_sw           fcb     0
dk_blk          fcb     0
dk_buf          zmb     80              ; (kinds 4, 5: a row of the 1-bit
                                        ;   screen, out of its block)
dk_63           fcb     0               ; a 6309 (g_desk sets it)
dk_frc          fcb     0               ; turn rows whatever their hash
dk_rnd          fcb     1               ; the sweep's rounds
dk_hk           fcb     0
dk_hv           fdb     0               ; the row's hash
dk_end          equ     *
dk_tab          equ     dk_end          ; (the table: 512 bytes, after it in
                                        ;   the pages, made by g_desk)
                ifne    dk_mark-dk_beg-DK_MARK
                error   "dk_mark: not at DK_MARK"
                endc
                ifne    dk_beg+DK_MAG+12-dk_mark
                error   "DK_MAG"
                endc
                ifgt    dk_end-dk_beg+512-DK_PG*256
                error   "DK_PG: too few pages"
                endc
                ifgt    dk_end-dk_beg+32-DK_PGW*256
                error   "DK_PGW: too few pages"
                endc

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
v_vm            fcb     0               ; (DvBlit, DvSave, DvRestore) 1: VM
v_vh            fcb     0               ;   its handle
v_pit           fdb     0               ; DvBlit's source: bytes a line
v_rsv           zmb     12              ; the caller's r0-r5
v_v1s           zmb     4               ;   and v1
v_room          fdb     0               ; DvSave: the room, the bytes so far,
v_used          fdb     0
v_outp          fdb     0               ;   where (base memory)
v_vpos          fdb     0               ; a VM handle's place
v_obn           fcb     0               ; bytes in v_vbuf to write
v_serr          fcb     0               ; a VM write failed (v_serx: why)
v_serx          fdb     0
v_end           fdb     0
v_lst           fdb     0
v_frst          fcb     0
v_inp           fdb     0               ; DvRestore: where (base memory)
v_ibn           fcb     0               ;   v_vbuf's bytes read, used
v_ibi           fcb     0
v_rem           fdb     0               ;   the data's bytes left in VM
v_t             fcb     0
v_dkb           fcb     0               ; (g_desk) its blocks, its pages
v_dkx           fdb     0
v_dkh           fcb     0
v_dkk           fcb     0               ; the kind being put on
v_dkv           fcb     0               ; (the wide table: a white dot)
v_dkn           fcb     0
v_dkm           fcb     0
v_dkw           fdb     0
v_63            fcb     0               ; 1: a 6309 (v_cpu)
v_vbuf          zmb     ROWMAX          ; a VM line (DvBlit), the packed
                                        ;   data's 128 (DvSave, DvRestore)
v_prv           zmb     ROWMAX          ; the line above (DvSave)
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
