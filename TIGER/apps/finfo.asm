; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; finfo.asm - File Info (file > info on the deskTop; 2026-11-01). A desk accessory kept as a SYSTEM
; file; the deskTop leaves the file's name in utilName. Shows the GEOS
; kind and class and, from the file's RBF descriptor, its size, the dates
; it was made and last changed, its owner (0: TIGER is one user) and its
; attributes as OS-9's dir shows them (d s e w r e w r: directory,
; shareable, public execute/write/read, owner execute/write/read).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"

FD_OWN          equ     $01
FD_DAT          equ     $03             ; modified: Y M D h m (Y since 1900)
FD_SIZ          equ     $09
FD_CRE          equ     $0D             ; made: Y M D

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     256             ; the descriptor
mod_name        fcs     "File Info"

; its window (0.539): it draws nothing outside its dialog box, which keeps
; what is under it itself (119 rows and the shadow fit the 3K area). So the
; window it gives ("TW": bottom and top rows, left and right x) is the
; screen's last row's first byte, the desk pattern: TIGER keeps only that,
; the box's push fits, and the deskTop is put back, not redrawn
                fcc     "TW"
                fcb     191,191
                fdb     0,7
da_start        ldx     #utilName       ; (an absolute address: a register)
                stx     <a2
                lda     utilDrive
                jsr     SetDevice
                jsr     OpenDisk
                lbcs    fi_err
                ldx     #utilName
                stx     <r6
                jsr     FindFile
                lbcs    fi_err
                lda     dirEntryBuf+OFF_CFILE_TYPE ; an RS-DOS file: no
                cmpa    #$83            ;   descriptor
                lbeq    fi_rs
                lda     <r1L            ; its descriptor: (r1L - 1) * 256 + r1H
                deca                    ;   (r1H is the word's first byte)
                ldb     <r1H
                leax    mod_end,pcr
                jsr     ReadLSN
                lbcs    fi_err

                leax    l_kind,pcr      ; the kind
                leay    s_kind,pcr
                lbsr    cat
                lda     dirEntryBuf+OFF_GFILE_TYPE
                leay    s_folder,pcr
                cmpa    #FOLDER
                beq     fk_s
                leay    s_os9,pcr
                tsta
                bne     fk_g
                ldb     dirEntryBuf+OFF_CFILE_TYPE ; $82: an OS-9 module
                cmpb    #$82
                bne     fk_s
                leay    s_os9m,pcr
                bra     fk_s
fk_g
                leay    s_appl,pcr
                cmpa    #APPLICATION
                beq     fk_s
                leay    s_da,pcr
                cmpa    #DESK_ACC
                beq     fk_s
                leay    s_sys,pcr
                cmpa    #SYSTEM
                beq     fk_s
                leay    s_auto,pcr
                cmpa    #AUTO_EXEC
                beq     fk_s
                leay    s_font,pcr
                cmpa    #FONT
                beq     fk_s
                leay    s_doc,pcr
fk_s            lbsr    cat

                clr     l_cls,pcr       ; the class, from the GEOS header
                lda     dirEntryBuf+OFF_GFILE_TYPE
                beq     fc_x
                cmpa    #FOLDER
                beq     fc_x
                ldd     #dirEntryBuf
                std     <r9
                jsr     GetFHdrInfo
                bcs     fc_x
                leax    l_cls,pcr
                leay    s_cls,pcr
                lbsr    cat
                ldy     #fileHeader+O_GHCLASS
                ldb     #19
fc_c            lda     ,y+
                beq     fc_e
                cmpa    #' '
                blo     fc_e
                sta     ,x+
                decb
                bne     fc_c
fc_e            clr     ,x
fc_x
                leax    l_size,pcr      ; the size, as every file's: K, MB,
                leay    s_size,pcr      ;   GB (2026-11-02)
                lbsr    cat
                leau    mod_end+FD_SIZ,pcr
                lbsr    size
fs_x
                leax    l_made,pcr      ; the dates
                leay    s_made,pcr
                lbsr    cat
                leay    mod_end+FD_CRE,pcr
                lbsr    date
                leax    l_chg,pcr
                leay    s_chg,pcr
                lbsr    cat
                leay    mod_end+FD_DAT,pcr
                lbsr    date
                tst     -3,y            ; (no date: nothing to time)
                beq     fd_x
                lda     #' '
                sta     ,x+
                lda     ,y+             ; hh:mm
                lbsr    dec2
                lda     #':
                sta     ,x+
                lda     ,y
                lbsr    dec2
                clr     ,x
fd_x
                leax    l_own,pcr       ; the owner and the attributes
                leay    s_own,pcr
                lbsr    cat
                ldd     mod_end+FD_OWN,pcr
                lbsr    decw
                leay    s_attr,pcr
                lbsr    cat
                lda     mod_end,pcr     ; FD.ATT
                leay    s_bits,pcr
                ldb     #8
fa_l            lsla
                pshs    a
                lda     ,y+
                bcs     fa_s
                lda     #'-
fa_s            sta     ,x+
                puls    a
                decb
                bne     fa_l
                clr     ,x

fi_show         leax    dlg_info,pcr
                stx     <r0
                jsr     DoDlgBox
fi_x            jmp     RstrAppl

; an RS-DOS file: its type, binary or ASCII, its size; RS-DOS keeps no
; dates and no owner
fi_rs           leax    l_kind,pcr
                leay    s_kind,pcr
                lbsr    cat
                lda     dirEntryBuf+OFF_GSTRUC_TYPE
                anda    #3
                leay    s_rst,pcr       ; the four names, zero-terminated
fr_t            deca
                bmi     fr_n
fr_s            tst     ,y+
                bne     fr_s
                bra     fr_t
fr_n            lbsr    cat
                leax    l_cls,pcr       ; "Form: ASCII" or "binary"
                leay    s_form,pcr
                lbsr    cat
                leay    s_bin,pcr
                tst     dirEntryBuf+OFF_GSTRUC_TYPE
                bpl     fr_f
                leay    s_asc,pcr
fr_f            lbsr    cat
                leax    l_size,pcr      ; the size, in sectors
                leay    s_size,pcr
                lbsr    cat
                ldd     dirEntryBuf+OFF_SIZE ; sectors x 256
                clr     sz_v,pcr
                std     sz_v+1,pcr
                clr     sz_v+3,pcr
                leau    sz_v,pcr
                lbsr    size
                leax    l_made,pcr
                leay    s_nodat,pcr
                lbsr    cat
                clr     l_chg,pcr
                leax    l_own,pcr
                leay    s_rsfs,pcr
                lbsr    cat
                lbra    fi_show
fi_err          tfr     x,d             ; the error number too
                leax    l_kind,pcr
                leay    s_errn,pcr
                pshs    d
                lbsr    cat
                puls    d
                lbsr    decw
                leax    dlg_err,pcr
                stx     <r0
                jsr     DoDlgBox
                lbra    fi_x

; U = a size in bytes (4 bytes, high first) -> at X: under 10 of a unit
; with one decimal ("8.8K"), else whole ("153K"), in K, MB or GB, rounded
; up; X left at its zero
size            ldd     ,u
                std     sz_v,pcr
                ldd     2,u
                std     sz_v+2,pcr
                leay    s_units,pcr
sz_u            ldd     sz_v,pcr        ; under 10 of this unit (10240)?
                bne     sz_n
                ldd     sz_v+2,pcr
                cmpd    #10240
                bhs     sz_n
                lsra                    ; tenths: (v / 4) x 10 / 256, up
                rorb
                lsra
                rorb
                pshs    d
                lslb
                rola
                lslb
                rola
                addd    ,s++            ; x 5
                lslb
                rola                    ; x 10
                addd    #255
                tfr     a,b
                clra
                pshs    y
                ldy     #0              ; / 10
sz_d            cmpd    #10
                blo     sz_e
                subd    #10
                leay    1,y
                bra     sz_d
sz_e            pshs    b
                tfr     y,d
                lbsr    decw
                lda     #'.
                sta     ,x+
                puls    a
                adda    #'0
                sta     ,x+
                clr     ,x
                puls    y
                lbra    cat
sz_n            lda     sz_v,pcr        ; under 1024 of this unit (2^20)?
                bne     sz_up
                lda     sz_v+1,pcr
                cmpa    #$10
                bhs     sz_up
                ldd     sz_v+2,pcr      ; whole: (v + 1023) / 1024
                addd    #1023
                tfr     a,b             ; (LDA and TFR keep the carry)
                lda     sz_v+1,pcr
                adca    #0
                lsra
                rorb
                lsra
                rorb
                lbsr    decw
                lbra    cat
sz_up           ldd     sz_v+1,pcr      ; the next unit: v / 1024
                std     sz_v+2,pcr
                lda     sz_v,pcr
                sta     sz_v+1,pcr
                clr     sz_v,pcr
                ldb     #2
sz_s            lsr     sz_v+1,pcr
                ror     sz_v+2,pcr
                ror     sz_v+3,pcr
                decb
                bne     sz_s
sz_nx           tst     ,y+             ; Y to the next unit's name
                bne     sz_nx
                tst     ,y
                lbne    sz_u
                leay    -3,y            ; (past GB: GB)
                bra     sz_n
s_units         fcn     "K"
                fcn     "MB"
                fcn     "GB"
                fcb     0
sz_v            zmb     4

; Y = Y M D (Y since 1900) -> "MM/DD/YY" at X ("unknown" if none); Y past
; the day
date            tst     ,y
                bne     dt_1
                leay    3,y
                pshs    y
                leay    s_unk,pcr
                lbsr    cat
                puls    y,pc
dt_1            lda     1,y             ; month
                bsr     dec2
                lda     #'/
                sta     ,x+
                lda     2,y             ; day
                bsr     dec2
                lda     #'/
                sta     ,x+
                lda     ,y              ; year: the last two digits
dt_y            cmpa    #100
                blo     dt_2
                suba    #100
                bra     dt_y
dt_2            bsr     dec2
                clr     ,x
                leay    3,y
                rts

; A = 0..99 as two digits at X
dec2            pshs    b
                ldb     #'0-1
d2_l            incb
                suba    #10
                bhs     d2_l
                adda    #10+'0
                stb     ,x+
                sta     ,x+
                puls    b,pc

; Y = a string: onto X, X left at its zero
cat             lda     ,y+
                sta     ,x+
                bne     cat
                leax    -1,x
                rts

; D = 0..65535 in decimal at X (no leading zeros), X left at its zero
decw            pshs    d,y
                clr     ,-s             ; a digit written yet
                leay    dw_tab,pcr
dw_n            clr     ,-s             ; 0 digit, 1 written, 2-3 value
                ldd     2,s
dw_s            cmpd    ,y
                blo     dw_d
                subd    ,y
                inc     ,s
                bra     dw_s
dw_d            std     2,s
                puls    a
                tsta
                bne     dw_p
                tst     ,s
                bne     dw_p
                ldd     ,y
                cmpd    #1
                bne     dw_q
                clra
dw_p            adda    #'0
                sta     ,x+
                sta     ,s
dw_q            ldd     ,y++
                cmpd    #1
                bne     dw_n
                clr     ,x
                leas    3,s
                puls    y,pc
dw_tab          fdb     10000,1000,100,10,1

dlg_info        fcb     1               ; shadow; the box follows (0.539:
                fcb     36,154          ;   its name in the title bar, the
                fdb     32,223          ;   lines 12 apart, OK 10 below them,
                fcb     DBVARSTR,12,10  ;   the box 6 below OK: 119 rows and
                fcb     a2              ;   the shadow fit the 3K save-under
                fcb     DBTXTSTR,12,26  ;   area, so the deskTop is put back,
                fdb     l_kind          ;   not redrawn, on a stock CoCo 2)
                fcb     DBTXTSTR,12,38
                fdb     l_cls
                fcb     DBTXTSTR,12,50
                fdb     l_size
                fcb     DBTXTSTR,12,62
                fdb     l_made
                fcb     DBTXTSTR,12,74
                fdb     l_chg
                fcb     DBTXTSTR,12,86
                fdb     l_own
                fcb     OK,16,96
                fcb     0
dlg_err         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_err1
                fcb     DBVARSTR,16,38
                fcb     a2
                fcb     DBTXTSTR,16,52
                fdb     l_kind
                fcb     OK,16,70
                fcb     0

s_kind          fcn     "Kind: "
s_folder        fcn     "folder"
s_os9           fcn     "OS-9 file"
s_os9m          fcn     "OS-9 module"
s_appl          fcn     "application"
s_da            fcn     "desk accessory"
s_sys           fcn     "system file"
s_auto          fcn     "starts by itself"
s_font          fcn     "font"
s_doc           fcn     "document"
s_cls           fcn     "Class: "
s_size          fcn     "Size: "
s_made          fcn     "Made: "
s_chg           fcn     "Changed: "
s_unk           fcn     "unknown"
s_own           fcn     "Owner: "
s_attr          fcn     "   Attributes: "
s_bits          fcc     "dsewrewr"
s_rst           fcn     "RS-DOS BASIC program"
                fcn     "RS-DOS data"
                fcn     "RS-DOS machine language"
                fcn     "RS-DOS text"
s_form          fcn     "Form: "
s_bin           fcn     "binary"
s_asc           fcn     "ASCII"
s_nodat         fcn     "Date/Timestamp not available"
s_rsfs          fcn     "On an RS-DOS disk (read only)"
s_err1          fcn     "This could not be read:"
s_errn          fcn     "error "

l_kind          zmb     32
l_cls           zmb     28
l_size          zmb     20
l_made          zmb     32
l_chg           zmb     28
l_own           zmb     36

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
