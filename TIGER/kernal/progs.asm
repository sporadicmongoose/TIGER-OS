; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; progs.asm - part 2 of the Kernal, piece 2 (kernal/k2.asm; 2026-12-30, out of
; files.asm, autostart.asm, kernal.asm, graph2.asm): programs and desk
; accessories loaded, started and ended, the deskTop, Autostart; GraphicsString.
; Its variables are in files.asm and autostart.asm: a piece keeps none of its
; own. What starts here (a program, an accessory) is not in the frame, and may
; bring another piece into it; nothing comes back here but by k2_ret.
;----------------------------------------------------------------------
k2_t2           lbra    p_GetFile
                lbra    p_LdFile
                lbra    p_LdApplic
                lbra    p_StartAppl
                lbra    p_LdDeskAcc
                lbra    p_RstrAppl
                lbra    p_EnterDeskTop
                lbra    p_GraphicsString
                lbra    p_CRC
                lbra    p_InitProcesses
                lbra    p_RestartProcess
                lbra    p_EnableProcess
                lbra    p_BlockProcess
                lbra    p_FreezeProcess
                lbra    p_UnblockProcess
                lbra    p_UnfreezeProcess
                lbra    p_ChkDkGEOS
                lbra    p_SetGEOSDisk
                lbra    p_FollowChain
                lbra    p_DSdiv

; p_GetFile (1-349): Loads and starts/executes file by name at r6.
p_GetFile       pshs    u
                lbsr    k_FindFile
                bcs     gf_err

                ldx     #dirEntryBuf
                stx     <r9
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #DESK_ACC
                beq     gf_da
                cmpa    #APPLICATION
                beq     gf_app
                cmpa    #AUTO_EXEC
                beq     gf_app
                puls    u
                bra     p_LdFile

gf_da           puls    u
                lbra    p_LdDeskAcc

gf_app          puls    u
                bra     p_LdApplic

gf_err          puls    u,pc

; p_LdFile (1-350): Loads file into memory.
p_LdFile        pshs    u
                lbsr    k_GetFHdrInfo
                bcs     lf_err

                ; If VLIR, read first record
                lda     fileHeader+O_GHSTR_TYPE
                cmpa    #VLIR
                bne     lf_seq
                ; Read record table to get record 0
                ldd     fileTrScTab+2   ; block 2
                std     <r1
                ldx     #diskBlkBuf
                stx     <r4
                lbsr    k_GetBlock
                bcs     lf_err
                lda     diskBlkBuf
                sta     <r1L
                ldb     diskBlkBuf+1
                stb     <r1H

lf_seq          ldd     #$FFFF          ; read whole file
                std     <r2
                lbsr    k_ReadFile
                puls    u,pc

lf_err          puls    u,pc

; p_LdApplic (1-351): Loads application and runs it.
; A TIGER application is an OS-9 program module (coding rules 7-9): the
; file's data starts with the $87CD sync marker. It is read into pages from
; the memory manager, wherever they are, and started at its M$Exec entry
; with appBase = its first byte, so the offsets in its tables resolve.
; Any other file loads at its header's load address and starts at the
; header's start vector, as in GEOS.
p_LdApplic      lbsr    k_GetFHdrInfo   ; r1 = first data block
                lbcs    la_err
                ldd     <r1
                std     la_r1
                ldx     #la_hdr         ; peek at the first bytes
                stx     <r7
                ldd     #M_PRGSIZE      ; (through its data size)
                std     <r2
                lbsr    k_ReadFile
                lbcs    la_err
                ldd     la_hdr+M_ID
                cmpd    #M_SYNC
                lbne    la_geos
                lbsr    lda_tb
                lda     dt_h            ; (2026-12-27) no deskTop in memory:
                inca                    ;   nothing left at the pool's bottom,
                bne     la_sz           ;   which split it under the one read
                lbsr    lda_fu
la_sz           ldd     la_hdr+M_SIZE   ; pages = (size + data + 255) / 256:
                addd    la_hdr+M_MEM    ;   the data memory it asks for
                addd    #255            ;   follows it (as OS-9's)
                tfr     a,b
                stb     la_pages
                bsr     la_pg           ; A = handle. The running app (the
                bcc     la_got          ;   deskTop) stays until the new
                ldx     #ui_desc        ; (0.681, from the applications side) no room:
                lbsr    md_free         ;   the UI Library goes first, as for a
                bsr     la_pg           ;   module (it never calls the program;
                bcc     la_got          ;   read again when next used)
                lbsr    dt_evict        ;   one is in. No room: the resident
                bcs     la_mem          ;   deskTop goes, then try again
                bsr     la_pg
                lbcs    la_nomem
la_got          sta     la_new          ;   one is in, so a failed load
                lbsr    mm_lock         ;   returns to it. X = base
                bcs     la_free
                stx     la_base
                stx     <r7
                ldd     la_r1
                std     <r1
                ldd     la_hdr+M_SIZE
                std     <r2
                lbsr    k_ReadFile
                bcs     la_free
                ldx     la_base
                lbsr    md_valid        ; Y = entry, as an address
                bcs     la_bad
                lda     app_h           ; now the old app's pages go, unless
                cmpa    #$FF            ;   it is the deskTop: that stays in
                beq     la_none         ;   memory while there is room, so
                cmpa    dt_h            ;   EnterDeskTop need not read it
                beq     la_none         ;   again (2026-11-01)
                lbsr    mm_dispose
la_none         lda     la_new
                sta     app_h
                tst     edt_ld          ; loading the deskTop itself: its
                beq     la_nd           ;   pages are kept from now on
                sta     dt_h
                clr     edt_ld
                ldd     la_r1           ; (2026-12-28: its file, for its code
                std     dt_r1           ;   when it is started in memory)
la_nd
                ldd     la_base
                std     appBase
                sty     <r7
                lbsr    vm_gone         ; (2026-12-28: the program before it
                lbra    p_StartAppl     ;   ran from banks: the deskTop)
la_bad          ldx     #STRUCT_MISMAT  ; not a sound module after all
                bra     la_fail
; (2026-12-29) la_pages for the program: the highest run there is, so what is
; free stays in one piece below it for the libraries it calls (Window Test on
; a stock 64K: 43 pages free, in pieces of 22, 7 and 14). The deskTop itself at
; the bottom: it stays under the programs it starts
la_pg           ldb     la_pages
                tst     edt_ld
                lbeq    mm_newtop
                lbra    mm_new
la_mem          ldx     #NO_MEMORY      ; (2026-12-29: INSUFF_SPACE is a full disk)
                orcc    #CC_C
                rts
la_free         ldx     #NO_MEMORY
la_fail         pshs    x
                lda     la_new
                lbsr    mm_dispose
                puls    x
                lda     app_h           ; (2026-12-28: the deskTop went for it:
                inca                    ;   nothing to return to)
                beq     la_nomem
                orcc    #CC_C
la_err          rts
la_geos         lda     app_h           ; a GEOS-style file: its own address,
                cmpa    #$FF            ;   which may be where the running
                beq     la_g1           ;   app (the deskTop) is, so that
                lbsr    mm_dispose      ;   goes first; a failed load then
                lda     #$FF            ;   has nothing to return to and
                sta     app_h           ;   goes back to the deskTop
la_g1           lbsr    dt_evict        ; (the resident deskTop too)
                ldd     #0
                std     appBase
                lbsr    p_LdFile
                lbcs    la_say
                lda     fileHeader+O_GHST_VEC+1
                ldb     fileHeader+O_GHST_VEC
                std     <r7
                lbra    p_StartAppl

; no room even without the deskTop: the deskTop's pages are gone, so the
; deskTop must be read again, after a box that says why (2026-12-29: it went
; back without a word). X = the error; the program's name on the stack, as the
; box's module is read over the folder's entry
la_nomem        ldx     #NO_MEMORY      ; (the deskTop itself: its own box,
                tst     edt_ld          ;   edt_notfound)
                bne     la_ec
la_say          lds     #STACK_TOP-17
                lbsr    sc_off          ; (its tasks: their code is gone)
                ldy     <r9
                leay    OFF_FNAME,y
                leau    ,s
                ldb     #16
las_l           lda     ,y+
                sta     ,u+
                decb
                bne     las_l
                clr     ,u
                leay    ,s
                jsr     ErrorBox
                lbra    p_EnterDeskTop
la_ec           orcc    #CC_C
                rts


; p_StartAppl (1-352): Prepares machine and jumps to application start at r7.
p_StartAppl     orcc    #CC_I|CC_F      ; mask interrupts during re-init
                lds     #STACK_TOP      ; reset system stack
                clra
                tfr     a,dp            ; direct page = 0
                lbsr    stk_clr
                lbsr    k_UseSystemFont
                lbsr    sv_reset        ; nothing saved under (0.525)
                ldx     #0              ; (0.578) a clean environment, as
                stx     appMain         ;   GEOS's: the program before (the
                stx     keyVector       ;   deskTop, still in memory) left
                stx     inputVector     ;   its hooks, menus and icons on,
                stx     mouseFaultVec   ;   and its clock and drive icons
                stx     otherPressVec   ;   were drawn over the new program
                stx     StringFaultVec
                stx     recoverVector
                stx     textTo          ;   (text on the screen)
                ldx     ffs_tab         ; (2026-12-29: no path found: no room for
                bne     sta_1           ;   File Tools then, or no system disk:
                lda     #$FF            ;   looked for again)
                sta     sp_drv
sta_1
                clr     NumTimers
                lda     <mouseOn
                anda    #~(SET_MENUON|SET_ICONSON)
                sta     <mouseOn
                andcc   #~CC_I          ; enable IRQ
                ldx     #MainLoop       ; as GEOS: the program's start-up
                pshs    x               ;   ends with RTS, into MainLoop
                ldx     <r7
                jmp     ,x              ; start application!

; stk_clr (2026-12-30): the stack under this call to 0 (X kept): a return
; address left there, in room a program takes on the stack for itself, would
; look to k2_live like one still in use
stk_clr         pshs    x
                ldx     #STACK_BASE
stk_c           clr     ,x+
                pshs    x
                cmps    ,s++
                bhi     stk_c
                puls    x,pc

; p_LdDeskAcc (1-353): Loads desk accessory.
; A TIGER desk accessory is an OS-9 program module, like an app: it is read
; into pages of its own, so the running application stays where it is. The
; application's state is saved (vectors, font, pointer, icons, screen
; choice, processes, pattern, appBase), the accessory drawn on the front
; screen only (the back keeps the application's picture) and run by the
; MainLoop; it ends with RstrAppl, which gives its pages back, restores all
; that, recovers the whole screen from the back and returns from
; LdDeskAcc (as GEOS: the caller carries on after the call). A GEOS-style
; file (not a module) loads at its header's address and is called.
; File Tools' pages and the UI Library's back
lda_fu          bsr     lda_tb
                ldx     #ft_desc
                lbsr    md_free
                ldx     #ui_desc
                lbra    md_free
; (2026-12-30) the Text Box's too: a menu worked by the keyboard left its 4 pages
; in the pool's middle, and "Programs" or Panels found no run beside them. Not
; while a line is typed: keyVector is its key routine then
lda_tb          ldx     #gs_desc
                ldd     keyVector
                subd    MD_VEC,x
                cmpd    #$0400
                lbhs    md_free
                rts
p_LdDeskAcc     sts     da_sp           ; RstrAppl returns from here
                lbsr    k_GetFHdrInfo   ; r9: its directory entry
                lbcs    lda_err
                ldd     <r1
                std     la_r1
                ldx     #la_hdr
                stx     <r7
                ldd     #M_PRGSIZE      ; (through its data size)
                std     <r2
                lbsr    k_ReadFile
                lbcs    lda_err
                ldd     la_hdr+M_ID
                cmpd    #M_SYNC
                lbne    lda_geos
                ldd     la_hdr+M_SIZE   ; module + its data memory
                addd    la_hdr+M_MEM
                addd    #255
                tfr     a,b
                clr     da_evdt
                pshs    b
                bsr     lda_fu          ; (0.644) File Tools (the deskTop's)
                                        ;   and the UI Library let go first: the
                                        ;   accessory then sits low, beside the
                                        ;   deskTop, with room above it for what
                                        ;   it loads; not above them in the
                                        ;   pool's middle, where it split the
                                        ;   room a library it loads needs (the
                                        ;   Speech Library: 52 pages in a run;
                                        ;   2026-11-15). The UI is
                                        ;   read again when next used.
                ldb     ,s
                lbsr    lda_new         ; (0.608: kernal.asm)
                bcc     lda_got
                lda     dt_h            ; no room: the deskTop, if it is the
                cmpa    #$FF            ;   one running, goes (and is read
                beq     lda_td          ;   again when the accessory ends:
                cmpa    app_h           ;   2026-11-02, no room
                bne     lda_td          ;   for the Calculator). 2026-12-29: idle
                                        ;   under a program, it just goes
                inc     da_evdt
lda_td          lbsr    dt_evict        ; (2026-12-27: with no deskTop, an idle
                bcs     lda_nm          ;   Display Manager)
                ldb     ,s
                lbsr    mm_newtop
                bcc     lda_got
lda_nm          leas    1,s
                lbra    lda_none
lda_got         leas    1,s
                sta     da_h
                lbsr    mm_lock
                lbcs    lda_free
                stx     da_base
                stx     <r7
                ldd     la_r1
                std     <r1
                ldd     la_hdr+M_SIZE
                std     <r2
                lbsr    k_ReadFile
                lbcs    lda_free
                ldx     da_base
                lbsr    md_valid        ; Y = its entry
                lbcs    lda_free
                sty     da_entry
                ldd     -8,y            ; (0.699) "TM": its window any size,
                cmpd    #$544D          ;   for a MOOH or CoCo 3 only: not
                bne     lda_mo          ;   started on a stock CoCo 2 (not
                tst     mmuKind         ;   enough memory)
                lbeq    lda_free
lda_mo
                ldx     #appMain        ; save the application's state
                ldu     #da_sv_vec
                ldb     #16
                lbsr    db_copy
                ldx     #baselineOffset
                ldu     #da_sv_font
                ldb     #16
                lbsr    db_copy
                lda     <mouseOn
                sta     da_sv_mon
                ldd     iconTab
                std     da_sv_itab
                lda     <dispBufferOn
                sta     da_sv_dbo
                ldd     <curPattern
                std     da_sv_pat
                lda     iconSelFlag
                sta     da_sv_isf
                lda     NumTimers
                sta     da_sv_nt
                ldd     appBase
                std     da_sv_base
                ldd     menuStack       ; (2026-12-30) its menu: the accessory may
                std     da_sv_menu      ;   have one of its own (DoMenu)
                ldx     #v0             ; its stream and window registers
                ldu     #da_sv_vreg     ;   (TIGER's, beside r0-r15)
                ldb     #12
                lbsr    db_copy
                ldx     #0              ; a clean environment
                stx     appMain
                stx     keyVector
                stx     inputVector
                stx     mouseFaultVec
                stx     otherPressVec
                stx     StringFaultVec
                clr     NumTimers
                lda     <mouseOn
                anda    #~(SET_MENUON|SET_ICONSON)
                sta     <mouseOn
                lbsr    sv_full         ; the screen kept (0.525: the save-
                ldx     da_entry        ;   under area, extended RAM, or
                ldd     -8,x            ;   the program redraws it); 0.532:
                andb    #$DF            ; ("Tw": see below)
                cmpd    #$5457          ;   "TW" before its start: only its
                beq     lda_tw          ;   window (fcb bottom, top; fdb
                cmpd    #$544D          ;   left, right, the shadow in it);
                bne     lda_sv          ;   (0.699) "TM": the same, for a
lda_tw          ldd     -6,x            ;   MOOH or CoCo 3 only (lda_mo)
                std     <r2
                ldd     -4,x
                std     <r3
                ldd     -2,x
                std     <r4
                lda     #$40            ; (0.535: its window may use the pool)
                ldb     -7,x            ; (2026-12-27: "Tw", an accessory in
                bitb    #$20            ;   banks: not when the program can
                beq     lda_p           ;   redraw; its code needs the pool)
                ldx     recoverVector
                beq     lda_p
                lda     #$20            ; (2026-12-28: on the drive it may)
                fcb     $21             ; (brn: over the clra)
lda_sv          clra
lda_p           lbsr    sv_push
                lbsr    k_UseSystemFont
                clr     <currentMode
                ldd     da_base
                std     appBase
                ldx     da_entry
                lbsr    stk_clr
                ldd     #MainLoop       ; its start: draws, sets its vectors;
                pshs    d               ;   its RTS goes to the main loop. (Not
                jmp     ,x              ;   a JSR: this piece would stay needed
                                        ;   as long as its start runs: k2_live)
lda_free        lda     da_h
                lbsr    mm_dispose
                lda     #$FF
                sta     da_h
lda_none        tst     da_evdt         ; the deskTop was let go: there is
                lbne    p_EnterDeskTop  ;   nothing to return to but it, anew
                ldx     #NO_MEMORY
                orcc    #CC_C
lda_err         rts
lda_geos        lbsr    p_LdFile        ; GEOS-style: its own address
                bcs     lda_err
                lda     fileHeader+O_GHST_VEC+1
                ldb     fileHeader+O_GHST_VEC
                tfr     d,x
                jsr     ,x
                ldx     #0
                andcc   #~CC_C
                rts

; p_RstrAppl (1-354): the desk accessory is done: back to the application
p_RstrAppl      lda     da_h
                cmpa    #$FF
                lbeq    ra_none
                lbsr    mm_dispose      ; its pages
                lda     #$FF
                sta     da_h
                ldx     #pe_desc        ; (0.541) and the modules only an
                lbsr    md_free         ;   accessory loads, so the next one
                ldx     #sp_desc        ;   has room without the deskTop
                lbsr    md_free         ;   going (Panels, Sprites, Speech)
                ldx     #ps_desc
                lbsr    md_free
                tst     da_evdt         ; the deskTop made room for it: read
                beq     ra_1            ;   the deskTop again
                clr     da_evdt
                lbra    p_EnterDeskTop
ra_1
                ldd     da_sv_base      ; the application's state again
                std     appBase
                ldx     #da_sv_vreg
                ldu     #v0
                ldb     #12
                lbsr    db_copy
                ldx     #da_sv_vec
                ldu     #appMain
                ldb     #16
                lbsr    db_copy
                ldx     #da_sv_font
                ldu     #baselineOffset
                ldb     #16
                lbsr    db_copy
                ldd     da_sv_itab
                std     iconTab
                lda     da_sv_dbo
                sta     <dispBufferOn
                ldd     da_sv_pat
                std     <curPattern
                lda     da_sv_isf
                sta     iconSelFlag
                lda     da_sv_nt
                sta     NumTimers
                bsr     sv_full         ; its picture back (sv_pop)
                lbsr    sv_pop
                lda     da_sv_mon       ; menus and icons back on
                sta     <mouseOn
                ldx     da_sv_menu      ; (the accessory's own menu forgotten)
                cmpx    menuStack
                beq     ra_mn
                stx     menuStack
                clr     menuNumber
ra_mn           bita    #SET_MENUON     ; a menu bar is drawn on the front
                beq     ra_nm           ;   screen only: draw it again
                lbsr    k_ReDoMenu
ra_nm           lds     da_sp           ; return from LdDeskAcc
                ldx     #0
                andcc   #~CC_C
                rts
; (2026-12-31) the small UI Library again, if a program had the whole one
ui_small        lda     s_uimod+12
                cmpa    s_uimod+10
                beq     uis_x
                sta     s_uimod+10
                ldx     #ui_desc
                lbra    md_free
uis_x           rts
; r2-r4: the whole screen
sv_full         clr     <r2L
                lda     <scrYMax
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     <scrXMax
                std     <r4
                rts
ra_none         lbsr    k_UseSystemFont
                ldx     #0
                andcc   #~CC_C
                rts

; p_EnterDeskTop (1-355): Returns to DeskTop application. Also how the
; Kernal starts: the deskTop is an ordinary application module, the file
; "DESK TOP" on the system disk. If it is not there (a data disk in the
; drive, or a single-drive user who swapped disks), ask for the system
; disk and try again, as GEOS does.
p_EnterDeskTop  lds     #STACK_TOP
                bsr     ui_small
                lbsr    sc_off          ; its tasks, while their code is there
                lda     app_h           ; the app is finished: give its pages
                cmpa    #$FF            ;   back (not the deskTop's), and the
                beq     edt_nb          ;   Kernal's own tables are absolute
                cmpa    dt_h            ;   again
                beq     edt_nb
                lbsr    mm_dispose
edt_nb          lbsr    tk_unload       ; its virtual memory, the video driver
                lbsr    sv_reset
                lda     #$FF
                sta     app_h
                ldd     #0
                std     appBase
                lda     dt_h            ; still in memory: start it there,
                cmpa    #$FF            ;   no disk (2026-11-01)
                beq     edt_try
                lbsr    mm_lock         ; X = its pages
                bcs     edt_gone
                pshs    x
                lbsr    md_valid        ; still a sound module? Y = entry
                puls    x
                bcs     edt_gone
                lda     dt_h
                sta     app_h
                stx     appBase
                sty     <r7
                ldd     dt_r1           ; (2026-12-28) its code is in its file
                std     la_r1
                lda     sysDrv
                lbsr    k_SetDevice
                lbra    p_StartAppl
edt_gone        lbsr    dt_evict        ; damaged: read it again
                ldd     #0
                std     appBase
edt_try         lbsr    as_load         ; an Autostart program first (0.523)
                lda     td_desc+MD_H    ; (2026-12-29) the Display Manager, idle in
                lbsr    mm_ent          ;   the pool's middle (it came in while an
                bcs     edt_t1          ;   accessory had the top), goes: the deskTop
                ldd     ,u              ;   and its code frames would lie round it
                pshs    b               ;   and leave the UI Library no room (no
                adda    ,s+             ;   window frames after Verify). At the top
                tfr     a,b             ;   the page above it is in use
                lbsr    mm_pg_test
                bne     edt_t1
                lbsr    td_evict
edt_t1
                lda     sysDrv          ; from the system drive (0.546)
                lbsr    k_SetDevice
                lda     #1
                sta     edt_ld
                ldx     #s_desktop_nm
                stx     <r6
                lbsr    p_GetFile       ; returns only if it failed
edt_notfound    lds     #STACK_TOP
                stx     edt_er          ; (2026-12-27: which box, below)
                ldd     #0
                std     appBase
                clr     <dlg_on
                orcc    #CC_C           ; pointer where it is
                ldd     <mouseXPos
                std     <r11
                ldb     <mouseYPos
                clra
                tfr     d,y
                lbsr    k_StartMouseMode
                ldx     edt_er          ; (its text is with the boxes, piece 0)
                lbsr    db_nodesk
                lbsr    k_OpenDisk      ; the disk may have changed
                bra     edt_try


; as_load (EnterDeskTop): the Autostart program the first time (carry
; set if it could not be loaded: the deskTop then); on a runtime disk,
; after it: Disk BASIC
as_load         tst     as_go
                beq     asl_rt
                clr     as_go
                ldx     #as_name
                stx     <r6
                lbsr    p_GetFile       ; (returns only if it failed)
                tst     as_rt
                lbne    as_basic
                orcc    #CC_C
                rts
asl_rt          tst     as_rt
                lbne    as_basic
                orcc    #CC_C
                rts


; lda_new (0.608, for LdDeskAcc): B = pages for a desk accessory -> A = a
; handle, carry clear. No room: File Tools and the UI Library let go first
; (read again when next called), and only then, if still short, the
; deskTop (LdDeskAcc's own step): on a 64K CoCo 2 the deskTop, File Tools
; and the UI Library left 4 pages, so Settings and the panels sent the
; deskTop away and back (seconds each)
lda_new         pshs    b
                lbsr    mm_newtop       ; (0.693) at the pool's top
                bcc     ldn_x
                ldx     #ft_desc
                lbsr    md_free
                ldx     #ui_desc
                lbsr    md_free
                ldb     ,s
                lbsr    mm_newtop
ldn_x           leas    1,s
                rts


;----------------------------------------------------------------------
; GraphicsString: r0 = command stream; r0 is left after the final 0.
;   1 MOVEPENTO x(w) y(b)    2 LINETO x y      3 RECTANGLETO x y
;   5 NEWPATTERN p           6 ESC_PUTSTRING x(w) y(b) string 0
;   7 FRAME_RECTO x y        8 PEN_X_DELTA dx(w)
;   9 PEN_Y_DELTA dy(w)      10 PEN_XY_DELTA dx(w) dy(w)       0 end
;   (0.713) TigerDraw's, for scripts run by TigerDraw (apps/tdraw.asm,
;   docs/tigerdraw.md): 11 TD_RECTS  12 TD_FRAME  13 TD_GREY  14 TD_IF
;   15 TD_CALL  (0.714) 16 TD_INVERT  17 TD_BITMAP  18 TD_BOX
;----------------------------------------------------------------------
p_GraphicsString
gs_loop         ldx     <r0
                lda     ,x+
                stx     <r0
                tsta
                beq     gs_done
                cmpa    #TD_RECTS-1     ; (2026-12-20: TigerDraw's, from 11,
                bhi     gs_loop         ;   in its module: unknown here)
                deca
                lsla
                leay    gs_table,pcr
                ldd     a,y
                jsr     d,y             ; offsets are relative to gs_table
                bra     gs_loop
gs_done         rts

gs_table        fdb     gs_move-gs_table,gs_line-gs_table,gs_rect-gs_table
                fdb     gs_none-gs_table,gs_pat-gs_table,gs_str-gs_table
                fdb     gs_frame-gs_table,gs_dx-gs_table,gs_dy-gs_table
                fdb     gs_dxy-gs_table

; read x (word) and y (byte) from the stream: D = x, gs_ny = y
gs_coord        ldx     <r0
                ldd     ,x++
                pshs    a
                lda     ,x+
                sta     gs_ny
                puls    a
                stx     <r0
                rts

gs_move         bsr     gs_coord
                std     GraphPenX
                lda     gs_ny
                sta     GraphPenY
gs_none         rts

gs_line         ldd     GraphPenX       ; from the pen ...
                std     <r3
                lda     GraphPenY
                sta     <r11L
                bsr     gs_move         ; ... to the new point, which becomes the pen
                ldd     GraphPenX
                std     <r4
                lda     GraphPenY
                sta     <r11H
                andcc   #~CC_N
                orcc    #CC_C           ; draw
                jmp     DrawLine

; r2/r3/r4 = the box between the pen and the point read (sorted)
gs_box          bsr     gs_coord
                cmpd    GraphPenX
                bhs     gb_x
                std     <r3
                ldd     GraphPenX
                std     <r4
                bra     gb_y
gb_x            std     <r4
                ldd     GraphPenX
                std     <r3
gb_y            lda     gs_ny
                cmpa    GraphPenY
                bhs     gb_y2
                sta     <r2L
                lda     GraphPenY
                sta     <r2H
                rts
gb_y2           sta     <r2H
                lda     GraphPenY
                sta     <r2L
                rts

gs_rect         bsr     gs_box
                jmp     Rectangle

gs_frame        bsr     gs_box
                lda     #$FF
                jmp     FrameRectangle

gs_pat          ldx     <r0
                lda     ,x+
                stx     <r0
                lbra    k_SetPattern

gs_str          bsr     gs_coord
                std     <r11
                lda     gs_ny
                sta     <r1H
                lbra    k_PutString     ; r0 points at the string

gs_dx           ldx     <r0
                ldd     ,x++
                stx     <r0
                addd    GraphPenX
                std     GraphPenX
                rts

gs_dy           ldx     <r0             ; signed word; only the low byte counts
                ldd     ,x++
                stx     <r0
                addb    GraphPenY
                stb     GraphPenY
                rts

gs_dxy          bsr     gs_dx
                bra     gs_dy


;----------------------------------------------------------------------
; What is seldom called: CRC (X.25's), the process calls (mainloop.asm runs
; the processes), ChkDkGEOS and SetGEOSDisk (rbf.asm says what they do)
;----------------------------------------------------------------------
p_CRC           pshs    u
                ldu     <r0             ; data pointer
                ldd     #$FFFF
                std     <r2             ; r2 = $FFFF
                ldy     <r1             ; count
                beq     crc_out
crc_byte        lda     ,u+             ; next data byte
                ldx     #8              ; 8 bits
crc_bit         clrb
                lsla                    ; Carry = data bit (1 or 0)
                adcb    #0              ; B = data bit
                lsl     <r2L            ; shift r2 left
                rol     <r2H            ; Carry = r2_MSB
                adcb    #0              ; B = data_bit + r2_MSB
                bitb    #1              ; test if (data_bit ^ r2_MSB) == 1
                beq     crc_skip_xor
                pshs    a
                ldd     <r2
                eora    #$10
                eorb    #$21
                std     <r2
                puls    a
crc_skip_xor    leax    -1,x
                bne     crc_bit
                leay    -1,y
                bne     crc_byte
crc_out         stu     <r0             ; r0 advanced past data
                ldd     #0
                std     <r1             ; r1 = 0
                puls    u,pc

p_InitProcesses cmpa    #PROC_MAX
                bls     ip_n
                lda     #PROC_MAX
ip_n            sta     NumTimers
                beq     ip_x
                pshs    a,u             ; count (LDD below uses A); keep U
                ldx     <r0
                ldu     #PROC_TAB
ip_loop         ldd     ,x++            ; routine (offset from the app base)
                lbsr    t_rel
                std     P_RTN,u
                ldd     ,x++            ; timer
                std     P_RELOAD,u
                std     P_COUNT,u
                ldb     #SET_FROZEN
                stb     P_FLAGS,u
                leau    P_SIZE,u
                dec     ,s
                bne     ip_loop
                puls    a,u
ip_x            rts

; X = process number -> U = its entry
p_entry         tfr     x,d
                lda     #P_SIZE
                mul
                ldu     #PROC_TAB
                leau    d,u
                rts

p_RestartProcess
                bsr     p_entry
                pshs    cc
                orcc    #CC_I
                ldd     P_RELOAD,u
                std     P_COUNT,u
                lda     P_FLAGS,u
                anda    #~(SET_BLOCKED|SET_FROZEN)
                sta     P_FLAGS,u
                puls    cc,pc

p_EnableProcess ldb     #SET_RUNABLE
                bra     p_set
p_BlockProcess  ldb     #SET_BLOCKED
                bra     p_set
p_FreezeProcess ldb     #SET_FROZEN
p_set           pshs    b
                bsr     p_entry
                puls    b
                orb     P_FLAGS,u
                stb     P_FLAGS,u
                rts
p_UnblockProcess
                ldb     #~SET_BLOCKED
                bra     p_clr
p_UnfreezeProcess
                ldb     #~SET_FROZEN
p_clr           pshs    b
                bsr     p_entry
                puls    b
                andb    P_FLAGS,u
                stb     P_FLAGS,u
                rts

p_ChkDkGEOS     lda     #$FF
                sta     isGEOS
                andcc   #~CC_Z
                ldx     #0
                andcc   #~CC_C
                rts


p_SetGEOSDisk   lda     #$FF
                sta     isGEOS
                ldx     #0
                andcc   #~CC_C
                rts


p_FollowChain   pshs    u
                ldx     <r3             ; buffer destination
                ldd     <r1
                sta     ,x+
                stb     ,x+
                clr     ,x              ; terminate
                ldx     #0
                andcc   #~CC_C
                puls    u,pc


p_DSdiv         pshs    u,y,x
                ; Normalize X, Y if odd
                tfr     x,d
                bitb    #1
                beq     dsd_x_ev
                leax    -1,x
                stx     ,s
dsd_x_ev        tfr     y,d
                bitb    #1
                beq     dsd_y_ev
                leay    -1,y
                sty     2,s
dsd_y_ev
                lda     ,x              ; high byte of dividend
                eora    ,y              ; XOR with high byte of divisor
                pshs    a               ; save sign on stack (at 0,s)
                lbsr    k_Dabs          ; X = abs(dividend)
                exg     x,y
                lbsr    k_Dabs          ; Y = abs(divisor)
                exg     x,y
                lbsr    k_Ddiv          ; unsigned divide
                puls    a               ; restore sign
                tsta
                bpl     dsd_done
                lbsr    k_Dnegate       ; negate quotient
dsd_done        puls    x,y,u,pc


k2_end2         equ     *
                zmb     K2_FRAME+K2_SIZE-2-*
                fcb     'K,2
