; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; barstyle.inc - bar_style: barStyle (memmap.inc) from the user's choice
; (uiNoAsk's two top bits, UB_*), or by the machine if there is none: the
; task bar with extended RAM and a hard drive, SD card or DriveWire as the
; system drive; else the menu bar, and the task bar over windows only (a stock
; 64K, for now) (2026-12-30). Start-up calls it, and so must the Settings page
; that changes the choice. A, B, X changed; include it once a module.
;----------------------------------------------------------------------
bar_style       ldb     #BS_MENU
                lda     uiNoAsk
                bita    #UB_MENU
                bne     bst_x
                incb                    ; BS_WIN
                tst     mmuKind         ; (the deskTop has no room for the bar on
                beq     bst_x           ;   a stock 64K yet)
                incb                    ; BS_TASK
                bita    #UB_TASK
                bne     bst_x
                lda     sysDrv
                ldx     #driveType
                lda     a,x
                anda    #DRV_KIND
                bne     bst_x
                decb
bst_x           stb     barStyle
                rts
