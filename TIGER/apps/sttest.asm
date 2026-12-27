; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; sttest.asm - "Stream Test" (2026-12-27): the stream registers (VGetByte,
; VPutByte, VRead, VWrite, VFlush; the module "VM Streams", apps/vmstream.asm)
; on a handle of 4 pages, frames taken as the pages are mapped: 512 bytes by
; VPutByte from $3F00 (across a page), 33 blocks of 256 by VWrite (across the
; next), then all of it back by VGetByte and VRead. `res` is $00 until it is
; done, then $01 (all right) or $80 + the step that failed, `bad` the wrong
; bytes; tools/check_stream.py reads them from a RAM dump (a MOOH: the pages
; are blocks, no swap needed).
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256+32
mod_name        fcs     "Stream Test"

app_start       lda     #'S'
                sta     mark,pcr
                lda     #'T'
                sta     mark+1,pcr
                lda     #'R'
                sta     mark+2,pcr
                lda     #'M'
                sta     mark+3,pcr
                clr     bad,pcr
                clr     bad+1,pcr
                lda     #4
                jsr     VMAlloc
                lbcs    f1
                sta     sh,pcr
                lbsr    streams
                lbcs    f2
                ldd     bad,pcr
                lbne    f3
                lda     #1
okk             sta     res,pcr
done            bra     done
f1              lda     #$81
                bra     okk
f2              stx     err,pcr
                lda     #$82
                bra     okk
f3              lda     #$83
                bra     okk

; buf = the 256 bytes of a block: each the position's low byte EOR its middle
; byte (D = where the block starts)
st_fill         leax    buf,pcr
                ldu     #256
sf_l            pshs    d
                eorb    ,s
                stb     ,x+
                puls    d
                addd    #1
                leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     sf_l
                rts

streams         lda     sh,pcr
                sta     <v0H
                sta     <v1H
                clr     <v0P
                clr     <v1P
                ldd     #$3F00
                std     <v0P+1
                std     <v1P+1
                ldu     #512
sp_l            lda     <v0P+2
                eora    <v0P+1
                ldx     #v0
                jsr     VPutByte
                lbcs    st_x
                leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     sp_l
                lda     #33
                sta     p,pcr
sw_l            ldd     <v0P+1          ; a block for here
                lbsr    st_fill
                leax    buf,pcr
                stx     <r0
                ldd     #256
                std     <r1
                ldx     #v0
                jsr     VWrite
                bcs     st_x
                dec     p,pcr
                bne     sw_l
                ldx     #v0
                jsr     VFlush
                ldu     #512            ; back, through v1
sg_l            lda     <v1P+2
                eora    <v1P+1
                pshs    a
                ldx     #v1
                jsr     VGetByte
                bcs     st_e
                cmpa    ,s+
                beq     sg_ok
                lbsr    st_bad
sg_ok           leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     sg_l
                lda     #33
                sta     p,pcr
sr_l            leax    buf,pcr
                stx     <r0
                ldd     #256
                std     <r1
                ldd     <v1P+1          ; (where this block starts)
                pshs    d
                ldx     #v1
                jsr     VRead
                puls    d
                bcs     st_x
                leax    buf,pcr         ; check it
                ldu     #256
sr_c            pshs    d
                eorb    ,s
                cmpb    ,x+
                beq     sr_ok
                lbsr    st_bad
sr_ok           puls    d
                addd    #1
                leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     sr_c
                dec     p,pcr
                bne     sr_l
                ldx     #v1
                jsr     VFlush
                andcc   #$FE
st_x            rts
st_e            leas    1,s
                orcc    #1
                rts
st_bad          pshs    d
                ldd     bad,pcr
                addd    #1
                std     bad,pcr
                puls    d,pc
mark            fcb     0,0,0,0
res             fcb     0
sh              fcb     0
p               fcb     0
bad             fdb     0
err             fdb     0               ; the error (X) of a call that failed
stp             fcb     0               ; where in the test
buf             zmb     256

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
