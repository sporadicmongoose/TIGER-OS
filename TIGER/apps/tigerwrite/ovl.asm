;----------------------------------------------------------------------
; overlay L (TigerWRITE 0.044; the sliding window's first step, on the VM
; Manager's sliding text, TIGER 0.699: SWLoad): the pages in memory. Called at
; open (sw_openh) and at a page turn (sw_turn), never from another
; overlay. sw_need set: the document's pages read from their records into
; a new sliding text, one after another, their lengths kept; else a page
; written since (sw_pend) put in it from the page buffer, in place of
; what it was. Anything failing: the sliding text given back, and the
; pages read from their records as before.
;----------------------------------------------------------------------
o_sw_main       tst     sw_need,pcr
                bne     swb_go
                lda     sw_pend,pcr     ; a page written: put in
                beq     sws_x
                deca
                pshs    a
                lbsr    sw_at           ; (X the record, D its old length)
                std     <r1
                beq     sws_i
                jsr     SWDelete
                bcs     sws_f
sws_i           ldx     gw_buf,pcr      ; its length now: to the end code,
sws_l           lda     ,x              ;   the codes' own bytes passed over
                beq     sws_e           ;   (as overlay B writes it)
                cmpa    #$11
                bne     sws_1
                leax    27,x
                bra     sws_l
sws_1           cmpa    #$17
                bne     sws_2
                leax    4,x
                bra     sws_l
sws_2           cmpa    #$10
                bne     sws_3
                leax    5,x
                bra     sws_l
sws_3           leax    1,x
                bra     sws_l
sws_e           leax    1,x
                tfr     x,d
                subd    gw_buf,pcr
                std     <r1
                pshs    d
                ldx     gw_buf,pcr
                stx     <r0
                ldx     sw_p,pcr
                jsr     SWInsert
                puls    d
                bcs     sws_f
                ldx     sw_p,pcr        ; its length kept
                leax    SWT,x
                pshs    d
                ldb     2,s
                lslb
                abx
                puls    d
                std     ,x
                leas    1,s
                clr     sw_pend,pcr
sws_x           rts
sws_f           leas    1,s
swb_f           lbra    sw_free

; built: every page from its record, in order
swb_go          lbsr    sw_free
                ldb     #2              ; its record and the lengths
                jsr     mm_alloc
                lbcs    swb_x
                stx     sw_p,pcr
                ldd     #512            ; (cleared: no page yet)
swb_z           clr     ,x+
                subd    #1
                bne     swb_z
                lbsr    gw_reopen
                bcs     swb_f
                lda     usedRecords
                cmpa    #61
                bls     swb_1
                lda     #61
swb_1           sta     swb_n,pcr
                adda    #2              ; 8K for each page and two more, or as
                cmpa    #64             ;   many as there are (half each time)
                bls     swb_o
                lda     #64
swb_o           ldx     sw_p,pcr
                pshs    a
                jsr     SWOpen
                puls    a
                bcc     swb_ok
                lsra
                cmpa    #2
                bhs     swb_o
                bra     swb_f
swb_ok          inc     sw_on,pcr       ; (open: given back if this fails)
                clr     swb_p,pcr
swb_l           lda     swb_p,pcr
                cmpa    swb_n,pcr
                bhs     swb_d
                jsr     PointRecord
                bcs     swb_f
                ldx     sw_p,pcr        ; read straight in (SWLoad, 0.697)
                jsr     SWLoad
                lbcs    swb_f
                ldd     <r1
                ldx     sw_p,pcr
                leax    SWT,x
                pshs    d
                ldb     swb_p,pcr
                lslb
                abx
                puls    d
                std     ,x
                inc     swb_p,pcr
                bra     swb_l
swb_d           clr     sw_need,pcr
                clr     sw_pend,pcr
swb_x           rts
swb_n           fcb     0
swb_p           fcb     0

; (0.045) CLEAR+arrows: the page's start and end, the line's
o_pgtop
                ldx     gw_buf,pcr
                lbsr    ed_norm
                stx     gw_cur,pcr
                lbra    ed_refresh
o_pgend
                ldx     gw_buf,pcr
epe_l           lbsr    ed_norm
                lda     ,x
                beq     epe_d
                cmpa    #$0C
                beq     epe_d
                leax    1,x
                bra     epe_l
epe_d           stx     gw_cur,pcr
                lbra    ed_refresh
o_lnbeg         lda     #KEY_LEFT       ; (stepped a character at a time
                ldb     #KEY_RIGHT      ;   until the cursor's line changes,
                bra     eln             ;   then one back)
o_lnend         lda     #KEY_RIGHT
                ldb     #KEY_LEFT
eln
                tst     gw_cs,pcr
                beq     onx
                std     eln_k,pcr
eln_l           lda     eln_k,pcr
                cmpa    #KEY_RIGHT
                bne     eln_1
                ldx     gw_cur,pcr      ; (the page's or paragraph's end:
                lda     ,x              ;   there)
                beq     onx
                cmpa    #$0C
                beq     onx
                cmpa    #$0D
                beq     onx
                bra     eln_2
eln_1           ldx     gw_cur,pcr      ; (the page's start: there)
                cmpx    gw_buf,pcr
                bls     onx
                lda     -1,x
                cmpa    #$0D
                beq     onx
eln_2           ldx     gw_cur,pcr
                stx     eln_p,pcr
                lda     gw_cy0,pcr
                sta     eln_y,pcr
                lda     eln_k,pcr
                lbsr    ed_key
                ldx     gw_cur,pcr
                cmpx    eln_p,pcr       ; (it did not move)
                beq     onx
                lda     gw_cy0,pcr
                cmpa    eln_y,pcr
                beq     eln_l
                lda     eln_k+1,pcr     ; another line: one back
                lbra    ed_key
eln_k           fdb     0
eln_p           fdb     0
eln_y           fcb     0
onx             rts
