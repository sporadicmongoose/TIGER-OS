; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; programs.asm - "Programs" (TIGER 0.685): the launcher, the start menu
; (2026-11-21;
; "this needs to be done anyways as the apps menu was a precursor to the
; start menu").
;
; A SYSTEM desk accessory, run by the deskTop's apps > All programs...
; It lists the programs and desk accessories of the system drive's
; Applications folder and the folders in it. (System's own accessories are in
; the TIGER menu; looking for them in System took 7 seconds on a MOOH.)
;
; (2026-12-30) Grouped by what they are: the label in each program's
; information block (include/progcat.inc), wherever the file lies. One with
; no label: under its folder's name, or "Other" if it is in none. Each group
; sorted by name, in one scrolling list (NE entries at most).
; The list takes pages of the pool as it grows (2 at first), given back when
; this closes: it was 14 pages always, and there was often no room for them
; beside a program with windows.
;
; A click selects; a click on the selected one opens it: its name goes to
; utilName and daReply says what it is (1 an accessory, 2 an application),
; and the deskTop runs it when this closes (dt_run_acc, as Disk Utilities'
; tools); for one in a folder, the system drive's current folder is left
; there so the deskTop's FindFile finds it. The close box: nothing run.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"
                include "aksyms.inc"
                include "progcat.inc"

NE              equ     160             ; the list's entries at most
NF              equ     16              ; folders at most
; an entry
E_TEXT          equ     0               ;   its text (2 spaces, 16 letters), 0
E_TYPE          equ     19              ;   its GEOS type; 0: a heading
E_FOLD          equ     20              ;   its folder, 1 on; 0: found anyway
E_CAT           equ     21              ;   its group: 1 to PCAT_N, C_FOLD and
ESZ             equ     22              ;   up (a folder's), C_OTHER
C_FOLD          equ     16
C_OTHER         equ     $FF
LPG             equ     2               ; pages the list grows by
BX0             equ     48              ; the box: 160 x 135 (with its shadow
BX1             equ     207             ;   3003 bytes: in the save-under area)
BY0             equ     24
BY1             equ     158
LX              equ     BX0+6           ; the list
LY              equ     BY0+16
LROWS           equ     8
LRH             equ     12
; the module's memory (M_MEM, after mod_end)
O_FLD           equ     0               ; NF x 3: each folder's LSN (its dir)
O_END           equ     O_FLD+NF*3      ;   and its group

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     O_END
mod_name        fcs     "Programs"

; "TW": the window (rows, x), for tools/svcheck.py
                fcc     "TW"
                fcb     BY1+8,BY0
                fdb     BX0,BX1+8

da_start        clr     daReply
                jsr     GetCurDir       ; (put back unless one in a folder
                std     ocd,pcr         ;   is opened)
                lbsr    scan
                leax    dlg_pg,pcr
                stx     <r0
                jsr     DoDlgBox
                ldb     lpgs,pcr        ; the list's pages back
                beq     ds_np
                ldx     lptr,pcr
                jsr     mm_rel
ds_np           tst     daReply         ; one chosen in a folder: its folder
                beq     ds_cd           ;   stays the current one
                ldd     run_cd,pcr
                bne     ds_set
ds_cd           ldd     ocd,pcr
ds_set          jsr     SetCurDir
                jmp     RstrAppl

;----------------------------------------------------------------------
; scan: the list made: Applications' own programs, each folder's in it; then the headings, sorted, the empty ones out
;----------------------------------------------------------------------
scan            clr     nent,pcr
                clr     nfld,pcr
                clr     cfld,pcr        ; (0: no folder to go to)
                clr     lpgs,pcr
                clr     lful,pcr
                lda     #C_OTHER
                sta     fcat,pcr
                leax    s_apps,pcr
                bsr     top_in
                bcs     sc_h
                lda     #1              ; (its folders noted)
                sta     tops,pcr
                lbsr    rd_fold
                clr     tops,pcr
sc_f            lda     cfld,pcr        ; each folder
                cmpa    nfld,pcr
                bhs     sc_h
                inc     cfld,pcr
                lbsr    fld_at
                lda     2,x
                sta     fcat,pcr
                ldd     ,x
                jsr     SetCurDir
                bcs     sc_f
                lbsr    rd_fold
                bra     sc_f
sc_h            lbsr    heads
                lbsr    sort
                lbsr    prune
                lda     nent,pcr
                sta     ui_lst+UL_CNT,pcr
                ldd     ocd,pcr
                jmp     SetCurDir

; top_in: X = a folder's name: into it, from the system drive's top; carry
; set if it isn't there
top_in          pshs    x
                ldd     #0
                jsr     SetCurDir
                puls    x
                stx     <r6
                jsr     FindFile
                bcs     inf_x
; in_fold: into the folder FindFile found (dirEntryBuf); carry set if it
; is not one
in_fold         lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     inf_no
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jmp     SetCurDir
inf_no          orcc    #1
inf_x           rts

; fld_at: A = a folder, from 0 -> X = its record
fld_at          ldb     #3
                mul
                leax    mod_end+O_FLD,pcr
                leax    d,x
                rts

; rd_fold: the current folder's programs and accessories added; in Applications itself (tops) its folders noted
rd_fold         jsr     Get1stDirEntry
rf_l            lbcs    rf_x
                cmpy    #0
                lbne    rf_x
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #DESK_ACC
                beq     rf_p
                cmpa    #APPLICATION
                beq     rf_p
                cmpa    #FOLDER
                bne     rf_n
                tst     tops,pcr
                beq     rf_n
                bsr     rf_fold
                bra     rf_n
rf_p            lbsr    new_ent         ; a program: X = a new entry
                bcs     rf_n
                sta     E_TYPE,x
                lda     cfld,pcr
                sta     E_FOLD,x
                lda     fcat,pcr
                sta     E_CAT,x
                pshs    x
                ldd     #$2020          ; (indented under its heading)
                std     ,x++
                lbsr    nm_copy
                ldx     #dirEntryBuf    ; its label
                stx     <r9
                jsr     GetFHdrInfo
                puls    x
                bcs     rf_n
                ldd     fileHeader+O_GHCAT
                cmpd    #$4354          ; "CT"
                bne     rf_n
                lda     fileHeader+O_GHCAT+2
                beq     rf_n
                cmpa    #PCAT_N         ; (a newer one: not known here)
                bhi     rf_n
                sta     E_CAT,x
rf_n            jsr     GetNxtDirEntry
                bra     rf_l
rf_x            rts

; a folder of Applications: noted; its group is the category of its name, or
; one of its own with its name as the heading
rf_fold         lda     nfld,pcr
                cmpa    #NF
                bhs     rf_x
                lbsr    fld_at
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     ,x
                tfr     x,u
                leax    s_cats,pcr
                lda     #1
rff_c           pshs    a
                ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
rff_l           lda     ,x+
                beq     rff_e
                cmpa    ,y+
                bne     rff_s
                decb
                bne     rff_l
                lda     ,x+             ; (16 letters, all the same)
                bra     rff_y
rff_e           lda     ,y              ; (the name ends here too?)
                cmpa    #$A0
                beq     rff_y
                tsta
                bne     rff_o
rff_y           puls    a               ; it is this category
                bra     rff_g
rff_s           lda     ,x+             ; (to the next name)
                bne     rff_s
rff_o           puls    a
                inca
                cmpa    #PCAT_N
                bls     rff_c
                lda     nfld,pcr        ; one of its own: a heading
                adda    #C_FOLD
                pshs    a
                bsr     new_ent
                puls    a
                bcs     rff_g
                sta     E_CAT,x
                clr     E_TYPE,x
                pshs    a,x
                bsr     nm_copy
                puls    a,x
                bsr     mark
rff_g           sta     2,u
                inc     nfld,pcr
                rts

; nm_copy: the entry's name (dirEntryBuf) to X, 0
nm_copy         ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
nmc_l           lda     ,y+
                cmpa    #$A0
                beq     nmc_e
                tsta
                beq     nmc_e
                sta     ,x+
                decb
                bne     nmc_l
nmc_e           clr     ,x
                rts
; mark: the entry at X: a heading (bit 7 of its first letter); A kept
mark            pshs    a
                lda     ,x
                ora     #$80
                sta     ,x
                puls    a,pc

; new_ent: a new entry -> X; carry set: no room. A, U kept. The list moves to
; LPG pages more when it is full.
new_ent         pshs    a,u
                ldb     nent,pcr
                cmpb    #NE
                bhs     ne_no
                lda     #ESZ
                mul
                addd    #ESZ-1
                cmpa    lpgs,pcr        ; (its last byte's page)
                blo     ne_ok
                ldb     lpgs,pcr
                addb    #LPG
                jsr     mm_alloc
                bcs     ne_no
                ldb     lpgs,pcr
                beq     ne_1
                ldu     lptr,pcr        ; the old pages over, and given back
                pshs    b,x
                clra
                exg     a,b             ; (D = their bytes)
                tfr     d,y
ne_c            ldd     ,u++
                std     ,x++
                leay    -2,y
                bne     ne_c
                ldb     ,s
                ldx     lptr,pcr
                jsr     mm_rel
                puls    b,x
ne_1            stx     lptr,pcr
                addb    #LPG
                stb     lpgs,pcr
ne_ok           ldb     nent,pcr
                inc     nent,pcr
                bsr     ent_at
                andcc   #$FE
                puls    a,u,pc
ne_no           inc     lful,pcr
                orcc    #1
                puls    a,u,pc

; ent_at: B = an entry -> X (A kept)
ent_at          pshs    a
                lda     #ESZ
                mul
                ldx     lptr,pcr
                leax    d,x
                puls    a,pc

; heads: a heading for each category there is something of, and for Other
heads           leau    s_cats,pcr
                lda     #1
he_l            bsr     he_1
                inca
he_s            tst     ,u+             ; (the next name)
                bne     he_s
                cmpa    #PCAT_N
                bls     he_l
                lda     #C_OTHER
                leau    s_other,pcr
he_1            ldb     nent,pcr        ; A = a group, U = its name: one of it?
                beq     he_x
he_f            decb
                pshs    b
                bsr     ent_at
                puls    b
                cmpa    E_CAT,x
                beq     he_y
                tstb
                bne     he_f
he_x            rts
he_y            lbsr    new_ent
                bcs     he_x
                sta     E_CAT,x
                clr     E_TYPE,x
                pshs    a,x,u
he_c            lda     ,u+
                sta     ,x+
                bne     he_c
                puls    a,x,u
                lbra    mark

; sort: by group, its heading first, then by name (Shell's: a list of 160 with
; plain insertion was some seconds)
sort            leau    s_gaps,pcr
so_g            lda     ,u+
                beq     so_x
                sta     gap,pcr
                sta     si,pcr
so_i            lda     si,pcr
                cmpa    nent,pcr
                bhs     so_g
                sta     sj,pcr
so_j            ldb     sj,pcr
                subb    gap,pcr
                bcs     so_n
                pshs    b
                bsr     ent_at
                tfr     x,y             ; Y = the one a gap before, X = this
                ldb     sj,pcr
                lbsr    ent_at
                bsr     before          ; X before Y: changed over
                puls    b
                bcc     so_n
                stb     sj,pcr
                bsr     swap
                bra     so_j
so_n            inc     si,pcr
                bra     so_i
so_x            rts
s_gaps          fcb     40,13,4,1,0
; before: carry set if the entry at X belongs before that at Y (both kept)
before          lda     E_CAT,x
                cmpa    E_CAT,y
                bne     be_x
                tst     E_TYPE,y        ; (a heading: nothing before it)
                beq     be_x            ;   (carry clear from the compare)
                tst     E_TYPE,x
                beq     be_y
                pshs    x,y
be_l            lda     ,x+
                cmpa    ,y+
                bne     be_z
                tsta
                bne     be_l
be_z            puls    x,y
be_x            rts
be_y            orcc    #1
                rts
; swap: the entries at X and Y changed over
swap            ldb     #ESZ/2
                pshs    b
sw_l            ldd     ,x
                pshs    d
                ldd     ,y
                std     ,x++
                puls    d
                std     ,y++
                dec     ,s
                bne     sw_l
                puls    b,pc

; prune: a folder's heading with nothing under it goes
prune           clr     si,pcr
                clr     sj,pcr
pr_l            ldb     si,pcr
                cmpb    nent,pcr
                bhs     pr_e
                lbsr    ent_at
                tst     E_TYPE,x
                bne     pr_k
                ldb     si,pcr          ; a heading: the last, or another after
                incb                    ;   it
                cmpb    nent,pcr
                bhs     pr_n
                tst     ESZ+E_TYPE,x
                beq     pr_n
pr_k            tfr     x,u             ; kept
                ldb     sj,pcr
                inc     sj,pcr
                lbsr    ent_at
                ldb     #ESZ
pr_c            lda     ,u+
                sta     ,x+
                decb
                bne     pr_c
pr_n            inc     si,pcr
                bra     pr_l
pr_e            lda     sj,pcr
                sta     nent,pcr
                rts

;----------------------------------------------------------------------
; the box
;----------------------------------------------------------------------
dlg_pg          fcb     1               ; shadow
                fcb     BY0,BY1
                fdb     BX0,BX1
                fcb     DB_USR_ROUTINE
                fdb     pg_draw
                fcb     DBOPVEC
                fdb     pg_click
                fcb     0

pg_draw         ldd     #BY1*256+BY0
                std     ui_rec+UR_B,pcr
                ldd     #BX0
                std     ui_rec+UR_L,pcr
                ldd     #BX1
                std     ui_rec+UR_R,pcr
                leax    s_title,pcr
                UI      UI_TITLE
                ldd     #LX             ; the list
                std     ui_lst+UL_X,pcr
                lda     #LY
                sta     ui_lst+UL_Y,pcr
                ldd     #(BX1-BX0-12)*256+LROWS
                std     ui_lst+UL_W,pcr
                lda     #LRH
                sta     ui_lst+UL_RH,pcr
                ldx     lptr,pcr
                stx     ui_lst+UL_TAB,pcr
                lda     #ESZ
                sta     ui_lst+UL_ESZ,pcr
                lda     nent,pcr
                sta     ui_lst+UL_CNT,pcr
                lda     #1              ; (headings: the folder mark)
                sta     ui_lst+UL_FLG,pcr
                lda     #$FF
                sta     ui_lst+UL_SEL,pcr
                clr     ui_lst+UL_TOP,pcr
                UIL     UI_LIST
pg_info         lda     #0              ; the line under the list
                jsr     SetPattern
                ldd     #(BY1-2)*256+LY+LROWS*LRH+4
                std     <r2
                ldd     #BX0+2
                std     <r3
                ldd     #BX1-2
                std     <r4
                jsr     Rectangle
                leax    s_full,pcr
                tst     lful,pcr        ; (not all of them)
                bne     pi_p
                leax    s_none,pcr
                tst     nent,pcr
                beq     pi_p
                leax    s_pick,pcr
pi_p            stx     <r0
                ldd     #BX0+6
                std     <r11
                lda     #BY1-5
                sta     <r1H
                jmp     PutString

; a click: the close box ends it; on the list: an entry selected, or the
; selected one opened (a heading: nothing)
pg_click        tst     <mouseData
                bmi     pc_rel
                UI      UI_INCLOSE
                bcc     pc_1
                lda     #CANCEL
                sta     sysDBData
                jmp     RstrFrmDialogue
pc_1            UIL     UI_LHIT
                cmpa    #1
                bne     pc_x
                cmpb    ui_lst+UL_SEL,pcr
                beq     pc_open
                tfr     b,a
                UIL     UI_LSEL
pc_x            rts
pc_rel          tst     ui_lst+UL_FLG,pcr ; (a release: the thumb let go)
                bpl     pc_x
                UIL     UI_LHIT
                rts
pc_open         lbsr    ent_at          ; B = it: its info
                lda     E_FOLD,x
                pshs    a
                lda     E_TYPE,x
                puls    b
                stb     cfld,pcr
                tsta
                beq     pc_x            ; a heading
                ldb     #1              ; 1 an accessory, 2 an application
                cmpa    #DESK_ACC
                beq     pc_t
                incb
pc_t            stb     daReply
                ldu     #utilName       ; its name (the indent dropped)
                lda     ,x
                cmpa    #' '
                bne     pc_n
                leax    2,x
pc_n            ldb     #16
pc_c            lda     ,x+
                sta     ,u+
                beq     pc_f
                decb
                bne     pc_c
                clr     ,u
pc_f            lda     cfld,pcr        ; its folder: the current one after
                beq     pc_top          ;   (0: Applications: found anyway)
                deca
                lbsr    fld_at
                ldd     ,x
                bra     pc_cd
pc_top          ldd     #0
pc_cd           std     run_cd,pcr
                lda     #OK
                sta     sysDBData
                jmp     RstrFrmDialogue

s_title         fcn     "Programs"
s_apps          fcn     "Applications"
s_other         fcn     "Other"
s_cats          PCAT_NAMES
s_full          fcn     "No room for all of them."
s_pick          fcn     "Click twice to open."
s_none          fcn     "No programs found."
ocd             fdb     0
run_cd          fdb     0
lptr            fdb     0               ; the list: its pages, how many
lpgs            fcb     0
lful            fcb     0               ; (not 0: not all of them are in it)
nent            fcb     0
nfld            fcb     0
cfld            fcb     0               ; the folder read, 1 on
fcat            fcb     0               ;   its programs' group, without a label
tops            fcb     0               ;   it is Applications
gap             fcb     0
si              fcb     0
sj              fcb     0
ui_rec          zmb     UR_SIZE
ui_lst          zmb     UL_SIZE

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
