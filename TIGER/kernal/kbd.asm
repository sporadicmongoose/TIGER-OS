; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; kbd.asm - keyboard driver (CoCo 2 matrix)
;
; (0.614; 2026-11-13) The keyboard is a
; driver: each 60th the Kernal calls the routine in kbDrvV, which fills
; kb_cur (8 bytes, a column each, bit r set while row r's key is down) in
; the CoCo's own matrix layout, the "virtual CoCo keyboard", and may queue
; a key code of its own (a key the CoCo has not: ke_q, B = the code). The
; Kernal does the rest as before: SHIFT, CLEAR's shortcuts, caps lock, the
; keyboard mouse, repeat, the buffer. Built in, the default from the first
; moment: kb_mscan, the CoCo's matrix. Another (the Dragon's matrix, an XT
; or PS/2 adapter that sends codes, another layout) is put in with the
; TIGER call KeyDriver (X = its scan routine; 0: the built-in one; it
; returns Y = kb_cur, U = ke_q). docs/drivers.md, "Keyboard drivers".
;
; Scanned once per VSYNC from the interrupt handler. New key presses are
; turned into key codes and put in a 16-byte ring buffer at KEYBUF; the
; system reads them with kb_get.
;
; Matrix: rows on PIA0 port A bits 0-6 (input, low = pressed), columns
; strobed low one at a time on PIA0 port B. The joystick fire buttons pull
; rows 0/1 low whatever column is strobed, so rows that are low with no
; column strobed are masked out.
;
; Key codes follow GEOS where GEOS has one (to be checked against the
; GEOS headers when the event loop is written): ENTER 13, LEFT 8 (GEOS
; KEY_LEFT), SHIFT-LEFT 29 (KEY_DELETE), RIGHT 30, SHIFT-RIGHT 9 (KEY_TAB), UP 16, DOWN 17, CLEAR 19 (KEY_CLEAR), SHIFT-CLEAR 18
; (KEY_HOME), BREAK 22 (KEY_STOP), SHIFT-BREAK 27 (KEY_ESC); CLEAR combinations
; at kb_emit. Letters are lower case unless SHIFT is
; held.

KEY_BS          equ     8               ; KEY_LEFT
KEY_TB          equ     9               ; KEY_TAB (SHIFT-RIGHT)
KEY_DEL         equ     29              ; KEY_DELETE (SHIFT-LEFT)
KEY_CR          equ     13
KB_CLEAR_INDEX  equ     6*8+1           ; row 6, column 1
KB_SHIFT_INDEX  equ     6*8+7           ; row 6, column 7
KB_ZERO_INDEX   equ     32              ; the 0 key (keytab offset of '0')

kb_init         ldx     #kb_mscan       ; (0.614) the CoCo's matrix
                stx     kbDrvV
                clr     kmsOn           ; the keyboard mouse: off, arrows and
                ldx     #kmsKeys        ;   SPACE; the speeds in the middle
                leay    kms_dflt,pcr    ;   (the Input panel changes them)
                ldb     #16
ki_km           lda     ,y+
                sta     ,x+
                decb
                bne     ki_km
                clr     <kb_head
                clr     <kb_tail
                clr     <kb_shift
                clr     <kb_caps
                lda     #$FF
                sta     <kb_rkey
                lda     #30             ; repeat after half a second,
                sta     <kb_delay
                lda     #4              ;   then 15 times a second
                sta     <kb_rate
                ldx     #kb_prev
ki_clr          clr     ,x+
                cmpx    #kb_cur+8
                blo     ki_clr
                rts

;----------------------------------------------------------------------
; kb_scan: called from the IRQ handler, DP = 0: the driver fills kb_cur
; (carry set: nothing down now or last time, nothing to do), the rest
; follows from it
;----------------------------------------------------------------------
kb_scan         jsr     [kbDrvV]
                lbcc    ks_got
                rts
; KeyDriver (TIGER, 0.614): X = a keyboard driver's scan routine (0: the
; CoCo's matrix, built in); Y = kb_cur, U = ke_q back
k_KeyDriver     pshs    cc
                orcc    #CC_I|CC_F
                leax    ,x
                bne     kd_x
                ldx     #kb_mscan
kd_x            stx     kbDrvV
                ldy     #kb_cur
                ldu     #ke_q
                puls    cc,pc
; kb_mscan: the CoCo's own matrix into kb_cur
kb_mscan        lda     #$FF            ; no column: what is low is a joystick
                sta     PIA0_DB
                lda     PIA0_DA
                coma
                anda    #$7F
                sta     <kb_jmask
                lda     #0              ; quick look: all columns at once
                sta     PIA0_DB
                lda     PIA0_DA
                coma
                anda    #$7F
                pshs    a
                lda     <kb_jmask
                coma
                anda    ,s+
                bne     ks_full         ; something pressed: full scan
                tst     <kb_any         ; nothing now, nothing last time:
                bne     ks_full         ;   done (saves most of the scan)
                lda     #$FF
                sta     PIA0_DB
                orcc    #CC_C           ; (nothing to do)
                rts
ks_full         ldx     #kb_cur
                leay    colmask,pcr
                clrb
ks_col          lda     b,y
                sta     PIA0_DB
                lda     PIA0_DA
                coma                    ; 1 = pressed
                anda    #$7F
                pshs    a
                lda     <kb_jmask
                coma
                anda    ,s+
                sta     b,x
                incb
                cmpb    #8
                blo     ks_col
                lda     #$FF
                sta     PIA0_DB
                lda     PIA0_DA         ; a button pressed during the scan:
                coma                    ;   mask its rows in every column
                anda    #$7F
                ora     <kb_jmask
                sta     <kb_jmask
                coma
                ldb     #8
ks_mask         anda    ,x              ; A = NOT mask; X = kb_cur
                sta     ,x+
                coma
                coma
                lda     <kb_jmask
                coma
                decb
                bne     ks_mask
                andcc   #~CC_C
                rts

ks_got          ldx     #kb_cur         ; any key down now? (for the quick look)
                clra
ks_any          ora     ,x+
                cmpx    #kb_cur+8
                blo     ks_any
                sta     <kb_any
                lda     <kb_cur+7       ; SHIFT: row 6 of column 7
                anda    #$40
                sta     <kb_shift
                lda     <kb_cur+1       ; CLEAR: row 6 of column 1. Held
                anda    #$40            ;   with a key it makes a shortcut
                bne     ks_clh          ;   (the key's code + $80, as GEOS's
                tst     kb_clrh         ;   Commodore-key shortcuts); alone,
                beq     ks_cl0          ;   it is CLEAR on release
                clr     kb_clrh
                lda     kb_clrp
                beq     ks_cl0
                bpl     ks_clr1
                clr     kb_clrp         ; used for a shortcut
                bra     ks_cl0
ks_clr1         ldb     #KEY_CLEAR      ; CLEAR alone: CLEAR, SHIFT-CLEAR:
                lda     kb_clrp         ;   HOME (SHIFT as it was pressed)
                clr     kb_clrp
                deca
                beq     ks_cl1
                ldb     #KEY_HOME
ks_cl1          lbsr    ke_q
                bra     ks_cl0
ks_clh          sta     kb_clrh
ks_cl0

                ldu     #kb_cur
                ldx     #kb_prev
                clrb                    ; B = column
ks_new          lda     ,x              ; new presses = current and not before
                coma
                anda    ,u
                pshs    a
                lda     ,u+
                sta     ,x+
                puls    a
                beq     ks_next
                pshs    a,b,x,u         ; 0,s new rows  1,s column
                clr     <kb_row
ks_row          lsr     ,s
                bcc     ks_rnext
                lda     <kb_row
                lsla
                lsla
                lsla
                adda    1,s
                bsr     kb_emit
ks_rnext        inc     <kb_row
                lda     <kb_row
                cmpa    #7
                blo     ks_row
                puls    a,b,x,u
ks_next         incb
                cmpb    #8
                blo     ks_new
                                        ; key repeat
                lda     <kb_rkey
                cmpa    #$FF
                beq     kr_x
                tst     <kb_delay
                beq     kr_x            ; repeat switched off
                tfr     a,b             ; still held? kb_cur[column] bit row
                andb    #7
                ldx     #kb_cur
                abx
                lsra
                lsra
                lsra                    ; A = row
                ldb     #1
kr_bit          tsta
                beq     kr_tst
                lslb
                deca
                bra     kr_bit
kr_tst          andb    ,x
                beq     kr_up
                dec     <kb_rcnt
                bne     kr_x
                lda     <kb_rkey
                bsr     kb_emit         ; emits it again (and resets the count)
                lda     <kb_rate
                sta     <kb_rcnt
kr_x            rts
kr_up           lda     #$FF            ; released
                sta     <kb_rkey
                rts

; kb_emit: A = matrix index (row * 8 + column); queue its key code.
; Keys with CLEAR held (2026-11-01): CLEAR+key the key's code +
; $80, a letter lower case (GEOS's Commodore-key shortcuts); SHIFT+CLEAR+key
; the shifted code + $80 (a letter upper case: a second set of shortcuts);
; CLEAR+1..9, 0 the function keys F1..F10 (GEOS's KEY_F1..KEY_F8, then
; TIGER's KEY_F9, KEY_F10). CLEAR alone gives CLEAR on release, SHIFT-CLEAR
; HOME. SHIFT+BREAK is ESC (KEY_ESC, as the C128's).
kb_emit         cmpa    #KB_SHIFT_INDEX
                lbeq    ke_x
                cmpa    #KB_CLEAR_INDEX ; CLEAR: wait to see whether a key
                bne     ke_nc           ;   comes with it (1, or 2 with SHIFT)
                ldb     #1
                tst     <kb_shift
                beq     ke_cp
                incb
ke_cp           tst     kb_clrp         ; (a key came in the same scan)
                lbmi    ke_x
                stb     kb_clrp
                rts
ke_nc           tst     kmsOn           ; the keyboard mouse's keys are its
                beq     ke_nk           ;   own
                ldx     #kmsKeys
                ldb     #5
ke_km           cmpa    ,x+
                lbeq    ke_x
                decb
                bne     ke_km
ke_nk           sta     <kb_rkey        ; remember it for key repeat
                ldb     <kb_delay
                stb     <kb_rcnt
                leay    keytab,pcr
                tst     kb_clrh
                beq     ke_pl
                ldb     #$80            ; CLEAR held: a shortcut (CLEAR is
                stb     kb_clrp         ;   then not a key on its release)
                tsta                    ; CLEAR+@: the keyboard mouse on/off
                bne     ke_nat           ;   (2026-11-02)
                com     kmsOn
                rts
ke_nat
                cmpa    #KB_ZERO_INDEX
                blo     ke_sc
                cmpa    #KB_ZERO_INDEX+9
                bhi     ke_sc
                tst     <kb_shift
                bne     ke_sc
                suba    #KB_ZERO_INDEX  ; CLEAR+digit: a function key
                leay    fkeytab,pcr
                ldb     a,y
                bra     ke_q
ke_sc           tst     <kb_shift
                beq     ke_sc1
                leay    56,y
ke_sc1          ldb     a,y
                beq     ke_x
                orb     #$80
                cmpb    #$80+KEY_ESC    ; SHIFT+CLEAR+BREAK (0.729): the
                beq     ke_tmk          ;   Task Manager, the deskTop, a restart
                cmpb    #$80+KEY_STOP   ; CLEAR+BREAK in a full-screen mode:
                bne     ke_q            ;   back to GEOS (
                tst     vidFull         ;   2026-11-02), whatever the
                beq     ke_q            ;   program does
ke_quit         inc     vidQuit
                rts
; SHIFT+CLEAR+BREAK (0.729), counted over two seconds: once, the Task
; Manager (the main loop opens it when it is free: tmReq); twice, back to
; the deskTop whatever the program does (as before, 0.6); seven times,
; TIGER starts again (a warm start)
ke_tmk          ldd     <k_ticks
                subd    tm_t0
                cmpd    #120
                blo     ket_1
                ldd     <k_ticks
                std     tm_t0
                clr     tm_n
ket_1           inc     tm_n
                lda     tm_n
                cmpa    #7
                bhs     ket_rst
                cmpa    #2
                bhs     ke_quit
                inc     tmReq
                rts
ket_rst         clr     tm_n
                jmp     k_warm
tm_t0           fdb     0
tm_n            fcb     0
ke_pl           tst     <kb_shift
                beq     ke_get
                cmpa    #KB_ZERO_INDEX  ; SHIFT+0: toggle caps lock
                bne     ke_sh
                com     <kb_caps
                rts
ke_sh           leay    56,y
ke_get          ldb     a,y
                beq     ke_x            ; no code for this key
                tst     <kb_caps        ; caps lock: a-z become A-Z
                beq     ke_q
                cmpb    #'a
                blo     ke_q
                cmpb    #'z
                bhi     ke_q
                subb    #32
ke_q
                lda     <kb_head
                inca
                anda    #15
                cmpa    <kb_tail
                beq     ke_x            ; buffer full: drop it
                pshs    a
                lda     <kb_head
                ldx     #KEYBUF
                stb     a,x
                puls    a
                sta     <kb_head
ke_x            rts

;----------------------------------------------------------------------
; kb_get: next key from the buffer.
;   Out: A = key code and Z clear, or A = 0 and Z set if none.
;   Uses B, X.
;----------------------------------------------------------------------
kb_get          ldb     <kb_tail
                cmpb    <kb_head
                beq     kg_none
                ldx     #KEYBUF
                lda     b,x
                incb
                andb    #15
                stb     <kb_tail
                tsta
                rts
kg_none         clra
                rts

colmask         fcb     $FE,$FD,$FB,$F7,$EF,$DF,$BF,$7F

; key codes by matrix index, unshifted then shifted
keytab          fcc     "@abcdefg"
                fcc     "hijklmno"
                fcc     "pqrstuvw"
                fcc     "xyz"
                fcb     KEY_UP,KEY_DOWN,KEY_BS,KEY_RIGHT,' '
                fcc     "01234567"
                fcc     "89:;,-./"
                fcb     KEY_CR,KEY_CLEAR,KEY_STOP,0,0,0,0,0
                fcc     "@ABCDEFG"
                fcc     "HIJKLMNO"
                fcc     "PQRSTUVW"
                fcc     "XYZ"
                fcb     KEY_UP,KEY_DOWN,KEY_DEL,KEY_TB,' '
                fcc     "0!"
                fcb     '"
                fcc     "#$%&'"
                fcc     "()*+<=>?"
                fcb     KEY_CR,KEY_HOME,KEY_ESC,0,0,0,0,0

; the Input settings' defaults: the keyboard mouse's keys UP, DOWN, LEFT,
; RIGHT, SPACE; the four speeds at level 2; the double-click time; "I"
kms_dflt        fcb     3*8+3,3*8+4,3*8+5,3*8+6,3*8+7
                fcb     2,2,2,2,30,0,0,0,0,2,'J ; 13 the joystick's port (0 right,
                                        ;   1 left), 14 its speed (the Joystick
                                        ;   panel, 0.6); 'J': this layout ('I'
                                        ;   blocks, older, are not taken)

;----------------------------------------------------------------------
; InpApply (TIGER call; the Keyboard Mouse panel, start-up): inpCfg's levels
; into effect: the keyboard mouse's start, acceleration and top speed (its
; own, apart from the joystick's: 2026-11-02), the key repeat
; delay and speed, the double-click time (2026-11-02: speed
; settings as GS/OS and the Mac have)
;----------------------------------------------------------------------
k_InpApply      pshs    d,x,y
                ldb     inpCfg+5        ; the keyboard mouse's speeds
                ldy     #kmsSpd
                bsr     ia_set
                ldb     inpCfg+14       ; the joystick's (Joystick panel)
                ldy     #m_min
                bsr     ia_set
                ldx     #ia_dly         ; delay until repeat
                ldb     inpCfg+6
                bsr     ia_lvl
                sta     <kb_delay
                ldx     #ia_rate        ; repeat speed
                ldb     inpCfg+7
                bsr     ia_lvl
                sta     <kb_rate
                ldx     #ia_dbl         ; double-click
                ldb     inpCfg+8
                bsr     ia_lvl
                sta     dblClkTime
                lda     inpCfg+13       ; (0.618) the joystick's port (0.717:
                anda    #1              ;   bit 1 the hi-res interface, which
                sta     joyPort         ;   Start-up sets up)
                puls    d,x,y,pc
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
ia_lvl          cmpb    #4              ; X = a table, B = a level -> A
                bls     ial_x
                ldb     #2
ial_x           lda     b,x
                rts
ia_ptr          fcb     8,1,48,12,1,64,16,2,96,20,3,128,24,4,160 ; 1/16 px
ia_dly          fcb     60,45,30,20,12  ; frames before the repeat
ia_rate         fcb     8,6,4,3,2       ; frames between repeats
ia_dbl          fcb     50,40,30,22,15  ; frames for a double click

; kms_held: A = a matrix index -> Z clear if that key is down now
kms_held        pshs    a,x
                tfr     a,b
                andb    #7
                ldx     #kb_cur
                abx
                lsra
                lsra
                lsra
                ldb     #1
kmh_l           tsta
                beq     kmh_t
                lslb
                deca
                bra     kmh_l
kmh_t           andb    ,x
                puls    a,x,pc

; CLEAR+0..9: F10, F1..F9
fkeytab         fcb     KEY_F10,KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_F5,KEY_F6,KEY_F7,KEY_F8,KEY_F9

kb_clrh         fcb     0               ; CLEAR held (this scan)
kb_clrp         fcb     0               ; CLEAR pressed: 1 (2 with SHIFT), $80 used
