; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; thistle.inc (2026-12-27) - the Thistle Information Block: what the boot
; manager that started TIGER found and was told about the machine. 64 bytes
; at THB_AT when a system gets control, "THST" first, all of them summing to
; 0; Thistle's docs/info-block.md is the reference. The Kernal keeps its
; first THB_KEEP bytes at a cold start (th_blk; its first byte 0: started
; some other way). A value not known here means "unknown".
;----------------------------------------------------------------------
THB_AT           equ     $01DA
THB_SIZE         equ     64
THB_KEEP         equ     55
THB_VER          equ     4               ; 1 or more
THB_MACH         equ     6               ; 0 Color Computer 1/2, 1 a 3, 2 other
THB_CPU          equ     7               ; 0 6809, 1 6309
THB_RAM          equ     8               ; (2) K
THB_HZ           equ     10              ; 50 or 60
THB_MPI          equ     11              ; a Multi-Pak: 0, 1
THB_SLOTS        equ     12              ; (4) what is in each
; what the user sets in Thistle's Setup (THB_SAVED says if anyone did)
THB_BAUD         equ     16              ; the printer's: 0-5 300 to 9600
THB_PORT         equ     17              ; the serial port: 0 a printer, 1
                                        ;   DriveWire, 2 a modem, 3 nothing
THB_STEP         equ     18              ; the drives: 0-3 30, 20, 12, 6 ms
THB_TRKS         equ     19              ;   0-2 35, 40, 80 tracks
THB_SIDES        equ     20              ;   sides - 1
THB_NDRV         equ     21              ;   how many - 1
THB_PTR          equ     22              ; 0 joystick, 1 mouse, 2 hi-res
                                        ;   adapter, 3 CoCo Max
THB_SND          equ     23              ; 0 built in, 1 Speech/Sound, 2
                                        ;   Orchestra-90, 3 Games Master
THB_DRIVE        equ     25              ; the drive started from (0-3)
THB_MON          equ     26              ; 0 RGB, 1 composite
THB_DATE         equ     32              ; month, day, year (2 digits), hour,
                                        ;   minute, second
THB_TYPED        equ     38              ; bit 0 the date was typed, 1 the time
THB_KIND         equ     39              ; (version 2) the device started from:
                                        ;   0 not said, 1 a drive of the disk
                                        ;   ROM's, 2 IDE, 3 CoCo SDC, 4
                                        ;   DriveWire, 5 MOOH SD, 6 virtual
                                        ;   hard disk, 7 ROM cartridge
THB_LBA          equ     40              ; (version 2, 4) the volume's first
                                        ;   sector on it
THB_SAVED        equ     44              ; (version 3) not 0: the user has saved
                                        ;   the settings at least once
THB_SKIP         equ     45              ; (version 4) what the user keeps back
                                        ;   from this system: bit 0 the clock
                                        ;   (32-38), 1 the hardware (6-15, 24,
                                        ;   30, 31, 46-48), 2 the settings (16,
                                        ;   17, 22, 23, 26). The drives' (18-21)
                                        ;   are always given
THB_HWID         equ     46              ; (version 4, 2) another number: other
                                        ;   hardware
THB_HW2          equ     48              ; (version 4) bit 0 a DS1315 clock, 1 an
                                        ;   emulator's hard drive
THB_LIST         equ     49              ; (version 5, 2) the address of the list of
                                        ;   drives and video; 0 none (yet)
THB_ID           equ     51              ; (version 5, 4) this Thistle's own number,
                                        ;   as on its disk; 0 none yet
; TIGER Prefs: the switches for what is taken at each start, a bit each
P_THSW           equ     62              ; 1: off, TIGER's own
P_THAP           equ     63              ; 1: put in place from Thistle
TS_CLK           equ     $01             ; the date and time
TS_CART          equ     $02             ; the cartridges
TS_PRN           equ     $04             ; the printer and the serial port
TS_SND           equ     $08
TS_PTR           equ     $10             ; the joystick or mouse
TS_MON           equ     $20
