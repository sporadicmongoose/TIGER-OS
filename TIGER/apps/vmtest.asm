; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vmtest.asm - "VM Test": proves virtual memory step 2 (docs/virtual-
; memory.md). Asks for 6 pages (48K, more than the free RAM holds beside a
; program), writes a pattern into each (page number + offset), then maps
; each again and checks every byte. Pages that did not fit in RAM went to
; extended memory (a MOOH cartridge's RAM, else the swap file) and came
; back. Needs 48K of it (without a MOOH: a swap file of 48K or more, geos >
; Settings > Swap Files). Says how it went and returns to the deskTop.
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

NP              equ     6

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
        ifdef BIG
        ifndef BIGPG
BIGPG           equ     54
        endc
                fdb     BIGPG*256-(mod_end-mod_start) ; (0.688, -DBIG: 54 pages, as
        else                                       ;   TigerWRITE beside the IDE
                fdb     256+32                     ;   driver: 4 left on a MOOH)
        endc
mod_name        fcs     "VM Test"

app_start
        ifdef BIG
                clr     bad,pcr         ; (0.688) only the VLIR test, as a big
                clr     bad+1,pcr       ;   program: no pool pages for the VM
                lbsr    vlirt           ;   Manager or a frame
                lbcs    e_vlir
                lbsr    slide           ; (0.689) the sliding text
                lbcs    e_vlir
                leax    s_ok,pcr
                ldd     bad,pcr
                lbeq    done
                leax    s_bad+0,pcr
                lbsr    dec3w
                leax    s_bad,pcr
                lbra    done
        endc
                lda     #NP
                jsr     VMAlloc
                lbcs    e_alloc
                sta     h,pcr
                clr     p,pcr           ; write every page
w_l             lda     h,pcr
                ldb     p,pcr
                jsr     VMMap
                lbcs    e_map
                tfr     y,x
                ldu     #0              ; U = the offset
w_b             tfr     u,d             ; byte = page + offset low + high
                pshs    a
                addb    ,s+
                addb    p,pcr
                stb     ,x+
                leau    1,u
                cmpu    #$2000
                blo     w_b
                lda     h,pcr
                ldb     p,pcr
                ldx     #1              ; changed
                jsr     VMUnmap
                inc     p,pcr
                lda     p,pcr
                cmpa    #NP
                blo     w_l
                ldd     #0
                std     bad,pcr
                clr     p,pcr           ; check every page
c_l             lda     h,pcr
                ldb     p,pcr
                jsr     VMMap
                lbcs    e_map
                tfr     y,x
                ldu     #0
c_b             tfr     u,d
                pshs    a
                addb    ,s+
                addb    p,pcr
                cmpb    ,x+
                beq     c_ok
                ldd     bad,pcr
                addd    #1
                std     bad,pcr
c_ok            leau    1,u
                cmpu    #$2000
                blo     c_b
                lda     h,pcr
                ldb     p,pcr
                ldx     #0
                jsr     VMUnmap
                inc     p,pcr
                lda     p,pcr
                cmpa    #NP
                blo     c_l
                lda     h,pcr
                sta     sh,pcr
                lbsr    streams
                lbcs    e_str
                lbsr    windows
                lbcs    e_win
                lbsr    farcall
                lbcs    e_far
                lbsr    vlirt           ; (0.684) in-memory VLIR
                lbcs    e_vlir
                lbsr    nofr
                lbcs    e_nofr
                lda     h,pcr
                jsr     VMFree
                lbsr    slide           ; (0.689) the sliding text; (0.697)
                lbcs    e_vlir          ;   after h's frames are let go, as
                                        ;   a program's would be: WriteRecord
                                        ;   needs File Tools' pages beside it
                lbsr    upper           ; (0.704) the upper area (a MOOH,
                lbcs    e_up            ;   a CoCo 3)
                lbsr    atest           ; (0.706) an A program, its own map
                lbcs    e_at
                leax    s_ok,pcr
                ldd     bad,pcr
                lbeq    done
                leax    s_bad+0,pcr
                lbsr    dec3w
                leax    s_bad,pcr
                bra     done
e_alloc         stx     err,pcr         ; (X: the error, from the call)
                leax    s_ealloc,pcr
                bra     e_code
e_map           stx     err,pcr
                leax    s_emap,pcr
                bra     e_code
e_str           stx     err,pcr
                leax    s_estr,pcr
                bra     e_code
e_win           stx     err,pcr
                leax    s_ewin,pcr
                bra     e_code
e_nofr          stx     err,pcr
                leax    s_enofr,pcr
                bra     e_code
e_vlir          stx     err,pcr
                leax    s_evlir,pcr
                bra     e_code
e_at            stx     err,pcr
                leax    s_eat,pcr
                bra     e_code
e_up            stx     err,pcr
                leax    s_eup,pcr
                bra     e_code
e_far           stx     err,pcr
                leax    s_efar,pcr
e_code          stx     <a2
                ldd     err,pcr
                leax    s_err+6,pcr
                lbsr    dec3
                leax    s_err,pcr
                stx     <a3
                leax    s_title,pcr
                stx     <a4
                bra     show
done            stx     <a3
                leax    s_title,pcr
                stx     <a2
                leax    s_swap,pcr
                stx     <a4
show            leax    dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

; The stream registers (2026-11-02): from $3F00, 512 bytes by VPutByte
; through v0 (across the $4000 page boundary), then 33 blocks of 256 by
; VWrite (across $6000); then the same back through v1 by VGetByte and
; VRead. Each byte is its position's low byte EOR its middle byte. Wrong
; bytes add to bad; carry set (X the error) if a call fails.
streams         lda     sh,pcr
                sta     <v0H
                sta     <v1H
                clr     <v0P
                clr     <v1P
                ldd     #$3F00
                std     <v0P+1
                std     <v1P+1
                ldu     #512
sp_l            lda     <v0P+2
                eora    <v0P+1
                ldx     #v0
                jsr     VPutByte
                lbcs    st_x
                leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     sp_l
                lda     #33
                sta     p,pcr
sw_l            ldd     <v0P+1          ; a block for here
                lbsr    st_fill
                leax    buf,pcr
                stx     <r0
                ldd     #256
                std     <r1
                ldx     #v0
                jsr     VWrite
                bcs     st_x
                dec     p,pcr
                bne     sw_l
                ldx     #v0
                jsr     VFlush
                ldu     #512            ; back, through v1
sg_l            lda     <v1P+2
                eora    <v1P+1
                pshs    a
                ldx     #v1
                jsr     VGetByte
                bcs     st_e
                cmpa    ,s+
                beq     sg_ok
                lbsr    st_bad
sg_ok           leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     sg_l
                lda     #33
                sta     p,pcr
sr_l            leax    buf,pcr
                stx     <r0
                ldd     #256
                std     <r1
                ldd     <v1P+1          ; (where this block starts)
                pshs    d
                ldx     #v1
                jsr     VRead
                puls    d
                bcs     st_x
                leax    buf,pcr         ; check it
                ldu     #256
sr_c            pshs    d
                eorb    ,s
                cmpb    ,x+
                beq     sr_ok
                lbsr    st_bad
sr_ok           puls    d
                addd    #1
                leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     sr_c
                dec     p,pcr
                bne     sr_l
                ldx     #v1
                jsr     VFlush
                andcc   #$FE
st_x            rts
st_e            leas    1,s
                orcc    #1
                rts
st_bad          pshs    d
                ldd     bad,pcr
                addd    #1
                std     bad,pcr
                puls    d,pc
; (0.561) The streams with no frame free, as beside the deskTop: h's pages
; kept mapped until VMMap finds no frame (or all four frames are held),
; then the stream test on a new handle of 4 pages (never written: each
; page gets a slot, its other pieces zeros) a 256-byte piece at a time.
; Then two bytes it never wrote must read 0: in page 0 (no slot at all)
; and at $7F00 (page 3, in its slot). Carry set, X the error.
nofr            clr     nm,pcr
nf_m            ldb     nm,pcr
                cmpb    #4
                bhs     nf_go
                lda     h,pcr
                jsr     VMMap
                bcs     nf_go
                inc     nm,pcr
                bra     nf_m
nf_go           lda     #4
                jsr     VMAlloc
                bcs     nf_x
                sta     h2,pcr
                sta     sh,pcr
                lbsr    streams
                bcs     nf_x
                lda     h2,pcr          ; never written: zeros
                sta     <v0H
                clr     <v0P
                ldd     #$0100
                std     <v0P+1
                bsr     nf_z
                bcs     nf_x
                ldd     #$7F00
                std     <v0P+1
                bsr     nf_z
                bcs     nf_x
                ldx     #v0
                jsr     VFlush
                lda     h2,pcr
                jsr     VMFree
nf_u            tst     nm,pcr          ; h's pages let go
                beq     nf_ok
                dec     nm,pcr
                lda     h,pcr
                ldb     nm,pcr
                ldx     #0
                jsr     VMUnmap
                bra     nf_u
nf_ok           andcc   #$FE
nf_x            rts
nf_z            ldx     #v0
                jsr     VGetByte
                bcs     nfz_x
                tsta
                beq     nfz_x
                lbsr    st_bad
                andcc   #$FE
nfz_x           rts

; The window registers (2026-11-03): page 0, then page 5 (the stream test
; did not touch them) in window 0; their first 256 bytes checked (page p,
; offset o: o + p), then let go. (One window: two at once need 16K of free
; pool, more than is left beside a program on a CoCo 2.)
windows         lda     #$FF
                sta     <w1
                sta     <w2
                sta     <w3
                clrb
                bsr     wn_one
                bcs     wn_x
                ldb     #5
                bsr     wn_one
                bcs     wn_x
                lda     #$FF
                sta     <w0
                jsr     VMSync
wn_x            rts
wn_one          pshs    b               ; B = a page of h: into window 0
                lda     h,pcr
                jsr     VMPage
                bcs     wo_x
                sta     <w0
                jsr     VMSync
                bcs     wo_x
                ldx     wAddr
                ldb     ,s
                bsr     wn_chk
                andcc   #$FE
wo_x            puls    b,pc
wn_chk          clra                    ; X = a window, B = its page
wnc_l           pshs    a,b
                addb    ,s
                cmpb    ,x+
                beq     wnc_ok
                lbsr    st_bad
wnc_ok          puls    a,b
                inca
                bne     wnc_l
                rts

; Far calls (2026-11-03): two segments in a new handle, written by VWrite:
; segment 0 at 0: SWI3 to segment 1 at $10, then INCA, RTS; segment 1 at
; $10: INCA, INCA, RTS. A far call to segment 0 with A = 40: 43 back,
; through a nested far call and the return into segment 0 again.
farcall         lda     #2
                jsr     VMAlloc
                bcs     fc_x
                sta     hc,pcr
                sta     vmCode
                sta     <v0H
                clr     <v0P
                ldd     #0
                std     <v0P+1
                leax    seg0,pcr
                ldd     #7
                bsr     fc_put
                bcs     fc_x
                ldd     #$2010
                std     <v0P+1
                leax    seg1,pcr
                ldd     #3
                bsr     fc_put
                bcs     fc_x
                ldx     #v0
                jsr     VFlush
                lda     #40
                andcc   #$FE
                swi3
                fcb     0
                fdb     0
                bcs     fc_x
                cmpa    #43
                beq     fc_ok
                lbsr    st_bad
fc_ok           lda     hc,pcr
                jsr     VMFree
                andcc   #$FE
fc_x            rts
fc_put          stx     <r0             ; X = bytes, D = how many
                std     <r1
                ldx     #v0
                jmp     VWrite
seg0            fcb     $11,$3F,1,$00,$10,$4C,$39
seg1            fcb     $4C,$4C,$39


; The sliding text (0.689): 12,000 bytes of a pattern (P: 0-250 over) put
; in 256 at a time (past one page: a split), read back; 600 bytes put in at
; 4,000 and taken out; 300 at the start and taken out; each time the whole
; read back and checked. Any difference counts in bad.
slide           leax    rec,pcr
                lda     #4
                jsr     SWOpen
                lbcs    sl_x
                clr     sv,pcr
                ldd     #12000
                std     rem,pcr
sa_l            ldd     rem,pcr         ; the pattern, appended
                lbeq    sa_d
                cmpd    #256
                bls     sa_1
                ldd     #256
sa_1            std     n,pcr
                lbsr    pfill
                lbsr    sins
                lbcs    sl_x
                ldd     rem,pcr
                subd    n,pcr
                std     rem,pcr
                bra     sa_l
sa_d            ldd     #0
                lbsr    pall            ; all of it P
                lbcs    sl_x
                ldd     #4000           ; 600 x $AA at 4,000
                lbsr    setpos
                lda     #$AA
                ldx     #600
                lbsr    cins
                lbcs    sl_x
                ldd     #0              ; P 4,000, $AA 600, P on from 4,000
                lbsr    setpos
                clr     sv,pcr
                ldd     #4000
                lbsr    pchk
                lbcs    sl_x
                lda     #$AA
                ldx     #600
                lbsr    cchk
                lbcs    sl_x
                ldd     #8000
                lbsr    pchk
                lbcs    sl_x
                ldd     #4000           ; out again
                lbsr    setpos
                ldd     #600
                lbsr    sdel
                lbcs    sl_x
                ldd     #0
                lbsr    pall
                lbcs    sl_x
                ldd     #0              ; 300 x $55 at the start
                lbsr    setpos
                lda     #$55
                ldx     #300
                lbsr    cins
                lbcs    sl_x
                ldd     #0
                lbsr    setpos
                lda     #$55
                ldx     #300
                lbsr    cchk
                lbcs    sl_x
                clr     sv,pcr
                ldd     #12000
                lbsr    pchk
                lbcs    sl_x
                ldd     #0
                lbsr    setpos
                ldd     #300
                lbsr    sdel
                lbcs    sl_x
                ldd     #0
                lbsr    pall
                lbcs    sl_x
                lda     rec+6,pcr       ; the length: 12,000
                bne     sl_b
                ldd     rec+7,pcr
                cmpd    #12000
                beq     sl_f
sl_b            lbsr    st_bad
sl_f            lbsr    slide2          ; (0.697) SWPack, SWLoad, saving
                bcs     sl_x
                lda     rec,pcr
                jsr     VMFree
                andcc   #$FE
sl_x            rts
; pall: D = 0: the position 0, all 12,000 P
pall            lbsr    setpos
                clr     sv,pcr
                ldd     #12000
; pchk: D bytes read from the position, each the next P
pchk            std     rem,pcr
pck_l           ldd     rem,pcr
                beq     pck_ok
                cmpd    #256
                bls     pck_1
                ldd     #256
pck_1           std     n,pcr
                lbsr    srd
                bcs     pck_x
                leax    buf,pcr
                ldy     n,pcr
pck_c           lda     ,x+
                cmpa    sv,pcr
                beq     pck_g
                lbsr    st_bad
pck_g           lbsr    pnext
                leay    -1,y
                cmpy    #0
                bne     pck_c
                ldd     rem,pcr
                subd    n,pcr
                std     rem,pcr
                bra     pck_l
pck_ok          andcc   #$FE
pck_x           rts
; cchk: X bytes read, each A
cchk            sta     cv,pcr
                stx     rem,pcr
cck_l           ldd     rem,pcr
                beq     pck_ok
                cmpd    #256
                bls     cck_1
                ldd     #256
cck_1           std     n,pcr
                lbsr    srd
                bcs     pck_x
                leax    buf,pcr
                ldy     n,pcr
cck_c           lda     ,x+
                cmpa    cv,pcr
                beq     cck_g
                lbsr    st_bad
cck_g           leay    -1,y
                cmpy    #0
                bne     cck_c
                ldd     rem,pcr
                subd    n,pcr
                std     rem,pcr
                bra     cck_l
; cins: X bytes of A put in at the position
cins            sta     cv,pcr
                stx     rem,pcr
cin_l           ldd     rem,pcr
                beq     pck_ok
                cmpd    #256
                bls     cin_1
                ldd     #256
cin_1           std     n,pcr
                leax    buf,pcr
                ldb     #0
                lda     cv,pcr
cin_f           sta     ,x+
                decb
                bne     cin_f
                bsr     sins
                bcs     pck_x
                ldd     rem,pcr
                subd    n,pcr
                std     rem,pcr
                bra     cin_l
; pfill: n bytes of P into buf
pfill           leax    buf,pcr
                ldy     n,pcr
pfl_l           lda     sv,pcr
                sta     ,x+
                bsr     pnext
                leay    -1,y
                cmpy    #0
                bne     pfl_l
                rts
pnext           lda     sv,pcr
                inca
                cmpa    #251
                blo     pnx_1
                clra
pnx_1           sta     sv,pcr
                rts
setpos          clr     rec+3,pcr
                std     rec+4,pcr
                rts
sins            leax    buf,pcr
                stx     <r0
                ldd     n,pcr
                std     <r1
                leax    rec,pcr
                jmp     SWInsert
srd             leax    buf,pcr
                stx     <r0
                ldd     n,pcr
                std     <r1
                leax    rec,pcr
                jsr     SWRead
                bcs     srd_x
                ldd     <r1             ; (all there)
                beq     srd_x
                lbsr    st_bad
                andcc   #$FE
srd_x           rts
sdel            std     <r1
                leax    rec,pcr
                jmp     SWDelete
sv              fcb     0
cv              fcb     0
rem             fdb     0
n               fdb     0

; (0.697) SWPack: the chunks after the edits merged (12,000 bytes: 2 at
; most), the text the same. SWLoad: "VLIR Test"'s record 2 (300 bytes,
; byte i = i AND 255) put in at 0; WriteRecord from the sliding text (r7 =
; $FFFF): record 2 written from position 300 (P 0-299), loaded again at
; the end and checked; record 2 written back from position 0 as it was.
slide2          leax    rec,pcr
                pshs    a
                lda     #1
                sta     stg,pcr
                puls    a
                jsr     SWPack
                lbcs    s2_x
                lda     rec+2,pcr       ; chunks in use
                cmpa    #2
                bls     s2_1
                lbsr    st_bad
s2_1            ldd     #0
                pshs    a
                lda     #2
                sta     stg,pcr
                puls    a
                lbsr    pall
                lbcs    s2_x
                leax    s_vlnm,pcr
                stx     <r0
                pshs    a
                lda     #3
                sta     stg,pcr
                puls    a
                jsr     OpenRecordFile
                lbcs    s2_x
                lda     #2
                jsr     PointRecord
                ldd     #0
                lbsr    setpos
                leax    rec,pcr
                pshs    a
                lda     #4
                sta     stg,pcr
                puls    a
                jsr     SWLoad
                lbcs    s2_c
                ldd     <r1
                cmpd    #300
                beq     s2_2
                lbsr    st_bad
s2_2            ldd     #0              ; i AND 255, then P
                lbsr    setpos
                pshs    a
                lda     #5
                sta     stg,pcr
                puls    a
                lbsr    ichk
                lbcs    s2_c
                clr     sv,pcr
                ldd     #12000
                pshs    a
                lda     #6
                sta     stg,pcr
                puls    a
                lbsr    pchk
                lbcs    s2_c
                ldd     #300            ; record 2 from 300: P 0-299
                lbsr    setpos
                pshs    a
                lda     #7
                sta     stg,pcr
                puls    a
                lbsr    wrec
                lbcs    s2_c
                lda     #2
                jsr     PointRecord
                ldd     #12300          ; loaded at the end
                std     rec+4,pcr
                lda     #0
                sta     rec+3,pcr
                leax    rec,pcr
                pshs    a
                lda     #8
                sta     stg,pcr
                puls    a
                jsr     SWLoad
                lbcs    s2_c
                ldd     #12300
                std     rec+4,pcr
                clr     rec+3,pcr
                clr     sv,pcr
                ldd     #300
                pshs    a
                lda     #9
                sta     stg,pcr
                puls    a
                lbsr    pchk
                lbcs    s2_c
                ldd     #0              ; back as it was
                lbsr    setpos
                lbsr    wrec
s2_c            pshs    cc,x
                jsr     CloseRecordFile
                puls    cc,x
s2_x            bcc     s2_r            ; (a failure: X = the step x 256 +
                tfr     x,d             ;   the error)
                lda     stg,pcr
                tfr     d,x
                orcc    #1
s2_r            rts
stg             fcb     0
; wrec: record 2 = 300 bytes from the position (WriteRecord, r7 = $FFFF)
wrec            lda     #2
                jsr     PointRecord
                ldd     #300
                std     <r2
                ldd     #$FFFF
                std     <r7
                leax    rec,pcr
                stx     <r6
                leax    buf,pcr
                stx     <r5
                jmp     WriteRecord
; ichk: 300 bytes read, byte i = i AND 255 (256, then 44)
ichk            ldd     #256
                bsr     ick_n
                bcs     ick_x
                ldd     #44
ick_n           std     n,pcr
                lbsr    srd
                bcs     ick_x
                leax    buf,pcr
                ldy     n,pcr
                clrb
ick_l           cmpb    ,x+
                beq     ick_g
                lbsr    st_bad
ick_g           incb
                leay    -1,y
                cmpy    #0
                bne     ick_l
                andcc   #$FE
ick_x           rts

; In-memory VLIR (0.684): "VLIR Test" (USER, made by tools/mkvlirt.py):
; record 0 code: INCA, a far call to record 1, INCA, RTS; record 1: INCA x
; 3, RTS; record 2: 300 data bytes, byte i = i AND 255. Loaded by
; VMLoadVLIR, record 0 far-called with A = 40: 45 back; the lengths 8, 4,
; 300; record 2's bytes through VMMap. Any difference counts in bad.
vlirt           leax    s_vlnm,pcr
                stx     <r0
                leax    vl_len,pcr
                stx     <r1
                jsr     VMLoadVLIR
                lbcs    vt_x
                sta     hc,pcr
                cmpb    #3
                beq     vt_1
                lbsr    st_bad
vt_1            ldd     vl_len,pcr
                cmpd    #8
                beq     vt_2
                lbsr    st_bad
vt_2            ldd     vl_len+2,pcr
                cmpd    #4
                beq     vt_3
                lbsr    st_bad
vt_3            ldd     vl_len+4,pcr
                cmpd    #300
                beq     vt_4
                lbsr    st_bad
vt_4            lda     vmCode
                pshs    a
                lda     hc,pcr
                sta     vmCode
                lda     #40
                andcc   #$FE
                swi3
                fcb     0
                fdb     0
                puls    b               ; (vmCode back; CC kept)
                stb     vmCode
                bcs     vt_x
                cmpa    #45
                beq     vt_5
                lbsr    st_bad
vt_5
        ifdef BIG
                lda     hc,pcr          ; record 2's bytes through the stream
                sta     <v1H            ;   registers (page 2: $4000 on)
                clr     <v1P
                ldd     #$4000
                std     <v1P+1
                ldu     #0
vt_sl           ldx     #v1
                jsr     VGetByte
                bcs     vt_x
                pshs    a
                tfr     u,d
                cmpb    ,s+
                beq     vt_s2
                lbsr    st_bad
vt_s2           leau    1,u
                cmpu    #300
                blo     vt_sl
                lda     hc,pcr
                jsr     VMFree
                andcc   #$FE
                rts
        endc
                lda     hc,pcr          ; record 2's bytes
                ldb     #2
                jsr     VMMap
                bcs     vt_x
                ldd     #0
vt_l            cmpb    ,y+
                beq     vt_6
                lbsr    st_bad
vt_6            addd    #1
                cmpd    #300
                blo     vt_l
                lda     hc,pcr
                ldb     #2
                ldx     #0
                jsr     VMUnmap
                lda     hc,pcr
                jsr     VMFree
                andcc   #$FE
vt_x            rts
s_vlnm          fcn     "VLIR Test"
vl_len          zmb     2*8

; D = a position (low 16 bits): buf = the 256 bytes from there
st_fill         leax    buf,pcr
                ldu     #256
stf_l           pshs    d
                eorb    ,s
                stb     ,x+
                puls    d
                addd    #1
                leau    -1,u
                cmpu    #0              ; (LEAU does not set Z)
                bne     stf_l
                rts

; D = 0..999 as 3 digits at X (spaces before)
dec3            pshs    d
                ldd     #$2020
                std     ,x
                ldd     ,s
                leax    3,x
dd_l            pshs    x
                ldx     #0              ; D / 10
dd_d            subd    #10
                bcs     dd_e
                leax    1,x
                bra     dd_d
dd_e            addd    #10+'0
                puls    y
                stb     ,-y
                tfr     x,d
                tfr     y,x
                cmpd    #0
                bne     dd_l
                puls    d,pc
dec3w           ldd     bad,pcr         ; the count, into "nnn bytes wrong"
                bra     dec3

dlg             fcb     DEF_DB_POS|1
                fcb     DBVARSTR,16,20
                fcb     a2
                fcb     DBVARSTR,16,36
                fcb     a3
                fcb     DBVARSTR,16,50
                fcb     a4
                fcb     OK,16,70
                fcb     0

s_title         fcn     "VM Test: pages, streams, windows, calls"
s_ok            fcn     "every byte came back right."
s_bad           fcn     "    bytes came back wrong!"
s_swap          fcn     "(pages went to extended memory)"
s_ealloc        fcn     "VMAlloc failed:"
s_emap          fcn     "No room: needs 48K of swap"  ; (0.6: was "48K extended?")
s_err           fcn     "error    "
s_estr          fcn     "Stream registers failed:"
s_ewin          fcn     "Window registers failed:"
s_efar          fcn     "Far call failed:"
s_evlir         fcn     "VLIR load failed:"
s_eup           fcn     "Upper area failed:"
s_eat           fcn     "A program failed:"
s_enofr         fcn     "Streams, no frame free, failed:"
hc              fcb     0
h               fcb     0
h2              fcb     0               ; (0.561) the no-frame test's handle,
sh              fcb     0               ;   the stream test's,
nm              fcb     0               ;   h's pages held mapped
p               fcb     0
bad             fdb     0
t_start         fdb     0
err             fdb     0


;----------------------------------------------------------------------
; upper (0.704; apps/vmupper.asm): two VM pages as task 1's $C000-$FEFF;
; up_code copied to its start through the stream v0 and run there by the
; gate's ucall. It writes and reads a word in the upper area, waits about
; half a second (the IRQ through the gate: the random seed moves), calls
; FillRam (a plain call) and IOCall IO_RGET (an inline byte) for a key
; that is not there. Each wrong result adds its number x 256 to bad. No
; MMU: nothing (carry clear).
;----------------------------------------------------------------------
upper           tst     mmuKind
                bne     up_go
                andcc   #$FE
                rts
up_go           lda     #2
                jsr     VMAlloc
                lbcs    up_x
                sta     uh,pcr
                clrb                    ; page 0's block (VMBlock), up_code
                jsr     VMBlock         ;   copied into it through the
                lbcs    up_x            ;   paging window
                orcc    #$50
                sta     WIN_TR
                leax    up_code,pcr
                ldy     #WIN_ADDR
                ldb     #up_cend-up_code
up_cp           lda     ,x+
                sta     ,y+
                decb
                bne     up_cp
                lda     win3            ; the window as it was
                sta     WIN_TR
                andcc   #$AF
                lda     uh,pcr
                clrb
                jsr     UpperMap
                lbcs    up_x
                stx     ucall,pcr
                leax    up_res,pcr      ; the results' place (below $C000)
                leay    s_upnm,pcr
                sty     ,x
                ldd     #$1111
                std     2,x
                std     7,x
                std     9,x
                jsr     [ucall,pcr]
                fdb     $C000
                leax    up_res,pcr
                ldd     2,x             ; 1: the word in the upper area
                cmpd    #$A55A
                beq     up_2
                ldd     #$100
                lbsr    up_bad
up_2            ldd     7,x             ; 2: interrupts went on
                cmpd    9,x
                bne     up_3
                ldd     #$200
                lbsr    up_bad
up_3            ldd     11,x            ; 3: FillRam
                cmpd    #$7777
                bne     up_3b
                ldd     17,x
                cmpd    #$7777
                beq     up_4
up_3b           ldd     #$300
                lbsr    up_bad
up_4            lda     4,x             ; 4: IOCall's carry and X
                cmpa    #1
                bne     up_4b
                ldd     5,x
                cmpd    #FILE_NOT_FOUND
                beq     up_5
up_4b           ldd     #$400
                lbsr    up_bad
up_5            lda     uh,pcr
                jsr     VMFree
                andcc   #$FE
up_x            rts
up_bad          addd    bad,pcr
                std     bad,pcr
                rts
uh              fcb     0
ucall           fdb     0
up_res          zmb     32              ; name, word, carry, X, random x 2,
                                        ;   FillRam's 8
s_upnm          fcn     "Test/None"
; up_code: run at $C000 in task 1 (position-independent), X = up_res
up_code         stx     up_px,pcr
                ldd     #$A55A          ; a word in the upper area, read back
                std     up_v,pcr
                ldd     #0
                std     up_v2,pcr
                ldd     up_v,pcr
                std     2,x
                ldd     k_ticks         ; interrupts meanwhile (k_ticks: the
                                        ;   seed, random, sticks at $D800)
                std     7,x
                ldx     #0
up_w            leax    -1,x
                bne     up_w
                ldx     up_px,pcr
                ldd     k_ticks
                std     9,x
                ldd     #8              ; a plain Kernal call: FillRam
                std     <r0
                tfr     x,d
                addd    #11
                std     <r1
                lda     #$77
                sta     <r2L
                jsr     FillRam
                ldy     up_px,pcr       ; an inline one: IOCall IO_RGET
                ldx     ,y
                leay    19,y
                ldb     #4
                jsr     IOCall
                fcb     15              ; (IO_RGET)
                tfr     cc,a
                anda    #1
                ldy     up_px,pcr
                sta     4,y
                stx     5,y
                rts
up_px           fdb     0
up_v            fdb     0
up_v2           fdb     0
up_cend

;----------------------------------------------------------------------
; atest (0.706; apps/vmatask.asm): seven VM pages as an A program's map
; ($2000-$FFFF, task 1, only $0000-$1FFF shared); at_code copied to its
; start and run there. It calls the Kernal by SWI2: FillRam and MoveData
; on its own memory (through the dispatcher's buffers), a call it may not
; make (refused: carry, X = $FF), GetRandom; it waits with interrupts on
; (k_ticks moves); it ends with its D: a bit for each thing wrong (0: all
; right). Here: carry set, X = $A000 + D if D is not 0. No MMU: nothing.
;----------------------------------------------------------------------
atest           tst     mmuKind
                bne     at_go
                andcc   #$FE
                rts
at_go           lda     #7
                jsr     VMAlloc
                lbcs    at_x
                sta     ah,pcr
                clr     at_i,pcr        ; its seven blocks
at_bl           lda     ah,pcr
                ldb     at_i,pcr
                jsr     VMBlock
                lbcs    at_x
                leax    at_bk,pcr
                ldb     at_i,pcr
                sta     b,x
                inc     at_i,pcr
                lda     at_i,pcr
                cmpa    #7
                blo     at_bl
                orcc    #$50            ; at_code into the first, at $2000
                lda     at_bk,pcr
                sta     WIN_TR
                leax    at_code,pcr
                ldy     #WIN_ADDR
                ldb     #at_cend-at_code
at_cp           lda     ,x+
                sta     ,y+
                decb
                bne     at_cp
                lda     win3
                sta     WIN_TR
                andcc   #$AF
                leax    at_bk,pcr       ; the map
                ldb     #0
                jsr     ATask
                bcs     at_x
                ldx     #$2000          ; run it
                ldb     #1
                jsr     ATask
                bcs     at_x
                std     at_d,pcr
                ldb     #2              ; out
                jsr     ATask
                lda     ah,pcr
                jsr     VMFree
                ldd     at_d,pcr
                beq     at_ok
                addd    #$A000
                tfr     d,x
                orcc    #1
                rts
at_ok           andcc   #$FE
at_x            rts
ah              fcb     0
at_i            fcb     0
at_bk           zmb     7
at_d            fdb     0
; at_code: run at $2000 in task 1 (position-independent); U: what went wrong
at_code         ldu     #0
                ldd     #8              ; FillRam: 8 bytes of $66 at $3000
                std     <r0
                ldd     #$3000
                std     <r1
                lda     #$66
                sta     <r2L
                swi2
                fdb     FillRam
                lda     $3000
                cmpa    #$66
                bne     ac_1
                lda     $3007
                cmpa    #$66
                beq     ac_2
ac_1            leau    1,u
ac_2            ldd     #$3000          ; MoveData: them to $C100 (the
                std     <r0             ;   Kernal's place in task 0)
                ldd     #$C100
                std     <r1
                ldd     #8
                std     <r2
                swi2
                fdb     MoveData
                lda     $C107
                cmpa    #$66
                beq     ac_3
                leau    2,u
ac_3            swi2                    ; a call it may not make
                fdb     EnterDeskTop
                bcc     ac_3b
                cmpx    #$FF
                beq     ac_4
ac_3b           leau    4,u
ac_4            ldd     <k_ticks        ; interrupts go on
                std     $3100
                ldx     #0
ac_w            leax    -1,x
                bne     ac_w
                ldd     <k_ticks
                cmpd    $3100
                bne     ac_5
                leau    8,u
ac_5            swi2                    ; a call with no pointers
                fdb     GetRandom
                tfr     u,d             ; the end: D what went wrong
                swi2
                fdb     0
at_cend

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
buf             equ     mod_end         ; 256 bytes (the module's memory)
rec             equ     mod_end+256     ; (0.689) the sliding text's record
