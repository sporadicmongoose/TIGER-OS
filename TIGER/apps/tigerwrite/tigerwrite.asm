; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tigerwrite.asm - TigerWRITE, TIGER's word processor (0.523 on;
; 2026-11-08; named TigerWRITE in 0.524, since it is not GEOS's geoWrite):
; written from scratch to geoWrite's document format (docs/research-
; geowrite-apple2.md, section 1: Michael Steil's "Inside geoWrite"), so
; documents move between the C64, C128, Apple II and the CoCo. Nothing of
; Berkeley's geoWrite is copied.
;
; It is the only program on its own runtime disk (no deskTop, no desk
; accessories: 2026-11-08); the disk's Autostart starts it and
; quitting returns to Disk BASIC. It may use all the memory the machine
; has (extended RAM, a CoCo 3's, swap) through virtual memory.
;
; Step 0 (this file): the skeleton: the menus, the page area, quit.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "version.inc"
                include "uilib.inc"
                include "aksyms.inc"    ; (0.012) pool pages for the fonts
                include "fontlib.inc"   ; (0.025) the Font Library's calls
                include "iolib.inc"     ; (0.050) printing: PR_ calls
                include "displib.inc"   ; (2026-12-19) the Display manager's
                include "hw.inc"        ; (0.032) the MOOH's registers

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     gw_start
                fdb     0               ; (0.019: the page is in pool pages)
mod_name        fcs     "TigerWRITE"

GW_BAR          equ     1               ; 1: a window with the deskTop's title
                                        ;   bar across its top; 0: the name in
                                        ;   a tab right of the menus
MB_H            equ     13              ; the menu bar's rows
                ifne    GW_BAR
PG_TOP          equ     MB_H+12         ; the ruler strip: below the title bar
                else
PG_TOP          equ     MB_H            ;   or right below the menu bar
                endc
RL_H            equ     9               ; the ruler strip (0.013: 8 rows, as
                                        ;   geoWrite's; it was 14)
CT_H            equ     9               ; the row of boxes under it
PBX             equ     176             ; the page box, right of the menus
CLK_X           equ     200             ; the clock's room, right of that
GW_PGSZ         equ     7002            ; the page's text, as on the disk (one
                                        ;   page at a time, read when shown;
                                        ;   0.004: geoWrite's own limit, 7000
                                        ;   bytes, fits; it was 4096)
                ifne    GW_BAR
NROWS           equ     15              ; text lines on show
                else
NROWS           equ     16
                endc
LH              equ     10              ; a line's height (the system font)
PGW             equ     480             ; the page's width, dots

;----------------------------------------------------------------------

; the page area: the ruler strip, then the white page
; (TigerWRITE 0.033) the page moved across, or another view: the ruler and
; the text drawn again, not the window (gw_draw draws the frame too, which
; on a 64K CoCo 2 may mean the fonts let go and the UI Library read again:
; seconds of an empty desk)
gw_hmove        clra
                jsr     SetPattern
                lda     #RL_Y+1         ; the ruler's rows under its line
                ldb     #PG_TOP+RL_H+CT_H-1
                bsr     ghm_clr
                lda     #PG_TOP+RL_H+CT_H+1     ; the text area
                ldb     #AR_BOT
                bsr     ghm_clr
                lbsr    gw_pbox
                lbsr    gw_ruler
                tst     gw_isopen,pcr
                lbne    gw_render
                rts
ghm_clr         exg     a,b             ; (r2H is first: A the top, B the foot)
                std     <r2
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #2
                std     <r4
                jmp     Rectangle

; (0.034) the window without the UI Library: white, framed, the title
; reversed in a black bar (as UI_WIN's, plainer; its close box is tested
; by gw_press, so it works the same)
gw_fwin         clra
                jsr     SetPattern
                lda     #MB_H
                sta     <r2L
                lda     #190
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     gw_wr,pcr
                subd    #1
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                lda     #1
                jsr     SetPattern
                lda     #MB_H+1
                sta     <r2L
                lda     #MB_H+10
                sta     <r2H
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #2
                std     <r4
                jsr     Rectangle
                jsr     UseSystemFont
                leax    gw_title,pcr
                stx     <r0
                ldd     #8
                std     <r11
                lda     #MB_H+8
                sta     <r1H
                lda     #SET_REVERSE
                sta     <currentMode
                jsr     PutString
                clr     <currentMode
                clra
                jmp     SetPattern

gw_draw         lda     #2              ; the window behind: the desk's grey
                jsr     SetPattern      ;   (0.003: below the menu bar, which
                lda     #MB_H           ;   stays as it is)
                sta     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     gw_wr,pcr
                std     <r4
                jsr     Rectangle
                ifne    GW_BAR
                lda     #MB_H           ; the window, as the deskTop's: its
                sta     <r2L            ;   title bar joined to it (the UI
                lda     #190            ;   Library)
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     gw_wr,pcr
                subd    #1
                std     <r4
                lda     ui_desc         ; (0.032: the UI Library out, and the
                inca                    ;   fonts holding the pool on a 64K
                bne     gsh_u           ;   CoCo 2: the fonts given back so it
                tst     tw_xram,pcr     ;   (not on a MOOH: there they are not
                bne     gsh_u           ;   in the pool, and come back only
                lbsr    gf_drop         ;   through tw_fpre) can be read; they come back as the
                ldx     #fn_desc        ;   page is drawn; the Font Library
                jsr     md_free         ;   too, idle now: it lay in the middle
gsh_u           leax    gw_title,pcr    ;   of the room the UI Library needs)
                UI      UI_WIN
                lda     ui_desc         ; (0.034: still no room for it - a
                inca                    ;   full page on a 64K CoCo 2 - the
                bne     gsh_w           ;   window drawn plainly here: a
                lbsr    gw_fwin         ;   frame and a black title bar)
gsh_w
                ldd     #190*256+MB_H   ; (its close box: gw_press)
                std     ui_rec+UR_B,pcr
                ldd     #0
                std     ui_rec+UR_L,pcr
                ldd     gw_wr,pcr
                subd    #1
                std     ui_rec+UR_R,pcr
                ldd     #0
                std     <r3
                ldd     gw_wr,pcr
                subd    #1
                std     <r4
                endc
                ifne    GW_BAR
                lda     #1              ; (the window is the UI Library's:
                jsr     SetPattern      ;   only the line under the ruler is
                lda     #PG_TOP+RL_H+CT_H ;   drawn here)
                sta     <r2L
                sta     <r2H
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #2
                std     <r4
                jsr     Rectangle
                clra
                jsr     SetPattern
                else
                clra                    ; the ruler strip, white, framed
                jsr     SetPattern
                lda     #PG_TOP
                sta     <r2L
                lda     #PG_TOP+RL_H-1
                sta     <r2H
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                lda     #PG_TOP+RL_H    ; the page
                sta     <r2L
                lda     #191-GW_BAR
                sta     <r2H
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                endc
                lbsr    gw_pbox         ; (0.013) the page box, the boxes
                lbsr    gw_ctl          ;   under the ruler
                lbsr    gw_ruler        ; (0.006) the ruler in its strip, the
                ifeq    GW_BAR
                lbsr    gw_tab          ;   name in the tab right of the menus
                endc
                tst     gw_isopen,pcr
                lbne    gw_render
                rts

;----------------------------------------------------------------------
; keys: CLEAR+letter, the menus' shortcuts
gw_key          inc     tw_on,pcr
                bsr     gk_one          ; (0.030) then the keys TigerWRITE
gk_more         ldb     tw_qt,pcr       ;   took in during its draws, in the
                cmpb    tw_qh,pcr       ;   order typed
                bne     gk_m1
                clr     tw_on,pcr
                rts
gk_m1
                lbsr    tw_getc
                sta     keyData
                bsr     gk_one
                bra     gk_more
gk_one          lda     keyData         ; (0.017: typing; the arrows move the
                bmi     gk_s            ;   cursor, the window after it)
                beq     gk_x            ; (0.036: CLEAR+1..4 - the function
                cmpa    #KEY_F4         ;   keys F1..F4 - are shortcuts too:
                bls     gk_s            ;   the styles)
                tst     gw_isopen,pcr
                beq     gk_x
                lbra    ed_key
gk_s
                leax    gw_keys,pcr
gk_lp           ldb     ,x
                beq     gk_x
                cmpb    keyData
                beq     gk_go
                leax    3,x
                bra     gk_lp
gk_go           ldd     1,x             ; an offset in this module
                leax    mod_start,pcr
                leax    d,x
                jmp     ,x
gk_x            rts

;----------------------------------------------------------------------
; the menus' actions

gw_quit         jsr     GotoFirstMenu
                lbsr    gw_ask          ; (TigerWRITE 0.026: changed? asked)
                bcs     gq_x
                lbsr    cb_free         ; (0.034: the clipboard let go)
                lbsr    gf_drop
                lbsr    gw_shut         ; (0.005: the document closed first)
                lbsr    tw_xout         ; (0.032: the block given back)
                lbsr    ov_vfree        ; (0.042: the overlays' memory)
                jmp     EnterDeskTop    ; (a runtime disk: Disk BASIC)
gq_x            rts

; file > new (0.020): the document on show closed (written if changed), an
; empty one in its place
gw_unt          fcb     0               ; the document has no file yet

; the untitled document's name asked for and its file made (File Tools,
; routine 8). Carry set: not (no name given, or it could not be made)

;----------------------------------------------------------------------
; file > open (0.003; 2026-11-11: open and save first): a
; geoWrite document picked in the File Selector; its settings from the
; header block, then page 1 read and shown. One page is in memory at a
; time, as it is on the disk (docs/research-geowrite-apple2.md, 1).
;----------------------------------------------------------------------
gw_open         jsr     GotoFirstMenu
                lbsr    gw_ask
                lbcs    gq_x
                lbsr    gf_drop         ; (0.012: room for the File Selector)
                lbsr    tw_out          ; (0.032: and the drawing code's pages)
                leax    gw_pick,pcr
                stx     <r5
                lda     #APPL_DATA
                sta     <r7L
                lda     #15
                sta     <r7H
                leax    s_class,pcr
                stx     <r10
                leax    dlg_open,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                sta     tw_ans,pcr
                lbsr    tw_in           ; (0.032: the code back first)
                lda     tw_ans,pcr
                cmpa    #OPEN
                lbne    gw_show
go_pick         lbsr    gw_shut
                clr     gw_chg,pcr
                clr     gw_unt,pcr      ; (0.022: a document with a file: it
                                        ;   was left set by the empty one, so
                                        ;   an opened document asked for a name
                                        ;   when saved and would not turn pages)
                leax    gw_pick,pcr     ; its name kept
                leau    gw_name,pcr
                ldb     #17
go_n            lda     ,x+
                sta     ,u+
                decb
                bne     go_n
                leax    gw_name,pcr
                stx     <r6
                jsr     FindFile
                bcs     go_err
                ldd     #dirEntryBuf
                std     <r9
                jsr     GetFHdrInfo
                bcs     go_err
                ldx     #fileHeader+$89 ; the settings: first page number,
                leau    gw_set,pcr      ;   flags, header and footer
                ldb     #9              ;   heights, page height
go_s            lda     ,x+
                sta     ,u+
                decb
                bne     go_s
                leax    gw_name,pcr
                stx     <r0
                jsr     OpenRecordFile
                bcs     go_err
                inc     gw_isopen,pcr
                lda     #1
                sta     gw_vl,pcr
                clr     gw_page,pcr
                clr     gw_top,pcr
                ldd     #0
                std     gw_xo,pcr
                lbsr    sw_openh        ; (0.044: its pages into memory)
                clra
                lbsr    gw_load
                beq     go_err          ; no first page: not a document
                lbra    gw_show
go_err          lbsr    gw_shut
                lbsr    gw_fresh
                lbsr    gw_show
                lbra    gw_noopen       ; (0.043: its box in overlay I)
;----------------------------------------------------------------------
; tw_out / tw_in (0.032): the pages from tw_tail to the module's end given
; back to the pool, then taken again and read from "TW Code" on the system
; drive (the current drive and folder put back: the File Selector's). An
; idle UI Library or File Tools sitting in them is let go first. If the
; code cannot be had again TigerWRITE cannot go on: it quits to the deskTop.
;----------------------------------------------------------------------
TW_TPG          equ     (mod_end-tw_tail+255)/256
tw_out          tst     tw_isout,pcr
                bne     two_x
                leax    tw_tail,pcr
                ldb     #TW_TPG
                jsr     mm_rel
                inc     tw_isout,pcr
two_x           rts
tw_in           tst     tw_isout,pcr
                lbeq    twi_x
                ldx     #ui_desc        ; (idle libraries out of the way: they
                jsr     md_free         ;   are read again when next called)
                ldx     #ft_desc
                jsr     md_free
                leax    tw_tail,pcr     ; every page free again?
                tfr     x,d
                tfr     a,b
                lda     #TW_TPG
twi_t           jsr     mm_pg_test
                lbne    twi_bad
                incb
                deca
                bne     twi_t
                leax    tw_tail,pcr     ; ours again
                tfr     x,d
                tfr     a,b
                lda     #TW_TPG
twi_u           jsr     mm_pg_use
                incb
                deca
                bne     twi_u
                clr     tw_isout,pcr
                lda     #OV_A           ; (0.035: the area holds A again)
                sta     ov_cur,pcr
                leax    s_twcode,pcr
                leay    tw_tail,pcr
                ldd     #mod_end-tw_tail
                lbsr    tw_rdsys
                bcs     twi_bad
twi_x           rts
; (0.035) X = a file's name in System, Y = where to, D = at most so many
; bytes: read from the system drive (the current drive and folder put
; back). Carry set: not found or not read
tw_rdsys        stx     tr_n,pcr
                sty     tr_d,pcr
                std     tr_l,pcr
                lda     curDrive
                sta     tw_drv,pcr
                jsr     GetCurDir
                std     tw_dir,pcr
                lda     sysDrv
                cmpa    tw_drv,pcr
                beq     trs_r
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
trs_r           ldx     tr_n,pcr
                stx     <r6
                jsr     FindFile
                bcs     trs_e
                ldx     tr_d,pcr
                stx     <r7
                ldd     tr_l,pcr
                std     <r2
                jsr     ReadFile
trs_e           pshs    cc
                lda     sysDrv
                cmpa    tw_drv,pcr
                beq     trs_d
                lda     tw_drv,pcr
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
trs_d           ldd     tw_dir,pcr
                jsr     SetCurDir
                puls    cc,pc
tr_n            fdb     0
tr_d            fdb     0
tr_l            fdb     0
twi_bad         leax    dlg_nocode,pcr  ; (no way on: said, then the deskTop)
                stx     <r0
                jsr     DoDlgBox
                lbsr    tw_xout
                jmp     EnterDeskTop
;----------------------------------------------------------------------
; (0.032) On a MOOH the pool is $2800-$5FFF (the window $6000-$7FFF is the
; extended-RAM libraries'), and TigerWRITE with its drawing code left the
; page 2 pages: the page goes into an 8K block of its own, shown in the
; window between the window's other uses (win3: every use puts it back),
; the system font ($7D00) copied into it. The block: the last of virtual
; memory's (moohN), taken only if no swap slot is in use, given back when
; TigerWRITE ends. The page then has 28 pages, at $6000, always.
;----------------------------------------------------------------------
tw_xout         tst     tw_xram,pcr
                beq     txo_x
                clr     tw_xram,pcr
                pshs    cc
                orcc    #$50
                lda     #MOOH_SYS+3     ; (TIGER 0.709: the system's segment 3
                sta     win3            ;   is block $3A on a MOOH, not own RAM)
                sta     MOOH_TR0+3
                puls    cc
                inc     moohN
                ldd     #0
                std     gw_buf,pcr
                clr     gw_bpg,pcr
txo_x           rts
;----------------------------------------------------------------------
; tw_fpre (0.032): on a machine whose fonts are kept in extended RAM (a
; MOOH; fx_n), a font is read through pool pages for a moment (Roma 18:
; 10) and TigerWRITE leaves too few: the page's fonts not held yet are read
; now, with the drawing code's pages lent (tw_out/tw_in). Page view only;
; nothing done if every font is held.
;----------------------------------------------------------------------
tw_fpre         lda     fx_n
                beq     tfp_x
                lda     gw_view,pcr
                cmpa    #2
                bne     tfp_x
                clr     tfp_m,pcr       ; any not held?
                clr     tfp_nd,pcr
                bsr     tfp_scan
                tst     tfp_nd,pcr
                beq     tfp_x
                lbsr    tw_out          ; then read with the room lent
                inc     tfp_m,pcr
                bsr     tfp_scan
                lbsr    tw_in
                tst     f_vlir_open     ; (the library closed the document's
                bne     tfp_s           ;   record file to read them)
                clr     gw_vl,pcr
tfp_s           jsr     UseSystemFont
tfp_x           rts
; the page's font codes, each asked about (tfp_m 0) or read (1)
tfp_scan        ldx     gw_buf,pcr
tfs_l           lda     ,x
                beq     tfs_x
                cmpa    #$0C
                beq     tfs_x
                cmpa    #$11            ; a ruler: 27 bytes
                bne     tfs_1
                leax    27,x
                bra     tfs_l
tfs_1           cmpa    #$10            ; a picture: 5
                bne     tfs_2
                leax    5,x
                bra     tfs_l
tfs_2           cmpa    #$17            ; a font: its ID word
                beq     tfs_f
                leax    1,x
                bra     tfs_l
tfs_f           lda     2,x
                ldb     1,x
                leax    4,x
                cmpd    #64             ; (the system's own)
                blo     tfs_l
                pshs    x
                tst     tfp_m,pcr
                bne     tfs_u
                FONT    FN_HAVE
                bcc     tfs_n
                inc     tfp_nd,pcr
                bra     tfs_n
tfs_u           FONT    FN_USE
tfs_n           puls    x
                bra     tfs_l
tfs_x           rts
tfp_m           fcb     0
tfp_nd          fcb     0
tw_xram         fcb     0
tw_blk          fcb     0
tw_isout        fcb     0
tw_ans          fcb     0
; (0.044) the pages in memory: in the part that stays, since the code
; read back from "TW Code" would clear them
sw_p            fdb     0               ; its pool pages (0: none)
sw_on           fcb     0               ; the pages are in it
sw_pend         fcb     0               ; page + 1 written, not yet put in it
sw_need         fcb     0               ; to be built (again)
tw_drv          fcb     0
tw_dir          fdb     0
s_twcode        fcn     "TW Code"
dlg_nocode      fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_nc1
                fcb     DBTXTSTR,16,38
                fdb     s_nc2
                fcb     OK,16,70
                fcb     0
s_nc1           fcn     "TigerWRITE could not read"
s_nc2           fcn     "TW Code from the disk."
dlg_open        fcb     DEF_DB_POS|1
                fcb     DBGETFILES,4,4
                fcb     OPEN,17,8
                fcb     CANCEL,17,40
                fcb     0
s_class         fcn     "Write Image"

; file > update (0.005): the page on show written to its record now. As
; geoWrite, a page is also written when another is turned to and when the
; document is closed, if it was changed (gw_dirty: set by editing, when
; there is some).
gw_chg          fcb     0               ; changes written since opened or saved
gw_dirty        fcb     0

; file > close
gw_close        jsr     GotoFirstMenu
                lbsr    gw_ask
                lbcs    gq_x
                bsr     gw_shut
                lbsr    gw_fresh        ; (0.020: an empty one to type on)
                lbra    gw_show
gw_shut         tst     gw_isopen,pcr
                beq     gsh_x
                lbsr gw_flush
                tst     gw_vl,pcr       ; (0.012: closed already if a font
                beq     gsh_c           ;   was read after it)
                jsr     CloseRecordFile
                clr     gw_vl,pcr
gsh_c           clr     gw_isopen,pcr
                lbsr    sw_free         ; (0.044)
                lbsr    gb_free         ; (0.019)
gsh_x           rts


; A = a page (0-60): its record into the page buffer. Z set: none.
; (0.019: the page's buffer is pool pages, as many as the page needs and
; some to type in - gb_*, below - so that the fonts have the rest: 7K kept
; for every page left no room for two fonts on a 64K machine.)
gw_load         pshs    a
                clr     gl_try,pcr
                lda     fn_pg           ; (the fonts' buffer, if it was made
                cmpa    #FN_PMAX        ;   small: made again after this)
                bhs     gl_a
                lbsr    gf_drop
gl_a            lbsr    gb_free
                ldd     #0
                std     gl_len,pcr
                lbsr    gb_most         ; all the pool can spare, to read into
                lbsr    sw_try          ; (0.044: from memory: D its length)
                bcc     gl_sw
                lbsr    gw_reopen       ; (0.012: after a font was read)
                bcs     gl_e
                lda     ,s
                jsr     PointRecord
                bcs     gl_e
                ldx     gw_buf,pcr
                stx     <r7
                lda     gw_bpg,pcr
                clrb
                subd    #1
                std     <r2
                jsr     ReadRecord
                bcs     gl_e
                ldd     <r7
                subd    gw_buf,pcr
                std     gl_len,pcr
                addd    #1              ; (it filled the buffer: cut short?
                cmpa    gw_bpg,pcr      ;   once more with the fonts' room)
                blo     gl_e
                tst     gl_try,pcr
                bne     gl_e
                inc     gl_try,pcr
                lbsr    gf_drop
                bra     gl_a
gl_sw           std     gl_len,pcr
gl_e            ldx     gw_buf,pcr
                ldd     gl_len,pcr
                clr     d,x             ; (always ended)
                addd    #GB_ROOM+256    ; the pages it needs, and room to
                tst     tw_xram,pcr     ;   type: the rest given back (0.032:
                bne     gl_k            ;   not from its own block)
                cmpa    gw_bpg,pcr
                bhs     gl_k
                ldb     gw_bpg,pcr
                sta     gw_bpg,pcr
                pshs    a
                subb    ,s+             ; B = pages to give back
                adda    gw_buf,pcr      ; (the buffer starts on a page)
                pshs    b
                clrb
                tfr     d,x
                puls    b
                jsr     mm_rel
gl_k            lda     #AO_OPEN        ; (0.035: an add-on told)
                lbsr    ao_event
                lbsr    tw_fpre         ; (0.032: its fonts, on a MOOH)
                lbsr    ed_home         ; (0.017: the cursor at its start)
                ldx     gw_buf,pcr
                puls    a
                tst     ,x
                rts
gl_len          fdb     0
gl_try          fcb     0

GB_ROOM         equ     768             ; room to type in, at least
GB_MAX          equ     28              ; a page: 7000 bytes at most
; the page's buffer given back
gb_free         tst     tw_xram,pcr     ; (0.032: its own block: kept)
                bne     gbf_x
                ldx     gw_buf,pcr
                beq     gbf_x
                ldb     gw_bpg,pcr
                jsr     mm_rel
                ldd     #0
                std     gw_buf,pcr
                clr     gw_bpg,pcr
gbf_x           rts
; the page's buffer: all the pool can spare (FN_KEEP pages left), GB_MAX
; at most
gb_most         tst     tw_xram,pcr
                bne     gbx_w
                jsr     mm_free_pages
                subd    #FN_KEEP
                bgt     gbm_1
                ldd     #4
gbm_1           cmpd    #GB_MAX
                bls     gbm_2
                ldd     #GB_MAX
gbm_2
; B pages for it, or as many fewer as there are in one piece
gb_get          tst     tw_xram,pcr     ; (0.032: the block's 28 pages)
                beq     gbg_p
gbx_w           ldx     #$6000
                ldb     #GB_MAX
                bra     gbg_ok
gbg_p           pshs    b
                jsr     mm_alloc
                puls    b
                bcc     gbg_ok
                decb
                bne     gb_get
                ldd     #0              ; (none at all: not to be)
                std     gw_buf,pcr
                clr     gw_bpg,pcr
                orcc    #1
                rts
gbg_ok          stx     gw_buf,pcr
                stb     gw_bpg,pcr
                clr     ,x
                rts
; the page's buffer 4 pages bigger (typing filled it): carry set if it
; cannot be (the page is full, or the pool is)
gb_grow         lda     gw_bpg,pcr
                cmpa    #GB_MAX
                lbhs gbw_no
                adda    #4
                cmpa    #GB_MAX
                bls     gbw_1
                lda     #GB_MAX
gbw_1           sta     gbw_n,pcr
                ldd     gw_buf,pcr      ; (0.038) the pages right after it
                adda    gw_bpg,pcr      ;   free: taken there, nothing moved
                tfr     a,b             ;   (a new buffer and a copy needs
                lda     gbw_n,pcr       ;   both at once: on a 64K CoCo 2
                suba    gw_bpg,pcr      ;   never there for a long page)
                pshs    d
gbw_t           jsr     mm_pg_test
                bne     gbw_m
                incb
                deca
                bne     gbw_t
                puls    d
gbw_u           jsr     mm_pg_use
                incb
                deca
                bne     gbw_u
                lda     gbw_n,pcr
                sta     gw_bpg,pcr
                andcc   #$FE
                rts
gbw_m           puls    d
                clr     gl_try,pcr
gbw_a           ldb     gbw_n,pcr
                jsr     mm_alloc
                bcc     gbw_c
                tst     gl_try,pcr      ; (no room: the fonts' buffer goes)
                bne     gbw_no
                inc     gl_try,pcr
                lbsr    gf_drop
                bra     gbw_a
gbw_c           pshs    x
                ldu     gw_buf,pcr
                lda     gw_bpg,pcr
                clrb
                tfr     d,y
gbw_l           lda     ,u+
                sta     ,x+
                leay    -1,y
                bne     gbw_l
                ldx     gw_buf,pcr
                ldb     gw_bpg,pcr
                jsr     mm_rel
                ldd     gw_cur,pcr      ; (the cursor: the same place in it)
                subd    gw_buf,pcr
                addd    ,s
                std     gw_cur,pcr
                puls    x
                stx     gw_buf,pcr
                lda     gbw_n,pcr
                sta     gw_bpg,pcr
                clr     ed_qv,pcr       ; (what was kept of a line: gone)
                clr     gl_n,pcr
                andcc   #$FE
                rts
gbw_no          orcc    #1
                rts
gbw_n           fcb     0
gw_buf          fdb     0               ; the page: its pool pages,
gw_bpg          fcb     0               ;   how many

; the whole window again: the title ("name - page n"), the page
gw_show         leau    gw_title,pcr
                leax    s_untitled,pcr
                tst     gw_isopen,pcr
                beq     gsw_c
                leax    gw_name,pcr
gsw_c           lda     ,x+
                beq     gsw_z
                cmpa    #$A0
                beq     gsw_z
                sta     ,u+
                bra     gsw_c
gsw_z           clr     ,u
                lbra    gw_draw

; the arrow keys: up and down by 4 lines, left and right across the page
gw_arrow        tst     gw_isopen,pcr
                beq     ga_x
                cmpa    #KEY_DOWN
                bne     ga_1
                tst     gw_more,pcr
                beq     ga_x
                lda     gw_top,pcr
                adda    #4
                sta     gw_top,pcr
                bra     ga_r
ga_1            cmpa    #KEY_UP
                bne     ga_2
                lda     gw_top,pcr
                beq     ga_x
                suba    #4
                sta     gw_top,pcr
                bra     ga_r
ga_2            ldb     gw_view,pcr     ; (64 columns: the whole line shows)
                cmpb    #1
                beq     ga_x
                cmpa    #KEY_RIGHT
                bne     ga_3
                ldd     gw_xo,pcr
                cmpd    gw_xm,pcr
                bhs     ga_x
                addd    #116
                std     gw_xo,pcr
                lbra    gw_hmove        ; (the ruler moves with the page)
ga_3            cmpa    #KEY_LEFT
                bne     ga_x
                ldd     gw_xo,pcr
                beq     ga_x
                subd    #116
                std     gw_xo,pcr
                lbra    gw_hmove
ga_r            lbra    gw_render
ga_x            rts


;----------------------------------------------------------------------
; gw_tab (0.006; 2026-11-11: as geoWrite's): the document's name
; in a tab right of the menus; a name too long for it ends in two dots.
;----------------------------------------------------------------------
TABX            equ     176             ; past the menu bar (0-173)
gw_tab          lda     #2              ; a tab joined to the window below:
                jsr     SetPattern      ;   black, its top corners rounded,
                clr     <r2L            ;   the name white on it; no close box
                lda     #MB_H-1
                sta     <r2H
                ldd     #TABX-2
                std     <r3
                ldd     gw_wr,pcr
                std     <r4
                jsr     Rectangle
                lda     #1
                jsr     SetPattern
                lda     #1
                sta     <r2L
                lda     #MB_H-1
                sta     <r2H
                ldd     #TABX+3
                std     <r3
                ldd     gw_wr,pcr
                subd    #3
                std     <r4
                jsr     Rectangle
                lda     #2
                sta     <r2L
                ldd     #TABX+2
                std     <r3
                ldd     gw_wr,pcr
                subd    #2
                std     <r4
                jsr     Rectangle
                lda     #4
                sta     <r2L
                ldd     #TABX+1
                std     <r3
                ldd     gw_wr,pcr
                subd    #1
                std     <r4
                jsr     Rectangle
                lda     <currentMode
                ora     #SET_REVERSE
                sta     <currentMode
                ldd     #TABX+8
                std     gw_x,pcr
                leax    gw_title,pcr
gtb_l           lda     ,x+
                beq     gtb_x
                sta     gw_c,pcr
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                addd    gw_x,pcr
                addd    #12
                cmpd    gw_wr,pcr
                bls     gtb_d
                tst     ,x
                beq     gtb_d
                lda     #'.
                bsr     gtb_p
                lda     #'.
                bsr     gtb_p
gtb_x           lda     <currentMode
                anda    #~SET_REVERSE
                sta     <currentMode
                clra
                jmp     SetPattern
gtb_d           lda     gw_c,pcr
                bsr     gtb_p
                bra     gtb_l
gtb_p           pshs    x
                pshs    a
                ldd     gw_x,pcr
                std     <r11
                lda     #MB_H-3
                sta     <r1H
                lda     ,s
                jsr     GetCharWidth
                tfr     a,b
                clra
                addd    gw_x,pcr
                std     gw_x,pcr
                puls    a
                jsr     PutChar
                puls    x,pc
ui_rec          zmb     UR_SIZE
; the clock right of the menus (the UI Library's, as the deskTop's): drawn
; when the minute changes
gw_tick         tst     ap_pend,pcr     ; (0.036: a font chosen in the menu,
                beq     gtk_a           ;   applied now, out of the menus)
                clr     ap_pend,pcr
                lbsr    gw_apply
gtk_a           tst     gw_pdr,pcr      ; (0.027) the page-box mark held: it
                beq     gtk_c           ;   follows the pointer
                lbsr    gw_pcalc
                cmpd    gw_pt,pcr
                beq     gtk_c
                std     gw_pt,pcr
                ldx     gw_xo,pcr
                pshs    x
                std     gw_xo,pcr
                lbsr    gw_pbox
                puls    x
                stx     gw_xo,pcr
gtk_c           tst     tw_isout,pcr    ; (0.048: the status bar, while the
                bne     gtk_s           ;   code it is in is here)
                lbsr    gw_stat
gtk_s           lda     minutes
                cmpa    gw_min,pcr
                beq     gtk_x
                lda     ui_desc         ; (0.032: only with the UI Library in:
                inca                    ;   it is not read for the clock alone,
                beq     gtk_x           ;   which waits for the next draw)
                lda     minutes
                sta     gw_min,pcr
                ldd     #CLK_X
                UI      UI_CLOCK
gtk_x           rts
gw_min          fcb     $FF
; a press outside the menus: the tab's close box closes the document
gw_press        tst     gw_isopen,pcr
                lbeq    gpr_x
                tst     <mouseData
                bmi     gpr_up
                lda     <mouseYPos      ; (0.027) in the page box: the mark
                cmpa    #MB_H-2         ;   taken; it follows the pointer
                bhi     gpr_t           ;   (gw_tick) and the window goes
                ldd     <mouseXPos      ;   where it is let go
                cmpd    #PBX
                blo     gpr_t
                cmpd    #PBX+19
                bhi     gpr_t
                lda     gw_view,pcr     ; (the 63-column view shows the
                cmpa    #1              ;   page's whole width)
                beq     gpr_x
                inc     gw_pdr,pcr
                ldd     gw_xo,pcr
                std     gw_pt,pcr
                rts
gpr_up          tst     rl_kind,pcr     ; (0.037: a ruler's mark let go)
                lbne    ed_rlr
                tst     gw_pdr,pcr
                lbeq    ed_rel          ; (0.034: a selection, if dragged)
                clr     gw_pdr,pcr
                lbsr    gw_pcalc
                cmpd    gw_xo,pcr
                beq     gpr_b
                std     gw_xo,pcr
                lbra    gw_hmove
gpr_b           lbra    gw_pbox
gpr_t           lda     <mouseYPos      ; (0.028) the row of boxes
                cmpa    #CT_Y
                blo     gpr_c
                cmpa    #CT_Y+CT_H-1
                lbls    ed_box
                cmpa    #RL_Y+RL_H-1    ; (0.037) the ruler: a mark taken
                lbls    ed_rlp
gpr_c
                ifeq    GW_BAR
                rts                     ; (a tab: no close box)
                endc
                lda     <mouseYPos      ; (0.032: the close box tested here,
                cmpa    #MB_H+1         ;   as the UI Library's UI_INCLOSE,
                lblo    gpr_x           ;   with no call: a call that could
                cmpa    #MB_H+9         ;   not read the library came back as
                bhi     gpr_tx          ;   a hit, and a click in the text
                ldd     gw_wr,pcr       ;   closed the document on a 64K
                subd    #12             ;   CoCo 2)
                cmpd    <mouseXPos
                lbhi    gpr_x
                addd    #8
                cmpd    <mouseXPos
                lblo    gpr_x
                lbra    gw_close
gpr_tx          cmpa    #AR_TOP         ; (0.036: only a press in the text is
                lbhs    ed_click        ;   one: not the title bar, the menus)
gpr_x           rts

;----------------------------------------------------------------------
; gw_ruler (0.006): the strip under the menus: the page's number at its
; left, then the ruler, a mark every 16 dots, a longer one and a number at
; each inch (80 dots), moving with the page (gw_xo).
;----------------------------------------------------------------------
RUL_X           equ     20              ; the ruler's first column on show
gw_ruler        leax    tiger4_rec,pcr  ; (0.013: 8 rows, as geoWrite's: the
                stx     <r0             ;   marks stand on its bottom row, the
                jsr     LoadCharSet     ;   numbers in TIGER 4)
                lda     #1
                jsr     SetPattern
                lda     #RL_Y           ; (0.017, a line between
                sta     <r2L            ;   the boxes and the ruler)
                sta     <r2H
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #2
                std     <r4
                jsr     Rectangle
                ldd     #0
                std     gw_rp,pcr
                clr     gw_rc,pcr
                clr     gw_ri,pcr
gru_l           ldd     gw_rp,pcr
                subd    gw_xo,pcr
                blt     gru_n
                addd    gw_x0,pcr
                cmpd    #1
                blo     gru_n
                cmpd    gw_cl,pcr
                bhi     gru_x
                std     <r3
                std     <r4
                lda     #RL_Y+RL_H-1
                sta     <r2H
                suba    #1
                tst     gw_rc,pcr
                bne     gru_s
                suba    #3              ; an inch: longer
gru_s           sta     <r2L
                jsr     Rectangle
                tst     gw_rc,pcr
                bne     gru_n
                lda     gw_ri,pcr       ; and numbered (not 0)
                beq     gru_n
                ldd     <r3
                addd    #1
                std     <r11
                lda     #RL_Y+6
                sta     <r1H
                lda     gw_ri,pcr
                adda    #'0
                jsr     PutChar
                ldb     gw_view,pcr     ; (64 columns: 10, 20, ... 60)
                cmpb    #1
                bne     gru_n
                lda     #'0
                jsr     PutChar
gru_n           ldd     gw_rp,pcr
                addb    gw_rst,pcr      ; (16 dots, an inch every 5th; 64
                adca    #0              ;   columns: 5 columns, a number
                std     gw_rp,pcr       ;   every 10)
                inc     gw_rc,pcr
                lda     gw_rc,pcr
                cmpa    gw_rmod,pcr
                blo     gru_c
                clr     gw_rc,pcr
                inc     gw_ri,pcr
gru_c           ldd     gw_rp,pcr
                cmpd    #PGW
                lbls    gru_l
gru_x           lda     gw_view,pcr     ; (0.037) the marks of the cursor's
                cmpa    #1              ;   paragraph's ruler (not in the
                beq     gru_y           ;   63-column view): the margins on
                ldx     rl_cur,pcr      ;   the top rows, the indent a bar
                beq     gru_y           ;   below them, the tabs at the foot
                lda     #RL_Y+1
                ldb     #RL_Y+2
                std     rm_tb,pcr
                ldb     1,x             ; the left margin: 3 dots on
                lda     2,x
                bsr     rm_put3
                ldb     3,x             ; the right: 3 dots before
                lda     4,x
                subd    #2
                bsr     rm_put3
                lda     #RL_Y+1
                ldb     #RL_Y+4
                std     rm_tb,pcr
                ldb     21,x            ; the paragraph's indent
                lda     22,x
                bsr     rm_put
                lda     #RL_Y+RL_H-3
                ldb     #RL_Y+RL_H-2
                std     rm_tb,pcr
                leau    5,x             ; the tabs set (PGW and on: none)
                ldb     #8
gru_t           pshs    b,u
                ldb     ,u
                lda     1,u
                anda    #$7F
                cmpd    #PGW-1          ; (479: unused, geoWrite's)
                bhs     gru_u
                subd    #1
                bsr     rm_put3
gru_u           puls    b,u
                leau    2,u
                decb
                bne     gru_t
gru_y           jsr     UseSystemFont
                clra
                jmp     SetPattern

;----------------------------------------------------------------------
; gw_pbox (0.013; 2026-11-11, from geoWrite 64's screen): the
; page box right of the menus: the page's number, and a small mark for
; where the window is on the page (across: gw_xo; down: gw_top).
;----------------------------------------------------------------------
; D = a column of the page: a mark there (rm_put: one dot wide, rm_put3:
; three), on the rows rm_tb (the top, the foot), if on show
rm_put3         pshs    x
                ldx     #2
                bra     rmp_go
rm_put          pshs    x
                ldx     #0
rmp_go          subd    gw_xo,pcr
                blt     rmp_x
                addd    gw_x0,pcr
                cmpd    #1
                blo     rmp_x
                std     <r3
                tfr     x,d
                addd    <r3
                cmpd    gw_cl,pcr
                bhi     rmp_x
                std     <r4
                ldd     rm_tb,pcr
                sta     <r2L
                stb     <r2H
                jsr     Rectangle
rmp_x           puls    x,pc
rm_tb           fdb     0
; (0.037) the ruler drawn again (its marks changed)
gw_rldraw       clra
                jsr     SetPattern
                lda     #RL_Y+1
                ldb     #PG_TOP+RL_H+CT_H-1
                lbsr    ghm_clr
                lbra    gw_ruler

gw_pbox         clra
                jsr     SetPattern
                clr     <r2L
                lda     #MB_H-2
                sta     <r2H
                ldd     #PBX
                std     <r3
                ldd     #PBX+19
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                tst     gw_isopen,pcr
                lbeq    gpb_x
                lda     gw_top,pcr      ; (0.014: the box is the page, the
                lsra                    ;   mark the window on it, anywhere
                lsra                    ;   in the box: down, a row for
                lsra                    ;   every 8 lines)
                cmpa    #7
                bls     gpb_r
                lda     #7
gpb_r           adda    #1
                sta     <r2L
                adda    #2
                sta     <r2H
                ldd     gw_xo,pcr       ; (across: the page's 480 dots are
                lbsr    gpb_sc          ;   the box's 18; the mark is as
                addd    #PBX+1          ;   wide as the window is on the
                std     <r3             ;   page - 2026-11-11 -
                lda     gw_view,pcr     ;   and all of it in the view that
                cmpa    #1              ;   shows the page's whole width)
                bne     gpb_p
                ldd     #17
                bra     gpb_w
gpb_p           ldd     gw_wr,pcr
                lbsr    gpb_sc
                subd    #3
gpb_w           addd    <r3
                cmpd    #PBX+18
                bls     gpb_c
                ldd     #PBX+18
gpb_c           std     <r4
                lda     #$FF
                jsr     FrameRectangle
                lda     gw_page,pcr     ; the page's number, over the mark
                adda    gw_set,pcr      ;   (the first page's: the
                ldx     #PBX+4          ;   settings' low byte)
                cmpa    #10
                bhs     gpb_2
                ldx     #PBX+7
gpb_2           stx     <r11
                ldb     #10             ; (under the mark when that is at
                stb     <r1H            ;   the page's top, as geoWrite's)
                ldb     #'0-1
gpb_t           incb
                suba    #10
                bhs     gpb_t
                adda    #10+'0
                pshs    a
                cmpb    #'0
                beq     gpb_1
                tfr     b,a
                jsr     PutChar
gpb_1           puls    a
                jsr     PutChar
                clr     <r2L            ; (the box's frame again: the number's
                lda     #MB_H-2         ;   cell reaches its bottom)
                sta     <r2H
                ldd     #PBX
                std     <r3
                ldd     #PBX+19
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                lda     #1              ; (and the menu bar's line under it)
                jsr     SetPattern
                lda     #MB_H-1
                sta     <r2L
                sta     <r2H
                jsr     Rectangle
                clra
                jsr     SetPattern
gpb_x           rts
; gw_pcalc (0.027): D = the first column on show for the mark centred on
; the pointer (the box's dots x 64 / 3), 0 to gw_xm
gw_pcalc        ldd     gw_wr,pcr       ; the mark's width / 2
                bsr     gpb_sc
                subd    #3
                lsra
                rorb
                pshs    d
                ldd     <mouseXPos
                subd    #PBX+1
                subd    ,s++
                bpl     gpc_1
                ldd     #0
gpc_1           lslb                    ; x 64
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                ldx     #-1             ; / 3
gpc_d           leax    1,x
                subd    #3
                bcc     gpc_d
                tfr     x,d
                cmpd    gw_xm,pcr
                bls     gpc_x
                ldd     gw_xm,pcr
gpc_x           rts
gw_pdr          fcb     0               ; the page-box mark held
gw_pt           fdb     0               ; where it was last drawn
; D = dots of the page: D = dots of the box (x 3 / 64)
gpb_sc          pshs    d
                lslb
                rola
                addd    ,s++
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                rts

;----------------------------------------------------------------------
; gw_ctl (0.013; 2026-11-11: geoWrite's row of boxes, in TIGER
; 4 so that it fits 256 dots): LEFT, CENTER, RIGHT, FULL and the line
; spacing 1, 1.5, 2, a box by each, the one in force filled: those of the
; cursor's paragraph (else the first on show). A click sets them (0.028:
; ed_box, twedit.asm).
;----------------------------------------------------------------------
CT_Y            equ     PG_TOP          ; the row's top (0.017, the
RL_Y            equ     PG_TOP+CT_H     ;   boxes above, the ruler under them,
                                        ;   its marks on the line over the text)
gw_ctl          lda     gw_caln,pcr     ; (0.028: what they show, kept)
                sta     gw_dal,pcr
                lda     gw_cspc,pcr
                sta     gw_dsp,pcr
                clra
                jsr     SetPattern
                lda     #CT_Y
                sta     <r2L
                lda     #CT_Y+CT_H-1
                sta     <r2H
                ldd     #1
                std     <r3
                ldd     gw_wr,pcr
                subd    #2
                std     <r4
                jsr     Rectangle
                leax    tiger4_rec,pcr
                stx     <r0
                jsr     LoadCharSet
                leau    gct_tab,pcr
gct_l           ldb     ,u+             ; a word: its column, its text
                beq     gct_b
                clra
                std     <r11
                lda     #CT_Y+6
                sta     <r1H
                stu     <r0
                pshs    u
                jsr     PutString
                puls    u
gct_s           lda     ,u+
                bne     gct_s
                bra     gct_l
gct_b           jsr     UseSystemFont
                leau    gct_box,pcr     ; the boxes: 4 for the alignment,
                clr     gw_rc,pcr       ;   3 for the spacing
gct_x           ldb     ,u+
                beq     gct_e
                clra
                std     <r3
                addd    #4
                std     <r4
                lda     #CT_Y+1
                sta     <r2L
                lda     #CT_Y+5
                sta     <r2H
                lda     gw_rc,pcr
                cmpa    #4
                bhs     gct_sp
                cmpa    gw_caln,pcr
                bra     gct_c
gct_sp          suba    #4
                cmpa    gw_cspc,pcr
gct_c           bne     gct_o
                lda     #1              ; in force: filled
                jsr     SetPattern
                jsr     Rectangle
                clra
                jsr     SetPattern
                bra     gct_n
gct_o           lda     #$FF
                jsr     FrameRectangle
gct_n           inc     gw_rc,pcr
                bra     gct_x
gct_e           rts
gct_tab         fcb     3
                fcn     "LEFT"
                fcb     33
                fcn     "CENTER"
                fcb     71
                fcn     "RIGHT"
                fcb     105
                fcn     "FULL"
                fcb     150
                fcn     "SPACING"
                fcb     186
                fcn     "1"
                fcb     204
                fcn     "1.5"
                fcb     230
                fcn     "2"
                fcb     0
gct_box         fcb     21,59,93,123,192,218,236,0

gw_dal          fcb     0
gw_dsp          fcb     0
gw_rp           fdb     0
gw_rc           fcb     0
gw_ri           fcb     0
gw_wr           fdb     255             ; the screen's last column,
gw_cl           fdb     253             ;   the last a character may end in,
gw_xm           fdb     232             ;   the furthest the page moves left

;----------------------------------------------------------------------
; The views (0.010; 2026-11-11: Telewriter-64 had 64 characters a
; row): draft, the 8-point system font within the ruler's margins; 64
; columns, TIGER 4 (fonts/tiger4.txt, 4 dots a character) across the whole
; screen, 18 lines, the text fitted to the screen whatever the ruler says.
; (The page view, the document's own fonts: to come.)
;----------------------------------------------------------------------
gw_vpage        jsr     GotoFirstMenu
                lda     #2
                bra     gvw_go
gw_vdraft       jsr     GotoFirstMenu
                clra
                bra     gvw_go
gw_v64          jsr     GotoFirstMenu
                lda     #1
gvw_go          sta     ov_arg,pcr      ; (0.040: the view set, the menu's
                ldd     #OV_A*256+15    ;   marks and "63"/"40 columns": in
                lbra    ov_go           ;   overlay A, o_gw_view)
gw_setview      clr     gw_top,pcr
                clr     pc_n,pcr        ; (0.032: other line breaks in this view)
                clr     gl_n,pcr
                ldd     #0
                std     gw_xo,pcr
                lda     gw_view,pcr
                cmpa    #1
                beq     gsv_64
                ldd     #4
                std     gw_x0,pcr
                ldd     gw_wr,pcr
                subd    #2
                std     gw_cl,pcr
                lda     #2              ; (draft: two rows between lines;
                tst     gw_view,pcr     ;   the page view: one)
                beq     gsv_l
                deca
gsv_l           sta     gw_vlead,pcr
                ldd     #16*256+5
                bra     gsv_r
gsv_64          ldd     #1              ; (0.015, the window keeps
                std     gw_x0,pcr       ;   its outline in this view too; 63
                ldd     gw_wr,pcr       ;   columns fit inside it on 256 dots)
                subd    #2
                std     gw_cl,pcr
                clr     gw_vlead,pcr
                ldd     #20*256+2
gsv_r           sta     gw_rst,pcr
                stb     gw_rmod,pcr
                rts
gw_view         fcb     2               ; 0 draft, 1 TIGER 4 (63 columns), 2 page
gw_x0           fdb     4               ; the page's first column on the screen
gw_rst          fcb     16              ; the ruler: a mark's step,
gw_rmod         fcb     5               ;   a numbered one every so many
                include "tiger4.inc"    ; TIGER 4 (tools/mkbsw.py)

gw_isopen       fcb     0               ; a document is open
gw_page         fcb     0               ; its page on show (0-60)
gw_top          fcb     0               ; the first line on show
gw_xo           fdb     0               ; the first column on show
gw_more         fcb     0               ; lines below the window
gw_set          zmb     9               ; the header block's $89-$91
gw_line         fcb     0
gw_p            fdb     0
gw_x            fdb     0
gw_w            fdb     0
gw_left         fdb     0
gw_right        fdb     0
gw_tabs         zmb     16
gw_c            fcb     0
gw_cw           fcb     0
gw_pick         zmb     17
gw_name         zmb     17
gw_title        fcn     "Untitled"
                zmb     24
s_page          fcn     " - page "
s_untitled      fcn     "Untitled"

                include "twmenus.inc"
                include "twvars.inc"    ; (0.032) twpage's and twedit's data

;----------------------------------------------------------------------
; (TigerWRITE 0.032; the speed work, 2026-11-15, made TigerWRITE
; 2.3K bigger: on a MOOH, whose window $6000-$7FFF is not the pool's, the
; File Selector no longer had room beside it) The page drawing and the
; editing - code only, their data above - come last, from a page boundary:
; tw_out gives those pages back while the File Selector is up, tw_in takes
; them again and reads them from "TW Code" (System; the same bytes, made by
; the build from this module). Nothing in them runs while they are out.
;----------------------------------------------------------------------
                include "twov.asm"      ; overlays, add-on hooks (0.035)
; (0.043) A = a page: turned to it (gw_turn), the overlay that asked read
; again if writing the page left another in its place; Z as gw_turn's
gw_jturn        ldb     ov_cur,pcr
                pshs    b
                lbsr    gw_turn
                puls    a
                pshs    cc
                cmpa    ov_cur,pcr
                beq     gjt_x
                lbsr    ov_load
gjt_x           puls    cc,pc
; (0.044) in the part that stays: gw_load and gw_shut call them
; sw_try: (gw_load's) the page at 2,s from memory into the page buffer ->
; D its length; carry set: from its record
sw_try          tst     sw_on,pcr
                beq     swt_n
                tst     sw_need,pcr
                bne     swt_n
                lda     sw_pend,pcr     ; (the page written, not yet in it)
                beq     swt_1
                deca
                cmpa    2,s
                beq     swt_n
swt_1           lda     2,s
                cmpa    #61
                bhs     swt_n
                bsr     sw_at
                std     <r1
                ldx     gw_buf,pcr
                stx     <r0
                ldx     sw_p,pcr
                jsr     SWRead
                bcs     swt_n
                ldd     <r0
                subd    gw_buf,pcr
                andcc   #$FE
                rts
swt_n           orcc    #1
                rts
; sw_at: A = a page: the position at its start (the lengths before it
; added) -> X = the record, D = its length
sw_at           pshs    a
                ldx     sw_p,pcr
                clr     SW_POS,x
                clr     SW_POS+1,x
                clr     SW_POS+2,x
                leau    SWT,x
swa_l           tst     ,s
                beq     swa_d
                ldd     ,u++
                addd    SW_POS+1,x
                std     SW_POS+1,x
                bcc     swa_n
                inc     SW_POS,x
swa_n           dec     ,s
                bra     swa_l
swa_d           leas    1,s
                ldd     ,u
                rts
; sw_free: the sliding text and its pages given back
sw_free         ldx     sw_p,pcr
                beq     swf_x
                tst     sw_on,pcr
                beq     swf_p
                lda     SW_H,x
                jsr     VMFree
swf_p           ldx     sw_p,pcr
                ldb     #2
                jsr     mm_rel
                ldd     #0
                std     sw_p,pcr
swf_x           clr     sw_on,pcr
                clr     sw_pend,pcr
                clr     sw_need,pcr
                rts

                align   256
tw_tail         equ     *
; (0.043) A = a page: the one on show written if changed, A read and
; on show (Z clear); no such page: the one on show read again (Z set)
gw_turn         cmpa    #61
                bhs     gtn_n
                pshs    a
                lbsr    gw_flush
                lda     sw_pend,pcr     ; (0.047: this page written)
                pshs    a
                lbsr    sw_turn         ; (0.044)
                puls    a
                deca
                cmpa    gw_page,pcr     ; it may have room for text from the
                bne     gtn_j           ;   next: joined to it, and cut again
                lbsr    sw_join
                bcs     gtn_j
                lda     gw_page,pcr
                lbsr    gw_load
                inc     gw_dirty,pcr
                lbsr    gw_flush
                lbsr    sw_turn
gtn_j           tst     sw_fl,pcr       ; (0.049) text flowed on to the next
                beq     gtn_k           ;   page: it is cut in turn, and so
                clr     sw_fl,pcr       ;   on down the pages, before the
                lda     gw_page,pcr     ;   page wanted is shown
                inca
                cmpa    usedRecords
                bhs     gtn_k
                sta     gw_page,pcr
                lbsr    gw_load
                beq     gtn_k
                inc     gw_dirty,pcr
                lbsr    gw_flush
                lbsr    sw_turn
                bra     gtn_j
gtn_k
                lda     ,s
                lbsr    gw_load
                puls    a
                beq     gtn_b
                sta     gw_page,pcr
                clr     gw_top,pcr
                andcc   #$FB
                rts
gtn_b           lda     gw_page,pcr
                lbsr    gw_load
gtn_n           orcc    #4
                rts
; (TigerWRITE 0.041: out of the part that stays, for room)
; page > previous, next
gw_prevpg       jsr     GotoFirstMenu
                tst     gw_isopen,pcr
                beq     gpg_x
                lda     gw_page,pcr
                beq     gpg_x
                deca
                bra     gpg_go
gw_nextpg       jsr     GotoFirstMenu
                tst     gw_isopen,pcr
                beq     gpg_x
                lda     gw_page,pcr
                inca
gpg_go          tst     gw_unt,pcr      ; (0.020: one page until it is a file)
                bne     gpg_x
                lbsr    gw_turn
                lbne    gw_show
gpg_x           rts
                include "twpage.asm"    ; the page drawn, the fonts (0.012)
                include "twedit.asm"    ; typing (0.017)
;----------------------------------------------------------------------
; the overlay area (0.035, twov.asm): one overlay, assembled here; the
; module carries A, the build makes each from OVL=1..5 (tools/twov.py)
;----------------------------------------------------------------------
;----------------------------------------------------------------------
; (0.044) the pages in memory: on a machine with virtual memory (the
; overlays were loaded there: ov_vok) the document's pages are read once,
; at open, into one sliding text (the VM Manager's SWOpen, 0.689) and a
; page is read from there (sw_try), not from its record. A page written
; (overlay B) is noted (sw_pend) and put into the sliding text at the next
; page turn, from the page buffer (overlay L); repagination, which adds
; pages, has it built again (sw_need). Its record (SW_*) and the pages'
; lengths are in two pool pages of its own (sw_p), taken only then.
;----------------------------------------------------------------------
SW_H            equ     0               ; the sliding text's record (VM
SW_POS          equ     3               ;   Manager, 0.689): handle, position
SWT             equ     9+3*64          ; the pages' lengths (61 x 2) after it
OV_MAX          equ     768             ; (0.049: 1024 in 0.047-0.048)
                ifndef  OVL
OVL             equ     1
                endc
ov_area         equ     *
                ifeq    OVL-1
                lbra    o_gw_start
                lbra    o_gw_fresh
                lbra    o_gw_new
                lbra    o_gw_about
                lbra    o_gw_notyet
                lbra    o_gw_view       ; (0.040)
                include "ova.asm"
                endc
                ifeq    OVL-2
                lbra    o_gw_saveas
                lbra    o_gw_save
                lbra    o_gw_upd
                lbra    o_gw_ask
                lbra    o_gw_wrpage
                lbra    o_gw_flush
                include "ovb.asm"
                endc
                ifeq    OVL-3
                lbra    o_sel_off
                lbra    o_ed_rel
                lbra    o_sel_rm
                lbra    o_sel_del
                lbra    o_sel_show
                lbra    o_ks_ext        ; (0.045)
                include "ovc.asm"
                endc
                ifeq    OVL-4
                lbra    o_gw_cut
                lbra    o_gw_copy
                lbra    o_gw_paste
                lbra    o_cb_free
                include "ovd.asm"
                endc
                ifeq    OVL-5
                lbra    o_ed_box
                lbra    o_ed_rlp
                lbra    o_ed_rlr
                include "ove.asm"
                endc
                ifeq    OVL-6
                lbra    o_gw_fmenu
                lbra    o_gw_fsize
                lbra    o_gw_fpick
                lbra    o_gw_fsys
                include "ovf.asm"
                endc
                ifeq    OVL-7
                lbra    o_gw_plain
                lbra    o_gw_bold
                lbra    o_gw_italic
                lbra    o_gw_outline
                lbra    o_gw_under
                lbra    o_gw_apply
                include "ovg.asm"
                endc
                ifeq    OVL-8
                lbra    o_gw_repag
                include "ovh.asm"
                endc
                ifeq    OVL-9
                lbra    o_gw_svas
                lbra    o_gw_noopen     ; (0.043)
                include "ovi.asm"
                endc
                ifeq    OVL-10          ; (0.043) search
                lbra    o_gw_find
                include "ovj.asm"
                endc
                ifeq    OVL-11          ; (0.043) change
                lbra    o_gw_change
                include "ovk.asm"
                endc
                ifeq    OVL-12          ; (0.044) the pages in memory
                lbra    o_sw_main
                lbra    o_pgtop
                lbra    o_pgend
                lbra    o_lnbeg
                lbra    o_lnend
                lbra    o_sw_join       ; (0.047)
                include "ovl.asm"
                endc
                ifeq    OVL-13          ; (0.049) repagination's cut
                lbra    o_rp_cut
                include "ovm.asm"
                endc
                ifeq    OVL-14          ; (0.050) printing
                lbra    o_gw_print
                include "ovn.asm"
                endc
                ifeq    OVL-15          ; (0.050) a page printed
                lbra    pn_page
                include "ovo.asm"
                endc
ov_end          equ     *
                ifgt    OV_MAX-(ov_end-ov_area)
                fill    0,OV_MAX-(ov_end-ov_area)
                endc
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
