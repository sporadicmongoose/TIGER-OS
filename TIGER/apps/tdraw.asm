;----------------------------------------------------------------------
; tdraw.asm - the Display Manager (2026-12-22, item 2: TigerDraw and the
; Display manager's calls in one module; docs/TIGER-Design-Document.md,
; "No direct screen access"). Two ways in:
;   - the Kernal's TigerDraw stub (kernal/uidraw.asm), tkIx = $FF: A = a
;     script, B = its flags (td_main);
;   - the Kernal's IOCall, tkIx = $FE: read in "Display Calls" (dispcalls.asm,
;     iodisp.asm), whose calls, IOCall 96-125 (include/displib.inc: DM_BLIT
;     ... DM_VSYNC), it then makes itself.
; On a MOOH, and since 2026-12-29 on a Color Computer 3 with blocks enough, in
; block F of extended RAM; else in the pool, let go only when room is wanted
; and no full-screen mode is on (the Kernal's td_evict).
;
; TigerDraw (2026-12-20: out of the Kernal, its room freed).
; The Kernal keeps RoundBox and a stub (kernal/uidraw.asm); the stub loads
; this module on the first box drawn (a window library: on a MOOH or Color
; Computer 3 in block A beside File Tools, else in the pool, kept until
; room is wanted: the Kernal's dt_evict) and calls it with A = a script, B = its flags. Not
; loadable: the stub draws a plain box. The vector chrome's commands
; (docs/tigerdraw.md) join it here, where it has room to grow.
;
; Its scripts run as GraphicsString does (kernal/graph2.asm): commands
; 1-10 go to the Kernal's own (gs_table), TigerDraw's from 11 are here.
;----------------------------------------------------------------------
                include "config.inc"
                include "hw.inc"
                include "memmap.inc"
                include "draw3.inc"
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "aksyms.inc"
                include "theme.inc"

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     td_exports      ; (the "entry": the export table)
                fdb     0
mod_name        fcs     "Display Manager"
td_exports      fdb     dm_entry
g_lm            equ     $84             ; (the Kernal's drawing scratch, kernal/kvars.inc)
scrXMax         equ     $68             ;   and the screen's last dot (16 bits) and row: 255,
scrYMax         equ     $AE             ;   191, or a wider screen's (2026-12-28)
g_rm            equ     $85
g_cnt           equ     $86
g_tmp           equ     $87

; dm_entry: TigerDraw (tkIx $FF, every register as it came), or read in
; "Display Calls" (tkIx $FE: the Kernal's IOCall, before the first of 96-125;
; apps/dispcalls.asm; its descriptor dc_desc, memmap.inc). (2026-12-28) They
; are two modules: each fits a piece of 2K, and a stock 64K that only draws
; boxes keeps 8 pages, not 15. It goes with this one (td_evict), which stays
; while it is read (td_busy). (2026-12-29) The Kernal calls it itself: from
; here, with this one's block in the paging window, it didn't see a buffer in
; the caller's. In the window it must be in the Draw Library's block (dw_desc),
; which hands it buffers of its own; in the pool, anywhere
dm_entry        pshs    a
                lda     tkIx
                inca
                puls    a
                lbeq    td_main
                lda     td_desc+1       ; (MD_N: a window library where this is
                sta     dc_desc+1       ;   one, on a MOOH or Color Computer 3)
                leax    s_dcmod,pcr
                stx     dc_desc+2       ; (MD_NAME)
                lda     #$FF            ; loaded by a call that does nothing
                sta     tkIx
                inc     td_busy
                bsr     dme_1
                dec     td_busy         ; (the carry kept: X = the error)
                rts
dme_1           pshs    d,x,y,u         ; (md_go's stack)
                ldx     #dc_desc
                clrb
                jmp     md_go
s_dcmod         fcn     "Display Calls"

; r0 = a script: its commands to its 0 (as GraphicsString), r0 after it
gs_run          ldx     <r0
                lda     ,x+
                stx     <r0
                tsta
                beq     gsr_x
                cmpa    #TD_LAST
                bhi     gs_run          ; unknown: ignored
                cmpa    #TD_RECTS
                bhs     gsr_td
                deca                    ; 1-10: the Kernal's
                lsla
                ldy     #gs_table
                ldd     a,y
                jsr     d,y
                bra     gs_run
gsr_td          suba    #TD_RECTS       ; 11-: TigerDraw's
                lsla
                leay    td_table,pcr
                ldd     a,y
                jsr     d,y
                bra     gs_run
gsr_x           rts
td_table        fdb     td_rects-td_table,td_frame-td_table,td_grey-td_table
                fdb     td_if-td_table,td_call-td_table
                fdb     td_inv-td_table,td_bitmap-td_table,td_box-td_table
                fdb     td_line-td_table,td_pset-td_table,td_poly-td_table
                fdb     td_circ-td_table,td_tri-td_table,td_text-td_table
                fdb     td_meas-td_table,td_parm-td_table,td_padd-td_table
                fdb     td_ifp-td_table,td_asset-td_table

;----------------------------------------------------------------------
; TigerDraw (TIGER, 0.713): A = a script (TDS_*), B = its flags (what its
; TD_IF commands test), r2L/r2H rows, r3/r4 columns = the box its
; coordinates are measured from. r0, r2-r4 and the pattern are kept.
;----------------------------------------------------------------------
td_main         andb    #TDF_CALLER     ; (0.730) the caller's flags, bits 0-4;
                stb     td_fl,pcr           ;   bits 5-7 the screen's (TDF_*):
                ldb     #TDF_BW         ;   black and white unless the
                tst     vidCfg          ;   start-up box was answered on the
                bne     tdf_s           ;   artifact-colour screen
                ldb     k_artph         ;   ($FF: not answered)
                bmi     tdf_bw
                bne     tdf_b
                ldb     #TDF_ORA        ; phase 0: the $AA dots orange
                bra     tdf_s
tdf_b           ldb     #TDF_ORB        ; phase 1: the $55 dots orange
                bra     tdf_s
tdf_bw          ldb     #TDF_BW
tdf_s           orb     td_fl,pcr
                stb     td_fl,pcr
                pshs    d               ; (2026-12-22: A, the script, kept:
                lda     <r5L            ;   without it any P0 but 0 drew
                ldb     <r5H            ;   another script, so boxes went
                std     td_p,pcr        ;   missing since 0.779)
                lda     <r6L            ; (2026-12-20) the caller's P0-P3:
                ldb     <r6H            ;   r5L, r5H, r6L, r6H
                std     td_p+2,pcr
                puls    d
                ldx     <r0
                pshs    x
                ldx     <curPattern
                pshs    x
                ldx     <r3
                stx     rb_l,pcr
                ldx     <r4
                stx     rb_r,pcr
                ldx     <r2             ; (r2H, r2L)
                stx     rb_b,pcr
                bsr     td_run
                ldd     rb_l,pcr
                std     <r3
                ldd     rb_r,pcr
                std     <r4
                ldd     rb_b,pcr
                std     <r2
                puls    x
                stx     <curPattern
                puls    x
                stx     <r0
                andcc   #~CC_C          ; (drawn: the Kernal's stub falls back
                rts                     ;   to a plain box only when not loaded)

; A = a script: run it (as GraphicsString; r0 after it)
; (2026-12-30: 12 and up from the theme's extras, TH_SIZE behind it; a record
; older than version 4 isn't used)
td_run          pshs    a
                ldx     thmPtr
                beq     tdr_k
                ldb     TH_VER,x
                cmpb    #4
                blo     tdr_k
                cmpa    #TD_XT
                blo     tdr_4
                cmpa    #TD_NSX
                bhs     tdr_k
                bsr     td_ext
                bcs     tdr_k
                adda    #XT_SCR/2-TD_XT-TH_SCR/2
tdr_4           adda    #TH_SCR/2
                lsla
                ldd     a,x             ; its offset in the record
                beq     tdr_k
                leax    d,x
                leas    1,s
                bra     tdr_go
tdr_k           puls    a               ; else the Kernal's (none past these)
                cmpa    #TDS_FOCUS
                bls     tdr_k1
                lda     #TDS_FOCUS+1
tdr_k1          leax    td_kt,pcr
                ldb     a,x
                abx
tdr_go          stx     <r0
                lbra    gs_run

; X = the theme (its TH_VER) -> X = its extras; carry set: it has none. A kept
td_ext          ldb     TH_VER,x
                cmpb    #TH_VEREXT
                leax    TH_SIZE,x
                rts

; TD_CALL n: script n, then on
td_call         ldx     <r0
                lda     ,x+
                pshs    x
                bsr     td_run
                puls    x
                stx     <r0
                rts

; TD_IF mask, skip: past the next skip bytes unless a flag in mask is set
td_if           ldx     <r0
                ldd     ,x++
                anda    td_fl,pcr
                bne     tdi_x
                abx
tdi_x           stx     <r0
                rts

; TD_RECTS n, n rectangles: filled with the pattern
td_rects        ldx     <r0
                ldb     ,x+
                stx     <r0
                stb     rb_n,pcr
                beq     tdr_x
tdr_l           lbsr    td_r4
                bcs     tdr_n
                jsr     Rectangle
tdr_n           dec     rb_n,pcr
                bne     tdr_l
tdr_x           rts

; TD_FRAME a rectangle, a line byte: its frame ($AA dotted)
td_frame        lbsr    td_r4
                ldx     <r0
                lda     ,x+
                stx     <r0
                bcs     tdr_x
                jmp     FrameRectangle

; TD_GREY a rectangle, two masks (0.714): the dots of each mask's 1 bits
; made white, the first mask on even rows, the second on odd ($55,$AA: a
; checkerboard): a grey over what is there, a dimmed item (the screen's 1
; is white)
td_grey         lbsr    td_r4
                pshs    cc              ; (0.714) then its two masks: the dots
                ldx     <r0             ;   made white on even rows, on odd
                ldd     ,x++
                std     td_gm,pcr
                stx     <r0
                puls    cc
                bcs     tdr_x
                ldd     scrWidth        ; (2026-12-28) a screen with its own
                cmpd    #256            ;   driver: it does it
                beq     tdg_0
                ldd     td_gm,pcr
                jmp     D3_GREY
tdg_0           jsr     g_setbuf        ; (the screen drawn on)
                lda     <r2L            ; the pointer off those rows, held
                sta     <r11L           ;   until the main loop is idle
                ldb     <r2H
                jsr     m_hide
tdg_row         jsr     g_hsetup        ; X = the first byte, the edge masks
                lda     <r11L
                lsra
                lda     td_gm,pcr
                bcc     tdg_1
                lda     td_gm+1,pcr
tdg_1           sta     <g_tmp
                ldb     <g_cnt
                lda     <g_lm
tdg_b           anda    <g_tmp
                ora     ,x
                sta     ,x+
                decb
                bmi     tdg_n
                lda     #$FF
                tstb
                bne     tdg_b
                lda     <g_rm
                bra     tdg_b
tdg_n           lda     <r11L
                inc     <r11L
                cmpa    <r2H
                blo     tdg_row
                lda     <r2L            ; (2026-12-20: the rows to DvDirty)
                ldb     <r2H
                jmp     g_dirty

; TD_INVERT a rectangle (0.714): inverted (a selection, a solid button)
td_inv          lbsr    td_r4
                bcs     tdi_n
                jmp     InvertRectangle
tdi_n           rts

; TD_BITMAP x, y, w, h, w x h bytes (0.714): a 1-bit picture, its top left
; at x, y (from the box's edges), w bytes wide, h rows; a 1 bit is drawn
; black, a 0 bit left as it is
td_bitmap       lda     #$FF            ; (black)
                sta     td_bi,pcr
                ldx     <r0
                ldb     ,x+
                lbsr    rb_cx
                std     td_bx,pcr
                ldb     ,x+
                lbsr    rb_cy
                stb     <r11L
                ldd     ,x++
                sta     td_bw,pcr
                stb     td_bh,pcr
tdb_row         lda     td_bw,pcr
                sta     td_bc,pcr
                ldd     td_bx,pcr
                std     <r3
tdb_byte        lda     ,x+
                stx     <r0
                ldb     #8
tdb_bit         lsla
                pshs    d
                bcc     tdb_n
                ldd     <r3             ; (on the screen only)
                cmpd    scrWidth
                bhs     tdb_n
                lda     <r11L
                cmpa    scrHeight
                bhs     tdb_n
                lda     td_bi,pcr      ; (carry: black)
                lsla
                andcc   #~CC_N
                jsr     DrawPoint
tdb_n           ldd     <r3
                addd    #1
                std     <r3
                puls    d
                decb
                bne     tdb_bit
                ldx     <r0
                dec     td_bc,pcr
                bne     tdb_byte
                inc     <r11L
                dec     td_bh,pcr
                bne     tdb_row
                rts

; TD_ASSET n, x, y, ink (2026-12-30): the theme's picture n, from the extras
td_asset        ldx     <r0
                lda     ,x
                leay    4,x             ; (r0 after it)
                pshs    a,x,y
                ldx     thmPtr          ; (a script runs: there is one)
                lbsr    td_ext
                bcs     tda_x
                lda     ,s
                cmpa    XT_NAST,x
                bhs     tda_x
                ldy     1,s
                ldb     3,y             ; the ink
                stb     td_bi,pcr
                ldb     1,y
                lbsr    rb_cx
                std     td_bx,pcr
                ldb     2,y
                lbsr    rb_cy
                stb     <r11L
                ldd     XT_ASSETS,x
                leay    d,x
                ldb     ,s
                clra
                lslb
                ldd     d,y
                leax    d,x
                ldd     ,x++            ; its dots across, its rows
                stb     td_bh,pcr
                adda    #7
                lsra
                lsra
                lsra
                sta     td_bw,pcr
                lbsr    tdb_row
tda_x           puls    a,x,y
                sty     <r0
                rts

; TD_BOX a rectangle, radius, fill, frame (0.714; the UI side's note
;: a box with rounded
; corners in one pass down its rows. The radius in rows ($FF: half the
; height, a pill; at most 15); the fill a pattern number ($FF none; bit
; 7: its rows lined up with the box's top, not the screen); the frame a line
; byte (0 none). A shadow is a TD_BOX one down and right, filled black,
; drawn first.
td_box          lbsr    td_r4
                pshs    cc
                ldx     <r0
                ldd     ,x++
                sta     td_rad,pcr
                stb     td_fil,pcr
                lda     ,x+
                sta     td_frm,pcr
                stx     <r0
                puls    cc
                lbcs    tbx_x
tbx_go          ldd     <r3             ; (TD_CIRCLE joins here)
                std     tx_l,pcr
                ldd     <r4
                std     tx_r,pcr
                ldd     <r2             ; (r2H, r2L)
                std     tx_b,pcr
                suba    tx_t,pcr            ; the radius: at most half the
                inca                    ;   height, and 15
                lsra
                cmpa    #15
                bls     tbx_r1
                lda     #15
tbx_r1          cmpa    td_rad,pcr
                bhs     tbx_r2
                sta     td_rad,pcr
tbx_r2          lda     td_fil,pcr
                cmpa    #$FF
                beq     tbx_r3
                anda    #$7F
                jsr     SetPattern
tbx_r3          lda     tx_t,pcr
                sta     <r11L
tbx_row         lda     <r11L           ; d: the rows to the nearer edge
                suba    tx_t,pcr
                ldb     tx_b,pcr
                subb    <r11L
                pshs    b
                cmpa    ,s+
                bls     tbx_d
                tfr     b,a
tbx_d           sta     tx_d,pcr
                clr     tx_in,pcr
                clr     tx_e,pcr
                cmpa    td_rad,pcr
                bhs     tbx_m
                tfr     a,b
                lbsr    td_inset
                stb     tx_in,pcr
                stb     tx_e,pcr
tbx_m           ldb     tx_d,pcr
                beq     tbx_top         ; the top or bottom row
                cmpb    td_rad,pcr          ; the edge's run: from the inset to
                bhi     tbx_side        ;   the row before's inset - 1
                decb
                lbsr    td_inset
                decb
                cmpb    tx_e,pcr
                bls     tbx_side
                stb     tx_e,pcr
tbx_side        lda     td_frm,pcr
                beq     tbx_nf
                ldb     tx_in,pcr           ; the left run
                bsr     tbx_lx
                std     <r3
                ldb     tx_e,pcr
                bsr     tbx_lx
                bsr     tbx_hl
                ldb     tx_e,pcr            ; the right run
                bsr     tbx_rx
                std     <r3
                ldb     tx_in,pcr
                bsr     tbx_rx
                bsr     tbx_hl
                ldb     tx_e,pcr            ; the fill between
                incb
                bra     tbx_f
tbx_nf          ldb     tx_in,pcr
tbx_f           lda     td_fil,pcr
                cmpa    #$FF
                beq     tbx_n
                pshs    b
                bsr     tbx_lx
                std     <r3
                puls    b
                bsr     tbx_rx
                std     <r4
                cmpd    <r3
                blt     tbx_n
                bsr     tbx_pat
                jsr     HorizontalLine
                bra     tbx_n
tbx_top         ldb     tx_in,pcr           ; the whole row: the frame (or the
                bsr     tbx_lx          ;   fill, with none)
                std     <r3
                ldb     tx_in,pcr
                bsr     tbx_rx
                std     <r4
                lda     td_frm,pcr
                bne     tbx_t1
                lda     td_fil,pcr
                cmpa    #$FF
                beq     tbx_n
                bsr     tbx_pat
tbx_t1          jsr     HorizontalLine
tbx_n           lda     <r11L
                inc     <r11L
                cmpa    tx_b,pcr
                lblo    tbx_row
tbx_x           rts
tbx_hl          std     <r4             ; D = the right end: a frame run
                lda     td_frm,pcr
                jmp     HorizontalLine
tbx_lx          clra                    ; B -> D = the left + B
                addd    tx_l,pcr
                rts
tbx_rx          negb                    ; B -> D = the right - B
                sex
                addd    tx_r,pcr
                rts
; A = the fill pattern's byte for row r11L (bit 7 of the fill: its rows
; counted from the box's top; across, the screen's 8-dot columns: the UI
; "the box's left edge rounded to 8 dots")
tbx_pat         ldb     <r11L
                tst     td_fil,pcr
                bpl     tbp_s
                subb    tx_t,pcr
tbp_s           andb    #7
                ldx     <curPattern
                lda     b,x
                rts
; B = d (under the radius) -> B = the inset: r - the whole square root
; of r^2 - (r - d)^2
td_inset        lda     td_rad,pcr
                pshs    a               ; ,s: r
                negb
                addb    ,s              ; r - d
                tfr     b,a
                mul
                pshs    b               ; ,s: (r - d)^2, 1,s: r
                lda     1,s
                tfr     a,b
                mul
                subb    ,s+             ; r^2 - (r - d)^2
                stb     tx_v,pcr
                clra                    ; the root, counted up
tdn_l           inca
                pshs    a
                tfr     a,b
                mul                     ; (its square)
                tsta
                puls    a
                bne     tdn_x
                cmpb    tx_v,pcr
                bls     tdn_l
tdn_x           deca
                pshs    a
                ldb     1,s             ; r - the root
                subb    ,s+
                leas    1,s
                rts

;----------------------------------------------------------------------
; The vector chrome (2026-12-20, the UI side's): lines, dots, polylines,
; circles, filled triangles and text placed in the box. Points are coded
; as TD_RECTS' are (from an edge of the box); an ink byte is 0 for white,
; else black.
;----------------------------------------------------------------------

; A = an ink byte -> C set (black) or clear (white), N clear: DrawLine's
td_ink          tsta
                beq     tk_w
                andcc   #~CC_N
                orcc    #CC_C
                rts
tk_w            andcc   #~(CC_C|CC_N)
                rts

; TD_LINE x0, y0, x1, y1, ink: a line (Bresenham, the Kernal's DrawLine)
td_line         lbsr    td_r4
                pshs    cc
                ldx     <r0
                lda     ,x+
                stx     <r0
                puls    cc
                bcs     tl_x
                ldb     <r2L
                stb     <r11L
                ldb     <r2H
                stb     <r11H
                lbsr     td_ink
                jmp     DrawLine
tl_x            rts

; TD_PSET x, y, ink: one dot
td_pset         lbsr    tp_pt
                ldx     <r0
                lda     ,x+
                stx     <r0
                ldd     td_qx,pcr
                cmpd    <scrXMax
                bhi     tl_x
                std     <r3
                ldb     td_qy,pcr
                cmpb    <scrYMax
                bhi     tl_x
                stb     <r11L
                lda     -1,x
                lbsr     td_ink
                jmp     DrawPoint

; the next point in the script -> td_qx (16 bits), td_qy
tp_pt           ldx     <r0
                ldb     ,x+
                lbsr    rb_cx
                std     td_qx,pcr
                ldb     ,x+
                lbsr    rb_cy
                stb     td_qy,pcr
                stx     <r0
                rts

; TD_POLY n, ink, n points: lines joining them in turn (a tick: 3 points;
; close a shape by repeating the first). Points on the screen.
td_poly         ldx     <r0
                ldd     ,x++
                stx     <r0
                sta     rb_n,pcr
                stb     td_pc,pcr
                tsta
                beq     tpl_x
                lbsr     tp_pt
tpl_l           dec     rb_n,pcr
                beq     tpl_x
                ldd     td_qx,pcr       ; the last point
                std     td_px,pcr
                lda     td_qy,pcr
                sta     td_py,pcr
                lbsr     tp_pt           ; to the next
                ldd     td_px,pcr
                std     <r3
                lda     td_py,pcr
                sta     <r11L
                ldd     td_qx,pcr
                std     <r4
                lda     td_qy,pcr
                sta     <r11H
                lda     td_pc,pcr
                lbsr     td_ink
                jsr     DrawLine
                bra     tpl_l
tpl_x           rts

; TD_CIRCLE x, y, d, fill, frame: a circle d dots across (at most 31), its
; top left at x, y; the fill and frame as TD_BOX's (a radio button: d 9,
; fill 0, frame $FF; its dot: d 5, fill 1, frame $FF)
td_circ         lbsr    tp_pt
                ldx     <r0
                lda     ,x+
                deca
                sta     td_rad,pcr
                ldd     ,x++
                sta     td_fil,pcr
                stb     td_frm,pcr
                stx     <r0
                ldd     td_qx,pcr
                std     <r3
                ldb     td_rad,pcr
                clra
                addd    <r3
                cmpd    <scrXMax
                bhi     tc_x
                std     <r4
                lda     td_qy,pcr
                sta     <r2L
                adda    td_rad,pcr
                bcs     tc_x
                cmpa    <scrYMax
                bhi     tc_x
                sta     <r2H
                lda     #$FF            ; a pill's radius: half its height
                sta     td_rad,pcr
                lbra    tbx_go
tc_x            rts

; TD_TRI x, y, s, dir, ink: a filled triangle s rows deep, 2s-1 across,
; its bounding box's top left at x, y; dir 0 pointing up, 1 down, 2 left,
; 3 right (scroll arrows: s 4; a pop-up's: s 3, dir 1). On the screen.
td_tri          lbsr    tp_pt
                ldx     <r0
                ldd     ,x++
                sta     tx_d,pcr        ; s
                stb     tx_e,pcr        ; dir
                lda     ,x+
                sta     td_pc,pcr
                stx     <r0
                clr     tx_in,pcr       ; k: the row (or column) counted
                tst     tx_d,pcr
                beq     tt_x
tt_l            lda     tx_e,pcr
                cmpa    #2
                bhs     tt_v
                ldb     tx_in,pcr       ; up or down: row y + k,
                addb    td_qy,pcr
                stb     <r11L
                lbsr     tt_a            ;   from x + a
                clra
                pshs    d
                addd    td_qx,pcr
                std     <r3
                ldb     tx_d,pcr        ;   to x + 2s - 2 - a
                clra
                lslb
                rola
                subd    #2
                subd    ,s++
                addd    td_qx,pcr
                std     <r4
                lda     td_pc,pcr
                jsr     HorizontalLine
                bra     tt_n
tt_v            ldb     tx_in,pcr       ; left or right: column x + k,
                clra
                addd    td_qx,pcr
                std     <r4
                lbsr     tt_a            ;   from y + a
                pshs    b
                addb    td_qy,pcr
                stb     <r3L
                ldb     tx_d,pcr        ;   to y + 2s - 2 - a
                lslb
                subb    #2
                subb    ,s+
                addb    td_qy,pcr
                stb     <r3H
                lda     td_pc,pcr
                jsr     VerticalLine
tt_n            inc     tx_in,pcr
                lda     tx_in,pcr
                cmpa    tx_d,pcr
                blo     tt_l
tt_x            rts
; B = a, the inset of row k: s - 1 - k pointing up or left, else k
tt_a            ldb     tx_in,pcr
                lda     tx_e,pcr
                lsra
                bcs     tta_x
                negb
                addb    tx_d,pcr
                decb
tta_x           rts

; TD_TEXT x0, y, x1, mode, a string to its 0: text in the current font, its
; baseline on row y; mode bits 0-1: 0 from x0, 1 centred between x0 and
; x1, 2 ending at x1; bit 7 bold, bit 6 reversed (white on black). The
; width is measured first, so a label sits in the middle of its button.
td_text         lbsr    tp_pt           ; x0, y
                ldd     td_qx,pcr
                std     tx_l,pcr
                lda     td_qy,pcr
                sta     tx_t,pcr
                ldx     <r0
                ldb     ,x+             ; x1
                lbsr    rb_cx
                std     tx_r,pcr
                lda     ,x+
                sta     tx_e,pcr
                stx     <r0             ; (the string)
                lda     <currentMode
                pshs    a
                clra
                ldb     tx_e,pcr
                bpl     tx_1
                ora     #SET_BOLD
tx_1            bitb    #$40
                beq     tx_2
                ora     #SET_REVERSE
tx_2            sta     <currentMode
                ldx     <r0
                bsr     tx_w
                lda     tx_e,pcr
                anda    #3
                beq     tx_l0
                deca
                beq     tx_c
                ldd     tx_r,pcr        ; ending at x1
                subd    td_tw,pcr
                addd    #1
                bra     tx_go
tx_c            ldd     tx_r,pcr        ; centred: x0 + (x1 - x0 + 1 - w) / 2
                subd    tx_l,pcr
                addd    #1
                subd    td_tw,pcr
                asra
                rorb
                addd    tx_l,pcr
                bra     tx_go
tx_l0           ldd     tx_l,pcr
tx_go           std     <r11
                lda     tx_t,pcr
                sta     <r1H
                jsr     PutString       ; (r0 left after the string's 0)
                puls    a
                sta     <currentMode
                rts

; tx_w: X = a string -> td_tw = its width in the current font (tx_e bit 7:
; bold, a dot more a letter); X after its 0
tx_w            ldd     #0
                std     td_tw,pcr
tw_l            lda     ,x+
                beq     tw_x
                pshs    x
                jsr     GetCharWidth
                puls    x
                tfr     a,b
                clra
                tst     tx_e,pcr        ; (bold: a dot wider)
                bpl     tw_1
                incb
tw_1            addd    td_tw,pcr
                std     td_tw,pcr
                bra     tw_l
tw_x            rts

;----------------------------------------------------------------------
; Parameters (2026-12-20): P0-P3 come from the caller (r5L, r5H, r6L,
; r6H). In a coordinate, bits 0-6 = $40-$43 mean Pn from that edge: Pn
; in from the left or top, Pn in from the right or bottom (offsets are
; -60..63). They are bytes, 0-255; sums stop at 255.
;----------------------------------------------------------------------
; X -> a parameter's number byte: Y = its place (X after it)
tp_pn           ldb     ,x+
                andb    #3
                leay    td_p,pcr
                leay    b,y
                rts

; TD_MEASURE n, pad, string, 0: Pn = the string's width + 2 x pad (pad
; bit 7: bold), as TD_TEXT will draw it; a button's width from its label
td_meas         ldx     <r0
                bsr     tp_pn
                pshs    y
                lda     <currentMode    ; (as TD_TEXT measures: bold set)
                pshs    a
                lda     ,x+
                sta     tx_e,pcr
                anda    #$7F
                pshs    a
                clra
                tst     tx_e,pcr
                bpl     tm_1
                lda     #SET_BOLD
tm_1            sta     <currentMode
                bsr     tx_w
                stx     <r0
                puls    b
                puls    a
                sta     <currentMode
                clra
                lslb
                rola
                addd    td_tw,pcr
                tsta
                beq     tm_s
                ldb     #255
tm_s            stb     [,s++]
                rts

; TD_PARAM n, value: Pn = value (a default inside a script)
td_parm         ldx     <r0
                bsr     tp_pn
                lda     ,x+
                sta     ,y
                stx     <r0
                rts

; TD_PADD n, m: Pn = Pn + Pm (a scroll bar's thumb: top + length)
td_padd         ldx     <r0
                bsr     tp_pn
                ldb     ,x+
                andb    #3
                stx     <r0
                leax    td_p,pcr
                ldb     b,x
                addb    ,y
                bcc     tpa_s
                ldb     #255
tpa_s           stb     ,y
                rts

; TD_IFP n, skip: past the next skip bytes unless Pn is not 0 (a check
; that is on, a pressed button, a chosen row)
td_ifp          ldx     <r0
                bsr     tp_pn
                ldb     ,x+
                tst     ,y
                bne     tip_x
                abx
tip_x           stx     <r0
                rts

; the next rectangle in the script (x0, y0, x1, y1, each from an edge of
; the box: bit 7 the right or bottom, bits 0-6 a signed offset) -> r3,
; r2L, r4, r2H; C set when it is past the screen's right or bottom
td_r4           ldx     <r0
                ldd     <r0
                addd    #4
                std     <r0
                ldb     2,x
                bsr     rb_cx
                cmpd    <scrXMax
                bhi     td4_o
                std     <r4
                ldb     ,x
                bsr     rb_cx
                std     <r3
                ldb     3,x
                bsr     rb_cy
                cmpb    <scrYMax
                bhi     td4_o
                stb     <r2H
                ldb     1,x
                bsr     rb_cy
                stb     <r2L
                andcc   #~CC_C
                rts
td4_o           orcc    #CC_C
                rts

; B = a coded x -> D; a coded y -> B
rb_cx           bsr     rb_off
                bmi     rcx_r
                addd    rb_l,pcr
                rts
rcx_r           addd    rb_r,pcr
                rts
rb_cy           bsr     rb_off
                bmi     rcy_b
                addb    rb_t,pcr
                rts
rcy_b           addb    rb_b,pcr
                rts
; B = a code -> D = its offset; N = from the right or bottom. Bits 0-6
; $40-$43: parameter Pn, + from the left or top, - from the right or
; bottom (2026-12-20)
rb_off          pshs    b
                andb    #$7F
                subb    #$40
                cmpb    #3
                bhi     rbo_n
                pshs    x
                leax    td_p,pcr
                ldb     b,x
                puls    x
                clra
                tst     ,s
                bpl     rbo_x
                coma
                negb
                bne     rbo_x
                inca
                bra     rbo_x
rbo_n           ldb     ,s
                lslb
                asrb
                sex
rbo_x           tst     ,s+
                rts

rb_l            fdb     0
rb_r            fdb     0
rb_b            fcb     0               ; (r2H, then r2L: as ldd <r2)
rb_t            fcb     0
rb_n            fcb     0
td_fl           fcb     0
td_gm           fdb     0               ; (0.714) TD_GREY's masks
td_rad          fcb     0               ; (0.714) TD_BOX's
td_fil          fcb     0
td_frm          fcb     0
tx_l            fdb     0
tx_r            fdb     0
tx_b            fcb     0               ; (r2H, then r2L: as ldd <r2)
tx_t            fcb     0
tx_d            fcb     0
tx_in           fcb     0
tx_e            fcb     0
tx_v            fcb     0
td_bx           fdb     0               ; (0.714) TD_BITMAP's
td_bi           fcb     0
td_bw           fcb     0
td_bh           fcb     0
td_bc           fcb     0
td_qx           fdb     0               ; (vector chrome) a point read
td_qy           fcb     0
td_px           fdb     0               ;   and the last
td_py           fcb     0
td_pc           fcb     0               ;   the ink
td_tw           fdb     0               ;   TD_TEXT's width
td_p            fcb     0,0,0,0         ; (2026-12-20) P0-P3
                include "tdkernal.inc"  ; the Kernal's own scripts (tools/mkroundbox.py)

                fcb     0,0,0           ; CRC: tools/mkmod.py
mod_end         equ     *
