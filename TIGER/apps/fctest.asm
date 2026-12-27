; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; fctest.asm - "Far Test" (2026-12-27): far calls whose segments are pushed out
; and must come back where they were. Segment 0 calls a routine of its own,
; which far-calls segment 1; that calls a routine of the resident program (as
; the Kernal calls a program back), which maps data until older pages leave
; their frames, then far-calls segments 2 to 5; segment 5 calls into segment 2
; again, which is still waiting. Every routine adds to A. Five rounds; then
; 1024 calls between two loaded segments are timed. `res`: 0 until done, $01
; all right, $8n: step n failed (1 memory, 2 a call, 3 a wrong sum), `err` the
; error, `tim` the frames of the 1024 calls; tools/check_far.py reads them.
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

SEGS            equ     7
DATAP           equ     6
ROUNDS          equ     5
CALLS           equ     1024

far             macro
                swi3
                fcb     \1
                fdb     \2
                endm

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     32
mod_name        fcs     "Far Test"

app_start       ldd     #$4643          ; "FCT!"
                std     mark,pcr
                ldd     #$5421
                std     mark+2,pcr
                lda     #$80|SEGS       ; 2K pages; 8K ones with an MMU
                tst     mmuKind
                beq     as_c
                lda     #SEGS
as_c            jsr     VMAlloc
                lbcs    f1
                sta     hc,pcr
                sta     vmCode
                lda     #$80|DATAP
                jsr     VMAlloc
                lbcs    f1
                sta     hd,pcr
                clr     n,pcr           ; the segments, each at its page's start
                leau    segs,pcr
as_s            ldb     n,pcr
                lda     hc,pcr
                pshs    u
                jsr     VMMap
                puls    u
                lbcs    f1
                ldd     ,u++            ; its length, its code after it
                tfr     d,x
as_m            lda     ,u+
                sta     ,y+
                leax    -1,x
                bne     as_m
                ldb     n,pcr
                lda     hc,pcr
                ldx     #1
                pshs    u
                jsr     VMUnmap
                puls    u
                inc     n,pcr
                lda     n,pcr
                cmpa    #SEGS
                bne     as_s

round           lda     #40
                leax    cb,pcr
                andcc   #$FE
                far     0,0
                lbcs    f2
                cmpa    #49
                lbne    f3
                inc     rnd,pcr
                lda     rnd,pcr
                cmpa    #ROUNDS
                bne     round

                ldy     #1              ; both in memory first
                far     6,0
                lbcs    f2
                ldd     k_ticks
                std     tim,pcr
                ldy     #CALLS
                far     6,0
                lbcs    f2
                ldd     k_ticks
                subd    tim,pcr
                std     tim,pcr
                lda     hc,pcr
                jsr     VMFree
                lda     hd,pcr
                jsr     VMFree
                lda     #1
                bra     bad
f1              lda     #$81
                bra     bad
f2              lda     #$82
                bra     bad
f3              sta     sum,pcr
                lda     #$83
bad             stx     err,pcr
                sta     res,pcr
done            bra     done

; called from segment 1, as the Kernal calls a program back
cb              pshs    a,x
                clr     n,pcr
cb_l            ldb     n,pcr
                lda     hd,pcr
                jsr     VMMap
                bcs     cb_x
                lda     n,pcr
                sta     ,y
                ldb     n,pcr
                lda     hd,pcr
                ldx     #1
                jsr     VMUnmap
                inc     n,pcr
                lda     n,pcr
                cmpa    #DATAP
                bne     cb_l
                puls    a,x
                far     2,0
                adda    #1
                rts
cb_x            puls    a,x             ; (the sum comes out wrong)
                rts

segs            fdb     s0_e-s0
s0              bsr     s0_in
                adda    #1
                rts
s0_in           far     1,0
                adda    #1
                rts
s0_e            fdb     s1_e-s1
s1              jsr     ,x
                adda    #1
                rts
s1_e            fdb     s2_e-s2
s2              bsr     s2_in
                rts
s2_in           far     3,0
                adda    #1
                rts
s2_leaf         adda    #1
                rts
s2_e            fdb     s3_e-s3
s3              far     4,0
                adda    #1
                rts
s3_e            fdb     s4_e-s4
s4              far     5,0
                adda    #1
                rts
s4_e            fdb     s5_e-s5
s5              far     2,s2_leaf-s2
                adda    #1
                rts
s5_e            fdb     s6_e-s6
s6              far     2,s2_leaf-s2
                leay    -1,y
                bne     s6
                andcc   #$FE
                rts
s6_e

mark            fcb     0,0,0,0
res             fcb     0
rnd             fcb     0
err             fdb     0
tim             fdb     0
sum             fcb     0
hc              fcb     0
hd              fcb     0
n               fcb     0
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
