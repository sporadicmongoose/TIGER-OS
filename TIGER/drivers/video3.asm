; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; video3.asm - the Color Computer 3's video driver ("Video", the same calls
; as apps/video.asm; docs/drivers.md section 3). A first version
; (2026-12-19): the GUI stays as it is (256 x 192 through the GIME's
; Color Computer 2 mode), and every GIME graphics mode is offered as a
; full-screen mode, from 64 x 192 in 4 colours to 640 x 225 in 4 and
; 320 x 225 in 16. Nothing of the GUI shows in a full-screen mode; the
; program calls VidGUI to come back, and CLEAR+BREAK always does.
;
; It is a superset of the Color Computer 2's driver: the same settings,
; the same PMODE 0-3 full-screen modes, and on a Color Computer 2, a MOOH
; or a Dragon (mmuKind not 2) it offers only those, so one file can serve
; every machine.
;
; The GIME modes (VidFull A = $10-$24, B = the lines: 0 192, 1 200, 2 225):
;   2 colours  $10 128  $11 160  $12 256  $13 320  $14 512  $15 640
;   4 colours  $16 64   $17 80   $18 128  $19 160  $1A 256  $1B 320
;              $1C 512  $1D 640
;   16 colours $1E 40   $1F 64   $20 80   $21 128  $22 160  $23 256
;              $24 320
; (The GIME's 32 x 16-colour mode, 16 bytes a row, is left out: the GIME
; shows only half of each row's data in it. 1024 and 1280 dots in 2
; colours are past the visible line.) 200 lines are 199 on some GIMEs.
;
; Where the screen is: a mode of 6,144 bytes or less is shown from the GUI
; screen's own memory ($0400-$1BFF, as PMODE 0-3 are), and the program
; writes it there directly. A larger one gets whole 8K blocks of the
; Color Computer 3's RAM, next to each other (the GIME shows memory only
; from one start address on), taken from virtual memory's blocks (VM_SB,
; as the VM Manager takes them: System Info counts them as used) and
; given back by VidGUI. A program reaches them through the paging window
; ($2000-$3FFF) with VidMap. Either way the screen starts cleared (colour 0).
;
; VidFull for a GIME mode answers X = the mode's record (V3_*, below),
; which also holds VidMap's and VidPalette's addresses until those calls
; have places in the jump table.
;
; The palette: TIGER's 16 colours (RGB codes) for the mode, the GUI's own
; put back by VidGUI. VidPalette changes them while a GIME mode is on.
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

; a GIME mode's record (VidFull's X)
V3_MODE         equ     0               ; its number
V3_WIDTH        equ     1               ; (2) dots
V3_LINES        equ     3               ; (2)
V3_COLS         equ     5               ; colours: 2, 4 or 16
V3_BPR          equ     6               ; (2) bytes a row
V3_BYTES        equ     8               ; (2) the screen's size
V3_BLKS         equ     10              ; 8K blocks (0: at $0400, the GUI screen's)
V3_BLK0         equ     11              ; the first block
V3_MAP          equ     12              ; (2) VidMap's address
V3_PALC         equ     14              ; (2) VidPalette's address
V3_SIZE         equ     16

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
                fdb     v_palette,v_map ; (6, 7: VidPalette, VidMap, once the
                                        ;   Kernal has their stubs)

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
                bne     va_x
                tst     vidCfg+5
                beq     va_x
                lda     #8
                sta     vidCfg+2
va_x            andcc   #$FE
                rts

;----------------------------------------------------------------------
; VidModes: X = the modes: count, then each: its number (VidFull's A; $80
; and up: GUI modes), width (2), height, colours. A GIME mode is listed at
; 225 lines (VidFull's B chooses 192, 200 or 225). On a machine without
; the GIME, the Color Computer 2's five only.
v_modes         leax    v_mlist,pcr
                lda     #5
                ldb     mmuKind
                cmpb    #2
                bne     vm_n
                lda     #5+V3_COUNT
vm_n            sta     ,x
                andcc   #$FE
                rts
v_mlist         fcb     5
                fcb     $80
                fdb     256
                fcb     192,2           ; GUI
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
; the GIME's ($10-$24), in the order of v_gtab
                fcb     $10
                fdb     128
                fcb     225,2
                fcb     $11
                fdb     160
                fcb     225,2
                fcb     $12
                fdb     256
                fcb     225,2
                fcb     $13
                fdb     320
                fcb     225,2
                fcb     $14
                fdb     512
                fcb     225,2
                fcb     $15
                fdb     640
                fcb     225,2
                fcb     $16
                fdb     64
                fcb     225,4
                fcb     $17
                fdb     80
                fcb     225,4
                fcb     $18
                fdb     128
                fcb     225,4
                fcb     $19
                fdb     160
                fcb     225,4
                fcb     $1A
                fdb     256
                fcb     225,4
                fcb     $1B
                fdb     320
                fcb     225,4
                fcb     $1C
                fdb     512
                fcb     225,4
                fcb     $1D
                fdb     640
                fcb     225,4
                fcb     $1E
                fdb     40
                fcb     225,16
                fcb     $1F
                fdb     64
                fcb     225,16
                fcb     $20
                fdb     80
                fcb     225,16
                fcb     $21
                fdb     128
                fcb     225,16
                fcb     $22
                fdb     160
                fcb     225,16
                fcb     $23
                fdb     256
                fcb     225,16
                fcb     $24
                fdb     320
                fcb     225,16

; each GIME mode: its VRES without the lines (HRES << 2 | CRES), its bytes a
; row, its width, its colours
v_gtab          fcb     $00,16          ; 128 x 2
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
                fcb     $01,16          ; 64 x 4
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
                fcb     $06,20          ; 40 x 16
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
; the lines: VRES's LPF bits and the count, for B = 0, 1, 2
v_lpf           fcb     $00
                fdb     192
                fcb     $20
                fdb     200
                fcb     $60
                fdb     225

; TIGER's 16 colours (RGB codes: R1 G1 B1 R0 G0 B0): 0-3 the 640 screen's
; four (black, buff, light grey, orange), then white, red, green, blue,
; yellow, cyan, magenta, dark grey, brown, dark green, navy, sky blue
v_pal16         fcb     $00,$3E,$38,$26,$3F,$24,$12,$09
                fcb     $36,$1B,$2D,$07,$22,$02,$01,$0B

;----------------------------------------------------------------------
; VidFull: A = PMODE 0-3 (B = the colour set) or a GIME mode $10-$24 (B =
; the lines: 0 192, 1 200, 2 225): that mode, the GUI hidden. For a GIME
; mode X = its record (V3_*). Carry set, X = INV_PARAM: no such mode here;
; INSUFF_SPACE: not enough free blocks for its screen.
v_full          pshs    a               ; (a GIME mode on: VidGUI first)
                lda     vidFull
                cmpa    #V3_FIRST+1
                puls    a               ; (the flags: CMPA's)
                bhs     vf_bad
                cmpa    #3
                bls     vf_pm
                tst     vidFull         ; (a PMODE on: VidGUI first)
                bne     vf_bad
                pshs    a
                lda     mmuKind         ; a GIME?
                cmpa    #2
                puls    a
                bne     vf_bad
                cmpa    #V3_FIRST
                blo     vf_bad
                cmpa    #V3_FIRST+V3_COUNT
                bhs     vf_bad
                cmpb    #2
                bhi     vf_bad
                lbra    vf_gime
vf_bad          ldx     #INV_PARAM
                orcc    #$01
                rts

; PMODE 0-3: as the Color Computer 2's driver
vf_pm           pshs    a,b
                jsr     MouseOff
                lda     ,s
                inca
                sta     vidFull
                lda     ,s
                leax    v_vdg,pcr
                ldb     a,x
                tst     1,s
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
                puls    a,b
                andcc   #$FE
                rts
v_vdg           fcb     $B0,$C0,$D0,$E0
v_sam           fcb     3,4,5,6

; a GIME mode: A = its number, B = the lines' choice
vf_gime         leax    v_rec,pcr       ; its record
                sta     V3_MODE,x
                pshs    b
                suba    #V3_FIRST
                ldb     #5
                mul
                leau    v_gtab,pcr
                leau    d,u             ; U = its v_gtab entry
                ldd     2,u
                std     V3_WIDTH,x
                lda     4,u
                sta     V3_COLS,x
                clra
                ldb     1,u
                std     V3_BPR,x
                puls    b               ; the lines
                pshs    b
                lslb                    ; x 3
                addb    ,s+
                leay    v_lpf,pcr
                leay    b,y
                lda     ,u              ; VRES: LPF | HRES | CRES
                ora     ,y
                sta     v_vres,pcr
                ldd     1,y
                std     V3_LINES,x
                lda     V3_BPR+1,x      ; the screen's size: bytes a row x lines
                ldb     V3_LINES+1,x    ;   (lines < 256; bytes a row < 256)
                mul
                std     V3_BYTES,x
                leay    v_palette,pcr   ; (the two calls, for now)
                sty     V3_PALC,x
                leay    v_map,pcr
                sty     V3_MAP,x
                clr     V3_BLKS,x
                cmpd    #SCR_SIZE       ; small: the GUI screen's memory
                bls     vg_mem
                addd    #8191           ; the blocks: (bytes + 8191) / 8192
                lsra
                lsra
                lsra
                lsra
                lsra
                sta     V3_BLKS,x
                lbsr    v_take          ; free blocks next to each other
                bcc     vg_got
                ldx     #INSUFF_SPACE
                rts
vg_got          sta     V3_BLK0,x
vg_mem          pshs    x
                jsr     MouseOff
                ldx     ,s
                lda     V3_MODE,x
                inca
                sta     vidFull
                lda     win3            ; the window's own, for VidGUI
                sta     v_win,pcr
                lbsr    v_clear         ; the screen cleared
                ldx     ,s
                ldu     #GUI_VOFF+SCR_BASE/8 ; where the GIME shows it from
                tst     V3_BLKS,x
                beq     vg_v
                lda     V3_BLK0,x       ; block n: physical n x 8K: VOFF n x 1K
                lsla
                lsla
                clrb
                tfr     d,u
vg_v            pshs    cc
                orcc    #CC_I|CC_F
                ldx     #GIME_PAL       ; the GUI's palette kept
                leay    v_spal,pcr
                ldb     #16
vg_ps           lda     ,x+
                anda    #$3F
                sta     ,y+
                decb
                bne     vg_ps
                lda     #GIME_INIT0&$7F ; the GIME's own modes
                sta     GIME_INIT0R
                lda     #$80            ; graphics (50 Hz: bit 3)
                ldb     tickRate
                cmpb    #55
                bhs     vg_60
                ora     #$08
vg_60           sta     GIME_VMODE
                lda     v_vres,pcr
                sta     GIME_VRES
                clr     GIME_BRDR
                clr     GIME_VSC
                clr     GIME_HOFF
                stu     GIME_VOFF
                ldx     #GIME_PAL       ; TIGER's colours
                leay    v_pal16,pcr
                ldb     #16
vg_pl           lda     ,y+
                sta     ,x+
                decb
                bne     vg_pl
                puls    cc
                puls    x               ; X = the record
                andcc   #$FE
                rts

; v_take: X = the record (V3_BLKS wanted): A = the first of that many free
; blocks next to each other, now taken; carry set if there are none. Slot
; s of virtual memory is block moohB0 + s; slots are looked at from the top
; down (the VM Manager takes the lowest first).
v_take          pshs    x
                lda     V3_BLKS,x
                sta     v_need,pcr
                ldb     moohN
                subb    v_need,pcr
                bcs     vt_no
vt_l            stb     v_s,pcr         ; slots s .. s+need-1 free?
                lda     v_need,pcr
                sta     v_k,pcr
vt_t            lbsr    v_bit
                bita    ,x
                bne     vt_n
                incb
                dec     v_k,pcr
                bne     vt_t
                ldb     v_s,pcr         ; yes: taken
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
                puls    x
                andcc   #$FE
                rts
vt_n            ldb     v_s,pcr
                decb
                bpl     vt_l            ; (moohN is 56 at most)
vt_no           puls    x
                orcc    #$01
                rts
; v_give: X = the record: its blocks free again
v_give          lda     V3_BLKS,x
                beq     vgv_x
                sta     v_k,pcr
                ldb     V3_BLK0,x
                subb    moohB0
vgv_l           lbsr    v_bit
                coma
                anda    ,x
                sta     ,x
                incb
                dec     v_k,pcr
                bne     vgv_l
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

; v_clear: X = the record: its screen, every byte 0
v_clear         tst     V3_BLKS,x
                bne     vc_b
                ldu     #SCR_BASE
                ldy     #SCR_SIZE/2
                bra     vc_f
vc_b            lda     V3_BLKS,x
                sta     v_k,pcr
                lda     V3_BLK0,x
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
                lda     v_win,pcr
                sta     win3
                sta     WIN_TR
                rts
vc_f            ldd     #0
vc_fl           std     ,u++
                leay    -1,y
                bne     vc_fl
                rts

;----------------------------------------------------------------------
; VidMap: D = a byte's place in the screen (0 its first): Y = where it
; is now, X = how many bytes from there on are in the same 8K (to the
; window's end, or the screen's end). A GIME mode's screen in blocks is
; shown in the paging window ($2000-$3FFF) and stays there (win3) until
; the next VidMap or VidGUI: Kernal calls that use the window put it back.
; A mode in the GUI screen's memory: Y = $0400 + D. Carry set: no GIME
; mode on, or past the screen's end.
v_map           pshs    d
                lbsr    v_on            ; X = the record
                bcs     vmp_no
                ldd     ,s
                cmpd    V3_BYTES,x
                bhs     vmp_no
                tst     V3_BLKS,x
                bne     vmp_b
                ldd     V3_BYTES,x      ; in the GUI screen's memory
                subd    ,s
                pshs    d
                ldd     2,s
                addd    #SCR_BASE
                tfr     d,y
                puls    x
                leas    2,s
                andcc   #$FE
                rts
vmp_b           lda     ,s              ; its block: D / 8192
                lsra
                lsra
                lsra
                lsra
                lsra
                adda    V3_BLK0,x
                sta     win3
                sta     WIN_TR
                ldd     ,s
                anda    #$1F            ; its place in the window
                addd    #WIN_ADDR
                tfr     d,y
                ldd     V3_BYTES,x      ; bytes left in the screen
                subd    ,s
                pshs    d
                tfr     y,d             ; and in the window
                coma
                comb
                addd    #WIN_ADDR+$2000+1
                cmpd    ,s
                bls     vmp_w
                ldd     ,s
vmp_w           tfr     d,x
                leas    4,s
                andcc   #$FE
                rts
vmp_no          puls    d
                orcc    #$01
                rts

; VidPalette: A = a register (0-15), B = its colour (an RGB code, 0-63); or
; A = $FF and X = 16 colours. Only while a GIME mode is on (the GUI's own
; colours are VidGUI's to put back); carry set otherwise.
v_palette       pshs    d,x
                lbsr    v_on
                bcs     vpa_no
                lda     ,s
                cmpa    #$FF
                beq     vpa_all
                cmpa    #15
                bhi     vpa_no
                ldx     #GIME_PAL
                andb    #$3F
                stb     a,x
                bra     vpa_ok
vpa_all         ldx     2,s
                ldy     #GIME_PAL
                ldb     #16
vpa_l           lda     ,x+
                anda    #$3F
                sta     ,y+
                decb
                bne     vpa_l
vpa_ok          puls    d,x
                andcc   #$FE
                rts
vpa_no          puls    d,x
                orcc    #$01
                rts

; v_on: X = the record of the GIME mode on; carry set if none is
v_on            lda     vidFull
                cmpa    #V3_FIRST+1
                blo     von_no
                leax    v_rec,pcr
                andcc   #$FE
                rts
von_no          orcc    #$01
                rts

;----------------------------------------------------------------------
; A = the SAM's video mode (V2 V1 V0)
v_samv          ldx     #SAM_V0C
                ldb     #3
vs_l            lsra
                bcc     vs_c
                sta     1,x
                bra     vs_n
vs_c            sta     ,x
vs_n            leax    2,x
                decb
                bne     vs_l
                rts

; VidGUI: back to the GUI (PMODE 4, the screen from the back screen, the
; pointer back); nothing if not in a full-screen mode. From a GIME mode
; the GIME's Color Computer 2 mode, the GUI's palette, the window and the
; blocks are put back first.
v_gui           tst     vidFull
                beq     vg_x
                lbsr    v_on
                bcs     vg_pm
                pshs    cc
                orcc    #CC_I|CC_F
                lda     #GIME_INIT0     ; the Color Computer 2 mode
                sta     GIME_INIT0R
                clr     GIME_VMODE
                clr     GIME_VRES
                clr     GIME_VSC
                clr     GIME_HOFF
                ldd     #GUI_VOFF
                std     GIME_VOFF
                leay    v_spal,pcr      ; its palette
                ldx     #GIME_PAL
                ldb     #16
vgu_p           lda     ,y+
                sta     ,x+
                decb
                bne     vgu_p
                puls    cc
                lda     v_win,pcr       ; the window as it was
                sta     win3
                sta     WIN_TR
                leax    v_rec,pcr
                lbsr    v_give          ; the blocks back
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

v_rec           zmb     V3_SIZE         ; the GIME mode on
v_vres          fcb     0
v_win           fcb     0               ; win3 before the mode
v_spal          zmb     16              ; the GUI's palette
v_need          fcb     0
v_s             fcb     0
v_k             fcb     0
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
