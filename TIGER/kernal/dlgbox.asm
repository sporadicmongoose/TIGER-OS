; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; dlgbox.asm - GEOS dialog boxes: DoDlgBox, RstrFrmDialogue; ErrorBox
; (2026-12-28) part 2 of the Kernal, piece 0 (kernal/k2.asm): its variables
; and all that others hold an address of are there
;
; DoDlgBox: r0 = dialog table (6809 byte order):
;   fcb type        bit 7 DEF_DB_POS: default box (x 32-223, y 32-127),
;                   else fcb top,bottom  fdb left,right follow;
;                   bits 0-4: shadow pattern (0 = no shadow), 3 px
;   then commands, ended by 0:
;     OK..DISK (1-6)   fcb column,row       system icon (column in bytes,
;                                           row in pixels, from the box)
;     DBTXTSTR         fcb x,y  fdb text    (y = baseline, from the box;
;                                                 y 12 or less: the title, in a
;                                                 black bar across the top)
;     DBVARSTR         fcb x,y,reg          text pointer in a register
;     DBGETSTRING      fcb x,y,reg,len      GetString field; RETURN closes
;                                           the box with DBGETSTRING
;     DBSYSOPV                              any other press closes it
;     DBGRPHSTR        fdb graphics string
;     DBGETFILES       fcb x,y              the file selector (r5 name buffer,
;                                           r7L type, r10 class; module
;                                           "File Selector", apps/fsel.asm)
;     DBOPVEC          fdb routine          otherPressVec while open
;     DBUSRICON        fcb column,row  fdb icon (fdb pic, fcb -,-,w,h,
;                                           fdb routine)
;     DB_USR_ROUTINE   fdb routine          called while drawing
; The application's vectors, icons, menus, processes, pattern and font are
; saved and switched off; the box is drawn on the front screen only and
; protected, and a nested MainLoop runs it. RstrFrmDialogue (a system icon
; does it for you) recovers the screen, restores everything and returns
; from DoDlgBox with r0L = sysDBData (the icon number, or DBSYSOPV).
;----------------------------------------------------------------------

DB_SHADOW       equ     1               ; shadow offset, pixels (0.525: RoundBox's; GEOS: 8;
                                        ;   smaller redraws faster)
DB_MAXIC        equ     9               ; (0.548: 8 was full: Settings has 8 panels and OK)

d_DoDlgBox      sts     db_sp           ; RstrFrmDialogue returns from here
                ldd     <r5             ; preserve caller parameters for DBGETFILES
                std     db_sv_r5
                ldd     <r7
                std     db_sv_r7
                ldd     <r10
                std     db_sv_r10
                ldx     #appMain        ; save the application's state
                ldu     #db_sv_vec
                ldb     #16
                lbsr    db_copy
                ldx     #baselineOffset
                ldu     #db_sv_font
                ldb     #16
                lbsr    db_copy
                lda     <mouseOn
                sta     db_sv_mon
                ldd     iconTab
                std     db_sv_itab
                lda     <dispBufferOn
                sta     db_sv_dbo
                ldd     <curPattern
                std     db_sv_pat
                lda     iconSelFlag
                sta     db_sv_isf
                ldx     #0              ; a clean environment
                stx     appMain
                stx     keyVector
                stx     inputVector
                stx     mouseFaultVec
                stx     otherPressVec
                stx     StringFaultVec
                clr     NumTimers       ; processes wait
                lda     <mouseOn
                anda    #~(SET_MENUON|SET_ICONSON)
                sta     <mouseOn
                lda     #ST_FLASH
                sta     iconSelFlag
                lbsr    ov_clear
                lda     #$80            ; front screen only
                sta     <dispBufferOn
                jsr     UseSystemFont
                clr     <currentMode
                lda     #1
                sta     db_on
                clr     db_itab         ; no icons yet
                ldd     #0
                std     db_itab+1
                sta     db_itab+3
; the box
                ldx     <r0
                lda     ,x+
                sta     db_shad
                bpl     db_pos
                lda     #1              ; (a GEOS program's positions: x 4/5)
                sta     db_scl
                lda     #DEF_DB_TOP     ; default position
                sta     db_top
                lda     #DEF_DB_BOT
                sta     db_bot
                ldd     #DEF_DB_LEFT
                std     db_left
                ldd     #DEF_DB_RIGHT
                std     db_right
                lbsr    db_fit          ; (or GEOS's size, if it needs it)
                bra     db_hdr
db_pos          clr     db_scl
                clr     <db_ysh
                lda     ,x+
                sta     db_top
                lda     ,x+
                sta     db_bot
                ldd     ,x++
                std     db_left
                ldd     ,x++
                std     db_right
db_hdr          stx     db_ptr
                lbsr    db_union        ; what it will cover: kept (0.525)
                lbsr    db_fits         ; (0.550) no bigger than the area
                lbsr    sv_push
db_body         lbsr    db_rect         ; TIGER's box (0.525): rounded, a
                lda     db_shad         ;   1-pixel shadow if it has one
                anda    #$1F
                beq     dbb_1
                lda     #1
dbb_1           jsr     RoundBox
; the commands
db_loop         ldx     db_ptr
                lda     ,x+
                lbeq    db_end
                cmpa    #DISK
                bls     db_sysic
                cmpa    #DBTXTSTR
                beq     db_txt
                cmpa    #DBVARSTR
                lbeq    db_var
                cmpa    #DBGETSTRING
                lbeq    db_getstr
                cmpa    #DBSYSOPV
                lbeq    db_sysopv
                cmpa    #DBGRPHSTR
                lbeq    db_grph
                cmpa    #DBGETFILES
                lbeq    db_files
                cmpa    #DBOPVEC
                lbeq    db_opvec
                cmpa    #DBUSRICON
                lbeq    db_usric
                cmpa    #DB_USR_ROUTINE
                lbeq    db_usr
                lbra    db_end          ; unknown: stop here

db_sysic        sta     db_t_cmd        ; system icon
                deca
                lsla
                ldu     #db_pics
                ldd     a,u             ; the Kernal's own picture and routine,
                lbsr    t_unrel         ;   stored so that DoIcons' relocation
                std     db_t_pic        ;   by the app base gives them back
                ldd     #6*256+16       ; 48 x 16
                std     db_t_w
                ldd     #db_sys
                lbsr    t_unrel
                std     db_t_rtn
                lbsr    db_addic
                lbra    db_next

db_txt          lbsr    db_xy           ; text (offset from the app base)
                ldd     ,x++
                lbsr    t_rel
                std     <r0
                lda     -3,x            ; (0.530) a text at y 12 or above:
                cmpa    #12             ;   the box's title, in a black bar
                bhi     db_put          ;   across its top, as a window's
db_ttl          stx     db_ptr
                lda     db_top
                inca
                sta     <r2L
                adda    #9
                sta     <r2H
                ldd     db_left
                addd    #1
                std     <r3
                ldd     db_right
                subd    #1
                std     <r4
                jsr     k_TitleBar
                lbra    db_loop
db_put          stx     db_ptr          ; (wrapped at the box's edge, the
                ldd     <r11            ;   next lines indented 8:
                addd    #8              ;   2026-11-03)
                std     <r12
                ldd     db_right
                subd    #4
                std     <rightMargin
                lbsr    k_PutWrap
                lbra    db_loop
db_var          lbsr    db_xy           ; text through a register
                ldb     ,x+
                clra
                tfr     d,y
                ldd     ,y
                std     <r0
                lda     -2,x            ; (0.539) at y 12 or above: the
                cmpa    #12             ;   title too, as DBTXTSTR's
                bhi     db_put
                bra     db_ttl
db_getstr       lbsr    db_xy           ; GetString field
                ldb     ,x+             ; register with the buffer address
                clra
                tfr     d,y
                ldd     ,y
                std     <r0
                lda     ,x+
                sta     <r2L
                stx     db_ptr
                clr     <r1L
                ldd     #db_gskey       ; RETURN closes the box
                std     keyVector
                jsr     GetString
                lbra    db_loop
d_gskey         lda     #DBGETSTRING
                lbra    db_ret
db_sysopv       ldd     #db_sysop
                std     otherPressVec
                bra     db_next
db_grph         ldd     ,x++            ; graphics string (offset)
                lbsr    t_rel
                std     <r0
                stx     db_ptr
                jsr     GraphicsString
                lbra    db_loop
db_files        lbsr    db_xy           ; the file selector at left + x, top + y
                stx     db_ptr          ;   (the module, loaded now: X = x,
                ldx     <r11            ;   A = y, U -> the caller's r5, r7,
                lda     <r1H            ;   r10, which loading overwrites)
                ldu     #db_sv_r5
                lbsr    k_fs_init
                lbra    db_loop
db_opvec        ldd     ,x++            ; routine (offset), stored as an address
                lbsr    t_rel
                std     otherPressVec
                bra     db_next
db_usric        clr     db_t_cmd        ; user icon
                ldd     2,x             ; its structure (offset from the app base);
                lbsr    t_rel           ;   its picture and routine stay offsets,
                tfr     d,u             ;   which DoIcons relocates
                ldd     ,u
                std     db_t_pic
                ldd     4,u
                std     db_t_w
                ldd     6,u
                std     db_t_rtn
                lbsr    db_addic
                leax    2,x
                bra     db_next
db_usr          ldd     ,x++            ; user routine (offset)
                lbsr    t_rel
                stx     db_ptr
                tfr     d,x
                jsr     ,x
                lbra    db_loop
db_next         stx     db_ptr
                lbra    db_loop

; all drawn: icons on, protect the box, and run it
db_end          ldx     #db_itab
                stx     <r0
                jsr     DoIcons
                lbsr    db_labels       ; the system buttons' words
                lbsr    db_focus        ; (0.713) and the focus
                lbsr    db_union
                lbsr    ov_set
                ldd     keyVector       ; no text field: the keys (below)
                bne     dbe_x
                ldd     #db_key
                std     keyVector
dbe_x           jmp     MainLoop

; (0.713, the CUA rules) the focus (TigerDraw's script: a dotted outline
; round it) on the button ENTER presses (the first OK or Open), if any;
; db_fi (2026-12-19) its number + 1, 0 none: the arrow keys move it (the
; Text Box module's routine 2, apps/textin.asm)
db_focus        clr     db_fi
                clrb
dbf_l           cmpb    db_itab
                bhs     dbf_x
                ldx     #db_cmds
                lda     b,x
                incb
                cmpa    #OK
                beq     dbf_f
                cmpa    #OPEN
                bne     dbf_l
dbf_f           stb     db_fi
                lda     #8              ; (B = its number + 1)
                mul
                ldu     #db_itab+4-8
                leau    d,u
                lda     3,u             ; the box: the button (TigerDraw's
                sta     <r2L            ;   focus script draws round it)
                adda    5,u
                deca
                sta     <r2H
                ldb     4,u
                addb    2,u
                bsr     dbf_x8
                subd    #1
                std     <r4
                ldb     2,u
                bsr     dbf_x8
                std     <r3
                lda     #TDS_FOCUS
                jmp     TigerDraw
dbf_x8          clra                    ; B = a column (bytes) -> D = pixels
                lslb
                rola
                lslb
                rola
                lslb
                rola
dbf_x           rts

; the system buttons (TIGER's UI, 0.525: one rounded picture, the
; words drawn over it, docs/ui-design.md)
db_labels       clrb
dbl_l           cmpb    db_itab
                bhs     dbl_x
                ldx     #db_cmds
                lda     b,x
                beq     dbl_n           ; a program's own icon
                pshs    b
                deca
                ldb     #8
                mul
                ldx     #db_lbl
                leax    d,x
                ldb     ,s
                lda     #8
                mul
                ldu     #db_itab+4
                leau    d,u
                ldb     2,u             ; its column, in pixels
                clra
                lslb
                rola
                lslb
                rola
                lslb
                rola
                addb    ,x+
                adca    #0
                std     <r11
                lda     3,u
                adda    #9              ; the baseline
                sta     <r1H
                stx     <r0
                jsr     PutString
                puls    b
dbl_n           incb
                bra     dbl_l
dbl_x           rts

; Keys in a dialog box (2026-11-01: GEOS's and Apple II GEOS's
; keyboard controls). RETURN = OK or Open (GEOS; Apple II GEOS); BREAK or
; ESC = Cancel or No (Apple II GEOS's esc); Y, N, O, C, D = Yes, No, Open,
; Cancel, Disk (Wheels' letters). RETURN never answers Yes: a Yes is
; typed. Only icons the box has count.
d_key           ldb     #3*2            ; the file selector's keys first
                lbsr    fs_call
                bcs     dbk_x
                lda     keyData
                anda    #$7F            ; (with CLEAR too)
                ldb     #2              ; (2026-12-19) the arrows and TAB
                lbsr    tb_call         ;   move the focus, ENTER presses
                bcc     dbk_t           ;   the button it is on, as in
                tsta                    ;   Windows and KDE: the Text Box
                beq     dbk_x           ;   module's routine 2 (carry and
                lbra    db_ret          ;   A = the button's answer)
dbk_t           ldx     #dbk_tab
dbk_l           ldb     ,x+
                beq     dbk_x
                cmpa    -1,x
                beq     dbk_f
dbk_s           tst     ,x+             ; past its icon list
                bne     dbk_s
                bra     dbk_l
dbk_f           lda     ,x+             ; the first of its icons the box has
                beq     dbk_x
                ldu     #db_cmds
                ldb     db_itab
dbk_c           decb
                bmi     dbk_f
                cmpa    b,u
                bne     dbk_c
                lbra    db_ret
dbk_x           rts
dbk_tab         fcb     CR,OK,OPEN,0
                fcb     KEY_STOP,CANCEL,NO,OK,0 ; (0.687: an OK-only box: OK)
                fcb     KEY_ESC,CANCEL,NO,OK,0
                fcb     'y,YES,0
                fcb     'n,NO,0
                fcb     'o,OPEN,0
                fcb     'c,CANCEL,0
                fcb     'd,DISK,0
                fcb     0

; X -> fcb x,y: r11 = left + x, r1H = top + y, X past them
db_xy           ldb     ,x+
                lbsr    db_sx
                clra
                addd    db_left
                std     <r11
                lda     ,x+
                adda    db_top
                sta     <r1H
                rts

; db_fit: a default box is 160 x 90 if what it holds fits there at 4/5
; across (each text measured in the system font); a box with a graphics
; string, a file list or a routine of its own (they draw where GEOS's box
; was) or a text too wide gets GEOS's 192 x 96 instead, unscaled. X = the
; first command (kept).
db_fit          pshs    x
dft_l           lda     ,x+
                beq     dft_x
                cmpa    #DISK
                bls     dft_2
                cmpa    #DBSYSOPV
                beq     dft_l
                cmpa    #DBOPVEC
                beq     dft_2
                cmpa    #DBGETSTRING
                beq     dft_4
                cmpa    #DBUSRICON
                beq     dft_4
                cmpa    #DBTXTSTR
                beq     dft_t
                cmpa    #DBVARSTR
                bne     dft_no          ; graphics, files, a routine
                ldb     2,x             ; text through a register
                clra
                tfr     d,y
                ldy     ,y
                bsr     dft_w
                bhi     dft_no
                leax    3,x
                bra     dft_l
dft_t           ldd     2,x             ; text (offset from the app base)
                lbsr    t_rel
                tfr     d,y
                bsr     dft_w
                bhi     dft_no
dft_4           leax    2,x
dft_2           leax    2,x
                bra     dft_l
dft_no          clr     db_scl          ; GEOS's box
                lda     #GEOS_DB_TOP
                sta     db_top
                lda     #GEOS_DB_BOT
                sta     db_bot
                ldd     #GEOS_DB_LEFT
                std     db_left
                ldd     #GEOS_DB_RIGHT
                std     db_right
dft_x           lbsr    db_shrink       ; (0.533) no wasted space
                puls    x,pc
; Y = a text, ,X its x in the box: HI if it would pass the right margin
; (styles take no room; bold makes each character one wider)
dft_w           ldb     ,x
                bsr     db_sx
                clra
                pshs    d
                clr     db_bold
dfw_l           lda     ,y+
                beq     dfw_x
                cmpa    #BOLDON
                bne     dfw_p
                sta     db_bold
dfw_p           cmpa    #PLAINTEXT
                bne     dfw_c
                clr     db_bold
dfw_c           cmpa    #$20
                blo     dfw_l
                pshs    x,y
                jsr     GetCharWidth
                puls    x,y
                tst     db_bold
                beq     dfw_n
                inca
dfw_n           tfr     a,b
                clra
                addd    ,s
                std     ,s
                bra     dfw_l
dfw_x           puls    d
                cmpd    #DEF_DB_RIGHT-DEF_DB_LEFT-4
                rts

; B = an x offset in the box: x 4/5 in a default box (a GEOS program's
; positions, made for 192 pixels; TIGER's box is 160: docs/ui-design.md)
db_sx           tst     db_scl
                beq     dsx_x
                lda     #205            ; (B x 205 / 256: 136 -> 108, 17 -> 13)
                mul
                tfr     a,b
dsx_x           rts

; db_place (0.532; 2026-11-08: button placement is the UI's,
; for 256 x 192): B = a system button's column as the program gave it ->
; its column in the box. By where the program meant it (its centre in
; the left, middle or right third of the box it was laid out for, GEOS's
; 24 columns for a default box): at the left 1 column in, at the right
; as far from the right edge, or centred. The row is the program's.
db_place        pshs    b
                ldd     db_right        ; the box's columns
                subd    db_left
                addd    #1
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lda     #24             ; the box the program meant
                tst     db_scl
                bne     dpl_1
                tfr     b,a
dpl_1           pshs    d               ; ,s that box, 1,s this one, 2,s B
                lda     2,s
                ldb     #3
                mul
                addb    #9              ; 3 x column + 9 vs the box: thirds
                cmpb    ,s
                blo     dpl_l
                lda     ,s
                lsla
                pshs    a
                cmpb    ,s+
                bhi     dpl_r
                ldb     1,s             ; the middle
                subb    #6
                lsrb
                bra     dpl_x
dpl_l           ldb     #1
                bra     dpl_x
dpl_r           ldb     1,s
                subb    #7
dpl_x           leas    3,s
                rts

; add an icon: X -> fcb column,row (from the box), db_t_* the rest;
; X past column and row
db_addic        lda     db_itab
                cmpa    #DB_MAXIC
                bhs     dai_x
                ldu     #db_cmds        ; what it returns
                ldb     db_t_cmd
                stb     a,u
                inc     db_itab
                ldb     #8
                mul
                ldu     #db_itab+4
                leau    d,u
                ldd     db_t_pic
                std     ,u
                ldd     db_left         ; column = left / 8 + offset
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                pshs    b
                ldb     ,x
                tst     db_t_cmd        ; a system button: placed by the UI
                beq     dai_u
                bsr     db_place
                bra     dai_c
dai_u           lbsr    db_sx
dai_c           addb    ,s+
                stb     2,u
                lda     1,x             ; row = top + offset (a system button
                adda    db_top          ;   moved up by db_shrink)
                suba    <db_ysh
                sta     3,u
                ldd     db_t_w
                std     4,u
                ldd     db_t_rtn
                std     6,u
dai_x           leax    2,x
                rts

; the box -> r2L/r2H/r3/r4
db_rect         lda     db_top
                sta     <r2L
                lda     db_bot
                sta     <r2H
                ldd     db_left
                std     <r3
                ldd     db_right
                std     <r4
                rts
; the box and its shadow, kept on the screen
db_union        bsr     db_rect
                lda     db_bot
                adda    #DB_SHADOW
                bcs     dbu_y
                cmpa    <scrYMax
                bls     dbu_y1
dbu_y           lda     <scrYMax
dbu_y1          sta     <r2H
                ldd     db_right
                addd    #DB_SHADOW
                cmpd    <scrXMax
                bls     dbu_x
                ldd     <scrXMax
dbu_x           std     <r4
                rts

; a system icon was clicked: return its number
d_sys           ldb     <r0L
                ldx     #db_cmds
                lda     b,x
                bra     db_ret
; DBSYSOPV: any other press closes the box
d_sysop         tst     <mouseData
                bmi     dbs_x           ; (release)
                lda     #DBSYSOPV
db_ret          cmpa    #OPEN           ; Open (or OK) on a folder in the
                beq     dbr_f           ;   file selector: into the folder,
                cmpa    #OK             ;   the box stays
                bne     dbr_x
dbr_f           pshs    a
                ldb     #1*2
                lbsr    fs_call
                puls    a
                bcc     dbr_x
                rts
dbr_x           sta     sysDBData
                bra     d_Rstr
dbs_x           rts

;----------------------------------------------------------------------
; RstrFrmDialogue: close the box and return from DoDlgBox
;----------------------------------------------------------------------
d_Rstr
                ldb     #2*2            ; the file selector: done (its pages
                lbsr    fs_call         ;   back to the pool; in its block on a
                clr     fs_on           ;   MOOH or CoCo 3 it stays: 0.740)
                ldx     #fs_desc
                lbsr    md_free
                jsr     PromptOff
                lbsr    ov_clear
                bsr     db_union
                lbsr    sv_pop
                ldx     #db_sv_vec
                ldu     #appMain
                ldb     #16
                lbsr    db_copy
                ldx     #db_sv_font
                ldu     #baselineOffset
                ldb     #16
                lbsr    db_copy
                lda     db_sv_mon
                sta     <mouseOn
                ldd     db_sv_itab
                std     iconTab
                lda     db_sv_dbo
                sta     <dispBufferOn
                ldd     db_sv_pat
                std     <curPattern
                lda     db_sv_isf
                sta     iconSelFlag
                clr     db_on
                lda     sysDBData
                sta     <r0L
                lds     db_sp
                rts

db_pics         fdb     db_btn2,db_btn,db_btn,db_btn,db_btn2,db_btn ; (OK, Open: the default's)
                include "dbicons.inc"

; db_shrink (0.533; 2026-11-08: no wasted space in a dialog box
; on the CoCo 2): a default box that fits 160 wide is shrink-wrapped. Its
; system buttons move up to 10 below the last text (db_ysh: how far) and
; the box ends 6 below them (or below the texts, if it has no buttons),
; centred on the screen. A box with anything else (a text field, its own
; icons, a graphics string, a file list, a routine) is left as laid out.
db_shrink       clr     <db_ysh
                tst     db_scl
                lbeq    dsk_r
                ldx     2,s             ; (db_fit's X: the commands)
                ldd     #$FF00          ; ,s the buttons' bottom row, 1,s
                pshs    d               ;   their top, 2,s the texts' bottom
                clr     ,-s
dsk_l           lda     ,x+
                beq     dsk_d
                ldb     1,x             ; (its row)
                cmpa    #DISK
                bls     dsk_i
                cmpa    #DBSYSOPV
                beq     dsk_l
                cmpa    #DBOPVEC
                beq     dsk_2
                cmpa    #DBTXTSTR
                beq     dsk_t
                cmpa    #DBGETSTRING    ; (0.535) a text field: as a text, its
                beq     dsk_g           ;   box 4 below the baseline
                cmpa    #DBUSRICON      ; (0.535) a program's icon: as a
                beq     dsk_u           ;   button
                cmpa    #DBVARSTR
                bne     dsk_no
                leax    -1,x            ; (3 bytes, not 4)
dsk_t           cmpb    #12             ; (the title is not counted)
                bls     dsk_4
                cmpb    2,s
                bls     dsk_4
                stb     2,s
dsk_4           leax    2,x
dsk_2           leax    2,x
                bra     dsk_l
dsk_g           addb    #4
                bra     dsk_t
dsk_u           leax    2,x             ; (4 bytes, not 2)
dsk_i           cmpb    1,s
                bhs     dsk_i2
                stb     1,s
dsk_i2          cmpb    ,s
                bls     dsk_2
                stb     ,s
                bra     dsk_2
dsk_d           ldb     2,s             ; the texts' bottom (descenders)
                addb    #5
                lda     1,s
                inca
                beq     dsk_h           ; no buttons
                lda     2,s             ; the buttons: 10 below the texts
                adda    #10
                pshs    a
                lda     2,s
                suba    ,s+
                bls     dsk_b
                sta     <db_ysh
dsk_b           ldb     ,s
                subb    <db_ysh
                addb    #16
                lda     2,s             ; (not above the texts' bottom: an
                adda    #5              ;   icon may be beside them)
                pshs    a
                cmpb    ,s+
                bhs     dsk_h
                tfr     a,b
dsk_h           addb    #6              ; B = the height: centred
                pshs    b
                ldb     <scrYMax        ; (rows + 1 - height) / 2
                addb    #2
                subb    ,s
                rorb                    ;   (SUBB's borrow is the sign)
                stb     db_top
                addb    ,s+
                decb
                stb     db_bot
dsk_no          leas    3,s
dsk_r           rts

;----------------------------------------------------------------------
; (0.745) ErrorBox: X = an error code (as a call returned it), Y = what it
; concerns (0-ended) or 0: the "Error Messages" module's box (the message
; first, then "Error 13 (DEV_NOT_FOUND)"; apps/errors.asm). If it cannot be
; loaded (no memory, a disk without it) the number alone: "Error 13".
; ErrorText: X = a code, U = 80 bytes: its message as one line (carry set,
; "Error 13" there, without the module). docs/error-codes.md.
d_ErrorBox      stx     er_code
                ldb     #0*2
                lbsr    erb_go
                bcc     erb_x
                ldu     #er_buf         ; the number alone
                stu     <a2
                jsr     erb_num
                ldd     #er_dlg
                std     <r0
                jsr     DoDlgBox
erb_x           ldx     #er_desc
                lbsr    md_free
                andcc   #$FE
                rts
d_ErrorText     stx     er_code
                pshs    u
                ldb     #1*2
                bsr     erb_go
                puls    u
                lbcc    erb_x
                bsr     erb_num
                lbsr    erb_x
                orcc    #1
                rts
erb_go          pshs    d,x,y,u
                ldx     #er_desc
                lbra    md_go
; "Error 13" at U
erb_num         pshs    u
                ldx     #s_errn
ern_c           lda     ,x+
                sta     ,u+
                bne     ern_c
                leau    -1,u
                ldb     er_code+1
                lda     #100
                bsr     ern_d
                lda     #10
                bsr     ern_d
                addb    #'0
                stb     ,u+
                clr     ,u
                puls    u,pc
ern_d           pshs    a
                clra
ernd_l          cmpb    ,s
                blo     ernd_w
                subb    ,s
                inca
                bra     ernd_l
ernd_w          leas    1,s
                tsta                    ; (a leading 0 left out: U at "Error ")
                bne     ernd_p
                pshs    d
                ldd     4,s             ; (the start, + "Error ")
                addd    #6
                pshs    d
                cmpu    ,s++
                puls    d
                beq     ernd_x
ernd_p          adda    #'0
                sta     ,u+
ernd_x          rts
; the deskTop could not be loaded (progs.asm), X = why: no room is not a
; missing disk
d_nodesk        leau    dlg_sysdisk,pcr
                cmpx    #NO_MEMORY
                bne     dnd_1
                leau    dlg_nomem,pcr
dnd_1           stu     <r0
                lbra    d_DoDlgBox
dlg_sysdisk     fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_sysd1
                fcb     DBTXTSTR,16,38
                fdb     s_sysd2
                fcb     OK,16,70
                fcb     0
dlg_nomem       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_nomem1
                fcb     DBTXTSTR,16,38
                fdb     s_nomem2
                fcb     OK,16,70
                fcb     0
s_nomem1        fcb     BOLDON
                fcc     "Not enough memory"
                fcb     PLAINTEXT,0
s_nomem2        fcn     "to load the deskTop."
s_sysd1         fcb     BOLDON
                fcc     "Please insert the"
                fcb     PLAINTEXT,0
s_sysd2         fcn     "TIGER system disk."

er_dlg          fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,30,a2
                fcb     OK,2,72
                fcb     0
s_errn          fcn     "Error "

; InpApply: the Input settings (inpCfg) into effect
d_InpApply      pshs    d,x,y,u
                ldb     inpCfg+5        ; the keyboard mouse's speeds
                ldy     #kmsSpd
                bsr     ia_set
                ldb     inpCfg+14       ; the joystick's (Joystick panel)
                ldy     #m_min
                bsr     ia_set
                ldx     #ia_dly         ; delay until repeat
                ldu     #inpCfg+6       ; (ia_lvl goes on to the next, and to
                bsr     ia_lvl          ;   the next table)
                sta     <kb_delay
                bsr     ia_lvl          ; repeat speed
                sta     <kb_rate
                bsr     ia_lvl          ; double-click
                sta     dblClkTime
                lda     inpCfg+13       ; (0.618) the joystick's port (0.717:
                anda    #1              ;   bit 1 the hi-res interface, which
                sta     joyPort         ;   Start-up sets up)
                puls    d,x,y,u,pc
ia_set          cmpb    #4              ; B = a level -> its start, acceleration
                bls     ias_1           ;   and top speed at Y
                ldb     #2
ias_1           lda     #3
                mul
                ldx     #ia_ptr
                abx
                ldd     ,x
                std     ,y
                lda     2,x
                sta     2,y
                rts
ia_lvl          ldb     ,u+             ; X = a table, U = where the level is -> A
                cmpb    #4
                bls     ial_x
                ldb     #2
ial_x           lda     b,x
                leax    5,x
                rts
ia_ptr          fcb     8,1,48,12,1,64,16,2,96,20,3,128,24,4,160 ; 1/16 px
ia_dly          fcb     60,45,30,20,12  ; frames before the repeat
ia_rate         fcb     8,6,4,3,2       ; frames between repeats
ia_dbl          fcb     50,40,30,22,15  ; frames for a double click

