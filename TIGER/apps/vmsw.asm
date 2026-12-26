; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vmsw.asm - the sliding text (SWOpen, SWRead, SWInsert, SWDelete, SWPack,
; SWLoad): a program's data in a VM handle's pages, the program holding only
; a small window of it. Split from the VM Manager (2026-12-26): with it the
; manager was over 8K, too big for its block on a MOOH or Color Computer 3.
; It calls the manager through the public stubs (VMAlloc, VRead, VWrite,
; VFlush) and its own k_VMNfIO, which reads or writes a stream with no frame
; taken from the pool. docs/virtual-memory.md.
;----------------------------------------------------------------------
                include "hw.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "ksyms.inc"
                include "vtsyms.inc"

                org     0

mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     vt_exports
                fdb     512             ; sw_tmp and sw_ld
mod_name        fcs     "VM Text"
vt_exports      fdb     sw_open,sw_read,sw_ins,sw_del
                fdb     sw_pack,sw_load

;----------------------------------------------------------------------
; Sliding text (0.689; 2026-11-22 Sliding" memory windows taken care of so that programs dont need so much
; ram"). A program's data - a document, a BASIC program's text, a story
; file - kept in a VM handle's 8K pages, the program holding only a small
; window of its own (what it reads with SWRead). The text is chunks in page
; order of the record's table: each chunk one page with 0-8K used; an
; insert shifts only its chunk's bytes (a full one split into a free page),
; a delete likewise (an emptied chunk's page freed). On a MOOH or CoCo 3
; the pages are blocks; on a stock 64K, swap (VM's own rules).
;
; The record (the program's, SW_TAB + 3 x pages bytes):
SW_H            equ     0               ;   the VM handle
SW_NP           equ     1               ;   its pages
SW_NC           equ     2               ;   chunks in use (1 up)
SW_POS          equ     3               ;   the position (3 bytes, high first)
SW_LEN          equ     6               ;   the length (3 bytes)
SW_TAB          equ     9               ;   NC chunks (page, used: 2 bytes),
                                        ;   then the NP - NC free pages
; SWOpen   X = a record, A = pages (1-64): an empty text, position 0
; SWRead   X = a record, r0 = where to, r1 = how many: copied from the
;          position on (r0 past them, the position + n; r1 = what was not
;          there: past the end)
; SWInsert X = a record, r0 = the bytes, r1 = how many: put in at the
;          position, the position past them
; SWDelete X = a record, r1 = how many: taken out at the position
; SWPack   X = a record (0.697): neighbouring chunks that fit in one page
;          merged, the pages freed (the text and the position as they were)
; SWLoad   X = a record (0.697): the open record file's current record
;          (PointRecord's) put in at the position, the position past it;
;          r1 = its length. Saving the other way: WriteRecord with r7 =
;          $FFFF (File Tools: r2 bytes from the position of the sliding
;          text at r6, through a 256-byte buffer of the program's at r5)
; Carry set, X = the error (INSUFF_SPACE: no page free). r0-r4 may change.
; The program's own stream register v1 is kept (borrowed inside).
;----------------------------------------------------------------------
sw_open         stx     sw_rec,pcr
                pshs    a
                jsr     k_VMAlloc       ; A = the handle
                puls    b
                bcs     swo_x
                ldu     sw_rec,pcr
                sta     SW_H,u
                stb     SW_NP,u
                lda     #1
                sta     SW_NC,u
                clra
                clrb
                std     SW_POS,u
                std     SW_POS+2,u      ; (POS 3, LEN 3: 6 bytes)
                std     SW_LEN+1,u
                ldb     SW_NP,u
                leax    SW_TAB,u        ; each page: (page, 0)
swo_l           sta     ,x+
                clr     ,x+
                clr     ,x+
                inca
                decb
                bne     swo_l
                andcc   #~CC_C
swo_x           rts

; the entry and exit of the others: the program's v1 kept
sw_in           stx     sw_rec,pcr
                ldd     v1
                std     sw_v1,pcr
                ldd     v1+2
                std     sw_v1+2,pcr
                ldd     <r0
                std     sw_buf,pcr
                ldd     <r1
                std     sw_cnt,pcr
                rts
sw_out          pshs    cc,x
                ldx     #v1
                jsr     k_VFlush        ; (its page written back)
                ldd     sw_v1,pcr
                std     v1
                ldd     sw_v1+2,pcr
                std     v1+2
                ldd     sw_buf,pcr
                std     <r0
                ldd     sw_cnt,pcr
                std     <r1
                puls    cc,x,pc

; SWRead
sw_read         bsr     sw_in
srd_l           ldd     sw_cnt,pcr
                beq     srd_ok
                lbsr    sw_loc
                bcs     srd_ok
                ldd     sw_u,pcr        ; this chunk's from the position
                subd    sw_o,pcr
                beq     srd_ok          ; (the end)
                cmpd    sw_cnt,pcr
                bls     srd_n
                ldd     sw_cnt,pcr
srd_n           std     sw_k,pcr
                clr     sw_wr,pcr
                ldd     sw_o,pcr
                ldx     sw_buf,pcr
                ldy     sw_k,pcr
                lbsr    sw_io
                bcs     srd_e
                ldd     sw_k,pcr
                lbsr    sw_step
                bra     srd_l
srd_ok          andcc   #~CC_C
srd_e           bra     sw_out
; sw_step: D bytes done: the buffer, the count, the position
sw_step         pshs    d
                addd    sw_buf,pcr
                std     sw_buf,pcr
                ldd     sw_cnt,pcr
                subd    ,s
                std     sw_cnt,pcr
                puls    d
sw_padd         ldu     sw_rec,pcr      ; the position + D
                addd    SW_POS+1,u
                std     SW_POS+1,u
                bcc     spa_x
                inc     SW_POS,u
spa_x           rts
; the length + D (sw_ladd) or - D (sw_lsub)
sw_ladd         ldu     sw_rec,pcr
                addd    SW_LEN+1,u
                std     SW_LEN+1,u
                bcc     sla_x
                inc     SW_LEN,u
sla_x           rts
sw_lsub         ldu     sw_rec,pcr
                pshs    d
                ldd     SW_LEN+1,u
                subd    ,s++
                std     SW_LEN+1,u
                bcc     sls_x
                dec     SW_LEN,u
sls_x           rts

; SWInsert
sw_ins          lbsr    sw_in
sin_l           ldd     sw_cnt,pcr      ; 256 at most a step
                beq     sin_ok
                cmpd    #256
                bls     sin_1
                ldd     #256
sin_1           std     sw_n,pcr
                lbsr    sw_loc
                bcs     sin_e
                ldd     sw_u,pcr        ; room in its chunk?
                addd    sw_n,pcr
                cmpd    #$2000
                bhi     sin_sp
sin_put         lbsr    sw_shup         ; [o,u) up by n, the bytes at o
                bcs     sin_e
                lda     #1
                sta     sw_wr,pcr
                ldd     sw_o,pcr
                ldx     sw_buf,pcr
                ldy     sw_n,pcr
                lbsr    sw_io
                bcs     sin_e
                ldy     sw_ent,pcr      ; its chunk the longer
                ldd     1,y
                addd    sw_n,pcr
                std     1,y
                ldd     sw_n,pcr
                lbsr    sw_ladd
                ldd     sw_n,pcr
                lbsr    sw_step
                bra     sin_l
sin_ok          andcc   #~CC_C
sin_e           lbra    sw_out
sin_sp          ldu     sw_rec,pcr      ; full: a free page
                lda     SW_NC,u
                cmpa    SW_NP,u
                lbhs    sin_full
                ldd     sw_o,pcr
                bne     sin_s2
                ldb     sw_c,pcr        ; at its start: a new empty chunk
                ldy     #0              ;   before it, the bytes there
                lbsr    sw_tins
                stb     sw_p,pcr
                stx     sw_ent,pcr      ; (the new chunk is the one)
                ldd     #0
                std     sw_u,pcr
                lbra    sin_put
sin_s2          ldb     sw_c,pcr        ; else split at o: [o,u) into a new
                incb                    ;   chunk after it
                ldy     sw_u,pcr
                pshs    y
                ldd     ,s
                subd    sw_o,pcr
                tfr     d,y
                ldb     sw_c,pcr
                incb
                lbsr    sw_tins         ; B = the new page
                stb     sw_f,pcr
                puls    y
                lbsr    sw_mvout        ; (p, [o,u)) -> (f, 0)
                bcs     sin_e
                ldy     sw_ent,pcr      ; the old chunk ends at o (sw_tins
                ldd     sw_o,pcr        ;   left it in place)
                std     1,y
                std     sw_u,pcr
                addd    sw_n,pcr        ; the bytes: at its end if they fit,
                cmpd    #$2000          ;   else at the new one's start
                lbls    sin_put
                leay    3,y
                sty     sw_ent,pcr
                lda     sw_f,pcr
                sta     sw_p,pcr
                ldd     1,y
                std     sw_u,pcr
                ldd     #0
                std     sw_o,pcr
                lbra    sin_put
sin_full        ldx     #INSUFF_SPACE
                orcc    #CC_C
                lbra    sw_out

; SWDelete
sw_del          lbsr    sw_in
sdl_l           ldd     sw_cnt,pcr
                beq     sdl_ok
                lbsr    sw_loc
                bcs     sdl_ok
                ldd     sw_u,pcr
                subd    sw_o,pcr
                beq     sdl_ok          ; (the end)
                cmpd    sw_cnt,pcr
                bls     sdl_1
                ldd     sw_cnt,pcr
sdl_1           std     sw_k,pcr
                lbsr    sw_shdn         ; [o+k,u) down to o
                bcs     sdl_e
                ldy     sw_ent,pcr
                ldd     1,y
                subd    sw_k,pcr
                std     1,y
                bne     sdl_n
                ldu     sw_rec,pcr      ; emptied: its page free (not the
                lda     SW_NC,u         ;   last chunk)
                cmpa    #1
                beq     sdl_n
                ldb     sw_c,pcr
                lbsr    sw_tdel
sdl_n           ldd     sw_k,pcr
                lbsr    sw_lsub
                ldd     sw_cnt,pcr
                subd    sw_k,pcr
                std     sw_cnt,pcr
                bra     sdl_l
sdl_ok          andcc   #~CC_C
sdl_e           lbra    sw_out

; SWPack (0.697)
sw_pack         lbsr    sw_in
                clr     sw_c,pcr
spk_l           ldu     sw_rec,pcr
                lda     sw_c,pcr
                inca
                cmpa    SW_NC,u
                lbhs    spk_ok
                ldb     sw_c,pcr        ; chunks c and c+1
                lda     #3
                mul
                leay    SW_TAB,u
                leay    d,y
                sty     sw_ent,pcr
                ldd     1,y
                std     sw_o,pcr        ; (where c+1's bytes go)
                addd    4,y
                cmpd    #$2000
                bhi     spk_n
                ldd     4,y
                std     sw_t,pcr
                ldd     #0
                std     sw_e,pcr
spk_m           ldd     sw_t,pcr        ; 256 at most a step
                subd    sw_e,pcr
                beq     spk_d
                cmpd    #256
                bls     spk_1
                ldd     #256
spk_1           std     sw_m,pcr
                ldy     sw_ent,pcr
                lda     3,y             ; from c+1
                sta     sw_p,pcr
                ldd     sw_e,pcr
                lbsr    sw_tread
                bcs     spk_x
                ldy     sw_ent,pcr
                lda     ,y              ; to c, after its bytes
                sta     sw_p,pcr
                ldd     sw_o,pcr
                addd    sw_e,pcr
                lbsr    sw_twrite
                bcs     spk_x
                ldd     sw_e,pcr
                addd    sw_m,pcr
                std     sw_e,pcr
                bra     spk_m
spk_d           ldy     sw_ent,pcr      ; c the longer, c+1 gone
                ldd     1,y
                addd    4,y
                std     1,y
                ldb     sw_c,pcr
                incb
                lbsr    sw_tdel
                lbra    spk_l           ; (c again: the next may fit too)
spk_n           inc     sw_c,pcr
                lbra    spk_l
spk_ok          andcc   #~CC_C
spk_x           lbra    sw_out

; SWLoad (0.697): the record's sectors read into sw_ld, each put in by
; SWInsert (its own v1 and r0-r1 kept, so ours are set each time)
sw_load         stx     sw_lr,pcr
                ldd     <r0
                std     sw_l0,pcr
                ldd     #0
                std     sw_ln,pcr
                tst     f_vlir_open
                beq     sld_no
                jsr     vr_ent
                bcs     sld_x
                ldd     vr_rel
                beq     sld_ok          ; (an empty record)
                jsr     vr_map
                bcs     sld_x
                std     sw_ll,pcr
                ldd     vr_len
                std     sw_lt,pcr
sld_l           ldd     sw_lt,pcr
                beq     sld_ok
                ldd     sw_ll,pcr
                leax    sw_ld,pcr
                jsr     rbf_read_lsn
                bcs     sld_x
                ldd     sw_ll,pcr
                addd    #1
                std     sw_ll,pcr
                ldd     sw_lt,pcr       ; this sector's bytes
                cmpd    #256
                bls     sld_1
                ldd     #256
sld_1           std     <r1
                pshs    d
                ldd     sw_lt,pcr
                subd    ,s
                std     sw_lt,pcr
                ldd     sw_ln,pcr
                addd    ,s++
                std     sw_ln,pcr
                leax    sw_ld,pcr
                stx     <r0
                ldx     sw_lr,pcr
                lbsr    sw_ins
                bcc     sld_l
                bra     sld_x
sld_no          ldx     #UNOPENED_VLIR
                orcc    #CC_C
                bra     sld_x
sld_ok          andcc   #~CC_C
sld_x           pshs    cc
                ldd     sw_l0,pcr
                std     <r0
                ldd     sw_ln,pcr
                std     <r1
                puls    cc,pc
sw_lr           fdb     0
sw_l0           fdb     0
sw_ln           fdb     0
sw_ll           fdb     0
sw_lt           fdb     0

; sw_loc: the position -> sw_c its chunk, sw_ent its entry, sw_p its page,
; sw_o the offset in it, sw_u its bytes. At the length: the last chunk's
; end. Carry set past it.
sw_loc          ldu     sw_rec,pcr
                lda     SW_POS,u
                sta     sw_rh,pcr
                ldd     SW_POS+1,u
                std     sw_rl,pcr
                clr     sw_c,pcr
                leay    SW_TAB,u
slc_l           lda     sw_c,pcr
                cmpa    SW_NC,u
                bhs     slc_e
                tst     sw_rh,pcr
                bne     slc_s
                ldd     sw_rl,pcr
                cmpd    1,y
                blo     slc_f
slc_s           ldd     sw_rl,pcr
                subd    1,y
                std     sw_rl,pcr
                bcc     slc_n
                dec     sw_rh,pcr
slc_n           leay    3,y
                inc     sw_c,pcr
                bra     slc_l
slc_e           tst     sw_rh,pcr       ; all passed: at the end exactly?
                bne     slc_b
                ldd     sw_rl,pcr
                bne     slc_b
                dec     sw_c,pcr
                leay    -3,y
                ldd     1,y
                std     sw_rl,pcr
slc_f           ldd     sw_rl,pcr
                std     sw_o,pcr
                lda     ,y
                sta     sw_p,pcr
                ldd     1,y
                std     sw_u,pcr
                sty     sw_ent,pcr
                andcc   #~CC_C
                rts
slc_b           ldx     #INV_PARAM
                orcc    #CC_C
                rts

; sw_tins: B = an index, Y = the bytes used -> a free page (the first after
; the chunks) made the chunk at B, those from B on moved up; B = its page.
; sw_ent re-pointed if it moved.
sw_tins         ldu     sw_rec,pcr
                pshs    b,y
                lda     SW_NC,u         ; the free page's entry: NC
                ldb     #3
                mul
                leax    SW_TAB,u
                leax    d,x
                lda     ,x              ; (its page)
                pshs    a
sti_l           ldb     1,s             ; entries NC-1 .. B up by 3
                lda     #3
                mul
                leay    SW_TAB,u
                leay    d,y
                pshs    y
                cmpx    ,s++
                bls     sti_d
                ldd     -3,x
                std     ,x
                lda     -1,x
                sta     2,x
                leax    -3,x
                bra     sti_l
sti_d           puls    a               ; there: (page, used)
                sta     ,x
                ldd     1,s
                std     1,x
                inc     SW_NC,u
                ldb     ,s              ; (the old entry moved up by one if
                cmpb    sw_c,pcr        ;   it was at B or past it)
                bhi     sti_x
                ldy     sw_ent,pcr
                leay    3,y
                sty     sw_ent,pcr
sti_x           lda     ,x
                leas    3,s
                tfr     a,b
                rts
; sw_tdel: B = a chunk's index: its entry out, its page to the free ones
sw_tdel         ldu     sw_rec,pcr
                lda     #3
                mul
                leax    SW_TAB,u
                leax    d,x
                lda     ,x              ; (its page)
                pshs    a
                lda     SW_NC,u
                ldb     #3
                mul
                leay    SW_TAB,u
                leay    d,y             ; Y = the end of the chunks
std_l           leax    3,x
                pshs    x
                cmpy    ,s++
                bls     std_d
                ldd     ,x
                std     -3,x
                lda     2,x
                sta     -1,x
                bra     std_l
std_d           puls    a               ; the last chunk's place: its page,
                sta     -3,y            ;   free now
                dec     SW_NC,u
                rts

; sw_shup: in chunk sw_p, [sw_o, sw_u) up by sw_n (from its end down)
sw_shup         ldd     sw_u,pcr
                std     sw_e,pcr
ssu_l           ldd     sw_e,pcr
                subd    sw_o,pcr
                beq     ssu_ok
                cmpd    #256
                bls     ssu_1
                ldd     #256
ssu_1           std     sw_m,pcr
                ldd     sw_e,pcr
                subd    sw_m,pcr
                std     sw_e,pcr
                lbsr    sw_tread        ; (p, e) -> tmp
                bcs     ssu_x
                ldd     sw_e,pcr
                addd    sw_n,pcr
                lbsr    sw_twrite       ; tmp -> (p, e + n)
                bcs     ssu_x
                bra     ssu_l
ssu_ok          andcc   #~CC_C
ssu_x           rts
; sw_shdn: in chunk sw_p, [sw_o + sw_k, sw_u) down to sw_o
sw_shdn         ldd     sw_o,pcr
                addd    sw_k,pcr
                std     sw_e,pcr
ssd_l           ldd     sw_u,pcr
                subd    sw_e,pcr
                beq     ssu_ok
                cmpd    #256
                bls     ssd_1
                ldd     #256
ssd_1           std     sw_m,pcr
                ldd     sw_e,pcr
                lbsr    sw_tread
                bcs     ssu_x
                ldd     sw_e,pcr
                subd    sw_k,pcr
                lbsr    sw_twrite
                bcs     ssu_x
                ldd     sw_e,pcr
                addd    sw_m,pcr
                std     sw_e,pcr
                bra     ssd_l
; sw_mvout: (sw_p, [sw_o, Y)) to (sw_f, 0)
sw_mvout        sty     sw_t,pcr
                ldd     sw_o,pcr
                std     sw_e,pcr
smo_l           ldd     sw_t,pcr
                subd    sw_e,pcr
                beq     ssu_ok
                cmpd    #256
                bls     smo_1
                ldd     #256
smo_1           std     sw_m,pcr
                ldd     sw_e,pcr
                bsr     sw_tread
                bcs     ssu_x
                lda     sw_p,pcr        ; (the new page for the write)
                pshs    a
                lda     sw_f,pcr
                sta     sw_p,pcr
                ldd     sw_e,pcr
                subd    sw_o,pcr
                bsr     sw_twrite
                puls    a
                sta     sw_p,pcr
                lbcs    ssu_x
                ldd     sw_e,pcr
                addd    sw_m,pcr
                std     sw_e,pcr
                bra     smo_l
; sw_tread / sw_twrite: D = an offset in page sw_p: sw_m bytes to / from
; sw_tmp
sw_tread        clr     sw_wr,pcr
                bra     swt_g
sw_twrite       pshs    a
                lda     #1
                sta     sw_wr,pcr
                puls    a
swt_g           leax    sw_tmp,pcr
                ldy     sw_m,pcr
; sw_io: page sw_p, offset D, X = the buffer, Y = how many, sw_wr 0 read /
; 1 write: through v1 (the stream registers)
sw_io           pshs    d
                ldu     sw_rec,pcr
                lda     SW_H,u
                sta     v1H
                lda     sw_p,pcr        ; position = page x 8K + offset
                lsra
                lsra
                lsra
                sta     v1P
                lda     sw_p,pcr
                anda    #7
                lsla
                lsla
                lsla
                lsla
                lsla
                ora     ,s+
                sta     v1P+1
                puls    b
                stb     v1P+2
                stx     <r0
                sty     <r1
                lda     sw_wr,pcr       ; (0.697: no frames for it: on a 64K
                jmp     k_VMNfIO        ;   CoCo 2 they took the pool from File
                                        ;   Tools when saving)

sw_rec          fdb     0
sw_v1           fdb     0,0
sw_buf          fdb     0
sw_cnt          fdb     0
sw_n            fdb     0
sw_k            fdb     0
sw_m            fdb     0
sw_e            fdb     0
sw_t            fdb     0
sw_o            fdb     0
sw_u            fdb     0
sw_rl           fdb     0
sw_ent          fdb     0
sw_rh           fcb     0
sw_c            fcb     0
sw_p            fcb     0
sw_f            fcb     0
sw_wr           fcb     0

mod_end         equ     *
sw_tmp          equ     mod_end         ; the sliding text's 256
sw_ld           equ     mod_end+256     ; SWLoad's sector
