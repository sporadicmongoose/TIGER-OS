; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; iolreg.asm - the registry (TIGER 0.703; 2026-11-13). Part of the I/O Library (iolib.asm):
; called through IOCall like its other calls, include/iolib.inc.
;
; On a system whose system drive is not a floppy (a hard drive, an SD card,
; DriveWire or FujiNet: its kind, driveType's DRV_KIND bits, not 0), the
; file "TIGER Registry" in that drive's System folder (0.705; the top
; folder in 0.703-0.704, moved from there) holds named settings:
; "Section/Key" names (up to 31 characters) with values of 0-128 bytes, so
; drivers and programs keep their own settings without new fixed bytes in
; TIGER Prefs. On a floppy system there is no registry (the calls say so,
; carry set, X = FILE_NOT_FOUND) and TIGER Prefs is all there is.
;
; The file: one run of RG_N sectors (2K), read and written a sector at a
; time with ReadLSN and WriteLSN into the library's own buffers, so the
; calls never touch the Kernal's file state (an open record file, its
; index, rbf_scratch: a program may have a document open). Sector 0 starts
; "TREG", 1, then 0 0 0 (8 bytes); then, in every sector, entries:
;     the name, zero-terminated; the value's length (0-128); the value
; and a 0 byte (an empty name) after the last. An entry never crosses a
; sector. The current drive is kept: the system drive selected (and
; opened, if it was not the current one) for the call, the caller's put
; back (opened again) after it.
;----------------------------------------------------------------------
RG_N            equ     8               ; the file's sectors
RG_HDR          equ     8               ; sector 0's header
RG_MAXV         equ     128             ; a value's most bytes
RG_MAXN         equ     31              ; a name's most characters
RG_S            equ     256             ; (after mod_end) a registry sector
RG_A            equ     512             ;   a folder's or descriptor's sector
RG_M            equ     768             ;   a sector of the allocation map

;----------------------------------------------------------------------
; IO_RGET: X = a name, Y = a buffer, B = the most bytes to copy ->
; B = the value's length (the whole length, also if more than was asked
; for), the value copied. Carry set, X = the error (FILE_NOT_FOUND: no
; such key, or no registry)
;----------------------------------------------------------------------
io_rget         lbsr    rg_beg
                bcs     rg_fin
                lbsr    rg_seek
                bcs     rg_fin
                ldb     ,x+             ; the length
                stb     rg_vl,pcr
                ldy     rg_y,pcr
                cmpb    rg_b,pcr
                bls     rgg_c
                ldb     rg_b,pcr
rgg_c           tstb
                beq     rgg_x
rgg_l           lda     ,x+
                sta     ,y+
                decb
                bne     rgg_l
rgg_x           ldb     rg_vl,pcr
                stb     rg_b,pcr
                bra     rg_ok

; the calls end here: the caller's drive back; carry and X kept; B = rg_b
rg_ok           ldx     #0
                andcc   #$FE
rg_fin          pshs    cc,x
                lda     rg_cd,pcr
                cmpa    sysDrv
                beq     rgf_x
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
rgf_x           ldb     rg_b,pcr
                puls    cc,x,pc

;----------------------------------------------------------------------
; IO_RSET: X = a name, Y = the value, B = its length (0-128): the key set
; (made, or changed; nothing written if it is the same). Carry set, X =
; the error (INSUFF_SPACE: the registry is full or the value too long,
; FILE_NOT_FOUND: no registry)
;----------------------------------------------------------------------
io_rset         lbsr    rg_beg
                lbcs    rg_fin
                bsr     rs_core
                lbcs    rg_fin
                lbra    rg_ok
; rs_core: the key rg_x set to rg_y's rg_b bytes (the registry found, its
; drive selected). Carry set: X the error
rs_core         lda     rg_b,pcr
                cmpa    #RG_MAXV
                lbhi    rgs_big
                lbsr    rg_nlen         ; the name: 1-31 characters
                lbcs    rgs_big
                lbsr    rg_seek
                bcs     rgs_new
                lda     ,x+             ; there: the same length?
                cmpa    rg_b,pcr
                bne     rgs_del
                ldy     rg_y,pcr        ; the same value: nothing to do
                ldb     rg_b,pcr
                pshs    x
rgs_cmp         tstb
                beq     rgs_same
                lda     ,x+
                cmpa    ,y+
                bne     rgs_diff
                decb
                bra     rgs_cmp
rgs_same        puls    x
                andcc   #$FE
                rts
rgs_diff        puls    x               ; changed in place
                ldy     rg_y,pcr
                ldb     rg_b,pcr
rgs_cp          lda     ,y+
                sta     ,x+
                decb
                bne     rgs_cp
                lbra    rg_wr
rgs_del         lbsr    rg_cut          ; another length: out, then in anew
                lbsr    rg_wr
                bcs     rgs_x
rgs_new         ldb     rg_nl,pcr       ; its size: name, 0, length, value
                addb    #2
                addb    rg_b,pcr
                stb     rg_es,pcr
                clr     rg_sn,pcr
rgs_s           lda     rg_sn,pcr       ; a sector with room for it
                cmpa    rg_n,pcr
                bhs     rgs_full
                lbsr    rg_rd
                bcs     rgs_x
                lbsr    rg_endof        ; X = its end, D = bytes left
                cmpd    rg_es0,pcr
                bhs     rgs_put
                inc     rg_sn,pcr
                bra     rgs_s
rgs_put         ldy     rg_x,pcr        ; the name
rgs_pn          lda     ,y+
                sta     ,x+
                bne     rgs_pn
                ldb     rg_b,pcr        ; the length, the value
                stb     ,x+
                ldy     rg_y,pcr
                tstb
                beq     rgs_pe
rgs_pv          lda     ,y+
                sta     ,x+
                decb
                bne     rgs_pv
rgs_pe          leay    mod_end+RG_S+256,pcr ; a 0 after it, if there is room
                pshs    y
                cmpx    ,s++
                bhs     rgs_w
                clr     ,x
rgs_w           lbra    rg_wr
rgs_full
rgs_big         ldx     #INSUFF_SPACE
                orcc    #1
rgs_x           rts

;----------------------------------------------------------------------
; IO_RDEL: X = a name: the key taken out. Carry set, X = the error
; (FILE_NOT_FOUND: no such key, or no registry)
;----------------------------------------------------------------------
io_rdel         lbsr    rg_beg
                lbcs    rg_fin
                lbsr    rg_seek
                lbcs    rg_fin
                lbsr    rg_cut
                lbsr    rg_wr
                lbcs    rg_fin
                lbra    rg_ok

;----------------------------------------------------------------------
; IO_RLIST: X = a start of names (e.g. "Sound/"; "" for every key), Y = a
; 32-byte buffer, B = which (0 the first): the B-th key whose name starts
; so, its name copied to Y (zero-terminated). Carry set, X =
; FILE_NOT_FOUND: no more (or no registry)
;----------------------------------------------------------------------
io_rlist        lbsr    rg_beg
                lbcs    rg_fin
                clr     rg_sn,pcr
rgl_s           lda     rg_sn,pcr
                cmpa    rg_n,pcr
                bhs     rgl_no
                lbsr    rg_rd
                lbcs    rg_fin
                lbsr    rg_1st
rgl_e           lbsr    rg_atend
                bcs     rgl_ns
                pshs    x               ; the start matches?
                ldy     rg_x,pcr
rgl_c           lda     ,y+
                beq     rgl_m
                cmpa    ,x+
                beq     rgl_c
                puls    x
                bra     rgl_nx
rgl_m           puls    x
                tst     rg_b,pcr
                beq     rgl_got
                dec     rg_b,pcr
rgl_nx          lbsr    rg_skip
                bra     rgl_e
rgl_ns          inc     rg_sn,pcr
                bra     rgl_s
rgl_got         ldy     rg_y,pcr
rgl_cp          lda     ,x+
                sta     ,y+
                bne     rgl_cp
                lbra    rg_ok
rgl_no          ldx     #FILE_NOT_FOUND
                orcc    #1
                lbra    rg_fin

; rg_grow: a free entry made in the folder rg_dfd, the caller's current
; folder and registers r1, r5 kept. Carry set, X = the error
rg_grow         jsr     GetCurDir
                bcs     rgw_x
                ldx     <r1
                ldy     <r5
                pshs    d,x,y
                ldd     rg_dfd,pcr
                jsr     SetCurDir
                bcs     rgw_b
                jsr     GetFreeDirBlk
rgw_b           pshs    cc,x            ; (the answer kept)
                ldd     3,s
                jsr     SetCurDir
                puls    cc,x
                puls    d
                puls    y
                sty     <r1
                puls    y
                sty     <r5
rgw_x           rts

;----------------------------------------------------------------------
; IO_RMAKE: the registry made on the system drive if it has none (an
; empty one, RG_N sectors in one run). Carry set, X = the error
; (FILE_NOT_FOUND: a floppy system, no registry kept; INSUFF_SPACE,
; FULL_DIRECTORY, a disk error)
;----------------------------------------------------------------------
io_rmake        lda     #1              ; (rg_beg: none is not an error)
                sta     rg_mk,pcr
                lbsr    rg_beg
                clr     rg_mk,pcr
                lbcs    rg_fin
                tst     rg_fnd,pcr       ; there already
                lbne    rg_ok
; (2026-12-28) no free entry in its folder: the folder a sector longer
; first (File Tools' GetFreeDirBlk). The registry's sectors were taken, its
; name found no place and they stayed taken, in no file
                ldd     rg_dfo,pcr
                cmpd    #$FFFF
                bne     rgm_rm
                bsr     rg_grow
                lbcs    rg_fin
                ldd     rg_dfd,pcr      ; (its new entry noted)
                leax    s_regnm,pcr
                lbsr    rg_srch
                ldd     rg_dfo,pcr      ; (a disk error, or no room)
                cmpd    #$FFFF
                bne     rgm_rm
                orcc    #1
                lbra    rg_fin
rgm_rm          lbsr    m_init          ; LSN 0 (in RG_A), the map
                lbcs    rg_fin
                ldd     #1              ; a run of 1 + RG_N: its descriptor,
                std     rg_r,pcr        ;   then its sectors
                ldd     #0
                std     rg_c,pcr
rgm_s           ldd     rg_r,pcr
                cmpd    rg_tot,pcr
                bhs     rgm_full
                lbsr    bit
                lbcs    rg_fin
                anda    ,x
                bne     rgm_u
                ldd     rg_c,pcr
                addd    #1
                std     rg_c,pcr
                cmpd    #RG_N+1
                beq     rgm_got
                bra     rgm_nx
rgm_u           ldd     #0
                std     rg_c,pcr
rgm_nx          ldd     rg_r,pcr
                addd    #1
                std     rg_r,pcr
                bra     rgm_s
rgm_full        ldx     #INSUFF_SPACE
                orcc    #1
                lbra    rg_fin
rgm_got         ldd     rg_r,pcr        ; the run: its first sector
                subd    #RG_N
                std     rg_fd,pcr
                std     rg_r,pcr
rgm_t           ldd     rg_r,pcr        ; taken
                lbsr    bit
                lbcs    rg_fin
                ora     ,x
                sta     ,x
                inc     m_dty,pcr
                ldd     rg_r,pcr
                addd    #1
                std     rg_r,pcr
                subd    rg_fd,pcr
                cmpd    #RG_N+1
                blo     rgm_t
                leax    mod_end+RG_S,pcr ; its sectors: empty, the header
                lbsr    rg_clr
                ldd     rg_fd,pcr
                addd    #1
                std     rg_lsn,pcr
                clr     rg_sn,pcr
rgm_z           lda     rg_sn,pcr
                bne     rgm_zw
                leax    mod_end+RG_S,pcr
                leay    s_treg,pcr
                ldb     #RG_HDR
rgm_h           lda     ,y+
                sta     ,x+
                decb
                bne     rgm_h
rgm_zw          lda     #RG_N
                sta     rg_n,pcr
                lbsr    rg_wr
                lbcs    rg_fin
                leax    mod_end+RG_S,pcr
                lbsr    rg_clr
                inc     rg_sn,pcr
                lda     rg_sn,pcr
                cmpa    #RG_N
                blo     rgm_z
                leax    mod_end+RG_A,pcr ; its descriptor
                lbsr    rg_clr
                leax    mod_end+RG_A,pcr
                lda     #$01            ; owner read only: protected (0.705)
                sta     ,x
                lda     year
                sta     3,x
                sta     13,x
                lda     month
                sta     4,x
                sta     14,x
                lda     day
                sta     5,x
                sta     15,x
                lda     hour
                sta     6,x
                lda     minutes
                sta     7,x
                lda     #1              ; FD.LNK
                sta     8,x
                lda     #RG_N           ; FD.SIZ = RG_N sectors
                sta     11,x
                ldd     rg_lsn,pcr      ; one segment
                std     $11,x
                ldd     #RG_N
                std     $13,x
                ldd     rg_fd,pcr
                jsr     WriteLSN
                lbcs    rg_fin
                lbsr    m_flush
                lbcs    rg_fin
                lbsr    rg_dirput       ; its name in the top folder
                lbcs    rg_fin
                lda     #RG_N
                sta     rg_n,pcr
                lda     #1
                sta     rg_fnd,pcr
                lbra    rg_ok

;----------------------------------------------------------------------
; IO_RSYNC (0.705): TIGER Prefs' settings, as the Kernal holds them, put in
; the registry by name (an unchanged one not written): Start-up at every
; start, and the Settings panels (Panels, Drives, Clock) after each save,
; so the registry always holds them. TIGER Prefs stays the start-up copy:
; a launch floppy reads its own before the hard drive is there. Carry set,
; X = the error (FILE_NOT_FOUND: no registry, a floppy system)
;----------------------------------------------------------------------
io_rsync        lbsr    rg_beg          ; (the drive selected once)
                lbcs    rg_fin
                leau    rg_keys,pcr
rgy_l           ldy     ,u++            ; the setting's place (0: the end)
                lbeq    rg_ok
                sty     rg_y,pcr
                ldb     ,u+             ; its length
                stb     rg_b,pcr
                stu     rg_x,pcr        ; its name
rgy_n           tst     ,u+
                bne     rgy_n
                pshs    u
                lbsr    rs_core
                puls    u
                bcc     rgy_l
                lbra    rg_fin
rg_keys         fdb     numDrives       ; numDrives, driveType x 4
                fcb     5
                fcn     "System/Drives"
                fdb     clkFmt
                fcb     1
                fcn     "Clock/Format"
                fdb     inpCfg
                fcb     16
                fcn     "Input/Settings"
                fdb     vidCfg
                fcb     8
                fcn     "Display/Settings"
                fdb     mpiCfg
                fcb     2
                fcn     "MultiPak/Slots"
                fdb     sndCfg
                fcb     2
                fcn     "Sound/Device"
                fdb     sndCfg+2
                fcb     2
                fcn     "Speech/Voice"
                fdb     uiNoAsk
                fcb     1
                fcn     "UI/NoAsk"
                fdb     barStyle        ; (2026-12-30; memmap.inc BS_*)
                fcb     1
                fcn     "Taskbar/Style"
                fdb     0

;----------------------------------------------------------------------
; helpers
;----------------------------------------------------------------------
; rg_beg: the call's registers kept (X rg_x, Y rg_y, B rg_b), the caller's
; drive (rg_cd); the system drive selected (and opened if it was not the
; current one); the registry found (rg_lsn, rg_n; kept while the library
; stays). Carry set, X = the error
rg_beg          stx     rg_x,pcr
                sty     rg_y,pcr
                stb     rg_b,pcr
                lda     curDrive
                anda    #3
                sta     rg_cd,pcr
                lda     sysDrv
                ldx     #driveType
                ldb     a,x
                andb    #DRV_KIND
                beq     rgb_no          ; (a floppy system: no registry)
                adda    #8
                jsr     SetDevice
                lda     sysDrv
                cmpa    rg_cd,pcr
                beq     rgb_o
                jsr     OpenDisk
                bcs     rgb_x
rgb_o           tst     rg_fnd,pcr
                bne     rgb_ok
                lbsr    rg_find
                bcc     rgb_ok
                tst     rg_mk,pcr       ; (IO_RMAKE: none is fine)
                beq     rgb_x
rgb_ok          ldx     #0
                andcc   #$FE
rgb_x           rts
rgb_no          lda     sysDrv          ; (rg_fin: nothing to put back)
                sta     rg_cd,pcr
                ldx     #FILE_NOT_FOUND
                orcc    #1
                rts

; rg_nlen: the name at rg_x: rg_nl its length; carry set if 0 or over 31
rg_nlen         ldx     rg_x,pcr
                clrb
rgn_l           lda     ,x+
                beq     rgn_e
                incb
                cmpb    #RG_MAXN
                bhi     rgn_no
                bra     rgn_l
rgn_e           stb     rg_nl,pcr
                tstb
                beq     rgn_no
                andcc   #$FE
                rts
rgn_no          orcc    #1
                rts

; rg_rd / rg_wr: registry sector rg_sn in RG_S. Carry: X the error
rg_rd           bsr     rg_lsnof
                leax    mod_end+RG_S,pcr
                jmp     ReadLSN
rg_wr           bsr     rg_lsnof
                leax    mod_end+RG_S,pcr
                pshs    d,x
                jsr     WriteLSN
                bcc     rgp_x
                cmpx    #WR_PR_ON       ; (2026-12-28) a HyFS drive with its writer
                bne     rgp_e           ;   not in (18 pages: a stock 64K has no
                ldd     bv_fs           ;   room for it beside this library). The
                beq     rgp_e           ;   registry keeps its size and its place,
                addd    #14             ;   so its sectors need no writer: plainly,
                pshs    y,u             ;   past the view (rv_raww)
                pshs    d
                ldx     6,s             ; the sector
                ldy     8,s             ; the buffer
                ldu     #1
                lda     sysDrv
                clrb
                jsr     [,s]
                leas    2,s
                puls    y,u
                bcs     rgp_e
rgp_x           leas    4,s             ; (the carry kept: clear)
                rts
rgp_e           leas    4,s
                orcc    #1
                rts
rg_lsnof        ldb     rg_sn,pcr
                clra
                addd    rg_lsn,pcr
                rts

; rg_1st: X = the first entry of the sector in RG_S (rg_sn)
rg_1st          leax    mod_end+RG_S,pcr
                tst     rg_sn,pcr
                bne     r1_x
                leax    RG_HDR,x
r1_x            rts

; rg_atend: carry set if X is at the sector's end (an empty name, or no
; room left for an entry)
rg_atend        pshs    d
                leay    mod_end+RG_S+254,pcr
                pshs    y
                cmpx    ,s++
                bhs     rae_y
                tst     ,x
                beq     rae_y
                puls    d
                andcc   #$FE
                rts
rae_y           puls    d
                orcc    #1
                rts

; rg_skip: X past the entry at X (to the sector's end at the most)
rg_skip         lda     ,x+
                beq     rsk_v
                bsr     rsk_chk
                bcc     rg_skip
                rts
rsk_v           bsr     rsk_chk
                bcs     rsk_x
                ldb     ,x+
                abx
rsk_chk         pshs    y               ; (X kept within the sector)
                leay    mod_end+RG_S+256,pcr
                pshs    y
                cmpx    ,s++
                blo     rsc_ok
                tfr     y,x
                puls    y
                orcc    #1
                rts
rsc_ok          puls    y
                andcc   #$FE
rsk_x           rts

; rg_endof: X = the sector's end of entries, D = the room after it;
; rg_es0 = the room an entry of rg_es bytes needs (rg_es)
rg_endof        lbsr    rg_1st
ren_l           bsr     rg_atend
                bcs     ren_e
                bsr     rg_skip
                bra     ren_l
ren_e           leay    mod_end+RG_S+256,pcr
                pshs    x
                tfr     y,d
                subd    ,s
                puls    x
                pshs    d
                clra
                ldb     rg_es,pcr
                std     rg_es0,pcr
                puls    d,pc

; rg_seek: the key named at rg_x -> X = its length byte, rg_sn its
; sector (in RG_S), rg_e its entry. Carry set, X = FILE_NOT_FOUND (or a
; disk error)
rg_seek         clr     rg_sn,pcr
rsk_s           lda     rg_sn,pcr
                cmpa    rg_n,pcr
                bhs     rsk_no
                lbsr    rg_rd
                bcs     rsk_ex
                lbsr    rg_1st
rsk_e           bsr     rg_atend
                bcs     rsk_ns
                stx     rg_e,pcr
                ldy     rg_x,pcr
rsk_c           lda     ,x+
                cmpa    ,y+
                bne     rsk_ne
                tsta
                bne     rsk_c
                andcc   #$FE            ; X: its length
                rts
rsk_ne          ldx     rg_e,pcr
                lbsr    rg_skip
                bra     rsk_e
rsk_ns          inc     rg_sn,pcr
                bra     rsk_s
rsk_no          ldx     #FILE_NOT_FOUND
                orcc    #1
rsk_ex          rts

; rg_cut: the entry at rg_e taken out of RG_S (the rest moved down, 0s
; after)
rg_cut          ldx     rg_e,pcr
                pshs    x
                lbsr    rg_skip         ; X: past it
                leay    mod_end+RG_S+256,pcr
                pshs    y
                ldy     2,s             ; Y: where it was
rgc_l           cmpx    ,s
                bhs     rgc_z
                lda     ,x+
                sta     ,y+
                bra     rgc_l
rgc_z           cmpy    ,s
                bhs     rgc_x
                clr     ,y+
                bra     rgc_z
rgc_x           leas    4,s
                rts

rg_clr          clrb
rgcl_l          clr     ,x+
                decb
                bne     rgcl_l
                rts

;----------------------------------------------------------------------
; rg_find (0.705: in System; 2026-11-28, on "should be in the
; System folder as it's very critical for the system": "yes"): "TIGER
; Registry" in the system drive's System folder (its top folder if it has
; none): rg_lsn its sectors' first, rg_n how many (its first segment, RG_N
; at most), rg_fnd. One that 0.703-0.704 made in the top folder is moved
; into System (its entry; the file stays where it is). The file is kept
; protected (its descriptor's owner-write bit off: DeleteFile, RenameFile
; and MoveFile refuse it with WR_PR_ON, so the Trash cannot take it; the
; registry itself writes its sectors by LSN). Carry set, X = FILE_NOT_FOUND
; (or a disk error), and rg_srch's notes for System (where rg_dirput puts
; a new one).
;----------------------------------------------------------------------
rg_find         clr     rg_old,pcr
                ldd     #0              ; LSN 0: the top folder
                leax    mod_end+RG_A,pcr
                jsr     ReadLSN
                lbcs    rgf_e
                ldd     mod_end+RG_A+9,pcr ; DD.DIR (its low 16 bits)
                std     rg_root,pcr
                std     rg_dfd,pcr      ; System in it?
                leax    s_sysnm,pcr
                lbsr    rg_srch
                bcc     rgf_sy
                ldd     rg_root,pcr     ; (none: the top folder)
rgf_sy          std     rg_sys,pcr
                cmpd    rg_root,pcr
                beq     rgf_s
                ldd     rg_root,pcr     ; an older one in the top folder?
                std     rg_dfd,pcr
                leax    s_regnm,pcr
                lbsr    rg_srch
                bcs     rgf_s
                std     rg_ofd,pcr
                ldd     rg_hs,pcr
                std     rg_ohs,pcr
                lda     rg_ho,pcr
                sta     rg_oho,pcr
                inc     rg_old,pcr
rgf_s           ldd     rg_sys,pcr      ; in System
                std     rg_dfd,pcr
                leax    s_regnm,pcr
                lbsr    rg_srch
                bcc     rgf_hit
                tst     rg_old,pcr
                lbeq    rgf_no
                ldd     rg_ofd,pcr      ; the older one: its entry into
                std     rg_fd,pcr       ;   System, out of the top folder
                lbsr    rg_dirput
                lbcs    rgf_e
                ldd     rg_ohs,pcr
                leax    mod_end+RG_S,pcr
                jsr     ReadLSN
                lbcs    rgf_e
                leax    mod_end+RG_S,pcr
                ldb     rg_oho,pcr
                abx
                clr     ,x
                ldd     rg_ohs,pcr
                leax    mod_end+RG_S,pcr
                jsr     WriteLSN
                bcs     rgf_e
                ldd     rg_ofd,pcr
rgf_hit         std     rg_fd,pcr       ; its descriptor: protected, its run
                leax    mod_end+RG_A,pcr
                jsr     ReadLSN
                bcs     rgf_e
                lda     mod_end+RG_A,pcr
                bita    #$02
                beq     rgf_p
                anda    #$FD
                sta     mod_end+RG_A,pcr
                ldd     rg_fd,pcr
                leax    mod_end+RG_A,pcr
                jsr     WriteLSN
                bcc     rgf_p
                cmpx    #WR_PR_ON       ; (2026-12-28: a HyFS drive, its writer not
                bne     rgf_e           ;   in: used as it is, protected or not)
rgf_p           ldd     mod_end+RG_A+$13,pcr ; its first segment
                beq     rgf_no
                cmpd    #RG_N
                bls     rgf_n
                ldd     #RG_N
rgf_n           stb     rg_n,pcr
                ldd     mod_end+RG_A+$11,pcr
                std     rg_lsn,pcr
                clr     rg_sn,pcr       ; its header
                lbsr    rg_rd
                bcs     rgf_e
                leax    mod_end+RG_S,pcr
                leay    s_treg,pcr
                ldb     #4
rgf_hd          lda     ,x+
                cmpa    ,y+
                bne     rgf_no
                decb
                bne     rgf_hd
                lda     #1
                sta     rg_fnd,pcr
                ldx     #0
                andcc   #$FE
rgf_e           rts
rgf_no          ldx     #FILE_NOT_FOUND
                orcc    #1
                rts

; rg_srch: the folder whose descriptor is rg_dfd searched for the name at
; X (its last character's top bit set, as in a folder entry) -> D = its
; descriptor, rg_hs/rg_ho its entry's sector and place. Carry set: not
; there (X = FILE_NOT_FOUND, or a disk error), with notes for rg_dirput:
; rg_dfs (a sector), rg_dfo (an entry's place; $FFFF: none), rg_dgr (1: past
; the folder's size, which then grows by 32). RG_A: the folder's descriptor
rg_srch         stx     rg_nm,pcr
                ldd     #$FFFF
                std     rg_dfo,pcr
                ldd     rg_dfd,pcr
                leax    mod_end+RG_A,pcr
                jsr     ReadLSN
                lbcs    rsr_e
                ldd     mod_end+RG_A+$0B,pcr ; its size (low 16 bits)
                std     rg_dsz,pcr
                ldd     #0
                std     rg_r,pcr        ; the byte in the folder
                lda     #$10            ; its first segment
                sta     rg_sg,pcr
rsr_sg          leax    mod_end+RG_A,pcr
                ldb     rg_sg,pcr
                abx
                cmpb    #$F0
                lbhs    rsr_no
                ldd     3,x             ; (count 0: the end)
                lbeq    rsr_no
                std     rg_c,pcr
                ldd     1,x
                std     rg_hs,pcr       ; (the folder's sector)
rsr_sc          ldd     rg_hs,pcr
                leax    mod_end+RG_S,pcr
                jsr     ReadLSN
                lbcs    rsr_e
                leax    mod_end+RG_S,pcr
rsr_en          ldd     rg_r,pcr
                cmpd    rg_dsz,pcr
                bhs     rsr_past
                tst     ,x
                bne     rsr_nm
                ldd     rg_dfo,pcr      ; a free entry: the first noted
                cmpd    #$FFFF
                bne     rsr_nx
                lbsr    rsr_note
                clr     rg_dgr,pcr
                bra     rsr_nx
rsr_nm          pshs    x               ; this one's name?
                ldy     rg_nm,pcr
rsr_c           lda     ,y+
                cmpa    ,x+
                bne     rsr_ne
                tsta
                bmi     rsr_hit         ; (its last, the top bit set)
                bra     rsr_c
rsr_ne          puls    x
rsr_nx          leax    32,x
                ldd     rg_r,pcr
                addd    #32
                std     rg_r,pcr
                leay    mod_end+RG_S+256,pcr
                pshs    y
                cmpx    ,s++
                blo     rsr_en
                ldd     rg_hs,pcr       ; the segment's next sector
                addd    #1
                std     rg_hs,pcr
                ldd     rg_c,pcr
                subd    #1
                std     rg_c,pcr
                bne     rsr_sc
                lda     rg_sg,pcr
                adda    #5
                sta     rg_sg,pcr
                lbra    rsr_sg
rsr_past        ldd     rg_dfo,pcr      ; past its size: room, if no free
                cmpd    #$FFFF          ;   entry was seen
                bne     rsr_no
                bsr     rsr_note
                lda     #1
                sta     rg_dgr,pcr
rsr_no          ldx     #FILE_NOT_FOUND
                orcc    #1
rsr_e           rts
rsr_note        ldd     rg_hs,pcr
                std     rg_dfs,pcr
                bsr     rsr_off
                std     rg_dfo,pcr
                rts
rsr_off         tfr     x,d             ; D = X's place in RG_S
                pshs    d
                leay    mod_end+RG_S,pcr
                tfr     y,d
                pshs    d
                ldd     2,s
                subd    ,s++
                leas    2,s
                rts
rsr_hit         puls    x
                bsr     rsr_off
                stb     rg_ho,pcr
                ldd     30,x
                andcc   #$FE
                rts

; rg_dirput: the name in the top folder where rg_find said (rg_fd its
; descriptor); the folder's size 32 more if past it. Carry: the error
rg_dirput       ldd     rg_dfo,pcr
                cmpd    #$FFFF
                bne     rgd_1
                ldx     #FULL_DIRECTORY
                orcc    #1
                rts
rgd_1           ldd     rg_dfd,pcr      ; (the folder read first, always: HyFS
                leax    mod_end+RG_A,pcr ;   knows its blocks by it, and LSN 0,
                jsr     ReadLSN         ;   read since, made it forget them)
                bcs     rgd_x
                tst     rg_dgr,pcr
                beq     rgd_2           ; the folder's size: 32 more
                ldd     mod_end+RG_A+$0B,pcr
                addd    #32
                std     mod_end+RG_A+$0B,pcr
                ldd     rg_dfd,pcr
                leax    mod_end+RG_A,pcr
                jsr     WriteLSN
                bcs     rgd_x
rgd_2           ldd     rg_dfs,pcr
                leax    mod_end+RG_S,pcr
                jsr     ReadLSN
                bcs     rgd_x
                leax    mod_end+RG_S,pcr
                ldd     rg_dfo,pcr
                abx
                pshs    x
                ldb     #32
rgd_z           clr     ,x+
                decb
                bne     rgd_z
                ldx     ,s
                leay    s_regnm,pcr
rgd_c           lda     ,y+
                sta     ,x+
                bpl     rgd_c
                puls    x
                ldd     rg_fd,pcr
                std     30,x
                ldd     rg_dfs,pcr
                leax    mod_end+RG_S,pcr
                jsr     WriteLSN
rgd_x           rts

;----------------------------------------------------------------------
; The allocation map a sector at a time in RG_M (as Memory's swapset.asm):
; m_init: LSN 0 read (RG_A), rg_tot its sectors; carry set if not a disk
; this can do (DD.BIT not 1, more than 65535 sectors)
;----------------------------------------------------------------------
m_init          ldd     #0
                leax    mod_end+RG_A,pcr
                jsr     ReadLSN
                bcs     mi_x
                ldd     mod_end+RG_A+6,pcr
                cmpd    #1
                bne     mi_no
                tst     mod_end+RG_A,pcr
                bne     mi_no
                ldd     mod_end+RG_A+1,pcr
                std     rg_tot,pcr
                lda     #$FF
                sta     m_sec,pcr
                clr     m_dty,pcr
                andcc   #$FE
mi_x            rts
mi_no           ldx     #INSUFF_SPACE
                orcc    #1
                rts
m_flush         tst     m_dty,pcr
                beq     mf_ok
                clra
                ldb     m_sec,pcr
                addd    #1
                leax    mod_end+RG_M,pcr
                jsr     WriteLSN
                bcs     mf_x
                clr     m_dty,pcr
mf_ok           andcc   #$FE
mf_x            rts
; D = a sector -> X its map byte, A its bit. Carry set: a disk error
bit             pshs    b
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                cmpa    m_sec,pcr
                beq     bt_in
                pshs    d
                bsr     m_flush
                bcs     bt_e
                lda     ,s
                tfr     a,b
                clra
                addd    #1
                leax    mod_end+RG_M,pcr
                jsr     ReadLSN
                bcs     bt_e
                lda     ,s
                sta     m_sec,pcr
                puls    d
bt_in           leax    mod_end+RG_M,pcr
                abx
                puls    b
                andb    #7
                lda     #$80
bt_sm           tstb
                beq     bt_x
                lsra
                decb
                bra     bt_sm
bt_x            andcc   #$FE
                rts
bt_e            leas    3,s
                orcc    #1
                rts

s_regnm         fcc     "TIGER Registr"
                fcb     'y+$80
s_sysnm         fcc     "Syste"
                fcb     'm+$80
s_treg          fcc     "TREG"
                fcb     1,0,0,0

rg_fnd          fcb     0               ; found (rg_lsn, rg_n)
rg_mk           fcb     0
rg_lsn          fdb     0
rg_n            fcb     0
rg_cd           fcb     0
rg_x            fdb     0
rg_y            fdb     0
rg_b            fcb     0
rg_vl           fcb     0
rg_nl           fcb     0
rg_es           fcb     0
rg_es0          fdb     0
rg_sn           fcb     0
rg_e            fdb     0
rg_r            fdb     0
rg_c            fdb     0
rg_fd           fdb     0
rg_tot          fdb     0
rg_sg           fcb     0
rg_dfd          fdb     0
rg_dsz          fdb     0
rg_dfs          fdb     0
rg_dfo          fdb     0
rg_dgr          fcb     0
rg_nm           fdb     0               ; (0.705) rg_srch's name
rg_hs           fdb     0               ;   its hit: sector, place
rg_ho           fcb     0
rg_root         fdb     0               ;   the top folder, System
rg_sys          fdb     0
rg_old          fcb     0               ;   one in the top folder: its
rg_ofd          fdb     0               ;   descriptor, entry
rg_ohs          fdb     0
rg_oho          fcb     0
m_sec           fcb     $FF
m_dty           fcb     0
