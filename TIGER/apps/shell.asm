; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; shell.asm - TigerSHELL (2026-12-22): a console shell for TIGER, on the
; Amiga Shell's model (docs/TIGER-Design-Document.md, "TigerSHELL").
; Its window is the Console (include/conlib.inc, apps/conlib.asm).
;
; First stage: built-in commands in the current folder of the current
; drive; names with spaces in quotes; a program's name alone starts it;
; history (UP, DOWN) and TAB completion of names. Commands write only
; through the Console, so redirection comes later without changing them.
;
;   help, ?           the commands
;   dir               the files of the current folder
;   cd [name|..|/|FD1:]  change folder or drive (no name: where you are)
;   type name         show a text file (its first 2K)
;   copy from to      copy a file in this folder (DupFile)
;   rename old new    (ren)
;   delete name       (del)
;   makedir name      (md)
;   run name          start a program or desk accessory
;   devices           the devices
;   date              the date and time
;   echo text         write the text
;   cls, ver, exit
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "iolib.inc"
                include "displib.inc"
                include "devtab.inc"
                include "conlib.inc"

MB_H            equ     13

; a console call, U set first (the Kernal's calls may change U)
CNS             macro
                leau    con,pcr
                lbsr    cn_call
                fcb     \1
                endm
SH_LMAX         equ     60              ; the input line's characters
SH_HIST         equ     512             ; the history's bytes
SH_ARGS         equ     8
SH_TYPE         equ     2048            ; what "type" shows at most
SH_PATH         equ     80

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     sh_start
                fdb     ws_end-mod_end
mod_name        fcs     "TigerSHELL"

;----------------------------------------------------------------------
; Start
;----------------------------------------------------------------------
sh_start        jsr     UseSystemFont
                lda     #$C0            ; (both screens: menus and boxes put
                                        ;   back what was under them; DM_SCROLL
                                        ;   moves only the front one for now)
                sta     <dispBufferOn
                leax    ws_start,pcr    ; the workspace cleared
                ldd     #ws_clr_end-ws_start
shs_c           clr     ,x+
                subd    #1
                bne     shs_c
                jsr     TempHideMouse
                clra                    ; the screen white, the menu bar's line
                jsr     SetPattern
                clr     <r2L
                lda     scrHeight
                deca
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jsr     Rectangle
                lbsr    bar_on
                leau    con,pcr         ; the console: the screen under the
                lda     #MB_H+1         ;   menu bar, 64 columns (CN_MODE)
                sta     CN_TOP,u
                lda     #9
                sta     CN_LH,u
                leax    line,pcr
                stx     CN_LBUF,u
                lda     #SH_LMAX
                sta     CN_LMAX,u
                leax    hist,pcr
                stx     CN_HBUF,u
                ldd     #SH_HIST
                std     CN_HSIZE,u
                ldd     #0
                std     CN_OUTV,u
                lda     #6              ; scroll 6 rows at a time (fast)
                sta     CN_SCRL,u
                lda     #64             ; 64 columns, the rows that fit
                clrb
                CNS     CN_MODE
                lbsr    path_init       ; the current drive's name, its root
                leax    s_banner,pcr
                CNS     CN_PUTS
                leax    sh_key,pcr
                stx     keyVector
                lbsr    prompt
                jmp     MainLoop

; A / B -> A (A, B > 0)
div8            pshs    b
                clrb
dv_l            cmpa    ,s
                blo     dv_x
                suba    ,s
                incb
                bra     dv_l
dv_x            tfr     b,a
                puls    b,pc

;----------------------------------------------------------------------
; Menus
;----------------------------------------------------------------------
sh_menu         fcb     0,12
                fdb     0,60
                fcb     HORIZONTAL|2
                fdb     mt_tiger
                fcb     SUB_MENU
                fdb     m_tiger
                fdb     mt_shell
                fcb     SUB_MENU
                fdb     m_shell
m_tiger         fcb     12,23
                fdb     0,96
                fcb     VERTICAL|1
                fdb     mi_about
                fcb     MENU_ACTION
                fdb     act_about
m_shell         fcb     12,34
                fdb     16,60
                fcb     VERTICAL|2
                fdb     mi_clear
                fcb     MENU_ACTION
                fdb     act_clear
                fdb     mi_quit
                fcb     MENU_ACTION
                fdb     act_quit
mt_tiger        fcb     127,0
mt_shell        fcn     "shell"
mi_about        fcn     "About TigerSHELL"
mi_clear        fcn     "Clear"
mi_quit         fcn     "Quit"

act_about       jsr     GotoFirstMenu
                leax    s_about1,pcr
                stx     <r5
                leax    s_about2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jmp     DoDlgBox
act_clear       jsr     GotoFirstMenu
                leau    con,pcr
                CNS     CN_CLOSE
                CNS     CN_CLS
                lbra    prompt
act_quit        jsr     GotoFirstMenu
                jmp     EnterDeskTop
dlg_two         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,24,r5
                fcb     DBVARSTR,12,40,r6
                fcb     OK,2,72
                fcb     0

;----------------------------------------------------------------------
; Keys: into the input line; a finished line is run
;----------------------------------------------------------------------
sh_key          leau    con,pcr
                lda     keyData
                CNS     CN_KEY
                cmpa    #CNK_LINE
                beq     sk_line
                cmpa    #CNK_TAB
                lbeq    complete
                cmpa    #CNK_CANCEL
                lbeq    prompt
                rts
sk_line         lbsr    run_line
                lbra    prompt

prompt          leau    con,pcr
                leax    path,pcr
                CNS     CN_PUTS
                leax    s_gt,pcr
                CNS     CN_PUTS
                CNS     CN_EDIT
                rts

; the line at X: split into words (quotes keep spaces), then run
run_line        clr     argc,pcr
                leay    argv,pcr
rl_sk           lda     ,x
                beq     rl_go
                cmpa    #' '
                bne     rl_w
                leax    1,x
                bra     rl_sk
rl_w            lda     argc,pcr
                cmpa    #SH_ARGS
                bhs     rl_go
                inc     argc,pcr
                lda     ,x
                cmpa    #'"'
                beq     rl_q
                stx     ,y++
rl_wc           lda     ,x
                beq     rl_go
                cmpa    #' '
                beq     rl_we
                leax    1,x
                bra     rl_wc
rl_we           clr     ,x+
                bra     rl_sk
rl_q            leax    1,x             ; "a name with spaces"
                stx     ,y++
rl_qc           lda     ,x
                beq     rl_go
                cmpa    #'"'
                beq     rl_we
                leax    1,x
                bra     rl_qc
rl_go           tst     argc,pcr
                beq     rl_x
                leau    con,pcr
                leay    cmd_tab,pcr     ; the commands
rl_c            ldd     ,y
                beq     rl_prog
                leax    d,y             ; X = its name (offset from the entry)
                pshs    y
                ldy     argv,pcr
                lbsr    str_ieq
                puls    y
                beq     rl_run
                leay    4,y
                bra     rl_c
rl_run          ldd     2,y
                leax    d,y
                sts     sh_sp,pcr       ; (an error comes back to here's
                jmp     ,x              ;   caller: fail)
rl_prog         sts     sh_sp,pcr
                lbra    c_prog          ; a program's name?
rl_x            rts

; X, Y: 0-ended strings equal, letters in either case? (Z set if so)
str_ieq         lda     ,x+
                lbsr    upper
                pshs    a
                lda     ,y+
                lbsr    upper
                cmpa    ,s+
                bne     sie_x
                tsta
                bne     str_ieq
sie_x           rts
upper           cmpa    #'a'
                blo     up_x
                cmpa    #'z'
                bhi     up_x
                suba    #32
up_x            rts

; each: its name, its routine (offsets from the entry)
CMD             macro
                fdb     \1-*
                fdb     \2-*+2
                endm
cmd_tab         CMD     n_help,c_help
                CMD     n_q,c_help
                CMD     n_dir,c_dir
                CMD     n_cd,c_cd
                CMD     n_type,c_type
                CMD     n_copy,c_copy
                CMD     n_rename,c_rename
                CMD     n_ren,c_rename
                CMD     n_delete,c_delete
                CMD     n_del,c_delete
                CMD     n_makedir,c_makedir
                CMD     n_md,c_makedir
                CMD     n_run,c_run
                CMD     n_devices,c_devices
                CMD     n_date,c_date
                CMD     n_echo,c_echo
                CMD     n_cls,c_cls
                CMD     n_mode,c_mode
                CMD     n_ver,c_ver
                CMD     n_exit,c_exit
                CMD     n_quit,c_exit
                fdb     0
n_help          fcn     "HELP"
n_q             fcn     "?"
n_dir           fcn     "DIR"
n_cd            fcn     "CD"
n_type          fcn     "TYPE"
n_copy          fcn     "COPY"
n_rename        fcn     "RENAME"
n_ren           fcn     "REN"
n_delete        fcn     "DELETE"
n_del           fcn     "DEL"
n_makedir       fcn     "MAKEDIR"
n_md            fcn     "MD"
n_run           fcn     "RUN"
n_devices       fcn     "DEVICES"
n_date          fcn     "DATE"
n_echo          fcn     "ECHO"
n_cls           fcn     "CLS"
n_mode          fcn     "MODE"
n_ver           fcn     "VER"
n_exit          fcn     "EXIT"
n_quit          fcn     "QUIT"

; argument n (1-7) -> X, or "missing" said and the command left
arg1            lda     #1
argn            cmpa    argc,pcr
                bhs     an_miss
                lsla
                leax    argv,pcr
                ldx     a,x
                rts
an_miss         leax    s_missing,pcr
                CNS     CN_PUTS
                lds     sh_sp,pcr       ; out of the command
                rts

; carry set from a call: X = the error, said, and the command left
chk_err         bcc     ce_x
                bsr     err_x
                lds     sh_sp,pcr
ce_x            rts
err_x           pshs    x
                leax    s_err,pcr
                CNS     CN_PUTS
                ldd     ,s
                leax    err_tab,pcr
ee_l            tst     ,x
                beq     ee_num
                cmpb    ,x+
                beq     ee_txt
ee_s            tst     ,x+
                bne     ee_s
                bra     ee_l
ee_txt          CNS     CN_PUTS
                bra     ee_nl
ee_num          leax    s_errno,pcr
                CNS     CN_PUTS
                puls    d
                pshs    d
                clra
                CNS     CN_PUTN
ee_nl           CNS     CN_NL
                puls    x,pc
err_tab         fcb     FILE_NOT_FOUND
                fcn     "not found"
                fcb     NAME_EXISTS
                fcn     "that name is there already"
                fcb     STRUCT_MISMAT
                fcn     "not a folder"
                fcb     DEV_NOT_FOUND
                fcn     "no such device"
                fcb     FULL_DIRECTORY
                fcn     "the folder is full"
                fcb     INSUFF_SPACE
                fcn     "no room"
                fcb     DIR_NOT_EMPTY
                fcn     "the folder is not empty"
                fcb     WR_PR_ON
                fcn     "the disk is write-protected"
                fcb     NO_MEMORY
                fcn     "not enough memory"
                fcb     ACCESS_DENIED
                fcn     "not allowed"
                fcb     0

;----------------------------------------------------------------------
; The commands (U = the console)
;----------------------------------------------------------------------
c_help          leax    s_help,pcr
                CNS     CN_PUTS
                rts

c_cls           CNS     CN_CLS
                rts

; mode [columns [rows]]: the text mode (32, 40, 64 ...); no rows: as
; many as fit. More rows than fit 9 dots apart: 8 apart
c_mode          leau    con,pcr
                lda     argc,pcr
                cmpa    #2
                lblo    cmo_say
                lbsr    arg1
                lbsr    get_num
                lbcs    cmo_bad
                stb     t_len,pcr       ; (the columns)
                clr     t_last,pcr      ; the rows: 0 all
                lda     argc,pcr
                cmpa    #3
                lblo    cmo_lh
                lda     #2
                lbsr    argn
                lbsr    get_num
                lbcs    cmo_bad
                stb     t_last,pcr
cmo_lh          lda     CN_TOP,u        ; (the old top and row height, if
                ldb     CN_LH,u         ;   the columns do not fit)
                std     t_end,pcr
                lda     #9              ; rows 9 dots apart under the menu
                sta     CN_LH,u         ;   bar; 8 if they would not fit; the
                lda     #MB_H+1         ;   whole screen (the menu bar put
                sta     CN_TOP,u        ;   away) if not even then
                ldb     t_last,pcr
                beq     cmo_go
                lda     #9
                lbsr    cmo_fit
                bhs     cmo_go
                lda     #8
                sta     CN_LH,u
                ldb     t_last,pcr
                lbsr    cmo_fit
                bhs     cmo_go
                clr     CN_TOP,u
cmo_go          tst     CN_TOP,u        ; the whole screen: menus off, the
                bne     cmo_m           ;   bar's strip cleared (a narrower
                lda     <mouseOn        ;   window leaves its ends)
                anda    #~SET_MENUON
                sta     <mouseOn
                tst     sh_full,pcr
                bne     cmo_m
                jsr     TempHideMouse
                clra
                jsr     SetPattern
                clr     <r2L
                lda     #MB_H
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jsr     Rectangle
                leau    con,pcr
cmo_m           lda     t_len,pcr
                ldb     t_last,pcr
                CNS     CN_MODE
                lbcs    cmo_bk
                tst     CN_TOP,u        ; under the bar again: the bar back
                lbeq    cmo_say
                tst     sh_full,pcr
                lbeq    cmo_say
                clr     sh_full,pcr
                lbsr    bar_on
                leau    con,pcr
                lbra    cmo_say
cmo_bk          ldd     t_end,pcr       ; (no: the record as it was, the
                sta     CN_TOP,u        ;   menus as they were)
                stb     CN_LH,u
                tst     sh_full,pcr
                lbne    cmo_big
                lbsr    bar_on          ; (the bar drawn again, menus on)
                leau    con,pcr
                lbra    cmo_big
cmo_fit         mul                     ; A x B dots fit under the bar? (HS)
                pshs    d
                clra
                ldb     scrHeight
                subb    #MB_H+1
                cmpd    ,s++
                rts
cmo_say         tst     CN_TOP,u        ; (the whole screen: noted)
                bne     cmo_s1
                lda     #1
                sta     sh_full,pcr
cmo_s1          clra                    ; "40 x 19"
                ldb     CN_COLS,u
                CNS     CN_PUTN
                leax    s_by,pcr
                CNS     CN_PUTS
                clra
                ldb     CN_ROWS,u
                CNS     CN_PUTN
                CNS     CN_NL
                rts
cmo_big         leax    s_modebig,pcr
                CNS     CN_PUTS
                rts
cmo_bad         leax    s_modeuse,pcr
                CNS     CN_PUTS
                rts

; the menu bar: its line, its menus (on)
bar_on          lda     #1
                jsr     SetPattern
                lda     #MB_H-1
                sta     <r2L
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     scrWidth
                subd    #1
                std     <r4
                jsr     Rectangle
                leax    sh_menu,pcr
                stx     <r0
                clra
                jmp     DoMenu

; X = a number (0-255) in decimal -> B (carry: not one)
get_num         clrb
                tst     ,x
                beq     gn_no
gn_l            lda     ,x+
                beq     gn_x
                suba    #'0'
                blo     gn_no
                cmpa    #9
                bhi     gn_no
                pshs    a
                lda     #10
                mul
                tsta
                bne     gn_no1
                addb    ,s+
                bcs     gn_no
                bra     gn_l
gn_no1          leas    1,s
gn_no           orcc    #1
                rts
gn_x            andcc   #~1
                rts

c_ver           leax    s_banner,pcr
                CNS     CN_PUTS
                rts

c_exit          jmp     EnterDeskTop

c_echo          lda     #1
ce_l            cmpa    argc,pcr
                bhs     ce_nl
                pshs    a
                lsla
                leax    argv,pcr
                ldx     a,x
                CNS     CN_PUTS
                lda     #' '
                CNS     CN_PUTC
                puls    a
                inca
                bra     ce_l
ce_nl           CNS     CN_NL
                rts

c_date          lda     year            ; YYYY-MM-DD HH:MM
                ldx     #2000
                cmpa    #80
                blo     cd_y
                ldx     #1900
cd_y            tfr     x,d
                addb    year
                adca    #0
                CNS     CN_PUTN
                lda     #'-'
                CNS     CN_PUTC
                lda     month
                bsr     put2
                lda     #'-'
                CNS     CN_PUTC
                lda     day
                bsr     put2
                lda     #' '
                CNS     CN_PUTC
                lda     hour
                bsr     put2
                lda     #':'
                CNS     CN_PUTC
                lda     minutes
                bsr     put2
                CNS     CN_NL
                rts
; A (0-99) as two digits
put2            ldb     #'0'
p2_l            cmpa    #10
                blo     p2_x
                suba    #10
                incb
                bra     p2_l
p2_x            pshs    a
                tfr     b,a
                CNS     CN_PUTC
                puls    a
                adda    #'0'
                CNS     CN_PUTC
                rts

; dir: name, kind, size in sectors
c_dir           clr     cnt,pcr
                clr     cnt+1,pcr
                jsr     Get1stDirEntry
cdi_l           lbsr    chk_err
                cmpy    #$FF
                beq     cdi_end
                lbsr    ent_name        ; X = the name
                CNS     CN_PUTS
                lda     #17
                CNS     CN_TAB
                lda     dirEntryBuf+OFF_GFILE_TYPE
                lbsr    type_name
                CNS     CN_PUTS
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     cdi_n
                lda     #27
                CNS     CN_TAB
                ldd     dirEntryBuf+OFF_SIZE
                CNS     CN_PUTN
cdi_n           CNS     CN_NL
                ldd     cnt,pcr
                addd    #1
                std     cnt,pcr
                jsr     GetNxtDirEntry
                bra     cdi_l
cdi_end         ldd     cnt,pcr
                CNS     CN_PUTN
                leax    s_files,pcr
                CNS     CN_PUTS
                rts

; the name in dirEntryBuf -> X (0-ended, in nbuf)
ent_name        ldx     #dirEntryBuf+OFF_FNAME
                leay    nbuf,pcr
                ldb     #16
en_l            lda     ,x+
                beq     en_e
                cmpa    #$A0
                beq     en_e
                sta     ,y+
                decb
                bne     en_l
en_e            clr     ,y
                leax    nbuf,pcr
                rts

; A = a GEOS file type -> X = its word
type_name       leax    tn_tab,pcr
tn_l            ldb     ,x+
                cmpa    -1,x
                beq     tn_x
                cmpb    #$FF
                beq     tn_x
tn_s            tst     ,x+
                bne     tn_s
                bra     tn_l
tn_x            rts
tn_tab          fcb     FOLDER
                fcn     "<folder>"
                fcb     NOT_GEOS
                fcn     "file"
                fcb     APPLICATION
                fcn     "program"
                fcb     DESK_ACC
                fcn     "accessory"
                fcb     SYSTEM
                fcn     "system"
                fcb     APPL_DATA
                fcn     "document"
                fcb     DATA
                fcn     "data"
                fcb     FONT
                fcn     "font"
                fcb     PRINTER
                fcn     "printer"
                fcb     INPUT_DEVICE
                fcn     "input"
                fcb     AUTO_EXEC
                fcn     "autostart"
                fcb     $FF
                fcn     "GEOS file"

; cd
c_cd            lda     argc,pcr
                cmpa    #2
                bhs     ccd_a
                leax    path,pcr        ; where you are
                CNS     CN_PUTS
                CNS     CN_NL
                rts
ccd_a           lbsr    arg1
ccd_part        lda     ,x              ; a path: its parts one at a time
                beq     ccd_x
                cmpa    #'/'
                bne     ccd_dev
                leax    1,x             ; "/" first: the root
                pshs    x
                ldd     #0
                jsr     SetCurDir
                lbsr    chk_err
                lbsr    path_root
                puls    x
                bra     ccd_part
ccd_dev         tfr     x,y             ; "FD1:" first: that drive
ccd_d1          lda     ,y+
                beq     ccd_name
                cmpa    #'/'
                beq     ccd_name
                cmpa    #':'
                bne     ccd_d1
                pshs    y
                lbsr    drive_to        ; X = the name ("FD1:" ...)
                puls    x
                bra     ccd_part
ccd_name        leay    cbuf,pcr        ; one name, to the next "/"
ccd_n1          lda     ,x
                beq     ccd_n2
                cmpa    #'/'
                beq     ccd_n2
                sta     ,y+
                leax    1,x
                bra     ccd_n1
ccd_n2          clr     ,y
                tst     ,x
                beq     ccd_n3
                leax    1,x
ccd_n3          pshs    x
                leax    cbuf,pcr        ; (not nbuf: find_ent fills that)
                lbsr    cd_one
                puls    x
                bra     ccd_part
ccd_x           rts

; X = one folder's name (or ".."): gone into
cd_one          lda     ,x
                cmpa    #'.'
                bne     co_n
                lda     1,x
                cmpa    #'.'
                bne     co_n
                ldd     #$FFFF          ; the parent
                jsr     SetCurDir
                lbsr    chk_err
                lbra    path_up
co_n            pshs    x
                lbsr    find_ent        ; in this folder, by walking it
                lbsr    chk_err
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     co_f
                ldx     #STRUCT_MISMAT
                orcc    #1
                lbsr    chk_err
co_f            lda     dirEntryBuf+OFF_DE_TR_SC  ; its descriptor's LSN
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                lbsr    chk_err
                puls    x
                lbra    path_add


; X = a name: dirEntryBuf its entry (carry: not found)
find_ent        stx     fe_name,pcr
                jsr     Get1stDirEntry
fe_l            bcs     fe_x
                cmpy    #$FF
                beq     fe_no
                lbsr    ent_name
                ldy     fe_name,pcr
                lbsr    str_ieq
                beq     fe_ok
                jsr     GetNxtDirEntry
                bra     fe_l
fe_no           ldx     #FILE_NOT_FOUND
                orcc    #1
fe_x            rts
fe_ok           andcc   #~1
                rts

; type
c_type          lbsr    arg1
                stx     <r6
                jsr     FindFile
                lbsr    chk_err
                leax    tbuf,pcr        ; cleared: the text ends at a 0
                ldd     #SH_TYPE+1
ct_c            clr     ,x+
                subd    #1
                bne     ct_c
                leax    tbuf,pcr
                stx     <r7
                ldd     #SH_TYPE
                std     <r2
                jsr     ReadFile
                lbsr    chk_err
                leax    tbuf,pcr
                clr     t_last,pcr
ct_l            lda     ,x+
                beq     ct_end
                cmpa    #10             ; LF after CR: one new line
                bne     ct_1
                ldb     t_last,pcr
                sta     t_last,pcr
                cmpb    #CR
                beq     ct_l
                lda     #CR
ct_1            sta     t_last,pcr
                cmpa    #CR
                beq     ct_p
                cmpa    #9
                beq     ct_p
                cmpa    #' '
                blo     ct_dot
                cmpa    #126
                bls     ct_p
ct_dot          lda     #'.'
ct_p            CNS     CN_PUTC
                bra     ct_l
ct_end          CNS     CN_NL
                rts

c_copy          lbsr    arg1
                stx     <r6
                lda     #2
                lbsr    argn
                stx     <r7
                jsr     DupFile
                lbsr    chk_err
                lbra    say_done

c_rename        lbsr    arg1
                stx     <r6
                lda     #2
                lbsr    argn
                stx     <r0
                jsr     RenameFile
                lbsr    chk_err
                lbra    say_done

c_delete        lbsr    arg1
                stx     <r0
                jsr     DeleteFile
                lbsr    chk_err
                lbra    say_done

c_makedir       lbsr    arg1
                stx     <r0
                jsr     MakeDir
                lbsr    chk_err
say_done        leax    s_done,pcr
                CNS     CN_PUTS
                rts

; run a program: GetFile (a program takes over; an accessory comes back)
c_run           lbsr    arg1
                bra     cr_go
c_prog          ldx     argv,pcr        ; a word that is not a command: a
cr_go           pshs    x               ;   program's name?
                lbsr    find_ent
                bcs     cp_unk
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #APPLICATION
                beq     cp_go
                cmpa    #DESK_ACC
                beq     cp_go
                cmpa    #AUTO_EXEC
                beq     cp_go
cp_unk          puls    x
                leax    s_unknown,pcr
                CNS     CN_PUTS
                ldx     argv,pcr
                CNS     CN_PUTS
                CNS     CN_NL
                rts
cp_go           leax    s_start,pcr
                CNS     CN_PUTS
                lbsr    ent_name        ; (the name as the disk has it)
                CNS     CN_PUTS
                CNS     CN_NL
                CNS     CN_CLOSE
                stx     <r6
                leas    2,s
                jsr     GetFile         ; (an accessory comes back)
                leau    con,pcr
                lbsr    chk_err
                rts

; devices: the device table
c_devices       clra
cdv_l           pshs    a
                IO      IO_DEVLIST
                bcs     cdv_x
                sta     ,s              ; (the next one)
                pshs    x
                leax    DE_SNAME,x
                CNS     CN_PUTS
                lda     #':'
                CNS     CN_PUTC
                lda     #8
                CNS     CN_TAB
                ldx     ,s
                lda     DE_KIND,x
                leax    dk_tab,pcr
cdv_k           deca
                beq     cdv_kp
cdv_ks          tst     ,x+
                bne     cdv_ks
                tst     ,x
                bne     cdv_k
cdv_kp          CNS     CN_PUTS
                puls    x
                lda     DE_LTR,x        ; the old letter
                beq     cdv_n
                pshs    a
                lda     #18
                CNS     CN_TAB
                puls    a
                CNS     CN_PUTC
                lda     #':'
                CNS     CN_PUTC
cdv_n           CNS     CN_NL
                puls    a
                inca
                bra     cdv_l
cdv_x           puls    a,pc
dk_tab          fcn     "disk"
                fcn     "character"
                fcn     "sound"
                fcn     "video"
                fcn     "input"
                fcb     0

;----------------------------------------------------------------------
; The path shown in the prompt: "FD0:/USER/Letters"
;----------------------------------------------------------------------
; the current drive's name (from the device table), its root
path_init       clra
pi_l            pshs    a
                IO      IO_DEVLIST
                bcs     pi_none
                sta     ,s
                lda     DE_KIND,x
                cmpa    #DK_DISK
                bne     pi_n
                lda     DE_UNIT,x
                cmpa    curDrive
                beq     pi_got
pi_n            puls    a
                inca
                bra     pi_l
pi_none         leax    s_drv0,pcr      ; (no device table: "A")
                bra     pi_set
pi_got          leax    DE_SNAME,x
pi_set          leas    1,s
                leay    drive,pcr
pi_c            lda     ,x+
                sta     ,y+
                bne     pi_c
                ldd     #0
                jsr     SetCurDir
; the path: the drive's name, ":/"
path_root       leax    drive,pcr
                leay    path,pcr
pr_c            lda     ,x+
                beq     pr_e
                sta     ,y+
                bra     pr_c
pr_e            lda     #':'
                sta     ,y+
                lda     #'/'
                sta     ,y+
                clr     ,y
                rts
; X = a folder's name, added
path_add        leay    path,pcr
pa_e            tst     ,y+
                bne     pa_e
                leay    -1,y
                lda     -1,y
                cmpa    #'/'
                beq     pa_c
                lda     #'/'
                sta     ,y+
pa_c            tfr     y,d             ; (room: SH_PATH)
                pshs    x
                leax    path+SH_PATH-2,pcr
                pshs    x
                cmpd    ,s++
                puls    x
                bhs     pa_x
                lda     ,x+
                beq     pa_x
                sta     ,y+
                bra     pa_c
pa_x            clr     ,y
                rts
; the last folder taken off
path_up         leay    path,pcr
pu_e            tst     ,y+
                bne     pu_e
                leay    -2,y            ; the last character
pu_b            lda     ,y
                cmpa    #'/'
                beq     pu_s
                leay    -1,y
                bra     pu_b
pu_s            lda     -1,y            ; ":/" stays
                cmpa    #':'
                bne     pu_c
                leay    1,y
pu_c            clr     ,y
                rts

; X = "FD1:" (up to the ':'): that drive, its root
drive_to        leay    nbuf,pcr
dt_c            lda     ,x+
                sta     ,y+
                cmpa    #':'
                bne     dt_c
                clr     -1,y
                leax    nbuf,pcr
                clrb
                IO      IO_DEVFIND
                lbsr    chk_err
                lda     DE_KIND,x
                cmpa    #DK_DISK
                beq     dt_d
                ldx     #DEV_NOT_FOUND
                orcc    #1
                lbsr    chk_err
dt_d            pshs    x
                lda     DE_UNIT,x
                jsr     SetDevice
                lbsr    chk_err
                jsr     OpenDisk
                lbsr    chk_err
                ldd     #0
                jsr     SetCurDir
                puls    x
                leax    DE_SNAME,x
                leay    drive,pcr
dt_n            lda     ,x+
                sta     ,y+
                bne     dt_n
                lbra    path_root

;----------------------------------------------------------------------
; TAB: the word before the cursor completed from this folder's names
;----------------------------------------------------------------------
complete        leau    con,pcr
                ldx     CN_LBUF,u       ; the word's start: after the last
                ldb     CN_LPOS,u       ;   space or quote before the cursor
                abx
                stx     t_end,pcr
cm_b            cmpx    CN_LBUF,u
                beq     cm_w
                lda     -1,x
                cmpa    #' '
                beq     cm_w
                cmpa    #'"'
                beq     cm_w
                leax    -1,x
                bra     cm_b
cm_w            stx     t_word,pcr
                tfr     x,d             ; its length
                pshs    d
                ldd     t_end,pcr
                subd    ,s++
                stb     t_len,pcr
                jsr     Get1stDirEntry
cm_l            bcs     cm_x
                cmpy    #$FF
                beq     cm_x
                lbsr    ent_name        ; X = a name: does it start so?
                ldy     t_word,pcr
                ldb     t_len,pcr
cm_c            tstb
                beq     cm_hit
                lda     ,x+
                lbsr    upper
                pshs    a
                lda     ,y+
                lbsr    upper
                cmpa    ,s+
                bne     cm_n
                decb
                bra     cm_c
cm_n            jsr     GetNxtDirEntry
                bra     cm_l
cm_hit          leau    con,pcr         ; the rest of the name typed in
                CNS     CN_INSERT
cm_x            rts

;----------------------------------------------------------------------
; Text
;----------------------------------------------------------------------
s_banner        fcc     "TigerSHELL 0.1, Color Computer"
                fcb     CR
                fcc     "Type HELP for the commands."
                fcb     CR,0
s_gt            fcn     "> "
s_drv0          fcn     "A"
s_err           fcn     "Error: "
s_errno         fcn     "number "
s_missing       fcb     CR
                fcn     "A name is missing (see HELP)."
s_unknown       fcn     "Not a command or program: "
s_start         fcn     "Starting "
s_done          fcb     CR
                fcn     "Done."
s_by            fcn     " x "
s_modebig       fcc     "Error: too many columns."
                fcb     CR,0
s_modeuse       fcc     "MODE 32, 40 or 64 [rows]"
                fcb     CR,0
s_files         fcc     " entries"
                fcb     CR,0
s_about1        fcn     "TigerSHELL 0.1"
s_about2        fcn     "A console for TIGER."
s_help          fcc     "DIR           list this folder"
                fcb     CR
                fcc     "CD name       change folder"
                fcb     CR
                fcc     "  .. up, / top, FD1: a drive"
                fcb     CR
                fcc     "TYPE name     show a text file"
                fcb     CR
                fcc     "COPY from to  copy a file"
                fcb     CR
                fcc     "REN old new   rename (RENAME)"
                fcb     CR
                fcc     "DEL name      delete (DELETE)"
                fcb     CR
                fcc     "MD name       make a folder"
                fcb     CR
                fcc     "RUN name      start a program"
                fcb     CR
                fcc     "  (or just type its name)"
                fcb     CR
                fcc     "MODE 32, 40 or 64 [rows]"
                fcb     CR
                fcc     "  (24 rows: the whole screen)"
                fcb     CR
                fcc     "DEVICES DATE ECHO CLS VER EXIT"
                fcb     CR
                fcb     34
                fcc     "Names with spaces"
                fcb     34
                fcc     " in quotes."
                fcb     CR
                fcc     "TAB completes, UP/DOWN recall."
                fcb     CR,0

                include "conlib.asm"
                include "tiger4.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace
;----------------------------------------------------------------------
ws_start        equ     mod_end
con             equ     ws_start        ; the console's record
argc            equ     con+CN_SIZE
argv            equ     argc+1          ; SH_ARGS words
cnt             equ     argv+SH_ARGS*2  ; 2
t_last          equ     cnt+2
t_end           equ     t_last+1        ; 2
t_word          equ     t_end+2         ; 2
t_len           equ     t_word+2
fe_name         equ     t_len+1         ; 2
sh_sp           equ     fe_name+2       ; 2: S for leaving a command
drive           equ     sh_sp+2         ; 8: the drive's name
path            equ     drive+8         ; SH_PATH
nbuf            equ     path+SH_PATH    ; 32: a directory entry's name
cbuf            equ     nbuf+32         ; 32: a name being looked for
sh_full         equ     cbuf+32         ; the whole screen (no menu bar)
ws_clr_end      equ     sh_full+1
line            equ     ws_clr_end      ; SH_LMAX + 1
hist            equ     line+SH_LMAX+2  ; SH_HIST
tbuf            equ     hist+SH_HIST    ; SH_TYPE + 1
ws_end          equ     tbuf+SH_TYPE+2
