; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hymtest.asm - "HyFS Memory Test" (2026-12-26; test disks only): memory
; backed by HyFS temporary files, no swap (docs/hyfs.md, "Temporary
; files"), on drive C. File Tools' private calls 17-20 (HyTemp, HyGrow,
; HyRuns, HyDel) and the HyFS module's raw sectors (rv_rawr, rv_raww), as
; the memory manager will use them:
;   two temporary files; record 0 of the first grown by 64 clusters, the
;   second's by 16, the first's by 32 more (a second run), its record 2 by
;   8; the first's record 0 runs listed; a pattern written to the first
;   four sectors of each run and read back; the second file deleted.
; A line on the screen for each step; tools/check_hyfsmem.sh then checks
; the volume (hyfs.py check, the chain, the runs, the pattern).
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"    ; File Tools' gate (ftg_ix)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "HyFS Memory Test"

app_start       clra                    ; the screen white
                jsr     SetPattern
                clr     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                lda     #8
                sta     ln_y,pcr
                lda     #10             ; drive C
                jsr     SetDevice
                jsr     OpenDisk
                bcc     m_go
                leax    s_od,pcr
                lbsr    line
                lbra    hold
m_go            lbsr    hytemp          ; two temporary files
                lbcs    fail
                stx     t1,pcr
                leax    s_t1,pcr
                ldd     t1,pcr
                lbsr    lnum
                lbsr    hytemp
                lbcs    fail
                stx     t2,pcr
                leax    s_t2,pcr
                ldd     t2,pcr
                lbsr    lnum
                ldd     #0              ; grown (B:X the file)
                ldx     t1,pcr
                ldy     #64
                lbsr    hygrow
                lbcs    fail
                ldd     #0
                ldx     t2,pcr
                ldy     #16
                lbsr    hygrow
                lbcs    fail
                ldd     #0
                ldx     t1,pcr
                ldy     #32
                lbsr    hygrow
                lbcs    fail
                ldd     #$0200
                ldx     t1,pcr
                ldy     #8
                lbsr    hygrow
                lbcs    fail
                leax    s_gr,pcr
                lbsr    line
                ldd     #0              ; record 0's runs
                ldx     t1,pcr
                leay    runs,pcr
                ldu     #8
                lbsr    hyruns
                lbcs    fail
                stu     nrun,pcr
                leax    s_rn,pcr
                tfr     u,d
                lbsr    lnum
                leay    runs,pcr        ; each run: its LSN and sectors
                ldd     nrun,pcr
                stb     k,pcr
m_rl            tst     k,pcr
                beq     m_pat
                ldd     1,y
                leax    s_at,pcr
                pshs    y
                lbsr    lnum
                puls    y
                ldd     4,y
                leax    s_sec,pcr
                pshs    y
                lbsr    lnum
                puls    y
                leay    6,y
                dec     k,pcr
                bra     m_rl
m_pat           ldd     bv_fs           ; the HyFS module's raw sectors
                addd    #11
                std     rawr,pcr
                addd    #3
                std     raww,pcr
                clr     sn,pcr          ; the pattern: 4 sectors a run
m_wl            lda     sn,pcr
                cmpa    nrun+1,pcr
                bhs     m_rb
                leax    buf,pcr
                lbsr    fill
                lbsr    runat           ; Y -> the run
                ldx     1,y
                ldb     ,y
                lda     #10
                leay    buf,pcr
                ldu     #4
                jsr     [raww,pcr]
                lbcs    fail
                inc     sn,pcr
                bra     m_wl
m_rb            clr     sn,pcr          ; read back, compared
m_rl2           lda     sn,pcr
                cmpa    nrun+1,pcr
                bhs     m_ok
                leax    buf,pcr
                lbsr    fill
                lbsr    runat
                ldx     1,y
                ldb     ,y
                lda     #10
                leay    buf2,pcr
                ldu     #4
                jsr     [rawr,pcr]
                lbcs    fail
                leax    buf,pcr
                leay    buf2,pcr
                ldd     #1024
                std     cnt,pcr
m_cmp           lda     ,x+
                cmpa    ,y+
                bne     m_bad
                ldd     cnt,pcr
                subd    #1
                std     cnt,pcr
                bne     m_cmp
                inc     sn,pcr
                bra     m_rl2
m_bad           leax    s_bad,pcr
                lbsr    line
                lbra    hold
m_ok            leax    s_back,pcr
                lbsr    line
                ldx     t2,pcr          ; the second deleted
                clrb
                lbsr    hydel
                lbcs    fail
                leax    s_del,pcr
                lbsr    line
                ldd     bv_fs           ; (2026-12-26) the bootstrap area
                addd    #20
                std     rawb,pcr
                lda     #10
                jsr     [rawb,pcr]      ; B:X = first LSN, Y = sectors
                lbcs    fail
                stx     blsn,pcr
                sty     bsec,pcr
                leax    s_ba,pcr
                ldd     blsn,pcr
                lbsr    lnum
                leax    s_sec,pcr
                ldd     bsec,pcr
                lbsr    lnum
                lda     #9              ; its last 4 sectors: run 9's pattern
                sta     sn,pcr
                leax    buf,pcr
                lbsr    fill
                ldd     blsn,pcr
                addd    bsec,pcr
                subd    #4
                tfr     d,x
                clrb
                lda     #10
                leay    buf,pcr
                ldu     #4
                jsr     [raww,pcr]
                lbcs    fail
                leax    s_bw,pcr
                lbsr    line
                leax    s_done,pcr
                lbsr    line
                bra     hold
fail            pshs    x
                leax    s_err,pcr
                puls    d
                lbsr    lnum
hold            bra     hold

; runat: sn -> Y = its run in runs
runat           lda     sn,pcr
                ldb     #6
                mul
                leay    runs,pcr
                leay    d,y
                rts
; fill: X = 4 sectors: for run sn, sector j: "HYMT", sn, j, then
; (i + sn x 16 + j) for i = 6-255
fill            clr     j,pcr
fl_s            ldd     #$4859
                std     ,x
                ldd     #$4D54
                std     2,x
                lda     sn,pcr
                ldb     j,pcr
                std     4,x
                leay    6,x             ; (an unsigned walk: b,x is signed)
                ldb     #6
fl_b            lda     sn,pcr
                lsla
                lsla
                lsla
                lsla
                adda    j,pcr
                pshs    b
                adda    ,s+
                sta     ,y+
                incb
                bne     fl_b
                leax    256,x
                inc     j,pcr
                lda     j,pcr
                cmpa    #4
                blo     fl_s
                rts

; File Tools' private calls (the memory manager's): JSR, every register
; as for the call; carry set, X = the error
hytemp          leas    -2,s
                pshs    d,x,y,u
                ldb     #17*3
                jmp     ftg_ix
hygrow          leas    -2,s
                pshs    d,x,y,u
                ldb     #18*3
                jmp     ftg_ix
hyruns          leas    -2,s
                pshs    d,x,y,u
                ldb     #19*3
                jmp     ftg_ix
hydel           leas    -2,s
                pshs    d,x,y,u
                ldb     #20*3
                jmp     ftg_ix

; lnum: X = a label, D = a number: "label $hhhh" on a line
lnum            pshs    d
                leay    lb,pcr
ln_c            lda     ,x+
                beq     ln_h
                sta     ,y+
                bra     ln_c
ln_h            lda     #'$
                sta     ,y+
                lda     ,s
                bsr     hx
                lda     1,s
                bsr     hx
                clr     ,y
                leas    2,s
                leax    lb,pcr
line            stx     <r0
                ldd     #4
                std     <r11
                lda     ln_y,pcr
                sta     <r1H
                adda    #9
                sta     ln_y,pcr
                jmp     PutString
hx              pshs    a
                lsra
                lsra
                lsra
                lsra
                bsr     hd
                puls    a
hd              anda    #15
                adda    #'0
                cmpa    #'9
                bls     hd_s
                adda    #7
hd_s            sta     ,y+
                rts

s_od            fcn     "OpenDisk failed"
s_t1            fcn     "HyTemp: "
s_t2            fcn     "HyTemp: "
s_gr            fcn     "HyGrow: 64, 16, 32, 8 clusters"
s_rn            fcn     "HyRuns, record 0: "
s_at            fcn     "  first LSN "
s_sec           fcn     "  sectors "
s_back          fcn     "every byte came back"
s_bad           fcn     "a byte came back wrong"
s_del           fcn     "HyDel: the second gone"
s_done          fcn     "done"
s_ba            fcn     "bootstrap area at LSN "
s_bw            fcn     "written to its last 4 sectors"
s_err           fcn     "error "
ln_y            fcb     0
t1              fdb     0
t2              fdb     0
nrun            fdb     0
rawr            fdb     0
raww            fdb     0
rawb            fdb     0
blsn            fdb     0
bsec            fdb     0
cnt             fdb     0
k               fcb     0
sn              fcb     0
j               fcb     0
lb              zmb     40
runs            zmb     6*8
buf             zmb     1024
buf2            zmb     1024

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
