; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; driver.inc - the driver standard (docs/driver-standard.md, 2026-12-28).
; A driver is two modules: the low part (near memory, the hardware) and the
; full part (far memory where there is any: settings, features, slow work;
; it never touches a port). Both begin, after the module's header, with the
; same card, and find each other by the pipe name in it: the full part's
; file has that name.
;----------------------------------------------------------------------
DRC_ID          equ     0               ; "DR"
DRC_VER         equ     2               ; this standard's version
DRC_CLASS       equ     3               ; MC_ (module.inc)
DRC_KIND        equ     4               ; which of its class
DRC_MACH        equ     5               ; DRM_: the machines it is for
DRC_FLAGS       equ     6               ; DRF_
DRC_CONN        equ     7               ; DRB_: how it is connected
DRC_NAME        equ     8               ; its pipe's name, 0 after it
DRV_VERSION     equ     1
DRM_CC2         equ     1               ; Color Computer 1, 2
DRM_CC3         equ     2
DRM_DRAGON      equ     4
DRM_MOOH        equ     8               ; needs one
DRB_BUILTIN     equ     0               ; inside the computer
DRB_CART        equ     1               ; the cartridge slot, or a Multi-Pak's
DRB_SERIAL      equ     2               ; the serial port
DRB_JOYSTICK    equ     3               ; a joystick port
DRB_CASSETTE    equ     4
DRB_DEVICE      equ     5               ; through another device
DRF_IRQ         equ     1               ; uses interrupts
DRF_WAITS       equ     2               ; the machine waits while it works
DRF_RSVD4       equ     4               ; (kept free: no driver changes the speed)
DRF_NOFULL      equ     8               ; it has no full part
DRF_FULL        equ     128             ; this is a full part

; the low part's exports: three for every class, then the class's
DRL_FIND        equ     0               ; carry set: it isn't there
DRL_START       equ     1               ; X = its settings. Carry set, X = the
                                        ;   error: nothing has changed
DRL_STOP        equ     2               ; everything given back
DRL_CLASS       equ     3
; display's
DRL_HIDE        equ     3               ; a full-screen program comes,
DRL_SHOW        equ     4               ;   and goes
DRL_COLOURS     equ     5               ; the monitor or the palette changed
DRL_PUT         equ     6               ; a piece of one row, in groups of 8 dots, 1
DRL_GET         equ     7               ;   bit a dot, 1 = black: A the row, B the
DRL_COPY        equ     8               ;   first group, X how many, Y the dots
                                        ;   (COPY: from this row), U for PUT which
                                        ;   of them. Inside the screen always;
                                        ;   every register kept
DRL_SCREEN      equ     9               ; X = what it shows, as it is now:
DSC_WIDTH       equ     0               ; (2) dots across
DSC_ROWS        equ     2               ; (2)
DSC_COLS        equ     4               ; (2) colours
DSC_BPR         equ     6               ; (2) bytes a row
DSC_BITS        equ     8               ; bits a dot
DSC_NB          equ     9               ; 8K blocks it takes
DSC_B0          equ     10              ; the first (0: not on)
DSC_FLIP        equ     11              ; nonzero: two screens
DRL_FILL        equ     10              ; A = a color, 0-15 (docs/driver-standard.md, 5), the rectangle r2L,
                                        ;   r2H, r3, r4. Every register kept
DRL_TEXT        equ     11              ; text from now on: A = the letters'
                                        ;   color, B = what is behind them (bit
                                        ;   7: nothing, what is there stays)
DRL_FILL256     equ     12              ; as FILL, A = the color itself, RRRGGGBB:
                                        ;   only where DSC_COLS says 256
DRL_THEME       equ     13              ; (2026-12-30) X = the theme's extras (theme.inc XT_),
                                        ;   0: the driver's own colors again

; the full part's exports, the same for every class; the class's follow
DRX_FEATURES    equ     0               ; X = a buffer, D its size, U = the low
                                        ;   part's card -> the settings table in
                                        ;   it (docs/drivers.md, 2), Y = the
                                        ;   pages' names there (0: none)
DRX_APPLY       equ     1               ; A = the setting that changed
DRX_INFO        equ     2               ; X = a buffer, D its size, U the card ->
                                        ;   who it is, for the control panel: DRI_
DRX_PANEL       equ     3               ; its own page, drawn and run by it: A = 0
                                        ;   draw (r2L-r4: its place, blank), 1 a
                                        ;   click (r3, r2L), 2 a key (B), 3
                                        ;   closing. Carry
                                        ;   set and INV_PARAM: it has none, the
                                        ;   system draws one from FEATURES, INFO
DRX_STATUS      equ     4               ; X = a buffer, D its size, U the card ->
                                        ;   how it is now, in lines: a label and
                                        ;   a value each, both ended by 0; an
                                        ;   empty label ends them
DRX_ACTION      equ     5               ; a button (ST_BUTTON in FEATURES)
                                        ;   pressed: A = its number, X = a
                                        ;   buffer, Y its size, U the card ->
                                        ;   what to say in it (empty: nothing)
DRX_CLASS       equ     6               ; the class's own start here
; video's
DRX_MODES       equ     DRX_CLASS       ; X = a buffer, D its size, U the card
                                        ;   -> the screen modes in it: a count,
                                        ;   6 bytes each (drivers/vidfull.asm)

; DRX_INFO's record: places from its start, 0 for what isn't there
DRI_NAME        equ     0               ; (2) its name, 0 after it
DRI_MAKER       equ     2               ; (2) who made the hardware or the driver
DRI_TEXT        equ     4               ; (2) a line or two about it
DRI_ICON        equ     6               ; (2) a small picture: fcb bytes a row,
DRI_LOGO        equ     8               ; (2) a large one:     rows, then the dots
DRI_MINW        equ     10              ; (2) its own page needs a screen this
DRI_MINH        equ     12              ; (1)   wide and high (0: it has none)
DRI_SIZE        equ     13              ; the texts and pictures after it

; DRIVER_CARD class,kind,machines,flags,connection ; then the name: fcn "Class.Name"
DRIVER_CARD     macro
                fcc     "DR"
                fcb     DRV_VERSION,\1,\2,\3,\4,\5
                endm
