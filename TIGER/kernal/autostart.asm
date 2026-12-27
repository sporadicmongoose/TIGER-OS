; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; autostart.asm - Autostart and runtime disks (0.523; docs/boot-and-
; drivers.md section 15, decided 2026-11-08).
;
; A plain file "Autostart" (in the boot disk's top folder) holds the name
; of the program to start instead of the deskTop, on its first line. At
; start-up as_boot reads it; EnterDeskTop then loads that program the
; first time. A disk with an Autostart and no "DESK TOP" is a runtime disk
; (TigerWRITE's): when its program ends (EnterDeskTop), TIGER goes back to
; Disk BASIC.
;----------------------------------------------------------------------
as_go           fcb     0               ; the Autostart program still to start
as_rt           fcb     0               ; a runtime disk: quitting is BASIC
as_name         zmb     17

; (0.675: as_boot, Autostart read at start-up, is in apps/startup.asm)

; as_load (EnterDeskTop): the Autostart program the first time (carry
; set if it could not be loaded: the deskTop then); on a runtime disk,
; after it: Disk BASIC
as_load         tst     as_go
                beq     asl_rt
                clr     as_go
                ldx     #as_name
                stx     <r6
                lbsr    k_GetFile       ; (returns only if it failed)
                tst     as_rt
                bne     as_basic
                orcc    #CC_C
                rts
asl_rt          tst     as_rt
                bne     as_basic
                orcc    #CC_C
                rts

; as_basic: back to Disk BASIC, as after a power-up (the ROMs in, the
; MMUs as at reset, BASIC's warm-start hook not ours)
as_basic        orcc    #CC_I|CC_F
                lbsr    dk_off          ; drive motors off (the driver's)
                clr     RSTFLG          ; (a cold start: BASIC's own)
                lda     mmuKind
                cmpa    #1
                bne     asb_3
                clr     MOOH_INIT0      ; a MOOH: its MMU off
asb_3           ldx     #$0400          ; the switch runs from low RAM: the
                ldd     #$B7FF          ; ROMs replace this code at $8000 up
                std     ,x              ;   sta SAM_TYC
                ldd     #$DE6E          ;   jmp [$FFFE]
                std     2,x
                ldd     #$9FFF
                std     4,x
                lda     #$FE
                sta     6,x
                jmp     ,x              ; (the text screen: BASIC clears it)

; dvs_no (2026-12-27): dv_sum's refusal (kernal/module.asm; here for the room):
; dk_rw's caller gets the error, and no driver is called
dvs_no          puls    d,x
                leas    2,s             ; (dk_rw's own return)
                ldx     #DEV_NOT_FOUND
                orcc    #CC_C
                rts
