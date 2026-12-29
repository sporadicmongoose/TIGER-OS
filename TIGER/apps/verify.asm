; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; verify.asm - Verify Disk (disk > verify on the deskTop; GEOS calls it
; validate; 2026-11-01: the OS utilities). A desk accessory
; kept as a SYSTEM file.
;
; Builds the allocation map the disk should have, from what is on it:
; LSN 0 and the map itself, the boot track (DD.BT), and every file's and
; directory's descriptor and segments, from the root directory down
; (subdirectories too). Then compares it with the map on the disk:
;   lost  - marked in use, but nothing uses them (space given back)
;   free  - in use by a file, but marked free (the next save would write
;           over them: the dangerous kind)
;   twice - used by two files, or off the disk (cannot be fixed here)
; and offers to write the rebuilt map.
; A HyFS drive has a check and a repair of its own (hycheck.inc). (Until
; 2026-12-29 it was taken for an RBF disk: its bootstrap area, which no file
; has, would have been counted lost, and freed.)
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"    ; (mm_alloc, mm_rel, dt_evict, da_evdt)

NMAPO           equ     0               ; the map rebuilt (512 bytes)
OMAPO           equ     512             ; the map on the disk
FDBO            equ     1024            ; a descriptor
DIRBO           equ     1280            ; a directory sector, LSN 0
QMAX            equ     32              ; directories waiting
FD2BO           equ     1536            ; a folder's entry's descriptor
DATSZ           equ     2048            ; (2026-12-29: HB_SZ, hycheck.inc)

DD_TOT          equ     $00
DD_MAP          equ     $04
DD_DIR          equ     $08
DD_BT           equ     $15
DD_BSZ          equ     $18
FD_SEG          equ     $10

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     DATSZ
mod_name        fcs     "Verify Disk"

;----------------------------------------------------------------------
; (0.549) "TW" with one byte: nothing of the screen kept for it but its
; dialog boxes' own (the whole screen does not fit the save-under area on a
; 64K CoCo, so the deskTop redrew it when this closed: 2026-11-09)
                fcc     "TW"
                fcb     191,191
                fdb     0,7
da_start        lda     utilDrive       ; the deskTop's drive (it was loaded
                jsr     SetDevice       ;   from drive A)
                jsr     OpenDisk
                lbcs    v_rerr
                lbsr    hc_is           ; (2026-12-29) a HyFS drive: its own
                lbeq    hycheck         ;   check, and its repair (hycheck.inc)
                lbsr    busy            ; "Verifying ..."
                ldd     #0              ; LSN 0
                leax    mod_end+DIRBO,pcr
                jsr     ReadLSN
                lbcs    v_rerr
                lda     mod_end+DIRBO+DD_TOT,pcr ; (under 65536 sectors)
                lbne    v_rerr
                ldd     mod_end+DIRBO+DD_TOT+1,pcr
                std     v_tot,pcr
                ldd     mod_end+DIRBO+DD_MAP,pcr
                cmpd    #512
                lbhi    v_rerr
                std     v_mapb,pcr
                addd    #255            ; map sectors
                sta     v_maps,pcr
                ldd     mod_end+DIRBO+DD_DIR+1,pcr
                std     v_root,pcr
                ldd     mod_end+DIRBO+DD_BT+1,pcr
                std     v_bt,pcr
                ldd     mod_end+DIRBO+DD_BSZ,pcr
                std     v_bsz,pcr
                ldd     #0
                std     v_dup,pcr
                std     v_lost,pcr
                std     v_free,pcr

                leax    mod_end+NMAPO,pcr ; the map: nothing, then what
                ldy     #512            ;   is there whatever the files
nm_c            clr     ,x+
                leay    -1,y
                bne     nm_c
                ldd     v_tot,pcr       ; past the end: in use, as OS-9
nm_p            pshs    d               ;   marks it
                lbsr    bit
                ora     ,x
                sta     ,x
                puls    d
                addd    #1
                pshs    d
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                cmpd    #512
                puls    d
                blo     nm_p
                ldd     #0              ; LSN 0 and the map
                lbsr    mark
                lda     v_maps,pcr
                sta     v_n,pcr
                ldd     #1
nm_m            pshs    d
                lbsr    mark
                puls    d
                addd    #1
                dec     v_n,pcr
                bne     nm_m
                ldd     v_bsz,pcr       ; the boot track: a whole track
                beq     nm_q            ;   from DD.BT
                lda     #18
                sta     v_n,pcr
                ldd     v_bt,pcr
nm_b            pshs    d
                lbsr    mark
                puls    d
                addd    #1
                dec     v_n,pcr
                bne     nm_b

nm_q            ldd     v_root,pcr      ; the directories, from the root
                std     v_q,pcr
                lda     #1
                sta     v_qn,pcr
q_lp            tst     v_qn,pcr
                lbeq    compare
                dec     v_qn,pcr        ; the last one waiting
                lda     v_qn,pcr
                lsla
                leax    v_q,pcr
                ldd     a,x
                bsr     file            ; it (it adds its own entries)
                bra     q_lp

;----------------------------------------------------------------------
; file: D = a descriptor: mark it and its segments; a directory's
; entries (but . and ..) join the queue
file            pshs    d
                lbsr    mark
                puls    d
                leax    mod_end+FDBO,pcr
                jsr     ReadLSN
                lbcs    v_rerr
                leax    mod_end+FDBO+FD_SEG,pcr
                stx     v_seg,pcr
fs_lp           ldx     v_seg,pcr       ; each segment: its sectors
                cmpx    #0
                leay    mod_end+FDBO+256,pcr
                pshs    y
                cmpx    ,s++
                bhs     fs_x
                ldd     3,x
                beq     fs_x
                std     v_cnt,pcr
                tst     ,x              ; (a 3-byte LSN past 65535: off)
                bne     fs_off
                ldd     1,x
                std     v_l,pcr
fs_m            ldd     v_l,pcr
                lbsr    mark
                tst     mod_end+FDBO,pcr ; a directory: its sector's
                bpl     fs_n            ;   entries
                ldd     v_l,pcr
                bsr     dirsec
fs_n            ldd     v_l,pcr
                addd    #1
                std     v_l,pcr
                ldd     v_cnt,pcr
                subd    #1
                std     v_cnt,pcr
                bne     fs_m
fs_nx           ldx     v_seg,pcr
                leax    5,x
                stx     v_seg,pcr
                bra     fs_lp
fs_off          ldd     v_dup,pcr
                addd    #1
                std     v_dup,pcr
                bra     fs_nx
fs_x            rts

; dirsec: D = a directory sector: its entries' descriptors queued
dirsec          leax    mod_end+DIRBO,pcr
                jsr     ReadLSN
                lbcs    v_rerr
                leax    mod_end+DIRBO,pcr
ds_lp           lda     ,x              ; an empty slot, . or .. (only those:
                lbeq    ds_n            ;   ".swap" and the other hidden
                cmpa    #'.+$80         ;   names are files to count)
                lbeq    ds_n
                cmpa    #'.
                bne     ds_f
                lda     1,x
                cmpa    #'.+$80
                lbeq    ds_n
ds_f            pshs    x               ; (0.575) its descriptor read here: a
                ldd     30,x            ;   file is marked at once, only a
                std     v_c,pcr         ;   folder waits (every entry
                leax    mod_end+FD2BO,pcr ; waited before: a folder of more
                jsr     ReadLSN         ;   than 32 files could not be
                lbcs    v_rerr          ;   verified) (DIR_FD, 3 bytes at 29)
                tst     mod_end+FD2BO,pcr
                bpl     ds_file
                lda     v_qn,pcr
                cmpa    #QMAX
                lbhs    v_rerr
                lsla
                leay    v_q,pcr
                leay    a,y
                ldd     v_c,pcr
                std     ,y
                inc     v_qn,pcr
                bra     ds_nn
ds_file         ldd     v_c,pcr
                bsr     mark
                leax    mod_end+FD2BO+FD_SEG,pcr
ds_s            leay    mod_end+FD2BO+256,pcr
                pshs    y
                cmpx    ,s++
                bhs     ds_nn
                ldd     3,x
                beq     ds_nn
                std     v_c2,pcr
                tst     ,x              ; (a 3-byte LSN past 65535: off)
                bne     ds_off
                ldd     1,x
                std     v_l2,pcr
ds_m            ldd     v_l2,pcr
                pshs    x
                bsr     mark
                puls    x
                ldd     v_l2,pcr
                addd    #1
                std     v_l2,pcr
                ldd     v_c2,pcr
                subd    #1
                std     v_c2,pcr
                bne     ds_m
ds_sn           leax    5,x
                bra     ds_s
ds_off          ldd     v_dup,pcr
                addd    #1
                std     v_dup,pcr
                bra     ds_sn
ds_nn           puls    x
ds_n            leax    32,x
                pshs    x
                leay    mod_end+DIRBO+256,pcr
                cmpy    ,s++
                lbhi    ds_lp
                rts

; mark: D = a sector in use: its bit in the rebuilt map (twice: v_dup)
mark            cmpd    v_tot,pcr
                blo     mk_1
                ldd     v_dup,pcr       ; off the disk
                addd    #1
                std     v_dup,pcr
                rts
mk_1            bsr     bit
                bita    ,x
                bne     mk_2
                ora     ,x
                sta     ,x
                rts
mk_2            ldd     v_dup,pcr
                addd    #1
                std     v_dup,pcr
                rts

; bit: D = a sector -> X = its byte in the rebuilt map, A = its bit
bit             pshs    b
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                leax    mod_end+NMAPO,pcr
                leax    d,x
                puls    b
                andb    #7
                leay    bits,pcr
                lda     b,y
                rts
bits            fcb     $80,$40,$20,$10,$08,$04,$02,$01

;----------------------------------------------------------------------
; the map on the disk, against the rebuilt one
compare         ldd     #1
                leax    mod_end+OMAPO,pcr
                jsr     ReadLSN
                lbcs    v_rerr
                lda     v_maps,pcr
                cmpa    #2
                blo     cp_1
                ldd     #2
                leax    mod_end+OMAPO+256,pcr
                jsr     ReadLSN
                lbcs    v_rerr
cp_1            ldd     #0
                std     v_l,pcr
cp_lp           ldd     v_l,pcr
                cmpd    v_tot,pcr
                bhs     report
                bsr     bit             ; X: rebuilt byte, A: bit
                pshs    a
                anda    ,x              ; rebuilt
                sta     v_n,pcr
                puls    a
                anda    OMAPO-NMAPO,x   ; on the disk
                cmpa    v_n,pcr
                beq     cp_n
                tsta
                beq     cp_free         ; in use, marked free
                ldd     v_lost,pcr      ; marked, used by nothing
                addd    #1
                std     v_lost,pcr
                bra     cp_n
cp_free         ldd     v_free,pcr
                addd    #1
                std     v_free,pcr
cp_n            ldd     v_l,pcr
                addd    #1
                std     v_l,pcr
                bra     cp_lp

;----------------------------------------------------------------------
; the result; the rebuilt map written if wanted
report          ldd     v_lost,pcr
                addd    v_free,pcr
                addd    v_dup,pcr
                bne     rp_bad
                leax    dlg_ok,pcr
                bra     dlg_x
rp_bad          leax    v_s1,pcr        ; "lost n, free n, twice n"
                ldd     v_lost,pcr
                bsr     num
                leax    v_s2,pcr
                ldd     v_free,pcr
                bsr     num
                leax    v_s3,pcr
                ldd     v_dup,pcr
                bsr     num
                leax    v_s1,pcr
                stx     <a2
                leax    v_s2,pcr
                stx     <a3
                leax    v_s3,pcr
                stx     <a4
                leax    dlg_bad,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                bne     v_x
                ldd     #1              ; the rebuilt map onto the disk
                leax    mod_end+NMAPO,pcr
                jsr     WriteLSN
                bcs     v_werr
                lda     v_maps,pcr
                cmpa    #2
                blo     rp_w
                ldd     #2
                leax    mod_end+NMAPO+256,pcr
                jsr     WriteLSN
                bcs     v_werr
rp_w            lda     #1
                sta     diskChanged
                leax    dlg_fixed,pcr
                bra     dlg_x
v_werr          leax    dlg_werr,pcr
                bra     dlg_x
v_rerr          leax    dlg_rerr,pcr
dlg_x           stx     <r0
                jsr     DoDlgBox
v_x             jmp     RstrAppl

; X = a 16-byte field: its digits (D, up to 5) after its label
num             leax    7,x             ; (the labels are 7 long)
                pshs    d
                leay    p10,pcr
                clr     v_z,pcr
nu_p            ldd     ,y++
                beq     nu_last
                std     v_t,pcr
                clr     v_n,pcr
                ldd     ,s
nu_s            cmpd    v_t,pcr
                blo     nu_d
                subd    v_t,pcr
                inc     v_n,pcr
                bra     nu_s
nu_d            std     ,s
                lda     v_n,pcr
                bne     nu_put
                tst     v_z,pcr
                beq     nu_p
nu_put          adda    #'0
                sta     ,x+
                inc     v_z,pcr
                bra     nu_p
nu_last         puls    d
                addb    #'0
                stb     ,x+
                clr     ,x
                rts
p10             fdb     10000,1000,100,10,0

; "Verifying the disk ..." in a box while it works (the deskTop's screen
; comes back when the accessory closes)
busy            leax    s_busy,pcr
busy_x          pshs    x
                lda     #80             ; rounded, 1-pixel shadow (0.530)
                sta     <r2L
                lda     #102
                sta     <r2H
                ldd     #64
                std     <r3
                ldd     #192
                std     <r4
                lda     #1
                jsr     RoundBox
                ldd     #80
                std     <r11
                lda     #94
                sta     <r1H
                puls    x
                stx     <r0
                jmp     PutString

dlg_ok          fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_ok1
                fcb     DBTXTSTR,16,38
                fdb     s_ok2
                fcb     OK,17,72
                fcb     0
dlg_bad         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,14
                fdb     s_bad
                fcb     DBVARSTR,24,26
                fcb     a2
                fcb     DBVARSTR,24,36
                fcb     a3
                fcb     DBVARSTR,24,46
                fcb     a4
                fcb     DBTXTSTR,16,60
                fdb     s_fix
                fcb     YES,1,72
                fcb     NO,17,72
                fcb     0
dlg_fixed       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,30
                fdb     s_fixed
                fcb     OK,17,72
                fcb     0
dlg_rerr        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_rerr1
                fcb     DBTXTSTR,16,38
                fdb     s_rerr2
                fcb     OK,17,72
                fcb     0
dlg_werr        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,30
                fdb     s_werr
                fcb     OK,17,72
                fcb     0

s_busy          fcn     "Verifying the disk..."
s_ok1           fcn     "The disk is in order:"
s_ok2           fcn     "nothing to fix."
s_bad           fcn     "The disk's map is wrong:"
s_fix           fcn     "Write the corrected map?"
s_fixed         fcn     "The map is corrected."
s_rerr1         fcn     "The disk could not be read,"
s_rerr2         fcn     "or is not a TIGER disk."
s_werr          fcn     "The map could not be written."
v_s1            fcc     "Lost:  "       ; 7, then the number
                zmb     9
v_s2            fcc     "Free:  "
                zmb     9
v_s3            fcc     "Twice: "
                zmb     9

v_tot           fdb     0
v_mapb          fdb     0
v_maps          fcb     0
v_root          fdb     0
v_bt            fdb     0
v_bsz           fdb     0
v_dup           fdb     0
v_lost          fdb     0
v_free          fdb     0
v_l             fdb     0
v_c             fdb     0
v_c2            fdb     0
v_l2            fdb     0
v_cnt           fdb     0
v_seg           fdb     0
v_t             fdb     0
v_n             fcb     0
v_z             fcb     0
v_qn            fcb     0
v_q             zmb     QMAX*2

                include "hycheck.inc"
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
