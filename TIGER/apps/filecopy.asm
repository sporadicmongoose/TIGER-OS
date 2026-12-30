; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; filecopy.asm - File Copy (2026-11-01: the OS utilities): a
; file dragged onto another drive's icon on the deskTop is copied there.
; An application kept as a SYSTEM file; the deskTop says what with
; utilName (the file), utilDrive (from) and utilDest (to).
;
; It works on the RBF structures with ReadLSN / WriteLSN, so any file is
; copied whole (a GEOS file's entry and header blocks are inside it):
; the destination's allocation map is read, the descriptor and the data
; sectors found free there (in as few segments as the free space allows),
; the data copied 8 sectors at a time (each drive opened again for its
; turn: the two may be different kinds), the descriptor written with the
; new segments (owner, attributes and dates kept) after the map, and an entry
; added to the folder. A file of that name
; already there is replaced if wanted.
;
; Pasted in the deskTop (2026-12-29; apps/fm/clip.asm): utilCmd is 1 to copy or
; 2 to move, utilDest the drive the file comes from (in its folder, which is
; that drive's current one) and utilDrive the window's, trashLsn the folder it
; goes to there, on the same drive or another. A moved file or folder is
; deleted once its copy is whole.
;
; Onto a HyFS drive on a stock 64K (2026-12-29): HyFS Write has no room beside
; this program and the libraries, and comes in for File Tools' calls only. So the
; file is made and given its size by them (FdMake, FdSize, as Handles does), the
; memory for the turns taken after that, a page a sector, and the data written
; past the view (rv_raww): a data sector is on the drive as it is.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"
                include "devtab.inc"    ; (0.740) sname.inc
                include "clip.inc"
                include "iolib.inc"     ; (0.571) the turns' memory: the I/O
                                        ;   Library's

; (0.567, VM compliance step 4) The data crosses in turns: base memory
; first, as many pages as the pool has free (up to NBMAX, a margin kept),
; taken at run time; then, with a MOOH or a swap file on a drive that is
; not a floppy, a VM handle (stream v0, a sector at a time). Fewer turns:
; fewer changes of drive.
NBMAX           equ     48              ; base memory: pages at most, and
VPMAX           equ     64              ; VM pages at most (VMAlloc's limit)
MAPO            equ     0               ; a sector of the destination's map
SFDO            equ     MAPO+256        ; the file's descriptor
DFDO            equ     SFDO+256        ; the copy's
DIRO            equ     DFDO+256        ; a sector: LSN 0, the directory
NAMO            equ     DIRO+256        ; (0.557) a folder's files' names
        ifdef   INSTALL
NNAM            equ     0
        else
NNAM            equ     32              ;   (17 bytes each, 32 at most)
        endc
SECO            equ     NAMO+NNAM*17    ; (0.567) a sector to or from the stream
DATSZ           equ     SECO+256
FD_SIZ          equ     9
FD_SEG          equ     $10
NSEG            equ     48              ; segments in a descriptor

BX0             equ     40              ; the status box
BX1             equ     215
BY0             equ     70
BY1             equ     121

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     DATSZ
        ifdef   INSTALL
mod_name        fcs     "Install TIGER"
        else
mod_name        fcs     "File Copy"
        endc

;----------------------------------------------------------------------
        ifdef   INSTALL                 ; (2026-12-26) the installer, around
                include "install.inc"   ;   this engine
        else
app_start       lda     utilCmd         ; pasted: from utilDest to utilDrive
                clr     utilCmd
                cmpa    #FC_MOVE
                bhi     fc_drag
                sta     c_pst,pcr
                beq     fc_drag
                lda     utilDest
                ldb     utilDrive
                sta     utilDrive
                stb     utilDest
                ldd     trashLsn
                std     c_top,pcr
fc_drag         ldx     #utilName       ; (utilName changes in a folder)
                leay    c_name,pcr
fc_nm           lda     ,x+
                sta     ,y+
                bne     fc_nm
                lda     utilDest        ; "Copied to FD1:" (0.740: the
                leax    s_to,pcr        ;   device's name)
                leay    s_to0,pcr
                leau    s_to1,pcr
                lbsr    sn_msg
                lda     utilDest        ; a HyFS drive whose writer is not in?
                lbsr    open
                bcs     fc_box          ; (said below)
                ldu     bv_fs
                beq     fc_box
                jsr     6,u
                bne     fc_box
                ldu     bv_fs
                tst     23,u
                bne     fc_box
                inc     c_hy,pcr
                inc     c_free,pcr      ; (no turns' memory to give back)
                lda     dt_h            ; the deskTop, waiting under this, goes,
                cmpa    #$FF            ;   as IO_GETMEM sends it: File Tools and
                beq     fc_box          ;   HyFS Write need its room
                cmpa    app_h
                beq     fc_box
                jsr     dt_evict
fc_box          lbsr    scr_draw
                lda     utilDest
                lbsr    open
                lbcs    e_dst
                tst     c_hy,pcr
                bne     fc_go
fc_mem          ldx     #$FFFF          ; (0.571) the memory for the turns,
                lda     #NBMAX          ;   the I/O Library's (no drive's
                ldb     #VPMAX          ;   swap file barred: a floppy's is
                IO      IO_GETMEM       ;   not counted anyway)
                lbcs    e_mem
                std     c_cap,pcr
fc_go           clr     c_dir,pcr       ; (0.557, 2026-11-09) a
                lda     utilDrive       ;   folder: made on the destination,
                lbsr    open            ;   and the files in it copied into
                lbcs    e_src           ;   it
                jsr     GetCurDir       ; (the folder it is in)
                std     c_src,pcr
                std     c_sdir,pcr
                ldx     #utilName
                stx     <r6
                jsr     FindFile
                lbcs    e_src
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     fc_fold
                lbsr    copy1
                lbra    fc_done
        endc
; (0.687)
; a folder: made on the destination and its whole tree copied. A walk by
; position, no names kept: a stack of (source folder, destination folder,
; entry number), DEPTH levels; each step the source folder read again up
; to its next entry: a folder is made there and gone into, a file copied
; (copy1). Folders deeper than DEPTH are skipped.
fc_fold         lda     dirEntryBuf+OFF_DE_TR_SC ; (its descriptor's LSN)
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     c_sfd,pcr
                jsr     GetCurDir       ; (the source's folder: back after)
                std     c_sod,pcr
        ifndef  INSTALL
                lbsr    fc_self
        endc
                lda     utilDest        ; there: made (or already there)
                lbsr    open
                lbcs    e_dst
                lbsr    to_top          ; (0.566: in its top folder, as a file)
                lbcs    e_dst
                lbsr    fc_mkd          ; D = it
                lbcs    e_dst
                leau    fc_stk,pcr      ; the first level
                stu     fc_sp,pcr
                std     2,u
                ldd     c_sfd,pcr
                std     ,u
                clr     4,u
fw_l            ldu     fc_sp,pcr       ; this level's next entry
                lda     utilDrive
                lbsr    open
                ldu     fc_sp,pcr
                ldd     ,u
                jsr     SetCurDir
; (2026-12-26) the folder's entry read straight from its sectors: through
; Get1stDirEntry and GetNxtDirEntry each file cost the headers of all the
; ones before it again
fw_f            ldu     fc_sp,pcr       ; the folder's descriptor
                ldd     ,u
                leax    mod_end+SFDO,pcr
                jsr     ReadLSN
                lbcs    e_src
                ldu     fc_sp,pcr
                lda     4,u             ; this entry: past its size?
                ldb     #32
                mul
                cmpd    mod_end+SFDO+FD_SIZ+2,pcr
                lbhs    fw_up
                lda     4,u
                inc     4,u             ; (the next time past it)
        ifdef   INSTALL
                lbeq    fw_up           ; (256 entries at most)
        else
                bne     fw_f1
                inc     c_skip,pcr      ; (256 entries at most)
                lbra    fw_up
fw_f1
        endc
                sta     c_k,pcr
                lsra
                lsra
                lsra
                inca
                sta     c_i,pcr         ; its sector in the folder
                leax    mod_end+SFDO,pcr
                leau    src,pcr
                lbsr    cur_init
fw_s1           leau    src,pcr
                lbsr    cur_next
                dec     c_i,pcr
                bne     fw_s1
                leax    mod_end+DIRO,pcr
                jsr     ReadLSN
                lbcs    e_src
                lda     c_k,pcr
                anda    #7
                ldb     #32
                mul
                leax    mod_end+DIRO,pcr
                abx
                lda     ,x
                lbeq    fw_f            ; (an empty one)
                anda    #$7F
                cmpa    #'.
                lbeq    fw_f
        ifdef   INSTALL
                lbsr    in_skip         ; (the installer's own files)
                lbeq    fw_f
        endc
                ldd     30,x            ; its descriptor
                std     c_ffd,pcr
                ldy     #utilName       ; its name (bit 7 on its last)
                ldb     #16
fw_c            lda     ,x+
                pshs    a
                anda    #$7F
                sta     ,y+
                puls    a
                tsta
                bmi     fw_ce
                decb
                bne     fw_c
fw_ce           clr     ,y
                ldd     c_ffd,pcr       ; a folder?
                leax    mod_end+SFDO,pcr
                jsr     ReadLSN
                lbcs    e_src
                tst     mod_end+SFDO,pcr
                bmi     fw_dir
                ldu     fc_sp,pcr       ; a file: into this level's folder
                ldd     2,u
                std     c_dir,pcr
        ifndef  INSTALL
                ldd     ,u
                std     c_sdir,pcr
        endc
                lda     utilDest
                lbsr    open
                ldu     fc_sp,pcr
                ldd     2,u
                jsr     SetCurDir
                lbsr    copy1
                lbra    fw_l
fw_dir          ldu     fc_sp,pcr       ; a folder: one level down, if room
                leax    fc_stk+5*(DEPTH-1),pcr
                pshs    x
                cmpu    ,s++
        ifdef   INSTALL
                lbhs    fw_l
        else
                blo     fw_d1
                inc     c_skip,pcr
                lbra    fw_l
        endc
fw_d1           ldd     c_ffd,pcr
                std     5,u             ; (its source)
                lda     utilDest
                lbsr    open
                ldu     fc_sp,pcr
                ldd     2,u
                jsr     SetCurDir
                lbsr    fc_mkd
                lbcs    e_dst
                ldu     fc_sp,pcr
                leau    5,u
                stu     fc_sp,pcr
                std     2,u
                clr     4,u
                lbra    fw_l
fw_up           ldu     fc_sp,pcr       ; this level done: up one
                leax    fc_stk,pcr
                pshs    x
                cmpu    ,s++
                beq     fw_d
                leau    -5,u
                stu     fc_sp,pcr
                lbra    fw_l
fw_d            lda     utilDrive       ; the source back to the folder it
                lbsr    open            ;   was in
                ldd     c_sod,pcr
                jsr     SetCurDir
        ifdef   INSTALL
                lbra    quit
        else
; done: a file that was cut is deleted now, or the folder with what is in it,
; unless something in it was left out
fc_done         tst     c_skip,pcr
                lbne    e_deep
                lda     c_pst,pcr
                cmpa    #FC_MOVE
                lbne    quit
                tst     c_free,pcr
                bne     fdn_0
                IO      IO_FREEMEM      ; (room for File Tools)
                inc     c_free,pcr
fdn_0
                lda     utilDrive
                lbsr    open
                bcs     fdn_e
                ldd     c_src,pcr
                jsr     SetCurDir
                bcs     fdn_e
                leax    c_name,pcr
                ldy     #utilName
fdn_n           lda     ,x+
                sta     ,y+
                bne     fdn_n
                ldd     c_sfd,pcr       ; a folder: empty first
                beq     fdn_f
                jsr     SetCurDir
                bcs     fdn_e
                lbsr    deltree
                bcs     fdn_e
                ldd     c_src,pcr
                jsr     SetCurDir
                bcs     fdn_e
fdn_f           ldx     #utilName
                stx     <r0
                jsr     DeleteFile
                bcs     fdn_e
                tst     moohN           ; nothing to paste now (no MMU: it is
                lbeq    quit            ;   not on the clipboard)
                clrb
                ldx     #0
                CLIP    CB_CLEAR
                lbra    quit
fdn_e           lbra    e_left
; a folder pasted into itself, or into one in it: no (it would never end)
fc_self         lda     utilDrive
                cmpa    utilDest
                bne     fcs_x
                ldd     c_top,pcr       ; from there up to the top
fcs_l           jsr     SetCurDir
                lbcs    e_src
                jsr     GetCurDir       ; (Y = the top's)
                cmpd    c_sfd,pcr
                lbeq    e_self
                pshs    y
                cmpd    ,s++
                beq     fcs_t
                ldd     #$FFFF
                bra     fcs_l
fcs_t           ldd     c_sod,pcr
                jmp     SetCurDir
fcs_x           rts
DLT_MAX         equ     8
DLT_NAMES       equ     mod_end+SFDO    ; (the buffers are done with)
                include "deltree.inc"
        endc
; fc_mkd: the folder utilName made in the destination's current folder (or
; already there) -> D = its descriptor's LSN, carry set if not
fc_mkd
        ifndef  INSTALL
                lbsr    hy_room
        endc
                ldx     #utilName
                stx     <r0
                jsr     MakeSubDir
                bcc     fmk_f           ; (no room for it: "the other disk is
                cmpx    #INSUFF_SPACE   ;   full", not "could not be written")
                lbeq    e_full
                cmpx    #NAME_EXISTS
                bne     fmk_e
; (2026-12-29: looked for in this folder only. FindFile goes on along the search
; path and in the top folder: a folder pasted into another on its own drive was
; "there already", itself, and its files would have replaced themselves)
fmk_f           jsr     GetCurDir
                std     c_root,pcr
                lbsr    exists
                bcs     fmk_x
                ldd     30,x
                pshs    d
                leax    mod_end+SECO,pcr
                jsr     ReadLSN
                puls    d
                bcs     fmk_x
                tst     mod_end+SECO,pcr
                bpl     fmk_e
                andcc   #$FE
fmk_x           rts
fmk_e           orcc    #1
                rts
DEPTH           equ     8
fc_sp           fdb     0
c_sod           fdb     0
fc_stk          zmb     5*DEPTH

; copy1: utilName, from the source's current folder to the destination's
; (c_dir, or its top folder)
copy1
        ifdef   INSTALL
                lbsr    in_show
        endc
                lda     utilDrive       ; the file: its descriptor, size
                lbsr    open
                lbcs    e_src
        ifndef  INSTALL
                ldd     c_sdir,pcr      ; (the drive may be the same: its
                jsr     SetCurDir       ;   folder was the copy's)
                lbcs    e_src
        endc
                ldx     #utilName
                stx     <r6
                jsr     FindFile
                lbcs    e_src
                lda     <r1L            ; LSN = (track - 1) * 256 + sector
                deca
                ldb     <r1H
                leax    mod_end+SFDO,pcr
                jsr     ReadLSN
                lbcs    e_src
                ldd     #0              ; its sectors: the segments' counts
                std     c_n,pcr
                leax    mod_end+SFDO+FD_SEG,pcr
sz_l            ldd     3,x
                beq     sz_x
                addd    c_n,pcr
                std     c_n,pcr
                leax    5,x
                pshs    x
                leay    mod_end+SFDO+256,pcr
                cmpy    ,s++
                bhi     sz_l
sz_x
                lda     utilDest        ; the destination: one there already?
                lbsr    open
                lbcs    e_dst
                ldd     c_dir,pcr       ; (0.566) a single file: into the top
                bne     ds_in           ;   folder (a folder's files: into it)
                lbsr    to_top
                lbcs    e_dst
ds_in
        ifndef  INSTALL
                ldd     c_dir,pcr       ; (likewise)
                beq     ds_in1
                jsr     SetCurDir
                lbcs    e_dst
ds_in1
        endc
                jsr     GetCurDir       ; the folder it goes to
                lbcs    e_dst
                std     c_root,pcr
                lbsr    exists          ; (0.566) there only: FindFile looks
                bcs     ds_new          ;   along the search path too, and
                                        ;   found Applications' Tora for the
                                        ;   top folder (Yes deleted that one)
        ifdef   INSTALL
                lbsr    in_have         ; replaced, or the owner's: kept
                lbne    c1_x
        else
                ldx     #utilName
                stx     <a2
                leax    dlg_repl,pcr
                lbsr    dlg
                cmpa    #YES
                lbne    quit
        endc
        ifndef  INSTALL
                lbsr    hy_room
        endc
                ldx     #utilName
                stx     <r0
                jsr     DeleteFile
                lbcs    e_dst
ds_new
        ifndef  INSTALL
                tst     c_hy,pcr
                lbne    hy_new
        endc
                ldd     #0              ; its LSN 0, its map
                leax    mod_end+DIRO,pcr
                jsr     ReadLSN
                lbcs    e_dst
                ldd     mod_end+DIRO+1,pcr ; DD.TOT (low 16 bits)
                std     c_tot,pcr
                lda     #$FF            ; (0.564) the map: a sector at a
                sta     c_msec,pcr      ;   time, as nextfree comes to it
                clr     c_mdirty,pcr    ;   (a hard drive's is 30 sectors)
ds_1
                ldd     #0              ; the copy's descriptor: the first
                std     c_l,pcr         ;   free sector
                lbsr    nextfree
                lbcs    e_full
                std     c_fd,pcr
                inc     c_al,pcr        ; (0.700) sectors taken: given back
                clr     c_ns,pcr        ;   if it fails (unalloc); no
                                        ;   segment yet (a folder's second
                                        ;   file saw the first's count)
                leax    mod_end+SFDO,pcr ; the source's, segments cleared
                leay    mod_end+DFDO,pcr
                clrb
fd_cp           lda     ,x+
                sta     ,y+
                decb
                bne     fd_cp
                leax    mod_end+DFDO+FD_SEG,pcr
                ldb     #256-FD_SEG
fd_cl           clr     ,x+
                decb
                bne     fd_cl
                lda     #1              ; FD.LNK: one entry points at it
                sta     mod_end+DFDO+8,pcr
                leax    mod_end+DFDO+FD_SEG-5,pcr ; (before the first)
                stx     c_seg,pcr
                ldd     c_n,pcr         ; the data: free sectors, joined
                std     c_left,pcr      ;   into segments when adjacent
al_lp           ldd     c_left,pcr
                beq     al_x
                lbsr    nextfree
                lbcs    e_full
                std     c_t,pcr
                ldx     c_seg,pcr
                tst     c_ns,pcr        ; the last segment: does it end
                beq     al_new          ;   just before this one?
                ldd     3,x
                addd    1,x
                cmpd    c_t,pcr
                bne     al_new
                ldd     3,x
                addd    #1
                std     3,x
                bra     al_nx
al_new          leax    5,x
                pshs    x
                leay    mod_end+DFDO+FD_SEG+NSEG*5,pcr
                cmpy    ,s++
                lbls    e_frag
                stx     c_seg,pcr
                inc     c_ns,pcr
                ldd     c_t,pcr
                std     1,x
                ldd     #1
                std     3,x
al_nx           ldd     c_left,pcr
                subd    #1
                std     c_left,pcr
                bra     al_lp
al_x
                leax    mod_end+SFDO,pcr ; the data across, CAP at a time
                leau    src,pcr
                lbsr    cur_init
                leax    mod_end+DFDO,pcr
                leau    dst,pcr
                lbsr    cur_init
                ldd     c_n,pcr
                std     c_left,pcr
cp_lp           ldd     c_left,pcr
                lbeq    cp_x
                lda     utilDrive
                lbsr    open
                lbcs    e_src
                ldd     #0
                std     c_rk,pcr
cp_rd           ldd     c_rk,pcr
                cmpd    c_cap,pcr
                bhs     cp_w
                ldd     c_left,pcr
                beq     cp_w
                subd    #1
                std     c_left,pcr
                leau    src,pcr
                lbsr    cur_next
                tfr     d,y             ; (0.571) into the turn's next slot
                ldd     c_rk,pcr
        ifdef   INSTALL
                lbsr    in_rds
        else
                lbsr    c_rds
        endc
                bcc     cp_rn
                cmpx    #0              ; (VM had no room)
                lbeq    e_mem
                lbra    e_src
cp_rn           ldd     c_rk,pcr
                addd    #1
                std     c_rk,pcr
                bra     cp_rd
cp_w            lda     utilDest
                lbsr    open
                lbcs    e_dst
                ldd     #0
                std     c_ri,pcr
cp_wl           ldd     c_ri,pcr
                cmpd    c_rk,pcr
                bhs     cp_nx
                leau    dst,pcr
                lbsr    cur_next
                tfr     d,y             ; (0.571) the slot to its sector
                ldd     c_ri,pcr
        ifdef   INSTALL
                lbsr    in_wrs
        else
                lbsr    c_wrs
        endc
                lbcs    e_dst
                ldd     c_ri,pcr
                addd    #1
                std     c_ri,pcr
                bra     cp_wl
cp_nx           lbsr    progress
                lbra    cp_lp
cp_x
        ifndef  INSTALL
                tst     c_hy,pcr
                lbne    hy_done
        endc
                lbsr    mapout          ; the map first (below)
                lbcs    e_dst
                ldd     c_fd,pcr        ; the descriptor
                leax    mod_end+DFDO,pcr
                jsr     WriteLSN
                lbcs    e_dst
                lbsr    direntry        ; the entry in the root directory
                lbcs    e_dir
                lbsr    mapout          ; the map, if the folder grew
                lbcs    e_dst
                clr     c_al,pcr        ; (the copy is whole)
        ifdef   INSTALL
                lbsr    in_file
c1_x            rts
quit            lbra    in_ret
        else
                rts
quit            tst     c_free,pcr
                bne     q_0
                IO      IO_FREEMEM      ; (0.571) the turns' memory back
q_0             lbsr    hy_room         ; (nothing left in the pool's middle: the
                tst     c_hy,pcr        ;   deskTop's code would go round it, and
                beq     q_01            ;   the UI Library find no room)
                jsr     td_evict
q_01            tst     c_pst,pcr       ; pasted: the window's drive and folder
                beq     q_00
                lda     utilDest
                lbsr    open
                ldd     c_top,pcr
                jsr     SetCurDir
                jmp     EnterDeskTop
q_00            ldd     c_odir,pcr      ; (0.566) the destination's folder
                beq     q_1             ;   as it was
                lda     utilDest
                lbsr    open
                ldd     c_odir,pcr
                jsr     SetCurDir
q_1             lda     utilDrive
                jsr     SetDevice
                jmp     EnterDeskTop
        endc

e_src           leax    s_esrc,pcr
                bra     e_any
e_dst
        ifndef  INSTALL
                cmpx    #INSUFF_SPACE
                beq     e_full
                cmpx    #DIR_FULL
                beq     e_dir
                cmpx    #NO_MEMORY
                beq     e_mem
                cmpx    #WR_PR_ON       ; (a HyFS drive with no MMU: no room for
                bne     e_dst1          ;   its writer)
                tst     moohN
                beq     e_mem
e_dst1
        endc
                leax    s_edst,pcr
                bra     e_any
e_full          leax    s_efull,pcr
                bra     e_any
e_frag          ldd     c_t,pcr         ; (0.700: the sector just taken, in
                lbsr    mapfree         ;   no segment)
                leax    s_efrag,pcr
                bra     e_any
e_dir           leax    s_edir,pcr
                bra     e_any
        ifndef  INSTALL
e_deep          leax    s_edeep,pcr
                bra     e_any
e_left          leax    s_eleft,pcr
                bra     e_any
e_self          leax    s_eself,pcr
                bra     e_any
        endc
e_mem           leax    s_emem,pcr
e_any           stx     <a2
        ifdef   INSTALL
                inc     in_bad,pcr
        endc
        ifndef  INSTALL
                lbsr    hy_undo
        endc
                lbsr    unalloc         ; (0.700) a copy stopped part way: its
                leax    dlg_err,pcr     ;   sectors given back
                lbsr    dlg
                lbra    quit

        ifndef  INSTALL
;----------------------------------------------------------------------
; a file onto a HyFS drive with no writer in memory (the top): utilName in the
; current folder, c_root; the source's descriptor in SFDO, c_n sectors
;----------------------------------------------------------------------
HY_MAX          equ     48              ; pages for the turns, at most
hy_new          lbsr    hy_room
                ldx     #utilName
                stx     <r0
                clra
                lbsr     hy_mk
                lbcs    e_dst
                stx     c_fd,pcr
                inc     c_made,pcr
                ldd     c_n,pcr         ; its size, and its sectors at least
                pshs    d
                ldd     mod_end+SFDO+FD_SIZ+2,pcr
                pshs    d
                ldd     mod_end+SFDO+FD_SIZ,pcr
                pshs    d
                sts     <r0             ; (not in the program: its pages may be
                ldd     c_fd,pcr        ;   lent for the call)
                lbsr     hy_sz
                leas    6,s             ; (the carry kept)
                lbcs    e_dst
                ldd     c_n,pcr
                lbeq    hy_done
                std     c_left,pcr
                ldd     c_fd,pcr        ; where its sectors are
                leax    mod_end+DFDO,pcr
                jsr     ReadLSN
                lbcs    e_dst
                lbsr    progress        ; (the UI Library in, before the memory)
                jsr     mm_free_pages
                subd    #6              ; (some for the system)
                bhi     hyn_1
                ldd     #1
hyn_1           cmpd    #HY_MAX
                bls     hyn_2
                ldd     #HY_MAX
hyn_2           cmpd    c_n,pcr
                bls     hyn_3
                ldd     c_n,pcr
hyn_3           pshs    b
                jsr     mm_alloc        ; B pages in a row -> X
                puls    b
                bcc     hyn_4
                decb
                bne     hyn_3
                lbra    e_mem
hyn_4           stx     c_buf,pcr
                clra
                std     c_cap,pcr
                lbra    al_x
hy_done         bsr     hy_free
                clr     c_made,pcr
                rts
; before a call of File Tools that writes there: the UI Library out, and File
; Tools itself, so that it comes to the pool's bottom and HyFS Write's 18 pages
; in a row stay free above it
hy_room         tst     c_hy,pcr
                beq     hyr_x
                ldx     #ui_desc
                jsr     md_free
                ldx     #ft_desc
                jsr     md_free
hyr_x           rts
hy_free         ldx     c_buf,pcr
                beq     hyf_x
                ldb     c_cap+1,pcr
                jsr     mm_rel
                ldd     #0
                std     c_buf,pcr
hyf_x           rts
; a copy that stopped: its file goes again
hy_undo         bsr     hy_free
                tst     c_made,pcr
                beq     hyf_x
                clr     c_made,pcr
                lda     utilDest
                lbsr    open
                bcs     hyf_x
                ldd     c_root,pcr
                jsr     SetCurDir
                bcs     hyf_x
                bsr     hy_room
                ldx     #utilName
                stx     <r0
                jmp     DeleteFile
; File Tools' 21 and 22, called as the Kernal's own are
hy_mk           leas    -2,s
                pshs    d,x,y,u
                ldb     #21*3
                jmp     ftg_ix
hy_sz           leas    -2,s
                pshs    d,x,y,u
                ldb     #22*3
                jmp     ftg_ix

; c_rds, c_wrs: D = a slot of the turn, Y = a sector: read into it, written
c_rds           tst     c_hy,pcr
                bne     cr_hy
                IO      IO_RDSEC
                rts
cr_hy           bsr     c_slot
                jmp     ReadLSN
c_wrs           tst     c_hy,pcr
                bne     cw_hy
                IO      IO_WRSEC
                rts
cw_hy           bsr     c_slot          ; X = its page, D = the sector
                exg     d,x
                tfr     d,y
                ldd     bv_fs
                addd    #14             ; rv_raww
                pshs    d
                ldu     #1
                lda     utilDest
                clrb
                jsr     [,s]
                leas    2,s             ; (the carry kept)
                rts
c_slot          exg     a,b
                addd    c_buf,pcr
                tfr     d,x
                tfr     y,d
                rts
        endc

;----------------------------------------------------------------------
; unalloc (0.700; the to-do: "if a copy stops part way, map sectors already
; written back keep the sectors taken"): the copy's descriptor and its
; segments' sectors freed in the destination's map, the map written back.
; Errors ignored (the drive may be what failed).
unalloc         tst     c_al,pcr
                beq     ua_x
                clr     c_al,pcr
                lda     utilDest
                lbsr    open
                bcs     ua_x
                ldd     c_fd,pcr
                bsr     mapfree
                leax    mod_end+DFDO+FD_SEG,pcr
ua_l            ldd     3,x             ; (the segments: LSN, count)
                beq     ua_f
                std     c_t,pcr
                ldd     1,x
                std     c_l,pcr
ua_s            pshs    x
                ldd     c_l,pcr
                bsr     mapfree
                puls    x
                bcs     ua_f
                ldd     c_l,pcr
                addd    #1
                std     c_l,pcr
                ldd     c_t,pcr
                subd    #1
                std     c_t,pcr
                bne     ua_s
                leax    5,x
                pshs    x
                leay    mod_end+DFDO+FD_SEG+NSEG*5,pcr
                cmpy    ,s++
                bhi     ua_l
ua_f            lbsr    mapflush
ua_x            rts
; mapfree: D = a sector: free in the map. Carry set: a disk error
mapfree         pshs    d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; A = the map's sector, B = the byte
                cmpa    c_msec,pcr
                beq     mf_in
                pshs    b
                lbsr    mapget
                puls    b
                bcs     mf_e
mf_in           leax    mod_end+MAPO,pcr
                abx
                ldb     1,s
                andb    #7
                leay    bits,pcr
                lda     b,y
                coma
                anda    ,x
                sta     ,x
                lda     #1
                sta     c_mdirty,pcr
                puls    d
                andcc   #$FE
                rts
mf_e            puls    d,pc

;----------------------------------------------------------------------
; nextfree: from c_l on, the next free sector in the map: marked in use,
; D = it, c_l past it. Carry set: none left
nextfree        ldd     c_l,pcr
nf_l            cmpd    c_tot,pcr
                bhs     nf_no
                pshs    d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb                    ; A = the map's sector, B = the byte
                cmpa    c_msec,pcr
                beq     nf_in
                pshs    b
                lbsr    mapget
                puls    b
                bcs     nf_err
nf_in           leax    mod_end+MAPO,pcr
                abx
                ldb     1,s
                andb    #7
                leay    bits,pcr
                lda     b,y
                bita    ,x
                beq     nf_got
                puls    d
                addd    #1
                bra     nf_l
nf_got          ora     ,x
                sta     ,x
                sta     c_mdirty,pcr    ; (A is not 0: the sector changed)
                puls    d
                pshs    d
                addd    #1
                std     c_l,pcr
                puls    d
                andcc   #$FE
                rts
nf_err          puls    d
nf_no           orcc    #1
                rts

; mapget: A = a sector of the map (from 0): the one held written back if
; changed, then that one read. mapflush: the one held written back if
; changed. Carry set: a disk error
mapget          pshs    a
                bsr     mapflush
                bcs     mg_x
                lda     #$FF
                sta     c_msec,pcr
                lda     ,s
                inca
                tfr     a,b
                clra
                leax    mod_end+MAPO,pcr
                jsr     ReadLSN
                bcs     mg_x
                lda     ,s
                sta     c_msec,pcr
                andcc   #$FE
mg_x            puls    a,pc
; mapout (2026-12-29): written back and forgotten, before a descriptor is
; written: for one of more than two segments HyFS takes a sector itself (its
; extent block), and took one given out here that the map on the drive still
; had as free; the file's data or another's was overwritten
mapout          bsr     mapflush
                lda     #$FF            ; (the carry kept)
                sta     c_msec,pcr
                rts
mapflush        tst     c_mdirty,pcr
                beq     mf_ok
                lda     c_msec,pcr
                inca
                tfr     a,b
                clra
                leax    mod_end+MAPO,pcr
                jsr     WriteLSN
                bcs     mf_x
                clr     c_mdirty,pcr
mf_ok           andcc   #$FE
mf_x            rts
bits            fcb     $80,$40,$20,$10,$08,$04,$02,$01

; a walk through a descriptor's sectors: U = its state (pointer, left,
; next); cur_init: X = the descriptor; cur_next: D = the next sector
cur_init        leax    FD_SEG,x
                stx     ,u
                ldd     #0
                std     2,u
                rts
cur_next        ldd     2,u
                bne     cn_have
                ldx     ,u              ; the next segment
                ldd     1,x
                std     4,u
                ldd     3,x
                std     2,u
                leax    5,x
                stx     ,u
cn_have         ldd     2,u
                subd    #1
                std     2,u
                ldd     4,u
                addd    #1
                std     4,u
                subd    #1
                rts
src             zmb     6
dst             zmb     6

; direntry: the root directory's first empty entry (a free slot, or past
; its size, within its sectors): the name and the descriptor's LSN; its
; size grown when the entry is past it. Carry set: no room, or a disk error
direntry        ldd     c_root,pcr      ; its descriptor (in SFDO: done with)
                leax    mod_end+SFDO,pcr
                jsr     ReadLSN
                lbcs    de_x
                ldd     #0              ; its sectors
                std     c_t,pcr
                leax    mod_end+SFDO+FD_SEG,pcr
de_cnt          ldd     3,x
                beq     de_c2
                addd    c_t,pcr
                std     c_t,pcr
                leax    5,x
                bra     de_cnt
de_c2           leax    mod_end+SFDO,pcr
                leau    src,pcr
                lbsr    cur_init
                ldd     #0              ; the entry's offset in the directory
                std     c_off,pcr
de_sec          ldd     c_t,pcr         ; no sectors left: no room
                beq     de_full
                subd    #1
                std     c_t,pcr
                leau    src,pcr
                lbsr    cur_next
                std     c_dl,pcr
                leax    mod_end+DIRO,pcr
                jsr     ReadLSN
                lbcs    de_x
                clr     c_k,pcr
de_ent          ldb     c_k,pcr         ; this entry: empty?
                leax    mod_end+DIRO,pcr
                abx
                tst     ,x
                lbeq    de_put
                ldd     c_off,pcr
                addd    #32
                std     c_off,pcr
                lda     c_k,pcr
                adda    #32
                sta     c_k,pcr
                bne     de_ent
                bra     de_sec
; (2026-12-26) the folder is full: it grows by a sector (MakeDir gives it 4,
; 32 names; System has more on a hard drive)
de_full         ldd     #0              ; a free one, near the front
                std     c_l,pcr
                lbsr    nextfree
                bcs     de_no
                std     c_dl,pcr
                leax    mod_end+SFDO+FD_SEG,pcr ; its last segment
                clrb
de_g1           tst     5+3,x
                bne     de_g2
                tst     5+4,x
                beq     de_g3
de_g2           leax    5,x
                incb
                cmpb    #NSEG-2
                blo     de_g1
                bra     de_no
de_g3           ldd     1,x             ; joined to it if it follows
                addd    3,x
                cmpd    c_dl,pcr
                beq     de_g4
                leax    5,x
                clr     ,x
                ldd     c_dl,pcr
                std     1,x
                ldd     #0
                std     3,x
de_g4           ldd     3,x
                addd    #1
                std     3,x
                leax    mod_end+DIRO,pcr ; empty
                clrb
de_g5           clr     ,x+
                decb
                bne     de_g5
                lbsr    mapout
                lbcs    de_x
                ldd     c_root,pcr      ; its descriptor says so (the entry
                leax    mod_end+SFDO,pcr ;  is written, then its size)
                jsr     WriteLSN
                lbcs    de_x
                leax    mod_end+DIRO,pcr
                bra     de_put
de_no           orcc    #1
de_x            rts
de_put          stx     c_seg,pcr       ; the name (bit 7 on its last), the
                ldb     #32             ;   descriptor's LSN
dp_c            clr     ,x+
                decb
                bne     dp_c
                ldx     c_seg,pcr
                ldy     #utilName
dp_n            lda     ,y+
                beq     dp_ne
                sta     ,x+
                bra     dp_n
dp_ne           lda     -1,x
                ora     #$80
                sta     -1,x
                ldx     c_seg,pcr
                ldd     c_fd,pcr
                std     30,x
                ldd     c_dl,pcr
                leax    mod_end+DIRO,pcr
                jsr     WriteLSN
                lbcs    de_x
                ldd     c_off,pcr       ; past the size: the size grows
                addd    #32
                cmpd    mod_end+SFDO+FD_SIZ+2,pcr
                bls     de_ok
                std     mod_end+SFDO+FD_SIZ+2,pcr
                ldd     c_root,pcr
                leax    mod_end+SFDO,pcr
                jsr     WriteLSN
                lbcs    de_x
de_ok           andcc   #$FE
                rts

;----------------------------------------------------------------------
; to_top (0.566): the destination's current folder kept (c_odir, put back
; at quit), then its top folder current
to_top          jsr     GetCurDir
                bcs     tt_x
                std     c_odir,pcr
        ifdef   INSTALL
                ldd     #0
        else
                ldd     c_top,pcr       ; (2026-12-29: or the folder pasted to)
        endc
                jsr     SetCurDir
tt_x            rts

; exists (0.566): carry clear if utilName is in the folder c_root itself
; (its descriptor read into DFDO, its sectors into SECO, both free now;
; the walk's state in dst)
exists          ldd     c_root,pcr
                leax    mod_end+DFDO,pcr
                jsr     ReadLSN
                bcs     ex_no
                ldd     mod_end+DFDO+FD_SIZ+2,pcr ; its size: entries' bytes
                addd    #255
                sta     c_k,pcr         ; sectors to look in
                leax    mod_end+DFDO,pcr
                leau    dst,pcr
                lbsr    cur_init
ex_sec          tst     c_k,pcr
                beq     ex_no
                dec     c_k,pcr
                leau    dst,pcr
                lbsr    cur_next
                leax    mod_end+SECO,pcr
                jsr     ReadLSN
                bcs     ex_no
                leax    mod_end+SECO,pcr
ex_ent          tst     ,x              ; an entry in use: the name?
                beq     ex_nx
                ldy     #utilName
                pshs    x
ex_c            lda     ,x
                anda    #$7F
                bsr     ex_up
                pshs    a
                lda     ,y+
                bsr     ex_up
                cmpa    ,s+
                bne     ex_ne
                tst     ,x+             ; its last character?
                bpl     ex_c
                tst     ,y              ; and utilName's
                bne     ex_ne
                puls    x
                andcc   #$FE
                rts
ex_ne           puls    x
ex_nx           leax    32,x
                pshs    x
                leay    mod_end+SECO+256,pcr
                cmpy    ,s++
                bhi     ex_ent
                bra     ex_sec
ex_no           orcc    #1
                rts
ex_up           cmpa    #'a             ; A in capitals
                blo     eu_x
                cmpa    #'z
                bhi     eu_x
                suba    #$20
eu_x            rts

; A = a drive: select it, read its disk's LSN 0
open            jsr     SetDevice
                jmp     OpenDisk
; X = a dialog: A = how it was closed
dlg             stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                rts

        ifndef  INSTALL
scr_draw        lda     #2
                jsr     SetPattern
                clr     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                ldx     #utilName       ; the box (0.536: the UI Library's
                leay    s_to,pcr        ;   progress box)
                UI      UI_PBOX
                bcs     scr_x           ; (no room for the library now: drawn
                inc     c_box,pcr       ;   with the bar)
scr_x           rts
        endc

; the bar: (c_n - c_left) / c_n of 154 pixels
progress
        ifdef   INSTALL
                lbra    in_prog
        else
                tst     c_box,pcr
                bne     prg_1
                lbsr    scr_draw
                tst     c_box,pcr       ; (still none: no bar either)
                beq     scr_x
prg_1           ldd     c_n,pcr         ; (0.536: the UI Library's bar)
                subd    c_left,pcr
                tfr     d,x
                ldy     c_n,pcr
                lda     #1
                UI      UI_PBAR
                rts
        endc

        ifndef  INSTALL
dlg_repl        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_repl1
                fcb     DBVARSTR,16,38
                fcb     a2
                fcb     DBTXTSTR,16,52
                fdb     s_repl2
                fcb     YES,1,72
                fcb     NO,17,72
                fcb     0
        endc
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_err
                fcb     DBVARSTR,16,38
                fcb     a2
                fcb     OK,17,72
                fcb     0

        ifndef  INSTALL
s_to            zmb     24              ; (0.740: built, sn_msg)
s_to0           fcn     "Copied to "
s_to1           fcb     0
        endc
                include "sname.inc"
        ifndef  INSTALL
s_repl1         fcn     "That folder already has"
s_repl2         fcn     "Replace it?"
        endc
s_err           fcn     "The copy stopped:"
s_esrc          fcn     "the file could not be read."
s_edst          fcn     "the file could not be written."
s_efull         fcn     "the other disk is full."
s_efrag         fcn     "its free space is too scattered."
s_edir          fcn     "its directory is full."
        ifndef  INSTALL
s_edeep         fcn     "folders in it are too deep."
s_eleft         fcn     "it is copied, but not deleted."
s_eself         fcn     "a folder can't be put in itself."
FC_MOVE         equ     2
c_pst           fcb     0               ; pasted: 1 copied, 2 moved
c_src           fdb     0               ;   the folder it is in
c_sdir          fdb     0               ; the folder a file is copied from
c_free          fcb     0               ; the turns' memory is back
c_name          zmb     17
c_top           fdb     0               ; where a copy goes: 0 the top folder
c_skip          fcb     0               ; something was left out
c_box           fcb     0               ; the box is there
c_hy            fcb     0               ; onto HyFS without its writer: 1
c_buf           fdb     0               ;   the turn's pages
c_made          fcb     0               ;   the file is there, not whole yet
        endc
s_emem          fcn     "there is not enough memory."

c_n             fdb     0               ; the file's sectors
c_left          fdb     0
c_tot           fdb     0               ; the destination's
c_root          fdb     0
c_dir           fdb     0               ; (0.557) the folder copied into
c_ffd           fdb     0               ;   (an entry's descriptor)
c_sfd           fdb     0               ;   the one copied from
c_odir          fdb     0               ; (0.566) the destination's folder before
c_nn            fcb     0
c_msec          fcb     0               ; (0.564) the map's sector held
c_mdirty        fcb     0               ;   and whether it changed
c_l             fdb     0
c_fd            fdb     0               ; the copy's descriptor
c_seg           fdb     0
c_ns            fcb     0               ; segments made
c_al            fcb     0               ; (0.700) sectors taken for a copy
c_t             fdb     0
c_k             fcb     0
c_i             fcb     0
c_rk            fdb     0               ; (0.567) a turn: sectors read
c_ri            fdb     0               ;   and written
c_cap           fdb     0               ;   sectors a turn holds
c_off           fdb     0
c_dl            fdb     0
ui_rec          zmb     UR_SIZE         ; the UI Library's record (0.536)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
