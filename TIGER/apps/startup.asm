; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; startup.asm - "Start-up" (TIGER 0.675; 2026-11-21).
;
; The Kernal starts the machine, opens the boot disk, reads TIGER Prefs and
; starts the other drives' drivers (a hard drive then becomes the system
; drive); then it reads this module from the system drive's System folder,
; runs it once and lets it go. What it does is what k_start did after
; that: the disk cache in extended RAM, the Display's green and the Input
; settings, Autostart (a runtime disk's program), and at a cold start the
; Clock panel on the empty desk. Without it TIGER still starts: straight
; to the deskTop, no Clock panel.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosvars.inc"
                include "susyms.inc"
                include "geosapi.inc"
                include "iolib.inc"
                include "theme.inc"
                include "drvif.inc"
                include "devtab.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     su_exports
                fdb     0
mod_name        fcs     "Start-up"
su_exports      fdb     su_main

su_main         lbsr    sd_build        ; (0.722) the I/O manager's device table
                jsr     xc_start        ; (a MOOH, a CoCo 3: the disk cache)
                lda     vidCfg          ; Green (Display): the VDG's other
                beq     su_g            ;   colour set (1; older TIGER Prefs
                lda     #1              ;   said 1 colour, 2 green: both now
                sta     vidCfg          ;   green)
                lda     PIA1_DB
                anda    #~VDG_CSS
                sta     PIA1_DB
su_g            clrb                    ; (2026-12-19) the machine, for the
                lda     mmuKind         ;   Display panel's monitor setting:
                cmpa    #2              ;   3 a Color Computer 3
                bne     su_m
                ldb     #3
su_m            stb     vidCfg+7
                jsr     k_InpApply      ; the Input settings into effect
                lda     #$FF            ; the artifact phase: not known after
                sta     art_phase       ;   a power-up or reset (the deskTop
                                        ;   asks in color mode)
                lbsr    th_load         ; (0.713) the theme
                lbsr    hr_load         ; (0.717) a hi-res interface's reader
                bsr     as_boot         ; Autostart (a runtime disk: no deskTop)
                lbsr    rg_sync         ; (0.703) the registry, a hard drive's
                lbra    ks_clock        ; a cold start: the Clock panel first

;----------------------------------------------------------------------
; as_boot (from kernal/autostart.asm, 0.523): the file "Autostart" in the
; system drive's top folder names the program to start instead of the
; deskTop; a disk with it and no "DESK TOP" is a runtime disk (TigerWRITE's)
;----------------------------------------------------------------------
as_boot         clr     as_go
                clr     as_rt
                jsr     k_GetCurDir     ; (the top folder for this, the
                bcs     asb_r           ;   folder as it was after)
                pshs    d
                ldd     #0
                jsr     k_SetCurDir
                bsr     asb_1
                puls    d
                jmp     k_SetCurDir
asb_1           leax    as_file,pcr
                stx     <r6
                jsr     k_FindFile
                bcs     asb_x
                lda     dirEntryBuf+OFF_DE_TR_SC ; its descriptor (plain RBF:
                deca                    ;   track/sector = its FD LSN)
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                bcs     asb_x
                ldd     diskBlkBuf+RBF_FD_SEG+1 ; its first sector: the name
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                bcs     asb_x
                ldx     #diskBlkBuf
                ldu     #as_name
                ldb     #16
asb_c           lda     ,x+             ; up to the end of the line
                cmpa    #' '
                blo     asb_e
                sta     ,u+
                decb
                bne     asb_c
asb_e           clr     ,u
                tst     as_name
                beq     asb_x
                inc     as_go
                ldx     #s_desktop_nm   ; no deskTop on the disk: a runtime
                stx     <r6             ;   disk
                jsr     k_FindFile
                bcc     asb_x
                inc     as_rt
asb_x
asb_r           rts
as_file         fcn     "Autostart"

;----------------------------------------------------------------------
; th_load (0.713; include/theme.inc, docs/themes.md): the theme file
; (or TIGER's own, built into Start-up, when there is none)
; ("TIGER Theme", found as any file is: the current folder, then System)
; into a pool page at the pool's top, kept, and thmPtr set to it. No file
; or a bad one: thmPtr stays 0 (the Kernal's shape and the defaults). Every
; start (the Kernal clears thmPtr, as the pool is built anew).
;----------------------------------------------------------------------
th_load         leax    th_file,pcr
                stx     <r6
                jsr     k_FindFile
                bcs     thl_own         ; (none: TIGER's own, below)
                lda     dirEntryBuf+OFF_DE_TR_SC ; its descriptor (as above)
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                bcs     thl_own
                ldd     diskBlkBuf+RBF_FD_SEG+1 ; its first (only) sector
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                bcs     thl_own
                ldx     #diskBlkBuf
                lda     TH_VER,x
                cmpa    #TH_VERSION     ; (an older layout: not used; a newer
                blo     thl_own         ;   one kept, if it only adds fields)
                cmpa    #TH_VERSION+8
                blo     thl_put
thl_own         leax    th_own,pcr      ; (0.713) TIGER's own, built in, so a
thl_put         pshs    x               ;   disk needs no theme file
                ldb     #1
                jsr     mm_newtop
                puls    x
                bcs     thl_x
                lda     mm_start
                clrb
                tfr     d,y
thl_c           lda     ,x+
                sta     ,y+
                decb
                bne     thl_c
                lda     mm_start
                clrb
                std     thmPtr
thl_x           rts
th_file         fcn     "TIGER Theme"

;----------------------------------------------------------------------
; hr_load (0.717; 2026-12-07): the Joystick panel's port a hi-res one (inpCfg+13 bit 1): the
; reader below into a pool page at the top, kept, and msDrvV pointed at
; it; the Kernal's m_read then calls it each frame instead of reading the
; joystick's zones. Only for those who chose it: no page, no Kernal room.
;----------------------------------------------------------------------
hr_load         leax    hr_code,pcr     ; (2026-12-15) bit 2: a mouse that
                ldb     #hr_end-hr_code ;   reports a position (am_code below)
                lda     inpCfg+13
                bita    #4
                beq     hrl_h
                leax    am_code,pcr
                ldb     #am_end-am_code
                bra     hrl_p
hrl_h           bita    #2
                beq     hrl_x
hrl_p           pshs    b,x
                ldb     #1
                jsr     mm_newtop
                puls    b,x
                bcs     hrl_x
                lda     mm_start
                pshs    b
                clrb
                tfr     d,y
                puls    b
hrl_c           lda     ,x+
                sta     ,y+
                decb
                bne     hrl_c
                lda     mm_start
                clrb
                std     msDrvV
hrl_x           rts

; hr_code: position-independent, copied to its page; run from the frame
; interrupt (IRQ masked), FIRQ masked too while it times. The Tandy Hi-Res
; Joystick Interface (26-3028; CoCo Max's is alike): a falling edge on
; the DAC's top bit (PIA1 PA7) starts a timer for each axis, its length
; the stick's position, 0.5 to 6.4 ms; the comparator (PIA0 PA7) reads low
; until it runs out. One axis a frame (X, then Y: 30 times a second each,
; at most 6.4 ms of a 16.7 ms frame). A count every 24 cycles (a CoCo 2:
; 26.8 us) or 49 (a CoCo 3 at double speed: 27.4 us): about 20 counts at
; the left or top, 236 at the right or bottom.
HR_MOVED        equ     m_moved         ; (the Kernal's: tools/ksyms.py)
HR_OFF          equ     20              ; the counts before position 0
hr_code         pshs    cc
                orcc    #CC_I|CC_F
                lda     PIA0_CA         ; the mux and DAC kept (the sound's
                ldb     PIA0_CB         ;   source too)
                pshs    d
                lda     PIA1_DA
                pshs    a
                com     hr_ax,pcr       ; the other axis this frame ($FF: Y)
                ldb     PIA0_CA         ; CA2: the axis
                andb    #$F7
                tst     hr_ax,pcr
                beq     hr_1
                orb     #8
hr_1            stb     PIA0_CA
                ldb     PIA0_CB         ; CB2: the port (0 right, 1 left)
                andb    #$F7
                lda     joyPort
                lsra
                bcc     hr_2
                orb     #8
hr_2            stb     PIA0_CB
                lda     ,s              ; the strobe: the DAC's top bit up,
                ora     #$80            ;   then down (the timers start)
                sta     PIA1_DA
                anda    #$03
                sta     PIA1_DA
                leax    hr_dly,pcr      ; the pace: a CoCo 3 at double speed
                lda     mmuKind         ;   (mmuKind 2) waits longer
                lsra
                beq     hr_3
                leax    1,x
hr_3            clrb
hr_l            lda     PIA0_DA         ; 5  the timer still running?
                bmi     hr_d            ; 3
                incb                    ; 2
                beq     hr_ov           ; 3
                nop                     ; 2
                lda     ,x              ; 4
hr_w            deca                    ; 2
                bne     hr_w            ; 3  19 + 5 a round
                bra     hr_l            ; (3: 24 with 1 round, 49 with 6)
hr_ov           decb                    ; (never ran out: 255)
hr_d            pshs    b
                lda     1,s             ; the DAC and mux back
                sta     PIA1_DA
                ldd     2,s
                sta     PIA0_CA
                stb     PIA0_CB
                puls    b
                leas    3,s
                puls    cc
                subb    #HR_OFF
                bcc     hr_4
                clrb
hr_4            tst     hr_ax,pcr
                bne     hr_y
                pshs    b               ; X: x 256/216 (B + B*47/256)
                lda     #47
                mul
                adda    ,s+
                bcc     hr_5
                lda     #SCR_WIDTH-1
hr_5            bne     hr_6
                inca                    ; (1 at least, as the Kernal keeps it)
hr_6            tfr     a,b
                clra
                cmpd    <mouseXPos
                beq     hr_x
                std     <mouseXPos
                bra     hr_mv
hr_y            lda     #228            ; Y: x 192/216
                mul
                cmpa    #SCR_HEIGHT-1
                bls     hr_7
                lda     #SCR_HEIGHT-1
hr_7            tsta
                bne     hr_8
                inca
hr_8            cmpa    <mouseYPos
                beq     hr_x
                sta     <mouseYPos
hr_mv           lda     #1
                sta     <HR_MOVED
hr_x            rts
hr_ax           fcb     0
hr_dly          fcb     1,6             ; the wait's rounds: CoCo 2, CoCo 3
hr_end          equ     *

; am_code (2026-12-15): a mouse that reports where it is through the
; joystick port, the stick's position the pointer's: Tandy's Color Mouse,
; and the TTGO VGA32 board, whose PS/2 mouse moves its emulated right
; stick and leaves it there. "Push to move" sent the pointer on while the
; mouse stayed off centre. Each axis read to the DAC's 6 bits each frame
; (the ROM's JOYIN does the same): 64 places, x 4 pixels across and 3
; down. Run from the frame interrupt, as hr_code.
am_code         pshs    cc
                orcc    #CC_I|CC_F      ; (the DAC is the sound's too)
                lda     PIA0_CA         ; the mux and DAC kept
                ldb     PIA0_CB
                pshs    d
                lda     PIA1_DA
                pshs    a
                ldb     PIA0_CB         ; CB2: the port (0 right, 1 left)
                andb    #$F7
                lda     joyPort
                lsra
                bcc     am_1
                orb     #8
am_1            stb     PIA0_CB
                ldb     PIA0_CA         ; CA2 low: X
                andb    #$F7
                stb     PIA0_CA
                bsr     am_rd
                sta     am_x,pcr
                ldb     PIA0_CA         ; CA2 high: Y
                orb     #8
                stb     PIA0_CA
                bsr     am_rd
                ldb     #192            ; 0-252 -> 0-189
                mul
                pshs    a
                lda     1,s             ; the DAC and mux back
                sta     PIA1_DA
                ldd     2,s
                sta     PIA0_CA
                stb     PIA0_CB
                puls    a
                leas    3,s
                puls    cc
                tsta                    ; (1 at least, as the Kernal keeps it)
                bne     am_2
                inca
am_2            cmpa    <mouseYPos
                beq     am_3
                sta     <mouseYPos
                ldb     #1
                stb     <HR_MOVED
am_3            ldb     am_x,pcr        ; X: 0-252 as pixels, 2 in
                addb    #2
                clra
                cmpd    <mouseXPos
                beq     am_x0
                std     <mouseXPos
                lda     #1
                sta     <HR_MOVED
am_x0           rts
; am_rd: the selected axis -> A = its place in the DAC's bits 7-2
am_rd           clr     am_r,pcr
                lda     #$80
                sta     am_b,pcr
am_l            lda     am_r,pcr        ; the result so far and this bit
                ora     am_b,pcr
                ldb     PIA1_DA         ; (bits 1-0: the printer's, kept)
                andb    #3
                pshs    b
                ora     ,s+
                sta     PIA1_DA
                nop
                nop
                ldb     PIA0_DA         ; the stick at or above it: kept
                bpl     am_n
                lda     am_r,pcr
                ora     am_b,pcr
                sta     am_r,pcr
am_n            lsr     am_b,pcr        ; (6 bits: $80 down to $04;
                lda     am_b,pcr        ;   bits 1-0 are the printer's)
                cmpa    #4
                bhs     am_l
                lda     am_r,pcr
                rts
am_x            fcb     0
am_r            fcb     0
am_b            fcb     0
am_end          equ     *
th_own          includebin "theme.bin"  ; (tools/mktheme.py: 256 bytes, the
                                        ;   rest after the scripts zero)

;----------------------------------------------------------------------
; rg_sync (0.703; 2026-11-13): with a system drive that is not a floppy, its registry ("TIGER
; Registry", the I/O Library's IO_R* calls, apps/iolreg.asm) is made if it
; has none, and TIGER Prefs' settings, as the Kernal read them, are put in
; it by name, so programs and drivers can read them there. Until the
; panels save into the registry themselves, TIGER Prefs is where they are
; set: copied at every start (a key that has not changed is not written).
; A floppy system: nothing (the I/O Library is not even read).
;----------------------------------------------------------------------
rg_sync         lda     sysDrv
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                beq     rgy_x
                IO      IO_RMAKE
                bcs     rgy_x
                IO      IO_RSYNC        ; (0.705: the table in iolreg.asm)
rgy_x           rts

;----------------------------------------------------------------------
; ks_clock (from kernal/start.asm, 0.518): after a cold start the Clock
; panel is offered on the empty desk, before the deskTop loads (
; 2026-11-08); the CoCo has no clock,
; so the time starts from the one last set. The deskTop then does not
; offer it again (clkAsked). Not after a warm start. The panel and Swap
; Files come from the system drive (a hard drive's, with one).
;----------------------------------------------------------------------
ks_clock        tst     <k_howstart
                bne     kc_x
                lda     #$C0            ; the desk on both screens (the panel
                sta     <dispBufferOn   ;   puts back the back screen's)
                ldb     vidCfg+2        ; the desk's pattern (Display; the
                cmpb    #8              ;   deskTop's own list)
                blo     kc_p
                clrb
kc_p            leax    kc_pats,pcr
                lda     b,x
                jsr     k_SetPattern
                clr     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     k_Rectangle
                lbsr    kc_paper        ; (0.687) the wallpaper, if one is set
                ldd     #128            ; the pointer in the middle
                std     <r11
                ldy     #96
                orcc    #CC_C
                jsr     k_StartMouseMode
                andcc   #~CC_I
                inc     clkAsked
                tst     as_rt           ; (0.582; 2026-11-11: no
                bne     kc_c            ;   swap file on a program's own disk,
                                        ;   TigerWRITE's: one on another
                                        ;   drive's disk is used)
                tst     mmuKind         ; no extended RAM: the boot disk's
                bne     kc_c            ;   swap file made as big as its
                lda     #2              ;   kind allows (Swap Files, without
                leax    kc_swap,pcr     ;   showing itself;
                bsr     kc_run          ;   2026-11-08)
kc_c            clr     dataFileName    ; (0.950: no document named at start-
                                        ;   up: a program started by Autostart
                                        ;   took what was in memory for one)
                lda     #1              ; (the panel: offered at start-up)
                leax    kc_name,pcr
; kc_run: X = a panel's name (a SYSTEM file), A = utilCmd: run as a desk
; accessory, as the deskTop runs it (not there: nothing to do)
kc_run          sta     utilCmd
                ldb     sysDrv          ; (the system drive's: 0.546)
                stb     utilDrive
                stx     <r6
                jsr     k_FindFile
                bcs     kc_x
                ldx     #dirEntryBuf
                stx     <r9
                jsr     k_LdDeskAcc     ; (comes back when it closes)
kc_x            rts
; kc_paper (0.687, the fixes list: "show the wallpaper before the start-up
; clock"): Display's wallpaper (vidCfg+5: n, "Wallpaper n" in System, the
; raw 6144-byte screen in its first 24 sectors) read straight onto the
; screen. The artifact phase is not asked yet: as it is (the deskTop paints
; it again after the colour question). Not there, too short: the pattern.
kc_paper        lda     vidCfg+5
                beq     kp_x
                cmpa    #8
                bhi     kp_x
                adda    #'0
                sta     kp_nm+10,pcr
                leax    kp_nm,pcr
                stx     <r6
                jsr     k_FindFile
                bcs     kp_x
                lda     dirEntryBuf+OFF_DE_TR_SC ; its descriptor
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                bcs     kp_x
                ldd     diskBlkBuf+RBF_FD_SEG+3 ; the first run: 24 sectors
                cmpd    #24
                blo     kp_x
                ldd     diskBlkBuf+RBF_FD_SEG+1
                ldx     #SCREEN
kp_l            pshs    d,x
                jsr     rbf_read_lsn
                puls    d,x
                bcs     kp_x
                addd    #1
                leax    256,x
                cmpx    #SCREEN+6144
                blo     kp_l
kp_x            rts
kp_nm           fcn     "Wallpaper n"
kc_swap         fcn     "Swap Files"
kc_pats         fcb     7,2,5,3,15,17,19,0  ; (the deskTop's dt_bg_bw)
kc_name         fcn     "Clock"

                include "sudev.asm"     ; (0.722)

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
