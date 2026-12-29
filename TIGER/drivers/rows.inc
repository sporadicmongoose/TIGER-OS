; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; rows.inc - the row calls of the display drivers that have none of their own
; (2026-12-28): the 256 x 192 screen, the VDG's full-screen modes and the
; GIME's. The only place in the Display Manager's module that knows where a
; screen is; a larger screen's driver has the same three calls in its own
; part (D3_PUT, D3_GET, D3_COPY, include/draw3.inc). Assembled into "Display
; Calls": these screens' drivers keep nothing in near memory for it.
;
; A = the row, B = the first byte, X = how many (1 up), inside the screen:
;   row_put   Y = the bits, U = which of them to write
;   row_get   Y = where they go
;   row_copy  Y = the row they come from
; The GUI's screen: 8 dots a byte, 1 = black; a full-screen mode: its own
; bytes. Every register kept, but B and X by row_copy
;----------------------------------------------------------------------
; the GUI's screen: this driver's, or the larger screen's
rw_big          pshs    d
                ldd     scrWidth
                cmpd    #SCR_WIDTH
                puls    d,pc
row_put         pshs    d,x,y,u
                tst     dm_fs,pcr
                bne     rpu_1
                bsr     rw_big
                beq     rpu_1
                puls    d,x,y,u
                jmp     D3_PUT
rpu_1           lbsr    rw_set
rpu_l           lbsr    rw_at           ; X = where, rw_k bytes at once
rpu_b           lda     ,y+
                eora    dm_inv,pcr
                eora    ,x
                anda    ,u+
                eora    ,x
                sta     ,x+
                dec     <rw_k
                bne     rpu_b
                tst     dm_gime,pcr     ; (a GIME mode: that was a buffer)
                beq     rpu_n
                pshs    y
                ldy     #1
                lbsr    dm_vmap
                puls    y
rpu_n           tst     <rw_n
                bne     rpu_l
rw_dty          tst     dm_fs,pcr       ; (a GIME desk shows these rows)
                bne     rw_x
                lda     ,s
                tfr     a,b
                jsr     g_dirty
rw_x            puls    d,x,y,u,pc
row_get         pshs    d,x,y,u
                tst     dm_fs,pcr
                bne     rge_1
                bsr     rw_big
                beq     rge_1
                puls    d,x,y,u
                jmp     D3_GET
rge_1           bsr     rw_set
rge_l           bsr     rw_at
rge_b           lda     ,x+
                eora    dm_inv,pcr
                sta     ,y+
                dec     <rw_k
                bne     rge_b
                tst     <rw_n
                bne     rge_l
                bra     rw_x
row_copy        pshs    d,x,y,u
                tst     dm_fs,pcr
                bne     rcy_1
                lbsr    rw_big
                beq     rcy_1
                puls    d,x,y,u
                jmp     D3_COPY
rcy_1           ldb     3,s             ; RB_N at a time, through the buffers
                cmpb    #RB_N
                bls     rcy_2
                ldb     #RB_N
rcy_2           clra
                tfr     d,x
                leay    rb_d,pcr
                leau    rb_m,pcr
                lda     #$FF
rcy_m           decb
                bmi     rcy_g
                sta     b,u
                bra     rcy_m
rcy_g           lda     5,s
                ldb     1,s
                bsr     row_get
                lda     ,s
                lbsr    row_put
                tfr     x,d
                pshs    b
                addb    2,s
                stb     2,s
                ldb     4,s
                subb    ,s+
                stb     3,s
                bne     rcy_1
                bra     rw_x
rw_set          stb     <rw_c
                tfr     x,d
                stb     <rw_n
                rts
; the caller's A (the row) on the stack, rw_c the column, rw_n how many are
; left: X = where, rw_k = how many there; both moved on. A, B lost
rw_at           pshs    y,u
                lda     6,s             ; (Y, U, the return, then its D)
                ldb     dm_bpr+1,pcr
                mul
                addb    <rw_c
                adca    #0
                tst     dm_gime,pcr
                bne     rat_g
                addd    #SCREEN
                tfr     d,x
rat_n           ldb     <rw_n
                bra     rat_k
rat_g           pshs    d               ; a GIME mode: up to 32 bytes at once, in
                clra                    ;   the driver's buffer (VidMap: this
                ldb     <rw_n           ;   code may be in the paging window,
                tfr     d,x             ;   where the driver sees the screen)
                puls    d
                ldy     #0
                lbsr    dm_vmap
                tfr     x,d
                tfr     y,x
rat_k           stb     <rw_k
                addb    <rw_c
                stb     <rw_c
                ldb     <rw_n
                subb    <rw_k
                stb     <rw_n
                puls    y,u,pc
