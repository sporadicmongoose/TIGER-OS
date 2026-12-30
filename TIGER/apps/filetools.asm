; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; filetools.asm - "File Tools" (0.535): MakeDir and MoveFile, moved out of
; the Kernal to make room for the UI (2026-11-08), in a module of
; their own so the Toolkit (GetString's home) does not grow. The Kernal's
; jump table entries load it the first time either is called
; (kernal/toolstub.asm, ft_desc); EnterDeskTop lets it go, as the others.
; Its one routine runs call tkIx/3: 0 MakeDir, 1 MoveFile. Their variables
; stay in the Kernal (tksyms.inc).
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "tksyms.inc"
                include "geosapi.inc"
                include "geosvars.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     ft_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "File Tools"
ft_exports      fdb     ft_main

; ft_main: to the call's LBRA in ft_tab, every register as it came
; (2026-12-15) the routine called, not jumped to, with ft_busy counted
; round it, so the Kernal never lets File Tools go while it runs
ft_main         inc     ft_busy
                pshs    d,x
                ldb     ft_busy         ; (which of the caller's registers
                                        ;   name memory: for
                decb                    ;   drivers/hyborrow.asm)
                bne     ftm_0
                ldb     tkIx
                leax    ftm_m-1,pcr
ftm_d           leax    1,x
                subb    #3
                bpl     ftm_d
                ldb     ,x
                stb     bw_ix
ftm_0           ldb     tkIx            ; (2026-12-21) the call's number kept:
                pshs    b               ;   HyFS's writer, loaded first, may
                lbsr    ft_hy0          ;   call File Tools on the way (the
                puls    b               ;   search path), which sets tkIx
                leax    ft_tab,pcr      ;   and ft_tgt anew
                abx
                stx     ft_tgt,pcr
                puls    d,x
                jsr     [ft_tgt,pcr]
                pshs    cc,a
                lda     ft_busy         ; (the outermost call: let go)
                cmpa    #1
                bne     ftm_2
                lbsr    ft_hy1
ftm_2           dec     ft_busy
                bne     ftm_3
                tst     bw_n            ; (2026-12-27) pages of the program lent
                beq     ftm_3           ;   for this call: back, by the Kernal
                puls    cc,a            ;   (this module may be in them)
                jmp     bw_put
ftm_3           puls    cc,a,pc
ft_tgt          fdb     0
; the registers each call reads the caller's memory by: r0 $80, r6 $40, r9
; $20, r7 for r2 bytes $10 (drivers/hyborrow.asm leaves those pages alone)
ftm_m           fcb     $80,$40,$C0,0   ; MakeDir, MoveFile, RenameFile, the path
                fcb     $F0,$F0,$F0,$F0,$F0 ; the records
                fcb     $80,$20,0,$50,$30 ; DeleteFile, FreeFile, FindFTypes, DupFile,
                                        ;   SaveFile
                fcb     $A0,0,0         ; BldGDirEntry, GetFreeDirBlk, SwapScan
                fcb     0,0,0,0
                fcb     $80,$80         ; FdMake, FdSize

;----------------------------------------------------------------------
; (2026-12-21) a call on a HyFS drive of 256-byte clusters (the HyFS
; module's rv_isw) that may write: the "HyFS Write" module loaded for it
; (drivers/hyfswrite.asm), and given to the HyFS module (hw_ptr, its +9); after
; it, taken back and let go. Every register kept. Not for 3 (the search
; path), 11 (FindFTypes), 14 (BldGDirEntry), 16 (SwapScan): they only read,
; and the deskTop calls them as it starts, when memory is short.
;----------------------------------------------------------------------
ft_hy0          pshs    d,x,y,u
                ldu     bv_fs
                beq     fh0_x
                jsr     6,u
                bne     fh0_x
                ldb     tkIx
                cmpb    #3*3
                beq     fh0_x
                cmpb    #11*3
                beq     fh0_x
                cmpb    #14*3
                beq     fh0_x
                cmpb    #16*3
                beq     fh0_x
                cmpb    #21*3           ; (FdMake, FdSize: as the others)
                bhs     fh0_w
                cmpb    #17*3           ; (2026-12-27) the writer is in the
                bhs     fh0_h           ;   block HyFS has of its own (MOOH,
fh0_w           tst     23,u            ;   Color Computer 3): nothing to load
                bne     fh0_x
fh0_h           ldx     #hw_desc        ; (2026-12-22: the Kernal's, so a
                cmpb    #17*3           ;   File Tools loaded again finds it)
                blo     fh0_d
                cmpb    #21*3
                bhs     fh0_d
                leax    s_hmmod,pcr     ; (2026-12-26) 17-20: "HyFS Memory",
                stx     hm_dsc+2,pcr    ;   the temporary files' calls (loaded
                leax    hm_dsc,pcr      ;   and let go inside the call: its
fh0_d           stx     ft_hwd,pcr      ;   descriptor here)
                lda     ,x
                cmpa    #$FF
                bne     fh0_s           ; (loaded: an outer call's)
                lda     curDrive        ; (loading reads the system drive:
                ldx     rbf_dir         ;   this drive and its folder kept)
                pshs    a,x
                clra                    ; loaded; its routine with A = 0
                bsr     fh0_go
                pshs    cc
                lda     1,s
                jsr     SetDevice
                ldx     2,s
                stx     rbf_dir
                puls    cc
                leas    3,s
                bcs     fh0_x           ; (no room: writes refused)
fh0_s           ldx     ft_hwd,pcr      ; given to the HyFS module (its
                ldu     bv_fs           ;   hw_ptr, +9)
                stx     9,u
fh0_x           puls    d,x,y,u,pc
fh0_go          pshs    d,x,y,u
                clrb
                ldx     ft_hwd,pcr
                jmp     md_go
ft_hy1          pshs    d,x,y,u
                ldx     ft_hwd,pcr
                beq     fh1_x
                lda     ,x
                cmpa    #$FF
                beq     fh1_x
                ldu     bv_fs           ; taken back
                ldx     #0
                stx     9,u
                ldx     ft_hwd,pcr
                jsr     md_free
fh1_x           puls    d,x,y,u,pc
ft_hwd          fdb     0               ; the writer's descriptor in use
hm_dsc          fcb     $FF,1           ; (2026-12-26) "HyFS Memory"
                fdb     0               ;   (its name put in by ft_hy0)
                fdb     0
s_hmmod         fcn     "HyFS Memory"

ft_tab          lbra    tk_mkdir        ; 0: MakeDir
                lbra    tk_movef        ; 1: MoveFile
                lbra    tk_rename       ; 2: RenameFile (0.544)
                lbra    tk_spbuild      ; 3: the search path (0.554)
                lbra    tk_delrec       ; 4: DeleteRecord (0.554)
                lbra    tk_insrec       ; 5: InsertRecord
                lbra    tk_apprec       ; 6: AppendRecord
                lbra    tk_wrrec        ; 7: WriteRecord (0.579)
                lbra    tk_newrec       ; 8: a new, empty record file (0.590)
                lbra    tk_delfile      ; 9: DeleteFile (0.598)
                lbra    tk_freefile     ; 10: FreeFile (0.598)
                lbra    tk_fftypes      ; 11: FindFTypes (0.600)
                lbra    tk_dupfile      ; 12: DupFile (2026-12-28, out of the Toolkit)
                lbra    tk_save         ; 13: SaveFile, SetGDirEntry (2026-12-28)
                lbra    tk_bldgde       ; 14: BldGDirEntry (out of the Kernal in 0.600)
                lbra    tk_getfdb       ; 15: GetFreeDirBlk
                lbra    tk_swapscan     ; 16: SwapScan (0.743)
                lbra    tk_hytemp       ; 17: HyTemp (2026-12-26: HyFS's own
                lbra    tk_hygrow       ; 18: HyGrow   calls, memory backed by
                lbra    tk_hyruns       ; 19: HyRuns   temporary files; the
                lbra    tk_hydel        ; 20: HyDel    memory manager's, private)
                lbra    tk_fdmake       ; 21: FdMake (2026-12-29: Handles', apps/
                lbra    tk_fdsize       ; 22: FdSize   fdlib.asm, private)

;----------------------------------------------------------------------
; (2026-12-26) HyFS's own calls on the current drive (docs/hyfs.md,
; "Temporary files"; the HyFS Write module's hy_*): the registers as the
; caller left them, the results back in them. Carry set, X = the error
; (WR_PR_ON: not a HyFS drive of 256-byte clusters, or no room to load
; the writer).
;   17 HyTemp  -> B:X = a new temporary file
;   18 HyGrow  A = record, B:X = the file, Y = clusters to add (unwritten)
;   19 HyRuns  A = record, B:X, Y = a buffer, U = its room -> U = the runs
;              (6 bytes: first LSN 3, sectors 3, bit 23 unwritten)
;   20 HyDel   B:X: deleted at once, no Trash
;----------------------------------------------------------------------
tk_hytemp       pshs    d,x,y,u
                lda     #4
                bra     tk_hy
tk_hygrow       pshs    d,x,y,u
                lda     #5
                bra     tk_hy
tk_hyruns       pshs    d,x,y,u
                lda     #6
                bra     tk_hy
tk_hydel        pshs    d,x,y,u
                lda     #7
tk_hy           leax    ,s              ; (the registers, read and written)
                ldu     bv_fs
                beq     tkh_n
                jsr     17,u
                bcs     tkh_e
                puls    d,x,y,u
                andcc   #$FE
                rts
tkh_n           ldx     #WR_PR_ON
tkh_e           stx     2,s
                puls    d,x,y,u
                orcc    #1
                rts

;----------------------------------------------------------------------
; SwapScan (TIGER; moved here from the Kernal in 0.743 for its room): the
; current drive's disk (opened) is looked at for a swap file (".swap" in
; its root, one segment, "TIGERSWP" 1): its slots into the Kernal's swap
; pool (sw_tab). Carry clear.
;----------------------------------------------------------------------
SW_ENT          equ     8
SW_DRV          equ     0
SW_DSK          equ     1
SW_LSN          equ     3
SW_SLOTS        equ     5
SW_FD           equ     6
tk_swapscan     pshs    u
                lbsr    fsw_ent
                lda     SW_DRV,x        ; this disk seen already: nothing to do
                cmpa    #$FF
                beq     fsws_go
                ldd     SW_DSK,x
                cmpd    curDirHead+RBF_DD_DSK
                lbeq    fsws_x
fsws_go          lda     #$FE            ; looked at, none (until found)
                sta     SW_DRV,x
                                        ; (0.574; coding rule 13,
                                        ;   2026-11-11: with extended RAM a
                                        ;   swap file is the overflow past
                                        ;   it; before, it was not looked at)
                ldb     swOnly          ; a hard drive: its swap file only
                bmi     fsws_ok          ;   (0.545; 2026-11-09)
                cmpb    curDrive
                beq     fsws_ok
fsws_no          lbra    fsws_x
fsws_ok
                ldd     curDirHead+RBF_DD_DSK
                std     SW_DSK,x
                ldd     rbf_dir         ; (the folder now, kept)
                pshs    d
                jsr     cd_ent          ; look in the root: this drive's
                ldd     2,x             ;   folder entry says root for the
                pshs    d               ;   FindFile (its mount takes it)
                clr     2,x
                clr     3,x
                leax    fsw_name,pcr
                stx     <r6
                jsr     k_FindFile
                pshs    cc
                jsr     cd_ent
                ldd     1,s
                std     2,x
                ldd     3,s
                std     rbf_dir
                puls    cc
                leas    4,s
                bcs     fsws_x           ; no swap file: fine
                ldd     f_cur_fd        ; its descriptor: one segment?
                lbsr    r_s
                bcs     fsws_x
                ldd     rbf_scratch+RBF_FD_SEG+5+3 ; a second segment: not
                bne     fsws_x                      ;   usable as swap
                ldd     rbf_scratch+RBF_FD_SEG+3   ; its length (sectors)
                pshs    d
                ldd     rbf_scratch+RBF_FD_SEG+1   ; the header
                pshs    d
                lbsr    r_s
                puls    d,u             ; D header LSN, U length
                bcs     fsws_x
                ldx     #rbf_scratch    ; "TIGERSWP", version 1
                leay    fsw_magic,pcr
                pshs    d
                ldb     #9
fsws_m           lda     ,x+
                cmpa    ,y+
                bne     fsws_bad
                decb
                bne     fsws_m
                puls    d
                pshs    d               ; slots: at most 255, and as many as
                lda     rbf_scratch+9   ;   its length holds (32 sectors each)
                beq     fsws_lo
                lda     #$FF
                bra     fsws_s
fsws_lo          lda     rbf_scratch+10
fsws_s           pshs    a
                tfr     u,d             ; (length - 1) / 32
                subd    #1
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
                tsta
                bne     fsws_c           ; 256 or more: the header's count
                cmpb    ,s
                bhs     fsws_c
                stb     ,s
fsws_c           lbsr    fsw_ent
                puls    a
                sta     SW_SLOTS,x
                puls    d
                addd    #1              ; slot 0 follows the header
                std     SW_LSN,x        ; (its disk ID: stored at fsws_go)
                ldd     f_cur_fd
                std     SW_FD,x
                lda     curDrive
                sta     SW_DRV,x
fsws_x           andcc   #~CC_C
                puls    u,pc
fsws_bad         puls    d
                bra     fsws_x

fsw_ent         ldb     curDrive        ; X -> this drive's swap pool entry
                andb    #3
                lda     #SW_ENT
                mul
                ldx     #sw_tab
                abx
                rts
fsw_name        fcc     ".swap"
                fcb     0
fsw_magic       fcc     "TIGERSWP"
                fcb     1


;----------------------------------------------------------------------
; MakeDir (TIGER; moved here from the Kernal in 0.535 to make room for the
; UI): r0 = a name (zero-terminated, up to 28): a folder in the current
; directory - an RBF directory: its descriptor (attributes $BF, owner 0,
; dated by the clock) and 4 sectors, the first holding "." (itself) and
; ".." (the current directory). Carry set, X = the error (NAME_EXISTS,
; DIR_FULL, INSUFF_SPACE, a disk error). Its variables stay in the Kernal.
;----------------------------------------------------------------------
tk_mkdir        pshs    u,y
                ldx     <r0
                stx     md_name
                stx     <r6
                jsr     k_FindFile      ; (mounts it)
                ldx     md_name         ; (2026-12-29: the name in this folder
                lbsr    nm_here         ;   only: FindFile's path ends in the
                bcs     md_new          ;   top one, and a name there was taken
                                        ;   everywhere)
                ldx     #NAME_EXISTS
                lbra    md_err
md_new
                lbsr    al_5            ; its descriptor and 4 sectors
                lbcs    md_err
                lbsr    c_d             ; the first sector: . and ..
                lda     #$AE
                sta     diskBlkBuf
                ldd     md_l
                std     diskBlkBuf+RBF_DIR_FD+1
                ldd     #$2EAE
                std     diskBlkBuf+RBF_DIR_ENT
                ldd     rbf_dir
                std     diskBlkBuf+RBF_DIR_ENT+RBF_DIR_FD+1
                ldd     md_l+2
                lbsr    w_d
                lbcs    md_err
                lbsr    c_d             ; the other three: empty
                ldy     #md_l+4
md_ws           ldd     ,y++
                lbsr    w_d
                lbcs    md_err
                cmpy    #md_l+10
                blo     md_ws
                lda     #$BF            ; the descriptor: a directory's, 64
                sta     nr_att,pcr      ;   bytes long
                ldd     #64
                std     nr_siz,pcr
md_fdw          lbsr    c_d
                lda     nr_att,pcr
                sta     diskBlkBuf+RBF_FD_ATT
                ldx     #diskBlkBuf+RBF_FD_DAT
                jsr     md_date
                lda     #1
                sta     diskBlkBuf+RBF_FD_LNK
                ldd     nr_siz,pcr
                std     diskBlkBuf+RBF_FD_SIZ+2
                ldx     #diskBlkBuf+13  ; FD.Creat: year, month, day (md_date
                jsr     md_date         ;   writes 5: the 2 past it cleared)
                clr     diskBlkBuf+RBF_FD_SEG
                clr     diskBlkBuf+RBF_FD_SEG+1
                ldx     #diskBlkBuf+RBF_FD_SEG ; its sectors, joined where
                ldy     #md_l+2         ;   they follow each other
                ldd     ,y++
                std     1,x
                ldd     #1
                std     3,x
md_sg           cmpy    #md_l+10
                bhs     md_sgx
                ldd     1,x
                addd    3,x
                cmpd    ,y
                beq     md_sgj
                leax    5,x
                ldd     ,y
                std     1,x
                ldd     #0
                std     3,x
md_sgj          ldd     3,x
                addd    #1
                std     3,x
                leay    2,y
                bra     md_sg
md_sgx          ldd     md_l
                lbsr    w_d
                bcs     md_err
                ldx     md_name         ; its entry here
                ldd     md_l
                jsr     f_put_ent
                bcs     md_err
ft_ok           ldx     #0              ; (done: Y and U back, no error)
                andcc   #~CC_C
                puls    u,y,pc
md_err          orcc    #CC_C
                puls    u,y,pc
nr_att          fcb     0
nr_siz          fdb     0

;----------------------------------------------------------------------
; A new record file (0.590; TigerWRITE's file > new, the first program to
; make a file of its own): r0 = its name (zero-terminated, up to 16), r2L
; = its GEOS type, r1 = what goes into its header block: (offset, length,
; bytes) again and again, ended by a 0. Made in the current directory: its
; descriptor and 4 sectors - TIGER's block of the name and type, the
; header block, the record table (empty: no records). Carry set, X = the
; error (NAME_EXISTS, DIR_FULL, INSUFF_SPACE, a disk error).
;----------------------------------------------------------------------
tk_newrec       pshs    u,y
                ldx     <r0
                stx     md_name
                stx     <r6
                lda     <r2L
                sta     nr_typ,pcr
                ldx     <r1
                stx     nr_pl,pcr
                jsr     k_FindFile      ; (mounts it, too)
                bcs     nr_new
                ldx     #NAME_EXISTS
                lbra    md_err
nr_new          lbsr    al_5
                lbcs    md_err
                lbsr    c_d             ; TIGER's block: "GEO", a record file,
                ldd     #$4745
                std     diskBlkBuf
                lda     #$4F
                sta     diskBlkBuf+2
                lda     #1
                sta     diskBlkBuf+3
                sta     diskBlkBuf+4
                sta     diskBlkBuf+5+21 ; (VLIR)
                lda     #$83
                sta     diskBlkBuf+5
                ldx     md_name
                ldy     #diskBlkBuf+5+3
                lbsr    gn_put
                lda     nr_typ,pcr
                sta     diskBlkBuf+5+22
                ldx     #diskBlkBuf+5+23
                jsr     md_date
                ldd     #4              ; (its size: 4 blocks)
                std     diskBlkBuf+5+28
                ldd     md_l+2
                lbsr    w_d
                lbcs    md_err
                lbsr    c_d             ; the header block
                lda     #$FF
                sta     diskBlkBuf+1
                ldu     nr_pl,pcr
nr_p            ldb     ,u+
                beq     nr_pe
                ldx     #diskBlkBuf
                abx
                ldb     ,u+
nr_c            lda     ,u+
                sta     ,x+
                decb
                bne     nr_c
                bra     nr_p
nr_pe           ldd     md_l+4
                lbsr    w_d
                lbcs    md_err
                lbsr    c_d             ; the record table: two sectors
                ldd     md_l+6
                lbsr    w_d
                lbcs    md_err
                ldd     md_l+8
                lbsr    w_d
                lbcs    md_err
                lda     #$03            ; its descriptor: a file's, 1024 bytes
                sta     nr_att,pcr
                ldd     #$0400
                std     nr_siz,pcr
                lbra    md_fdw
nr_typ          fcb     0
nr_pl           fdb     0


;----------------------------------------------------------------------
; MoveFile (TIGER; moved here from the Kernal in 0.535): r6 = a name in the
; current directory, D = a directory's FD LSN: its entry moved there (the
; file itself stays where it is). A folder moved gets its ".." pointed at
; its new place; a folder cannot go into itself. Carry set, X = the error
; (NAME_EXISTS, DIR_FULL, ...). Its variables stay in the Kernal.
;----------------------------------------------------------------------
tk_movef        pshs    u,y
                std     mv_to
                jsr     k_FindFile      ; the entry: where it is
                lbcs    mv_x
                lbsr    ft_wp           ; (0.705) not a protected file
                lbcs    mv_x
                ldd     f_cur_fd
                std     md_fd
                cmpd    mv_to
                lbeq    mv_bad
                ldd     f_cur_dir_lsn
                std     mv_sec
                lda     f_cur_dir_off
                sta     mv_off
                ldd     rbf_dir         ; there: no such name yet (FindFile
                std     mv_from         ;   mounts the disk, which takes the
                jsr     cd_ent          ;   drive's folder from cd_tab: so
                ldd     ,x              ;   the target goes there for it)
                std     mv_cd
                ldd     2,x
                std     mv_cd+2
                ldd     curDirHead+RBF_DD_DSK
                std     ,x
                ldd     mv_to
                std     2,x
                ldd     mv_to           ; (that folder only: FindFile's path
                jsr     ff_dir          ;   found USER's copy, 0.6)
                pshs    cc
                jsr     cd_ent
                ldd     mv_cd
                std     ,x
                ldd     mv_cd+2
                std     2,x
                ldd     mv_from
                std     rbf_dir
                puls    cc
                lbcc    mv_ex
                bsr     mv_in           ; (2026-12-28) not into a folder that
                lbcs    mv_x            ;   is inside it
                ldd     md_fd           ; a folder: its .. is the new place
                lbsr    r_s
                lbcs    mv_x
                tst     rbf_scratch+RBF_FD_ATT
                bpl     mv_1
                jsr     rbf_up          ; (2026-12-29: a HyFS folder has no "..":
                bne     mv_1            ;   its second file's entry was spoilt)
                ldd     rbf_scratch+RBF_FD_SEG+1
                std     mv_t
                lbsr    r_s
                lbcs    mv_x
                ldd     mv_to
                std     rbf_scratch+RBF_DIR_ENT+RBF_DIR_FD+1
                ldd     mv_t
                lbsr    w_s
                lbcs    mv_x
mv_1            ldd     mv_from         ; (where it came from: stamped)
                std     mv_org
                ldd     mv_to           ; the entry there
                std     rbf_dir
                ldx     <r6
                ldd     md_fd
                jsr     f_put_ent
                pshs    cc
                ldd     mv_from
                std     rbf_dir
                puls    cc
                bcs     mv_x
                ldd     mv_from         ; and not here. (2026-12-28) Its folder's
                lbsr    r_s             ;   descriptor read first: HyFS then knows
                ldd     mv_sec          ;   the block. It kept 16; forgotten, a
                lbsr    r_d             ;   block is known by its first file, and
                                        ;   if that is the one just moved, the
                                        ;   folder was overwritten as data
                bcs     mv_x
                ldx     #diskBlkBuf
                ldb     mv_off
                abx
                ldb     #RBF_DIR_ENT
mv_c            clr     ,x+
                decb
                bne     mv_c
                ldd     mv_sec
                lbsr    w_d
                bcs     mv_x
                lbra    ft_ok
; the way up from mv_to: carry set, X = the error if md_fd is on it
mv_in           ldd     mv_to
mvi_l           cmpd    md_fd
                beq     mvi_no
                cmpd    rbf_root_fd
                beq     mvi_ok
                std     mv_t
                lbsr    r_s
                bcs     mvi_x
                jsr     rbf_up
                bne     mvi_u
                ldd     rbf_scratch+RBF_FD_SEG+1
                lbsr    r_s
                bcs     mvi_x
                ldd     rbf_scratch+RBF_DIR_ENT+RBF_DIR_FD+1 ; its ".."
mvi_u           cmpd    mv_t            ; (the top's is itself)
                bne     mvi_l
mvi_ok          andcc   #~CC_C
mvi_x           rts
mvi_no          ldx     #IN_ITSELF
                orcc    #CC_C
                rts

mv_ex           ldx     #NAME_EXISTS
                bra     mv_e
mv_bad          ldx     #IN_ITSELF
mv_e            orcc    #CC_C
mv_x            puls    u,y,pc


;----------------------------------------------------------------------
; RenameFile (GEOS 1-332; moved here from the Kernal in 0.544 to make room
; for the per-drive disk drivers): r6 = the file, r0 = its new name
;----------------------------------------------------------------------
tk_rename       pshs    u
                jsr     k_FindFile
                bcs     rn_err
                lbsr    ft_wp           ; (0.705) not a protected file
                bcs     rn_err
                ldd     f_cur_fd        ; (2026-12-28) the name another file's:
                pshs    d               ;   no
                ldx     <r0
                lbsr    nm_here
                puls    d               ; (the carry kept)
                bcs     rn_new
                cmpd    f_cur_fd        ; (its own, in other letters: yes)
                beq     rn_new
                ldx     #NAME_EXISTS
                orcc    #CC_C
                bra     rn_err
rn_new          jsr     k_FindFile
                bcs     rn_err

                ; Update name in directory sector
                ldd     f_cur_dir_lsn
                lbsr    r_d
                bcs     rn_err

                clra
                ldb     f_cur_dir_off
                ldy     #diskBlkBuf
                leay    d,y             ; Y -> directory entry name
                ldx     <r0             ; new name
                ldb     #28
rn_cp           lda     ,x+
                beq     rn_last
                sta     ,y+
                decb
                bne     rn_cp
rn_last         lda     -1,y
                ora     #$80            ; bit 7 on last char
                sta     -1,y

                ldd     f_cur_dir_lsn
                lbsr    w_d
                bcs     rn_err

                ; If GEOS file, also update name in Block 0 container
                tst     f_is_geos
                beq     rn_ok
                ldd     rbf_scratch+RBF_FD_SEG+1 ; block 0 LSN
                lbsr    r_d
                bcs     rn_ok
                ldx     <r0             ; new name
                ldy     #diskBlkBuf+GEO_HDR_OFF+3
                lbsr    gn_put
rn_gwr          ldd     rbf_scratch+RBF_FD_SEG+1
                lbsr    w_d

rn_ok           ldx     #0
                andcc   #~CC_C
                puls    u,pc

rn_err          puls    u,pc

;----------------------------------------------------------------------
; the search path (0.554; 2026-11-09), for the Kernal's FindFile
; and FindFTypes (kernal/files.asm sp_get: once a disk): ffs_tab, the FD
; LSNs of System, System/Libraries, System/Drivers, System/Fonts, USER,
; Applications, USER/Applications, then (the system drive only) up to
; three folders USER/.profile names, one a line from the top
; ("USER/Tools"); a missing one, or a missing or damaged profile, passed
; over: the system's path alone
;----------------------------------------------------------------------
SPN             equ     10
tk_spbuild      pshs    u
                jsr     rbf_mount       ; (the drive's own disk again: File
                lbcs    spb_x           ;   Tools came from the system's)
                leax    s_sys,pcr       ; System and its folders
                lbsr    spb_root
                bcs     spb_u
                std     ffs_tab
                leay    s_lib,pcr
                ldu     #ffs_tab+2
spb_s           tst     ,y
                beq     spb_u
                ldx     ffs_tab
                tfr     y,d
                pshs    y,u
                jsr     ff_in
                puls    y,u
                bcs     spb_s1
                std     ,u
spb_s1          leau    2,u
spb_sk          tst     ,y+             ; (the next name)
                bne     spb_sk
                bra     spb_s
spb_u           leax    s_usr,pcr       ; USER, Applications, USER's
                lbsr    spb_root        ;   Applications
                bcs     spb_a
                std     ffs_tab+8
spb_a           leax    s_app,pcr
                lbsr    spb_root
                bcs     spb_ua
                std     ffs_tab+10
spb_ua          ldx     ffs_tab+8
                lbeq    spb_x
                leay    s_app,pcr
                tfr     y,d
                jsr     ff_in
                bcs     spb_p
                std     ffs_tab+12
spb_p           lda     curDrive        ; the profile: the system drive's
                cmpa    sysDrv
                lbne    spb_x
                ldx     ffs_tab+8
                leay    s_prof,pcr
                tfr     y,d
                jsr     ff_in
                lbcs    spb_x
                lbsr    r_s             ; its descriptor: the first data
                lbcs    spb_x
                ldd     rbf_scratch+RBF_FD_SIZ+2
                tst     rbf_scratch+RBF_FD_SIZ+1
                bne     spb_256
                cmpd    #256
                bls     spb_sz
spb_256         ldd     #256
spb_sz          std     sp_left,pcr
                ldd     rbf_scratch+RBF_FD_SEG+1
                lbsr    r_d
                bcs     spb_x
                ldy     #diskBlkBuf
                ldu     #ffs_tab+14
spb_ln          cmpu    #ffs_tab+SPN*2   ; a line: its folder, step by step
                bhs     spb_x           ;   from the top
                ldx     rbf_root_fd
                stx     sp_fd,pcr
spb_cp          leax    sp_nb,pcr       ; a step's name
                ldb     #16
spb_ch          bsr     sp_ch
                bcs     spb_end
                cmpa    #'/
                beq     spb_cs
                cmpa    #13
                beq     spb_cs
                cmpa    #10
                beq     spb_cs
                tstb
                beq     spb_ch
                sta     ,x+
                decb
                bra     spb_ch
spb_end         clra                    ; (the file's end: the last step)
spb_cs          clr     ,x
                pshs    a
                tst     sp_nb,pcr       ; (an empty step: "/USER", or a
                beq     spb_nx          ;   blank line)
                leax    sp_nb,pcr
                tfr     x,d
                ldx     sp_fd,pcr
                pshs    y,u
                jsr     ff_in
                puls    y,u
                bcs     spb_bad
                std     sp_fd,pcr
spb_nx          puls    a
                cmpa    #'/
                beq     spb_cp
                ldd     sp_fd,pcr       ; the line's end: its folder
                cmpd    rbf_root_fd
                beq     spb_e
                std     ,u++
spb_e           ldd     sp_left,pcr
                bne     spb_ln
spb_x           andcc   #~CC_C          ; (found: whatever is missing)
                puls    u,pc
spb_bad         puls    a               ; a folder not there: that line
spb_sk2         cmpa    #13             ;   passed over
                beq     spb_e
                cmpa    #10
                beq     spb_e
                bsr     sp_ch
                bcc     spb_sk2
                bra     spb_x
; X = a name: its folder in the top folder (D), carry if none
spb_root        tfr     x,d
                ldx     rbf_root_fd
                jmp     ff_in
; the profile's next character: A, Y moved; carry set at its end
sp_ch           pshs    d
                ldd     sp_left,pcr
                beq     spc_e
                subd    #1
                std     sp_left,pcr
                puls    d
                lda     ,y+
                andcc   #~CC_C
                rts
spc_e           puls    d
                orcc    #CC_C
                rts
s_sys           fcn     "System"
s_lib           fcn     "Libraries"     ; (System's: in ffs_tab's order)
                fcn     "Drivers"
                fcn     "Fonts"
                fcb     0
s_usr           fcn     "User"
s_app           fcn     "Applications"
s_prof          fcn     ".profile"
sp_fd           fdb     0
sp_left         fdb     0
sp_nb           zmb     17

; ww_sw (0.697; the applications' TigerWRITE saves its sliding text a page
; record at a time, 7000 bytes from a 2K program): r7 = $FFFF: the bytes
; come from the sliding text whose record is at r6, from its position on
; (SWRead, the VM Manager), a sector's worth at a time into the program's
; 256-byte buffer at r5, U then that buffer. Carry set: SWRead's error.
ww_sw           ldd     <r7
                cmpd    #$FFFF
                bne     wws_x
                ldd     vr_n
                beq     wws_x
                cmpd    #256
                bls     wws_1
                ldd     #256
wws_1           std     <r1
                ldd     <r5
                std     <r0
                ldx     <r2             ; (r2-r4 kept: SWRead may change
                ldy     <r3             ;   them, and r2 is the record's
                ldu     <r4             ;   length for its table entry)
                pshs    x,y,u
                ldx     <r6
                jsr     SWRead
                puls    x,y,u
                stx     <r2
                sty     <r3
                stu     <r4
                bcs     wws_e
                ldu     <r5
wws_x           andcc   #~CC_C
wws_e           rts
; k_WriteRecord (1-345): Writes r2 bytes from r7 into current record
; ((0.697) r7 = $FFFF: from a sliding text, ww_sw)
; (r2 = 0: the record emptied). Where it is, if it takes no more sectors
; than it has; else in a new run of sectors added to the file's end (the
; old ones stay in the file, unused, until it is copied).
tk_wrrec        pshs    y,u
                tst     f_vlir_open
                lbeq    wrr_no
                jsr     vr_ent
                lbcs    wrr_x
                clr     vr_ob
                ldd     vr_rel
                beq     wr_1
                ldd     vr_len
                addd    #255
                sta     vr_ob
wr_1            ldd     <r2
                addd    #255
                sta     vr_nb
                ldd     #0
                std     vr_l0
                ldd     <r2
                bne     wr_2
                std     vr_rel          ; emptied
                lbra    wr_tab
wr_2            lda     vr_nb
                cmpa    vr_ob
                bls     wr_in
                ldx     #rbf_scratch+RBF_FD_SEG ; a new run: the file's
                ldd     #0              ;   blocks so far (the record's
                std     vr_rel          ;   new block), its last segment
wr_s            ldd     3,x
                beq     wr_e
                addd    vr_rel
                std     vr_rel
                leax    5,x
                cmpx    #rbf_scratch+RBF_FD_SEG+48*5
                blo     wr_s
                ldx     #INSUFF_SPACE   ; (48 segments: no more)
                orcc    #CC_C
                lbra    wrr_x
wr_e            pshs    x
                ldb     vr_nb
                lbsr    vr_run
                puls    x
                lbcs    wrr_x
                std     vr_lsn
                cmpx    #rbf_scratch+RBF_FD_SEG
                beq     wr_n
                ldd     -4,x            ; next to the last segment's end:
                addd    -2,x            ;   that one made longer
                cmpd    vr_lsn
                bne     wr_n
                clra
                ldb     vr_nb
                addd    -2,x
                std     -2,x
                bra     wr_f
wr_n            clr     ,x
                ldd     vr_lsn
                std     1,x
                clra
                ldb     vr_nb
                std     3,x
wr_f            ldd     rbf_scratch+RBF_FD_SIZ+1 ; the file's size: more by
                addb    vr_nb           ;   that many sectors
                adca    #0
                std     rbf_scratch+RBF_FD_SIZ+1
                bcc     wr_g
                inc     rbf_scratch+RBF_FD_SIZ
wr_g            ldd     f_vlir_fd
                lbsr    w_s
                lbcs    wrr_x
                ldd     vr_lsn
                bra     wr_w
wr_in           ldd     vr_rel
                jsr     vr_map
                lbcs    wrr_x
                std     vr_lsn
wr_w            std     vr_l0
                ldd     <r2
                std     vr_n
                ldu     <r7
ww_l            lbsr    ww_sw           ; (0.697) from the sliding text?
                lbcs    wrr_x
                ldd     vr_n
                beq     wr_tab
                cmpd    #256
                blo     ww_p
                subd    #256
                std     vr_n
                ldd     vr_lsn
                tfr     u,x
                pshs    u
                jsr     rbf_write_lsn
                puls    u
                bcs     wrr_x
                leau    256,u
                ldd     vr_lsn
                addd    #1
                std     vr_lsn
                bra     ww_l
ww_p            ldx     #diskBlkBuf     ; the last, part of a sector: the
                ldb     vr_n+1          ;   rest of it zeroes
ww_c            lda     ,u+
                sta     ,x+
                decb
                bne     ww_c
ww_z            cmpx    #diskBlkBuf+256
                bhs     ww_o
                clr     ,x+
                bra     ww_z
ww_o            ldd     vr_lsn
                lbsr    w_d
                bcs     wrr_x
wr_tab          ldd     vr_tl           ; the table's entry: the block and
                lbsr    r_d             ;   the length, low bytes first
                bcs     wrr_x
                jsr     vr_ep
                ldd     vr_rel
                stb     ,x
                sta     1,x
                ldd     <r2
                stb     2,x
                sta     3,x
                ldd     vr_tl
                lbsr    w_d
                bcs     wrr_x
                ldb     curRecord       ; GEOS's index: its first sector
                lslb
                addb    #2
                ldx     #fileHeader
                abx
                ldd     vr_l0
                beq     wr_i
                jsr     f_lsn_to_geos
wr_i            std     ,x
                lda     #$FF
                sta     fileWritten
                lbra    ft_ok

; B = sectors (1 up): a run of that many free ones, marked in use ->
; D = the first; carry set: none (X = INSUFF_SPACE) or a disk error
wrr_no          ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
wrr_x           puls    y,u,pc
ru_n            fdb     0
ru_k            fdb     0
mp_dty          fcb     0
fr_n            fcb     0
vr_run          clra
; ru_16: D = sectors (1 up), the same, any number (2026-12-28: DupFile)
ru_16           std     ru_n,pcr
                lda     #$FF
                sta     rbf_msec
                clr     mp_dty,pcr
                ldy     #4
ru_s            sty     vr_rs
                ldd     ru_n,pcr
                std     ru_k,pcr
ru_l            cmpy    rbf_total
                bhs     ru_full
                tfr     y,d
                bsr     mp_b
                bcs     ru_x
                leay    1,y
                bita    ,u
                beq     ru_f
                ldb     ,u              ; in use: from the next one, eight on
                cmpb    #$FF            ;   where the whole byte is
                bne     ru_s
                tfr     y,d
                addd    #7
                andb    #$F8
                tfr     d,y
                cmpy    #8              ; (past 65535)
                blo     ru_full
                bra     ru_s
ru_f            ldd     ru_k,pcr
                subd    #1
                std     ru_k,pcr
                bne     ru_l
                ldy     vr_rs           ; found: marked, each sector of the
                ldd     ru_n,pcr        ;   map written once
                std     ru_k,pcr
ru_m            tfr     y,d
                bsr     mp_at
                bcs     ru_x
                ora     ,u
                sta     ,u
                leay    1,y
                ldd     ru_k,pcr
                subd    #1
                std     ru_k,pcr
                bne     ru_m
                bsr     mp_fl
                bcs     ru_x
                ldd     vr_rs
ru_x            rts
ru_full         ldx     #INSUFF_SPACE
                orcc    #CC_C
                rts

; (2026-12-28) the map changed in MAPBUF, written when another of its sectors
; is wanted and at the end (mp_fl), not once a bit: on a HyFS drive each
; write took a second. mp_at: D = an LSN -> U, A as rbf_mapb, to be changed;
; rbf_msec $FF and mp_dty 0 to begin
mp_at           pshs    d
                lsra
                lsra
                lsra
                cmpa    rbf_msec
                beq     mp_a1
                bsr     mp_fl
                bcs     mp_ax
mp_a1           ldd     ,s
                bsr     mp_b
                bcs     mp_ax
                inc     mp_dty,pcr
                bne     mp_ax
                inc     mp_dty,pcr      ; (256 changes)
mp_ax           leas    2,s             ; (the carry and A kept)
                rts
; mp_b (2026-12-30): rbf_mapb, but only when the map's sector is not in MAPBUF
; yet. It is in a far piece of the Kernal: on a stock 64K each call read that
; piece from the drive, and the one before it back, 16 sectors a byte of the
; map: a new folder took 40 seconds.
mp_b            pshs    d
                lsra
                lsra
                lsra
                cmpa    rbf_msec
                beq     mp_b1
                puls    d
                jmp     rbf_mapb
mp_b1           ldd     ,s
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                clra
                ldu     #MAPBUF
                leau    d,u
                puls    d
                andb    #7
                lda     #$80
mp_b2           decb
                bmi     mp_b3
                lsra
                bra     mp_b2
mp_b3           andcc   #~CC_C
                rts
mp_fl           tst     mp_dty,pcr
                beq     mp_fx           ; (tst: the carry as it was)
                clr     mp_dty,pcr
                jsr     rbf_mapw
                rts
mp_fx           andcc   #~CC_C
                rts

; fr_list: Y = a descriptor's list of segments (5 bytes each, a count of 0
; or 48 of them the end): all given back
fr_list         lda     #48
                sta     fr_n,pcr
                lda     #$FF
                sta     rbf_msec
                clr     mp_dty,pcr
fr_s            ldd     3,y
                beq     mp_fl
                std     ff_del_cnt,pcr
                ldd     1,y
                std     ff_del_lsn,pcr
fr_b            ldd     ff_del_lsn,pcr
                cmpd    rbf_total
                bhs     fr_n1
                lbsr    mp_at
                lbcs    ru_x
                coma
                anda    ,u
                sta     ,u
fr_n1           lbsr    ff_next
                bne     fr_b
                leay    5,y
                dec     fr_n,pcr
                bne     fr_s
                bra     mp_fl

;----------------------------------------------------------------------
; 12: DupFile (TIGER's own; from the Toolkit, 2026-12-28): r6 = a file, r7 =
; the copy's name, in the current folder. All its segments are copied, into
; as few as the disk has room for; the space is taken first and the folder's
; entry made last, and given back if anything fails. (The one before copied
; the first segment and kept the list of all: the two files then shared the
; others' sectors.) Carry set, X = NAME_EXISTS, INSUFF_SPACE, IS_FOLDER,
; a disk error), a disk error. Uses fileHeader, fileTrScTab
; and r10-r15.
;----------------------------------------------------------------------
dp_s            equ     fileHeader      ; the file's descriptor
dp_n            equ     fileTrScTab     ; the copy's segments (240 bytes); then
dp_cs           equ     dp_n+240        ;   the places in the two lists
dp_cd           equ     dp_n+246
dp_dst          equ     r10             ; (r10-r15: no disk call uses them)
dp_fd           equ     r11
dp_cnt          equ     r12
dp_left         equ     r13
dp_max          equ     r14
dp_geo          equ     r15
tk_dupfile      pshs    u,y
                ldx     <r7             ; (FindFile may use r7)
                stx     <dp_dst
                jsr     k_FindFile
                lbcs    dp_x
                lda     f_is_geos
                sta     <dp_geo
                ldd     f_cur_fd
                std     <dp_fd
                ldx     <dp_dst         ; the name taken here?
                lbsr    nm_here
                ldx     #NAME_EXISTS
                lbcc    dp_e
                ldd     <dp_fd
                ldx     #dp_s
                jsr     rbf_read_lsn
                lbcs    dp_x
                ldx     #IS_FOLDER      ; a folder: its files would be in two
                tst     dp_s+RBF_FD_ATT
                lbmi    dp_e
                ldy     #dp_s+RBF_FD_SEG ; its sectors
                ldd     #0
dp_c            ldx     3,y
                beq     dp_c1
                addd    3,y
                leay    5,y
                cmpy    #dp_s+RBF_FD_SEG+48*5
                blo     dp_c
dp_c1           std     <dp_cnt
                addd    #1              ; and the descriptor's, taken with them
                lbsr    al_list
                lbcs    dp_e
                ldd     -4,y            ; the last one: the descriptor's
                addd    -2,y
                subd    #1
                std     <dp_fd
                ldx     #dp_s+RBF_FD_SEG-5 ; the sectors across
                ldu     #dp_cs
                lbsr    cu_x
                ldu     #dp_cd
                lbsr    cu_n
                ldd     <dp_cnt
                std     <dp_left
                beq     dp_d
dp_l            ldu     #dp_cs
                lbsr    dp_nx
                lbsr    r_d
                bcs     dp_un
                tst     <dp_geo         ; the first of a TIGER file: the
                beq     dp_w            ;   name in it
                clr     <dp_geo
                ldx     <dp_dst
                ldy     #diskBlkBuf+GEO_HDR_OFF+3
                lbsr    gn_put
dp_w            ldu     #dp_cd
                lbsr    dp_nx
                lbsr    w_d
                bcs     dp_un
                ldd     <dp_left
                subd    #1
                std     <dp_left
                bne     dp_l
dp_d            ldx     #dp_s           ; its descriptor: the file's, with
                ldy     #diskBlkBuf     ;   the segments of its own
                ldb     #RBF_FD_SEG
                lbsr    dp_cp
                lda     #1
                sta     diskBlkBuf+RBF_FD_LNK
                ldx     #dp_n
                ldb     #48*5
                lbsr    dp_cp
                ldy     #diskBlkBuf+RBF_FD_SEG-5 ; (less the descriptor's)
dp_d3           leay    5,y
                ldd     3,y
                addd    1,y
                subd    #1
                cmpd    <dp_fd
                bne     dp_d3
                ldd     3,y
                subd    #1
                std     3,y
                bne     dp_d4
                std     1,y
dp_d4           ldd     <dp_fd
                lbsr    w_d
                bcs     dp_un
                ldx     <dp_dst         ; its entry
                ldd     <dp_fd
                jsr     f_put_ent
                bcs     dp_un
                lbra    ft_ok
dp_un           bsr     al_un
dp_e            orcc    #CC_C
dp_x            puls    y,u,pc

; al_list: D = sectors: taken, their segments into dp_n (Y past the last), in
; as few as can be. Carry set, X = the error: nothing taken
al_list         std     <dp_left
                std     <dp_max         ; the longest run asked for: all of
                ldx     #dp_n           ;   it, then half, a quarter ...
                jsr     md_clr
                ldy     #dp_n
al_l            ldd     <dp_max
                cmpd    <dp_left
                bls     al_1
                ldd     <dp_left
                std     <dp_max
al_1            pshs    y
                lbsr    ru_16
                puls    y
                bcc     al_2
                cmpx    #INSUFF_SPACE
                bne     al_un
                lsr     <dp_max
                ror     <dp_max+1
                ldd     <dp_max
                bne     al_1
                bra     al_un           ; (the disk is full)
al_2            std     1,y
                ldd     <dp_max
                std     3,y
                leay    5,y
                ldd     <dp_left
                subd    <dp_max
                std     <dp_left
                beq     al_ok
                cmpy    #dp_n+48*5
                blo     al_l
                ldx     #INSUFF_SPACE   ; (in too many pieces)
al_un           pshs    x               ; what was taken given back
                ldy     #dp_n
                lbsr    fr_list
                puls    x
                orcc    #CC_C
al_ok           rts                     ; (subd to 0: the carry clear)

; al_5: a folder's or a record file's descriptor and 4 sectors, into md_l
al_5            ldd     #5
                bsr     al_list
                bcs     al_ok
                ldu     #dp_cd
                bsr     cu_n
                ldy     #md_l
a5_l            bsr     dp_nx
                std     ,y++
                cmpy    #md_l+10
                blo     a5_l
                andcc   #~CC_C
                rts

dp_cp           lda     ,x+
                sta     ,y+
                decb
                bne     dp_cp
                rts

; U = a place in a list, before its first sector: dp_n's (cu_n), or X's
cu_n            ldx     #dp_n-5
cu_x            stx     ,u
                clr     4,u
                clr     5,u
                rts

; U = a place in a list (the segment, its next sector, those left) -> D = the
; next sector
dp_nx           ldd     4,u
                bne     dpn_1
                ldx     ,u
                leax    5,x
                stx     ,u
                ldd     1,x
                std     2,u
                ldd     3,x
dpn_1           subd    #1
                std     4,u
                ldd     2,u
                addd    #1
                std     2,u
                subd    #1
                rts

; (2026-12-28) D = an LSN: read into diskBlkBuf (r_d), rbf_scratch (r_s);
; written from them (w_d, w_s)
r_d             ldx     #diskBlkBuf
                jmp     rbf_read_lsn
r_s             ldx     #rbf_scratch
                jmp     rbf_read_lsn
w_d             ldx     #diskBlkBuf
                jmp     rbf_write_lsn
c_d             ldx     #diskBlkBuf     ; (cleared)
                jmp     md_clr
w_s             ldx     #rbf_scratch
                jmp     rbf_write_lsn

; X = a name: carry clear if the current folder itself has it (not FindFile's
; path), f_cur_fd its descriptor. r6 kept
nm_here         ldd     <r6
                pshs    d
                stx     <r6
                ldd     rbf_dir
                jsr     ff_dir
                puls    d
                std     <r6             ; (the carry kept)
                rts

; X = a name, Y = where: 16 characters, padded with $A0
gn_put          ldb     #16
gn_l            lda     ,x+
                beq     gn_p
                sta     ,y+
                decb
                bne     gn_l
                rts
gn_p            lda     #$A0
gn_p1           sta     ,y+
                decb
                bne     gn_p1
                rts

;----------------------------------------------------------------------
; the record calls (moved here from the Kernal in 0.554, as they were)
;----------------------------------------------------------------------
; tk_delrec (1-346): Deletes current record.
tk_delrec  pshs    u
                tst     f_vlir_open
                beq     dr_notopen

                lda     curRecord
                lsla
                ldx     #fileHeader
                leax    a,x
                clr     ,x
                clr     1,x
                lda     #$FF
                sta     fileWritten

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

dr_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
                puls    u,pc

; tk_insrec (1-347; TIGER 0.635, written again): a new, empty record at
; curRecord, the records from it on moved up one - in the record table on
; the disk (the file's sectors 2 and 3, 4 bytes a record: records 0-63 and
; 64-126) and in GEOS's index in fileHeader (2 bytes a record from +2).
; Before, only the index was moved, and its loop did not end for record 0:
; TigerWRITE's repagination found it.
tk_insrec       pshs    y,u
                tst     f_vlir_open
                lbeq    ir_notopen
                ldd     f_vlir_fd       ; (the file's descriptor: vr_map)
                bsr     r_s
                lbcs    ir_x
                ldd     #2              ; the table's two sectors
                jsr     vr_map
                lbcs    ir_x
                std     ir_l0
                ldd     #3
                jsr     vr_map
                bcs     ir_x
                std     ir_l1
                ldd     ir_l0           ; (the first into rbf_scratch: the
                ldx     #ir_b0          ;   descriptor is not needed again)
                jsr     rbf_read_lsn
                bcs     ir_x
                ldd     ir_l1
                lbsr    r_d
                bcs     ir_x
                lda     #125            ; from the top down: i+1 = i
ir_l            cmpa    curRecord
                blo     ir_c
                pshs    a
                bsr     ir_ep
                tfr     x,u
                lda     ,s
                inca
                bsr     ir_ep
                ldd     ,u
                std     ,x
                ldd     2,u
                std     2,x
                ldb     ,s              ; GEOS's index too
                lslb
                ldx     #fileHeader+2
                abx
                ldd     ,x
                std     2,x
                puls    a
                cmpa    curRecord
                beq     ir_c
                deca
                bra     ir_l
ir_c            lda     curRecord       ; the record itself: empty
                bsr     ir_ep
                clr     ,x
                clr     1,x
                clr     2,x
                clr     3,x
                ldb     curRecord
                lslb
                ldx     #fileHeader+2
                abx
                clr     ,x
                clr     1,x
                ldd     ir_l1           ; the table written back (the second
                lbsr    w_d             ;   first: writing the first goes
                bcs     ir_x
                ldd     ir_l0
                ldx     #ir_b0
                jsr     rbf_write_lsn
                bcs     ir_x
                lda     #$FF
                sta     fileWritten
                ldx     #0
                andcc   #~CC_C
ir_x            puls    y,u,pc
; A = a record: X = its 4 bytes in the table read in
ir_ep           cmpa    #64
                blo     iep_0
                suba    #64
                ldb     #4
                mul
                ldx     #diskBlkBuf
                leax    d,x
                rts
iep_0           ldb     #4
                mul
                ldx     #ir_b0
                leax    d,x
                rts
ir_l0           fdb     0
ir_l1           fdb     0
ir_b0           equ     rbf_scratch

ir_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
                puls    y,u,pc

; tk_apprec (1-348): Appends record after last record.
tk_apprec  pshs    u
                tst     f_vlir_open
                beq     ar_notopen

                ; Find first empty record
                ldb     #0
ar_lp           tfr     b,a
                lsla
                ldx     #fileHeader
                leax    a,x
                lda     ,x
                ora     1,x
                beq     ar_found
                incb
                cmpb    #127
                blo     ar_lp

                ldx     #BFR_OVERFLOW
                ldb     #BFR_OVERFLOW
                orcc    #CC_C
                puls    u,pc

ar_found        stb     curRecord
                ldx     #0
                andcc   #~CC_C
                puls    u,pc

ar_notopen      ldx     #UNOPENED_VLIR
                ldb     #UNOPENED_VLIR
                orcc    #CC_C
                puls    u,pc


;----------------------------------------------------------------------
; ft_wp (0.705): after FindFile, carry set, X = WR_PR_ON if the file is
; protected (its descriptor's owner-write bit off, as the registry's);
; its descriptor read into diskBlkBuf
ft_wp           ldd     f_cur_fd
                lbsr    r_d
                bcs     fwp_x
                lda     diskBlkBuf+RBF_FD_ATT
                bita    #$02
                bne     fwp_ok
                ldx     #WR_PR_ON
                orcc    #1
                rts
fwp_ok          andcc   #$FE
fwp_x           rts

; 9: DeleteFile / FastDelFile (1-334, 1-335; out of the Kernal in 0.598):
; deletes the file named at r0.
;----------------------------------------------------------------------
tk_delfile      pshs    u
                ldx     <r0
                stx     <r6
                jsr     k_FindFile
                bcs     df_err
                ldd     f_cur_fd        ; its descriptor (FreeFile's segments;
                lbsr    r_s             ;   FindFile leaves a directory
                bcs     df_err
                lda     rbf_scratch+RBF_FD_ATT ; (0.705) protected (the owner
                bita    #$02            ;   may not write: the registry)
                bne     df_nwp
                ldx     #WR_PR_ON
                orcc    #1
                bra     df_err
df_nwp
                tst     rbf_scratch+RBF_FD_ATT ; a folder: only when empty
                bpl     df_go
                bsr     f_dir_empty
                bcs     df_err
df_go
                ; Re-read directory sector to mark entry empty
                ldd     f_cur_dir_lsn
                lbsr    r_d
                bcs     df_err

                clra
                ldb     f_cur_dir_off
                ldx     #diskBlkBuf
                leax    d,x
                clr     ,x              ; set first byte to 0 = empty
                ldd     f_cur_dir_lsn
                lbsr    w_d
                bcs     df_err

                ; Free blocks if GEOS file
                ldx     #dirEntryBuf
                stx     <r9
                bsr     tk_freefile     ; (X = 0, carry clear)
                puls    u,pc

df_err          puls    u,pc

;----------------------------------------------------------------------
; 10: FreeFile (1-336): frees the blocks associated with directory entry at r9.
;----------------------------------------------------------------------
tk_freefile     pshs    u,y
                ldu     <r9
                ; Free the data sectors: every segment (rbf_scratch: the FD)
                ldy     #rbf_scratch+RBF_FD_SEG
                lbsr    fr_list         ; (2026-12-28: the map once, not a sector)
                ldu     <r9
; (2026-12-27: the header is block 1, one of the segments' sectors: not
; freed again by OFF_GHDR_PTR, which could be another file's)
ff_no_seg       ; Free FD block
                lda     OFF_DE_TR_SC,u
                beq     ff_done_free
                sta     <r6L
                ldb     OFF_DE_TR_SC+1,u
                stb     <r6H
                jsr     FreeBlock

ff_done_free    lbra    ft_ok

; f_dir_empty: rbf_scratch = a directory's FD: carry set (X = DIR_NOT_EMPTY)
; when it holds anything but . and .. (rbf_scratch kept; diskBlkBuf used)
f_dir_empty     pshs    y
                ldy     #rbf_scratch+RBF_FD_SEG
fde_seg         ldd     3,y
                beq     fde_ok
                std     ff_del_cnt,pcr
                ldd     1,y
                std     ff_del_lsn,pcr
fde_sec         ldd     ff_del_lsn,pcr
                lbsr    r_d
                bcs     fde_x
                ldx     #diskBlkBuf
fde_ent         lda     ,x
                beq     fde_n
                anda    #$7F
                cmpa    #'.
                bne     fde_full
fde_n           leax    RBF_DIR_ENT,x
                cmpx    #diskBlkBuf+256
                blo     fde_ent
                bsr     ff_next
                bne     fde_sec
                leay    5,y
                cmpy    #rbf_scratch+256
                blo     fde_seg
fde_ok          andcc   #~CC_C
                puls    y,pc
fde_full        ldx     #DIR_NOT_EMPTY
                orcc    #CC_C
fde_x           puls    y,pc

; the next sector of a segment: Z set at its end
ff_next         ldd     ff_del_lsn,pcr
                addd    #1
                std     ff_del_lsn,pcr
                ldd     ff_del_cnt,pcr
                subd    #1
                std     ff_del_cnt,pcr
                rts
ff_del_cnt      fdb     0
ff_del_lsn      fdb     0

;----------------------------------------------------------------------
; 11: FindFTypes (out of the Kernal in 0.600) (1-326): Scans directory, filters by GEOS file type in r7L
; and class in r10, copies 16-character names into r6 buffer.
; Inputs: r6 = dest buffer, r7L = type filter (0 = all), r7H = max count,
; r10 = class string ptr (0 = any).
; Outputs: A = number of matching files, Carry clear.
;----------------------------------------------------------------------
tk_fftypes      pshs    u
                jsr     rbf_mount
                bcs     fft_err

                jsr     sp_get          ; (0.554: the folders found once)
                clr     fft_count,pcr
                ldd     rbf_dir         ; the current folder, then System
                bsr     fft_dir         ;   and Applications in the root
                ldd     ffs_tab          ;   (2026-11-03: programs,
                bsr     fft_fd          ;   accessories and fonts live
                ldd     ffs_tab+10       ;   there; GEOS's FindFTypes looks
                bsr     fft_fd          ;   through the whole disk), and
                ldd     ffs_tab+12       ;   USER's own Applications (the
                bsr     fft_fd          ;   user, 2026-11-03)
fft_exit        lda     fft_count,pcr
                ldx     #0
                andcc   #~CC_C
fft_err         puls    u,pc

; fft_fd: D = a folder (0: none): its matches too (not twice: the current
; folder)
fft_fd          cmpd    #0
                beq     fts_x
                cmpd    rbf_dir
                beq     fts_x
                bra     fft_dir
fts_x           rts

; fft_dir: D = a folder's FD LSN: its matches onto r6
fft_dir         tst     <r7H
                lbeq    fftd_x
                lbsr    r_s
                lbcs    fftd_x

                ldd     rbf_scratch+RBF_FD_SEG+1
                std     ff_del_lsn,pcr
                ldd     rbf_scratch+RBF_FD_SEG+3
                lbeq    fftd_x
                std     ff_del_cnt,pcr

fft_sec_lp      ldd     ff_del_lsn,pcr
                lbsr    r_d
                lbcs    fftd_x

                ldy     #0
fft_ent_lp      lda     diskBlkBuf,y
                beq     fft_nxt_ent

                ; Fetch FD LSN
                ldd     diskBlkBuf+RBF_DIR_FD+1,y
                pshs    y
                lbsr    r_s
                puls    y
                bcs     fft_nxt_ent

                ; Read Block 0 into rbf_scratch
                ldd     rbf_scratch+RBF_FD_SEG+1
                std     fft_b0_lsn,pcr
                pshs    y
                lbsr    r_s
                puls    y
                bcs     fft_nxt_ent

                ; Check for "GEO" magic
                lda     rbf_scratch
                cmpa    #GEO_MAGIC_0
                bne     fft_nxt_ent
                lda     rbf_scratch+1
                cmpa    #GEO_MAGIC_1
                bne     fft_nxt_ent
                lda     rbf_scratch+2
                cmpa    #GEO_MAGIC_2
                bne     fft_nxt_ent

                ; Check GEOS file type against r7L
                lda     <r7L
                beq     fft_type_ok     ; 0 = match all GEOS files
                cmpa    rbf_scratch+GEO_HDR_OFF+OFF_GFILE_TYPE
                bne     fft_nxt_ent

fft_type_ok     ; Check class string at r10 if specified
                ldx     <r10
                beq     fft_class_ok
                ; Class string is in Block 1 (header block = Block 0 LSN + 1)
                ; Read Block 1 into diskBlkBuf
                pshs    y               ; (0.551: into fileHeader, as GEOS's
                ldd     fft_b0_lsn,pcr      ;   FindFTypes reads headers; it was
                addd    #1              ;   read over the directory sector
                ldx     #fileHeader     ;   being scanned, so files after
                jsr     rbf_read_lsn    ;   one of another class were
                puls    y               ;   missed: Notepad Notes found no
                bcs     fft_nxt_ent     ;   Notepad)

                ; Compare class string at fileHeader + O_GHCLASS ($4D)
                ldx     <r10            ; (0.551: through U; Y is the entry's
                ldu     #fileHeader+O_GHCLASS ; place in the directory sector,
fft_cls_lp      lda     ,x+             ;   and once moved here the rest of
                beq     fft_class_ok    ;   the sector was passed over)
                cmpa    ,u+
                bne     fft_nxt_ent
                bra     fft_cls_lp

fft_class_ok    ; Copy 16-char name to (r6) + null
                ldu     <r6
                ldx     #rbf_scratch+GEO_HDR_OFF+OFF_FNAME
                ldb     #16
fft_cp_nm       lda     ,x+
                sta     ,u+
                decb
                bne     fft_cp_nm
                clr     ,u+             ; null terminate (17 bytes total)
                stu     <r6

                inc     fft_count,pcr
                dec     <r7H
                beq     fftd_x

fft_nxt_ent     leay    RBF_DIR_ENT,y
                cmpy    #256
                lblo    fft_ent_lp

                lbsr    ff_next
                lbne    fft_sec_lp
fftd_x          rts

fft_count       fcb     0
fft_b0_lsn      fdb     0


;----------------------------------------------------------------------
; 14: BldGDirEntry (out of the Kernal in 0.600) (1-332): Formats dirEntryBuf from fileHeader.
;----------------------------------------------------------------------
tk_bldgde       pshs    u
                ldx     #dirEntryBuf
                ldb     #30
bgde_clr        clr     ,x+
                decb
                bne     bgde_clr

                lda     #$82            ; CBM PRG
                sta     dirEntryBuf+OFF_CFILE_TYPE

                ; Copy name from fileHeader + O_GHFNAME
                ldx     #fileHeader+O_GHFNAME
                ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
bgde_cp_nm      lda     ,x+
                sta     ,y+
                decb
                bne     bgde_cp_nm

                lda     fileHeader+O_GHSTR_TYPE
                sta     dirEntryBuf+OFF_GSTRUC_TYPE
                lda     fileHeader+O_GHGEOS_TYPE
                sta     dirEntryBuf+OFF_GFILE_TYPE

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

;----------------------------------------------------------------------
; 15: GetFreeDirBlk (1-333): a free 32-byte slot in the CURRENT directory,
; any of its sectors (all its segments). Returns r1 = (track, sector) of
; the directory sector (read into diskBlkBuf), r5 = the slot in it. The
; directory's size (FD.SIZ, which OS-9 reads it up to) is grown to take
; the slot in. DIR_FULL when its sectors are all used.
;----------------------------------------------------------------------
tk_getfdb       pshs    u,y
                ldd     rbf_dir
                lbsr    r_s
                lbcs    gfdb_err
                ldd     #0
                std     gfd_off,pcr         ; the slot's offset in the directory
                ldy     #rbf_scratch+RBF_FD_SEG
gfd_seg         ldd     3,y             ; a segment: its sectors
                beq     gfd_full
                std     gfd_cnt,pcr
                ldd     1,y
                std     gfd_lsn,pcr
gfd_sec         ldd     gfd_lsn,pcr
                lbsr    r_d
                lbcs    gfdb_err
                ldx     #diskBlkBuf
gfd_ent         tst     ,x
                lbeq    gfd_found
                leax    RBF_DIR_ENT,x
                ldd     gfd_off,pcr
                addd    #RBF_DIR_ENT
                std     gfd_off,pcr
                cmpx    #diskBlkBuf+256
                blo     gfd_ent
                ldd     gfd_lsn,pcr
                addd    #1
                std     gfd_lsn,pcr
                ldd     gfd_cnt,pcr
                subd    #1
                std     gfd_cnt,pcr
                bne     gfd_sec
                leay    5,y
                cmpy    #rbf_scratch+256
                blo     gfd_seg
; (2026-12-26) all its sectors used: a sector more, if its descriptor has
; room for another segment (or it follows the last). MakeDir gives a folder
; 4 sectors, 32 names, and it could never hold more
gfd_full        cmpy    #rbf_scratch+256-5
                bhi     gfd_no
                ldd     <r3
                pshs    d,y
                clr     <r3L
                jsr     k_SetNextFree
                bcs     gfd_ne
                lda     <r3L
                deca
                ldb     <r3H
                std     gfd_lsn,pcr
                ldd     rbf_dir         ; (the map's search used the buffer)
                lbsr    r_s
                bcs     gfd_ne
                puls    d,y
                std     <r3
                ldd     -4,y            ; does it follow the last segment?
                addd    -2,y
                cmpd    gfd_lsn,pcr
                bne     gfd_new
                leay    -5,y
                bra     gfd_add
gfd_new         clr     ,y
                ldd     gfd_lsn,pcr
                std     1,y
                ldd     #0
                std     3,y
gfd_add         ldd     3,y
                addd    #1
                std     3,y
                lbsr    c_d             ; empty
                ldd     gfd_lsn,pcr
                lbsr    w_d
                bcs     gfdb_er2
                ldx     #diskBlkBuf
                bra     gfd_found
gfd_ne          puls    d,y
                std     <r3
gfdb_er2        orcc    #CC_C
                puls    u,y,pc
gfd_no          ldx     #DIR_FULL
                orcc    #CC_C
                puls    u,y,pc
gfd_found       stx     <r5
                ldd     gfd_off,pcr         ; past the size: it grows
                addd    #RBF_DIR_ENT
                cmpd    rbf_scratch+RBF_FD_SIZ+2
                bls     gfd_ok
                std     rbf_scratch+RBF_FD_SIZ+2
                pshs    x
                ldd     rbf_dir
                lbsr    w_s             ; (its verify reads into diskBlkBuf:
                bcc     gfd_w           ;   the directory sector again)
                leas    2,s             ; (a failed write: its error kept, a
                bra     gfdb_err        ;   protected disk said so; 0.6)
gfd_w           puls    x
                ldd     gfd_lsn,pcr
                lbsr    r_d
                bcs     gfdb_err
gfd_ok          ldd     gfd_lsn,pcr
                jsr     f_lsn_to_geos
                sta     <r1L
                stb     <r1H
                lbra    ft_ok
gfdb_err        puls    u,y,pc
gfd_off         fdb     0
gfd_cnt         fdb     0
gfd_lsn         fdb     0


;----------------------------------------------------------------------
; 13: SaveFile (1-330; A = 1), r9 = the file's header, its data from
; O_GHST_ADDR to O_GHEND_ADDR; and SetGDirEntry (1-331; A = 0), dirEntryBuf
; into the current folder. Out of the Kernal, 2026-12-28: on a HyFS drive
; they can write only as calls of this module.
;----------------------------------------------------------------------
tk_save         pshs    u
                tsta
                beq     sgde_go
                ldd     #0              ; (no old file's date to touch)
                std     f_cur_fd
                ; Copy fileHeader from r9 to fileHeader buffer
                ldx     <r9
                ldy     #fileHeader
                ldb     #0
sf_cp_hdr       lda     ,x+
                sta     ,y+
                decb
                bne     sf_cp_hdr

                ; Calculate file size in bytes
                ldd     fileHeader+O_GHEND_ADDR
                subd    fileHeader+O_GHST_ADDR
                addd    #$FE
                std     <r2

                ldx     #fileTrScTab
                stx     <r6
                lda     #1
                sta     <r3L            ; track 1
                clr     <r3H            ; sector 0
                jsr     BlkAlloc
                bcs     sf_err

                ; Write Block 1 (file header)
                ldd     fileTrScTab+2   ; block 1 (track, sector)
                std     <r1
                ldx     #fileHeader
                stx     <r4
                jsr     PutBlock
                bcs     sf_err

                ; Write file data
                ldx     #fileTrScTab+4
                stx     <r6
                ldx     fileHeader+O_GHST_ADDR
                stx     <r7
                jsr     WriteFile
                bcs     sf_err

                ; Create directory entry (sgde_go, on)
sgde_go         lbsr    tk_getfdb
                bcs     sf_err
                ; r5 points to directory entry slot in diskBlkBuf
                ldx     <r5
                ldy     #dirEntryBuf
                ldb     #30
sgde_cp         lda     ,y+
                sta     ,x+
                decb
                bne     sgde_cp

                ; Write directory sector back to disk
                ldx     #diskBlkBuf
                stx     <r4
                jsr     PutBlock
                bcs     sf_err

                ldx     #0
                andcc   #~CC_C
                puls    u,pc

sf_err          puls    u,pc

;----------------------------------------------------------------------
; 21: FdMake (2026-12-29; the Handles module's): r0 = a name (0-ended, up to
; 28) that the current folder doesn't have yet (its caller looked), A = 0 a
; plain file, empty; else a folder -> X = its descriptor's LSN. Carry set, X =
; the error
;----------------------------------------------------------------------
tk_fdmake       pshs    u,y
                pshs    a
                jsr     rbf_mount
                puls    a
                lbcs    md_err
                ldx     <r0
                stx     md_name
                tsta
                beq     fdm_f
                puls    u,y             ; a folder: MakeDir's way, from where the
                                        ;   name isn't looked for (its FindFile
                                        ;   goes along the search path)
                bsr     fdm_dir
                bcs     fdm_x
                ldx     md_l
fdm_x           rts
fdm_dir         pshs    u,y
                lbra    md_new
fdm_f           ldd     #1
                lbsr    al_list
                lbcs    md_err
                ldd     dp_n+1
                std     fz_fd,pcr
                lbsr    c_d
                lda     #$0B            ; the owner reads and writes, others read
                sta     diskBlkBuf+RBF_FD_ATT
                lda     #1
                sta     diskBlkBuf+RBF_FD_LNK
                ldx     #diskBlkBuf+RBF_FD_DAT
                jsr     md_date
                ldx     #diskBlkBuf+13
                jsr     md_date
                clr     diskBlkBuf+RBF_FD_SEG
                clr     diskBlkBuf+RBF_FD_SEG+1
                ldd     fz_fd,pcr
                lbsr    w_d
                bcs     fdm_e
                ldx     md_name
                ldd     fz_fd,pcr
                jsr     f_put_ent
                bcs     fdm_e
                ldx     fz_fd,pcr
                andcc   #~CC_C
                puls    u,y,pc
fdm_e           pshs    x               ; its sector given back
                ldx     #dp_n
                jsr     md_clr
                ldd     fz_fd,pcr
                std     dp_n+1
                ldd     #1
                std     dp_n+3
                ldy     #dp_n
                lbsr    fr_list
                puls    x
                lbra    md_err

;----------------------------------------------------------------------
; 22: FdSize: D = a plain file's descriptor, r0 = 6 bytes: its size (4), the
; sectors it should have at least (2; those its size needs are always kept, all
; others given back) -> X = how many it has now. Carry set, X = the error, and
; the file as it was. More room: the map first, then the descriptor; less: the
; descriptor first
;----------------------------------------------------------------------
tk_fdsize       pshs    u,y
                std     fz_fd,pcr
                jsr     rbf_mount
                lbcs    md_err
                ldu     <r0
                lda     ,u              ; (16-bit sector numbers)
                lbne    fz_full
                ldd     1,u             ; the sectors its size needs
                tst     3,u
                beq     fz_1
                addd    #1
                lbcs    fz_full
fz_1            cmpd    4,u
                bhs     fz_2
                ldd     4,u
fz_2            std     fz_n,pcr
                ldd     fz_fd,pcr
                lbsr    r_s
                lbcs    md_err
                bsr     fz_cnt          ; D = what it has
                subd    fz_n,pcr
                lbeq    fz_put
                bhi     fz_less
                coma                    ; more
                comb
                addd    #1
                lbsr    al_list
                lbcs    md_err
                ldd     fz_fd,pcr       ; (the map's reads may have used it)
                lbsr    r_s
                lbcs    md_err
                bsr     fz_cnt          ; Y = past its last segment
                ldu     #dp_n
fz_a            ldd     3,u
                lbeq     fz_put
                cmpy    #rbf_scratch+RBF_FD_SEG
                beq     fz_new
                ldd     -4,y            ; right after the last one: joined
                addd    -2,y
                cmpd    1,u
                bne     fz_new
                ldd     -2,y
                addd    3,u
                bcs     fz_new
                std     -2,y
                bra     fz_an
fz_new          cmpy    #rbf_scratch+RBF_FD_SEG+48*5
                bhs     fz_many
                clr     ,y
                ldd     1,u
                std     1,y
                ldd     3,u
                std     3,y
                leay    5,y
fz_an           leau    5,u
                bra     fz_a
fz_many         ldy     #dp_n           ; in too many pieces: given back
                lbsr    fr_list
fz_full         ldx     #INSUFF_SPACE
                lbra    md_err
; the sectors rbf_scratch's descriptor has: D; Y past its last segment
fz_cnt          ldy     #rbf_scratch+RBF_FD_SEG
                ldd     #0
fz_c            ldx     3,y
                beq     fz_cx
                addd    3,y
                leay    5,y
                cmpy    #rbf_scratch+RBF_FD_SEG+48*5
                blo     fz_c
fz_cx           rts
; fewer: the segments past fz_n to dp_n, out of the descriptor
fz_less         ldx     #dp_n
                jsr     md_clr
                ldd     fz_n,pcr
                std     fz_k,pcr
                ldy     #rbf_scratch+RBF_FD_SEG
                ldu     #dp_n
fz_l            cmpy    #rbf_scratch+RBF_FD_SEG+48*5
                bhs     fz_lw
                ldd     3,y
                beq     fz_lw
                cmpd    fz_k,pcr
                bls     fz_lk           ; (all of it stays)
                subd    fz_k,pcr        ; what goes
                std     3,u
                ldd     1,y
                addd    fz_k,pcr
                std     1,u
                leau    5,u
                ldd     fz_k,pcr
                std     3,y
                bne     fz_l0
                std     1,y
                sta     ,y
fz_l0           ldd     #0
                bra     fz_ln
fz_lk           ldd     fz_k,pcr
                subd    3,y
fz_ln           std     fz_k,pcr
                leay    5,y
                bra     fz_l
fz_lw           bsr     fz_wr
                lbcs    md_err
                ldy     #dp_n
                lbsr    fr_list
                lbcs    md_err
                bra     fz_ok
fz_put          bsr     fz_wr
                lbcs    md_err
fz_ok           ldx     fz_n,pcr
                andcc   #~CC_C
                puls    u,y,pc
; the descriptor written: the size, the date
fz_wr           ldu     <r0
                ldd     ,u
                std     rbf_scratch+RBF_FD_SIZ
                ldd     2,u
                std     rbf_scratch+RBF_FD_SIZ+2
                ldx     #rbf_scratch+RBF_FD_DAT
                jsr     md_date
                ldd     fz_fd,pcr
                lbra    w_s
fz_fd           fdb     0
fz_n            fdb     0
fz_k            fdb     0

ft_none         orcc    #1
                rts

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end
