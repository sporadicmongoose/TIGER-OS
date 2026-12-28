; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; shstart.asm - "TigerSHELL" as the user sees it (2026-12-28): starts the
; shell this machine is best with, from the folder Commands:
;   shell.64k     whole (apps/shell.asm): a stock machine, where pieces
;                 from a floppy are slow
;   shell.banks   the same source in banks (tools/mkprog.py): 4K of it in
;                 the 64K, with extended memory
; A program of its own, as one that is starting stays until the next one is
; in: the shell itself would leave no room. Nor does this one's page (2026-
; 12-28): it came in above the deskTop, so with the deskTop gone it split
; the pool, no 35 pages were left in one run for the shell, and the deskTop
; came back without a word. So the last step runs from the stack, this
; program's page given back first.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "memmap.inc"
                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     start
                fdb     0
mod_name        fcs     "TigerSHELL"
start           leax    s_apps,pcr      ; Applications/Commands, or
                bsr     into            ;   System/Commands
                bcc     found
                leax    s_sys,pcr
                bsr     into
                bcs     no
found           leax    s_64k,pcr
                tst     mmuKind
                beq     go
                leax    s_banks,pcr
go              stx     <r6
                jsr     FindFile
                bcs     no
                leax    ls_end,pcr      ; the last step onto the stack
                ldb     #ls_end-last
go_c            lda     ,-x
                pshs    a
                decb
                bne     go_c
                jmp     ,s
last            lda     app_h           ; (position independent)
                jsr     mm_dispose
                lda     #$FF
                sta     app_h
                ldx     #dirEntryBuf
                stx     <r9
                clr     <r0L
                jsr     LdApplic        ; (it does not come back, or X = the
                leay    ls_name,pcr     ;   error)
                jsr     ErrorBox
                jmp     EnterDeskTop
ls_name         fcn     "TigerSHELL"
ls_end          equ     *
no              leay    s_name,pcr      ; X = the error
                jsr     ErrorBox
                jmp     EnterDeskTop
into            pshs    x
                ldd     #0
                jsr     SetCurDir
                puls    x
                bcs     in_x
                bsr     one
                bcs     in_x
                leax    s_cmds,pcr
; X = a folder's name: into it; carry set, X = the error
one             pshs    x
                jsr     Get1stDirEntry
o_l             bcs     o_e
                cmpy    #$FF
                beq     o_no
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     o_n
                ldx     ,s
                ldy     #dirEntryBuf+OFF_FNAME
o_c             lda     ,x+
                beq     o_y
                cmpa    ,y+
                beq     o_c
o_n             jsr     GetNxtDirEntry
                bra     o_l
o_y             lda     ,y
                beq     o_go
                cmpa    #$A0
                bne     o_n
o_go            leas    2,s
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jmp     SetCurDir
o_no            ldx     #FILE_NOT_FOUND
                orcc    #1
o_e             leas    2,s
in_x            rts
s_apps          fcn     "Applications"
s_sys           fcn     "System"
s_cmds          fcn     "Commands"
s_64k           fcn     "shell.64k"
s_banks         fcn     "shell.banks"
s_name          fcn     "TigerSHELL"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
