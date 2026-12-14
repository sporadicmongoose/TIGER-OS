;----------------------------------------------------------------------
; dlgbox.asm - GEOS dialog boxes (high part): DoDlgBox, RstrFrmDialogue
;
; DoDlgBox: r0 = dialog table (6809 byte order):
;   fcb type        bit 7 DEF_DB_POS: default box (x 32-223, y 32-127),
;                   else fcb top,bottom  fdb left,right follow;
;                   bits 0-4: shadow pattern (0 = no shadow), 3 px
;   then commands, ended by 0:
;     OK..DISK (1-6)   fcb column,row       system icon (column in bytes,
;                                           row in pixels, from the box)
;     DBTXTSTR         fcb x,y  fdb text    (y = baseline, from the box)
;     DBVARSTR         fcb x,y,reg          text pointer in a register
;     DBGETSTRING      fcb x,y,reg,len      GetString field; RETURN closes
;                                           the box with DBGETSTRING
;     DBSYSOPV                              any other press closes it
;     DBGRPHSTR        fdb graphics string
;     DBGETFILES       fcb x,y              (not yet: skipped)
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

DB_SHADOW       equ     3               ; shadow offset, pixels (GEOS: 8;
                                        ;   smaller redraws faster)
DB_MAXIC        equ     8

k_DoDlgBox      sts     db_sp           ; RstrFrmDialogue returns from here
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
                ldb     #15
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
                lda     #32             ; default position
                sta     db_top
                lda     #127
                sta     db_bot
                ldd     #32
                std     db_left
                ldd     #223
                std     db_right
                bra     db_hdr
db_pos          lda     ,x+
                sta     db_top
                lda     ,x+
                sta     db_bot
                ldd     ,x++
                std     db_left
                ldd     ,x++
                std     db_right
db_hdr          stx     db_ptr
                lda     db_shad         ; shadow
                anda    #$1F
                beq     db_body
                jsr     SetPattern
                lbsr    db_union        ; only the parts the box will not
                ldd     db_right        ;   cover: a strip on the right...
                cmpd    <r4
                bhs     db_sh2
                addd    #1
                std     <r3
                lda     db_top
                adda    #DB_SHADOW
                sta     <r2L
                jsr     Rectangle
db_sh2          lbsr    db_union        ; ...and one below
                lda     db_bot
                cmpa    <r2H
                bhs     db_body
                inca
                sta     <r2L
                ldd     db_left
                addd    #DB_SHADOW
                std     <r3
                ldd     db_right
                std     <r4
                jsr     Rectangle
db_body         clra                    ; white box, black frame
                jsr     SetPattern
                lbsr    db_rect
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
; the commands
db_loop         ldx     db_ptr
                lda     ,x+
                lbeq    db_end
                cmpa    #DISK
                bls     db_sysic
                cmpa    #DBTXTSTR
                beq     db_txt
                cmpa    #DBVARSTR
                beq     db_var
                cmpa    #DBGETSTRING
                beq     db_getstr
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
                ldd     a,u
                std     db_t_pic
                ldd     #6*256+16       ; 48 x 16
                std     db_t_w
                ldd     #db_sys
                std     db_t_rtn
                lbsr    db_addic
                lbra    db_next

db_txt          lbsr    db_xy           ; text
                ldd     ,x++
                std     <r0
db_put          stx     db_ptr
                jsr     PutString
                lbra    db_loop
db_var          lbsr    db_xy           ; text through a register
                ldb     ,x+
                clra
                tfr     d,y
                ldd     ,y
                std     <r0
                bra     db_put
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
db_gskey        lda     #DBGETSTRING
                lbra    db_ret
db_sysopv       ldd     #db_sysop
                std     otherPressVec
                lbra    db_next
db_grph         ldd     ,x++
                std     <r0
                stx     db_ptr
                jsr     GraphicsString
                lbra    db_loop
db_files        lbsr    db_xy           ; r11 = left + col, r1H = top + row, X past them
                stx     db_ptr
                lbsr    dbgf_init
                lbra    db_loop
db_opvec        ldd     ,x++
                std     otherPressVec
                lbra    db_next
db_usric        clr     db_t_cmd        ; user icon
                ldu     2,x             ; its structure
                ldd     ,u
                std     db_t_pic
                ldd     4,u
                std     db_t_w
                ldd     6,u
                std     db_t_rtn
                lbsr    db_addic
                leax    2,x
                lbra    db_next
db_usr          ldd     ,x++            ; user routine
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
                lbsr    db_union
                lbsr    ov_set
                jmp     MainLoop

; X -> fcb x,y: r11 = left + x, r1H = top + y, X past them
db_xy           ldb     ,x+
                clra
                addd    db_left
                std     <r11
                lda     ,x+
                adda    db_top
                sta     <r1H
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
                addb    ,x
                stb     2,u
                lda     1,x             ; row = top + offset
                adda    db_top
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
                cmpa    #SCR_HEIGHT-1
                bls     dbu_y1
dbu_y           lda     #SCR_HEIGHT-1
dbu_y1          sta     <r2H
                ldd     db_right
                addd    #DB_SHADOW
                cmpd    #SCR_WIDTH-1
                bls     dbu_x
                ldd     #SCR_WIDTH-1
dbu_x           std     <r4
                rts

; copy B bytes from X to U
db_copy         lda     ,x+
                sta     ,u+
                decb
                bne     db_copy
                rts

; a system icon was clicked: return its number
db_sys          ldb     <r0L
                ldx     #db_cmds
                lda     b,x
                bra     db_ret
; DBSYSOPV: any other press closes the box
db_sysop        tst     <mouseData
                bmi     dbs_x           ; (release)
                lda     #DBSYSOPV
db_ret          sta     sysDBData
                bra     k_RstrFrmDialogue
dbs_x           rts

;----------------------------------------------------------------------
; RstrFrmDialogue: close the box and return from DoDlgBox
;----------------------------------------------------------------------
k_RstrFrmDialogue
                jsr     PromptOff
                lbsr    ov_clear
                bsr     db_union
                jsr     RecoverRectangle
                ldx     #db_sv_vec
                ldu     #appMain
                ldb     #16
                bsr     db_copy
                ldx     #db_sv_font
                ldu     #baselineOffset
                ldb     #15
                bsr     db_copy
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

db_pics         fdb     db_ok,db_cancel,db_yes,db_no,db_open,db_disk
                include "dbicons.inc"

; state (RAM inside the Kernal's high part)
db_on           fcb     0
sysDBData       fcb     0
db_sp           fdb     0
db_ptr          fdb     0
db_shad         fcb     0
db_top          fcb     0
db_bot          fcb     0
db_left         fdb     0
db_right        fdb     0
db_t_cmd        fcb     0
db_t_pic        fdb     0
db_t_w          fcb     0               ; width, then height
db_t_h          fcb     0
db_t_rtn        fdb     0
db_sv_mon       fcb     0
db_sv_itab      fdb     0
db_sv_dbo       fcb     0
db_sv_pat       fdb     0
db_sv_isf       fcb     0
db_sv_vec       zmb     16
db_sv_font      zmb     15
db_cmds         zmb     DB_MAXIC
db_itab         zmb     4+DB_MAXIC*8

; DBGETFILES state
db_sv_r5        fdb     0
db_sv_r7        fdb     0
db_sv_r10       fdb     0
dbgf_x1         fdb     0
dbgf_x2         fdb     0
dbgf_sb_x       fdb     0
dbgf_y1         fcb     0
dbgf_y2         fcb     0
dbgf_count      fcb     0
dbgf_sel        fcb     0
dbgf_top        fcb     0
dbgf_thumb_y    fcb     0
dbgf_row_idx    fcb     0
dbgf_cur_yt     fcb     0
dbgf_cur_yb     fcb     0
dbgf_cur_fidx   fcb     0
dbgf_line_buf   zmb     18

;----------------------------------------------------------------------
; DBGETFILES implementation: interactive file picker
; r11 = left x, r1H = top y
;----------------------------------------------------------------------
dbgf_init       ldd     <r11
                std     dbgf_x1
                addd    #98
                std     dbgf_x2
                subd    #13
                std     dbgf_sb_x
                lda     <r1H
                sta     dbgf_y1
                adda    #72
                sta     dbgf_y2

                ; Clear interior of box (white)
                clra
                jsr     SetPattern
                lda     dbgf_y1
                inca
                sta     <r2L
                lda     dbgf_y2
                deca
                sta     <r2H
                ldd     dbgf_x1
                addd    #1
                std     <r3
                ldd     dbgf_x2
                subd    #1
                std     <r4
                jsr     Rectangle

                ; Outer frame border (black)
                lda     dbgf_y1
                sta     <r2L
                lda     dbgf_y2
                sta     <r2H
                ldd     dbgf_x1
                std     <r3
                ldd     dbgf_x2
                std     <r4
                lda     #$FF
                jsr     FrameRectangle

                ; Vertical dividing line separating file list from scroll bar
                ldd     dbgf_sb_x
                std     <r4
                lda     dbgf_y1
                sta     <r3L
                lda     dbgf_y2
                sta     <r3H
                lda     #$FF
                jsr     VerticalLine

                ; Populate file list via k_FindFTypes into fileTrScTab ($8300)
                ldd     #fileTrScTab
                std     <r6
                lda     db_sv_r7        ; r7H (max count)
                bne     dbgf_r7ok
                lda     #15
                sta     db_sv_r7
dbgf_r7ok       ldd     db_sv_r7
                std     <r7
                ldd     db_sv_r10
                std     <r10
                lbsr    k_FindFTypes
                sta     dbgf_count
                clr     dbgf_top
                clr     dbgf_sel
                tsta
                bne     dbgf_has_files
                lda     #$FF
                sta     dbgf_sel
                bra     dbgf_init_done

dbgf_has_files  lbsr    dbgf_copy_sel   ; copy initial selection (item 0) to caller buffer
dbgf_init_done  lbsr    dbgf_draw_list
                lbsr    dbgf_draw_sb
                ldd     #dbgf_click
                std     otherPressVec
                rts

; Draw the 5 visible filename rows
dbgf_draw_list  lda     ov_on
                pshs    a
                clr     ov_on
                clr     dbgf_row_idx

dbgf_row_lp     lda     dbgf_row_idx
                cmpa    #5
                lbhs    dbgf_draw_done
                ldb     #14
                mul
                addb    dbgf_y1
                incb
                stb     dbgf_cur_yt     ; y_top = dbgf_y1 + 1 + row * 14
                addb    #13
                stb     dbgf_cur_yb     ; y_bot = y_top + 13

                ; Clear row with white pattern
                clra
                jsr     SetPattern
                lda     dbgf_cur_yt
                sta     <r2L
                lda     dbgf_cur_yb
                sta     <r2H
                ldd     dbgf_x1
                addd    #1
                std     <r3
                ldd     dbgf_sb_x
                subd    #1
                std     <r4
                jsr     Rectangle

                ; Check if file exists at (dbgf_top + row)
                lda     dbgf_row_idx
                adda    dbgf_top
                cmpa    dbgf_count
                lbhs    dbgf_row_next
                sta     dbgf_cur_fidx

                ; Fetch entry from fileTrScTab (17 bytes per entry)
                ldb     #17
                mul
                ldu     #fileTrScTab
                leau    d,u

                ; Copy name to local buffer and clean trailing $A0 or spaces
                ldx     #dbgf_line_buf
                ldb     #16
dbgf_cptxt      lda     ,u+
                beq     dbgf_term
                cmpa    #$A0
                beq     dbgf_term
                sta     ,x+
                decb
                bne     dbgf_cptxt
dbgf_term       clr     ,x

                ; Draw text
                ldd     #dbgf_line_buf
                std     <r0
                ldd     dbgf_x1
                addd    #3
                std     <r11
                lda     dbgf_cur_yt
                adda    #9
                sta     <r1H
                lda     #SET_BOLD
                sta     <currentMode
                jsr     PutString
                clr     <currentMode

                ; Invert row if selected
                lda     dbgf_cur_fidx
                cmpa    dbgf_sel
                bne     dbgf_row_next
                lda     dbgf_cur_yt
                sta     <r2L
                lda     dbgf_cur_yb
                sta     <r2H
                ldd     dbgf_x1
                addd    #1
                std     <r3
                ldd     dbgf_sb_x
                subd    #1
                std     <r4
                jsr     InvertRectangle

dbgf_row_next   inc     dbgf_row_idx
                lbra    dbgf_row_lp

dbgf_draw_done  puls    a
                sta     ov_on
                rts

; Draw the side vertical scroll bar: Up arrow, Down arrow, track, and elevator thumb
dbgf_draw_sb    lda     ov_on
                pshs    a
                clr     ov_on

                ; 1. Up arrow button box: interior white
                clra
                jsr     SetPattern
                lda     dbgf_y1
                inca
                sta     <r2L
                lda     dbgf_y1
                adda    #10
                sta     <r2H
                ldd     dbgf_sb_x
                addd    #1
                std     <r3
                ldd     dbgf_x2
                subd    #1
                std     <r4
                jsr     Rectangle

                ; Horizontal dividing line below Up arrow
                lda     dbgf_y1
                adda    #11
                sta     <r11L
                ldd     dbgf_sb_x
                std     <r3
                ldd     dbgf_x2
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                ; Draw Up arrow triangle (7 pixels wide, 5 pixels tall)
                lda     dbgf_y1
                adda    #3
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #6
                std     <r3
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                lda     dbgf_y1
                adda    #4
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #5
                std     <r3
                addd    #2
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                lda     dbgf_y1
                adda    #5
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #4
                std     <r3
                addd    #4
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                lda     dbgf_y1
                adda    #6
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #3
                std     <r3
                addd    #6
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                lda     dbgf_y1
                adda    #7
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #5
                std     <r3
                addd    #2
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                ; 2. Down arrow button box: interior white
                clra
                jsr     SetPattern
                lda     dbgf_y2
                suba    #11
                sta     <r2L
                lda     dbgf_y2
                deca
                sta     <r2H
                ldd     dbgf_sb_x
                addd    #1
                std     <r3
                ldd     dbgf_x2
                subd    #1
                std     <r4
                jsr     Rectangle

                ; Horizontal dividing line above Down arrow
                lda     dbgf_y2
                suba    #12
                sta     <r11L
                ldd     dbgf_sb_x
                std     <r3
                ldd     dbgf_x2
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                ; Draw Down arrow triangle (7 pixels wide, 5 pixels tall)
                lda     dbgf_y2
                suba    #8
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #5
                std     <r3
                addd    #2
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                lda     dbgf_y2
                suba    #7
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #3
                std     <r3
                addd    #6
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                lda     dbgf_y2
                suba    #6
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #4
                std     <r3
                addd    #4
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                lda     dbgf_y2
                suba    #5
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #5
                std     <r3
                addd    #2
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                lda     dbgf_y2
                suba    #4
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #6
                std     <r3
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                ; 3. Track area (y1 + 12 .. y2 - 13)
                lda     dbgf_count
                cmpa    #6
                lbhs    dbgf_sb_active

                ; Inactive track: solid white
                clra
                jsr     SetPattern
                lda     dbgf_y1
                adda    #12
                sta     <r2L
                lda     dbgf_y2
                suba    #13
                sta     <r2H
                ldd     dbgf_sb_x
                addd    #1
                std     <r3
                ldd     dbgf_x2
                subd    #1
                std     <r4
                jsr     Rectangle
                puls    a
                sta     ov_on
                rts

                ; Active track: Pattern 2 (50% checkerboard dither)
dbgf_sb_active  lda     #2
                jsr     SetPattern
                lda     dbgf_y1
                adda    #12
                sta     <r2L
                lda     dbgf_y2
                suba    #13
                sta     <r2H
                ldd     dbgf_sb_x
                addd    #1
                std     <r3
                ldd     dbgf_x2
                subd    #1
                std     <r4
                jsr     Rectangle

                ; Calculate elevator thumb position:
                ; travel = 36 pixels (track 48 - thumb 12)
                ; thumb_y = (y1 + 12) + (top * 36) / (count - 5)
                lda     dbgf_top
                ldb     #36
                mul
                ldx     #0
                lda     dbgf_count
                suba    #5
                pshs    a
dbgf_dv_lp      subb    ,s
                sbca    #0
                bcs     dbgf_dv_dn
                leax    1,x
                bra     dbgf_dv_lp
dbgf_dv_dn      leas    1,s
                tfr     x,d
                tfr     b,a
                adda    dbgf_y1
                adda    #12
                sta     dbgf_thumb_y

                ; Draw thumb box (white with black border)
                clra
                jsr     SetPattern
                lda     dbgf_thumb_y
                sta     <r2L
                adda    #11
                sta     <r2H
                ldd     dbgf_sb_x
                addd    #1
                std     <r3
                ldd     dbgf_x2
                subd    #1
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle

                ; Thumb grip line in center
                lda     dbgf_thumb_y
                adda    #6
                sta     <r11L
                ldd     dbgf_sb_x
                addd    #3
                std     <r3
                ldd     dbgf_x2
                subd    #3
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                puls    a
                sta     ov_on
                rts

; Mouse click handler registered in otherPressVec while dialog is open
dbgf_click      tst     <mouseData
                lbmi    dbgf_clk_x      ; ignore release

                lda     ov_on
                pshs    a
                clr     ov_on

                ; Check if click is inside file rows: x1+1 <= mouseXPos <= sb_x-1
                ldd     <mouseXPos
                cmpd    dbgf_x1
                lbls    dbgf_chk_sb
                cmpd    dbgf_sb_x
                lbhs    dbgf_chk_sb

                ; Check y: y1+1 <= mouseYPos < y1+71
                lda     <mouseYPos
                cmpa    dbgf_y1
                lbls    dbgf_clk_out
                suba    dbgf_y1
                deca
                cmpa    #70
                lbhs    dbgf_clk_out

                ; Inside rows: compute row = A / 14
                clrb
dbgf_d14        cmpa    #14
                blo     dbgf_d14_done
                suba    #14
                incb
                bra     dbgf_d14
dbgf_d14_done   tfr     b,a
                adda    dbgf_top
                cmpa    dbgf_count
                lbhs    dbgf_clk_out
                cmpa    dbgf_sel
                bne     dbgf_new_sel

                ; Already selected: test double click
                tst     dblClickCount
                beq     dbgf_set_dbl
                clr     dblClickCount
                puls    a
                sta     ov_on
                lda     #OPEN
                lbra    db_ret

dbgf_set_dbl    lda     #DBL_CLICK_TIME
                sta     dblClickCount
                lbra    dbgf_clk_out

dbgf_new_sel    sta     dbgf_sel
                lda     #DBL_CLICK_TIME
                sta     dblClickCount
                lbsr    dbgf_copy_sel
                lbsr    dbgf_draw_list
                lbra    dbgf_clk_out

; Check clicks inside the scroll bar
dbgf_chk_sb     ldd     <mouseXPos
                cmpd    dbgf_sb_x
                lblo    dbgf_clk_out
                cmpd    dbgf_x2
                lbhi    dbgf_clk_out

                lda     <mouseYPos
                cmpa    dbgf_y1
                lblo    dbgf_clk_out
                cmpa    dbgf_y2
                lbhi    dbgf_clk_out

                ; Inside scroll bar!
                ; Check Up arrow: y1 <= mouseYPos <= y1 + 11
                suba    dbgf_y1
                cmpa    #12
                lblo    dbgf_clk_up

                ; Check Down arrow: y2 - 12 <= mouseYPos <= y2
                lda     dbgf_y2
                suba    <mouseYPos
                cmpa    #12
                lblo    dbgf_clk_dn

                ; Click in Track (y1 + 12 .. y2 - 13)
                lda     dbgf_count
                cmpa    #6
                lblo    dbgf_clk_out

                lda     <mouseYPos
                cmpa    dbgf_thumb_y
                lblo    dbgf_page_up
                adda    #12
                cmpa    dbgf_thumb_y
                lbhi    dbgf_page_dn
                lbra    dbgf_clk_out

dbgf_clk_up     ; Invert Up arrow button for visual feedback
                lda     dbgf_y1
                inca
                sta     <r2L
                adda    #9
                sta     <r2H
                ldd     dbgf_sb_x
                addd    #1
                std     <r3
                ldd     dbgf_x2
                subd    #1
                std     <r4
                jsr     InvertRectangle
                ldx     #300
db_w1           leax    -1,x
                bne     db_w1
                jsr     InvertRectangle

                tst     dbgf_top
                beq     dbgf_clk_out
                dec     dbgf_top
                lbsr    dbgf_draw_list
                lbsr    dbgf_draw_sb
                bra     dbgf_clk_out

dbgf_clk_dn     ; Invert Down arrow button for visual feedback
                lda     dbgf_y2
                suba    #11
                sta     <r2L
                adda    #9
                sta     <r2H
                ldd     dbgf_sb_x
                addd    #1
                std     <r3
                ldd     dbgf_x2
                subd    #1
                std     <r4
                jsr     InvertRectangle
                ldx     #300
db_w2           leax    -1,x
                bne     db_w2
                jsr     InvertRectangle

                lda     dbgf_top
                adda    #5
                cmpa    dbgf_count
                lbhs    dbgf_clk_out
                inc     dbgf_top
                lbsr    dbgf_draw_list
                lbsr    dbgf_draw_sb
                bra     dbgf_clk_out

dbgf_page_up    lda     dbgf_top
                suba    #5
                bpl     db_pu_ok
                clra
db_pu_ok        sta     dbgf_top
                lbsr    dbgf_draw_list
                lbsr    dbgf_draw_sb
                bra     dbgf_clk_out

dbgf_page_dn    lda     dbgf_top
                adda    #5
                ldb     dbgf_count
                subb    #5
                pshs    b
                cmpa    ,s+
                bls     db_pd_ok
                tfr     b,a
db_pd_ok        sta     dbgf_top
                lbsr    dbgf_draw_list
                lbsr    dbgf_draw_sb
                bra     dbgf_clk_out

dbgf_clk_out    puls    a
                sta     ov_on
dbgf_clk_x      rts

; Copy filename at dbgf_sel to caller buffer (db_sv_r5)
dbgf_copy_sel   ldx     db_sv_r5
                beq     dbgf_cp_done
                lda     dbgf_sel
                cmpa    dbgf_count
                bhs     dbgf_cp_empty
                ldb     #17
                mul
                ldu     #fileTrScTab
                leau    d,u
                ldb     #16
dbgf_cplp       lda     ,u+
                beq     dbgf_cpterm
                cmpa    #$A0
                beq     dbgf_cpterm
                sta     ,x+
                decb
                bne     dbgf_cplp
dbgf_cpterm     clr     ,x
dbgf_cp_done    rts
dbgf_cp_empty   clr     ,x
                rts
