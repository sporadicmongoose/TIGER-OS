; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; diskdrv.inc - a disk driver for TIGER: the part every driver shares
; (2026-12-23). A driver's own file has its name and its hardware's three
; routines, in this order:
;
;   DRV_NAME    macro               ; the name, for \1 = fcs and fcn
;               \1     "My Drive"
;               endm
;               include "diskdrv.inc"
;   dev_find    ...
;   dev_read    ...
;   dev_write   ...
;               DRV_END             ; always last
;
; TIGER calls the driver through the table at dv_head to read or write one
; 256-byte sector at a time. The files, folders, partitions and caching are
; TIGER's work. This file finds out what is wanted, then calls:
;
;   dev_find    once, at start-up: find the hardware and make it ready.
;               Carry clear: it is there. Carry set: it is not
;   dev_read    read a sector.   A = its number's high byte, X = the low
;   dev_write   write a sector.  16 bits; B = the unit (0 for the first
;               drive that uses this driver, 1 for the second...); Y = the
;               256 bytes. Carry clear: done. Carry set: X = the error
;
; For those three:
;   - the direct page and U must be as they were on the way out;
;   - interrupts are off in dev_read and dev_write. Never wait for ever:
;     count, and answer DEV_NOT_FOUND when nothing comes;
;   - keep your variables in the driver, reached with ,pcr.
;
; The rules for all of it:
;   - TIGER loads the driver anywhere, and MAY MOVE IT once after dev_find.
;     Never keep an address of anything inside the driver;
;   - 768 bytes at most, all told (make checks it).
;----------------------------------------------------------------------
                include "tiger.inc"
                include "drvif.inc"

DRV_END         macro
                fcb     0,0,0           ; the CRC (mkmod.py)
mod_end         equ     *
                endm

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     dv_exp
                fdb     0
mod_name        DRV_NAME fcs            ; the driver's name
dv_exp          fdb     dv_head
dv_head         DRV_HEAD                ; the table of calls (drvif.inc)
                fcb     0               ; DV_LIVE: not used
                fcb     0               ; DV_FLAGS
                DRV_NAME fcn            ; shown by System Info

;----------------------------------------------------------------------
; start-up: Y = where this TIGER keeps what a driver needs
;----------------------------------------------------------------------
dk_init         clr     ready,pcr
                ldd     DA_ID,y         ; an older TIGER gives no table: do
                cmpd    #DA_MAGIC       ;   nothing, and every call answers
                bne     di_x            ;   DEV_NOT_FOUND
                ldd     DA_ID2,y
                cmpd    #DA_MAGIC2
                bne     di_x
                ldd     DA_ALSN,y
                std     a_alsn,pcr
                ldd     DA_WR,y
                std     a_wr,pcr
                ldd     DA_WDK,y
                std     a_wdk,pcr
                pshs    u
                lbsr    dev_find
                puls    u               ; (PULS leaves the carry)
                bcs     di_x
                inc     ready,pcr
dk_on                                   ; (a motor to start and stop: here)
dk_off
di_x            rts

ready           fcb     0               ; 1: the hardware is there
a_alsn          fdb     0               ; -> the sector's number, 3 bytes
a_wr            fdb     0               ; -> nonzero: a write
a_wdk           fdb     0               ; -> the routine to call before one

;----------------------------------------------------------------------
; one sector: r4 = the buffer. Carry set: X = the error
;----------------------------------------------------------------------
dk_rw           tst     ready,pcr
                bne     rw_1
                ldx     #DEV_NOT_FOUND
                orcc    #1
                rts
rw_1            pshs    cc,y,u
                lda     [a_wr,pcr]
                pshs    a
                beq     rw_2
                jsr     [a_wdk,pcr]     ; a write: TIGER's kept copies go
rw_2            orcc    #$50
                bsr     unit            ; B = which of this driver's drives
                ldu     a_alsn,pcr
                lda     ,u
                ldx     1,u
                ldy     <r4
                tst     ,s+
                bne     rw_w
                lbsr    dev_read
                bra     rw_3
rw_w            lbsr    dev_write
rw_3            bcs     rw_e
                puls    cc,y,u
                ldx     #0
                andcc   #$FE
                rts
rw_e            puls    cc,y,u
                orcc    #1
                rts

; B = how many drives before curDrive have the same driver
unit            ldx     #driveType
                ldb     curDrive
                andb    #3
                lda     b,x
                anda    #DRV_KIND
                pshs    a,b             ; 0 the kind, 1 the drive
                clrb
                pshs    b               ; 0 the count, 1 the kind, 2 the drive
un_l            cmpb    2,s
                beq     un_x
                lda     b,x
                anda    #DRV_KIND
                cmpa    1,s
                bne     un_n
                inc     ,s
un_n            incb
                bra     un_l
un_x            puls    b
                leas    2,s
                rts

;----------------------------------------------------------------------
; what else TIGER asks
;----------------------------------------------------------------------
; B = the drive's tracks, as its type says (0: not a floppy)
dk_lim          pshs    a,x
                ldx     #driveType
                ldb     curDrive
                andb    #3
                ldb     b,x
                andb    #DRV_TRACKS
                leax    trk,pcr
                ldb     b,x
                puls    a,x,pc
trk             fcb     0,35,40,80

; a new disk in the drive: ready to read
k_NewDisk       ldx     #driveStatus
                ldb     curDrive
                andb    #3
                abx
                lda     #$C0
                sta     ,x
                ldx     #0
                andcc   #$FE
                rts

; format a track: only floppies have any
k_WriteTrack    ldx     #INCOMPATIBLE
                orcc    #1
                rts

; the driver's own file goes on from here: dev_find, dev_read, dev_write
