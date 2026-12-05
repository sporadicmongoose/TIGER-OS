;----------------------------------------------------------------------
; programs.asm - "Programs" (TIGER 0.685): the launcher, the start menu
; (the user, 2026-11-21: "DT_APPL_MAX = 8 is limiting the amount of
; programs ... replaced with a more robust system like how windows's start
; menu or KDE does it ... so it can handle as many as the system allows";
; "this needs to be done anyways as the apps menu was a precursor to the
; start menu").
;
; A SYSTEM desk accessory, run by the deskTop's apps > All programs...
; It reads the system drive's Applications folder and each folder in it:
; the programs and desk accessories, each folder's under its name as a
; heading (as KDE's menu does with its categories: Applications/Games),
; each group sorted by name, in one scrolling list (NE entries at most).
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

NE              equ     160             ; the list's entries at most
NF              equ     16              ; folders at most
ESZ             equ     20              ; an entry: its text, 0
BX0             equ     48              ; the box: 160 x 135 (with its shadow
BX1             equ     207             ;   3003 bytes: in the save-under area)
BY0             equ     24
BY1             equ     158
LX              equ     BX0+6           ; the list
LY              equ     BY0+16
LROWS           equ     8
LRH             equ     12
; the module's memory (M_MEM, after mod_end)
O_LIST          equ     0               ; NE entries of ESZ
O_INFO          equ     O_LIST+NE*ESZ   ; NE x 2: type (0 a heading), folder
O_FLD           equ     O_INFO+NE*2     ; NF x 2: each folder's LSN (its dir)
O_END           equ     O_FLD+NF*2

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
                tst     daReply         ; one chosen in a folder: its folder
                beq     ds_cd           ;   stays the current one
                ldd     run_cd,pcr
                bne     ds_set
ds_cd           ldd     ocd,pcr
ds_set          jsr     SetCurDir
                jmp     RstrAppl

;----------------------------------------------------------------------
; scan: the list made: Applications' own programs first, then each folder
; in it under a heading (its name), each group sorted
;----------------------------------------------------------------------
scan            clr     nent,pcr
                clr     nfld,pcr
                ldd     #0              ; the system drive's top
                jsr     SetCurDir
                leax    s_apps,pcr
                stx     <r6
                jsr     FindFile
                lbcs    sc_x
                lbsr    in_fold
                lbcs    sc_x
                jsr     GetCurDir
                std     apcd,pcr
                clr     cfld,pcr        ; (0: Applications' own)
                lbsr    rd_fold         ; its programs, its folders noted
                clr     ifld,pcr
sc_f            lda     ifld,pcr        ; each folder: a heading, then its own
                cmpa    nfld,pcr
                bhs     sc_x
                inca
                sta     cfld,pcr
                ldd     apcd,pcr        ; (its name: from Applications again)
                jsr     SetCurDir
                lda     ifld,pcr
                lsla
                leax    mod_end+O_FLD,pcr
                ldd     a,x
                jsr     SetCurDir
                lbsr    heading
                lbsr    rd_fold
                inc     ifld,pcr
                bra     sc_f
sc_x            lda     nent,pcr
                sta     ui_lst+UL_CNT,pcr
                ldd     ocd,pcr
                jmp     SetCurDir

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
                rts

; rd_fold: the current folder's programs and accessories added, sorted;
; in Applications itself (cfld 0) its folders noted (their LSN and name)
rd_fold         lda     nent,pcr
                sta     gfirst,pcr
                jsr     Get1stDirEntry
rf_l            lbcs    rf_s
                cmpy    #0
                lbne    rf_s
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #APPLICATION
                beq     rf_p
                cmpa    #DESK_ACC
                beq     rf_p
                cmpa    #FOLDER
                bne     rf_n
                tst     cfld,pcr        ; a folder: noted (Applications' own)
                bne     rf_n
                lda     nfld,pcr
                cmpa    #NF
                bhs     rf_n
                lsla
                leax    mod_end+O_FLD,pcr
                leax    a,x
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                std     ,x
                inc     nfld,pcr
                bra     rf_n
rf_p            ldb     nent,pcr        ; a program: an entry (indented
                cmpb    #NE             ;   under a heading)
                bhs     rf_n
                lbsr    ent_at          ; X = its text, Y = its info
                sta     ,y              ; (the type)
                lda     cfld,pcr
                sta     1,y
                beq     rf_c
                ldd     #$2020
                std     ,x++
rf_c            ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
rf_cc           lda     ,y+
                cmpa    #$A0
                beq     rf_ce
                tsta
                beq     rf_ce
                sta     ,x+
                decb
                bne     rf_cc
rf_ce           clr     ,x
                inc     nent,pcr
rf_n            jsr     GetNxtDirEntry
                lbra    rf_l
rf_s            lbra    sort

; heading: the current folder's name (its entry, found from Applications
; by its LSN) as an entry with the folder mark (bit 7 of its first byte)
heading         ldb     nent,pcr
                cmpb    #NE
                lbhs    hd_x
                lbsr    ent_at
                clr     ,y              ; (type 0: a heading)
                lda     cfld,pcr
                sta     1,y
                pshs    x
                ldd     apcd,pcr        ; its name: Applications' entry with
                jsr     SetCurDir       ;   this LSN
                lda     ifld,pcr
                lsla
                leax    mod_end+O_FLD,pcr
                ldd     a,x
                std     want,pcr
                jsr     Get1stDirEntry
hd_l            bcs     hd_q
                cmpy    #0
                bne     hd_q
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     hd_n
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                cmpd    want,pcr
                beq     hd_got
hd_n            jsr     GetNxtDirEntry
                bra     hd_l
hd_got          puls    x
                ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
hd_c            lda     ,y+
                cmpa    #$A0
                beq     hd_e
                tsta
                beq     hd_e
                sta     ,x+
                decb
                bne     hd_c
hd_e            clr     ,x
                lbsr    ent_at0         ; the first byte marked
                lda     ,x
                ora     #$80
                sta     ,x
                inc     nent,pcr
                bra     hd_r
hd_q            puls    x
hd_r            ldd     want,pcr        ; back into the folder
                jsr     SetCurDir
                lda     nent,pcr        ; (the group starts after it)
                sta     gfirst,pcr
hd_x            rts

; ent_at: B = an entry -> X its text, Y its info (A kept)
ent_at          pshs    a
                pshs    b
                lda     #ESZ
                mul
                leax    mod_end+O_LIST,pcr
                leax    d,x
                puls    b
                clra
                lslb
                rola
                leay    mod_end+O_INFO,pcr
                leay    d,y
                puls    a,pc
; ent_at0: the newest entry's text (nent) -> X
ent_at0         ldb     nent,pcr
                bra     ent_at

; sort: the group gfirst .. nent-1 sorted by name (insertion; an
; indented one compares the same: both have the two spaces)
sort            lda     gfirst,pcr
                inca
                sta     si,pcr
so_i            lda     si,pcr
                cmpa    nent,pcr
                bhs     so_x
                sta     sj,pcr
so_j            lda     sj,pcr
                cmpa    gfirst,pcr
                bls     so_n
                deca
                tfr     a,b
                lbsr    ent_at          ; X = entry j-1
                pshs    x,y
                ldb     sj,pcr
                lbsr    ent_at          ; X = entry j
                tfr     x,u
                puls    x,y             ; (X = j-1)
                lbsr    cmpnm           ; j-1 > j: swapped
                bls     so_n
                lbsr    swap
                dec     sj,pcr
                bra     so_j
so_n            inc     si,pcr
                bra     so_i
so_x            rts
; cmpnm: X, U = two texts -> flags as X compared with U (unsigned)
cmpnm           pshs    x,u
cn_l            lda     ,x+
                cmpa    ,u+
                bne     cn_x
                tsta
                bne     cn_l
cn_x            puls    x,u,pc
; swap: entries sj-1 and sj (their texts and info)
swap            ldb     sj,pcr
                decb
                lbsr    ent_at
                pshs    x,y
                ldb     sj,pcr
                lbsr    ent_at          ; X, Y: entry j; 2,s / ,s: j-1
                ldu     ,s              ; the text, ESZ bytes
                ldb     #ESZ
sw_t            lda     ,x
                pshs    a
                lda     ,u
                sta     ,x+
                puls    a
                sta     ,u+
                decb
                bne     sw_t
                ldu     2,s             ; the info, 2 bytes
                ldd     ,y
                pshs    d
                ldd     ,u
                std     ,y
                puls    d
                std     ,u
                leas    4,s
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
                leax    mod_end+O_LIST,pcr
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
                lda     ,y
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
pc_f            lda     1,y             ; its folder: the current one after
                beq     pc_top          ;   (0: Applications: found anyway)
                deca
                lsla
                leax    mod_end+O_FLD,pcr
                ldd     a,x
                bra     pc_cd
pc_top          ldd     #0
pc_cd           std     run_cd,pcr
                lda     #OK
                sta     sysDBData
                jmp     RstrFrmDialogue

s_title         fcn     "Programs"
s_apps          fcn     "Applications"
s_pick          fcn     "Click twice to open."
s_none          fcn     "No programs found."
ocd             fdb     0
apcd            fdb     0
run_cd          fdb     0
want            fdb     0
nent            fcb     0
nfld            fcb     0
cfld            fcb     0
ifld            fcb     0
gfirst          fcb     0
si              fcb     0
sj              fcb     0
ui_rec          zmb     UR_SIZE
ui_lst          zmb     UL_SIZE

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
