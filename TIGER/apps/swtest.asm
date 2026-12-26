; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; swtest.asm - "SW Test" (2026-12-26): the sliding text (apps/vmsw.asm) through
; SWOpen, SWInsert, SWRead and SWPack: 20 chunks of 256 bytes put in, read back,
; one put in the middle, packed, read back. `res` is $00 until it is done, then
; $01 (all right) or the number of the check that failed + $80;
; tools/check_sw.py reads it from a RAM dump.
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

NCH             equ     20
SW_POS          equ     3

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256+256+32
mod_name        fcs     "SW Test"

app_start       lda     #'S'
                sta     mark,pcr
                lda     #'W'
                sta     mark+1,pcr
                lda     #'T'
                sta     mark+2,pcr
                lda     #'!'
                sta     mark+3,pcr
                leax    rec,pcr
                lda     #4
                jsr     SWOpen
                lbcs    f1
                clr     n,pcr           ; 20 chunks, each filled with its number
ins_l           lbsr    fill
                leax    buf,pcr
                stx     <r0
                ldd     #256
                std     <r1
                leax    rec,pcr
                jsr     SWInsert
                lbcs    f2
                inc     n,pcr
                lda     n,pcr
                cmpa    #NCH
                bne     ins_l
                lbsr    check           ; 3: every chunk back
                tsta
                bne     fail
                lda     #$EE            ; one in the middle: at 256 x 3
                sta     n,pcr
                lbsr    fill
                ldd     #256*3
                lbsr    seek
                leax    buf,pcr
                stx     <r0
                ldd     #256
                std     <r1
                leax    rec,pcr
                jsr     SWInsert
                lbcs    f4
                leax    rec,pcr
                jsr     SWPack
                lbcs    f5
                clr     n,pcr           ; 6: the same, with $EE as chunk 3
                lda     #1
                sta     mid,pcr
                lbsr    check
                tsta
                bne     fail
                lda     #1
okk             sta     res,pcr
done            bra     done
f1              lda     #$81
                bra     okk
f2              lda     #$82
                bra     okk
f4              lda     #$84
                bra     okk
f5              lda     #$85
                bra     okk
fail            ora     #$80
                bra     okk

fill            leax    buf,pcr         ; buf = 256 x n
                ldb     #0
fl              lda     n,pcr
                sta     ,x+
                decb
                bne     fl
                rts

; position = D
seek            leax    rec+SW_POS,pcr
                clr     ,x
                std     1,x
                rts

; chunks read back: 0 if all right, else the check's number (3 or 6)
check           clr     c,pcr
ck_l            lda     c,pcr
                ldb     #0
                lbsr    seek256
                leax    buf,pcr
                stx     <r0
                ldd     #256
                std     <r1
                leax    rec,pcr
                jsr     SWRead
                bcs     ck_e
                ldd     <r1
                bne     ck_e
                lda     c,pcr           ; the number it should hold
                tst     mid,pcr
                beq     ck_v
                cmpa    #3
                blo     ck_v
                bne     ck_m
                lda     #$EE
                bra     ck_v
ck_m            deca
ck_v            leax    buf,pcr
                clrb
ck_b            cmpa    ,x+
                bne     ck_e
                decb
                bne     ck_b
                inc     c,pcr
                lda     c,pcr
                ldb     mid,pcr
                beq     ck_n
                cmpa    #NCH+1
                bra     ck_t
ck_n            cmpa    #NCH
ck_t            bne     ck_l
                lda     #0
                rts
ck_e            lda     #3
                tst     mid,pcr
                beq     ck_x
                lda     #6
ck_x            rts

; position = chunk A x 256
seek256         tfr     a,b
                clra
                exg     a,b             ; D = A x 256
                bra     seek

mark            fcb     0,0,0,0
res             fcb     0
n               fcb     0
c               fcb     0
mid             fcb     0
buf             zmb     256
rec             zmb     9+3*4

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
