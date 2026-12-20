; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; iolib.asm - TIGER's I/O Library (0.570; 2026-11-11: the disk
; programs' shared work in one module, as the UI Library is the windows').
; Disk Copy and File Copy each had this code; Format, Verify and the one
; Disk Utilities program to come use it too. include/iolib.inc: the calls.
; Called through the Kernal's IOCall (kernal/files.asm, io_desc), loaded
; the first time, let go at EnterDeskTop. Its state is its own (below):
; one copy runs at a time. Written to run anywhere (PCR), so it can sit
; in the library window to come.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "devtab.inc"

PR_LEFT         equ     6*80            ; (iolprn.asm) a Tandy printer's
                                        ;   lines kept for its next pass
MARGIN          equ     6               ; base pages left to the system
IO_DATA         equ     1314+PR_LEFT ; (2026-12-19) the printer's lines            ; its data: a sector on its way
                                        ;   to or from VM; (0.703) the
                                        ;   registry's three (iolreg.asm); (0.722) a disk's sector 0 and
                                        ;   its volume name (ioldev.asm)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     io_exports      ; (the "entry": the export table)
                fdb     IO_DATA
mod_name        fcs     "I/O Library"
io_exports      fdb     io_main

; io_main: to the call's LBRA in io_tab, every register as it came
io_main         leas    -2,s
                pshs    d,x
                leax    io_tab,pcr
                ldb     tkIx
                abx
                stx     4,s
                puls    d,x,pc

io_tab          lbra    io_getmem       ; 0
                lbra    io_freemem      ; 3
                lbra    io_rdsec        ; 6
                lbra    io_wrsec        ; 9
                lbra    io_open         ; 12
                lbra    io_rget         ; 15 (0.703) the registry: iolreg.asm
                lbra    io_rset         ; 18
                lbra    io_rdel         ; 21
                lbra    io_rlist        ; 24
                lbra    io_rmake        ; 27
                lbra    io_rsync        ; 30 (0.705)
                lbra    io_devfind      ; 33 (0.722) the device table:
                lbra    io_devinfo      ; 36   ioldev.asm
                lbra    io_devlist      ; 39
                lbra    io_propen       ; 42 (2026-12-19) printing:
                lbra    io_prclose      ; 45   iolprn.asm
                lbra    io_prpage       ; 48
                lbra    io_prtext       ; 51
                lbra    io_prgfx        ; 54
                lbra    io_prdims       ; 57
                lbra    io_none         ; 60-93 (free)
                lbra    io_none
                lbra    io_none
                lbra    io_none
                lbra    io_none
                lbra    io_none
                lbra    io_none
                lbra    io_none
                lbra    io_none
                lbra    io_none
                lbra    io_none
                lbra    io_none
                lbra    dm_blit         ; 96 (2026-12-19) the Display
                lbra    dm_read         ; 99   manager's calls: iodisp.asm,
                lbra    dm_scroll       ; 102  include/displib.inc
                lbra    dm_fill         ; 105
                lbra    dm_full         ; 108 full screen (DirectDraw's
                lbra    dm_guicall      ; 111   exclusive mode), back
                lbra    dm_palette      ; 114
                lbra    dm_flip         ; 117
                lbra    dm_modes        ; 120
                lbra    dm_vsync        ; 123

;----------------------------------------------------------------------
; IO_GETMEM (from Disk Copy's and File Copy's getmem, 0.567)
;----------------------------------------------------------------------
io_getmem       sta     i_nbmax,pcr
                stb     i_vpmax,pcr
                stx     i_ex,pcr
                clr     i_vp,pcr
                clr     i_nb,pcr
                ldd     #0
                std     i_bp,pcr
                jsr     VMInfo          ; r2 = slots in all (MOOH's first)
                ldd     <r2
                beq     gm_base
                clr     i_bad,pcr
                clr     i_sum,pcr
                ldx     #sw_tab
                ldb     #4
gm_l            lda     SW_DRV,x
                bmi     gm_n
                cmpa    i_ex,pcr        ; on a drive not to be used: no
                beq     gm_bad          ;   swap file at all
                cmpa    i_ex+1,pcr
                beq     gm_bad
                ldy     #driveType
                lda     a,y
                anda    #$70            ; (a floppy, kind 0: not counted)
                beq     gm_n
                lda     SW_SLOTS,x
                adda    i_sum,pcr
                bcc     gm_s
                lda     #$FF
gm_s            sta     i_sum,pcr
                bra     gm_n
gm_bad          inc     i_bad,pcr
gm_n            leax    SW_ENT,x
                decb
                bne     gm_l
                ldb     moohN           ; the MOOH's blocks (used first)
                tst     i_bad,pcr
                bne     gm_m
                addb    i_sum,pcr
                bcc     gm_m
                ldb     #$FF
gm_m            cmpb    i_vpmax,pcr
                bls     gm_a
                ldb     i_vpmax,pcr
gm_a            tstb
                beq     gm_base
                pshs    b
                tfr     b,a
                jsr     VMAlloc
                puls    b
                bcc     gm_ok
                lsrb                    ; (refused: half as many)
                bra     gm_a
gm_ok           sta     i_h,pcr
                stb     i_vp,pcr
gm_base         jsr     mm_free_pages   ; short of what is asked: the
                subd    #MARGIN         ;   deskTop, waiting under this
                bls     gm_dt           ;   program, goes (as the loaders let
                tsta                    ;   it go; read again at the end).
                bne     gm_fr           ;   A program smaller than the room
                cmpb    i_nbmax,pcr     ;   beside it would else have none
                bhs     gm_fr           ;   for its passes
gm_dt           lda     dt_h
                cmpa    #$FF
                beq     gm_fr
                cmpa    app_h
                bne     gm_ev           ; (resident, not running: it goes)
                ldb     da_h            ; (running: only under an accessory)
                incb
                beq     gm_fr
                inc     da_evdt
gm_ev           jsr     dt_evict
gm_fr           ldx     #ui_desc        ; the UI Library in first, if it is
                lda     ,x              ;   not (loading this library beside
                inca                    ;   the deskTop may have pushed it
                bne     gm_ui           ;   out): the program's progress bar
                stx     mdl_d           ;   needs it, and after this there
                jsr     md_load         ;   is no room for it
gm_ui           jsr     mm_free_pages   ; base memory: what is free, less
                subd    #MARGIN         ;   the margin, the most asked at
                bls     gm_nob          ;   most
                tsta
                bne     gm_mx
                cmpb    i_nbmax,pcr
                bls     gm_t
gm_mx           ldb     i_nbmax,pcr
gm_t            tstb
                beq     gm_nob
                pshs    b
                jsr     mm_alloc
                puls    b
                bcc     gm_g
                decb
                bne     gm_t
gm_nob          clrb
                tst     i_vp,pcr
                bne     gm_set
                ldd     #0
                orcc    #1
                rts
gm_g            stx     i_bp,pcr
gm_set          stb     i_nb,pcr
                lda     i_vp,pcr        ; base + 32 x the VM pages
                ldb     #32
                mul
                addb    i_nb,pcr
                adca    #0
                andcc   #$FE
                rts

;----------------------------------------------------------------------
; IO_FREEMEM
;----------------------------------------------------------------------
io_freemem      pshs    d,x
                ldx     i_bp,pcr
                beq     fm_1
                ldb     i_nb,pcr
                jsr     mm_rel
                ldd     #0
                std     i_bp,pcr
                clr     i_nb,pcr
fm_1            tst     i_vp,pcr
                beq     fm_x
                lda     i_h,pcr
                jsr     VMFree
                clr     i_vp,pcr
fm_x            puls    d,x,pc

;----------------------------------------------------------------------
; IO_RDSEC: D = a slot, Y = a sector
;----------------------------------------------------------------------
io_rdsec        std     i_slot,pcr
                pshs    y
                bsr     bufptr
                pshs    cc
                ldd     1,s
                jsr     ReadLSN
                bcs     rd_e
                puls    cc
                bcc     rd_ok
                ldd     i_slot,pcr      ; past base memory: to the stream
                bsr     vmpos
                jsr     VWrite
                bcc     rd_ok
                leas    2,s
                ldx     #0              ; (no room: the pass ends here)
                orcc    #1
                rts
rd_ok           leas    2,s
                andcc   #$FE
                rts
rd_e            leas    3,s
                orcc    #1
                rts

;----------------------------------------------------------------------
; IO_WRSEC: D = a slot, Y = a sector
;----------------------------------------------------------------------
io_wrsec        std     i_slot,pcr
                pshs    y
                bsr     bufptr
                bcc     wr_w
                ldd     i_slot,pcr      ; from the stream
                bsr     vmpos
                jsr     VRead
                bcs     wr_e
                leax    mod_end,pcr
wr_w            puls    d
                jmp     WriteLSN
wr_e            leas    2,s
                orcc    #1
                rts

;----------------------------------------------------------------------
; IO_OPEN: A = a drive
;----------------------------------------------------------------------
io_open         jsr     SetDevice
                jmp     OpenDisk

; D = a slot: X = its place in base memory, carry clear; or carry set,
; X = the sector buffer (it goes through the stream)
bufptr          tsta
                bne     bp_vm
                cmpb    i_nb,pcr
                bhs     bp_vm
                tfr     b,a
                clrb
                addd    i_bp,pcr
                tfr     d,x
                andcc   #$FE
                rts
bp_vm           leax    mod_end,pcr
                orcc    #1
                rts

; D = a slot past base memory: stream v0 at its place, r0/r1 = the sector
; buffer, 256; X = #v0 for VRead / VWrite
vmpos           subb    i_nb,pcr
                sbca    #0
                std     <v0P            ; (the position: a 256-byte multiple)
                clr     <v0P+2
                lda     i_h,pcr
                sta     <v0H
                leax    mod_end,pcr
                stx     <r0
                ldd     #256
                std     <r1
                ldx     #v0
                rts

i_bp            fdb     0               ; base memory: where, pages
i_nb            fcb     0
i_vp            fcb     0               ; VM: pages, the handle
i_h             fcb     0
i_nbmax         fcb     0
i_vpmax         fcb     0
i_ex            fdb     $FFFF           ; drives whose swap is not used
i_bad           fcb     0
i_sum           fcb     0
i_slot          fdb     0

                include "iolreg.asm"
                include "ioldev.asm"    ; (0.722)
                include "iolprn.asm"    ; (2026-12-19) printing
                include "iodisp.asm"    ; (2026-12-19) the Display manager's
; a number with no routine: carry set
io_none         orcc    #1
                rts

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
