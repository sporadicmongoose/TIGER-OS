; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; kvars.inc - Kernal variables in the direct page ($40-$FF)
;
; $00-$1F are r0-r15 and $20-$3F a0-a15 (calling convention); the Kernal's
; own working variables start at $40.

k_ticks         equ     $40             ; 16-bit, +1 every VSYNC (60 Hz)
k_resets        equ     $42             ; 16-bit, warm starts after reset
k_tmp           equ     $44             ; 16-bit scratch
k_digit         equ     $46

kb_head         equ     $48             ; keyboard ring buffer: write index
kb_tail         equ     $49             ;                       read index
kb_shift        equ     $4A             ; nonzero while SHIFT is held
kb_jmask        equ     $4B             ; rows pulled low by joystick buttons
g_d0            equ     $47             ; g_dirchk: first and last row
g_d1            equ     $6F
g_dcc           equ     t_cc            ; g_dirchk: CC while IRQs are held
kb_any          equ     $4C             ; a key was down at the last scan
t_fp            equ     $4D             ; PutChar fast path: font row pointer
t_nb            equ     $4F             ; PutChar: bytes written per row
kb_prev         equ     $50             ; 8 bytes: previous scan, one per column
kb_cur          equ     $58             ; 8 bytes: current scan

tx_col          equ     $60             ; text cursor, 8x8 cells
tx_row          equ     $61
tx_top          equ     $62             ; first row of the typing area
tx_bot          equ     $63             ; last row of the typing area
tx_curon        equ     $64             ; cursor currently drawn
k_coldflag      equ     $65             ; $A5 once a cold start has run
tx_inv          equ     $66             ; nonzero: white text on black
kb_row          equ     $67             ; scan loop row counter
scrXMax         equ     $68             ; 16-bit, (2026-12-28) the screen's last dot across
                                        ;   (scrWidth - 1: 255 at 256 x 192) and its
k_lastkey       equ     $6A             ; last key code read
kb_caps         equ     $6C
kb_rkey         equ     $6D             ; key index being repeated ($FF none)
kb_rcnt         equ     $6E             ; frames until it repeats             ; nonzero: caps lock (SHIFT+0 toggles)
k_howstart      equ     $6B             ; 0 cold, 1 warm via BASIC's reset hook,
                                        ; 2 warm via the $A027 landing pad

; $71-$73 belong to Color BASIC (RSTFLG, RSTVEC: the soft-reset hook):
; never use $70-$7F for Kernal variables.

; Graphics ($80-$9F)
curPattern      equ     $80             ; 16-bit pointer to the 8-byte fill pattern
dispBufferOn    equ     $82             ; GEOS flag (bit 7 front screen, bit 6 back)
g_pat           equ     $83             ; current line pattern, screen polarity
g_lm            equ     $84             ; left / single-byte mask
g_rm            equ     $85             ; right mask
g_cnt           equ     $86             ; bytes in the line minus one
g_tmp           equ     $87             ; 2 bytes scratch
g_y             equ     $89             ; row counter
g_col           equ     $8A             ; nonzero: draw black (DrawLine/DrawPoint)
g_fpat          equ     $8B             ; FrameRectangle pattern
g_x0            equ     $8C             ; DrawLine: 16-bit x0, y0, x1, y1
g_y0            equ     $8E
g_x1            equ     $90
g_y1            equ     $92
g_dx            equ     $94
g_dy            equ     $96
g_sx            equ     $98
g_sy            equ     $9A
g_err           equ     $9C
g_e2            equ     $9E
; BitmapUp decoder ($A0-$AF)
bm_ptr          equ     $A0             ; 16-bit data pointer
bm_save         equ     $A2             ; 16-bit start of a BIGCOUNT pattern
bm_left         equ     $A4             ; bytes left in this code (bit 7: unique run)
bm_val          equ     $A5             ; repeated byte
bm_plen         equ     $A6             ; BIGCOUNT pattern length
bm_pcnt         equ     $A7             ; bytes left in this pass of the pattern
bm_reps         equ     $A8             ; BIGCOUNT replays left
bm_w            equ     $A9             ; bytes left in this row
bm_h            equ     $AA             ; rows left
gt_n            equ     $AB             ; test screen counter
bm_other        equ     $AC             ; BitOtherClip flag
scrYMax         equ     $AE             ;   last row (scrHeight - 1: 191); set by sc_size

; Text ($B0-$CF)
baselineOffset  equ     $B0             ; GEOS font state (LoadCharSet)
curSetWidth     equ     $B1             ; 16-bit bytes per bitstream row
curHeight       equ     $B3
curIndexTable   equ     $B4             ; 16-bit pointer
cardDataPntr    equ     $B6             ; 16-bit pointer
currentMode     equ     $B8             ; style bits (SET_UNDERLINE ...)
windowTop       equ     $B9
windowBottom    equ     $BA
leftMargin      equ     $BB             ; 16-bit
rightMargin     equ     $BD             ; 16-bit
t_fblk          equ     $BF             ; (0.598) the current font's 8K block of
                                        ;   extended RAM + 1 (0: in RAM): kernal/fontx.asm.
                                        ;   Beside LoadCharSet's variables, so a dialog's
                                        ;   copy of them ($B0-$BF) keeps it too
t_w             equ     $AD             ; glyph width (bold included)
t_b0            equ     $C0             ; 16-bit glyph bit offset
t_v             equ     $C2             ; 3 bytes: glyph row bits
t_m             equ     $C5             ; 3 bytes: glyph mask
t_mm            equ     $C8             ; 3 bytes: mask aligned to x
t_tmp3          equ     $CB             ; 2 bytes scratch
t_gw            equ     $FC             ; glyph width (bold included)
t_gm            equ     $FD             ; 3 bytes: glyph mask (t_m = cell)
t_rend          equ     $01D4           ; PutChar: row to stop at
t_k             equ     $01D5           ; 3 bytes scratch
t_o             equ     $01D8           ; 3 bytes: outline row
ov_e0           equ     $01DB           ; protected columns this row touches
ov_e1           equ     $01DC
t_net           equ     $01DD           ; PutChar: shift font -> screen (signed)
t_fl            equ     $01DF           ; PutChar fast path: bold/ul/rev bits
t_cc            equ     $01DE           ; PutChar: CC while IRQs are held
t_shj           equ     t_o             ; PutChar fast path: shift ladder entry
t_src           equ     $CD             ; 16-bit source row pointer
t_ssh           equ     $CF             ; source shift
t_dsh           equ     $D0             ; destination shift
t_col           equ     $D1             ; destination byte column
t_y             equ     $D2             ; screen row
t_row           equ     $D3             ; glyph row

; Pointer and input ($D4-$EB)
mouseXPos       equ     $D4             ; 16-bit (GEOS)
mouseYPos       equ     $D6             ; (GEOS)
mouseData       equ     $D7             ; bit 7 set = button up (GEOS)
pressFlag       equ     $D8             ; MOUSE_BIT = button changed (GEOS)
m_on            equ     $D9             ; bit 7: pointer active
mouseOn         equ     m_on            ; GEOS name: SET_MSE_ON, SET_MENUON, SET_ICONSON
m_drawn         equ     $DA             ; pointer is on the screen
m_hold          equ     $DB             ; Kernal is drawing: keep it off
m_addr          equ     $DC             ; 16-bit screen address of the save-under
m_rows          equ     $DE             ; rows saved
m_cols          equ     $DF             ; 0 = one byte per row, else two
m_speed         equ     $E0             ; 1/16 pixel per frame
m_fx            equ     $E1             ; sub-pixel remainders
m_fy            equ     $E2
m_dx            equ     $E3             ; stick zones this frame (-1, 0, 1)
m_dy            equ     $E4
m_moved         equ     $E5
m_tmp           equ     $E6
m_min           equ     $E7             ; Preferences: min speed, acceleration,
m_acc           equ     $E8             ;   max speed (1/16 pixel per frame)
m_max           equ     $E9
m_top           equ     $EA
kb_delay        equ     $EB             ; Preferences: repeat delay, frames (0 = off)
kb_rate         equ     $EC             ; Preferences: frames between repeats
m_cc            equ     $ED             ; CC saved by m_rb
m_ron           equ     $EE             ; the row being written is under the pointer
m_ri            equ     $EF             ; that row's index within the pointer
m_img           equ     $F0             ; 16-bit: pointer image for the current shift
m_jmp           equ     $F2             ; 16-bit: m_row trampoline
k_prow          equ     $F4             ; putch: current screen row
g_base          equ     $F5             ; 16-bit: screen being drawn on (SCREEN or BACKBUF)
db_ysh          equ     $F7             ; a shrink-wrapped dialog: its buttons moved up (0.533)
g_span          equ     $F8             ; 16-bit: first byte written on this row
g_spn           equ     $FA             ; bytes written on this row
dlg_on          equ     $FB             ; test: dialog open
ov_on           equ     $0136           ; protected rectangle (extended addressing)
ov_top          equ     $0137
ov_bot          equ     $0138
ov_c0           equ     $0139           ; first and last byte column
ov_c1           equ     $013A
ov_lm           equ     $013B           ; protected bits in the first / last byte
ov_rm           equ     $013C
ov_row          equ     $013D           ; the row being written crosses it
ov_rowx         equ     $013E           ; 16-bit: first protected byte of that row
ov_i            equ     $0140
ov_mask         equ     $0141
ov_tmp          equ     $0142
GraphPenX       equ     $0144           ; 16-bit GraphicsString pen (extended addressing)
GraphPenY       equ     $0146
gs_ny           equ     $0147
appMain         equ     $0160           ; GEOS vectors (16-bit, extended addressing)
mouseVector     equ     $0162
keyVector       equ     $0164
inputVector     equ     $0166
mouseFaultVec   equ     $0168
otherPressVec   equ     $016A
StringFaultVec  equ     $016C
keyData         equ     $016E           ; the key passed to keyVector
NumTimers       equ     $016F           ; processes in use
menuNumber      equ     $0190           ; GEOS menu state (extended addressing)
menuStack       equ     $0191           ; 4 x 16-bit structure pointers
menuOptionTab   equ     $0199           ; 4 bytes: item chosen per level
menuTop         equ     $019D
menuBottom      equ     $019E
menuLeft        equ     $019F           ; 16-bit
menuRight       equ     $01A1           ; 16-bit
menuOptNumber   equ     $01A3
mn_cur          equ     $01A4           ; 16-bit: current structure
mn_item         equ     $01A6           ; 16-bit: current item entry
mn_i            equ     $01A8
mn_x            equ     $01A9           ; 16-bit
mn_y            equ     $01AB
menuLimitTab    equ     $01AC           ; 16 words: item limits ($01AC-$01CB)
iconTab         equ     $01CC           ; 16-bit: current icon table (GEOS)
ic_n            equ     $01CE
ic_p            equ     $01CF           ; 16-bit
ic_i            equ     $01D1
dblClickCount   equ     $01D2           ; GEOS: frames left for a double click
iconSelFlag     equ     $01D3           ; GEOS: ST_FLASH / ST_INVERT
curDrive        equ     $0148           ; GEOS: current drive, 0-3
driveStatus     equ     $0149           ; GEOS: 4 bytes, bit 7 loaded, bit 6 running
curDevice       equ     $014D           ; GEOS: current device, 8-11
random          equ     $014E           ; GEOS: 16-bit pseudo-random seed ($014E-$014F)
returnAddress   equ     $0150           ; GEOS: 16-bit inline return address ($0150-$0151)
mn_meas         equ     $0152           ; menus: nonzero = measure only, draw nothing
sysDBData       equ     $0153           ; GEOS: how the dialog box ended (fixed
                                        ;   address: apps read it, include/geosvars)
mn_hl_l         equ     $0154           ; menus: x range of the open bar item
mn_hl_r         equ     $0156           ;   (16-bit each)
year            equ     $0158           ; GEOS date and time (binary): year 0-99,
month           equ     $0159           ;   month 1-12, day 1-31, hour 0-23,
day             equ     $015A           ;   minutes, seconds. A software clock
hour            equ     $015B           ;   from the 60 Hz VSYNC (clk_tick); apps
minutes         equ     $015C           ;   set it by writing these, as GEOS apps
seconds         equ     $015D           ;   do. Kept through a warm reset.
alarmSetFlag    equ     $015E           ; GEOS (no alarm yet)
clk_frac        equ     $015F           ; frames into the current second
CLK_VARS        equ     year            ; the 8 bytes k_start keeps
OV_BUF          equ     $0170           ; 32 bytes: the row's protected bytes ($0170-$018F)
dlg_box         equ     $0130           ; test: 6 bytes, the dialog's r2, r3, r4 (SYS_TABLES)

; Kernal version
KV_MAJOR        equ     0
KV_MINOR        equ     2
