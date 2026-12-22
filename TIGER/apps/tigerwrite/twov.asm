; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; twov.asm (TigerWRITE 0.035): overlays. On a MOOH TigerWRITE, the Disk
; Cache and the Font Library share the 56 pages below the window (the page
; holds the window's block), so the code not needed all the time is kept
; out: five overlays, each read when called into one area (ov_area, at the
; module's end) from its file in System, "TW Ov A".."TW Ov E" (made by the
; build from this module: tools/twov.py). Overlay A is in the module as
; read, so it is there at the start.
;
; The rule: an overlay never calls another and expects to come back (the
; other is read over it); a jump to one as its last act is fine. Each
; overlay starts with a table of lbra's; a stub here names an entry.
;----------------------------------------------------------------------
OV_A            equ     1               ; start, new, about, "not yet"
OV_B            equ     2               ; save, save as, update, "save?"
OV_C            equ     3               ; the selection
OV_D            equ     4               ; cut, copy, paste
OV_E            equ     5               ; the row of boxes (format)
OV_F            equ     6               ; the font menu (0.036)
OV_G            equ     7               ; a font or style applied (0.036)
OV_H            equ     8               ; repagination (0.038)
OV_I            equ     9               ; save as.. (0.041)
OV_J            equ     10              ; search (0.043)
OV_K            equ     11              ; change (0.043)
OV_L            equ     12              ; the pages in memory (0.044)
OV_M            equ     13              ; repagination's cut (0.049)
OV_N            equ     14              ; printing (0.050)
OV_O            equ     15              ; a page printed (0.050)

gw_start        ldd     #OV_A*256+0
                bra     ov_go
gw_fresh        ldd     #OV_A*256+3
                bra     ov_go
gw_new          ldd     #OV_A*256+6
                bra     ov_go
gw_about        ldd     #OV_A*256+9
                bra     ov_go
gw_notyet       ldd     #OV_A*256+12
                bra     ov_go
gw_saveas       ldd     #OV_B*256+0
                bra     ov_go
gw_save         lbsr    gw_repag        ; (0.038: as gw_upd)
                ldd     #OV_B*256+3
                bra     ov_go
gw_upd          lbsr    gw_repag        ; (0.038: the page repaginated first)
                ldd     #OV_B*256+6
                bra     ov_go
gw_ask          ldd     #OV_B*256+9
                bra     ov_go
gw_wrpage       ldd     #OV_B*256+12
                bra     ov_go
gw_flush        tst     gw_dirty,pcr    ; (0.038: a changed page repaginated
                beq     ovg_r           ;   before it is written)
                lbsr    gw_repag
                ldd     #OV_B*256+15
                bra     ov_go
sel_off         tst     ed_sel,pcr      ; (nothing to do: no overlay read)
                beq     ovg_r
                ldd     #OV_C*256+0
                bra     ov_go
ed_rel          tst     ed_dn,pcr       ; (no press in the text: none)
                beq     ovg_r
                ldd     #OV_C*256+3
                bra     ov_go
sel_rm          ldd     #OV_C*256+6
                bra     ov_go
sel_show        ldd     #OV_C*256+12
                bra     ov_go
ks_ext          ldd     #OV_C*256+15    ; (0.045)
                bra     ov_go
sel_del         ldd     #OV_C*256+9
                bra     ov_go
gw_noopen       ldd     #OV_I*256+3     ; (0.043) "could not be opened"
                bra     ov_go
gw_find         ldd     #OV_J*256+0     ; (0.043) options > search
                bra     ov_go
gw_change       ldd     #OV_K*256+0     ; (0.043) options > change
                bra     ov_go
gw_svas         ldd     #OV_I*256+0     ; (0.041) file > save as..
; A = an overlay, B = its entry (x3): read if not in, then jumped to
ov_go           pshs    d
                cmpa    ov_cur,pcr
                beq     ovg_j
                lbsr    ov_load
                bcs     ovg_f
ovg_j           puls    d
                leax    ov_area,pcr
                jmp     b,x
ovg_f           puls    d
                orcc    #1
ovg_r           rts
gw_cut          ldd     #OV_D*256+0
                bra     ov_go
gw_copy         ldd     #OV_D*256+3
                bra     ov_go
gw_paste        ldd     #OV_D*256+6
                bra     ov_go
cb_free         ldd     cb_len,pcr      ; (an empty clipboard: nothing)
                beq     ovg_r
                ldd     #OV_D*256+9
                bra     ov_go
ed_box          ldd     #OV_E*256+0
                bra     ov_go
ed_rlp          ldd     #OV_E*256+3     ; (0.037) the ruler pressed, let go
                bra     ov_go
ed_rlr          ldd     #OV_E*256+6
                bra     ov_go
gw_fmenu        ldd     #OV_F*256+0
                bra     ov_go
gw_fsize        sta     ov_arg,pcr      ; (the menu's item, in A)
                ldd     #OV_F*256+3
                bra     ov_go
gw_fpick        sta     ov_arg,pcr
                ldd     #OV_F*256+6
                bra     ov_go
gw_fsys         ldd     #OV_F*256+9
                bra     ov_go
gw_plain        ldd     #OV_G*256+0
                bra     ov_go
gw_bold         ldd     #OV_G*256+3
                bra     ov_go
gw_italic       ldd     #OV_G*256+6
                bra     ov_go
gw_outline      ldd     #OV_G*256+9
                bra     ov_go
gw_under        ldd     #OV_G*256+12
                bra     ov_go
gw_apply        ldd     #OV_G*256+15
                lbra    ov_go
; (0.044) the pages in memory: built at open, brought up to date at a turn
sw_openh        tst     ov_vok,pcr      ; (a machine with virtual memory)
                beq     swo_x
                lda     #1
                sta     sw_need,pcr
sw_go           ldd     #OV_L*256+0
                lbra    ov_go
sw_join         ldd     #OV_L*256+15    ; (0.047)
                lbra    ov_go
sw_turn         tst     ov_vok,pcr
                beq     swo_x
                tst     sw_need,pcr
                bne     sw_go
                tst     sw_on,pcr
                beq     swo_x
                tst     sw_pend,pcr
                bne     sw_go
swo_x           rts
; A = an overlay: read into ov_area from "TW Ov x"; carry set: it could
; not be (the area then holds none)
ov_load         clr     ov_cur,pcr
                pshs    a
                tst     ov_vok,pcr      ; (0.042) in memory: "TW Overlays"
                beq     ovl_d           ;   loaded at the start, overlay n
                deca                    ;   its record n-1, a copier at its
                sta     ovl_rec,pcr     ;   offset OV_MAX (tools/twovl.py)
                ldb     vmCode
                pshs    b
                ldb     ov_vh,pcr
                stb     vmCode
                leay    ov_area,pcr
                andcc   #$FE
                swi3
ovl_rec         fcb     0
                fdb     OV_MAX
                puls    b
                stb     vmCode
                bcc     ovl_ok
                lda     ,s              ; (not mapped: from the disk)
ovl_d           leax    s_ovn,pcr
                adda    #'A'-1
                sta     6,x
                leay    ov_area,pcr
                ldd     #OV_MAX
                lbsr    tw_rdsys
ovl_ok          puls    a
                bcs     ovl_x
                sta     ov_cur,pcr
ovl_x           rts
; (0.042) the overlays' memory given back (quit)
ov_vfree        tst     ov_vok,pcr
                beq     ovl_x
                clr     ov_vok,pcr
                lda     ov_vh,pcr
                jmp     VMFree
; (0.036) overlay G's last act: the page's fonts read (on a MOOH,
; through the drawing code's pages: not from an overlay) and drawn
ap_done         lbsr    tw_fpre
                clr     gw_clf,pcr
                lbsr    ed_refresh
                tst     ap_ks,pcr
                beq     apd_x
                lbra    sel_show
apd_x           rts
ap_ks           fcb     0
ap_pend         fcb     0               ; (a font chosen, to apply)
ap_op           fcb     0               ; (overlays F, G) what is applied:
ap_bits         fcb     0               ;   0 a font, 1 a style bit, 2 plain
ap_fid          fdb     0
ov_cur          fcb     OV_A            ; the overlay in the area
ov_arg          fcb     0               ; (A, kept for an entry that needs it)
ov_vok          fcb     0               ; (0.042) the overlays are in memory:
ov_vh           fcb     0               ;   their VM handle
s_ovn           fcn     "TW Ov A"

;----------------------------------------------------------------------
; add-ons (hooks, 0.035; 2026-11-15): docs/tigerwrite-addons.md.
; ao_event, A = an event (AO_WORD a word ended, AO_SAVE before a page is
; written, AO_OPEN a document opened, AO_TOOL its Tools entry chosen, B =
; which add-on), called where TigerWRITE has one; nothing happens while
; no add-on is loaded (ao_n 0). Loading them, the Tools menu and its tab
; on the ribbon come with the interface rework.
;----------------------------------------------------------------------
AO_WORD         equ     1
AO_SAVE         equ     2
AO_OPEN         equ     3
AO_TOOL         equ     4
ao_event        tst     ao_n,pcr
                beq     aoe_x
                pshs    d,x,y,u
                leau    ao_tab,pcr      ; each loaded add-on: its code's
                ldb     ao_n,pcr        ;   address (its event entry at +0,
aoe_l           pshs    b               ;   called with A the event and U
                ldx     ,u++            ;   TigerWRITE's service table)
                pshs    u
                lda     3,s             ; (the event)
                leau    ao_svc,pcr
                jsr     ,x
                puls    u
                puls    b
                decb
                bne     aoe_l
                puls    d,x,y,u
aoe_x           rts
ao_n            fcb     0
ao_tab          fdb     0,0,0,0         ; up to 4
; the services an add-on may call (jsr [n,u]): fixed order, only added to
ao_svc          fdb     1               ; 0: version of this table (set at start)
                fdb     0               ; 2: the page's buffer (gw_buf's address)
                fdb     0               ; 4: the cursor (gw_cur's address)
                fdb     0               ; 6: the selection (ed_sa's address)
                fdb     0               ; 8: the page drawn again (ed_refresh)
