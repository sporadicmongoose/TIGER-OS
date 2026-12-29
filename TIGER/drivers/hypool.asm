; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; hypool.asm - "Memory Pool" (2026-12-29): programs' memory in the memory pool
; behind a HyFS volume (docs/hyfs.md, "The memory pool"), after the Kernal's
; banks. It answers the calls "HyFS Memory" answers for temporary files
; (drivers/hyfswrite.asm, HYMEM), so the VM Manager need not know which of the
; two it has. The volume itself is only read (its header): nothing here can
; change a file, a folder or the map.
;
; Called by the HyFS module (its +17: rv_hy): A = the call, U = its context,
; whose C_PB -> the caller's registers (0 A, 1 B, 2 X, 4 Y, 6 U), read and
; written back. Carry set, X = the error; INSUFF_SPACE also: no pool there.
;   4 HyTemp   -> B:X = a program's number (1-254); the first call since
;              start-up empties the pool
;   5 HyGrow   A = a record, B:X, Y = sectors: that many more, in one run with
;              the last if there is room behind it, else in one of their own,
;              else in smaller ones
;   6 HyRuns   A = a record, B:X, Y = a buffer, U = its room in runs -> U = the
;              runs: the first LSN (3), the sectors (3; bit 23: unwritten)
;   7 HyDel    B:X: all of it free
;
; The pool: units of 2K. Unit 0 is its table: sector 0 "POOL", 1, 0, the units
; (2); sectors 1-7 entries of 8 bytes, a run each: the program (0 free, $FF this
; one and all after it never used), record ($FF: the program's own, no run), the
; run's place in the record, the account (0: not kept yet), first unit (2),
; units (2).
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "memmap.inc"
                include "module.inc"
                include "geosvars.inc"

; the HyFS module's context, a drive's state (hyfsview.asm)
C_WR            equ     4
C_RD            equ     6
C_DS            equ     8
C_PB            equ     14
DS_TC           equ     16              ; 1: emptied since start-up
; the volume header
H_BANK          equ     $30             ; (4) the first sector behind the volume
H_BANKN         equ     $34             ; (2) and how many
KBANKS          equ     16*32           ; the Kernal's own, before the pool
; an entry
E_PRG           equ     0
E_REC           equ     1
E_SEQ           equ     2
E_ACC           equ     3
E_AT            equ     4
E_N             equ     6
E_LEN           equ     8
TSECS           equ     7               ; the table's sectors of entries

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     hp_exports
                fdb     256             ; (M_MEM: a sector, behind the module)
mod_name        fcs     "Memory Pool"
hp_exports      fdb     hp_main

hp_main         tsta                    ; (A = 0: the load alone)
                bne     hp_go
                andcc   #$FE
                rts
hp_go           sts     sp0,pcr
                sta     op,pcr
                ldd     C_WR,u
                std     p_wr,pcr
                ldd     C_RD,u
                std     p_rd,pcr
                ldd     C_DS,u
                std     p_ds,pcr
                ldx     C_PB,u
                stx     p_pb,pcr
                ldd     ,x              ; the call's: record, program
                sta     rec,pcr
                lda     3,x
                sta     prg,pcr
; where the pool is
                ldd     #0
                std     lsn0,pcr
                lbsr    get
                ldd     H_BANK,x
                bne     no_pool
                ldd     H_BANKN,x
                subd    #KBANKS
                bls     no_pool
                std     units,pcr       ; (sectors as yet)
                ldd     H_BANK+2,x
                beq     no_pool
                addd    #KBANKS
                bcs     no_pool
                std     lsn0,pcr
                addd    units,pcr
                bcs     no_pool
                clra
                lbsr    get
                ldd     ,x
                cmpd    #$504F          ; "POOL"
                bne     no_pool
                ldd     2,x
                cmpd    #$4F4C
                bne     no_pool
                ldd     units,pcr
                bsr     by8
                std     units,pcr
                cmpd    6,x             ; the table and the header agree
                bne     no_pool
                lda     4,x
                deca
                bne     no_pool
                lda     op,pcr
                suba    #4
                beq     temp
                deca
                lbeq    grow
                deca
                lbeq    runs
                deca
                lbeq    del
no_pool         ldx     #INSUFF_SPACE
err             lds     sp0,pcr         ; X = the error, from any depth
                orcc    #1
                rts
by8             lsra
                rorb
                lsra
                rorb
                lsra
                rorb
                rts
done            lds     sp0,pcr
                ldx     #0
                andcc   #$FE
                rts

;----------------------------------------------------------------------
; 4 HyTemp
temp            ldu     p_ds,pcr
                tst     DS_TC,u
                bne     tm_go
                leax    mod_end,pcr     ; the first since start-up: empty
                ldd     #$FFFF
tm_z            std     ,x++
                leay    mod_end+256,pcr
                pshs    y
                cmpx    ,s++
                blo     tm_z
                lda     #TSECS
tm_w            sta     sec,pcr
                lbsr    put
                lda     sec,pcr
                deca
                bne     tm_w
                ldu     p_ds,pcr
                inc     DS_TC,u
tm_go           clr     prg,pcr         ; the lowest number not in use
tm_n            inc     prg,pcr
                lda     prg,pcr
                inca
                beq     no_pool         ; (254 at once)
                leay    f_prg,pcr
                lbsr    scan
                bcs     tm_n
                ldd     #0              ; an entry holds it
                std     at,pcr
                std     n,pcr
                sta     seq,pcr
                lda     #$FF
                sta     rec,pcr
                lbsr    entry
                ldx     p_pb,pcr
                clra
                sta     1,x
                ldb     prg,pcr
                std     2,x
                bra     done
f_prg           lda     E_PRG,x
f_cmp           cmpa    prg,pcr
                beq     f_yes
f_no            andcc   #$FE
                rts
f_yes           orcc    #1
                rts

;----------------------------------------------------------------------
; 7 HyDel
del             tst     prg,pcr         ; (0 marks free ones)
                lbeq    done
                leay    f_del,pcr
                bsr     scan
                lbra    done
f_del           lda     E_PRG,x
                cmpa    prg,pcr
                bne     f_no
                clr     E_PRG,x
                inc     dirty,pcr
                bra     f_no

;----------------------------------------------------------------------
; the table's sector A read: X -> it; put: sector sec written
get             sta     sec,pcr
                bsr     g_at
                jsr     [p_rd,pcr]
                lbcs    err
                leax    mod_end,pcr
                rts
put             bsr     g_at
                jsr     [p_wr,pcr]
                lbcs    err
                rts
g_at            leax    mod_end,pcr
                clra
                ldb     sec,pcr
                addd    lsn0,pcr
                rts

; scan: the routine Y called with X = each entry that is or was used, until it
; sets the carry: then carry set, X its entry, its sector sec in memory. Carry
; clear: the end, X = the first entry never used (sec = TSECS+1: none). A
; sector the routine marked dirty is written back.
scan            sty     fn,pcr
                clr     dirty,pcr
                clra
sc_s            inca
                cmpa    #TSECS
                bls     sc_g
                sta     sec,pcr
                rts                     ; (carry clear: A > TSECS)
sc_g            bsr     get
                lda     #256/E_LEN
                sta     left,pcr
sc_e            lda     ,x
                inca
                beq     sc_end
                stx     ent,pcr
                jsr     [fn,pcr]
                ldx     ent,pcr
                bcs     sc_x
                leax    E_LEN,x
                dec     left,pcr
                bne     sc_e
                bsr     sc_put
                lda     sec,pcr
                bra     sc_s
sc_end          bsr     sc_put
                andcc   #$FE
sc_x            rts
sc_put          tst     dirty,pcr
                beq     sc_x
                clr     dirty,pcr
                pshs    x
                bsr     put
                puls    x,pc

;----------------------------------------------------------------------
; entry: a new one, from prg, rec, seq, at, n
entry           clr     acc,pcr
                leay    f_free,pcr
                bsr     scan
                bcs     en_1
                lda     sec,pcr
                cmpa    #TSECS
                lbhi    no_pool         ; (the table is full)
en_1            ldb     #E_LEN
                leay    prg,pcr
en_2            lda     ,y+
                sta     ,x+
                decb
                bne     en_2
                lbra    put
f_free          tst     E_PRG,x
                lbeq    f_yes
                lbra    f_no

; find: the run seq of the record: carry set, X its entry; clear: none
find            leay    f_run,pcr
                lbra    scan
f_run           ldd     E_PRG,x
                cmpd    prg,pcr         ; (rec follows it)
                lbne    f_no
                lda     E_SEQ,x
                cmpa    seq,pcr
                lbeq    f_yes
                lbra    f_no

; fits: at, n: carry clear, Z: the room is free. Carry set: not, X the
; entry in the way (0: past the pool's end)
fits            ldd     at,pcr
                addd    n,pcr
                bcs     ft_no
                std     end,pcr
                cmpd    units,pcr
                bhi     ft_no
                leay    f_over,pcr
                lbra    scan
ft_no           ldx     #0
                orcc    #1
                rts
f_over          tst     E_PRG,x         ; (a free one keeps its figures)
                lbeq    f_no
                ldd     E_AT,x          ; before the end, and its own end past
                cmpd    end,pcr         ;   the start
                lbhs    f_no
                addd    E_N,x
                cmpd    at,pcr
                lbls    f_no
                lbra    f_yes

;----------------------------------------------------------------------
; 5 HyGrow
grow            ldx     p_pb,pcr
                ldd     4,x
                lbeq    done
                addd    #7              ; units, rounded up
                rora
                rorb
                lsra
                rorb
                lsra
                rorb
                std     want,pcr
                std     n,pcr           ; is there so much at all? Else nothing
                leay    f_sum,pcr       ;   is touched
                lbsr    scan
                ldd     units,pcr       ; (the table's own is one)
                cmpd    n,pcr
                lbls    no_pool
                clr     seq,pcr         ; behind the record's last run?
gr_l            lbsr    find
                bcc     gr_e
                ldd     E_AT,x
                addd    E_N,x
                std     at,pcr
                inc     seq,pcr
                bne     gr_l
gr_e            ldd     want,pcr
                std     n,pcr
                lda     seq,pcr
                beq     gr_new
                lbsr    fits
                bcs     gr_new
                dec     seq,pcr
                lbsr    find
                ldd     E_N,x
                addd    n,pcr
                std     E_N,x
                lbsr    put
                lbra    done
f_sum           tst     E_PRG,x
                beq     f_no2
                ldd     n,pcr
                addd    E_N,x
                std     n,pcr
f_no2           andcc   #$FE
                rts
; runs of its own: all that is wanted, else half of it, and so on
gr_new          ldd     #1
                std     at,pcr
gr_f            lbsr    fits
                bcc     gr_ok
                cmpx    #0
                beq     gr_half
                ldd     E_AT,x          ; on, past what is in the way
                addd    E_N,x
                std     at,pcr
                bra     gr_f
gr_half         ldd     n,pcr
                lsra
                rorb
                std     n,pcr
                bne     gr_new
                lbra    no_pool         ; (too many pieces)
gr_ok           lbsr    entry
                inc     seq,pcr
                lbeq    no_pool
                ldd     want,pcr
                subd    n,pcr
                std     want,pcr
                lbeq    done
                cmpd    n,pcr
                bhs     gr_new
                std     n,pcr
                bra     gr_new

;----------------------------------------------------------------------
; 6 HyRuns
runs            clr     seq,pcr
ru_l            lbsr    find
                bcc     ru_e
                leau    ,x              ; (its entry)
                ldx     p_pb,pcr
                ldb     seq,pcr
                clra
                cmpd    6,x
                bhs     ru_full
                ldy     4,x
                ldd     E_AT,u
                bsr     mul8
                addd    lsn0,pcr
                clr     ,y+
                std     ,y++
                ldd     E_N,u
                bsr     mul8
                std     1,y
                lda     #$80            ; (not written yet)
                sta     ,y
                leay    3,y
                sty     4,x             ; (given back below)
                inc     seq,pcr
                bra     ru_l
ru_full         bsr     ru_u
                ldx     #BFR_OVERFLOW
                lbra    err
ru_e            bsr     ru_u
                tstb
                lbne    done
                ldx     #INV_RECORD     ; no such record
                lbra    err
; U = the runs; Y as it was
ru_u            ldx     p_pb,pcr
                ldb     seq,pcr
                clra
                std     6,x
                lda     #6
                mul
                pshs    d
                ldd     4,x
                subd    ,s++
                std     4,x
                ldb     seq,pcr
                rts
mul8            lslb
                rola
                lslb
                rola
                lslb
                rola
                rts

sp0             fdb     0
p_wr            fdb     0
p_rd            fdb     0
p_ds            fdb     0
p_pb            fdb     0
lsn0            fdb     0               ; the pool's first sector
units           fdb     0               ; and its units
want            fdb     0
end             fdb     0
fn              fdb     0
ent             fdb     0
op              fcb     0
sec             fcb     0
left            fcb     0
dirty           fcb     0
prg             fcb     0               ; (these eight in an entry's order)
rec             fcb     0
seq             fcb     0
acc             fcb     0
at              fdb     0
n               fdb     0
                fcb     0,0,0           ; (the module's CRC)
mod_end         equ     *
