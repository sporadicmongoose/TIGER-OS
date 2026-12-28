; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; saveunder.asm - the save-under area (0.525; 2026-11-08: no
; second screen; programs get its memory).
;
; TIGER had a 6K back screen, a copy of the screen that menus, dialog
; boxes, desk accessories and RecoverRectangle put back from. It is gone:
; programs have 22K instead of 19K. In its place, 3K ($1C00-$27FF) keeps
; what lies under each open submenu and dialog box, a stack of entries:
;
;   the bytes (whole bytes, rows top to bottom), then 5 bytes: top row,
;   bottom row, first byte column, width in bytes, kind
;   kind: 0 the bytes are here, 1 in extended RAM (the snapshot), 2 lost,
;         3 split (0.535): the pool pages' address and count (3 bytes), the
;         first k rows here, k (1 byte), then the trailer; the other rows
;         in the pages. Bit 7 set: ImprintRectangle's
;
; What does not fit: with extended RAM (a MOOH, a CoCo 3) the whole screen
; goes to one reserved 8K block there (one at a time); without it, into
; pages of the program pool if they are free (0.535: Notepad and the
; panels beside the deskTop on a stock CoCo 2); else the area is lost, and putting it back calls the program's recoverVector
; (GEOS's: r2L/r2H rows, r3/r4 columns) to redraw it, if it has set one.
; (2026-12-28) First, where the system runs from a HyFS drive and there is no
; MMU: what does not fit here goes to the drive's temporary RAM (drivers/
; hyborrow.asm, "picture"), one entry at a time: kind 3 with bit 2 set, no pages.
; The back-screen bit of dispBufferOn is ignored: everything is drawn on
; the screen.
;----------------------------------------------------------------------
SV_WIN          equ     WIN_ADDR        ; extended RAM's window (0.680: $2000)
SV_WTR          equ     WIN_TR          ;   (its register, MOOH and GIME)

; sv_init (start-up): an empty stack; 8K blocks of extended RAM kept for
; the snapshots (taken before virtual memory and the disk cache count
; their blocks): (0.682, the paging window's stage 2) SV_NBK with 16 or
; more, else one. A snapshot is the whole screen, so a window of any size;
; they come and go as the stack does: sv_xon is how many are in use, the
; next takes block sv_blk + sv_xon, and an entry keeps its block's index in
; its kind byte's bits 2-4 (kind 1; Swap Windows' disk entries have 0)
SV_NBK          equ     4
sv_nbk          fcb     0               ; the snapshot blocks kept
sv_init         ldd     #SV_BUF         ; (0.568) empty before sv_reset walks it
                std     sv_sp
                lda     #$FF
                sta     sv_blk
                clr     sv_nbk
                lda     mmuKind
                beq     sv_reset
                ldb     #1
                lda     moohN
                cmpa    #16
                blo     svi_n
                ldb     #SV_NBK
svi_n           stb     sv_nbk
                nega
                pshs    b
                adda    ,s+             ; (A = B - moohN)
                nega
                sta     moohN
                sta     sv_blk
; sv_reset (a new program): nothing saved, no recoverVector
sv_reset        jmp     sv_rst_h        ; (0.568: util.asm, the high part)

; sv_size: r2-r4 -> sv_nc, sv_nw (byte columns), D = sv_nb (bytes)
sv_size         ldd     <r3
                lbsr    sv_col
                stb     sv_nc
                ldd     <r4
                lbsr    sv_col
                subb    sv_nc
                incb
                stb     sv_nw
                lda     <r2H
                suba    <r2L
                inca
                mul                     ; the bytes
                std     sv_nb
                rts

; sv_push: r2L/r2H rows, r3/r4 columns; A = kind's bit 7 (Imprint's $80),
; bit 6: what does not fit may go to the temporary RAM (2026-12-28) or into
; pages of the program pool (0.535); bit 5: to the temporary RAM only
sv_push         pshs    a
                tsta                    ; ImprintRectangle: it takes the place
                bpl     sp_1            ;   of an Imprint on top
                lbsr    sv_peek
                bcs     sp_1
                tst     sv_fk
                bpl     sp_1
                lbsr    sv_drop1
sp_1            bsr     sv_size
                addd    #5
                addd    sv_sp
svp_1           cmpd    #SV_END         ; (0.680: $2000 on a MOOH, mw_init)
                bhi     sp_big
                ldx     sv_sp
                lbsr    sv_rows
                clrb
                bra     sp_tr
sp_big          ldd     sv_sp
                addd    #8
svp_2           cmpd    #SV_END
                lbhi    sp_drop
                ldx     sv_sp
                lda     sv_blk          ; extended RAM, if it is free
                inca
                beq     sp_pool
                lda     sv_xon          ; (0.682) a snapshot block free?
                cmpa    sv_nbk
                blo     sp_snap
sp_pool         lda     ,s              ; (0.535) here and in the pool, if
                bita    #$60            ;   the caller allows it (an
                beq     sp_lst          ;   accessory's own window)
                lda     #206            ; (2026-12-28) on the drive?
                bsr     sv_tmp
                bcc     sp_tmp
                ldx     sv_sp
                lda     ,s
                bita    #$40
                beq     sp_lst
                lbsr    sv_pool
                bcc     sp_tr
sp_lst          ldb     #2              ; lost: the program redraws it
                bra     sp_tr
sp_tmp          ldx     sv_fd           ; (where the piece left it)
                ldb     #7
                bra     sp_tr
; sv_tmp: A = 206 save, 207 put back: the picture's rows in the temporary RAM.
; Carry set: there is none, it is taken, or an error
sv_tmp          ldx     bw_lsn
                lbne    bw_go
                orcc    #CC_C
                rts
sp_snap
                pshs    x
                jsr     TempHideMouse   ; (the pointer is not in the picture)
                lda     sv_blk
                adda    sv_xon          ; (0.682) the next free one
                ldb     #1
                ldx     #0              ; $0000-$1FFF: the screen in it
                ldy     #SV_WIN
                ldu     #SV_WTR
                lbsr    mooh_xfer
                ldb     sv_xon          ; kind 1, its index in bits 2-4
                inc     sv_xon
                puls    x
                lslb
                lslb
                orb     #1
sp_tr           lda     ,s              ; (bit 6: the pool allowed; not kept)
                anda    #$80
                pshs    a
                orb     ,s+
                lda     <r2L
                sta     ,x+
                lda     <r2H
                sta     ,x+
                lda     sv_nc
                sta     ,x+
                lda     sv_nw
                sta     ,x+
                stb     ,x+
                stx     sv_sp
                puls    a,pc
sp_drop         inc     sv_drop
                puls    a,pc

; D = x -> B = its byte column
sv_col          lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                rts

; sv_rows: the area's rows (sv_nc, sv_nw; r2L-r2H) from the screen to X,
; without the pointer, the protected box as it shows
sv_rows         lda     ov_on
                pshs    a
                clr     ov_on
                ldd     #SCREEN
                std     <g_base
                clr     <g_spn
                ldb     <r2L
svr_l           stb     sv_r
                lbsr    m_rb
                lda     #SCR_BPR
                mul
                addd    #SCREEN
                addb    sv_nc
                adca    #0
                tfr     d,u
                ldb     sv_nw
svr_c           lda     ,u+
                sta     ,x+
                decb
                bne     svr_c
                lbsr    m_re
                ldb     sv_r
                cmpb    <r2H
                incb
                blo     svr_l
                puls    a
                sta     ov_on
                rts

; sv_rd: X = just past an entry -> sv_f* (the entry) and X = its start
sv_rd           lda     -5,x
                sta     sv_ft
                lda     -4,x
                sta     sv_fb
                lda     -3,x
                sta     sv_fc
                lda     -2,x
                sta     sv_fw
                ldb     -1,x
                stb     sv_fk
                leax    -5,x
                andb    #3
                beq     srd_0
                cmpb    #3
                bne     srd_x
                lda     ,-x             ; split: k rows here, the rest in
                sta     sv_k            ;   the pool
                ldb     sv_fw
                mul
                pshs    d
                tfr     x,d
                subd    ,s++
                std     sv_fdat
                subd    #3
                tfr     d,x
                lda     sv_k            ; the pool's rows: as if the first
                ldb     sv_fw           ;   k were there too
                mul
                pshs    d
                ldd     ,x
                subd    ,s++
                std     sv_fp
                bra     srd_x
srd_0           lda     #$FF
                sta     sv_k
                lda     sv_fb
                suba    sv_ft
                inca
                ldb     sv_fw
                mul
                pshs    d
                tfr     x,d
                subd    ,s++
                tfr     d,x
                stx     sv_fdat
srd_x           stx     sv_fd
                rts

; sv_peek: the top entry -> sv_f*; C set if there is none
sv_peek         ldx     sv_sp
                cmpx    #SV_BUF
                beq     spk_no
                bsr     sv_rd
                andcc   #~CC_C
                rts
spk_no          orcc    #CC_C
                rts

; sv_drop1: the top entry goes
sv_drop1        tst     sv_drop
                beq     sd_1
                dec     sv_drop
                rts
sd_1            bsr     sv_peek
                bcs     sd_x
                lda     sv_fk
                anda    #3
                cmpa    #1
                bne     sd_3
                dec     sv_xon          ; (0.682: the last one taken)
sd_3            cmpa    #3              ; (its pool pages given back)
                bne     sd_2
                ldx     sv_fd
                ldb     2,x
                ldx     ,x
                lbsr    mm_rel
sd_2            ldx     sv_fd
                stx     sv_sp
sd_x            rts

; sv_pop: r2L/r2H, r3/r4 = the area a submenu, dialog box or desk
; accessory covered: put back from the top entry (Imprints above it go),
; and the entry goes
sv_pop          tst     sv_drop
                bne     spp_d
                bsr     sv_peek
                bcs     sv_lost
                tst     sv_fk
                bpl     spp_r
                bsr     sv_drop1
                bra     sv_pop
spp_r           lda     sv_ft           ; (0.532) the area the entry holds:
                sta     <r2L            ;   an accessory may keep only its
                lda     sv_fb           ;   window
                sta     <r2H
                ldb     sv_fc
                bsr     spp_x
                std     <r3
                ldb     sv_fc
                addb    sv_fw
                bsr     spp_x
                subd    #1
                std     <r4
                bsr     sv_rest
                bra     sv_drop1
spp_x           clra                    ; B = a byte column -> D = its x
                lslb
                rola
                lslb
                rola
                lslb
                rola
                rts
spp_d           dec     sv_drop
; lost: the program redraws it (recoverVector), if it can
sv_lost         ldx     recoverVector
                beq     svl_x
                jmp     ,x
svl_x           rts

; sv_rest: put r2-r4 back from the entry in sv_f*
sv_rest         lda     sv_fk
                anda    #7
                cmpa    #7
                beq     svr_t
                anda    #3
                cmpa    #2
                beq     sv_lost
                ldd     #SCREEN
                std     <g_base
                leax    rr_dir,pcr
                stx     g_fd
                leax    rl_row,pcr
                stx     g_fs
                lbra    g_rowdrv2

svr_t           lda     #207
                lbsr    sv_tmp
                bcs     sv_lost
                rts

; RecoverRectangle (GEOS): r2L/r2H rows, r3/r4 columns, from the newest
; entry that holds all of it; none: recoverVector
k_RecoverRectangle
                ldx     sv_sp
                ldd     <r3
                lbsr    sv_col
                stb     sv_nc
                ldd     <r4
                lbsr    sv_col
                stb     sv_nw
rr_lp           cmpx    #SV_BUF
                beq     sv_lost
                lbsr    sv_rd
                lda     sv_ft
                cmpa    <r2L
                bhi     rr_nx
                lda     sv_fb
                cmpa    <r2H
                blo     rr_nx
                lda     sv_fc
                cmpa    sv_nc
                bhi     rr_nx
                adda    sv_fw
                deca
                cmpa    sv_nw
                bhs     sv_rest
rr_nx           ldx     sv_fd
                bra     rr_lp

; RecoverLine (GEOS): r3/r4, row r11L
k_RecoverLine   ldd     <r2
                pshs    d
                lda     <r11L
                sta     <r2L
                sta     <r2H
                bsr     k_RecoverRectangle
                puls    d
                std     <r2
                rts

; ImprintRectangle (GEOS): r2L/r2H, r3/r4 kept for RecoverRectangle
k_ImprintRectangle
                lda     #$80
                lbra    sv_push

; a row (r11L) the pointer may cover
rl_row          lbsr    g_hsetup
                ldb     <r11L
                lbsr    m_rb
                bsr     rr_dir
                lbra    m_re

; X = the span's first byte on row r11L: copy it back from the entry
rr_dir          lda     sv_fk
                anda    #3
                cmpa    #1
                beq     rrd_x
                lda     <r11L
                suba    sv_ft
                ldu     sv_fdat         ; (a split entry's later rows: the pool)
                cmpa    sv_k
                blo     rrd_b
                ldu     sv_fp
rrd_b           ldb     sv_fw
                mul
                pshs    u
                addd    ,s++
                tfr     d,u
                tfr     x,d
                andb    #SCR_BPR-1
                subb    sv_fc
                leau    b,u
                lbra    g_copy
rrd_x           tfr     x,d             ; the snapshot: the same address in
                adda    #SV_WIN/256     ;   the window
                tfr     d,u
                pshs    cc
                orcc    #CC_I|CC_F
                lda     sv_fk           ; (0.682) its block: the index in
                lsra                    ;   the kind's bits 2-4
                lsra
                anda    #7
                adda    sv_blk
                adda    moohB0
                sta     SV_WTR
                lbsr    g_copy
                lda     win3            ; (0.600: what the window showed)
                sta     SV_WTR
                puls    cc,pc

; ov_ubase: X = a protected row's first byte (row B) -> ov_ux = where
; its bytes lie under the box (the top entry), or 0
ov_ubase        pshs    d,x
                ldd     #0
                std     ov_ux
                lbsr    sv_peek
                bcs     ovb_x
                tst     sv_drop
                bne     ovb_x
                lda     sv_fk
                anda    #3
                bne     ovb_x
                lda     1,s
                suba    sv_ft
                ldb     sv_fw
                mul
                addd    sv_fd
                std     ov_ux
                ldb     3,s
                andb    #SCR_BPR-1
                subb    sv_fc
                clra
                addd    ov_ux
                std     ov_ux
ovb_x           puls    d,x,pc

