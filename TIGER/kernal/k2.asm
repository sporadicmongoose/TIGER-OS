; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; k2.asm - the Kernal in two parts (2026-12-28; docs/kernal-parts.md).
;
; Part 2 is kept outside the 64K, in pieces of K2_SIZE bytes, each assembled
; for one place: the frame, K2_FRAME. A call of one goes through a stub here,
; two bytes in k2_st; k2_go brings the piece into the frame if another is
; there, and puts that one back when the call returns, so a piece that waits
; for a call always finds itself again. So:
;   - a piece keeps no variables: they are lost when it is read again. They
;     are in this file;
;   - nobody holds an address in a piece (a vector, an icon's routine) but
;     that of its stub;
;   - nothing an interrupt runs, or reading a sector needs, is in one.
; tools/k2split.py checks all three when the Kernal is built.
;
; The pieces: 0 dialog boxes and ErrorBox (dlgbox.asm), in the frame at start;
; 1 folders, the allocation map and record files (dirs.asm). Each begins with a table of
; LBRAs in the order of its stubs, and ends with 'K' and its number.
;
; Where they are is found at start-up (apps/kpart2.asm, "Kernal Part 2"),
; one after the other, 0 first:
;   k2_src  0: not known yet; only the piece in the frame can be called
;           1: on the system drive, a HyFS volume, from sector k2_adr on
;           2: in extended RAM's block k2_blk (a paging window's value), at
;           k2_adr; or, with k2_blk 0, in the pool there is only the piece that
;           isn't in the frame, and they change places (a stock 64K started
;           from a floppy: made for two pieces)
;----------------------------------------------------------------------
K2_SIZE         equ     2048            ; whole sectors

k2_st
k_DoDlgBox      bsr     k2_go           ; piece 0
k_RstrFrmDialogue bsr   k2_go
db_key          bsr     k2_go
db_gskey        bsr     k2_go
db_sysop        bsr     k2_go
db_sys          bsr     k2_go
k_ErrorBox      bsr     k2_go
k_ErrorText     bsr     k2_go
k2_st1
k_Get1stDirEntry bsr    k2_go           ; piece 1
k_GetNxtDirEntry bsr    k2_go
k_DirSeek       bsr     k2_go
k_GetDirHead    bsr     k2_go
k_PutDirHead    bsr     k2_go
k_CalcBlksFree  bsr     k2_go
k_FindBAMBit    bsr     k2_go
k_SetNextFree   bsr     k2_go
k_FreeBlock     bsr     k2_go
k_BlkAlloc      bsr     k2_go
k_NxtBlkAlloc   bsr     k2_go
k_OpenRecordFile
                bsr     k2_go
k_CloseRecordFile
                bsr     k2_go
k_UpdateRecordFile
                bsr     k2_go
k_PointRecord   bsr     k2_go
k_NextRecord    bsr     k2_go
k_PreviousRecord
                bsr     k2_go
k_ReadRecord    bsr     k2_go

; the stack here: the stub's return, the caller's. Every register reaches the
; routine, and its caller again, as it was
k2_go           leas    -3,s
                pshs    cc,d,x          ; CC A B X, 3 spare, the stub's (8), the
                ldd     8,s             ;   caller's (10)
                subd    #k2_st+2        ; (B: 2 x the stub's number)
                clra
                cmpb    #k2_st1-k2_st
                blo     k2g_1
                inca
                subb    #k2_st1-k2_st
k2g_1           ldx     #K2_FRAME       ; its LBRA: 3 x the number in the piece
                abx
                lsrb
                abx
                cmpa    k2_cur
                bne     k2g_2
                stx     8,s             ; there: on to it
                puls    cc,d,x
                leas    3,s
                rts
k2g_2           ldb     k2_cur          ; another: the routine, k2_ret, the one
                stx     5,s             ;   to put back
                ldx     #k2_ret
                stx     7,s
                stb     9,s
                bsr     k2_in
                bcs     k2g_e
                puls    cc,d,x,pc
k2g_e           stx     3,s             ; it can't be read: carry set, X = why
                lda     #CANCEL         ;   (a box: as if Cancel were pressed)
                tst     k2_want
                bne     k2g_e1
                sta     <r0L
k2g_e1          lda     ,s
                ora     #CC_C
                sta     ,s
                puls    cc,d,x
                leas    4,s             ; (on to k2_ret: the frame as it was)
k2_ret          pshs    cc,a            ; the routine's RTS: the piece that was
                lda     2,s             ;   there before
                bsr     k2_in
                bcs     k2_dead
                puls    cc,a
                leas    1,s
                rts
k2_dead         ldb     #10             ; (its code is needed to go on at all)
k2d_l           lda     2,s
                bsr     k2_in
                bcc     k2d_x
                decb
                bne     k2d_l
                jmp     k_warm
k2d_x           puls    cc,a
                leas    1,s
                rts

; k2_in: piece A into the frame, unless it is there. Carry set: X = the error
; (X changed only then); every other register kept
k2_in           cmpa    k2_cur
                bne     k2i_go
                andcc   #~CC_C
                rts
k2i_go          pshs    d,x,y,u
                sta     k2_want
                ldb     #K2_SIZE/256
                mul                     ; its first page
                ldx     k2_adr
                lda     k2_src
                lbeq    k2i_no
                clr     k2_cur          ; (neither, until it is all there)
                com     k2_cur
                deca
                beq     k2i_dk
                ldu     #K2_FRAME       ; in memory
                tfr     b,a
                clrb
                tst     k2_blk
                beq     k2i_x
                leax    d,x
                ldb     win3
                pshs    b
                lda     k2_blk
                sta     win3
                sta     WIN_TR
k2i_l           ldd     ,x++
                std     ,u++
                ldd     ,x++
                std     ,u++
                cmpu    #K2_FRAME+K2_SIZE
                blo     k2i_l
                puls    b
                stb     win3
                stb     WIN_TR
                bra     k2i_ck
k2i_x           ldy     ,u              ; in the pool: the one in the frame goes
                ldd     ,x              ;   where the other was
                sty     ,x++
                std     ,u++
                cmpu    #K2_FRAME+K2_SIZE
                blo     k2i_x
                bra     k2i_ck
k2i_dk          abx                     ; on the system's HyFS volume
                lda     curDrive
                pshs    a
                lda     sysDrv
                pshs    x
                lbsr    k_SetDevice
                puls    d
                ldx     #K2_FRAME
k2i_s           pshs    d,x
                lbsr    rrl_1
                puls    d,u
                bcs     k2i_er
                addd    #1
                leax    256,u
                cmpx    #K2_FRAME+K2_SIZE
                blo     k2i_s
k2i_er          pshs    cc,x
                lda     3,s
                lbsr    k_SetDevice
                puls    cc,x
                leas    1,s
                bcs     k2i_e
k2i_ck          lda     k2_want         ; all of it, and that one?
                ldx     K2_FRAME+K2_SIZE-2
                cmpx    #'K*256
                blo     k2i_no
                cmpa    K2_FRAME+K2_SIZE-1
                bne     k2i_no
                sta     k2_cur
                andcc   #~CC_C
                puls    d,x,y,u,pc
k2i_no          ldx     #FILE_NOT_FOUND
k2i_e           stx     2,s
                orcc    #CC_C
                puls    d,x,y,u,pc

k2_cur          fcb     0               ; the piece in the frame
k2_want         fcb     0
k2_src          fcb     0
k2_adr          fdb     0
k2_blk          fcb     0
k2_id           fdb     0               ; the pieces' sum (tools/k2split.py)

; copy B bytes from X to U
db_copy         lda     ,x+
                sta     ,u+
                decb
                bne     db_copy
                rts


; the dialog boxes' variables
db_fi           fcb     0
db_on           fcb     0
db_sp           fdb     0
db_ptr          fdb     0
db_shad         fcb     0
db_scl          fcb     0               ; a default box: x positions scaled
db_bold         fcb     0               ; (db_fit: measuring bold text)
db_top          fcb     0
db_bot          fcb     0
db_left         fdb     0
db_right        fdb     0
db_t_cmd        fcb     0
db_t_pic        fdb     0
db_t_w          fcb     0               ; width, then height
db_t_h          fcb     0
db_t_rtn        fdb     0
db_sv_mon       fcb     0
db_sv_itab      fdb     0
db_sv_dbo       fcb     0
db_sv_pat       fdb     0
db_sv_isf       fcb     0
                                        ; (db_sv_vec, db_sv_font: memmap.inc, 0.714)
db_cmds         zmb     DB_MAXIC
                                        ; (db_itab: include/memmap.inc, 0.713)

; DBGETFILES state
db_sv_r5        fdb     0
db_sv_r7        fdb     0
db_sv_r10       fdb     0
; the folders'
gds_m           fcb     0
gde_ok          fcb     0               ; the walk: of a folder still as it was,
gde_pos         fcb     0               ;   at this entry,
gde_drv         fcb     0               ;   on this drive,
gde_did         fdb     0               ;   this disk,
gde_dir         fdb     0               ;   this folder
gds_n           fcb     0
gds_c           fcb     0
gde_n           fcb     0
gde_i           fcb     0
gde_k           fdb     0               ; an OS-9 file: CBM type, module type
gde_ty          fcb     0
gde_p           fdb     0
                                        ; (gde_tab: include/memmap.inc, 0.714)
gde_more        fcb     0               ; (0.569) the scan stopped short
gde_ry          fcb     0               ;   at this entry offset,
gde_sl          fdb     0               ;   this sector,
gde_sn          fdb     0               ;   these left
gde_seg         fcb     0               ; (0.620) the next segment's offset

;----------------------------------------------------------------------
; The frame, with piece 0
;----------------------------------------------------------------------
K2_FRAME        equ     *
k2_t0           lbra    d_DoDlgBox
                lbra    d_Rstr
                lbra    d_key
                lbra    d_gskey
                lbra    d_sysop
                lbra    d_sys
                lbra    d_ErrorBox
                lbra    d_ErrorText
                include "dlgbox.asm"
k2_end0         equ     *
                zmb     K2_FRAME+K2_SIZE-2-*
                fcb     'K,0
