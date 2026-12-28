; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; errors.asm - "Error Messages" (0.745): the box ErrorBox shows. Loaded by
; the Kernal (kernal/modstub.asm k_ErrorBox) from the system disk while the
; box is up, let go after it: it costs no memory the rest of the time.
;
;   er_box  (ErrorBox) X = an error code (as a call returned it, carry
;           set), Y = what it concerns (a 0-ended text: a file's or a
;           program's name) or 0: a box with the message first (two lines
;           at most), that text, then the number: "Error 13 (DEV_NOT_FOUND)",
;           and OK. Carry clear.
;   er_text (ErrorText) X = an error code, U = 80 bytes: the message as one
;           line, "The disk is full. Delete files to make room." (as OS-9's
;           "help 216": a shell's or a program's way from a number to its
;           text). Carry clear.
;
; The codes, their names and their messages: docs/error-codes.md (GEOS's
; 1-17 and $20-$2E, TIGER's $40-$7F; $80-$FE a program's own).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"

LW              equ     36              ; a line's room (the box is 192 wide)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     er_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Error Messages"
er_exports      fdb     er_box
                fdb     er_text

;----------------------------------------------------------------------
er_box          stx     er_cd,pcr
                leax    er_l1,pcr       ; the text it concerns (cut to a line)
                clr     ,x
                cmpy    #0
                beq     eb_c
                ldb     #LW
eb_ctx          lda     ,y+
                beq     eb_c0
                cmpa    #$A0            ; (a GEOS name's padding)
                beq     eb_c0
                sta     ,x+
                decb
                bne     eb_ctx
eb_c0           clr     ,x
eb_c            lbsr    eb_find
                stx     er_nm,pcr       ; the name
                lbsr    eb_skip
                stx     <a2             ; line 1
                lbsr    eb_skip
                stx     <a3             ; line 2
                bra     eb_ctxs

; er_cd's entry: X -> its name, then line 1, line 2
eb_find         leax    er_tab,pcr      ; code, name, line 1, line 2
eb_f            lda     ,x+
                beq     eb_unk          ; (the end: not one of the table's)
                cmpa    er_cd+1,pcr
                beq     eb_got
                bsr     eb_skip         ; the name, line 1, line 2
                bsr     eb_skip
                bsr     eb_skip
                bra     eb_f
eb_unk          lda     er_cd+1,pcr     ; $80-$FE: a program's own
                leax    er_prog,pcr
                cmpa    #PROG_ERR
                bhs     eb_got
                leax    er_other,pcr
eb_got          rts

eb_ctxs         leax    er_l1,pcr
                stx     <a4             ; what it concerns
                leax    er_l3,pcr       ; "Error 13 (DEV_NOT_FOUND)"
                leay    s_err,pcr
                bsr     eb_cat
                ldb     er_cd+1,pcr
                bsr     eb_dec
                ldy     er_nm,pcr
                lda     ,y
                beq     eb_nn
                lda     #' '
                sta     ,x+
                lda     #'(
                sta     ,x+
                bsr     eb_cat
                lda     #')
                sta     ,x+
eb_nn           clr     ,x
                leax    er_l3,pcr
                stx     <a5
                leax    er_dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                andcc   #$FE
                rts

; ErrorText: the message as one line into U's 80 bytes
er_text         stx     er_cd,pcr
                pshs    u
                bsr     eb_find
                bsr     eb_skip         ; (past the name)
                tfr     x,y
                ldx     ,s
                bsr     eb_cat          ; line 1
                tst     ,y
                beq     et_x
                lda     #' '
                sta     ,x+
                bsr     eb_cat          ; line 2
et_x            puls    u
                andcc   #$FE
                rts

; X past the next 0-ended string
eb_skip         tst     ,x+
                bne     eb_skip
                rts
; Y = a string: onto X, X left at its 0
eb_cat          lda     ,y+
                sta     ,x+
                bne     eb_cat
                leax    -1,x
                rts
; B = a number: its decimal digits onto X
eb_dec          clra
                pshs    a               ; (a digit written yet)
                lda     #100
                bsr     eb_dig
                lda     #10
                bsr     eb_dig
                addb    #'0
                stb     ,x+
                puls    a,pc
eb_dig          pshs    a
                clra
ebd_l           cmpb    ,s
                blo     ebd_d
                subb    ,s
                inca
                bra     ebd_l
ebd_d           leas    1,s
                tsta
                bne     ebd_w
                tst     2,s             ; (no leading zeros)
                beq     ebd_x
ebd_w           adda    #'0
                sta     ,x+
                inc     2,s
ebd_x           rts

er_dlg          fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,18,a2
                fcb     DBVARSTR,12,30,a3
                fcb     DBVARSTR,12,46,a4
                fcb     DBVARSTR,12,60,a5
                fcb     OK,2,72
                fcb     0

s_err           fcn     "Error "
er_prog         fcn     ""
                fcn     "The program reported an error."
                fcn     ""
er_other        fcn     ""
                fcn     "Something went wrong."
                fcn     ""

; code, name, the message's two lines (the second may be empty)
er_tab          fcb     NO_BLOCKS
                fcn     "NO_BLOCKS"
                fcn     "The disk is full."
                fcn     "Delete files to make room."
                fcb     INV_TRACK
                fcn     "INV_TRACK"
                fcn     "A track or sector number is wrong."
                fcn     "The disk may be damaged."
                fcb     INSUFF_SPACE
                fcn     "INSUFF_SPACE"
                fcn     "There is not enough room for this."
                fcn     "Free some space, then try again."
                fcb     FULL_DIRECTORY
                fcn     "FULL_DIRECTORY"
                fcn     "The folder is full."
                fcn     "Put the file in another folder."
                fcb     FILE_NOT_FOUND
                fcn     "FILE_NOT_FOUND"
                fcn     "The file was not found."
                fcn     ""
                fcb     BAD_BAM
                fcn     "BAD_BAM"
                fcn     "The disk's free-space map is wrong."
                fcn     "Check it with Disk Utilities."
                fcb     UNOPENED_VLIR
                fcn     "UNOPENED_VLIR"
                fcn     "The file is not open."
                fcn     "(The program's mistake.)"
                fcb     INV_RECORD
                fcn     "INV_RECORD"
                fcn     "That record does not exist."
                fcn     ""
                fcb     OUT_OF_RECORDS
                fcn     "OUT_OF_RECORDS"
                fcn     "The file has no room for more records."
                fcn     ""
                fcb     STRUCT_MISMAT
                fcn     "STRUCT_MISMAT"
                fcn     "The file is not of the expected kind."
                fcn     ""
                fcb     BFR_OVERFLOW
                fcn     "BFR_OVERFLOW"
                fcn     "The data is too big for its buffer."
                fcn     ""
                fcb     CANCEL_ERR
                fcn     "CANCEL_ERR"
                fcn     "Cancelled."
                fcn     ""
                fcb     DEV_NOT_FOUND
                fcn     "DEV_NOT_FOUND"
                fcn     "The drive does not answer,"
                fcn     "or there is no disk in it."
                fcb     INCOMPATIBLE
                fcn     "INCOMPATIBLE"
                fcn     "This is not a TIGER disk."
                fcn     "Format it, or use RS-DOS Disk."
                fcb     NAME_EXISTS
                fcn     "NAME_EXISTS"
                fcn     "That name is already in use."
                fcn     "Choose another name."
                fcb     DIR_NOT_EMPTY
                fcn     "DIR_NOT_EMPTY"
                fcn     "The folder is not empty."
                fcn     "Delete what is in it first."
                fcb     INV_PARAM
                fcn     "INV_PARAM"
                fcn     "A value given was not valid."
                fcn     "(The program's mistake.)"
                fcb     IN_ITSELF
                fcn     "IN_ITSELF"
                fcn     "A folder cannot be moved into"
                fcn     "itself or a folder inside it."
                fcb     IS_FOLDER
                fcn     "IS_FOLDER"
                fcn     "A folder cannot be duplicated."
                fcn     "Its files can, one by one."
                fcb     HDR_NOT_THERE
                fcn     "HDR_NOT_THERE"
                fcn     "A sector was not found."
                fcn     "Is the disk formatted?"
                fcb     NO_SYNC
                fcn     "NO_SYNC"
                fcn     "The disk could not be read."
                fcn     "Is it formatted for this drive?"
                fcb     DBLK_NOT_THERE
                fcn     "DBLK_NOT_THERE"
                fcn     "A part of the file is missing."
                fcn     "The disk may be damaged."
                fcb     DAT_CHKSUM_ERR
                fcn     "DAT_CHKSUM_ERR"
                fcn     "The data on the disk is damaged."
                fcn     "Try again, or copy what you can."
                fcb     WR_VER_ERR
                fcn     "WR_VER_ERR"
                fcn     "What was written did not read back."
                fcn     "The disk may be damaged."
                fcb     WR_PR_ON
                fcn     "WR_PR_ON"
                fcn     "The disk is write-protected."
                fcn     ""
                fcb     HDR_CHKSUM_ERR
                fcn     "HDR_CHKSUM_ERR"
                fcn     "A sector's header is damaged."
                fcn     "The disk may be damaged."
                fcb     DSK_ID_MISMAT
                fcn     "DSK_ID_MISMAT"
                fcn     "This is not the disk that was in"
                fcn     "the drive. Put that one back."
                fcb     BYTE_DEC_ERR
                fcn     "BYTE_DEC_ERR"
                fcn     "The disk could not be read."
                fcn     "The disk may be damaged."
                fcb     DOS_MISMATCH
                fcn     "DOS_MISMATCH"
                fcn     "The drive's disk format is not"
                fcn     "one TIGER knows."
                fcb     NO_MEMORY
                fcn     "NO_MEMORY"
                fcn     "There is not enough memory."
                fcn     "Close a program, then try again."
                fcb     MOD_NOT_FOUND
                fcn     "MOD_NOT_FOUND"
                fcn     "A part of TIGER is missing"
                fcn     "from the system disk."
                fcb     MOD_BAD
                fcn     "MOD_BAD"
                fcn     "A part of TIGER on the disk is"
                fcn     "damaged. Copy it from a release."
                fcb     NO_DRIVER
                fcn     "NO_DRIVER"
                fcn     "The drive's driver could not"
                fcn     "be loaded."
                fcb     DEV_TIMEOUT
                fcn     "DEV_TIMEOUT"
                fcn     "The device did not answer in time."
                fcn     ""
                fcb     DISK_CHANGED
                fcn     "DISK_CHANGED"
                fcn     "The disk was changed."
                fcn     "Put back the disk that was there."
                fcb     ACCESS_DENIED
                fcn     "ACCESS_DENIED"
                fcn     "You are not allowed to do that."
                fcn     ""
                fcb     BAD_PASSWORD
                fcn     "BAD_PASSWORD"
                fcn     "The password is not right."
                fcn     ""
                fcb     TOO_MANY_TASKS
                fcn     "TOO_MANY_TASKS"
                fcn     "Too many tasks are running."
                fcn     ""
                fcb     NO_SUCH_TASK
                fcn     "NO_SUCH_TASK"
                fcn     "That task is not running."
                fcn     ""
                fcb     MATH_OVF
                fcn     "MATH_OVF"
                fcn     "The answer is too big."
                fcn     ""
                fcb     MATH_DIV0
                fcn     "MATH_DIV0"
                fcn     "A number was divided by zero."
                fcn     ""
                fcb     MATH_TEXT
                fcn     "MATH_TEXT"
                fcn     "That is not a number."
                fcn     ""
                fcb     NO_SOUND_DEV
                fcn     "NO_SOUND_DEV"
                fcn     "This needs a sound device."
                fcn     "Choose it in Settings > Sound."
                fcb     NOT_AVAILABLE
                fcn     "NOT_AVAILABLE"
                fcn     "This is not available"
                fcn     "in this version of TIGER."
                fcb     0

er_cd           fdb     0
er_nm           fdb     0
er_l1           zmb     LW+1
er_l3           zmb     32

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
