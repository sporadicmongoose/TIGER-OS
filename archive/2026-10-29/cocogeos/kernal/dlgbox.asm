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
db_files        leax    2,x             ; file list: later
                lbra    db_next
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
