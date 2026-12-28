; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
; module.inc - the OS-9-style module header TIGER puts on loadable code
;
; Coding rule 9: "An OS-9-style module header on loadable code: sync
; marker, size, name, type, entry offset and CRC." The layout and the
; constants below are the real OS-9 ones, taken from NitrOS-9's os9.d
; (refs/nitros9/os9.d), not an approximation: a TIGER module is a valid
; OS-9 module, so OS-9 tools can read our disks as the design document
; intends ("NitrOS-9 and the existing CoCo tools can read the file area
; of our disks, and we can read theirs").
;
; Header, 9 bytes, the same for every module type:
;
;   +0  fdb  $87CD        sync marker
;   +2  fdb  size         whole module in bytes, header and CRC included
;   +4  fdb  name         offset from the module start to its name
;   +6  fcb  type         type in the high nibble, language in the low
;   +7  fcb  revs         attributes and revision
;   +8  fcb  parity       header parity: the other eight bytes EORed, complemented
;
; Program and driver modules continue, as OS-9 does:
;
;   +9  fdb  exec         offset from the module start to the entry point
;   +11 fdb  mem          stack the module needs, in bytes
;
; A TIGER driver adds its class and the Kernal version it needs, in the
; type-dependent area OS-9 leaves to the module:
;
;   +13 fcb  class        MC_VIDEO, MC_INPUT, MC_DISK, MC_PRINTER...
;   +14 fcb  minver       lowest Kernal version this driver works with
;
; The last three bytes of a module are its 24-bit CRC, as in OS-9.

M_ID            equ     0               ; offsets into the header
M_SIZE          equ     2
M_NAME          equ     4
M_TYPE          equ     6
M_REVS          equ     7
M_PARITY        equ     8
M_IDSIZE        equ     9               ; the common header ends here
M_EXEC          equ     9               ; program and driver modules
M_MEM           equ     11
M_PRGSIZE       equ     13              ; a program module's header, through M_MEM
M_CLASS         equ     13              ; TIGER drivers
M_MINVER        equ     14

M_ID1           equ     $87             ; os9.d: M$ID1
M_ID2           equ     $CD             ; os9.d: M$ID2
M_SYNC          equ     $87CD

; Module types: OS-9's own codes (os9.d), high nibble. The low nibble is
; the language; 1 is 6809 object code.
MT_PRGRM        equ     $10             ; an application
MT_SBRTN        equ     $20             ; an overlay or library module
MT_MULTI        equ     $30             ; several modules in one file
MT_DATA         equ     $40
MT_SYSTM        equ     $C0
MT_FLMGR        equ     $D0
MT_DRIVR        equ     $E0             ; a driver
MT_DEVIC        equ     $F0
ML_6809         equ     $01             ; language: 6809 object code

; TIGER driver classes, for M_CLASS. The design document's driver list.
MC_VIDEO        equ     1
MC_INPUT        equ     2
MC_DISK         equ     3
MC_PRINTER      equ     4
MC_SERIAL       equ     5
MC_SOUND        equ     6
MC_CLOCK        equ     7
; (2026-12-28; docs/driver-standard.md, 3) by what the hardware does
MC_DISPLAY      equ     MC_VIDEO
MC_STORAGE      equ     MC_DISK
MC_MEMORY       equ     8
MC_NETWORK      equ     9
MC_EXPANSION    equ     10              ; a Multi-Pak
MC_OTHER        equ     127

; CRC constants, from os9.d (CRCCon1, CRCCon23): the 24-bit polynomial
; OS-9 uses, $800FE3.
M_CRCCON1       equ     $80
M_CRCCON23      equ     $0FE3
