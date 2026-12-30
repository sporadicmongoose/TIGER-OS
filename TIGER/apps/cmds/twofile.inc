; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; twofile.inc - a file read beside another (2026-12-30): the shell reads one
; at a time (SH_GETCHAR). For cmp and diff. A record of FR_SIZE bytes each,
; at Y; its sector goes into one of GEOS's own buffers (FR_BUF: fileHeader,
; fileTrScTab): the Kernal uses them only to open and to write files. What is
; written to a pipe can do that: FR_OK cleared after it, the sector is read
; again. A record copied and put back later with FR_OK clear goes on from where
; it was.
;----------------------------------------------------------------------
FR_FD           equ     0               ; (2) its descriptor's sector
FR_LEFT         equ     2               ; (3) bytes still to read
FR_BLK          equ     5               ; (2) the sector of its text
FR_OFF          equ     7               ;   and the byte in it that is next
FR_SKIP         equ     8               ; sectors before its text
FR_DRV          equ     9
FR_BUF          equ     10              ; (2) the buffer
FR_OK           equ     12              ; the sector is in it
FR_SIZE         equ     13
; X = a path, Y = a record (FR_BUF set): opened, or the command left
fr_open         SH      SH_AT
                tst     ,x
                beq     fo_no
                SH      SH_STAT
                bcs     fo_no
                cmpa    #FOLDER
                beq     fo_no
                clrb
                cmpa    #NOT_GEOS
                beq     fo_1
                ldb     #2              ; (a GEOS file's header and index)
fo_1            stb     FR_SKIP,y
                lda     curDrive
                sta     FR_DRV,y
                clr     FR_OK,y
                clr     FR_OFF,y
                ldd     #0
                std     FR_BLK,y
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     FR_FD,y
                bsr     fr_rd
                ldb     #10             ; (FD.SIZ)
                bsr     fr_x
                ldd     ,x
                subb    FR_SKIP,y
                sbca    #0
                std     FR_LEFT,y
                lda     2,x
                sta     FR_LEFT+2,y
                SH      SH_BACK
                rts
fo_no           ldx     #FILE_NOT_FOUND
                SH      SH_PERROR
; X = the buffer + B
fr_x            ldx     FR_BUF,y
                abx
                rts
; sector D of its drive into the buffer (the drive as it was after)
fr_rd           pshs    d,y,u
                lda     curDrive
                pshs    a
                lda     FR_DRV,y
                bsr     fr_dev
                ldy     3,s
                clrb
                bsr     fr_x
                ldd     1,s
                jsr     ReadLSN
                pshs    cc,x
                lda     3,s
                bsr     fr_dev
                puls    cc,x
                bcs     fr_bad
                leas    1,s
                puls    d,y,u,pc
fr_bad          ldu     5,s
                SH      SH_PERROR
fr_dev          cmpa    curDrive
                beq     fr_dx
                jsr     SetDevice
fr_dx           rts
; Y = a record -> A = its next byte; carry set at the end. B, X kept
fr_getc         pshs    b,x
                ldd     FR_LEFT,y
                bne     fg_1
                tst     FR_LEFT+2,y
                beq     fg_e
fg_1            tst     FR_OK,y
                bne     fg_2
                inc     FR_OK,y
                ldd     FR_FD,y         ; where that sector is: its runs in the
                bsr     fr_rd           ;   descriptor: from (3), how many (2)
                ldb     #16
                bsr     fr_x
                ldd     FR_BLK,y
                addb    FR_SKIP,y
                adca    #0
fg_r            cmpd    3,x
                blo     fg_s
                subd    3,x
                leax    5,x
                bra     fg_r
fg_s            addd    1,x
                bsr     fr_rd
fg_2            lda     FR_LEFT+2,y
                suba    #1
                sta     FR_LEFT+2,y
                bcc     fg_3
                ldx     FR_LEFT,y
                leax    -1,x
                stx     FR_LEFT,y
fg_3            ldb     FR_OFF,y
                bsr     fr_x
                lda     ,x
                inc     FR_OFF,y
                bne     fg_4
                clr     FR_OK,y
                ldx     FR_BLK,y
                leax    1,x
                stx     FR_BLK,y
fg_4            andcc   #~1
                puls    b,x,pc
fg_e            orcc    #1
                puls    b,x,pc
