; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tbvar.asm - TigerBASIC's strings and arrays (2026-11-21; docs/
; tigerbasic-design.md, stage 3). Included after tbfloat.asm.
;
; The workspace, from low to high: the variables' slots (laid out by the
; compiler: a float 5 bytes, an integer 2, a string's descriptor 3, an
; array's slot 2), among them the temporary descriptors of the strings an
; expression makes; the arrays, from RT_ARBASE up to RT_ARTOP; free room;
; the strings, from RT_STBOT up to RT_STTOP.
;
; U points to the runtime's block (all the calls keep U):
RT_STTOP        equ     0               ; the string heap's top (not in it)
RT_STBOT        equ     2               ; its lowest byte in use
RT_ARBASE       equ     4               ; the arrays' start
RT_ARTOP        equ     6               ; their end (the next free byte)
RT_TMPLO        equ     8               ; the temporary descriptors: from
RT_TMPHI        equ     10              ;   here, up to (not) this
RT_SIZE         equ     12
;
; A string's descriptor: the length (0-255), then the address of its
; characters (2 bytes; anything when the length is 0). A string in the heap
; is its characters, then a 3-byte back-link: the length again and the
; address of the one descriptor that owns it (0: the string is dead). Each
; heap string has one owner, so the garbage collector (st_gc) is one pass
; from the top down, moving the live strings up over the dead and setting
; each owner's address anew. A string outside the heap (none yet: a
; constant is copied in) is left alone.
;
; An array: its slot holds its block's address (0: not made yet). The
; block: its type (0 float, 1 integer, 2 string), its number of dimensions,
; each dimension's size (bound + 1, 2 bytes), then the elements, zeroed (a
; float 0, an integer 0, an empty string). Arrays are made once and never
; move, so a string array's descriptors stay put for the heap's back-links.
;
; The calls (C = 1 on an error, A its code):
;   st_free   X = a descriptor: its string let go; the descriptor emptied
;   st_new    X = a descriptor, B = a length: room for a string of it
;             (the descriptor's old one is not let go); Y = its characters
;   st_assign X = the descriptor assigned to, Y = the one assigned from: a
;             temporary's string is handed over (no copy), else copied
;   st_cat    X = the result's descriptor, Y = a, D = the address of b's:
;             a + b (the result's descriptor not a or b)
;   st_mid    X = the result's descriptor, Y = the string's, A = the first
;             character (from 0), B = how many: as many as there are
;   st_cmp    X = a, Y = b: A = $FF, 0 or 1 as a <, = or > b, in the usual
;             order (character codes; a shorter string first)
;   st_gc     the heap compacted
;   ar_dim    X = an array's slot, A = its type, B = its number of
;             dimensions (1-255), Y = their upper bounds (2 bytes each)
;   ar_elem   X = an array's slot, A = its type (an array not made yet gets
;             0-10 in each dimension), B = the number of subscripts, Y =
;             them (2 bytes each): X = the element's address
;----------------------------------------------------------------------
FE_MEM          equ     5               ; out of memory
FE_SUB          equ     6               ; bad subscript
FE_REDIM        equ     7               ; redimensioned array
FE_LONG         equ     8               ; string too long

;---------------------------------------------------------------------- the heap
st_free         pshs    d,y
                lda     ,x
                beq     sfr_c
                ldy     1,x
                cmpy    RT_STBOT,u
                blo     sfr_c
                cmpy    RT_STTOP,u
                bhs     sfr_c
                ldb     ,x              ; the back-link: owner 0
                clra
                leay    d,y
                clr     1,y
                clr     2,y
sfr_c           clr     ,x
                clr     1,x
                clr     2,x
                puls    d,y,pc

; st_room: D = bytes wanted between the arrays and the strings; collected
; if there are not; C = 1, A = FE_MEM if there are still not
st_room         pshs    d
                bsr     srm_ck
                bcc     srm_ok
                bsr     st_gc
                ldd     ,s
                bsr     srm_ck
                bcc     srm_ok
                leas    2,s
                lda     #FE_MEM
                orcc    #1
                rts
srm_ok          puls    d
                andcc   #$FE
                rts
srm_ck          pshs    d
                ldd     RT_STBOT,u
                subd    ,s++
                bcs     srm_no
                cmpd    RT_ARTOP,u
                blo     srm_no
                andcc   #$FE
                rts
srm_no          orcc    #1
                rts

st_new          tstb
                bne     snw_1
                clr     ,x
                clr     1,x
                clr     2,x
                andcc   #$FE
                rts
snw_1           pshs    b
                clra
                addd    #3
                bsr     st_room
                bcs     snw_er
                ldb     ,s              ; the block below the lowest string
                clra
                addd    #3
                pshs    d
                ldd     RT_STBOT,u
                subd    ,s++
                std     RT_STBOT,u
                tfr     d,y
                ldb     ,s
                stb     ,x              ; the descriptor
                sty     1,x
                pshs    y               ; the back-link after the characters
                clra
                leay    d,y
                stb     ,y
                stx     1,y
                puls    y
                puls    b
                andcc   #$FE
                rts
snw_er          puls    b
                rts

st_gc           pshs    d,x,y
                leas    -4,s            ; 0 a block's foot, 2 its owner
                ldy     RT_STTOP,u      ; Y: the next block's top
                ldx     RT_STTOP,u      ; X: where the next live one goes
sgc_l           cmpy    RT_STBOT,u
                bls     sgc_e
                ldb     -3,y            ; the block: length + 3 bytes
                clra
                addd    #3
                std     ,s
                tfr     y,d
                subd    ,s
                std     ,s              ; its foot
                ldd     -2,y
                std     2,s
                bne     sgc_lv
                ldy     ,s              ; dead: passed over
                bra     sgc_l
sgc_lv          lda     ,-y             ; live: moved up to X
                sta     ,-x
                cmpy    ,s
                bhi     sgc_lv
                pshs    x               ; its owner told where it is
                ldx     4,s
                puls    d
                std     1,x
                tfr     d,x
                bra     sgc_l
sgc_e           stx     RT_STBOT,u
                leas    4,s
                puls    d,x,y,pc

; st_cpy: B bytes (1-255) from X to Y; X and Y left after them
st_cpy          lda     ,x+
                sta     ,y+
                decb
                bne     st_cpy
                rts

;---------------------------------------------------------------------- string operations
st_assign       pshs    x,y
                cmpx    2,s
                beq     sas_x
                cmpy    RT_TMPLO,u      ; from a temporary: handed over
                blo     sas_cp
                cmpy    RT_TMPHI,u
                bhs     sas_cp
                ldd     1,y             ; (if its string is in the heap: a
                cmpd    RT_STBOT,u      ;   literal points into the program,
                blo     sas_cp          ;   and is copied)
                cmpd    RT_STTOP,u
                bhs     sas_cp
                lbsr    st_free
                lda     ,y
                beq     sas_x
                sta     ,x
                ldd     1,y
                std     1,x
                ldb     ,y              ; the back-link to the new owner
                clra
                addd    1,y
                tfr     d,y
                stx     1,y
                ldy     2,s
                clr     ,y              ; the temporary emptied
                clr     1,y
                clr     2,y
                bra     sas_x
sas_cp          lbsr    st_free         ; copied
                ldb     ,y
                beq     sas_x
                lbsr    st_new          ; (may collect: the source's
                bcs     sas_er          ;   address read after)
                ldx     2,s
                ldb     ,x
                ldx     1,x
                lbsr    st_cpy
sas_x           andcc   #$FE
sas_er          puls    x,y,pc

st_cat          pshs    d,x,y           ; 0 b, 2 the result, 4 a
                lda     ,y
                ldx     ,s
                adda    ,x
                bcc     sct_1
                lda     #FE_LONG
                orcc    #1
                leas    2,s             ; (A, the error, kept)
                puls    x,y,pc
sct_1           ldx     2,s
                lbsr    st_free
                tfr     a,b
                lbsr    st_new
                bcs     sct_er
                ldx     4,s             ; a, then b (their addresses now)
                ldb     ,x
                beq     sct_2
                ldx     1,x
                lbsr    st_cpy
sct_2           ldx     ,s
                ldb     ,x
                beq     sct_x
                ldx     1,x
                lbsr    st_cpy
sct_x           andcc   #$FE
                puls    d,x,y,pc
sct_er          leas    2,s
                puls    x,y,pc

st_mid          pshs    d,x,y           ; 0 first, 1 count, 2 result, 4 src
                lda     ,y
                suba    ,s              ; those from the first on
                bls     smd_e
                cmpa    1,s
                bls     smd_1
                lda     1,s
smd_1           sta     1,s
                tsta
                beq     smd_e
                ldx     2,s
                lbsr    st_free
                tfr     a,b
                lbsr    st_new
                bcs     smd_er
                ldx     4,s
                ldx     1,x
                ldb     ,s
                abx
                ldb     1,s
                lbsr    st_cpy
                bra     smd_x
smd_e           ldx     2,s
                lbsr    st_free
smd_x           andcc   #$FE
                puls    d,x,y,pc
smd_er          leas    2,s
                puls    x,y,pc

st_cmp          pshs    x,y
                lda     ,x
                ldb     ,y
                pshs    d               ; 0 a's length, 1 b's
                cmpb    ,s
                bls     scm_1
                ldb     ,s              ; the shorter
scm_1           ldx     1,x
                ldy     1,y
                tstb
                beq     scm_ln
scm_l           lda     ,x+
                cmpa    ,y+
                bne     scm_d
                decb
                bne     scm_l
scm_ln          lda     ,s              ; the same so far: by length
                cmpa    1,s
scm_d           beq     scm_eq
                blo     scm_lt
                lda     #1
                bra     scm_x
scm_lt          lda     #$FF
                bra     scm_x
scm_eq          clra
scm_x           leas    2,s
                tsta
                puls    x,y,pc

;---------------------------------------------------------------------- arrays
; mu16: D = D x the 2 bytes at FT+2 (unsigned); C = 1 past 65535
mu16            std     <FT
                lda     <FT
                beq     mu_1
                lda     <FT+2
                bne     mu_ov
mu_1            lda     <FT
                ldb     <FT+3
                mul
                tsta
                bne     mu_ov
                stb     <FT+4
                lda     <FT+1
                ldb     <FT+2
                mul
                tsta
                bne     mu_ov
                addb    <FT+4
                bcs     mu_ov
                stb     <FT+4
                lda     <FT+1
                ldb     <FT+3
                mul
                adda    <FT+4
                bcs     mu_ov
                andcc   #$FE
                rts
mu_ov           orcc    #1
                rts

ar_esz          fcb     5,2,3           ; an element's size, by type

ar_dim          pshs    d,x,y           ; 0 type, 1 dims, 2 slot, 4 bounds
                ldd     ,x
                beq     adm_1
                lda     #FE_REDIM
                lbra    adm_er
adm_1           leas    -4,s            ; 0 elements, 2 the bytes (+4 above)
                ldd     #1
                std     ,s
                ldb     5,s             ; the elements: the sizes' product
adm_l           pshs    b
                ldd     ,y++
                bmi     adm_il
                addd    #1
                std     <FT+2
                ldd     1,s
                lbsr    mu16
                bcs     adm_mm
                std     1,s
                puls    b
                decb
                bne     adm_l
                ldb     4,s             ; x the element's size
                leax    ar_esz,pcr
                ldb     b,x
                clra
                std     <FT+2
                ldd     ,s
                lbsr    mu16
                bcs     adm_m2
                std     ,s
                ldb     5,s             ; + 2 + 2 a dimension
                clra
                lslb
                rola
                addd    #2
                addd    ,s
                bcs     adm_m2
                std     2,s
                lbsr    st_room
                bcs     adm_m3
                ldx     RT_ARTOP,u      ; the block
                ldd     4,s
                std     ,x++
                ldy     8,s             ; the sizes again
                ldb     5,s
adm_s           pshs    b
                ldd     ,y++
                addd    #1
                std     ,x++
                puls    b
                decb
                bne     adm_s
                ldd     ,s              ; the elements zeroed
                beq     adm_z
adm_zl          clr     ,x+
                subd    #1
                bne     adm_zl
adm_z           ldd     RT_ARTOP,u
                ldx     6,s
                std     ,x              ; the slot
                addd    2,s
                std     RT_ARTOP,u
                leas    4,s
                andcc   #$FE
                puls    d,x,y,pc
adm_il          puls    b
                leas    4,s
                lda     #FE_ILL
                bra     adm_er
adm_mm          puls    b
adm_m2          leas    4,s
                lda     #FE_MEM
                bra     adm_er
adm_m3          leas    4,s
adm_er          orcc    #1
                leas    1,s             ; A (the error) kept: B, X, Y back
                puls    b,x,y,pc

ar_elem         pshs    d,x,y           ; 0 type, 1 subscripts, 2 slot, 4 list
                ldd     ,x
                bne     ael_1
                ldb     1,s             ; not made: 0-10 in each dimension
                lbeq    ael_sb
                stb     <FT+5           ; (FT+5: ar_dim and mu16 leave it)
ael_10          ldx     #10
                pshs    x
                decb
                bne     ael_10
                tfr     s,y             ; the list of 10s
                bsr     ael_n2
                leax    d,s             ; the frame, above them
                lda     ,x
                ldb     1,x
                ldx     2,x
                lbsr    ar_dim
                bcc     ael_ok
                sta     <FT+4
                bsr     ael_n2
                leas    d,s
                lda     <FT+4
                bra     ael_er
ael_ok          bsr     ael_n2
                leas    d,s
                ldx     2,s
ael_1           ldx     ,x              ; X: the block
                lda     1,x
                cmpa    1,s
                bne     ael_sb
                leas    -3,s            ; 0 offset, 2 dimensions left
                clr     ,s
                clr     1,s
                sta     2,s
                ldy     7,s             ; the subscripts
                pshs    x
                leax    2,x             ; the sizes
ael_l           ldd     ,y++            ; 0 <= i < size
                bmi     ael_sx
                cmpd    ,x
                bhs     ael_sx
                pshs    d
                ldd     ,x++            ; offset = offset x size + i
                std     <FT+2
                ldd     4,s
                lbsr    mu16
                addd    ,s++
                std     2,s
                dec     4,s
                bne     ael_l
                puls    y               ; the block
                lda     ,y              ; x the element's size
                leay    ar_esz,pcr
                ldb     a,y
                clra
                std     <FT+2
                ldd     ,s
                lbsr    mu16
                std     ,s
                tfr     x,d             ; + the elements' start (X: past
                addd    ,s              ;   the sizes)
                tfr     d,x
                leas    3,s
                stx     2,s
                andcc   #$FE
                puls    d,x,y,pc
ael_sx          leas    5,s
ael_sb          lda     #FE_SUB
ael_er          orcc    #1
                leas    1,s             ; A (the error) kept
                puls    b,x,y,pc
ael_n2          ldb     <FT+5           ; D = 2 x the dimensions: the 10s'
                clra                    ;   bytes (used after the return)
                lslb
                rola
                rts
