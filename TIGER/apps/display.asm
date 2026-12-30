; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; display.asm - the Display panel of System Settings (
; 2026-11-02): the video driver's settings, as its table lists them (the
; CoCo 2's: black and white or artifact colour, and the colours' phase).
; A desk accessory kept as a SYSTEM file; the panel itself is drawn and
; run by the Panels module (0.541: apps/panels.asm).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "panels.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "driver.inc"
                include "aksyms.inc"    ; (md_go, md_free)

D_TABSZ         equ     480             ; (3 pages with the module)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     D_TABSZ         ; the driver's table
mod_name        fcs     "Display"

; its window, so TIGER keeps only that area while it is open (0.535): "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"            ; (Settings' window: apps/setframe.inc)
                fcb     191,13
                fdb     0,255
da_start        leax    d_tab,pcr       ; (2026-12-28) the video driver's table and
                ldd     #D_TABSZ        ;   its pages' names, into our own memory:
                ldu     vid_desc        ;   only what this machine's screen has
                pshs    u               ; (2026-12-30: the driver, read in for this,
                jsr     VidSettings     ;   goes again: 5 pages in the middle of the
                puls    u               ;   pool, and Panels found no room beside
                pshs    cc,d,x,y        ;   them on a MOOH or Color Computer 3)
                cmpu    #$FF00
                blo     ds_v
                ldx     #vid_desc
                jsr     md_free
ds_v            ldx     #gs_desc        ; (2026-12-30: and the Text Box, 4 pages: a menu
;   worked by the keyboard left it in the middle, and Panels
;   didn't fit below it on a MOOH or Color Computer 3)
                jsr     md_free
                puls    cc,d,x,y
                bcs     ds_no
                tfr     y,d             ; (the names, from pn_par)
                leay    pn_par,pcr
                pshs    y
                subd    ,s++
                std     pn_nm,pcr
                bra     ds_2
ds_no           ldx     #0              ; (none: said why)
ds_2            leau    pn_par,pcr      ; (0.541: the Panels module draws and
                jsr     UICall          ;   runs it)
                fcb     PE_RUN
                bcc     ds_x
                leay    s_title,pcr     ; Panels could not be loaded: said so
                jsr     ErrorBox        ;   (2026-12-30; it closed without a word)
                jmp     RstrAppl
ds_x            rts
d_apply         jmp     VidApply

; d_ask (2026-12-30): what the panel engine asks a driver about itself (DR in
; pn_par's front; include/panels.inc): A = DRX_INFO or DRX_STATUS, X = a buffer
; of 256 bytes; carry set, X = the error. The full part goes into the pool for
; the call and out again: as a window library (drvlow.inc) each opening of
; this page would take its room there anew.
d_ask           leau    d_vdg,pcr
                ldb     mmuKind
                cmpb    #2
                bne     da_1
                leau    d_gime,pcr
da_1            pshs    a
                leay    DRC_NAME,u
                sty     d_desc+2,pcr
                puls    b
                lslb
                ldy     #256
                exg     d,y             ; (D = the size; the routine's place: X's)
                bsr     da_go
                pshs    cc,x
                leax    d_desc,pcr
                jsr     md_free
                puls    cc,x,pc
da_go           pshs    d,x,y,u         ; (as md_go wants them, over our return)
                leax    d_desc,pcr
                tfr     y,d
                jmp     md_go
D_N             equ     DRX_CLASS
d_desc          fcb     $FF,D_N
                fdb     0
                zmb     2*D_N
d_vdg           DRIVER_CARD MC_DISPLAY,0,DRM_CC2+DRM_DRAGON,0,DRB_BUILTIN
                fcn     "Display.VDG"
d_gime          DRIVER_CARD MC_DISPLAY,1,DRM_CC3,0,DRB_BUILTIN
                fcn     "Display.GIME"

s_title         fcn     "Display"
s_err1          fcn     "The video driver (Video)"
s_err2          fcn     "could not be loaded."

                fdb     d_ask-pn_par    ; (a driver's page: include/panels.inc)
                fcc     "DR"
pn_par          fdb     d_apply-pn_par,s_title-pn_par
                fdb     s_err1-pn_par,s_err2-pn_par
                fdb     0               ; (0.623) no note
pn_nm           fdb     0               ; the pages' names: the driver's

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
d_tab           equ     mod_end         ; (D_TABSZ bytes)
