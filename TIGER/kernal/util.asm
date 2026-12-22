; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; util.asm - GEOS memory and string utility calls (high part)
;
; Specs: ~/refs/geodocs/geotech.txt, 1-102 to 1-110. The reference gives
; C64 zero-page addresses for the pseudo-registers ($02-$03 for r0 and so
; on); on TIGER r0 sits at $00 (include/geosregs.inc), so the register
; NAMES carry over but the addresses do not.
;
; Inline data after a JSR is in 6809 byte order (words high byte first),
; as everywhere else in memory on TIGER.
;
; Registers: A, B, X, Y may be changed; U and the pseudo-registers used
; as inputs are preserved.
;----------------------------------------------------------------------

;----------------------------------------------------------------------
; MoveData: r0 = source, r1 = destination, r2 = length.
; Overlap-safe, as GEOS promises: when the destination lies above the
; source the copy runs back to front, so a block moved onto itself does
; not ripple. Nothing happens for a length of zero.
;----------------------------------------------------------------------
k_MoveData      pshs    u
                ldx     <r2             ; length
                beq     utmv_out
                ldu     <r0             ; source
                cmpu    <r1             ; unsigned: addresses
                bhs     utmv_fwd          ; source at or above destination

                ldd     <r0             ; destination above source: start
                addd    <r2             ;   at the far end of both blocks
                tfr     d,u             ;   and walk backwards
                ldd     <r1
                addd    <r2
                tfr     d,y
utmv_bwd          lda     ,-u
                sta     ,-y
                leax    -1,x            ; LEAX sets Z
                bne     utmv_bwd
                puls    u,pc

utmv_fwd          ldy     <r1
utmv_fl           lda     ,u+
                sta     ,y+
                leax    -1,x
                bne     utmv_fl
utmv_out          puls    u,pc

;----------------------------------------------------------------------
; ClearRam: r0 = length, r1 = address. Zero fill, as GEOS does it, by
; setting the fill byte and dropping into FillRam.
; FillRam:  r0 = length, r1 = address, r2L = byte.
;----------------------------------------------------------------------
k_ClearRam      clr     <r2L
                bra     k_FillRam

k_FillRam       pshs    u
                ldx     <r0             ; length
                beq     utfl_out
                ldu     <r1             ; address
                lda     <r2L            ; the byte
utfl_loop         sta     ,u+
                leax    -1,x
                bne     utfl_loop
utfl_out          puls    u,pc

;----------------------------------------------------------------------
; InitRam: r0 = address of a table of
;       fdb destination  fcb count  <count bytes>
; repeated, ended by a destination of $0000.
;----------------------------------------------------------------------
k_InitRam       pshs    u
                ldx     <r0
utir_next         ldu     ,x++            ; destination; LDU sets Z, $0000 ends
                beq     utir_out
                ldb     ,x+             ; how many values follow
                beq     utir_next
utir_copy         lda     ,x+
                sta     ,u+
                decb
                bne     utir_copy
                bra     utir_next
utir_out          puls    u,pc

;----------------------------------------------------------------------
; CopyString:  A = 0 into CopyFString.
; CopyFString: A = byte count, or 0 to copy up to and including a zero
;              byte. X and Y hold the ADDRESSES of two direct-page
;              pointers (the source and the destination). The pointers
;              themselves are left alone.
;----------------------------------------------------------------------
k_CopyString    clra
                bra     k_CopyFString

k_CopyFString   pshs    u,y,x
                tfr     a,b             ; B = count, 0 = zero-terminated
                ldu     ,x              ; source address
                ldy     ,y              ; destination address
                tstb
                beq     utcp_zl
utcp_fl          lda     ,u+
                sta     ,y+
                decb
                bne     utcp_fl
                puls    x,y,u,pc
utcp_zl          lda     ,u+
                sta     ,y+             ; STA sets Z from the byte stored
                bne     utcp_zl
                puls    x,y,u,pc

;----------------------------------------------------------------------
; CmpString:  A = 0 into CmpFString.
; CmpFString: A = byte count, or 0 to compare up to and including a zero
;             byte. X and Y as for CopyFString. Returns the Z flag set
;             when the blocks match. PULS without CC leaves Z alone.
;----------------------------------------------------------------------
k_CmpString     clra
                bra     k_CmpFString

k_CmpFString    pshs    u,y,x
                tfr     a,b
                ldu     ,x
                ldy     ,y
                tstb
                beq     utcm_zl
utcm_fl          lda     ,u+
                cmpa    ,y+
                bne     utcm_ne
                decb
                bne     utcm_fl
                bra     utcm_eq
utcm_zl          lda     ,u+
                cmpa    ,y+
                bne     utcm_ne
                tsta                    ; the terminating zero matched too
                bne     utcm_zl
utcm_eq          orcc    #CC_Z
                puls    x,y,u,pc
utcm_ne          andcc   #~CC_Z
                puls    x,y,u,pc

;----------------------------------------------------------------------
; Inline variants. The data sits after the JSR; the return address on
; the stack is stepped past it before the real call runs.
;   i_MoveData: fdb source, destination, length
;   i_FillRam:  fdb length, address  fcb byte
;----------------------------------------------------------------------
k_i_MoveData    ldx     ,s
                ldd     ,x++
                std     <r0
                ldd     ,x++
                std     <r1
                ldd     ,x++
                std     <r2
                stx     ,s              ; return past the data
                lbra    k_MoveData

k_i_FillRam     ldx     ,s
                ldd     ,x++
                std     <r0
                ldd     ,x++
                std     <r1
                lda     ,x+
                sta     <r2L
                stx     ,s
                lbra    k_FillRam

;----------------------------------------------------------------------
; CallRoutine: conditional jump to routine
; If X != 0, jumps to routine at X.
; If X == 0, checks D; if D != 0, jumps to routine at D.
; If D == 0, checks r0; if r0 != 0, jumps to routine at r0.
; If all are 0, returns.
;----------------------------------------------------------------------
k_CallRoutine
                cmpx    #0
                beq     cr_chk_d
                jmp     ,x
cr_chk_d        cmpd    #0
                beq     cr_chk_r0
                tfr     d,x
                jmp     ,x
cr_chk_r0       ldx     <r0
                beq     cr_done
                jmp     ,x
cr_done         rts

;----------------------------------------------------------------------
; DoInlineReturn: resume caller after inline parameter data
; A = number of inline parameter bytes to skip
; If returnAddress != 0, updates returnAddress and jumps to it.
; Else, adjusts return address on stack and returns.
;----------------------------------------------------------------------
k_DoInlineReturn
                ldx     returnAddress
                beq     dir_stack
                tfr     a,b
                clra
                addd    returnAddress
                tfr     d,x
                clr     returnAddress
                clr     returnAddress+1
                jmp     ,x
dir_stack       tfr     a,b
                clra
                addd    ,s
                std     ,s
                rts

;----------------------------------------------------------------------
; GetSerialNumber: return Kernal serial number in r0
;----------------------------------------------------------------------
k_GetSerialNumber
                ldd     #$5347          ; "SG" ('GS-09')
                std     <r0
                rts

;----------------------------------------------------------------------
; GetRandom: advance 16-bit pseudo-random seed in random ($014E)
; Returns pseudo-random byte in A
;----------------------------------------------------------------------
k_GetRandom     ldd     random
                addd    #1
                lslb
                rola
                bcc     rnd_no_carry
                addd    #$000F
                bra     rnd_store
rnd_no_carry    cmpd    #$FFF1
                blo     rnd_store
                subd    #$FFF1
rnd_store       std     random
                tfr     b,a             ; return byte in A
                rts

;----------------------------------------------------------------------
; CRC: compute CCITT 16-bit CRC of data at r0 for r1 bytes
; Output: r2 = CRC-16 checksum
; Destroyed: A, B, X, Y, r0, r1
;----------------------------------------------------------------------
k_CRC           pshs    u
                ldu     <r0             ; data pointer
                ldd     #$FFFF
                std     <r2             ; r2 = $FFFF
                ldy     <r1             ; count
                beq     crc_out
crc_byte        lda     ,u+             ; next data byte
                ldx     #8              ; 8 bits
crc_bit         clrb
                lsla                    ; Carry = data bit (1 or 0)
                adcb    #0              ; B = data bit
                lsl     <r2L            ; shift r2 left
                rol     <r2H            ; Carry = r2_MSB
                adcb    #0              ; B = data_bit + r2_MSB
                bitb    #1              ; test if (data_bit ^ r2_MSB) == 1
                beq     crc_skip_xor
                pshs    a
                ldd     <r2
                eora    #$10
                eorb    #$21
                std     <r2
                puls    a
crc_skip_xor    leax    -1,x
                bne     crc_bit
                leay    -1,y
                bne     crc_byte
crc_out         stu     <r0             ; r0 advanced past data
                ldd     #0
                std     <r1             ; r1 = 0
                puls    u,pc

;----------------------------------------------------------------------
; DShiftLeft: shift 16-bit word at (X) left by B bits (or Y bits)
;----------------------------------------------------------------------
k_DShiftLeft    pshs    b,y
                tstb
                bne     dsl_start
                tfr     y,d
                tstb
                beq     dsl_done
dsl_start       lsl     1,x
                rol     0,x
                decb
                bne     dsl_start
dsl_done        puls    y,b,pc

;----------------------------------------------------------------------
; DShiftRight: logical shift 16-bit word at (X) right by B bits (or Y bits)
;----------------------------------------------------------------------
k_DShiftRight   pshs    b,y
                tstb
                bne     dsr_start
                tfr     y,d
                tstb
                beq     dsr_done
dsr_start       lsr     0,x
                ror     1,x
                decb
                bne     dsr_start
dsr_done        puls    y,b,pc

;----------------------------------------------------------------------
; Dabs: absolute value of 16-bit word at (X)
;----------------------------------------------------------------------
k_Dabs          tst     0,x
                bmi     k_Dnegate
                rts

;----------------------------------------------------------------------
; Dnegate: negate 16-bit word at (X) in place: (X) = -(X)
;----------------------------------------------------------------------
k_Dnegate       ldd     #0
                subd    ,x
                std     ,x
                rts

;----------------------------------------------------------------------
; Ddec: decrement 16-bit word at (X): (X) = (X) - 1
; Sets Z flag if result is 0
;----------------------------------------------------------------------
k_Ddec          ldd     ,x
                subd    #1
                std     ,x
                rts

;----------------------------------------------------------------------
; BBMult: unsigned 8x8 -> 16-bit multiply
; X = destination word address (multiplicand)
; Y = source word address (multiplier)
; Stores 16-bit product at (X)
;----------------------------------------------------------------------
k_BBMult        pshs    x,y
                tfr     x,d
                bitb    #1
                beq     bbm_x_even
                leax    -1,x
                lda     1,x
                bra     bbm_x_done
bbm_x_even      lda     1,x
bbm_x_done      pshs    a
                tfr     y,d
                bitb    #1
                beq     bbm_y_even
                ldb     ,y
                bra     bbm_y_done
bbm_y_even      ldb     1,y
bbm_y_done      puls    a
                mul                     ; A * B -> D
                std     ,x
                puls    x,y,pc

;----------------------------------------------------------------------
; BMult: unsigned 16x8 -> 16-bit multiply
; X = destination word address (16-bit multiplicand)
; Y = multiplier address (8-bit multiplier)
; Clears high byte of Y, then performs DMult
;----------------------------------------------------------------------
k_BMult         tfr     y,d
                bitb    #1
                beq     bm_y_even
                clr     -1,y
                bra     k_DMult
bm_y_even       clr     ,y
                bra     k_DMult

;----------------------------------------------------------------------
; DMult: unsigned 16x16 -> 32-bit multiply
; X = destination word address (multiplicand)
; Y = source word address (multiplier)
; Stores lower 16 bits in (X) and r6, upper 16 bits in r7
;----------------------------------------------------------------------
k_DMult         pshs    u,y,x
                ; Normalize X and Y if odd
                tfr     x,d
                bitb    #1
                beq     dm_x_ev
                leax    -1,x
                stx     ,s
dm_x_ev         tfr     y,d
                bitb    #1
                beq     dm_y_ev
                leay    -1,y
                sty     2,s
dm_y_ev         leas    -4,s            ; 4 scratch bytes on stack: 0,s=p3, 1,s=p2, 2,s=p1, 3,s=p0
                clr     ,s
                clr     1,s
                clr     2,s
                clr     3,s

                ; X_L * Y_L -> p1:p0
                lda     1,x
                ldb     1,y
                mul
                std     2,s

                ; X_H * Y_L -> add to p2:p1
                lda     0,x
                ldb     1,y
                mul
                addd    1,s
                std     1,s
                bcc     dm_c1
                inc     ,s
dm_c1

                ; X_L * Y_H -> add to p2:p1
                lda     1,x
                ldb     0,y
                mul
                addd    1,s
                std     1,s
                bcc     dm_c2
                inc     ,s
dm_c2

                ; X_H * Y_H -> add to p3:p2
                lda     0,x
                ldb     0,y
                mul
                addd    ,s
                std     ,s

                ; r7 = p3:p2 (upper 16 bits)
                ldd     ,s
                std     <r7
                ; (X) = r6 = p1:p0 (lower 16 bits)
                ldd     2,s
                std     <r6
                ldx     4,s             ; saved normalized X
                std     ,x
                leas    4,s
                puls    x,y,u,pc

;----------------------------------------------------------------------
; Ddiv: unsigned 16 / 16 division
; X = destination word address (dividend)
; Y = source word address (divisor)
; Stores quotient in (X), remainder in r8
;----------------------------------------------------------------------
k_Ddiv          pshs    u,y,x
                ; Normalize X, Y if odd
                tfr     x,d
                bitb    #1
                beq     ddv_x_ev
                leax    -1,x
                stx     ,s              ; update saved X on stack
ddv_x_ev        tfr     y,d
                bitb    #1
                beq     ddv_y_ev
                leay    -1,y
                sty     2,s
ddv_y_ev
                ldd     #0
                std     <r8             ; remainder = 0
                ldb     #16             ; 16 bits
                pshs    b               ; loop counter at 0,s
ddv_loop
                ; shift dividend left: Carry = bit 15
                lsl     1,x
                rol     0,x
                ; shift Carry into remainder r8 (big-endian: r8L then r8H)
                rol     <r8L
                rol     <r8H
                ; compare remainder with divisor
                ldd     <r8
                subd    ,y
                blo     ddv_no_sub      ; r8 < divisor
                std     <r8             ; r8 >= divisor: save new remainder
                inc     1,x             ; set quotient bit 0
ddv_no_sub      dec     ,s              ; loop counter
                bne     ddv_loop
                leas    1,s             ; drop loop counter
                puls    x,y,u,pc

;----------------------------------------------------------------------
; DSdiv: signed 16 / 16 division
; X = dividend, Y = divisor
; Stores quotient in (X), remainder in r8
;----------------------------------------------------------------------
k_DSdiv         pshs    u,y,x
                ; Normalize X, Y if odd
                tfr     x,d
                bitb    #1
                beq     dsd_x_ev
                leax    -1,x
                stx     ,s
dsd_x_ev        tfr     y,d
                bitb    #1
                beq     dsd_y_ev
                leay    -1,y
                sty     2,s
dsd_y_ev
                lda     ,x              ; high byte of dividend
                eora    ,y              ; XOR with high byte of divisor
                pshs    a               ; save sign on stack (at 0,s)
                lbsr    k_Dabs          ; X = abs(dividend)
                exg     x,y
                lbsr    k_Dabs          ; Y = abs(divisor)
                exg     x,y
                bsr     k_Ddiv          ; unsigned divide
                puls    a               ; restore sign
                tsta
                bpl     dsd_done
                lbsr    k_Dnegate       ; negate quotient
dsd_done        puls    x,y,u,pc

;----------------------------------------------------------------------
; PutDecimal: format number in r0 at (r11, r1H)
; A = format flags:
;   bit 7: 1 = left justify, 0 = right justify
;   bit 6: 1 = suppress leading zeroes, 0 = show leading zeroes
;   bit 0-5: field width in pixels (if right justified)
; Output: r11, r1H updated
;----------------------------------------------------------------------
k_PutDecimal    pshs    u
                leas    -5,s            ; the digits, on the stack: PutChar
                tfr     s,u             ;   uses r4-r6, where they used to be
                sta     <r2L            ; format flags
                clr     <r3L            ; count of digits (0-5)
                clr     <r3H            ; total pixel width
                leay    pd_p10,pcr
pd_pow_loop     ldd     ,y++
                beq     pd_pow_done
                std     <r8             ; current divisor
                clr     <r2H            ; digit counter (0-9): not in B,
pd_sub          ldd     <r0             ;   which LDD/SUBD use (it printed
                subd    <r8             ;   ")/" for "112")
                blo     pd_sub_end
                std     <r0
                inc     <r2H
                bra     pd_sub
pd_sub_end      ldb     <r2H            ; B = digit
                bne     pd_keep
                ; Digit is 0: check if units place
                ldd     ,y              ; next entry in table
                beq     pd_keep         ; units digit is never suppressed
                ; Check bit 6 of format (suppress leading zeroes)
                lda     <r2L
                bita    #$40
                bne     pd_pow_loop     ; suppressed: skip digit
pd_keep         ldb     <r2H            ; (the digit again: the zero checks
                lda     <r2L            ;   loaded D: 600 printed "610")
                anda    #~$40
                sta     <r2L
                addb    #'0'            ; ASCII
                lda     <r3L
                stb     a,u
                inc     <r3L
                tfr     b,a
                pshs    y
                lbsr    k_GetCharWidth
                puls    y
                adda    <r3H
                sta     <r3H
                bra     pd_pow_loop

pd_pow_done     ; Right justification
                lda     <r2L
                bmi     pd_render       ; bit 7 set = left justify
                anda    #$3F            ; field width in pixels
                suba    <r3H            ; subtract total digits width
                blo     pd_render       ; already wider than field: no shift
                clrb
                exg     a,b             ; D = padding pixels
                addd    <r11
                std     <r11

pd_render       tst     <r3L
                beq     pd_out
                clrb
pd_print_loop   lda     b,u
                pshs    b,u
                lbsr    k_PutChar
                puls    u,b
                incb
                cmpb    <r3L
                blo     pd_print_loop
pd_out          leas    5,s
                puls    u,pc

pd_p10          fdb     $2710,$03E8,$0064,$000A,$0001,$0000

;----------------------------------------------------------------------
; REU stubs (StashRAM, FetchRAM, SwapRAM, VerifyRAM, DoRAMOp)
; No-op on standard CoCo: clear Carry, X = 0, B = 0, rts
;----------------------------------------------------------------------
k_StashRAM
k_FetchRAM
k_SwapRAM
k_VerifyRAM
k_DoRAMOp       clrb
                ldx     #0
                andcc   #~CC_C
                rts

; sf_load (0.565): the system font from the file "System Font" (found as
; TIGER Prefs is) into SYSFONT, then in use. Not there: the font area is
; left as it is
sf_load         ldx     #sf_file
                stx     <r6
                lbsr    k_FindFile
                bcs     sfl_x
                ldd     #SYSFONT_SZ
                std     <r2
                ldx     #SYSFONT
                tst     sf_inb          ; (0.683) a MOOH or CoCo 3: into the
                beq     sfl_r           ;   fonts' block 0 through the window
                lbsr    sf_map
                ldx     #SF_WIN
sfl_r           stx     <r7
                lbsr    k_ReadFile
                lbsr    sf_unmap
                lbra    k_UseSystemFont
sfl_x           rts
sf_file         fcn     "System Font"

; sv_rst_h (0.568): sv_reset's work. Every entry still on the stack goes
; through sv_drop1, so a split entry's pool pages are given back: a big
; window (Notepad's) over a deskTop that was let go left them taken when
; the deskTop was read again, and the UI Library no longer fitted
sv_rst_h        clr     sv_drop
svh_l           ldx     sv_sp
                cmpx    #SV_BUF
                beq     svh_x
                pshs    x
                lbsr    sv_drop1
                puls    x
                cmpx    sv_sp
                bne     svh_l           ; (no progress: a bad entry, stop)
svh_x           ldd     #0
                std     recoverVector
                ldd     #SV_BUF
                std     sv_sp
                clr     sv_drop
                clr     sv_xon
                rts

;----------------------------------------------------------------------
; Ambient sound (0.701; 2026-11-21: the three kinds of sound,
; after Dungeons of Daggorath's heartbeat; the Kernal list item 7): the
; CoCo's single-bit sound ($FF22 bit 1) turned over in the 60 Hz interrupt
; each time a pattern's count of 60ths runs out: each turn a click, so a
; heartbeat, a tick, a slow pulse. Under everything, on every machine:
; not the 6-bit DAC, so the joystick's reads do not clash with it (the
; software sound turns interrupts off: it pauses meanwhile). Set by the
; Sound Library's SN_AMBIENT (am_set), stopped at EnterDeskTop.
; am_set: X = up to 8 counts (1-255 60ths), 0 after the last (X = 0:
; none, silent).
;----------------------------------------------------------------------
AM_N            equ     8
am_set          pshs    cc,d,x,u
                orcc    #CC_I           ; (not while the interrupt reads it)
                clr     am_on
                lda     PIA1_DB         ; the bit low: no click left over
                anda    #$FD
                sta     PIA1_DB
                cmpx    #0
                beq     ams_x
                ldu     #am_pat
                ldb     #AM_N
ams_l           lda     ,x+
                sta     ,u+
                beq     ams_e
                decb
                bne     ams_l
                clr     ,u              ; (8 counts: the 0 after them)
ams_e           lda     am_pat
                beq     ams_x
                sta     am_c
                clr     am_i
                inc     am_on
ams_x           puls    cc,d,x,u,pc
am_tick         tst     am_on
                beq     amt_x
                dec     am_c
                bne     amt_x
                lda     PIA1_DB         ; a click
                eora    #2
                sta     PIA1_DB
                ldx     #am_pat         ; the next count (back to the first
                ldb     am_i            ;   after the last)
                incb
                lda     b,x
                bne     amt_n
                clrb
                lda     ,x
amt_n           stb     am_i
                sta     am_c
amt_x           rts
am_on           fcb     0
am_i            fcb     0
am_c            fcb     0
am_pat          zmb     AM_N+1


;----------------------------------------------------------------------
; plat_init (2026-12-22; after mooh_init): platID and platCaps from what
; start-up found (mmuKind). The platform layer reads these, never the
; hardware.
;----------------------------------------------------------------------
plat_init       ldb     mmuKind
                ldx     #plat_tab
                lda     b,x
                sta     platCaps
                tfr     b,a
                ifdef   DRAGON
                ora     #PLAT_DRAGON
                endc
                sta     platID
                rts
plat_tab        fcb     0,PC_MMU|PC_TWO_TASKS|PC_CONST_RAM|PC_RAM_BANKS
                fcb     PC_MMU|PC_TWO_TASKS|PC_CONST_RAM|PC_RAM_BANKS|PC_GIME_VIDEO|PC_PALETTE|PC_FAST_CLOCK
