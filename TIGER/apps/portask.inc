;----------------------------------------------------------------------
; portask.inc (0.631): the joystick-port question, shared by the Joystick
; and Sound panels (the user, 2026-11-14: "a dialog box with a 'don't show
; this again' tick box below it that says 'Speech/Sound Pak produces sound
; with Right joystick port connected. Do you want to open the control panel
; to swap joystick ports' (YES) (NO/CANCEL)"). Drawn from the panel itself
; (not the Panels module): a dialog table's pointers count from the running
; program's base. The tick: uiNoAsk bit 0, TIGER Prefs 46 (pa_blk, saved
; with the panel's block on OK).
;
; pa_ask: A = YES (Settings) or CANCEL; uiNoAsk bit 0 set if the box was ticked.
; pa_off: C set if the question is not to be asked (ticked before, or a
; CoCo 3, whose ports are quiet).
;----------------------------------------------------------------------
pa_off          lda     mmuKind
                cmpa    #2
                beq     pao_y
                lda     uiNoAsk
                lsra                    ; (bit 0 into C)
                rts
pao_y           orcc    #1
                rts

pa_ask          lda     uiNoAsk         ; (not ticked: it was asked)
                anda    #$FE
                sta     uiNoAsk
                leax    pa_dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                rts

pa_dlg          fcb     DEF_DB_POS|1    ; (0.633, the user's wording, 2026-11-14:
                fcb     DBTXTSTR,10,16  ;   "... would you like to switch ports?
                fdb     pa_s1           ;   (Settings)(No/cancel)")
                fcb     DBTXTSTR,10,26
                fdb     pa_s2
                fcb     DBTXTSTR,10,36
                fdb     pa_s3
                fcb     DBTXTSTR,10,46
                fdb     pa_s4
                fcb     DBUSRICON,2,52
                fdb     pa_ic
                fcb     DBTXTSTR,28,60
                fdb     pa_s6
                fcb     DBUSRICON,1,70
                fdb     pa_isb
                fcb     CANCEL,17,70
                fcb     0
pa_s1           fcn     "Speech/Sound Pak produces"
pa_s2           fcn     "clicking sound when the Right"
pa_s3           fcn     "joystick port is used. Would"
pa_s4           fcn     "you like to switch ports?"
pa_s6           fcn     "Don't show this again"
pa_isb          fdb     pa_set          ; the Settings button: answers YES
                fcb     0,0,pa_set_w,16
                fdb     pa_sgo
pa_sgo          lda     #YES
                sta     sysDBData
                jmp     RstrFrmDialogue
                include "pa_btn.inc"
pa_ic           fdb     pa_pic
                fcb     0,0,1,9
                fdb     pa_tick
pa_pic          fcb     $80+9           ; the tick box, 8 x 9
                fcb     $FF,$81,$81,$81,$81,$81,$81,$81,$FF
; the box clicked (r0L its icon): ticked or not, its inside filled or not
pa_tick         lda     uiNoAsk
                eora    #1
                sta     uiNoAsk
                ldx     iconTab
                leax    4,x
                lda     <r0L
                ldb     #8
                mul
                leax    d,x
                lda     3,x             ; its rows
                adda    #2
                sta     <r2L
                adda    #4
                sta     <r2H
                clra                    ; its column -> pixels
                ldb     2,x
                lslb
                rola
                lslb
                rola
                lslb
                rola
                addd    #2
                std     <r3
                addd    #3
                std     <r4
                jmp     InvertRectangle

pa_blk          fdb     uiNoAsk         ; (for the Panels module: saved too)
                fcb     46,1
