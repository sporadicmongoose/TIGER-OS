; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; deltree.inc - everything in the current folder deleted for good, folders and
; what is in them too (2026-12-29, out of trash.asm: File Copy moves folders to
; another drive). DLT_NAMES = DLT_MAX * 17 bytes. The same folder is current
; after it. Carry set: X = the error, and the current folder may be another
;----------------------------------------------------------------------
deltree         clr     dlt_n,pcr
em_l            jsr     Get1stDirEntry  ; the first thing here
                lbcs    em_no
                cmpy    #0
                bne     em_up           ; nothing: this folder is empty
                ldx     #dirEntryBuf+OFF_FNAME ; its name
                leay    dlt_nm,pcr
                ldb     #16
em_n            lda     ,x+
                cmpa    #$A0
                beq     em_ne
                sta     ,y+
                decb
                bne     em_n
em_ne           clr     ,y
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     em_in
em_del          leax    dlt_nm,pcr        ; a file (or an empty folder): gone
                stx     <r0
                jsr     DeleteFile
                bcs     em_no
                bra     em_l
em_in           lda     dlt_n,pcr       ; a folder: into it (its name kept)
                cmpa    #DLT_MAX
                bhs     em_del          ; (too deep: DeleteFile will say)
                ldb     #17
                mul
                leay    DLT_NAMES,pcr
                leay    d,y
                leax    dlt_nm,pcr
em_c            lda     ,x+
                sta     ,y+
                bne     em_c
                inc     dlt_n,pcr
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                bcs     em_no
                bra     em_l
em_up           tst     dlt_n,pcr       ; this folder itself empty: done
                beq     em_ok
                ldd     #$FFFF          ; out of the folder, then it goes
                jsr     SetCurDir
                bcs     em_no
                dec     dlt_n,pcr
                lda     dlt_n,pcr
                ldb     #17
                mul
                leax    DLT_NAMES,pcr
                leax    d,x
                leay    dlt_nm,pcr
em_c2           lda     ,x+
                sta     ,y+
                bne     em_c2
                bra     em_del
em_ok           andcc   #$FE
em_no           rts
dlt_n           fcb     0               ; folders gone into
dlt_nm          zmb     17
