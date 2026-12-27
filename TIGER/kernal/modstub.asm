; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; modstub.asm - what stays in the Kernal of the managers and drivers that
; live as modules on the system disk (2026-11-02: the managers
; out of Kernal space; drivers carry only their own platform's code).
;
; Each such module has a descriptor here: its pages' handle ($FF: not
; loaded), how many routines it exports, its file name, and the routines'
; addresses once loaded. A call's stub loads the module on first use into
; the free pool (the resident deskTop let go if it must and is not the
; running app), then jumps to the routine with A, B, X, Y, U as the caller
; left them. EnterDeskTop lets them go (md_unload_all).
;
;   VM Manager (apps/vmmgr.asm): VMAlloc, VMFree, VMMap, VMUnmap; its 5th
;   routine resets its tables before it is let go.
;   Video (drivers/video.asm, docs/drivers.md; GIME Video its own): VidSettings, VidApply,
;   VidModes, VidFull, VidGUI, VidPhase.
;   File Selector (apps/fsel.asm): DBGETFILES in a dialog box; loaded when
;   the box is drawn, let go when it closes (RstrFrmDialogue).
;
; Kept here too: virtual memory's start-up state (vm_init) and the count of
; swap slots in use (vm_used, for VMInfo), and the full-screen exit
; (CLEAR+BREAK: vid_exit).
;----------------------------------------------------------------------
VM_FRAMES       equ     4
FR_VP           equ     1
FR_ENT          equ     4

MD_H            equ     0               ; descriptor: handle
MD_N            equ     1               ;   routines
MD_NAME         equ     2               ;   file name
MD_VEC          equ     4               ;   routines' addresses
WL_A            equ     $81             ; (0.600) MD_N of a window library, one
WL_B            equ     $C1             ;   routine: in block A, or B (fontx.asm);
                                        ;   (0.688) $A0 + n: block C
WL_H            equ     $E0             ; MD_H of one in the window: WL_H + block

vm_desc         fcb     $FF,$A0+24      ; (0.688: a window library in a block
                                        ;   of its own, C: on a MOOH or CoCo 3
                                        ;   no pool pages, so it is there beside
                                        ;   any program; the applications' note)
                fdb     s_vmmod
                zmb     2*24
; (2026-12-26) the sliding text, SWOpen to SWLoad, is a module of its own
; (apps/vmsw.asm): the VM Manager with it was over 8K, too big for its block
vt_desc         fcb     $FF,6
                fdb     s_vtmod
                zmb     2*6
; (2026-12-27) the stream registers' code, VGetByte to VFlush and k_VMNfIO,
; is a module of its own (apps/vmstream.asm): the manager's trampolines load it
vx_desc         fcb     $FF,6
                fdb     s_vxmod
                zmb     2*6
; (0.706: vid_desc, fs_desc, mp_desc in the low part, kernal.asm: room)
; (0.704: their names in the low part, kernal.asm: room for UpperMap)

vm_init         lda     #$FF            ; no module loaded (a warm start too)
                sta     vm_desc+MD_H
                sta     vt_desc+MD_H
                sta     vx_desc+MD_H
                sta     vid_desc+MD_H
                sta     fs_desc+MD_H
                sta     mp_desc+MD_H
                sta     er_desc+MD_H    ; (0.745)
                clr     vidFull
                clr     vidQuit
                sta     VM_SS+1         ; the streams: no page mapped
                sta     VM_SS+6
                sta     fc_cur          ; far calls: none
                sta     vmCode
                ldx     #VM_WC          ; the windows: empty
                sta     ,x+
                sta     ,x+
                sta     ,x+
                sta     ,x
                ldx     #VM_PT          ; everything empty
vmi_c           clr     ,x+
                cmpx    #VM_END
                blo     vmi_c
                ldx     #VM_FR          ; frames: no page in them
                ldb     #VM_FRAMES
vmi_f           lda     #$FF
                sta     FR_VP,x
                leax    FR_ENT,x
                decb
                bne     vmi_f
                rts

; -> D = swap slots in use (bits set in VM_SB)
vm_used         ldx     #VM_SB
                ldd     #0
                pshs    d
vmu_b           lda     ,x+
vmu_l           lsla
                bcc     vmu_z
                pshs    a
                ldd     1,s
                addd    #1
                std     1,s
                puls    a
vmu_z           tsta
                bne     vmu_l
                cmpx    #VM_SB+128
                blo     vmu_b
                puls    d,pc

; the calls: the module's routine, loaded first if need be. (0.559) Each
; stub is one BSR into md_stub, which works out the call from where it came
; back to: two bytes a call instead of six (pshs, ldb, bra); the caller's
; registers reach the routine untouched, as before. Keep the order: the
; VM Manager's routines 0-25 (4 is vm_reset, not a call: a gap), then
; Video's 0-5.
md_stubs
k_VMAlloc       bsr     md_stub         ; VM Manager 0
k_VMFree        bsr     md_stub
k_VMMap         bsr     md_stub
k_VMUnmap       bsr     md_stub
k_vmrst         bsr     md_stub         ;   (4: vm_reset; 0.688 a stub, for a
                                        ;   VM Manager in its block)
k_VGetByte      bsr     md_stub         ;   the stream registers
k_VPutByte      bsr     md_stub
k_VRead         bsr     md_stub
k_VWrite        bsr     md_stub
k_VFlush        bsr     md_stub
k_VMSync        bsr     md_stub         ;   the window registers
k_VMPage        bsr     md_stub
k_VMLoadVLIR    bsr     md_stub         ;   (0.684) in-memory VLIR
k_VMBlock       bsr     md_stub
k_SWOpen        bsr     md_stub         ;   (0.689) the sliding text
k_SWRead        bsr     md_stub
k_SWInsert      bsr     md_stub
k_SWDelete      bsr     md_stub
k_SWPack        bsr     md_stub         ;   (0.697) and its packing, loading
k_SWLoad        bsr     md_stub
k_VMBack        bsr     md_stub         ;   (2026-12-26) backed pages (no
k_VMFlush       bsr     md_stub         ;   table entry: the system's), flush
k_VMAllocW      bsr     md_stub         ; (2026-12-26) big handles: 24-bit memory
k_VMMapW        bsr     md_stub
k_VMUnmapW      bsr     md_stub
k_VMNfIO        bsr     md_stub         ; (2026-12-26) the sliding text's stream I/O,
                                        ;   with no frame taken (not a public call)
k_VidSettings   bsr     md_stub         ; Video 0
k_VidApply      bsr     md_stub
k_VidModes      bsr     md_stub
k_VidFull       bsr     md_stub
k_VidGUI        bsr     md_stub
k_VidPhase      bsr     md_stub
k_UpperMap      bsr     md_stub         ; Maps 0 (0.704) the upper area
k_ATask         bsr     md_stub         ;   (0.706) A programs: their own map
k_mpout         bsr     md_stub         ;   both out (EnterDeskTop)
k_ARun          bsr     md_stub         ;   (0.708) an A program's file run
md_stub         pshs    d               ; (the caller's A and B)
                ldd     2,s             ; where its BSR returns: 2 x (n + 1)
                subd    #md_stubs+2     ;   from the first
                stb     mdl_ix
                puls    d
                leas    2,s             ; (that return dropped)
                pshs    d,x,y,u
                ldx     #vm_desc
                ldb     mdl_ix
                cmpb    #26*2
                bhs     mds_v
                cmpb    #14*2           ; (2026-12-26) 14-19 are the sliding
                blo     md_go           ;   text's, in their own module;
                cmpb    #20*2           ;   20-25 are the VM Manager's 14-19
                bhs     mds_c
                subb    #14*2
                ldx     #vt_desc
                bra     md_go
mds_c           subb    #6*2
                bra     md_go
mds_v           subb    #26*2
                ldx     #vid_desc
                cmpb    #6*2
                blo     md_go
                subb    #6*2            ; (0.706) Maps
                ldx     #mp_desc
                bra     md_go
; the file selector: its start (X = x, A = y, U -> r5, r7, r10), loaded
; first; carry set if it could not be (the box then has no list)
k_fs_init       pshs    d,x,y,u
                lda     #1              ; (0.740) a box with a file selector:
                sta     fs_on           ;   fs_call goes to it until it closes
                ldb     #0*2
                ldx     #fs_desc
md_go           stb     mdl_ix
                stx     mdl_d
                lda     MD_H,x          ; (0.688) loaded now: the caller's
                inca                    ;   r0-r15 kept over it, as the
                bne     md_ld           ;   Toolkit's gate keeps them (the
                ldy     #r0             ;   read uses r1, r2, r7: VMLoadVLIR's
                ldb     #16             ;   r1 was lost on a first call)
md_sv           ldu     ,y++
                pshs    u
                decb
                bne     md_sv
                bsr     md_load
                ldy     #r0+32          ; (the carry survives these)
                ldb     #16
md_rs           puls    u
                stu     ,--y
                decb
                bne     md_rs
                bra     md_ldd
md_ld           bsr     md_load
md_ldd          bcs     md_e
                ldx     mdl_d
                ldb     mdl_ix
                abx
                ldd     MD_VEC,x
                std     mdl_jmp
                ldx     mdl_d           ; (0.688) in a block (the VM Manager
                lda     MD_H,x          ;   on a MOOH or CoCo 3): through the
                bmi     md_wl           ;   window's gate, its block mapped in
                puls    d,x,y,u
                jmp     [mdl_jmp]
md_e            leas    8,s             ; (X: why it could not be loaded)
                rts
md_wl           sta     md_wd+MD_H      ; a one-routine descriptor for wl_go:
                ldd     mdl_jmp         ;   this routine
                std     md_wd+MD_VEC
                ldx     #md_wd
                stx     tk_cur
                puls    d,x,y,u         ; (wl_go's stack: D X Y U, 2 spare,
                leas    -2,s            ;   the caller's return)
                pshs    d,x,y,u
                lbra    wl_go
md_wd           fcb     $FF,1
                fdb     0,0

; fs_call: B = the file selector's routine (2: Open/OK, 4: closing, 6: a
; key), if this box has it; else carry clear (nothing done)
fs_call         tst     fs_on           ; (0.740: in this box only; on a MOOH
                beq     fsc_0           ;   or CoCo 3 it stays in its block
                lda     fs_desc+MD_H    ;   when the box closes, and is called
                cmpa    #$FF            ;   through the window's gate)
                bne     fsc_1
fsc_0           andcc   #~CC_C
                rts
fsc_1           pshs    d,x,y,u
                ldx     #fs_desc
                bra     md_go
fs_on           fcb     0
; fs_click (0.740): otherPressVec while a box has a file selector: its
; click routine (4), through the window's gate on a MOOH or CoCo 3
fs_click        ldb     #4*2
                bra     fs_call

; md_load: the module of descriptor mdl_d from the system drive's top folder into
; the free pool. Carry set, X = the error.
md_load         ldx     mdl_d
                lda     MD_H,x
                cmpa    #$FF
                beq     mdl_go
                andcc   #~CC_C
                rts
mdl_go          lda     curDrive
                sta     mdl_drv
                lda     sysDrv          ; (0.546: the system drive's, A
                lbsr    k_SetDevice     ;   or a hard drive)
                lbsr    cd_ent          ; its top folder
                ldd     2,x
                std     mdl_cd
                clr     2,x
                clr     3,x
                lbsr    mdl_find        ; (0.607: kernal.asm, the low part)
                lbcs    mdl_end
                ldd     #dirEntryBuf
                std     <r9
                lbsr    k_GetFHdrInfo
                lbcs    mdl_end
                ldd     <r1
                std     mdl_r1
                ldx     #la_hdr
                stx     <r7
                ldd     #M_PRGSIZE
                std     <r2
                lbsr    k_ReadFile
                lbcs    mdl_end
                ldd     la_hdr+M_SIZE
                addd    la_hdr+M_MEM
                addd    #255
                tfr     a,b
                stb     mdl_pg
                lbsr    wl_load         ; (0.600) a window library: into its
                bcc     mdl_wok         ;   block of extended RAM, if it can
                tsta                    ;   (A = 0: no; else an error, X)
                bne     mdl_wer
                ldb     mdl_pg
                lbsr    mdl_nw
                bcc     mdl_got
                ldx     #ui_desc        ; (0.559) no room: the UI Library goes
                cmpx    mdl_d           ;   first (read again when next used;
                beq     mdl_uf          ;   it never calls the program, so it
                ldy     #td_desc        ;   is not under this call), so the
                cmpy    mdl_d           ; (2026-12-22: not for TigerDraw: the
                bne     mdl_u           ;   UI Library calls it - its scroll
                                        ;   bars - and would be read over)
mdl_uf          ldx     #ft_desc
mdl_u           lbsr    md_free         ;   deskTop can stay (2026-
                ldb     mdl_pg          ;   11-09: Tora beside it on a MOOH).
                lbsr    mdl_nw          ; (0.969) The UI Library itself: File
                bcc     mdl_got         ;   Tools goes (it calls no UI; it split
                                        ;   the pool on 64K: 2026-11-15)
                lda     FM_H            ; (0.741) the deskTop's File Manager,
                bmi     mdl_ft          ;   idle in the pool (64K: it split
                bita    #$40            ;   the room after an accessory and
                bne     mdl_ft          ;   the UI Library could not come
                lbsr    mm_dispose      ;   back) goes, read again by its next
                lda     #$FF            ;   call; never while it runs (bit 6)
                sta     FM_H
mdl_ft          lbsr    mm_noft         ; and File Tools (memory.asm)
                bcc     mdl_got
                lbsr    td_evict        ; (2026-12-21) and TigerDraw, idle in
                bcs     mdl_dt          ;   the pool: with the deskTop running
                ldb     mdl_pg          ;   nothing else could go, and a drive's
                lbsr    mdl_nw          ;   window gave INSUFF_SPACE (error 3)
                bcc     mdl_got         ;   until something was let go
mdl_dt          lda     dt_h
                cmpa    #$FF
                beq     mdl_nm
                cmpa    app_h
                bne     mdl_ev
                ldb     da_h            ; (0.559) the running deskTop only
                incb                    ;   while a desk accessory runs: it is
                beq     mdl_nm          ;   only waiting, and is read again
                inc     da_evdt         ;   when the accessory ends (as
mdl_ev          lbsr    dt_evict        ;   LdDeskAcc lets it go)
                ldb     mdl_pg
                lbsr    mdl_nw
                bcc     mdl_got
mdl_nm          ldx     #INSUFF_SPACE
mdl_wer         orcc    #CC_C
                bra     mdl_end
mdl_wok         ldx     #0
                andcc   #~CC_C
                bra     mdl_end
mdl_got         ldx     mdl_d
                sta     MD_H,x
                lbsr    mm_lock
                stx     mdl_base
                stx     <r7
                ldd     mdl_r1
                std     <r1
                ldd     la_hdr+M_SIZE
                std     <r2
                lbsr    k_ReadFile
                bcs     mdl_bad
                ldx     mdl_base
                lbsr    md_valid        ; Y = its export table
                bcs     mdl_bad
                ldu     mdl_d           ; (the count is in the descriptor:
                ldb     MD_N,u          ;   D is the entry)
                andb    #$1F            ; (0.600: bits 7-5: the window's)
                stb     mdl_pg
                leau    MD_VEC,u
mdl_v           ldd     ,y++
                addd    mdl_base
                std     ,u++
                dec     mdl_pg
                bne     mdl_v
                ldx     #0
                andcc   #~CC_C
                bra     mdl_end
mdl_bad         pshs    x
                ldx     mdl_d
                lda     MD_H,x
                lbsr    mm_dispose
                ldx     mdl_d
                lda     #$FF
                sta     MD_H,x
                puls    x
                orcc    #CC_C
mdl_end         pshs    cc,x            ; drive A's folder and the drive back
                lbsr    cd_ent
                ldd     mdl_cd
                std     2,x
                lda     mdl_drv
                adda    #8
                lbsr    k_SetDevice
                lbsr    rbf_mount
                puls    cc,x,pc

; md_unload_all (EnterDeskTop): a full-screen program's screen back to the
; GUI; the modules' pages back to the pool (the VM Manager's tables reset
; by its own routine first)
md_unload_all   lda     #$FF            ; far calls: none running
                sta     fc_cur
                tst     vidFull
                beq     mua_v
                lbsr    k_VidGUI
mua_v           ldx     #vid_desc
                bsr     md_free
                ldx     #fs_desc
                bsr     md_free
                lda     vm_desc+MD_H
                cmpa    #$FF
                beq     mua_o
                lbsr    k_vmrst         ; its vm_reset: frames freed
mua_o           lda     EnterDeskTop    ; (0.704, 0.706) the upper area's gate
                cmpa    #$BD            ;   in (the jump table JSRs it), or
                beq     mua_p           ;   an A map's stubs (the SWI2
                ldd     SV_SWI2+1       ;   vector): Maps takes them out
                cmpd    #A_STUB
                bne     mua_q
mua_p           lbsr    k_mpout
mua_q           ldx     #mp_desc
                bsr     md_free
mua_m           ldx     #vt_desc
                bsr     md_free
                ldx     #vx_desc
                bsr     md_free
                ldx     #vm_desc
; X = a descriptor: its pages freed if loaded
md_free         lda     MD_H,x
                cmpa    #$FF
                beq     mdf_x
                cmpa    #WL_H           ; (0.600: in the window: kept, it takes
                bhs     mdf_x           ;   no pool; let go at EnterDeskTop)
                pshs    x
                lbsr    mm_dispose
                puls    x
                lda     #$FF
                sta     MD_H,x
mdf_x           rts

;----------------------------------------------------------------------
; (0.745) ErrorBox: X = an error code (as a call returned it), Y = what it
; concerns (0-ended) or 0: the "Error Messages" module's box (the message
; first, then "Error 13 (DEV_NOT_FOUND)"; apps/errors.asm). If it cannot be
; loaded (no memory, a disk without it) the number alone: "Error 13".
; ErrorText: X = a code, U = 80 bytes: its message as one line (carry set,
; "Error 13" there, without the module). docs/error-codes.md.
k_ErrorBox      stx     er_code
                ldb     #0*2
                lbsr    erb_go
                bcc     erb_x
                ldu     #er_buf         ; the number alone
                stu     <a2
                jsr     erb_num
                ldd     #er_dlg
                std     <r0
                jsr     DoDlgBox
erb_x           ldx     #er_desc
                bsr     md_free
                andcc   #$FE
                rts


;----------------------------------------------------------------------
; Far calls (docs/virtual-memory.md section 10): code kept in a VM handle's
; pages (vmCode), each 8K page a segment of position-independent code.
;
;       swi3
;       fcb     segment         ; a page of vmCode
;       fdb     offset          ; the routine, from the segment's start
;
; The segment is mapped (loaded first if it is out), the routine runs with
; the registers as the caller left them, and its RTS comes back through
; fc_ret, which maps the caller's own segment again if the caller was one
; (it may have been moved out meanwhile, even to another frame: the return
; is kept as segment + offset). The caller's segment is let go while the
; callee runs, so one frame is enough. Calls nest; the bookkeeping is on
; the stack (3 bytes a call, under the return to fc_ret). A segment that
; cannot be mapped: the call is skipped, carry set, X the error. One that
; cannot be mapped back on the return (its disk gone and refused): panic.
;----------------------------------------------------------------------
fc_swi3         ldx     10,s            ; the SWI3's frame: CC A B DP X Y U PC
                lda     ,x+             ; the segment, the routine's offset
                sta     fc_seg
                ldd     ,x++
                std     fc_off
                stx     fc_r            ; the return: past the inline bytes
                lda     fc_cur          ; the caller: a segment? Then let go
                sta     fc_cs           ;   (kept as segment + offset)
                cmpa    #$FF
                beq     fcs_m
                ldd     fc_r
                subd    fc_base
                std     fc_r
                lda     vmCode
                ldb     fc_cs
                ldx     #0
                lbsr    fc_unmap
fcs_m           lda     vmCode          ; the callee's segment
                ldb     fc_seg
                lbsr    fc_map
                bcs     fcs_e
                sty     fc_base
                lda     fc_seg
                sta     fc_cur
                leas    -5,s            ; the frame 5 bytes down; under it
                ldb     #12             ;   fc_ret, the caller's segment and
                leax    ,s              ;   return
fcs_c           lda     5,x
                sta     ,x+
                decb
                bne     fcs_c
                leax    fc_ret,pcr
                stx     12,s
                lda     fc_cs
                sta     14,s
                ldd     fc_r
                std     15,s
                ldd     fc_base         ; the routine
                addd    fc_off
                std     10,s
                rti
fcs_e           stx     4,s             ; not mapped: skipped, carry set, X
                lda     ,s              ;   the error
                ora     #CC_C
                sta     ,s
                lda     fc_cs           ; the caller's segment back
                sta     fc_cur
                cmpa    #$FF
                beq     fce_a
                bsr     fc_back
                std     10,s
                rti
fce_a           ldd     fc_r
                std     10,s
                rti

; the callee's RTS: its segment let go, the caller's mapped again, back
fc_ret          pshs    u,y,x,dp,b,a,cc ; (the caller's segment 10, return 11)
                lda     fc_cur
                cmpa    #$FF
                beq     fcr_1
                tfr     a,b
                lda     vmCode
                ldx     #0
                lbsr    fc_unmap
fcr_1           lda     10,s
                sta     fc_cur
                cmpa    #$FF
                beq     fcr_x
                ldd     11,s
                std     fc_r
                bsr     fc_back
                std     11,s
fcr_x           puls    cc,a,b,dp,x,y,u
                leas    1,s
                rts
; fc_cur's segment mapped again -> D = fc_base + fc_r (the return)
fc_back         lda     vmCode
                ldb     fc_cur
                lbsr    fc_map
                bcs     fc_panic
                sty     fc_base
                tfr     y,d
                addd    fc_r
                rts
fc_panic        jsr     k_Panic         ; (a segment that cannot come back)

fc_seg          fcb     0
fc_off          fdb     0
fc_cs           fcb     0
fc_r            fdb     0

; CLEAR+BREAK in a full-screen mode (2026-11-02): the interrupt
; returns here instead of to the program: the GUI back, then the deskTop
vid_exit        clr     vidQuit
                clr     tmReq           ; (0.729: not opened over the deskTop)
                lda     da_h            ; (SHIFT+CLEAR+BREAK in an accessory:
                cmpa    #$FF            ;   its pages back, for the deskTop
                beq     vx_1            ;   if it was let go for it; 0.6)
                lbsr    mm_dispose
                lda     #$FF
                sta     da_h
vx_1            lbra    k_EnterDeskTop

mdl_d           fdb     0
mdl_ix          fcb     0
mdl_drv         fcb     0
mdl_pg          fcb     0
; mdl_nw (2026-12-22): B pages for the module being loaded (mm_new); the
; Display Manager at the pool's top (mm_newtop): on a MOOH or Color
; Computer 3 it maps their blocks into the window at $2000-$3FFF, and the
; pool's bottom is inside it; on a stock 64K (2026-12-27) it was left idle
; at the bottom, the deskTop read in above it, the room in two pieces
mdl_nw          ldx     mdl_d
                cmpx    #td_desc
                lbeq    mm_newtop
                lbra    mm_new
mdl_jmp         fdb     0
mdl_cd          fdb     0
mdl_r1          fdb     0
mdl_base        fdb     0
