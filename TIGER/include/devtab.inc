; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; devtab.inc - the I/O manager's device table (0.722; docs/TIGER-Design-
; Document.md, "Managers and scheduling": device descriptors).
;
; One page, at the pool's top, made by Start-up at every start
; (apps/sudev.asm); devTab (memmap.inc) holds its page, 0 none. A 32-byte
; header, then DEV_MAX descriptors of 32 bytes; a device's number is its
; descriptor's place (0 .. DEV_MAX-1). Read through the I/O Library's
; IO_DEVFIND, IO_DEVINFO and IO_DEVLIST (include/iolib.inc), which check
; the header first. Every kind of device has the same header fields; the
; rest are the kind's (disks only, so far).
;----------------------------------------------------------------------
DEV_MAX         equ     7               ; descriptors in the page
DEV_SIZE        equ     32

; the header (the page's first 32 bytes)
DTH_MAGIC       equ     0               ; "TDEV"
DTH_VER         equ     4               ; the table's format: 1
DTH_N           equ     5               ; descriptors in use
DTH_SIZE        equ     32

; a descriptor
DE_KIND         equ     0               ; DK_ below; 0: a free place
DE_FLAGS        equ     1               ; DF_ below
DE_UNIT         equ     2               ; disks: the drive's slot (0-3)
DE_DRV          equ     3               ; its driver's kind (driveType bits
                                        ;   4-6 by name: DVK_ below)
DE_LTR          equ     4               ; the legacy letter, "A"-"D"; 0 none
DE_FS           equ     5               ; disks: FS_ below (as last read)
DE_SNAME        equ     6               ; the short name, "FD0", "HD0"
                                        ;   (5 at most, 0-ended; 6 bytes)
DE_ID           equ     12              ; disks: the disk's ID (DD.DSK) and
DE_DAT          equ     14              ;   its creation date (DD.DAT, 5): the
                                        ;   volume's identity
DE_TOT          equ     19              ; disks: its sectors (3 bytes)
DE_TRK          equ     22              ; disks: tracks (0: not a floppy's),
DE_SIDES        equ     23              ;   sides,
DE_SPT          equ     24              ;   sectors a track
DE_SWPRI        equ     25              ; a swap area on it: its priority
                                        ;   (higher first); 0 none
DE_PSTART       equ     26              ; a partition's first sector (3;
                                        ;   0: the whole device)
DE_DRVA         equ     29              ; its driver (the Kernal's dv_tab)
DE_ICON         equ     31              ; DI_ below

; (2026-12-19) a printer (DK_CHAR, DE_DRV = DCK_SPRN): its settings, from
; TIGER Prefs 48-51 (Settings > Printer), put here by Start-up
DE_PMODEL       equ     12              ; PM_ below
DE_PBAUD        equ     13              ; 0-4: 600, 1200, 2400, 4800, 9600
DE_PNOBUSY      equ     14              ; 0 wait while its busy line is up,
                                        ;   1 none (always ready)
DE_PLF          equ     15              ; 1: a line feed after each CR
DCK_SPRN        equ     1               ; a printer on the serial port
PM_NULL         equ     0               ; nothing sent (to try printing out)
PM_TEXT         equ     1               ; any printer: text only
PM_EPSON        equ     2               ; Epson ESC/P 8-pin: text, graphics
PM_DMP          equ     3               ; Tandy's own (DMP 100-430, LP VII,
                                        ;   LP VIII...): text, 7-dot graphics
PF_BUSY         equ     $01             ; (PR_OPEN's B) waits for the busy line
PF_LF           equ     $02             ;   a line feed after each CR

; kinds
DK_DISK         equ     1
DK_CHAR         equ     2               ; (to come: step 3)
DK_SOUND        equ     3
DK_VIDEO        equ     4
DK_INPUT        equ     5

; flags
DF_REM          equ     $01             ; removable
DF_RO           equ     $02             ; read-only
DF_SYS          equ     $04             ; the system volume (TIGER runs from it)
DF_SWAP         equ     $08             ; may carry swap
DF_SLOW         equ     $10             ; its driver needs the normal speed
DF_HAND         equ     $20             ; set by hand (Settings), not detected
DF_MEDIA        equ     $40             ; a disk was read in it at the last look
DF_BOOT         equ     $80             ; the boot device

; drivers (driveType's kinds; 0, the boot disk's, is named by its driver)
DVK_FLOPPY      equ     0
DVK_DW          equ     1
DVK_BECKER      equ     2
DVK_IDE         equ     3
DVK_HDIMG       equ     4
DVK_SDC         equ     5
DVK_MOOH        equ     6
DVK_VHD         equ     7               ; (0.740) an emulator's virtual hard disk
DVK_PSG         equ     8               ; (0.746) RAM0, the CoCoPSG's RAM

; file systems
FS_NONE         equ     0               ; not known (no disk, or not read)
FS_RBF          equ     1               ; TIGER's (RBF with the GEOS layer)
FS_RSDOS        equ     2               ; (to come: found by the file manager)
FS_FAT          equ     3               ; (to come)

; icons
DI_FLOPPY       equ     0
DI_FLOPPY35     equ     1
DI_HARD         equ     2
DI_SD           equ     3
DI_NET          equ     4
DI_RAM          equ     5               ; (0.746) a RAM disk
