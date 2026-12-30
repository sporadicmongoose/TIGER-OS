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
                include "tigergl.inc"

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
                lda     glPage          ; (2026-12-30) a graphics card: does it
                bne     dce_card        ;   do this one? (include/tigergl.inc)
dce_sw          leax    dm_tab,pcr
                abx
                stx     dm_tgt,pcr
                tst     vidFull
                bne     dce_1
                bsr     dm_gui_set      ; the GUI's screen: its size as it is now
dce_1           puls    d,x
                jmp     [dm_tgt,pcr]
dce_x           puls    d,x
                andcc   #$FE
                rts
dce_card        pshs    b
                clrb
                tfr     d,x
                puls    b
                cmpb    GL_LEN,x
                bhs     dce_sw          ; (past its table's end)
                leax    GL_ENT,x
                abx
                tst     ,x
                beq     dce_sw          ; not mine
                stx     dm_tgt,pcr
                bra     dce_1           ; (to its JMP)
dm_tgt          fdb     0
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
