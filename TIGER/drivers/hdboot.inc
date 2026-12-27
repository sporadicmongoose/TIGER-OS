; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hdboot.inc (2026-12-26) - a hard drive's driver built as the boot driver
; (-DHDBOOT): TIGER started from that drive itself, with no floppy (boot/
; boot.asm -DHDBOOT). Assembled at DRV_AREA. Until the Drivers module has
; moved it, the drive is drive A; then it is the drive of kind DRK_HD. Any
; other letter left on this driver (a floppy's: there is no floppy driver
; here) has no disk. The CoCo SDC's (sdc.asm -DSDCBOOT) works the same way.
;----------------------------------------------------------------------
; hdb_chk: carry set, X = DEV_NOT_FOUND: curDrive is not this drive
hdb_chk         ldb     curDrive
                andb    #3
                lda     dv_flags,pcr
                bita    #DVF_MOVED
                bne     hdb_m
                tstb
                beq     hdb_ok
hdb_no          ldx     #DEV_NOT_FOUND
                orcc    #CC_C
                rts
hdb_m           ldx     #driveType
                lda     b,x
                anda    #DRV_KIND
                cmpa    #DRK_HD
                bne     hdb_no
hdb_ok          andcc   #~CC_C
                rts
hdb_ini         lda     dv_flags,pcr    ; (a warm start: drive A again)
                anda    #~DVF_MOVED
                sta     dv_flags,pcr
                rts
