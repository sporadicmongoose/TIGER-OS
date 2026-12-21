; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hytest.asm - "HyFS Test" (2026-12-20; test disks only): drive C (a HyFS
; volume, docs/hyfs.md) opened through the Kernal's own calls, as any
; program would: its name, its top folder's files, the USER folder's, and
; the first bytes of a file read with ReadFile. Each on a line of the
; screen; then held.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "HyFS Test"

app_start       bsr     cls
                lbra    at_go
cls             clra                    ; the screen white
                jsr     SetPattern
                lda     #0
                sta     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                lda     #8
                sta     ln_y,pcr
                rts
at_go           lda     #10             ; drive C
                jsr     SetDevice
                jsr     OpenDisk
                bcc     at_ok
                leax    s_fail,pcr
                lbsr    line
                bra     at_hold
at_ok           ldx     #r0             ; its name
                jsr     GetPtrCurDkNm
                ldx     <r0
                lbsr    gname
                leax    s_top,pcr
                lbsr    line
                lbsr    list
                leax    s_rmf,pcr       ; a small file (kept in its
                ldd     #0              ;   descriptor)
                lbsr    readf
                leax    s_user,pcr      ; into USER
                lbsr    cdin
                lbcs    at_hold
                lbsr    list
                leax    s_file,pcr
                ldd     #0
                lbsr    readf
                lbsr    cls             ; (a clean screen)
                leax    s_pete,pcr      ; into Pete: a large file's end
                lbsr    cdin
                lbcs    at_hold
                lbsr    list
                leax    s_big,pcr
                ldd     #6160           ; (2026-12-21: the file is 6200 bytes now)
                lbsr    readf
at_hold         bra     at_hold

; X = a folder's name: into it (a line saying so); carry set if not there
cdin            stx     <r6
                pshs    x
                jsr     FindFile
                puls    x
                bcs     cd_x
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                ldx     <r6
                lbsr    line
                andcc   #$FE
cd_x            rts

; X = a file's name, D = where in it: 40 of its bytes on a line
readf           std     rd_off,pcr
                stx     <r6
                jsr     FindFile
                bcs     rf_nf
                lda     dirEntryBuf+OFF_DE_TR_SC
                sta     <r1L
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                stb     <r1H
                leax    buf,pcr
                stx     <r7
                ldd     #7000
                std     <r2
                jsr     ReadFile
                bcs     rf_er
                ldd     rd_off,pcr
                leax    buf,pcr
                leax    d,x
                pshs    x
                clr     40,x
                puls    x
                lbra    line
rf_nf           leax    s_nf,pcr
                lbra    line
rf_er           leax    s_rerr,pcr
                lbra    line

; the current folder's files, a line each
list            jsr     Get1stDirEntry
ls_l            bcs     ls_x
                cmpy    #$FF
                beq     ls_x
                ldx     <r5
                leax    OFF_FNAME,x
                lbsr    gname
                jsr     GetNxtDirEntry
                bra     ls_l
ls_x            rts

; X -> a GEOS name (16, $A0 padded): one line
gname           leau    nm,pcr
                ldb     #16
gn_l            lda     ,x+
                cmpa    #$A0
                beq     gn_e
                tsta
                beq     gn_e
                sta     ,u+
                decb
                bne     gn_l
gn_e            clr     ,u
                leax    nm,pcr
; X = a 0-ended string: at the next line
line            stx     <r0
                ldd     #4
                std     <r11
                lda     ln_y,pcr
                sta     <r1H
                adda    #9
                sta     ln_y,pcr
                jmp     PutString

s_fail          fcn     "OpenDisk failed"
s_top           fcn     "-- the top:"
s_user          fcn     "USER"
s_pete          fcn     "Pete"
s_big           fcn     "Big text"
s_rmf           fcn     "Read me first"
rd_off          fdb     0
s_file          fcn     "file 3"
s_nf            fcn     "(file not found)"
s_rerr          fcn     "ReadFile: error"
s_fd            fcn     "found"
ln_y            fcb     0
nm              zmb     18
buf             zmb     7050

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
