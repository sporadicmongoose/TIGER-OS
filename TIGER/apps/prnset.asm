; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; prnset.asm - the Printer panel of Settings (2026-12-19; docs/printing.md):
; which printer is on the serial port, its speed, its busy line and its line
; ends. The values live in the device table's printer descriptor (SP0: the
; I/O Library's printing calls read them there) and in TIGER Prefs 48-51,
; which Start-up puts into the descriptor at every start. On OK, with a
; printer set, it offers a test page (apps/prntest.asm, run after it). A desk accessory kept as a SYSTEM
; file, drawn and run by the Panels module (apps/panels.asm).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "panels.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "devtab.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     0
mod_name        fcs     "Printer"

                fcc     "TW"            ; (Settings' window: apps/setframe.inc)
                fcb     191,13
                fdb     0,255
da_start        lbsr    p_find          ; the printer's descriptor
                bcc     ds_f
                ldx     #0              ; (none: the panel says so)
                bra     ds_r
ds_f            leay    DE_PMODEL,x     ; its settings: the table's block
                sty     p_tab,pcr
                leax    p_tab,pcr
                andcc   #$FE
ds_r            leau    pn_par,pcr
                jsr     UICall
                fcb     PE_RUN
                bcc     ds_x
                jmp     RstrAppl
ds_x            rts

; nothing to put into effect: the printing calls read the descriptor
p_apply         rts

; before OK (the Panels module's note): with a printer set, a test page
; offered; Yes: Print Test (apps/prntest.asm) run after this panel (Y, the
; Panels module's "panel to run next": printing loads the I/O Library, which
; the Panels module must not lose its place to). U = 0: no other block
p_note          ldu     #0
                ldy     #0
                lbsr    p_find
                bcs     pt_no
                lda     DE_PMODEL,x
                beq     pt_no           ; (the null printer: nothing to see)
                leax    dlg_test,pcr
                stx     <r0
                jsr     DoDlgBox
                ldu     #0
                ldy     #0
                lda     <r0L
                cmpa    #YES
                bne     pt_no
                leay    s_tnm,pcr
pt_no           andcc   #$FE
                rts

; p_find: X = the printer's descriptor (DK_CHAR, DCK_SPRN); carry set: none
p_find          lda     devTab
                beq     pf_n
                clrb
                tfr     d,x
                ldd     DTH_MAGIC,x
                cmpd    #$5444
                bne     pf_n
                leax    DTH_SIZE,x
                ldb     #DEV_MAX
pf_l            lda     DE_KIND,x
                cmpa    #DK_CHAR
                bne     pf_s
                lda     DE_DRV,x
                cmpa    #DCK_SPRN
                beq     pf_y
pf_s            leax    DEV_SIZE,x
                decb
                bne     pf_l
pf_n            orcc    #1
                rts
pf_y            andcc   #$FE
                rts

p_tab           fdb     0               ; (the descriptor's DE_PMODEL)
                fcb     48,4            ; TIGER Prefs 48-51
                fcb     ST_CHOICE,0
                fcn     "Printer:"
                fcb     4
                fcn     "None (nothing sent)"
                fcn     "Text only"
                fcn     "Epson ESC/P (and like)"
                fcn     "Tandy DMP, LP VII/VIII"
                fcb     ST_CAPTION,0
                fcn     "600"
                fcn     "9600 baud"
                fcb     ST_SCALE,1
                fcn     "Speed:"
                fcb     5
                fcb     ST_CHOICE,2
                fcn     "Busy line:"
                fcb     2
                fcn     "Wait for it"
                fcn     "None (always ready)"
                fcb     ST_CHOICE,3
                fcn     "Line ends:"
                fcb     2
                fcn     "CR"
                fcn     "CR and LF"
                fcb     0

dlg_test        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,12,20
                fdb     s_q1
                fcb     DBTXTSTR,12,32
                fdb     s_q2
                fcb     YES,2,72
                fcb     NO,16,72
                fcb     0
s_title         fcn     "Printer"
s_err1          fcn     "No printer port here: TIGER"
s_err2          fcn     "was started without one."
s_q1            fcn     "Print a test page to see"
s_q2            fcn     "that the printer is set right?"
s_tnm           fcn     "Print Test"

pn_par          fdb     p_apply-pn_par,s_title-pn_par
                fdb     s_err1-pn_par,s_err2-pn_par
                fdb     p_note-pn_par
                fdb     s_pg-pn_par
s_pg            fcn     "Printer"
                fcn     "Cable"
                fcn     "More"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
