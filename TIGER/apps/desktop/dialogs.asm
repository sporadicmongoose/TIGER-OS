; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; dialogs.asm - geos > TIGER info: the TIGER Info accessory (apps/
; tigerinfo.asm, a SYSTEM file since 0.6: the deskTop split); its System
; Info button answers through daReply, the panel then run (dt_run_acc)
;----------------------------------------------------------------------
act_about       jsr     GotoFirstMenu
                leax    s_dt_tinfo,pcr
                lbra    dt_run_acc
s_dt_tinfo      fcn     "TIGER Info"
