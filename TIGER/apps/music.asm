; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; music.asm - "Music" (0.601; 2026-11-12): a desk accessory
; that plays Tandy DeskMate's songs (.SNG, DeskMate's Music on the Tandy
; 1000) through the Sound Library, the sound manager (0.605: the song is
; read and played there, on whatever sound device there is; repeats,
; endings and tempo changes as written; docs/deskmate-sng.md).
;
; A song is a plain file (copied to a TIGER disk as it is, e.g. with an
; OS-9 tool), picked in the File Selector (its plain files) and read
; whole into the buffer after the module (BUFSZ).
;
; (TIGER 0.689, 2026-11-22: on a stock 64K the file box showed
; no list.) The file box's list is the UI Library's (15 pages) and the
; Sound Library takes 32 (0.679), so on a stock 64K, with a hard drive's
; driver beside them, both do not fit with Music and the File Selector.
; So the file box comes first and the Sound Library after (the system
; note: Music opens
; the Sound Library only once a song is picked, and closes it before the
; box is shown again.
;
; Play plays from the start; a click or a key stops it. Slower and
; Faster change the tempo from the song's own, in steps of about an
; eighth. Open picks another song.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "soundlib.inc"

BUFSZ           equ     4352            ; the longest song read (17 pages)
BX_T            equ     40              ; the box (192 x 104: inside the
BX_B            equ     143             ;   save-under area's 3K, its shadow
BX_L            equ     32              ;   too)
BX_R            equ     223
TY              equ     BX_T+58         ; the tempo line's baseline
NTEMPO          equ     13              ; the tempo's steps (ftab)
T1              equ     6               ; the song's own

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     BUFSZ+16        ; the song, after mod_end
mod_name        fcs     "Music"

                fcc     "TW"            ; (nothing of the screen kept but its
                fcb     191,191         ;   dialog boxes' own: tigerinfo.asm)
                fdb     0,7
da_start        clr     loaded,pcr
                clr     sopen,pcr
                lbsr    snd_on          ; (2026-12-28: no sound device: said
                lbcs    da_none         ;   before a song is picked)
da_pick         tst     sopen,pcr       ; (the Sound Library quiet while the
                beq     da_pk           ;   file box is up: see above)
                SOUND   SN_CLOSE
                clr     sopen,pcr
da_pk           lbsr    pick            ; (carry set: none picked)
                bcc     da_main
                tst     loaded,pcr
                beq     da_x
                lbsr    snd_on
                bcs     da_none
da_main         leax    dlg_main,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OPEN
                beq     da_pick
da_x            tst     sopen,pcr
                beq     da_q
                SOUND   SN_CLOSE
da_q            jmp     RstrAppl
da_none         leax    dlg_none,pcr    ; no sound device
                stx     <r0
                jsr     DoDlgBox
                bra     da_x
; snd_on: the Sound Library opened (if it is not); carry set: no device
snd_on          tst     sopen,pcr
                bne     sno_x
                SOUND   SN_OPEN
                bcs     sno_e
                inc     sopen,pcr
                bitb    #SNF_MUSIC      ; (2026-12-28: a sound device; the
                beq     sno_n           ;   computer's own sound makes tones only)
sno_x           andcc   #$FE
sno_e           rts
sno_n           orcc    #1
                rts

; a song picked and read: carry clear; carry set if the box was cancelled
pick            leax    fname,pcr
                tst     dataFileName    ; (0.8.8) opened for a song on the
                beq     pk_box          ;   deskTop (its default program):
                ldy     #dataFileName   ;   that one, no box
                ldb     #16
pk_d            lda     ,y+
                sta     ,x+
                decb
                bne     pk_d
                clr     ,x
                clr     dataFileName
                bra     pk_go
pk_box          clr     ,x              ; (empty until a name is picked)
                stx     <r5
                clr     <r7L            ; NOT_GEOS: the plain files
                lda     #15
                sta     <r7H
                ldd     #0
                std     <r10
                leax    dlg_open,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OPEN
                beq     pk_go
                orcc    #1
                rts
pk_go           tst     fname,pcr       ; (no name: the list was not shown)
                beq     pk_no
                clr     loaded,pcr      ; (2026-12-28: read before sound is
                leax    fname,pcr       ;   opened: include/soundlib.inc)
                stx     <r6
                jsr     FindFile
                bcs     pk_bad
                ldd     #BUFSZ
                std     <r2
                leax    mod_end,pcr
                stx     <r7
                jsr     ReadFile
                bcs     pk_bad
                lbsr    snd_on          ; (the Sound Library checks it)
                bcs     pk_nd
                lbsr    parse
                bcs     pk_bad
                inc     loaded,pcr
                andcc   #$FE
                rts
pk_no           orcc    #1
                rts
pk_nd           leas    2,s             ; no sound device: Music ends
                lbra    da_none
pk_bad          leax    dlg_bad,pcr
                stx     <r0
                jsr     DoDlgBox
                lbra    pick

;----------------------------------------------------------------------
; parse: the song in the buffer checked by the Sound Library; its title
; and composer copied out, its tempo kept. Carry set: not a song
;----------------------------------------------------------------------
parse           leax    mod_end,pcr
                ldd     #BUFSZ
                SOUND   SN_SONG
                bcs     ps_x
                sta     sbpm,pcr
                lda     #T1
                sta     tix,pcr
                pshs    y
                tfr     x,u
                leax    tbuf,pcr
                bsr     scpy
                puls    u
                leax    bbuf,pcr
                bsr     scpy
                andcc   #$FE
ps_x            rts

; scpy: U = a string, X = 31 bytes: up to 26 characters copied; a longer
; one cut to 23 and "..." (0.622: the title was cut off mid-word, as "Two
; Part Invention in F Ma")
scpy            pshs    u
                ldb     #-1
sc_n            incb                    ; its length (to 27: enough to know)
                cmpb    #27
                bhs     sc_lg
                tst     ,u+
                bne     sc_n
                puls    u
                ldb     #26
                bra     sc_l
sc_lg           puls    u
                ldb     #23
                bsr     sc_cp
                lda     #'.'
                sta     ,x+
                sta     ,x+
                sta     ,x+
                clr     ,x
                rts
sc_cp           lda     ,u+
                beq     sc_cx
                sta     ,x+
                decb
                bne     sc_cp
sc_cx           rts
sc_l            lda     ,u+
                beq     sc_z
                tstb
                beq     sc_l
                sta     ,x+
                decb
                bra     sc_l
sc_z            clr     ,x
                rts

;----------------------------------------------------------------------
; play: the song from its start, at the tempo chosen, until it ends or a
; click or a key stops it
;----------------------------------------------------------------------
play            lda     tix,pcr
                lsla
                leax    ftab,pcr
                ldy     a,x
                leax    mod_end,pcr
                ldd     #BUFSZ
                SOUND   SN_PLAY
                rts

;----------------------------------------------------------------------
; the box's buttons and its lines
;----------------------------------------------------------------------
b_play          tst     loaded,pcr
                beq     bp_x
                bsr     tline
                leax    s_playing,pcr
                lbsr    pstr
                lbsr    play
                bra     tempo
bp_x            rts
b_slow          lda     tix,pcr
                beq     bp_x
                deca
                bra     bt_s
b_fast          lda     tix,pcr
                cmpa    #NTEMPO-1
                bhs     bp_x
                inca
bt_s            sta     tix,pcr
                bra     tempo
b_open          lda     #OPEN
                sta     sysDBData
                jmp     RstrFrmDialogue


; the box's lines: the title, the composer, the tempo
info            leax    tbuf,pcr
                lda     #BX_T+30
                bsr     pstr_a
                leax    bbuf,pcr
                lda     #BX_T+44
                bsr     pstr_a
tempo           bsr     tline
                leax    s_tempo,pcr
                bsr     pstr
                lda     tix,pcr         ; the song's tempo x the factor / 64
                lsla
                leax    ftab,pcr
                ldd     a,x
                lda     sbpm,pcr
                mul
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
                std     <r0
                lda     #%11000000
                jsr     PutDecimal
                leax    s_bpm,pcr
                bra     pstr

; tline: the tempo line cleared, r11 / r1H at its start
tline           lda     #0
                jsr     SetPattern
                ldd     #(TY+2)*256+TY-8 ; (r2H = bottom, r2L = top)
                std     <r2
                ldd     #BX_L+8
                std     <r3
                ldd     #BX_R-8
                std     <r4
                jsr     Rectangle
                lda     #TY
                ldx     #0
                bra     ps_xy
pstr_a          ldy     #BX_L+8         ; X = a string, A = its baseline
                sty     <r11
                sta     <r1H
pstr            stx     <r0             ; at r11 / r1H
                jmp     PutString
ps_xy           ldy     #BX_L+8
                sty     <r11
                sta     <r1H
                rts

;----------------------------------------------------------------------
dlg_main        fcb     1
                fcb     BX_T,BX_B
                fdb     BX_L,BX_R
                fcb     DBTXTSTR,80,9
                fdb     s_title
                fcb     DB_USR_ROUTINE
                fdb     info
                fcb     DBUSRICON,1,66
                fdb     ic_play
                fcb     DBUSRICON,7,66
                fdb     ic_slow
                fcb     DBUSRICON,14,66
                fdb     ic_fast
                fcb     DBUSRICON,1,84
                fdb     ic_open
                fcb     OK,17,84
                fcb     0
dlg_open        fcb     DEF_DB_POS|1
                fcb     DBGETFILES,4,4
                fcb     OPEN,17,8
                fcb     CANCEL,17,40
                fcb     0
dlg_none        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_no1
                fcb     DBTXTSTR,16,38
                fdb     s_no2
                fcb     OK,16,70
                fcb     0
dlg_bad         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_bad1
                fcb     DBTXTSTR,16,38
                fdb     s_bad2
                fcb     OK,16,70
                fcb     0
ic_play         fdb     mu_play
                fcb     0,0,mu_play_w,16
                fdb     b_play
ic_slow         fdb     mu_slower
                fcb     0,0,mu_slower_w,16
                fdb     b_slow
ic_fast         fdb     mu_faster
                fcb     0,0,mu_faster_w,16
                fdb     b_fast
ic_open         fdb     mu_open
                fcb     0,0,mu_open_w,16
                fdb     b_open
s_title         fcn     "Music"
s_tempo         fcn     "Tempo: "
s_bpm           fcn     " beats a minute"
s_playing       fcn     "Playing (click to stop)"
s_no1           fcn     "Music needs a sound"
s_no2           fcn     "device (Settings, Sound)."
s_bad1          fcn     "That is not a DeskMate"
s_bad2          fcn     "song TIGER can play."

; the tempos: 64ths of the song's own (about an eighth a step)
ftab            fdb     32,36,40,45,51,57,64,72,81,91,102,114,128

loaded          fcb     0
sopen           fcb     0               ; the Sound Library opened
tix             fcb     T1
sbpm            fcb     120
fname           rmb     17
tbuf            rmb     31
bbuf            rmb     31
                include "music_btn.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
