;----------------------------------------------------------------------
; gtest.asm - Phase 2 test screen: exercises the drawing calls through
; the GEOS jump table, the way an application would call them.
; Pixel rows 48-167 (text rows 6-20); the console uses rows 21-22.
;----------------------------------------------------------------------

; all 34 patterns: 17 boxes per row, 15 pixels apart, framed in black
gtest           lbsr    gt_badge
                clr     <gt_n            ; pattern number
                lda     #50             ; first row of boxes: y 50-69
                sta     <r2L
                lda     #69
                sta     <r2H
                ldd     #0
                std     <r3
gt_box          lda     <gt_n
                jsr     SetPattern
                ldd     <r3
                addd    #13
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                ldd     <r3
                addd    #15
                std     <r3
                inc     <gt_n
                lda     <gt_n
                cmpa    #17
                bne     gt_next
                lda     #74             ; second row: y 74-93
                sta     <r2L
                lda     #93
                sta     <r2H
                ldd     #0
                std     <r3
gt_next         lda     <gt_n
                cmpa    #34
                blo     gt_box

; InvertRectangle across the right half of the second row
                lda     #72
                sta     <r2L
                lda     #95
                sta     <r2H
                ldd     #128
                std     <r3
                ldd     #255
                std     <r4
                jsr     InvertRectangle

; dotted frame with a fan of lines inside, and patterned vertical lines
                lda     #102
                sta     <r2L
                lda     #165
                sta     <r2H
                ldd     #130
                std     <r3
                ldd     #210
                std     <r4
                lda     #$AA
                jsr     FrameRectangle
                lda     #106
                sta     <r3L
                lda     #161
                sta     <r3H
                ldd     #136
                std     <r4
gt_vl           lda     #$CC
                jsr     VerticalLine
                ldd     <r4
                addd    #68
                std     <r4
                cmpd    #204
                bls     gt_vl
                ldd     #144
                std     <r4
gt_fan          ldd     #170
                std     <r3
                lda     #162
                sta     <r11L
                lda     #106
                sta     <r11H
                andcc   #~CC_N
                orcc    #CC_C           ; draw
                jsr     DrawLine
                ldd     <r4
                addd    #8
                std     <r4
                cmpd    #196
                bls     gt_fan

; text in TIGER 8 with styles, left side, 7 lines 9 rows apart
                jsr     UseSystemFont
                lda     #103            ; baseline of the first line
                sta     <r1H
                leax    gt_text,pcr
                stx     <r0
gt_line         ldd     #2
                std     <r11
                jsr     PutString
                lda     <r1H
                adda    #9
                sta     <r1H
                ldx     <r0
                tst     ,x              ; empty string ends the block
                bne     gt_line
                clr     <currentMode

; points along a diagonal, every 3rd pixel
                ldd     #216
                std     <r3
                lda     #102
                sta     <r11L
gt_pt           andcc   #~CC_N          ; N clear = not "copy"
                orcc    #CC_C
                jsr     DrawPoint
                ldd     <r3
                addd    #3
                std     <r3
                lda     <r11L
                adda    #3
                sta     <r11L
                cmpa    #126
                bls     gt_pt

; coded bitmap (all three code types) at column 27, row 132, 4 x 32
                leax    gt_bitmap,pcr
                stx     <r0
                lda     #27
                sta     <r1L
                lda     #132
                sta     <r1H
                lda     #4
                sta     <r2L
                lda     #32
                sta     <r2H
                jmp     BitmapUp

;----------------------------------------------------------------------
; The test as a GEOS application: vectors and processes, then MainLoop.
;----------------------------------------------------------------------
app_start       ldx     #0
                stx     appMain
                stx     inputVector
                stx     mouseFaultVec
                ldx     #stamp          ; click: open / close the test dialog
                stx     otherPressVec
                ldx     #app_key        ; keys: the typing console
                stx     keyVector
                orcc    #CC_C           ; pointer where it is, menus/icons off
                ldd     <mouseXPos
                std     <r11
                ldy     #0
                ldb     <mouseYPos
                leay    b,y
                jsr     StartMouseMode
                leax    app_menu,pcr    ; the menu bar
                stx     <r0
                clra
                jsr     DoMenu
                leax    app_icons,pcr   ; two icons
                stx     <r0
                jsr     DoIcons
                leax    app_procs,pcr
                stx     <r0
                lda     #2
                jsr     InitProcesses
                ldx     #0              ; process 0: frame counter, every frame
                jsr     RestartProcess
                ldx     #1              ; process 1: cursor blink, every 16 frames
                jsr     RestartProcess
                jmp     MainLoop

; menu bar: geos | file | view
app_menu        fcb     0,11
                fdb     0,75
                fcb     HORIZONTAL|3
                fdb     mt_geos
                fcb     SUB_MENU
                fdb     m_geos
                fdb     mt_file
                fcb     SUB_MENU
                fdb     m_file
                fdb     mt_view
                fcb     SUB_MENU
                fdb     m_view
m_geos          fcb     11,34
                fdb     0,76
                fcb     VERTICAL|2
                fdb     mt_about
                fcb     MENU_ACTION
                fdb     act_about
                fdb     mt_counter
                fcb     MENU_ACTION
                fdb     act_counter
m_file          fcb     11,56
                fdb     23,104
                fcb     VERTICAL|4
                fdb     mt_open
                fcb     MENU_ACTION
                fdb     act_yesno
                fdb     mt_close
                fcb     MENU_ACTION
                fdb     act_close
                fdb     mt_name
                fcb     MENU_ACTION
                fdb     act_name
                fdb     mt_sleep
                fcb     MENU_ACTION
                fdb     act_sleep
m_view          fcb     11,34
                fdb     44,124
                fcb     VERTICAL|2
                fdb     mt_invert
                fcb     MENU_ACTION
                fdb     act_invert
                fdb     mt_redraw
                fcb     MENU_ACTION
                fdb     act_redraw
mt_geos         fcn     "geos"
mt_file         fcn     "file"
mt_view         fcn     "view"
mt_about        fcn     "about TIGER"
mt_counter      fcn     "counter on/off"
mt_open         fcn     "yes/no dialog"
mt_close        fcn     "close stamp"
mt_name         fcn     "name dialog"
mt_sleep        fcn     "sleep test"
mt_invert       fcn     "invert badge"
mt_redraw       fcn     "redo menu"

act_about       jsr     GotoFirstMenu
                leax    dlg_about,pcr
                bra     act_dlg
act_yesno       jsr     GotoFirstMenu
                leax    dlg_yesno,pcr
act_dlg         stx     <r0
                jsr     DoDlgBox
                lda     <r0L            ; type the result: 1 OK, 2 Cancel,
                adda    #'0             ;   3 Yes, 4 No, 5 Open, 6 Disk,
                lbra    con_out         ;   > (14) DBSYSOPV

; GetString in a dialog: RETURN or OK types the name in the console
act_name        jsr     GotoFirstMenu
                ldx     #nm_buf
                stx     <r5
                leax    dlg_name,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                adda    #'0
                lbsr    con_out
                lda     <r0L
                cmpa    #OK
                beq     an_show
                cmpa    #DBGETSTRING
                bne     an_x
an_show         lda     #' 
                lbsr    con_out
                ldx     #nm_buf
an_lp           lda     ,x+
                beq     an_x
                pshs    x
                lbsr    con_out
                puls    x
                bra     an_lp
an_x            rts
dlg_name        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_nm1
                fcb     DBGETSTRING,16,34,r5,16
                fcb     DBTXTSTR,16,58
                fdb     s_nm2
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0
s_nm1           fcn     "Your name:"
s_nm2           fcn     "(left arrow erases)"
nm_buf          fcc     "Tandy"
                zmb     12

; Sleep: a countdown, one step every half second
act_sleep       jsr     GotoFirstMenu
                lda     #'3
                sta     sl_demo
asl_lp          lda     sl_demo
                lbsr    con_out
                ldd     #30
                std     <r0
                jsr     Sleep           ; the rest runs half a second later
                dec     sl_demo
                lda     sl_demo
                cmpa    #'0
                bhi     asl_lp
                lda     #'!
                lbra    con_out
sl_demo         fcb     0

dlg_about       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_ab1
                fcb     DBTXTSTR,16,34
                fdb     s_ab2
                fcb     DBTXTSTR,16,46
                fdb     s_ab3
                fcb     OK,2,72
                fcb     0
dlg_yesno       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_q1
                fcb     DBTXTSTR,16,32
                fdb     s_q2
                fcb     YES,2,72
                fcb     NO,9,72
                fcb     CANCEL,16,72
                fcb     0
dlg_disk        fcb     SET_DB_POS|2    ; own position, grey shadow
                fcb     40,111
                fdb     40,215
                fcb     DBTXTSTR,12,16
                fdb     s_dk1
                fcb     DBTXTSTR,12,28
                fdb     s_dk2
                fcb     OPEN,1,44
                fcb     DISK,8,44
                fcb     CANCEL,15,44
                fcb     DBSYSOPV
                fcb     0
s_ab1           fcb     BOLDON
                fcc     "TIGER"
                fcb     PLAINTEXT
                fcn     " - GEOS for the CoCo"
s_ab2           fcn     "Level 1, Phase 2 test"
s_ab3           fcn     "DoDlgBox: real dialogs"
s_q1            fcn     "Save changes before"
s_q2            fcn     "closing this document?"
s_dk1           fcn     "Disk icon double-clicked."
s_dk2           fcn     "Click elsewhere to close."
act_close       jsr     GotoFirstMenu
                lbra    st_close
act_counter     jsr     GotoFirstMenu   ; freeze / unfreeze process 0
                ldx     #PROC_TAB
                lda     P_FLAGS,x
                bita    #SET_FROZEN
                beq     ac_frz
                ldx     #0
                jmp     UnfreezeProcess
ac_frz          ldx     #0
                jmp     FreezeProcess
act_invert      jsr     GotoFirstMenu
                lda     #9
                sta     <r2L
                lda     #21
                sta     <r2H
                ldd     #176
                std     <r3
                ldd     #253
                std     <r4
                jmp     InvertRectangle
act_redraw      jsr     GotoFirstMenu
                jmp     ReDoMenu

; icons: the coded bitmap and a disk. A click types the icon number in
; the console (plus D for a double click); double-click the disk to open
; the test dialog.
app_icons       fcb     2
                fdb     0
                fcb     0
                fdb     gt_bitmap
                fcb     27,132,4,32
                fdb     app_icon
                fdb     ic_disk
                fcb     27,100,3,21
                fdb     app_icon
app_icon        lda     <r0L
                adda    #'0
                lbsr    con_out
                tst     <r0H
                beq     ai_x
                lda     #'D
                lbsr    con_out
                lda     <r0L
                cmpa    #1
                bne     ai_x
                leax    dlg_disk,pcr
                lbra    act_dlg
ai_x            rts

                include "icondisk.inc"

app_procs       fdb     app_count,1
                fdb     app_blink,16

app_key         lda     keyData
                sta     <k_lastkey
                lbsr    con_out
                lda     <k_lastkey
                ldu     #SCREEN+4*256+11
                lbra    prhex

app_count       ldd     <k_ticks
                ldu     #SCREEN+3*256+8
                lbra    prnum

app_blink       lbra    cur_toggle

; badge in the top-right corner of the status area, drawn with the inline
; calls and GraphicsString
gt_badge        lda     #2              ; grey background
                jsr     SetPattern
                jsr     i_Rectangle
                fcb     9,21
                fdb     176,253
                jsr     i_FrameRectangle
                fcb     9,21
                fdb     176,253
                fcb     $FF
                jsr     i_GraphicsString
                fcb     NEWPATTERN,0
                fcb     MOVEPENTO
                fdb     180
                fcb     11
                fcb     RECTANGLETO
                fdb     249
                fcb     19
                fcb     FRAME_RECTO
                fdb     180
                fcb     11
                fcb     MOVEPENTO
                fdb     176
                fcb     23
                fcb     LINETO
                fdb     253
                fcb     23
                fcb     PEN_XY_DELTA
                fdb     -73,2           ; pen back to (180, 25)
                fcb     LINETO
                fdb     249
                fcb     25
                fcb     ESC_PUTSTRING
                fdb     184
                fcb     17
                fcc     "GraphicsString"
                fcb     0,0
                jsr     i_PutString
                fdb     222
                fcb     34
                fcc     "i_ OK"
                fcb     0
                rts

gt_text         fcc     "TIGER 8: The quick brown fox"
                fcb     0
                fcc     "jumps over the lazy dog."
                fcb     0
                fcc     "0123456789 !?&@#$%*()"
                fcb     0
                fcb     BOLDON
                fcc     "Bold "
                fcb     PLAINTEXT,REV_ON
                fcc     "Reverse"
                fcb     REV_OFF
                fcc     " "
                fcb     ULINEON
                fcc     "Underline"
                fcb     PLAINTEXT,0
                fcb     ITALICON
                fcc     "Italic"
                fcb     PLAINTEXT
                fcc     " "
                fcb     OUTLINEON
                fcc     "Outline"
                fcb     PLAINTEXT,BOLDON,ITALICON
                fcc     " Both"
                fcb     PLAINTEXT,0
                fcc     "Letter to Grandma Smith"
                fcb     0
                fcc     "geos file view disk special"
                fcb     0,0

; 32 rows x 4 bytes, using all three code types:
;   rows 0-15:  BIGCOUNT, 7 stream bytes (solid row, hollow row) x 8 passes
;   rows 16-17: literal, 8 bytes of stripes
;   rows 18-25: repeat, 32 bytes of $55
;   rows 26-31: BIGCOUNT wrapping a literal, 6 rows of $F0 $0F $F0 $0F
gt_bitmap       fcb     $DC+7,8         ; BIGCOUNT: 7 stream bytes, 8 passes
                fcb     $04,$FF         ;   repeat $FF x 4  (row: solid)
                fcb     $84,$80,$00,$00,$01 ; literal: | ... |
                fcb     $88,$CC,$CC,$CC,$CC,$33,$33,$33,$33  ; literal 2 rows
                fcb     $20,$55         ; repeat $55 x 32 (8 rows)
                fcb     $DC+5,6         ; BIGCOUNT: 5 stream bytes, 6 passes
                fcb     $84,$F0,$0F,$F0,$0F
