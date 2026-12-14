; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; iolib.inc - calling TIGER's I/O Library (apps/iolib.asm; 0.570, the
; user, 2026-11-11: what the disk programs each did their own way, in one
; place; loaded on demand like the UI Library, let go at EnterDeskTop).
;
;   IO  IO_GETMEM      (the macro: JSR IOCall / FCB n)
;
; Every register goes in as the caller left it. The calls:
;
;   IO_GETMEM  A = the most base memory to take (pages = sectors), B =
;              the most VM (8K pages, 32 sectors each), X = two drives
;              whose swap files must not be used ($FF: none): the memory
;              for a copy's passes, coding rule 13 in one place: VM asked
;              for first (the VM Manager loads before base memory is
;              measured), then base memory, what is free less a margin.
;              The MOOH's blocks count; a swap file on a floppy does not
;              (no faster than the drives); a swap file on one of the two
;              drives: no swap file is used at all (the copy would write
;              over it). D = the sectors a pass holds. Carry set: none.
;   IO_FREEMEM all of it back.
;   IO_RDSEC   D = a slot of the pass (0 .. IO_GETMEM's D - 1), Y = a
;              sector of the open disk: read into the slot. Carry set:
;              X = the error, or X = 0: VM had no room for it (the pass
;              ends at this slot; nothing is wrong).
;   IO_WRSEC   D = a slot, Y = a sector of the open disk: the slot
;              written there. Carry set: X = the error.
;   IO_OPEN    A = a drive: selected and its disk opened (SetDevice,
;              OpenDisk). Carry set: X = the error.
;
; (0.703) The registry (apps/iolreg.asm): named settings, "Section/Key"
; (1-31 characters, e.g. "Sound/Device") with values of 0-128 bytes, in
; "TIGER Registry" on the system drive when it is not a floppy (a hard
; drive, an SD card, DriveWire, FujiNet). On a floppy system there is none:
; the calls return carry set, X = FILE_NOT_FOUND, and TIGER Prefs is used.
; The calls keep the current drive and never touch an open record file.
;   IO_RGET    X = a name, Y = a buffer, B = the most bytes to copy ->
;              B = the value's whole length, the value copied (at most B).
;              Carry set: X = FILE_NOT_FOUND (no such key) or an error.
;   IO_RSET    X = a name, Y = the value, B = its length (0-128): set
;              (nothing written if unchanged). Carry set: X = INSUFF_SPACE
;              (full, or a name or value too long) or an error.
;   IO_RDEL    X = a name: taken out. Carry set: X = FILE_NOT_FOUND.
;   IO_RLIST   X = a start of names ("Sound/"; "" for all), Y = a 32-byte
;              buffer, B = which (0 the first) -> the B-th such key's name
;              in Y. Carry set: X = FILE_NOT_FOUND, no more.
;   IO_RMAKE   the registry made (empty, 2K) if the system drive has none
;              (Start-up does this on a hard drive system).
;   IO_RSYNC   (0.705) TIGER Prefs' settings, as the Kernal holds them, put in
;              by name (Start-up, and the Settings panels after a save).
; (0.705) The registry is "TIGER Registry" in the System folder, protected:
; DeleteFile, RenameFile and MoveFile refuse it (WR_PR_ON).
;   IO_DEVFIND (0.722) B = 0: X = a name ended by 0 or ":" (a legacy letter,
;              a short name such as "HD0", or a volume's name); B = 1: X = a
;              disk ID -> A = the device number, X = its descriptor
;              (include/devtab.inc). Carry set: X = DEV_NOT_FOUND.
;   IO_DEVINFO A = a device number -> X = its descriptor brought up to date
;              (a disk's sector 0 read), Y = its volume name (0-ended).
;   IO_DEVLIST A = where to start -> A = the next device in use, X = its
;              descriptor. Carry set: no more.
;   (The device table is the I/O manager's, apps/ioldev.asm; Start-up makes
;   it. Carry set and X = DEV_NOT_FOUND also when there is none.)
;
; If the library cannot be loaded, a call returns with the carry set and
; X = the error.
;----------------------------------------------------------------------
IO_GETMEM       equ     0
IO_FREEMEM      equ     3
IO_RDSEC        equ     6
IO_WRSEC        equ     9
IO_OPEN         equ     12
IO_RGET         equ     15
IO_RSET         equ     18
IO_RDEL         equ     21
IO_RLIST        equ     24
IO_RMAKE        equ     27
IO_RSYNC        equ     30
IO_DEVFIND      equ     33
IO_DEVINFO      equ     36
IO_DEVLIST      equ     39

IO              macro
                jsr     IOCall
                fcb     \1
                endm
