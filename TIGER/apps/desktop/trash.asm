; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; trash.asm - the Trash (2026-11-07; docs/boot-and-drivers.md
; section 10): one hidden /.Trash in each disk's root. Delete moves a file
; there (MoveFile, which stamps the folder it came from in the entry, for
; Put Back); the waste basket shows full or empty and opens the Trash
; window, which has its own menu bar (geos apps file trash): Put Back,
; Delete (for good), Empty Trash. Put Back and Empty Trash are the Trash
; accessory's (apps/trash.asm, a SYSTEM file: the deskTop split), told
; the file in utilName and what to do in utilCmd.
;----------------------------------------------------------------------
TR_PUTBACK      equ     1               ; utilCmd for the Trash accessory
TR_EMPTY        equ     2
TR_DELETE       equ     3

dt_trash_lsn    fdb     0               ; this disk's /.Trash (FD LSN), 0 none
dt_in_trash     fcb     0               ; the window shows the Trash
dt_ts_cd        fdb     0
dt_tr_n         fcb     0
s_dt_dtrash     fcn     ".Trash"
s_dt_trashacc   fcn     "Trash"

; dt_trash_scan: the disk's /.Trash: where it is and whether anything is in
; it (dt_trfull; the waste basket drawn again if that changed)
dt_trash_scan   lda     dt_trfull,pcr
                pshs    a
                clr     dt_trfull,pcr
                ldd     #0
                std     dt_trash_lsn,pcr
                jsr     GetCurDir
                std     dt_ts_cd,pcr
                ldd     #0              ; the top
                jsr     SetCurDir
                bcs     dts_b
                leax    s_dt_dtrash,pcr
                stx     <r6
                jsr     FindFile
                bcs     dts_b
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     dts_b
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     dt_trash_lsn,pcr
                jsr     SetCurDir
                bcs     dts_b
                jsr     Get1stDirEntry  ; anything in it?
                bcs     dts_b
                cmpy    #0
                bne     dts_b
                inc     dt_trfull,pcr
dts_b           ldd     dt_ts_cd,pcr
                jsr     SetCurDir
                puls    a
                cmpa    dt_trfull,pcr
                lbne    dt_draw_trash
                rts

; dt_trash_where: is the window showing the Trash? Its menu bar if that
; changed
dt_trash_where  jsr     GetCurDir
                ldx     dt_trash_lsn,pcr
                beq     dtw_0
                cmpd    dt_trash_lsn,pcr
                bne     dtw_0
                lda     #1
                bra     dtw_s
dtw_0           clra
dtw_s           pshs    a
                tsta                    ; the Trash: how much it holds
                beq     dtw_1
                bsr     dt_trash_k
dtw_1           puls    a
                cmpa    dt_in_trash,pcr
                beq     dtw_x
                sta     dt_in_trash,pcr
                lbra    dt_menu_on
dtw_x           rts

; dt_trash_k: dt_tk = the sectors the Trash's files take, from their file
; descriptors; those in its folders too (2026-12-29: it said 0K). A folder's
; entries by number, straight from its sectors; what is deeper than DTQ_MAX
; folders is not counted. On the stack for each level: its folder, the entry
DTQ_MAX         equ     8
dt_trash_k      ldd     #0
                std     dt_tk,pcr
                leas    -3*DTQ_MAX,s
                leau    ,s
                jsr     GetCurDir
                std     ,u
                clr     2,u
dtq_n           ldd     ,u              ; the folder: its descriptor
                lbsr    dtq_fd
                lbcs    dtq_up
                lda     2,u             ; past its last entry?
                ldb     #32
                mul
                cmpd    fileHeader+$0B  ; (FD.SIZ's low half)
                lbhs    dtq_up
                lda     2,u
                inc     2,u
                lbeq    dtq_up          ; (256 at most)
                pshs    a
                lsra
                lsra
                lsra
                tfr     a,b             ; its sector in the folder,
                clra
                ldx     #fileHeader+$10 ;   on the disk: the segments
dtq_s           cmpd    3,x
                blo     dtq_s1
                subd    3,x
                leax    5,x
                cmpx    #fileHeader+$FB
                blo     dtq_s
                puls    a
                bra     dtq_up
dtq_s1          addd    1,x
                ldx     #diskBlkBuf
                bsr     dtq_rd
                puls    a
                bcs     dtq_up
                anda    #7
                ldb     #32
                mul
                ldx     #diskBlkBuf
                abx
                lda     ,x
                anda    #$7F
                beq     dtq_n           ; (an empty one)
                cmpa    #'.
                beq     dtq_n
                ldd     30,x
                pshs    d
                bsr     dtq_fd
                puls    x
                bcs     dtq_n
                tst     fileHeader
                bmi     dtq_in
                ldd     fileHeader+$0A  ; FD.SIZ (9-12): bytes / 256,
                tst     fileHeader+$0C  ;   rounded up
                beq     dtq_a
                addd    #1
dtq_a           addd    dt_tk,pcr
                std     dt_tk,pcr
                lbra    dtq_n
dtq_in          leay    3*(DTQ_MAX-1),s ; a folder: into it
                pshs    y
                cmpu    ,s++
                lbhs    dtq_n
                leau    3,u
                stx     ,u
                clr     2,u
                lbra    dtq_n
dtq_up          leay    ,s              ; back to the one it is in
                pshs    y
                cmpu    ,s++
                beq     dtq_x
                leau    -3,u
                lbra    dtq_n
dtq_x           leas    3*DTQ_MAX,s
                rts
dtq_fd          ldx     #fileHeader
dtq_rd          pshs    u
                jsr     ReadLSN
                puls    u,pc
dt_tk           fdb     0

; the menu bar for where the window is: the Trash's or the folders'
dt_menu_on      tst     barRows
                beq     dmo_0
                tst     dt_win_open,pcr ; the menus are the window's: none open,
                bne     dmo_w           ;   none there
                lda     <mouseOn
                anda    #~SET_MENUON
                sta     <mouseOn
                rts
dmo_w           bsr     dt_menu_at
dmo_0           leax    app_menu,pcr
                tst     dt_in_trash,pcr
                beq     dmo_1
                leax    trash_menu,pcr
dmo_1           stx     <r0
                clra
                jmp     DoMenu

; (2026-12-30) with the task bar: TIGER's and the apps menu are the start
; menu's, so both bars begin at "file". Once: the tables are this program's own
dt_menu_cut     lda     app_menu+6,pcr
                cmpa    #7
                bne     dmc_x
                leax    app_menu+7,pcr
                ldd     #5*256+5*5
                bsr     dmc_1
                leax    trash_menu+7,pcr
                ldd     #2*256+2*5
                bsr     dmc_1
                ldd     m_file+2,pcr    ; where it begins now
                std     app_menu+2,pcr
                std     trash_menu+2,pcr
dmc_x           rts
dmc_1           sta     -1,x            ; A titles, B bytes, two titles further on
dmc_2           lda     10,x
                sta     ,x+
                decb
                bne     dmc_2
                rts
; both bars and what hangs from them to the front window's menu line, from
; where they were last
dt_menu_at      pshs    u
                ldd     dt_wpx
                addd    #DT_WL+1
                subd    app_menu+2,pcr
                pshs    d
                lda     dt_wpy
                adda    #DT_WT-DT_MR+11
                suba    app_menu,pcr
                pshs    a
                leau    ,s              ; U = down, (2) right
                leax    app_menu,pcr
                bsr     dma_1
                leax    trash_menu,pcr
                bsr     dma_1
                leax    m_file,pcr
                bsr     dma_1
                leax    m_folder,pcr
                bsr     dma_1
                leax    m_view,pcr
                bsr     dma_1
                leax    m_disk,pcr
                bsr     dma_1
                leax    m_options,pcr
                bsr     dma_1
                leax    m_trash,pcr
                bsr     dma_1
                leas    3,s
                puls    u
                ldd     dt_wpx          ; the bars to the window's right side
                addd    #DT_WR-1
                std     app_menu+4,pcr
                std     trash_menu+4,pcr
                rts
dma_1           lda     ,x              ; X = a menu
                ldb     1,x
                adda    ,u
                addb    ,u
                std     ,x
                ldd     2,x
                addd    1,u
                std     2,x
                ldd     4,x
                addd    1,u
                std     4,x
                rts

                include "../fm/trash.asm"
; the Trash accessory run (empty, put back), the window read again after it
dt_trash_go     leax    s_dt_trashacc,pcr
                clrb
                lbsr    dt_run_sys
                lda     #$FF
                sta     dt_selected,pcr
                inc     dt_ap_dirty,pcr ; (the Trash looked at again)
                lbra    ado_go
dlg_eject       fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,24
                fcb     a2
                fcb     DBVARSTR,16,38
                fcb     a3
                fcb     OK,16,70
                fcb     0
s_ej1           fcn     "The disk can come out:"
s_ej2           fcn     "take it out of "
s_ej2b          fcn     " when it stops."
s_ejn1          fcn     "TIGER is using this disk:"
s_ejn2          fcn     "it cannot come out now."
