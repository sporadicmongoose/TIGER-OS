; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; diskcopy.asm - Disk Copy, the first of TIGER's OS utilities (
; 2026-11-01): disk > copy on the deskTop. An application (it needs the
; memory: 48 sectors at a time), kept as a SYSTEM file like the control
; panels, so it is not in the appls menu.
;
; Copies drive A onto drive B, or with one drive, drive A onto another
; disk in drive A, the disks swapped as it asks. Only the sectors the
; source's allocation map marks used are copied (so a half-empty disk
; takes half the swaps), with ReadLSN / WriteLSN (each write verified).
; The destination must already be formatted with the same size and sides.
; It gets the source's name and contents: the source is not touched.
;
; (0.567, VM compliance step 4) The sectors of a pass: base memory first,
; as many pages as the pool has free (up to 56, a margin kept), taken at
; run time; then, with a MOOH or a swap file on another drive, a VM
; handle of up to 64 pages (2048 sectors) through stream v0, a sector at
; a time (no frame needed: the stream works a 256-byte piece at a time).
; A swap file on a drive being copied is never used (its disk is swapped
; out): then only the MOOH's blocks, which the VM Manager uses first.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"
                include "iolib.inc"     ; (0.570) the pass's memory: the
                                        ;   I/O Library's

MAPO            equ     0               ; offsets in the data memory: the
L0SO            equ     MAPO+512        ;   source's allocation map, its LSN 0,
L0DO            equ     L0SO+256        ;   the destination's, a sector on
DATSZ           equ     L0DO+256
NBMAX           equ     56              ; base memory: pages at most
VPMAX           equ     64              ; VM pages at most (VMAlloc's limit)

DD_TOT          equ     $00             ; LSN 0 (OS-9 RBF)
DD_MAP          equ     $04
DD_FMT          equ     $10
DD_NAM          equ     $1F

BX0             equ     40              ; the status box
BX1             equ     215
BY0             equ     70
BY1             equ     121

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     DATSZ
mod_name        fcs     "Disk Copy"

;----------------------------------------------------------------------
app_start       clr     c_dst,pcr       ; drive A onto drive B, or onto
                lda     numDrives       ;   drive A again with one drive
                cmpa    #2
                blo     as_1
                inc     c_dst,pcr
as_1            lbsr    scr_draw
                leax    dlg_ask2,pcr    ; go ahead?
                tst     c_dst,pcr
                bne     as_2
                leax    dlg_ask1,pcr
as_2            lbsr    dlg
                cmpa    #OK
                lbne    quit
                tst     c_dst,pcr       ; one drive: the source in it
                bne     as_3
                leax    dlg_src,pcr
                lbsr    dlg
                cmpa    #OK
                lbne    quit

as_3            ldb     c_dst,pcr       ; (0.570) the memory for a pass, the
                clra                    ;   I/O Library's: no swap file on
                tfr     d,x             ;   drive A or the destination
                lda     #NBMAX
                ldb     #VPMAX
                IO      IO_GETMEM
                std     c_cap,pcr
                lbcs    e_mem
                clra                    ; the source: LSN 0, the map
                lbsr    open
                lbcs    e_src
                ldd     #0
                leax    mod_end+L0SO,pcr
                lbsr    rd
                lbcs    e_src
                ldd     mod_end+L0SO+DD_TOT+1,pcr ; sectors (up to 65535)
                std     c_tot,pcr
                ldd     mod_end+L0SO+DD_MAP,pcr   ; map bytes, 1 or 2 sectors
                cmpd    #512
                lbhi    e_src
                ldd     #1
                leax    mod_end+MAPO,pcr
                lbsr    rd
                lbcs    e_src
                ldd     mod_end+L0SO+DD_MAP,pcr
                cmpd    #256
                bls     as_4
                ldd     #2
                leax    mod_end+MAPO+256,pcr
                lbsr    rd
                lbcs    e_src
as_4            leax    mod_end+L0SO+DD_NAM,pcr
                leay    c_snm,pcr
                lbsr    getname
                ldd     #0              ; the first load, before the
                std     c_next,pcr      ;   destination (one swap less)
                std     c_done,pcr
                lbsr    load
                lbcs    e_src
                lbsr    stuck
                lbcs    e_mem

                tst     c_dst,pcr       ; the destination: the same size?
                bne     as_5
                leax    dlg_dst,pcr
                lbsr    dlg
                cmpa    #OK
                lbne    quit
as_5            lda     c_dst,pcr
                lbsr    open
                lbcs    e_dst
                ldd     #0
                leax    mod_end+L0DO,pcr
                lbsr    rd
                lbcs    e_dst
                ldd     mod_end+L0DO+DD_TOT,pcr
                cmpd    mod_end+L0SO+DD_TOT,pcr
                lbne    e_size
                lda     mod_end+L0DO+DD_TOT+2,pcr
                cmpa    mod_end+L0SO+DD_TOT+2,pcr
                lbne    e_size
                lda     mod_end+L0DO+DD_FMT,pcr
                eora    mod_end+L0SO+DD_FMT,pcr
                anda    #1
                lbne    e_size
                leax    mod_end+L0DO+DD_NAM,pcr
                leay    c_dnm,pcr
                lbsr    getname
                leax    c_dnm,pcr       ; "Replace everything on <name>?"
                stx     <a2
                leax    dlg_conf,pcr
                lbsr    dlg
                cmpa    #YES
                lbne    quit

cp_lp           lbsr    save            ; the sectors in memory out
                lbcs    e_dst
                ldd     c_next,pcr      ; all done?
                cmpd    c_tot,pcr
                lbhs    finish
                tst     c_dst,pcr       ; the next ones in
                bne     cp_1
                leax    dlg_src,pcr
                lbsr    dlg
                cmpa    #OK
                lbne    quit
cp_1            clra
                lbsr    open
                lbcs    e_src
                lbsr    load
                lbcs    e_src
                lbsr    stuck
                lbcs    e_mem
                ldd     c_n,pcr
                beq     finish          ; (nothing more was in use)
                tst     c_dst,pcr
                bne     cp_2
                leax    dlg_dst,pcr
                lbsr    dlg
                cmpa    #OK
                lbne    quit
cp_2            lda     c_dst,pcr
                lbsr    open
                lbcs    e_dst
                bra     cp_lp

finish          leax    dlg_done,pcr
                lbsr    dlg
quit            IO      IO_FREEMEM      ; (0.570) the pass's memory back
                lda     c_dst,pcr       ; one drive: the system disk back in
                cmpa    sysDrv          ;   its drive before the deskTop is
                bne     q_x             ;   read (0.546: the system drive)
q_l             lda     sysDrv
                jsr     SetDevice
                jsr     OpenDisk
                bcs     q_ask
                leax    s_desk,pcr
                stx     <r6
                jsr     FindFile
                bcc     q_x
q_ask           leax    dlg_back,pcr
                lbsr    dlg
                bra     q_l
q_x             lda     sysDrv
                jsr     SetDevice
                jmp     EnterDeskTop

;----------------------------------------------------------------------
; load: from c_next on, the used sectors of the source (open), up to c_cap
; of them: c_n read, the pass starting at c_first. A sector the VM stream
; has no room for ends the pass there. Carry set: a read failed.
load            ldd     c_next,pcr
                std     c_first,pcr
                ldd     #0
                std     c_n,pcr
ld_lp           ldd     c_n,pcr
                cmpd    c_cap,pcr
                bhs     ld_x
                ldd     c_next,pcr
                cmpd    c_tot,pcr
                bhs     ld_x
                lbsr    used
                beq     ld_nx
                ldd     c_n,pcr         ; (0.570) into the pass's next slot
                ldy     c_next,pcr
                IO      IO_RDSEC
                bcc     ld_in
                cmpx    #0              ; (VM had no room: the pass ends
                beq     ld_x            ;   here)
                orcc    #1
                rts
ld_in           ldd     c_n,pcr
                addd    #1
                std     c_n,pcr
                clr     c_wr,pcr
                ldd     c_next,pcr
                lbsr    progress
ld_nx           ldd     c_next,pcr
                addd    #1
                std     c_next,pcr
                bra     ld_lp
ld_x            andcc   #$FE
ld_e            rts

; save: the c_n sectors of the pass to the destination (open), the used
; sectors from c_first on, in the order load took them
save            ldd     c_first,pcr
                std     c_sv,pcr
                ldd     #0
                std     c_i,pcr
sv_lp           ldd     c_i,pcr
                cmpd    c_n,pcr
                bhs     ld_x
sv_f            ldd     c_sv,pcr        ; the next used sector
                lbsr    used
                bne     sv_got
                ldd     c_sv,pcr
                addd    #1
                std     c_sv,pcr
                bra     sv_f
sv_got          ldd     c_sv,pcr        ; (0.570) the slot to its sector
                std     c_cur,pcr
                tfr     d,y
                ldd     c_i,pcr
                IO      IO_WRSEC
                bcs     ld_e
                ldd     c_done,pcr
                addd    #1
                std     c_done,pcr
                ldd     c_i,pcr
                addd    #1
                std     c_i,pcr
                ldd     c_sv,pcr
                addd    #1
                std     c_sv,pcr
                lda     #1
                sta     c_wr,pcr
                ldd     c_cur,pcr
                lbsr    progress
                bra     sv_lp

; stuck: carry set when a pass took nothing while used sectors are left
; (no memory for even one)
stuck           ldd     c_n,pcr
                bne     sk_ok
                ldd     c_next,pcr
                cmpd    c_tot,pcr
                bhs     sk_ok
                orcc    #1
                rts
sk_ok           andcc   #$FE
                rts

; Z clear when sector D is in use (the map: bit 7 of byte 0 = LSN 0)
used            pshs    b
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                leax    mod_end+MAPO,pcr
                leax    d,x
                puls    a
                anda    #7
                leay    bitmask,pcr
                lda     a,y
                anda    ,x
                rts

bitmask         fcb     $80,$40,$20,$10,$08,$04,$02,$01

; A = a drive: select it and read its disk's LSN 0 (OpenDisk)
open            jsr     SetDevice
                jmp     OpenDisk
; D = a sector, X = a buffer
rd              jmp     ReadLSN

; X = an OS-9 name (bit 7 on its last character), Y = 33 bytes: copied,
; zero-terminated
getname         ldb     #32
gn_l            lda     ,x+
                beq     gn_x
                pshs    a
                anda    #$7F
                sta     ,y+
                puls    a
                tsta
                bmi     gn_x
                decb
                bne     gn_l
gn_x            clr     ,y
                rts

; X = a dialog table: A = how it was closed
dlg             stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                rts

; errors: say which, and back to the deskTop
e_src           leax    s_esrc,pcr
                bra     e_any
e_dst           leax    s_edst,pcr
                bra     e_any
e_size          leax    s_esize,pcr
                bra     e_any
e_mem           leax    s_emem,pcr
e_any           stx     <a2
                leax    dlg_err,pcr
                lbsr    dlg
                lbra    quit

;----------------------------------------------------------------------
; the screen: the desk grey, a box saying what is going on, and a bar
; filled in as sectors are read (first half) and written (second half)
scr_draw        lda     #2
                jsr     SetPattern
                clr     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                leax    s_title,pcr     ; the box (0.536: the UI Library's
                ldy     #0              ;   progress box)
                UI      UI_PBOX
                rts

; the bar: D = the sector just read (grey) or written (c_wr: black), by
; its place on the disk
progress        tfr     d,x             ; (0.536: the UI Library's bar)
                ldy     c_tot,pcr
                lda     #9              ; read: a grey fill
                tst     c_wr,pcr
                beq     pg_1
                lda     #1
pg_1            UI      UI_PBAR
                rts

;----------------------------------------------------------------------
; dialogs (offsets: the Kernal adds the module's base)
dlg_ask2        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_ask2a
                fcb     DBTXTSTR,16,32
                fdb     s_ask2b
                fcb     DBTXTSTR,16,44
                fdb     s_ask2c
                fcb     OK,1,72
                fcb     CANCEL,17,72
                fcb     0
dlg_ask1        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_ask1a
                fcb     DBTXTSTR,16,32
                fdb     s_ask1b
                fcb     DBTXTSTR,16,44
                fdb     s_ask1c
                fcb     OK,1,72
                fcb     CANCEL,17,72
                fcb     0
dlg_src         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_src1
                fcb     DBTXTSTR,16,36
                fdb     s_src2
                fcb     OK,1,72
                fcb     CANCEL,17,72
                fcb     0
dlg_dst         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_dst1
                fcb     DBTXTSTR,16,36
                fdb     s_dst2
                fcb     OK,1,72
                fcb     CANCEL,17,72
                fcb     0
dlg_conf        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_conf
                fcb     DBVARSTR,16,38
                fcb     a2
                fcb     DBTXTSTR,16,52
                fdb     s_conf2
                fcb     YES,1,72
                fcb     NO,17,72
                fcb     0
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_err
                fcb     DBVARSTR,16,38
                fcb     a2
                fcb     OK,17,72
                fcb     0
dlg_back        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_back1
                fcb     DBTXTSTR,16,38
                fdb     s_src2
                fcb     OK,17,72
                fcb     0
dlg_done        fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,30
                fdb     s_done
                fcb     OK,17,72
                fcb     0

s_title         fcn     "Disk Copy"
s_ask2a         fcn     "Copy the disk in FD0:"
s_ask2b         fcn     "onto the disk in FD1:"
s_ask2c         fcn     "Everything on it will be replaced."
s_ask1a         fcn     "Copy one disk onto another"
s_ask1b         fcn     "using FD0:, swapping the"
s_ask1c         fcn     "disks when asked."
s_src1          fcn     "Put the disk to copy FROM"
s_src2          fcn     "in FD0:"
s_dst1          fcn     "Put the disk to copy ONTO"
s_dst2          fcn     "in FD0:"
s_conf          fcn     "Replace everything on"
s_conf2         fcn     "with a copy?"
s_err           fcn     "The copy stopped:"
s_esrc          fcn     "the source could not be read."
s_edst          fcn     "the copy could not be written."
s_esize         fcn     "the disks are not the same size."
s_emem          fcn     "there is not enough memory."
s_done          fcn     "The copy is done."
s_back1         fcn     "Put the TIGER system disk"
s_desk          fcn     "DESK TOP"

c_dst           fcb     0               ; the destination drive (0, 1)
c_tot           fdb     0               ; sectors on the disk
c_next          fdb     0               ; the next sector to look at
c_done          fdb     0               ; sectors written
c_n             fdb     0               ; sectors in memory (this pass)
c_i             fdb     0
c_first         fdb     0               ; (0.567) the pass's first sector
c_sv            fdb     0               ;   the next one save looks at
c_cap           fdb     0               ;   sectors a pass holds
c_wr            fcb     0
ui_rec          zmb     UR_SIZE         ; the UI Library's record (0.536)
c_cur           fdb     0
c_snm           zmb     33              ; the disks' names
c_dnm           zmb     33

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
