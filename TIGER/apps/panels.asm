; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; panels.asm - "Panels" (0.541): the settings panels' engine, one module
; shared by Display, Keyboard Mouse and Joystick (2026-11-09: the
; OS draws the UI, programs only describe it). Each of them was this engine
; plus its table; now each is its table, its window and a call:
;     X = the table (0: none), U = its block (include/panels.inc)
;     JSR UICall / FCB PE_RUN
; The Kernal loads this module the first time (kernal/files.asm, pe_desc)
; and EnterDeskTop lets it go, as the UI Library. One panel runs at a time
; (a desk accessory), so its state is kept here; each call starts afresh.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "panels.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "iolib.inc"
                include "aksyms.inc"    ; (0.653) f_cur_fd: a picture; th_blk
                include "thistle.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     pe_exports      ; (the "entry": the export table)
                fdb     256             ; TIGER Prefs' sector
mod_name        fcs     "Panels"
pe_exports      fdb     pe_main

; PE_RUN: X = the table (0: none), U = the panel's block
pe_main         ldd     ,u              ; the block's offsets: addresses
                leay    d,u
                sty     pn_apply,pcr
                ldd     2,u
                leay    d,u
                sty     pn_ttl,pcr
                ldd     4,u
                leay    d,u
                sty     pn_e1,pcr
                ldd     6,u
                leay    d,u
                sty     pn_e2,pcr
                ldd     8,u             ; (0.623) a note before OK, if any
                beq     pm_nn           ;   (0: none)
                leay    d,u
                tfr     y,d
pm_nn           std     pn_note,pcr
                ldd     10,u            ; (2026-12-28) its pages' names, if any
                bne     pm_tn           ;   (0: "Page 1"...)
                leay    s_tabs,pcr
                bra     pm_ts
pm_tn           leay    d,u
pm_ts           sty     pn_tn,pcr
                clr     pn_noted,pcr
                clr     pn_x2,pcr
                clr     pn_x2+1,pcr
                clr     pn_next,pcr
                clr     pn_next+1,pcr
                clr     pn_tb,pcr       ; (0.625: no tabs until two pages)
                lda     #WY0+18
                sta     pn_y0,pcr
                clr     done,pcr        ; (afresh: the last panel's state)
                clr     pn_pg,pcr
                clr     pn_kw,pcr
                clr     pn_nh,pcr
                clr     th_bit,pcr
                lda     #1
                sta     pn_np,pcr
                cmpx    #0
                bne     pe_t
                orcc    #1
                bra     pe_s
pe_t            andcc   #$FE
pe_s            lbsr    p_start
                andcc   #$FE
                rts

                include "panel.inc"
                include "thmark.inc"
                include "setframe.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
