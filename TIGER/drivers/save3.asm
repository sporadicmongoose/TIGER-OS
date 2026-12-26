; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; save3.asm - "GIME Save" (2026-12-26: split from "GIME Video",
; drivers/video3.asm, so GIME Video is small enough to load beside a
; program and the Display Manager): DvSave and DvRestore for a GIME
; screen. Video (drivers/video.asm) loads it for one of those calls, while
; GIME Video is loaded, and lets it go after. Its exports, for Video:
;   0 dv_save   DvSave, as below
;   1 dv_rest   DvRestore, as below
;   2 s_link    X = GIME Video's g_full (its export 0, where md_load put
;               it): the addresses of the GIME Video routines and
;               variables used here (p_*), found from their places in
;               GIME Video (build/coco2/gvsyms.inc, from its listing)
; GIME Video's variables are reached through those addresses ([p_x,pcr]:
; the same size as GIME Video's own x,pcr).
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "gvsyms.inc"

ROWMAX          equ     164             ; a row's buffer (as GIME Video's)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     s_exports
                fdb     0
mod_name        fcs     "GIME Save"
s_exports       fdb     dv_save,dv_rest,s_link

; s_link: X = GIME Video's g_full -> every p_* its address (every register
; kept)
s_link          pshs    d,x,y,u
                tfr     x,d
                subd    #g_full
                tfr     d,x             ; X = GIME Video's start
                leay    s_off,pcr
                leau    p_tab,pcr
                ldb     #S_N
sl_l            pshs    b
                tfr     x,d
                addd    ,y++
                std     ,u++
                puls    b
                decb
                bne     sl_l
                puls    d,x,y,u,pc
; a refused call (no GIME screen): GIME Video's own way out
sv_bad          jmp     [p_db_bad,pcr]

;----------------------------------------------------------------------
; DvSave: the rectangle r2-r5 (dots, as DvBlit's; x taken back to a whole
; screen byte) packed into X: a buffer of Y bytes in base memory, or with
; A's bit 7 set the VM handle X (from its start; Y the room in it).
; D = the bytes it takes; carry set if they are more than Y (X =
; INSUFF_SPACE; D still the whole size, for a second try) or a VM write
; failed (X = its error). The caller's r0-r5 and v1 are kept.
;
; The packing, in the screen's own bytes (any mode): 2 bytes the whole
; length, then the rectangle as screen bytes and lines (the first byte in a
; line, bytes a line, the first line, lines: 1 byte each), then each line:
;   $FF                 the same as the line above
;   or items until the line is full:
;     $00-$7F n         n + 1 bytes as they are, after it
;     $80-$FE n         n - $80 + 2 copies (2-128) of the byte after it
; A line of one colour costs 2 bytes; a line the same as the one above, 1.
dv_save         pshs    d,x,y,u
                lda     win3
                sta     [p_v_win,pcr]
                jsr     [p_v_on,pcr]
                lbcs    sv_bad
                clr     [p_v_vm,pcr]
                clr     v_serr,pcr
                lda     ,s
                bpl     dsv_b
                inc     [p_v_vm,pcr]
                ldb     3,s
                stb     [p_v_vh,pcr]
dsv_b           sty     v_room,pcr
                stx     v_outp,pcr
                ldd     #0
                std     v_used,pcr
                std     v_vpos,pcr
                clr     v_obn,pcr
                clr     [p_v_fmt,pcr]
                jsr     [p_d_geom,pcr]
                bcc     dsv_g
                lbsr    v_none0         ; (nothing on the screen: an empty one)
dsv_g           tst     [p_v_vm,pcr]
                beq     dsv_h
                jsr     [p_v_vin,pcr]
dsv_h           clra                    ; the length, written at the end
                lbsr    v_put
                lbsr    v_put
                lda     [p_v_xb,pcr]
                lbsr    v_put
                lda     [p_v_n,pcr]
                lbsr    v_put
                lda     [p_v_y,pcr]
                lbsr    v_put
                lda     [p_v_h,pcr]
                lbsr    v_put
                tsta
                beq     dsv_e
                lda     #1
                sta     v_frst,pcr
dsv_r           jsr     [p_d_off,pcr]   ; a line from the screen
                leau    [p_v_row,pcr]
                lda     #1
                sta     [p_v_dir,pcr]
                jsr     [p_v_io,pcr]
                tst     v_frst,pcr
                bne     dsv_c
                leax    [p_v_row,pcr]   ; the same as the one above?
                leay    v_prv,pcr
                ldb     [p_v_n,pcr]
dsv_m           lda     ,x+
                cmpa    ,y+
                bne     dsv_c
                decb
                bne     dsv_m
                lda     #$FF
                lbsr    v_put
                bra     dsv_n
dsv_c           clr     v_frst,pcr
                lbsr    v_code
                leax    [p_v_row,pcr]   ; kept, for the next
                leay    v_prv,pcr
                ldb     [p_v_n,pcr]
dsv_k           lda     ,x+
                sta     ,y+
                decb
                bne     dsv_k
dsv_n           inc     [p_v_y,pcr]
                dec     [p_v_h,pcr]
                bne     dsv_r
                jsr     [p_v_unmap,pcr]
dsv_e           ldd     v_used,pcr      ; the length, at the start
                tst     [p_v_vm,pcr]
                beq     dsv_bm
                lbsr    v_oflush
                ldd     v_used,pcr
                cmpd    v_room,pcr
                bhi     dsv_v
                std     [p_v_vbuf,pcr]
                ldd     #0
                std     v_vpos,pcr
                lda     #2
                sta     v_obn,pcr
                lbsr    v_oflush
dsv_v           jsr     [p_v_vout,pcr]
                bra     dsv_x
dsv_bm          cmpd    v_room,pcr
                bhi     dsv_x
                ldx     2,s
                std     ,x
dsv_x           ldd     v_used,pcr
                std     ,s
                tst     v_serr,pcr
                bne     dsv_er
                cmpd    v_room,pcr
                bhi     dsv_ov
                puls    d,x,y,u
                andcc   #$FE
                rts
dsv_ov          ldx     #INSUFF_SPACE
                stx     2,s
                puls    d,x,y,u
                orcc    #$01
                rts
dsv_er          ldx     v_serx,pcr
                stx     2,s
                puls    d,x,y,u
                orcc    #$01
                rts
; v_none0: an empty rectangle (nothing of it on the screen)
v_none0         clr     [p_v_xb,pcr]
                clr     [p_v_n,pcr]
                clr     [p_v_y,pcr]
                clr     [p_v_h,pcr]
                rts

; v_code: v_row's v_n bytes as items
v_code          leax    [p_v_row,pcr]
                ldb     [p_v_n,pcr]
                abx
                stx     v_end,pcr
                leax    [p_v_row,pcr]
vc_n            cmpx    v_end,pcr
                bhs     vcd_x
                lda     ,x              ; a run here: how long?
                leay    1,x
                ldb     #1
vcd_r           cmpy    v_end,pcr
                bhs     vcd_rx
                cmpa    ,y
                bne     vcd_rx
                cmpb    #128
                bhs     vcd_rx
                incb
                leay    1,y
                bra     vcd_r
vcd_rx          cmpb    #3
                blo     vcd_lit
                pshs    a               ; 3 or more: a run
                tfr     b,a
                adda    #$80-2
                bsr     v_put
                puls    a
                bsr     v_put
                tfr     y,x
                bra     vc_n
vcd_lit         stx     v_lst,pcr       ; else bytes as they are, up to a run
                clrb                    ;   of 3 (or 128 of them)
                tfr     x,y
vcl_l           cmpy    v_end,pcr
                bhs     vcl_x
                cmpb    #128
                bhs     vcl_x
                leau    2,y
                cmpu    v_end,pcr
                bhs     vcl_t
                lda     ,y
                cmpa    1,y
                bne     vcl_t
                cmpa    2,y
                beq     vcl_x
vcl_t           incb
                leay    1,y
                bra     vcl_l
vcl_x           tfr     b,a
                deca
                bsr     v_put
                ldx     v_lst,pcr
vcl_p           lda     ,x+
                bsr     v_put
                decb
                bne     vcl_p
                bra     vc_n
vcd_x           rts

; v_put: A, the packed data's next byte (counted; written while there is
; room); every register kept
v_put           pshs    d,x
                ldd     v_used,pcr
                addd    #1
                std     v_used,pcr
                cmpd    v_room,pcr
                bhi     vpt_x
                tst     [p_v_vm,pcr]
                bne     vpt_v
                ldx     v_outp,pcr
                lda     ,s
                sta     ,x+
                stx     v_outp,pcr
                bra     vpt_x
vpt_v           ldb     v_obn,pcr       ; VM: 128 at a time
                leax    [p_v_vbuf,pcr]
                abx
                lda     ,s
                sta     ,x
                incb
                stb     v_obn,pcr
                cmpb    #128
                blo     vpt_x
                bsr     v_oflush
vpt_x           puls    d,x,pc
; v_oflush: v_vbuf's v_obn bytes to the handle at v_vpos
v_oflush        pshs    d,x,y,u
                ldb     v_obn,pcr
                beq     vof_x
                clra
                std     <r1
                leax    [p_v_vbuf,pcr]
                stx     <r0
                lda     [p_v_vh,pcr]
                sta     <v1H
                clr     <v1P
                ldd     v_vpos,pcr
                std     <v1P+1
                ldx     #v1
                jsr     VWrite
                bcc     vof_k
                stx     v_serx,pcr
                lda     #1
                sta     v_serr,pcr
vof_k           ldd     v_vpos,pcr
                addb    v_obn,pcr
                adca    #0
                std     v_vpos,pcr
                clr     v_obn,pcr
vof_x           puls    d,x,y,u,pc

;----------------------------------------------------------------------
; DvRestore: packed data from DvSave put back: X its address in base
; memory, or with A's bit 7 set the VM handle X; r2-r5 the rectangle it
; was saved from. Carry set: X = INV_PARAM (not that rectangle, or not
; packed data), or a VM read's error. The caller's r0-r5 and v1 are kept.
dv_rest         pshs    d,x,y,u
                lda     win3
                sta     [p_v_win,pcr]
                jsr     [p_v_on,pcr]
                lbcs    sv_bad
                clr     [p_v_vm,pcr]
                lda     ,s
                bpl     drs_b
                inc     [p_v_vm,pcr]
                ldb     3,s
                stb     [p_v_vh,pcr]
drs_b           stx     v_inp,pcr
                ldd     #0
                std     v_vpos,pcr
                clr     v_ibn,pcr
                clr     v_ibi,pcr
                ldd     #2
                std     v_rem,pcr
                clr     [p_v_fmt,pcr]
                jsr     [p_d_geom,pcr]
                bcc     drs_g
                lbsr    v_none0
drs_g           tst     [p_v_vm,pcr]
                beq     drs_h
                jsr     [p_v_vin,pcr]
drs_h           lbsr    v_get           ; the length
                lbcs    drs_e
                sta     v_t,pcr
                lbsr    v_get
                lbcs    drs_e
                tfr     a,b
                lda     v_t,pcr
                subd    #6
                lbcs    drs_bad
                addd    #4
                std     v_rem,pcr
                lbsr    v_get           ; the rectangle: the same?
                lbcs    drs_e
                cmpa    [p_v_xb,pcr]
                lbne    drs_bad
                lbsr    v_get
                lbcs    drs_e
                cmpa    [p_v_n,pcr]
                lbne    drs_bad
                lbsr    v_get
                lbcs    drs_e
                cmpa    [p_v_y,pcr]
                lbne    drs_bad
                lbsr    v_get
                lbcs    drs_e
                cmpa    [p_v_h,pcr]
                lbne    drs_bad
                tsta
                lbeq    drs_x
drs_r           lbsr    v_get           ; a line
                lbcs    drs_e
                cmpa    #$FF
                beq     drs_p           ; (the same: v_row as it is)
                leay    [p_v_row,pcr]
                ldb     [p_v_n,pcr]
                stb     [p_v_k,pcr]
                bra     drs_i1
drs_i           lbsr    v_get
                lbcs    drs_e
drs_i1          tsta
                bmi     drs_run
                inca                    ; bytes as they are
                sta     [p_v_k2,pcr]
drs_l           lbsr    v_get
                lbcs    drs_e
                tst     [p_v_k,pcr]
                lbeq    drs_bad
                sta     ,y+
                dec     [p_v_k,pcr]
                dec     [p_v_k2,pcr]
                bne     drs_l
                bra     drs_c
drs_run         suba    #$80-2          ; a run
                sta     [p_v_k2,pcr]
                lbsr    v_get
                lbcs    drs_e
drs_rl          tst     [p_v_k,pcr]
                lbeq    drs_bad
                sta     ,y+
                dec     [p_v_k,pcr]
                dec     [p_v_k2,pcr]
                bne     drs_rl
drs_c           tst     [p_v_k,pcr]
                bne     drs_i
drs_p           jsr     [p_d_off,pcr]   ; the line to the screen
                leau    [p_v_row,pcr]
                clr     [p_v_dir,pcr]
                jsr     [p_v_io,pcr]
                inc     [p_v_y,pcr]
                dec     [p_v_h,pcr]
                lbne    drs_r
drs_x           jsr     [p_v_unmap,pcr]
                jsr     [p_v_vout,pcr]
                puls    d,x,y,u
                andcc   #$FE
                rts
drs_bad         ldx     #INV_PARAM
drs_e           stx     2,s
                jsr     [p_v_unmap,pcr]
                jsr     [p_v_vout,pcr]
                puls    d,x,y,u
                orcc    #$01
                rts

; v_get: A = the packed data's next byte (B, X, Y, U kept). Carry set: X =
; the error (a VM read's; INV_PARAM past the data's end)
v_get           tst     [p_v_vm,pcr]
                bne     vgt_v
                pshs    x
                ldx     v_inp,pcr
                lda     ,x+
                stx     v_inp,pcr
                puls    x
                andcc   #$FE
                rts
vgt_v           pshs    b,x,y,u
                ldb     v_ibi,pcr
                cmpb    v_ibn,pcr
                blo     vgt_h
                ldd     v_rem,pcr       ; read more: 128, or what is left
                beq     vgt_end
                cmpd    #128
                bls     vgt_n
                ldd     #128
vgt_n           stb     v_ibn,pcr
                std     <r1
                leax    [p_v_vbuf,pcr]
                stx     <r0
                lda     [p_v_vh,pcr]
                sta     <v1H
                clr     <v1P
                ldd     v_vpos,pcr
                std     <v1P+1
                ldx     #v1
                jsr     VRead
                bcs     vgt_e
                ldd     v_vpos,pcr
                addb    v_ibn,pcr
                adca    #0
                std     v_vpos,pcr
                ldd     v_rem,pcr
                subb    v_ibn,pcr
                sbca    #0
                std     v_rem,pcr
                clr     v_ibi,pcr
                clrb
vgt_h           leax    [p_v_vbuf,pcr]
                lda     b,x
                incb
                stb     v_ibi,pcr
                puls    b,x,y,u
                andcc   #$FE
                rts
vgt_end         ldx     #INV_PARAM
vgt_e           stx     1,s             ; (X: the error)
                puls    b,x,y,u
                orcc    #$01
                rts

;----------------------------------------------------------------------
; where GIME Video's routines and variables are (S_N of them): from its
; start (s_off), and as s_link found them (p_tab)
s_off
                fdb     d_geom
                fdb     d_off
                fdb     db_bad
                fdb     v_dir
                fdb     v_fmt
                fdb     v_h
                fdb     v_io
                fdb     v_k
                fdb     v_k2
                fdb     v_n
                fdb     v_on
                fdb     v_row
                fdb     v_unmap
                fdb     v_vbuf
                fdb     v_vh
                fdb     v_vin
                fdb     v_vm
                fdb     v_vout
                fdb     v_win
                fdb     v_xb
                fdb     v_y
S_N             equ     (*-s_off)/2
p_tab
p_d_geom        fdb     0
p_d_off         fdb     0
p_db_bad        fdb     0
p_v_dir         fdb     0
p_v_fmt         fdb     0
p_v_h           fdb     0
p_v_io          fdb     0
p_v_k           fdb     0
p_v_k2          fdb     0
p_v_n           fdb     0
p_v_on          fdb     0
p_v_row         fdb     0
p_v_unmap       fdb     0
p_v_vbuf        fdb     0
p_v_vh          fdb     0
p_v_vin         fdb     0
p_v_vm          fdb     0
p_v_vout        fdb     0
p_v_win         fdb     0
p_v_xb          fdb     0
p_v_y           fdb     0
v_room          fdb     0               ; DvSave: the room, the bytes so far,
v_used          fdb     0
v_outp          fdb     0               ;   where (base memory)
v_vpos          fdb     0               ; a VM handle's place
v_obn           fcb     0               ; bytes in v_vbuf to write
v_serr          fcb     0               ; a VM write failed (v_serx: why)
v_serx          fdb     0
v_end           fdb     0
v_lst           fdb     0
v_frst          fcb     0
v_inp           fdb     0               ; DvRestore: where (base memory)
v_ibn           fcb     0               ;   v_vbuf's bytes read, used
v_ibi           fcb     0
v_rem           fdb     0               ;   the data's bytes left in VM
v_t             fcb     0
v_prv           zmb     ROWMAX          ; the line above (DvSave)
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
