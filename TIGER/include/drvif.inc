; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; drvif.inc - a disk driver's interface (0.543; 2026-11-09: the
; drivers out of the Kernal, in System/Drivers, loaded as needed).
;
; A driver is assembled at DRV_AREA (the Kernal's end, build/coco2/
; dvsyms.inc) and starts with this table; the Kernal calls it there.
; Registers and r0-r15 as the floppy driver always took them:
;   DV_INIT     start-up and warm start: the hardware to a known state.
;               (2026-12-23) Y = the DA_ table below: where the Kernal of
;               this version keeps what a driver uses
;   DV_ON/OFF   curDrive selected and running / stopped (the block calls'
;               bracket; nothing to do for a server or a hard drive)
;   DV_LIM      B = how many tracks curDrive has (0: none)
;   DV_RW       one sector: r1L the track, r1H the sector (1-18), dk_side,
;               dk_dstep; dv_lsn the same as an LSN; r4 the buffer; dk_wr
;               nonzero to write. Carry set, X = the GEOS error
;   DV_NEWDISK  GEOS's NewDisk (r1L a GEOS track)
;   DV_WTRACK   TIGER's WriteTrack (Format); INCOMPATIBLE if it has none
;   DV_LIVE     (unused since 0.544: the Kernal's dk_live, which a driver
;               sets while it waits for a sector with interrupts on)
;   DV_FLAGS    DVF_RBACK: VerWriteBlock reads a sector back to check it
;   DV_NAME     its name, ended by 0 (System Info)
;----------------------------------------------------------------------
DV_INIT         equ     0
DV_ON           equ     3
DV_OFF          equ     6
DV_LIM          equ     9
DV_RW           equ     12
DV_NEWDISK      equ     15
DV_WTRACK       equ     18
DV_LIVE         equ     21
DV_FLAGS        equ     22
DV_NAME         equ     23
DVF_RBACK       equ     1
; (2026-12-23) DV_INIT's Y: a driver made with these works on with later
; Kernals. It checks DA_ID and DA_ID2, then keeps the addresses (the table
; is gone afterwards). No table: an older Kernal; use nothing of it.
DA_ID           equ     0               ; (2) DA_MAGIC
DA_ID2          equ     2               ; (2) DA_MAGIC2
DA_N            equ     4               ; how many addresses follow
DA_ALSN         equ     5               ; (2) -> the sector to read or write:
                                        ;   3 bytes, partition and all
DA_WR           equ     7               ; (2) -> a byte, nonzero: a write
DA_WDK          equ     9               ; (2) -> a routine to JSR before a
                                        ;   write (the cached copies go)
DA_LIVE         equ     11              ; (2) -> DV_LIVE's byte: set it only
                                        ;   while waiting with interrupts on
DA_MAGIC        equ     $4456           ; "DV"
DA_MAGIC2       equ     $BBA9           ;   and its complement
DVF_HDA         equ     2               ; (0.695) drive A a hard drive image (the
                                        ;   SDC's boot driver): Drivers makes it
                                        ;   kind 4 and so drive C
DVF_MOVED       equ     4               ;   ... and says so here (DV_INIT clears it)

DRV_HEAD        macro                   ; the table, at the driver's start;
                lbra    dk_init         ;   then the driver gives its DV_LIVE
                lbra    dk_on           ;   byte (dk_live), DV_FLAGS and
                lbra    dk_off          ;   DV_NAME (fcn)
                lbra    dk_lim
                lbra    dk_rw
                lbra    k_NewDisk
                lbra    k_WriteTrack
                endm
; the longest driver that may lie at DRV_AREA (2026-12-30): what is above it is
; given away on a stock 64K (apps/kpart2.asm). The floppy's is 909 bytes
DRV_MAX         equ     928
