; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
act_open        jsr     GotoFirstMenu
                lda     dt_selected    
                cmpa    #$FF
                bne     ao_have_sel

                ; No file selected: show File Picker dialog via DBGETFILES
                ldx     #open_buf      
                stx     <r5
                lda     #$FF            ; every file (TIGER: $FF)
                sta     <r7L
                lda     #15
                sta     <r7H            ; up to 15 files
                ldd     #0
                std     <r10            ; any class
                lda     curDrive        ; where the deskTop is (the selector
                sta     ao_drv               ;   can go to other folders and
                jsr     GetCurDir       ;   drives: put back afterwards, as
                std     ao_dir               ;   the window still shows this one)
                ldx     #dlg_file_picker
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OPEN
                lbne    ao_cancel
                ; Copy picked name to dt_name_buf
                ldx     #open_buf      
                ldy     #dt_name_buf   
                ldb     #16
ao_cpop         lda     ,x+
                sta     ,y+
                decb
                bne     ao_cpop
                clr     ,y
                bsr     ao_launch       ; (an application does not come back)
                lda     ao_drv         
                cmpa    curDrive
                beq     ao_bd
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
ao_bd           ldd     ao_dir         
                jmp     SetCurDir

ao_have_sel     jsr     dt_get_selected_name

ao_launch       clr     dataFileName    ; clear document filename
                ldx     #dt_name_buf   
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
                ldx     #dt_name_buf   
                jsr     dt_path_push   
                jmp     ado_go         
ao_nf           cmpa    #APPL_DATA
                lbne    ao_direct

                ; Document file: copy doc name to dataFileName ($8442)
                ldx     #dt_name_buf   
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
                ldy     #open_cls          ;   (another drive's disk is opened
                ldb     #20             ;   below)
aoc_l           lda     ,x+
                sta     ,y+
                decb
                bne     aoc_l
                lda     curDrive
                sta     ao_dd          
                lbsr    ao_find         ; its application here, or a desk
                bne     ao_fnd          ;   accessory of its class (Notepad
                lda     sysDrv          ;   Notes: Notepad), then the same
                cmpa    curDrive        ;   on the system drive (a document
                lbeq    ao_noapp        ;   on a data disk or hard drive)
                bsr     ao_drive
                lbsr    ao_find
                bne     ao_fnd
                lda     ao_dd          
                bsr     ao_drive
                lbra    ao_noapp
ao_fnd          lda     dirEntryBuf+OFF_GFILE_TYPE ; (0.687, the fixes list:
                cmpa    #DESK_ACC       ;   speech for an accessory opened for
                bne     ao_fg           ;   a document) an accessory on the
                lda     ao_dd           ;   document's drive: run by the
                cmpa    curDrive        ;   deskTop once this module is let
                bne     ao_fg           ;   go, as one opened itself (0.667)
                ldx     #open_buf
                ldy     #dt_name_buf
                ldb     #17
aof_cp          lda     ,x+
                sta     ,y+
                decb
                bne     aof_cp
                inc     dt_dapend
                rts
ao_fg           ldx     #open_buf          ; found: run (a desk accessory comes
                stx     <r6             ;   back: the document's drive again)
                jsr     GetFile
                bcs     ao_fe
                lda     ao_dd          
                cmpa    curDrive
                lbeq    ao_cancel
ao_drive        adda    #8              ; A = a drive: there, its disk open
                jsr     SetDevice
                jmp     OpenDisk
ao_fe           tfr     x,y             ; (0.745: the error)
                ldx     #open_buf      
                jmp     dt_load_err    
; an application or desk accessory of the document's class: Z clear if
; one, its name in open_buf (one look through the folders for any file of
; the class: each look reads every file's descriptor, so not one for
; applications and another for accessories; the document itself is one)
ao_find         clr     <r7L
                ldx     #open_bufs     
                stx     <r6
                lda     #4
                sta     <r7H
                ldx     #open_cls      
                stx     <r10
                jsr     FindFTypes
                sta     ao_n           
                ldx     #open_bufs     
aof_l           tst     ao_n           
                beq     aof_x           ; (Z set: none)
                dec     ao_n           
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
aof_y           ldy     #open_buf      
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
                cmpa    #DESK_ACC       ; (0.667) a desk accessory: run by the
                bne     ao_dn           ;   deskTop once this module is let
                inc     dt_dapend       ;   go (fm_call)
                rts
ao_dn
                cmpa    #AUTO_EXEC
                beq     ao_run
                ldx     #dt_name_buf   
                stx     <a2
                ldx     #dlg_noopen    
                stx     <r0
                jmp     DoDlgBox
ao_run          ldx     #dt_name_buf   
                stx     <r6
                jsr     GetFile         ; (a desk accessory comes back)
                bcc     ao_cancel
                tfr     x,y             ; (0.745: the error)
                ldx     #dt_name_buf   
                jmp     dt_load_err    

ao_noapp        ldx     #dlg_noapp     
                stx     <r0
                jsr     DoDlgBox
ao_err
ao_cancel       rts

; File > delete (or Trash icon clicked)
; (0.651) moved to the File Manager: apps/fm/delete.asm (tools/fmcut.py)
