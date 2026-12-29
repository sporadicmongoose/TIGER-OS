; kbd.asm - keyboard driver (CoCo 2 matrix)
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
; GEOS headers when the event loop is written): ENTER 13, LEFT (backspace)
; 8, RIGHT 30, UP 16, DOWN 17, CLEAR 19 (KEY_CLEAR), SHIFT-CLEAR 18
; (KEY_HOME), BREAK 22 (KEY_STOP). Letters are lower case unless SHIFT is
; held.

KEY_BS          equ     8
KEY_CR          equ     13
KEY_UP          equ     16
KEY_DOWN        equ     17
KEY_HOME        equ     18
KEY_CLEAR       equ     19
KEY_STOP        equ     22
KEY_RIGHT       equ     30
KB_SHIFT_INDEX  equ     6*8+7           ; row 6, column 7

kb_init         clr     <kb_head
                clr     <kb_tail
                clr     <kb_shift
                ldx     #kb_prev
ki_clr          clr     ,x+
                cmpx    #kb_cur+8
                blo     ki_clr
                rts

;----------------------------------------------------------------------
; kb_scan: called from the IRQ handler, DP = 0
;----------------------------------------------------------------------
kb_scan         lda     #$FF            ; no column: what is low is a joystick
                sta     PIA0_DB
                lda     PIA0_DA
                coma
                anda    #$7F
                sta     <kb_jmask

                ldx     #kb_cur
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

                lda     <kb_cur+7       ; SHIFT: row 6 of column 7
                anda    #$40
                sta     <kb_shift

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
                rts

; kb_emit: A = matrix index (row * 8 + column); queue its key code
kb_emit         cmpa    #KB_SHIFT_INDEX
                beq     ke_x
                leay    keytab,pcr
                tst     <kb_shift
                beq     ke_get
                leay    56,y
ke_get          ldb     a,y
                beq     ke_x            ; no code for this key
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
                fcb     KEY_UP,KEY_DOWN,KEY_BS,KEY_RIGHT,' '
                fcc     "0!"
                fcb     '"
                fcc     "#$%&'"
                fcc     "()*+<=>?"
                fcb     KEY_CR,KEY_HOME,KEY_STOP,0,0,0,0,0
