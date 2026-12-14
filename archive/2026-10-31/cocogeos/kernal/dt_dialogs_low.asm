;----------------------------------------------------------------------
; dt_dialogs_low.asm - DeskTop About & Calibration Dialogs
; Low kernal module ($9800-$BFE0)
;----------------------------------------------------------------------

;----------------------------------------------------------------------
; About TIGER Dialog
;----------------------------------------------------------------------
act_about       jsr     GotoFirstMenu
                leax    dlg_about,pcr
                lbra    act_dlg

dlg_about       fcb     DEF_DB_POS|1
                fcb     DB_USR_ROUTINE
                fdb     db_draw_logo
                fcb     DBTXTSTR,62,16
                fdb     s_ab1
                fcb     DBTXTSTR,56,34
                fdb     s_ab2
                fcb     DBTXTSTR,66,46
                fdb     s_ab3
                fcb     DBTXTSTR,47,58
                fdb     s_ab4
                fcb     OK,16,74
                fcb     0

db_draw_logo    leax    logo_tiger,pcr
                stx     <r0
                ldd     db_left
                addd    #12
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     <r1L
                lda     db_top
                adda    #24
                sta     <r1H
                lda     #4
                sta     <r2L
                lda     #32
                sta     <r2H
                lbra    k_BitmapUp

logo_tiger
                fcb     $84,$00,$00,$00,$00
                fcb     $84,$00,$FF,$FF,$00
                fcb     $84,$0F,$55,$55,$F0
                fcb     $84,$35,$D5,$57,$5C
                fcb     $84,$35,$D7,$D7,$5C
                fcb     $84,$D5,$75,$5D,$57
                fcb     $84,$D7,$D7,$D7,$D7
                fcb     $84,$D7,$75,$5D,$D7
                fcb     $84,$D7,$5F,$F5,$D7
                fcb     $84,$D5,$FF,$FF,$57
                fcb     $84,$D7,$AD,$7A,$D7
                fcb     $84,$D7,$FD,$7F,$D7
                fcb     $84,$F5,$5F,$F5,$5F
                fcb     $84,$35,$57,$D5,$5C
                fcb     $84,$35,$43,$C1,$5C
                fcb     $84,$35,$03,$C0,$5C
                fcb     $84,$35,$0F,$F0,$5C
                fcb     $84,$3D,$03,$C0,$7C
                fcb     $84,$0D,$03,$C0,$70
                fcb     $84,$0F,$5C,$35,$F0
                fcb     $84,$03,$5C,$35,$C0
                fcb     $84,$03,$55,$55,$C0
                fcb     $84,$00,$D7,$D7,$00
                fcb     $84,$00,$D5,$57,$00
                fcb     $84,$00,$35,$5C,$00
                fcb     $84,$00,$3D,$7C,$00
                fcb     $84,$00,$0F,$F0,$00
                fcb     $84,$00,$00,$00,$00
                fcb     $84,$00,$00,$00,$00
                fcb     $84,$00,$00,$00,$00
                fcb     $84,$00,$00,$00,$00
                fcb     $84,$00,$00,$00,$00

s_ab1           fcb     BOLDON
                fcc     "TIGER"
                fcb     PLAINTEXT
                fcn     " (GS-09) - Level 1"
s_ab2           fcn     "TRS-80 Interactive Graphical"
s_ab3           fcn     "Environment Reimagined"
s_ab4           fcn     "GEOS 2.0 API Compatible System"

;----------------------------------------------------------------------
; Artifact Color Calibration
;----------------------------------------------------------------------
act_calib       jsr     GotoFirstMenu
                ldd     #1800           ; 30-second timeout for manual recalibration
                std     dt_calib_timeout
                leax    dlg_calib,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     dt_chosen_phase
                cmpa    dt_art_phase
                beq     ac_done
                lbsr    dt_set_artifact_phase
                lbsr    dt_draw_all
                ldx     #SCREEN
bk_cal          ldd     ,x
                std     BACKBUF-SCREEN,x
                leax    2,x
                cmpx    #SCREEN+SCREEN_SIZE
                blo     bk_cal
ac_done         rts

dt_boot_calibrate
                lda     <k_howstart
                bne     dbc_skip        ; skip calibration on warm resets
                ldd     #120            ; 2.0-second timeout on cold boot
                std     dt_calib_timeout
                leax    dlg_calib,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     dt_chosen_phase
                cmpa    dt_art_phase
                beq     dbc_skip
                lbsr    dt_set_artifact_phase
                lbsr    dt_draw_all
                ldx     #SCREEN
bk_bcal         ldd     ,x
                std     BACKBUF-SCREEN,x
                leax    2,x
                cmpx    #SCREEN+SCREEN_SIZE
                blo     bk_bcal
dbc_skip        rts

; Draw calibration dialog contents: test swatch box and color buttons
dt_calib_draw
                ldd     <k_ticks
                std     dt_calib_start
                ldx     #dt_calib_tick
                stx     appMain
                ldx     #dt_calib_key
                stx     keyVector
                ldx     #dt_calib_click
                stx     otherPressVec

                ; Draw Swatch: box at x = 96..159, y = 62..74
                lda     #62
                sta     <r2L
                lda     #74
                sta     <r2H
                ldd     #96
                std     <r3
                ldd     #159
                std     <r4
                lda     #$FF
                jsr     FrameRectangle

                ; Fill swatch with screen byte $AA (even pixels set = 1)
                leay    dt_swatch_pat,pcr
                sty     <curPattern
                lda     #63
                sta     <r2L
                lda     #73
                sta     <r2H
                ldd     #97
                std     <r3
                ldd     #158
                std     <r4
                jsr     Rectangle

                ; Draw [ BLUE ] button: x = 60..110, y = 96..112
                lda     #96
                sta     <r2L
                lda     #112
                sta     <r2H
                ldd     #60
                std     <r3
                ldd     #110
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                clra
                jsr     SetPattern
                lda     #97
                sta     <r2L
                lda     #111
                sta     <r2H
                ldd     #61
                std     <r3
                ldd     #109
                std     <r4
                jsr     Rectangle
                ldd     #s_btn_blue
                std     <r0
                ldd     #73
                std     <r11
                lda     #107
                sta     <r1H
                lda     #SET_BOLD
                sta     <currentMode
                jsr     PutString
                clr     <currentMode

                ; Draw [ RED ] button: x = 144..194, y = 96..112
                lda     #96
                sta     <r2L
                lda     #112
                sta     <r2H
                ldd     #144
                std     <r3
                ldd     #194
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                clra
                jsr     SetPattern
                lda     #97
                sta     <r2L
                lda     #111
                sta     <r2H
                ldd     #145
                std     <r3
                ldd     #193
                std     <r4
                jsr     Rectangle
                ldd     #s_btn_red
                std     <r0
                ldd     #160
                std     <r11
                lda     #107
                sta     <r1H
                lda     #SET_BOLD
                sta     <currentMode
                jsr     PutString
                clr     <currentMode
                rts

; Click handler while calibration dialog is open
dt_calib_click
                tst     <mouseData      ; button press? (bit 7 clear)
                lbmi    dcc_done

                ; Check BLUE button: x 60..110, y 96..112
                ldd     <mouseXPos
                cmpd    #60
                blo     dcc_chk_red
                cmpd    #110
                bhi     dcc_chk_red
                lda     <mouseYPos
                cmpa    #96
                blo     dcc_done
                cmpa    #112
                bhi     dcc_done
                ; Flash BLUE button
                lda     #96
                sta     <r2L
                lda     #112
                sta     <r2H
                ldd     #60
                std     <r3
                ldd     #110
                std     <r4
                jsr     InvertRectangle
                clra                    ; phase 0 (Normal: Blue)
                lbra    dt_calib_select

dcc_chk_red     ; Check RED button: x 144..194, y 96..112
                cmpd    #144
                blo     dcc_done
                cmpd    #194
                bhi     dcc_done
                lda     <mouseYPos
                cmpa    #96
                blo     dcc_done
                cmpa    #112
                bhi     dcc_done
                ; Flash RED button
                lda     #96
                sta     <r2L
                lda     #112
                sta     <r2H
                ldd     #144
                std     <r3
                ldd     #194
                std     <r4
                jsr     InvertRectangle
                lda     #1              ; phase 1 (Inverted: Red)
                lbra    dt_calib_select

dcc_done        rts

; Key handler while calibration dialog is open
dt_calib_key
                lda     keyData
                cmpa    #'b
                beq     dck_blue
                cmpa    #'B
                beq     dck_blue
                cmpa    #'r
                beq     dck_red
                cmpa    #'R
                beq     dck_red
                cmpa    #13             ; ENTER
                beq     dck_blue
                cmpa    #32             ; SPACE
                beq     dck_blue
                rts
dck_blue        clra
                lbra    dt_calib_select
dck_red         lda     #1
                lbra    dt_calib_select

; MainLoop tick handler (timeout)
dt_calib_tick
                ldd     <k_ticks
                subd    dt_calib_start
                cmpd    dt_calib_timeout
                blo     dct_done
                ; Timeout: default to Blue
                clra
                lbra    dt_calib_select
dct_done        rts

; Close dialog and set chosen phase
dt_calib_select
                sta     dt_chosen_phase
                lda     #OK
                sta     sysDBData
                lbra    k_RstrFrmDialogue

; Set artifact phase: A = 0 (Normal: Pattern 10=$55/Blue, Pattern 34=$AA/Red)
;                     A = 1 (Inverted: Pattern 10=$AA/Blue, Pattern 34=$55/Red)
dt_set_artifact_phase
                sta     dt_art_phase
                tsta
                bne     dsap_inv
                lda     #$55
                ldb     #$AA
                bra     dsap_set
dsap_inv        lda     #$AA
                ldb     #$55
dsap_set        ldx     #g_patterns
                ldy     #8
dsap_lp         sta     80,x            ; Pattern 10 byte (offset 80..87)
                stb     272,x           ; Pattern 34 byte (offset 272..279)
                leax    1,x
                leay    -1,y
                bne     dsap_lp
                rts

dlg_calib       fcb     DEF_DB_POS|1
                fcb     DB_USR_ROUTINE
                fdb     dt_calib_draw
                fcb     DBOPVEC
                fdb     dt_calib_click
                fcb     DBTXTSTR,20,16
                fdb     s_cal1
                fcb     DBTXTSTR,28,28
                fdb     s_cal2
                fcb     DBTXTSTR,18,54
                fdb     s_cal3
                fcb     0

s_cal1          fcn     "Artifact Color Calibration"
s_cal2          fcn     "Do you see Red or Blue?"
s_cal3          fcn     "Click color or press R or B:"
dt_swatch_pat   fcb     $55,$55,$55,$55,$55,$55,$55,$55
s_btn_blue      fcn     "BLUE"
s_btn_red       fcn     "RED"
