; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; terminal.asm - "Terminal" (2026-12-29): this machine's screen and keyboard
; as a terminal. A module Handles calls (TTYCall 128 + n; tkIx = n, a TTY_
; number of include/tty.inc); programs call Handles. The line discipline is
; ttyld.asm, the sequences ansi.asm; the text is TIGER 4 in cells of 4 x 8 on
; the whole screen, drawn with the Kernal's calls and scrolled by the Display
; Manager. No text is kept: what is covered isn't drawn again.
; CTRL is CLEAR with a letter; BREAK interrupts.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "iolib.inc"
                include "displib.inc"
                include "tty.inc"
                include "ttyld.inc"
                include "ansi.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     tm_exports      ; (the "entry": the export table)
                fdb     TL_SIZE+AN_SIZE ; the two records, after the module
mod_name        fcs     "Terminal"
tm_exports      fdb     tm_main

; the caller's registers on the stack, from sp0
C_A             equ     0
C_B             equ     1
C_X             equ     2
C_Y             equ     4
C_U             equ     6

tm_main         pshs    d,x,y,u
                sts     sp0,pcr
                lbsr    enter
                ldb     tkIx
                leax    tm_tab,pcr
                abx
                leau    mod_end,pcr     ; U: the line discipline's record
                ldy     sp0,pcr
                ldd     C_A,y
                jsr     ,x
                lbsr    leave
                puls    d,x,y,u
                andcc   #$FE
                rts
; X = the error, from any depth
tm_err          lds     sp0,pcr
                stx     C_X,s
                lbsr    leave
                puls    d,x,y,u
                orcc    #1
                rts
e_inval         ldx     #EINVAL_T
                bra     tm_err
e_notty         ldx     #TTY_NOTTY
                bra     tm_err
e_no            ldx     #NOT_AVAILABLE
                bra     tm_err
EINVAL_T        equ     17

tm_tab          lbra    e_no            ; 0  open (Handles')
                lbra    e_no            ; 3  close
                lbra    t_read          ; 6
                lbra    t_write         ; 9
                lbra    e_no            ; 12 dup2
                lbra    t_getattr       ; 15
                lbra    t_setattr       ; 18
                lbra    t_ioctl         ; 21
                lbra    t_none          ; 24 drain: all is out
                lbra    t_flush         ; 27
                lbra    t_flow          ; 30
                lbra    t_none          ; 33 break: no line to send it on
                lbra    t_poll          ; 36
t_none          rts

; ----- the call's beginning and end ----------------------------------
; the text's state as drawing needs it; the first call sets all up
enter           lda     currentMode
                sta     sv_mode,pcr
                clr     currentMode
                ldd     windowTop       ; (top, bottom)
                std     sv_win,pcr
                ldd     leftMargin
                std     sv_lm,pcr
                ldd     rightMargin
                std     sv_rm,pcr
                clr     windowTop
                lda     #255
                sta     windowBottom
                ldd     #0
                std     leftMargin
                ldd     #639
                std     rightMargin
                jsr     TempHideMouse
                leax    tiger4_rec,pcr
                stx     <r0
                jsr     LoadCharSet
                tst     ready,pcr
                bne     en_x
                inc     ready,pcr
                leau    an_rec,pcr
                leax    scr_out,pcr
                stx     AN_OUTV,u
                ldb     scrHeight       ; rows: 8 dots each, 25 at most
                clra
                lbsr    div8
                cmpb    #25
                blo     en_1
                ldb     #25
en_1            stb     AN_ROWS,u
                ldd     scrWidth        ; columns: 4 dots each, 80 at most
                lsra
                rorb
                lsra
                rorb
                tsta
                bne     en_2
                cmpb    #80
                blo     en_3
en_2            ldb     #80
en_3            stb     AN_COLS,u
                lbsr    an_init
                leau    mod_end,pcr
                leax    echo_out,pcr
                stx     TL_ECHOV,u
                lbsr    tl_init
                leau    an_rec,pcr
                ldd     AN_ROWS,u       ; the screen cleared
                deca
                decb
                tfr     d,y
                ldx     #0
                lbsr    box_white
en_x            rts
leave           jsr     UseSystemFont
                lda     sv_mode,pcr
                sta     currentMode
                ldd     sv_win,pcr
                std     windowTop
                ldd     sv_lm,pcr
                std     leftMargin
                ldd     sv_rm,pcr
                std     rightMargin
                rts
div8            lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                rts

; ----- the calls -----------------------------------------------------
; A = handle, B = its O_ flags, X = where to, Y = at most -> Y = how many
t_read          ldy     sp0,pcr
                ldd     C_Y,y
                beq     trz
                lbsr    keys            ; what is typed already
                tst     sig,pcr         ; an interrupt among it
                lbne    tr_intr
                ldy     sp0,pcr
                ldx     C_X,y
                ldy     C_Y,y
                lbsr    tl_read
                bcc     tr_got
                ldx     sp0,pcr
                ldb     C_B,x
                bitb    #O_NONBLOCK
                beq     tr_wait
                ldx     #TTY_AGAIN
                lbra    tm_err
tr_wait         lbsr    cursor
tr_w1           lbsr    key             ; A = a key's byte, Z: none
                beq     tr_w1
                lbsr    cursor          ; off
                lbsr    typed
                tst     sig,pcr
                bne     tr_intr
                ldy     sp0,pcr
                ldx     C_X,y
                ldy     C_Y,y
                lbsr    tl_read
                bcs     tr_wait
tr_got          ldx     sp0,pcr
                sty     C_Y,x
trz             rts
tr_intr         clr     sig,pcr
                ldx     #TTY_EINTR
                lbra    tm_err

; X = the bytes, Y = how many
t_write         lbsr    keys            ; (^S, ^Q, ^C typed meanwhile)
                tst     sig,pcr
                bne     tr_intr
                ldy     sp0,pcr
                ldx     C_X,y
                ldy     C_Y,y
                beq     tw_x
tw_1            lda     TL_FLAGS,u      ; stopped: until a key starts it
                bita    #TLF_STOP
                beq     tw_2
                lbsr    keys
                tst     sig,pcr
                bne     tr_intr
                bra     tw_1
tw_2            lda     ,x+
                pshs    u
                leau    mod_end,pcr
                lbsr    tl_putc
                puls    u
                leay    -1,y
                bne     tw_1
tw_x            rts

t_getattr       ldy     sp0,pcr
                ldx     C_X,y
                lda     ,x
                cmpa    #TIO_SIZE
                lbne    e_inval
                ldb     #TIO_SIZE
tg_1            lda     ,u+
                sta     ,x+
                decb
                bne     tg_1
                rts
t_setattr       ldy     sp0,pcr
                ldx     C_X,y
                lda     ,x
                cmpa    #TIO_SIZE
                lbne    e_inval
                ldb     C_B,y
                cmpb    #TCSAFLUSH
                lbhi    e_inval
                bne     ts_0
                lbsr    tl_flush
ts_0            lda     TIO_LFLAG+1,x
                lbsr    tl_setl         ; (ICANON on or off: what waits kept)
                ldb     #TIO_SIZE
ts_1            lda     ,x+
                sta     ,u+
                decb
                bne     ts_1
                rts

t_flush         cmpb    #TCIOFLUSH
                lbhi    e_inval
                bitb    #TCIFLUSH
                beq     tf_x
                lbsr    tl_flush
tf_x            rts

t_flow          cmpb    #TCOON
                bhi     tf_x            ; (TCIOFF, TCION: no line)
                lda     TL_FLAGS,u
                anda    #~TLF_STOP
                cmpb    #TCOOFF
                bne     tfl_1
                ora     #TLF_STOP
tfl_1           sta     TL_FLAGS,u
                rts

t_ioctl         ldx     C_X,y
                cmpb    #TIOCGWINSZ
                bne     ti_1
                lda     ,x
                cmpa    #WS_SIZE
                lbne    e_inval
                leau    an_rec,pcr
                lda     AN_ROWS,u
                sta     WS_ROW,x
                lda     AN_COLS,u
                sta     WS_COL,x
                ldb     #4
                mul
                std     WS_XPIXEL,x
                lda     AN_ROWS,u
                ldb     #8
                mul
                std     WS_YPIXEL,x
                rts
ti_1            cmpb    #FIONREAD
                lbne    e_notty
                lbsr    keys
                lbsr    tl_avail
                ldy     sp0,pcr
                ldx     C_X,y
                std     ,x
                rts

; B = the events asked -> the caller's B = those there are
t_poll          lbsr    keys
                ldy     sp0,pcr
                lda     C_B,y
                anda    #POLLOUT
                pshs    a
                lbsr    tl_avail
                tstb
                bne     tp_in
                lda     TIO_LFLAG+1,u   ; (an empty line: end of file waits)
                bita    #ICANON
                beq     tp_x
                tst     TL_NL,u
                beq     tp_x
tp_in           lda     C_B,y
                anda    #POLLIN
                ora     ,s
                sta     ,s
tp_x            puls    a
                sta     C_B,y
                rts

; ----- the keyboard --------------------------------------------------
; A = the next key as the terminal's byte; Z: none (or one that has none)
key             pshs    b,x,y,u
                jsr     GetNextChar
                puls    b,x,y,u
                tsta
                beq     ky_x
                bpl     ky_1
                anda    #$7F            ; CLEAR + a letter: CTRL
                ora     #$20
                cmpa    #'a
                blo     ky_no
                cmpa    #'z
                bhi     ky_no
                anda    #$1F
                rts
ky_1            cmpa    #KEY_STOP
                bne     ky_2
                lda     #3
                rts
ky_2            cmpa    #KEY_DELETE
                bne     ky_3
                lda     #8
                rts
ky_3            cmpa    #KEY_UP
                beq     ky_arr
                cmpa    #KEY_DOWN
                beq     ky_arr
                cmpa    #KEY_RIGHT
                beq     ky_arr
                cmpa    #KEY_CLEAR
                beq     ky_no
                cmpa    #KEY_HOME
                beq     ky_no
                tsta
ky_x            rts
ky_no           clra
                rts
; an arrow: ESC [ A, B or C into the input, then "no key"
ky_arr          ldb     #'A
                cmpa    #KEY_UP
                beq     ka_1
                incb
                cmpa    #KEY_DOWN
                beq     ka_1
                incb
ka_1            pshs    b
                lda     #27
                bsr     typed
                leax    an_rec,pcr
                lda     AN_MODE,x
                bita    #ANM_APPCUR
                beq     ka_2
                lda     #'O
                bra     ka_3
ka_2            lda     #'[
ka_3            bsr     typed
                puls    a               ; (the last byte is this key's: the
                tsta                    ;   caller types it as any other)
                rts
; A = a byte typed
typed           pshs    u
                leau    mod_end,pcr
                lbsr    tl_input
                tsta
                beq     ty_x
                sta     sig,pcr
ty_x            puls    u,pc
; all that waits in the keyboard's buffer
keys            pshs    d,x,y
kys_1           lbsr    key
                beq     kys_x
                bsr     typed
                bra     kys_1
kys_x           puls    d,x,y,pc

; ----- the screen ----------------------------------------------------
; the line discipline's echo: A to the screen
echo_out        pshs    u
                leau    an_rec,pcr
                lbsr    an_putc
                puls    u,pc

; the sequences' requests (include/ansi.inc); every register kept
scr_out         pshs    d,x,y,u
                cmpa    #ANO_PUT
                beq     so_put
                cmpa    #ANO_ERASE
                bne     so_1
                lbsr    box_white
                bra     so_x
so_1            cmpa    #ANO_UP
                beq     so_scr
                cmpa    #ANO_DOWN
                beq     so_scr
                cmpa    #ANO_SEND
                bne     so_x            ; (the bell: no sound yet)
                tfr     b,a
                lbsr    typed
                bra     so_x
so_put          lbsr    put
                bra     so_x
so_scr          lbsr    scroll
so_x            puls    d,x,y,u,pc

; X = first row, column; Y = last: the cells' rectangle -> r2, r3, r4
box             pshs    d
                tfr     x,d
                pshs    b
                ldb     #8
                mul
                stb     <r2L
                puls    a
                ldb     #4
                mul
                std     <r3
                tfr     y,d
                pshs    b
                ldb     #8
                mul
                addb    #7
                stb     <r2H
                puls    a
                inca
                ldb     #4
                mul
                subd    #1
                std     <r4
                puls    d,pc
box_white       lbsr    box
                clra
                jsr     SetPattern
                jmp     Rectangle

; the cursor's cell -> X, Y as box's
at_cursor       leau    an_rec,pcr
                ldx     AN_CY,u
                tfr     x,y
                rts
cursor          pshs    a,u             ; (A kept: a key just read. InvertRectangle
                                        ;   leaves nothing as it was)
                bsr     at_cursor
                lbsr    box
                lda     <r2H
                suba    #1
                sta     <r2L
                jsr     InvertRectangle
                puls    a,u,pc

; B = the glyph, U = the sequences' record
put             pshs    b
                ldx     AN_CY,u
                tfr     x,y
                bsr     box_white
                puls    a
                ldb     AN_ATT2,u
                bitb    #AT2_HIDDEN
                bne     pu_rev
                cmpa    #127
                blo     pu_1
                lbsr    ascii           ; the font is ASCII's
pu_1            cmpa    #32
                bls     pu_rev
                pshs    a               ; (the cell's place anew: Rectangle may
                ldb     AN_CX,u         ;   have used r2 to r4)
                lda     #4
                mul
                std     <r11
                lda     AN_CY,u
                ldb     #8
                mul
                addb    #5
                stb     <r1H
                puls    a
                pshs    u
                jsr     PutChar
                puls    u
pu_rev          tst     AN_ATT,u        ; (bit 7: reverse)
                bpl     pu_x
                ldx     AN_CY,u
                tfr     x,y
                lbsr    box
                jsr     InvertRectangle
pu_x            rts

; code page 437's lines, blocks and shades in ASCII
ascii           cmpa    #$B0
                blo     as_q
                cmpa    #$B2
                bls     as_h
                cmpa    #$B3
                beq     as_v
                cmpa    #$BA
                beq     as_v
                cmpa    #$C4
                beq     as_m
                cmpa    #$CD
                beq     as_m
                cmpa    #$DF
                bhi     as_q
                cmpa    #$DB
                bhs     as_h
                lda     #'+
                rts
as_h            lda     #'#
                rts
as_v            lda     #'|
                rts
as_m            lda     #'-
                rts
as_q            lda     #'?
                rts

; A = ANO_UP or ANO_DOWN, B = the first row, U = the sequences' record
scroll          pshs    a
                lda     #8
                mul
                stb     <r2L
                lda     AN_BOT,u
                ldb     #8
                mul
                addb    #7
                stb     <r2H
                ldd     #0
                std     <r3
                lda     AN_COLS,u
                ldb     #4
                mul
                subd    #1
                std     <r4
                clra
                jsr     SetPattern
                puls    a
                cmpa    #ANO_UP
                beq     sc_up
                lda     #-8
                bra     sc_do
sc_up           lda     #8
sc_do           DM      DM_SCROLL
                bcc     sc_x
                jsr     Rectangle       ; no Display Manager: the region white
sc_x            rts

sp0             fdb     0
ready           fcb     0
sig             fcb     0
sv_mode         fcb     0
sv_win          fdb     0
sv_lm           fdb     0
sv_rm           fdb     0

                include "tiger4.inc"
                include "ttyld.asm"
                include "ansi.asm"
                fcb     0,0,0           ; CRC: tools/mkmod.py

mod_end         equ     *
an_rec          equ     mod_end+TL_SIZE
