; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: CC0-1.0
;----------------------------------------------------------------------
; bigmem.asm - linear memory (linmem.asm): more memory than the 64K has,
; named by 24-bit positions, on every machine.
;
; It asks for 64K. When there is no room (INSUFF_SPACE) it asks for half,
; down to 8K. That can happen when the memory is first used, not only when
; it is asked for: TIGER finds a home for each page as it is written. It fills what it got a run at a time, reads it all back the
; same way, then reads the last byte by itself. A box says how much it got.
;
; Where the memory is (a MOOH's or Color Computer 3's RAM, a HyFS drive, a
; swap file) is TIGER's business: the program sees positions only.
;----------------------------------------------------------------------
                include "tiger.inc"

MOST            equ     64              ; K to ask for first
LEAST           equ     8               ;   and the least worth having

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     start
                fdb     LC_SIZE         ; data memory: the cursor
mod_name        fcs     "Big Memory"

; the byte that belongs at position B:X
; (B = bits 16-23, X = bits 0-15) -> A; X kept
pattern         pshs    x,b
                lda     1,s             ; bits 8-15
                eora    2,s             ;   EOR bits 0-7
                adda    ,s              ;   plus bits 16-23
                puls    b,x,pc

start           lda     #$FF
                sta     handle,pcr      ; nothing to give back yet
                ldd     #MOST
try             std     want,pcr
                lbsr    lm_alloc        ; D = K bytes -> A = a handle
                bcc     got
less            cmpx    #INSUFF_SPACE   ; no room: ask for less
                lbne    fail
                ldd     want,pcr
                lsra
                rorb
                cmpd    #LEAST
                bhs     try
                lbra    fail

got             sta     handle,pcr
                leau    cursor,pcr      ; one cursor on the handle
                ldx     #0              ;   (no second one)
                lbsr    lm_open
                ldd     want,pcr        ; the end: K x 1024 as B:X
                lslb
                rola
                lslb
                rola                    ; K x 4 = bits 8-23
                sta     endh,pcr        ; A = bits 16-23
                tfr     b,a             ; B = bits 8-15; bits 0-7 are 0
                clrb
                std     endl,pcr

                lda     #1              ; fill it: A = 1 to write
                sta     writing,pcr
                lbsr    walk
                bcc     check
                lbsr    giveback        ; no room after all: try less
                ldd     want,pcr
                bra     less
check
                clr     writing,pcr     ; then read it all back
                lbsr    walk
                lbcs    fail

                ldx     endl,pcr        ; and the last byte by itself
                ldb     endh,pcr
                leax    -1,x
                cmpx    #$FFFF
                bne     last
                decb                    ; (borrowed from bits 16-23)
last            pshs    b,x
                leau    cursor,pcr
                lbsr    lm_ld           ; U, B:X -> A = the byte
                puls    b,x
                lbcs    fail
                pshs    a
                lbsr    pattern
                cmpa    ,s+
                lbne    wrong

                lbsr    giveback        ; done

                ldd     want,pcr        ; "64K" into the box
                leax    s_k+4,pcr       ;   (after "Got ")
                lbsr    decimal
                leax    s_k,pcr
                stx     <a2
                leax    box,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

; Every byte of the handle, a run at a time: lm_ptr gives the address of
; position B:X and how many bytes follow it in the same page. Work through
; them with ,x+ and ask again. writing = 1: store the pattern; 0: check it.
; Carry set, X = the error (INV_RECORD for a wrong byte).
; (2026-12-28: the page is let go before walk returns, as a program that
; runs from 24-bit memory must)
walk            clr     posh,pcr
                ldd     #0
                std     posl,pcr
wk_run          ldb     posh,pcr
                ldx     posl,pcr
                lda     writing,pcr
                leau    cursor,pcr
                lbsr    lm_ptr          ; -> X = the address, D = bytes
                bcs     wk_x
                tfr     d,u             ; U counts them
                ldy     posl,pcr        ; Y = the position's bits 0-15
wk_byte         pshs    x
                tfr     y,x
                ldb     posh,pcr
                lbsr    pattern
                puls    x
                tst     writing,pcr
                beq     wk_chk
                sta     ,x+
                bra     wk_nxt
wk_chk          cmpa    ,x+
                bne     wk_bad
wk_nxt          leay    1,y
                bne     wk_c
                inc     posh,pcr        ; past bits 0-15: carry into 16-23
wk_c            leau    -1,u
                cmpu    #0
                bne     wk_byte
                sty     posl,pcr
                ldb     posh,pcr        ; at the end?
                cmpb    endh,pcr
                bne     wk_run
                cmpy    endl,pcr
                bne     wk_run
                andcc   #$FE
wk_x            pshs    cc              ; let the page go; keep the carry
                leau    cursor,pcr
                lbsr    lm_drop         ; (keeps D, X, Y, U)
                puls    cc,pc
wk_bad          ldx     #INV_RECORD     ; a byte came back wrong
                orcc    #$01
                bra     wk_x

wrong           ldx     #INV_RECORD
; X = the error: give the memory back, show what went wrong, leave.
fail            pshs    x
                bsr     giveback
                puls    x
                ldy     #0
                jsr     ErrorBox        ; its message and number
                jmp     EnterDeskTop

; the cursor's page let go, then the memory (X kept)
giveback        lda     handle,pcr
                cmpa    #$FF
                beq     gb_x
                pshs    x
                leau    cursor,pcr
                lbsr    lm_drop
                lda     handle,pcr
                jsr     VMFree
                lda     #$FF
                sta     handle,pcr
                puls    x
gb_x            rts

; D = 0-99 -> two digits (or one) and "K" at X, ending in 0
decimal         clra                    ; (want is under 100)
dc_t            cmpb    #10
                blo     dc_u
                subb    #10
                inca
                bra     dc_t
dc_u            tsta
                beq     dc_1
                adda    #'0'
                sta     ,x+
dc_1            addb    #'0'
                stb     ,x+
                lda     #'K'
                sta     ,x+
                clr     ,x
                rts

box             fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_title
                fcb     DBVARSTR,16,40
                fcb     a2
                fcb     DBTXTSTR,16,56
                fdb     s_ok
                fcb     OK,2,72
                fcb     0
s_title         fcb     BOLDON
                fcc     "Linear memory"
                fcb     PLAINTEXT,0
s_ok            fcn     "Every byte came back right."
s_k             fcn     "Got 00K"

want            fdb     0               ; K asked for
handle          fcb     0               ; $FF: none
writing         fcb     0
posh            fcb     0               ; walk's position, bits 16-23
posl            fdb     0               ;   and 0-15
endh            fcb     0               ; the end, the same way
endl            fdb     0

                include "linmem.asm"    ; the library: part of the program

                fcb     0,0,0           ; CRC (tools/mkmod.py)
mod_end         equ     *
cursor          equ     mod_end         ; LC_SIZE bytes, after the module
