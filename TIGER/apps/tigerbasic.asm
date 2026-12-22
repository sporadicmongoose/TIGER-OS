; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tigerbasic.asm - TigerBASIC (Stage 2) for TIGER
;
; An interactive 6809 BASIC environment and tokenized interpreter
; modeled on geoBASIC's syntax and TIGER's GEOS API:
;   - Tokenized program storage ($80+) with detokenizing LIST
;   - Interactive line editor & immediate mode
;   - 16-bit signed integer variables A-Z, 1D arrays DIM A(n)
;   - String variables A$-Z$ (up to 39 chars each), '+' concatenation,
;     comparisons (=, <>), LEN, ASC, VAL, CHR$, STR$, LEFT$, RIGHT$, MID$
;   - Control flow: REM/', LET, PRINT, INPUT, CLS, GOTO, GOSUB/RETURN,
;     FOR/NEXT/STEP, WHILE/WEND|LOOP, REPEAT/UNTIL, IF/THEN,
;     DATA/READ/RESTORE, END/STOP, ':' separator, AND/OR/NOT
;   - TIGER graphics & UI: PATTERN, RECT, FRECT, LINE, DIALOG,
;     MOUSEX, MOUSEY, RND(n)
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"
                include "soundlib.inc"

; Screen & console layout
SCR_W           equ     256
SCR_H           equ     192
MB_H            equ     13
CON_TOP         equ     14
CON_BOT         equ     184
CON_LH          equ     10
CON_LM          equ     4
CON_RM          equ     250
CON_ROWS        equ     17

PROG_CAP        equ     2048
INBUF_CAP       equ     72
TOKBUF_CAP      equ     80
DLGSTR_CAP      equ     64
STR_SLOT        equ     40              ; 39 chars + null per A$-Z$
STR_POOL_SZ     equ     26*STR_SLOT     ; 1040 bytes
ARR_POOL_SZ     equ     1024            ; 512 16-bit ints
STR_TMP_SZ      equ     64
MAX_GOSUB       equ     16
MAX_FOR         equ     8
MAX_LOOP        equ     8               ; WHILE / REPEAT stack

; Token IDs ($80+)
TOK_REM         equ     $80
TOK_PRINT       equ     $81
TOK_INPUT       equ     $82
TOK_CLS         equ     $83
TOK_LET         equ     $84
TOK_DIM         equ     $85
TOK_DATA        equ     $86
TOK_READ        equ     $87
TOK_RESTORE     equ     $88
TOK_GOTO        equ     $89
TOK_GOSUB       equ     $8A
TOK_RETURN      equ     $8B
TOK_FOR         equ     $8C
TOK_TO          equ     $8D
TOK_STEP        equ     $8E
TOK_NEXT        equ     $8F
TOK_WHILE       equ     $90
TOK_WEND        equ     $91
TOK_LOOP        equ     $92
TOK_REPEAT      equ     $93
TOK_UNTIL       equ     $94
TOK_IF          equ     $95
TOK_THEN        equ     $96
TOK_END         equ     $97
TOK_STOP        equ     $98
TOK_AND         equ     $99
TOK_OR          equ     $9A
TOK_NOT         equ     $9B
TOK_PATTERN     equ     $9C
TOK_FRECT       equ     $9D
TOK_RECT        equ     $9E
TOK_LINE        equ     $9F
TOK_DIALOG      equ     $A0
TOK_MOUSEX      equ     $A1
TOK_MOUSEY      equ     $A2
TOK_RND         equ     $A3
TOK_LEN         equ     $A4
TOK_ASC         equ     $A5
TOK_VAL         equ     $A6
TOK_CHR         equ     $A7
TOK_STR         equ     $A8
TOK_LEFT        equ     $A9
TOK_RIGHT       equ     $AA
TOK_MID         equ     $AB
TOK_LOAD        equ     $AC
TOK_SAVE        equ     $AD
TOK_SYSINFO     equ     $AE
TOK_SETPOS      equ     $AF
TOK_INVRECT     equ     $B0
TOK_WINDOW      equ     $B1
TOK_FONT        equ     $B2
TOK_BUTTON      equ     $B3
TOK_MENU        equ     $B4
TOK_MAINLOOP    equ     $B5
TOK_MOUSEIN     equ     $B6
TOK_ABS         equ     $B7
TOK_SGN         equ     $B8
TOK_INT         equ     $B9
TOK_SQR         equ     $BA
TOK_SIN         equ     $BB
TOK_COS         equ     $BC
TOK_SOUND       equ     $BD
TOK_SAY         equ     $BE
TOK_VALLOC      equ     $BF
TOK_VPOKE       equ     $C0
TOK_VPEEK       equ     $C1

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     gb_start
                fdb     ws_end-mod_end
mod_name        fcs     "TigerBASIC"

;----------------------------------------------------------------------
; Startup & Screen Init
;----------------------------------------------------------------------
gb_start        jsr     UseSystemFont
                lda     #$C0
                sta     <dispBufferOn

                lbsr    ws_init
                lbsr    prog_load_demo
                lbsr    scr_init

                leax    gb_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu

                leax    gb_key,pcr
                stx     keyVector

                leax    s_banner1,pcr
                lbsr    con_puts
                lbsr    con_nl
                leax    s_banner2,pcr
                lbsr    con_puts
                lbsr    con_nl
                lbsr    con_prompt
                rts

ws_init         leax    ws_start,pcr
                ldd     #(ws_end-ws_start)
wsi_l           clr     ,x+
                subd    #1
                bne     wsi_l
                ldd     #$3ACE
                std     rnd_seed,pcr
                lbsr    prog_clear
                rts

scr_init        clr     windowTop
                lda     #SCR_H-1
                sta     windowBottom
                ldd     #0
                std     leftMargin
                ldd     #SCR_W-1
                std     rightMargin
                clra
                jsr     SetPattern
                clr     <r2L
                lda     #SCR_H-1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     Rectangle
                lda     #1
                jsr     SetPattern
                lda     #MB_H-1
                sta     <r2L
                sta     <r2H
                jsr     Rectangle
                clra
                jsr     SetPattern
                lda     #CON_TOP
                sta     con_y,pcr
                lbsr    con_set_lm
                rts

;----------------------------------------------------------------------
; Menu Tables & Handlers
;----------------------------------------------------------------------
gb_menu         fcb     0,12
                fdb     0,80
                fcb     HORIZONTAL|4
                fdb     mt_tiger
                fcb     SUB_MENU
                fdb     m_tiger
                fdb     mt_file
                fcb     SUB_MENU
                fdb     m_file
                fdb     mt_run
                fcb     SUB_MENU
                fdb     m_run
                fdb     mt_view
                fcb     SUB_MENU
                fdb     m_view

m_tiger         fcb     12,23
                fdb     0,96
                fcb     VERTICAL|1
                fdb     mi_about
                fcb     MENU_ACTION
                fdb     act_about

m_file          fcb     12,67
                fdb     16,78
                fcb     VERTICAL|5
                fdb     mi_new
                fcb     MENU_ACTION
                fdb     act_new
                fdb     mi_open
                fcb     MENU_ACTION
                fdb     act_open
                fdb     mi_save
                fcb     MENU_ACTION
                fdb     act_save
                fdb     mi_demo
                fcb     MENU_ACTION
                fdb     act_demo
                fdb     mi_quit
                fcb     MENU_ACTION
                fdb     act_quit

m_run           fcb     12,56
                fdb     35,89
                fcb     VERTICAL|4
                fdb     mi_run
                fcb     MENU_ACTION
                fdb     act_run
                fdb     mi_list
                fcb     MENU_ACTION
                fdb     act_list
                fdb     mi_edit
                fcb     MENU_ACTION
                fdb     act_edit
                fdb     mi_cls
                fcb     MENU_ACTION
                fdb     act_cls

m_view          fcb     12,34
                fdb     55,100
                fcb     VERTICAL|2
                fdb     mi_w40
                fcb     MENU_ACTION
                fdb     act_w40
                fdb     mi_w64
                fcb     MENU_ACTION
                fdb     act_w64

mt_tiger        fcb     127,0           ; TIGER OS logo glyph ($7F)
mt_file         fcn     "file"
mt_run          fcn     "run"
mt_view         fcn     "view"
mi_about        fcn     "About TigerBASIC"
mi_new          fcn     "New"
mi_open         fcn     "Open..."
mi_save         fcn     "Save..."
mi_demo         fcn     "Load Demo"
mi_quit         fcn     "Quit"
mi_run          fcn     "Run"
mi_list         fcn     "List"
mi_edit         fcn     "Edit"
mi_cls          fcn     "Clear"
mi_w40          fcn     "Width 40"
mi_w64          fcn     "Width 64"

act_about       jsr     GotoFirstMenu
                leax    s_about1,pcr
                stx     <r5
                leax    s_about2,pcr
                stx     <r6
                leax    dlg_about,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_new         jsr     GotoFirstMenu
                lbsr    prog_clear
                lbsr    con_clear
                leax    s_cleared,pcr
                lbsr    con_puts
                lbsr    con_prompt
                rts

act_demo        jsr     GotoFirstMenu
                lbsr    prog_load_demo
                lbsr    con_clear
                leax    s_demoload,pcr
                lbsr    con_puts
                lbsr    prog_list
                lbsr    con_prompt
                rts

act_w40         jsr     GotoFirstMenu
                clr     con_wide,pcr
                bra     act_w_go
act_w64         jsr     GotoFirstMenu
                lda     #1
                sta     con_wide,pcr
act_w_go        lbsr    con_clear
                lbsr    con_prompt
                rts

act_quit        jsr     GotoFirstMenu
                tst     snd_isopen,pcr
                beq     aq_go
                SOUND   SN_CLOSE
aq_go           jmp     EnterDeskTop

act_open        jsr     GotoFirstMenu
                leax    s_open_ttl,pcr
                lbsr    ask_filename
                bcs     ao_x
                lbsr    con_nl
                leax    fname_buf,pcr
                lbsr    do_load_file
                lbsr    con_prompt
ao_x            rts

act_save        jsr     GotoFirstMenu
                leax    s_save_ttl,pcr
                lbsr    ask_filename
                bcs     asv_x
                lbsr    con_nl
                leax    fname_buf,pcr
                lbsr    do_save_file
                lbsr    con_prompt
asv_x           rts

; Prompt for filename into fname_buf (X = title string) -> Carry=1 if cancelled
ask_filename    stx     <r6
                clr     fname_buf,pcr
                leax    fname_buf,pcr
                stx     <r5
                leax    dlg_fname,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     sysDBData
                cmpa    #OK
                bne     af_can
                tst     fname_buf,pcr
                beq     af_can
                andcc   #~1
                rts
af_can          orcc    #1
                rts

dlg_fname       fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,20,r6
                fcb     DBGETSTRING,12,38,r5,16
                fcb     OK,2,72
                fcb     CANCEL,12,72
                fcb     0

act_run         jsr     GotoFirstMenu
                lbsr    con_nl
                lbsr    run_prog
                lbsr    con_prompt
                rts

act_list        jsr     GotoFirstMenu
                lbsr    con_nl
                lbsr    prog_list
                lbsr    con_prompt
                rts

act_cls         jsr     GotoFirstMenu
                lbsr    con_clear
                lbsr    con_prompt
                rts

act_edit        jsr     GotoFirstMenu
                lbsr    editor_run
                lbsr    con_prompt
                rts

;----------------------------------------------------------------------
; Full-Screen BASIC Program Editor (EDIT command or run > Edit)
;----------------------------------------------------------------------
ED_ROWS         equ     15

editor_run      clr     ed_top,pcr
                clr     ed_cur,pcr
ed_redraw       lbsr    ed_count        ; ed_cnt = total lines
                lda     ed_cnt,pcr
                beq     ed_cl_ok
                deca
                cmpa    ed_cur,pcr
                bhs     ed_cl_ok
                sta     ed_cur,pcr
ed_cl_ok        lda     ed_cur,pcr
                cmpa    ed_top,pcr
                bhs     ed_chk_bot
                sta     ed_top,pcr
ed_chk_bot      lda     ed_top,pcr
                adda    #ED_ROWS-1
                cmpa    ed_cur,pcr
                bhs     ed_paint
                lda     ed_cur,pcr
                suba    #ED_ROWS-1
                sta     ed_top,pcr

ed_paint        lbsr    con_clear
                ; Header row at CON_TOP (inverted bar)
                leax    s_ed_hdr,pcr
                lbsr    con_puts
                lda     #CON_TOP
                sta     <r2L
                adda    #9
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     InvertRectangle

                ; Draw up to ED_ROWS program lines starting at ed_top
                tst     ed_cnt,pcr
                bne     ed_list
                lda     #CON_TOP+CON_LH
                sta     con_y,pcr
                lbsr    con_set_lm
                leax    s_ed_empty,pcr
                lbsr    con_puts
                bra     ed_foot

ed_list         lda     ed_top,pcr
                lbsr    ed_nth_rec      ; X = record at ed_top
                clr     ed_row,pcr
ed_row_lp       ldd     ,x
                cmpd    #$FFFF
                beq     ed_foot
                lda     ed_row,pcr
                cmpa    #ED_ROWS
                bhs     ed_foot
                ldb     #CON_LH
                mul
                addb    #CON_TOP+CON_LH
                stb     con_y,pcr
                lbsr    con_set_lm
                pshs    x
                lbsr    detok_to_buf    ; inbuf = detokenized line
                ; Truncate to fit 1 screen row (38 chars in 40-col, 62 in 64-col)
                ldb     #38
                tst     con_wide,pcr
                beq     ed_tr
                ldb     #62
ed_tr           cmpb    in_len,pcr
                bhs     ed_drw
                leax    inbuf,pcr
                clr     b,x
ed_drw          leax    inbuf,pcr
                lbsr    con_puts
                ; Highlight if this row is ed_cur
                lda     ed_top,pcr
                adda    ed_row,pcr
                cmpa    ed_cur,pcr
                bne     ed_nohi
                lda     con_y,pcr
                sta     <r2L
                adda    #9
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     InvertRectangle
ed_nohi         puls    x
                ldb     2,x
                abx
                leax    3,x
                inc     ed_row,pcr
                bra     ed_row_lp

ed_foot         lda     #CON_TOP+((CON_ROWS-1)*CON_LH)
                sta     con_y,pcr
                lbsr    con_set_lm
                leax    s_ed_foot,pcr
                lbsr    con_puts

ed_key_lp       jsr     GetNextChar
                tsta
                beq     ed_key_lp
                cmpa    #KEY_ESC
                beq     ed_exit
                cmpa    #KEY_STOP
                beq     ed_exit
                cmpa    #'q'
                beq     ed_exit
                cmpa    #'Q'
                beq     ed_exit
                cmpa    #KEY_UP
                beq     ed_up
                cmpa    #'k'
                beq     ed_up
                cmpa    #'K'
                beq     ed_up
                cmpa    #KEY_DOWN
                beq     ed_dn
                cmpa    #'j'
                beq     ed_dn
                cmpa    #'J'
                beq     ed_dn
                cmpa    #CR
                beq     ed_edit_cur
                cmpa    #'n'
                beq     ed_new_ln
                cmpa    #'N'
                beq     ed_new_ln
                cmpa    #KEY_INSERT
                beq     ed_new_ln
                cmpa    #BACKSPACE
                beq     ed_del_cur
                cmpa    #KEY_DELETE
                beq     ed_del_cur
                cmpa    #'d'
                beq     ed_del_cur
                cmpa    #'D'
                beq     ed_del_cur
                cmpa    #'r'
                beq     ed_run_prg
                cmpa    #'R'
                beq     ed_run_prg
                bra     ed_key_lp

ed_exit         lbra    con_clear

ed_run_prg      lbsr    con_clear
                lbra    run_prog

ed_up           tst     ed_cur,pcr
                lbeq    ed_key_lp
                dec     ed_cur,pcr
                lbra    ed_redraw

ed_dn           lda     ed_cur,pcr
                inca
                cmpa    ed_cnt,pcr
                lbhs    ed_key_lp
                sta     ed_cur,pcr
                lbra    ed_redraw

ed_del_cur      tst     ed_cnt,pcr
                lbeq    ed_key_lp
                lda     ed_cur,pcr
                lbsr    ed_nth_rec
                ldd     ,x
                lbsr    prog_delete
                lbra    ed_redraw

ed_new_ln       clr     in_len,pcr
                clr     inbuf,pcr
                bra     ed_inline

ed_edit_cur     tst     ed_cnt,pcr
                lbeq    ed_key_lp
                lda     ed_cur,pcr
                lbsr    ed_nth_rec
                lbsr    detok_to_buf

ed_inline       ; Clear bottom row and edit inbuf synchronously
                clra
                jsr     SetPattern
                lda     #CON_TOP+((CON_ROWS-1)*CON_LH)
                sta     con_y,pcr
                sta     <r2L
                lda     #SCR_H-1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     Rectangle
                lbsr    con_set_lm
                leax    inbuf,pcr
                lbsr    con_puts
                lbsr    draw_cursor

edi_lp          jsr     GetNextChar
                tsta
                beq     edi_lp
                cmpa    #KEY_ESC
                lbeq    ed_redraw
                cmpa    #KEY_STOP
                lbeq    ed_redraw
                cmpa    #CR
                beq     edi_save
                cmpa    #BACKSPACE
                beq     edi_bs
                cmpa    #KEY_DELETE
                beq     edi_bs
                cmpa    #$20
                blo     edi_lp
                cmpa    #$7E
                bhi     edi_lp
                ldb     in_len,pcr
                cmpb    #INBUF_CAP-1
                bhs     edi_lp
                pshs    a
                lbsr    erase_cursor
                puls    a
                leax    inbuf,pcr
                ldb     in_len,pcr
                sta     b,x
                inc     in_len,pcr
                lbsr    con_putc
                lbsr    draw_cursor
                bra     edi_lp
edi_bs          lbsr    gk_bs
                bra     edi_lp

edi_save        lbsr    erase_cursor
                leax    inbuf,pcr
                ldb     in_len,pcr
                clr     b,x
                lbsr    skip_ws
                lda     ,x
                lbeq    ed_redraw
                lbsr    is_digit
                lbcc    ed_redraw       ; require line number
                lbsr    parse_uint
                std     tmp_lnum,pcr
                lbsr    skip_ws
                lda     ,x
                bne     edis_ins
                ldd     tmp_lnum,pcr
                lbsr    prog_delete
                lbra    ed_redraw
edis_ins        lbsr    tokenize_line
                ldd     tmp_lnum,pcr
                lbsr    prog_insert
                ; Keep cursor on tmp_lnum
                lbsr    ed_find_lnum
                lbra    ed_redraw

; Count lines in progbuf -> ed_cnt
ed_count        clr     ed_cnt,pcr
                leax    progbuf,pcr
edc_l           ldd     ,x
                cmpd    #$FFFF
                beq     edc_x
                inc     ed_cnt,pcr
                ldb     2,x
                abx
                leax    3,x
                bra     edc_l
edc_x           rts

; Return X = pointer to A-th record in progbuf
ed_nth_rec      leax    progbuf,pcr
                tsta
                beq     enr_x
enr_l           ldb     2,x
                abx
                leax    3,x
                deca
                bne     enr_l
enr_x           rts

; Set ed_cur to index of tmp_lnum (if found)
ed_find_lnum    clr     ed_cur,pcr
                leax    progbuf,pcr
efl_l           ldd     ,x
                cmpd    #$FFFF
                beq     efl_x
                cmpd    tmp_lnum,pcr
                beq     efl_x
                inc     ed_cur,pcr
                ldb     2,x
                abx
                leax    3,x
                bra     efl_l
efl_x           rts

; Detokenize record X into inbuf, setting in_len
detok_to_buf    pshs    x,y,u
                leay    inbuf,pcr       ; Y = write cursor
                ldd     ,x              ; line number
                lbsr    buf_putdec
                lda     #' '
                bsr     dtb_put
                ldx     ,s
                leax    3,x
dtb_l           lda     ,x+
                beq     dtb_done
                bpl     dtb_chr
                ; Token >= $80
                pshs    x
                leax    tok_table,pcr
dtb_fnd         ldb     ,x+
                beq     dtb_unk
                stb     tmp_tok,pcr
                cmpa    tmp_tok,pcr
                beq     dtb_tok
dtb_sk          tst     ,x+
                bne     dtb_sk
                bra     dtb_fnd
dtb_tok         lda     ,x+
                beq     dtb_unk
                bsr     dtb_put
                bra     dtb_tok
dtb_unk         puls    x
                bra     dtb_l
dtb_chr         bsr     dtb_put
                bra     dtb_l
dtb_done        clr     ,y
                tfr     y,d
                leax    inbuf,pcr
                pshs    x
                subd    ,s++
                stb     in_len,pcr
                puls    x,y,u,pc

dtb_put         pshs    d,x
                tfr     y,d
                leax    inbuf+INBUF_CAP-1,pcr
                pshs    x
                cmpd    ,s++
                bhs     dtbp_x
                lda     ,s
                sta     ,y+
dtbp_x          puls    d,x,pc

; Write unsigned D in decimal at Y, advancing Y
buf_putdec      pshs    d,x
                leax    buf_p10,pcr
                clr     tmp_len,pcr     ; leading-zero flag
bpd_d           ldb     #'0'
bpd_s           subd    ,x
                bcs     bpd_n
                incb
                bra     bpd_s
bpd_n           addd    ,x++
                cmpb    #'0'
                bne     bpd_w
                tst     tmp_len,pcr
                beq     bpd_sk
bpd_w           inc     tmp_len,pcr
                pshs    a
                tfr     b,a
                bsr     dtb_put
                puls    a
bpd_sk          cmpx    #buf_p10+8
                blo     bpd_d
                addb    #'0'
                pshs    a
                tfr     b,a
                bsr     dtb_put
                puls    a
                puls    d,x,pc

buf_p10         fdb     10000,1000,100,10
s_ed_hdr        fcn     "EDIT: Ent=Edit N=New Del=Rm Esc=Exit"
s_ed_empty      fcn     "(empty - press N to add a line)"
s_ed_foot       fcn     "Up/Dn=Select  R=Run  Q/Esc=Exit"

dlg_about       fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,24,r5
                fcb     DBVARSTR,12,40,r6
                fcb     OK,2,72
                fcb     0

dlg_user        fcb     DEF_DB_POS|1
                fcb     DBVARSTR,14,34,r5
                fcb     OK,2,72
                fcb     0

;----------------------------------------------------------------------
; Console Output & Line Editor
;----------------------------------------------------------------------
con_set_lm      ldd     #CON_LM
                tst     con_wide,pcr
                beq     csl_ok
                ldd     #0
csl_ok          std     con_x,pcr
                rts

con_set_font    tst     con_wide,pcr
                beq     csf_sys
                leax    tiger4_rec,pcr
                stx     <r0
                jmp     LoadCharSet
csf_sys         jmp     UseSystemFont

con_end_font    tst     con_wide,pcr
                beq     cef_x
                jmp     UseSystemFont
cef_x           rts

con_clear       clra
                jsr     SetPattern
                lda     #CON_TOP
                sta     <r2L
                lda     #SCR_H-1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     Rectangle
                lda     #CON_TOP
                sta     con_y,pcr
                bra     con_set_lm

con_prompt      clr     in_len,pcr
                leax    s_prompt,pcr
                lbsr    con_puts
                lbsr    draw_cursor
                rts

draw_cursor     lda     con_y,pcr
                adda    #8
                sta     <r2L
                sta     <r2H
                ldd     con_x,pcr
                std     <r3
                addd    #4
                std     <r4
                lda     #1
                jsr     SetPattern
                jmp     Rectangle

erase_cursor    lda     con_y,pcr
                adda    #8
                sta     <r2L
                sta     <r2H
                ldd     con_x,pcr
                std     <r3
                addd    #5
                std     <r4
                clra
                jsr     SetPattern
                jmp     Rectangle

con_nl          pshs    d,x,y,u
                lbsr    con_set_lm
                lda     con_y,pcr
                adda    #CON_LH
                cmpa    #CON_BOT
                blo     cnl_ok
                lbsr    con_scroll
                lda     #CON_TOP+((CON_ROWS-1)*CON_LH)
cnl_ok          sta     con_y,pcr
                puls    d,x,y,u,pc

; Scroll the console up one line. The pointer is taken off first
; (TempHideMouse: back when the main loop is idle) so its image is not
; copied up with the text and its save-under is not stale. Copies words,
; ending on an address: no counter in D for the data to clobber.
con_scroll      jsr     TempHideMouse
                ldx     #SCREEN+(CON_TOP*32)
                leay    CON_LH*32,x
cs_cp           ldd     ,y++
                std     ,x++
                cmpx    #SCREEN+((CON_BOT-CON_LH)*32)
                blo     cs_cp
                pshs    cc              ; (0.789) the rows copied up, for a
                orcc    #$50            ;   colour desk on a Color Computer 3
                ldd     #CON_TOP*256+CON_BOT-CON_LH-1
                jsr     g_dirty
                puls    cc
                clra
                jsr     SetPattern
                lda     #CON_BOT-CON_LH
                sta     <r2L
                lda     #SCR_H-1
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jmp     Rectangle

con_puts        pshs    x,y,u
                lbsr    con_set_font
                ldx     ,s
                stx     <r0
                ldd     con_x,pcr
                std     <r11
                lda     con_y,pcr
                adda    #7
                sta     <r1H
                jsr     PutString
                lbsr    con_end_font
                ldd     <r11
                tst     con_wide,pcr
                bne     cps_w64
                cmpd    #CON_RM
                bra     cps_chk
cps_w64         cmpd    #253
cps_chk         blo     cps_ok
                lbsr    con_nl
                bra     cps_x
cps_ok          std     con_x,pcr
cps_x           puls    x,y,u,pc

con_putc        pshs    a,x
                cmpa    #CR
                beq     cpc_nl
                cmpa    #LF
                beq     cpc_nl
                sta     tmp_ch,pcr
                clr     tmp_ch+1,pcr
                ldd     con_x,pcr
                tst     con_wide,pcr
                bne     cpc_w64
                cmpd    #CON_RM-6
                bra     cpc_chk
cpc_w64         cmpd    #253
cpc_chk         blo     cpc_go
                lbsr    con_nl
cpc_go          leax    tmp_ch,pcr
                lbsr    con_puts
                puls    a,x,pc
cpc_nl          lbsr    con_nl
                puls    a,x,pc

con_putdec      pshs    d,x,y,u
                tsta
                bpl     cpd_pos
                pshs    d
                lda     #'-'
                lbsr    con_putc
                puls    d
                nega
                negb
                sbca    #0
cpd_pos         std     ,s
                lbsr    con_set_font
                ldd     ,s
                std     <r0
                ldd     con_x,pcr
                std     <r11
                lda     con_y,pcr
                adda    #7
                sta     <r1H
                lda     #$C0            ; left-justified, suppress leading zeroes
                jsr     PutDecimal
                lbsr    con_end_font
                ldd     <r11
                std     con_x,pcr
                puls    d,x,y,u,pc

;----------------------------------------------------------------------
; Keyboard Input Handler (Interactive Editor)
;----------------------------------------------------------------------
gb_key          lda     keyData
                cmpa    #CR
                lbeq    gk_enter
                cmpa    #BACKSPACE
                beq     gk_bs
                cmpa    #KEY_DELETE
                beq     gk_bs
                cmpa    #$20
                blo     gk_done
                cmpa    #$7E
                bhi     gk_done
                ldb     in_len,pcr
                cmpb    #INBUF_CAP-1
                bhs     gk_done
                pshs    a
                lbsr    erase_cursor
                puls    a
                leax    inbuf,pcr
                ldb     in_len,pcr
                sta     b,x
                inc     in_len,pcr
                lbsr    con_putc
                lbsr    draw_cursor
gk_done         rts

gk_bs           ldb     in_len,pcr
                beq     gk_done
                lbsr    erase_cursor
                dec     in_len,pcr
                ldd     con_x,pcr
                tst     con_wide,pcr
                bne     gkb_64
                subd    #6
                cmpd    #CON_LM
                bhs     gk_bs_x
                ldd     #CON_LM
                bra     gk_bs_x
gkb_64          subd    #4
                bpl     gk_bs_x
                ldd     #0
gk_bs_x         std     con_x,pcr
                clra
                jsr     SetPattern
                lda     con_y,pcr
                sta     <r2L
                adda    #9
                sta     <r2H
                ldd     con_x,pcr
                std     <r3
                addd    #7
                std     <r4
                jsr     Rectangle
                lbsr    draw_cursor
                rts

gk_enter        lbsr    erase_cursor
                leax    inbuf,pcr
                ldb     in_len,pcr
                clr     b,x
                lbsr    con_nl
                lbsr    process_line
                lbsr    con_prompt
                rts

; Read a line synchronously during INPUT -> inbuf (null-terminated)
; Carry=1 if aborted with ESC/STOP
read_input_line clr     in_len,pcr
                lbsr    draw_cursor
ril_loop        jsr     GetNextChar
                tsta
                beq     ril_loop
                cmpa    #KEY_ESC
                beq     ril_brk
                cmpa    #KEY_STOP
                beq     ril_brk
                cmpa    #CR
                beq     ril_done
                cmpa    #BACKSPACE
                beq     ril_bs
                cmpa    #KEY_DELETE
                beq     ril_bs
                cmpa    #$20
                blo     ril_loop
                cmpa    #$7E
                bhi     ril_loop
                ldb     in_len,pcr
                cmpb    #INBUF_CAP-1
                bhs     ril_loop
                pshs    a
                lbsr    erase_cursor
                puls    a
                leax    inbuf,pcr
                ldb     in_len,pcr
                sta     b,x
                inc     in_len,pcr
                lbsr    con_putc
                lbsr    draw_cursor
                bra     ril_loop
ril_bs          lbsr    gk_bs
                bra     ril_loop
ril_done        lbsr    erase_cursor
                leax    inbuf,pcr
                ldb     in_len,pcr
                clr     b,x
                lbsr    con_nl
                andcc   #~1
                rts
ril_brk         lbsr    erase_cursor
                lbsr    con_nl
                orcc    #1
                rts

;----------------------------------------------------------------------
; Tokenizer & Detokenizer
;----------------------------------------------------------------------
; Tokenize ASCII line at X -> tokbuf (null-terminated), X = tokbuf
tokenize_line   leay    tokbuf,pcr
                sty     tok_out,pcr
                clr     tok_rem,pcr
                ldb     #TOKBUF_CAP-1
                stb     tok_cnt,pcr
tl_loop         lda     ,x
                lbeq    tl_done
                tst     tok_rem,pcr
                bne     tl_copy
                cmpa    #'"'
                beq     tl_str
                cmpa    #$27            ; ' comment
                beq     tl_squote
                ; Try matching token table
                lbsr    tok_match
                bcc     tl_copy
                ; Matched token A, X already advanced past keyword
                lbsr    tok_emit
                cmpa    #TOK_REM
                bne     tl_loop
                inc     tok_rem,pcr
                bra     tl_loop
tl_squote       lda     #TOK_REM
                lbsr    tok_emit
                leax    1,x
                inc     tok_rem,pcr
                bra     tl_loop
tl_str          lda     ,x+
                lbsr    tok_emit
tl_str_l        lda     ,x
                beq     tl_done
                leax    1,x
                lbsr    tok_emit
                cmpa    #'"'
                bne     tl_str_l
                bra     tl_loop
tl_copy         lda     ,x+
                lbsr    tok_emit
                bra     tl_loop
tl_done         ldy     tok_out,pcr
                clr     ,y
                leax    tokbuf,pcr
                rts

tok_emit        tst     tok_cnt,pcr
                beq     te_skip
                dec     tok_cnt,pcr
                ldy     tok_out,pcr
                sta     ,y+
                sty     tok_out,pcr
te_skip         rts

; Match X against tok_table -> Carry=1, A=token, X advanced
tok_match       leay    tok_table,pcr
tm_next         lda     ,y+
                beq     tm_no
                sta     tmp_tok,pcr
                pshs    x
tm_cmp          lda     ,y+
                beq     tm_end
                ldb     ,x+
                exg     a,b
                lbsr    to_upper
                pshs    b
                cmpa    ,s+
                beq     tm_cmp
                ; mismatch: advance Y to 0
tm_sk           lda     ,y+
                bne     tm_sk
                puls    x
                bra     tm_next
tm_end          ; Ensure next char in X is not alphanumeric
                lda     ,x
                lbsr    to_upper
                cmpa    #'A'
                blo     tm_d
                cmpa    #'Z'
                bls     tm_fail
tm_d            cmpa    #'0'
                blo     tm_ok
                cmpa    #'9'
                bls     tm_fail
tm_ok           leas    2,s             ; drop saved X, keep advanced X
                lda     tmp_tok,pcr
                orcc    #1
                rts
tm_fail         puls    x
                bra     tm_next
tm_no           andcc   #~1
                rts

; Print tokenized string at X to console
detok_print     lda     ,x+
                beq     dp_done
                bpl     dp_chr
                ; Token >= $80: find in tok_table
                pshs    x
                leay    tok_table,pcr
dp_find         ldb     ,y+
                beq     dp_unk
                stb     tmp_tok,pcr
                cmpa    tmp_tok,pcr
                beq     dp_found
dp_sk           tst     ,y+
                bne     dp_sk
                bra     dp_find
dp_found        tfr     y,x
                lbsr    con_puts
                puls    x
                bra     detok_print
dp_unk          puls    x
                bra     detok_print
dp_chr          lbsr    con_putc
                bra     detok_print
dp_done         rts

;----------------------------------------------------------------------
; Line Processing: Numbered Line or Immediate Command
;----------------------------------------------------------------------
process_line    leax    inbuf,pcr
                lbsr    skip_ws
                lda     ,x
                beq     pl_done
                lbsr    is_digit
                bcc     pl_imm
                lbsr    parse_uint
                std     tmp_lnum,pcr
                lbsr    skip_ws
                lda     ,x
                bne     pl_ins
                ldd     tmp_lnum,pcr
                lbra    prog_delete
pl_ins          lbsr    tokenize_line
                ldd     tmp_lnum,pcr
                lbra    prog_insert
pl_imm          leay    kw_run,pcr
                lbsr    match_kw
                bcs     pi_run
                leay    kw_list,pcr
                lbsr    match_kw
                bcs     pi_list
                leay    kw_new,pcr
                lbsr    match_kw
                bcs     pi_new
                leay    kw_demo,pcr
                lbsr    match_kw
                bcs     pi_demo
                leay    kw_edit,pcr
                lbsr    match_kw
                bcs     pi_edit
                leay    kw_quit,pcr
                lbsr    match_kw
                bcs     pi_quit
                lbsr    tokenize_line
                lbra    exec_line_ptr
pl_done         rts

pi_run          lbra    run_prog
pi_list         lbra    prog_list
pi_new          lbsr    prog_clear
                leax    s_cleared,pcr
                lbra    con_puts
pi_demo         lbsr    prog_load_demo
                leax    s_demoload,pcr
                lbra    con_puts
pi_edit         lbra    editor_run
pi_quit         jmp     EnterDeskTop

;----------------------------------------------------------------------
; Program Storage (sorted: lnum.w, len.b, tokenized..., 0; $FFFF end)
;----------------------------------------------------------------------
prog_clear      leax    progbuf,pcr
                ldd     #$FFFF
                std     ,x
                stx     prog_end,pcr
                rts

prog_find       leax    progbuf,pcr
pf_l            ldy     ,x
                cmpy    #$FFFF
                beq     pf_no
                cmpy    tmp_lnum,pcr
                beq     pf_yes
                bhi     pf_no
                ldb     2,x
                abx
                leax    3,x
                bra     pf_l
pf_yes          orcc    #1
                rts
pf_no           andcc   #~1
                rts

prog_delete     std     tmp_lnum,pcr
                lbsr    prog_find
                bcc     pd_done
                ldb     2,x
                addb    #3
                clra
                tfr     x,y
                leay    d,y
pd_cp           ldd     ,y
                std     ,x
                cmpd    #$FFFF
                beq     pd_upd
                ldb     2,y
                addb    #3
                clra
                tfr     d,u
pd_b            lda     ,y+
                sta     ,x+
                leau    -1,u
                bne     pd_b
                bra     pd_cp
pd_upd          stx     prog_end,pcr
pd_done         rts

prog_insert     std     tmp_lnum,pcr
                stx     tmp_ptr,pcr
                lbsr    prog_delete
                ldx     tmp_ptr,pcr
                clrb
pi_len          incb
                lda     ,x+
                bne     pi_len
                stb     tmp_len,pcr
                ldd     prog_end,pcr
                leay    progbuf+PROG_CAP-6,pcr
                pshs    y
                cmpd    ,s++
                bhs     pi_full
                ldd     tmp_lnum,pcr
                lbsr    prog_find
                stx     ins_pt,pcr
                ldb     tmp_len,pcr
                addb    #3
                clra
                std     rec_sz,pcr
                ldy     prog_end,pcr
                leay    2,y
                tfr     y,u
                pshs    x
                tfr     u,x
                ldd     rec_sz,pcr
                leay    d,x
                stx     src_end,pcr
                ldd     prog_end,pcr
                addd    rec_sz,pcr
                std     prog_end,pcr
                puls    x
                ldu     src_end,pcr
pi_sh           cmpu    ins_pt,pcr
                bls     pi_wr
                lda     ,-u
                sta     ,-y
                bra     pi_sh
pi_wr           ldx     ins_pt,pcr
                ldd     tmp_lnum,pcr
                std     ,x++
                lda     tmp_len,pcr
                sta     ,x+
                ldy     tmp_ptr,pcr
pi_cp           lda     ,y+
                sta     ,x+
                bne     pi_cp
                rts
pi_full         leax    s_full,pcr
                lbra    con_puts

prog_list       leax    progbuf,pcr
pl_l            ldd     ,x
                cmpd    #$FFFF
                beq     pl_x
                pshs    x
                lbsr    con_putdec
                lda     #' '
                lbsr    con_putc
                ldx     ,s
                leax    3,x
                lbsr    detok_print
                lbsr    con_nl
                puls    x
                ldb     2,x
                abx
                leax    3,x
                bra     pl_l
pl_x            rts

prog_load_demo  lbsr    prog_clear
                leax    demo_lines,pcr
pld_l           ldd     ,x++
                cmpd    #$FFFF
                beq     pld_x
                std     tmp_lnum,pcr
                pshs    x
                lbsr    tokenize_line
                ldd     tmp_lnum,pcr
                lbsr    prog_insert
                puls    x
pld_sk          lda     ,x+
                bne     pld_sk
                bra     pld_l
pld_x           rts

demo_lines      fdb     10
                fcn     "CLS : SYSINFO 0,W"
                fdb     20
                fcc     /FONT 1 : PRINT "TIGERBASIC GUI DEMO" : FONT 0/
                fcb     0
                fdb     30
                fcn     "FOR I=1 TO 4"
                fdb     32
                fcn     "PATTERN I"
                fdb     34
                fcn     "FRECT 20*I,32,20*I+16,64"
                fdb     36
                fcn     "RECT 20*I,32,20*I+16,64"
                fdb     38
                fcn     "NEXT I"
                fdb     40
                fcc     /BUTTON "Hello!",20,76,100 : BUTTON "Beep",90,76,120/
                fcb     0
                fdb     50
                fcc     |SETPOS 4,100 : PRINT "Click buttons/menu; ESC=exit"|
                fcb     0
                fdb     60
                fcc     /MENU "demo","About",100,"Beep",120/
                fcb     0
                fdb     70
                fcn     "MAINLOOP"
                fdb     100
                fcc     /DIALOG "Stage 4 GUI works!" : END/
                fcb     0
                fdb     120
                fcn     "SOUND 40,12 : END"
                fdb     $FFFF

;----------------------------------------------------------------------
; Interpreter Execution Engine
;----------------------------------------------------------------------
run_init        ; Reset vars, strings, arrays, stacks, DATA ptr
                leax    vars,pcr
                ldb     #52
ri_zv           clr     ,x+
                decb
                bne     ri_zv
                leax    str_vars,pcr
                ldd     #STR_POOL_SZ
ri_zs           clr     ,x+
                subd    #1
                bne     ri_zs
                leax    arr_meta,pcr
                ldb     #26*4
ri_za           clr     ,x+
                decb
                bne     ri_za
                clr     arr_used,pcr
                clr     arr_used+1,pcr
                clr     gosub_sp,pcr
                clr     for_sp,pcr
                clr     loop_sp,pcr
                clr     btn_cnt,pcr
                clr     stop_flag,pcr
                clr     jump_flag,pcr
                leax    progbuf,pcr
                stx     data_rec,pcr
                ldd     #0
                std     data_ptr,pcr
                rts

run_prog        lbsr    run_init
                leax    progbuf,pcr
                stx     cur_rec,pcr
rp_loop         tst     stop_flag,pcr
                bne     rp_done
                jsr     GetNextChar
                tsta
                beq     rp_nok
                cmpa    #KEY_ESC
                beq     rp_brk
                cmpa    #KEY_STOP
                beq     rp_brk
rp_nok          ldx     cur_rec,pcr
                ldd     ,x
                cmpd    #$FFFF
                beq     rp_done
                leax    3,x
                bra     rp_ex
rp_resume       ldx     pc_ptr,pcr
rp_ex           lbsr    exec_line_ptr
                tst     stop_flag,pcr
                bne     rp_done
                lda     jump_flag,pcr
                beq     rp_next
                clr     jump_flag,pcr
                cmpa    #2
                beq     rp_resume
                bra     rp_loop
rp_next         ldx     cur_rec,pcr
                ldb     2,x
                abx
                leax    3,x
                stx     cur_rec,pcr
                bra     rp_loop
rp_brk          leax    s_break,pcr
                lbsr    con_puts
rp_done         rts

exec_line_ptr   stx     pc_ptr,pcr
el_loop         ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                beq     el_done
                cmpa    #':'
                bne     el_stmt
                leax    1,x
                stx     pc_ptr,pcr
                bra     el_loop
el_stmt         stx     pc_ptr,pcr
                lbsr    exec_stmt
                tst     stop_flag,pcr
                bne     el_done
                tst     jump_flag,pcr
                bne     el_done
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #':'
                bne     el_done
                leax    1,x
                stx     pc_ptr,pcr
                bra     el_loop
el_done         rts

exec_stmt       ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                lbeq    es_ret
                lbpl    es_ident
                leax    1,x
                stx     pc_ptr,pcr
                cmpa    #TOK_REM
                lbeq    es_rem
                cmpa    #TOK_DATA
                lbeq    es_rem
                cmpa    #TOK_PRINT
                lbeq    st_print
                cmpa    #TOK_INPUT
                lbeq    st_input
                cmpa    #TOK_CLS
                lbeq    st_cls
                cmpa    #TOK_LET
                lbeq    st_let
                cmpa    #TOK_DIM
                lbeq    st_dim
                cmpa    #TOK_READ
                lbeq    st_read
                cmpa    #TOK_RESTORE
                lbeq    st_restore
                cmpa    #TOK_GOTO
                lbeq    st_goto
                cmpa    #TOK_GOSUB
                lbeq    st_gosub
                cmpa    #TOK_RETURN
                lbeq    st_return
                cmpa    #TOK_FOR
                lbeq    st_for
                cmpa    #TOK_NEXT
                lbeq    st_next
                cmpa    #TOK_WHILE
                lbeq    st_while
                cmpa    #TOK_WEND
                lbeq    st_wend
                cmpa    #TOK_LOOP
                lbeq    st_wend
                cmpa    #TOK_REPEAT
                lbeq    st_repeat
                cmpa    #TOK_UNTIL
                lbeq    st_until
                cmpa    #TOK_IF
                lbeq    st_if
                cmpa    #TOK_END
                lbeq    st_end
                cmpa    #TOK_STOP
                lbeq    st_end
                cmpa    #TOK_PATTERN
                lbeq    st_pattern
                cmpa    #TOK_FRECT
                lbeq    st_frect
                cmpa    #TOK_RECT
                lbeq    st_rect
                cmpa    #TOK_LINE
                lbeq    st_line
                cmpa    #TOK_DIALOG
                lbeq    st_dialog
                cmpa    #TOK_LOAD
                lbeq    st_load
                cmpa    #TOK_SAVE
                lbeq    st_save
                cmpa    #TOK_SYSINFO
                lbeq    st_sysinfo
                cmpa    #TOK_SETPOS
                lbeq    st_setpos
                cmpa    #TOK_INVRECT
                lbeq    st_invrect
                cmpa    #TOK_WINDOW
                lbeq    st_window
                cmpa    #TOK_FONT
                lbeq    st_font
                cmpa    #TOK_BUTTON
                lbeq    st_button
                cmpa    #TOK_MENU
                lbeq    st_menu
                cmpa    #TOK_MAINLOOP
                lbeq    st_mainloop
                cmpa    #TOK_SOUND
                lbeq    st_sound
                cmpa    #TOK_SAY
                lbeq    st_say
                cmpa    #TOK_VALLOC
                lbeq    st_valloc
                cmpa    #TOK_VPOKE
                lbeq    st_vpoke
                lbra    syn_err

es_ident        stx     pc_ptr,pcr
                lbra    st_let

es_rem          lda     ,x+
                bne     es_rem
                leax    -1,x
                stx     pc_ptr,pcr
es_ret          rts

;----------------------------------------------------------------------
; Statements: LET / DIM / READ / RESTORE / INPUT / PRINT
;----------------------------------------------------------------------
st_let          ldx     pc_ptr,pcr
                lbsr    skip_ws
                lbsr    parse_var
                lbcc    syn_err
                pshs    a
                lda     ,x
                cmpa    #'$'
                beq     sl_str
                cmpa    #'('
                beq     sl_arr
                ; Scalar integer var = expr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #'='
                lbne    syn_err_p
                stx     pc_ptr,pcr
                lbsr    eval_expr
                tfr     d,x
                puls    a
                lbra    set_var

sl_str          leax    1,x
                lbsr    skip_ws
                lda     ,x+
                cmpa    #'='
                lbne    syn_err_p
                stx     pc_ptr,pcr
                lbsr    eval_str        ; X = string result
                puls    a
                lbra    set_str_var

sl_arr          leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_expr       ; index -> D
                pshs    d
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #')'
                bne     sl_arr_err
                lbsr    skip_ws
                lda     ,x+
                cmpa    #'='
                bne     sl_arr_err
                stx     pc_ptr,pcr
                lbsr    eval_expr       ; value -> D
                tfr     d,y             ; Y = value
                puls    d               ; D = index
                tfr     d,x             ; X = index
                puls    a               ; A = var (0..25)
                lbra    set_arr
sl_arr_err      puls    d
                puls    a
                lbra    syn_err

syn_err_p       puls    a
syn_err         leax    s_synerr,pcr
                lbsr    con_puts
                lda     #1
                sta     stop_flag,pcr
                rts

; DIM A(n) [, B(m) ...]
st_dim          ldx     pc_ptr,pcr
sdm_l           lbsr    skip_ws
                lbsr    parse_var
                lbcc    syn_err
                sta     tmp_var,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #'('
                lbne    syn_err
                stx     pc_ptr,pcr
                lbsr    eval_expr
                addd    #1              ; 0..n inclusive
                ble     sdm_err
                std     tmp_val,pcr
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #')'
                lbne    syn_err
                stx     pc_ptr,pcr
                ; Allocate tmp_val * 2 bytes from arr_pool
                ldd     tmp_val,pcr
                aslb
                rola
                addd    arr_used,pcr
                cmpd    #ARR_POOL_SZ
                bhi     sdm_oom
                ; Record in arr_meta[tmp_var]: offset.w, count.w
                lda     tmp_var,pcr
                ldb     #4
                mul
                leay    arr_meta,pcr
                leay    d,y
                ldd     arr_used,pcr
                std     ,y
                ldd     tmp_val,pcr
                std     2,y
                aslb
                rola
                addd    arr_used,pcr
                std     arr_used,pcr
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #','
                bne     sdm_x
                leax    1,x
                bra     sdm_l
sdm_x           stx     pc_ptr,pcr
                rts
sdm_oom         leax    s_full,pcr
                lbsr    con_puts
                lda     #1
                sta     stop_flag,pcr
                rts
sdm_err         lbra    syn_err

; PRINT [item ;|, ...]
st_print        clr     pr_semi,pcr
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                beq     spr_nl
                cmpa    #':'
                beq     spr_nl
spr_l           clr     pr_semi,pcr
                lbsr    skip_ws
                lda     ,x
                beq     spr_end
                cmpa    #':'
                beq     spr_end
                stx     pc_ptr,pcr
                lbsr    is_str_expr
                bcc     spr_num
                lbsr    eval_str        ; X = str ptr
                lbsr    con_puts
                ldx     pc_ptr,pcr
                bra     spr_sep
spr_num         lbsr    eval_expr
                lbsr    con_putdec
                ldx     pc_ptr,pcr
spr_sep         lbsr    skip_ws
                lda     ,x
                cmpa    #';'
                beq     spr_semi
                cmpa    #','
                beq     spr_comma
                bra     spr_end
spr_semi        lda     #1
                sta     pr_semi,pcr
                leax    1,x
                stx     pc_ptr,pcr
                bra     spr_l
spr_comma       lda     #1
                sta     pr_semi,pcr
                lda     #' '
                lbsr    con_putc
                lda     #' '
                lbsr    con_putc
                leax    1,x
                stx     pc_ptr,pcr
                bra     spr_l
spr_end         tst     pr_semi,pcr
                bne     spr_done
spr_nl          lbsr    con_nl
spr_done        rts

; INPUT ["prompt";] var
st_input        ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #'"'
                bne     sin_np
                leax    1,x
sin_p           lda     ,x+
                beq     sin_p2
                cmpa    #'"'
                beq     sin_p2
                lbsr    con_putc
                bra     sin_p
sin_p2          lbsr    skip_ws
                lda     ,x
                cmpa    #';'
                beq     sin_sc
                cmpa    #','
                bne     sin_v
sin_sc          leax    1,x
                bra     sin_v
sin_np          lda     #'?'
                lbsr    con_putc
                lda     #' '
                lbsr    con_putc
sin_v           lbsr    skip_ws
                lbsr    parse_var
                lbcc    syn_err
                sta     tmp_var,pcr
                clr     tmp_isstr,pcr
                lda     ,x
                cmpa    #'$'
                bne     sin_rd
                inc     tmp_isstr,pcr
                leax    1,x
sin_rd          stx     pc_ptr,pcr
                lbsr    read_input_line
                bcs     sin_brk
                tst     tmp_isstr,pcr
                bne     sin_svstr
                leax    inbuf,pcr
                lbsr    parse_sdec
                pshs    d
                lda     tmp_var,pcr
                puls    d
                pshs    a
                lda     tmp_var,pcr
                pshs    d
                puls    d
                tfr     d,x
                puls    a
                lbra    set_var
sin_svstr       leax    inbuf,pcr
                lda     tmp_var,pcr
                lbra    set_str_var
sin_brk         lda     #1
                sta     stop_flag,pcr
                rts

; RESTORE [line]
st_restore      ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                beq     sr_top
                cmpa    #':'
                beq     sr_top
                lbsr    eval_expr
                std     tmp_lnum,pcr
                lbsr    prog_find
                lbcc    sg_err
                stx     data_rec,pcr
                ldd     #0
                std     data_ptr,pcr
                rts
sr_top          leax    progbuf,pcr
                stx     data_rec,pcr
                ldd     #0
                std     data_ptr,pcr
                rts

; READ var [, var2 ...]
st_read         ldx     pc_ptr,pcr
srd_l           lbsr    skip_ws
                lbsr    parse_var
                lbcc    syn_err
                sta     tmp_var,pcr
                clr     tmp_isstr,pcr
                lda     ,x
                cmpa    #'$'
                bne     srd_sv
                inc     tmp_isstr,pcr
                leax    1,x
srd_sv          stx     pc_ptr,pcr
                lbsr    data_next       ; X = ptr to next DATA item
                lbcs    sg_err          ; out of DATA
                tst     tmp_isstr,pcr
                bne     srd_str
                ; Numeric DATA item
                pshs    x
                ; Save pc_ptr, eval from DATA ptr, restore pc_ptr
                ldd     pc_ptr,pcr
                pshs    d
                stx     pc_ptr,pcr
                lbsr    eval_expr
                std     tmp_val,pcr
                ldx     pc_ptr,pcr
                lbsr    data_advance
                puls    d
                std     pc_ptr,pcr
                puls    x
                lda     tmp_var,pcr
                ldd     tmp_val,pcr
                ; wait: lda overwrote A of D!
                ldx     tmp_val,pcr
                lda     tmp_var,pcr
                lbsr    set_var
                bra     srd_nx
srd_str         ldd     pc_ptr,pcr
                pshs    d
                stx     pc_ptr,pcr
                lbsr    eval_str        ; X = string
                pshs    x
                ldx     pc_ptr,pcr
                lbsr    data_advance
                puls    x
                puls    d
                std     pc_ptr,pcr
                lda     tmp_var,pcr
                lbsr    set_str_var
srd_nx          ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #','
                bne     srd_done
                leax    1,x
                lbra    srd_l
srd_done        stx     pc_ptr,pcr
                rts

; Find next DATA item -> X (Carry=1 if none)
data_next       ldx     data_ptr,pcr
                bne     dn_ok
                ; Scan from data_rec for TOK_DATA
                ldx     data_rec,pcr
dn_scan         ldd     ,x
                cmpd    #$FFFF
                beq     dn_none
                stx     data_rec,pcr
                leax    3,x
dn_stmt         lbsr    skip_ws
                lda     ,x
                beq     dn_nextrec
                cmpa    #TOK_DATA
                beq     dn_found
                cmpa    #TOK_REM
                beq     dn_nextrec
                ; Skip to ':' or 0
dn_sk           lda     ,x+
                beq     dn_nextrec
                cmpa    #'"'
                beq     dn_skq
                cmpa    #':'
                bne     dn_sk
                bra     dn_stmt
dn_skq          lda     ,x+
                beq     dn_nextrec
                cmpa    #'"'
                bne     dn_skq
                bra     dn_sk
dn_found        leax    1,x
                lbsr    skip_ws
                stx     data_ptr,pcr
dn_ok           andcc   #~1
                rts
dn_nextrec      ldx     data_rec,pcr
                ldb     2,x
                abx
                leax    3,x
                bra     dn_scan
dn_none         orcc    #1
                rts

; Advance data_ptr past comma or to next record if end of DATA
data_advance    lbsr    skip_ws
                lda     ,x
                cmpa    #','
                bne     da_end
                leax    1,x
                lbsr    skip_ws
                stx     data_ptr,pcr
                rts
da_end          ldd     #0
                std     data_ptr,pcr
                ldx     data_rec,pcr
                ldb     2,x
                abx
                leax    3,x
                stx     data_rec,pcr
                rts

;----------------------------------------------------------------------
; Control Flow: CLS, END, GOTO, GOSUB/RETURN, FOR/NEXT, WHILE/REPEAT, IF
;----------------------------------------------------------------------
st_cls          lbra    con_clear

st_end          lda     #1
                sta     stop_flag,pcr
                rts

st_goto         ldx     pc_ptr,pcr
                lbsr    skip_ws
                stx     pc_ptr,pcr
                lbsr    eval_expr
                std     tmp_lnum,pcr
                lbsr    prog_find
                bcc     sg_err
                stx     cur_rec,pcr
                lda     #1
                sta     jump_flag,pcr
                rts
sg_err          leax    s_undef,pcr
                lbsr    con_puts
                lda     #1
                sta     stop_flag,pcr
                rts

st_gosub        ldx     pc_ptr,pcr
                lbsr    skip_ws
                stx     pc_ptr,pcr
                lbsr    eval_expr
                pshs    d
                lda     gosub_sp,pcr
                cmpa    #MAX_GOSUB
                bhs     sg_err
                ldb     #4
                mul
                leay    gosub_stk,pcr
                leay    d,y
                ldd     cur_rec,pcr
                std     ,y
                ldd     pc_ptr,pcr
                std     2,y
                inc     gosub_sp,pcr
                puls    d
                std     tmp_lnum,pcr
                lbsr    prog_find
                bcc     sg_err
                stx     cur_rec,pcr
                lda     #1
                sta     jump_flag,pcr
                rts

st_return       lda     gosub_sp,pcr
                beq     sg_err
                dec     gosub_sp,pcr
                lda     gosub_sp,pcr
                ldb     #4
                mul
                leay    gosub_stk,pcr
                leay    d,y
                ldd     ,y
                std     cur_rec,pcr
                ldd     2,y
                std     pc_ptr,pcr
                rts

st_for          ldx     pc_ptr,pcr
                lbsr    skip_ws
                lbsr    parse_var
                lbcc    syn_err
                sta     for_var,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #'='
                lbne    syn_err
                stx     pc_ptr,pcr
                lbsr    eval_expr
                tfr     d,x
                lda     for_var,pcr
                lbsr    set_var
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #TOK_TO
                lbne    syn_err
                stx     pc_ptr,pcr
                lbsr    eval_expr
                std     for_lim,pcr
                ldd     #1
                std     for_step,pcr
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #TOK_STEP
                bne     sf_push
                leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_expr
                std     for_step,pcr
sf_push         lda     for_sp,pcr
                cmpa    #MAX_FOR
                lbhs    sg_err
                ldb     #9
                mul
                leay    for_stk,pcr
                leay    d,y
                lda     for_var,pcr
                sta     ,y
                ldd     for_lim,pcr
                std     1,y
                ldd     for_step,pcr
                std     3,y
                ldd     cur_rec,pcr
                std     5,y
                ldd     pc_ptr,pcr
                std     7,y
                inc     for_sp,pcr
                rts

st_next         ldx     pc_ptr,pcr
                lbsr    skip_ws
                lbsr    parse_var
                bcs     sn_hasv
                lda     #$FF
sn_hasv         stx     pc_ptr,pcr
                pshs    a
                lda     for_sp,pcr
                lbeq    sg_err
                dec     for_sp,pcr
                lda     for_sp,pcr
                ldb     #9
                mul
                leay    for_stk,pcr
                leay    d,y
                puls    a
                cmpa    #$FF
                beq     sn_okv
                cmpa    ,y
                lbne    sg_err
sn_okv          lda     ,y
                lbsr    get_var
                addd    3,y
                tfr     d,x
                lda     ,y
                lbsr    set_var
                tfr     x,d
                tst     3,y
                bmi     sn_neg
                cmpd    1,y
                ble     sn_cont
                rts
sn_neg          cmpd    1,y
                bge     sn_cont
                rts
sn_cont         inc     for_sp,pcr
                ldd     5,y
                cmpd    cur_rec,pcr
                beq     sn_same
                std     cur_rec,pcr
                lda     #2
                sta     jump_flag,pcr
sn_same         ldd     7,y
                std     pc_ptr,pcr
                rts

; WHILE expr ... WEND|LOOP
st_while        ldx     pc_ptr,pcr
                stx     tmp_ptr,pcr
                lbsr    eval_expr
                std     tmp_val,pcr
                beq     sw_skip
                lda     loop_sp,pcr
                cmpa    #MAX_LOOP
                lbhs    sg_err
                ldb     #5
                mul
                leay    loop_stk,pcr
                leay    d,y
                lda     #1              ; 1 = WHILE
                sta     ,y
                ldd     cur_rec,pcr
                std     1,y
                ldd     tmp_ptr,pcr
                std     3,y
                inc     loop_sp,pcr
                rts
sw_skip         ; Skip forward to matching WEND/LOOP
                lda     #1
                sta     tmp_len,pcr
sw_l            ldx     pc_ptr,pcr
sw_c            lda     ,x+
                beq     sw_nr
                cmpa    #'"'
                beq     sw_q
                cmpa    #TOK_WHILE
                beq     sw_in
                cmpa    #TOK_WEND
                beq     sw_out
                cmpa    #TOK_LOOP
                beq     sw_out
                bra     sw_c
sw_q            lda     ,x+
                beq     sw_nr
                cmpa    #'"'
                bne     sw_q
                bra     sw_c
sw_in           inc     tmp_len,pcr
                bra     sw_c
sw_out          dec     tmp_len,pcr
                bne     sw_c
                stx     pc_ptr,pcr
                rts
sw_nr           ldx     cur_rec,pcr
                ldb     2,x
                abx
                leax    3,x
                ldd     ,x
                cmpd    #$FFFF
                lbeq    sg_err
                stx     cur_rec,pcr
                leax    3,x
                stx     pc_ptr,pcr
                lda     #1
                sta     jump_flag,pcr
                bra     sw_l

st_wend         lda     loop_sp,pcr
                lbeq    sg_err
                deca
                ldb     #5
                mul
                leay    loop_stk,pcr
                leay    d,y
                lda     ,y
                cmpa    #1
                lbne    sg_err
                ; Evaluate WHILE expr again at 3,y
                ldd     1,y
                std     cur_rec,pcr
                ldd     3,y
                std     pc_ptr,pcr
                lbsr    eval_expr
                std     tmp_val,pcr
                bne     swd_cont
                dec     loop_sp,pcr
                lbra    sw_skip
swd_cont        lda     #2              ; resume at pc_ptr (right after WHILE expr)
                sta     jump_flag,pcr
                rts

; REPEAT ... UNTIL expr
st_repeat       lda     loop_sp,pcr
                cmpa    #MAX_LOOP
                lbhs    sg_err
                ldb     #5
                mul
                leay    loop_stk,pcr
                leay    d,y
                lda     #2              ; 2 = REPEAT
                sta     ,y
                ldd     cur_rec,pcr
                std     1,y
                ldd     pc_ptr,pcr
                std     3,y
                inc     loop_sp,pcr
                rts

st_until        lbsr    eval_expr
                std     tmp_val,pcr
                lda     loop_sp,pcr
                lbeq    sg_err
                deca
                ldb     #5
                mul
                leay    loop_stk,pcr
                leay    d,y
                lda     ,y
                cmpa    #2
                lbne    sg_err
                ldd     tmp_val,pcr
                bne     su_done
                ldd     1,y
                std     cur_rec,pcr
                ldd     3,y
                std     pc_ptr,pcr
                lda     #2              ; resume at pc_ptr (right after REPEAT)
                sta     jump_flag,pcr
                rts
su_done         dec     loop_sp,pcr
                rts

st_if           lbsr    eval_expr
                pshs    d
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #TOK_THEN
                beq     sif_th
                puls    d
                lbra    syn_err
sif_th          stx     pc_ptr,pcr
                puls    d
                std     tmp_val,pcr
                bne     sif_true
                lbra    es_rem
sif_true        lbsr    skip_ws
                lda     ,x
                lbsr    is_digit
                bcs     sif_goto
                lbra    el_loop
sif_goto        lbra    st_goto

;----------------------------------------------------------------------
; GEOS Graphics & UI Statements
;----------------------------------------------------------------------
st_pattern      lbsr    eval_expr
                tfr     b,a
                jmp     SetPattern

parse_box_args  lbsr    eval_expr
                std     <r3
                lbsr    expect_comma
                lbsr    eval_expr
                stb     <r2L
                lbsr    expect_comma
                lbsr    eval_expr
                std     <r4
                lbsr    expect_comma
                lbsr    eval_expr
                stb     <r2H
                rts

expect_comma    ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #','
                lbne    syn_err
                stx     pc_ptr,pcr
                rts

st_rect         lbsr    parse_box_args
                lda     #$FF
                jmp     FrameRectangle

st_frect        lbsr    parse_box_args
                jmp     Rectangle

st_line         lbsr    eval_expr
                std     <r3
                lbsr    expect_comma
                lbsr    eval_expr
                stb     <r11L
                lbsr    expect_comma
                lbsr    eval_expr
                std     <r4
                lbsr    expect_comma
                lbsr    eval_expr
                stb     <r11H
                clra
                orcc    #1
                jmp     DrawLine

st_dialog       lbsr    eval_str        ; X = string result
                leay    dlg_buf,pcr
                ldb     #DLGSTR_CAP-1
sd_cp           lda     ,x+
                beq     sd_done
                tstb
                beq     sd_cp
                sta     ,y+
                decb
                bra     sd_cp
sd_done         clr     ,y
                leax    dlg_buf,pcr
                stx     <r5
                leax    dlg_user,pcr
                stx     <r0
                jmp     DoDlgBox

;----------------------------------------------------------------------
; Disk I/O: LOAD "name" / SAVE "name" (USER/ directory on RBF disk)
;----------------------------------------------------------------------
st_load         lbsr    eval_str
                leay    fname_buf,pcr
                lbsr    strcpy_16
                lbra    do_load_file

st_save         lbsr    eval_str
                leay    fname_buf,pcr
                lbsr    strcpy_16
                lbra    do_save_file

strcpy_16       ldb     #16
sc16_l          lda     ,x+
                beq     sc16_d
                tstb
                beq     sc16_l
                sta     ,y+
                decb
                bra     sc16_l
sc16_d          clr     ,y
                rts

cd_user         jsr     GetCurDir
                std     saved_dir,pcr
                ldd     #0
                jsr     SetCurDir
                bcs     cdu_x
                leax    s_user_dir,pcr
                stx     <r6
                jsr     FindFile
                bcs     cdu_x
                lda     <r1L
                deca
                ldb     <r1H
                jsr     SetCurDir
cdu_x           rts

restore_dir     ldd     saved_dir,pcr
                jmp     SetCurDir

do_load_file    lbsr    cd_user
                leax    fname_buf,pcr
                stx     <r6
                jsr     FindFile
                bcs     dlf_nf
                leax    progbuf,pcr
                stx     <r7
                ldd     #PROG_CAP
                std     <r2
                jsr     ReadFile
                bcs     dlf_err
                lbsr    restore_dir
                lbsr    prog_recalc_end
                bcc     dlf_ok
                lbsr    prog_import_asc
dlf_ok          leax    s_loaded,pcr
                lbra    con_puts
dlf_nf          lbsr    restore_dir
                leax    s_notfound,pcr
                lbra    con_puts
dlf_err         lbsr    restore_dir
                leax    s_diskerr,pcr
                lbra    con_puts

prog_recalc_end leax    progbuf,pcr
                leay    progbuf+PROG_CAP-2,pcr
                sty     tmp_ptr,pcr
pre_l           cmpx    tmp_ptr,pcr
                bhs     pre_bad
                ldd     ,x
                cmpd    #$FFFF
                beq     pre_ok
                ldb     2,x
                beq     pre_bad
                abx
                leax    3,x
                bra     pre_l
pre_ok          stx     prog_end,pcr
                andcc   #~1
                rts
pre_bad         orcc    #1
                rts

prog_import_asc leax    progbuf,pcr
                leay    arr_pool,pcr
                ldu     #ARR_POOL_SZ-1
pia_cp          lda     ,x+
                beq     pia_ce
                sta     ,y+
                leau    -1,u
                bne     pia_cp
pia_ce          clr     ,y
                lbsr    prog_clear
                leax    arr_pool,pcr
pia_ln          lbsr    skip_ws
                lda     ,x
                beq     pia_done
                cmpa    #CR
                beq     pia_sk
                cmpa    #LF
                beq     pia_sk
                leay    inbuf,pcr
                ldb     #INBUF_CAP-1
pia_c           lda     ,x
                beq     pia_le
                cmpa    #CR
                beq     pia_le
                cmpa    #LF
                beq     pia_le
                leax    1,x
                tstb
                beq     pia_c
                sta     ,y+
                decb
                bra     pia_c
pia_le          clr     ,y
                pshs    x
                lbsr    process_line
                puls    x
                bra     pia_ln
pia_sk          leax    1,x
                bra     pia_ln
pia_done        rts

do_save_file    lbsr    cd_user
                leax    fname_buf,pcr
                stx     <r6
                jsr     FindFile
                bcs     dsf_new
                leax    fname_buf,pcr
                stx     <r0
                jsr     DeleteFile
dsf_new         leax    file_hdr,pcr
                clrb
dsf_clr         clr     ,x+
                decb
                bne     dsf_clr
                leax    file_hdr,pcr
                lda     #7              ; BASIC_DATA
                sta     O_GHGEOS_TYPE,x
                leay    progbuf,pcr
                sty     O_GHST_ADDR,x
                ldd     prog_end,pcr
                addd    #2
                std     O_GHEND_ADDR,x
                leay    O_GHFNAME,x
                leax    fname_buf,pcr
                lbsr    strcpy_16
                leax    file_hdr,pcr
                stx     <r9
                jsr     SaveFile
                bcs     dsf_err
                lbsr    restore_dir
                leax    s_saved,pcr
                lbra    con_puts
dsf_err         lbsr    restore_dir
                leax    s_diskerr,pcr
                lbra    con_puts

;----------------------------------------------------------------------
; Stage 4: GEOS UI, Events, Buttons, Menus & MAINLOOP
;----------------------------------------------------------------------
; SYSINFO idx, var (0=scrWidth, 1=scrHeight, 2=tickRate, 3=mouseX, 4=mouseY)
st_sysinfo      lbsr    eval_expr
                pshs    d
                lbsr    expect_comma
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lbsr    parse_var
                lbcc    ssi_err
                sta     tmp_var,pcr
                stx     pc_ptr,pcr
                puls    d
                cmpd    #0
                beq     ssi_w
                cmpd    #1
                beq     ssi_h
                cmpd    #2
                beq     ssi_t
                cmpd    #3
                beq     ssi_mx
                cmpd    #4
                beq     ssi_my
                ldx     #0
                bra     ssi_sv
ssi_w           ldx     scrWidth
                bra     ssi_sv
ssi_h           ldb     scrHeight
                clra
                tfr     d,x
                bra     ssi_sv
ssi_t           ldb     tickRate
                clra
                tfr     d,x
                bra     ssi_sv
ssi_mx          ldx     mouseXPos
                bra     ssi_sv
ssi_my          ldb     mouseYPos
                clra
                tfr     d,x
ssi_sv          lda     tmp_var,pcr
                lbra    set_var
ssi_err         puls    d
                lbra    syn_err

; SETPOS x, y
st_setpos       lbsr    eval_expr
                std     con_x,pcr
                lbsr    expect_comma
                lbsr    eval_expr
                stb     con_y,pcr
                rts

; INVRECT x1, y1, x2, y2
st_invrect      lbsr    parse_box_args
                jmp     InvertRectangle

; WINDOW x1, y1, x2, y2
st_window       lbsr    eval_expr
                std     leftMargin
                lbsr    expect_comma
                lbsr    eval_expr
                stb     windowTop
                lbsr    expect_comma
                lbsr    eval_expr
                std     rightMargin
                lbsr    expect_comma
                lbsr    eval_expr
                stb     windowBottom
                rts

; FONT id (0=plain, 1=bold, 2=underline, 3=reverse, 4=italic)
st_font         lbsr    eval_expr
                clr     <currentMode
                cmpb    #1
                bne     sf_2
                lda     #SET_BOLD
                sta     <currentMode
                rts
sf_2            cmpb    #2
                bne     sf_3
                lda     #SET_UNDERLINE
                sta     <currentMode
                rts
sf_3            cmpb    #3
                bne     sf_4
                lda     #SET_REVERSE
                sta     <currentMode
                rts
sf_4            cmpb    #4
                bne     sf_x
                lda     #SET_ITALIC
                sta     <currentMode
sf_x            rts

; BUTTON label$, x, y, line
st_button       lbsr    eval_str        ; X = label
                leay    dlg_buf,pcr
                lbsr    strcpy_cap
                lbsr    expect_comma
                lbsr    eval_expr
                std     btn_x,pcr
                lbsr    expect_comma
                lbsr    eval_expr
                stb     btn_y,pcr
                lbsr    expect_comma
                lbsr    eval_expr
                std     btn_ln,pcr
                ; Measure label length -> w = len*6 + 10
                leax    dlg_buf,pcr
                lbsr    strlen_x
                lda     #6
                mul
                addd    #10
                std     btn_w,pcr
                ; Draw white box + black frame + text
                clra
                jsr     SetPattern
                lda     btn_y,pcr
                sta     <r2L
                adda    #13
                sta     <r2H
                ldd     btn_x,pcr
                std     <r3
                addd    btn_w,pcr
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                leax    dlg_buf,pcr
                stx     <r0
                ldd     btn_x,pcr
                addd    #5
                std     <r11
                lda     btn_y,pcr
                adda    #9
                sta     <r1H
                jsr     PutString
                ; Register in btn_tab (8 slots x 8 bytes: x1, y1, x2, y2, line)
                lda     btn_cnt,pcr
                cmpa    #8
                bhs     sb_x
                ldb     #8
                mul
                leay    btn_tab,pcr
                leay    d,y
                ldd     btn_x,pcr
                std     ,y
                addd    btn_w,pcr
                std     2,y
                lda     btn_y,pcr
                sta     4,y
                adda    #13
                sta     5,y
                ldd     btn_ln,pcr
                std     6,y
                inc     btn_cnt,pcr
sb_x            rts

; MENU title$, item1$, line1 [, item2$, line2 ...] (up to 6 items)
st_menu         lbsr    eval_str
                leay    um_ttl,pcr
                lbsr    strcpy_16
                clr     um_cnt,pcr
sm_l            ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #','
                bne     sm_go
                leax    1,x
                stx     pc_ptr,pcr
                lda     um_cnt,pcr
                cmpa    #6
                bhs     sm_go
                lbsr    eval_str
                ; Copy to um_strs + um_cnt*17
                lda     um_cnt,pcr
                ldb     #17
                mul
                leay    um_strs,pcr
                leay    d,y
                lbsr    strcpy_16
                lbsr    expect_comma
                lbsr    eval_expr
                ; Store target line in um_lines[um_cnt]
                pshs    d
                lda     um_cnt,pcr
                lsla
                leay    um_lines,pcr
                puls    x
                stx     a,y
                inc     um_cnt,pcr
                bra     sm_l
sm_go           tst     um_cnt,pcr
                lbeq    sm_exit
                ; Build usr_menu & usr_sub using offsets from mod_start
                leax    mod_start,pcr
                tfr     x,d
                std     tmp_ptr,pcr
                leax    usr_menu,pcr
                clr     ,x
                lda     #12
                sta     1,x
                ldd     #0
                std     2,x
                ldd     #80
                std     4,x
                lda     #HORIZONTAL|1
                sta     6,x
                leay    um_ttl,pcr
                tfr     y,d
                subd    tmp_ptr,pcr
                std     7,x
                lda     #SUB_MENU
                sta     9,x
                leay    usr_sub,pcr
                tfr     y,d
                subd    tmp_ptr,pcr
                std     10,x
                ; Build usr_sub
                leax    usr_sub,pcr
                lda     #12
                sta     ,x
                lda     um_cnt,pcr
                ldb     #11
                mul
                addb    #12
                stb     1,x
                ldd     #0
                std     2,x
                ldd     #100
                std     4,x
                lda     um_cnt,pcr
                ora     #VERTICAL
                sta     6,x
                leax    7,x
                clr     tmp_len,pcr
sm_it           lda     tmp_len,pcr
                cmpa    um_cnt,pcr
                bhs     sm_dom
                ldb     #17
                mul
                leay    um_strs,pcr
                leay    d,y
                tfr     y,d
                subd    tmp_ptr,pcr
                std     ,x++
                clr     ,x+             ; MENU_ACTION
                lda     tmp_len,pcr
                lsla
                leay    um_act_tab,pcr
                ldd     a,y             ; offset of um_act_N
                std     ,x++
                inc     tmp_len,pcr
                bra     sm_it
sm_dom          leax    usr_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu
sm_exit         rts

um_act_tab      fdb     um_act0,um_act1,um_act2,um_act3,um_act4,um_act5
um_act0         clra
                bra     um_act_go
um_act1         lda     #1
                bra     um_act_go
um_act2         lda     #2
                bra     um_act_go
um_act3         lda     #3
                bra     um_act_go
um_act4         lda     #4
                bra     um_act_go
um_act5         lda     #5
um_act_go       pshs    a
                jsr     GotoFirstMenu
                puls    a
                lsla
                leay    um_lines,pcr
                ldd     a,y
                std     ev_line,pcr
                lda     #1
                sta     ev_pending,pcr
                rts

; MAINLOOP: hand control to TIGER's MainLoop for buttons & menus
st_mainloop     clr     ev_pending,pcr
                leax    um_press,pcr
                stx     otherPressVec
                leax    um_key,pcr
                stx     keyVector
                leax    um_tick,pcr
                stx     appMain
                jmp     MainLoop

um_press        tst     <mouseData
                bmi     ump_x
                lda     btn_cnt,pcr
                beq     ump_x
                clr     tmp_len,pcr
                leay    btn_tab,pcr
ump_l           lda     tmp_len,pcr
                cmpa    btn_cnt,pcr
                bhs     ump_x
                ldd     mouseXPos
                cmpd    ,y
                blo     ump_nx
                cmpd    2,y
                bhi     ump_nx
                lda     mouseYPos
                cmpa    4,y
                blo     ump_nx
                cmpa    5,y
                bhi     ump_nx
                ldd     6,y
                std     ev_line,pcr
                lda     #1
                sta     ev_pending,pcr
                rts
ump_nx          leay    8,y
                inc     tmp_len,pcr
                bra     ump_l
ump_x           rts

um_key          lda     keyData
                cmpa    #KEY_ESC
                beq     umk_exit
                cmpa    #KEY_STOP
                beq     umk_exit
                rts
umk_exit        ldx     #0
                stx     appMain
                stx     otherPressVec
                leax    gb_key,pcr
                stx     keyVector
                leax    gb_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu
                lbsr    con_nl
                leax    s_break,pcr
                lbsr    con_puts
                lbsr    con_prompt
                rts

um_tick         tst     ev_pending,pcr
                beq     umt_x
                clr     ev_pending,pcr
                ldd     ev_line,pcr
                std     tmp_lnum,pcr
                lbsr    prog_find
                bcc     umt_x
                stx     cur_rec,pcr
                clr     stop_flag,pcr
                clr     jump_flag,pcr
                clr     gosub_sp,pcr
                lbra    rp_loop
umt_x           rts

;----------------------------------------------------------------------
; Stage 5: Sound, Speech & Virtual Memory
;----------------------------------------------------------------------
snd_ensure      tst     snd_isopen,pcr
                bne     se_ok
                SOUND   SN_OPEN
                bcs     se_no
                lda     #1
                sta     snd_isopen,pcr
se_ok           andcc   #~1
                rts
se_no           orcc    #1
                rts

; SOUND key, dur (piano key 1..88, dur in 1/60s)
st_sound        lbsr    eval_expr
                pshs    b
                lbsr    expect_comma
                lbsr    eval_expr
                pshs    d
                lbsr    snd_ensure
                bcs     snd_skip
                clra                    ; voice 0
                ldb     2,s             ; key
                SOUND   SN_NOTE
                ldd     ,s
                SOUND   SN_RUN
snd_skip        leas    3,s
                rts

; SAY str$
st_say          lbsr    eval_str        ; X = string
                pshs    x
                lbsr    snd_ensure
                puls    x
                bcs     say_x
                stx     <r0
                SOUND   SN_SAY
say_x           rts

; VALLOC pages, var
st_valloc       lbsr    eval_expr       ; B = pages
                pshs    b
                lbsr    expect_comma
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lbsr    parse_var
                lbcc    sva_err
                sta     tmp_var,pcr
                stx     pc_ptr,pcr
                puls    a               ; A = pages
                jsr     VMAlloc
                bcs     sva_fail
                tfr     a,b
                clra
                tfr     d,x
                bra     sva_sv
sva_fail        ldx     #$FFFF
sva_sv          lda     tmp_var,pcr
                lbra    set_var
sva_err         puls    b
                lbra    syn_err

; VPOKE handle, offset, val
st_vpoke        lbsr    eval_expr
                stb     <v0H
                clr     <v0P
                lbsr    expect_comma
                lbsr    eval_expr
                std     <v0P+1
                lbsr    expect_comma
                lbsr    eval_expr
                tfr     b,a
                ldx     #v0
                jmp     VPutByte

;----------------------------------------------------------------------
; String Expression Evaluator (returns X = null-terminated string)
;----------------------------------------------------------------------
; Peek at pc_ptr: Carry=1 if next expression is a string expression
is_str_expr     pshs    x
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #'"'
                beq     ise_yes
                cmpa    #TOK_CHR
                beq     ise_yes
                cmpa    #TOK_STR
                beq     ise_yes
                cmpa    #TOK_LEFT
                beq     ise_yes
                cmpa    #TOK_RIGHT
                beq     ise_yes
                cmpa    #TOK_MID
                beq     ise_yes
                lbsr    parse_var
                bcc     ise_no
                lda     ,x
                cmpa    #'$'
                beq     ise_yes
ise_no          puls    x
                andcc   #~1
                rts
ise_yes         puls    x
                orcc    #1
                rts

; Evaluate string expression with '+' concatenation -> X = str_res
eval_str        lbsr    eval_str_atom   ; X = first piece
                leay    str_res,pcr
                lbsr    strcpy_cap
es_cat          ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #'+'
                bne     es_done
                leax    1,x
                stx     pc_ptr,pcr
                ; Save str_res to str_tmp2
                leax    str_res,pcr
                leay    str_tmp2,pcr
                lbsr    strcpy_cap
                lbsr    eval_str_atom   ; X = RHS
                ; Append X to str_tmp2 -> str_res
                pshs    x
                leax    str_tmp2,pcr
                leay    str_res,pcr
                lbsr    strcpy_cap
                ; Find end of str_res
                leay    str_res,pcr
                ldb     #STR_TMP_SZ-1
es_end          tst     ,y
                beq     es_app
                leay    1,y
                decb
                bra     es_end
es_app          puls    x
                tstb
                beq     es_cat
es_ap_l         lda     ,x+
                beq     es_ap_d
                sta     ,y+
                decb
                bne     es_ap_l
es_ap_d         clr     ,y
                bra     es_cat
es_done         leax    str_res,pcr
                rts

; Evaluate single string atom -> X (uses str_tmp1)
eval_str_atom   ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #'"'
                beq     esa_lit
                cmpa    #TOK_CHR
                beq     esa_chr
                cmpa    #TOK_STR
                beq     esa_str
                cmpa    #TOK_LEFT
                lbeq    esa_left
                cmpa    #TOK_RIGHT
                lbeq    esa_right
                cmpa    #TOK_MID
                lbeq    esa_mid
                lbsr    parse_var
                lbcc    syn_err
                pshs    a
                lda     ,x+
                cmpa    #'$'
                lbne    syn_err_p
                stx     pc_ptr,pcr
                puls    a
                lbra    get_str_var

esa_lit         leax    1,x
                leay    str_tmp1,pcr
                ldb     #STR_TMP_SZ-1
esal_l          lda     ,x+
                beq     esal_d
                cmpa    #'"'
                beq     esal_d
                tstb
                beq     esal_l
                sta     ,y+
                decb
                bra     esal_l
esal_d          clr     ,y
                stx     pc_ptr,pcr
                leax    str_tmp1,pcr
                rts

esa_chr         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_expr
                lbsr    expect_rparen
                leay    str_tmp1,pcr
                stb     ,y
                clr     1,y
                tfr     y,x
                rts

esa_str         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_expr
                lbsr    expect_rparen
                leay    str_tmp1,pcr
                lbsr    fmt_sdec
                leax    str_tmp1,pcr
                rts

esa_left        leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_str
                leay    str_tmp1,pcr
                lbsr    strcpy_cap
                lbsr    expect_comma
                lbsr    eval_expr
                lbsr    expect_rparen
                ; Truncate str_tmp1 to B chars
                leax    str_tmp1,pcr
                tsta
                bgt     esal_ok
                cmpb    #STR_TMP_SZ-1
                blo     esal_tr
esal_ok         ldb     #STR_TMP_SZ-1
esal_tr         clr     b,x
                rts

esa_right       leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_str
                leay    str_tmp1,pcr
                lbsr    strcpy_cap
                lbsr    expect_comma
                lbsr    eval_expr       ; D = n
                lbsr    expect_rparen
                tsta
                bmi     esar_z
                beq     esar_ok
                ldb     #STR_TMP_SZ-1
esar_ok         stb     tmp_len,pcr
                leax    str_tmp1,pcr
                lbsr    strlen_x        ; B = len
                subb    tmp_len,pcr
                bcc     esar_sh
                clrb                    ; n >= len -> start at 0
esar_sh         leax    str_tmp1,pcr
                abx
                rts
esar_z          leax    str_tmp1,pcr
                clr     ,x
                rts

; MID$(s$, start [, len]) - 1-based start
esa_mid         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_str
                leay    str_tmp1,pcr
                lbsr    strcpy_cap
                lbsr    expect_comma
                lbsr    eval_expr       ; D = start (1-based)
                subd    #1
                bpl     esam_s0
                ldd     #0
esam_s0         tsta
                beq     esam_s1
                ldb     #STR_TMP_SZ-1
esam_s1         pshs    b               ; save 0-based start
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #','
                bne     esam_nol
                leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_expr       ; D = len
                tsta
                bmi     esam_lz
                beq     esam_l1
                ldb     #STR_TMP_SZ-1
esam_l1         bra     esam_do
esam_lz         clrb
                bra     esam_do
esam_nol        ldb     #STR_TMP_SZ-1
esam_do         pshs    b               ; save count
                lbsr    expect_rparen
                puls    b               ; B = count
                puls    a               ; A = start
                stb     tmp_len,pcr
                leax    str_tmp1,pcr
                lbsr    strlen_x        ; B = len
                pshs    b
                cmpa    ,s+
                bhs     esam_emp
                leax    str_tmp1,pcr
                tfr     a,b
                abx                     ; X = &str_tmp1[start]
                ; Truncate at tmp_len
                ldb     tmp_len,pcr
                pshs    x
                clra
esam_cl         tst     ,x
                beq     esam_dn
                cmpa    tmp_len,pcr
                bhs     esam_tr
                leax    1,x
                inca
                bra     esam_cl
esam_tr         clr     ,x
esam_dn         puls    x,pc
esam_emp        leax    str_tmp1,pcr
                clr     ,x
                rts

expect_lparen   pshs    d
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #'('
                lbne    syn_err
                stx     pc_ptr,pcr
                puls    d,pc

expect_rparen   pshs    d
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #')'
                lbne    syn_err
                stx     pc_ptr,pcr
                puls    d,pc

;----------------------------------------------------------------------
; Numeric Expression Evaluator (16-bit signed, AND/OR/NOT, cmp, +-*/)
;----------------------------------------------------------------------
eval_expr       lbsr    eval_or
                rts

eval_or         lbsr    eval_and
eo_l            pshs    d
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #TOK_OR
                bne     eo_x
                leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_and
                ora     ,s+
                orb     ,s+
                beq     eo_f
                ldd     #$FFFF
                bra     eo_l
eo_f            ldd     #0
                bra     eo_l
eo_x            puls    d,pc

eval_and        lbsr    eval_cmp
ean_l           pshs    d
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #TOK_AND
                bne     ean_x
                leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_cmp
                tsta
                bne     ean_t1
                tstb
                beq     ean_f
ean_t1          ldd     ,s++
                beq     ean_f0
                ldd     #$FFFF
                bra     ean_l
ean_f           leas    2,s
ean_f0          ldd     #0
                bra     ean_l
ean_x           puls    d,pc

eval_cmp        ; Check if LHS is string comparison
                lbsr    is_str_expr
                lbcs    eval_strcmp
                lbsr    eval_add
                pshs    d
ec_l            ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #'='
                beq     ec_eq
                cmpa    #'<'
                beq     ec_lt
                cmpa    #'>'
                beq     ec_gt
                puls    d,pc
ec_eq           leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_add
                cmpd    ,s++
                lbeq    ec_true
                ldd     #0
                rts
ec_lt           leax    1,x
                lda     ,x
                cmpa    #'>'
                beq     ec_ne
                cmpa    #'='
                beq     ec_le
                stx     pc_ptr,pcr
                lbsr    eval_add
                std     tmp_val,pcr
                puls    d
                cmpd    tmp_val,pcr
                blt     ec_true
                ldd     #0
                rts
ec_ne           leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_add
                cmpd    ,s++
                bne     ec_true
                ldd     #0
                rts
ec_le           leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_add
                std     tmp_val,pcr
                puls    d
                cmpd    tmp_val,pcr
                ble     ec_true
                ldd     #0
                rts
ec_gt           leax    1,x
                lda     ,x
                cmpa    #'='
                beq     ec_ge
                stx     pc_ptr,pcr
                lbsr    eval_add
                std     tmp_val,pcr
                puls    d
                cmpd    tmp_val,pcr
                bgt     ec_true
                ldd     #0
                rts
ec_ge           leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_add
                std     tmp_val,pcr
                puls    d
                cmpd    tmp_val,pcr
                bge     ec_true
                ldd     #0
                rts
ec_true         ldd     #$FFFF
                rts

eval_strcmp     lbsr    eval_str
                leay    str_cmp1,pcr
                lbsr    strcpy_cap
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x+
                cmpa    #'='
                beq     esc_eq
                cmpa    #'<'
                lbne    syn_err
                lda     ,x+
                cmpa    #'>'
                lbne    syn_err
                stx     pc_ptr,pcr
                lbsr    eval_str
                leay    str_cmp1,pcr
                lbsr    strcmp_xy
                bne     ec_true
                ldd     #0
                rts
esc_eq          stx     pc_ptr,pcr
                lbsr    eval_str
                leay    str_cmp1,pcr
                lbsr    strcmp_xy
                beq     ec_true
                ldd     #0
                rts

eval_add        lbsr    eval_mul
ea_l            pshs    d
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #'+'
                beq     ea_plus
                cmpa    #'-'
                beq     ea_minus
                puls    d,pc
ea_plus         leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_mul
                addd    ,s++
                bra     ea_l
ea_minus        leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_mul
                std     tmp_val,pcr
                puls    d
                subd    tmp_val,pcr
                bra     ea_l

eval_mul        lbsr    eval_atom
em_l            pshs    d
                ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #'*'
                beq     em_mul
                cmpa    #'/'
                beq     em_div
                puls    d,pc
em_mul          leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_atom
                tfr     d,y
                puls    d
                lbsr    smul16
                bra     em_l
em_div          leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_atom
                tfr     d,y
                puls    d
                lbsr    sdiv16
                bra     em_l

eval_atom       ldx     pc_ptr,pcr
                lbsr    skip_ws
                lda     ,x
                cmpa    #'-'
                beq     eat_neg
                cmpa    #TOK_NOT
                beq     eat_not
                cmpa    #'('
                lbeq    eat_par
                lbsr    is_digit
                lbcs    eat_num
                cmpa    #TOK_MOUSEX
                lbeq    eat_mx
                cmpa    #TOK_MOUSEY
                lbeq    eat_my
                cmpa    #TOK_RND
                lbeq    eat_rnd
                cmpa    #TOK_LEN
                lbeq    eat_len
                cmpa    #TOK_ASC
                lbeq    eat_asc
                cmpa    #TOK_VAL
                lbeq    eat_val
                cmpa    #TOK_MOUSEIN
                lbeq    eat_mousein
                cmpa    #TOK_ABS
                lbeq    eat_abs
                cmpa    #TOK_SGN
                lbeq    eat_sgn
                cmpa    #TOK_INT
                lbeq    eat_int
                cmpa    #TOK_SQR
                lbeq    eat_sqr
                cmpa    #TOK_SIN
                lbeq    eat_sin
                cmpa    #TOK_COS
                lbeq    eat_cos
                cmpa    #TOK_VPEEK
                lbeq    eat_vpeek
                lbsr    parse_var
                lbcs    eat_var
                ldd     #0
                rts
eat_neg         leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_atom
                nega
                negb
                sbca    #0
                rts
eat_not         leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_atom
                coma
                comb
                rts
eat_par         leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_expr
                pshs    d
                lbsr    expect_rparen
                puls    d,pc
eat_num         lbsr    parse_uint
                stx     pc_ptr,pcr
                rts
eat_mx          leax    1,x
                stx     pc_ptr,pcr
                ldd     mouseXPos
                rts
eat_my          leax    1,x
                stx     pc_ptr,pcr
                ldb     mouseYPos
                clra
                rts
eat_rnd         leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_atom
                pshs    d
                ldd     rnd_seed,pcr
                ldy     #25173
                lbsr    smul16
                addd    #13849
                std     rnd_seed,pcr
                lsra
                rorb
                tfr     d,x
                puls    d
                tsta
                bgt     rnd_mod
                tstb
                beq     rnd_z
rnd_mod         tfr     d,y
                tfr     x,d
                lbsr    sdiv16
                tfr     y,d
                rts
rnd_z           ldd     #0
                rts
eat_len         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_str
                pshs    x
                lbsr    expect_rparen
                puls    x
                lbsr    strlen_x
                clra
                rts
eat_asc         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_str
                pshs    x
                lbsr    expect_rparen
                puls    x
                ldb     ,x
                clra
                rts
eat_val         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_str
                pshs    x
                lbsr    expect_rparen
                puls    x
                lbra    parse_sdec

; MOUSEIN(x1, y1, x2, y2) -> -1 or 0
eat_mousein     leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    parse_box_args
                lbsr    expect_rparen
                ldd     mouseXPos
                cmpd    <r3
                blo     emi_no
                cmpd    <r4
                bhi     emi_no
                lda     mouseYPos
                cmpa    <r2L
                blo     emi_no
                cmpa    <r2H
                bhi     emi_no
                ldd     #$FFFF
                rts
emi_no          ldd     #0
                rts

; ABS(x)
eat_abs         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_expr
                lbsr    expect_rparen
                tsta
                bpl     eabs_x
                nega
                negb
                sbca    #0
eabs_x          rts

; SGN(x)
eat_sgn         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_expr
                lbsr    expect_rparen
                tsta
                bmi     esgn_m
                bne     esgn_p
                tstb
                bne     esgn_p
                ldd     #0
                rts
esgn_p          ldd     #1
                rts
esgn_m          ldd     #$FFFF
                rts

; INT(x) (16-bit integer identity)
eat_int         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_expr
                lbra    expect_rparen

; SQR(x) -> integer floor(sqrt(x))
eat_sqr         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_expr
                lbsr    expect_rparen
                tsta
                bmi     esqr_0
                std     m_a,pcr
                ldd     #0
                std     tmp_val,pcr     ; root = 0
                ldx     #$4000          ; bit = 1<<14
esqr_l          stx     m_b,pcr
                ldd     tmp_val,pcr
                addd    m_b,pcr         ; trial = root + bit
                cmpd    m_a,pcr
                bhi     esqr_no
                ; m_a -= trial; root = (root >> 1) + bit
                pshs    d
                ldd     m_a,pcr
                subd    ,s++
                std     m_a,pcr
                ldd     tmp_val,pcr
                lsra
                rorb
                addd    m_b,pcr
                std     tmp_val,pcr
                bra     esqr_sh
esqr_no         lsr     tmp_val,pcr
                ror     tmp_val+1,pcr
esqr_sh         tfr     x,d
                lsra
                rorb
                lsra
                rorb
                tfr     d,x
                cmpx    #0
                bne     esqr_l
                ldd     tmp_val,pcr
                rts
esqr_0          ldd     #0
                rts

; SIN(deg) / COS(deg) -> -100..100 (quarter-wave lookup)
eat_cos         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_expr
                lbsr    expect_rparen
                addd    #90
                bra     sin_calc
eat_sin         leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_expr
                lbsr    expect_rparen
sin_calc        ; Normalize D mod 360 into 0..359
                ldy     #360
                lbsr    sdiv16
                tfr     y,d
                tsta
                bpl     sc_pos
                addd    #360
sc_pos          clr     math_sgn,pcr
                cmpd    #180
                blo     sc_q12
                subd    #180
                inc     math_sgn,pcr
sc_q12          cmpd    #90
                bls     sc_lu
                ; 180 - angle
                std     tmp_val,pcr
                ldd     #180
                subd    tmp_val,pcr
sc_lu           leax    sin_tab,pcr
                ldb     b,x             ; 0..100
                clra
                tst     math_sgn,pcr
                beq     sc_x
                nega
                negb
                sbca    #0
sc_x            rts

; Quarter-wave sin(0..90 deg) * 100
sin_tab         fcb     0,2,3,5,7,9,10,12,14,16
                fcb     17,19,21,22,24,26,28,29,31,33
                fcb     34,36,37,39,41,42,44,45,47,48
                fcb     50,52,53,54,56,57,59,60,62,63
                fcb     64,66,67,68,69,71,72,73,74,75
                fcb     77,78,79,80,81,82,83,84,85,86
                fcb     87,87,88,89,90,91,91,92,93,93
                fcb     94,95,95,96,96,97,97,97,98,98
                fcb     98,99,99,99,99,100,100,100,100,100,100

; VPEEK(handle, offset) -> 0..255
eat_vpeek       leax    1,x
                stx     pc_ptr,pcr
                lbsr    expect_lparen
                lbsr    eval_expr
                stb     <v0H
                clr     <v0P
                lbsr    expect_comma
                lbsr    eval_expr
                std     <v0P+1
                lbsr    expect_rparen
                ldx     #v0
                jsr     VGetByte
                tfr     a,b
                clra
                rts
eat_var         ; Scalar var or array var(idx)
                sta     tmp_var,pcr
                lda     ,x
                cmpa    #'('
                beq     eat_arr
                stx     pc_ptr,pcr
                lda     tmp_var,pcr
                lbra    get_var
eat_arr         lda     tmp_var,pcr
                pshs    a
                leax    1,x
                stx     pc_ptr,pcr
                lbsr    eval_expr
                pshs    d
                lbsr    expect_rparen
                puls    d               ; index
                tfr     d,x             ; X = index
                puls    a               ; A = var
                lbra    get_arr

;----------------------------------------------------------------------
; Variable, String, Array & Math Helpers
;----------------------------------------------------------------------
skip_ws         lda     ,x
                cmpa    #' '
                beq     sw_n
                cmpa    #TAB
                beq     sw_n
                rts
sw_n            leax    1,x
                bra     skip_ws

is_digit        cmpa    #'0'
                blo     id_no
                cmpa    #'9'
                bhi     id_no
                orcc    #1
                rts
id_no           andcc   #~1
                rts

to_upper        cmpa    #'a'
                blo     tu_x
                cmpa    #'z'
                bhi     tu_x
                suba    #$20
tu_x            rts

parse_var       lda     ,x
                lbsr    to_upper
                cmpa    #'A'
                blo     pv_no
                cmpa    #'Z'
                bhi     pv_no
                suba    #'A'
                leax    1,x
                orcc    #1
                rts
pv_no           andcc   #~1
                rts

get_var         pshs    y
                leay    vars,pcr
                lsla
                ldd     a,y
                puls    y,pc

set_var         pshs    y
                leay    vars,pcr
                lsla
                stx     a,y
                puls    y,pc

get_str_var     ldb     #STR_SLOT
                mul
                leax    str_vars,pcr
                leax    d,x
                rts

set_str_var     ldb     #STR_SLOT
                mul
                leay    str_vars,pcr
                leay    d,y
                ldb     #STR_SLOT-1
ssv_l           lda     ,x+
                beq     ssv_d
                tstb
                beq     ssv_d
                sta     ,y+
                decb
                bra     ssv_l
ssv_d           clr     ,y
                rts

; A = var, X = index -> D = value
get_arr         pshs    x
                ldb     #4
                mul
                leay    arr_meta,pcr
                leay    d,y
                puls    d               ; D = index
                bmi     ga_oob
                cmpd    2,y
                bhs     ga_oob
                aslb
                rola
                addd    ,y
                leax    arr_pool,pcr
                ldd     d,x
                rts
ga_oob          ldd     #0
                rts

; A = var, X = index, Y = value
set_arr         pshs    y,x
                ldb     #4
                mul
                leay    arr_meta,pcr
                leay    d,y
                puls    d               ; D = index
                bmi     sa_oob
                cmpd    2,y
                bhs     sa_oob
                aslb
                rola
                addd    ,y
                leax    arr_pool,pcr
                puls    y
                sty     d,x
                rts
sa_oob          puls    y,pc

strcpy_cap      ldb     #STR_TMP_SZ-1
scc_l           lda     ,x+
                beq     scc_d
                tstb
                beq     scc_d
                sta     ,y+
                decb
                bra     scc_l
scc_d           clr     ,y
                rts

strlen_x        clrb
slx_l           tst     ,x+
                beq     slx_d
                incb
                bra     slx_l
slx_d           rts

strcmp_xy       lda     ,x+
                cmpa    ,y+
                bne     scxy_d
                tsta
                bne     strcmp_xy
scxy_d          rts

; Parse signed decimal at X -> D
parse_sdec      lbsr    skip_ws
                clr     math_sgn,pcr
                lda     ,x
                cmpa    #'-'
                bne     psd_go
                inc     math_sgn,pcr
                leax    1,x
psd_go          lbsr    parse_uint
                tst     math_sgn,pcr
                beq     psd_x
                nega
                negb
                sbca    #0
psd_x           rts

; Format signed D -> Y (null-terminated)
fmt_sdec        tsta
                bpl     fsd_pos
                pshs    d
                lda     #'-'
                sta     ,y+
                puls    d
                nega
                negb
                sbca    #0
fsd_pos         clr     fsd_lz,pcr
                leax    fsd_p10,pcr
fsd_l           ldu     ,x++
                beq     fsd_last
                stu     tmp_val,pcr
                clr     fsd_d,pcr
fsd_sub         cmpd    tmp_val,pcr
                blo     fsd_emit
                subd    tmp_val,pcr
                inc     fsd_d,pcr
                bra     fsd_sub
fsd_emit        pshs    a
                lda     fsd_d,pcr
                bne     fsd_nz
                tst     fsd_lz,pcr
                beq     fsd_sk
fsd_nz          inc     fsd_lz,pcr
                adda    #'0'
                sta     ,y+
fsd_sk          puls    a
                bra     fsd_l
fsd_last        addb    #'0'
                stb     ,y+
                clr     ,y
                rts
fsd_p10         fdb     10000,1000,100,10,0

match_kw        pshs    x,y
mk_l            lda     ,y+
                beq     mk_end
                ldb     ,x+
                exg     a,b
                lbsr    to_upper
                pshs    b
                cmpa    ,s+
                beq     mk_l
                puls    x,y
                andcc   #~1
                rts
mk_end          lda     ,x
                lbsr    to_upper
                cmpa    #'A'
                blo     mk_chk9
                cmpa    #'Z'
                bls     mk_fail
mk_chk9         cmpa    #'0'
                blo     mk_ok
                cmpa    #'9'
                bls     mk_fail
mk_ok           leas    4,s
                orcc    #1
                rts
mk_fail         puls    x,y
                andcc   #~1
                rts

parse_uint      ldd     #0
                std     tmp_val,pcr
pu_l            lda     ,x
                lbsr    is_digit
                bcc     pu_x
                leax    1,x
                suba    #'0'
                pshs    a
                ldd     tmp_val,pcr
                aslb
                rola
                aslb
                rola
                addd    tmp_val,pcr
                aslb
                rola
                addb    ,s+
                adca    #0
                std     tmp_val,pcr
                bra     pu_l
pu_x            ldd     tmp_val,pcr
                rts

smul16          pshs    u,y,x
                clr     math_sgn,pcr
                tsta
                bpl     sm_p1
                inc     math_sgn,pcr
                nega
                negb
                sbca    #0
sm_p1           std     m_a,pcr
                tfr     y,d
                tsta
                bpl     sm_p2
                inc     math_sgn,pcr
                nega
                negb
                sbca    #0
sm_p2           std     m_b,pcr
                ldd     #0
                ldx     #16
sm_lp           lsr     m_b,pcr
                ror     m_b+1,pcr
                bcc     sm_sk
                addd    m_a,pcr
sm_sk           lsl     m_a+1,pcr
                rol     m_a,pcr
                leax    -1,x
                bne     sm_lp
                lsr     math_sgn,pcr
                bcc     sm_x
                nega
                negb
                sbca    #0
sm_x            puls    x,y,u,pc

sdiv16          pshs    x,u
                tfr     y,x
                beq     sd_div0
                clr     math_sgn,pcr
                tsta
                bpl     sd_p1
                inc     math_sgn,pcr
                nega
                negb
                sbca    #0
sd_p1           std     m_a,pcr
                tfr     y,d
                tsta
                bpl     sd_p2
                inc     math_sgn,pcr
                nega
                negb
                sbca    #0
sd_p2           std     m_b,pcr
                ldd     #0
                ldx     #16
sd_lp           lsl     m_a+1,pcr
                rol     m_a,pcr
                rolb
                rola
                cmpd    m_b,pcr
                blo     sd_n
                subd    m_b,pcr
                inc     m_a+1,pcr
sd_n            leax    -1,x
                bne     sd_lp
                tfr     d,y
                ldd     m_a,pcr
                lsr     math_sgn,pcr
                bcc     sd_x
                nega
                negb
                sbca    #0
sd_x            puls    x,u,pc
sd_div0         ldd     #0
                ldy     #0
                puls    x,u,pc

;----------------------------------------------------------------------
; Token Table, Keywords & Strings
;----------------------------------------------------------------------
tok_table       fcb     TOK_REM
                fcn     "REM"
                fcb     TOK_PRINT
                fcn     "PRINT"
                fcb     TOK_INPUT
                fcn     "INPUT"
                fcb     TOK_CLS
                fcn     "CLS"
                fcb     TOK_LET
                fcn     "LET"
                fcb     TOK_DIM
                fcn     "DIM"
                fcb     TOK_DATA
                fcn     "DATA"
                fcb     TOK_READ
                fcn     "READ"
                fcb     TOK_RESTORE
                fcn     "RESTORE"
                fcb     TOK_GOSUB
                fcn     "GOSUB"
                fcb     TOK_GOTO
                fcn     "GOTO"
                fcb     TOK_RETURN
                fcn     "RETURN"
                fcb     TOK_FOR
                fcn     "FOR"
                fcb     TOK_TO
                fcn     "TO"
                fcb     TOK_STEP
                fcn     "STEP"
                fcb     TOK_NEXT
                fcn     "NEXT"
                fcb     TOK_WHILE
                fcn     "WHILE"
                fcb     TOK_WEND
                fcn     "WEND"
                fcb     TOK_LOOP
                fcn     "LOOP"
                fcb     TOK_REPEAT
                fcn     "REPEAT"
                fcb     TOK_UNTIL
                fcn     "UNTIL"
                fcb     TOK_IF
                fcn     "IF"
                fcb     TOK_THEN
                fcn     "THEN"
                fcb     TOK_END
                fcn     "END"
                fcb     TOK_STOP
                fcn     "STOP"
                fcb     TOK_AND
                fcn     "AND"
                fcb     TOK_OR
                fcn     "OR"
                fcb     TOK_NOT
                fcn     "NOT"
                fcb     TOK_PATTERN
                fcn     "PATTERN"
                fcb     TOK_FRECT
                fcn     "FRECT"
                fcb     TOK_RECT
                fcn     "RECT"
                fcb     TOK_LINE
                fcn     "LINE"
                fcb     TOK_DIALOG
                fcn     "DIALOG"
                fcb     TOK_MOUSEX
                fcn     "MOUSEX"
                fcb     TOK_MOUSEY
                fcn     "MOUSEY"
                fcb     TOK_RND
                fcn     "RND"
                fcb     TOK_LEN
                fcn     "LEN"
                fcb     TOK_ASC
                fcn     "ASC"
                fcb     TOK_VAL
                fcn     "VAL"
                fcb     TOK_CHR
                fcn     "CHR$"
                fcb     TOK_STR
                fcn     "STR$"
                fcb     TOK_LEFT
                fcn     "LEFT$"
                fcb     TOK_RIGHT
                fcn     "RIGHT$"
                fcb     TOK_MID
                fcn     "MID$"
                fcb     TOK_LOAD
                fcn     "LOAD"
                fcb     TOK_SAVE
                fcn     "SAVE"
                fcb     TOK_SYSINFO
                fcn     "SYSINFO"
                fcb     TOK_SETPOS
                fcn     "SETPOS"
                fcb     TOK_INVRECT
                fcn     "INVRECT"
                fcb     TOK_WINDOW
                fcn     "WINDOW"
                fcb     TOK_FONT
                fcn     "FONT"
                fcb     TOK_BUTTON
                fcn     "BUTTON"
                fcb     TOK_MENU
                fcn     "MENU"
                fcb     TOK_MAINLOOP
                fcn     "MAINLOOP"
                fcb     TOK_MOUSEIN
                fcn     "MOUSEIN"
                fcb     TOK_ABS
                fcn     "ABS"
                fcb     TOK_SGN
                fcn     "SGN"
                fcb     TOK_INT
                fcn     "INT"
                fcb     TOK_SQR
                fcn     "SQR"
                fcb     TOK_SIN
                fcn     "SIN"
                fcb     TOK_COS
                fcn     "COS"
                fcb     TOK_SOUND
                fcn     "SOUND"
                fcb     TOK_SAY
                fcn     "SAY"
                fcb     TOK_VALLOC
                fcn     "VALLOC"
                fcb     TOK_VPOKE
                fcn     "VPOKE"
                fcb     TOK_VPEEK
                fcn     "VPEEK"
                fcb     0

s_banner1       fcb     BOLDON
                fcc     "TigerBASIC v1.0 (Stages 1-5)"
                fcb     PLAINTEXT,0
s_banner2       fcn     "Type RUN, LIST, NEW or line# code."
s_prompt        fcn     "> "
s_cleared       fcc     "Ready."
                fcb     CR,0
s_demoload      fcc     "Demo loaded."
                fcb     CR,0
s_break         fcc     "BREAK"
                fcb     CR,0
s_synerr        fcc     "SYNTAX ERROR"
                fcb     CR,0
s_undef         fcc     "UNDEF LINE"
                fcb     CR,0
s_full          fcc     "OUT OF MEMORY"
                fcb     CR,0
s_about1        fcb     BOLDON
                fcc     "TigerBASIC for TIGER"
                fcb     PLAINTEXT,0
s_about2        fcn     "6809 BASIC + GUI, Sound & VM"
s_user_dir      fcn     "USER"
s_open_ttl      fcn     "Open BASIC Program:"
s_save_ttl      fcn     "Save BASIC Program:"
s_loaded        fcc     "Loaded."
                fcb     CR,0
s_saved         fcc     "Saved."
                fcb     CR,0
s_notfound      fcc     "FILE NOT FOUND"
                fcb     CR,0
s_diskerr       fcc     "DISK ERROR"
                fcb     CR,0

kw_run          fcn     "RUN"
kw_list         fcn     "LIST"
kw_new          fcn     "NEW"
kw_demo         fcn     "DEMO"
kw_edit         fcn     "EDIT"
kw_quit         fcn     "QUIT"

                include "tiger4.inc"    ; TIGER 4 (4x8 font for Width 64)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace (allocated in RAM after mod_end via header M_MEM)
;----------------------------------------------------------------------
ws_start        equ     mod_end
con_x           equ     ws_start+0
con_y           equ     ws_start+2
tmp_ch          equ     ws_start+3
in_len          equ     ws_start+5
inbuf           equ     ws_start+6
tokbuf          equ     inbuf+INBUF_CAP
tok_out         equ     tokbuf+TOKBUF_CAP
tok_cnt         equ     tok_out+2
tok_rem         equ     tok_cnt+1
tmp_tok         equ     tok_rem+1
tmp_lnum        equ     tmp_tok+1
tmp_ptr         equ     tmp_lnum+2
tmp_len         equ     tmp_ptr+2
ins_pt          equ     tmp_len+1
rec_sz          equ     ins_pt+2
src_end         equ     rec_sz+2
prog_end        equ     src_end+2
cur_rec         equ     prog_end+2
pc_ptr          equ     cur_rec+2
data_rec        equ     pc_ptr+2
data_ptr        equ     data_rec+2
stop_flag       equ     data_ptr+2
jump_flag       equ     stop_flag+1
pr_semi         equ     jump_flag+1
tmp_val         equ     pr_semi+1
tmp_var         equ     tmp_val+2
tmp_isstr       equ     tmp_var+1
for_var         equ     tmp_isstr+1
for_lim         equ     for_var+1
for_step        equ     for_lim+2
rnd_seed        equ     for_step+2
math_sgn        equ     rnd_seed+2
m_a             equ     math_sgn+1
m_b             equ     m_a+2
fsd_lz          equ     m_b+2
fsd_d           equ     fsd_lz+1
gosub_sp        equ     fsd_d+1
gosub_stk       equ     gosub_sp+1
for_sp          equ     gosub_stk+(MAX_GOSUB*4)
for_stk         equ     for_sp+1
loop_sp         equ     for_stk+(MAX_FOR*9)
loop_stk        equ     loop_sp+1
vars            equ     loop_stk+(MAX_LOOP*5)
arr_used        equ     vars+52
arr_meta        equ     arr_used+2
arr_pool        equ     arr_meta+(26*4)
str_vars        equ     arr_pool+ARR_POOL_SZ
str_res         equ     str_vars+STR_POOL_SZ
str_tmp1        equ     str_res+STR_TMP_SZ
str_tmp2        equ     str_tmp1+STR_TMP_SZ
str_cmp1        equ     str_tmp2+STR_TMP_SZ
dlg_buf         equ     str_cmp1+STR_TMP_SZ
progbuf         equ     dlg_buf+DLGSTR_CAP
fname_buf       equ     progbuf+PROG_CAP
saved_dir       equ     fname_buf+18
file_hdr        equ     saved_dir+2
btn_cnt         equ     file_hdr+256
btn_x           equ     btn_cnt+1
btn_y           equ     btn_x+2
btn_w           equ     btn_y+1
btn_ln          equ     btn_w+2
btn_tab         equ     btn_ln+2
um_cnt          equ     btn_tab+(8*8)
um_ttl          equ     um_cnt+1
um_strs         equ     um_ttl+17
um_lines        equ     um_strs+(6*17)
usr_menu        equ     um_lines+(6*2)
usr_sub         equ     usr_menu+12
ev_pending      equ     usr_sub+37
ev_line         equ     ev_pending+1
snd_isopen      equ     ev_line+2
con_wide        equ     snd_isopen+1
ed_top          equ     con_wide+1
ed_cur          equ     ed_top+1
ed_cnt          equ     ed_cur+1
ed_row          equ     ed_cnt+1
ws_end          equ     ed_row+1
