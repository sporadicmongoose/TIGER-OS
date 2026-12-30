; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; sprites.asm - "Sprites" (0.541): moving pictures over the screen, kept
; flicker-free, what they cover kept and put back (2026-11-09: a
; library of its own, beside the UI Library; made from Tora's cat, 0.518).
; A separate module: only programs that move things load it.
;
; Calling it: U = the program's sprite record (include/sprites.inc,
; SP_SIZE bytes, zeroed before the first call), JSR UICall / FCB n:
;   SP_DRAW  X = x, A = y (the top row), Y = the frame: drawn there (moved:
;            what the old place covered put back, each screen byte written
;            once, the pointer kept on top)
;   SP_ERASE what it covers put back; it is gone until the next SP_DRAW
; A frame (format 0, the CoCo 2's): fcb the first row with ink, the rows;
; then per row 4 bytes of mask (1: the sprite's own pixels) and 4 bytes of
; lines (1: black); 32 x 32 at most. The picture is drawn
; (screen AND NOT mask) OR (mask AND NOT lines): white inside, black lines.
; Later formats (a CoCo 3's colours, wider sprites) take other numbers in
; SP_FMT; format 0 stays as it is, so CoCo 2 programs run unchanged.
;
; (2026-12-30) On a screen that isn't the 1-bit one of 256 dots (a Color
; Computer 3's GIME Screens: their driver's code is at $0400) the screen is
; read and written by the Display Manager's calls. What is covered is kept a
; bit a dot, so a picture in colours is black and white where a sprite has
; been.
;
; Re-entrant: what must last (where it was, what it covers) is in the
; record; a call copies the small part in and back.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "sprites.inc"
                include "displib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     sp_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Sprites"
sp_exports      fdb     sp_main

; sp_main: U = the record: its first SP_KEEP bytes in, the routine
; (tkIx = 3 x its number), them back
sp_main         stu     sp_rb,pcr
                stx     sp_cx,pcr
                sta     sp_cy,pcr
                sty     sp_fr,pcr
                leay    ox,pcr
                ldb     #SP_KEEP
spm_i           lda     ,u+
                sta     ,y+
                decb
                bne     spm_i
                leax    sp_tab,pcr
                ldb     tkIx
                abx
                jsr     ,x
                ldu     sp_rb,pcr
                leay    ox,pcr
                ldb     #SP_KEEP
spm_o           lda     ,y+
                sta     ,u+
                decb
                bne     spm_o
                ldu     sp_rb,pcr
                andcc   #$FE
                rts
sp_tab          lbra    show            ; SP_DRAW
                lbra    sp_erase        ; SP_ERASE

sp_erase        lbsr    sp_1bit
                lbne    dme
                pshs    cc
                orcc    #$50
                jsr     TempHideMouse
                lbsr    erase
                puls    cc,pc

;----------------------------------------------------------------------
; the sprite drawn: frame sp_fr at sp_cx, sp_cy. Made off the screen first:
; the background under the new place (from the screen, or from what the
; old place covered), the sprite over it, then each screen byte written
; once: the old place's bytes the new one does not cover put back, the new
; cell written whole.
;----------------------------------------------------------------------
show            jsr     TempHideMouse   ; (the pointer off; back on top after)
                ldd     sp_cx,pcr          ; the byte column and the shift
                andb    #7
                stb     sh,pcr
                ldd     sp_cx,pcr
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     nc,pcr
                lbsr    sp_1bit
                lbne    dms
                lda     #SCR_BPR        ; columns on the screen: up to 5
                suba    nc,pcr
                cmpa    #5
                bls     sh_c
                lda     #5
sh_c            sta     ncols,pcr
                lbsr    isect           ; where the old and new cells meet
                lda     sp_cy,pcr          ; 1. the background there: nback,
                ldb     nc,pcr          ;   from the screen ...
                lbsr    scradr
                ldu     sp_rb,pcr
                leau    SP_NBACK,u
                lda     #32
                sta     rc,pcr
b1_r            ldb     ncols,pcr
                pshs    x
b1_c            lda     ,x+
                sta     32*5,u          ; (nbuf follows nback)
                sta     ,u+
                decb
                bne     b1_c
                puls    x
                leax    SCR_BPR,x
                ldb     #5
                subb    ncols,pcr
                leau    b,u
                dec     rc,pcr
                bne     b1_r
                tst     iw,pcr          ; ... and where the old cat is, what
                beq     b1_x            ;   it covered
                lbsr    meet            ; X, U
                lda     ih,pcr
                sta     rc,pcr
b1_ir           ldb     iw,pcr
                pshs    x,u
b1_ic           lda     ,x+
                sta     32*5,u
                sta     ,u+
                decb
                bne     b1_ic
                puls    x,u
                leax    5,x
                leau    5,u
                dec     rc,pcr
                bne     b1_ir
b1_x
                                        ; 2. the cat over the copy in nbuf
                lbsr    over
                pshs    cc              ; 3. the screen: the old place's
                orcc    #$50            ;   uncovered bytes put back
                tst     drawn,pcr
                beq     b3_x
                lda     oy,pcr
                sta     rr,pcr
                ldb     oc,pcr
                lbsr    scradr
                ldu     sp_rb,pcr
                leau    SP_SAVE,u
b3_r            pshs    x,u
                lda     rr,pcr          ; a row the new cell is on?
                cmpa    ir0,pcr
                blo     b3_w
                cmpa    ir1,pcr
                bhs     b3_w
                tst     iw,pcr
                beq     b3_w
                lda     ic0,pcr         ; yes: the columns before it
                suba    oc,pcr
                beq     b3_p2
b3_p1           ldb     ,u+
                stb     ,x+
                deca
                bne     b3_p1
b3_p2           lda     iw,pcr          ; the meeting skipped
                leax    a,x
                leau    a,u
                lda     oc,pcr          ; and the columns after it
                adda    cols,pcr
                suba    ic1,pcr
                beq     b3_nr
b3_p3           ldb     ,u+
                stb     ,x+
                deca
                bne     b3_p3
                bra     b3_nr
b3_w            lda     cols,pcr        ; no: the whole row
b3_wl           ldb     ,u+
                stb     ,x+
                deca
                bne     b3_wl
b3_nr           puls    x,u
                leax    SCR_BPR,x
                leau    5,u
                inc     rr,pcr
                lda     rr,pcr
                suba    oy,pcr
                cmpa    #32
                blo     b3_r
b3_x            lda     sp_cy,pcr          ; 4. the new cell written
                ldb     nc,pcr
                lbsr    scradr
                stx     sa,pcr
                ldu     sp_rb,pcr
                leau    SP_NBUF,u
                lda     #32
                sta     rc,pcr
b4_r            ldb     ncols,pcr
                pshs    x
b4_c            lda     ,u+
                sta     ,x+
                decb
                bne     b4_c
                puls    x
                leax    SCR_BPR,x
                ldb     #5
                subb    ncols,pcr
                leau    b,u
                dec     rc,pcr
                bne     b4_r
                puls    cc
                bra     keep

; keep: what the new place covers is what is kept now, and where it is
keep                        ldx     sp_rb,pcr
                leax    SP_NBACK,x
                ldu     sp_rb,pcr
                leau    SP_SAVE,u
                ldb     #32*5
b5_c            lda     ,x+
                sta     ,u+
                decb
                bne     b5_c
                ldd     sp_cx,pcr
                std     ox,pcr
                lda     sp_cy,pcr
                sta     oy,pcr
                lda     nc,pcr
                sta     oc,pcr
                lda     ncols,pcr
                sta     cols,pcr
                lda     #1
                sta     drawn,pcr
                rts

; meet: X -> in what the old place covered, U -> in the new background, where
; the cells meet (from isect)
meet            lda     ir0,pcr
                suba    oy,pcr
                ldb     #5
                mul
                addb    ic0,pcr
                adca    #0
                subb    oc,pcr
                sbca    #0
                ldx     sp_rb,pcr
                leax    SP_SAVE,x
                leax    d,x
                lda     ir0,pcr
                suba    sp_cy,pcr
                ldb     #5
                mul
                addb    ic0,pcr
                adca    #0
                subb    nc,pcr
                sbca    #0
                ldu     sp_rb,pcr
                leau    SP_NBACK,u
                leau    d,u
                rts

; over: the sprite over the copy in nbuf
over            ldy     sp_fr,pcr       ; the frame: its rows
                ldb     ,y+             ; its first row
                lda     #5
                mul
                ldx     sp_rb,pcr
                leax    SP_NBUF,x
                leax    d,x
                lda     ,y+
                sta     rc,pcr
sh_row          ldd     ,y++            ; the mask and the lines, shifted
                std     mb,pcr          ;   into 5 bytes each
                ldd     ,y++
                std     mb+2,pcr
                clr     mb+4,pcr
                ldd     ,y++
                std     kb,pcr
                ldd     ,y++
                std     kb+2,pcr
                clr     kb+4,pcr
                ldb     sh,pcr
                beq     sh_put
sh_sh           lsr     mb,pcr
                ror     mb+1,pcr
                ror     mb+2,pcr
                ror     mb+3,pcr
                ror     mb+4,pcr
                lsr     kb,pcr
                ror     kb+1,pcr
                ror     kb+2,pcr
                ror     kb+3,pcr
                ror     kb+4,pcr
                decb
                bne     sh_sh
sh_put          lbsr    sp_1bit         ; the calls' buffers: a set bit is black,
                beq     sh_1            ;   on the 1-bit screen it is white
                com     kb,pcr
                com     kb+1,pcr
                com     kb+2,pcr
                com     kb+3,pcr
                com     kb+4,pcr
sh_1            pshs    x,y
                leay    mb,pcr
                ldb     ncols,pcr
sh_col          lda     ,y              ; (S & ~M) | (M & ~K): white in
                coma                    ;   the body, black on the lines
                anda    ,x
                pshs    a
                lda     5,y             ; K
                coma
                anda    ,y+             ; M & ~K
                ora     ,s+
                sta     ,x+
                decb
                bne     sh_col
                puls    x,y
                leax    5,x
                dec     rc,pcr
                lbne    sh_row
                rts

; sp_1bit: equal on the 1-bit screen, at SCREEN; D kept
sp_1bit         pshs    d
                ldd     scrWidth
                cmpd    #SCR_WIDTH
                puls    d,pc

;----------------------------------------------------------------------
; the same by the Display Manager's calls. The new sprite where the cells
; meet goes into what the old place covered: that is put back, then the new
; cell written, and no dot is ever seen bare.
;----------------------------------------------------------------------
dms             lda     #5              ; (what is past the edge is cut there)
                sta     ncols,pcr
                lbsr    isect
                lbsr    dm_in
                lda     sp_cy,pcr
                ldb     nc,pcr
                ldx     sp_rb,pcr
                leax    SP_NBACK,x
                lbsr    dm_at
                DM      DM_READ
                ldb     #32*5
dms_c           lda     ,x+
                sta     32*5-1,x
                decb
                bne     dms_c
                tst     iw,pcr
                beq     dms_o
                lbsr    meet
                lda     ih,pcr
                sta     rc,pcr
dms_ir          ldb     iw,pcr
                pshs    x,u
dms_ic          lda     ,x+
                sta     32*5,u
                sta     ,u+
                decb
                bne     dms_ic
                puls    x,u
                leax    5,x
                leau    5,u
                dec     rc,pcr
                bne     dms_ir
dms_o           lbsr    over
                tst     iw,pcr
                beq     dms_b
                lbsr    meet
                leau    32*5,u
                lda     ih,pcr
                sta     rc,pcr
dms_jr          ldb     iw,pcr
                pshs    x,u
dms_jc          lda     ,u+
                sta     ,x+
                decb
                bne     dms_jc
                puls    x,u
                leax    5,x
                leau    5,u
                dec     rc,pcr
                bne     dms_jr
dms_b           lbsr    dm_back
                lda     sp_cy,pcr
                ldb     nc,pcr
                ldx     sp_rb,pcr
                leax    SP_NBUF,x
                lbsr    dm_at
                clrb
                DM      DM_BLIT
                lbsr    dm_out
                lbra    keep

dme             lbsr    dm_in
                lbsr    dm_back
                clr     drawn,pcr
                bra     dm_out

; what was covered put back
dm_back         tst     drawn,pcr
                beq     dmb_x
                lda     oy,pcr
                ldb     oc,pcr
                ldx     sp_rb,pcr
                leax    SP_SAVE,x
                lbsr    dm_at
                clrb
                DM      DM_BLIT
dmb_x           rts
; A = the row, B = the byte column: the calls' registers for a cell; B = 0
dm_at           sta     <r2L
                lda     #8
                mul
                std     <r3
                ldd     #5*256+32
                sta     <r1L
                stb     <r1H
                ldd     #0
                std     <r5
                rts
; the program's r1, r2, r3, r5 kept
dm_in           ldd     <r1
                std     dm_r,pcr
                ldd     <r2
                std     dm_r+2,pcr
                ldd     <r3
                std     dm_r+4,pcr
                ldd     <r5
                std     dm_r+6,pcr
                rts
dm_out          ldd     dm_r,pcr
                std     <r1
                ldd     dm_r+2,pcr
                std     <r2
                ldd     dm_r+4,pcr
                std     <r3
                ldd     dm_r+6,pcr
                std     <r5
                rts
dm_r            zmb     8

; isect: where the old cell (oy, oc, cols) and the new (cy, nc, ncols) meet:
; rows ir0..ir1-1 (ih of them), columns ic0..ic1-1 (iw; 0: they do not)
isect           clr     iw,pcr
                tst     drawn,pcr
                beq     is_x
                lda     sp_cy,pcr          ; rows: the later top, the earlier end
                ldb     oy,pcr
                pshs    b
                cmpa    ,s
                bhs     is_1
                tfr     b,a
is_1            sta     ir0,pcr
                lda     sp_cy,pcr
                cmpa    ,s+
                bls     is_2
                lda     oy,pcr
is_2            adda    #32
                sta     ir1,pcr
                suba    ir0,pcr
                bls     is_x
                sta     ih,pcr
                lda     nc,pcr          ; columns
                cmpa    oc,pcr
                bhs     is_3
                lda     oc,pcr
is_3            sta     ic0,pcr
                lda     nc,pcr
                adda    ncols,pcr
                ldb     oc,pcr
                addb    cols,pcr
                pshs    b
                cmpa    ,s+
                bls     is_4
                tfr     b,a
is_4            sta     ic1,pcr
                suba    ic0,pcr
                bls     is_x
                sta     iw,pcr
                rts
is_x            clr     iw,pcr
                rts

; scradr: A = row, B = byte column -> X = its screen address
scradr          pshs    b
                ldb     #SCR_BPR
                mul
                addb    ,s+
                adca    #0
                addd    #SCREEN
                tfr     d,x
                rts
; put back what the cat covered
erase           tst     drawn,pcr
                beq     er_x
                clr     drawn,pcr
                ldx     sa,pcr
                ldu     sp_rb,pcr
                leau    SP_SAVE,u
                lda     #32
                sta     rc,pcr
er_row          ldb     cols,pcr
                pshs    x
er_col          lda     ,u+
                sta     ,x+
                decb
                bne     er_col
                puls    x
                leax    SCR_BPR,x
                ldb     #5
                subb    cols,pcr
                leau    b,u
                dec     rc,pcr
                bne     er_row
er_x            rts

; kept in the record (SP_KEEP bytes, in this order: include/sprites.inc)
ox              fdb     0               ; SP_OX: where it was drawn
oy              fcb     0               ; SP_OY
oc              fcb     0               ;   its byte column, columns
cols            fcb     0
drawn           fcb     0               ; SP_DRAWN
sa              fdb     0               ;   its screen address
                ifne    *-ox-SP_KEEP
                error   "the sprite record and include/sprites.inc differ"
                endc
; working space
sp_rb           fdb     0               ; the record
sp_cx           fdb     0               ; the new place, the frame
sp_cy           fcb     0
sp_fr           fdb     0
sh              fcb     0
rc              fcb     0
rr              fcb     0
mb              zmb     5
kb              zmb     5
nc              fcb     0
ncols           fcb     0
ir0             fcb     0
ir1             fcb     0
ih              fcb     0
ic0             fcb     0
ic1             fcb     0
iw              fcb     0
sa2             fdb     0

                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end
