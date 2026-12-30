; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fontlib.asm - TIGER's Font Library (0.596; 2026-11-12): an
; as-needed library, answering to the Kernal as the Toolkit and the UI and
; I/O libraries do. A program asks for a font by its ID word (or finds
; that from its name); the library reads that size from its GEOS font
; file, keeps it with the others asked for, drops the one unused longest
; for room. include/fontlib.inc: the calls. Called through the Kernal's
; IOCall with $80 and up (kernal/files.asm, fn_desc); loaded the first
; time, let go at EnterDeskTop, where the Kernal also gives back the
; fonts' pages (fn_buf, fn_pg: the Kernal's, so it can).
;
; From TigerWRITE's own font manager (0.012-0.024), after geoWrite's way
; (docs/research-geowrite-apple2.md, "Font management in detail"): the
; disk's font files and their numbers found once (gf_cat); a font's size
; read from its file into pool pages, several back to back, the one
; unused longest thrown out for room (gf_evict). Written to run anywhere
; (PCR).
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "fontlib.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     fn_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Font Library"
fn_exports      fdb     fn_main

; fn_main: to the call's LBRA in fn_tab, every register as it came
fn_main         leas    -2,s
                pshs    d,x
                leax    fn_tab,pcr
                ldb     tkIx
                abx
                stx     4,s
                puls    d,x,pc

fn_tab          lbra    gf_use          ; 0  FN_USE
                lbra    gf_drop         ; 3  FN_DROP
                lbra    fn_find         ; 6  FN_FIND
                lbra    fn_list         ; 9  FN_LIST
                lbra    fn_sizes        ; 12 FN_SIZES
                lbra    fn_have         ; 15 FN_HAVE (0.634)

; FN_HAVE (TIGER 0.634): D = a font ID word: carry clear if it is held now
; (nothing read). The last font that could not be had is forgotten, so the
; next FN_USE of it tries again: TigerWRITE asks before it makes room to
; read a page's fonts (on a MOOH, through pool pages for the moment).
fn_have         pshs    d,x,u
                ldx     #0
                stx     gf_bad,pcr
                leau    gf_tab,pcr
                ldb     #FN_N
fnh_l           ldx     ,u
                cmpx    ,s
                beq     fnh_y
                leau    8,u
                decb
                bne     fnh_l
                orcc    #1
                puls    d,x,u,pc
fnh_y           andcc   #$FE
                puls    d,x,u,pc

; FN_LIST
; (0.600) X, U: the caller's: the names and ID words copied there (the
; library may run from the window, where the caller cannot read it)
fn_list         pshs    x,u
                bsr     gf_known
                lda     gf_nf,pcr       ; the names: 17 bytes each
                ldb     #17
                mul
                leay    gf_names,pcr
                bsr     fnl_cp
                ldx     2,s             ; the ID words: 2 each
                stx     ,s
                ldb     gf_nf,pcr
                clra
                lslb
                leay    gf_ids,pcr
                bsr     fnl_cp
                lda     gf_nf,pcr
                andcc   #$FE
                puls    x,u,pc
; D bytes from Y to the stack's X (fn_list's)
fnl_cp          ldx     2,s
                cmpd    #0
                beq     fnc_x
fnc_l           pshs    a
                lda     ,y+
                sta     ,x+
                puls    a
                subd    #1
                bne     fnc_l
fnc_x           rts
; the disk's fonts looked for, once
gf_known        tst     gf_catd,pcr
                bne     gfk_x
                lbsr    gf_cat
gfk_x           rts

; FN_FIND
fn_find         pshs    x,y,u
                bsr     gf_known
                clr     gf_i,pcr
fnf_l           lda     gf_i,pcr
                cmpa    gf_nf,pcr
                bhs     fnf_no
                ldb     #17
                mul
                leax    gf_names,pcr
                leax    d,x
                ldu     <r0
fnf_c           lda     ,x+
                cmpa    ,u+
                bne     fnf_n
                tsta
                bne     fnf_c
                ldb     gf_i,pcr        ; its ID word
                lslb
                leax    gf_ids,pcr
                ldd     b,x
                andcc   #$FE
                puls    x,y,u,pc
fnf_n           inc     gf_i,pcr
                bra     fnf_l
fnf_no          orcc    #1
                puls    x,y,u,pc

; D = a font ID word (number << 6 | size): the font made current. Carry
; set: it cannot be had.
gf_use          std     gf_want,pcr
                cmpd    #64             ; font 0: the system's own
                blo     gfu_no
                cmpd    gf_bad,pcr
                beq     gfu_no
                leau    gf_tab,pcr
                ldb     #FN_N
gfu_l           ldx     ,u
                cmpx    gf_want,pcr
                beq     gfu_hit
                leau    8,u
                decb
                bne     gfu_l
                lbsr    gf_load         ; U = its entry
                bcs     gfu_bad
gfu_hit         inc     gf_clk,pcr
                lda     gf_clk,pcr
                sta     6,u
                lda     7,u             ; (0.598) in extended RAM
                beq     gfu_p
                deca
                ldx     2,u
                jsr     fx_load
                andcc   #$FE
                rts
gfu_p           ldd     2,u
                addd    fn_buf
                std     <r0
                jsr     LoadCharSet
                andcc   #$FE
                rts
gfu_bad         ldd     gf_want,pcr
                std     gf_bad,pcr
gfu_no          jsr     UseSystemFont
                orcc    #1
                rts

; the buffer and all in it given back (before a box or a save needs the
; room: the File Selector, File Tools)
gf_drop         ldx     fn_buf
                beq     gfd_0
                ldb     fn_pg
                jsr     mm_rel
gfd_0           ldd     #0
                std     fn_buf
                std     gf_xu,pcr
                std     gf_xu+2,pcr
                std     gf_used,pcr
                std     gf_bad,pcr
                leax    gf_tab,pcr
                ldb     #FN_N*8
gfd_c           clr     ,x+
                decb
                bne     gfd_c
                jmp     UseSystemFont

; the font gf_want read from its file. U = its entry; carry set: no.
gf_load         jsr     CloseRecordFile ; a record file the program has open:
                tst     fx_n            ; (0.598) blocks of extended RAM: there
                lbne    gx_load
                lbsr    gf_known        ; (0.634: the disk's fonts looked for
                ldx     fn_buf          ;   first: FindFTypes is File Tools',
                bne     gfl_1           ;   let go below; the buffer: what
                jsr     mm_free_pages   ;   the pool can spare. Short of room, the UI
                cmpd    #FN_PMAX+FN_KEEP ;  Library and File Tools let go
                bhs     gfl_m           ;   first, if they are idle: they are
                ldx     #ui_desc        ;   read again when next called, as
                jsr     md_free         ;   LdDeskAcc lets them go; on a 64K
                ldx     #ft_desc        ;   CoCo 2 they held the fonts' room)
                jsr     md_free
                jsr     mm_free_pages
gfl_m           subd    #FN_KEEP
                lbmi    gfl_no
                cmpd    #FN_PMAX
                bls     gfl_p
                ldd     #FN_PMAX
gfl_p           cmpb    #FN_PMIN
                lblo    gfl_no
gfl_a           stb     fn_pg
                jsr     mm_alloc
                bcc     gfl_g
                ldb     fn_pg           ; (0.634: not in one piece: as many
                decb                    ;   fewer as there are, down to the
                cmpb    #FN_PMIN        ;   least)
                bhs     gfl_a
                lbra    gfl_no
gfl_g           stx     fn_buf
                lda     fn_pg
                clrb
                std     gf_size,pcr
gfl_1           lbsr    gf_hdr          ; its file's header
                lbcs    gfl_no
                bsr     gf_len_of
                lbcs    gfl_no
                cmpd    gf_size,pcr
                lbhi    gfl_no
                lbra    gfl_r
; gf_len_of: fileHeader = gf_want's file's: D = gf_len = that size's
; length (low bytes first in the header). Carry set: no such size.
gf_len_of       ldx     #fileHeader+$82 ; its sizes: this one's place, and
                clrb                    ;   its length (low bytes first)
gfl_s           lda     ,x
                cmpa    gf_want+1,pcr
                bne     gfl_n
                lda     1,x
                cmpa    gf_want,pcr
                beq     gfl_h
gfl_n           leax    2,x
                incb
                cmpb    #15
                blo     gfl_s
gfl_ln          orcc    #1
                rts
gfl_h           lslb
                ldx     #fileHeader+$61
                abx
                lda     1,x
                ldb     ,x
                std     gf_len,pcr
                beq     gfl_ln
                andcc   #$FE
                rts
gfl_r           ldd     gf_used,pcr     ; room, and a free entry: or the one
                addd    gf_len,pcr      ;   unused longest goes
                cmpd    gf_size,pcr
                bhi     gfl_ev
                leau    gf_tab,pcr
                ldb     #FN_N
gfl_e           ldx     ,u
                beq     gfl_rd
                leau    8,u
                decb
                bne     gfl_e
gfl_ev          lbsr    gf_evict
                bra     gfl_r
gfl_rd          pshs    u
                ldd     fn_buf
                addd    gf_used,pcr
                std     gf_dst,pcr
                bsr     gf_rdrec
                puls    u
                bcs     gfl_no
                ldd     gf_want,pcr
                std     ,u
                ldd     gf_used,pcr
                std     2,u
                addd    gf_len,pcr
                std     gf_used,pcr
                ldd     gf_len,pcr
                std     4,u
                andcc   #$FE
                rts
gfl_no          orcc    #1
                rts
; gf_rdrec: gf_want's size read from its file (gf_nm) to gf_dst, gf_len
; bytes (r7 set last: OpenRecordFile does not keep it).
; Carry set: it could not be.
gf_rdrec        ldx     gf_nm,pcr
                stx     <r0
                jsr     OpenRecordFile
                bcs     gfr_x
                lda     gf_want+1,pcr   ; (its record: the point size)
                anda    #63
                jsr     PointRecord
                bcs     gfr_cl
                ldd     gf_len,pcr
                std     <r2
                ldd     gf_dst,pcr
                std     <r7
                jsr     ReadRecord
gfr_cl          pshs    cc
                jsr     CloseRecordFile
                puls    cc
gfr_x           rts

; gx_load (0.598): the font gf_want read into a block of extended RAM (the
; Kernal's, fx_n of them; kernal/fontx.asm), through pool pages for the
; moment it takes. Fonts lie back to back in a block up to GX_TOP; when
; none has room (or the table is full) the block used longest ago is
; emptied. U = its entry; carry set: no.
GX_W640         equ     $1800
GX_TOP          equ     $1D00           ; (0.683: above it, block 0 holds the
                                        ;   system font: kernal/start.asm)
gx_load         lbsr    gf_hdr
                lbcs    gfl_no
                lbsr    gf_len_of
                lbcs    gfl_no
                cmpd    #GX_TOP
                lbhi    gfl_no
gxl_r           leau    gf_tab,pcr      ; a free entry
                ldb     #FN_N
gxl_e           ldx     ,u
                beq     gxl_b
                leau    8,u
                decb
                bne     gxl_e
                bra     gxl_ev
gxl_b           clr     gf_i,pcr        ; a block with room
gxl_bl          lda     gf_i,pcr
                cmpa    fx_n
                bhs     gxl_ev
                lsla
                leax    gf_xu,pcr
                ldd     a,x
                addd    gf_len,pcr
                bsr     gx_top
                bls     gxl_rd
                inc     gf_i,pcr
                bra     gxl_bl
; D past the block's end? (2026-12-30) The Color Computer 3's 640 screens (vidCfg
; 6 and 8) have their letters in block 0, $1800 up (drivers/let640.asm)
gx_top          tst     gf_i,pcr
                bne     gxt_1
                pshs    b
                ldb     vidCfg
                cmpb    #6
                beq     gxt_w
                cmpb    #8
gxt_w           puls    b
                bne     gxt_1
                cmpd    #GX_W640
                rts
gxt_1           cmpd    #GX_TOP
                rts
gxl_ev          lbsr    gx_evict
                bra     gxl_r
gxl_rd          pshs    u
                ldd     gf_len,pcr      ; pool pages for it, for a moment
                addd    #255
                tfr     a,b
                stb     gf_tp,pcr
                jsr     mm_alloc
                lbcs    gxl_er
                stx     gf_tb,pcr
                stx     gf_dst,pcr
                lbsr    gf_rdrec
                bcs     gxl_rel
                lda     gf_i,pcr        ; into the block
                lsla
                leax    gf_xu,pcr
                ldd     a,x
                addd    #WIN_ADDR       ; (0.680: the window, hw.inc)
                std     gf_m,pcr
                tfr     d,y
                ldu     gf_len,pcr
                ldx     gf_tb,pcr
                lda     gf_i,pcr
                jsr     fx_put
                andcc   #$FE
gxl_rel         pshs    cc
                ldx     gf_tb,pcr
                ldb     gf_tp,pcr
                jsr     mm_rel
                puls    cc
gxl_er          puls    u
                lbcs    gfl_no
                ldd     gf_want,pcr     ; the entry
                std     ,u
                ldd     gf_m,pcr
                std     2,u
                ldd     gf_len,pcr
                std     4,u
                lda     gf_i,pcr
                inca
                sta     7,u
                lsla                    ; its block: used further
                leax    gf_xu-2,pcr
                leax    a,x
                ldd     ,x
                addd    gf_len,pcr
                std     ,x
                andcc   #$FE
                rts

; the block used longest ago emptied (its fonts' last use: the latest)
gx_evict        clr     gf_t,pcr        ; (the block's latest)
                lda     #$FF
                sta     gf_ob,pcr       ; (the oldest so far: none)
                clr     gf_i,pcr
gxe_b           lda     gf_i,pcr
                cmpa    fx_n
                bhs     gxe_go
                clr     gf_t,pcr
                leau    gf_tab,pcr
                ldb     #FN_N
gxe_l           lda     7,u
                deca
                cmpa    gf_i,pcr
                bne     gxe_n
                lda     6,u
                suba    gf_clk,pcr      ; (how long ago: the clock wraps)
                nega
                pshs    a
                lda     gf_t,pcr        ; (gf_t: the least "ago" here + 1)
                beq     gxe_s
                deca
                cmpa    ,s
                bls     gxe_k
gxe_s           lda     ,s
                inca
                sta     gf_t,pcr
gxe_k           leas    1,s
gxe_n           leau    8,u
                decb
                bne     gxe_l
                lda     gf_t,pcr        ; empty: use it now (0 "ago" = none)
                beq     gxe_e
                deca
                ldb     gf_ob,pcr
                cmpb    #$FF
                beq     gxe_t
                cmpa    gf_oa,pcr
                bls     gxe_nx
gxe_t           sta     gf_oa,pcr
                ldb     gf_i,pcr
                stb     gf_ob,pcr
gxe_nx          inc     gf_i,pcr
                bra     gxe_b
gxe_e           ldb     gf_i,pcr
                stb     gf_ob,pcr
gxe_go          ldb     gf_ob,pcr       ; empty block gf_ob
                cmpb    #$FF
                beq     gxe_x
                incb
                leau    gf_tab,pcr
                lda     #FN_N
gxe_c           cmpb    7,u
                bne     gxe_cn
                clr     ,u
                clr     1,u
                clr     7,u
gxe_cn          leau    8,u
                deca
                bne     gxe_c
                decb
                lslb
                leax    gf_xu,pcr
                clr     b,x
                incb
                clr     b,x
gxe_x           rts

; gf_want's font file: its header read (fileHeader), gf_nm = its name.
; Carry set: no such font on the disk.
gf_hdr          tst     gf_catd,pcr
                bne     gfh_2
                lbsr    gf_cat
gfh_2           ldd     gf_want,pcr     ; its ID word less the size: the
                andb    #$C0            ;   file (0.597: all ten bits of the
                leax    gf_ids,pcr      ;   number - Manx is 600)
                pshs    d
                clrb
gfh_f           cmpb    gf_nf,pcr
                bhs     gfh_n2
                ldu     ,x++
                cmpu    ,s
                beq     gfh_g0
                incb
                bra     gfh_f
gfh_n2          leas    2,s
                bra     gfh_no
gfh_g0          leas    2,s
gfh_g           lda     #17
                mul
                leax    gf_names,pcr
                leax    d,x
                stx     gf_nm,pcr
                stx     <r6
                jsr     FindFile
                bcs     gfh_x
                ldd     #dirEntryBuf
                std     <r9
                jmp     GetFHdrInfo
gfh_no          orcc    #1
gfh_x           rts

; FN_SIZES
fn_sizes        pshs    x,y,u
                std     gf_want,pcr
                jsr     CloseRecordFile
                bsr     gf_hdr
                bcs     fns_no
                ldu     ,s
                ldx     #fileHeader+$82
                clr     gf_i,pcr
fns_l           ldd     ,x++            ; (low byte first: the size in it)
                beq     fns_e
                anda    #63
                sta     ,u+
                inc     gf_i,pcr
                lda     gf_i,pcr
                cmpa    #15
                blo     fns_l
fns_e           clr     ,u
                lda     gf_i,pcr
                andcc   #$FE
                puls    x,y,u,pc
fns_no          clra
                orcc    #1
                puls    x,y,u,pc

; the font unused longest out of the buffer, those above it moved down
gf_evict        leau    gf_tab,pcr
                ldb     #FN_N
                ldy     #0
                lda     #$FF
                sta     gf_t,pcr
gfe_l           ldx     ,u
                beq     gfe_n
                cmpy    #0
                beq     gfe_t
                lda     6,u
                cmpa    gf_t,pcr
                bhs     gfe_n
gfe_t           lda     6,u
                sta     gf_t,pcr
                tfr     u,y
gfe_n           leau    8,u
                decb
                bne     gfe_l
                cmpy    #0
                beq     gfe_x
                ldd     2,y             ; from its end to the buffer's used
                addd    4,y             ;   end: down by its length
                std     gf_m,pcr
                ldd     fn_buf
                addd    gf_m,pcr
                tfr     d,x             ; X = what is moved
                ldd     fn_buf
                addd    2,y
                tfr     d,u             ; U = to where
                ldd     gf_used,pcr
                subd    gf_m,pcr
                beq     gfe_a
                pshs    y
                tfr     d,y
gfe_m           lda     ,x+
                sta     ,u+
                leay    -1,y
                bne     gfe_m
                puls    y
gfe_a           leau    gf_tab,pcr      ; the entries above it: lower now
                ldb     #FN_N
gfe_o           ldx     ,u
                beq     gfe_p
                ldx     2,u
                cmpx    2,y
                bls     gfe_p
                pshs    b
                ldd     2,u
                subd    4,y
                std     2,u
                puls    b
gfe_p           leau    8,u
                decb
                bne     gfe_o
                ldd     gf_used,pcr
                subd    4,y
                std     gf_used,pcr
                ldd     #0
                std     ,y
gfe_x           rts

; the disk's font files (System's, or its Fonts folder's), each one's
; number from its header: once
gf_cat          inc     gf_catd,pcr
                clr     gf_nf,pcr
                jsr     GetCurDir
                std     gf_cd,pcr
                ldd     #0
                jsr     SetCurDir
                leax    s_gfsys,pcr
                stx     <r6
                jsr     FindFile
                lbcs    gfc_r
                lda     dirEntryBuf+1   ; (its descriptor, from the entry's
                deca                    ;   track and sector)
                ldb     dirEntryBuf+2
                jsr     SetCurDir
                leax    s_gffnt,pcr
                stx     <r6
                jsr     FindFile
                bcs     gfc_f
                lda     dirEntryBuf+1
                deca
                ldb     dirEntryBuf+2
                jsr     SetCurDir
gfc_f           leax    gf_names,pcr
                stx     <r6
                lda     #FONT
                sta     <r7L
                lda     #FN_F
                sta     <r7H
                ldd     #0
                std     <r10
                jsr     FindFTypes
                sta     gf_nf,pcr
                clr     gf_i,pcr
gfc_l           lda     gf_i,pcr
                cmpa    gf_nf,pcr
                bhs     gfc_r
                ldb     #17
                mul
                leax    gf_names,pcr
                leax    d,x
                stx     <r6
                jsr     FindFile
                bcs     gfc_z
                ldd     #dirEntryBuf
                std     <r9
                jsr     GetFHdrInfo
                bcs     gfc_z
                lda     fileHeader+$83  ; (its first size's ID word, low
                ldb     fileHeader+$82  ;   byte first, less the size)
                andb    #$C0
                bra     gfc_s
gfc_z           ldd     #0
gfc_s           pshs    d
                ldb     gf_i,pcr
                lslb
                leax    gf_ids,pcr
                abx
                puls    d
                std     ,x
                inc     gf_i,pcr
                bra     gfc_l
gfc_r           ldd     gf_cd,pcr
                jmp     SetCurDir
s_gfsys         fcn     "System"
s_gffnt         fcn     "Fonts"

gf_size         fdb     0               ;   its size, how much is used
gf_used         fdb     0
gf_tab          zmb     FN_N*8          ; a font: its ID word (0: none), its
                                        ;   (+7, 0.598: its block of extended
                                        ;   RAM + 1, its place then the window
                                        ;   address; 0: in the pool buffer)
                                        ;   place in the buffer, its length,
                                        ;   when it was last used
gf_clk          fcb     0
gf_want         fdb     0
gf_bad          fdb     0               ; the last one that could not be had
gf_len          fdb     0
gf_nm           fdb     0
gf_m            fdb     0
gf_t            fcb     0
gf_xu           fdb     0,0             ; (0.598) each block: bytes used
gf_dst          fdb     0               ; where a font is read to
gf_tb           fdb     0               ;   the pages a font is read into,
gf_tp           fcb     0               ;   how many
gf_ob           fcb     0               ;   the block to empty
gf_oa           fcb     0
gf_i            fcb     0
gf_cd           fdb     0
gf_catd         fcb     0               ; the font files have been looked for
gf_nf           fcb     0               ; how many
gf_ids          zmb     FN_F*2          ; each one's ID word (size 0)
gf_names        zmb     FN_F*17         ;   and name

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
