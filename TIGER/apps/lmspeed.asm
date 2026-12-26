; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; lmspeed.asm - "Memory Speed" (2026-12-26): how the linear memory compares
; with plain RAM. Each phase reads or writes 8K, 16 times over, and then bumps
; `phase`; tools/check_speed.py takes RAM dumps at set times and finds when
; each phase ended. 1: plain RAM (lda ,x+); 2: the first pass through a
; big handle (every page faults in); 3: lm_ld, all 16 passes (8K held in the
; frames); 4: lm_st.
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "hw.inc"

KB              equ     3000
PASSES          equ     16

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256+9+32
mod_name        fcs     "Memory Speed"

app_start       lda     #'B'
                sta     mark,pcr
                lda     #'N'
                sta     mark+1,pcr
                lda     #'C'
                sta     mark+2,pcr
                lda     #'H'
                sta     mark+3,pcr
                ldd     #KB
                lbsr    lm_alloc
                lbcs    bad
                sta     h,pcr
                leau    ca,pcr
                ldx     #0
                lbsr    lm_open
                ldy     #PASSES         ; 1: plain RAM
sp_1            ldx     #$8000
sp_1b           lda     ,x+
                cmpx    #$A000
                bne     sp_1b
                leay    -1,y
                bne     sp_1
                inc     phase,pcr
                leau    ca,pcr          ; 2: one pass, every page faults in
                ldy     #1
                lbsr    reads
                inc     phase,pcr
                ldy     #PASSES         ; 3: the same 8K, now in the frames
                lbsr    reads
                inc     phase,pcr
                ldy     #PASSES         ; 4: writes
                lbsr    writes
                inc     phase,pcr
done            bra     done
bad             lda     #99
                sta     phase,pcr
                bra     done

reads           pshs    y
rd_p            ldx     #0
rd_l            pshs    x
                clrb
                lbsr    lm_ld
                puls    x
                leax    1,x
                cmpx    #$2000
                bne     rd_l
                ldy     ,s
                leay    -1,y
                sty     ,s
                bne     rd_p
                puls    y,pc

writes          pshs    y
wr_p            ldx     #0
wr_l            pshs    x
                clrb
                lda     #$5A
                lbsr    lm_st
                puls    x
                leax    1,x
                cmpx    #$2000
                bne     wr_l
                ldy     ,s
                leay    -1,y
                sty     ,s
                bne     wr_p
                puls    y,pc

mark            fcb     0,0,0,0
phase           fcb     0
h               fcb     0

                include "linmem.asm"

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
ca              equ     mod_end
