; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
;----------------------------------------------------------------------
; sname.inc (0.740) - a drive by its device's name, for programs: drive
; letters are GEOS legacy only (docs/TIGER-Design-Document.md, "Volumes
; and devices by name"). Include it in a program's code (it is position-
; independent); it needs devtab.inc and memmap.inc.
;
;   sn_put   A = a drive (0-3), X = where: its device's name with a colon
;            ("FD0:", "HD0:") written there, 0-ended, X left at the 0.
;            Without the I/O manager's device table (Start-up's): the
;            legacy letter, "A:"; a table without that drive: "-".
;            A, B and Y are kept.
;   sn_cat   Y = a 0-ended string: onto X, X left at its 0.
;----------------------------------------------------------------------
sn_put          pshs    d,y
                ldb     devTab
                beq     snp_l
                pshs    a
                tfr     b,a
                clrb
                tfr     d,y
                puls    a
                leay    DTH_SIZE,y
                ldb     #DEV_MAX
snp_f           pshs    b
                ldb     DE_KIND,y
                cmpb    #DK_DISK
                bne     snp_n
                cmpa    DE_UNIT,y
                beq     snp_c
snp_n           puls    b
                leay    DEV_SIZE,y
                decb
                bne     snp_f
                lda     #'-             ; (no device for that drive: "-")
                sta     ,x+
                clr     ,x
                puls    d,y,pc
snp_l           adda    #'A
                sta     ,x+
                bra     snp_k
snp_c           puls    b
                leay    DE_SNAME,y
                bsr     sn_cat
snp_k           lda     #':
                sta     ,x+
                clr     ,x
                puls    d,y,pc
sn_cat          pshs    a
snc_l           lda     ,y+
                sta     ,x+
                bne     snc_l
                leax    -1,x
                puls    a,pc
; sn_msg   A = a drive, X = where, Y = the text before, U = the text after:
;          "Format the disk in " + "FD0:" + "?", X left at the 0
sn_msg          pshs    u
                bsr     sn_cat
                bsr     sn_put
                puls    y
                bra     sn_cat
