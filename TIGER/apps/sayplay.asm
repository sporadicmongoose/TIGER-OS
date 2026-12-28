; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sayplay.asm - "Say & Play" (0.599; 2026-11-12): a desk accessory for
; the sound manager, the Sound Library (include/soundlib.inc; 0.605: on
; any sound device). Type a line and Say it (or press RETURN; a device that
; cannot speak says nothing); click the keys to play notes; Tune plays the
; start of Beethoven's "Ode to Joy" (1824). Without a device it says so
; and closes. (0.612: the text a sentence or two, wrapped over three
; lines; every device but the Games Master Cartridge speaks, the CoCo's
; own sound and the Orchestra-90 in TIGER's own voice.)
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "soundlib.inc"

BX_T            equ     44              ; the box: top, bottom, left, right
BX_B            equ     141             ;   (232 x 98: inside the save-under
BX_L            equ     12              ;   area's 3K; 0.612: wider and
BX_R            equ     243             ;   taller for the text)
TA_T            equ     BX_T+13         ; the text: a frame, three lines,
TA_B            equ     BX_T+49         ;   the words wrapped
TA_L            equ     BX_L+8
TA_R            equ     BX_R-8
TX_L            equ     TA_L+3          ; (where the lines start, and their
TX_R            equ     TA_R-3          ;   right margin)
TX_Y            equ     TA_T+9          ; the first line's baseline
TX_LN           equ     3               ; lines at most
TXMAX           equ     120             ; characters at most
KY_T            equ     BX_T+53         ; the keys: rows,
KY_B            equ     BX_T+75
KY_L            equ     BX_L+36         ;   their left, 8 of KY_W
KY_W            equ     20
KY_N            equ     8

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     16
mod_name        fcs     "Say & Play"

                fcc     "TW"            ; (nothing of the screen kept but its
                fcb     191,191         ;   dialog boxes' own: tigerinfo.asm)
                fdb     0,7
da_start        SOUND   SN_OPEN
                bcs     da_nd
                bitb    #SNF_MUSIC      ; (2026-12-28: a sound device; the
                bne     da_go           ;   computer's own sound makes tones only)
                SOUND   SN_CLOSE
da_nd
                leax    dlg_none,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     RstrAppl
da_go           SOUND   SN_PREP         ; (0.619) the voice read now, not at
                                        ;   the first Say
                leax    dlg_main,pcr
                stx     <r0
                jsr     DoDlgBox
                SOUND   SN_CLOSE
                jmp     RstrAppl

; the text said
say             leax    txt,pcr
                stx     <r0
                SOUND   SN_SAY
                rts

; the buttons
b_say           bra     say
b_tune          leau    tune,pcr
bt_l            ldd     ,u++
                cmpa    #$FF
                beq     bt_x
                pshs    u
                lbsr    note
                puls    u
                bra     bt_l
bt_x            rts

; a press elsewhere in the box: a key?
press           lda     mouseData       ; (a press, not its release)
                bmi     pr_x
                lda     <mouseYPos
                cmpa    #KY_T
                blo     pr_x
                cmpa    #KY_B
                bhi     pr_x
                ldd     <mouseXPos
                subd    #KY_L
                bmi     pr_x
                cmpd    #KY_N*KY_W
                bhs     pr_x
                lda     #KY_W           ; (B / KY_W: the key)
                pshs    a
                clra
pr_d            cmpb    ,s
                blo     pr_k
                subb    ,s
                inca
                bra     pr_d
pr_k            leas    1,s
                ldb     #12             ; a fifth of a second
                lbra    note
pr_x            rts

; note: A = key (0-7), B = ticks (60ths): played on tone A, the key shown
; pressed meanwhile
note            pshs    d
                bsr     key_xy
                jsr     InvertRectangle
                lda     ,s
                leax    pkeys,pcr
                ldb     a,x             ; its piano key, on voice 0
                clra
                SOUND   SN_NOTE
                ldb     1,s             ; heard that long (on any device)
                clra
                SOUND   SN_RUN
                ldd     #0              ; let go
                SOUND   SN_NOTE
                lda     ,s
                bsr     key_xy
                jsr     InvertRectangle
                ldd     #2              ; (a moment between notes)
                SOUND   SN_RUN
                puls    d,pc

; key A's rectangle in r2-r4
key_xy          ldb     #KY_W
                mul
                addd    #KY_L
                std     <r3
                addd    #KY_W-2
                std     <r4
                ldd     #(KY_B-1)*256+KY_T+1 ; (r2H = bottom, r2L = top)
                std     <r2
                rts

; the box's routine: the keys, the text, and the typing taken (0.612)
keys            leax    ed_key,pcr
                stx     keyVector
                lbsr    ed_draw
                clra
kd_l            pshs    a
                bsr     key_xy
                ldd     <r3             ; (its frame: one wider)
                subd    #1
                std     <r3
                ldd     <r4
                addd    #1
                std     <r4
                ldd     #KY_B*256+KY_T
                std     <r2
                lda     #$FF
                jsr     FrameRectangle
                lda     ,s              ; its name
                ldb     #KY_W
                mul
                addd    #KY_L+7
                std     <r11
                lda     #KY_B-4
                sta     <r1H
                ldb     ,s
                leax    names,pcr
                lda     b,x
                jsr     PutChar
                puls    a
                inca
                cmpa    #KY_N
                blo     kd_l
                rts

pkeys           fcb     40,42,44,45,47,49,51,52 ; C4-C5: piano keys
names           fcc     "CDEFGABC"
; "Ode to Joy" (Beethoven, 1824): keys and 60ths
tune            fcb     2,15,2,15,3,15,4,15,4,15,3,15,2,15,1,15
                fcb     0,15,0,15,1,15,2,15,2,22,1,8,1,30
                fcb     $FF,0

txt             fcc     "Hello from TIGER. Type here, then press ENTER."
                zmb     TXMAX+1+txt-*

;----------------------------------------------------------------------
; the text: typed, wrapped over three lines (0.612; 2026-11-13). ENTER says it, LEFT (or SHIFT-LEFT) takes the last
; character back, CLEAR empties it.
;----------------------------------------------------------------------
ed_key          lda     keyData
                cmpa    #13
                lbeq    say
                cmpa    #KEY_LEFT
                beq     ed_bs
                cmpa    #KEY_DELETE
                beq     ed_bs
                cmpa    #KEY_CLEAR
                beq     ed_clr
                cmpa    #32
                blo     ed_x
                cmpa    #126
                bhi     ed_x
                pshs    a
                lbsr    ed_len          ; (B = the length)
                puls    a
                cmpb    #TXMAX
                bhs     ed_x
                leax    txt,pcr
                abx
                sta     ,x+
                clr     ,x
                lbsr    ed_fit          ; more lines than there are: back
                bcc     ed_draw
                leax    txt,pcr
                bsr     ed_len
                decb
                clr     b,x
ed_x            rts
ed_bs           bsr     ed_len
                tstb
                beq     ed_x
                leax    txt,pcr
                decb
                clr     b,x
                bra     ed_draw
ed_clr          clr     txt,pcr
; ed_draw: the frame, the text wrapped in it, the bar after it
ed_draw         lda     #0
                jsr     SetPattern
                ldd     #(TA_B-1)*256+TA_T+1
                std     <r2
                ldd     #TA_L+1
                std     <r3
                ldd     #TA_R-1
                std     <r4
                jsr     Rectangle
                ldd     #TA_B*256+TA_T
                std     <r2
                ldd     #TA_L
                std     <r3
                ldd     #TA_R
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                ldd     rightMargin     ; (kept: the box's)
                pshs    d
                ldd     #TX_R
                std     rightMargin
                ldd     #TX_L
                std     <r11
                std     <r12
                lda     #TX_Y
                sta     <r1H
                leax    txt,pcr
                stx     <r0
                jsr     PutWrap
                puls    d
                std     rightMargin
                lda     <r1H            ; the bar: from the line's top to
                suba    #7              ;   its baseline
                ldb     <r1H
                incb
                exg     a,b
                std     <r2
                ldd     <r11
                std     <r3
                std     <r4
                jmp     InvertRectangle
; ed_len: B = the text's length
ed_len          leax    txt,pcr
                clrb
edl_l           tst     b,x
                beq     edl_x
                incb
                bra     edl_l
edl_x           rts
; ed_fit: carry set if the text needs more than TX_LN lines (PutWrap's
; rule: a word that would pass the margin starts a line, unless the line
; has only just begun)
ed_fit          leay    txt,pcr
                ldd     #TX_L
                std     ef_x,pcr
                lda     #1
                sta     ef_ln,pcr
                sta     ef_new,pcr
ef_l            lda     ,y
                beq     ef_ok
                cmpa    #32
                bne     ef_w
                leay    1,y
                jsr     GetCharWidth
                bsr     ef_add
                bra     ef_l
ef_w            ldd     #0              ; the word's width
                std     ef_w0,pcr
                pshs    y
ef_m            lda     ,y+
                beq     ef_e
                cmpa    #32
                beq     ef_e
                jsr     GetCharWidth
                tfr     a,b
                clra
                addd    ef_w0,pcr
                std     ef_w0,pcr
                bra     ef_m
ef_e            puls    y
                ldd     ef_w0,pcr
                addd    ef_x,pcr
                cmpd    #TX_R
                bls     ef_d
                tst     ef_new,pcr
                bne     ef_d
                inc     ef_ln,pcr       ; a new line
                lda     ef_ln,pcr
                cmpa    #TX_LN
                bhi     ef_no
                ldd     #TX_L
                addd    ef_w0,pcr
ef_d            std     ef_x,pcr
                clr     ef_new,pcr
ef_s            lda     ,y              ; past the word
                beq     ef_ok
                cmpa    #32
                beq     ef_l
                leay    1,y
                bra     ef_s
ef_ok           andcc   #$FE
                rts
ef_no           orcc    #1
                rts
ef_add          tfr     a,b
                clra
                addd    ef_x,pcr
                std     ef_x,pcr
                rts
ef_x            fdb     0
ef_w0           fdb     0
ef_ln           fcb     0
ef_new          fcb     0

dlg_main        fcb     1
                fcb     BX_T,BX_B
                fdb     BX_L,BX_R
                fcb     DBTXTSTR,88,9
                fdb     s_title
                fcb     DB_USR_ROUTINE
                fdb     keys
                fcb     DBOPVEC
                fdb     press
                fcb     DBUSRICON,1,80
                fdb     ic_say
                fcb     DBUSRICON,8,80
                fdb     ic_tune
                fcb     OK,22,80
                fcb     0
dlg_none        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_no1
                fcb     DBTXTSTR,16,38
                fdb     s_no2
                fcb     OK,16,70
                fcb     0
ic_say          fdb     sp_say
                fcb     0,0,sp_say_w,16
                fdb     b_say
ic_tune         fdb     sp_tune
                fcb     0,0,sp_tune_w,16
                fdb     b_tune
s_title         fcn     "Say & Play"
s_no1           fcn     "Say & Play needs a sound"
s_no2           fcn     "device (Settings, Sound)."
                include "sayplay_btn.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
