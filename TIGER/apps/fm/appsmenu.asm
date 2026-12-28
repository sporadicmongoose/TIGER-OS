; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
dt_sysapps      lda     sysDrv
                sta     dt_ld_drive,pcr
                clr     dt_cm,pcr
                tst     dtApA
                beq     dsa_rd
                inc     dt_cm,pcr             ; kept: no disk read
                lbra    dt_mk_appls
dsa_rd          jsr     SetDevice       ; (A = sysDrv)
                jsr     OpenDisk
                bcs     dsa_x
                lbsr    dt_mk_appls
dsa_x           lda     dt_cur_drive,pcr
                jmp     SetDevice

; the applications on the disk (GEOS type APPLICATION, not the deskTop
; itself) as the appls menu's items; "(none)" when there are none.
; Drive A's (the boot disk's) stay listed when another drive is open (the
; user, 2026-11-08: opening the TigerWRITE disk in drive B left only
; TigerWRITE): drive A's names are kept in DT_APNM, with dtApA of them,
; and another drive's go in dt_apnm2 and follow them. A name already
; listed is not listed again.
dt_mk_appls     tst     dt_cm,pcr
                bne     dma_kp
                lbsr    dt_scan
dma_kp          lbsr    dt_mk_das       ; (and the desk accessories)
                clr     dt_napp,pcr
                tst     dt_cm,pcr             ; (0.558: kept: drive A's as they were)
                bne     dma_a
                lda     dt_ld_drive,pcr
                cmpa    sysDrv
                bne     dma_a
                lda     dt_nfnd,pcr
                sta     dtApA
dma_a           lda     dtApA           ; drive A's first
                cmpa    #DT_APPL_MAX+1
                bls     dma_a1
                clra
dma_a1          ldx     #DT_APNM
                ldb     sysDrv
                bsr     dml
                ldb     dt_ld_drive,pcr ; then this drive's
                cmpb    sysDrv
                beq     dma_end
                lda     dt_nfnd,pcr
                leax    dt_apnm2,pcr
                bsr     dml
dma_end         lda     dt_napp,pcr         ; (0.685) then "All programs...": the
                ldb     #5              ;   launcher (Programs), every one
                mul
                leax    m_appls+7,pcr
                leax    d,x
                ldd     #mi_allp        ; (an offset in the deskTop, as the
                std     ,x              ;   menus keep them: not relocated)
                lda     dt_napp,pcr
                inca
dma_n           pshs    a
                ora     #VERTICAL
                sta     m_appls+6,pcr
                puls    a
                ldb     #11
                mul
                addb    #12
                stb     m_appls+1,pcr
                rts

; dml: X = names (17 bytes each), A = how many, B = their drive (0 = A):
; added as items, but not the deskTop or a name already there
dml             sta     dml_n,pcr
                stb     dml_dv,pcr
                stx     dml_p,pcr
dml_lp          tst     dml_n,pcr
                lbeq    dml_x
                dec     dml_n,pcr
                ldy     dml_p,pcr
                leax    17,y
                stx     dml_p,pcr
                ldd     ,y              ; "DESK TOP": not listed
                cmpd    #$4445          ; "DE"
                bne     dml_dup
                ldd     5,y
                cmpd    #$544F          ; "TO"
                beq     dml_lp
dml_dup         lda     dml_dv,pcr           ; (0.659: another drive's are all
                cmpa    sysDrv          ;   listed, with its letter, even a
                bne     dml_add         ;   name the system drive has)
                clrb                    ; already listed?
dml_dl          cmpb    dt_napp,pcr
                bhs     dml_add
                pshs    b,y
                leax    dt_appl_p,pcr
                lslb
                ldx     b,x
                lbsr    dt_samename
                puls    b,y
                beq     dml_lp
                incb
                bra     dml_dl
dml_add         ldb     dt_napp,pcr
                cmpb    #DT_APPL_MAX-1  ; (0.685: the last item the launcher)
                bhs     dml_x
                leax    dt_appl_dv,pcr
                lda     dml_dv,pcr
                sta     b,x
                leax    dt_appl_p,pcr
                lslb
                sty     b,x
                ldb     dt_napp,pcr
                lda     #5              ; its item: text = the name (as an
                mul                     ;   offset from this module)
                leax    m_appls+7,pcr
                leax    d,x
                tfr     y,d
                lda     dml_dv,pcr           ; (0.659) not the system drive's: the
                cmpa    sysDrv          ;   item reads "FD1: name" (
                beq     dml_t           ;   2026-11-17)
                pshs    x,y
                ldb     dt_napp,pcr
                lda     #20
                mul
                leax    dt_aptx,pcr
                leax    d,x
                pshs    x
                lda     dml_dv,pcr           ; (0.740: "FD1: name", the name cut
                lbsr    dt_sname               ;   to 14 to fit the item's 20)
                lda     #32
                sta     ,x+
                ldb     #14
dml_c           lda     ,y+
                beq     dml_ce
                cmpa    #$A0
                beq     dml_ce
                sta     ,x+
                decb
                bne     dml_c
dml_ce          clr     ,x
                puls    d               ; the text's address
                puls    x,y
                bra     dml_s
dml_t           tfr     y,d
dml_s           lbsr    dt_rel
                std     ,x
                inc     dt_napp,pcr
                lbra    dml_lp
dml_x           rts

; The names for both menus (2026-12-27): the top folder and the two
; Applications folders (the top's and USER's) read once, applications into
; dt_apbuf, accessories into DT_DANM after System Info and Task Manager,
; which are in System. FindFTypes did it before, twice through every file
; of System too: half a minute more on a floppy at each start, and on a
; 64K machine File Tools had no room beside the File Manager, so the TIGER
; menu got a blank item for its error. The accessories in Applications
; then follow the applications in the apps menu (2026-11-08)
dt_scan         leax    dt_icv,pcr
                ldb     #DT_MAXF
dsc_i           clr     ,x+
                decb
                bne     dsc_i
                clr     DTK_NDA
                clr     dsc_n0,pcr
                clr     dt_nfnd,pcr
                ldx     #DT_APNM        ; the system drive (0.546: A, or a
                lda     dt_ld_drive,pcr ;   hard drive): DT_APNM, kept
                cmpa    sysDrv
                beq     dsc_b
                leax    dt_apnm2,pcr    ; another: its own list
dsc_b           stx     dt_apbuf,pcr
                leax    s_dsinfo,pcr
                bsr     dsc_sys
                leax    s_dstask,pcr
                bsr     dsc_sys
                jsr     GetCurDir
                bcs     dsc_m
                std     dt_apcd,pcr
                ldd     #0              ; the top folder
                std     dsc_ap,pcr
                jsr     SetCurDir
                lbsr    dpa_in2
                leax    s_dt_apps,pcr   ; its Applications
                lbsr    dpa_fold
                ldd     #0              ; USER's
                jsr     SetCurDir
                leax    s_dt_user,pcr
                stx     <r6
                jsr     FindFile
                bcs     dpa_x
                bsr     dpa_in
                bcs     dpa_x
                leax    s_dt_apps,pcr
                lbsr    dpa_fold
dpa_x           ldd     dt_apcd,pcr
                jsr     SetCurDir
dsc_m           clrb                    ; the accessories: into the TIGER menu,
dsc_ml          cmpb    dsc_n0,pcr      ;   and after the applications
                bhs     dsc_x
                pshs    b
                lda     #17
                mul
                ldx     #dsc_buf
                leax    d,x
                pshs    x
                bsr     dsc_tm
                puls    x
                bsr     dsc_app
                puls    b
                incb
                bra     dsc_ml
; X = an accessory of System: into DT_DANM if the disk has it
dsc_sys         stx     <r6
                pshs    x
                jsr     FindFile
                puls    x
                bcs     dsc_x
dsc_tm          ldy     #DTK_NDA
                ldu     #DT_DANM
                ldb     #DT_DA_MAX
                bra     dsc_add
dsc_da          leay    dsc_n0,pcr
                ldu     #dsc_buf
                bra     dsc_n
dsc_app         leay    dt_nfnd,pcr
                ldu     dt_apbuf,pcr
dsc_n           ldb     #DT_APPL_MAX+1
; X = a name (to a 0 or $A0), U = names, Y = their count, B = the most
dsc_add         pshs    b
                lda     ,y
                cmpa    ,s+
                bhs     dsc_x
                inc     ,y
                ldb     #17
                mul
                leau    d,u
                ldb     #16
dsc_c           lda     ,x
                beq     dsc_c1
                leax    1,x
                cmpa    #$A0
                bne     dsc_c1
                clra
                leax    -1,x
dsc_c1          sta     ,u+
                decb
                bne     dsc_c
                clr     ,u
dsc_x           rts
; dpa_in: into the folder FindFile found; carry set if it is not one
dpa_in          lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     dpi_no
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jmp     SetCurDir
dpi_no          orcc    #1
                rts
; dpa_fold: X = a folder's name here: its programs' names added
; (dpa_in2: this folder's)
dpa_fold        stx     <r6
                jsr     FindFile
                bcs     dpf_x
                ldd     dirEntryBuf+OFF_DE_TR_SC ; (a USER with no Applications:
                cmpd    dsc_ap,pcr      ;   the top's found again)
                beq     dpf_x
                std     dsc_ap,pcr
                bsr     dpa_in
                bcs     dpf_x
dpa_in2         jsr     Get1stDirEntry
dpf_lp          bcs     dpf_x
                cmpy    #0
                bne     dpf_x
                ldx     #dirEntryBuf+OFF_FNAME
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #DESK_ACC
                bne     dpf_ap
                bsr     dsc_da
                bra     dpf_nx
dpf_ap          cmpa    #APPLICATION
                bne     dpf_nx
                bsr     dsc_app
dpf_nx          jsr     GetNxtDirEntry
                bra     dpf_lp
dpf_x           rts
s_dsinfo        fcn     "System Info"
s_dstask        fcn     "Task Manager"
dsc_n0          fcb     0
dsc_ap          fdb     0
dsc_buf         equ     DT_ICACHE       ; the accessories' names, in the icon cache's
                                        ;   room (its icons read again after)
