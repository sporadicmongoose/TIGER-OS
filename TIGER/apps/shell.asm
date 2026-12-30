; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; shell.asm - TigerSHELL (2026-12-22; 2026-12-28: a shell on Unix's
; model): docs/tigershell.md. Built twice, whole and in banks
; (apps/shstart.asm). Its window is the Console (include/conlib.inc,
; apps/conlib.asm).
;
; A line: commands joined by | ; && and ||, each with < > and >>; words in
; "..." or '...'; $NAME, $1 to $9, $# and $?; ~; * and ?; # a remark.
;
; In the shell itself: cd pwd echo set unset sh exit clear mode true false.
; Every other command is a small file in a folder "Commands", read when it
; is typed (include/shellcmd.inc), into one place (trans): the shell stays
; small however many there are. A name that is none of these: a program of
; the current folder is started, a text file is run as a script.
;
; What the 64K holds (docs/linear-memory.md, the 24-bit rule): pipes and
; files are never whole in memory. A file is read a sector at a time; what
; goes into a pipe or to a file is in a store (shio.inc): its first ST_BASE
; bytes here, the rest in 24-bit memory (VMAllocW).
;
; The routines whose addresses the Kernal keeps: sh_key (keyVector),
; act_about, act_full, act_clear, act_quit (the menus); out_vec (the Console's).
; The variables are in one block at the end (ws_start).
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
                include "scroll.inc"
                include "conlib.inc"
                include "shellcmd.inc"
                include "aksyms.inc"    ; (mm_alloc, mm_rel)

MB_H            equ     13
KEY_FULL        equ     $8D             ; (as in winlib.inc)

; a console call, U set first (the Kernal's calls may change U)
CNS             macro
                leau    con,pcr
                lbsr    cn_call
                fcb     \1
                endm
SH_LMAX         equ     60              ; the input line's characters
SH_HIST         equ     192             ; the history's bytes
SH_ARGS         equ     24
SH_ABUF         equ     256             ; the arguments' text
SH_XL           equ     96             ; a script's line
SH_PATH         equ     80
SH_VARS         equ     192             ; NAME=value, one after another
TA_MAX          equ     16              ; keys typed while a command runs
SH_SARG         equ     64              ; a script's arguments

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
                clr     CN_TMP,u        ; the window's text kept, to draw it
                lbsr    cn_rows         ;   again where the Display Manager
                addb    #3              ;   has no room (docs/console.md):
                lsrb                    ;   64 to a row, four rows a page (a
                lsrb                    ;   screen of 225 lines takes 6)
                stb     sh_sbp,pcr
                pshs    u
                jsr     mm_alloc
                puls    u
                bcs     shs_ns
                stx     CN_SBUF,u
shs_ns
                lda     #6              ; scroll 6 rows at a time (fast)
                sta     CN_SCRL,u
                lda     #64             ; 64 columns, the rows that fit
                clrb
                CNS     CN_MODE
                lda     #$FF            ; (the stores: no memory yet)
                sta     sto_a+S_H,pcr
                sta     sto_b+S_H,pcr
                leax    s_home,pcr
                lbsr    var_set
                lda     curDrive
                sta     st_drv,pcr
                leax    sto_a,pcr
                stx     sin,pcr
                leax    sto_b,pcr
                stx     sout,pcr
                inc     sh_a,pcr        ; (sh's own name is not $0)
                lbsr    path_init       ; the current drive's name, its root
                leax    s_banner,pcr
                CNS     CN_PUTS
                leax    sh_key,pcr
                stx     keyVector
                lbsr    prompt
                jmp     MainLoop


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
m_shell         fcb     12,45
                fdb     16,84
                fcb     VERTICAL|3
                fdb     mi_full
                fcb     MENU_ACTION
                fdb     act_full
                fdb     mi_clear
                fcb     MENU_ACTION
                fdb     act_clear
                fdb     mi_quit
                fcb     MENU_ACTION
                fdb     act_quit
mt_tiger        fcb     127,0
mt_shell        fcn     "shell"
mi_about        fcn     "About TigerSHELL"
mi_full         fcn     "Full Screen"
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
act_full        jsr     GotoFirstMenu
                lbra    full
act_clear       jsr     GotoFirstMenu
                leau    con,pcr
                CNS     CN_CLOSE
                CNS     CN_CLS
                lbra    prompt
act_quit        jsr     GotoFirstMenu
desk            bsr     let_go
                jmp     EnterDeskTop
; the borrowed pages back
let_go          leau    con,pcr
                ldx     CN_SBUF,u
                beq     lg_x
                ldd     #0
                std     CN_SBUF,u
                ldb     sh_sbp,pcr
                jmp     mm_rel
lg_x            rts
; (2026-12-29) memory is short: first the Display Manager's 16 pages, idle in
; the pool on a stock machine (read again when something scrolls); then the
; window's text, which is only there for when that finds no room. Carry set:
; there was nothing to give. A, U kept
give_txt        pshs    a,u
                lda     td_desc         ; ($FF: not loaded; $E0 up: in extended
                cmpa    #$E0            ;   memory)
                bhs     gt_1
                jsr     td_evict        ; (it says "yes" with nothing to give, so
                bcc     gt_x            ;   it is asked only if it is there)
gt_1            leau    con,pcr
                ldx     CN_SBUF,u
                beq     gt_no
                lda     CN_VIEW+SCRL_FLAGS,u ; without it the Display Manager is
                anda    #$FF-SCRLF_NODM ;   asked again
                sta     CN_VIEW+SCRL_FLAGS,u
                bsr     let_go
                andcc   #$FE
gt_x            puls    a,u,pc
gt_no           orcc    #1
                puls    a,u,pc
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
                cmpa    #KEY_FULL
                beq     full
                leax    kmap,pcr        ; what the keyboard lacks
sk_m            ldb     ,x++
                beq     sk_mx
                cmpa    -2,x
                bne     sk_m
                lda     -1,x
sk_mx
                CNS     CN_KEY
                cmpa    #CNK_LINE
                beq     sk_line
                cmpa    #CNK_TAB
                lbeq    complete
                cmpa    #CNK_CANCEL
                lbeq    prompt
                bra     sk_nx
sk_line         clr     brk,pcr
                lbsr    exec_line
sk_sc           tst     sc_on,pcr       ; a script to run (sh)?
                beq     sk_x
                tst     brk,pcr
                bne     sk_end
                lbsr    sc_line         ; its next line
                bcs     sk_end
                leax    xline,pcr
                lbsr    exec_line
                bra     sk_sc
sk_end          clr     sc_on,pcr
sk_x            lbsr    prompt
sk_nx
                lda     ta_n,pcr        ; what was typed meanwhile
                beq     sk_r
                leax    ta_b,pcr
                lda     ,x
                pshs    a
                dec     ta_n,pcr
                ldb     #TA_MAX-1
sk_ta           lda     1,x
                sta     ,x+
                decb
                bne     sk_ta
                puls    a
                sta     keyData
                lbra    sh_key
sk_r            rts

; CTRL+ENTER, CLEAR+ENTER, or the menu (2026-12-30): the whole screen, or
; under the menu bar again; the text and the line being typed stay
full            leau    con,pcr
                tst     sh_full,pcr
                lbne    fw_back
                lda     scrHeight       ; the rows, 8 dots each, and the pages
                lsra                    ;   their text takes
                lsra
                lsra
                sta     t_last,pcr
                ldb     CN_COLS,u
                mul
                addd    #255
                cmpa    sh_sbp,pcr
                bls     fw_go
                ldx     CN_SBUF,u
                beq     fw_go
                pshs    a,u
                tfr     a,b
                jsr     mm_alloc
                puls    a,u
                bcs     fw_few
                pshs    a,x             ; the text into the larger one
                ldy     CN_SBUF,u
                lda     sh_sbp,pcr
                clrb
                pshs    d
fw_c            ldd     ,y++
                std     ,x++
                ldd     ,s
                subd    #2
                std     ,s
                bne     fw_c
                leas    2,s
                lbsr    let_go
                puls    a,x
                leau    con,pcr
                stx     CN_SBUF,u
                sta     sh_sbp,pcr
                bra     fw_go
fw_few          lda     sh_sbp,pcr      ; no room: the rows that it holds
                clrb
                pshs    d
                clr     t_last,pcr
fw_n            clra
                ldb     CN_COLS,u
                pshs    d
                ldd     2,s
                subd    ,s++
                std     ,s
                blo     fw_nx
                inc     t_last,pcr
                bra     fw_n
fw_nx           leas    2,s
fw_go           inc     sh_full,pcr
                lbsr    bar_off
                clra
                ldb     t_last,pcr
                ldx     #8
                bra     fw_fit
fw_back         clr     sh_full,pcr
                ldd     #(MB_H+1)*256
                ldx     #9
fw_fit          CNS     CN_FIT
                pshs    cc
                tst     sh_full,pcr
                bne     fw_1
                lbsr    bar_on
fw_1            puls    cc
                bcc     fw_x
                ldx     CN_LBUF+con,pcr ; no text was kept: a new prompt, and
                leay    xline,pcr       ;   what had been typed
fw_t            lda     ,x+
                sta     ,y+
                bne     fw_t
                lbsr    prompt
                leax    xline,pcr
                CNS     CN_SETLINE
fw_x            rts

kmap            fcb     $80+'/','|'     ; CLEAR+/ (! is a pipe too)
                fcb     $80+'.','~'     ; CLEAR+.
                fcb     $80+'-','_'     ; CLEAR+-
                fcb     0
prompt          leau    con,pcr
                leax    path,pcr
                CNS     CN_PUTS
                leax    s_gt,pcr
                CNS     CN_PUTS
                CNS     CN_EDIT
                rts

;----------------------------------------------------------------------
; exec_line: X = a line: its commands, one after another
;----------------------------------------------------------------------
exec_line       sts     xl_sp,pcr
                stx     lp,pcr
                clr     pin,pcr         ; no pipe to read
                clr     skip,pcr
xl_l            sts     sh_sp,pcr       ; (a fault in the line itself: fail
                lbsr    xl_one          ;   comes back here, too)
                lbsr    xl_end
                tst     brk,pcr         ; BREAK: all of it
                bne     xl_br
                tst     bad,pcr         ; a line that can't be read
                bne     xl_x
                lda     op,pcr
                beq     xl_x
                clr     skip,pcr
                cmpa    #'A'            ; &&: only after 0
                bne     xl_o
                tst     stat,pcr
                beq     xl_l
                inc     skip,pcr
                bra     xl_l
xl_o            cmpa    #'O'            ; ||: only after a fault
                bne     xl_l
                tst     stat,pcr
                bne     xl_l
                inc     skip,pcr
                bra     xl_l
xl_br           leax    s_break,pcr
                CNS     CN_PUTS
                lda     #130
                sta     stat,pcr
xl_x            leau    sto_a,pcr
                lbsr    st_free
                leau    sto_b,pcr
                lbra    st_free

; one command: read, its < > and |, run
xl_one          clr     op,pcr
                inc     bad,pcr         ; (until it is read)
                lbsr    parse
                clr     bad,pcr
                tst     skip,pcr
                beq     xo_go
                clr     pout,pcr
                rts
xo_go           ldx     #0
                stx     con+CN_OUTV,pcr
                lda     op,pcr          ; into a pipe or a file: a store
                suba    #'|'
                beq     xo_st
                ldd     outn,pcr
                beq     xo_in
xo_st           inc     pout,pcr
                ldu     sout,pcr
                lbsr    st_free         ; (empty)
                clr     ocol,pcr
                tst     outa,pcr        ; >>: what is there first
                beq     xo_v
                ldx     outn,pcr
                beq     xo_v
                lbsr    f_open
                bcs     xo_v            ; (no such file: a new one)
xo_ap           lbsr    f_getc
                bcs     xo_v
                lbsr    st_put
                bra     xo_ap
xo_v            leax    out_vec,pcr
                stx     con+CN_OUTV,pcr
xo_in           ldx     inn,pcr         ; <
                beq     xo_run
                lbsr    f_open
                lbsr    chk_err
xo_run          lda     argc,pcr
                beq     xo_x
                clr     stat,pcr
                lbra    run_cmd
xo_x            rts

; after it: the output saved, or the next one's input
xl_end          sts     sh_sp,pcr       ; (2026-12-29: no room for the output's
                lbsr    back            ;   last piece: fail returns from here.
                                        ;   run_cmd's place was gone: a crash)
                ldx     #0
                stx     con+CN_OUTV,pcr
                clr     f_on,pcr
                tst     pin,pcr         ; what it read is done with
                beq     xe_1
                ldu     sin,pcr
                lbsr    st_free
                clr     pin,pcr
xe_1            tst     pout,pcr
                beq     xe_x
                clr     pout,pcr
                tst     brk,pcr
                bne     xe_x
                ldu     sout,pcr
                lbsr    st_rew
                ldd     outn,pcr
                beq     xe_p
                sts     sh_sp,pcr
                bsr     xe_s
                lbra    back
xe_s            lbra    st_save
xe_p            ldd     sin,pcr         ; a pipe: the two change places
                ldx     sout,pcr
                std     sout,pcr
                stx     sin,pcr
                inc     pin,pcr
xe_x            rts

; the Console's CN_OUTV: A = a character, every register kept
out_vec         pshs    d,x,y,u
                cmpa    #13
                beq     ov_nl
                inc     ocol,pcr
                bra     ov_1
ov_nl           clr     ocol,pcr
ov_1            ldu     sout,pcr
                lbsr    st_put
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; parse: the command at lp: argv, argc, inn, outn, outa, op
;----------------------------------------------------------------------
parse           clr     argc,pcr
                ldd     #0
                std     inn,pcr
                std     outn,pcr
                sta     outa,pcr
                leay    abuf,pcr
                sty     ap,pcr
pa_l            ldx     lp,pcr
pa_sk           lda     ,x+
                cmpa    #' '
                beq     pa_sk
                stx     lp,pcr
                tsta
                beq     pa_end
                cmpa    #'#'
                beq     pa_end
                cmpa    #';'
                beq     pa_op
                cmpa    #'|'
                beq     pa_bar
                cmpa    #'!'            ; (OS-9's: the keyboard has it)
                beq     pa_bar1
                cmpa    #'&'
                beq     pa_and
                cmpa    #'>'
                beq     pa_gt
                cmpa    #'<'
                beq     pa_lt
                leax    -1,x
                stx     lp,pcr
                lda     argc,pcr
                cmpa    #SH_ARGS
                lbhs    pa_long
                lbsr    word            ; X = it, B: * or ? in it
                lbsr    add_arg
                tstb
                beq     pa_l
                lbsr    glob
                bra     pa_l
pa_end          clra
pa_op           sta     op,pcr
                rts
pa_bar1         lda     #'|'
pa_bar          ldb     ,x
                cmpb    #'|'
                bne     pa_op
                lda     #'O'
                bra     pa_2
pa_and          ldb     ,x
                cmpb    #'&'
                bne     pa_syn
                lda     #'A'
pa_2            leax    1,x
                stx     lp,pcr
                bra     pa_op
pa_gt           ldb     ,x
                cmpb    #'>'
                bne     pa_g1
                inc     outa,pcr
                leax    1,x
                stx     lp,pcr
pa_g1           bsr     pa_name
                stx     outn,pcr
                lbra    pa_l
pa_lt           bsr     pa_name
                stx     inn,pcr
                lbra    pa_l
pa_name         ldx     lp,pcr
pn_sk           lda     ,x+
                cmpa    #' '
                beq     pn_sk
                leax    -1,x
                stx     lp,pcr
                bsr     word
                tst     ,x
                bne     pn_x
pa_syn          leax    s_syn,pcr
                lbra    fail
pn_x            rts
pa_long         leax    s_long,pcr
                lbra    fail
; X = a string: an argument
add_arg         pshs    b,x
                lda     argc,pcr
                cmpa    #SH_ARGS
                bhs     pa_long
                inc     argc,pcr
                lsla
                leay    argv,pcr
                stx     a,y
                puls    b,x,pc

; word: the one at lp into abuf (quotes off, $ and ~ put in) -> X, B = 1
; if it has a * or ? of its own
word            ldx     lp,pcr
                ldy     ap,pcr
                pshs    y
                clr     wq,pcr
                clr     wg,pcr
                lda     ,x
                cmpa    #'~'
                bne     wd_l
                lda     1,x             ; ~ or ~/...: $HOME
                beq     wd_h
                cmpa    #'/'
                beq     wd_h
                cmpa    #' '
                bne     wd_l
wd_h            leax    1,x
                pshs    x
                leax    s_nhome,pcr
                lbsr    var_get
                lbsr    wd_cpy
                puls    x
wd_l            lda     ,x+
                beq     wd_end
                ldb     wq,pcr
                beq     wd_n
                cmpa    wq,pcr          ; in quotes: up to the same one
                beq     wd_q0
                cmpb    #39             ; (nothing is put in inside '...')
                beq     wd_c
                bra     wd_d
wd_q0           clr     wq,pcr
                bra     wd_l
wd_n            cmpa    #34
                beq     wd_q
                cmpa    #39
                beq     wd_q
                cmpa    #' '
                beq     wd_end
                cmpa    #';'
                beq     wd_end
                cmpa    #'|'
                beq     wd_end
                cmpa    #'!'
                beq     wd_end
                cmpa    #'&'
                beq     wd_end
                cmpa    #'<'
                beq     wd_end
                cmpa    #'>'
                beq     wd_end
                cmpa    #'*'
                beq     wd_g
                cmpa    #'?'
                bne     wd_d
wd_g            inc     wg,pcr
wd_d            cmpa    #'$'
                beq     wd_v
wd_c            bsr     wd_put
                bra     wd_l
wd_q            sta     wq,pcr
                bra     wd_l
wd_v            lbsr    dollar          ; X past the name; its value at Y
                bra     wd_l
wd_end          leax    -1,x
                stx     lp,pcr
                clra
                bsr     wd_put
                sty     ap,pcr
                puls    x
                ldb     wg,pcr
                rts
wd_cpy          lda     ,x+             ; X = a string: added
                beq     wd_cx
                bsr     wd_put
                bra     wd_cpy
wd_cx           rts
wd_put          pshs    x
                leax    abuf+SH_ABUF-1,pcr
                pshs    x
                cmpy    ,s++
                lbhs    pa_long
                sta     ,y+
                puls    x,pc

; dollar: after a $ at X: its value written at Y
dollar          lda     ,x
                cmpa    #'?'
                beq     dl_st
                cmpa    #'#'
                beq     dl_n
                suba    #'0'
                blo     dl_lit
                cmpa    #9
                bls     dl_arg
                leau    nbuf,pcr        ; a name: letters, digits, _
dl_c            lda     ,x
                cmpa    #'_'
                beq     dl_c1
                cmpa    #'0'
                blo     dl_ce
                cmpa    #'9'
                bls     dl_c1
                lbsr    upper
                cmpa    #'A'
                blo     dl_ce
                cmpa    #'Z'
                bhi     dl_ce
                lda     ,x
dl_c1           sta     ,u+
                leax    1,x
                bra     dl_c
dl_ce           clr     ,u
                pshs    x
                leax    nbuf,pcr
                tst     ,x
                beq     dl_l0
                lbsr    var_get
dl_s            bsr     wd_cpy
                puls    x,pc
dl_l0           puls    x
dl_lit          lda     #'$'
                bra     wd_put
dl_st           leax    1,x
                ldb     stat,pcr
                bra     dl_num
dl_n            leax    1,x
                ldb     sc_n,pcr
dl_num          pshs    x               ; B in decimal
                clra
                pshs    a               ; (nothing written yet)
                lda     #100
                bsr     dl_dg
                lda     #10
                bsr     dl_dg
                lda     #1
                sta     ,s
                bsr     dl_dg
                puls    a,x,pc
dl_dg           pshs    a
                lda     #'0'-1
dl_d1           inca
                subb    ,s
                bhs     dl_d1
                addb    ,s+
                cmpa    #'0'
                bne     dl_d2
                tst     2,s
                beq     dl_dx
dl_d2           lbsr    wd_put
                inc     2,s
dl_dx           rts
dl_arg          leax    1,x             ; $0 to $9: a script's
                pshs    x
                leax    sargs,pcr
                cmpa    sc_n,pcr
                bhi     dl_a0
                lbsr    nth
                bra     dl_s
dl_a0           puls    x,pc
; X = strings one after another, A = which: X = it
nth             tsta
                beq     nt_x
nt_l            tst     ,x+
                bne     nt_l
                deca
                bra     nth
nt_x            rts

;----------------------------------------------------------------------
; glob: the last argument has * or ?: the names that fit in its place (none
; does: it stays as it is)
;----------------------------------------------------------------------
glob            ldb     argc,pcr
                decb
                stb     g_n,pcr
                lslb
                leax    argv,pcr
                ldx     b,x
                stx     g_p,pcr
                lbsr    at_path         ; X = the pattern in pbuf
                stx     g_pat,pcr
                tfr     x,d             ; the path's part before it
                leay    pbuf,pcr
                pshs    y
                subd    ,s++
                stb     g_len,pcr
                clr     g_any,pcr
                clra
gl_l            lbsr    a_list
                bcs     gl_x
                lda     ,x              ; (a name that starts with "." only
                cmpa    #'.'            ;   if the pattern does)
                bne     gl_1
                cmpa    [g_pat,pcr]
                bne     gl_nx
gl_1            tfr     x,y
                ldx     g_pat,pcr
                bsr     match
                bne     gl_nx
                tst     g_any,pcr       ; the first takes the pattern's place
                bne     gl_2
                inc     g_any,pcr
                lda     g_n,pcr
                sta     argc,pcr
                ldy     g_p,pcr
                sty     ap,pcr
gl_2            ldy     ap,pcr
                pshs    y
                leax    pbuf,pcr
                ldb     g_len,pcr
gl_3            decb
                bmi     gl_4
                lda     ,x+
                lbsr    wd_put
                bra     gl_3
gl_4            leax    nbuf,pcr
                lbsr    wd_cpy
                clra
                lbsr    wd_put
                sty     ap,pcr
                puls    x
                lbsr    add_arg
gl_nx           lda     #1
                bra     gl_l
gl_x            lbra    back

; match: X = a pattern, Y = a name: Z set if it fits
match           lda     ,x+
                beq     mt_e
                cmpa    #'*'
                beq     mt_s
                ldb     ,y+
                beq     mt_no
                cmpa    #'?'
                beq     match
                lbsr    upper
                pshs    a
                tfr     b,a
                lbsr    upper
                cmpa    ,s+
                beq     match
                rts
mt_no           lda     #1
                rts
mt_e            tst     ,y
                rts
mt_s            pshs    x,y             ; any number of characters
                bsr     match
                puls    x,y
                beq     mt_x
                tst     ,y+
                bne     mt_s
                bra     mt_no
mt_x            rts

;----------------------------------------------------------------------
; Variables: NAME=value, 0-ended, one after another in vars; an empty one
; ends them
;----------------------------------------------------------------------
; X = a name -> X = its value ("" if there is none), Y kept; vr_at its start
var_get         pshs    y
                stx     vr_n,pcr
                leay    vars,pcr
vg_l            sty     vr_at,pcr
                tst     ,y
                beq     vg_no
                ldx     vr_n,pcr
vg_c            lda     ,x+
                beq     vg_e
                cmpa    #'='
                beq     vg_e
                cmpa    ,y+
                beq     vg_c
                leay    -1,y
vg_s            tst     ,y+
                bne     vg_s
                bra     vg_l
vg_e            lda     ,y+
                cmpa    #'='
                beq     vg_y
                leay    -1,y
                bra     vg_s
vg_no           ldx     #0
                stx     vr_at,pcr       ; (none)
                leay    s_nul,pcr
vg_y            tfr     y,x
                puls    y,pc
; X = a name: taken out
var_del         pshs    x
                bsr     var_get
                ldx     vr_at,pcr
                beq     vd_x
                tfr     x,y
vd_e            tst     ,y+
                bne     vd_e
                leau    vars+SH_VARS,pcr
                pshs    u
vd_c            lda     ,y+
                sta     ,x+
                cmpy    ,s
                blo     vd_c
                clr     ,x
                puls    u
vd_x            puls    x,pc
; X = "NAME=value": set
var_set         bsr     var_del
                leay    vars,pcr
vs_e            tst     ,y              ; the end of them
                beq     vs_c
vs_e1           tst     ,y+
                bne     vs_e1
                bra     vs_e
vs_c            pshs    y
                leau    vars+SH_VARS-2,pcr
                pshs    u
vs_l            cmpy    ,s
                bhs     vs_full
                lda     ,x+
                sta     ,y+
                bne     vs_l
                clr     ,y
                leas    4,s
                rts
vs_full         leas    2,s
                puls    y
                clr     ,y
                leax    s_vfull,pcr
                lbra    fail

;----------------------------------------------------------------------
; run_cmd: argv, argc
;----------------------------------------------------------------------
run_cmd         sts     sh_sp,pcr
                lda     argc,pcr
                deca
                bne     rc_w
                ldx     argv,pcr        ; NAME=value alone
                lda     ,x
                cmpa    #'='
                beq     rc_w
rc_eq           lda     ,x+
                beq     rc_w
                cmpa    #'='
                bne     rc_eq
                ldx     argv,pcr
                bra     var_set
rc_w            leay    alias,pcr       ; another name for one of them?
rc_a            tst     ,y
                beq     rc_b
                ldx     argv,pcr
                pshs    y
                lbsr    str_ieq
                puls    y
                beq     rc_al
                bsr     past
                bsr     past
                bra     rc_a
rc_al           bsr     past
                sty     argv,pcr
rc_b            leay    cmd_tab,pcr     ; the shell's own
rc_c            ldd     ,y
                beq     rc_ext
                leax    d,y
                pshs    y
                ldy     argv,pcr
                bsr     str_ieq
                puls    y
                beq     rc_run
                leay    4,y
                bra     rc_c
rc_run          ldd     2,y
                jmp     d,y
past            tst     ,y+
                bne     past
                rts
rc_ext          lbra    ext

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
cmd_tab         CMD     n_cd,c_cd
                CMD     n_pwd,c_pwd
                CMD     n_echo,c_echo
                CMD     n_set,c_set
                CMD     n_unset,c_unset
                CMD     n_sh,c_sh
                CMD     n_exit,c_exit
                CMD     n_clear,c_cls
                CMD     n_mode,c_mode
                CMD     n_true,c_true
                CMD     n_false,c_false
                fdb     0
n_cd            fcn     "cd"
n_pwd           fcn     "pwd"
n_echo          fcn     "echo"
n_set           fcn     "set"
n_unset         fcn     "unset"
n_sh            fcn     "sh"
n_exit          fcn     "exit"
n_clear         fcn     "clear"
n_mode          fcn     "mode"
n_true          fcn     "true"
n_false         fcn     "false"
; 0.1's names (DOS's), and a few of Unix's others
alias           fcn     "dir"
                fcn     "ls"
                fcn     "type"
                fcn     "cat"
                fcn     "copy"
                fcn     "cp"
                fcn     "del"
                fcn     "rm"
                fcn     "delete"
                fcn     "rm"
                fcn     "ren"
                fcn     "mv"
                fcn     "rename"
                fcn     "mv"
                fcn     "md"
                fcn     "mkdir"
                fcn     "cls"
                fcn     "clear"
                fcn     "quit"
                fcn     "exit"
                fcn     "ver"
                fcn     "uname"
                fcn     "man"
                fcn     "help"
                fcn     "?"
                fcn     "help"
                fcn     "."
                fcn     "sh"
                fcb     0

; argument n (1-) -> X, or "missing" said and the command left
arg1            lda     #1
argn            cmpa    argc,pcr
                bhs     an_miss
                lsla
                leax    argv,pcr
                ldx     a,x
                rts
an_miss         leax    s_missing,pcr
; fail: X = a message: in the window, after the command's name; the
; command left, its status 1
fail            pshs    x
                ldx     #0
                stx     con+CN_OUTV,pcr
                tst     argc,pcr
                beq     fa_1
                ldx     argv,pcr
                CNS     CN_PUTS
                leax    s_colon,pcr
                CNS     CN_PUTS
fa_1            puls    x
                CNS     CN_PUTS
                CNS     CN_NL
                lda     #1
; leave: A = the status
leave           sta     stat,pcr
                lds     sh_sp,pcr
                rts
; carry set from a call: X = the error, said, and the command left
chk_err         bcc     ce_x
err_x           lbsr    back            ; (X kept)
                tfr     x,d             ; the Kernal's words for it
                cmpd    #FILE_NOT_FOUND
                bne     ce_1
                leax    s_nofile,pcr
                bra     fail
ce_1            cmpd    #INSUFF_SPACE
                bne     ce_2
                leax    s_room,pcr
                lbra    fail
ce_2            leau    pbuf,pcr        ; (80 bytes for it; without the
                jsr     ErrorText       ;   module that has them "Error 13")
                leax    pbuf,pcr
                lbra    fail
ce_x            rts

;----------------------------------------------------------------------
; The shell's own commands
;----------------------------------------------------------------------
c_cls           CNS     CN_CLS
c_true          rts
c_false         lda     #1
                sta     stat,pcr
                rts
c_pwd           leax    path,pcr
                bra     say_ln
c_echo          lda     #1
                clr     w,pcr           ; -n: no new line
                cmpa    argc,pcr
                bhs     ec_e
                ldx     argv+2,pcr
                ldy     ,x
                cmpy    #'-'*256+'n'
                bne     ec_l
                tst     2,x
                bne     ec_l
                inc     w,pcr
                inca
ec_l            cmpa    argc,pcr
                bhs     ec_e
                pshs    a
                lsla
                leax    argv,pcr
                ldx     a,x
                CNS     CN_PUTS
                puls    a
                inca
                cmpa    argc,pcr
                bhs     ec_e
                pshs    a
                lda     #' '
                CNS     CN_PUTC
                puls    a
                bra     ec_l
ec_e            tst     w,pcr
                bne     ec_x
                CNS     CN_NL
ec_x            rts
say_ln          CNS     CN_PUTS
                CNS     CN_NL
                rts
; set: all of them; set NAME=value, set NAME value
c_set           lda     argc,pcr
                cmpa    #2
                bhs     cs_1
                leax    vars,pcr
cs_l            tst     ,x
                beq     ec_x
                bsr     say_ln
cs_n            tst     ,x+
                bne     cs_n
                bra     cs_l
cs_1            beq     cs_2
                ldx     argv+4,pcr      ; (the 0 between them: "=")
                lda     #'='
                sta     -1,x
cs_2            ldx     argv+2,pcr
                lbra    var_set
c_unset         lbsr    arg1
                lbra    var_del
; exit: out of a script, or of the shell
c_exit          lda     argc,pcr
                cmpa    #2
                blo     cx_0
                lbsr    arg1
                lbsr    get_num
                bcs     cx_0
                stb     stat,pcr
cx_0            tst     sc_on,pcr
                lbeq    desk
                clr     sc_on,pcr
                bra     cs_end
; sh file [arguments]: a script (sk_sc runs it when this line is done)
c_sh            lbsr    arg1
c_sh1           lbsr    f_open
                lbsr    chk_err
                leax    f_rec,pcr       ; its place, kept
                leay    sc_rec,pcr
                ldb     #F_SIZE
                lbsr    cpy
                clr     sc_n,pcr
                leay    sargs,pcr       ; $0, $1 ...
                leau    sargs+SH_SARG-1,pcr
                pshs    u
                lda     sh_a,pcr        ; (the first word that is $0)
csh_l           cmpa    argc,pcr
                bhs     csh_x
                pshs    a
                lsla
                leax    argv,pcr
                ldx     a,x
csh_c           cmpy    1,s
                bhs     csh_f
                lda     ,x+
                sta     ,y+
                bne     csh_c
                puls    a
                inca
                inc     sc_n,pcr
                bra     csh_l
csh_f           clr     -1,y
                puls    a
csh_x           puls    u
                dec     sc_n,pcr
                lda     #1
                sta     sc_on,pcr
; the rest of the line is not run
cs_end          leax    s_nul,pcr
                stx     lp,pcr
                clr     op,pcr
                rts

; sc_line: the script's next line into xline; carry set at its end
sc_line         leax    sc_rec,pcr
                leay    f_rec,pcr
                ldb     #F_SIZE
                lbsr    cpy
                lda     #1
                sta     f_on,pcr
                leay    xline,pcr
                clr     w,pcr
sl_l            lbsr    f_getc
                bcs     sl_end
                inc     w,pcr
                cmpa    #13
                beq     sl_e
                cmpa    #10
                beq     sl_e
                leax    xline+SH_XL-1,pcr
                pshs    x
                cmpy    ,s++
                bhs     sl_l
                sta     ,y+
                bra     sl_l
sl_end          tst     w,pcr
                bne     sl_e
                orcc    #1
                rts
sl_e            clr     ,y
                leax    f_rec,pcr
                leay    sc_rec,pcr
                ldb     #F_SIZE
                lbsr    cpy
                clr     f_on,pcr
                andcc   #~1
                rts
; X to Y, B bytes
cpy             lda     ,x+
                sta     ,y+
                decb
                bne     cpy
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
cmo_go          tst     CN_TOP,u        ; the whole screen: no bar
                bne     cmo_m
                lbsr    bar_off
cmo_m           lda     t_last,pcr      ; more text than the pages borrowed
                sta     CN_TMP,u        ;   for it hold: without
                lbsr    cn_rows
                lda     t_len,pcr
                mul
                addd    #255
                cmpa    sh_sbp,pcr
                bls     cmo_m1
                lbsr    let_go
cmo_m1          lda     t_len,pcr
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

; the menus off, the bar's strip cleared (a narrower window leaves its ends)
bar_off         lda     <mouseOn
                anda    #~SET_MENUON
                sta     <mouseOn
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


;----------------------------------------------------------------------
; A command in a file: read into trans (unless it is there), called
;----------------------------------------------------------------------
ext             ldx     argv,pcr        ; a path: a program or a script
ex_p            lda     ,x+
                beq     ex_n
                cmpa    #'/'
                beq     ex_pj
                cmpa    #':'
                bne     ex_p
ex_pj           lbra    prog
ex_n            leay    lname,pcr       ; the one read last?
                ldx     argv,pcr
                lbsr    str_ieq
                beq     ex_go
                lbsr    ex_read
                bcs     ex_pj
ex_go           leay    argv,pcr
                ldb     argc,pcr
                leau    api,pcr
                leax    trans,pcr
                jsr     4,x
                clr     stat,pcr
                rts
; read it: carry set: there is none
ex_read         clr     lname,pcr
                lda     curDrive        ; (where we are)
                pshs    a
                jsr     GetCurDir
                pshs    d
                tst     bin_ok,pcr
                bne     er_1
                lbsr    bin_find
                bcs     er_no
er_1            lda     bin_drv,pcr
                lbsr    to_drv
                bcs     er_no
                ldd     bin_dir,pcr
                jsr     SetCurDir
                bcs     er_no
                ldx     argv,pcr        ; its name, small letters
                leay    nbuf,pcr
                ldb     #15
er_c            lda     ,x+
                beq     er_e
                cmpa    #'A'
                blo     er_c1
                cmpa    #'Z'
                bhi     er_c1
                ora     #$20
er_c1           sta     ,y+
                decb
                bne     er_c
er_e            clr     ,y
                leax    nbuf,pcr
                stx     <r6
                jsr     FindFile
                bcs     er_no
                ldd     #SH_MAX
                std     <r2
                leax    trans,pcr
                stx     <r7
                jsr     ReadFile
                bcs     er_no
                ldd     trans,pcr
                cmpd    #$5443          ; "TC"
                bne     er_no
                leax    nbuf,pcr
                leay    lname,pcr
                ldb     #16
                lbsr    cpy
                clra
                bra     er_x
er_no           lda     #1
er_x            ldx     ,s++
                ldb     ,s+
                pshs    a
                pshs    x
                tfr     b,a
                bsr     to_drv
                puls    d
                jsr     SetCurDir
                lda     ,s+
                lsra
                rts
; A = a drive: current (its disk opened if it was not)
to_drv          cmpa    curDrive
                beq     td_x
                jsr     SetDevice
                bcs     td_r
                jmp     OpenDisk
td_x            andcc   #~1
td_r            rts
; bin_find: the folder Commands: in Applications or System, of the drive
; TigerSHELL came from, then of the system drive
bin_find        lda     st_drv,pcr
                bsr     bf_drv
                bcc     bf_y
                lda     sysDrv
                cmpa    st_drv,pcr
                beq     bf_no
bf_drv          bsr     to_drv
                bcs     bf_no
                leax    s_apps,pcr
                bsr     bf_in
                bcc     bf_y
                leax    s_system,pcr
bf_in           pshs    x
                ldd     #0
                jsr     SetCurDir
                puls    x
                bcs     bf_no
                bsr     bf_go
                bcs     bf_no
                leax    s_cmds,pcr
                bsr     bf_go
                bcs     bf_no
                jsr     GetCurDir
                std     bin_dir,pcr
                lda     curDrive
                sta     bin_drv,pcr
                inc     bin_ok,pcr
bf_y            andcc   #~1
                rts
bf_no           orcc    #1
                rts
; X = a folder in this one: into it; carry set: there is none
bf_go           lbsr    find_ent
                bcs     bf_no
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                bne     bf_no
ent_cd          lda     dirEntryBuf+OFF_DE_TR_SC  ; its descriptor's LSN
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jmp     SetCurDir

; a program or an accessory: started; a text file: a script
prog            ldx     argv,pcr
                lbsr    at_path
                tst     ,x
                beq     pg_no
                stx     <r6
                jsr     FindFile
                bcs     pg_no
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #APPLICATION
                beq     pg_go
                cmpa    #DESK_ACC
                beq     pg_go
                cmpa    #AUTO_EXEC
                beq     pg_go
                cmpa    #NOT_GEOS
                beq     pg_sc
                cmpa    #DATA
                beq     pg_sc
pg_no           leax    s_unknown,pcr
                lbsr    fail
pg_sc           lbsr    back
                clr     sh_a,pcr
                ldx     argv,pcr
                lbsr    c_sh1
                inc     sh_a,pcr
                rts
pg_go           ldx     #0
                stx     con+CN_OUTV,pcr
                CNS     CN_CLOSE
                lbsr    ent_name        ; (as the disk has it)
                stx     <r6
                clr     <r0L
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #DESK_ACC
                beq     pg_da
                lbsr    let_go          ; (a program takes the memory over)
pg_da           jsr     GetFile         ; (an accessory comes back)
                lbra    chk_err

                include "shio.inc"

;----------------------------------------------------------------------
; Folders
;----------------------------------------------------------------------
; cd: a path; none: $HOME
c_cd            lda     argc,pcr
                cmpa    #2
                bhs     ccd_a
                leax    s_nhome,pcr
                lbsr    var_get
                bra     ccd_part
ccd_a           lbsr    arg1
; X = a path: into it, a part at a time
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

; X = one folder's name, ".." or ".": gone into
cd_one          ldd     ,x
                cmpd    #'.'*256
                beq     ccd_x
                cmpa    #'.'
                bne     co_n
                cmpb    #'.'
                bne     co_n
                ldd     #$FFFF          ; the parent
                jsr     SetCurDir
                lbsr    chk_err
                lbra    path_up
co_n            pshs    x
                lbsr    find_ent
                lbsr    chk_err
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     co_f
                leax    s_nodir,pcr
                lbra    fail
co_f            lbsr    ent_cd
                lbsr    chk_err
                puls    x
                lbra    path_add

; at_path: X = a path: into its folder (back undoes it) -> X = the name in
; it, in pbuf; empty if the whole path is a folder's
at_path         bsr     snap
                leay    pbuf,pcr
                ldb     #SH_PATH-1
ap_c            lda     ,x+
                sta     ,y+
                beq     ap_e
                decb
                bne     ap_c
                lbra    pa_long
ap_e            leay    -1,y            ; back to the last / or :
                leax    pbuf,pcr
                pshs    x
ap_b            cmpy    ,s
                beq     ap_0
                lda     -1,y
                cmpa    #'/'
                beq     ap_0
                cmpa    #':'
                beq     ap_0
                leay    -1,y
                bra     ap_b
ap_0            puls    x
                ldd     ,y              ; "." and "..": folders
                cmpa    #'.'
                bne     ap_1
                tstb
                beq     ap_all
                cmpb    #'.'
                bne     ap_1
                tst     2,y
                bne     ap_1
ap_all          bsr     ap_go
                leax    s_nul,pcr
                rts
ap_1            lda     ,y              ; the part before the name
                clr     ,y
                pshs    a,y
                bsr     ap_go
                puls    a,y
                sta     ,y
                tfr     y,x
                rts
ap_go           lbra    ccd_part
; snap, back: where we are kept; back there
snap            tst     sn_on,pcr
                bne     sn_x
                pshs    x
                inc     sn_on,pcr
                jsr     GetCurDir
                std     sn_dir,pcr
                lda     curDrive
                sta     sn_drv,pcr
                leax    drive,pcr
                leay    sn_path,pcr
                ldb     #8+SH_PATH
                lbsr    cpy
                puls    x
sn_x            rts
back            tst     sn_on,pcr
                beq     sn_x
                pshs    x,y
                clr     sn_on,pcr
                leax    sn_path,pcr
                leay    drive,pcr
                ldb     #8+SH_PATH
                lbsr    cpy
                lda     sn_drv,pcr
                lbsr    to_drv
                ldd     sn_dir,pcr
                jsr     SetCurDir
                puls    x,y,pc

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

;----------------------------------------------------------------------
; ; The path shown in the prompt: "FD0:/USER/Letters"
;----------------------------------------------------------------------
; the current drive's name (from the device table), its root
path_init       lda     curDrive
                clrb
                lbsr    dev_by
                bcc     pi_got
                leax    s_drv0,pcr      ; (no device table: "A")
                bra     pi_set
pi_got          leax    DE_SNAME,x
pi_set          leay    drive,pcr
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

; dev_by: B = 0: A = a drive, B = 1: X = a name ("fd1" or "b") -> X = its
; descriptor (include/devtab.inc; read here: the I/O Library, 5K with its
; workspace, stays out); carry set: none
dev_by          pshs    d,x
                lda     devTab
                beq     db_no
                clrb
                tfr     d,x
                leax    DTH_SIZE,x
                ldb     #DEV_MAX
db_l            pshs    b
                lda     DE_KIND,x
                cmpa    #DK_DISK
                bne     db_s
                tst     2,s
                bne     db_n
                lda     1,s
                cmpa    DE_UNIT,x
                beq     db_y
                bra     db_s
db_n            pshs    x               ; its short name, or its letter
                ldy     5,s
                leax    DE_SNAME,x
                lbsr    str_ieq
                puls    x
                beq     db_y
                ldy     3,s
                lda     ,y
                lbsr    upper
                cmpa    DE_LTR,x
                bne     db_s
                tst     1,y
                beq     db_y
db_s            leax    DEV_SIZE,x
                puls    b
                decb
                bne     db_l
db_no           puls    d,x
                orcc    #1
                rts
db_y            leas    5,s
                andcc   #~1
                rts

; X = "FD1:" (up to the ':'): that drive, its root
drive_to        leay    nbuf,pcr
dt_c            lda     ,x+
                sta     ,y+
                cmpa    #':'
                bne     dt_c
                clr     -1,y
                leax    nbuf,pcr
                ldb     #1
                bsr     dev_by
                bcc     dt_d
                leax    nbuf,pcr        ; a disk's name: the I/O Library's
                clrb
                IO      IO_DEVFIND
                lbsr    chk_err
                lda     DE_KIND,x
                cmpa    #DK_DISK
                beq     dt_d
                ldx     #DEV_NOT_FOUND
                orcc    #1
                lbsr    chk_err
dt_d            lda     curDrive
                pshs    a,x
                lda     DE_UNIT,x
                jsr     SetDevice
                bcs     dt_no
                jsr     OpenDisk
                bcc     dt_ok
dt_no           puls    a               ; no disk in it: back, before the
                pshs    x               ;   error's words are looked for on
                lbsr    to_drv          ;   the disk
                puls    x
                leas    2,s
                orcc    #1
                lbsr    chk_err
dt_ok           leas    1,s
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
; The commands' calls (include/shellcmd.inc)
;----------------------------------------------------------------------
api             lbra    a_putc
                lbra    a_puts
                lbra    a_putn
                lbra    a_nl
                lbra    a_tab
                lbra    a_input
                lbra    a_getc
                lbra    a_out
                lbra    a_at
                lbra    a_cd
                lbra    a_back
                lbra    a_find
                lbra    a_list
                lbra    a_tty
                lbra    a_key
                lbra    fail
                lbra    err_x
                lbra    leave
                lbra    chk_err

a_putc          pshs    u
                cmpa    #13             ; (BREAK looked for once a line)
                bne     apc_1
                bsr     a_brk
apc_1           CNS     CN_PUTC
                puls    u,pc
a_puts          pshs    u
                CNS     CN_PUTS
                puls    u,pc
a_putn          pshs    u
                CNS     CN_PUTN
                puls    u,pc
a_nl            pshs    u
                bsr     a_brk
                CNS     CN_NL
                puls    u,pc
a_brk           pshs    d,x,y
                jsr     GetNextChar
                cmpa    #KEY_STOP
                beq     ab_st
                tsta                    ; another key: kept for the prompt
                beq     ab_k
                ldb     ta_n,pcr
                cmpb    #TA_MAX
                bhs     ab_k
                leax    ta_b,pcr
                sta     b,x
                inc     ta_n,pcr
ab_k            puls    d,x,y,pc
ab_st           puls    d,x,y
                inc     brk,pcr
                lda     #130
                lbra    leave
a_tab           pshs    a,u
atb_l           lda     ocol,pcr
                ldx     con+CN_OUTV,pcr
                bne     atb_1
                lda     con+CN_X,pcr
atb_1           cmpa    ,s
                bhs     atb_x
                lda     #' '
                CNS     CN_PUTC
                bra     atb_l
atb_x           puls    a,u,pc
a_tty           clra
                pshs    x
                ldx     con+CN_OUTV,pcr
                bne     aty_x
                lda     con+CN_COLS,pcr
aty_x           puls    x,pc
a_key           pshs    b,x,y,u
                CNS     CN_FLUSH
aky_l           jsr     GetNextChar
                tsta
                beq     aky_l
                cmpa    #KEY_STOP
                bne     aky_x
                inc     brk,pcr
                lda     #130
                lbra    leave
aky_x           puls    b,x,y,u,pc
; input: from the files argv[A] on, or the pipe
a_input         pshs    d,x,y,u
                clr     f_on,pcr
                sta     in_a,pcr
                anda    #$7F
                cmpa    argc,pcr
                blo     ain_f
                clr     in_a,pcr
                ldx     inn,pcr         ; < : from its start
                beq     ain_p
                lbsr    f_open
                lbsr    chk_err
                bra     ain_x
ain_p           tst     pin,pcr
                beq     ain_no
                ldu     sin,pcr
                ldd     #0
                std     S_POS,u
ain_x           puls    d,x,y,u,pc
ain_no          leax    s_noin,pcr
                lbra    fail
ain_f           bsr     in_next
                puls    d,x,y,u,pc
in_next         lda     in_a,pcr
                inc     in_a,pcr
                anda    #$7F
                lbsr    argn
                lbsr    f_open
                lbra    chk_err
a_getc          pshs    b,x,y,u
agc_l           tst     f_on,pcr
                beq     agc_p
                lbsr    f_getc
                bcc     agc_x
                clr     f_on,pcr
                lda     in_a,pcr        ; the next file ($80: only that one)
                beq     agc_e
                cmpa    argc,pcr
                bhs     agc_e
                bsr     in_next
                bra     agc_l
agc_p           ldx     inn,pcr         ; (read to its end)
                bne     agc_e
                tst     in_a,pcr
                bne     agc_e
                ldu     sin,pcr
                lbsr    st_get
agc_x           puls    b,x,y,u,pc
agc_e           orcc    #1
                puls    b,x,y,u,pc
; output to the file X from here on
a_out           pshs    d,x,y,u
                stx     outn,pcr
                ldu     sout,pcr
                lbsr    st_free
                clr     ocol,pcr
                lda     #1
                sta     pout,pcr
                leax    out_vec,pcr
                stx     con+CN_OUTV,pcr
                puls    d,x,y,u,pc
a_at            pshs    d,y,u
                lbsr    at_path
                puls    d,y,u,pc
a_cd            pshs    d,x,y,u
                lbsr    snap
                lbsr    ccd_part
                puls    d,x,y,u,pc
a_back          pshs    d,x,y,u
                lbsr    back
                puls    d,x,y,u,pc
a_find          pshs    b,x,y,u
                lbsr    find_ent
                bcs     afd_x
                lda     dirEntryBuf+OFF_GFILE_TYPE
afd_x           puls    b,x,y,u,pc
a_list          pshs    d,y,u
                tsta
                bne     als_n
                jsr     Get1stDirEntry
                bra     als_1
als_n           jsr     GetNxtDirEntry
als_1           lbsr    chk_err
                cmpy    #$FF
                beq     als_e
                lbsr    ent_name
                andcc   #~1
                puls    d,y,u,pc
als_e           orcc    #1
                puls    d,y,u,pc

;----------------------------------------------------------------------
; Text
;----------------------------------------------------------------------
s_banner        fcc     "TigerSHELL 0.2. Type help for the commands."
                fcb     CR,0
s_gt            fcn     "$ "
s_drv0          fcn     "A"
s_home          fcn     "HOME=/User"
s_nhome         fcn     "HOME"
s_apps          fcn     "Applications"
s_system        fcn     "System"
s_cmds          fcn     "Commands"
s_colon         fcn     ": "
s_nofile        fcn     "no such file"
s_nodir         fcn     "not a folder"
s_missing       fcn     "a name is missing"
s_unknown       fcn     "not found"
s_syn           fcn     "can't read that line"
s_long          fcn     "too long"
s_vfull         fcn     "no room for it"
s_noin          fcn     "nothing to read"
s_room          fcn     "no room, in memory or on the disk"
s_big           fcn     "not enough memory for that much"
s_break         fcb     CR
                fcn     "Stopped."
s_by            fcn     " x "
s_modebig       fcc     "too many columns"
                fcb     CR,0
s_modeuse       fcc     "mode 32, 40 or 64 [rows]"
                fcb     CR,0
s_about1        fcn     "TigerSHELL 0.2"
s_about2        fcn     "A Unix-like shell for TIGER."
s_nul           fcb     0

                include "conlib.asm"
                include "tiger4.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace
;----------------------------------------------------------------------
ws_start        equ     mod_end
con             equ     ws_start
argc            equ     con+CN_SIZE
argv            equ     argc+1
t_last          equ     argv+SH_ARGS*2
t_end           equ     t_last+1
t_word          equ     t_end+2
t_len           equ     t_word+2
fe_name         equ     t_len+1
sh_sp           equ     fe_name+2       ; S for leaving a command
xl_sp           equ     sh_sp+2
lp              equ     xl_sp+2         ; the line: where we are
ap              equ     lp+2            ; abuf: its next free byte
inn             equ     ap+2            ; <
outn            equ     inn+2           ; > and >>
outa            equ     outn+2          ;   1: >>
op              equ     outa+1          ; what ends the command: 0 ; | A (&&) O (||)
skip            equ     op+1
bad             equ     skip+1
stat            equ     bad+1           ; the last status ($?)
brk             equ     stat+1          ; BREAK
pin             equ     brk+1           ; a pipe to read
pout            equ     pin+1           ; the output into sout
sin             equ     pout+1          ; the stores: read from, written to
sout            equ     sin+2
ocol            equ     sout+2          ; the output's column, not in the window
wq              equ     ocol+1
wg              equ     wq+1
w               equ     wg+1
g_n             equ     w+2
g_p             equ     g_n+1
g_pat           equ     g_p+2
g_len           equ     g_pat+2
g_any           equ     g_len+1
vr_n            equ     g_any+1
vr_at           equ     vr_n+2
in_a            equ     vr_at+2
sc_on           equ     in_a+1          ; a script runs
sc_n            equ     sc_on+1         ; $#
sc_rec          equ     sc_n+1
sh_a            equ     sc_rec+F_SIZE
f_rec           equ     sh_a+1          ; the file being read (shio.inc)
f_on            equ     f_rec+F_SIZE
f_ok            equ     f_on+1
bin_ok          equ     f_ok+1
bin_drv         equ     bin_ok+1
bin_dir         equ     bin_drv+1
st_drv          equ     bin_dir+2       ; the drive TigerSHELL came from
sn_on           equ     st_drv+1
sn_dir          equ     sn_on+1
sn_drv          equ     sn_dir+2
sn_path         equ     sn_drv+1
drive           equ     sn_path+8+SH_PATH ; the drive's name (path must follow it)
path            equ     drive+8
nbuf            equ     path+SH_PATH    ; a directory entry's name
cbuf            equ     nbuf+32         ; a name being looked for
pbuf            equ     cbuf+32
lname           equ     pbuf+SH_PATH    ; the command in trans
sh_full         equ     lname+18        ; the whole screen (no menu bar)
sh_sbp          equ     sh_full+1       ; the pages of the text kept
vars            equ     sh_sbp+1
sargs           equ     vars+SH_VARS+2
ta_n            equ     sargs+SH_SARG
ta_b            equ     ta_n+1
s_st            equ     ta_b+TA_MAX+1   ; st_save's
s_fd            equ     s_st+2
s_seg           equ     s_fd+2
s_last          equ     s_seg+2
s_b             equ     s_last+2
s_l             equ     s_b+1
sto_a           equ     s_l+8
sto_b           equ     sto_a+S_SIZE
ws_clr_end      equ     sto_b+S_SIZE
line            equ     ws_clr_end
hist            equ     line+SH_LMAX+2
abuf            equ     hist+SH_HIST
xline           equ     abuf+SH_ABUF
fbuf            equ     xline+SH_XL     ; a sector of the file read
trans           equ     fbuf+256        ; the command that runs
ws_end          equ     trans+SH_MAX
