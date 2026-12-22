; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; bench_map.asm (2026-12-22: the baseline for the software MMU's costs):
; copy loops and the page lookups' hit paths, timed by tools/bench_map.py
; in the cycle-counting 6809 simulator. The stack copy reads and writes
; whole 7-byte blocks: a length that is not a multiple of 7 needs a tail.
;----------------------------------------------------------------------
        org $0400
SRC     equ $2000
DST     equ $4000
; --- A: plain LDD/STD copy loop, 8K
copy_plain
        ldx #SRC
        ldy #DST
cp1     ldd ,x++
        std ,y++
        cmpx #SRC+$2000
        blo cp1
        rts
; --- A2: unrolled x8 (16 bytes a pass)
copy_unr
        ldx #SRC
        ldy #DST
cu1     ldd ,x++
        std ,y++
        ldd ,x++
        std ,y++
        ldd ,x++
        std ,y++
        ldd ,x++
        std ,y++
        ldd ,x++
        std ,y++
        ldd ,x++
        std ,y++
        ldd ,x++
        std ,y++
        ldd ,x++
        std ,y++
        cmpx #SRC+$2000
        blo cu1
        rts
; --- B: stack copy, 7 bytes a block, source read back to front (U), dest by PSHS
copy_stack
        sts sv_s
        ldu #SRC+$2000-7
        lds #DST+$2000
cs1     pulu a,b,dp,x,y
        pshs a,b,dp,x,y
        leau -14,u
        cmpu #SRC-7
        bhi cs1
        lds sv_s
        rts
; --- B2: stack copy unrolled x4
copy_stack4
        sts sv_s
        ldu #SRC+$2000-7
        lds #DST+$2000
cs4     pulu a,b,dp,x,y
        pshs a,b,dp,x,y
        leau -14,u
        pulu a,b,dp,x,y
        pshs a,b,dp,x,y
        leau -14,u
        pulu a,b,dp,x,y
        pshs a,b,dp,x,y
        leau -14,u
        pulu a,b,dp,x,y
        pshs a,b,dp,x,y
        leau -14,u
        cmpu #SRC-7
        bhi cs4
        lds sv_s
        rts
sv_s    fdb 0
; --- C: LMPtr hit path, direct mapped, 4 frames; cursor lm_hi/lm_lo in direct page
        org $0100
lm_hi   rmb 1
lm_lo   rmb 2
        org $0600
lm_tab  rmb 32        ; entries 8 bytes apart: hi, tag lo word, frame base word
lmptr   lda <lm_lo     ; frame index from bits 12-11 -> *8
        anda #$18
        ldx #lm_tab
        leax a,x
        ldd <lm_lo
        anda #$F8
        clrb
        cmpd 1,x
        bne lm_miss
        lda <lm_hi
        cmpa ,x
        bne lm_miss
        ldd <lm_lo
        anda #7               ; D = offset in the frame (2K)
        pshs d
        addd 3,x
        tfr d,y               ; Y = address
        ldd #2048
        subd ,s++             ; D = run left
        tfr y,x
        rts
lm_miss rts
; --- C2: FP_LD one-entry cache hit path
        org $0110
fp_hi   rmb 1
fp_lo   rmb 2
fp_thi  rmb 1
fp_tag  rmb 2
fp_base rmb 2
        org $0700
fp_ld   ldd <fp_lo
        anda #$F8
        clrb
        cmpd <fp_tag
        bne fp_miss
        lda <fp_hi
        cmpa <fp_thi
        bne fp_miss
        ldd <fp_lo
        anda #7
        addd <fp_base
        tfr d,x
        lda ,x
        rts
fp_miss rts
