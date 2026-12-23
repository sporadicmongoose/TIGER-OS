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
                include "aksyms.inc"    ; (2026-12-21) File Tools' gate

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
                ldd     #2000           ; (2026-12-22: its first 2100 bytes, so
                                        ;   the test leaves a 64K machine room)
                lbsr    readf
                lbsr    wtest           ; (2026-12-21) then writing
at_hold         bra     at_hold

;----------------------------------------------------------------------
; wtest (2026-12-21): writing through the Kernal's own calls, after a
; key (the screen read first): a folder made in the top, a record file
; made in it (as TigerPAINT makes one) and its record 0 written, the
; folder listed and the record read back
;----------------------------------------------------------------------
wtest           jsr     GetNextChar     ; (a key, or 2 s)
                ldd     #120
                std     wt_t,pcr
wt_k            jsr     GetNextChar
                tsta
                bne     wt_go
                ldx     #1000
wt_d            leax    -1,x
                bne     wt_d
                ldd     wt_t,pcr
                subd    #1
                std     wt_t,pcr
                bne     wt_k
wt_go           lbsr    cls
                ldd     #0              ; the top
                jsr     SetCurDir
                leax    s_mk,pcr        ; MakeDir
                stx     <r0
                jsr     MakeDir
                stx     w_er,pcr
                leax    s_mkd,pcr
                lbsr    res
                leax    s_mk,pcr
                lbsr    cdin
                lbcs    wt_x
                leax    s_pap,pcr       ; a record file (File Tools' 8)
                stx     <r0
                leax    w_hdr,pcr
                stx     <r1
                lda     #APPL_DATA
                sta     <r2L
                lbsr    w_ft
                stx     w_er,pcr
                leax    s_nr,pcr
                lbsr    res
                leax    s_pap,pcr
                stx     <r0
                jsr     OpenRecordFile
                stx     w_er,pcr
                leax    s_or,pcr
                lbsr    res
                lbcs    wt_x
                clra
                jsr     PointRecord
                leax    s_wdat,pcr      ; record 0: a line, 600 times over
                stx     <r7
                ldd     #s_wend-s_wdat
                std     <r2
                jsr     WriteRecord
                stx     w_er,pcr
                leax    s_wr,pcr
                lbsr    res
                jsr     CloseRecordFile
                stx     w_er,pcr
                leax    s_cl,pcr
                lbsr    res
                lbsr    list            ; the folder
                leax    s_pap,pcr       ; record 0 read back
                stx     <r0
                jsr     OpenRecordFile
                lbcs    wt_x
                clra
                jsr     PointRecord
                leax    buf,pcr
                stx     <r7
                ldd     #2100
                std     <r2
                jsr     ReadRecord
                pshs    cc
                jsr     CloseRecordFile
                puls    cc
                leax    s_rr,pcr
                lbsr    res
                lbcs    wt_x
                leax    buf,pcr         ; (2026-12-23) read back as written: a
                leay    s_wdat,pcr      ;   folder "Read back" says so on the
                ldd     #s_wend-s_wdat  ;   volume (tools/check_hyfs64.sh)
                pshs    d
wt_c            lda     ,x+
                cmpa    ,y+
                bne     wt_nm
                ldd     ,s
                subd    #1
                std     ,s
                bne     wt_c
                leax    s_rb,pcr
                stx     <r0
                jsr     MakeDir
wt_nm           leas    2,s
                leax    buf,pcr
                clr     30,x
                lbsr    line
wt_x            rts
; X = a label: "label ok" or "label: error n" on a line (carry kept)
res             pshs    cc,x
                bcs     res_e
                lbsr    line
                puls    cc,x,pc
res_e           lbsr    line
                lda     w_er+1,pcr      ; "  error $nn"
                lsra
                lsra
                lsra
                lsra
                bsr     hx
                sta     s_err+9,pcr
                lda     w_er+1,pcr
                anda    #15
                bsr     hx
                sta     s_err+10,pcr
                leax    s_err,pcr
                lbsr    line
                puls    cc,x,pc
hx              adda    #'0
                cmpa    #'9
                bls     hx_x
                adda    #7
hx_x            rts
w_er            fdb     0
; File Tools' routine 8, as the Kernal's own entries call it
w_ft            leas    -2,s
                pshs    d,x,y,u
                ldb     #8*3
                jmp     ftg_ix
w_hdr           fcb     $44,3,$83,APPL_DATA,1
                fcb     $4D,16
                fcc     "HyFS Test V1.0  "
                fcb     0
wt_t            fdb     0
s_mk            fcn     "Made here"
s_mkd           fcn     "MakeDir"
s_pap           fcn     "Paper"
s_nr            fcn     "a record file"
s_or            fcn     "OpenRecordFile"
s_wr            fcn     "WriteRecord"
s_cl            fcn     "CloseRecordFile"
s_rr            fcn     "ReadRecord"
s_rb            fcn     "Read back"
s_err           fcn     "  error $??"
s_wdat          fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
                fcc     "Written on HyFS by TIGER. "
s_wend          equ     *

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
                ldd     #2100
                std     <r2
                jsr     ReadFile
                bcc     rf_ok
                cmpx    #BFR_OVERFLOW   ; (more than the buffer: its start)
                bne     rf_er
rf_ok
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
buf             zmb     2150

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
