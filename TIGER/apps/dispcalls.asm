; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; dispcalls.asm - "Display Calls" (2026-12-28): the Display manager's calls for
; programs (iodisp.asm, IOCall 96-125), until then in the Display Manager's
; module, which loads this one on the first of them (tdraw.asm dm_entry) and
; hands it every register as it came; tkIx = the number, $FF: nothing.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "draw3.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     dc_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Display Calls"
dc_exports      fdb     dc_entry

dc_entry        pshs    d,x
                ldb     tkIx
                subb    #96
                bmi     dce_x           ; ($FF: only to be loaded)
                leax    dm_tab,pcr
                abx
                stx     dm_tgt,pcr
                lda     win3            ; (2026-12-28: a GIME screen is mapped in
                sta     dm_win,pcr      ;   the window (VidMap) and stayed there:
                tst     vidFull         ;   a program whose code runs in it came
                bne     dce_1           ;   back to the screen's bytes)
                lbsr    dm_gui_set      ; the GUI's screen: its size as it is now
dce_1           puls    d,x
                jsr     [dm_tgt,pcr]
                pshs    cc,d,x,y
                ldb     dm_win,pcr
                cmpb    win3
                beq     dce_w
                lda     #$FF            ; (VidMap: block B back in the window)
                lbsr    dm_vmap
dce_w           puls    cc,d,x,y,pc
dce_x           puls    d,x
                andcc   #$FE
                rts
dm_tgt          fdb     0
dm_win          fcb     0               ; what the window showed
dm_tab          lbra    dm_blit         ; 96
                lbra    dm_read         ; 99
                lbra    dm_scroll       ; 102
                lbra    dm_fill         ; 105
                lbra    dm_full         ; 108 full screen (DirectDraw's
                lbra    dm_guicall      ; 111   exclusive mode), back
                lbra    dm_palette      ; 114
                lbra    dm_flip         ; 117
                lbra    dm_modes        ; 120
                lbra    dm_vsync        ; 123
                lbra    dm_color        ; 126
                include "iodisp.asm"
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
