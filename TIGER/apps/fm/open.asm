; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
ao_have_sel     jsr     GotoFirstMenu
                lbsr    dt_get_selected_name

ao_launch       clr     dataFileName    ; clear document filename
                leax    dt_name_buf,pcr
                stx     <r6
                jsr     FindFile
                lbcs    ao_err

                ; Check file type: APPLICATION (6) vs APPL_DATA (9)
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER         ; a folder: into it
                bne     ao_nf
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                lbcs    ao_err
                leax    dt_name_buf,pcr
                lbsr    dt_path_push
                lbra    ado_go
ao_nf           cmpa    #APPL_DATA
                lbne    ao_direct

                ; Document file: copy doc name to dataFileName ($8442)
                leax    dt_name_buf,pcr
                ldy     #dataFileName
                ldb     #16
ao_cpdoc        lda     ,x+
                sta     ,y+
                decb
                bne     ao_cpdoc
                clr     ,y

                ; Find creator application for this class
                ldx     #dirEntryBuf
                stx     <r9
                jsr     GetFHdrInfo
                lbcs    ao_err

                ldx     #fileHeader+O_GHCLASS ; (0.551) its class, kept
                leay    open_cls,pcr       ;   (another drive's disk is opened
                ldb     #20             ;   below)
aoc_l           lda     ,x+
                sta     ,y+
                decb
                bne     aoc_l
                lda     curDrive
                sta     ao_dd,pcr
                lbsr    ao_find         ; its application here, or a desk
                bne     ao_fnd          ;   accessory of its class (Notepad
                lda     sysDrv          ;   Notes: Notepad), then the same
                cmpa    curDrive        ;   on the system drive (a document
                lbeq    ao_noapp        ;   on a data disk or hard drive)
                bsr     ao_drive
                lbsr    ao_find
                bne     ao_fnd
                lda     ao_dd,pcr
                bsr     ao_drive
                lbra    ao_noapp
ao_fnd          lda     dirEntryBuf+OFF_GFILE_TYPE ; (0.687, the fixes list:
                cmpa    #DESK_ACC       ;   speech for an accessory opened for
                bne     ao_fg           ;   a document) an accessory on the
                lda     ao_dd,pcr       ;   document's drive: run by the
                cmpa    curDrive        ;   deskTop once this module is let
                bne     ao_fg           ;   go, as one opened itself (0.667)
                leax    open_buf,pcr
                leay    dt_name_buf,pcr
                ldb     #17
aof_cp          lda     ,x+
                sta     ,y+
                decb
                bne     aof_cp
                lbra    dt_run_nm
ao_fg           leax    open_buf,pcr       ; found: run (a desk accessory comes
                stx     <r6             ;   back: the document's drive again)
                jsr     GetFile
                bcs     ao_fe
                lda     ao_dd,pcr
                cmpa    curDrive
                lbeq    ao_cancel
ao_drive        adda    #8              ; A = a drive: there, its disk open
                jsr     SetDevice
                jmp     OpenDisk
ao_fe           tfr     x,y             ; (0.745: the error)
                leax    open_buf,pcr
                lbra    dt_load_err
; an application or desk accessory of the document's class: Z clear if
; one, its name in open_buf (one look through the folders for any file of
; the class: each look reads every file's descriptor, so not one for
; applications and another for accessories; the document itself is one)
ao_find         clr     <r7L
                leax    open_bufs,pcr
                stx     <r6
                lda     #4
                sta     <r7H
                leax    open_cls,pcr
                stx     <r10
                jsr     FindFTypes
                sta     ao_n,pcr
                leax    open_bufs,pcr
aof_l           tst     ao_n,pcr
                beq     aof_x           ; (Z set: none)
                dec     ao_n,pcr
                stx     <r6
                pshs    x
                ldb     #16             ; (its padding ended: FindFile takes
aof_p           lda     ,x+             ;   the name as typed)
                cmpa    #$A0
                bne     aof_p1
                clr     -1,x
aof_p1          decb
                bne     aof_p
                jsr     FindFile
                puls    x
                bcs     aof_n
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #APPLICATION
                beq     aof_y
                cmpa    #DESK_ACC
                beq     aof_y
aof_n           leax    17,x
                bra     aof_l
aof_y           leay    open_buf,pcr
                ldb     #17
aof_c           lda     ,x+
                sta     ,y+
                decb
                bne     aof_c
                lda     #1              ; (Z clear)
aof_x           rts

; only what runs is run: an application, a desk accessory, an auto-exec.
; GetFile on anything else loads it at its header's address (GEOS's
; LdFile), which on the deskTop's memory took the system down (
; 2026-11-01: a data file of type 9 double-clicked, then a page turned)
ao_direct       cmpa    #APPLICATION
                beq     ao_run
                cmpa    #DESK_ACC       ; (0.667) a desk accessory
                lbeq    dt_run_nm
                cmpa    #AUTO_EXEC
                beq     ao_run
                lbsr    ao_deflt        ; (0.8.8) a default program for the
                lbne    ao_fnd          ;   name's extension: run with it
                leax    dt_name_buf,pcr
                stx     <a2
                leax    dlg_noopen,pcr
                stx     <r0
                jmp     DoDlgBox
ao_run          leax    dt_name_buf,pcr
                stx     <r6
                jsr     GetFile         ; (a desk accessory comes back)
                lbcc    ao_cancel
                tfr     x,y             ; (0.745: the error)
                leax    dt_name_buf,pcr
                lbra    dt_load_err

; ao_deflt (0.8.8): a file that is not a program or a GEOS document, by
; the extension of its name (README.TXT: TXT) looked up in ao_dtab. Found
; and the program there (this drive, then the system drive): Z clear, its
; directory entry in dirEntryBuf and its name in open_buf, the file's name
; in dataFileName (the program opens it, as TigerWRITE a document), ao_dd
; the file's drive. Not: Z set, the drive as it was.
ao_deflt        leax    dt_name_buf,pcr ; the extension: after the last "."
                clr     ,-s
                clr     ,-s
ad_e            lda     ,x+
                beq     ad_e2
                cmpa    #$A0            ; (a name's padding ends it too)
                beq     ad_e2
                cmpa    #'.'
                bne     ad_e
                stx     ,s
                bra     ad_e
ad_e2           puls    x
                cmpx    #0
                beq     ad_no
                leay    ao_dtab,pcr     ; (the module's own: pcr, not relocated)
ad_t            tst     ,y              ; the table's end
                beq     ad_no
                pshs    x,y
                ldb     #4              ; up to 4 letters, any case
ad_c            lda     ,x+
                cmpa    #$A0
                bne     ad_c0
                clra
ad_c0           cmpa    #'a'
                blo     ad_c1
                cmpa    #'z'
                bhi     ad_c1
                suba    #$20
ad_c1           cmpa    ,y+
                bne     ad_nx
                tsta
                beq     ad_hit          ; both ended
                decb
                bne     ad_c
                lda     ,x              ; 4 letters: the name's must end too
                beq     ad_hit
                cmpa    #$A0
                beq     ad_hit
ad_nx           puls    x,y
                leay    4,y             ; the next: past the extension
ad_s            tst     ,y+             ;   and the program's name
                bne     ad_s
                bra     ad_t
ad_hit          puls    x,y
                leay    4,y             ; Y: the program's name
                leax    open_buf,pcr
ad_n            lda     ,y+
                sta     ,x+
                bne     ad_n
                leax    dt_name_buf,pcr ; the file: for the program
                ldy     #dataFileName
                ldb     #17
ad_d            lda     ,x+
                sta     ,y+
                decb
                bne     ad_d
                lda     curDrive
                sta     ao_dd,pcr
                bsr     ad_find         ; here
                bne     ad_y
                lda     sysDrv          ; then on the system drive
                cmpa    curDrive
                beq     ad_nd
                lbsr    ao_drive
                bsr     ad_find
                bne     ad_y
                lda     ao_dd,pcr
                lbsr    ao_drive
ad_nd           clr     dataFileName
ad_no           clra                    ; (Z set)
ad_y            rts
ad_find         leax    open_buf,pcr    ; Z clear: there, and it runs
                stx     <r6
                jsr     FindFile
                bcs     adf_n
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #APPLICATION
                beq     adf_y
                cmpa    #DESK_ACC
                beq     adf_y
adf_n           clra
                rts
adf_y           lda     #1
                rts
; the defaults: the extension (4 bytes, capitals, 0 after a short one),
; then the program's name; a 0 ends the table (docs/defaults.md)
ao_dtab         fcc     "TXT"
                fcb     0
                fcn     "TigerWRITE"
                fcc     "ASC"
                fcb     0
                fcn     "TigerWRITE"
                fcc     "DOC"
                fcb     0
                fcn     "TigerWRITE"
                fcc     "MD"
                fcb     0,0
                fcn     "TigerWRITE"
                fcc     "SNG"
                fcb     0
                fcn     "Music"
                fcc     "DAF"
                fcb     0
                fcn     "DAF Player"
                fcc     "SCR"
                fcb     0
                fcn     "TigerPAINT"
                fcc     "PIC"
                fcb     0
                fcn     "TigerPAINT"
                fcc     "Z3"
                fcb     0,0
                fcn     "Zork"
                fcc     "Z5"
                fcb     0,0
                fcn     "Zork"
                fcb     0

ao_noapp        leax    dlg_noapp,pcr
                stx     <r0
                jsr     DoDlgBox
ao_err
ao_cancel       rts

; File > delete (or Trash icon clicked)
; (0.651) moved to the File Manager: apps/fm/delete.asm (tools/fmcut.py)
