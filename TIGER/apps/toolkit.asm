; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; toolkit.asm - the Toolkit (0.517): Apple II GEOS's calls that TIGER adds
; (docs/research-geowrite-apple2.md, docs/toolkit.md). A module on the
; system disk ("Toolkit"), loaded by the Kernal the first time a program
; makes one of these calls (kernal/toolstub.asm) and let go when the
; program ends (EnterDeskTop). Its one routine runs call number tkIx/3,
; with A, B, X, Y and U as the caller left them. U and Y are kept.
;
; The parameters are Apple II GEOS's, read from Apple GEOS itself where
; the published lists give only the names (TIGER's own code; nothing of
; Apple's is copied). Folders are RBF directories, named by their
; descriptor's sector (FD LSN) where Apple names a ProDOS key block.
;
;  0 SaveFontData      the font variables (LoadCharSet's) to a save area
;  1 RestoreFontData   and back
;  2 EraseCharacter    A = the character, r11 = x just after it, r1H = the
;                      baseline: its cell erased (to white; dispBufferOn),
;                      r11 = x where it started
;  3 GetPattern        A = pattern number, r0 -> 8 bytes: the pattern copied
;  4 SetUserPattern    A = pattern number, r0 -> 8 bytes: the pattern becomes
;                      them; it is then the current pattern (as SetPattern)
;  5 Bell              a beep, 1000 Hz for a tenth of a second
;  6 CopyLine          r0L = source row, r1 = its left x, r2 = its right x,
;                      r3L = destination row, r4 = its left x: the pixels
;                      copied, on any pixel boundary (dispBufferOn)
;  7 CopyScreenBlock   as CopyLine for rows r0L to r0H (inclusive) to rows
;                      from r3L; overlapping blocks are copied in the safe
;                      order. r0 and r3 are changed (as Apple's)
;  8 CopyFullScreen    rows r0L to r0H, the screen's whole width, to rows
;                      from r3L (the front screen only, as Apple's)
;  9 GetScreenLine     r1L = row, r1H = first byte (8 pixels each), r2L =
;                      bytes, r0 -> a buffer: the screen's bytes as they are
;                      (TIGER's polarity, 1 = white) copied there
; 10 PutScreenLine     the same, the buffer to the screen (dispBufferOn)
; 11 GetPathname       r2 -> a buffer of r0L bytes: the current folder's
;                      path, "/" at the top, "/USER/Letters" below it
; 12 DownDirectory     r9 -> a folder's directory entry (as FindFile or
;                      GetNxtDirEntry gave): into it
; 13 UpDirectory       to the folder holding this one (INCOMPATIBLE at the top)
; 14 GoDirectory       r0 = a folder's FD LSN (0: the top): there
; 15 DeleteDir         r0 -> the name of an empty folder in this one: gone
; 16 FdFTypesInDir     FindFTypes in the folder r1 (FD LSN; 0 the top)
; 17 FndFilinDir       FindFile in the folder r1 alone (no search path)
; 18 DupFile           TIGER's own (from the Kernal: kernal/toolstub.asm)
; 19 GetString         GEOS's (from the Kernal in 0.522, to make room)
; 20 SetMsePic         r0 = 0 or 1: the arrow; else r0 -> a picture: 10
;                      rows, each a halo word then a picture word (GEOS
;                      polarity, the leftmost pixel the top bit, 9 pixels
;                      wide at most), the hot spot its pixel (1, 1)
; 21 DoBOp             GEOS 128's: r0 = A, r1 = B, r2 = bytes, r3L = A's
;                      bank, r3H = B's, Y = 0 A to B, 1 B to A, 2 swap,
;                      3 verify (X = 0 the same, $FF not). Bank 1 is memory;
;                      bank 0, the C128's back RAM, is 64K of virtual
;                      memory, taken the first time (fewer pages if that
;                      is all there is). r0-r3 kept.
;
; Errors: carry set, X = the error (geosconst.inc); else carry clear.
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
                fdb     tk_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Toolkit"
tk_exports      fdb     tk_main

; tk_main: to the call's LBRA in tk_tab, every register as it came
tk_main         leas    -2,s
                pshs    d,x
                leax    tk_tab,pcr
                ldb     tkIx
                abx
                stx     4,s
                puls    d,x,pc

tk_tab          lbra    tk_savef        ; 0
                lbra    tk_restf
                lbra    tk_erase
                lbra    tk_getpat
                lbra    tk_setpat
                lbra    tk_bell         ; 5
                lbra    tk_cline
                lbra    tk_cblock
                lbra    tk_cfull
                lbra    tk_getsl
                lbra    tk_putsl        ; 10
                lbra    tk_path
                lbra    tk_down
                lbra    tk_up
                lbra    tk_go
                lbra    tk_deldir       ; 15
                lbra    tk_ftindir
                lbra    tk_ffindir
                lbra    tk_dupfile      ; 18: DupFile (out of the Kernal, 0.518)
                lbra    tk_err          ; 19: (GetString 0.522-0.655: now the Text
                                        ;   Box module, apps/textin.asm)
                lbra    tk_msepic       ; 20: SetMsePic (0.522)
                lbra    tk_dobop        ; 21: DoBOp (and Move/Swap/VerifyBData)

tk_ok           ldx     #0
                andcc   #~CC_C
                rts
tk_err          orcc    #CC_C           ; X = the error
                rts

;----------------------------------------------------------------------
; Fonts. The save area holds LoadCharSet's 9 variables (baselineOffset to
; currentMode, as GEOS's saveFontTab). It is the module's own, so it is
; forgotten when the module is let go (the program's end).
;----------------------------------------------------------------------
tk_savef        pshs    u
                ldx     #baselineOffset
                leau    tk_font,pcr
                bra     tkf_c
tk_restf        pshs    u
                leax    tk_font,pcr
                ldu     #baselineOffset
tkf_c           ldb     #9
tkf_l           lda     ,x+
                sta     ,u+
                decb
                bne     tkf_l
                lda     t_fblk-currentMode-1,x ; (0.598: and where the font
                sta     t_fblk-currentMode-1,u ;   is: extended RAM's block)
                puls    u,pc

; EraseCharacter: the cell from r11 - width to r11 - 1, rows r1H -
; baselineOffset for the font's height, set to white
tk_erase        pshs    y,u
                jsr     GetRealSize     ; B = width, X = height, A = baseline
                tstb
                beq     tke_x
                stb     tk_w,pcr
                tfr     x,d
                stb     tk_h,pcr
                bsr     tk_save4        ; the caller's r2, r3, r4 and pattern
                ldd     <r11
                subd    #1
                std     <r4             ; right: r11 - 1
                addd    #1
                subb    tk_w,pcr
                sbca    #0
                std     <r3             ; left: r11 - width
                std     tk_x0,pcr
                ldb     <r1H
                subb    <baselineOffset
                bcc     tke_t
                clrb
tke_t           stb     <r2L            ; top
                addb    tk_h,pcr
                decb
                stb     <r2H            ; bottom
                clra
                jsr     SetPattern
                jsr     Rectangle       ; (it uses r11)
                ldd     tk_x0,pcr
                std     <r11
                bsr     tk_rest4
tke_x           puls    y,u,pc

tk_save4        ldd     <r2
                std     tk_sv,pcr
                ldd     <r3
                std     tk_sv+2,pcr
                ldd     <r4
                std     tk_sv+4,pcr
                ldd     <curPattern
                std     tk_sv+6,pcr
                rts
tk_rest4        ldd     tk_sv,pcr
                std     <r2
                ldd     tk_sv+2,pcr
                std     <r3
                ldd     tk_sv+4,pcr
                std     <r4
                ldd     tk_sv+6,pcr
                std     <curPattern
                rts

;----------------------------------------------------------------------
; Patterns (GEOS's, 1 = black, in the Kernal's table: SetPattern finds it)
;----------------------------------------------------------------------
tk_getpat       pshs    y,u
                ldx     <curPattern
                pshs    x
                jsr     SetPattern
                ldx     <curPattern
                ldu     <r0
                bsr     tk_cp8
                puls    x
                stx     <curPattern
                puls    y,u,pc
tk_setpat       pshs    y,u
                jsr     SetPattern
                ldx     <r0
                ldu     <curPattern
                bsr     tk_cp8
                puls    y,u,pc
tk_cp8          ldb     #8
tkc8            lda     ,x+
                sta     ,u+
                decb
                bne     tkc8
                rts

;----------------------------------------------------------------------
; Bell: the single-bit sound (PIA 1 B bit 1, an output since start-up; the
; sound multiplexer is off, so nothing else is heard), 100 cycles of 1000
; Hz with interrupts held. A CoCo 3 runs at twice the speed.
;----------------------------------------------------------------------
BELL_N          equ     53              ; 8 cycles a turn: 500 us at 0.894 MHz
tk_bell         pshs    cc
                orcc    #CC_I|CC_F
                ldy     #BELL_N
                lda     mmuKind
                cmpa    #2
                bne     tkb_1
                ldy     #BELL_N*2+2
tkb_1           ldb     #200
tkb_h           lda     PIA1_DB
                eora    #2
                sta     PIA1_DB
                tfr     y,x
tkb_w           leax    -1,x
                bne     tkb_w
                decb
                bne     tkb_h
                lda     PIA1_DB
                anda    #~2
                sta     PIA1_DB
                puls    cc,pc

;----------------------------------------------------------------------
; Screen copies. Rows are 32 bytes (SCR_BPR) from SCREEN (front) and
; BACKBUF (back); a pixel is a bit, the leftmost the top bit. The pointer
; is taken off first (TempHideMouse). x is 0-255 on the CoCo 2.
;----------------------------------------------------------------------
; CopyLine: one row, on dispBufferOn's screens
tk_cline        pshs    y,u
                lbsr    cl_setup
                bcs     tkcl_x
                lda     <r0L
                sta     cl_sr,pcr
                lda     <r3L
                sta     cl_dr,pcr
                lbsr    cl_both
tkcl_x          puls    y,u,pc

; CopyScreenBlock: rows r0L..r0H to r3L.., top first when moving up, bottom
; first when moving down, so an overlap is copied before it is overwritten
tk_cblock       pshs    y,u
                lbsr    cl_setup
                bcs     tkcb_x
                lda     <r0L
                cmpa    <r3L
                blo     tkcb_dn
tkcb_u          sta     cl_sr,pcr       ; up (or in place): from the top
                ldb     <r3L
                stb     cl_dr,pcr
                lbsr    cl_both
                inc     <r3L
                lda     <r0L
                cmpa    <r0H
                bhs     tkcb_x
                inca
                sta     <r0L
                bra     tkcb_u
tkcb_dn         ldb     <r0H            ; down: from the bottom
                subb    <r0L
                addb    <r3L
                stb     <r3L            ; the last destination row
tkcb_d          lda     <r0H
                sta     cl_sr,pcr
                ldb     <r3L
                stb     cl_dr,pcr
                lbsr    cl_both
                dec     <r3L
                lda     <r0H
                cmpa    <r0L
                bls     tkcb_x
                deca
                sta     <r0H
                bra     tkcb_d
tkcb_x          puls    y,u,pc

; CopyFullScreen: whole rows of the front screen
tk_cfull        pshs    y,u
                jsr     TempHideMouse
                lda     <r0L
                cmpa    <r3L
                blo     tkcf_dn
tkcf_u          ldb     <r3L
                bsr     tkcf_row
                inc     <r3L
                lda     <r0L
                cmpa    <r0H
                bhs     tkcf_x
                inca
                sta     <r0L
                bra     tkcf_u
tkcf_dn         ldb     <r0H
                subb    <r0L
                addb    <r3L
                stb     <r3L
tkcf_d          lda     <r0H
                ldb     <r3L
                bsr     tkcf_row
                dec     <r3L
                lda     <r0H
                cmpa    <r0L
                bls     tkcf_x
                deca
                sta     <r0H
                bra     tkcf_d
tkcf_x          puls    y,u,pc
; A = source row, B = destination row (rows past the bottom: nothing)
tkcf_row        cmpa    #SCR_HEIGHT
                bhs     tkr_x
                cmpb    #SCR_HEIGHT
                bhs     tkr_x
                pshs    d               ; (B kept for DvDirty, 2026-12-20)
                lda     #SCR_BPR
                mul
                addd    #SCREEN
                tfr     d,u
                puls    a
                ldb     #SCR_BPR
                mul
                addd    #SCREEN
                tfr     d,x
                ldb     #SCR_BPR/2
tkr_l           ldy     ,x++
                sty     ,u++
                decb
                bne     tkr_l
                puls    b               ; the row written to DvDirty
                tfr     b,a
                jmp     g_dirty
tkr_x           rts

; GetScreenLine / PutScreenLine: Y -> the row's first byte, X = the buffer
tk_getsl        pshs    y,u
                ldu     #SCREEN         ; (the only screen since 0.525)
                bsr     tk_slrow
                bcs     tkg_x
                jsr     TempHideMouse
tkg_l           lda     ,y+
                sta     ,x+
                decb
                bne     tkg_l
tkg_x           puls    y,u,pc

tk_putsl        pshs    y,u
                jsr     TempHideMouse
                ldu     #SCREEN
                bsr     tkp_one
                lda     <r1L            ; (2026-12-20: DvDirty)
                tfr     a,b
                jsr     g_dirty
                puls    y,u,pc
tkp_one         bsr     tk_slrow
                bcs     tkpo_x
tkpo_l          lda     ,x+
                sta     ,y+
                decb
                bne     tkpo_l
tkpo_x          rts
; U = a screen: Y -> row r1L byte r1H there, X = r0, B = r2L bytes (cut at
; the row's end); carry set if nothing to do
tk_slrow        lda     <r1L
                cmpa    #SCR_HEIGHT
                bhs     tks_no
                ldb     <r1H
                cmpb    #SCR_BPR
                bhs     tks_no
                lda     #SCR_BPR
                suba    <r1H
                ldb     <r2L
                beq     tks_no
                pshs    a
                cmpb    ,s+
                bls     tks_1
                tfr     a,b
tks_1           pshs    b
                lda     <r1L
                ldb     #SCR_BPR
                mul
                addb    <r1H
                adca    #0
                leay    d,u
                ldx     <r0
                puls    b
                andcc   #~CC_C
                rts
tks_no          orcc    #CC_C
                rts

;----------------------------------------------------------------------
; The bit copy. cl_setup works out, from r1, r2 (the source's left and
; right x) and r4 (the destination's left x), the destination's bytes
; cl_jl..cl_jr, their edge masks, and where each one's pixels come from:
; byte j of the destination is source bytes j+q and j+q+1, shifted left s
; (q, s from source x - destination x = 8q + s). Carry set: no pixels.
;----------------------------------------------------------------------
cl_setup        jsr     TempHideMouse
                ldd     <r2             ; width - 1
                subd    <r1
                bcs     cls_no
                tsta
                bne     cls_no
                addb    <r4L            ; the destination's right x
                bcc     cls_1
                ldb     #255            ;   (cut at the screen's edge)
cls_1           tfr     b,a
                lsrb
                lsrb
                lsrb
                stb     cl_jr,pcr
                anda    #7              ; right mask: pixels 0..x&7
                ldb     #$FF
cls_rm          cmpa    #7
                beq     cls_2
                lslb
                inca
                bra     cls_rm
cls_2           stb     cl_rm,pcr
                lda     <r4L
                tfr     a,b
                lsrb
                lsrb
                lsrb
                stb     cl_jl,pcr
                anda    #7              ; left mask: pixels x&7..7
                ldb     #$FF
cls_lm          tsta
                beq     cls_3
                lsrb
                deca
                bra     cls_lm
cls_3           stb     cl_lm,pcr
                ldd     <r1             ; source x - destination x
                subd    <r4
                tfr     b,a
                anda    #7
                sta     cl_s,pcr
                ldd     <r1
                subd    <r4
                asra                    ; q = that >> 3 (signed)
                rorb
                asra
                rorb
                asra
                rorb
                stb     cl_q,pcr
                andcc   #~CC_C
                rts
cls_no          orcc    #CC_C
                rts

; cl_both: row cl_sr to row cl_dr on each screen dispBufferOn chooses
cl_both         lda     cl_sr,pcr
                cmpa    #SCR_HEIGHT
                bhs     clb_x
                lda     cl_dr,pcr
                cmpa    #SCR_HEIGHT
                bhs     clb_x
                ldu     #SCREEN
                bsr     cl_row
                lda     cl_dr,pcr       ; (2026-12-20: DvDirty)
                tfr     a,b
                jmp     g_dirty
clb_x           rts

; cl_row: U = the screen. The new bytes are made in cl_buf first (the rows
; may be the same one), then merged with the edge masks. Source bytes
; outside the row may be read (the rows around it, or the screen's
; neighbours); their pixels always fall outside the masks.
cl_row          lda     cl_sr,pcr
                ldb     #SCR_BPR
                mul
                leax    d,u
                ldb     cl_jl,pcr
                addb    cl_q,pcr
                leax    b,x             ; X -> source byte jl + q
                lda     cl_dr,pcr
                ldb     #SCR_BPR
                mul
                leau    d,u
                ldb     cl_jl,pcr
                leau    b,u
                stu     cl_dp,pcr       ; -> destination byte jl
                leau    cl_buf,pcr
                leay    cl_shl,pcr      ; the shift: into the ladder at 7 - s
                ldb     cl_s,pcr
                lslb
                negb
                leay    b,y
                ldb     cl_jr,pcr
                subb    cl_jl,pcr
                incb
                stb     cl_n,pcr        ; bytes
clr_b           ldd     ,x+             ; source bytes k, k + 1
                jsr     ,y
                sta     ,u+
                dec     cl_n,pcr
                bne     clr_b
                leau    cl_buf,pcr      ; merged: (old AND NOT m) OR (new AND m)
                ldy     cl_dp,pcr
                ldb     cl_jr,pcr
                subb    cl_jl,pcr
                lda     cl_lm,pcr       ; the first byte
                tstb
                bne     clm_1
                anda    cl_rm,pcr       ;   (also the last)
clm_1           bsr     clm_m
                tstb
                beq     clm_x
                decb                    ; the bytes between: copied
                beq     clm_2
clm_l           lda     ,u+
                sta     ,y+
                decb
                bne     clm_l
clm_2           lda     cl_rm,pcr       ; the last
                bsr     clm_m
clm_x           rts
clm_m           sta     cl_m,pcr        ; A = the mask: byte ,u+ into ,y+
                anda    ,u+
                sta     cl_hi,pcr
                lda     cl_m,pcr
                coma
                anda    ,y
                ora     cl_hi,pcr
                sta     ,y+
                rts
                lslb                    ; shift D left 7 - (entry) times
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
                lslb
                rola
cl_shl          rts

;----------------------------------------------------------------------
; Folders. A folder is named by its descriptor's sector (FD LSN). These
; work through the Kernal's folder calls (SetCurDir, GetCurDir) and, for
; the path, read the directories themselves.
;----------------------------------------------------------------------
; GoDirectory: r0 = the folder (0: the top)
tk_go           ldd     <r0
                jmp     SetCurDir

; UpDirectory: to the folder holding this one
tk_up           pshs    y
                jsr     GetCurDir       ; D = here, Y = the top
                bcs     tku_x
                pshs    y
                cmpd    ,s++
                bne     tku_1
                ldx     #INCOMPATIBLE   ; at the top already
                orcc    #CC_C
                bra     tku_x
tku_1           ldd     #$FFFF          ; its ".."
                jsr     SetCurDir
tku_x           puls    y,pc

; DownDirectory: r9 -> a folder's directory entry
tk_down         ldx     <r9
                lda     OFF_GFILE_TYPE,x
                cmpa    #FOLDER
                beq     tkd_1
                ldx     #STRUCT_MISMAT
                lbra    tk_err
tkd_1           lda     OFF_DE_TR_SC,x  ; its FD (GEOS track and sector:
                deca                    ;   track = LSN / 256 + 1)
                ldb     OFF_DE_TR_SC+1,x
                jmp     SetCurDir

; DeleteDir: r0 -> the name of a folder in this one; DeleteFile removes it
; (DIR_NOT_EMPTY if anything is in it)
tk_deldir       pshs    u
                ldd     <r0
                std     <r6
                jsr     rbf_mount
                bcs     tkdd_x
                ldx     #STRUCT_MISMAT
                tst     rs_fs           ; (RS-DOS: no folders)
                bne     tkdd_e
                ldd     rbf_dir         ; in this folder only
                jsr     ff_dir
                bcs     tkdd_x
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     tkdd_1
                ldx     #STRUCT_MISMAT
tkdd_e          orcc    #CC_C
                bra     tkdd_x
tkdd_1          jsr     DeleteFile
tkdd_x          puls    u,pc

; FndFilinDir: r1 = a folder (0: the top), r6 -> a name: FindFile in that
; folder alone
tk_ffindir      pshs    u
                jsr     rbf_mount
                bcs     tkff_x
                tst     rs_fs           ; RS-DOS: its one directory
                beq     tkff_1
                jsr     FindFile
                bra     tkff_x
tkff_1          ldd     <r1
                bne     tkff_2
                ldd     rbf_root_fd
tkff_2          jsr     ff_dir
tkff_x          puls    u,pc

; FdFTypesInDir: r1 = a folder (0: the top), then FindFTypes's own: the
; folder is the current one for the call
tk_ftindir      pshs    u
                jsr     rbf_mount
                bcs     tkft_x
                ldx     rbf_dir
                pshs    x
                ldd     <r1
                bne     tkft_1
                ldd     rbf_root_fd
tkft_1          tst     rs_fs
                bne     tkft_2
                std     rbf_dir
tkft_2          jsr     FindFTypes
                pshs    cc,a,x
                ldd     4,s
                std     rbf_dir
                puls    cc,a,x
                leas    2,s
tkft_x          puls    u,pc

; GetPathname: r2 -> a buffer of r0L bytes: the path. Built from the end
; of tk_path's buffer: each folder's name is found in the folder holding
; it (its ".." entry), by its FD. A folder not found (a damaged disk)
; shows as "?". BFR_OVERFLOW if the path is longer than the buffer.
PATH_MAX        equ     128
tk_path         pshs    y,u
                jsr     GetCurDir       ; D = here, Y = the top
                lbcs    tkp_r
                std     pa_cur,pcr
                sty     pa_top,pcr
                leau    pa_buf+PATH_MAX-1,pcr
                clr     ,u
                tst     rs_fs           ; RS-DOS: the top only
                lbne    tkp_done
tkp_up          ldd     pa_cur,pcr
                cmpd    pa_top,pcr
                lbeq    tkp_done
                ldx     #diskBlkBuf     ; this folder's descriptor
                jsr     rbf_read_lsn
                lbcs    tkp_r
                ldd     diskBlkBuf+RBF_FD_SEG+1 ; its first sector: ".." second
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                lbcs    tkp_r
                ldd     diskBlkBuf+RBF_DIR_ENT+RBF_DIR_FD+1
                std     pa_par,pcr
                ldx     #diskBlkBuf     ; the parent's descriptor: its sectors
                jsr     rbf_read_lsn
                lbcs    tkp_r
                ldd     diskBlkBuf+RBF_FD_SEG+1
                std     pa_lsn,pcr
                ldd     diskBlkBuf+RBF_FD_SEG+3
                std     pa_n,pcr
tkp_sec         ldd     pa_n,pcr
                beq     tkp_unk
                ldd     pa_lsn,pcr
                ldx     #diskBlkBuf
                jsr     rbf_read_lsn
                lbcs    tkp_r
                ldx     #diskBlkBuf
tkp_ent         lda     ,x              ; a used entry with this FD
                beq     tkp_nx
                ldd     RBF_DIR_FD+1,x
                cmpd    pa_cur,pcr
                bne     tkp_nx
                tst     RBF_DIR_FD,x
                beq     tkp_hit
tkp_nx          leax    RBF_DIR_ENT,x
                cmpx    #diskBlkBuf+256
                blo     tkp_ent
                ldd     pa_lsn,pcr
                addd    #1
                std     pa_lsn,pcr
                ldd     pa_n,pcr
                subd    #1
                std     pa_n,pcr
                bra     tkp_sec
tkp_unk         lda     #'?             ; not found: "?"
                bsr     tkp_put
                bcs     tkp_ov
                bra     tkp_sl
tkp_hit         stx     pa_e,pcr        ; the entry (its name first)
                ldb     #RBF_DIR_FD     ; the name's length (bit 7 ends it)
tkp_ln          lda     ,x+
                bmi     tkp_l1
                decb
                bne     tkp_ln
tkp_l1          tfr     x,y             ; Y: just past its last character
tkp_cp          lda     ,-y             ; copied backwards
                anda    #$7F
                bsr     tkp_put
                bcs     tkp_ov
                cmpy    pa_e,pcr
                bhi     tkp_cp
tkp_sl          lda     #'/
                bsr     tkp_put
                bcs     tkp_ov
                ldd     pa_par,pcr
                std     pa_cur,pcr
                lbra    tkp_up
tkp_done        lda     ,u              ; the top: "/"
                bne     tkp_out
                lda     #'/
                bsr     tkp_put
tkp_out         tfr     u,x             ; to the caller's buffer, if it fits
                ldy     <r2
                ldb     <r0L
tkp_o           tstb
                beq     tkp_ov
                decb
                lda     ,x+
                sta     ,y+
                bne     tkp_o
                ldx     #0
                andcc   #~CC_C
                bra     tkp_r
tkp_ov          ldx     #BFR_OVERFLOW
                orcc    #CC_C
tkp_r           puls    y,u,pc
; tkp_put: A before the path so far (U); carry set when the buffer is full
tkp_put         pshs    a
                leau    -1,u
                leax    pa_buf,pcr
                pshs    x
                cmpu    ,s++
                blo     tkpp_f
                puls    a
                sta     ,u
                andcc   #~CC_C
                rts
tkpp_f          leau    1,u
                puls    a
                orcc    #CC_C
                rts

;----------------------------------------------------------------------
; DupFile (TIGER call, moved here from the Kernal in 0.518 to make room):
; r6 = the name of the file to copy, r7 = the copy's name (zero-
; terminated). Its first segment's sectors are copied; the copy is put in
; the current folder.
;----------------------------------------------------------------------
tk_dupfile      pshs    u,y
                ldx     <r7             ; FindFile may use r7
                stx     ddf_dst,pcr
                jsr     FindFile
                lbcs    ddf_err

                ; Read source FD into rbf_scratch
                ldd     f_cur_fd
                ldx     #rbf_scratch
                jsr     ReadLSN
                lbcs    ddf_err

                ; Cache file attributes and segment info
                ldd     rbf_scratch+RBF_FD_SIZ+2
                std     ddf_sz,pcr
                ldd     rbf_scratch+RBF_FD_SEG+1
                std     ddf_src_lsn,pcr
                ldd     rbf_scratch+RBF_FD_SEG+3
                std     ddf_cnt,pcr
                lda     f_is_geos
                sta     ddf_is_geos,pcr

                ; Allocate 1 sector for new FD
                clr     <r3L
                jsr     SetNextFree
                lbcs    ddf_err
                lda     <r3L
                deca
                ldb     <r3H
                std     ddf_new_fd,pcr

                ; Allocate sectors for file data and copy them
                clr     ddf_idx,pcr
                clr     ddf_idx+1,pcr
ddf_lp          ldd     ddf_idx,pcr
                cmpd    ddf_cnt,pcr
                bhs     ddf_data_done

                ; Allocate next sector
                jsr     SetNextFree
                lbcs    ddf_err
                lda     <r3L
                deca
                ldb     <r3H
                std     ddf_cur_lsn,pcr

                ; If first sector, save start LSN
                ldd     ddf_idx,pcr
                bne     ddf_rd
                ldd     ddf_cur_lsn,pcr
                std     ddf_new_start,pcr

ddf_rd          ; Read source sector: ddf_src_lsn + ddf_idx
                ldd     ddf_src_lsn,pcr
                addd    ddf_idx,pcr
                ldx     #diskBlkBuf
                jsr     ReadLSN
                lbcs    ddf_err

                ; If sector 0 of GEOS file, update name in Block 0
                ldd     ddf_idx,pcr
                bne     ddf_wr
                tst     ddf_is_geos,pcr
                beq     ddf_wr

                ; Update GEOS directory entry name in diskBlkBuf+GEO_HDR_OFF+3
                ldx     ddf_dst,pcr
                ldy     #diskBlkBuf+GEO_HDR_OFF+3
                ldb     #16
ddf_gn_lp       lda     ,x+
                beq     ddf_gn_pad
                sta     ,y+
                decb
                bne     ddf_gn_lp
                bra     ddf_wr
ddf_gn_pad      lda     #$A0
                sta     ,y+
                decb
                bne     ddf_gn_pad

ddf_wr          ; Write to new sector: ddf_cur_lsn
                ldd     ddf_cur_lsn,pcr
                ldx     #diskBlkBuf
                jsr     WriteLSN
                lbcs    ddf_err

                ldd     ddf_idx,pcr
                addd    #1
                std     ddf_idx,pcr
                bra     ddf_lp

ddf_data_done   ; Read source FD into diskBlkBuf to preserve permissions, dates, etc.
                ldd     f_cur_fd
                ldx     #diskBlkBuf
                jsr     ReadLSN
                lbcs    ddf_err

                ; Update segment start and count
                ldd     ddf_new_start,pcr
                std     diskBlkBuf+RBF_FD_SEG+1
                ldd     ddf_cnt,pcr
                std     diskBlkBuf+RBF_FD_SEG+3

                ; Write new FD sector to ddf_new_fd
                ldd     ddf_new_fd,pcr
                ldx     #diskBlkBuf
                jsr     WriteLSN
                lbcs    ddf_err

                ; Create entry in root directory
                jsr     GetFreeDirBlk
                lbcs    ddf_err

                ; r5 points to free 32-byte slot in diskBlkBuf
                ldx     <r5
                ldb     #32
ddf_clr_de      clr     ,x+
                decb
                bne     ddf_clr_de

                ; Copy name from nm_buf (up to 28 chars) into slot
                ldx     ddf_dst,pcr
                ldy     <r5
                ldb     #28
ddf_cp_nm       lda     ,x+
                beq     ddf_nm_end
                sta     ,y+
                decb
                bne     ddf_cp_nm
ddf_nm_end      lda     -1,y
                ora     #$80            ; bit 7 on last char
                sta     -1,y

                ; Store FD LSN at byte 29..31 (3 bytes BE)
                ldy     <r5
                clr     29,y
                lda     ddf_new_fd,pcr
                sta     30,y
                lda     ddf_new_fd+1,pcr
                sta     31,y

                ; Write directory sector back to disk
                lda     <r1L            ; (GEOS track and sector: the LSN)
                deca
                ldb     <r1H
                ldx     #diskBlkBuf
                jsr     WriteLSN
                lbcs    ddf_err

                ldx     #0
                andcc   #~CC_C
                puls    y,u,pc

ddf_err         orcc    #CC_C
                puls    y,u,pc

ddf_sz          fdb     0
ddf_src_lsn     fdb     0
ddf_cnt         fdb     0
ddf_is_geos     fcb     0
ddf_new_fd      fdb     0
ddf_cur_lsn     fdb     0
ddf_new_start   fdb     0
ddf_idx         fdb     0
ddf_dst         fdb     0               ; the copy's name

;----------------------------------------------------------------------

;----------------------------------------------------------------------
; SetMsePic: the 8 shifts of the picture made into the Kernal's m_image
; (40 bytes a shift: 10 rows of halo word, picture word)
;----------------------------------------------------------------------
tk_msepic       pshs    y,u
                jsr     HideOnlyMouse
                ldx     <r0
                cmpx    #2
                bhs     tms_1
                leax    tk_arrow,pcr    ; 0, 1: the arrow
tms_1           ldu     #m_image
                clr     tk_w,pcr        ; the shift
tms_s           pshs    x
                ldb     #20             ; 20 words
tms_w           pshs    b
                ldd     ,x++
                ldb     tk_w,pcr        ; (A:B = the word; shifted right)
                pshs    b
                ldd     -2,x
tms_r           tst     ,s
                beq     tms_d
                lsra
                rorb
                dec     ,s
                bra     tms_r
tms_d           leas    1,s
                std     ,u++
                puls    b
                decb
                bne     tms_w
                puls    x
                inc     tk_w,pcr
                lda     tk_w,pcr
                cmpa    #8
                blo     tms_s
                puls    y,u,pc
tk_arrow        fdb     $FE00,$0000     ; the Classic arrow with its halo
                fdb     $FE00,$7C00     ;   (pointer.inc's shift 0)
                fdb     $FE00,$7800
                fdb     $FC00,$7000
                fdb     $FE00,$7800
                fdb     $FF00,$6C00
                fdb     $FF80,$4E00
                fdb     $FF80,$0700
                fdb     $0F80,$0300
                fdb     $0780,$0000

;----------------------------------------------------------------------
; DoBOp: in pieces that do not cross an 8K page of bank 0
;----------------------------------------------------------------------
tk_dobop        pshs    u
                tfr     y,d
                stb     bo_op,pcr
                ldd     <r0
                std     bo_a,pcr
                ldd     <r1
                std     bo_b,pcr
                ldd     <r2
                std     bo_n,pcr
                clr     bo_bad,pcr
                tst     <r3L            ; bank 0 used: its pages, first time
                beq     tbo_v
                tst     <r3H
                bne     tbo_l
tbo_v           lda     bo_h,pcr
                cmpa    #$FF
                bne     tbo_l
                ldb     #8              ; as many of 8 pages as there are
tbo_al          pshs    b
                tfr     b,a
                jsr     VMAlloc
                puls    b
                bcc     tbo_ok
                decb
                bne     tbo_al
                ldx     #INSUFF_SPACE   ; none at all
                orcc    #CC_C
                puls    u,pc
tbo_ok          sta     bo_h,pcr
                stb     bo_pg,pcr
tbo_l           ldd     bo_n,pcr        ; done?
                lbeq    tbo_x
                std     bo_len,pcr
                ldx     bo_a,pcr        ; the piece: to the end of a page
                lda     <r3L            ;   of bank 0
                lbsr    tbo_cut
                ldx     bo_b,pcr
                lda     <r3H
                lbsr    tbo_cut
                ldx     bo_a,pcr        ; where each is
                lda     <r3L
                lbsr    tbo_map
                lbcs    tbo_err
                stx     bo_pa,pcr
                ldx     bo_b,pcr
                lda     <r3H
                lbsr    tbo_map
                lbcs    tbo_err
                stx     bo_pb,pcr
                ldx     bo_pa,pcr
                ldu     bo_pb,pcr
                ldy     bo_len,pcr
                lda     bo_op,pcr
                beq     tbo_ab
                cmpa    #1
                beq     tbo_ba
                cmpa    #2
                beq     tbo_sw
tbo_vf          lda     ,x+             ; 3: verify
                cmpa    ,u+
                bne     tbo_ne
                leay    -1,y
                bne     tbo_vf
                bra     tbo_nx
tbo_ne          lda     #$FF
                sta     bo_bad,pcr
                bra     tbo_nx
tbo_ab          lda     ,x+             ; 0: A to B
                sta     ,u+
                leay    -1,y
                bne     tbo_ab
                bra     tbo_nx
tbo_ba          lda     ,u+             ; 1: B to A
                sta     ,x+
                leay    -1,y
                bne     tbo_ba
                bra     tbo_nx
tbo_sw          lda     ,x              ; 2: swap
                ldb     ,u
                stb     ,x+
                sta     ,u+
                leay    -1,y
                bne     tbo_sw
tbo_nx          ldx     bo_a,pcr        ; the pages let go (written: all but
                lda     <r3L            ;   verify's)
                lbsr    tbo_un
                ldx     bo_b,pcr
                lda     <r3H
                lbsr    tbo_un
                tst     bo_bad,pcr
                bne     tbo_x
                ldd     bo_a,pcr        ; on
                addd    bo_len,pcr
                std     bo_a,pcr
                ldd     bo_b,pcr
                addd    bo_len,pcr
                std     bo_b,pcr
                ldd     bo_n,pcr
                subd    bo_len,pcr
                std     bo_n,pcr
                lbra    tbo_l
tbo_x           ldb     bo_bad,pcr      ; X = 0 or $FF (verify)
                clra
                tfr     d,x
                andcc   #~CC_C
                puls    u,pc
tbo_err         ldx     #INV_RECORD     ; past the pages bank 0 has
                orcc    #CC_C
                puls    u,pc
; tbo_cut: X = an address, A = its bank: bo_len cut at its page's end
tbo_cut         tsta
                bne     tbc_x
                tfr     x,d
                anda    #$1F
                pshs    d
                ldd     #$2000
                subd    ,s++            ; bytes to the page's end
                cmpd    bo_len,pcr
                bhs     tbc_x
                std     bo_len,pcr
tbc_x           rts
; tbo_map: X = an address, A = its bank: X = where it is (bank 0: its
; page mapped); carry set past bank 0's pages
tbo_map         tsta
                bne     tbm_x
                tfr     x,d
                pshs    d
                lsra                    ; the page: address / 8K
                lsra
                lsra
                lsra
                lsra
                cmpa    bo_pg,pcr
                bhs     tbm_bad
                tfr     a,b
                lda     bo_h,pcr
                pshs    b
                jsr     VMMap           ; Y = where
                puls    b
                bcs     tbm_bad
                puls    d
                anda    #$1F
                leax    d,y
                andcc   #~CC_C
                rts
tbm_bad         puls    d
                orcc    #CC_C
tbm_x           rts
; tbo_un: X = an address, A = its bank: bank 0's page let go
tbo_un          tsta
                bne     tbu_x
                tfr     x,d
                lsra
                lsra
                lsra
                lsra
                lsra
                tfr     a,b
                lda     bo_h,pcr
                ldx     #1              ; (changed, unless only verified)
                pshs    a
                lda     bo_op,pcr
                cmpa    #3
                puls    a
                bne     tbu_1
                ldx     #0
tbu_1           jmp     VMUnmap
tbu_x           rts

; module variables (writable: the module is in RAM)
bo_h            fcb     $FF             ; DoBOp: bank 0's VM handle,
bo_pg           fcb     0               ;   its pages,
bo_op           fcb     0               ;   the operation,
bo_a            fdb     0               ;   A, B, bytes left,
bo_b            fdb     0
bo_n            fdb     0
bo_len          fdb     0               ;   this piece,
bo_pa           fdb     0               ;   where A and B are now,
bo_pb           fdb     0
bo_bad          fcb     0               ;   verify: different

tk_font         zmb     16              ; SaveFontData's save area (+6: t_fblk)
tk_sv           zmb     8               ; EraseCharacter: r2, r3, r4, curPattern
tk_x0           fdb     0
tk_w            fcb     0
tk_h            fcb     0
cl_sr           fcb     0               ; source row
cl_dr           fcb     0               ; destination row
cl_jl           fcb     0               ; destination bytes, first and last
cl_jr           fcb     0
cl_lm           fcb     0               ; their edge masks
cl_rm           fcb     0
cl_q            fcb     0               ; source byte = j + q ...
cl_s            fcb     0               ; ... shifted left s
cl_n            fcb     0
cl_j            fcb     0
cl_dp           fdb     0
cl_hi           fcb     0
cl_m            fcb     0
pa_cur          fdb     0               ; GetPathname: the folder being named
pa_top          fdb     0               ;   the top folder
pa_par          fdb     0               ;   the folder holding it
pa_lsn          fdb     0               ;   the sector being read
pa_n            fdb     0               ;   sectors left
pa_e            fdb     0               ;   the entry found
pa_buf          zmb     PATH_MAX
cl_buf          zmb     SCR_BPR


                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
