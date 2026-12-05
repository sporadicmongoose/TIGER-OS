;----------------------------------------------------------------------
; fsel.asm - the File Selector ("File Selector"): DBGETFILES in a dialog
; box, in the manner of Apple II GEOS's (the user, 2026-11-02: it knows
; folders). Loaded by the Kernal when a box with DBGETFILES is drawn, let
; go when the box closes (kernal/modstub.asm), so it costs no resident RAM.
;
;   +--+--------------------------------+
;   |A:| [folder] DISK OR FOLDER NAME   |   path line: click the drive box
;   +--+--------------------------------+     for the next drive (or the
;   | [f] Letters               |  ^  |      same disk read again); click
;   |     Notes                 |#####|      the folder for the folder
;   |     Report                |     |      above, double-click it for
;   |     ...                   |  v  |      the top folder
;   +---------------------------+-----+
;
; The list: the current folder's folders (first), then its files whose
; GEOS type is r7L ($FF: every file; NOT_GEOS: plain OS-9 and RS-DOS files,
; listed only when asked for) and, if r10 is not 0, whose class starts with
; the string at r10; up to 64. Click selects (the name into the buffer at
; r5, as GEOS), double-click opens: a folder is entered, a file ends the
; box with OPEN. Open (or OK) with a folder selected enters it. Keys: UP
; and DOWN move, RIGHT enters a folder, LEFT goes up, a letter selects the
; next name starting with it; ENTER and BREAK as the box's own keys.
; Cancel puts the drive and folder back as they were.
;
; Exports: f_init (X = x, A = y, U -> the caller's r5, r7, r10), f_open
; (carry set: done here, the box stays), f_close, f_key (carry set: used).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "uilib.inc"

W               equ     124             ; the selector's size
ROWS            equ     6
RH              equ     12              ; a row's height
LY              equ     16              ; the first row (from the top)
MAXF            equ     64
ESZ             equ     16              ; an entry: the name (16; bit 7 of
                                        ;   its first byte: a folder)
RBF_FD_SEG      equ     $10
RBF_DIR_FD      equ     $1D

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     f_exports       ; (the "entry": the export table)
                fdb     MAXF*ESZ
mod_name        fcs     "File Selector"
f_exports       fdb     f_init,f_open,f_close,f_key

;----------------------------------------------------------------------
f_init          stx     fx,pcr
                sta     fy,pcr
                ldd     ,u              ; the caller's r5, r7, r10
                std     fbuf,pcr
                lda     3,u             ; (r7L: the second byte)
                sta     ftype,pcr
                ldd     4,u
                std     fcls,pcr
                clr     moved,pcr
                lda     curDrive
                sta     odrv,pcr
                jsr     GetCurDir
                bcc     fi_d
                ldd     #0
fi_d            std     odir,pcr
                leax    f_click,pcr
                stx     otherPressVec
                ldd     fx,pcr          ; the list (0.537: the UI Library's
                std     ui_lst+UL_X,pcr ;   list box)
                lda     fy,pcr
                adda    #LY-1
                sta     ui_lst+UL_Y,pcr
                ldd     #W*256+ROWS
                std     ui_lst+UL_W,pcr
                lda     #RH
                sta     ui_lst+UL_RH,pcr
                leax    list,pcr
                stx     ui_lst+UL_TAB,pcr
                ldd     #ESZ*256
                std     ui_lst+UL_ESZ,pcr
                lda     #1
                sta     ui_lst+UL_FLG,pcr
                lbsr    f_frame
                lbsr    f_where
                lbsr    f_read
                lbsr    f_all
                andcc   #$FE
                rts

; Open or OK: a folder selected: into it
f_open          lbsr    f_cur
                bcs     fo_no
                tst     ,x
                bpl     fo_no
                lbsr    f_enter
                orcc    #1
                rts
fo_no           andcc   #$FE
                rts

; the box closes: Cancel puts the drive and folder back
f_close         lda     sysDBData
                cmpa    #CANCEL
                bne     fc_x
                tst     moved,pcr
                beq     fc_x
                lda     odrv,pcr
                cmpa    curDrive
                beq     fc_d
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
                bcs     fc_x
fc_d            ldd     odir,pcr
                beq     fc_x
                jsr     SetCurDir
fc_x            andcc   #$FE
                rts

;----------------------------------------------------------------------
; keys
f_key           lda     keyData
                anda    #$7F
                cmpa    #KEY_UP
                bne     fk_dn
                lda     ui_lst+UL_SEL,pcr
                beq     fk_y
                bpl     fk_u
                lda     #1
fk_u            deca
                bra     fk_sel
fk_dn           cmpa    #KEY_DOWN
                bne     fk_r
                lda     ui_lst+UL_SEL,pcr
                inca                    ; (none: $FF+1 = the first)
                cmpa    ui_lst+UL_CNT,pcr
                bhs     fk_y
fk_sel          cmpa    ui_lst+UL_CNT,pcr
                bhs     fk_y
                lbsr    f_pick
fk_y            orcc    #1
                rts
fk_r            cmpa    #KEY_RIGHT
                bne     fk_l
                bsr     f_open
                bra     fk_y
fk_l            cmpa    #KEY_LEFT
                bne     fk_a
                lbsr    f_up
                bra     fk_y
fk_a            cmpa    #'0             ; a letter or digit: the next name
                blo     fk_n            ;   starting with it
                cmpa    #'z
                bhi     fk_n
                bsr     f_upc
                sta     ch,pcr
                lda     ui_lst+UL_CNT,pcr
                beq     fk_y
                sta     cnt2,pcr        ; (tries)
                lda     ui_lst+UL_SEL,pcr
fk_nx           inca
                cmpa    ui_lst+UL_CNT,pcr
                blo     fk_t
                clra
fk_t            pshs    a
                lbsr    f_ent
                lda     ,x
                anda    #$7F
                bsr     f_upc
                cmpa    ch,pcr
                puls    a
                beq     fk_sel
                dec     cnt2,pcr
                bne     fk_nx
                bra     fk_y
fk_n            andcc   #$FE
                rts
f_upc           cmpa    #'a
                blo     fu_x
                cmpa    #'z
                bhi     fu_x
                suba    #$20
fu_x            rts

;----------------------------------------------------------------------
; clicks (otherPressVec)
f_click         tst     <mouseData
                bpl     fcl_p           ; (a release: the list's thumb let
                tst     ui_lst+UL_FLG,pcr ; go, 0.551)
                lbpl    fcl_x
                UIL     UI_LHIT
                lbra    fcl_x
fcl_p
                ldd     <mouseXPos
                subd    fx,pcr
                lbcs    fcl_x
                cmpd    #W
                bhs     fcl_x
                stb     dx,pcr
                lda     <mouseYPos
                suba    fy,pcr
                bcs     fcl_x
                cmpa    #13
                bhs     fcl_l
                cmpb    #16             ; the path line: the drive box,
                lblo    f_drive         ;   the folder
                cmpb    #30
                bhs     fcl_x
                tst     dblClickCount
                bne     fcl_top
                lbsr    f_up            ; (the double-click time from now:
                lda     dblClkTime      ;   after the disk)
                sta     dblClickCount
                rts
fcl_top         clr     dblClickCount
                lbra    f_top
fcl_l           UIL     UI_LHIT         ; the list (0.537: the UI Library)
                cmpa    #1
                bne     fcl_x
                cmpb    ui_lst+UL_SEL,pcr
                bne     fcl_new
                tst     dblClickCount   ; the same: a double click?
                beq     fcl_new
                clr     dblClickCount
                lbsr    f_cur
                tst     ,x
                lbmi    f_enter
                lda     #OPEN           ; a file: open it
                sta     sysDBData
                jmp     RstrFrmDialogue
fcl_new         lda     dblClkTime
                sta     dblClickCount
                tfr     b,a
                bra     f_pick
fcl_x           rts

; A = the entry to select: the name to the caller, the list redrawn where
; it changed (only the two rows, unless it scrolls)
f_pick          UIL     UI_LSEL
                bra     f_name          ; (0.577: it fell into f_cur, so a
                                        ;   name clicked once and opened with
                                        ;   the Open button came back empty)

; the selected entry: X; carry set if none
f_cur           lda     ui_lst+UL_SEL,pcr
                cmpa    ui_lst+UL_CNT,pcr
                bhs     fcu_n
                lbsr    f_ent
                andcc   #$FE
                rts
fcu_n           orcc    #1
                rts

; the selected name into the caller's buffer ("" for a folder or none)
f_name          ldu     fbuf,pcr
                beq     fn_x
                bsr     f_cur
                bcs     fn_e
                tst     ,x
                bmi     fn_e
                ldb     #16
fn_l            lda     ,x+
                sta     ,u+
                beq     fn_x
                decb
                bne     fn_l
fn_e            clr     ,u
fn_x            rts

;----------------------------------------------------------------------
; moving about
f_enter         bsr     f_cur           ; into the selected folder
                bcs     fe_x
                lda     ,x              ; (0.591: ".." is the folder above;
                anda    #$7F            ;   "B: drive" another drive)
                ldb     1,x
                cmpd    #$2E2E
                lbeq    f_up
                cmpb    #':
                bne     fe_f
                suba    #'A
                lbra    fd_1
fe_f
                leau    dname,pcr       ; its name: the path line's
                ldb     #16
fe_n            lda     ,x+
                anda    #$7F
                sta     ,u+
                decb
                bne     fe_n
                clr     ,u
                lda     dname,pcr       ; (the folder bit off)
                anda    #$7F
                sta     dname,pcr
                leax    dname,pcr       ; found by its name: its descriptor
                stx     <r6
                jsr     FindFile
                bcs     fe_x
                lda     dirEntryBuf+OFF_DE_TR_SC
                deca
                ldb     dirEntryBuf+OFF_DE_TR_SC+1
                jsr     SetCurDir
                bcs     fe_x
                inc     moved,pcr
                lbsr    f_read
                lbra    f_all
fe_x            rts

f_up            jsr     GetCurDir       ; the folder above (the one we were
                bcs     fe_x            ;   in selected)
                pshs    y
                cmpd    ,s++
                beq     fe_x
                leax    dname,pcr       ; (its name, to find it above)
                leau    child,pcr
                ldb     #17
fup_c           lda     ,x+
                sta     ,u+
                decb
                bne     fup_c
                ldd     #$FFFF
fup_go          jsr     SetCurDir
                bcs     fe_x
                inc     moved,pcr
                lbsr    f_where
                bsr     f_read
                lda     ui_lst+UL_CNT,pcr         ; where we came from
fup_f           deca
                bmi     fup_d
                pshs    a
                lbsr    f_ent
                leau    child,pcr
                ldb     #16
fup_n           lda     ,x+
                anda    #$7F
                cmpa    ,u+
                bne     fup_m
                tsta
                beq     fup_m
                decb
                bne     fup_n
fup_m           puls    a
                bne     fup_f
                sta     ui_lst+UL_SEL,pcr
                suba    #ROWS-1
                bcc     fup_t
                clra
fup_t           sta     ui_lst+UL_TOP,pcr
                lbsr    f_name
fup_d           lbra    f_all
f_top           jsr     GetCurDir       ; the top folder
                bcs     fe_x
                pshs    y
                cmpd    ,s++
                beq     fe_x
                clr     child,pcr
                ldd     #0
                bra     fup_go

f_drive         lda     curDrive        ; the next drive (with one: the
                inca                    ;   disk read again)
                cmpa    numDrives
                blo     fd_1
                clra
fd_1            adda    #8
                jsr     SetDevice
                inc     moved,pcr
                jsr     OpenDisk
                lbsr    f_where
                bsr     f_read
                lbra    f_all

;----------------------------------------------------------------------
; the list: the current folder's folders, then the files that match
f_read          clr     ui_lst+UL_CNT,pcr
                clr     nfold,pcr
                clr     ui_lst+UL_TOP,pcr
                lda     #$FF
                sta     ui_lst+UL_SEL,pcr
                jsr     GetCurDir       ; (0.591, the user: in a folder, ".."
                bcs     fr_top          ;   first, to go up; at the top, the
                pshs    y               ;   other drives, to go to them)
                cmpd    ,s++
                beq     fr_top
                leax    s_up,pcr
                lbsr    f_puts
                bra     fr_go
fr_top          clr     cnt2,pcr
fr_dv           lda     cnt2,pcr
                cmpa    numDrives
                bhs     fr_go
                cmpa    curDrive
                beq     fr_dn
                adda    #'A
                sta     s_drv,pcr
                leax    s_drv,pcr
                bsr     f_puts
fr_dn           inc     cnt2,pcr
                bra     fr_dv
fr_go           jsr     Get1stDirEntry
fr_l            bcs     fr_x
                cmpy    #$FF
                beq     fr_x
                lda     ui_lst+UL_CNT,pcr
                cmpa    #MAXF
                bhs     fr_x
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #FOLDER
                beq     fr_fold
                ldb     ftype,pcr
                cmpb    #$FF
                beq     fr_cls
                cmpa    ftype,pcr
                bne     fr_n
fr_cls          tsta                    ; a plain file: no class
                beq     fr_add
                ldx     fcls,pcr
                beq     fr_add
                ldd     #dirEntryBuf    ; the class: in the header
                std     <r9
                jsr     GetFHdrInfo
                bcs     fr_n
                ldx     fcls,pcr
                ldy     #fileHeader+O_GHCLASS
fr_c            lda     ,x+
                beq     fr_add
                cmpa    ,y+
                bne     fr_n
                bra     fr_c
fr_add          clrb
                bsr     f_put
                bra     fr_n
fr_fold         ldb     #$80
                bsr     f_put
                inc     nfold,pcr
fr_n            jsr     GetNxtDirEntry
                bra     fr_l
fr_x            rts

; X = a name: into the list as a folder, before the folders
f_puts          ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
fps_l           lda     ,x
                beq     fps_p
                leax    1,x
                bra     fps_s
fps_p           lda     #$A0
fps_s           sta     ,y+
                decb
                bne     fps_l
                ldb     #$80
                bsr     f_put
                inc     nfold,pcr
                rts
s_up            fcn     ".."
s_drv           fcn     "A: drive"

; dirEntryBuf into the list; B = flags ($80: a folder: after the folders
; already there, the files moved down)
f_put           pshs    b
                lda     ui_lst+UL_CNT,pcr
                tstb
                bpl     fpt_at
                bsr     f_ent           ; Y: the end of the list
                tfr     x,y
                lda     nfold,pcr
                bsr     f_ent           ; X: where the folder goes
                pshs    x
fpt_sh          cmpy    ,s
                bls     fpt_d
                lda     ,-y
                sta     ESZ,y
                bra     fpt_sh
fpt_d           puls    x
                bra     fpt_c
fpt_at          bsr     f_ent
fpt_c           ldy     #dirEntryBuf+OFF_FNAME
                ldb     #16
fpt_n           lda     ,y+
                cmpa    #$A0
                bne     fpt_s
                clra
fpt_s           sta     ,x+
                decb
                bne     fpt_n
                puls    b               ; a folder: bit 7 of its first byte
                andb    #$80
                orb     -16,x
                stb     -16,x
                inc     ui_lst+UL_CNT,pcr
                rts

; A = an entry: X = it
f_ent           ldb     #ESZ
                mul
                leax    list,pcr
                leax    d,x
                rts

; the path line's name: the disk's at the top, else the folder's (found
; by its descriptor in the folder above)
f_where         clr     dname,pcr
                jsr     GetCurDir
                bcs     fw_x
                std     wdir,pcr
                pshs    y
                cmpd    ,s++
                bne     fw_sub
                leax    tmp,pcr         ; the top: the disk's name
                jsr     GetPtrCurDkNm
                ldx     tmp,pcr
                leau    dname,pcr
                ldb     #16
fw_dn           lda     ,x+
                cmpa    #$A0
                bne     fw_ds
                clra
fw_ds           sta     ,u+
                decb
                bne     fw_dn
                clr     ,u
fw_x            rts
fw_sub          ldx     #diskBlkBuf     ; its descriptor, its first sector
                jsr     ReadLSN         ;   (".." the second entry)
                bcs     fw_x
                ldd     diskBlkBuf+RBF_FD_SEG+1
                ldx     #diskBlkBuf
                jsr     ReadLSN
                bcs     fw_x
                ldd     diskBlkBuf+32+RBF_DIR_FD+1
                ldx     #diskBlkBuf     ; the folder above: its sectors
                jsr     ReadLSN
                bcs     fw_x
                ldd     diskBlkBuf+RBF_FD_SEG+1
                std     tmp,pcr
                lda     diskBlkBuf+RBF_FD_SEG+4
                sta     cnt2,pcr
fw_s            tst     cnt2,pcr
                beq     fw_x
                ldd     tmp,pcr
                ldx     #diskBlkBuf
                jsr     ReadLSN
                bcs     fw_x
                ldx     #diskBlkBuf
fw_e            tst     ,x
                beq     fw_ne
                ldd     RBF_DIR_FD+1,x
                cmpd    wdir,pcr
                bne     fw_ne
                tst     RBF_DIR_FD,x
                beq     fw_got
fw_ne           leax    32,x
                cmpx    #diskBlkBuf+256
                blo     fw_e
                ldd     tmp,pcr
                addd    #1
                std     tmp,pcr
                dec     cnt2,pcr
                bra     fw_s
fw_got          leau    dname,pcr       ; (bit 7 on its last character)
                ldb     #16
fw_g            lda     ,x+
                pshs    a
                anda    #$7F
                sta     ,u+
                puls    a
                tsta
                bmi     fw_z
                decb
                bne     fw_g
fw_z            clr     ,u
                rts

;----------------------------------------------------------------------
; drawing. A box from the selector's corner: A = top, B = bottom, X = left,
; U = right (offsets) -> r2L, r2H, r3, r4
f_box           adda    fy,pcr
                addb    fy,pcr
                sta     <r2L
                stb     <r2H
                tfr     x,d
                addd    fx,pcr
                std     <r3
                tfr     u,d
                addd    fx,pcr
                std     <r4
                rts
f_white         pshs    d
                clra
                jsr     SetPattern
                puls    d
                bsr     f_box
                jmp     Rectangle

; the parts that never change: the background, the drive box (the list:
; the UI Library's, with the rest)
f_frame         ldd     #LY+ROWS*RH
                ldx     #0
                ldu     #W-1
                bra     f_white

; everything that depends on the folder
f_all           bsr     f_path
                bcs     f_nomem
                UIL     UI_LIST
                bcs     f_nomem
                rts
; (0.692) the UI Library could not be read in (the pool full: a program
; and its libraries beside it): said in the list's place, not an empty box
f_nomem         ldd     fx,pcr
                addd    #8
                std     <r11
                lda     fy,pcr
                adda    #LY+14
                sta     <r1H
                leax    s_nm1,pcr
                stx     <r0
                jsr     PutString
                ldd     fx,pcr
                addd    #8
                std     <r11
                lda     fy,pcr
                adda    #LY+26
                sta     <r1H
                leax    s_nm2,pcr
                stx     <r0
                jsr     PutString
                orcc    #1
                rts
s_nm1           fcn     "Not enough memory"
s_nm2           fcn     "for the list."

; the path line: the drive's letter, the folder, the name
f_path          lda     curDrive        ; (0.542: the UI Library's path
                adda    #'A             ;   line: the drive box, the folder
                sta     tmp,pcr         ;   glyph, the name)
                lda     #':
                sta     tmp+1,pcr
                clr     tmp+2,pcr
                clra
                ldb     #12
                ldx     #0
                ldu     #W-1
                lbsr    f_box
                leax    dname,pcr
                leay    tmp,pcr
                UI      UI_PATH
                rts



; state
fx              fdb     0
fy              fcb     0
fbuf            fdb     0
ftype           fcb     0
fcls            fdb     0
odrv            fcb     0
odir            fdb     0
moved           fcb     0
cnt2            fcb     0
nfold           fcb     0
dx              fcb     0
ch              fcb     0
child           zmb     17
wdir            fdb     0
tmp             zmb     18
dname           zmb     17
ui_rec          zmb     UR_SIZE         ; the UI Library's record (0.542)
ui_lst          zmb     UL_SIZE         ; the UI Library's list (0.537)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
list            equ     mod_end         ; MAXF entries (the module's memory)
