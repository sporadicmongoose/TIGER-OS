; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; linmem.asm - linear memory (2026-12-22): a byte of a VM handle named by
; its 24-bit position, on the VM Manager's VMAllocW/VMMapW. A program
; includes this file and it runs on every machine (docs/linear-memory.md). Position-independent, no variables of its
; own: the state is in cursors the program owns.
;
; A cursor (LC_SIZE bytes, the program's): the handle, the page it has
; mapped, where that page is, whether it was written, and a second cursor
; whose page may be let go when there is no frame for this one.
;
; A position is B:X (B = bits 16-23, X = bits 0-15). Its page is 2K (a
; stock 64K has no room for 8K ones beside a swap file): 8191 pages at most,
; positions $000000-$3FEFFF (2026-12-26: a handle over 128K is a big
; handle, in the part of a swap file past its pool).
;
; lm_alloc: D = K bytes (1-16382) -> A = a handle
; lm_open:  U = a cursor, A = the handle, X = another cursor or 0
; lm_ptr:   U = cursor, B:X = position, A = 0 to read / 1 to write
;           -> X = the address, D = the bytes from there to the page's end
;           The address is good until the next lm_ call on this cursor or
;           its other one, or another VM call.
; lm_ld:    U, B:X -> A = the byte        lm_st:  U, B:X, A = the byte
; lm_ldw:   U, B:X -> D = the word        lm_stw: U, B:X, Y = the word
; LM_HIT m: (macro) lm_ld in line when the page is mapped; see below.
; lm_ldw and lm_stw take a short way on a mapped page, 67 and 71 cycles.
; lm_read:  U, B:X = from, Y = to (memory), lm_n = how many (on the stack:
;           see below)                    lm_write: the other way
;           pshs the count (2 bytes), then lbsr; the caller drops it.
; lm_drop:  U: the cursor's page let go (before VMFree on its handle)
;
; Carry set, X = the error: INV_RECORD (past the handle), VMMapW's and
; VMAllocW's. Y and U are kept. As with the VM calls, r0-r4 may change.
; Do not map the same handle's pages with VMMap, the stream registers or
; the windows while a cursor holds one.
;----------------------------------------------------------------------
LC_H            equ     0
LC_PG           equ     1               ; the page mapped, $FF none
LC_PH           equ     2               ; its positions' bits 16-23 ($FF none)
LC_PM           equ     3               ;   and bits 8-15 of its first
LC_BASE         equ     4               ; where it is
LC_W            equ     6               ; written since mapped
LC_OTH          equ     7
LC_SIZE         equ     9

; (2026-12-23) a byte of the page mapped, without the call: LM_HIT miss
; reads the byte at B:X (cursor U) into A, 41 cycles. B and X are NOT kept.
; If the page isn't mapped it branches to miss with B:X as they were; there,
; lbsr lm_ld (it maps the page) and go back.
LM_HIT          macro
                cmpb    LC_PH,u
                bne     \1
                tfr     x,d
                suba    LC_PM,u
                cmpa    #$08
                blo     *+6             ; (over the next two, 2 bytes each)
                ldb     LC_PH,u
                bra     \1
                addd    LC_BASE,u
                tfr     d,x
                lda     ,x
                endm

lm_alloc        cmpd    #16382
                bhi     lma_bad
                addd    #1              ; pages = (K + 1) / 2
                lsra
                rorb
                tfr     d,x
                jmp     VMAllocW        ; (0 pages: it refuses)
lma_bad         ldx     #INSUFF_SPACE
                orcc    #CC_C
                rts

lm_open         sta     LC_H,u
                lda     #$FF
                sta     LC_PG,u
                sta     LC_PH,u
                clr     LC_W,u
                stx     LC_OTH,u
                andcc   #~CC_C
                rts

;----------------------------------------------------------------------
lm_ptr          pshs    d,x             ; mode 0, high 1, position 2
                cmpb    LC_PH,u         ; the page mapped already?
                bne     lmp_map
                ldd     2,s
                suba    LC_PM,u         ; D = the offset, if under $0800
                cmpa    #$08
                blo     lmp_here
lmp_map         lda     2,s             ; the page: bits 11-23
                lsra
                lsra
                lsra
                pshs    a
                ldb     2,s
                lda     #32
                mul
                orb     ,s+
                lbsr    lm_map
                bcs     lmp_err
                ldd     2,s
                anda    #$07
lmp_here        pshs    d               ; the offset
                lda     2,s             ; (written: kept until it is let go)
                ora     LC_W,u
                sta     LC_W,u
                ldd     ,s
                addd    LC_BASE,u
                tfr     d,x             ; X = the address
                ldd     #$0800
                subd    ,s++            ; D = left in the page
                leas    4,s
                andcc   #~CC_C
                rts
lmp_err         leas    4,s             ; (X = the error)
                orcc    #CC_C
                rts
; D = the page wanted, U = the cursor: its old page let go, the new one
; mapped. No frame for it: the other cursor's page goes and it is tried
; again (a stock 64K Color Computer 2 has room for about one frame).
lm_map          pshs    d,y,u
                bsr     lm_drop
                bsr     lm_map1
                bcc     lmm_x
                cmpx    #INSUFF_SPACE
                bne     lmm_no
                ldx     LC_OTH,u
                beq     lmm_full
                lda     LC_PG,x
                cmpa    #$FF
                beq     lmm_full
                pshs    u
                tfr     x,u
                bsr     lm_drop
                puls    u
                bsr     lm_map1
                bcc     lmm_x
lmm_no          orcc    #CC_C
                puls    d,y,u,pc
lmm_full        ldx     #INSUFF_SPACE
                orcc    #CC_C
                puls    d,y,u,pc
lmm_x           puls    d,y,u,pc

; map page 2,s (lm_map's D) for cursor U
lm_map1         lda     LC_H,u
                ldx     2,s
                pshs    u
                jsr     VMMapW          ; Y = where
                puls    u
                bcs     lm1_x
                sty     LC_BASE,u
                clr     LC_PG,u         ; (mapped; the page itself is PH, PM)
                lda     3,s
                lsla
                lsla
                lsla
                sta     LC_PM,u
                ldd     2,s
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                stb     LC_PH,u
                clr     LC_W,u
                andcc   #~CC_C
lm1_x           rts

; the cursor's page let go. Its other cursor on the same page keeps it
; mapped, and takes over that it was written.
lm_drop         pshs    d,x,y,u
                lda     LC_PG,u
                cmpa    #$FF
                beq     lmd_x
                ldx     LC_OTH,u
                beq     lmd_un
                lda     LC_PG,x
                cmpa    #$FF
                beq     lmd_un
                ldd     LC_PH,u         ; the same page: PH and PM
                cmpd    LC_PH,x
                bne     lmd_un
                lda     LC_H,u
                cmpa    LC_H,x
                bne     lmd_un
                lda     LC_W,u
                ora     LC_W,x
                sta     LC_W,x
                bra     lmd_no
lmd_un          ldb     LC_W,u
                clra
                tfr     d,y             ; Y = 0 unchanged, else changed
                ldb     LC_PM,u         ; the page: PH x 32 + PM / 8
                lsrb
                lsrb
                lsrb
                pshs    b
                ldb     LC_PH,u
                lda     #32
                mul
                orb     ,s+
                tfr     d,x
                lda     LC_H,u
                jsr     VMUnmapW
                ldu     6,s
lmd_no          lda     #$FF
                sta     LC_PG,u
                sta     LC_PH,u
                clr     LC_W,u
lmd_x           andcc   #~CC_C
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; one byte, one word. A byte of the page mapped takes a short way (a
; Z-machine or a BASIC reads bytes all the time).
lm_ld           cmpb    LC_PH,u
                bne     lml_s
                pshs    b,x
                tfr     x,d
                suba    LC_PM,u
                cmpa    #$08
                bhs     lml_far
                addd    LC_BASE,u
                tfr     d,x
                lda     ,x
                andcc   #~CC_C
                puls    b,x,pc
lml_far         puls    b,x
lml_s           pshs    b,x             ; the page to be mapped
                clra
                lbsr    lm_ptr
                bcs     lml_e
                lda     ,x
                andcc   #~CC_C
                puls    b,x,pc
lml_e           puls    b
                leas    2,s             ; (X = the error)
                rts

lm_st           cmpb    LC_PH,u
                bne     lms_s
                pshs    d,x             ; A 0, B 1, X 2
                tfr     x,d
                suba    LC_PM,u
                cmpa    #$08
                bhs     lms_far
                addd    LC_BASE,u
                tfr     d,x
                lda     #1
                sta     LC_W,u
                lda     ,s
                sta     ,x
                andcc   #~CC_C
                puls    d,x,pc
lms_far         puls    d,x
lms_s           pshs    d,x
                lda     #1
                lbsr    lm_ptr
                bcs     lms_e
                lda     ,s
                sta     ,x
                andcc   #~CC_C
                puls    d,x,pc
lms_e           puls    d
                leas    2,s
                rts

; a word may straddle two pages: then a byte at a time
lm_ldw          cmpb    LC_PH,u         ; (2026-12-23: the short way too, but
                bne     lmlw_0          ;   not in a page's last 256 bytes,
                pshs    b,x             ;   where a word may straddle)
                tfr     x,d
                suba    LC_PM,u
                cmpa    #$07
                bhs     lmlw_far
                addd    LC_BASE,u
                tfr     d,x
                ldd     ,x
                andcc   #~CC_C
                leas    1,s
                puls    x,pc
lmlw_far        puls    b,x
lmlw_0          pshs    b,x             ; high 0, position 1
                clra
                lbsr    lm_ptr
                bcs     lmlw_e
                cmpd    #2
                blo     lmlw_s
                ldd     ,x
                andcc   #~CC_C
                leas    1,s             ; (D is the word: B not pulled)
                puls    x,pc
lmlw_s          ldb     ,s
                ldx     1,s
                lbsr    lm_ld
                bcs     lmlw_e
                pshs    a
                ldb     1,s
                ldx     2,s
                leax    1,x
                bne     lmlw_1
                incb
lmlw_1          lbsr    lm_ld
                bcs     lmlw_e2
                tfr     a,b
                puls    a
                andcc   #~CC_C
                leas    1,s
                puls    x,pc
lmlw_e2         leas    1,s
lmlw_e          leas    3,s             ; (X = the error)
                orcc    #CC_C
                rts

lm_stw          cmpb    LC_PH,u         ; (2026-12-23: the short way, as
                bne     lmsw_0          ;   lm_ldw's)
                pshs    b,x
                tfr     x,d
                suba    LC_PM,u
                cmpa    #$07
                bhs     lmsw_far
                addd    LC_BASE,u
                tfr     d,x
                lda     #1
                sta     LC_W,u
                sty     ,x
                andcc   #~CC_C
                puls    b,x,pc
lmsw_far        puls    b,x
lmsw_0          pshs    b,x,y           ; high 0, position 1, word 3
                lda     #1
                lbsr    lm_ptr
                bcs     lmsw_e
                cmpd    #2
                blo     lmsw_s
                ldd     3,s
                std     ,x
                bra     lmsw_ok
lmsw_s          ldb     ,s
                ldx     1,s
                lda     3,s
                lbsr    lm_st
                bcs     lmsw_e
                leax    1,x
                bne     lmsw_1
                incb
lmsw_1          lda     4,s
                lbsr    lm_st
                bcs     lmsw_e
lmsw_ok         andcc   #~CC_C
                puls    b,x,y,pc
lmsw_e          leas    3,s             ; (X = the error)
                puls    y
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; lm_read / lm_write: U = cursor, B:X = the position, Y = memory, and the
; count pushed by the caller. A page's run at a time.
lm_read         clra
                bra     lm_copy
lm_write        lda     #1
lm_copy         pshs    d,x,y           ; mode 0, high 1, position 2,
                ldd     8,s             ;   memory 4, return 6, count 8
                pshs    d               ; left 0, mode 2, high 3, pos 4, mem 6
lmc_l           ldd     ,s
                beq     lmc_ok
                lda     2,s
                ldb     3,s
                ldx     4,s
                lbsr    lm_ptr          ; X = there, D = the run
                bcs     lmc_e
                cmpd    ,s
                bls     lmc_n
                ldd     ,s
lmc_n           pshs    d               ; n 0, left 2, mode 4, high 5,
                pshs    d               ; to go 0, n 2, left 4, mode 6,
                ldy     10,s            ;   high 7, pos 8, mem 10
                tst     6,s
                bne     lmc_w
lmc_r           lda     ,x+
                sta     ,y+
                ldd     ,s
                subd    #1
                std     ,s
                bne     lmc_r
                bra     lmc_d
lmc_w           lda     ,y+
                sta     ,x+
                ldd     ,s
                subd    #1
                std     ,s
                bne     lmc_w
lmc_d           sty     10,s
                leas    2,s             ; n 0, left 2, mode 4, high 5, pos 6
                ldd     6,s
                addd    ,s
                std     6,s
                bcc     lmc_nc
                inc     5,s
lmc_nc          ldd     2,s
                subd    ,s++
                std     ,s
                bra     lmc_l
lmc_ok          leas    4,s             ; left, mode, high
                puls    x,y             ; (X: the position past them)
                andcc   #~CC_C
                rts
lmc_e           leas    8,s             ; (X = the error)
                orcc    #CC_C
                rts
