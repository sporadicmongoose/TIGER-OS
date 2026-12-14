; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; notepad.asm - Notepad, TIGER's second desk accessory (
; 2026-11-01). Sixteen pages of 256 characters (0.550: eight of 512 until
; the window had to fit the save-under area), kept in the file "Notepad
; Notes" (4096 bytes of data: page n at n*256, a sector, each page
; zero-terminated text, 13 = a new line).
;
; One page at a time is in memory (2026-11-01: with all eight,
; 6.4K, Notepad no longer fitted beside the deskTop). On opening, FindFile
; and the file's descriptor give the file's data sectors (n_lsn: 0.563, as
; many pages as the file holds, up to 64; 16 until then); a
; page is its two sectors, read with ReadLSN when it is turned to and
; written back with WriteLSN, if changed, when it is left or Notepad
; closes.
;
; The page: word-wrapped lines of 9 pixels, an inverted bar for the
; cursor. Typing inserts at the cursor; ENTER starts a new line; the
; left and right arrows move; SHIFT-LEFT deletes the character before;
; SHIFT-RIGHT is a tab (spaces to the next 24-pixel stop); SHIFT-CLEAR goes
; to the top. Up and down arrows, or the pages' "< 1/8 >" at the bottom right, turn the pages. A click
; in the text puts the cursor there. BREAK or the close box closes.
; Only the lines from the cursor's on are redrawn, and only until the
; rest of the page is found unchanged.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"

; (0.568, the big-window rule, 2026-11-10) The window is bigger
; than the 3K save-under area: what it covers is the deskTop, which
; redraws it (its recoverVector) or, if it was let go, is read again
; when Notepad closes. So a page is 512 characters again, two sectors,
; 15 lines, in a window nearly the screen's size.
WX0             equ     8               ; the window: 30 byte columns x 163
WX1             equ     247             ;   rows (4890 bytes)
WY0             equ     20
WY1             equ     182
TX0             equ     WX0+4           ; the text: left edge, width
TW              equ     218             ; (0.551: the scroll bar at the right)
TY0             equ     WY0+15          ; top line's top
LH              equ     9               ; line height
MAXL            equ     15              ; lines on a page
PGSZ            equ     512             ; a page: two sectors of the file
MAXSEC          equ     64              ; the file's data sectors, at most
                                        ;   (0.563: as many as it holds:
                                        ;   n_npg = half of them)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     PGSZ+256        ; a page and a descriptor, after mod_end
mod_name        fcs     "Notepad"

;----------------------------------------------------------------------
; start: load the pages, draw the window and page 1
;----------------------------------------------------------------------
; its window, so TIGER keeps only that area while it is open (0.535): "TW",
; bottom and top rows, left and right x (with the 1-pixel shadow)
                fcc     "TW"
                fcb     WY1+1,WY0
                fdb     WX0,WX1+1
da_start        clr     n_dirty,pcr
                clr     n_page,pcr
                clr     n_con,pcr
                lbsr    n_load
                lbsr    w_draw
                lbsr    n_pgshow
                leax    n_click,pcr
                stx     otherPressVec
                leax    n_key,pcr
                stx     keyVector
                rts

; "Notepad Notes": its data sectors from its descriptor (the segment list
; at $10: 3-byte LSN, 2-byte count; a GEOS file's first two blocks are
; the GEOS entry and header), then page 1. No file: blank, nothing saved.
n_load          clr     n_ok,pcr
                leax    s_file,pcr
                stx     <r6
                jsr     FindFile        ; r1 = the descriptor (GEOS t/s)
                bcc     nl_fnd
                lbsr    n_user          ; (0.687) not here: USER's, the
                lbcs    nl_x            ;   folder it is kept in
nl_fnd
                lda     <r1L            ; LSN = (track - 1) * 256 + sector
                deca
                ldb     <r1H
                std     n_fd,pcr
                leax    mod_end+PGSZ,pcr
                jsr     ReadLSN
                bcs     nl_x
                lda     #2
                sta     n_skip,pcr
                ldd     mod_end+PGSZ+$0A,pcr ; (0.563) its pages: its size in
                subd    #2              ;   sectors (FD.SIZ / 256) less the
                bls     nl_x            ;   two GEOS blocks, 64 at most
                cmpd    #MAXSEC
                bls     nl_np
                ldd     #MAXSEC
nl_np           stb     n_need,pcr      ; (0.568) pages: two sectors each
                lsrb
                lbeq    nl_x
                stb     n_npg,pcr
                leax    mod_end+PGSZ+$10,pcr
                leay    n_lsn,pcr
nl_seg          ldd     3,x             ; a segment: its sectors
                beq     nl_x            ;   (the end: too short a file)
                std     n_segc,pcr
                ldd     1,x
                std     n_segl,pcr
                leax    5,x
nl_blk          tst     n_skip,pcr
                beq     nl_put
                dec     n_skip,pcr
                bra     nl_nb
nl_put          ldd     n_segl,pcr
                std     ,y++
                dec     n_need,pcr
                beq     nl_ok
nl_nb           ldd     n_segl,pcr
                addd    #1
                std     n_segl,pcr
                ldd     n_segc,pcr
                subd    #1
                std     n_segc,pcr
                bne     nl_blk
                bra     nl_seg
nl_ok           inc     n_ok,pcr
nl_x            lbra    n_rdpage

; (0.687,) opened with another folder current, the file was not found and
; the text typed was dropped on close: so USER/Notepad Notes is looked
; for, the current folder put back after (the pages go by LSN).
n_user          jsr     GetCurDir
                bcs     nu_x
                std     n_ocd,pcr
                ldd     #0
                jsr     SetCurDir
                bcs     nu_b
                leax    s_usr,pcr
                stx     <r6
                jsr     FindFile
                bcs     nu_b
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     nu_n
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                bcs     nu_b
                leax    s_file,pcr
                stx     <r6
                jsr     FindFile        ; (r1: its descriptor, kept over SetCurDir)
                bcs     nu_b
                ldd     <r1
                pshs    d
                ldd     n_ocd,pcr
                jsr     SetCurDir
                puls    d
                std     <r1
                andcc   #$FE
                rts
nu_n            orcc    #1
nu_b            pshs    cc
                ldd     n_ocd,pcr
                jsr     SetCurDir
                puls    cc
nu_x            rts
s_usr           fcn     "USER"
n_ocd           fdb     0

; the page n_page into memory (blank without the file); it ends in a zero
n_rdpage        leax    mod_end,pcr
                ldy     #PGSZ
nrp_c           clr     ,x+
                leay    -1,y
                bne     nrp_c
                tst     n_ok,pcr
                beq     nrp_x
                bsr     n_plsn          ; (0.568) its two sectors
                leax    mod_end,pcr
                jsr     ReadLSN
                bcs     nrp_x
                bsr     n_plsn2
                leax    mod_end+256,pcr
                jsr     ReadLSN
                leax    mod_end,pcr     ; a page from before 0.568 ends in
nrp_z           tst     ,x+             ;   its first sector: the second
                beq     nrp_j           ;   sector's text joins it there
                leay    mod_end+256,pcr ;   (a new page's first sector has
                                        ;   no zero, or its second sector
                pshs    y               ;   is all zeros)
                cmpx    ,s++
                blo     nrp_z
                bra     nrp_x
nrp_j           leax    -1,x            ; X = the zero; Y = the second
                leay    mod_end+256,pcr ;   sector's text, moved down to it
nrp_m           lda     ,y+
                sta     ,x+
                bne     nrp_m
nrp_f           pshs    y               ; the rest: zeros
                leay    mod_end+PGSZ,pcr
                pshs    y
                cmpx    ,s++
                puls    y
                bhs     nrp_x
                clr     ,x+
                bra     nrp_f
nrp_x           clr     mod_end+PGSZ-1,pcr
                clr     n_dirty,pcr
                rts

; D = the first sector of page n_page (n_plsn2: its second)
n_plsn          lda     n_page,pcr
                lsla
                lsla
                leax    n_lsn,pcr
                ldd     a,x
                rts
n_plsn2         lda     n_page,pcr
                lsla
                lsla
                adda    #2
                leax    n_lsn,pcr
                ldd     a,x
                rts

; the page back to the disk, if it changed
n_wrpage        tst     n_dirty,pcr
                beq     nwp_x
                tst     n_ok,pcr
                beq     nwp_x
                leax    mod_end,pcr     ; (0.568) zeros after the text, so a
nwp_z           tst     ,x+             ;   short page's second sector is
                bne     nwp_z           ;   empty (n_rdpage's join)
nwp_c           pshs    x
                leax    mod_end+PGSZ,pcr
                cmpx    ,s
                puls    x
                bls     nwp_w
                clr     ,x+
                bra     nwp_c
nwp_w           lbsr    n_plsn
                leax    mod_end,pcr
                jsr     WriteLSN
                bcs     nwp_x
                lbsr    n_plsn2
                leax    mod_end+256,pcr
                jsr     WriteLSN
                clr     n_dirty,pcr
                inc     n_chg,pcr
nwp_x           rts

; close: the page back if changed, the application back
n_close         bsr     n_wrpage
                tst     n_chg,pcr       ; written: the file's "changed" date
                beq     ncl_x           ;   is now (the clock's)
                ldd     n_fd,pcr
                leax    mod_end+PGSZ,pcr
                jsr     ReadLSN
                bcs     ncl_x
                leax    mod_end+PGSZ+3,pcr
                lda     year
                adda    #100            ; (OS-9 counts years from 1900)
                sta     ,x+
                lda     month
                sta     ,x+
                lda     day
                sta     ,x+
                lda     hour
                sta     ,x+
                lda     minutes
                sta     ,x
                ldd     n_fd,pcr
                leax    mod_end+PGSZ,pcr
                jsr     WriteLSN
ncl_x           jmp     RstrAppl
n_fd            fdb     0
n_chg           fcb     0

;----------------------------------------------------------------------
; the window
;----------------------------------------------------------------------
w_draw          lda     #WY0            ; the window (the UI Library), the
                sta     <r2L            ;   status line with the pages
                lda     #WY1
                sta     <r2H
                ldd     #WX0
                std     <r3
                ldd     #WX1
                std     <r4
                leax    s_title,pcr
                UI      UI_WIN
                UI      UI_STATUS
                rts

; the pages: the scroll bar at the window's right (0.551; was "< 1/8 >")
n_pgnum         UI      UI_STCLR
                leax    s_pgof,pcr      ; (0.551) "Page 2 of 16" in the status
                stx     <r0             ;   line (the pages' number was the
                ldd     #WX0+4          ;   "< 2/16 >" there)
                std     <r11
                lda     #WY1-3
                sta     <r1H
                jsr     PutString
                lda     n_page,pcr
                inca
                lbsr    n_pdec
                leax    s_pgof2,pcr
                stx     <r0
                jsr     PutString
                lda     n_npg,pcr
                lbsr    n_pdec
                lda     n_page,pcr
                ldb     n_npg,pcr
                decb
                UI      UI_PAGER
                rts

n_pdec          tfr     a,b             ; A: a number, at r11
                clra
                std     <r0
                lda     #SET_LEFTJUST|SET_SUPRESS
                jmp     PutDecimal
s_pgof          fcn     "Page "
s_pgof2         fcn     " of "

; show the page n_page: every line, its number, the cursor at its end
n_pgshow        lbsr    c_hide
                lbsr    n_lay
                lbsr    n_len
                std     n_pos,pcr
                clr     n_ri,pcr
nps_l           lda     n_ri,pcr
                lbsr    n_dline
                inc     n_ri,pcr
                lda     n_ri,pcr
                cmpa    #MAXL
                blo     nps_l
                lbsr    n_pgnum
                lbra    c_show

;----------------------------------------------------------------------
; layout: n_ls[i] = where line i starts (offset in the page), n_ls[n_nl]
; = the text's end; carry set if the text needs more than MAXL lines
;----------------------------------------------------------------------
pg_addr         leax    mod_end,pcr     ; X = the page in memory
                rts

; n_lay: the whole page. n_lays: after a change (n_snap), from the line
; before the cursor's on, and only until a line starts where it did, moved
; by n_dl: the rest is the old layout moved by n_dl (a keystroke lays out
; a line or two, not the page: each character costs GetCharWidth)
n_lay           clr     n_inc,pcr
                clra
                bra     n_layi
n_lays          lda     #1
                sta     n_inc,pcr
                lda     n_cl0,pcr
                beq     n_layi
                deca
n_layi          sta     n_li,pcr        ; from line A (its start known)
                bsr     pg_addr
                stx     n_base,pcr
                lda     n_li,pcr
                lbsr    ls_get
                addd    n_base,pcr
                tfr     d,y
nla_line       sty     n_p,pcr         ; a line from Y
                clr     n_w,pcr
                ldd     #0
                std     n_sp,pcr
nla_ch          lda     ,y
                lbeq    nla_end
                cmpa    #13
                beq     nla_cr
                pshs    y
                jsr     GetCharWidth
                puls    y
                adda    n_w,pcr
                bcs     nla_brk
                cmpa    #TW
                bhi     nla_brk
                sta     n_w,pcr
                lda     ,y+
                cmpa    #32
                bne     nla_ch
                sty     n_sp,pcr        ; may break after this space
                bra     nla_ch
nla_cr          leay    1,y
                bra     nla_next
nla_brk         ldd     n_sp,pcr        ; at the last space, else here
                beq     nla_hard
                tfr     d,y
                bra     nla_next
nla_hard        cmpy    n_p,pcr
                bne     nla_next
                leay    1,y
nla_next        inc     n_li,pcr
                bsr     nla_put
                tst     n_inc,pcr       ; the rest unchanged?
                beq     nla_chk
                lda     n_li,pcr
                cmpa    n_cl0,pcr
                bls     nla_chk
                cmpa    n_nlo,pcr
                bhs     nla_chk
                leax    n_lo,pcr
                lsla
                ldd     a,x
                addd    n_dl,pcr
                pshs    d
                lda     n_li,pcr
                bsr     ls_get
                cmpd    ,s++
                beq     nla_rest
nla_chk         lda     n_li,pcr
                cmpa    #MAXL
                lblo    nla_line
                sta     n_nl,pcr        ; too much for the page
                orcc    #1
                rts
nla_end         inc     n_li,pcr
                bsr     nla_put
                lda     n_li,pcr
                sta     n_nl,pcr
                andcc   #$FE
                rts
nla_rest        inc     n_li,pcr        ; n_ls[j] = n_lo[j] + n_dl, to
                lda     n_li,pcr        ;   the old end
                cmpa    n_nlo,pcr
                bhi     nlr_x
                ldb     n_li,pcr
                lslb
                leax    n_lo,pcr
                abx
                ldd     ,x
                addd    n_dl,pcr
                std     -2*(MAXL+1),x   ; n_ls is just before n_lo
                bra     nla_rest
nlr_x           lda     n_nlo,pcr
                sta     n_nl,pcr
                andcc   #$FE
                rts
nla_put        tfr     y,d             ; n_ls[n_li] = Y - n_base
                subd    n_base,pcr
                pshs    d
                ldb     n_li,pcr
                lslb
                leax    n_ls,pcr
                abx
                puls    d
                std     ,x
                rts

; A = a line -> D = where it starts (n_ls)
ls_get          leax    n_ls,pcr
                lsla
                ldd     a,x
                rts

; D = the page's length
n_len           ldx     n_base,pcr
nln_l           tst     ,x+
                bne     nln_l
                tfr     x,d
                subd    n_base,pcr
                subd    #1
                rts

; X..Y (end excluded) -> D = the width of those characters
wsum            pshs    y
                ldd     #0
                std     n_tmp,pcr
ws_l            cmpx    ,s
                bhs     ws_x
                lda     ,x+
                cmpa    #13
                beq     ws_l
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    n_tmp,pcr
                std     n_tmp,pcr
                bra     ws_l
ws_x            ldd     n_tmp,pcr
                puls    y,pc

;----------------------------------------------------------------------
; drawing
;----------------------------------------------------------------------
; A = a line: clear it, draw its characters
n_dline         sta     n_di,pcr
                ldb     #LH
                mul
                addb    #TY0
                stb     n_dy,pcr
                stb     <r2L
                addb    #LH-1
                stb     <r2H
                ldd     #WX0+1
                std     <r3
                ldd     #WX1-13         ; (0.568: clear of the scroll bar)
                std     <r4
                clra
                jsr     SetPattern
                jsr     Rectangle
                lda     n_di,pcr
                cmpa    n_nl,pcr
                bhs     nd_x
                inca
                bsr     ls_get
                addd    n_base,pcr
                std     n_de,pcr
                lda     n_di,pcr
                lbsr    ls_get
                addd    n_base,pcr
                tfr     d,x
                ldd     #TX0
                std     <r11
nd_draw         lda     n_dy,pcr
                adda    #6
                sta     <r1H
nd_l            cmpx    n_de,pcr
                bhs     nd_x
                lda     ,x+
                cmpa    #13
                beq     nd_l
                pshs    x
                jsr     PutChar
                puls    x
                bra     nd_l
nd_x            rts

; A = a line, n_from = an offset in it: clear and draw from there on
; (typing at a line's end draws one character, not the line)
n_dpart         sta     n_di,pcr
                ldb     #LH
                mul
                addb    #TY0
                stb     n_dy,pcr
                lda     n_di,pcr
                inca
                lbsr    ls_get
                addd    n_base,pcr
                std     n_de,pcr
                ldd     n_from,pcr
                addd    n_base,pcr
                tfr     d,y
                pshs    y
                lda     n_di,pcr
                lbsr    ls_get
                addd    n_base,pcr
                tfr     d,x
                lbsr    wsum            ; X..Y -> its x
                addd    #TX0
                std     n_cx2,pcr
                std     <r3
                ldd     #WX1-13         ; (0.568: clear of the scroll bar)
                std     <r4
                lda     n_dy,pcr
                sta     <r2L
                adda    #LH-1
                sta     <r2H
                clra
                jsr     SetPattern
                jsr     Rectangle       ; (Rectangle uses r11)
                ldd     n_cx2,pcr
                std     <r11
                puls    x
                bra     nd_draw

; redraw from line A on, until the rest is the old text moved by n_dl
n_redraw        sta     n_ri,pcr
nr_l            lda     n_ri,pcr
                cmpa    #MAXL
                bhs     nr_x
                cmpa    n_nl,pcr
                blo     nr_1
                cmpa    n_nlo,pcr       ; past both ends: done
                bhs     nr_x
                bra     nr_d
nr_1            cmpa    n_cl0,pcr
                bls     nr_d
                cmpa    n_nlo,pcr
                bhs     nr_d
                lbsr    ls_get
                std     n_tmp,pcr
                lda     n_ri,pcr
                leax    n_lo,pcr
                lsla
                ldd     a,x
                addd    n_dl,pcr
                cmpd    n_tmp,pcr
                beq     nr_x
nr_d            lda     n_ri,pcr
                lbsr    n_dline
                inc     n_ri,pcr
                bra     nr_l
nr_x            rts

; the cursor: A = its line
c_line          lda     n_nl,pcr
                deca
cl_l            pshs    a
                lbsr    ls_get
                cmpd    n_pos,pcr
                puls    a
                bls     cl_x
                deca
                bpl     cl_l
                clra
cl_x            rts

c_show          bsr     c_line
                pshs    a
                ldb     #LH
                mul
                addb    #TY0
                stb     n_cy,pcr
                puls    a
                lbsr    ls_get
                addd    n_base,pcr
                tfr     d,x
                ldd     n_pos,pcr
                addd    n_base,pcr
                tfr     d,y
                lbsr    wsum
                addd    #TX0
                std     n_cx,pcr
                lda     #1
                sta     n_con,pcr
c_inv           lda     n_cy,pcr
                sta     <r2L
                adda    #LH-1
                sta     <r2H
                ldd     n_cx,pcr
                std     <r3
                std     <r4
                jmp     InvertRectangle

c_hide          tst     n_con,pcr
                beq     ch_x
                clr     n_con,pcr
                bra     c_inv
ch_x            rts

;----------------------------------------------------------------------
; editing
;----------------------------------------------------------------------
; before a change: the cursor off, the old layout kept
n_snap          bsr     c_hide
                bsr     c_line
                sta     n_cl0,pcr
                lda     n_nl,pcr
                sta     n_nlo,pcr
                leax    n_ls,pcr
                leay    n_lo,pcr
                ldb     #2*(MAXL+1)
ns_l            lda     ,x+
                sta     ,y+
                decb
                bne     ns_l
                rts

; A = a character: insert it at the cursor
n_ins           sta     n_ch,pcr
                lbsr    n_len
                cmpd    #PGSZ-1
                bhs     ni_x
                bsr     n_snap
                ldd     n_pos,pcr
                std     n_edit,pcr
                addd    n_base,pcr
                std     n_tmp,pcr
                lbsr    n_len
                addd    n_base,pcr
                tfr     d,x             ; the zero, moved up one first
ni_sh           lda     ,x
                sta     1,x
                cmpx    n_tmp,pcr
                beq     ni_put
                leax    -1,x
                bra     ni_sh
ni_put          lda     n_ch,pcr
                sta     ,x
                ldd     n_pos,pcr
                addd    #1
                std     n_pos,pcr
                ldd     #1
                std     n_dl,pcr
                lbsr    n_lays
                bcc     n_after
                ldd     n_pos,pcr       ; the page is full: take it back
                subd    #1
                std     n_pos,pcr
                bsr     n_delat
                lbsr    n_lay
                lbra    c_show
ni_x            rts

; X = n_base + n_pos: delete the character there
n_delat         ldx     n_base,pcr
                ldd     n_pos,pcr
                leax    d,x
nda_l           lda     1,x
                sta     ,x+
                bne     nda_l
                rts

n_bs            ldd     n_pos,pcr
                beq     ni_x
                lbsr    n_snap
                ldd     n_pos,pcr
                subd    #1
                std     n_pos,pcr
                std     n_edit,pcr
                bsr     n_delat
                ldd     #-1
                std     n_dl,pcr
                lbsr    n_lays
; after a change at n_edit: the cursor's line from there on, or (when the
; change moved its start) the line before and it whole; then the lines
; after, until they are found unchanged
n_after         lda     #1              ; the page to be saved
                sta     n_dirty,pcr
                lda     n_cl0,pcr
                beq     na_part
                cmpa    n_nl,pcr
                bhs     na_two
                lbsr    ls_get
                cmpd    n_edit,pcr
                bhi     na_two          ; the change was before the line
                std     n_tmp,pcr
                lda     n_cl0,pcr
                leax    n_lo,pcr
                lsla
                ldd     a,x
                cmpd    n_tmp,pcr
                bne     na_two          ; the line starts elsewhere now
na_part         lda     n_cl0,pcr       ; from the change, or from the
                inca                    ;   line's new end if a word left
                lbsr    ls_get
                cmpd    n_edit,pcr
                bls     na_p1
                ldd     n_edit,pcr
na_p1           std     n_from,pcr
                lda     n_cl0,pcr
                lbsr    n_dpart
                bra     na_rest
na_two          lda     n_cl0,pcr
                deca
                lbsr    n_dline
                lda     n_cl0,pcr
                lbsr    n_dline
na_rest         lda     n_cl0,pcr
                inca
                lbsr    n_redraw
                lbra    c_show

;----------------------------------------------------------------------
; input
;----------------------------------------------------------------------
n_key           lda     keyData
                cmpa    #22             ; BREAK
                lbeq    n_close
                cmpa    #16             ; up: the page before
                lbeq    n_prev
                cmpa    #17             ; down: the page after
                lbeq    n_next
                cmpa    #30             ; right
                lbeq    n_right
                cmpa    #KEY_LEFT       ; left
                beq     n_left
                cmpa    #KEY_DELETE     ; SHIFT-LEFT: delete
                lbeq    n_bs
                cmpa    #KEY_TAB        ; SHIFT-RIGHT: tab
                beq     n_tabk
                cmpa    #18             ; SHIFT-CLEAR: the top
                lbeq    n_home
                cmpa    #13
                lbeq    n_ins
                cmpa    #32
                blo     nk_r
                cmpa    #126
                lbls    n_ins
nk_r            rts

n_left          ldd     n_pos,pcr
                beq     nk_r
                lbsr    c_hide
                ldd     n_pos,pcr
                subd    #1
                std     n_pos,pcr
                lbra    c_show

; tab: spaces to the next stop (every 24 pixels), or until the page is
; full or the line wraps
n_tabk          ldd     n_cx,pcr
                std     n_ox,pcr
                subd    #TX0
                ldx     #0
ntb_d           cmpd    #24
                blo     ntb_t
                subd    #24
                leax    24,x
                bra     ntb_d
ntb_t           leax    TX0+24,x
                stx     n_tgt,pcr
ntb_l           ldd     n_pos,pcr
                std     n_tp,pcr
                lda     #' '
                lbsr    n_ins
                ldd     n_pos,pcr
                cmpd    n_tp,pcr
                beq     ntb_x           ; the page is full
                ldd     n_cx,pcr
                cmpd    n_ox,pcr
                blo     ntb_x           ; wrapped to the next line
                std     n_ox,pcr
                cmpd    n_tgt,pcr
                blo     ntb_l
ntb_x           rts

n_right         ldx     n_base,pcr
                ldd     n_pos,pcr
                tst     d,x
                beq     nk_r
                lbsr    c_hide
                ldd     n_pos,pcr
                addd    #1
                std     n_pos,pcr
                lbra    c_show

n_home          lbsr    c_hide
                ldd     #0
                std     n_pos,pcr
                lbra    c_show

n_next          lda     n_page,pcr
                inca
                bra     n_goto
n_prev          lda     n_page,pcr
                deca
n_goto          tsta                    ; (0.563) before the first: the last;
                bpl     ngo_1           ;   past the last: the first
                lda     n_npg,pcr
                deca
ngo_1           cmpa    n_npg,pcr
                blo     ngo_2
                clra
ngo_2           pshs    a
                lbsr    n_wrpage        ; the page left, saved if changed
                puls    a
                sta     n_page,pcr
                lbsr    n_rdpage
                lbra    n_pgshow

n_click         tst     <mouseData      ; presses (and the scroll bar's
                bpl     nck_p           ;   thumb let go)
                tst     ui_rec+UR_PGD,pcr
                lbpl    nk_r
                bra     nck_sb
nck_p           UI      UI_INCLOSE      ; the close box
                lbcs    n_close
nck_sb          UI      UI_PGHIT        ; (0.551) the scroll bar: a page
                tsta
                bmi     nck_nb
                cmpa    n_page,pcr
                lbeq    nk_r
                lbra    n_goto
nck_nb          tst     ui_rec+UR_PGD,pcr ; (the thumb held)
                lbmi    nk_r
                tst     <mouseData
                lbmi    nk_r
                lda     <mouseYPos
nck_t           cmpa    #TY0            ; the text: the cursor there
                lblo    nk_r
                cmpa    #TY0+MAXL*LH-1
                lbhi    nk_r
                suba    #TY0
                clrb
nck_dv          cmpa    #LH
                blo     nck_dd
                suba    #LH
                incb
                bra     nck_dv
nck_dd          tfr     b,a
                cmpa    n_nl,pcr
                blo     nck_l
                lda     n_nl,pcr
                deca
nck_l           sta     n_ri,pcr
                inca                    ; its end: before its last
                lbsr    ls_get          ;   character, unless the last
                addd    n_base,pcr      ;   line (the zero)
                tfr     d,y
                lda     n_ri,pcr
                inca
                cmpa    n_nl,pcr
                beq     nck_e
                leay    -1,y
nck_e           lda     n_ri,pcr
                lbsr    ls_get
                addd    n_base,pcr
                tfr     d,x
                ldd     #TX0
                std     n_cx2,pcr
nck_c           pshs    y               ; the first character whose middle
                cmpx    ,s++            ;   is right of the pointer
                bhs     nck_s
                lda     ,x
                pshs    x,y
                jsr     GetCharWidth
                puls    x,y
                pshs    a
                lsra
                tfr     a,b
                clra
                addd    n_cx2,pcr
                cmpd    <mouseXPos
                puls    a
                bhi     nck_s
                tfr     a,b
                clra
                addd    n_cx2,pcr
                std     n_cx2,pcr
                leax    1,x
                bra     nck_c
nck_s           pshs    x
                lbsr    c_hide
                puls    d
                subd    n_base,pcr
                std     n_pos,pcr
                lbra    c_show

;----------------------------------------------------------------------
; helpers
;----------------------------------------------------------------------
; X = string -> D = its width in the system font
strw            ldd     #0
                pshs    d
sw_l            lda     ,x+
                beq     sw_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     sw_l
sw_x            puls    d,pc

s_title         fcn     "Notepad"
s_file          fcn     "Notepad Notes"

n_dirty         fcb     0               ; the page in memory changed
n_ok            fcb     0               ; n_lsn holds the file's sectors
n_lsn           zmb     MAXSEC*2        ; each data sector's LSN
n_npg           fcb     8               ; its pages (no file: 8 blank)
n_skip          fcb     0
n_need          fcb     0
n_segc          fdb     0
n_segl          fdb     0
n_page          fcb     0
n_pos           fdb     0               ; the cursor (offset in the page)
n_base          fdb     0               ; the page's address
n_nl            fcb     0               ; lines, and where each starts
n_nlo           fcb     0               ; the same before a change (n_lo
n_ls            zmb     2*(MAXL+1)      ;   must follow n_ls: nla_rest)
n_lo            zmb     2*(MAXL+1)
n_inc           fcb     0               ; n_lays, not n_lay
n_edit          fdb     0               ; where the change was
n_from          fdb     0
n_cl0           fcb     0               ;   and the cursor's line then
n_dl            fdb     0               ; the change: +1 or -1
n_li            fcb     0
n_p             fdb     0
n_w             fcb     0
n_sp            fdb     0
n_di            fcb     0
n_dy            fcb     0
n_de            fdb     0
n_ri            fcb     0
n_con           fcb     0               ; the cursor is on show, where
n_cy            fcb     0
n_cx            fdb     0
n_cx2           fdb     0
n_ch            fcb     0
n_tmp           fdb     0
n_ox            fdb     0               ; tab: the cursor's x, the stop,
n_tgt           fdb     0               ;   the cursor before a space
n_tp            fdb     0

ui_rec          zmb     UR_SIZE         ; the UI Library's record (include/uilib.inc)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
