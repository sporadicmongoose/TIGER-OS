; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; clipbd.asm - "Clip Library" (2026-12-29): include/clip.inc's calls.
;
; What is copied is kept in a file, "Clipboard" in System on the system
; drive. It is there from the start, in one run of sectors, and keeps its
; size and its place. So writing into it needs no HyFS Write (18 pages): on
; HyFS its sectors are read and written past the view (rv_rawr, rv_raww), as
; the registry's are (apps/iolreg.asm).
;
; Its first sector says what is there; the bytes follow, one kind after the
; other. It counts only if its number is cbSeq (memmap.inc), which Start-up
; clears: what was copied before the computer was started is not there.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "ksyms.inc"
                include "geosapi.inc"
                include "clip.inc"
                include "tty.inc"
                include "file.inc"

; the first sector
CH_ID           equ     0               ; (4) "TCLP"
CH_VER          equ     4               ; 2
CH_SEQ          equ     5               ; (2) cbSeq then
CH_N            equ     7               ; how many kinds
CH_TAB          equ     8               ; each: the kind (1), its length (2)
CH_PK           equ     CH_TAB+3*CB_MAXK ; a kind not all there yet (0: none),
CH_PL           equ     CH_PK+1         ; (2) how many bytes it lacks,
CH_PA           equ     CH_PL+2         ; (2) where the next go
CH_SIZE         equ     CH_PA+2

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     cb_exports
                fdb     0
mod_name        fcs     "Clip Library"
cb_exports      fdb     cb_go
; IOCall 58-61 (tkIx = the call's number / 3), every register as the caller
; left it
cb_go           pshs    d,x
                lda     tkIx
                cmpa    #4
                bhs     cbg_bad
                ldb     #3
                mul
                leax    cb_tab,pcr
                abx
                stx     c_jmp,pcr
                puls    d,x
                jmp     [c_jmp,pcr]
cbg_bad         puls    d,x
                ldx     #NOT_AVAILABLE
                orcc    #1
                rts
cb_tab          lbra    cb_clear
                lbra    cb_put
                lbra    cb_kinds
                lbra    cb_get

;----------------------------------------------------------------------
; B:X = the bytes wanted
cb_clear        pshs    d,x,y,u
                orb     2,s             ; (nothing wanted: no file for it)
                orb     3,s
                stb     c_mk,pcr
                lbsr    c_beg
                bcs     ccl_no
                tst     1,s
                bne     ccl_full
                ldd     2,s
                cmpd    c_cap,pcr
                bhi     ccl_full
                lbsr    c_new
                bcs     ccl_e
ccl_ok          lbsr    c_end
                andcc   #$FE
                puls    d,x,y,u,pc
ccl_no          ldd     1,s             ; no file, and nothing wanted: empty
                bne     ccl_e           ;   it is
                tst     3,s
                bne     ccl_e
                bra     ccl_ok
ccl_full        ldx     #INSUFF_SPACE
ccl_e           stx     2,s
                lbsr    c_end
                orcc    #1
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; X = a record
cb_put          pshs    d,x,y,u
                lda     #1
                sta     c_mk,pcr
                lbsr    c_beg
                bcs     ccl_e
                lbsr    c_head          ; what is there (nothing: made so)
                bcc     cpt_1
                lbsr    c_new
                bcs     ccl_e
cpt_1           ldu     2,s
                lda     CR_KIND,u
                lbeq    cpt_bad
                tst     c_hd+CH_PK,pcr      ; in the middle of one?
                beq     cpt_n
                cmpa    c_hd+CH_PK,pcr
                beq     cpt_add         ; (another: the half one is dropped)
cpt_n           clr     c_hd+CH_PK,pcr
                lbsr    c_find          ; -> X = where the bytes end
                lbcc    cpt_bad         ; (it is there already)
                stx     c_hd+CH_PA,pcr
                lda     c_hd+CH_N,pcr
                cmpa    #CB_MAXK
                lbhs    cpt_full
                tst     CR_LEN,u
                lbne    cpt_full
                ldd     c_cap,pcr
                subd    c_hd+CH_PA,pcr
                cmpd    CR_LEN+1,u
                blo     cpt_full
                ldd     CR_LEN+1,u
                std     c_hd+CH_PL,pcr
                lda     CR_KIND,u
                sta     c_hd+CH_PK,pcr
cpt_add         ldd     CR_CNT,u
                cmpd    c_hd+CH_PL,pcr
                bhi     cpt_drop        ; (more than was said)
                std     c_cnt,pcr
                ldd     CR_BUF,u
                std     c_adr,pcr
                ldd     c_hd+CH_PA,pcr
                std     c_at,pcr
                lda     #1
                lbsr    c_move
                bcs     cpt_d
                ldd     c_at,pcr
                std     c_hd+CH_PA,pcr
                ldd     c_hd+CH_PL,pcr
                subd    CR_CNT,u
                std     c_hd+CH_PL,pcr
                beq     cpt_all
                lbsr    c_note          ; (the module may go before the next)
                lbcs    ccl_e
                lbra    ccl_ok
cpt_all         ldb     c_hd+CH_N,pcr   ; all of it: it is there
                inc     c_hd+CH_N,pcr
                lda     #3
                mul
                leax    c_hd+CH_TAB,pcr
                abx
                lda     c_hd+CH_PK,pcr
                sta     ,x
                ldd     CR_LEN+1,u
                std     1,x
                clr     c_hd+CH_PK,pcr
                lbsr    c_seq
                lbcs    ccl_e
                lbra    ccl_ok
cpt_full        ldx     #INSUFF_SPACE
                lbra    ccl_e
cpt_bad         ldx     #INV_PARAM
                lbra    ccl_e
cpt_drop        ldx     #INV_PARAM
cpt_d           clr     c_hd+CH_PK,pcr
                lbra    ccl_e

;----------------------------------------------------------------------
; X = a buffer, A = its size
cb_kinds        pshs    d,x,y,u
                clr     c_mk,pcr
                ldd     cbSeq           ; nothing yet: no need to look
                std     4,s
                puls    a
                pshs    a
                beq     ckn_z
                clr     ,s              ; (none, until they are counted)
                lbsr    c_beg
                bcs     ckn_e
                lbsr    c_head
                bcs     ckn_e
                ldd     c_hd+CH_N,pcr   ; (A)
                sta     ,s
                ldx     2,s
                leay    c_hd+CH_TAB,pcr
                tfr     a,b
ckn_l           tstb
                beq     ckn_e
                tst     c_room,pcr
                beq     ckn_e
                dec     c_room,pcr
                lda     ,y
                sta     ,x+
                leay    3,y
                decb
                bra     ckn_l
ckn_e           lbsr    c_end
                bra     ckn_0
ckn_z           clr     ,s
ckn_0           andcc   #$FE
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; X = a record
cb_get          pshs    d,x,y,u
                clr     c_mk,pcr
                ldd     cbSeq
                beq     cgt_no
                lbsr    c_beg
                bcs     cgt_no1
                lbsr    c_head
                bcs     cgt_no1
                ldu     2,s
                lda     CR_KIND,u
                lbsr    c_find          ; X = where it starts, D = its length
                bcs     cgt_no1
                std     c_left,pcr
                std     CR_LEN+1,u
                clr     CR_LEN,u
                tst     CR_POS,u        ; from there on: how many are left
                bne     cgt_0
                ldd     c_left,pcr
                subd    CR_POS+1,u
                bls     cgt_0
                cmpd    CR_CNT,u
                bls     cgt_1
                ldd     CR_CNT,u
cgt_1           std     c_cnt,pcr
                std     ,s
                tfr     x,d
                addd    CR_POS+1,u
                std     c_at,pcr
                ldd     CR_BUF,u
                std     c_adr,pcr
                clra
                lbsr    c_move
                lbcs    ccl_e
                ldd     ,s
                addd    CR_POS+1,u
                std     CR_POS+1,u
                bcc     cgt_x
                inc     CR_POS,u
cgt_x           lbra    ccl_ok
cgt_0           ldd     #0
                std     ,s
                bra     cgt_x
cgt_no1         lbsr    c_end
cgt_no          ldx     #FILE_NOT_FOUND
                stx     2,s
                orcc    #1
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; helpers
;----------------------------------------------------------------------
; a new, empty copy; carry set, X = the error
c_new           clr     c_hd+CH_PK,pcr
                clr     c_hd+CH_N,pcr
; the first sector written, with the next number
c_seq           ldd     cbSeq
                addd    #1
                bne     csq_1
                incb                    ; (0 is "nothing yet")
                bra     csq_1
c_note          ldd     cbSeq           ; the same number: the kinds are the same
csq_1           std     c_hd+CH_SEQ,pcr
                ldx     #0              ; (not to be had while it is written)
                stx     cbSeq
                leay    c_id,pcr
                leax    c_hd,pcr
                ldd     ,y
                std     ,x
                ldd     2,y
                std     2,x
                lda     #2
                sta     CH_VER,x
                ldy     #diskBlkBuf
                ldb     #CH_SIZE
csq_2           lda     ,x+
                sta     ,y+
                decb
                bne     csq_2
csq_3           clr     ,y+
                cmpy    #diskBlkBuf+256
                blo     csq_3
                clrb
                lda     #1
                lbsr    c_io
                bcs     csq_x
                ldd     c_hd+CH_SEQ,pcr
                std     cbSeq
csq_x           rts
c_id            fcc     "TCLP"

; the first sector read, if it isn't known: carry set, nothing is there
c_head          ldd     cbSeq
                beq     chd_no
                cmpd    c_hd+CH_SEQ,pcr
                beq     chd_ok          ; (the module was not away since)
                clrb
                clra
                lbsr    c_io
                bcs     chd_no
                ldd     diskBlkBuf
                cmpd    c_id,pcr
                bne     chd_no
                ldd     diskBlkBuf+CH_SEQ
                cmpd    cbSeq
                bne     chd_no
                ldx     #diskBlkBuf
                leay    c_hd,pcr
                ldb     #CH_SIZE
chd_l           lda     ,x+
                sta     ,y+
                decb
                bne     chd_l
chd_ok          andcc   #$FE
                rts
chd_no          orcc    #1
                rts

; A = a kind -> X = where its bytes start, D = its length; carry set: not
; there, X = where the last one's end
c_find          pshs    a,u
                ldx     #0
                leau    c_hd+CH_TAB,pcr
                ldb     c_hd+CH_N,pcr
cfn_l           decb
                bmi     cfn_no
                lda     ,u
                cmpa    ,s
                beq     cfn_y
                pshs    b
                ldd     1,u
                leax    d,x
                puls    b
                leau    3,u
                bra     cfn_l
cfn_y           ldd     1,u
                andcc   #$FE
                leas    1,s
                puls    u,pc
cfn_no          orcc    #1
                puls    a,u,pc

; A = 0: from the file, 1: to it: c_cnt bytes at c_adr, from the place c_at
; on (all three move along). U kept. Carry set, X = the error
c_move          pshs    u
                sta     c_wr,pcr
cmv_l           ldd     c_cnt,pcr
                lbeq    cmv_ok
                ldb     c_at+1,pcr      ; as many as this sector has
                clra
                std     c_tmp,pcr
                ldd     #256
                subd    c_tmp,pcr
                cmpd    c_cnt,pcr
                bls     cmv_1
                ldd     c_cnt,pcr
cmv_1           std     c_n,pcr
                tst     c_wr,pcr        ; a whole sector to be written needs no
                beq     cmv_r           ;   reading
                tsta
                bne     cmv_c
cmv_r           ldb     c_at,pcr
                incb
                clra
                bsr     c_io
                bcs     cmv_x
cmv_c           ldx     #diskBlkBuf
                ldb     c_at+1,pcr
                abx
                ldu     c_adr,pcr
                tst     c_wr,pcr
                beq     cmv_g
                exg     x,u
cmv_g           ldb     c_n+1,pcr       ; (0: 256)
cmv_b           lda     ,x+
                sta     ,u+
                decb
                bne     cmv_b
                tst     c_wr,pcr
                beq     cmv_n
                ldb     c_at,pcr
                incb
                lda     #1
                bsr     c_io
                bcs     cmv_x
cmv_n           ldd     c_at,pcr
                addd    c_n,pcr
                std     c_at,pcr
                ldd     c_adr,pcr
                addd    c_n,pcr
                std     c_adr,pcr
                ldd     c_cnt,pcr
                subd    c_n,pcr
                std     c_cnt,pcr
                lbra    cmv_l
cmv_ok          andcc   #$FE
cmv_x           puls    u,pc

; A = 0 read, 1 write: the file's sector B, in diskBlkBuf. Y, U kept
c_io            pshs    y,u
                sta     c_op,pcr
                clra
                addd    c_lsn,pcr
c_iol           ldx     #diskBlkBuf     ; D = a sector of the drive
                tst     c_hy,pcr
                bne     cio_h
                tst     c_op,pcr
                bne     cio_w
                jsr     ReadLSN
                puls    y,u,pc
cio_w           jsr     WriteLSN
                puls    y,u,pc
cio_h           tfr     x,y             ; HyFS: past the view
                tfr     d,x
                ldd     bv_fs
                addd    #11             ; (rv_rawr; rv_raww is 3 on)
                tst     c_op,pcr
                beq     cio_1
                addd    #3
cio_1           pshs    d
                ldu     #1
                lda     sysDrv
                clrb
                jsr     [,s]
                leas    2,s             ; (the carry kept)
                puls    y,u,pc

; the call begins: the caller's drive and folder noted, the system drive
; selected, the file found (once while the module stays). A = cb_kinds' room.
; Carry set, X = INSUFF_SPACE: there is no such file
c_beg           sta     c_room,pcr
                lda     curDrive
                sta     c_cd,pcr
                ldd     rbf_dir
                std     c_dir,pcr
                lda     sysDrv
                cmpa    c_cd,pcr
                beq     cbg_1
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                bcs     cbg_no
cbg_1           ldd     c_lsn,pcr
                bne     cbg_ok
                lbsr    c_look
                bcc     cbg_ok
                tst     c_mk,pcr        ; not there: made, if something is to be
                beq     cbg_no          ;   kept in it
                bsr     c_make
                bcs     cbg_no
                lbsr    c_look
                bcs     cbg_no
cbg_ok          andcc   #$FE
                rts
cbg_no          ldx     #INSUFF_SPACE
                orcc    #1
                rts
; the file made, on a hard drive only (a system from before it, or without
; it). What File Tools gets lies on the stack: it runs where this does.
; Carry set: it could not be
c_make          ldb     sysDrv
                ldx     #driveType
                abx
                lda     ,x
                anda    #DRV_KIND
                beq     cmk_no          ; (the boot disk's drive)
                pshs    y,u
                lda     fh_desc         ; "Handles": let go again if it wasn't
                ldx     rbf_dir         ;   in before (20 pages on a stock
                pshs    a,x             ;   machine)
                leas    -20,s
                leax    s_path,pcr
                tfr     s,y
cmk_l           lda     ,x+
                sta     ,y+
                bne     cmk_l
                tfr     s,x
                ldb     #O_RDWR|O_CREAT
                TTY     TTY_OPEN
                bcs     cmk_e
                ldx     #0
                stx     ,s
                ldx     #$8000          ; 32K
                stx     2,s
                tfr     s,x
                pshs    a
                TTY     FD_FTRUNCATE
                tfr     cc,b
                puls    a
                pshs    b
                TTY     TTY_CLOSE
                puls    cc
cmk_e           leas    20,s            ; (the carry kept)
                puls    a,x
                pshs    cc
                stx     rbf_dir
                cmpa    #$FF
                bne     cmk_x
                ldx     #fh_desc
                jsr     md_free         ; (in its block: it stays)
cmk_x           puls    cc
                puls    y,u,pc
cmk_no          orcc    #1
                rts
s_path          fcc     "/System/Clipboard"
                fcb     0

; and ends (X kept)
c_end           pshs    x
                lda     c_cd,pcr
                cmpa    curDrive
                beq     cen_x
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                ldd     c_dir,pcr
                std     rbf_dir
cen_x           puls    x,pc

; the file looked for: the top folder, System, the entry, its run
c_look          clr     c_hy,pcr
                clr     c_op,pcr
                ldd     #0
                bsr     clk_rd
                bcs     clk_x
                ldd     diskBlkBuf+9    ; DD.DIR
                leau    s_sys,pcr
                bsr     c_srch
                bcs     clk_x
                leau    s_file,pcr
                bsr     c_srch
                bcs     clk_x
                bsr     clk_rd          ; its descriptor: its first run
                bcs     clk_x
                tst     diskBlkBuf+$10  ; (within 16 bits)
                bne     clk_no
                ldd     diskBlkBuf+$13
                cmpd    #2              ; (one sector and the first at least)
                blo     clk_no
                cmpd    #256
                bls     clk_1
                ldd     #256
clk_1           decb                    ; 1-255 sectors for the bytes
                tfr     b,a
                clrb
                std     c_cap,pcr
                ldd     diskBlkBuf+$11
                pshs    d
                ldd     bv_fs           ; is the drive HyFS's?
                beq     clk_2
                inc     c_hy,pcr
                ldd     #0
                bsr     clk_rd
                bcs     clk_2n
                ldd     diskBlkBuf
                cmpd    #$4879          ; "HyFS"
                bne     clk_2n
                ldd     diskBlkBuf+2
                cmpd    #$4653
                beq     clk_2
clk_2n          clr     c_hy,pcr
clk_2           puls    d
                std     c_lsn,pcr
                ldd     #0              ; (its first sector is not known)
                std     c_hd+CH_SEQ,pcr
                andcc   #$FE
clk_x           rts
clk_no          orcc    #1
                rts
clk_rd          pshs    y,u             ; D = a sector: read
                lbra    c_iol

; D = a folder's descriptor, U = a name (its last character's top bit set)
; -> D = that entry's descriptor. Carry set: not there. (The descriptor is
; read before each of its runs: HyFS knows a folder's sectors by it)
c_srch          std     c_fd,pcr
                lda     #$10
                sta     c_sg,pcr
csr_s           ldd     c_fd,pcr
                bsr     clk_rd
                bcs     clk_x
                ldx     #diskBlkBuf
                ldb     c_sg,pcr
                abx
                cmpb    #$F0
                bhs     clk_no
                ldd     3,x
                beq     clk_no
                std     c_tmp,pcr
                ldd     1,x
                std     c_n,pcr
csr_l           ldd     c_n,pcr
                bsr     clk_rd
                bcs     clk_x
                ldx     #diskBlkBuf
csr_e           pshs    x,u
csr_c           lda     ,u+
                cmpa    ,x+
                bne     csr_ne
                tsta
                bpl     csr_c
                puls    x,u
                ldd     30,x            ; (16 bits of it)
                andcc   #$FE
                rts
csr_ne          puls    x,u
                leax    32,x
                cmpx    #diskBlkBuf+256
                blo     csr_e
                ldd     c_n,pcr
                addd    #1
                std     c_n,pcr
                ldd     c_tmp,pcr
                subd    #1
                std     c_tmp,pcr
                bne     csr_l
                lda     c_sg,pcr
                adda    #5
                sta     c_sg,pcr
                bra     csr_s
s_sys           fcs     "System"
s_file          fcs     "Clipboard"

c_lsn           fdb     0               ; the file's first sector (0: not found
                                        ;   yet), the bytes it holds
c_cap           fdb     0
c_hy            fcb     0               ; on HyFS
c_op            fcb     0
c_mk            fcb     0               ; the file may be made
c_jmp           fdb     0
c_wr            fcb     0
c_cd            fcb     0               ; the caller's drive and folder
c_dir           fdb     0
c_room          fcb     0
c_left          fdb     0
c_at            fdb     0
c_cnt           fdb     0
c_adr           fdb     0
c_n             fdb     0
c_tmp           fdb     0
c_fd            fdb     0
c_sg            fcb     0
c_hd            zmb     CH_SIZE         ; the first sector's beginning
                fcb     0,0,0
mod_end         equ     *
                end
