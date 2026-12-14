; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; astart.inc (0.708) - the starter of an A program (a program with a map
; of its own, docs/separate-maps.md section 9): the small ordinary program
; LdApplic loads, which runs the image that follows it in the same file
; (from its next whole sector, tools/mkaprog.py) through ARun, then goes
; back to the deskTop. Include it in a file with A_NAME (fcs) defined:
;       A_NAME  macro
;               fcs "My Program"
;               endm
;               include "astart.inc"
; The image itself is assembled for $2000 apart (its first byte the entry;
; Kernal calls by swi2 / fdb call; fdb 0 to end) and joined by mkaprog.
; Without an MMU (a stock 64K) ARun says DEV_NOT_FOUND: a box says the
; program needs a MOOH or a CoCo 3.
;----------------------------------------------------------------------
                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     as_go
                fdb     0
mod_name        A_NAME
as_go           ldx     #0              ; this file: its descriptor, as
                ldu     f_cur_fd        ;   LdApplic left it (loading the
                                        ;   Maps library moves f_cur_fd)
                ldd     #mod_end+255    ; the image's sector
                tfr     a,b
                jsr     ARun
                bcc     as_x
                cmpx    #DEV_NOT_FOUND
                bne     as_x
                leax    as_db,pcr       ; no MMU: said so
                stx     <r0
                jsr     DoDlgBox
as_x            jmp     EnterDeskTop
as_db           fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     as_t1
                fcb     DBTXTSTR,16,34
                fdb     as_t2
                fcb     OK,1,72
                fcb     0
as_t1           fcn     "This program needs a MOOH"
as_t2           fcn     "or a Color Computer 3."
                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
