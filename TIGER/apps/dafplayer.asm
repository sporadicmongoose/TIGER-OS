; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; dafplayer.asm - DAF Player (Daggorath Audio Format) Desk Accessory
;
; Real-time 3-voice wavetable + 1-channel pitched noise + ADSR + FX
; music player inspired by Dungeons of Daggorath's cycle-counted 6809
; digital audio synthesis on the CoCo 2/3 6-bit DAC ($FF20) and
; Orchestra-90 ($FF7A/B).
;
; Desk Accessory window (192x120, fits in TIGER's 3K save-under area):
;   - Channels T1-T3: 7 waveforms (Sine, Tri, Saw, Sqr, P25, P12, Org)
;     with 6-bit MUL ADSR envelopes & MOD-style FX.
;   - Channel NS: constant-time 1-bit pitched LFSR noise/percussion.
;   - 179 cycles/sample (~5,000 Hz CoCo 2, 2x CoCo 3) with 60 Hz live
;     VU/envelope meters, current-row tracker / bars view, and transport.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"

WX0             equ     32              ; 192x120 window (25 bytes x 120 = 3000B
WX1             equ     223             ;   <= 3K save-under area SV_AREA)
WY0             equ     36
WY1             equ     155
DAF_BUFSZ       equ     6144            ; max .DAF file size (6 KB)

; DAF Header Offsets
DAF_MAGIC       equ     0               ; "DAF1"
DAF_TITLE       equ     4               ; 24 bytes
DAF_COMP        equ     28              ; 24 bytes
DAF_NCH         equ     52
DAF_TEMPO       equ     53
DAF_SPEED       equ     54
DAF_NPATS       equ     55
DAF_LEN         equ     56
DAF_LOOP        equ     57
DAF_NINST       equ     58
DAF_ROWS        equ     59
DAF_ORDER       equ     60              ; 64 bytes
DAF_INSTS       equ     124             ; N * 8 bytes

; Instrument Offsets (8 bytes)
IN_WAVE         equ     0
IN_ATK          equ     1
IN_DEC          equ     2
IN_SUS          equ     3
IN_REL          equ     4
IN_VIBD         equ     5
IN_VIBS         equ     6
IN_FLAGS        equ     7

; Channel State Offsets (16 bytes each * 4)
CH_NOTE         equ     0
CH_BASE         equ     1
CH_INST         equ     2
CH_WAVE         equ     3
CH_ENV          equ     4               ; 0=OFF, 1=ATK, 2=DEC, 3=SUS, 4=REL
CH_ENV_ST       equ     CH_ENV
CH_VOL          equ     5               ; 0..63
CH_ATK          equ     6
CH_DEC          equ     7
CH_SUS          equ     8
CH_REL          equ     9
CH_FLAGS        equ     10
CH_FX           equ     11
CH_FXP          equ     12
CH_STEP         equ     13              ; 2 bytes (13..14)
CH_MUTE         equ     15
CH_SZ           equ     16

ENV_OFF         equ     0
ENV_ATK         equ     1
ENV_DEC         equ     2
ENV_SUS         equ     3
ENV_REL         equ     4

; Direct Page Synth Slots ($00..$1D, saved/restored around play_engine)
DP_P0           equ     $00
DP_S0           equ     $02
DP_W0           equ     $04
DP_V0           equ     $06
DP_P1           equ     $07
DP_S1           equ     $09
DP_W1           equ     $0B
DP_V1           equ     $0D
DP_P2           equ     $0E
DP_S2           equ     $10
DP_W2           equ     $12
DP_V2           equ     $14
DP_P3           equ     $15
DP_S3           equ     $17
DP_W3           equ     $19
DP_V3           equ     $1B
DP_ACC          equ     $1C
DP_ACC2         equ     $1D

; Layout Y coordinates (inside WY0=36..WY1=155)
HDR_Y           equ     WY0+15          ; 51
CH_Y            equ     WY0+37          ; 73 (4 rows * 9px = 36px)
TRK_Y           equ     WY0+75          ; 111 (20px tall)
BAR_Y           equ     WY0+98          ; 134
BTN_Y           equ     WY0+106         ; 142 (12px tall -> 153)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     daf_start
                fdb     ws_end-mod_end
mod_name        fcs     "DAF Player"

; Desk Accessory window bounds ("TW", bottom+1, top, left, right+1)
                fcc     "TW"
                fcb     WY1+1,WY0
                fdb     WX0,WX1+1

;----------------------------------------------------------------------
; Startup (Desk Accessory: draws window, sets vectors, returns to caller)
;----------------------------------------------------------------------
daf_start       jsr     UseSystemFont
                lbsr    ws_init
                lbsr    gen_waves
                lbsr    load_demo
                lbsr    draw_ui

                leax    daf_click,pcr
                stx     otherPressVec
                leax    daf_key,pcr
                stx     keyVector
                rts

ws_init         leax    ws_start,pcr
                ldd     #ws_end-ws_start
wsi_l           clr     ,x+
                subd    #1
                bne     wsi_l
                lda     #1
                sta     loop_on,pcr
                ; Detect Orchestra-90 (sndCfg == 2) vs CoCo DAC
                lda     sndCfg
                cmpa    #2
                bne     wsi_dac
                lda     #1
                sta     dac_mode,pcr
wsi_dac         rts

;----------------------------------------------------------------------
; gen_waves: generate 8 x 256-byte page-aligned waveforms in wav_raw
;   0: Sine (quarter-wave mirrored)  4: Pulse 25%
;   1: Triangle                      5: Pulse 12.5%
;   2: Sawtooth                      6: Organ (1st + 2nd + 3rd harmonic)
;   3: Square 50%                    7: LFSR Noise
;----------------------------------------------------------------------
gen_waves       leax    wav_raw,pcr
                tfr     x,d
                addd    #255
                clrb
                sta     wav_page,pcr    ; page-aligned base
                tfr     d,u             ; U = page 0 (Sine)

                ; Wave 0: Sine (using 64-entry quarter table, sequential ,u+)
                leay    sine_q,pcr
                clrb
gw_s0           lda     b,y
                adda    #128
                sta     ,u+
                incb
                cmpb    #64
                blo     gw_s0
gw_s1           lda     #127
                pshs    b
                suba    ,s+
                lda     a,y
                adda    #128
                sta     ,u+
                incb
                cmpb    #128
                blo     gw_s1
gw_s2           tfr     b,a
                suba    #128
                lda     a,y
                nega
                adda    #128
                sta     ,u+
                incb
                cmpb    #192
                blo     gw_s2
gw_s3           clra
                pshs    b
                suba    ,s+
                cmpa    #64
                blo     gw_s3b
                lda     #63
gw_s3b          lda     a,y
                nega
                adda    #128
                sta     ,u+
                incb
                bne     gw_s3

                ; Wave 1: Triangle (page + 1, U is already at page + 1!)
                clrb
gw_t0           tstb
                bmi     gw_td
                tfr     b,a
                lsla
                bra     gw_tsto
gw_td           lda     #255
                pshs    b
                suba    ,s+
                lsla
gw_tsto         sta     ,u+
                incb
                bne     gw_t0

                ; Wave 2: Sawtooth (page + 2)
                clrb
gw_saw          stb     ,u+
                incb
                bne     gw_saw

                ; Wave 3: Square 50% (page + 3)
                clrb
gw_sqr          lda     #230
                tstb
                bpl     gw_sq1
                lda     #25
gw_sq1          sta     ,u+
                incb
                bne     gw_sqr

                ; Wave 4: Pulse 25% (page + 4)
                clrb
gw_p25          lda     #230
                cmpb    #64
                blo     gw_p25s
                lda     #25
gw_p25s         sta     ,u+
                incb
                bne     gw_p25

                ; Wave 5: Pulse 12.5% (page + 5)
                clrb
gw_p12          lda     #230
                cmpb    #32
                blo     gw_p12s
                lda     #25
gw_p12s         sta     ,u+
                incb
                bne     gw_p12

                ; Wave 6: Organ (fundamental + 2nd + 3rd harmonic, page + 6)
                ; Note: Y = Sine page, use unsigned index via leay or 0..127 + 128..255!
                ; Since ,y+ is sequential for fundamental, and we only need phase*2 & phase*3:
                ; Even simpler: use 16-bit X = wav_page << 8 | idx!
                lda     wav_page,pcr
                pshs    a               ; ,s = sine_page
                clrb
gw_org          lda     ,s              ; sine_page
                tfr     d,y             ; Y = (sine_page << 8) | B
                lda     ,y              ; fundamental
                lsra
                pshs    a               ; +0 = 50%
                tfr     b,a
                lsla                    ; 2*B
                pshs    b
                tfr     a,b
                lda     2,s             ; sine_page
                tfr     d,y
                lda     ,y
                lsra
                lsra                    ; 25%
                adda    1,s
                sta     1,s
                puls    b
                tfr     b,a
                pshs    b
                adda    ,s
                adda    ,s              ; 3*B
                tfr     a,b
                lda     2,s             ; sine_page
                tfr     d,y
                lda     ,y
                lsra
                lsra                    ; 25%
                adda    1,s
                sta     ,u+
                puls    b
                leas    1,s
                incb
                bne     gw_org
                leas    1,s             ; pop sine_page

                ; Wave 7: 1-bit LFSR Noise ($00 or $FF, page + 7)
                ldx     #$ACE1          ; 16-bit Galois LFSR seed
gw_nse          tfr     x,d
                lsra
                rorb
                bcc     gw_ns1
                eora    #$B4
gw_ns1          tfr     d,x
                clra
                bitb    #1
                beq     gw_ns2
                lda     #$FF
gw_ns2          sta     ,u+
                tfr     u,d
                tstb
                bne     gw_nse
                rts

;----------------------------------------------------------------------
;----------------------------------------------------------------------
; Accessory Actions
;----------------------------------------------------------------------
act_quit        jmp     RstrAppl

act_open        leax    fname,pcr
                stx     <r5
                clr     <r7L            ; NOT_GEOS: plain .DAF files
                lda     #15
                sta     <r7H
                ldd     #0
                std     <r10
                leax    dlg_open,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OPEN
                bne     ao_x
                leax    fname,pcr
                stx     <r6
                jsr     FindFile
                bcs     ao_bad
                ldd     #DAF_BUFSZ
                std     <r2
                leax    song_buf,pcr
                stx     <r7
                jsr     ReadFile
                bcs     ao_bad
                leax    song_buf,pcr
                lbsr    parse_daf
                bcs     ao_bad
                lbsr    draw_ui
ao_x            rts
ao_bad          leax    dlg_bad,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_loop        lda     loop_on,pcr
                eora    #1
                sta     loop_on,pcr
                lbra    draw_header

;----------------------------------------------------------------------
; Song Loading & Parsing
;----------------------------------------------------------------------
load_demo       leax    demo_daf,pcr
                ; fall through to parse_daf

; X = song data in memory. Carry set if invalid.
parse_daf       lda     ,x
                cmpa    #'D'
                bne     pd_bad
                lda     1,x
                cmpa    #'A'
                bne     pd_bad
                lda     2,x
                cmpa    #'F'
                bne     pd_bad
                lda     3,x
                cmpa    #'1'
                bne     pd_bad
                stx     song_ptr,pcr
                lda     DAF_TEMPO,x
                sta     cur_tempo,pcr
                lda     DAF_SPEED,x
                sta     cur_speed,pcr
                lda     DAF_NPATS,x
                sta     num_pats,pcr
                lda     DAF_LEN,x
                sta     song_len,pcr
                lda     DAF_LOOP,x
                sta     loop_pos,pcr
                lda     DAF_NINST,x
                sta     num_inst,pcr
                lda     DAF_ROWS,x
                sta     rows_pat,pcr

                leay    DAF_INSTS,x
                sty     inst_base,pcr
                lda     num_inst,pcr
                ldb     #8
                mul
                leay    d,y
                sty     pat_base,pcr

                lbsr    stop_reset
                andcc   #$FE
                rts
pd_bad          orcc    #1
                rts

stop_reset      clr     cur_ord,pcr
                clr     cur_row,pcr
                clr     cur_tick,pcr
                clr     elap_min,pcr
                clr     elap_sec,pcr
                clr     sec_cnt,pcr
                ldx     song_ptr,pcr
                beq     sr_clrc
                lda     DAF_ORDER,x
                sta     cur_pat,pcr
                lda     DAF_SPEED,x
                sta     cur_speed,pcr
sr_clrc         leax    ch_state,pcr
                ldb     #4*CH_SZ
sr_l            clr     ,x+
                decb
                bne     sr_l
                rts

;----------------------------------------------------------------------
; GUI Drawing (when in MainLoop / paused)
;----------------------------------------------------------------------
draw_ui         jsr     TempHideMouse
                lda     #WY0
                sta     <r2L
                lda     #WY1
                sta     <r2H
                ldd     #WX0
                std     <r3
                ldd     #WX1
                std     <r4
                leax    s_wtitle,pcr    ; (0.674) a 0-ended title: mod_name
                UI      UI_WIN          ;   is fcs, and ran on into "TW"

                bsr     draw_header
                lbsr    draw_channels
                lbsr    draw_view
                lbsr    draw_transport
                rts

draw_header     jsr     TempHideMouse
                clra
                jsr     SetPattern
                lda     #HDR_Y
                sta     <r2L
                lda     #CH_Y-2
                sta     <r2H
                ldd     #WX0+2
                std     <r3
                ldd     #WX1-2
                std     <r4
                jsr     Rectangle

                ; Divider line under header
                lda     #1
                jsr     SetPattern
                lda     #CH_Y-2
                sta     <r2L
                sta     <r2H
                jsr     Rectangle

                ; Title
                ldx     song_ptr,pcr
                leax    DAF_TITLE,x
                stx     <r0
                ldd     #WX0+6
                std     <r11
                lda     #HDR_Y+8
                sta     <r1H
                jsr     PutString

                ; Status line: ORD 01/04 SPD 07 LOOP [DAC]
                ldd     #WX0+6
                std     <r11
                lda     #HDR_Y+18
                sta     <r1H
                leax    s_ord,pcr
                stx     <r0
                jsr     PutString
                lda     cur_ord,pcr
                inca
                lbsr    put_2d
                leax    s_slash,pcr
                stx     <r0
                jsr     PutString
                lda     song_len,pcr
                lbsr    put_2d

                leax    s_spd,pcr
                stx     <r0
                jsr     PutString
                lda     cur_speed,pcr
                lbsr    put_2d

                leax    s_loop_on,pcr
                tst     loop_on,pcr
                bne     dh_lp
                leax    s_loop_of,pcr
dh_lp           stx     <r0
                jsr     PutString

                leax    s_dac,pcr
                tst     dac_mode,pcr
                beq     dh_dev
                leax    s_o90,pcr
dh_dev          stx     <r0
                jsr     PutString
                rts

draw_channels   jsr     TempHideMouse
                clra
                jsr     SetPattern
                lda     #CH_Y
                sta     <r2L
                lda     #TRK_Y-2
                sta     <r2H
                ldd     #WX0+2
                std     <r3
                ldd     #WX1-2
                std     <r4
                jsr     Rectangle

                clrb
dc_l            pshs    b
                ; Y = CH_Y + B*9 + 7
                lda     #9
                mul
                addb    #CH_Y+7
                stb     <r1H
                ldd     #WX0+6
                std     <r11
                lda     ,s
                cmpa    #3
                beq     dc_ns
                adda    #'1'
                sta     ch_lbl+1,pcr
                leax    ch_lbl,pcr
                bra     dc_p
dc_ns           leax    ns_lbl,pcr
dc_p            stx     <r0
                jsr     PutString

                ; Frame for VU bar (x=63..184, 15 bytes = cols 8..22)
                lda     <r1H
                suba    #5
                sta     <r2L
                adda    #5
                sta     <r2H
                ldd     #63
                std     <r3
                ldd     #184
                std     <r4
                lda     #$FF
                jsr     FrameRectangle

                ; Mute indicator at x=189
                ldd     #189
                std     <r11
                leax    ch_state,pcr
                lda     ,s
                ldb     #CH_SZ
                mul
                leax    d,x
                tst     CH_MUTE,x
                beq     dc_act
                leax    s_mute,pcr
                bra     dc_ms
dc_act          leax    s_on,pcr
dc_ms           stx     <r0
                jsr     PutString

                puls    b
                incb
                cmpb    #4
                blo     dc_l
                rts

draw_view       jsr     TempHideMouse
                clra
                jsr     SetPattern
                lda     #TRK_Y
                sta     <r2L
                lda     #BAR_Y-2
                sta     <r2H
                ldd     #WX0+2
                std     <r3
                ldd     #WX1-2
                std     <r4
                jsr     Rectangle

                lda     #TRK_Y
                sta     <r2L
                lda     #BAR_Y-3
                sta     <r2H
                ldd     #WX0+6
                std     <r3
                ldd     #WX1-6
                std     <r4
                lda     #$FF
                jsr     FrameRectangle

                tst     view_mode,pcr
                bne     dv_bars
                lbsr    draw_rt_tracker
                rts
dv_bars         lbsr    draw_rt_bars
                rts

draw_transport  jsr     TempHideMouse
                clra
                jsr     SetPattern
                lda     #BAR_Y
                sta     <r2L
                lda     #WY1-1
                sta     <r2H
                ldd     #WX0+2
                std     <r3
                ldd     #WX1-2
                std     <r4
                jsr     Rectangle

                ; Progress bar frame (y=BAR_Y+1..BAR_Y+5, x=38..217)
                lda     #BAR_Y+1
                sta     <r2L
                lda     #BAR_Y+5
                sta     <r2H
                ldd     #WX0+6
                std     <r3
                ldd     #WX1-6
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                lbsr    draw_progress

                ; 5 Buttons at BTN_Y..BTN_Y+11 (33px wide, x=38, 73, 108, 143, 178)
                leax    btn_tbl,pcr
                ldb     #5
dt_bl           pshs    b,x
                ldd     0,x
                std     <r3
                addd    #33
                std     <r4
                lda     #BTN_Y
                sta     <r2L
                lda     #BTN_Y+11
                sta     <r2H
                lda     #$FF
                jsr     FrameRectangle
                ldx     1,s             ; (0.674) FrameRectangle changes X:
                ldd     0,x             ;   the labels were read from junk
                addd    #4
                std     <r11
                lda     #BTN_Y+9
                sta     <r1H
                ldd     2,x
                leay    mod_start,pcr
                leay    d,y
                sty     <r0
                jsr     PutString
                puls    b,x
                leax    4,x
                decb
                bne     dt_bl
                rts

;----------------------------------------------------------------------
; Mouse & Keyboard Handlers (when in MainLoop)
;----------------------------------------------------------------------
daf_click       lda     <mouseData
                bmi     dcl_x           ; release
                UI      UI_INCLOSE
                bcc     dcl_b
                jmp     RstrAppl
dcl_b           lda     <mouseYPos
                cmpa    #BTN_Y
                blo     dcl_ch
                cmpa    #BTN_Y+12
                bhi     dcl_x
                ; Check which button (x: 38..71, 73..106, 108..141, 143..176, 178..211)
                ldd     <mouseXPos
                cmpd    #WX0
                blo     dcl_x
                cmpd    #72
                lblo    do_play
                cmpd    #107
                blo     do_stop
                cmpd    #142
                blo     do_prev
                cmpd    #177
                blo     do_next
                cmpd    #WX1
                bhi     dcl_x
                lbra    act_open
dcl_ch          ; Click on channel row toggles mute
                cmpa    #CH_Y
                blo     dcl_x
                cmpa    #CH_Y+36
                bhs     dcl_x
                suba    #CH_Y
                clrb
dcl_div         cmpa    #9
                blo     dcl_m
                suba    #9
                incb
                bra     dcl_div
dcl_m           cmpb    #4
                bhs     dcl_x
                lbsr    toggle_mute
                lbsr    draw_channels
dcl_x           rts

do_stop         lbsr    stop_reset
                lbra    draw_ui

do_prev         lda     cur_ord,pcr
                beq     dp_r
                deca
                sta     cur_ord,pcr
dp_r            clr     cur_row,pcr
                clr     cur_tick,pcr
                ldx     song_ptr,pcr
                lda     cur_ord,pcr
                leax    DAF_ORDER,x
                lda     a,x
                sta     cur_pat,pcr
                lbsr    draw_header
                lbra    draw_view

do_next         lda     cur_ord,pcr
                inca
                cmpa    song_len,pcr
                blo     dn_s
                clra
dn_s            sta     cur_ord,pcr
                bra     dp_r

daf_key         lda     keyData
                cmpa    #' '
                beq     do_play
                cmpa    #'q'
                beq     dk_quit
                cmpa    #'Q'
                beq     dk_quit
                cmpa    #'s'
                beq     do_stop
                cmpa    #'S'
                beq     do_stop
                cmpa    #'l'
                beq     dk_loop
                cmpa    #'L'
                beq     dk_loop
                cmpa    #'v'
                beq     dk_view
                cmpa    #'V'
                beq     dk_view
                cmpa    #KEY_STOP
                beq     dk_quit
                cmpa    #'o'
                lbeq    act_open
                cmpa    #'O'
                lbeq    act_open
                cmpa    #'1'
                blo     dk_x
                cmpa    #'4'
                bhi     dk_x
                suba    #'1'
                tfr     a,b
                lbsr    toggle_mute
                lbra    draw_channels
dk_quit         jmp     RstrAppl
dk_loop         lbra    act_loop
dk_view         lda     view_mode,pcr
                eora    #1
                sta     view_mode,pcr
                lbra    draw_view
dk_x            rts

toggle_mute     leax    ch_state,pcr
                lda     #CH_SZ
                mul
                leax    d,x
                lda     CH_MUTE,x
                eora    #1
                sta     CH_MUTE,x
                rts

;----------------------------------------------------------------------
; do_play: Enter Real-Time Daggorath Synthesis Loop!
;----------------------------------------------------------------------
do_play         jsr     TempHideMouse
dpl_w           clr     PIA0_DB         ; (0.674) the key or button that
                lda     PIA0_DA         ;   started it let go first: Space
                coma                    ;   still held stopped the song at
                anda    #$7F            ;   once (the engine's own stop key)
                bne     dpl_w
                lda     #$FF
                sta     PIA0_DB
                lda     #1
                sta     playing,pcr
                lbsr    play_engine
                clr     playing,pcr
                lbsr    draw_ui
                rts

;----------------------------------------------------------------------
; play_engine: Real-time 4-channel cycle-counted wavetable synth
;   Saves DP $00..$1F on stack, disables IRQs, enables PIA sound mux,
;   runs 182-cycle sample loop, polls VSYNC for 60Hz sequencer + UI!
;----------------------------------------------------------------------
play_engine     pshs    cc
                ; Save DP $00..$1F (32 bytes)
                ldx     #$0000
                ldb     #16
pe_sav          ldy     ,x++
                pshs    y
                decb
                bne     pe_sav

                orcc    #CC_I|CC_F
                ; Clear DP synth state
                ldx     #$0000
                ldb     #32
pe_clr          clr     ,x+
                decb
                bne     pe_clr

                ; Init wave pointers high byte to wav_page
                lda     wav_page,pcr
                sta     <DP_W0
                sta     <DP_W1
                sta     <DP_W2
                sta     <DP_W3

                ; Compute samples per frame (83 NTSC, 100 PAL, x2 CoCo 3)
                ldb     #83
                lda     tickRate
                cmpa    #50
                bne     pe_r1
                ldb     #100
pe_r1           clra
                lda     mmuKind
                cmpa    #2
                bne     pe_r2
                lslb
                rola
pe_r2           std     sf_e,pcr
                ldd     #0
                std     frame_cnt,pcr

                ; Setup PIA sound mux & enable
                lbsr    pia_snd_on
                lda     PIA0_DB         ; clear stale VSYNC flag
                clr     key_prev,pcr
                lbsr    sync_dp_voices
                ldx     #0

                tst     dac_mode,pcr
                lbne    o90_loop

; --- CoCo 2/3 6-bit DAC Inner Loop (179 cycles/sample = 4999 Hz) ---
;   Ch0-Ch2: 256-byte wavetable + MUL volume; Ch3: 1-bit pitched LFSR noise
dac_loop        ldd     <DP_P0
                addd    <DP_S0
                std     <DP_P0
                sta     <DP_W0+1
                ldy     <DP_W0
                lda     ,y
                ldb     <DP_V0
                mul
                sta     <DP_ACC

                ldd     <DP_P1
                addd    <DP_S1
                std     <DP_P1
                sta     <DP_W1+1
                ldy     <DP_W1
                lda     ,y
                ldb     <DP_V1
                mul
                adda    <DP_ACC
                sta     <DP_ACC

                ldd     <DP_P2
                addd    <DP_S2
                std     <DP_P2
                sta     <DP_W2+1
                ldy     <DP_W2
                lda     ,y
                ldb     <DP_V2
                mul
                adda    <DP_ACC
                sta     <DP_ACC

                ldd     <DP_P3
                addd    <DP_S3
                std     <DP_P3
                sta     <DP_W3+1
                ldy     <DP_W3
                lda     ,y
                anda    <DP_V3
                adda    <DP_ACC

                anda    #$FC
                sta     PIA1_DA
                leax    1,x
                lda     PIA0_CB
                bpl     dac_loop

                lbsr    vsync_tick
                bcc     dac_loop
                clr     PIA1_DA
                bra     pe_exit

; --- Orchestra-90 Stereo 8-bit DAC Loop (Ch0+2 Left, Ch1+Noise Right) ---
o90_loop        ldd     <DP_P0
                addd    <DP_S0
                std     <DP_P0
                sta     <DP_W0+1
                ldy     <DP_W0
                lda     ,y
                ldb     <DP_V0
                mul
                sta     <DP_ACC

                ldd     <DP_P2
                addd    <DP_S2
                std     <DP_P2
                sta     <DP_W2+1
                ldy     <DP_W2
                lda     ,y
                ldb     <DP_V2
                mul
                adda    <DP_ACC
                lsla
                sta     $FF7A           ; Left DAC

                ldd     <DP_P1
                addd    <DP_S1
                std     <DP_P1
                sta     <DP_W1+1
                ldy     <DP_W1
                lda     ,y
                ldb     <DP_V1
                mul
                sta     <DP_ACC2

                ldd     <DP_P3
                addd    <DP_S3
                std     <DP_P3
                sta     <DP_W3+1
                ldy     <DP_W3
                lda     ,y
                anda    <DP_V3
                adda    <DP_ACC2
                lsla
                sta     $FF7B           ; Right DAC

                leax    1,x
                lda     PIA0_CB
                bpl     o90_loop

                lbsr    vsync_tick
                bcc     o90_loop
                clr     $FF7A
                clr     $FF7B

pe_exit         bsr     pia_snd_off
                ; Restore DP $00..$1F (pushed forward, pop backward!)
                ldx     #$0020
                ldb     #16
pe_res          puls    y
                sty     ,--x
                decb
                bne     pe_res

                ldd     frame_cnt,pcr
                jsr     AddTicks
                puls    cc,pc

; PIA sound mux & enable
pia_snd_on      lda     PIA0_CA
                anda    #$F7
                sta     PIA0_CA
                lda     PIA0_CB
                anda    #$F7
                tst     dac_mode,pcr
                beq     pso_1
                ora     #$08            ; O90 on cartridge mux
pso_1           sta     PIA0_CB
                lda     PIA1_CB
                ora     #$08            ; sound enable ON
                sta     PIA1_CB
                rts

pia_snd_off     lda     PIA1_CB
                anda    #$F7            ; sound enable OFF
                sta     PIA1_CB
                lda     PIA0_CB
                anda    #$F7
                sta     PIA0_CB
                rts

;----------------------------------------------------------------------
; vsync_tick: 60 Hz frame handler inside play_engine
;   1. Clear VSYNC & count frame
;   2. Phase-compensate oscillators for missed samples
;   3. Step sequencer & ADSR envelopes
;   4. Update real-time VU meters & tracker/bars every 2nd frame
;   5. Scan keyboard for Play/Pause/Stop/Mute/Speed/Seek/View/Quit
;   Returns Carry set to exit play_engine.
;----------------------------------------------------------------------
vsync_tick      lda     PIA0_DB         ; clear VSYNC flag
                ldd     frame_cnt,pcr
                addd    #1
                std     frame_cnt,pcr

                ; Phase compensation: missed = sf_e - X
                stx     sf_d,pcr
                ldd     sf_e,pcr
                subd    sf_d,pcr
                ble     vt_seq
                tsta
                beq     vt_c1
                ldb     #255
vt_c1           stb     sf_d,pcr
                ; Advance all 4 DP phases by B * step
                ldy     #DP_P0
                lda     #4
vt_cl           pshs    a
                lda     3,y             ; step_lo
                ldb     sf_d,pcr
                mul
                addd    ,y
                std     ,y
                lda     2,y             ; step_hi
                ldb     sf_d,pcr
                mul
                addb    ,y
                stb     ,y
                leay    7,y
                puls    a
                deca
                bne     vt_cl

vt_seq          ; Elapsed seconds counter
                lda     sec_cnt,pcr
                inca
                cmpa    tickRate
                blo     vt_sc
                clra
                ldb     elap_sec,pcr
                incb
                cmpb    #60
                blo     vt_ss
                clrb
                inc     elap_min,pcr
vt_ss           stb     elap_sec,pcr
vt_sc           sta     sec_cnt,pcr

                lbsr    seq_tick
                bcs     vt_stop
                lbsr    sync_dp_voices

                ; Draw real-time visualizers (alternate frames to save cycles)
                lda     frame_cnt+1,pcr
                bita    #1
                bne     vt_trk
                lbsr    draw_rt_meters
                bra     vt_kbd
vt_trk          tst     view_mode,pcr
                bne     vt_bars
                lbsr    draw_rt_tracker
                bra     vt_kbd
vt_bars         lbsr    draw_rt_bars

vt_kbd          lbsr    scan_keys_rt
                bcs     vt_stop
                ldx     #0
                andcc   #$FE
                rts
vt_stop         orcc    #1
                rts

;----------------------------------------------------------------------
; seq_tick: advance DAF pattern/row/tick & ADSR envelopes
;----------------------------------------------------------------------
seq_tick        lda     cur_tick,pcr
                bne     sq_env
                ; Row 0 tick: trigger notes for current row!
                lbsr    trigger_row
sq_env          lbsr    env_tick
                lda     cur_tick,pcr
                inca
                cmpa    cur_speed,pcr
                blo     sq_kt
                clra
                sta     cur_tick,pcr
                ; Advance row
                lda     cur_row,pcr
                inca
                cmpa    rows_pat,pcr
                blo     sq_kr
                clra
                sta     cur_row,pcr
                ; Advance order
                lda     cur_ord,pcr
                inca
                cmpa    song_len,pcr
                blo     sq_ko
                tst     loop_on,pcr
                beq     sq_end
                lda     loop_pos,pcr
                cmpa    #$FF
                beq     sq_end
sq_ko           sta     cur_ord,pcr
                ldx     song_ptr,pcr
                leax    DAF_ORDER,x
                lda     a,x
                sta     cur_pat,pcr
                andcc   #$FE
                rts
sq_kr           sta     cur_row,pcr
                andcc   #$FE
                rts
sq_kt           sta     cur_tick,pcr
                andcc   #$FE
                rts
sq_end          lbsr    stop_reset
                orcc    #1
                rts

; Trigger all 4 channels at (cur_pat, cur_row)
trigger_row     ldx     pat_base,pcr
                lda     cur_pat,pcr
                ldb     rows_pat,pcr
                mul                     ; D = pat * rows
                addb    cur_row,pcr
                adca    #0
                ; Multiply by 12 (4 ch * 3 bytes) = D*4 + D*8
                lslb
                rola
                lslb
                rola                    ; D*4
                pshs    d
                lslb
                rola                    ; D*8
                addd    ,s++            ; D*12
                leax    d,x             ; X = row cell 0

                clrb
tr_ch           pshs    b,x
                leay    ch_state,pcr
                lda     #CH_SZ
                mul
                leay    d,y             ; Y = ch_state[ch]

                lda     0,x             ; note
                ldb     1,x             ; (inst<<4) | fx
                pshs    a,b
                andb    #$0F
                stb     CH_FX,y
                lda     2,x
                sta     CH_FXP,y
                puls    a,b

                ; Load instrument if inst != 0
                lsrb
                lsrb
                lsrb
                lsrb
                beq     tr_note
                stb     CH_INST,y
                decb
                cmpb    num_inst,pcr
                bhs     tr_note
                pshs    a
                lda     #8
                mul
                ldu     inst_base,pcr
                leau    d,u
                lda     IN_WAVE,u
                sta     CH_WAVE,y
                lda     IN_ATK,u
                sta     CH_ATK,y
                lda     IN_DEC,u
                sta     CH_DEC,y
                lda     IN_SUS,u
                sta     CH_SUS,y
                lda     IN_REL,u
                sta     CH_REL,y
                lda     IN_FLAGS,u
                sta     CH_FLAGS,y
                puls    a

tr_note         tsta
                beq     tr_fx_only
                cmpa    #$FE
                beq     tr_off
                cmpa    #73
                bhs     tr_fx_only
                sta     CH_NOTE,y
                sta     CH_BASE,y
                lda     #ENV_ATK
                sta     CH_ENV_ST,y
                clr     CH_VOL,y
                bsr     note_to_step
                std     CH_STEP,y
                bra     tr_fx_only

tr_off          lda     #ENV_REL
                sta     CH_ENV_ST,y
                bra     tr_fx_only

tr_fx_only      ; Handle immediate row effects (C=vol, F=speed)
                lda     CH_FX,y
                cmpa    #$0C
                bne     tr_f1
                lda     CH_FXP,y
                cmpa    #64
                blo     tr_cv
                lda     #63
tr_cv           sta     CH_VOL,y
                bra     tr_next
tr_f1           cmpa    #$0F
                bne     tr_next
                lda     CH_FXP,y
                beq     tr_next
                cmpa    #32
                bhs     tr_next
                sta     cur_speed,pcr

tr_next         puls    b,x
                leax    3,x
                incb
                cmpb    #4
                lblo    tr_ch
                rts

; A = note (1..72) -> D = 16-bit step (halved on CoCo 3)
note_to_step    pshs    x
                deca
                lsla
                leax    note_steps,pcr
                ldd     a,x
                pshs    d
                lda     mmuKind
                cmpa    #2
                puls    d
                bne     nts_x
                lsra
                rorb
nts_x           puls    x,pc

; env_tick: step ADSR envelopes & arpeggio/drum sweep on all 4 channels
env_tick        inc     arp_phase,pcr
                lda     arp_phase,pcr
                cmpa    #3
                blo     et_0
                clr     arp_phase,pcr
et_0            leay    ch_state,pcr
                ldb     #4
et_l            pshs    b
                lda     CH_ENV_ST,y
                lbeq    et_next
                cmpa    #ENV_ATK
                beq     et_atk
                cmpa    #ENV_DEC
                beq     et_dec
                cmpa    #ENV_REL
                beq     et_rel
                bra     et_fx           ; ENV_SUS

et_atk          lda     CH_VOL,y
                adda    CH_ATK,y
                cmpa    #63
                blo     et_as
                lda     #63
                sta     CH_VOL,y
                lda     #ENV_DEC
                sta     CH_ENV_ST,y
                bra     et_fx
et_as           sta     CH_VOL,y
                bra     et_fx

et_dec          lda     CH_VOL,y
                suba    CH_DEC,y
                bls     et_ds
                cmpa    CH_SUS,y
                bhi     et_ds2
et_ds           lda     CH_SUS,y
                sta     CH_VOL,y
                lda     #ENV_SUS
                sta     CH_ENV_ST,y
                bra     et_fx
et_ds2          sta     CH_VOL,y
                bra     et_fx

et_rel          lda     CH_VOL,y
                suba    CH_REL,y
                bhi     et_rs
                clr     CH_VOL,y
                clr     CH_ENV_ST,y
                bra     et_next
et_rs           sta     CH_VOL,y

et_fx           ; Drum pitch sweep down (flags bit 0)
                lda     CH_FLAGS,y
                bita    #1
                beq     et_arp
                ldd     CH_STEP,y
                lsra
                rorb
                lsra
                rorb                    ; -25% per tick
                pshs    d
                ldd     CH_STEP,y
                subd    ,s++
                std     CH_STEP,y

et_arp          ; Arpeggio (fx == 0 && fxp != 0)
                lda     CH_FX,y
                bne     et_sl
                lda     CH_FXP,y
                beq     et_next
                ldb     arp_phase,pcr
                beq     et_a0
                cmpb    #1
                beq     et_a1
                anda    #$0F            ; phase 2: low nibble
                bra     et_an
et_a1           lsra                    ; phase 1: high nibble
                lsra
                lsra
                lsra
                bra     et_an
et_a0           clra                    ; phase 0: base note
et_an           adda    CH_BASE,y
                cmpa    #72
                bls     et_as2
                lda     #72
et_as2          lbsr    note_to_step
                std     CH_STEP,y
                bra     et_next

et_sl           cmpa    #1              ; Slide up
                bne     et_sd
                ldb     CH_FXP,y
                clra
                lslb
                rola
                lslb
                rola
                addd    CH_STEP,y
                std     CH_STEP,y
                bra     et_next
et_sd           cmpa    #2              ; Slide down
                bne     et_next
                ldb     CH_FXP,y
                clra
                lslb
                rola
                lslb
                rola
                pshs    d
                ldd     CH_STEP,y
                subd    ,s++
                bpl     et_sd2
                ldd     #0
et_sd2          std     CH_STEP,y

et_next         leay    CH_SZ,y
                puls    b
                decb
                lbne    et_l
                rts

; Copy ch_state[0..3] into Direct Page DP_S0..DP_V3
sync_dp_voices  leax    ch_state,pcr
                ldy     #DP_P0
                ldb     #4
sdv_l           pshs    b
                lda     CH_MUTE,x
                bne     sdv_mut
                lda     CH_ENV_ST,x
                beq     sdv_mut
                lda     CH_VOL,x
                sta     6,y             ; DP_Vx
                ldd     CH_STEP,x
                std     2,y             ; DP_Sx
                lda     CH_WAVE,x
                anda    #7
                adda    wav_page,pcr
                sta     4,y             ; DP_Wx high byte
                bra     sdv_nx
sdv_mut         clr     6,y             ; vol = 0
                ldd     #0
                std     2,y
sdv_nx          leax    CH_SZ,x
                leay    7,y
                puls    b
                decb
                bne     sdv_l
                rts

;----------------------------------------------------------------------
; Fast Direct Screen Visualizers (inside WX0=32..WX1=223, WY0=36..WY1=155)
;----------------------------------------------------------------------
; draw_rt_meters: 4 live VU bars at x=64..183 (byte cols 8..22, 15 bytes = 120px)
;   Y = CH_Y + ch*9 + 3 (4 rows tall)
draw_rt_meters  leax    ch_state,pcr
                clrb
drm_l           pshs    b,x
                lda     #9
                mul
                addb    #CH_Y+3
                lda     #32
                mul
                addd    #SCREEN+8       ; byte col 8 (x=64)
                tfr     d,u
                lda     CH_VOL,x
                tst     CH_MUTE,x
                beq     drm_v
                clra
drm_v           lsra
                lsra                    ; 0..15
                pshs    a               ; ,s = fill (0..15)
                ldy     #4              ; 4 pixel rows
drm_y2          pshs    u
                ldb     #15
                lda     2,s             ; fill
drm_x2          tsta
                beq     drm_z
                deca
                pshs    a
                lda     #$FF
                sta     ,u+
                puls    a
                bra     drm_nx2
drm_z           clr     ,u+
drm_nx2         decb
                bne     drm_x2
                puls    u
                leau    32,u
                leay    -1,y
                bne     drm_y2
                puls    a
                puls    b,x
                leax    CH_SZ,x
                incb
                cmpb    #4
                blo     drm_l
                rts

; draw_rt_tracker: draw 2-row tracker window inside TRK_Y+2..TRK_Y+18
;   Rows: cur_row (inverted), cur_row+1 (normal), cols 6, 11, 16, 21
draw_rt_tracker
                ldy     #0              ; row offset 0..1
drt_rl          pshs    y
                tfr     y,d
                addb    cur_row,pcr
                cmpb    rows_pat,pcr
                lbhs    drt_blank
                ; Compute screen Y = TRK_Y + 2 + idx*8
                lda     1,s             ; idx 0..1
                pshs    b
                ldb     #8
                mul
                addb    #TRK_Y+2
                lda     #32
                mul
                addd    #SCREEN+5       ; byte col 5 (x=40)
                tfr     d,u             ; U = screen ptr
                puls    b               ; B = pattern row
                ; Compute pattern data ptr: pat_base + (cur_pat*rows_pat + B)*12
                pshs    b
                lda     cur_pat,pcr
                ldb     rows_pat,pcr
                mul
                addb    ,s+
                adca    #0
                lslb
                rola
                lslb
                rola
                pshs    d
                lslb
                rola
                addd    ,s++
                ldx     pat_base,pcr
                leax    d,x             ; X = 4 cells (12 bytes)

                ; Invert flag: $FF if idx == 0 (current row), else $00
                lda     1,s
                beq     drt_inv
                clra
                bra     drt_drw
drt_inv         lda     #$FF
drt_drw         sta     rt_inv,pcr

                ; Draw 4 channels: col offsets 1, 6, 11, 16 (5 bytes per ch)
                clrb
drt_ch          pshs    b,u
                lda     #5
                mul
                addb    #1
                leau    b,u
                lda     0,x             ; note
                beq     drt_dash
                cmpa    #$FE
                beq     drt_off
                deca
                clrb
drt_dm          cmpa    #12
                blo     drt_dm2
                suba    #12
                incb
                bra     drt_dm
drt_dm2         addb    #'1'
                pshs    b               ; octave char
                lsla
                leay    note_chars,pcr
                leay    a,y
                lda     ,y
                ldb     rt_inv,pcr
                lbsr    blit_char4
                leau    1,u
                lda     1,y
                ldb     rt_inv,pcr
                lbsr    blit_char4
                leau    1,u
                puls    a               ; octave char
                ldb     rt_inv,pcr
                lbsr    blit_char4
                bra     drt_cnx

drt_dash        lda     #'-'
                ldb     rt_inv,pcr
                lbsr    blit_char4
                leau    1,u
                lda     #'-'
                ldb     rt_inv,pcr
                lbsr    blit_char4
                leau    1,u
                lda     #'-'
                ldb     rt_inv,pcr
                lbsr    blit_char4
                bra     drt_cnx

drt_off         lda     #'='
                ldb     rt_inv,pcr
                lbsr    blit_char4
                leau    1,u
                lda     #'='
                ldb     rt_inv,pcr
                lbsr    blit_char4
                leau    1,u
                lda     #'='
                ldb     rt_inv,pcr
                lbsr    blit_char4

drt_cnx         puls    b,u
                leax    3,x
                incb
                cmpb    #4
                lblo    drt_ch
                bra     drt_nxt

drt_blank       lda     1,s
                ldb     #8
                mul
                addb    #TRK_Y+2
                lda     #32
                mul
                addd    #SCREEN+5
                tfr     d,u
                ldb     #6
drt_bl1         pshs    b,u
                ldb     #22
drt_bl2         clr     ,u+
                decb
                bne     drt_bl2
                puls    b,u
                leau    32,u
                decb
                bne     drt_bl1

drt_nxt         puls    y
                leay    1,y
                cmpy    #2
                lblo    drt_rl
                rts

; draw_rt_bars: 4 vertical spectrum/envelope bars inside TRK_Y+2..TRK_Y+17 (16 rows)
draw_rt_bars    leax    ch_state,pcr
                clrb
drb_l           pshs    b,x
                ; Top-left screen addr = SCREEN + (TRK_Y+2)*32 + (6 + ch*5)
                lda     #5
                mul
                addb    #6
                clra
                addd    #SCREEN+(TRK_Y+2)*32
                tfr     d,u             ; U = top row of 16-row bar
                ; Height = CH_VOL >> 2 (0..15)
                lda     CH_VOL,x
                tst     CH_MUTE,x
                beq     drb_v
                clra
drb_v           lsra
                lsra                    ; 0..15
                ldb     #16
                pshs    a               ; ,s = vol
drb_r           decb
                cmpb    ,s              ; B < vol?
                blo     drb_on
                clra
                bra     drb_st
drb_on          lda     #$FF
drb_st          sta     0,u
                sta     1,u
                sta     2,u
                leau    32,u
                tstb
                bne     drb_r
                puls    a
                puls    b,x
                leax    CH_SZ,x
                incb
                cmpb    #4
                blo     drb_l
                rts

; blit_char4: A = ASCII char, B = inv ($00 or $FF), U = top-left screen byte
;   Draws a 6-row tall 1-byte wide glyph from mini_font (uppercase/digits/symbols)
blit_char4      pshs    a,b,x,y,u
                ; Map A to mini_font index
                leax    mf_chars,pcr
                clrb
bc_find         tst     ,x
                beq     bc_sp
                cmpa    ,x+
                beq     bc_got
                incb
                bra     bc_find
bc_sp           clrb
bc_got          lda     #6
                mul
                leax    mf_data,pcr
                leax    d,x
                ldb     #6
bc_row          lda     ,x+
                eora    1,s             ; inv mask (B pushed at +1)
                sta     ,u
                leau    32,u
                decb
                bne     bc_row
                puls    a,b,x,y,u,pc

;----------------------------------------------------------------------
; scan_keys_rt: fast direct PIA0 keyboard scan during playback
;   Carry set = pause/stop/quit requested
;----------------------------------------------------------------------
scan_keys_rt    clr     PIA0_DB
                lda     PIA0_DA
                coma
                anda    #$7F
                bne     skr_chk
                lda     #$FF
                sta     PIA0_DB
                clr     key_prev,pcr
                andcc   #$FE
                rts
skr_chk         ; Check Space (col 7, row 3) or Q (col 1, row 2) or Break (col 2, row 6)
                lda     #$7F            ; col 7
                sta     PIA0_DB
                lda     PIA0_DA
                bita    #$08            ; row 3 = Space
                beq     skr_hit
                lda     #$FD            ; col 1
                sta     PIA0_DB
                lda     PIA0_DA
                bita    #$04            ; row 2 = Q
                beq     skr_hit
                lda     #$FB            ; col 2
                sta     PIA0_DB
                lda     PIA0_DA
                bita    #$40            ; row 6 = Break
                beq     skr_hit
                ; Check 1..4 (row 4, cols 1..4)
                lda     #$FD            ; col 1 = '1'
                sta     PIA0_DB
                lda     PIA0_DA
                bita    #$10
                bne     skr_2
                ldb     #0
                bra     skr_mut
skr_2           lda     #$FB            ; col 2 = '2'
                sta     PIA0_DB
                lda     PIA0_DA
                bita    #$10
                bne     skr_3
                ldb     #1
                bra     skr_mut
skr_3           lda     #$F7            ; col 3 = '3'
                sta     PIA0_DB
                lda     PIA0_DA
                bita    #$10
                bne     skr_4
                ldb     #2
                bra     skr_mut
skr_4           lda     #$EF            ; col 4 = '4'
                sta     PIA0_DB
                lda     PIA0_DA
                bita    #$10
                bne     skr_none
                ldb     #3
skr_mut         lda     #$FF
                sta     PIA0_DB
                tst     key_prev,pcr
                bne     skr_none2
                inc     key_prev,pcr
                lbsr    toggle_mute
                andcc   #$FE
                rts
skr_hit         lda     #$FF
                sta     PIA0_DB
                tst     key_prev,pcr
                bne     skr_none2
                inc     key_prev,pcr
                orcc    #1
                rts
skr_none        lda     #$FF
                sta     PIA0_DB
skr_none2       andcc   #$FE
                rts

;----------------------------------------------------------------------
; Helpers (draw_progress, put_2d)
;----------------------------------------------------------------------
draw_progress   lda     #1
                jsr     SetPattern
                lda     #BAR_Y+2
                sta     <r2L
                lda     #BAR_Y+4
                sta     <r2H
                ldd     #WX0+7
                std     <r3
                ; width = (cur_ord * 176) / song_len
                lda     cur_ord,pcr
                ldb     #176
                mul
                ldb     song_len,pcr
                beq     dp_x
                pshs    b
                clra
                ldx     #0
dp_div          subb    ,s
                sbca    #0
                bcs     dp_dd
                leax    1,x
                bra     dp_div
dp_dd           puls    b
                tfr     x,d
                addd    #WX0+8
                cmpd    #WX1-7
                bls     dp_s
                ldd     #WX1-7
dp_s            std     <r4
                jsr     Rectangle
dp_x            rts

put_2d          pshs    a
                clrb
p2_l            cmpa    #10
                blo     p2_d
                suba    #10
                incb
                bra     p2_l
p2_d            addb    #'0'
                stb     num_buf,pcr
                adda    #'0'
                sta     num_buf+1,pcr
                clr     num_buf+2,pcr
                leax    num_buf,pcr
                stx     <r0
                jsr     PutString
                puls    a,pc

;----------------------------------------------------------------------
; Dialogs & Strings
;----------------------------------------------------------------------
dlg_about       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_ab1
                fcb     DBTXTSTR,16,34
                fdb     s_ab2
                fcb     DBTXTSTR,16,48
                fdb     s_ab3
                fcb     OK,16,70
                fcb     0

dlg_open        fcb     DEF_DB_POS|1
                fcb     DBGETFILES,4,4
                fcb     OPEN,17,8
                fcb     CANCEL,17,40
                fcb     0

dlg_bad         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_bad1
                fcb     DBTXTSTR,16,38
                fdb     s_bad2
                fcb     OK,16,70
                fcb     0

s_ab1           fcn     "DAF Player 1.0 for TIGER"
s_ab2           fcn     "4-ch Daggorath Wavetable Synth"
s_ab3           fcn     "Keys: Space=Play 1-4=Mute Q=Quit"
s_bad1          fcn     "Not a valid .DAF song file."
s_bad2          fcn     "Use tools/mkdaf.py to create."
s_ord           fcn     "ORD "
s_slash         fcn     "/"
s_spd           fcn     " SPD "
s_loop_on       fcn     " LP"
s_loop_of       fcn     " 1X"
s_dac           fcn     " DAC"
s_o90           fcn     " O90"
s_mute          fcn     "MT"
s_on            fcn     "ON"
ch_lbl          fcn     "T1:"
ns_lbl          fcn     "NS:"

btn_tbl         fdb     38,s_bplay-mod_start
                fdb     73,s_bstop-mod_start
                fdb     108,s_bprev-mod_start
                fdb     143,s_bnext-mod_start
                fdb     178,s_bopen-mod_start

s_wtitle        fcn     "DAF Player"
s_bplay         fcn     "Play"
s_bstop         fcn     "Stop"
s_bprev         fcn     "Prev"
s_bnext         fcn     "Next"
s_bopen         fcn     "Open"

note_chars      fcc     "C-C#D-D#E-F-F#G-G#A-A#B-"

;----------------------------------------------------------------------
; 4x6 Mini-Font for Real-Time Tracker (uppercase, digits, -, #, =)
;----------------------------------------------------------------------
mf_chars        fcc     " -CDEFGAB#0123456="
                fcb     0
mf_data         fcb     $00,$00,$00,$00,$00,$00 ; ' '
                fcb     $00,$00,$3C,$00,$00,$00 ; '-'
                fcb     $1C,$22,$20,$20,$22,$1C ; 'C'
                fcb     $38,$24,$22,$22,$24,$38 ; 'D'
                fcb     $3E,$20,$3C,$20,$20,$3E ; 'E'
                fcb     $3E,$20,$3C,$20,$20,$20 ; 'F'
                fcb     $1E,$20,$26,$22,$22,$1E ; 'G'
                fcb     $1C,$22,$3E,$22,$22,$22 ; 'A'
                fcb     $3C,$22,$3C,$22,$22,$3C ; 'B'
                fcb     $14,$3E,$14,$3E,$14,$00 ; '#'
                fcb     $1C,$22,$22,$22,$22,$1C ; '0'
                fcb     $08,$18,$08,$08,$08,$1C ; '1'
                fcb     $1C,$22,$04,$08,$10,$3E ; '2'
                fcb     $3C,$02,$1C,$02,$22,$1C ; '3'
                fcb     $04,$0C,$14,$3E,$04,$04 ; '4'
                fcb     $3E,$20,$3C,$02,$22,$1C ; '5'
                fcb     $1C,$20,$3C,$22,$22,$1C ; '6'
                fcb     $00,$3E,$00,$3E,$00,$00 ; '='

; Quarter-wave Sine Table (64 bytes, 0..127)
sine_q          fcb     0,3,6,9,12,16,19,22,25,28,31,34,37,40,43,46
                fcb     49,51,54,57,60,63,65,68,71,73,76,78,81,83,85,88
                fcb     90,92,94,96,98,100,102,104,106,107,109,111,112,113,115,116
                fcb     117,118,120,121,122,122,123,124,125,125,126,126,126,127,127,127

;----------------------------------------------------------------------
; 72-Note Frequency Table (C-1..B-6) for 4999.36 Hz (179 cy @ 894886 Hz)
;----------------------------------------------------------------------
note_steps      fdb     429,454,481,510,540,572,606,642,681,721,764,809
                fdb     857,908,962,1020,1080,1144,1212,1285,1361,1442,1528,1619
                fdb     1715,1817,1925,2039,2161,2289,2425,2569,2722,2884,3055,3237
                fdb     3430,3634,3850,4079,4321,4578,4850,5139,5444,5768,6111,6474
                fdb     6859,7267,7699,8157,8642,9156,9701,10277,10888,11536,12222,12949
                fdb     13719,14535,15399,16314,17285,18312,19401,20555,21777,23072,24444,25897

;----------------------------------------------------------------------
; Built-in Demo Song ("Daggorath Fanfare" - 1 pattern, 4 voices)
;----------------------------------------------------------------------
demo_daf        fcc     "DAF1"
                fcc     "Daggorath Fanfare"
                fcb     0,0,0,0,0,0,0
                fcc     "TIGER / DAF Engine"
                fcb     0,0,0,0,0,0
                fcb     4,125,7,1,1,0,4,32
                ; Order[64]
                fcb     0
                fill    0,63
                ; 4 Instruments (8 bytes each)
                fcb     6,32,3,38,4,0,0,0       ; 1: Organ
                fcb     1,63,4,44,6,0,0,0       ; 2: Bass
                fcb     4,40,6,26,8,0,0,0       ; 3: Arp
                fcb     7,63,18,0,12,0,0,1      ; 4: Drum
                ; Pattern 0 (32 rows * 4 ch * 3 bytes)
                ; Row 0: D-4(1), D-2(2), D-3(3,arp 37), C-3(4)
                fcb     39,$10,0,15,$20,0,27,$30,$37,25,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     0,0,0,$FE,0,0,0,0,0,25,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     42,$10,0,15,$20,0,27,$30,$37,44,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     44,$10,0,$FE,0,0,0,0,0,0,0,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     46,$10,0,15,$20,0,27,$30,$37,25,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     0,0,0,$FE,0,0,0,0,0,25,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     44,$10,0,15,$20,0,27,$30,$37,44,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     42,$10,0,$FE,0,0,0,0,0,0,0,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     41,$10,0,13,$20,0,25,$30,$47,25,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     0,0,0,$FE,0,0,0,0,0,25,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     39,$10,0,13,$20,0,25,$30,$47,44,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     37,$10,0,$FE,0,0,0,0,0,0,0,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     39,$10,0,15,$20,0,27,$30,$37,25,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     0,0,0,$FE,0,0,0,0,0,25,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     0,0,0,15,$20,0,27,$30,$37,44,$40,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0
                fcb     $FE,0,0,$FE,0,0,$FE,0,0,0,0,0
                fcb     0,0,0,0,0,0,0,0,0,0,0,0

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace (uninitialized, allocated after mod_end)
;----------------------------------------------------------------------
ws_start        equ     mod_end
wav_page        equ     ws_start
playing         equ     wav_page+1
loop_on         equ     playing+1
view_mode       equ     loop_on+1
cur_ord         equ     view_mode+1
cur_pat         equ     cur_ord+1
cur_row         equ     cur_pat+1
cur_tick        equ     cur_row+1
cur_speed       equ     cur_tick+1
cur_tempo       equ     cur_speed+1
arp_phase       equ     cur_tempo+1
frame_cnt       equ     arp_phase+1     ; 2B
sec_cnt         equ     frame_cnt+2
elap_min        equ     sec_cnt+1
elap_sec        equ     elap_min+1
song_ptr        equ     elap_sec+1      ; 2B
pat_base        equ     song_ptr+2      ; 2B
inst_base       equ     pat_base+2      ; 2B
num_pats        equ     inst_base+2
song_len        equ     num_pats+1
loop_pos        equ     song_len+1
num_inst        equ     loop_pos+1
rows_pat        equ     num_inst+1
dac_mode        equ     rows_pat+1
sf_e            equ     dac_mode+1      ; 2B
sf_d            equ     sf_e+2          ; 2B
key_prev        equ     sf_d+2
rt_inv          equ     key_prev+1
ui_rec          equ     rt_inv+1        ; UR_SIZE bytes (uilib.inc)
num_buf         equ     ui_rec+UR_SIZE  ; 4B
fname           equ     num_buf+4       ; 17B
ch_state        equ     fname+17        ; 4 * 16 = 64B
wav_raw         equ     ch_state+64     ; 256*8 + 255 = 2303B
song_buf        equ     wav_raw+2303    ; DAF_BUFSZ (6144B)
ws_end          equ     song_buf+DAF_BUFSZ
