; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; lftest.asm - "Free Test" (2026-12-27): 16K of linear memory (2K pages) asked
; for, written, read back and freed, eight times over. On a stock 64K with a
; 24K swap file that only works if every page's quarter of a swap slot is given
; back, when it is read back in and by VMFree. `res` is $00 until it is done,
; then $01 (all right) or $80 + the step that failed (1 asking, 2 writing, 3
; reading, 4 a wrong byte), `rnd` the rounds done, `err` the error;
; tools/check_vmfree.py reads them from a RAM dump.
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

KB              equ     16
ROUNDS          equ     8

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     32
mod_name        fcs     "Free Test"

app_start       ldd     #$4C46          ; "LFT!"
                std     mark,pcr
                ldd     #$5421
                std     mark+2,pcr
round           ldd     #KB
                lbsr    lm_alloc
                bcs     f1
                sta     h,pcr
                leau    cur,pcr
                ldx     #0
                lbsr    lm_open
                ldx     #0              ; written: each byte its position's
w_l             tfr     x,d             ;   two bytes and the round, EORed
                pshs    a
                eorb    ,s+
                eorb    rnd,pcr
                tfr     b,a
                clrb
                leau    cur,pcr
                pshs    x
                lbsr    lm_st
                bcs     f2
                puls    x
                leax    1,x
                cmpx    #KB*1024
                bne     w_l
                ldx     #0              ; read back
r_l             clrb
                leau    cur,pcr
                pshs    x
                lbsr    lm_ld
                bcs     f3
                puls    x
                pshs    a
                tfr     x,d
                pshs    a
                eorb    ,s+
                eorb    rnd,pcr
                cmpb    ,s+
                bne     f4
                leax    1,x
                cmpx    #KB*1024
                bne     r_l
                leau    cur,pcr
                lbsr    lm_drop
                lda     h,pcr
                jsr     VMFree
                inc     rnd,pcr
                lda     rnd,pcr
                cmpa    #ROUNDS
                lbne    round
                lda     #1
                bra     bad
f1              lda     #$81
                bra     bad
f2              lda     #$82
                bra     bad
f3              lda     #$83
                bra     bad
f4              lda     #$84
bad             stx     err,pcr
                sta     res,pcr
done            bra     done

mark            fcb     0,0,0,0
res             fcb     0
rnd             fcb     0
err             fdb     0
h               fcb     0
                include "linmem.asm"
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
cur             equ     mod_end         ; the cursor
