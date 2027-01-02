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
                include "clip.inc"
                include "theme.inc"
                include "drvif.inc"
                include "driver.inc"
                include "devtab.inc"
                include "thistle.inc"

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

; (2026-12-28) the drivers first, then the system. The Kernal has opened the
; system drive and read TIGER Prefs, and has drawn nothing that is seen (a
; Color Computer 3's screen is dark: kernal/hw_blank.asm). In order:
;   0. the device table and the disk cache: nothing on the screen, and the
;      cache takes the top blocks of extended RAM without looking, so
;      before the screen's driver has any (after it, both had the same)
;   1. the screen's driver: the mode and its colours, before anything is drawn
;   2. the mouse, joystick and keyboard: the Input settings, a hi-res reader
;   3. the rest: the theme, Autostart, the registry, the first boxes
su_main         clr     gimeNat         ; (2026-12-27) the Kernal's mode: the VDG's
                ldd     #0              ; (2026-12-29) nothing on the clipboard
                std     cbSeq
                std     textTo
                sta     barRows         ;   and no task bar
                sta     glPage          ;   and no graphics card
                lbsr    sd_build        ; (0.722) the I/O manager's device table
                jsr     xc_start        ; (a MOOH, a CoCo 3: the disk cache)
                lda     vidCfg          ; Green (Display): the VDG's other
                beq     su_g            ;   colour set (1; older TIGER Prefs
                cmpa    #2              ;   said 1 colour, 2 green: both now
                blo     su_1            ;   green; 2026-12-22: on a Color
                cmpa    #8              ;   Computer 3, 2 is Colour, the
                bhi     su_1            ;   four-colour desk, 3 and 4 the
                lda     mmuKind         ;   GIME's 640 and 320 x 225; the
                cmpa    #2              ;   four-colour desk: Video's, at
                beq     su_g            ;   the end of Start-up)
su_1            lda     #1
                sta     vidCfg
                lda     PIA1_DB
                anda    #~VDG_CSS
                sta     PIA1_DB
su_g            ldd     s_dwmod+5       ; (2026-12-29) no extended RAM: "Draw
                cmpd    #$4C69          ;   Library" is "Draw 64K" here, the
                bne     su_dw           ;   same without pictures and 7 pages
                tst     mmuKind         ;   smaller (apps/draw64.asm): with it
                bne     su_dw           ;   there is room for windows
                ldd     #$3634          ;   ("Li" to "64", then "K", 0)
                std     s_dwmod+5
                ldd     #$4B00
                std     s_dwmod+7
su_dw           clrb                    ; (2026-12-19) the machine, for the
                lda     mmuKind         ;   Display panel's monitor setting:
                cmpa    #2              ;   3 a Color Computer 3
                bne     su_m
                lda     uiNoAsk         ; (2026-12-27) its first start (the
                bita    #$02            ;   monitor never told) begins in the
                bne     su_c3           ;   GIME's 320 x 225: it reads well on
                tst     vidCfg          ;   RGB, composite and a TV; 640 x 225
                bne     su_c3           ;   is the user's to choose (Display).
                ifdef   FULL320
                lda     #4+FULL320      ; (make FULL320=1: a test disk whose GUI
                else                    ;   is on GIME Screen; 2026-12-28)
                lda     #4              ;   No room for it: VidApply goes back
                endc
                sta     vidCfg          ;   to black and white
su_c3           ldb     #3
su_m            stb     vidCfg+7
                lda     mmuKind         ; a Color Computer 3's screen, always
                cmpa    #2              ;   the GIME's own (2026-12-27; Video's
                bne     su_i            ;   VidApply 0): 256 x 192 black and white
                                        ;   or green, Colour, 640 or 320 x 225
                bsr     fs_on           ; (2026-12-28) the GUI on the GIME's own
                clra                    ;   320 x 225 (Screen 5), if it is set
                jsr     VidApply
                bcc     su_i            ; (no driver on the disk: the plain
                jsr     scr_lit         ;   screen)
su_i            jsr     k_InpApply      ; the Input settings into effect
                lbsr    hr_load         ; (0.717) a hi-res interface's reader
                lda     #$FF            ; the artifact phase: not known after
                sta     art_phase       ;   a power-up or reset (the deskTop
                                        ;   asks in color mode)
                lda     vidCfg+1        ; (2026-12-30) Display's "Swapped", kept
                beq     su_ph           ;   from before (0: not known, as above)
                jsr     ArtPhase
su_ph           equ     *
                lbsr    th_load         ; (0.713) the theme
                lbsr    fs_theme        ; (2026-12-30) its colours
su_d            lbsr    as_boot         ; Autostart (a runtime disk: no deskTop)
                lbsr    bar_style       ; (2026-12-30) task bar or menu bar
                lbsr    rg_sync         ; (0.703) the registry, a hard drive's
                lbra    ks_clock        ; a cold start: the Clock panel first

                include "barstyle.inc"

;----------------------------------------------------------------------
; fs_on: Screen 5: GIME Screen (drivers/full3.asm) loaded, put on, and let
; go: what draws stays. Screen 6 (2026-12-30): GIME Screen 640 (full4.asm);
; 7 and 8: the same two with 200 rows, not 225. No room, or not on the disk: 320 x 225 as a desk (4)
;----------------------------------------------------------------------
fs_on           lda     vidCfg
                cmpa    #5
                blo     fso_x
                lbsr    fs_up           ; (the hard drive's driver out of its way)
                bcs     fso_no
                lda     vidCfg
                clr     fs_h,pcr
                bita    #1              ; 640 wide: its letters first, a module of
                bne     fso_1           ;   their own (drivers/let640.asm)
                leax    fs_nml,pcr
                lbsr    fs_ldx
                bcs     fso_no
                ldy     fs_d+4,pcr
                jsr     ,y
                sta     fs_h,pcr        ; (their pages: START's)
                pshs    cc
                leax    fs_d,pcr
                jsr     md_free
                puls    cc
                bcs     fso_no
                lda     vidCfg
fso_1           lbsr    fs_ld
                bcs     fso_nl
                ldy     fs_d+6,pcr      ; (START, include/driver.inc)
                ldb     fs_h,pcr
                clr     fs_h,pcr
                ldx     #vidCfg
                jsr     ,y
                pshs    cc
                leax    fs_d,pcr
                jsr     md_free
                puls    cc
                bcc     fso_x
fso_nl          lda     fs_h,pcr        ; (no module: the letters' pages back)
                beq     fso_no
                jsr     mm_dispose
fso_no          lda     #4
                sta     vidCfg
fso_x           rts
; fs_up (2026-12-30): Drivers puts a hard drive's small driver at DR_LOW ($1D00,
; apps/drivers.asm, dr_low), where the color screen's drawing part (drivers/
; draw3.asm) keeps its own: started from the launch floppy, the drive's calls
; then went astray and no deskTop was found. The driver into the pool again;
; what drives it serves, dv_tab says. Carry set: no room
DR_LOW          equ     $1D00
DR_LOWSZ        equ     $0300
fs_up           ldd     DR_LOW          ; is one there?
                cmpd    #M_SYNC
                bne     fup_y
                ldx     #dv_tab         ; and in use (not what is left of one)?
                ldb     #4
fup_1           lda     ,x++
                suba    #DR_LOW/256
                cmpa    #DR_LOWSZ/256
                blo     fup_2
                decb
                bne     fup_1
fup_y           andcc   #$FE
                rts
fup_2           ldb     #DR_LOWSZ/256
                jsr     mm_newtop
                bcs     fup_x
                pshs    cc              ; (no interrupt while it moves)
                orcc    #$50
                lda     mm_start
                clrb
                tfr     d,y
                ldx     #DR_LOW
fup_c           ldd     ,x++
                std     ,y++
                cmpx    #DR_LOW+DR_LOWSZ
                blo     fup_c
                ldx     #dv_tab
                ldb     #4
fup_t           lda     ,x
                suba    #DR_LOW/256
                cmpa    #DR_LOWSZ/256
                bhs     fup_n
                adda    mm_start
                sta     ,x
fup_n           leax    2,x
                decb
                bne     fup_t
                puls    cc
                andcc   #$FE
fup_x           rts
; fs_theme (2026-12-30): the theme's colours to the screen that is on, if it has
; extras (THEME, include/driver.inc)
fs_theme        lda     vidCfg
                cmpa    #5
                blo     fso_x
                ldx     thmPtr
                beq     fso_x
                ldb     TH_VER,x
                cmpb    #TH_VEREXT
                blo     fso_x
                bsr     fs_ld
                bcs     fso_x
                ldx     thmPtr
                leax    TH_SIZE,x
                ldy     fs_d+4+2*DRL_THEME,pcr
                jsr     ,y
                leax    fs_d,pcr
                jmp     md_free
; its module, A = the setting: carry set, X = the error
fs_ld           equ     *
                leax    fs_nm,pcr
                bita    #1              ; (5, 7: 320; 6, 8: 640)
                bne     fso_5
                leax    fs_nm6,pcr
fso_5           equ     *
fs_ldx          stx     fs_d+2,pcr      ; (X = its name)
                leax    fs_d,pcr
                stx     mdl_d
                jsr     md_load
                rts
fs_d            fcb     $FF,DRL_THEME+1 ; its descriptor (kernal/modstub.asm)
                zmb     2+2*(DRL_THEME+1)
fs_nm           fcn     "GIME Screen"
fs_nm6          fcn     "GIME Screen 640"
fs_nml          fcn     "GIME Letters"
fs_h            fcb     0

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
; (2026-12-30) "Theme Extras", the theme's second record (theme.inc XT_*), on
; machines with extended RAM: in pages behind the first, whose TH_VER then
; says so. Without the file nothing changes.
th_load         clr     tx_n,pcr
                tst     mmuKind
                beq     thl_0
                lbsr    tx_find
                bcs     thl_0
                lda     dirEntryBuf+OFF_DE_TR_SC ; its size, from its descriptor
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                bcs     thl_0
                ldd     diskBlkBuf+TH_FDSIZ+2
                cmpd    #XT_MAX
                bhi     thl_0
                addd    #255
                sta     tx_n,pcr
thl_0           leax    th_file,pcr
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
                cmpa    #4              ; (2026-12-30: 4 up, a word a script;
                blo     thl_own         ;   older not used; newer kept
                cmpa    #TH_VERSION+8   ;   if it only adds fields)
                blo     thl_put
thl_own         leax    th_own,pcr      ; (0.713) TIGER's own, built in, so a
                clr     thl_2,pcr       ;   disk needs no theme file
                bra     thl_p1
thl_put         lda     #1              ; a file: its second sector, if it
                sta     thl_2,pcr       ;   has one, read below
thl_p1          pshs    x
                ldb     #2              ; (TH_SIZE: two pages)
                addb    tx_n,pcr
                pshs    b
                jsr     mm_high
                puls    b
                bcc     thl_hi
                jsr     mm_newtop
thl_hi          puls    x
                lbcs    thl_x
                lda     mm_start
                clrb
                tfr     d,y
                pshs    y
thl_c           lda     ,x+             ; the first 256 (the built-in one: all
                sta     ,y+             ;   512, its bytes past the record
                decb                    ;   unused)
                bne     thl_c
                tst     thl_2,pcr
                bne     thl_s2
thl_c2          lda     ,x+
                sta     ,y+
                decb
                bne     thl_c2
                bra     thl_ok
thl_s2          lda     dirEntryBuf+OFF_DE_TR_SC ; its FD again (diskBlkBuf
                deca                    ;   held the record since)
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                bcs     thl_ok
                ldd     diskBlkBuf+TH_FDSIZ+2 ; over 256 bytes?
                cmpd    #256
                bls     thl_ok
                ldd     diskBlkBuf+RBF_FD_SEG+3 ; its second sector: in the
                cmpd    #2              ;   first segment, or the second's
                blo     thl_sg          ;   first
                ldd     diskBlkBuf+RBF_FD_SEG+1
                addd    #1
                bra     thl_rd
thl_sg          ldd     diskBlkBuf+RBF_FD_SEG+5+1
thl_rd          ldx     ,s
                leax    256,x
                jsr     rbf_read_lsn
thl_ok          puls    d
                std     thmPtr
                tst     tx_n,pcr        ; the extras behind it
                beq     thl_x
                bsr     tx_find
                bcs     thl_x
                ldx     thmPtr
                leax    TH_SIZE,x
                stx     <r7
                ldd     #XT_MAX
                std     <r2
                lda     dirEntryBuf+OFF_DE_TR_SC
                sta     <r1L
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                stb     <r1H
                jsr     ReadFile
                bcs     thl_x
                ldx     thmPtr
                lda     TH_SIZE+XT_VER,x
                deca                    ; (version 1)
                bne     thl_x
                lda     #TH_VEREXT
                sta     TH_VER,x
thl_x           rts
tx_find         leax    tx_file,pcr
                stx     <r6
                jmp     k_FindFile
tx_file         fcn     "Theme Extras"
tx_n            fcb     0               ; its pages
thl_2           fcb     0
TH_FDSIZ        equ     $09             ; (RBF's FD.SIZ: 4 bytes)
th_file         fcn     "TIGER Theme"

;----------------------------------------------------------------------
; hr_load (0.717; 2026-12-07): the Joystick panel's port a hi-res one (inpCfg+13 bit 1): the
; reader below into a pool page at the top, kept, and msDrvV pointed at
; it; the Kernal's m_read then calls it each frame instead of reading the
; joystick's zones. Only for those who chose it: no page, no Kernal room.
;----------------------------------------------------------------------
; (2026-12-19) the panel's choice, inpCfg+13: bit 0 the port, the rest the
; kind: 0 a joystick (the Kernal's own reading), 1 the Tandy Hi-Res
; Joystick Interface, 2 a mouse that reports where it is, 3 the CoCo Max 3
; hi-res adapter (hr_code too, its strobe on PIA0 PA2 or PA3), 4 the CoCo
; Max Hi-Res Input Module (Colorware's cartridge: pk_code)
hr_load         lda     inpCfg+13
                lsra
                beq     hrl_x
                leax    hr_code,pcr     ; X..U the reader, B its pages
                leau    hr_end,pcr      ;   (Tandy's and the CoCo Max 3's
                ldb     #2              ;   take two: 2026-12-19)
                cmpa    #2
                bne     hrl_k
                leax    am_code,pcr
                leau    am_end,pcr
                ldb     #1
hrl_k           cmpa    #4
                bne     hrl_p
                leax    pk_code,pcr
                leau    pk_end,pcr
                ldb     #1
hrl_p           pshs    a,x,u
                jsr     mm_newtop
                puls    a,x,u
                bcs     hrl_x
                pshs    a,u
                lda     mm_start
                clrb
                tfr     d,y
hrl_c           lda     ,x+
                sta     ,y+
                cmpx    1,s
                blo     hrl_c
                puls    b,u             ; the kind: the CoCo Max 3 adapter's
                lda     mm_start        ;   strobe and timing in hr_code's
                cmpb    #3              ;   copy
                bne     hrl_s
                pshs    a
                clrb
                tfr     d,y
                ldb     #1
                stb     hr_kind-hr_code,y
                puls    a
hrl_s           clrb
                std     msDrvV
hrl_x           rts

                include "../drivers/joyin.inc"   ; (2026-12-22: the input drivers, hr_code to pk_end)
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
                lbne    kc_x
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
                lda     <scrYMax
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     <scrXMax
                std     <r4
                jsr     Rectangle  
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
                lbsr    kc_clip         ; (2026-12-29) the clipboard's file
                lbsr    kc_ui
                lda     #2              ;   kind allows (Swap Files, without
                leax    kc_swap,pcr     ;   showing itself;
                bsr     kc_run          ;   2026-11-08)
                bra     kc_d
kc_c            jsr     wl_release      ; (2026-12-27) a MOOH, a Color Computer
                ldx     #io_desc        ;   3: the libraries let go, so that the
                jsr     md_free         ;   I/O Library comes first into its
kc_d                                    ;   block again, not to the pool: Set Up
                                        ;   had no room (128K)
                clr     dataFileName    ; (0.950: no document named at start-
                                        ;   up: a program started by Autostart
                                        ;   took what was in memory for one)
                lbsr    ku_users        ; (2026-12-22) the accounts: sign in
                ldx     #th_blk         ; (2026-12-27) Thistle was told the
                lda     ,x              ;   date and the time: no panel
                beq     kc_ask
                lda     THB_TYPED,x
                anda    #3
                cmpa    #3
                bne     kc_ask
                ldd     THB_DATE,x       ; month, day
                deca
                cmpa    #12
                bhs     kc_ask
                inca
                std     month
                lda     THB_DATE+2,x
                sta     year
                ldd     THB_DATE+3,x
                std     hour
                lda     THB_DATE+5,x
                sta     seconds
                lda     #3              ; (Set Up: the time is known)
                fcb     $8C             ; (CMPX #: over the next)
kc_ask          lda     #1              ; (offered at start-up)
                leax    kc_setup,pcr    ; (2026-12-27) Set Up; a disk without
                pshs    a               ;   it: the Clock panel
                stx     <r6
                jsr     k_FindFile
                puls    a
                bcc     kc_ru
                cmpa    #3
                beq     kc_x
                leax    kc_name,pcr
                bra     kc_run
kc_ru           leax    kc_setup,pcr
                bsr     kc_run
                lda     sysDrv          ; (2026-12-31) an account's first time:
                ldx     #driveType      ;   its folder is made
                ldb     a,x
                andb    #DRV_KIND
                beq     kc_x
                clra
                leax    kc_home,pcr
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
; kc_clip (2026-12-29): "Clipboard" in System, if a hard drive from an older
; version hasn't got it: the Clip Library makes it when something is to be
; copied, but on a stock 64K there is no room for that beside a program. Not
; made (no room on the drive): a copy says so
kc_clip         lda     sysDrv
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                beq     kc_x
                leax    kc_cbnm,pcr
                stx     <r6
                jsr     k_FindFile
                bcc     kc_x
                clrb
                ldx     #1
                CLIP    CB_CLEAR
                ldd     #0              ; (nothing was copied)
                std     cbSeq
                rts
; kc_ui (2026-12-31): a stock 64K with a hard drive takes the small UI Library
; (apps/uilib.asm), if the drive has it (not one from an older version)
kc_ui           lda     sysDrv
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                beq     kcu_x
                leax    kc_uinm,pcr
                stx     <r6
                jsr     k_FindFile
                bcs     kcu_x
                lda     #'2
                sta     s_uimod+10
                sta     s_uimod+12
                ldx     #ui_desc
                jmp     md_free
kcu_x           rts
kc_uinm         fcn     "UI Library2"
; ku_users (2026-12-22): with a registry (the system drive not a floppy),
; the User Manager at start-up: the first account made, or one signed in
ku_users        lda     sysDrv
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                beq     kc_x
                lda     #$55            ; (users.asm's UC_START)
                leax    ku_name,pcr
                lbra    kc_run
; kc_paper (0.687, the fixes list: "show the wallpaper before the start-up
; clock"): Display's wallpaper (vidCfg+5: n, "Wallpaper n" in System, the
; raw 6144-byte screen in its first 24 sectors) read straight onto the
; screen. The artifact phase is not asked yet: as it is (the deskTop paints
; it again after the colour question). Not there, too short: the pattern.
kc_paper        lda     <scrXMax        ; (2026-12-28: only on a screen that is
                bne     kp_x            ;   256 wide: another isn't at SCREEN)
                lda     vidCfg+5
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
kc_cbnm         fcn     "Clipboard"
kc_pats         fcb     2,7,5,3,15,17,19,0  ; (the deskTop's dt_bg_bw)
kc_name         fcn     "Clock"
kc_setup        fcn     "Set Up"
kc_home         fcn     "New Home"
ku_name         fcn     "User Manager"

                include "sudev.asm"     ; (0.722)

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
