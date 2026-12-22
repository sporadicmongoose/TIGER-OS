; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; zmachine.asm - Z-Machine v3 (ZIP) Interpreter for TIGER
;                Plays Zork I, Zork II, and Zork III (and any .Z3)
;
; Architecture:
;   - Dynamic memory (0..stat_base, up to 12,800 B) in base RAM (dyn_ram)
;   - Static + High memory (up to 128 KB) paged from disk via ReadLSN
;     through a 4-sector (1 KB) cache directly from the .Z3 RBF file
;   - Supports 64-col TIGER 4 (default) and 40-col System Font
;   - Top status bar (Location + Score/Moves), word-wrapped scrolling
;     console with [MORE] pager, and full Z-machine v3 opcode set
;   - Menu: TIGER logo (About / Help), file (Zork I / II / III / Open /
;     Quit), view (Width 64 / Width 40). Press Esc at prompt to use menus.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"    ; g_dirty

SCR_W           equ     256
SCR_H           equ     192
MB_H            equ     13
STAT_Y          equ     14              ; status line (14..23)
CON_TOP         equ     25              ; scrolling text area (25..184)
CON_BOT         equ     185
CON_LH          equ     10
CON_ROWS        equ     16

DYN_CAP         equ     12548           ; covers Zork 1 (11.3K), 2 (11.8K), 3 (12548B)
CACHE_SLOTS     equ     1               ; 1 * 256 = 256 bytes sector cache
ZSTACK_CAP      equ     28              ; 28 words (56 bytes)
FRAMES_CAP      equ     8               ; 8 call frames * 36 bytes = 288 bytes
FRAME_SZ        equ     36              ; ret_pc(3), ret_var(1), arg_cnt(1), old_sp(1), locals(30)
INBUF_CAP       equ     40
FD_SEG          equ     $10
MOOH_TR0        equ     $FFA0
MOOH_OWN        equ     $3F

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     zm_start
                fdb     ws_end-mod_end
mod_name        fcs     "Zork"

;----------------------------------------------------------------------
; Startup & Main Loop
;----------------------------------------------------------------------
zm_start        jsr     UseSystemFont
                lda     #$C0
                sta     <dispBufferOn

                lbsr    ws_init
                lbsr    scr_init

                leax    zm_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu

                leax    zm_key,pcr
                stx     keyVector

                ; Auto-launch ZORK1.Z3 from USER/, else ZORK2.Z3, else ZORK3.Z3
                leax    s_zork1,pcr
                lbsr    load_and_run
                tst     z_loaded,pcr
                bne     zm_ml
                leax    s_zork2,pcr
                lbsr    load_and_run
                tst     z_loaded,pcr
                bne     zm_ml
                leax    s_zork3,pcr
                lbsr    load_and_run

zm_ml           jmp     MainLoop

ws_init         leax    ws_start,pcr
                ldd     #ws_end-ws_start
wsi_l           clr     ,x+
                subd    #1
                bne     wsi_l
                ldd     #$4D2B          ; wide_mode = 0 (default 40-col)
                std     z_rng,pcr
                rts

scr_init        clra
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
zm_menu         fcb     0,12
                fdb     0,60
                fcb     HORIZONTAL|3
                fdb     mt_tiger
                fcb     SUB_MENU
                fdb     m_tiger
                fdb     mt_file
                fcb     SUB_MENU
                fdb     m_file
                fdb     mt_view
                fcb     SUB_MENU
                fdb     m_view

m_tiger         fcb     12,34
                fdb     0,59
                fcb     VERTICAL|2
                fdb     mi_about
                fcb     MENU_ACTION
                fdb     act_about
                fdb     mi_help
                fcb     MENU_ACTION
                fdb     act_help

m_file          fcb     12,89
                fdb     16,76
                fcb     VERTICAL|7
                fdb     mi_save
                fcb     MENU_ACTION
                fdb     act_save
                fdb     mi_restore
                fcb     MENU_ACTION
                fdb     act_restore
                fdb     mi_z1
                fcb     MENU_ACTION
                fdb     act_z1
                fdb     mi_z2
                fcb     MENU_ACTION
                fdb     act_z2
                fdb     mi_z3
                fcb     MENU_ACTION
                fdb     act_z3
                fdb     mi_open
                fcb     MENU_ACTION
                fdb     act_open
                fdb     mi_quit
                fcb     MENU_ACTION
                fdb     act_quit

m_view          fcb     12,56
                fdb     35,108
                fcb     VERTICAL|4
                fdb     mi_w64
                fcb     MENU_ACTION
                fdb     act_w64
                fdb     mi_w40
                fcb     MENU_ACTION
                fdb     act_w40
                fdb     mi_kclk
                fcb     MENU_ACTION
                fdb     act_kclk
                fdb     mi_ksil
                fcb     MENU_ACTION
                fdb     act_ksil

mt_tiger        fcb     127,0
mt_file         fcn     "file"
mt_view         fcn     "view"
mi_about        fcn     "About Zork"
mi_help         fcn     "Help"
mi_save         fcn     "Save..."
mi_restore      fcn     "Restore..."
mi_z1           fcn     "Zork I"
mi_z2           fcn     "Zork II"
mi_z3           fcn     "Zork III"
mi_open         fcn     "Open..."
mi_quit         fcn     "Quit"
mi_w64          fcn     "Width 64 (4px)"
mi_w40          fcn     "Width 40 (8px)"
mi_kclk         fcn     "Keyclicks"
mi_ksil         fcn     "Silence"

act_about       jsr     GotoFirstMenu
                leax    s_about1,pcr
                stx     <r5
                leax    s_about2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_help        jsr     GotoFirstMenu
                leax    s_help1,pcr
                stx     <r5
                leax    s_help2,pcr
                stx     <r6
                leax    dlg_two,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_save        jsr     GotoFirstMenu
                leax    s_cmd_save,pcr
                bra     act_inject_cmd

act_restore     jsr     GotoFirstMenu
                leax    s_cmd_rest,pcr

act_inject_cmd  tst     z_loaded,pcr
                beq     aic_x
                tst     z_paused,pcr
                beq     aic_x
                pshs    x
                lbsr    erase_cursor
                puls    x
                leay    inbuf,pcr
                clr     in_len,pcr
aic_cp          lda     ,x+
                beq     aic_go
                sta     ,y+
                inc     in_len,pcr
                pshs    x,y
                lbsr    con_putc_raw
                puls    x,y
                bra     aic_cp
aic_go          lbra    zs_done
aic_x           rts

act_z1          jsr     GotoFirstMenu
                leax    s_zork1,pcr
                lbra    load_and_run

act_z2          jsr     GotoFirstMenu
                leax    s_zork2,pcr
                lbra    load_and_run

act_z3          jsr     GotoFirstMenu
                leax    s_zork3,pcr
                lbra    load_and_run

act_open        jsr     GotoFirstMenu
                leax    s_open_ttl,pcr
                stx     <r6
                leax    fname_buf,pcr
                stx     <r5
                clr     fname_buf,pcr
                leax    dlg_fname,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     sysDBData
                cmpa    #OK
                bne     ao_x
                tst     fname_buf,pcr
                beq     ao_x
                leax    fname_buf,pcr
                lbra    load_and_run
ao_x            rts

act_w64         lda     #1
                sta     wide_mode,pcr
                bra     aw_clr
act_w40         clr     wide_mode,pcr
aw_clr          lbsr    con_clear
aw_res          jsr     GotoFirstMenu
                tst     z_paused,pcr
                beq     aw_x
                lbra    zm_resume
aw_x            rts

act_kclk        lda     #1
                sta     key_click,pcr
                bsr     do_keyclick
                bra     aw_res

act_ksil        clr     key_click,pcr
                lda     $FF23
                anda    #$F7
                sta     $FF23
                bra     aw_res

do_keyclick     tst     key_click,pcr
                beq     dkc_x
                pshs    a,b
                lda     $FF23
                pshs    a
                ora     #$08
                sta     $FF23
                lda     $FF22
                eora    #$02
                sta     $FF22
                ldb     #60
dkc_dly         decb
                bne     dkc_dly
                eora    #$02
                sta     $FF22
                puls    a
                sta     $FF23
                puls    a,b
dkc_x           rts

act_quit        lbsr    mooh_free
                jsr     GotoFirstMenu
                jmp     EnterDeskTop

zm_key          tst     z_paused,pcr
                beq     zk_x
                tst     z_loaded,pcr
                beq     zk_x
                lda     keyData
                beq     zk_x
                cmpa    #CR
                beq     zk_cr
                cmpa    #BACKSPACE
                beq     zk_bs
                cmpa    #KEY_DELETE
                beq     zk_bs
                cmpa    #$20
                blo     zk_x
                cmpa    #$7E
                bhi     zk_x
                ldb     in_len,pcr
                cmpb    #INBUF_CAP-1
                bhs     zk_x
                lbsr    do_keyclick
                pshs    a
                lbsr    erase_cursor
                puls    a
                leax    inbuf,pcr
                ldb     in_len,pcr
                sta     b,x
                inc     in_len,pcr
                lbsr    con_putc_raw
                lbra    draw_cursor
zk_cr           lbsr    do_keyclick
                lbra    zs_done
zk_bs           lbsr    do_keyclick
                lbra    gk_bs
zk_x            rts

zm_resume       tst     z_loaded,pcr
                beq     zk_x
                lbsr    z_show_status
                lbra    z_sread_resume

dlg_two         fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,24,r5
                fcb     DBVARSTR,12,40,r6
                fcb     OK,2,72
                fcb     0

dlg_fname       fcb     DEF_DB_POS|1
                fcb     DBVARSTR,12,20,r6
                fcb     DBGETSTRING,12,38,r5,16
                fcb     OK,2,72
                fcb     CANCEL,12,72
                fcb     0

;----------------------------------------------------------------------
; Story File Loader (X = filename in USER/ or root on drive 0)
;----------------------------------------------------------------------
load_and_run    pshs    x
                clr     z_loaded,pcr
                clr     z_paused,pcr
                lbsr    con_clear
                leax    s_loading,pcr
                lbsr    con_puts
                ldx     ,s
                lbsr    con_puts
                lbsr    con_nl

                ldd     #0
                jsr     SetCurDir
                bcc     lar_u
                jsr     OpenDisk
                lbcs    lar_err
                ldd     #0
                jsr     SetCurDir
                lbcs    lar_err
lar_u           leax    s_userdir,pcr
                stx     <r6
                jsr     FindFile
                bcs     lar_find
                lda     <r1L
                deca
                ldb     <r1H
                jsr     SetCurDir

lar_find        ldx     ,s
                stx     <r6
                jsr     FindFile
                lbcs    lar_err

                ; Read RBF file descriptor into cache_buf, its first 64 bytes to story_fd
                ; (9 segments: a story in more pieces is not read; the room is not
                ; there: program + workspace are the whole 85-page pool on 64K)
                lda     <r1L
                deca
                ldb     <r1H
                leax    cache_buf,pcr
                jsr     ReadLSN
                lbcs    lar_err
                leax    cache_buf,pcr
                leay    story_fd,pcr
                ldb     #64
lar_cfd         lda     ,x+
                sta     ,y+
                decb
                bne     lar_cfd

                ; Invalidate sector cache
                leax    cache_hi,pcr
                ldb     #CACHE_SLOTS
lar_ic          lda     #$FF
                sta     ,x+
                decb
                bne     lar_ic
                clr     cache_next,pcr
                lbsr    mooh_free
                lbsr    mooh_preload

                ; Load first sector (0) to inspect Z-machine header ($0E = stat_base)
                clra
                ldx     #0
                lbsr    z_rd_sec_raw    ; reads sector 0 into dyn_ram+0
                lbcs    lar_err

                ldd     dyn_ram+$0E,pcr
                cmpd    #DYN_CAP
                lbhi    lar_err
                std     stat_base,pcr

                ; Load remaining full dynamic memory sectors (1 .. (stat_base>>8)-1)
                tfr     a,b             ; B = full sectors
                lda     #1
lar_ld          pshs    a,b
                cmpa    1,s
                bhs     lar_ld_part
                ; Read sector A into dyn_ram + A*256
                clrb                    ; D = A * 256
                leay    dyn_ram,pcr
                leax    d,y
                pshs    x
                tfr     a,b
                clra
                lbsr    sec_to_lsn      ; D = LSN
                puls    x
                bcs     lar_ld_err
                jsr     ReadLSN
                bcs     lar_ld_err
                puls    a,b
                inca
                bra     lar_ld

lar_ld_part     puls    a,b
                ldb     stat_base+1,pcr
                beq     lar_ld_done2
                lda     stat_base,pcr
                tfr     a,b
                clra
                lbsr    sec_to_lsn
                lbcs    lar_err
                leax    cache_buf,pcr
                jsr     ReadLSN
                lbcs    lar_err
                lda     stat_base,pcr
                clrb
                leay    dyn_ram,pcr
                leay    d,y
                leax    cache_buf,pcr
                ldb     stat_base+1,pcr
lar_ld_cp       lda     ,x+
                sta     ,y+
                decb
                bne     lar_ld_cp
                bra     lar_ld_done2

lar_ld_err      puls    a,b
                lbra    lar_err

lar_ld_done     puls    a,b
lar_ld_done2    puls    x
                ; Set save filename template "ZORK<n>.S1" from story name X
                pshs    x
                leax    s_savname,pcr
                leay    sav_fname,pcr
lld_sn          lda     ,x+
                sta     ,y+
                bne     lld_sn
                puls    x
                lda     4,x
                cmpa    #'1'
                blo     lld_sn0
                cmpa    #'3'
                bls     lld_sns
lld_sn0         lda     #'0'
lld_sns         leay    sav_fname,pcr
                sta     4,y

                ; Extract header pointers
                ldd     dyn_ram+$04,pcr
                std     himem_base,pcr
                ldd     dyn_ram+$06,pcr
                std     z_pc_lo,pcr
                clr     z_pc_hi,pcr
                ldd     dyn_ram+$08,pcr
                std     dict_base,pcr
                ldd     dyn_ram+$0A,pcr
                std     obj_base,pcr
                ldd     dyn_ram+$0C,pcr
                std     glob_base,pcr
                ldd     dyn_ram+$18,pcr
                std     abb_base,pcr

                ; Set interpreter flags (status line available)
                lda     dyn_ram+$01,pcr
                anda    #$DF            ; bit 5 = 0 (split/status OK)
                sta     dyn_ram+$01,pcr

                clr     z_sp,pcr
                clr     call_sp,pcr
                clr     more_lines,pcr
                lda     #1
                sta     z_loaded,pcr

                lbsr    con_clear
                lbsr    z_show_status
                lbra    z_run

lar_err         puls    x
                leax    s_notfound,pcr
                lbsr    con_puts
                lbsr    con_nl
                rts

;----------------------------------------------------------------------
; Z-Machine Memory & RBF Paging
;   sec_to_lsn: D = 0-based file sector -> D = disk LSN (Carry set if OOB)
;----------------------------------------------------------------------
sec_to_lsn      std     tmp_sec,pcr
                leax    story_fd+FD_SEG,pcr
stl_l           ldd     3,x             ; segment sector count
                beq     stl_oob
                cmpd    tmp_sec,pcr
                bhi     stl_hit
                ; tmp_sec -= seg_cnt
                pshs    x
                ldd     tmp_sec,pcr
                subd    3,x
                std     tmp_sec,pcr
                puls    x
                leax    5,x
                pshs    x
                leay    story_fd+64,pcr
                cmpy    ,s++
                bhi     stl_l
stl_oob         orcc    #1
                rts
stl_hit         ldd     1,x             ; segment start LSN (low 16 bits)
                addd    tmp_sec,pcr
                andcc   #~1
                rts

read_story_sec  cmpd    mooh_secs,pcr
                bhs     rss_disk
                ldu     #0
                lbsr    mooh_rw_sec
                andcc   #~1
                rts
rss_disk        pshs    x
                bsr     sec_to_lsn
                puls    x
                bcs     rss_x
                jmp     ReadLSN
rss_x           rts

; Free any MOOH blocks reserved by Zork
mooh_free       lda     mooh_nblks,pcr
                beq     mf_x
                adda    moohN
                sta     moohN
                clr     mooh_nblks,pcr
                clr     mooh_secs,pcr
                clr     mooh_secs+1,pcr
mf_x            rts

; Preload story sectors (0..EOF) into MOOH extended RAM if available
; (0.674) off: the blocks were taken by lowering moohN behind the memory
; manager's back (rule 13: through the calls). On a MOOH or CoCo 3 the
; Disk Cache already keeps the sectors read in its blocks.
mooh_preload    rts
                tst     mmuKind
                beq     mp_x
                lda     moohN
                beq     mp_x
                sta     mooh_top,pcr
                clr     tmp_i,pcr
mp_lp           ldd     mooh_secs,pcr
                lbsr    sec_to_lsn
                bcs     mp_x
                leax    cache_buf,pcr
                jsr     ReadLSN
                bcs     mp_x
                tst     tmp_i,pcr
                bne     mp_wr
                tst     moohN
                beq     mp_x
                dec     moohN
                inc     mooh_nblks,pcr
mp_wr           ldd     mooh_secs,pcr
                leax    cache_buf,pcr
                ldu     #1
                bsr     mooh_rw_sec
                ldd     mooh_secs,pcr
                addd    #1
                std     mooh_secs,pcr
                inc     tmp_i,pcr
                lda     tmp_i,pcr
                cmpa    #28
                blo     mp_lp
                clr     tmp_i,pcr
                bra     mp_lp
mp_x            rts

; D = story sector (< mooh_secs), X = buffer (< $6000), U = 0 read / else write
mooh_rw_sec     pshs    d,x,y,u
                clr     ,-s
mrs_div         cmpd    #28
                blo     mrs_got
                subd    #28
                inc     ,s
                bra     mrs_div
mrs_got         tfr     b,a
                clrb
                addd    #$6000
                tfr     d,y
                lda     mooh_top,pcr
                suba    ,s+
                deca
                adda    moohB0
                ldx     2,s
                ldu     6,s
                pshs    cc
                orcc    #$50
                sta     MOOH_TR0+3
                clrb
                cmpu    #0
                bne     mrs_w
mrs_r           lda     ,y+
                sta     ,x+
                decb
                bne     mrs_r
                bra     mrs_unmap
mrs_w           lda     ,x+
                sta     ,y+
                decb
                bne     mrs_w
mrs_unmap       lda     win3
                sta     MOOH_TR0+3
                puls    cc
                puls    d,x,y,u,pc

z_rd_sec_raw    ldd     #0
                lbsr    sec_to_lsn
                bcs     zrs_x
                leax    dyn_ram,pcr
                jmp     ReadLSN
zrs_x           rts

; Read byte at 24-bit Z-addr (A = hi, X = lo) -> A = byte
z_mem_rd_b      tsta
                bne     zmr_cache
                cmpx    stat_base,pcr
                bhs     zmr_cache
                leay    dyn_ram,pcr
                tfr     x,d
                lda     d,y
                rts

zmr_cache       ; Sector = (A << 8) | (X_hi)
                pshs    x               ; ,s = X_hi, 1,s = X_lo
                ldb     ,s              ; B = X_hi
                ; A = sec_hi, B = sec_lo
                pshs    a,b             ; ,s = sec_hi, 1,s = sec_lo, 2,s = X_hi, 3,s = X_lo
                clrb
                leax    cache_hi,pcr
                leay    cache_lo,pcr
zmc_l           lda     b,x
                cmpa    ,s
                bne     zmc_nx
                lda     b,y
                cmpa    1,s
                beq     zmc_hit
zmc_nx          incb
                cmpb    #CACHE_SLOTS
                blo     zmc_l

                ; Cache miss: load into cache_next
                ldb     cache_next,pcr
                lda     ,s
                sta     b,x
                lda     1,s
                sta     b,y
                inc     cache_next,pcr
                lda     cache_next,pcr
                cmpa    #CACHE_SLOTS
                blo     zmc_rd
                clr     cache_next,pcr
zmc_rd          pshs    b               ; save slot
                lda     #0
                exg     a,b             ; D = slot * 256
                leax    cache_buf,pcr
                leax    d,x
                ldd     1,s             ; D = sector
                lbsr    read_story_sec
                puls    b               ; slot
zmc_hit         ; B = slot, 3,s = X_lo
                lda     #0
                exg     a,b             ; D = slot * 256
                addb    3,s             ; + X_lo
                adca    #0
                leax    cache_buf,pcr
                lda     d,x
                leas    4,s
                rts
zmc_err         puls    b
                leas    4,s
                clra
                rts

; Read 16-bit word at (A, X) -> D
z_rd_w          pshs    a,x
                lbsr    z_mem_rd_b
                tfr     a,b             ; B = hi byte
                puls    a,x
                pshs    b
                leax    1,x
                cmpx    #0
                bne     zrw_n
                inca
zrw_n           lbsr    z_mem_rd_b
                tfr     a,b             ; B = lo byte
                puls    a               ; A = hi byte
                rts

; Write byte B to dyn_ram[X] (preserving X, Y, and D)
z_mem_wr_b      cmpx    stat_base,pcr
                bhs     zwb_x
                pshs    d,y
                leay    dyn_ram,pcr
                tfr     x,d
                leay    d,y
                lda     1,s
                sta     ,y
                puls    d,y
zwb_x           rts

; Write word D to dyn_ram[X]
z_mem_wr_w      cmpx    stat_base,pcr
                bhs     zwb_x
                pshs    d
                leay    dyn_ram,pcr
                tfr     x,d
                leay    d,y
                puls    d
                std     ,y
                rts

; Fetch byte at z_pc -> A, increment z_pc
z_fetch_b       lda     z_pc_hi,pcr
                ldx     z_pc_lo,pcr
                lbsr    z_mem_rd_b
                pshs    a
                ldd     z_pc_lo,pcr
                addd    #1
                std     z_pc_lo,pcr
                bne     zfb_x
                inc     z_pc_hi,pcr
zfb_x           puls    a,pc

; Fetch word at z_pc -> D, advance z_pc by 2
z_fetch_w       bsr     z_fetch_b
                pshs    a
                bsr     z_fetch_b
                tfr     a,b
                puls    a,pc

;----------------------------------------------------------------------
; Z-Machine Stack & Variables
;----------------------------------------------------------------------
z_push          pshs    d
                ldb     z_sp,pcr
                cmpb    #ZSTACK_CAP
                bhs     zp_x
                lslb
                leax    z_stack,pcr
                leax    b,x
                puls    d
                std     ,x
                inc     z_sp,pcr
                rts
zp_x            puls    d,pc

z_pop           tst     z_sp,pcr
                beq     zpo_0
                dec     z_sp,pcr
                ldb     z_sp,pcr
                lslb
                leax    z_stack,pcr
                ldd     b,x
                rts
zpo_0           ldd     #0
                rts

; Get variable A (0=pop, 1..15=local, 16..255=global) -> D
z_get_var       tsta
                beq     z_pop
                cmpa    #16
                bhs     zgv_glob
                deca
                lsla
                ldx     cur_frame,pcr
                leax    6,x             ; locals start at offset 6
                ldd     a,x
                rts
zgv_glob        suba    #16
                ldb     #2
                mul
                addd    glob_base,pcr
                tfr     d,x
                clra
                lbra    z_rd_w

; Set variable A = tmp_val (0=push, 1..15=local, 16..255=global)
z_set_var       tsta
                bne     zsv_n0
                ldd     tmp_val,pcr
                lbra    z_push
zsv_n0          cmpa    #16
                bhs     zsv_glob
                deca
                lsla
                ldx     cur_frame,pcr
                leax    6,x
                ldy     tmp_val,pcr
                sty     a,x
                rts
zsv_glob        suba    #16
                ldb     #2
                mul
                addd    glob_base,pcr
                tfr     d,x
                ldd     tmp_val,pcr
                lbra    z_mem_wr_w

;----------------------------------------------------------------------
; Main Z-Machine Execution Loop
;----------------------------------------------------------------------
z_run           clr     z_quit,pcr
zr_loop         tst     z_quit,pcr
                bne     zr_done
                tst     z_paused,pcr
                bne     zr_done
                bsr     z_step
                bra     zr_loop
zr_done         rts

z_step          lbsr    z_fetch_b
                sta     cur_op,pcr
                cmpa    #$80
                blo     zs_2op
                cmpa    #$B0
                blo     zs_1op
                cmpa    #$C0
                blo     zs_0op
                cmpa    #$E0
                blo     zs_2op_var
                ; VAR ($E0..$FF)
                anda    #$1F
                sta     op_num,pcr
                lbsr    fetch_var_args
                lbra    exec_var

zs_0op          anda    #$0F
                sta     op_num,pcr
                lbra    exec_0op

zs_1op          tfr     a,b
                lsrb
                lsrb
                lsrb
                lsrb
                andb    #3              ; type (0=lg, 1=sm, 2=var)
                anda    #$0F
                sta     op_num,pcr
                tfr     b,a
                lbsr    fetch_operand
                std     op_args+0,pcr
                lda     #1
                sta     op_argc,pcr
                lbra    exec_1op

zs_2op          ; Long 2OP ($00..$7F): bit 6=op1 type (0=sm,1=var), bit 5=op2 type
                anda    #$1F
                sta     op_num,pcr
                lda     #1              ; assume sm
                ldb     cur_op,pcr
                bitb    #$40
                beq     z2_t1
                lda     #2              ; var
z2_t1           lbsr    fetch_operand
                std     op_args+0,pcr
                lda     #1
                ldb     cur_op,pcr
                bitb    #$20
                beq     z2_t2
                lda     #2
z2_t2           lbsr    fetch_operand
                std     op_args+2,pcr
                lda     #2
                sta     op_argc,pcr
                lbra    exec_2op

zs_2op_var      anda    #$1F
                sta     op_num,pcr
                lbsr    fetch_var_args
                lbra    exec_2op

; Fetch operand of type A (0=large, 1=small, 2=var, 3=omitted) -> D
fetch_operand   tsta
                beq     fo_lg
                cmpa    #1
                beq     fo_sm
                cmpa    #2
                beq     fo_var
                ldd     #0
                rts
fo_lg           lbra    z_fetch_w
fo_sm           lbsr    z_fetch_b
                tfr     a,b
                clra
                rts
fo_var          lbsr    z_fetch_b
                lbra    z_get_var

; Fetch up to 4 operands from 1 type-byte -> op_args[0..3], op_argc
fetch_var_args  lbsr    z_fetch_b
                sta     var_types,pcr
                clr     op_argc,pcr
                clrb
fva_l           lda     var_types,pcr
                tfr     a,b
                lsra
                lsra
                lsra
                lsra
                lsra
                lsra                    ; A = top 2 bits (0..3)
                cmpa    #3
                beq     fva_done
                lsl     var_types,pcr
                lsl     var_types,pcr
                lbsr    fetch_operand
                pshs    d
                ldb     op_argc,pcr
                lslb
                leax    op_args,pcr
                leax    b,x
                puls    d
                std     ,x
                inc     op_argc,pcr
                lda     op_argc,pcr
                cmpa    #4
                blo     fva_l
fva_done        rts

; Store D into the variable whose number is fetched from next PC byte
z_store_res     pshs    d
                lbsr    z_fetch_b
                puls    x               ; X = value
                pshs    x
                tfr     a,b             ; B = var num
                puls    a               ; wait: X -> D
                ; reload D cleanly:
                tfr     x,d
                pshs    d
                ; A was var num! Let's re-write cleanly:
                rts

; Clean store_result(D): fetches var byte and stores D
store_result    pshs    d
                lbsr    z_fetch_b       ; A = var num
                tfr     a,b
                puls    x               ; X = value
                tfr     b,a             ; A = var num
                tfr     x,d             ; wait: X->D overwrites A!
                ; Use tmp_val!
                rts

z_store_d       std     tmp_val,pcr
                lbsr    z_fetch_b
                tfr     a,b
                ldx     tmp_val,pcr
                ; Store X into var B
                tstb
                bne     zsd_nv
                tfr     x,d
                lbra    z_push
zsd_nv          cmpb    #16
                bhs     zsd_gl
                decb
                lslb
                ldy     cur_frame,pcr
                leay    6,y
                stx     b,y
                rts
zsd_gl          subb    #16
                lda     #2
                mul
                addd    glob_base,pcr
                tfr     d,y
                tfr     x,d
                tfr     y,x
                lbra    z_mem_wr_w

; Branch helper: Carry set = condition true
z_branch        pshs    cc
                lbsr    z_fetch_b
                sta     br_b1,pcr
                bita    #$40            ; bit 6 = 1 -> 1-byte offset
                bne     zb_1b
                lbsr    z_fetch_b
                ldb     br_b1,pcr
                andb    #$3F
                bitb    #$20            ; sign-extend 14-bit
                beq     zb_p2
                orb     #$C0
zb_p2           exg     a,b             ; D = 14-bit signed offset
                bra     zb_chk
zb_1b           ldb     br_b1,pcr
                andb    #$3F
                clra
zb_chk          std     br_off,pcr
                puls    cc
                bcs     zb_true
                lda     br_b1,pcr
                bita    #$80
                beq     zb_take
                rts
zb_true         lda     br_b1,pcr
                bita    #$80
                bne     zb_take
                rts
zb_take         ldd     br_off,pcr
                beq     z_rfalse
                cmpd    #1
                beq     z_rtrue
                subd    #2
                ; Add signed D to 24-bit z_pc
                tfr     d,x
                tsta
                bpl     zbt_pos
                addd    z_pc_lo,pcr
                std     z_pc_lo,pcr
                bcs     zbt_x           ; no borrow if carry set
                dec     z_pc_hi,pcr
zbt_x           rts
zbt_pos         addd    z_pc_lo,pcr
                std     z_pc_lo,pcr
                bcc     zbt_x
                inc     z_pc_hi,pcr
                rts

z_rtrue         ldd     #1
                bra     z_ret_d
z_rfalse        ldd     #0
z_ret_d         std     tmp_val,pcr
                dec     call_sp,pcr
                ldb     call_sp,pcr
                lda     #FRAME_SZ
                mul
                leax    call_frames,pcr
                leax    d,x
                stx     cur_frame,pcr
                lda     ,x              ; ret_pc_hi
                sta     z_pc_hi,pcr
                ldd     1,x             ; ret_pc_lo
                std     z_pc_lo,pcr
                lda     4,x             ; old_sp
                sta     z_sp,pcr
                lda     3,x             ; ret_var
                pshs    a
                ; Restore cur_frame to caller's frame (call_sp - 1) if call_sp > 0
                ldb     call_sp,pcr
                beq     zrd_cf0
                decb
                lda     #FRAME_SZ
                mul
                leax    call_frames,pcr
                leax    d,x
                stx     cur_frame,pcr
zrd_cf0         puls    a
                ldx     tmp_val,pcr
                ; Store X into var A
                tsta
                bne     zrd_nv
                tfr     x,d
                lbra    z_push
zrd_nv          tfr     a,b
                lbra    zsd_nv

;----------------------------------------------------------------------
; 0OP Opcodes
;----------------------------------------------------------------------
exec_0op        lda     op_num,pcr
                beq     z_rtrue
                cmpa    #1
                beq     z_rfalse
                cmpa    #2
                lbeq    op_print
                cmpa    #3
                lbeq    op_print_ret
                cmpa    #4
                lbeq    zbt_x           ; nop
                cmpa    #5
                lbeq    op_save
                cmpa    #6
                lbeq    op_restore
                cmpa    #7
                lbeq    op_restart
                cmpa    #8
                lbeq    op_ret_popped
                cmpa    #9
                lbeq    op_pop
                cmpa    #10
                lbeq    op_quit
                cmpa    #11
                lbeq    con_nl_flush
                cmpa    #12
                lbeq    z_show_status
                cmpa    #13
                lbeq    op_verify
                rts

cd_save         ldd     #0
                jsr     SetCurDir
                bcs     cds_x
                leax    s_userdir,pcr
                stx     <r6
                jsr     FindFile
                bcs     cds_x
                lda     <r1L
                deca
                ldb     <r1H
                jsr     SetCurDir
                bcs     cds_x
                leax    s_savedir,pcr
                stx     <r6
                jsr     FindFile
                bcs     cds_ok          ; no SAVE folder -> use USER
                lda     <r1L
                deca
                ldb     <r1H
                jsr     SetCurDir
cds_ok          andcc   #~1
cds_x           rts

ask_slot        leax    s_slot,pcr
                lbsr    con_puts
as_lp           jsr     GetNextChar
                tsta
                beq     as_lp
                cmpa    #KEY_ESC
                beq     as_can
                cmpa    #'1'
                blo     as_lp
                cmpa    #'8'
                bhi     as_lp
                pshs    a
                lbsr    con_putc_raw
                lbsr    con_nl
                puls    a
                leax    sav_fname,pcr
                sta     7,x
                andcc   #~1
                rts
as_can          lbsr    con_nl
                orcc    #1
                rts

inval_cache     leax    cache_hi,pcr
                ldb     #CACHE_SLOTS
ic_lp           lda     #$FF
                sta     ,x+
                decb
                bne     ic_lp
                clr     cache_next,pcr
                rts

op_save         lbsr    ask_slot
                lbcs    op_save_fail
                lbsr    cd_save
                lbcs    op_save_fail
                leax    sav_fname,pcr
                stx     <r6
                jsr     FindFile
                bcs     os_new
                leax    sav_fname,pcr
                stx     <r0
                jsr     DeleteFile
os_new          leax    save_meta,pcr
                lda     z_pc_hi,pcr
                sta     0,x
                ldd     z_pc_lo,pcr
                std     1,x
                lda     z_sp,pcr
                sta     3,x
                lda     call_sp,pcr
                sta     4,x
                ldd     stat_base,pcr
                std     5,x

                ; save_bytes = (dyn_ram + stat_base) - save_meta
                leay    dyn_ram,pcr
                leay    d,y
                tfr     y,d
                leax    save_meta,pcr
                stx     tmp_ptr,pcr
                subd    tmp_ptr,pcr
                std     tmp_val,pcr     ; save_bytes
                addd    #255
                tfr     a,b             ; B = save_secs
                stb     tmp_i,pcr

                ; Clear 256-byte new FD in cache_buf
                leax    cache_buf,pcr
                clrb
os_clr          clr     ,x+
                decb
                bne     os_clr
                leax    cache_buf,pcr
                lda     #$03            ; FD.ATT = read+write
                sta     0,x
                ldd     tmp_val,pcr
                std     11,x            ; FD.SIZE low 16 bits

                ; Allocate FD sector
                clr     <r3L
                clr     <r3H
                jsr     SetNextFree
                lbcs    os_err_inv
                lda     <r3L
                deca
                ldb     <r3H
                std     tmp_fd_lsn,pcr

                ; Allocate & write save_secs data sectors, building FD_SEG in cache_buf
                leay    cache_buf+FD_SEG,pcr
                sty     tmp_seg,pcr
                ldd     #0
                std     tmp_next,pcr
os_wlp          tst     tmp_i,pcr
                beq     os_wfd
                jsr     SetNextFree
                lbcs    os_err_inv
                lda     <r3L
                deca
                ldb     <r3H
                pshs    d
                ldx     tmp_ptr,pcr
                jsr     WriteLSN
                puls    d
                lbcs    os_err_inv
                ldx     tmp_ptr,pcr
                leax    256,x
                stx     tmp_ptr,pcr

                ldy     tmp_seg,pcr
                cmpd    tmp_next,pcr
                bne     os_nseg
                ; Extend current segment
                pshs    d
                ldd     3,y
                addd    #1
                std     3,y
                puls    d
                addd    #1
                std     tmp_next,pcr
                bra     os_wnx
os_nseg         pshs    d
                ldd     tmp_next,pcr
                beq     os_s1
                leay    5,y
                leax    cache_buf+256,pcr
                pshs    y
                cmpx    ,s++
                bls     os_seg_ov
                sty     tmp_seg,pcr
os_s1           puls    d
                clr     0,y
                std     1,y
                addd    #1
                std     tmp_next,pcr
                ldd     #1
                std     3,y
os_wnx          dec     tmp_i,pcr
                bra     os_wlp
os_seg_ov       puls    d
                bra     os_err_inv

os_wfd          ldd     tmp_fd_lsn,pcr
                leax    cache_buf,pcr
                jsr     WriteLSN
                lbcs    os_err_inv

                ; Add directory entry in current directory (USER/SAVE)
                lbsr    os_add_dirent
                lbcs    os_err_inv
                lbsr    inval_cache
os_ok           orcc    #1
                lbra    z_branch

os_err_inv      lbsr    inval_cache
                lbra    op_save_fail

; Add sav_fname -> tmp_fd_lsn into current directory (uses cache_buf+256 as dir FD, cache_buf as dir sector)
os_add_dirent   jsr     GetCurDir
                lbcs    oad_err
                std     tmp_dir_fd,pcr
                leax    cache_buf,pcr
                jsr     ReadLSN
                lbcs    oad_err
                ; Extract dir_size, seg_lsn, seg_cnt from dir FD
                ldd     cache_buf+11,pcr
                std     tmp_val,pcr
                ldd     cache_buf+FD_SEG+1,pcr
                std     m_b,pcr
                ldd     cache_buf+FD_SEG+3,pcr
                std     m_res,pcr
                ldd     #0
                std     tmp_sec,pcr     ; byte offset in dir
oad_slp         ldd     tmp_sec,pcr
                cmpd    tmp_val,pcr
                bhs     oad_append
                ; Read sector (tmp_sec >> 8) of dir
                tfr     a,b
                clra
                addd    m_b,pcr
                std     tmp_next,pcr    ; dir data LSN
                leax    cache_buf,pcr
                jsr     ReadLSN
                lbcs    oad_err
                ; Scan up to 8 entries in this sector
                leax    cache_buf,pcr
                ldb     #8
oad_elp         pshs    b,x
                ldd     tmp_sec,pcr
                cmpd    tmp_val,pcr
                puls    b,x
                bhs     oad_append
                lda     ,x
                lbeq    oad_write
                pshs    b,x
                ldd     tmp_sec,pcr
                addd    #32
                std     tmp_sec,pcr
                puls    b,x
                leax    32,x
                decb
                bne     oad_elp
                bra     oad_slp

oad_append      ; Append at offset tmp_val; check if new sector needed
                ldb     tmp_val+1,pcr
                bne     oad_app_sec
                ; Need sector (tmp_val >> 8): check if within seg_cnt
                lda     tmp_val,pcr
                tfr     a,b
                clra
                cmpd    m_res,pcr
                blo     oad_app_sec
                ; Allocate 1 more sector for dir (contiguous)
                jsr     SetNextFree
                lbcs    oad_err
                lda     <r3L
                deca
                ldb     <r3H
                std     tmp_next,pcr
                ldd     m_res,pcr
                addd    #1
                std     m_res,pcr
                leax    cache_buf,pcr
                clrb
oad_z           clr     ,x+
                decb
                bne     oad_z
                bra     oad_app_wr
oad_app_sec     lda     tmp_val,pcr
                tfr     a,b
                clra
                addd    m_b,pcr
                std     tmp_next,pcr
                leax    cache_buf,pcr
                jsr     ReadLSN
                bcs     oad_err
oad_app_wr      ldb     tmp_val+1,pcr
                clra
                leax    cache_buf,pcr
                leax    d,x
                bsr     oad_write
                bcs     oad_err
                ; Update dir_size and seg_cnt in dir FD
                ldd     tmp_dir_fd,pcr
                leax    cache_buf,pcr
                jsr     ReadLSN
                bcs     oad_err
                ldd     tmp_val,pcr
                addd    #32
                std     cache_buf+11,pcr
                ldd     m_res,pcr
                std     cache_buf+FD_SEG+3,pcr
                ldd     tmp_dir_fd,pcr
                leax    cache_buf,pcr
                jmp     WriteLSN

oad_write       ; X = 32-byte dir entry slot in cache_buf; write name + FD LSN
                pshs    x
                ldb     #32
                tfr     x,y
oad_clr         clr     ,y+
                decb
                bne     oad_clr
                leay    sav_fname,pcr
oad_cpn         lda     ,y+
                beq     oad_cend
                sta     ,x+
                bra     oad_cpn
oad_cend        lda     ,-x
                ora     #$80            ; OS-9/RBF last-char high bit
                sta     ,x
                puls    x
                ldd     tmp_fd_lsn,pcr
                std     30,x
                ldd     tmp_next,pcr
                leax    cache_buf,pcr
                jmp     WriteLSN
oad_err         orcc    #1
                rts

op_restore      lbsr    ask_slot
                lbcs    op_save_fail
                lbsr    cd_save
                lbcs    op_save_fail
                leax    sav_fname,pcr
                stx     <r6
                jsr     FindFile
                lbcs    op_save_fail
                lda     <r1L
                deca
                ldb     <r1H
                leax    cache_buf,pcr
                jsr     ReadLSN
                lbcs    op_save_fail

                ; Read segments from cache_buf+FD_SEG into save_meta..
                leax    save_meta,pcr
                stx     tmp_ptr,pcr
                leay    cache_buf+FD_SEG,pcr
                sty     tmp_seg,pcr
or_slp          ldy     tmp_seg,pcr
                ldd     3,y             ; seg sector count
                beq     or_rdone
                std     tmp_val,pcr     ; sectors left in seg
                ldd     1,y             ; seg start LSN
                std     tmp_next,pcr
or_dlp          ldx     tmp_ptr,pcr
                leay    ws_end,pcr
                pshs    y
                cmpx    ,s++
                bhs     or_rdone
                ldd     tmp_next,pcr
                jsr     ReadLSN
                lbcs    os_err_inv
                ldx     tmp_ptr,pcr
                leax    256,x
                stx     tmp_ptr,pcr
                ldd     tmp_next,pcr
                addd    #1
                std     tmp_next,pcr
                ldd     tmp_val,pcr
                subd    #1
                std     tmp_val,pcr
                bne     or_dlp
                ldy     tmp_seg,pcr
                leay    5,y
                sty     tmp_seg,pcr
                leax    cache_buf+256,pcr
                pshs    y
                cmpx    ,s++
                bhi     or_slp

or_rdone        leax    save_meta,pcr
                lda     0,x
                sta     z_pc_hi,pcr
                ldd     1,x
                std     z_pc_lo,pcr
                lda     3,x
                sta     z_sp,pcr
                lda     4,x
                sta     call_sp,pcr
                beq     or_cf0
                tfr     a,b
                decb
                lda     #FRAME_SZ
                mul
                bra     or_cfs
or_cf0          ldd     #0
or_cfs          leax    call_frames,pcr
                leax    d,x
                stx     cur_frame,pcr
                lbsr    inval_cache
                lbra    os_ok

op_save_fail    andcc   #~1
                lbra    z_branch
op_verify       orcc    #1
                lbra    z_branch
op_ret_popped   lbsr    z_pop
                lbra    z_ret_d
op_pop          lbra    z_pop
op_quit         lda     #1
                sta     z_quit,pcr
                leax    s_bye,pcr
                lbra    con_puts
op_restart      leax    s_zork1,pcr
                lbra    load_and_run
op_print        lda     z_pc_hi,pcr
                ldx     z_pc_lo,pcr
                lbsr    z_print_str
                sta     z_pc_hi,pcr
                stx     z_pc_lo,pcr
                rts
op_print_ret    bsr     op_print
                lbsr    con_nl_flush
                lbra    z_rtrue

;----------------------------------------------------------------------
; 1OP Opcodes
;----------------------------------------------------------------------
exec_1op        lda     op_num,pcr
                beq     o1_jz
                cmpa    #1
                beq     o1_getsib
                cmpa    #2
                beq     o1_getchi
                cmpa    #3
                beq     o1_getpar
                cmpa    #4
                beq     o1_proplen
                cmpa    #5
                lbeq    o1_inc
                cmpa    #6
                lbeq    o1_dec
                cmpa    #7
                lbeq    o1_praddr
                cmpa    #9
                lbeq    o1_remobj
                cmpa    #10
                lbeq    o1_probj
                cmpa    #11
                lbeq    o1_ret
                cmpa    #12
                lbeq    o1_jump
                cmpa    #13
                lbeq    o1_prpaddr
                cmpa    #14
                lbeq    o1_load
                cmpa    #15
                lbeq    o1_not
                rts

o1_jz           ldd     op_args+0,pcr
                beq     o1_bt
o1_bf           andcc   #~1
                lbra    z_branch
o1_bt           orcc    #1
                lbra    z_branch

o1_getsib       lda     op_args+1,pcr
                lbsr    obj_addr        ; X = obj entry
                lda     5,x             ; sibling
                bra     o1_obj_res
o1_getchi       lda     op_args+1,pcr
                lbsr    obj_addr
                lda     6,x             ; child
o1_obj_res      pshs    a
                tfr     a,b
                clra
                lbsr    z_store_d
                puls    a
                tsta
                bne     o1_bt
                bra     o1_bf

o1_getpar       lda     op_args+1,pcr
                lbsr    obj_addr
                ldb     4,x             ; parent
                clra
                lbra    z_store_d

o1_proplen      ldx     op_args+0,pcr
                beq     o1pl_0
                leax    -1,x
                clra
                lbsr    z_mem_rd_b
                lsra
                lsra
                lsra
                lsra
                lsra
                inca
                tfr     a,b
                clra
                lbra    z_store_d
o1pl_0          ldd     #0
                lbra    z_store_d

o1_inc          lda     op_args+1,pcr
                pshs    a
                lbsr    z_get_var
                addd    #1
                bra     o1_id_s
o1_dec          lda     op_args+1,pcr
                pshs    a
                lbsr    z_get_var
                subd    #1
o1_id_s         std     tmp_val,pcr
                puls    a               ; var num
                lbra    z_set_var

o1_praddr       clra
                ldx     op_args+0,pcr
                lbra    z_print_str

o1_prpaddr      ldd     op_args+0,pcr
                aslb
                rola
                tfr     d,x
                lda     #0
                adca    #0
                lbra    z_print_str

o1_remobj       lda     op_args+1,pcr
                lbra    obj_remove

o1_probj        lda     op_args+1,pcr
                lbra    obj_print_name

o1_ret          ldd     op_args+0,pcr
                lbra    z_ret_d

o1_jump         ldd     op_args+0,pcr
                subd    #2
                tsta
                bpl     o1j_p
                addd    z_pc_lo,pcr
                std     z_pc_lo,pcr
                bcs     o1j_x
                dec     z_pc_hi,pcr
o1j_x           rts
o1j_p           addd    z_pc_lo,pcr
                std     z_pc_lo,pcr
                bcc     o1j_x
                inc     z_pc_hi,pcr
                rts

o1_load         lda     op_args+1,pcr
                lbsr    z_get_var
                lbra    z_store_d

o1_not          ldd     op_args+0,pcr
                coma
                comb
                lbra    z_store_d

;----------------------------------------------------------------------
; 2OP Opcodes
;----------------------------------------------------------------------
exec_2op        lda     op_num,pcr
                cmpa    #1
                lbeq    o2_je
                cmpa    #2
                lbeq    o2_jl
                cmpa    #3
                lbeq    o2_jg
                cmpa    #4
                lbeq    o2_decchk
                cmpa    #5
                lbeq    o2_incchk
                cmpa    #6
                lbeq    o2_jin
                cmpa    #7
                lbeq    o2_test
                cmpa    #8
                lbeq    o2_or
                cmpa    #9
                lbeq    o2_and
                cmpa    #10
                lbeq    o2_testattr
                cmpa    #11
                lbeq    o2_setattr
                cmpa    #12
                lbeq    o2_clrattr
                cmpa    #13
                lbeq    o2_store
                cmpa    #14
                lbeq    o2_insobj
                cmpa    #15
                lbeq    o2_loadw
                cmpa    #16
                lbeq    o2_loadb
                cmpa    #17
                lbeq    o2_getprop
                cmpa    #18
                lbeq    o2_getpaddr
                cmpa    #19
                lbeq    o2_getnextp
                cmpa    #20
                lbeq    o2_add
                cmpa    #21
                lbeq    o2_sub
                cmpa    #22
                lbeq    o2_mul
                cmpa    #23
                lbeq    o2_div
                cmpa    #24
                lbeq    o2_mod
                rts

o2_je           ldb     #1
o2je_l          cmpb    op_argc,pcr
                bhs     o2_bf
                pshs    b
                lslb
                leax    op_args,pcr
                leax    b,x
                ldd     op_args+0,pcr
                cmpd    ,x
                puls    b
                beq     o2_bt
                incb
                bra     o2je_l
o2_bt           orcc    #1
                lbra    z_branch
o2_bf           andcc   #~1
                lbra    z_branch

o2_jl           ldd     op_args+0,pcr
                cmpd    op_args+2,pcr
                blt     o2_bt
                bra     o2_bf
o2_jg           ldd     op_args+0,pcr
                cmpd    op_args+2,pcr
                bgt     o2_bt
                bra     o2_bf

o2_decchk       lda     op_args+1,pcr
                lbsr    z_get_var
                subd    #1
                std     tmp_val,pcr
                lda     op_args+1,pcr
                lbsr    z_set_var
                ldd     tmp_val,pcr
                cmpd    op_args+2,pcr
                blt     o2_bt
                bra     o2_bf

o2_incchk       lda     op_args+1,pcr
                lbsr    z_get_var
                addd    #1
                std     tmp_val,pcr
                lda     op_args+1,pcr
                lbsr    z_set_var
                ldd     tmp_val,pcr
                cmpd    op_args+2,pcr
                bgt     o2_bt
                bra     o2_bf

o2_jin          lda     op_args+1,pcr
                lbsr    obj_addr
                lda     4,x             ; parent
                cmpa    op_args+3,pcr
                beq     o2_bt
                bra     o2_bf

o2_test         ldd     op_args+0,pcr
                anda    op_args+2,pcr
                andb    op_args+3,pcr
                cmpd    op_args+2,pcr
                lbeq    o2_bt
                lbra    o2_bf

o2_or           ldd     op_args+0,pcr
                ora     op_args+2,pcr
                orb     op_args+3,pcr
                lbra    z_store_d

o2_and          ldd     op_args+0,pcr
                anda    op_args+2,pcr
                andb    op_args+3,pcr
                lbra    z_store_d

o2_testattr     lbsr    obj_attr_ptr    ; X = byte addr, B = bit mask
                lda     ,x
                bitb    ,x
                lbne    o2_bt
                lbra    o2_bf
o2_setattr      lbsr    obj_attr_ptr
                orb     ,x
                stb     ,x
                rts
o2_clrattr      lbsr    obj_attr_ptr
                comb
                andb    ,x
                stb     ,x
                rts

o2_store        ldd     op_args+2,pcr
                std     tmp_val,pcr
                lda     op_args+1,pcr
                lbra    z_set_var

o2_insobj       lda     op_args+1,pcr
                ldb     op_args+3,pcr
                lbra    obj_insert

o2_loadw        ldd     op_args+2,pcr
                aslb
                rola
                addd    op_args+0,pcr
                tfr     d,x
                clra
                lbsr    z_rd_w
                lbra    z_store_d

o2_loadb        ldd     op_args+0,pcr
                addd    op_args+2,pcr
                tfr     d,x
                clra
                lbsr    z_mem_rd_b
                tfr     a,b
                clra
                lbra    z_store_d

o2_getprop      lda     op_args+1,pcr
                ldb     op_args+3,pcr
                lbsr    obj_get_prop
                lbra    z_store_d

o2_getpaddr     lda     op_args+1,pcr
                ldb     op_args+3,pcr
                lbsr    obj_get_paddr
                lbra    z_store_d

o2_getnextp     lda     op_args+1,pcr
                ldb     op_args+3,pcr
                lbsr    obj_get_nextp
                lbra    z_store_d

o2_add          ldd     op_args+0,pcr
                addd    op_args+2,pcr
                lbra    z_store_d

o2_sub          ldd     op_args+0,pcr
                subd    op_args+2,pcr
                lbra    z_store_d

o2_mul          ldd     op_args+0,pcr
                ldx     op_args+2,pcr
                lbsr    mul16s
                lbra    z_store_d

o2_div          ldd     op_args+0,pcr
                ldx     op_args+2,pcr
                lbsr    div16s
                lbra    z_store_d

o2_mod          ldd     op_args+0,pcr
                ldx     op_args+2,pcr
                lbsr    div16s
                tfr     x,d             ; remainder
                lbra    z_store_d

;----------------------------------------------------------------------
; VAR Opcodes
;----------------------------------------------------------------------
exec_var        lda     op_num,pcr
                lbeq    ov_call
                cmpa    #1
                beq     ov_storew
                cmpa    #2
                beq     ov_storeb
                cmpa    #3
                beq     ov_putprop
                cmpa    #4
                lbeq    ov_sread
                cmpa    #5
                lbeq    ov_prchar
                cmpa    #6
                lbeq    ov_prnum
                cmpa    #7
                lbeq    ov_random
                cmpa    #8
                lbeq    ov_push
                cmpa    #9
                lbeq    ov_pull
                rts

ov_storew       ldd     op_args+2,pcr
                aslb
                rola
                addd    op_args+0,pcr
                tfr     d,x
                ldd     op_args+4,pcr
                lbra    z_mem_wr_w

ov_storeb       ldd     op_args+0,pcr
                addd    op_args+2,pcr
                tfr     d,x
                ldb     op_args+5,pcr
                lbra    z_mem_wr_b

ov_putprop      lda     op_args+1,pcr
                ldb     op_args+3,pcr
                ldx     op_args+4,pcr
                lbra    obj_put_prop

ov_prchar       lda     op_args+1,pcr
                cmpa    #13
                bne     opc_ok
                lbra    con_nl_flush
opc_ok          lbra    con_putc

ov_prnum        ldd     op_args+0,pcr
                lbra    con_putdec

ov_push         ldd     op_args+0,pcr
                lbra    z_push

ov_pull         lbsr    z_pop
                std     tmp_val,pcr
                lda     op_args+1,pcr
                lbra    z_set_var

ov_random       ldd     op_args+0,pcr
                bpl     or_pos
                ; Negative: seed RNG
                ora     #$01
                std     z_rng,pcr
                ldd     #0
                lbra    z_store_d
or_pos          beq     or_0
                std     tmp_val,pcr
                ldd     z_rng,pcr
                lsra
                rorb
                bcc     or_nx
                eora    #$B4
or_nx           std     z_rng,pcr
                anda    #$7F
                ldx     tmp_val,pcr
                lbsr    div16s
                tfr     x,d             ; 0..range-1
                addd    #1              ; 1..range
                lbra    z_store_d
or_0            lda     minutes
                ldb     seconds
                ora     #$01
                std     z_rng,pcr
                ldd     #0
                lbra    z_store_d

ov_call         ldd     op_args+0,pcr
                bne     ovc_go
                ; call 0 -> store 0
                ldd     #0
                lbra    z_store_d
ovc_go          ; Push new call frame
                lbsr    z_fetch_b
                sta     tmp_rv,pcr      ; return variable
                ldb     call_sp,pcr
                lda     #FRAME_SZ
                mul
                leax    call_frames,pcr
                leax    d,x
                stx     cur_frame,pcr
                inc     call_sp,pcr

                lda     z_pc_hi,pcr
                sta     ,x
                ldd     z_pc_lo,pcr
                std     1,x
                lda     tmp_rv,pcr
                sta     3,x
                lda     z_sp,pcr
                sta     4,x

                ; Unpack routine addr: op_args[0] * 2
                ldd     op_args+0,pcr
                aslb
                rola
                std     z_pc_lo,pcr
                lda     #0
                adca    #0
                sta     z_pc_hi,pcr

                ; Fetch local count (0..15)
                lbsr    z_fetch_b
                ldx     cur_frame,pcr
                sta     5,x             ; local_cnt
                tsta
                beq     ovc_args
                leay    6,x             ; locals
                ldb     #0
ovc_loc         pshs    a,b,y
                lbsr    z_fetch_w
                ldy     2,s
                std     ,y++
                sty     2,s
                puls    a,b,y
                incb
                pshs    a
                cmpb    ,s+
                blo     ovc_loc
ovc_args        ; Copy op_args[1..op_argc-1] into locals 0..
                ldb     #1
ovc_al          cmpb    op_argc,pcr
                bhs     ovc_x
                pshs    b
                lslb
                leay    op_args,pcr
                ldd     b,y
                std     tmp_val,pcr
                ldb     ,s
                decb
                lslb
                ldx     cur_frame,pcr
                leax    6,x
                leax    b,x
                ldd     tmp_val,pcr
                std     ,x
                puls    b
                incb
                bra     ovc_al
ovc_x           rts

;----------------------------------------------------------------------
; SREAD (Read Line + Tokenize against Dictionary)
;----------------------------------------------------------------------
ov_sread        lbsr    z_show_status
                clr     more_lines,pcr
                ldd     op_args+0,pcr
                std     sr_tbuf,pcr
                ldd     op_args+2,pcr
                std     sr_pbuf,pcr

z_sread_resume  clr     in_len,pcr
                lbsr    flush_wrap
                lbsr    draw_cursor
                lda     #1
                sta     z_paused,pcr
                rts

zs_done         lbsr    erase_cursor
                lbsr    con_nl
                clr     more_lines,pcr
                clr     z_paused,pcr

                ; Copy lowercase inbuf into Z-machine text buffer (sr_tbuf + 1, null-term)
                ldx     sr_tbuf,pcr
                clra
                lbsr    z_mem_rd_b      ; A = max chars
                sta     tmp_max,pcr
                leay    inbuf,pcr
                ldb     #0
zsd_cp          cmpb    in_len,pcr
                bhs     zsd_end
                cmpb    tmp_max,pcr
                bhs     zsd_end
                lda     b,y
                cmpa    #'A'
                blo     zsd_st
                cmpa    #'Z'
                bhi     zsd_st
                adda    #32
zsd_st          pshs    b
                tfr     a,b             ; B = char
                pshs    b
                ldb     1,s
                clra
                addd    sr_tbuf,pcr
                addd    #1
                tfr     d,x
                puls    b
                lbsr    z_mem_wr_b
                puls    b
                incb
                bra     zsd_cp
zsd_end         pshs    b
                tfr     b,a
                tfr     a,b
                clra
                addd    sr_tbuf,pcr
                addd    #1
                tfr     d,x
                clrb
                lbsr    z_mem_wr_b
                puls    b
                ; Tokenize into sr_pbuf
                lbsr    z_tokenize
                lbra    z_run

; Tokenize sr_tbuf -> sr_pbuf
z_tokenize      ldx     sr_pbuf,pcr
                clra
                lbsr    z_mem_rd_b      ; max words
                sta     tk_maxw,pcr
                clr     tk_cnt,pcr
                ldx     dict_base,pcr
                clra
                lbsr    z_mem_rd_b      ; num seps
                sta     tk_nseps,pcr
                ldd     dict_base,pcr
                addd    #1
                addb    tk_nseps,pcr
                adca    #0
                tfr     d,x
                clra
                lbsr    z_mem_rd_b      ; entry_len
                sta     tk_elen,pcr
                ldd     dict_base,pcr
                addd    #2
                addb    tk_nseps,pcr
                adca    #0
                tfr     d,x
                clra
                lbsr    z_rd_w
                std     tk_nents,pcr    ; num entries
                ldd     dict_base,pcr
                addd    #4
                addb    tk_nseps,pcr
                adca    #0
                std     tk_dstart,pcr

                ldd     #1              ; pos in text-buffer
                std     tk_pos,pcr
ztk_lp          ldd     tk_pos,pcr
                addd    sr_tbuf,pcr
                tfr     d,x
                clra
                lbsr    z_mem_rd_b
                lbeq    ztk_done
                cmpa    #' '
                bne     ztk_chksep
                ldd     tk_pos,pcr
                addd    #1
                std     tk_pos,pcr
                bra     ztk_lp

ztk_chksep      lbsr    is_sep
                bcc     ztk_word
                ; Single separator word of length 1
                lda     #1
                sta     tk_wlen,pcr
                ldd     tk_pos,pcr
                std     tk_wstart,pcr
                addd    #1
                std     tk_pos,pcr
                bra     ztk_emit

ztk_word        ldd     tk_pos,pcr
                std     tk_wstart,pcr
                clr     tk_wlen,pcr
ztkw_l          ldd     tk_pos,pcr
                addd    sr_tbuf,pcr
                tfr     d,x
                clra
                lbsr    z_mem_rd_b
                beq     ztk_emit
                cmpa    #' '
                beq     ztk_emit
                lbsr    is_sep
                bcs     ztk_emit
                inc     tk_wlen,pcr
                ldd     tk_pos,pcr
                addd    #1
                std     tk_pos,pcr
                bra     ztkw_l

ztk_emit        lda     tk_cnt,pcr
                cmpa    tk_maxw,pcr
                bhs     ztk_done
                lbsr    encode_word     ; encodes sr_tbuf[tk_wstart..+tk_wlen] -> enc_buf[4]
                lbsr    dict_lookup     ; D = dict addr or 0
                pshs    d
                ; Write 4-byte entry to sr_pbuf + 2 + tk_cnt*4
                lda     tk_cnt,pcr
                lsla
                lsla
                clrb
                exg     a,b
                addd    sr_pbuf,pcr
                addd    #2
                tfr     d,x
                puls    d
                lbsr    z_mem_wr_w
                leax    2,x
                ldb     tk_wlen,pcr
                lbsr    z_mem_wr_b
                leax    1,x
                ldb     tk_wstart+1,pcr
                lbsr    z_mem_wr_b
                inc     tk_cnt,pcr
                lbra    ztk_lp

ztk_done        ldx     sr_pbuf,pcr
                leax    1,x
                ldb     tk_cnt,pcr
                lbra    z_mem_wr_b

is_sep          pshs    a
                ldb     #0
is_l            cmpb    tk_nseps,pcr
                bhs     is_no
                pshs    b
                clra
                addd    dict_base,pcr
                addd    #1
                tfr     d,x
                clra
                lbsr    z_mem_rd_b
                puls    b
                cmpa    ,s
                beq     is_yes
                incb
                bra     is_l
is_yes          puls    a
                orcc    #1
                rts
is_no           puls    a
                andcc   #~1
                rts

; Encode word at sr_tbuf[tk_wstart], len tk_wlen -> 6 Z-chars -> enc_buf[4]
encode_word     leax    zc_buf,pcr
                ldb     #6
                lda     #5              ; pad Z-char = 5
ew_pad          sta     ,x+
                decb
                bne     ew_pad

                clr     zc_cnt,pcr
                clr     tmp_i,pcr
ew_l            lda     tmp_i,pcr
                cmpa    tk_wlen,pcr
                bhs     ew_pack
                lda     zc_cnt,pcr
                cmpa    #6
                bhs     ew_pack
                ldb     tmp_i,pcr
                clra
                addd    tk_wstart,pcr
                addd    sr_tbuf,pcr
                tfr     d,x
                clra
                lbsr    z_mem_rd_b      ; A = char
                cmpa    #'a'
                blo     ew_a2
                cmpa    #'z'
                bhi     ew_a2
                suba    #'a'-6
                lbsr    ew_put
                bra     ew_nx
ew_a2           ; Search A2 table
                leax    zscii_a2,pcr
                ldb     #6
ew_a2l          cmpa    ,x+
                beq     ew_a2f
                incb
                cmpb    #32
                blo     ew_a2l
                ; 10-bit escape: 5, 6, hi5, lo5
                pshs    a
                lda     #5
                lbsr    ew_put
                lda     #6
                lbsr    ew_put
                lda     ,s
                lsra
                lsra
                lsra
                lsra
                lsra
                lbsr    ew_put
                puls    a
                anda    #$1F
                lbsr    ew_put
                bra     ew_nx
ew_a2f          lda     #5
                lbsr    ew_put
                tfr     b,a
                lbsr    ew_put
ew_nx           inc     tmp_i,pcr
                bra     ew_l

ew_put          ldb     zc_cnt,pcr
                cmpb    #6
                bhs     ewp_x
                leax    zc_buf,pcr
                sta     b,x
                inc     zc_cnt,pcr
ewp_x           rts

ew_pack         ; Pack zc_buf[0..2] -> enc_buf[0..1], zc_buf[3..5] -> enc_buf[2..3] (MSB set)
                leax    zc_buf,pcr
                lda     0,x
                lsla
                lsla
                ldb     1,x
                lsrb
                lsrb
                lsrb
                pshs    b
                ora     ,s+
                sta     enc_buf+0,pcr
                lda     1,x
                lsla
                lsla
                lsla
                lsla
                lsla
                ora     2,x
                sta     enc_buf+1,pcr

                lda     3,x
                lsla
                lsla
                ora     #$80            ; end-of-string bit
                ldb     4,x
                lsrb
                lsrb
                lsrb
                pshs    b
                ora     ,s+
                sta     enc_buf+2,pcr
                lda     4,x
                lsla
                lsla
                lsla
                lsla
                lsla
                ora     5,x
                sta     enc_buf+3,pcr
                rts

; Binary search dictionary for enc_buf[0..3] -> D = addr or 0
dict_lookup     ldd     #0
                std     dl_lo,pcr
                ldd     tk_nents,pcr
                subd    #1
                std     dl_hi,pcr
dl_lp           ldd     dl_lo,pcr
                cmpd    dl_hi,pcr
                bgt     dl_miss
                addd    dl_hi,pcr
                lsra
                rorb
                std     dl_mid,pcr
                ; addr = tk_dstart + dl_mid * tk_elen
                ldb     tk_elen,pcr
                lda     dl_mid+1,pcr
                mul
                ; Note: tk_nents <= 1000, tk_elen = 7 -> handle 16-bit mul!
                pshs    d
                lda     dl_mid,pcr
                ldb     tk_elen,pcr
                mul
                tfr     b,a
                clrb
                addd    ,s++
                addd    tk_dstart,pcr
                std     dl_addr,pcr

                ; Compare 4 bytes at dl_addr with enc_buf
                clr     tmp_i,pcr
dl_cmp          ldb     tmp_i,pcr
                clra
                addd    dl_addr,pcr
                tfr     d,x
                clra
                lbsr    z_mem_rd_b
                leax    enc_buf,pcr
                ldb     tmp_i,pcr
                cmpa    b,x
                blo     dl_gt           ; dict < key -> lo = mid + 1
                bhi     dl_lt           ; dict > key -> hi = mid - 1
                inc     tmp_i,pcr
                lda     tmp_i,pcr
                cmpa    #4
                blo     dl_cmp
                ldd     dl_addr,pcr
                rts
dl_gt           ldd     dl_mid,pcr
                addd    #1
                std     dl_lo,pcr
                lbra    dl_lp
dl_lt           ldd     dl_mid,pcr
                subd    #1
                std     dl_hi,pcr
                lbra    dl_lp
dl_miss         ldd     #0
                rts

;----------------------------------------------------------------------
; Object Table & Property Helpers (v3: 9 bytes/obj at obj_base+62)
;----------------------------------------------------------------------
obj_addr        pshs    a,b
                deca
                ldb     #9
                mul
                addd    #62
                addd    obj_base,pcr
                leax    dyn_ram,pcr
                leax    d,x
                puls    a,b,pc

obj_attr_ptr    lda     op_args+1,pcr
                bsr     obj_addr
                lda     op_args+3,pcr   ; attr 0..31
                tfr     a,b
                lsrb
                lsrb
                lsrb                    ; byte 0..3
                leax    b,x
                anda    #7
                leay    bit_tab,pcr
                ldb     a,y             ; mask
                rts

obj_remove      pshs    a
                bsr     obj_addr
                lda     4,x             ; parent
                beq     or_done
                pshs    x               ; save obj ptr
                bsr     obj_addr        ; X = parent ptr
                lda     6,x             ; parent.child
                cmpa    2,s             ; is obj the first child?
                bne     or_find
                ldy     ,s              ; obj ptr
                lda     5,y             ; obj.sibling
                sta     6,x             ; parent.child = obj.sibling
                bra     or_clr
or_find         bsr     obj_addr        ; X = prev sibling
                lda     5,x             ; prev.sibling
                beq     or_clr
                cmpa    2,s
                beq     or_unlink
                bra     or_find
or_unlink       ldy     ,s
                lda     5,y
                sta     5,x
or_clr          puls    x
                clr     4,x
                clr     5,x
or_done         puls    a,pc

obj_insert      pshs    a,b             ; ,s=obj, 1,s=dest
                bsr     obj_remove
                lda     ,s              ; obj
                bsr     obj_addr
                tfr     x,y             ; Y = obj ptr
                lda     1,s             ; dest
                bsr     obj_addr        ; X = dest ptr
                lda     6,x             ; dest.child
                sta     5,y             ; obj.sibling = dest.child
                lda     ,s
                sta     6,x             ; dest.child = obj
                lda     1,s
                sta     4,y             ; obj.parent = dest
                puls    a,b,pc

obj_prop_start  lbsr    obj_addr
                ldd     7,x             ; prop table addr
                tfr     d,x
                clra
                lbsr    z_mem_rd_b      ; A = name len in words
                tfr     a,b
                clra
                aslb
                rola
                addd    #1
                pshs    x
                addd    ,s++
                tfr     d,x
                rts

obj_get_paddr   pshs    b               ; ,s = prop num
                bsr     obj_prop_start
ogp_l           clra
                lbsr    z_mem_rd_b
                beq     ogp_0
                tfr     a,b
                andb    #$1F
                cmpb    ,s
                beq     ogp_hit
                blo     ogp_0
                lsra
                lsra
                lsra
                lsra
                lsra
                adda    #2
                leax    a,x
                bra     ogp_l
ogp_hit         leax    1,x
                tfr     x,d
                leas    1,s
                rts
ogp_0           leas    1,s
                ldd     #0
                rts

obj_get_prop    pshs    a,b
                bsr     obj_get_paddr
                cmpd    #0
                beq     ogpr_def
                tfr     d,x
                leax    -1,x
                clra
                lbsr    z_mem_rd_b
                leax    1,x
                lsra
                lsra
                lsra
                lsra
                lsra                    ; 0 -> 1 byte, 1 -> 2 bytes
                bne     ogpr_w
                clra
                lbsr    z_mem_rd_b
                tfr     a,b
                clra
                leas    2,s
                rts
ogpr_w          clra
                lbsr    z_rd_w
                leas    2,s
                rts
ogpr_def        ldb     1,s             ; prop num
                decb
                lslb
                clra
                addd    obj_base,pcr
                tfr     d,x
                clra
                lbsr    z_rd_w
                leas    2,s
                rts

; Fix ogpr_1 cleanly without puls clobbering D:
obj_get_nextp   pshs    b
                lbsr    obj_prop_start
                tst     ,s
                beq     ognp_first
ognp_l          clra
                lbsr    z_mem_rd_b
                beq     ognp_0
                tfr     a,b
                andb    #$1F
                cmpb    ,s
                beq     ognp_nx
                blo     ognp_0
                lsra
                lsra
                lsra
                lsra
                lsra
                adda    #2
                leax    a,x
                bra     ognp_l
ognp_nx         lsra
                lsra
                lsra
                lsra
                lsra
                adda    #2
                leax    a,x
ognp_first      clra
                lbsr    z_mem_rd_b
                anda    #$1F
                tfr     a,b
                clra
                leas    1,s
                rts
ognp_0          ldd     #0
                leas    1,s
                rts

obj_put_prop    pshs    x               ; value
                lbsr    obj_get_paddr
                beq     opp_x
                tfr     d,x
                leax    -1,x
                clra
                lbsr    z_mem_rd_b
                leax    1,x
                lsra
                lsra
                lsra
                lsra
                lsra
                bne     opp_w
                puls    d
                lbra    z_mem_wr_b
opp_w           puls    d
                lbra    z_mem_wr_w
opp_x           puls    x,pc

obj_print_name  lbsr    obj_addr
                ldd     7,x
                addd    #1
                tfr     d,x
                clra
                lbra    z_print_str

;----------------------------------------------------------------------
; ZSCII Text Decoder (A:X = 24-bit addr -> returns updated A:X)
;----------------------------------------------------------------------
z_print_str     clr     z_alph,pcr
                clr     z_abbrev,pcr
                clr     z_10bit,pcr
zps_loop        pshs    a,x
                lbsr    z_rd_w          ; D = 16-bit Z-word
                std     z_word,pcr
                puls    a,x
                leax    2,x
                cmpx    #0
                bne     zps_n
                inca
zps_n           pshs    a,x
                ; Decode 3 5-bit Z-chars from z_word
                lda     z_word,pcr
                lsra
                lsra
                anda    #$1F
                lbsr    z_emit_zchar
                lda     z_word,pcr
                lsla
                lsla
                lsla
                anda    #$18
                ldb     z_word+1,pcr
                lsrb
                lsrb
                lsrb
                lsrb
                lsrb
                pshs    b
                ora     ,s+
                lbsr    z_emit_zchar
                lda     z_word+1,pcr
                anda    #$1F
                lbsr    z_emit_zchar
                puls    a,x
                tst     z_word,pcr
                bpl     zps_loop        ; bit 15 = 0 -> more words
                rts

z_emit_zchar    tst     z_10bit,pcr
                beq     zez_chkabb
                dec     z_10bit,pcr
                bne     zez_10hi
                ora     z_10hi,pcr
                clr     z_alph,pcr
                lbra    z_out_zscii
zez_10hi        lsla
                lsla
                lsla
                lsla
                lsla
                sta     z_10hi,pcr
                rts

zez_chkabb      ldb     z_abbrev,pcr
                beq     zez_norm
                clr     z_abbrev,pcr
                decb
                lsrb
                ; index = 32*(abb-1) + A -> word addr at abb_base + 2*index
                pshs    a
                lda     z_abbrev_n,pcr
                deca
                ldb     #32
                mul
                addb    ,s+
                adca    #0
                aslb
                rola
                addd    abb_base,pcr
                tfr     d,x
                clra
                lbsr    z_rd_w
                aslb
                rola
                tfr     d,x
                lda     #0
                adca    #0
                ldb     z_alph,pcr
                ldy     z_word,pcr
                pshs    b,y
                lbsr    z_print_str
                puls    b,y
                stb     z_alph,pcr
                sty     z_word,pcr
                rts

zez_norm        cmpa    #0
                bne     zez_1
                lda     #' '
                clr     z_alph,pcr
                lbra    con_putc
zez_1           cmpa    #4
                blo     zez_abb
                cmpa    #4
                beq     zez_s4
                cmpa    #5
                beq     zez_s5
                ; 6..31
                ldb     z_alph,pcr
                clr     z_alph,pcr
                cmpb    #1
                beq     zez_a1
                cmpb    #2
                beq     zez_a2
                adda    #'a'-6
                lbra    con_putc
zez_a1          adda    #'A'-6
                lbra    con_putc
zez_a2          cmpa    #6
                beq     zez_esc10
                cmpa    #7
                beq     zez_nl
                suba    #8
                leax    zscii_a2+2,pcr
                lda     a,x
                lbra    con_putc
zez_nl          lbra    con_nl_flush
zez_esc10       lda     #2
                sta     z_10bit,pcr
                rts
zez_s4          lda     #1
                sta     z_alph,pcr
                rts
zez_s5          lda     #2
                sta     z_alph,pcr
                rts
zez_abb         sta     z_abbrev,pcr
                sta     z_abbrev_n,pcr
                rts

z_out_zscii     cmpa    #13
                beq     zez_nl
                cmpa    #32
                blo     zoz_x
                cmpa    #126
                bhi     zoz_x
                lbra    con_putc
zoz_x           rts

;----------------------------------------------------------------------
; Status Bar & Console Output (64-col TIGER 4 / 40-col System Font)
;----------------------------------------------------------------------
z_show_status   jsr     TempHideMouse
                lda     #1
                sta     in_status,pcr
                ldd     con_x,pcr
                pshs    d
                lda     con_y,pcr
                pshs    a

                lda     #1
                jsr     SetPattern
                lda     #STAT_Y
                sta     <r2L
                lda     #STAT_Y+9
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     Rectangle

                lda     #SET_REVERSE
                sta     <currentMode
                lda     #STAT_Y
                sta     con_y,pcr
                ldd     #4
                std     con_x,pcr
                ; Global 0 = current room object
                lda     #16
                lbsr    z_get_var
                tfr     b,a
                tsta
                beq     zss_sc
                lbsr    obj_print_name
zss_sc          ldd     #160
                std     con_x,pcr
                leax    s_score,pcr
                lbsr    con_puts
                lda     #17
                lbsr    z_get_var
                lbsr    con_putdec
                leax    s_moves,pcr
                lbsr    con_puts
                lda     #18
                lbsr    z_get_var
                lbsr    con_putdec
                clr     <currentMode
                clr     in_status,pcr
                clra
                jsr     SetPattern
                puls    a
                sta     con_y,pcr
                puls    d
                std     con_x,pcr
                rts

con_set_lm      ldd     #4
                tst     wide_mode,pcr
                beq     csl_ok
                ldd     #0
csl_ok          std     con_x,pcr
                rts

con_set_font    tst     wide_mode,pcr
                beq     csf_40
                leax    tiger4_rec,pcr
                stx     <r0
                jmp     LoadCharSet
csf_40          jmp     UseSystemFont

con_end_font    tst     wide_mode,pcr
                beq     cef_x
                jmp     UseSystemFont
cef_x           rts

con_clear       jsr     TempHideMouse
                clra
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
                clr     more_lines,pcr
                clr     wrap_len,pcr
                bra     con_set_lm

con_nl          pshs    d,x,y,u
                lbsr    con_set_lm
                inc     more_lines,pcr
                lda     more_lines,pcr
                cmpa    #CON_ROWS-1
                blo     cnl_go
                clr     more_lines,pcr
                leax    s_more,pcr
                lbsr    con_puts
cnl_wt          jsr     GetNextChar
                tsta
                beq     cnl_wt
                ; Erase [MORE]
                clra
                jsr     SetPattern
                lda     con_y,pcr
                sta     <r2L
                adda    #9
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #SCR_W-1
                std     <r4
                jsr     Rectangle
                lbsr    con_set_lm
cnl_go          lda     con_y,pcr
                adda    #CON_LH
                cmpa    #CON_BOT
                blo     cnl_ok
                lbsr    con_scroll
                lda     #CON_TOP+((CON_ROWS-1)*CON_LH)
cnl_ok          sta     con_y,pcr
                puls    d,x,y,u,pc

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
                tst     wide_mode,pcr
                bne     cps_w64
                cmpd    #250
                bra     cps_chk
cps_w64         cmpd    #253
cps_chk         blo     cps_ok
                lbsr    con_nl
                bra     cps_x
cps_ok          std     con_x,pcr
cps_x           puls    x,y,u,pc

con_nl_flush    lbsr    flush_wrap
                lbra    con_nl

flush_wrap      pshs    d,x,y
                lda     wrap_len,pcr
                beq     fw_x
                leax    wrap_buf,pcr
                clr     a,x
                ldb     #4
                tst     wide_mode,pcr
                bne     fw_m
                ldb     #6
fw_m            mul
                addd    con_x,pcr
                cmpd    #253
                blo     fw_pr
                ldd     con_x,pcr
                cmpd    #5
                blo     fw_pr
                lbsr    con_nl
fw_pr           leax    wrap_buf,pcr
                lbsr    con_puts
                clr     wrap_len,pcr
fw_x            puls    d,x,y,pc

con_putc        tst     in_status,pcr
                bne     con_putc_raw
                cmpa    #CR
                beq     con_nl_flush
                cmpa    #LF
                beq     con_nl_flush
                cmpa    #' '
                bne     cpc_buf
                bsr     flush_wrap
                ldd     con_x,pcr
                cmpd    #5
                blo     cpc_sp_skip     ; skip leading space right after wrap
                lda     #' '
                bra     con_putc_raw
cpc_sp_skip     rts
cpc_buf         pshs    x
                ldb     wrap_len,pcr
                cmpb    #38
                blo     cpb_ok
                pshs    a
                bsr     flush_wrap
                puls    a
                ldb     wrap_len,pcr
cpb_ok          leax    wrap_buf,pcr
                sta     b,x
                inc     wrap_len,pcr
                puls    x,pc

con_putc_raw    pshs    a,x
                cmpa    #CR
                beq     cpc_nl
                cmpa    #LF
                beq     cpc_nl
                sta     tmp_ch,pcr
                clr     tmp_ch+1,pcr
                ldd     con_x,pcr
                tst     wide_mode,pcr
                bne     cpc_w64
                cmpd    #244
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
                lbsr    con_putc_raw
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
                lda     #$C0
                jsr     PutDecimal
                lbsr    con_end_font
                ldd     <r11
                std     con_x,pcr
                puls    d,x,y,u,pc

draw_cursor     lda     con_y,pcr
                adda    #8
                sta     <r2L
                sta     <r2H
                ldd     con_x,pcr
                std     <r3
                addd    #3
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
                addd    #4
                std     <r4
                clra
                jsr     SetPattern
                jmp     Rectangle

gk_bs           ldb     in_len,pcr
                beq     gkb_x
                lbsr    erase_cursor
                dec     in_len,pcr
                ldd     con_x,pcr
                tst     wide_mode,pcr
                bne     gkb_64
                subd    #6
                cmpd    #4
                bhs     gkb_ok
                ldd     #4
                bra     gkb_ok
gkb_64          subd    #4
                bpl     gkb_ok
                ldd     #0
gkb_ok          std     con_x,pcr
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
gkb_x           rts

;----------------------------------------------------------------------
; Signed 16-bit Multiply / Divide (D, X -> D; div16s: D = quot, X = rem)
;----------------------------------------------------------------------
mul16s          pshs    x,y
                std     m_a,pcr
                stx     m_b,pcr
                clr     m_sgn,pcr
                tsta
                bpl     ms_b
                inc     m_sgn,pcr
                nega
                negb
                sbca    #0
                std     m_a,pcr
ms_b            ldd     m_b,pcr
                bpl     ms_go
                inc     m_sgn,pcr
                nega
                negb
                sbca    #0
                std     m_b,pcr
ms_go           lda     m_a+1,pcr
                ldb     m_b+1,pcr
                mul
                std     m_res,pcr
                lda     m_a,pcr
                ldb     m_b+1,pcr
                mul
                tfr     b,a
                clrb
                addd    m_res,pcr
                std     m_res,pcr
                lda     m_a+1,pcr
                ldb     m_b,pcr
                mul
                tfr     b,a
                clrb
                addd    m_res,pcr
                lsr     m_sgn,pcr
                bcc     ms_x
                nega
                negb
                sbca    #0
ms_x            puls    x,y,pc

div16s          cmpx    #0
                bne     ds_ok
                ldd     #0
                ldx     #0
                rts
ds_ok           std     m_a,pcr
                stx     m_b,pcr
                clr     m_sgn,pcr
                clr     m_rsgn,pcr
                tsta
                bpl     ds_b
                inc     m_sgn,pcr
                inc     m_rsgn,pcr
                nega
                negb
                sbca    #0
                std     m_a,pcr
ds_b            ldd     m_b,pcr
                bpl     ds_go
                inc     m_sgn,pcr
                nega
                negb
                sbca    #0
                std     m_b,pcr
ds_go           lda     #16
                sta     m_cnt,pcr
                ldd     #0              ; remainder
ds_lp           asl     m_a+1,pcr
                rol     m_a,pcr
                rolb
                rola
                cmpd    m_b,pcr
                blo     ds_nx
                subd    m_b,pcr
                inc     m_a+1,pcr
ds_nx           dec     m_cnt,pcr
                bne     ds_lp
                std     m_res,pcr       ; remainder
                ldd     m_a,pcr
                lsr     m_sgn,pcr
                bcc     ds_r
                nega
                negb
                sbca    #0
ds_r            ldx     m_res,pcr
                tst     m_rsgn,pcr
                beq     ds_x
                pshs    d
                tfr     x,d
                nega
                negb
                sbca    #0
                tfr     d,x
                puls    d
ds_x            rts

;----------------------------------------------------------------------
; Static Data & Font
;----------------------------------------------------------------------
bit_tab         fcb     $80,$40,$20,$10,$08,$04,$02,$01
zscii_a2        fcb     ' ',CR
                fcc     "0123456789.,!?_#'"
                fcb     '"'
                fcc     "/\-:()"
s_zork1         fcn     "ZORK1.Z3"
s_zork2         fcn     "ZORK2.Z3"
s_zork3         fcn     "ZORK3.Z3"
s_savname       fcn     "ZORK1.S1"
s_userdir       fcn     "USER"
s_savedir       fcn     "SAVE"
s_slot          fcn     "Slot (1-8): "
s_cmd_save      fcn     "save"
s_cmd_rest      fcn     "restore"
s_loading       fcn     "Loading "
s_notfound      fcn     "Story not found."
s_bye           fcn     "[End of session]"
s_more          fcn     "[MORE]"
s_score         fcn     "S:"
s_moves         fcn     " M:"
s_about1        fcn     "Z-Machine v3 (TIGER)"
s_about2        fcn     "Zork I-III"
s_help1         fcn     "Type command + Enter"
s_help2         fcn     "CLR+0: menus, Arrows+Ent"
s_open_ttl      fcn     "Open .Z3 Story:"

                include "tiger4.inc"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *

;----------------------------------------------------------------------
; Workspace (allocated in RAM after mod_end via header M_MEM)
;----------------------------------------------------------------------
ws_start        equ     mod_end
wide_mode       equ     ws_start+0
z_loaded        equ     wide_mode+1
z_paused        equ     z_loaded+1
z_quit          equ     z_paused+1
z_sp            equ     z_quit+1
call_sp         equ     z_sp+1
z_pc_hi         equ     call_sp+1
con_y           equ     z_pc_hi+1
in_len          equ     con_y+1
more_lines      equ     in_len+1
cache_next      equ     more_lines+1
cur_op          equ     cache_next+1
op_num          equ     cur_op+1
op_argc         equ     op_num+1
var_types       equ     op_argc+1
tmp_rv          equ     var_types+1
br_b1           equ     tmp_rv+1
z_alph          equ     br_b1+1
z_abbrev        equ     z_alph+1
z_abbrev_n      equ     z_abbrev+1
z_10bit         equ     z_abbrev_n+1
z_10hi          equ     z_10bit+1
tmp_max         equ     z_10hi+1
tk_maxw         equ     tmp_max+1
tk_cnt          equ     tk_maxw+1
tk_nseps        equ     tk_cnt+1
tk_elen         equ     tk_nseps+1
tk_wlen         equ     tk_elen+1
zc_cnt          equ     tk_wlen+1
tmp_i           equ     zc_cnt+1
m_sgn           equ     tmp_i+1
m_rsgn          equ     m_sgn+1
m_cnt           equ     m_rsgn+1
tmp_ch          equ     m_cnt+1         ; 2 bytes
con_x           equ     tmp_ch+2        ; 2 bytes
z_pc_lo         equ     con_x+2         ; 2 bytes
stat_base       equ     z_pc_lo+2       ; 2 bytes
himem_base      equ     stat_base+2     ; 2 bytes
dict_base       equ     himem_base+2    ; 2 bytes
obj_base        equ     dict_base+2     ; 2 bytes
glob_base       equ     obj_base+2      ; 2 bytes
abb_base        equ     glob_base+2     ; 2 bytes
tmp_sec         equ     abb_base+2      ; 2 bytes
tmp_val         equ     tmp_sec+2       ; 2 bytes
br_off          equ     tmp_val+2       ; 2 bytes
cur_frame       equ     br_off+2        ; 2 bytes
z_word          equ     cur_frame+2     ; 2 bytes
z_rng           equ     z_word+2        ; 2 bytes
sr_tbuf         equ     z_rng+2         ; 2 bytes
sr_pbuf         equ     sr_tbuf+2       ; 2 bytes
tk_nents        equ     sr_pbuf+2       ; 2 bytes
tk_dstart       equ     tk_nents+2      ; 2 bytes
tk_pos          equ     tk_dstart+2     ; 2 bytes
tk_wstart       equ     tk_pos+2        ; 2 bytes
dl_lo           equ     tk_wstart+2     ; 2 bytes
dl_hi           equ     dl_lo+2         ; 2 bytes
dl_mid          equ     dl_hi+2         ; 2 bytes
dl_addr         equ     dl_mid+2        ; 2 bytes
m_a             equ     dl_addr+2       ; 2 bytes
m_b             equ     m_a+2           ; 2 bytes
m_res           equ     m_b+2           ; 2 bytes
tmp_ptr         equ     dl_lo           ; alias (unused during save/restore)
tmp_fd_lsn      equ     dl_hi
tmp_seg         equ     dl_mid
tmp_next        equ     dl_addr
tmp_dir_fd      equ     m_a
mooh_nblks      equ     m_res+2         ; 1 byte
mooh_top        equ     mooh_nblks+1    ; 1 byte
mooh_secs       equ     mooh_top+1      ; 2 bytes
op_args         equ     mooh_secs+2     ; 8 bytes (4 words)
zc_buf          equ     op_args+8       ; 6 bytes
enc_buf         equ     zc_buf+6        ; 4 bytes
fname_buf       equ     enc_buf+4       ; 14 bytes
sav_fname       equ     fname_buf+14    ; 9 bytes ("ZORK1.S1")
in_status       equ     sav_fname+9     ; 1 byte
key_click       equ     in_status+1     ; 1 byte
wrap_len        equ     key_click+1     ; 1 byte
wrap_buf        equ     wrap_len+1      ; 30 bytes
inbuf           equ     wrap_buf+30     ; 44 bytes
cache_hi        equ     inbuf+INBUF_CAP ; 2 bytes
cache_lo        equ     cache_hi+CACHE_SLOTS ; 2 bytes
story_fd        equ     cache_lo+CACHE_SLOTS ; 64 bytes
cache_buf       equ     story_fd+64     ; 512 bytes (also temp file_hdr)
save_meta       equ     cache_buf+(CACHE_SLOTS*256) ; 8 bytes: pc_hi(1), pc_lo(2), z_sp(1), call_sp(1), stat_base(2), pad(1)
z_stack         equ     save_meta+8     ; 96 bytes
call_frames     equ     z_stack+(ZSTACK_CAP*2) ; 432 bytes
dyn_ram         equ     call_frames+(FRAMES_CAP*FRAME_SZ) ; 12560 bytes
ws_end          equ     dyn_ram+DYN_CAP
