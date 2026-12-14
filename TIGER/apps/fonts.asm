; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; fonts.asm - "Fonts", a desk accessory: the GEOS font files on the disk,
; one page each ("< 1/3 >" turns them, as in the deskTop), every point
; size shown in its own face. Proves that GEOS font files load (
; 2026-11-03: GEOS font files first, then the modernised look).
;
; How a GEOS program uses a font file, as done here: FindFTypes (type
; FONT) for the names; FindFile and GetFHdrInfo for the header (font ID at
; $80, the sizes from $82 as (ID << 6) | size, record lengths from $61);
; OpenRecordFile, PointRecord (the size), ReadRecord into memory, then
; LoadCharSet on it; UseSystemFont after.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "uilib.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "aksyms.inc"

NFONT           equ     8               ; font files listed
BX              equ     16              ; the box
BY              equ     44              ; (0.550: no box bigger than the save-
BW              equ     224             ;   under area, 3K: 29 byte columns x
BH              equ     103             ;   104 rows; the sizes paged)
AREA            equ     BH-34           ; the samples' rows on a page (0.553:
                                        ;   no OK row, the close box instead)
NPG             equ     40              ; pages at most
O_SETLEN        equ     $61
O_FONTID        equ     $80
O_PTSIZES       equ     $82
HC              equ     1               ; (0.553) each font: 1 once its pages
                                        ;   are made (its header was kept, 48
                                        ;   bytes a font, 0.551: Fonts then
                                        ;   no longer fitted beside the
                                        ;   deskTop, which was read again
                                        ;   from the disk when it closed)

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     da_start
                fdb     NFONT*17+NFONT*HC ; (0.554: a record's room from the pool
                                        ;   only while it is drawn)
mod_name        fcs     "Fonts"

; (0.549) "TW" with one byte: nothing of the screen kept for it but its
; dialog boxes' own (the whole screen does not fit the save-under area on a
; 64K CoCo, so the deskTop redrew it when this closed: 2026-11-09)
                fcc     "TW"
                fcb     191,191
                fdb     0,7
da_start        jsr     GetCurDir       ; (0.551, quicker: 2026-11-09)
                std     cdir,pcr        ; the folder it was opened from, kept
                ldd     #0              ; System, made the current folder, so
                jsr     SetCurDir       ;   FindFile (each header, each page)
                leax    s_sys,pcr       ;   finds the fonts there first, not
                stx     <r6             ;   after the folder opened from and
                jsr     FindFile        ;   the top folder, across the disk
                bcs     ds_r
                lda     dirEntryBuf+1   ; (its FD's LSN, from the entry's
                deca                    ;   track and sector)
                ldb     dirEntryBuf+2
                jsr     SetCurDir
                leax    s_fnt,pcr       ; (0.554) its Fonts folder, if it has
                stx     <r6             ;   one (System/Fonts)
                jsr     FindFile
                bcs     ds_f
                lda     dirEntryBuf+1
                deca
                ldb     dirEntryBuf+2
                bra     ds_s
ds_r            ldd     cdir,pcr
ds_s            jsr     SetCurDir
ds_f
                leax    names,pcr       ; the font files (System's first)
                stx     <r6
                lda     #FONT
                sta     <r7L
                lda     #NFONT
                sta     <r7H
                ldd     #0
                std     <r10
                jsr     FindFTypes
                sta     nfonts,pcr
ds_1            clr     page,pcr
                lbsr    bp_build        ; (0.550) the pages: each font's sizes,
                                        ;   as many as fit a page
                leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jsr     UseSystemFont
                ldd     cdir,pcr        ; the folder it was opened from again
                jsr     SetCurDir
                jmp     RstrAppl
s_sys           fcn     "System"
s_fnt           fcn     "Fonts"
cdir            fdb     0

dlg             fcb     1
                fcb     BY,BY+BH-1
                fdb     BX,BX+BW-1
                fcb     DB_USR_ROUTINE
                fdb     pg_draw
                fcb     DBOPVEC
                fdb     pg_click
                fcb     0

;----------------------------------------------------------------------
; the page: the font's name and ID, then each size in its own face
pg_draw         jsr     UseSystemFont
                ldd     #(BY+BH-1)*256+BY ; the title bar and close box, as a
                std     ui_rec+UR_B,pcr ;   window's (0.553, 2026-
                ldd     #BX             ;   11-09: no OK, the close box as
                std     ui_rec+UR_L,pcr ;   everything else)
                ldd     #BX+BW-1
                std     ui_rec+UR_R,pcr
                leax    s_title,pcr
                UI      UI_TITLE
                clra
                jsr     SetPattern
                lda     #BY+12
                sta     <r2L
                lda     #BY+BH-3
                sta     <r2H
                ldd     #BX+2
                std     <r3
                ldd     #BX+BW-14       ; (0.551: the scroll bar at the right)
                std     <r4
                jsr     Rectangle
                ldd     #BX+BW-17
                std     <rightMargin
                tst     npg,pcr
                bne     pd_have
                leax    s_none,pcr
                ldd     #BX+12
                std     <r11
                lda     #BY+30
                sta     <r1H
                stx     <r0
                jsr     PutString
                lbra    pd_ear
pd_have         ldb     page,pcr        ; its font's header: the ID, sizes,
                leax    pt_font,pcr     ;   lengths; the first time, its
                lda     b,x             ;   further pages made (0.551)
                sta     fi,pcr
                lbsr    hc_load
                lbcs    pd_err
                lda     fi,pcr
                lbsr    hc_addr
                tst     ,x
                bne     pd_hv
                inc     ,x
                ldb     page,pcr
                lbsr    bp_split
pd_hv           ldb     page,pcr        ; its font (the page table)
                leax    pt_font,pcr
                lda     b,x
                pshs    a
                leax    pt_first,pcr    ; its sizes: from this one to the
                lda     b,x             ;   next page's, if the same font
                sta     k0,pcr
                lda     #15
                sta     kend,pcr
                incb
                cmpb    npg,pcr
                bhs     pdh_1
                leax    pt_font,pcr
                lda     b,x
                cmpa    ,s
                bne     pdh_1
                leax    pt_first,pcr
                lda     b,x
                sta     kend,pcr
pdh_1           puls    a
                sta     fi,pcr
                ldb     #17
                mul
                leax    names,pcr
                leax    d,x
                stx     cur,pcr

                ldx     cur,pcr
                stx     <r0
                ldd     #BX+12
                std     <r11
                lda     #BY+24
                sta     <r1H
                lda     #SET_BOLD
                sta     <currentMode
                jsr     PutString
                clr     <currentMode
                leax    s_id,pcr
                stx     <r0
                jsr     PutString
                ldd     fid,pcr
                std     <r0
                lda     #SET_LEFTJUST|SET_SUPRESS
                jsr     PutDecimal
                lda     #')
                jsr     PutChar
                lda     #BY+28          ; the sizes, one line each
                sta     row,pcr
                ldx     cur,pcr
                stx     <r0
                jsr     OpenRecordFile
                lbcs    pd_err
                lda     k0,pcr
                sta     ix,pcr
pd_sz           lda     ix,pcr
                cmpa    kend,pcr
                lbhs    pd_end
                leax    sizes,pcr
                lda     a,x
                lbeq    pd_end
                sta     sz,pcr
                lda     ix,pcr          ; (0.554) its room, from the pool only
                lsla                    ;   while it is drawn: with a 4.3K
                leax    lens,pcr        ;   buffer of its own Fonts did not
                ldd     a,x             ;   fit beside the deskTop, which was
                std     rlen,pcr        ;   read again from the disk when it
                addd    #255            ;   closed (40 s)
                tfr     a,b
                stb     rpg,pcr
                lbsr    fa_alloc
                lbcs    pd_sub          ; (0.556: too big: its line's own font)
                stx     rbuf,pcr
                lda     sz,pcr
                jsr     PointRecord
                lbcs    pd_rl
                ldx     rbuf,pcr
                stx     <r7
                ldd     rlen,pcr
                std     <r2
                jsr     ReadRecord
                lbcs    pd_rl
pd_ld           ldx     rbuf,pcr        ; this size: the line's baseline below
                stx     <r0             ;   the last by its height
                jsr     LoadCharSet
                lda     row,pcr
                adda    <baselineOffset
                adda    #2
                sta     <r1H
                cmpa    #BY+BH-6        ; (no room left: stop)
                lbhi    pd_end
                ldd     #BX+12
                std     <r11
                lda     sz,pcr          ; "14 pt: The quick brown fox"
                clrb
                exg     a,b
                std     <r0
                lda     #SET_LEFTJUST|SET_SUPRESS
                jsr     PutDecimal
                leax    s_sample,pcr
                stx     <r0
                jsr     PutString
                lda     row,pcr
                adda    <curHeight
                adda    #3
                sta     row,pcr
                jsr     UseSystemFont
pd_rl           ldx     rbuf,pcr        ; its room back
                ldb     rpg,pcr
                jsr     mm_rel
pd_nx           inc     ix,pcr
                lbra    pd_sz
; pd_sub (0.556; 2026-11-09 : nothing is
; edited, so only what the line shows is needed): the size does not fit
; the pool whole, so a font of just the characters of its sample line is
; made from it, the record read a sector at a time (the index from the
; first; each row of dots, only those characters' columns copied out). A
; 24-point size needs about a third of its record that way; working room:
; one page for the sector, osrc for the characters' old places.
NSRC            equ     22              ; (the line's characters: 22 at most)
pd_sub          lda     sz,pcr
                jsr     PointRecord
                lbcs    pd_nx
                ldb     #1
                lbsr    fa_alloc
                lbcs    pd_nm
                stx     sbuf,pcr
                lda     curRecord       ; the record's first sector (its
                lsla                    ;   track and sector: an LSN)
                adda    #2
                ldx     #fileHeader
                ldd     a,x
                deca
                std     slsn,pcr
                ldd     #0              ; its header and index
                lbsr    sb_get
                lbcs    ps_f1
                ldx     sbuf,pcr
                lda     ,x
                sta     sbase,pcr
                ldd     1,x
                exg     a,b
                std     sw,pcr
                lda     3,x
                sta     sh,pcr
                ldd     6,x
                exg     a,b
                std     sbo,pcr
                ldd     4,x             ; (the index must be in the first
                exg     a,b             ;   sector)
                cmpd    #256-194
                lbhi    ps_f1
                std     sio,pcr
                clr     slim,pcr        ; (only as much of the line as the box
                ldd     #0              ;   shows: what is cut off at its edge
                std     nb,pcr          ;   need not be made)
                leay    s_sample,pcr
psl_l           lda     ,y+
                beq     psl_x
                pshs    y
                lbsr    ps_cw
                puls    y
                addd    nb,pcr
                std     nb,pcr
                cmpd    #176
                bhi     psl_x
                inc     slim,pcr
                bra     psl_l
psl_x           ldd     #0              ; the new row's width: the line's
                std     nb,pcr          ;   characters side by side
                clr     ix2,pcr
ps_w            lbsr    ps_ow           ; (D: this one's width, if used)
                addd    nb,pcr
                std     nb,pcr
                inc     ix2,pcr
                lda     ix2,pcr
                cmpa    #95
                blo     ps_w
                ldd     nb,pcr          ; its row in bytes, its size
                addd    #7
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                std     sw2,pcr
                lda     sh,pcr
                sta     cnt,pcr
                ldd     #202            ; (header 8, index 194, the rows)
ps_sz           tst     cnt,pcr
                beq     ps_al
                addd    sw2,pcr
                dec     cnt,pcr
                bra     ps_sz
ps_al           std     slen,pcr
                addd    #255
                tfr     a,b
                stb     rpg,pcr
                lbsr    fa_alloc        ; its room
                lbcs    ps_f1
                stx     rbuf,pcr
                lda     sbase,pcr       ; its header
                sta     ,x
                ldd     sw2,pcr
                exg     a,b
                std     1,x
                lda     sh,pcr
                sta     3,x
                ldd     #$0800
                std     4,x
                ldd     #$CA00
                std     6,x
                ldd     #0              ; its index (low byte first), and
                std     nb,pcr          ;   each used character's old place
                clr     ix2,pcr         ;   kept (osrc, in order)
                clr     nsrc,pcr
ps_wi           ldx     rbuf,pcr
                leax    8,x
                ldb     ix2,pcr
                abx
                abx
                ldd     nb,pcr
                exg     a,b
                std     ,x
                lda     ix2,pcr
                cmpa    #96
                beq     ps_wx
                lbsr    ps_ow
                cmpd    #0
                beq     ps_wn
                pshs    d
                addd    nb,pcr
                std     nb,pcr
                puls    d
                ldb     nsrc,pcr
                cmpb    #NSRC
                bhs     ps_wn
                leax    osrc,pcr
                abx
                abx
                ldd     so,pcr
                std     ,x
                inc     nsrc,pcr
ps_wn           inc     ix2,pcr
                bra     ps_wi
ps_wx           ldx     rbuf,pcr        ; its rows cleared
                leax    202,x
                ldd     slen,pcr
                subd    #202
ps_cl           clr     ,x+
                subd    #1
                bne     ps_cl
                ldd     sbo,pcr         ; each row: the characters' columns
                std     roff,pcr
                ldx     rbuf,pcr
                leax    202,x
                stx     drow,pcr
                lda     sh,pcr
                sta     rcnt,pcr
ps_row          tst     rcnt,pcr
                lbeq    ps_done
                clr     ix2,pcr
                clr     isrc,pcr
ps_ch           ldb     ix2,pcr         ; (a character used: its new index
                cmpb    #95             ;   entry gives place and width)
                lbhs    ps_rn
                ldx     rbuf,pcr
                leax    8,x
                abx
                abx
                ldd     ,x
                exg     a,b
                std     dbit,pcr
                ldd     2,x
                exg     a,b
                subd    dbit,pcr
                std     nbit,pcr
                lbeq    ps_cn
                ldb     isrc,pcr
                cmpb    nsrc,pcr
                lbhs    ps_cn
                leax    osrc,pcr
                abx
                abx
                ldd     ,x
                std     sbit,pcr
                inc     isrc,pcr
ps_bt           ldd     nbit,pcr
                lbeq    ps_cn
                subd    #1
                std     nbit,pcr
                ldd     sbit,pcr        ; the dot: the record's byte
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                addd    roff,pcr
                lbsr    sb_byte
                lbcs    ps_f2
                sta     tmp,pcr
                lda     sbit+1,pcr
                anda    #7
                lbsr    bmask
                anda    tmp,pcr
                beq     ps_b0
                ldd     dbit,pcr        ; set in the new row
                lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                addd    drow,pcr
                tfr     d,x
                lda     dbit+1,pcr
                anda    #7
                lbsr    bmask
                ora     ,x
                sta     ,x
ps_b0           ldd     sbit,pcr
                addd    #1
                std     sbit,pcr
                ldd     dbit,pcr
                addd    #1
                std     dbit,pcr
                bra     ps_bt
ps_cn           inc     ix2,pcr
                lbra    ps_ch
ps_rn           ldd     roff,pcr
                addd    sw,pcr
                std     roff,pcr
                ldd     drow,pcr
                addd    sw2,pcr
                std     drow,pcr
                dec     rcnt,pcr
                lbra    ps_row
ps_done         ldx     sbuf,pcr        ; the sector's page back; then drawn
                ldb     #1              ;   as a whole record is
                jsr     mm_rel
                lbra    pd_ld
ps_f2           ldx     rbuf,pcr        ; (a read failed: nothing drawn)
                ldb     rpg,pcr
                jsr     mm_rel
                ldx     sbuf,pcr
                ldb     #1
                jsr     mm_rel
                lbra    pd_nx
ps_f1           ldx     sbuf,pcr
                ldb     #1
                jsr     mm_rel
                lbra    pd_nm
; ps_ow: character ix2 + 32: D = its width if the line uses it (else 0),
; so = its old place (the index in the sector buffer: sector 0 held)
ps_ow           ldd     #0
                lbsr    sb_byte         ; (sector 0 back, if another is held)
                ldx     sbuf,pcr
                ldd     sio,pcr
                leax    d,x
                ldb     ix2,pcr
                abx
                abx
                ldd     ,x
                exg     a,b
                std     so,pcr
                ldd     2,x
                exg     a,b
                subd    so,pcr
                pshs    d
                lda     ix2,pcr         ; used: the size's digits, or in the
                adda    #32             ;   line
                pshs    a
                lda     sz,pcr
                ldb     #'0-1
pso_t           incb
                suba    #10
                bhs     pso_t
                adda    #10+'0
                cmpa    ,s
                beq     pso_d
                cmpb    ,s
pso_d           puls    a
                beq     pso_y
pso_s           leay    s_sample,pcr
                ldb     slim,pcr
                stb     cnt,pcr
pso_l           tst     cnt,pcr
                beq     pso_n
                dec     cnt,pcr
                ldb     ,y+
                pshs    b
                cmpa    ,s+
                bne     pso_l
pso_y           puls    d,pc
pso_n           puls    d
                ldd     #0
                rts
; A = a character: D = its width (the index in the sector buffer)
ps_cw           suba    #32
                pshs    a
                ldd     #0
                lbsr    sb_byte
                ldx     sbuf,pcr
                ldd     sio,pcr
                leax    d,x
                puls    b
                abx
                abx
                ldd     2,x
                exg     a,b
                pshs    d
                ldd     ,x
                exg     a,b
                pshs    d
                ldd     2,s
                subd    ,s++
                leas    2,s
                rts
; A = 0-7: the bit's mask ($80 the leftmost)
bmask           pshs    b
                ldb     #$80
bm_l            tsta
                beq     bm_x
                lsrb
                deca
                bra     bm_l
bm_x            tfr     b,a
                puls    b,pc
; D = a byte's place in the record: A = the byte (its sector read if not
; the one held); carry set if it could not be read
sb_byte         pshs    d
                tfr     a,b
                clra
                cmpd    scur,pcr
                beq     sbb_h
                bsr     sb_get
                bcs     sbb_e
sbb_h           ldx     sbuf,pcr
                ldb     1,s
                abx
                lda     ,x
                leas    2,s
                andcc   #$FE
                rts
sbb_e           leas    2,s
                rts
; D = a sector of the record: read into the sector buffer
sb_get          std     scur,pcr
                addd    slsn,pcr
                inca                    ; (track = LSN / 256 + 1)
                sta     <r1L
                stb     <r1H
                ldx     sbuf,pcr
                stx     <r4
                jsr     ReadBlock
                rts
sio             fdb     0
slim            fcb     0
so              fdb     0
nsrc            fcb     0
isrc            fcb     0
osrc            zmb     NSRC*2
sbuf            fdb     0
slsn            fdb     0
scur            fdb     0
sbase           fcb     0
sw              fdb     0
sh              fcb     0
sbo             fdb     0
nb              fdb     0
ix2             fcb     0
sw2             fdb     0
slen            fdb     0
cnt             fcb     0
roff            fdb     0
drow            fdb     0
rcnt            fcb     0
sbit            fdb     0
dbit            fdb     0
nbit            fdb     0
tmp             fcb     0

; (0.562) mm_alloc, and if the pool is short the UI Library let go and
; asked again (2026-11-10: as a module load does since 0.559; it
; holds nothing of Fonts' and is read again when next used): Fonts beside
; the deskTop and the Disk Cache module on a MOOH
fa_alloc        pshs    b
                jsr     mm_alloc
                bcc     fa_x
                ldx     #ui_desc
                jsr     md_free
                ldb     ,s
                jsr     mm_alloc
fa_x            leas    1,s
                rts

pd_nm           lda     row,pcr         ; no room for it now: said, in the
                adda    #9              ;   system font
                sta     <r1H
                cmpa    #BY+BH-6
                lbhi    pd_end
                ldd     #BX+12
                std     <r11
                lda     sz,pcr
                clrb
                exg     a,b
                std     <r0
                lda     #SET_LEFTJUST|SET_SUPRESS
                jsr     PutDecimal
                leax    s_nomem,pcr
                stx     <r0
                jsr     PutString
                lda     row,pcr
                adda    #12
                sta     row,pcr
                lbra    pd_nx
pd_end          jsr     CloseRecordFile
                jsr     UseSystemFont
                bra     pd_ear
pd_err          jsr     UseSystemFont
                leax    s_err,pcr
                ldd     #BX+12
                std     <r11
                lda     #BY+40
                sta     <r1H
                stx     <r0
                jsr     PutString
pd_ear          lda     #BY+10          ; (0.551) the pages: the scroll bar
                sta     ui_rec+UR_PGT,pcr ;   down the right, from the title
                lda     #BY+BH-1        ;   bar to the box's bottom (was
                sta     ui_rec+UR_PGB,pcr ; "< 1/3 >" at the bottom left)
                ldd     #BX+BW-1
                std     ui_rec+UR_PGR,pcr
                ldb     npg,pcr
                beq     pe_1
                decb
pe_1            lda     page,pcr
                UI      UI_PAGER
                rts

; a press on the scroll bar, or its thumb let go: the page it asks for
pg_click        tst     <mouseData
                bpl     pc_c
                tst     ui_rec+UR_PGD,pcr
                bpl     pc_x
                bra     pc_p
pc_c            UI      UI_INCLOSE      ; the close box: closed
                bcc     pc_p
                lda     #CANCEL
                sta     sysDBData
                jmp     RstrFrmDialogue
pc_p            UI      UI_PGHIT
                tsta
                bmi     pc_x
                cmpa    page,pcr
                beq     pc_x
                sta     page,pcr
                lbra    pg_draw
pc_x            rts

; bp_build: the page table: for each font file its sizes in order, a new
; page when the next would not fit (a size's line about its points + 6)
bp_build        leax    hcache,pcr      ; (0.551) a page per font to begin
                ldd     #NFONT*HC       ;   with, no header read yet: a
bpz_l           clr     ,x+             ;   font's own (and its further
                subd    #1              ;   pages, bp_split) when its page
                bne     bpz_l           ;   is first shown
                clr     npg,pcr
bpb_l           ldb     npg,pcr
                cmpb    nfonts,pcr
                bhs     bpb_x
                leax    pt_font,pcr
                stb     b,x
                leax    pt_first,pcr
                clr     b,x
                inc     npg,pcr
                bra     bpb_l
bpb_x           rts

; hc_load: font fi's header, kept (carry set: it could not be read)
hc_load         lda     fi,pcr
                ldb     #17
                mul
                leax    names,pcr
                leax    d,x
                stx     <r6
                jsr     FindFile
                bcs     hcl_x
                ldd     #dirEntryBuf
                std     <r9
                jsr     GetFHdrInfo
                bcs     hcl_x
                ldd     fileHeader+O_FONTID ; the ID, the sizes (the low 6 bits),
                exg     a,b             ;   the lengths (low byte first in
                std     fid,pcr         ;   the file)
                leau    sizes,pcr
                ldy     #fileHeader+O_PTSIZES
                ldb     #15
bp_cs           lda     ,y++
                anda    #$3F
                sta     ,u+
                decb
                bne     bp_cs
                ldy     #fileHeader+O_SETLEN
                ldb     #15
bp_cl           lda     1,y
                sta     ,u+
                lda     ,y++
                sta     ,u+
                decb
                bne     bp_cl
                andcc   #$FE
hcl_x           rts

; bp_split: B = font fi's first page (its header kept): its further pages
; after it, a new one where the next size would not fit (a size's line
; about its points + 6)
bp_split        stb     pi,pcr
                leax    sizes,pcr
                clr     ix,pcr
                clr     ht,pcr
bps_l           lda     ix,pcr
                cmpa    #15
                bhs     bps_x
                lda     ,x+
                beq     bps_x
                adda    #6
                pshs    a
                tst     ht,pcr
                beq     bps_a
                adda    ht,pcr
                cmpa    #AREA
                bls     bps_a
                pshs    x
                bsr     bp_ins
                puls    x
                clr     ht,pcr
bps_a           puls    a
                adda    ht,pcr
                sta     ht,pcr
                inc     ix,pcr
                bra     bps_l
bps_x           rts
; a page (font fi, from size ix) after page pi; pi moved to it
bp_ins          ldb     npg,pcr
                cmpb    #NPG
                bhs     bpi_x
                inc     npg,pcr
                inc     pi,pcr
bpi_l           cmpb    pi,pcr          ; (B: the place filled, from the end)
                bls     bpi_s
                decb
                leax    pt_font,pcr
                lda     b,x
                leax    1,x
                sta     b,x
                leax    pt_first,pcr
                lda     b,x
                leax    1,x
                sta     b,x
                bra     bpi_l
bpi_s           leax    pt_font,pcr
                lda     fi,pcr
                sta     b,x
                leax    pt_first,pcr
                lda     ix,pcr
                sta     b,x
bpi_x           rts
; A = a font -> X = its kept header
hc_addr         ldb     #HC
                mul
                leax    hcache,pcr
                leax    d,x
                rts
bp_new          ldb     npg,pcr         ; a page: this font, from size ix
                cmpb    #NPG
                bhs     bpn_x
                leax    pt_font,pcr
                lda     fi,pcr
                sta     b,x
                leax    pt_first,pcr
                lda     ix,pcr
                sta     b,x
                inc     npg,pcr
bpn_x           rts

s_none          fcn     "No font files on this disk."
s_err           fcn     "This font could not be read."
s_id            fcn     "  (ID "
s_sample        fcn     " pt: The quick brown fox"
s_nomem         fcn     " pt: not enough memory free"
rlen            fdb     0
rbuf            fdb     0
rpg             fcb     0
s_title         fcn     "Fonts"
nfonts          fcb     0
npg             fcb     0               ; pages (bp_build)
fi              fcb     0
ht              fcb     0
pi              fcb     0
k0              fcb     0               ; this page's sizes: from, to
kend            fcb     0
pt_font         zmb     NPG
pt_first        zmb     NPG
page            fcb     0
cur             fdb     0
fid             fdb     0
row             fcb     0
ix              fcb     0
sz              fcb     0
sizes           zmb     15
lens            zmb     30

ui_rec          zmb     UR_SIZE         ; the UI Library's record (include/uilib.inc)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
names           equ     mod_end         ; NFONT x 17 (the module's memory)
hcache          equ     mod_end+NFONT*17 ; NFONT x HC: the headers kept

