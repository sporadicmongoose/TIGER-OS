; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; kernal.asm - TIGER Kernal, Phase 1
;
; Loaded at $9800 by the boot loader (track 34) with the SAM in all-RAM
; mode and interrupts masked. Phase 1 proves the foundations: taking over
; the machine, the 60 Hz interrupt, the keyboard, and surviving the reset
; button. Its screen echoes what is typed.
;
; The jump table at the start is the Kernal's fixed entry list; later
; phases add the GEOS calls after these.

                pragma  6809
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "module.inc"
                include "theme.inc"
                include "kvars.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                setdp   0

; Where Color BASIC's reset routine lives. On reset the CPU always fetches
; its reset vector from the ROM, which points here. If the SAM stays in
; all-RAM mode through a reset (unverified either way: checklist), the
; CPU runs the RAM at this address, so the Kernal keeps a landing pad here.
BASIC_RESET     equ     $A027

; The memory manager sits below the Kernal proper, in the spare RAM above
; the system buffers (2026-11-02: out of Kernal space); the
; image starts here and the boot loader loads it from MM_BASE.
                org     MM_BASE
                include "memory.asm"
                include "module.asm"        ; (0.743: here, the low part's room; SwapScan went to File Tools)
mm_code_end     equ     *
                fill    $FF,KERNAL-*    ; (an error here: it outgrew $9500-$97FF)

                org     KERNAL

;----------------------------------------------------------------------
; Jump table
;----------------------------------------------------------------------
JT_COLD         lbra    k_cold          ; $9800 cold start (from the boot loader)
JT_WARM         lbra    k_warm          ; $9803 warm start (after reset)
JT_GETKEY       lbra    kb_get          ; $9806 A = next key, Z set if none
JT_CONOUT       rts                     ; $9809 was the Phase 1 test console
                fill    $12,2           ;   (removed); slot kept so the table is fixed
                fill    $12,GEOS_JT-*   ; pad to the GEOS jump table

;----------------------------------------------------------------------
; GEOS jump table: official order and names (geosRoutines), fixed address
;----------------------------------------------------------------------
                ifne    *-GEOS_JT
                error   "GEOS jump table is not at GEOS_JT"
                endc
                include "geosjt.inc"
GEOS_JT_END     equ     *
                fill    $12,TIGER_JT-*  ; pad to TIGER's own jump table
                include "tigerjt.inc"
                include "thistle.inc"

; Calls not written yet: return with carry set and an error code in X
; (GEOS reports disk errors in X; $0D = UNKNOWN_ERROR is not standard,
; so use $FF here) so callers fail safely instead of crashing.
                                        ; (k_unimpl: disk.asm, 0.733)

;----------------------------------------------------------------------
; Start-up
;----------------------------------------------------------------------
k_cold          orcc    #CC_I|CC_F
                lds     #STACK_TOP
                clra
                tfr     a,dp
                ldx     #0              ; clear the direct page
kc_clr          clr     ,x+
                cmpx    #$0100
                blo     kc_clr
                lda     #$A5
                sta     <k_coldflag
                lbsr    th_get          ; (2026-12-27) started by Thistle?
                bra     k_start

k_land          orcc    #CC_I|CC_F      ; from the $A027 landing pad
                lds     #STACK_TOP
                clra
                tfr     a,dp
                lda     #2
                bra     k_warm2

k_warm          orcc    #CC_I|CC_F      ; from the reset stub
                lds     #STACK_TOP
                clra
                tfr     a,dp
                lda     #1
k_warm2         ldb     <k_coldflag
                cmpb    #$A5
                bne     k_cold          ; memory lost: start from scratch
                sta     <k_howstart
                ldd     <k_resets
                addd    #1
                std     <k_resets

k_start         ldd     CLK_VARS        ; the clock survives a warm reset:
                ldx     CLK_VARS+2      ;   keep its 8 bytes across the
                ldy     CLK_VARS+4      ;   clearing below
                ldu     CLK_VARS+6
                pshs    d,x,y,u
                ldx     #SYS_TABLES     ; clear the Kernal's tables, vectors
ks_clr          clr     ,x+             ;   and process table ($0130-$027F)
                cmpx    #STACK_BASE
                blo     ks_clr
                puls    d,x,y,u
                clr     daReply         ; (0.606) no accessory's answer yet
                clr     thmPtr          ; (0.713) no theme until Start-up
                clr     thmPtr+1        ;   loads one (every start)
                std     CLK_VARS
                stx     CLK_VARS+2
                sty     CLK_VARS+4
                stu     CLK_VARS+6
                tst     <k_howstart     ; cold start: no time known yet
                bne     ks_clk
                ldx     #clk_default
                ldy     #CLK_VARS
                ldb     #8
ks_cd           lda     ,x+
                sta     ,y+
                decb
                bne     ks_cd
ks_clk          lbsr    tick_detect     ; NTSC or PAL: 60 or 50 frames a second
                lbsr    mooh_init       ; a MOOH cartridge: its RAM in use
                ldd     #0              ; no app loaded: tables are absolute
                std     appBase
                lda     #$FF
                sta     app_h
                lbsr    hw_init
                lbsr    mw_init         ; (0.680) a MOOH or CoCo 3: the paging window
                lbsr    sv_init         ; the save-under area (and its block)
                lbsr    mm_init         ; page allocator, before anything allocates
                lbsr    fx_init         ; (0.598) the fonts' blocks of extended RAM
                lbsr    sw_init         ; the swap pool: empty until SwapScan
                lbsr    tk_init         ; virtual memory: nothing allocated (and no Toolkit)
                lbsr    dc_init         ; the disk cache: empty
                lbsr    reset_hook
                lbsr    kb_init
                lbsr    scr_init
                lda     #$C0            ; GEOS default: front and back screens
                sta     <dispBufferOn
                clra
                jsr     SetPattern
                lbsr    t_init
                lbsr    m_init
                lbsr    hi_init
                lbsr    dk_init
                clr     <dlg_on
                clr     ov_on
                lbsr    vsync_on
                andcc   #~CC_I          ; IRQ on (FIRQ stays masked)
                ldx     #vidCfg         ; the screen: black and white until
                ldb     #8              ;   TIGER Prefs says otherwise
cfv_0           clr     ,x+
                decb
                bne     cfv_0
                ldd     #SCR_WIDTH      ; the screen's size, for programs
                std     scrWidth
                lda     #SCR_HEIGHT
                sta     scrHeight
                clr     clkFmt          ; the clock: 12-hour, MM/DD/YY until
                bsr     cf_init         ; the drives: 2 standard until
                lbsr    cf_boot         ; the boot disk (its kind: drive A's),
                                        ;   then "TIGER Prefs" (util.asm)
                lbsr    dv_start        ; (0.544) other drives' drivers: a hard
                                        ;   drive becomes the system drive
                ldx     #su_desc        ; (0.675, 2026-11-21) the
                stx     mdl_d
                lbsr    md_load         ;   rest of start-up from the system
                bcs     ks_ed           ;   drive's System: "Start-up" (apps/
                jsr     [su_desc+MD_VEC] ;  startup.asm: the disk cache, the
                ldx     #su_desc        ;   Input settings, Autostart, the
                lbsr    md_free         ;   Clock panel); none: the deskTop
ks_ed
                lbra    k_EnterDeskTop  ; load the deskTop, a module on disk
su_desc         fcb     $FF,1           ; (0.675) Start-up's descriptor (modstub)
                fdb     su_name,0
su_name         fcn     "Start-up"

;----------------------------------------------------------------------
; The drive configuration (2026-11-01: as GEOS's CONFIGURE):
; numDrives and driveType (GEOS's variables, memmap.inc). The Drives
; control panel sets them and saves them in "TIGER Prefs": "T", version
; 2, numDrives, driveType x 4 (DRV_* bits), clkFmt (the Clock panel; 0 =
; 12-hour, MM/DD/YY), the rest 0 (more settings to follow in the same file).
; cf_valid keeps them possible: 1-4 drives, unused drives none, used
; drives a known type, and 3 drives at most when any is double sided
; (its side select is drive 3's line).
;----------------------------------------------------------------------
cf_init         ldx     #cf_dflt
cf_set          ldy     #numDrives
                ldb     #5
cfi_l           lda     ,x+
                sta     ,y+
                decb
                bne     cfi_l
cf_valid        ldx     #driveType
                lda     numDrives
                beq     cfv_1
                cmpa    #4
                bls     cfv_2
cfv_1           lda     #1              ; (2026-11-03: one drive
                sta     numDrives       ;   unless set otherwise)
cfv_2           clrb
cfv_l           cmpb    numDrives       ; unused: none; used: a type
                blo     cfv_u
                clr     b,x
                bra     cfv_n
cfv_u           lda     b,x
                bita    #DRV_TRACKS
                beq     cfv_d
                anda    #DRV_TRACKS|DRV_DS|DRV_35IN|DRV_KIND
                sta     b,x
                bra     cfv_n
cfv_d           lda     #DRV_SS35
                sta     b,x
cfv_n           incb
                cmpb    #4
                blo     cfv_l
                lda     numDrives       ; 4 drives: none double sided
                cmpa    #4
                bne     cfv_x
                clrb
cfv_ds          lda     b,x
                bita    #DRV_DS
                bne     cfv_3
                incb
                cmpb    #4
                blo     cfv_ds
                bra     cfv_x
cfv_3           lda     #3
                sta     numDrives
                clr     3,x
cfv_x           rts

cf_load         ldd     #0              ; (0.548) the cartridges placed: none
                std     mpiCfg          ;   until TIGER Prefs says (40-41)
                std     sndCfg          ; (0.606) the sound device: found (42-43)
                std     sndCfg+2        ; (0.612) the software voice (44-45)
                sta     uiNoAsk         ; (0.631) every question asked (46)
                ldx     #cf_file
                stx     <r6
                lbsr    k_FindFile
                bcs     cfl_x
                ldd     #48
                std     <r2
                ldx     #fileHeader     ; (a buffer nothing needs now)
                stx     <r7
                lbsr    k_ReadFile
                bcs     cfl_x
                lda     fileHeader
                cmpa    #'T
                bne     cfl_x
                lda     fileHeader+1    ; version 2 (1 had the kinds as
                cmpa    #2              ;   one number: the defaults then)
                bne     cfl_x
                lda     fileHeader+7    ; the clock's format (0 in older
                anda    #CLK_24H|CLK_DMY|CLK_YMD ; files: the defaults)
                cmpa    #CLK_DMY|CLK_YMD
                blo     cfl_c
                clra
cfl_c           sta     clkFmt
                lda     fileHeader+8+15 ; the Input settings, if saved
                cmpa    #'J             ;   (0.6's layout: the joystick's too)
                bne     cfl_i
                ldx     #fileHeader+8
                ldy     #inpCfg
                ldb     #16
cfl_ic          lda     ,x+
                sta     ,y+
                decb
                bne     cfl_ic
cfl_i           ldx     #fileHeader+24  ; the video driver's settings
                ldy     #vidCfg
                ldb     #8
cfl_v           lda     ,x+
                sta     ,y+
                decb
                bne     cfl_v
                ldd     fileHeader+40   ; the cartridges' slots (Settings >
                std     mpiCfg          ;   Multi-Pak)
                ldd     fileHeader+42   ; the sound device (Settings > Sound)
                std     sndCfg
                ldd     fileHeader+44   ; (0.612) the software voice
                std     sndCfg+2
                lda     fileHeader+46   ; (0.631) the questions not to ask
                sta     uiNoAsk
                ldx     #fileHeader+2
                lbra    cf_set
cfl_x           rts

                ifdef   DRVA            ; drive A as the boot disk it is built
cf_dflt         fcb     1,DRVA,DRV_NONE,DRV_NONE,DRV_NONE ; for (720K: $0F,
                else                    ;   360K: $06; the Makefile), else
cf_dflt         fcb     1,DRV_SS35,DRV_NONE,DRV_NONE,DRV_NONE ; 156K
                endc
cf_file         fcn     "TIGER Prefs"

;----------------------------------------------------------------------
; The software clock (2026-10-31): GEOS's date and time
; variables, counted from the 60 Hz VSYNC as OS-9 does on the CoCo; an RTC
; driver can set them later. Forgotten at power-off; set.
;----------------------------------------------------------------------
clk_default     fcb     26,1,1,12,0,0,0,0 ; 1/1/26 12:00:00 until set
clk_tick        inc     clk_frac
                lda     clk_frac
                cmpa    tickRate        ; (50 on PAL: the clock keeps time)
                blo     ct_x
                clr     clk_frac
                inc     seconds
                lda     seconds
                cmpa    #60
                blo     ct_x
                clr     seconds
                inc     minutes
                lda     minutes
                cmpa    #60
                blo     ct_x
                clr     minutes
                inc     hour
                lda     hour
                cmpa    #24
                blo     ct_x
                clr     hour
                inc     day
                ldb     month           ; days in this month
                cmpb    #2
                bne     ct_dim
                lda     year            ; February: 29 when year % 4 = 0
                anda    #3              ;   (right for 2001-2099)
                bne     ct_dim
                lda     #29
                bra     ct_cmp
ct_dim          ldx     #clk_mdays-1
                lda     b,x
ct_cmp          cmpa    day
                bhs     ct_x
                lda     #1
                sta     day
                inc     month
                lda     month
                cmpa    #13
                blo     ct_x
                lda     #1
                sta     month
                inc     year
                lda     year
                cmpa    #100
                blo     ct_x
                clr     year
ct_x            rts
clk_mdays       fcb     31,28,31,30,31,30,31,31,30,31,30,31

;----------------------------------------------------------------------
; Interrupts
;----------------------------------------------------------------------
                include "hw_irq.asm"

;----------------------------------------------------------------------
; InterruptMain ($C100): GEOS frame/timer interrupt routine
;----------------------------------------------------------------------
k_InterruptMain
                lbsr    m_irq
                ; advance random seed
                ldd     random
                lsra
                rorb
                eora    #$B4
                std     random
                rts

;----------------------------------------------------------------------
; FirstInit ($C271): Part of GEOS bootup process
;----------------------------------------------------------------------
k_FirstInit     lbsr    hw_init
                lbsr    kb_init
                lbsr    scr_init
                jsr     OpenDisk
                rts

;----------------------------------------------------------------------
; ToBasic ($C241): Return to Color BASIC
;----------------------------------------------------------------------
                include "hw_basic.asm"

;----------------------------------------------------------------------
; Panic ($C2C2): Draw system error alert with calling address and halt
;----------------------------------------------------------------------
k_Panic         orcc    #CC_I|CC_F
                ldd     ,s              ; return address
                subd    #3
                leax    panic_addr,pcr
                bsr     panic_fmt_hex
                ldd     #0              ; the panic box is the Kernal's own
                std     appBase         ;   table: absolute pointers
                leax    dlg_panic,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     k_warm

panic_fmt_hex   pshs    d
                tfr     a,b
                bsr     pfh_byte
                puls    d
                tfr     b,a
                tfr     a,b
                bsr     pfh_byte
                rts

pfh_byte        pshs    b
                lsrb
                lsrb
                lsrb
                lsrb
                bsr     pfh_nibble
                puls    b
                andb    #$0F
                bsr     pfh_nibble
                rts

pfh_nibble      cmpb    #9
                bls     pfn_dig
                addb    #'A'-'0'-10
pfn_dig         addb    #'0
                stb     ,x+
                rts

dlg_panic       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,36
                fdb     panic_str
                fcb     OK,16,70
                fcb     0

panic_str       fcb     BOLDON
                fcc     "System error near $"
panic_addr      fcc     "0000"
                fcb     0

;----------------------------------------------------------------------
; Test screen
;----------------------------------------------------------------------
; The start-up screen: the desk's grey (GEOS pattern 2: even rows $55, odd
; rows $AA, as the deskTop draws it), as C64 GEOS starts; it was white, which
; flashed before the deskTop's grey (2026-11-01)
scr_init        pshs    y
                ldx     #SCREEN
si_pr           ldy     #16
                ldd     #$5555
si_a            std     ,x++
                leay    -1,y
                bne     si_a
                ldy     #16
                ldd     #$AAAA
si_b            std     ,x++
                leay    -1,y
                bne     si_b
                cmpx    #SCREEN+SCREEN_SIZE
                blo     si_pr
                puls    y,pc



;----------------------------------------------------------------------
; Modules
;----------------------------------------------------------------------
                include "hw.asm"

;----------------------------------------------------------------------
; Reset landing pad ($A027). On reset the CPU always takes its vector
; from the ROM, which points at Color BASIC's reset routine. If the SAM
; keeps all-RAM mode through the reset, that address is RAM, so the CPU
; runs whatever the Kernal has there. This JMP catches it and warm-starts
; through k_land instead of executing mid-instruction. The fill fails the
; build if the modules above ever grow past the pad.
; Kept unconditional by the decision (2026-10-29). On a standard
; board the reset circuit clears the SAM control register and releases SAM
; reset before the MPU ("The FACTS", SAM External Reset, diode D3), so map
; type returns to 0 and $A027 is ROM again; the pad is for modified boards
; and turns a hard crash into a clean warm start either way.
;----------------------------------------------------------------------
                fill    $12,BASIC_RESET-*   ; pad up to the landing pad
landing_pad     equ     *                   ; must = BASIC_RESET (kcheck.py)
                jmp     k_land
                include "hw_vsync.asm"

; mdl_nw (2026-12-22): B pages for the module being loaded (mm_new); the
; Display Manager at the pool's top (mm_newtop): on a MOOH or Color
; Computer 3 it maps their blocks into the window at $2000-$3FFF, and the
; pool's bottom is inside it; on a stock 64K (2026-12-27) it was left idle
; at the bottom, the deskTop read in above it, the room in two pieces
mdl_nw          ldx     mdl_d
                cmpx    #td_desc
                beq     mdl_nt
                cmpx    #dc_desc        ; (2026-12-28: "Display Calls" as well)
                lbne    mm_new
mdl_nt          lbra    mm_newtop

; vm_gone (2026-12-28): the running program's code in banks is given up, with
; the VM Manager (or VM Core) and the far calls: another program starts, or the
; deskTop goes to make room
vm_gone         lda     vm_desc+MD_H
                inca
                beq     vmg_x
                ldx     mdl_d           ; (md_load may be at work: it lets the
                ldb     mdl_ix          ;   deskTop go for the module it reads)
                pshs    b,x
                lbsr    k_vmrst
                puls    b,x
                stx     mdl_d
                stb     mdl_ix
                lda     #$FF
                sta     fc_cur
                lbsr    wlx_w           ; (the window's own memory)
                lbra    mua_m
vmg_x           rts

; lda_new (0.608, for LdDeskAcc): B = pages for a desk accessory -> A = a
; handle, carry clear. No room: File Tools and the UI Library let go first
; (read again when next called), and only then, if still short, the
; deskTop (LdDeskAcc's own step): on a 64K CoCo 2 the deskTop, File Tools
; and the UI Library left 4 pages, so Settings and the panels sent the
; deskTop away and back (seconds each)
lda_new         pshs    b
                lbsr    mm_newtop       ; (0.693) at the pool's top
                bcc     ldn_x
                ldx     #ft_desc
                lbsr    md_free
                ldx     #ui_desc
                lbsr    md_free
                ldb     ,s
                lbsr    mm_newtop
ldn_x           leas    1,s
                rts

; mdl_find (0.607, for md_load in modstub.asm): the module's file found on
; the system drive (its top folder current); if not there, on the drive
; that was current when it was called (a program on the Productivity disk
; in drive B, its Sound Library and Sprites beside it): the system drive's
; folder put back, that drive's kept in mdl_cd and its top made current
mdl_find        bsr     mdl_ff
                bcc     mdn_x
                lda     mdl_drv
                cmpa    sysDrv
                beq     mdn_nf
                lbsr    cd_ent
                ldd     mdl_cd
                std     2,x
                lda     mdl_drv
                lbsr    k_SetDevice
                lbsr    cd_ent
                ldd     2,x
                std     mdl_cd
                clr     2,x
                clr     3,x
                bsr     mdl_ff
mdn_x           rts
mdn_nf          orcc    #CC_C
                rts
mdl_ff          ldx     mdl_d
                ldx     MD_NAME,x
                stx     <r6
                lbra    k_FindFile

; AddTicks (TIGER, 0.606): D = 60ths (50ths on PAL) that went by with
; interrupts off: the VSYNC count and the clock put right (the sound
; manager's software synthesis runs with them off)
k_AddTicks      pshs    d
at_l            ldd     ,s
                beq     at_x
                subd    #1
                std     ,s
                ldd     <k_ticks
                addd    #1
                std     <k_ticks
                lbsr    clk_tick
                bra     at_l
at_x            puls    d,pc

                include "graph.asm"
                include "saveunder.asm"     ; the save-under area (0.525: no back screen)
                include "font.asm"
                include "mouse.asm"
rs_fs           fcb     0               ; (0.678) the drive's disk is not a
                                        ;   TIGER disk: RS-DOS's geometry set,
                                        ;   OpenDisk refused it (rbf.asm);
                                        ;   the RS-DOS Disk accessory reads it
                include "getstr.asm"        ; (moved down: the high part was full)
                include "start.asm"         ; start-up: cc3_init, cf_boot
                include "xcstub.asm"        ; the disk cache in extended RAM (0.519)
                include "toolstub.asm"      ; the Toolkit's and File Tools' calls (0.517; 0.612: after the pad, room for the sound settings before it)
                include "autostart.asm"     ; Autostart, runtime disks (0.523; 0.612: back in the low part, the 720K driver's room)
                include "icon.asm"          ; (0.690: moved down, the high part's room: 11 bytes were left)
;----------------------------------------------------------------------
; db_fits (DoDlgBox; 2026-11-09: no box the GUI makes may be
; bigger than the save-under area, "refuse"): r2-r4 = the box with its
; shadow. Its bytes (byte columns x rows) within the area: A = $40 for
; sv_push (a box over another may borrow pages of the pool for what does
; not fit beside it). Bigger: refused - the box is not drawn and DoDlgBox
; returns at once, r0L = CANCEL, as if Cancel were pressed (its program,
; fixed, makes it smaller or pages it). SV_FIT: the area less an entry's
; head and the one-byte "TW" of an accessory below it. (0.568,
; 2026-11-10) A bigger box is allowed when the program under it has a
; recoverVector: what extended RAM or the pool cannot keep, it redraws
; (the deskTop redraws itself; let go, it is read again).
;----------------------------------------------------------------------
SV_FIT          equ     SV_END-SV_BUF-16
db_fits         lbsr    sv_size
                cmpd    #SV_FIT
                bls     dbf_ok
                lda     sv_xon          ; (0.682) a MOOH or CoCo 3 with a
                cmpa    sv_nbk          ;   snapshot block free: any size
                blo     dbf_ok
                lbsr    sv_try          ; (0.719) bigger: pool pages free for
                bcs     dbf_no          ;   it, else (0.568) the program under
                                        ;   it can redraw what is lost
dbf_ok          lda     #$40            ;   (the deskTop can:
                rts                     ;   2026-11-10)
dbf_no          lda     #CANCEL         ; refused
                sta     sysDBData
                ldd     #0              ; a one-row entry, for the box's
                std     <r2             ;   closing to take back
                lbsr    sv_push
                leas    2,s
                lbra    k_RstrFrmDialogue

; th_get (2026-12-27; include/thistle.inc), at a cold start, before the tables
; are cleared over it: the block of the boot manager Thistle, if it started
; TIGER, kept in th_blk (its first byte 0: none)
th_get          clr     th_blk
                ldx     #THB_AT
                ldd     ,x
                cmpd    #$5448          ; "TH"
                bne     thg_x
                clra
                ldb     #THB_SIZE
thg_s           adda    ,x+             ; (all of it sums to 0)
                decb
                bne     thg_s
                tsta
                bne     thg_x
                ldx     #THB_AT
                ldy     #th_blk
                ldb     #THB_KEEP
thg_c           lda     ,x+
                sta     ,y+
                decb
                bne     thg_c
thg_x           rts
th_blk          zmb     THB_KEEP
; (2026-12-28: here again, the 360K driver's room in the high part)
s_vmmod         fcn     "VM Manager"
s_vcmod         fcn     "VM Core"
s_vxmod         fcn     "VM Streams"
s_fcmod         fcn     "Far Calls"
kernal_lo_end   equ     *               ; must stay below BUS_HOLE (kcheck.py)

;----------------------------------------------------------------------
; The $BFE0-$BFFF bus hole: padding in the image, never used. The high
; part of the Kernal continues at $C000 (up to $FEFF).
;----------------------------------------------------------------------
                fill    $FF,BUS_HOLE_END-*
kernal_hi       equ     *               ; = $C000
                include "graph2.asm"
                include "util.asm"
                include "disk.asm"
                include "kbd.asm"           ; (after the pad: room there)
                include "rbf.asm"
                include "files.asm"
                include "mainloop.asm"
                include "menu.asm"
                include "dlgbox.asm"
                include "uidraw.asm"        ; TIGER's UI: RoundBox (0.525)
                include "modstub.asm"       ; (moved up: the low part was full)
                include "fontx.asm"         ; fonts in extended RAM (0.598)

; (2026-12-20: moved up from the low part, room there for the DvDirty hook)
s_vtmod         fcn     "VM Text"    ; (0.704, from modstub.asm: room in
s_vidmod        fcn     "Video"         ;   the high part for UpperMap)
s_fsmod         fcn     "File Selector"
s_mpmod         fcn     "Maps"          ; (0.706)
; (0.745) ErrorBox's and ErrorText's (modstub.asm) here: room
k_ErrorText     stx     er_code
                pshs    u
                ldb     #1*2
                bsr     erb_go
                puls    u
                lbcc    erb_x
                bsr     erb_num
                lbsr    erb_x
                orcc    #1
                rts
erb_go          pshs    d,x,y,u
                ldx     #er_desc
                lbra    md_go
; "Error 13" at U
erb_num         pshs    u
                ldx     #s_errn
ern_c           lda     ,x+
                sta     ,u+
                bne     ern_c
                leau    -1,u
                ldb     er_code+1
                lda     #100
                bsr     ern_d
                lda     #10
                bsr     ern_d
                addb    #'0
                stb     ,u+
                clr     ,u
                puls    u,pc
ern_d           pshs    a
                clra
ernd_l          cmpb    ,s
                blo     ernd_w
                subb    ,s
                inca
                bra     ernd_l
ernd_w          leas    1,s
                tsta                    ; (a leading 0 left out: U at "Error ")
                bne     ernd_p
                pshs    d
                ldd     4,s             ; (the start, + "Error ")
                addd    #6
                pshs    d
                cmpu    ,s++
                puls    d
                beq     ernd_x
ernd_p          adda    #'0
                sta     ,u+
ernd_x          rts
er_desc         fcb     $FF,2
                fdb     s_ermod
                zmb     2*2
er_code         fdb     0
er_buf          zmb     10
er_dlg          fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,30,a2
                fcb     OK,2,72
                fcb     0
s_errn          fcn     "Error "
s_ermod         fcn     "Error Messages"
vid_desc        fcb     $FF,17          ; (2026-12-26: all 17 of Video's
                fdb     s_vidmod        ;   routines, not the first 6: the
                zmb     2*17            ;   Display Manager calls 6, VidPalette,
                                        ;   and 7, VidMap, through md_go, which
                                        ;   read past the 6 into fs_desc)
fs_desc         fcb     $FF,$A0+5       ; (0.740: block C on a MOOH or CoCo 3,
                                        ;   beside the VM Manager; else the pool)
                fdb     s_fsmod
                zmb     2*4
mp_desc         fcb     $FF,4           ; (0.706) Maps: UpperMap, ATask, out,
                fdb     s_mpmod         ;   (0.708) ARun
                zmb     2*4

; A CoCo 3's ROM vectors point at $FEEE-$FEFF, where its BASIC keeps jumps
; to the CoCo 2's secondary vectors at $0100; the image covers that page
; (whole sectors), so the same jumps are part of it.
DRV_AREA        equ     *               ; the disk driver (0.543: drvif.inc),
                fill    $FF,$FEEE-*     ;   put over this by the boot image
                jmp     SV_SWI3         ; $FEEE SWI3
                jmp     SV_SWI2         ; $FEF1 SWI2
                jmp     SV_FIRQ         ; $FEF4 FIRQ
                jmp     SV_IRQ          ; $FEF7 IRQ
                jmp     SV_SWI          ; $FEFA SWI
                jmp     SV_NMI          ; $FEFD NMI
kernal_end      equ     *
