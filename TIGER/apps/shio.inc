; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; shio.inc - TigerSHELL's stores and files (2026-12-28; apps/shell.asm).
;
; A store holds what goes through a pipe or into a file: written from its
; start, then read. Blocks of 256 bytes: one in S_BUF, the others in 24-bit
; memory, a handle taken when the first of them is written (S_H; $FF none).
; On a machine without extended memory (the VM Manager has no room beside
; the shell there) each is a page of the pool, given back at the end.
;
; A file is read a sector at a time through its descriptor (f_rec), so its
; size does not matter.
;----------------------------------------------------------------------
                ifdef   BANKED          ; (2026-12-29) in banks: extended memory is
ST_NB           equ     1               ;   there, so none of the pool's. With the
                else                    ;   two tables the shell took a page more,
                                        ;   and on a MOOH with a HyFS drive none of
                                        ;   the 8 in a row a pipe needs were left
ST_NB           equ     48              ; pages of the pool at most
                endc
S_LEN           equ     0               ; (2) bytes in it
S_POS           equ     2               ; (2) read so far
S_H             equ     4
S_PGS           equ     5               ; the handle's pages of 512
S_BUF           equ     6
S_PT            equ     S_BUF+256       ; the pool's pages, 0 none
S_SIZE          equ     S_PT+ST_NB

F_FD            equ     0               ; (2) its descriptor's LSN
F_SKIP          equ     2               ; sectors before its text (a GEOS
                                        ;   file's 2)
F_LEFT          equ     3               ; (3) bytes still to read
F_BLK           equ     6               ; (2) the sector the next is in
F_OFF           equ     8               ;   and where
F_DRV           equ     9
F_SIZE          equ     10

; U = a store: empty, its memory given back
st_free         ldd     #0
                std     S_LEN,u
                std     S_POS,u
                leax    S_PT,u          ; the pool's pages back
                ldb     #ST_NB
sf_p            lda     ,x
                beq     sf_p1
                clr     ,x
                pshs    b,x,u
                clrb
                tfr     d,x
                ldb     #1
                jsr     mm_rel
                puls    b,x,u
sf_p1           leax    1,x
                decb
                bne     sf_p
                lda     S_H,u
                cmpa    #$FF
                beq     sf_x
                pshs    u
                jsr     VMFree
                puls    u
                lda     #$FF
                sta     S_H,u
sf_x            rts

; U = a store, A = a byte: added (A, U kept)
st_put          pshs    a
                ldd     S_LEN,u
                leax    S_BUF,u
                abx
                lda     ,s
                sta     ,x
                ldd     S_LEN,u
                addd    #1
                std     S_LEN,u
                tstb
                bne     sp_x
                deca                    ; that block is full
                bsr     st_wr
sp_x            puls    a,pc
; A = a block's number: S_BUF into its place
st_wr           pshs    a
                bsr     st_at           ; X = the place
                leay    S_BUF,u
                bsr     st_cp
                ldy     #1              ; (changed)
                bra     st_un
; ... and out of it
st_rd           pshs    a
                bsr     st_at
                tfr     x,y
                leax    S_BUF,u
                bsr     st_cp
                ldy     #0
st_un           puls    a               ; its page let go
                tst     mmuKind
                beq     su_x
                lsra
                tfr     a,b
                clra
                tfr     d,x
                lda     S_H,u
                pshs    u
                jsr     VMUnmapW
                puls    u
su_x            rts
st_cp           clrb
sc_l            lda     ,y+
                sta     ,x+
                decb
                bne     sc_l
                rts
; A = a block -> X its place (its page mapped)
st_at           tst     mmuKind
                bne     sa_vm
                cmpa    #ST_NB
                bhs     sa_big
                leax    S_PT,u
                leax    a,x
                lda     ,x
                bne     sa_p
sa_new          pshs    x,u             ; the first time: a page for it
                ldb     #1
                jsr     mm_alloc
                tfr     x,d             ; (the carry kept)
                puls    x,u
                bcc     sa_got
                pshs    x
                lbsr    give_txt
                puls    x
                bcc     sa_new
                bra     sa_big
sa_got          equ     *
                sta     ,x
sa_p            clrb
                tfr     d,x
                rts
sa_vm
                ldb     S_H,u
                cmpb    #$FF
                bne     sa_m
                pshs    a
                lda     #64             ; 32K, or 16 or 8
sa_a            pshs    a
                clrb
                exg     a,b
                tfr     d,x
                pshs    u
                jsr     VMAllocW
                puls    u
                bcc     sa_g
                puls    a
                lsra
                cmpa    #16
                bhs     sa_a
sa_big          clr     pout,pcr        ; (nothing of it is saved)
                leax    s_big,pcr
                lbra    fail
sa_g            sta     S_H,u
                puls    a
                sta     S_PGS,u
                puls    a
sa_m            pshs    a
                lsra
                cmpa    S_PGS,u
                bhs     sa_big
sa_map          pshs    a
                tfr     a,b
                clra
                tfr     d,x
                lda     S_H,u
                pshs    u
                jsr     VMMapW          ; Y = the page
                puls    u
                puls    a
                bcc     sa_ok
                lbsr    give_txt        ; (its frame: 8 pages in a row)
                bcc     sa_map
                lbra    sa_big
sa_ok           equ     *
                puls    a
                lsra
                bcc     sa_x
                leay    256,y
sa_x            tfr     y,x
                rts

; U = a store: written, now to be read
st_rew          ldd     #0
                std     S_POS,u
                ldd     S_LEN,u
                tstb
                lbeq    sf_x
                lbra    st_wr
; U = a store -> A = its next byte; carry set at the end
st_get          ldd     S_POS,u
                cmpd    S_LEN,u
                beq     sg_e
                tstb
                bne     sg_1
                lbsr    st_rd
sg_1            ldd     S_POS,u
                leax    S_BUF,u
                abx
                addd    #1
                std     S_POS,u
                lda     ,x
                andcc   #~1
                rts
sg_e            orcc    #1
                rts

;----------------------------------------------------------------------
; f_open: X = a path: to be read from its start; carry set, X = the error
;----------------------------------------------------------------------
f_open          clr     f_on,pcr
                pshs    u
                lbsr    at_path
                tst     ,x
                beq     fo_no
                stx     <r6
                jsr     FindFile
                bcs     fo_e
                bsr     f_meta
                bcs     fo_e
                inc     f_on,pcr
                lbsr    back
                andcc   #~1
                puls    u,pc
fo_no           ldx     #FILE_NOT_FOUND
fo_e            pshs    x
                lbsr    back
                puls    x
                orcc    #1
                puls    u,pc
; dirEntryBuf's file: f_rec from its descriptor
f_meta          lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     fm_no
                leau    f_rec,pcr
                clrb
                cmpa    #NOT_GEOS
                beq     fm_1
                ldb     #2
fm_1            stb     F_SKIP,u
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     F_FD,u
                lda     curDrive
                sta     F_DRV,u
                ldd     F_FD,u
                leax    fbuf,pcr
                pshs    u
                jsr     ReadLSN
                puls    u
                bcs     fm_x
                leay    fbuf+10,pcr     ; (FD.SIZ, 4 bytes at 9)
                ldd     ,y              ; less the sectors before the text
                subb    F_SKIP,u
                sbca    #0
                std     F_LEFT,u
                lda     2,y
                sta     F_LEFT+2,u
                clr     F_BLK,u
                clr     F_BLK+1,u
                clr     F_OFF,u
                clr     f_ok,pcr
                andcc   #~1
fm_x            rts
fm_no           ldx     #FILE_NOT_FOUND
                orcc    #1
                rts

; A = the file's next byte; carry set at its end
f_getc          pshs    b,x,y,u
                leau    f_rec,pcr
                ldd     F_LEFT,u
                bne     fg_1
                tst     F_LEFT+2,u
                beq     fg_e
fg_1            tst     F_OFF,u
                beq     fg_r
                tst     f_ok,pcr
                bne     fg_2
fg_r            ldd     F_BLK,u
                bsr     f_lsn
                bcs     fg_er
                leax    fbuf,pcr
                bsr     f_rd
                bcs     fg_er
                inc     f_ok,pcr
fg_2            lda     F_LEFT+2,u      ; one less
                suba    #1
                sta     F_LEFT+2,u
                ldd     F_LEFT,u
                sbcb    #0
                sbca    #0
                std     F_LEFT,u
                leax    fbuf,pcr
                ldb     F_OFF,u
                abx
                inc     F_OFF,u
                bne     fg_3
                ldy     F_BLK,u
                leay    1,y
                sty     F_BLK,u
fg_3            lda     ,x
                andcc   #~1
                puls    b,x,y,u,pc
fg_e            orcc    #1
                puls    b,x,y,u,pc
fg_er           lbra    err_x
; read sector D into X from the file's drive (U kept)
f_rd            pshs    d,x,u
                lda     curDrive
                pshs    a
                lda     F_DRV,u
                bsr     f_dev
                ldd     1,s
                ldx     3,s
                jsr     ReadLSN
                pshs    cc,x
                lda     3,s
                bsr     f_dev
                puls    cc,x
                bcs     fr_e
                leas    1,s
                puls    d,x,u,pc
fr_e            leas    5,s             ; (X = the error)
                puls    u,pc
f_dev           cmpa    curDrive
                beq     fd_x
                jsr     SetDevice
fd_x            rts
; D = a sector of the file's text -> D = its LSN (its descriptor read into
; fbuf)
f_lsn           clr     f_ok,pcr
                pshs    d
                ldd     F_FD,u
                leax    fbuf,pcr
                bsr     f_rd
                bcs     fl_e
                puls    d
                addb    F_SKIP,u
                adca    #0
                leay    fbuf+16,pcr     ; its runs: LSN (3), sectors (2)
fl_l            ldx     3,y
                beq     fl_n
                cmpd    3,y
                blo     fl_y
                subd    3,y
                leay    5,y
                bra     fl_l
fl_y            addd    1,y
                andcc   #~1
                rts
fl_n            ldx     #FILE_NOT_FOUND
                orcc    #1
                rts
fl_e            leas    2,s
                rts

;----------------------------------------------------------------------
; st_save: U = a store, rewound: the file outn, made anew: a plain text
; file, no GEOS header. TIGER has no call that makes one from parts, and
; SaveFile can't be used (it puts a Commodore entry in the folder:
; 2026-12-28). So MakeDir makes the entry, the descriptor and 4 sectors; the
; store's blocks go into those and as many more as it needs (what is too
; much is freed), and last the descriptor becomes a file's.
;----------------------------------------------------------------------
st_save         stu     s_st,pcr
                ldx     outn,pcr
                lbsr    at_path
                tst     ,x
                beq     ss_no
                stx     g_p,pcr
                ldb     #29             ; (28 letters)
ss_n            lda     ,x+
                beq     ss_ok
                decb
                bne     ss_n
                lbra    pa_long
ss_no           leax    s_missing,pcr
                lbra    fail
ss_ok           ldx     g_p,pcr
                lbsr    find_ent
                bcs     ss_new
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     ss_no
                ldx     g_p,pcr
                stx     <r0
                jsr     DeleteFile
                lbsr    chk_err
ss_new          ldx     g_p,pcr
                stx     <r0
                jsr     MakeDir
                lbsr    chk_err
                ldx     g_p,pcr
                stx     <r6
                jsr     FindFile
                lbsr    chk_err
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     s_fd,pcr
                leax    fbuf,pcr
                jsr     ReadLSN
                lbsr    chk_err
                leax    fbuf+16,pcr     ; its 4 sectors
                leay    s_l,pcr
                clr     s_b,pcr
ss_s            ldd     3,x
                beq     ss_s1           ; (a run done)
                subd    #1
                std     3,x
                ldd     1,x
                std     ,y++
                addd    #1
                std     1,x
                inc     s_b,pcr
                lda     s_b,pcr
                cmpa    #4
                blo     ss_s
                bra     ss_s2
ss_s1           leax    5,x
                bra     ss_s
ss_s2           ldd     s_fd,pcr        ; a file at once, empty, before its
                leax    fbuf,pcr        ;   sectors are written: if that stops
                jsr     ReadLSN         ;   half way, a folder full of text
                lbsr    chk_err         ;   would be read as names
                lda     #$0B
                sta     fbuf,pcr
                clr     fbuf+11,pcr
                clr     fbuf+12,pcr
                ldd     s_fd,pcr
                leax    fbuf,pcr
                jsr     WriteLSN
                lbsr    chk_err
                leax    fbuf+16,pcr
                stx     s_seg,pcr
                ldb     #240
ss_z            clr     ,x+
                decb
                bne     ss_z
                clr     s_b,pcr
ss_l            ldu     s_st,pcr        ; block s_b, if there is one
                lda     s_b,pcr
                clrb
                cmpd    S_LEN,u
                bhs     ss_e
                lda     s_b,pcr
                lbsr    st_rd
                ldb     s_b,pcr
                cmpb    #4
                bhs     ss_a
                lslb
                leax    s_l,pcr
                ldd     b,x
                bra     ss_w
ss_a            ldd     s_last,pcr      ; one more
                inca
                sta     <r3L
                stb     <r3H
                jsr     SetNextFree
                lbsr    chk_err
                lda     <r3L
                deca
                ldb     <r3H
ss_w            std     s_last,pcr
                ldu     s_st,pcr
                leax    S_BUF,u
                jsr     WriteLSN
                lbsr    chk_err
                ldx     s_seg,pcr       ; into the runs
                ldd     3,x
                beq     ss_r0
                addd    1,x
                cmpd    s_last,pcr      ; (it follows the last one)
                beq     ss_r1
                leax    5,x
                stx     s_seg,pcr
ss_r0           ldd     s_last,pcr
                std     1,x
ss_r1           ldd     3,x
                addd    #1
                std     3,x
                inc     s_b,pcr
                bra     ss_l
ss_e            ldb     s_b,pcr         ; MakeDir's that are too many
                cmpb    #4
                bhs     ss_f
                lslb
                leax    s_l,pcr
                ldd     b,x
                inca
                sta     <r6L
                stb     <r6H
                jsr     FreeBlock
                inc     s_b,pcr
                bra     ss_e
ss_f            leax    fbuf,pcr        ; the descriptor: its length, its runs
                ldu     s_st,pcr
                ldd     S_LEN,u
                std     11,x
                ldd     s_fd,pcr
                jsr     WriteLSN
                lbra    chk_err
