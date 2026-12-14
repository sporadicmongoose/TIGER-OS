; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; rsdos.asm - "RS-DOS Disk" (TIGER 0.678; 2026-11-21; "OS-9 do not have a RS-DOS driver
; at all so it fits").
;
; The Kernal reads TIGER (RBF) disks only: OpenDisk refuses any other,
; leaving the drive set up for RS-DOS's geometry (35 tracks of 18 sectors,
; one side; rs_fs set: kernal/rbf.asm). This desk accessory reads an
; RS-DOS disk with ReadLSN alone: its allocation table (track 17, sector
; 2) and directory (sectors 3-11), the files listed, the one selected
; described (its type, ASCII or not, its size from its granules' chain).
; Read only, as RS-DOS support always was. Started by Disk Utilities, or
; by the deskTop when an RS-DOS disk is put in a drive it opens (utilCmd
; bit 7: that drive; else the deskTop's, utilDrive). A click on the drive
; letter reads the next drive.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"
                include "aksyms.inc"
                include "devtab.inc"    ; (0.740) sname.inc

RS_FATLSN       equ     17*18+1         ; track 17, sector 2
RS_DIRLSN       equ     17*18+2         ; track 17, sectors 3-11
RS_GRANS        equ     68
NE              equ     72              ; directory entries at most
ESZ             equ     13              ; a list entry: "NAME.EXT", 0
BX0             equ     32              ; the box
BX1             equ     223
BY0             equ     28
BY1             equ     140
LX              equ     BX0+6           ; the list
LY              equ     BY0+30
LROWS           equ     5
LRH             equ     12
; the module's memory (M_MEM, after mod_end)
O_LIST          equ     0               ; NE entries of ESZ
O_INFO          equ     O_LIST+NE*ESZ   ; NE x 4: type, ASCII, sectors (2)
O_FAT           equ     O_INFO+NE*4     ; the allocation table
O_SEC           equ     O_FAT+RS_GRANS  ; a sector
O_END           equ     O_SEC+256

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     O_END
mod_name        fcs     "RS-DOS Disk"

; "TW": the window (rows, x), for tools/svcheck.py
                fcc     "TW"
                fcb     BY1+8,BY0
                fdb     BX0,BX1+8

da_start        lda     curDrive        ; (put back at the end)
                sta     odrv,pcr
                lda     utilCmd         ; the drive: the deskTop's offer's, or
                bpl     ds_u            ;   the deskTop's own
                anda    #3
                bra     ds_d
ds_u            lda     utilDrive
ds_d            sta     drv,pcr
                clr     utilCmd
                lbsr    rd_disk
                leax    dlg_rs,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     odrv,pcr        ; the drive it was, opened again
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                jmp     RstrAppl

;----------------------------------------------------------------------
; rd_disk: drive drv read: nfile entries, msg (0: none) for the status
;----------------------------------------------------------------------
rd_disk         clr     nfile,pcr
                clr     ui_lst+UL_CNT,pcr
                clr     ui_lst+UL_TOP,pcr
                lda     #$FF
                sta     ui_lst+UL_SEL,pcr
                lda     drv,pcr         ; "FD0:   (click ...)" (0.740: the
                leax    s_drv,pcr       ;   device's name)
                leay    s_nul,pcr
                leau    s_drvc,pcr
                lbsr    sn_msg
                lda     drv,pcr
                cmpa    numDrives
                lbhs    rd_none
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk        ; a TIGER disk opens; RS-DOS is refused
                lbcc    rd_tiger        ;   with the drive set up for it
                tst     rs_fs
                lbeq    rd_bad
                ldd     #RS_FATLSN      ; the allocation table, checked
                lbsr    rd_sec
                lbcs    rd_bad
                leax    mod_end+O_SEC,pcr
                leay    mod_end+O_FAT,pcr
                ldb     #RS_GRANS
rdf_l           lda     ,x+
                sta     ,y+
                cmpa    #$FF            ; free
                beq     rdf_n
                cmpa    #RS_GRANS       ; the next granule
                blo     rdf_n
                cmpa    #$C0            ; the last: $C0-$C9
                blo     rd_notrs
                cmpa    #$C9
                bhi     rd_notrs
rdf_n           decb
                bne     rdf_l
                clr     dsec,pcr        ; the directory's 9 sectors
rd_dl           ldb     dsec,pcr
                clra
                addd    #RS_DIRLSN
                lbsr    rd_sec
                lbcs    rd_bad
                leax    mod_end+O_SEC,pcr
rd_el           lda     ,x
                cmpa    #$FF            ; the end
                beq     rd_end
                tsta                    ; deleted
                beq     rd_en
                lbsr    rd_ent
rd_en           leax    32,x            ; (the sector's end: X kept)
                leay    mod_end+O_SEC+256,pcr
                pshs    y
                cmpx    ,s++
                blo     rd_el
                inc     dsec,pcr
                lda     dsec,pcr
                cmpa    #9
                blo     rd_dl
rd_end          lda     nfile,pcr
                sta     ui_lst+UL_CNT,pcr
                leax    s_none,pcr      ; "No files"
                tsta
                beq     rd_m
                leax    s_pick,pcr      ; "Click a file ..."
                bra     rd_m
rd_none         leax    s_nodrv,pcr
                bra     rd_m
rd_tiger        leax    s_tiger,pcr
                bra     rd_m
rd_notrs        leax    s_notrs,pcr
                bra     rd_m
rd_bad          leax    s_bad,pcr
rd_m            stx     msg,pcr
                rts

; D = an LSN: into O_SEC
rd_sec          leax    mod_end+O_SEC,pcr
                jmp     ReadLSN

; X = a directory entry: into the list (name), the info (type, sectors)
rd_ent          pshs    x
                lda     nfile,pcr
                cmpa    #NE
                lbhs    re_x
                ldb     #ESZ
                mul
                leay    mod_end+O_LIST,pcr
                leay    d,y
                ldb     #8              ; "NAME.EXT", spaces trimmed
                lbsr    rs_cp
                lda     8,x
                cmpa    #' '
                beq     re_t
                lda     #'.
                sta     ,y+
                leax    8,x
                ldb     #3
                lbsr    rs_cp
re_t            clr     ,y
                ldx     ,s
                ldb     nfile,pcr       ; the info: 4 bytes an entry
                clra
                lslb
                rola
                lslb
                rola
                leay    mod_end+O_INFO,pcr
                leay    d,y
                lda     11,x            ; the type (0-3), ASCII ($FF or 0)
                anda    #3
                sta     ,y
                lda     12,x
                sta     1,y
                ldb     13,x            ; the size: its granules' chain
                pshs    y
                ldy     #0
                lda     #RS_GRANS       ; (a damaged chain ends anyway)
                sta     gcnt,pcr
rz_l            cmpb    #RS_GRANS
                bhs     rz_x
                leax    mod_end+O_FAT,pcr
                lda     b,x
                cmpa    #$C0
                bhs     rz_last
                cmpa    #RS_GRANS
                bhs     rz_x
                leay    9,y
                tfr     a,b
                dec     gcnt,pcr
                bne     rz_l
                bra     rz_x
rz_last         anda    #$1F
                leay    a,y
rz_x            tfr     y,d
                puls    y
                std     2,y
                inc     nfile,pcr
re_x            puls    x,pc

; B characters from X to Y, trailing spaces dropped; X kept
rs_cp           pshs    x
                pshs    y
rcp_l           lda     ,x+
                sta     ,y+
                decb
                bne     rcp_l
rcp_t           cmpy    ,s
                bls     rcp_x
                lda     -1,y
                cmpa    #' '
                bne     rcp_x
                leay    -1,y
                bra     rcp_t
rcp_x           leas    2,s
                puls    x,pc

;----------------------------------------------------------------------
; the box
;----------------------------------------------------------------------
dlg_rs          fcb     1               ; shadow
                fcb     BY0,BY1
                fdb     BX0,BX1
                fcb     DB_USR_ROUTINE
                fdb     rs_draw
                fcb     DBOPVEC
                fdb     rs_click
                fcb     0

rs_draw         ldd     #BY1*256+BY0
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
                lda     nfile,pcr
                sta     ui_lst+UL_CNT,pcr
                clr     ui_lst+UL_FLG,pcr
rs_redraw       lda     #0              ; the drive line: clear, then text
                jsr     SetPattern
                ldd     #(BY0+26)*256+BY0+14 ; (r2H the bottom, r2L the top)
                std     <r2
                ldd     #BX0+2
                std     <r3
                ldd     #BX1-2
                std     <r4
                jsr     Rectangle
                leax    s_drv,pcr       ; "Drive A" (the letter: click it)
                stx     <r0
                ldd     #BX0+6
                std     <r11
                lda     #BY0+23
                sta     <r1H
                jsr     PutString
                UIL     UI_LIST
                lbra    rs_info

; the line under the list: the message, or the selected file's type/size
rs_info         lda     #0
                jsr     SetPattern
                ldd     #(BY1-2)*256+LY+LROWS*LRH+4
                std     <r2
                ldd     #BX0+2
                std     <r3
                ldd     #BX1-2
                std     <r4
                jsr     Rectangle
                lda     ui_lst+UL_SEL,pcr
                cmpa    nfile,pcr
                bhs     ri_msg
                tfr     a,b             ; its info
                clra
                lslb
                rola
                lslb
                rola
                leay    mod_end+O_INFO,pcr
                leay    d,y
                leau    s_line,pcr      ; "BASIC program, ASCII, 12K"
                lda     ,y
                leax    s_types,pcr
ri_t            tsta
                beq     ri_tc
                tst     ,x+
                bne     *-2
                deca
                bra     ri_t
ri_tc           lda     ,x+
                beq     ri_a
                sta     ,u+
                bra     ri_tc
ri_a            tst     1,y
                beq     ri_s
                leax    s_ascii,pcr
ri_ac           lda     ,x+
                beq     ri_s
                sta     ,u+
                bra     ri_ac
ri_s            lda     #',
                sta     ,u+
                lda     #' '
                sta     ,u+
                ldd     2,y             ; sectors -> K, rounded up
                addd    #3
                lsra
                rorb
                lsra
                rorb
                lbsr    dec3
                lda     #'K
                sta     ,u+
                clr     ,u
                leax    s_line,pcr
                bra     ri_put
ri_msg          ldx     msg,pcr
ri_put          stx     <r0
                ldd     #BX0+6
                std     <r11
                lda     #BY1-5
                sta     <r1H
                jmp     PutString

; D (under 1000) as digits at U, no leading zeros
dec3            pshs    y
                clr     dchr,pcr        ; (a digit written yet)
                leay    d_pow,pcr
d3_p            clr     dtmp,pcr
d3_s            subd    ,y              ; this power's digit
                bcs     d3_d
                inc     dtmp,pcr
                bra     d3_s
d3_d            addd    ,y++
                pshs    a
                lda     dtmp,pcr
                bne     d3_w
                tst     dchr,pcr        ; a leading zero: not shown, but the
                bne     d3_w            ;   ones always
                pshs    y
                leay    d_pow+6,pcr
                cmpy    ,s
                puls    y               ; (PULS keeps the flags)
                bne     d3_n
d3_w            adda    #'0
                sta     ,u+
                inc     dchr,pcr
d3_n            puls    a
                pshs    y
                leay    d_pow+6,pcr
                cmpy    ,s
                puls    y
                bne     d3_p
                puls    y,pc
d_pow           fdb     100,10,1

; a click: the close box ends it; the drive letter reads the next drive;
; the list selects
rs_click        tst     <mouseData
                bmi     rc_rel
                UI      UI_INCLOSE
                bcc     rc_1
                lda     #CANCEL
                sta     sysDBData
                jmp     RstrFrmDialogue
rc_1            lda     <mouseYPos      ; the drive line
                cmpa    #BY0+14
                blo     rc_x
                cmpa    #BY0+26
                bhi     rc_l
                lda     drv,pcr         ; the next drive
                inca
                cmpa    numDrives
                blo     rc_d
                clra
rc_d            sta     drv,pcr
                lbsr    rd_disk
                lbra    rs_redraw
rc_l            UIL     UI_LHIT
                cmpa    #1
                bne     rc_x
                tfr     b,a
                UIL     UI_LSEL
                lbra    rs_info
rc_rel          tst     ui_lst+UL_FLG,pcr ; (a release: the thumb let go)
                bpl     rc_x
                UIL     UI_LHIT
rc_x            rts

s_title         fcn     "RS-DOS Disk"
s_drv           zmb     40              ; (0.740: built, sn_msg)
s_drvc          fcn     "   (click for another drive)"
s_nul           fcb     0
                include "sname.inc"
s_types         fcn     "BASIC program"
                fcn     "Data"
                fcn     "Machine language"
                fcn     "Text"
s_ascii         fcn     " (ASCII)"
s_none          fcn     "No files on this RS-DOS disk."
s_pick          fcn     "Click a file to see what it is."
s_nodrv         fcn     "No such drive."
s_tiger         fcn     "This is a TIGER disk: see the deskTop."
s_notrs         fcn     "This is not an RS-DOS disk."
s_bad           fcn     "The disk in this drive cannot be read."
odrv            fcb     0
drv             fcb     0
nfile           fcb     0
dsec            fcb     0
gcnt            fcb     0
dchr            fcb     0
dtmp            fcb     0
msg             fdb     0
s_line          zmb     40
ui_rec          zmb     UR_SIZE
ui_lst          zmb     UL_SIZE

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
