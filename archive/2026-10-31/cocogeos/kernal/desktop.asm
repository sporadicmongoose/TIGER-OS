;----------------------------------------------------------------------
; desktop.asm - TIGER DeskTop Application (Phase 3 Shell)
; CoCo 2 Level 1: 256x192 monochrome / artifact color
; Implementing the approved CoCo2-2line design canvas
;----------------------------------------------------------------------

                include "dticons.inc"

; DeskTop variables
dt_selected     fcb     $FF             ; $FF = none, 0..7 = selected slot
dt_file_count   fcb     0               ; number of files in fileTrScTab
dt_cur_page     fcb     0               ; 0 = page 1
dt_cur_drive    fcb     0               ; 0 = A, 1 = B
dt_drv_ix       fcb     0               ; drive being drawn, 0 = A
dt_drv_y        fcb     0               ; its icon's top row
dt_drv_lt       fcb     0,0             ; one-letter label, zero terminated
dt_clk_slot     fcb     0
dt_slot_x       fdb     0
dt_slot_y       fcb     0
dt_slot_col     fcb     0
dt_f_pat        fcb     0
dt_f_x0         fdb     0
dt_f_x1         fdb     0
dt_f_y0         fcb     0
dt_f_y1         fcb     0
dt_art_phase    fcb     0               ; 0 = Normal (Blue=$55), 1 = Inverted (Blue=$AA)
dt_chosen_phase fcb     0
dt_calib_start  fdb     0
dt_calib_timeout fdb    120
dt_name_buf     zmb     18
dt_page_buf     zmb     6
dt_files_buf    zmb     12
dt_free_sec     fdb     0
dt_used_px      fdb     0

; Initial draw of the DeskTop screen (called from k_start)
gtest
dt_draw_all
                ; 1. Desk surface: fill entire screen with Pattern 10 (Solid Artifact Blue on CoCo 2)
                lda     #10
                jsr     SetPattern
                clr     <r2L
                lda     #191
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle

                ; 2. Top Menu Bar chrome
                ; Menu bar background: white (x 0..213, y 0..12)
                clra
                jsr     SetPattern
                clr     <r2L
                lda     #12
                sta     <r2H
                ldd     #0
                std     <r3
                ldd     #213
                std     <r4
                jsr     Rectangle

                ; Horizontal dividing line at y = 12 (x 0..213)
                lda     #12
                sta     <r11L
                ldd     #0
                std     <r3
                ldd     #213
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                ; GEOS 4-square logo badge at x=4..8, y=4..8 (Pattern 34 Red, Pattern 10 Blue)
                ; Top-left: Pattern 34 (Red)
                lda     #34
                jsr     SetPattern
                lda     #4
                sta     <r2L
                lda     #5
                sta     <r2H
                ldd     #4
                std     <r3
                ldd     #5
                std     <r4
                jsr     Rectangle
                ; Top-right: Pattern 10 (Blue)
                lda     #10
                jsr     SetPattern
                ldd     #7
                std     <r3
                ldd     #8
                std     <r4
                jsr     Rectangle
                ; Bottom-left: Pattern 10 (Blue)
                lda     #7
                sta     <r2L
                lda     #8
                sta     <r2H
                ldd     #4
                std     <r3
                ldd     #5
                std     <r4
                jsr     Rectangle
                ; Bottom-right: Pattern 34 (Red)
                lda     #34
                jsr     SetPattern
                ldd     #7
                std     <r3
                ldd     #8
                std     <r4
                jsr     Rectangle

                ; Clock compartment at x 214..255, y 0..12
                clra
                jsr     SetPattern
                clr     <r2L
                lda     #12
                sta     <r2H
                ldd     #214
                std     <r3
                ldd     #255
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle

                ; Mini clock icon: 6x6 at x = 217, y = 3
                lda     #4
                sta     <r2L
                lda     #7
                sta     <r2H
                ldd     #217
                std     <r3
                ldd     #222
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                lda     #3
                sta     <r11L
                ldd     #218
                std     <r3
                ldd     #221
                std     <r4
                jsr     HorizontalLine
                lda     #8
                sta     <r11L
                jsr     HorizontalLine
                ; Clock hands
                lda     #5
                sta     <r11L
                ldd     #219
                std     <r3
                ldd     #220
                std     <r4
                jsr     HorizontalLine

                ; Clock time string "12:00" at x = 225, y = 9
                jsr     UseSystemFont
                ldd     #s_dt_time
                std     <r0
                ldd     #225
                std     <r11
                lda     #9
                sta     <r1H
                jsr     PutString

                ; 3. Main Desk Window chrome: x 2..217, y 16..138
                ; Window drop shadows: Pattern 1 (solid black)
                lda     #1
                jsr     SetPattern

                ; Window right shadow: x 218..219, y 18..140 (black)
                lda     #18
                sta     <r2L
                lda     #140
                sta     <r2H
                ldd     #218
                std     <r3
                ldd     #219
                std     <r4
                jsr     Rectangle

                ; Window bottom shadow: x 4..219, y 139..140 (black)
                lda     #139
                sta     <r2L
                lda     #140
                sta     <r2H
                ldd     #4
                std     <r3
                ldd     #219
                std     <r4
                jsr     Rectangle

                ; Outer frame of window: x 2..217, y 16..138
                lda     #16
                sta     <r2L
                lda     #138
                sta     <r2H
                ldd     #2
                std     <r3
                ldd     #217
                std     <r4
                lda     #$FF
                jsr     FrameRectangle

                ; Window title bar: y 17..27, x 3..216 (Pattern 10: Solid Artifact Blue on CoCo 2)
                lda     #10
                jsr     SetPattern
                lda     #17
                sta     <r2L
                lda     #27
                sta     <r2H
                ldd     #3
                std     <r3
                ldd     #216
                std     <r4
                jsr     Rectangle

                ; Horizontal line below title bar at y = 28
                lda     #28
                sta     <r11L
                ldd     #2
                std     <r3
                ldd     #217
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                ; Window Close gadget: 6x6 at x 5..10, y 19..25
                clra
                jsr     SetPattern
                lda     #19
                sta     <r2L
                lda     #25
                sta     <r2H
                ldd     #5
                std     <r3
                ldd     #10
                std     <r4
                jsr     Rectangle
                lda     #$FF
                jsr     FrameRectangle
                ; Dot in close gadget
                lda     #22
                sta     <r11L
                ldd     #7
                std     <r3
                ldd     #8
                std     <r4
                jsr     HorizontalLine

                ; Title Badge
                lbsr    dt_update_title_badge

                ; Window interior: pure white (Pattern 0), x 3..216, y 29..125
                clra
                jsr     SetPattern
                lda     #29
                sta     <r2L
                lda     #125
                sta     <r2H
                ldd     #3
                std     <r3
                ldd     #216
                std     <r4
                jsr     Rectangle

                ; Window footer: y 126..137
                lbsr    dt_draw_footer

                ; 4. Surface icons (outside the window): drives A-D down
                ; the right column, 35 px apart, then the trash.
                ;
                ; GEOS layout, from the GEOS 128 2.0 screenshots recorded in
                ; the progress notes: the drive's LETTER is drawn inside its
                ; icon and the label under it is the DISK's name. A drive with
                ; no known disk shows "?" in the icon and keeps its letter in
                ; the label ("Drive" over "C"), so the letter is never lost.
                clr     dt_drv_ix
                lda     #17
                sta     dt_drv_y

dt_drv_each     ldd     #dt_ic_drive
                std     <r0
                lda     #28
                sta     <r1L
                lda     dt_drv_y
                sta     <r1H
                lda     #2
                sta     <r2L
                lda     #20
                sta     <r2H
                jsr     BitmapUp

                ldb     dt_drv_ix       ; this drive's disk name, 0 if none
                aslb
                ldx     #dt_drv_disk
                abx                     ; ABX: b,x would be a signed offset
                ldd     ,x
                pshs    d               ; keep it for the label below
                bne     dt_drv_letter   ; LDD set Z; PSHS leaves CC alone
                lda     #'?
                bra     dt_drv_put
dt_drv_letter   lda     dt_drv_ix
                adda    #'A
dt_drv_put      clr     <currentMode
                ldx     #229
                stx     <r11
                ldb     dt_drv_y
                addb    #15
                stb     <r1H
                jsr     PutChar

                lda     #1              ; label badge, y+20 .. y+31
                jsr     SetPattern
                ldb     dt_drv_y
                addb    #20
                stb     <r2L
                addb    #11
                stb     <r2H
                ldd     #222
                std     <r3
                ldd     #253
                std     <r4
                jsr     Rectangle

                lda     dt_drv_ix       ; the clicked drive is in reverse
                cmpa    dt_cur_drive    ; video, as any selected icon is;
                bne     dt_drv_plain    ; the rest must be plain
                lda     #SET_REVERSE
                sta     <currentMode
                bra     dt_drv_label
dt_drv_plain    clr     <currentMode

dt_drv_label    puls    d               ; PULS does not set CC: test it
                cmpd    #0
                beq     dt_drv_noname
                std     <r0             ; a disk: its name is the label
                ldd     #224
                std     <r11
                ldb     dt_drv_y
                addb    #28
                stb     <r1H
                jsr     PutString
                bra     dt_drv_step

dt_drv_noname   ldd     #s_dt_drv       ; no disk: "Drive" over its letter
                std     <r0
                ldd     #228
                std     <r11
                ldb     dt_drv_y
                addb    #25
                stb     <r1H
                jsr     PutString
                lda     dt_drv_ix
                adda    #'A
                sta     dt_drv_lt
                ldd     #dt_drv_lt
                std     <r0
                ldd     #236
                std     <r11
                ldb     dt_drv_y
                addb    #31
                stb     <r1H
                jsr     PutString

dt_drv_step     clr     <currentMode
                lda     dt_drv_y
                adda    #35
                sta     dt_drv_y
                inc     dt_drv_ix
                lda     dt_drv_ix
                cmpa    #4
                lbcs    dt_drv_each     ; long: the loop body is over 127 bytes

                ; Trash Can: icon at col 28 (x=224), y=158
                ldd     #dt_ic_trash
                std     <r0
                lda     #28
                sta     <r1L
                lda     #158
                sta     <r1H
                lda     #2
                sta     <r2L
                lda     #20
                sta     <r2H
                jsr     BitmapUp

                ; Trash label badge: black rectangle x 224..251, y 179..187
                lda     #1
                jsr     SetPattern
                lda     #179
                sta     <r2L
                lda     #187
                sta     <r2H
                ldd     #224
                std     <r3
                ldd     #251
                std     <r4
                jsr     Rectangle
                ldd     #s_dt_trash
                std     <r0
                ldd     #227
                std     <r11
                lda     #185
                sta     <r1H
                jsr     PutString
                clr     <currentMode

                ; Printer: icon at col 1 (x=8), y=146
                ldd     #dt_ic_printer
                std     <r0
                lda     #1
                sta     <r1L
                lda     #146
                sta     <r1H
                lda     #2
                sta     <r2L
                lda     #20
                sta     <r2H
                jsr     BitmapUp

                ; Printer label badge: black rectangle x 5..41, y 169..177
                lda     #1
                jsr     SetPattern
                lda     #169
                sta     <r2L
                lda     #177
                sta     <r2H
                ldd     #5
                std     <r3
                ldd     #41
                std     <r4
                jsr     Rectangle
                ldd     #s_dt_printer
                std     <r0
                ldd     #7
                std     <r11
                lda     #175
                sta     <r1H
                lda     #SET_REVERSE
                sta     <currentMode
                jsr     PutString
                clr     <currentMode

                ; Draw active drive selection frame (Red on Drive A)
                lbsr    dt_draw_drive_borders

                ; 5. Populate and draw File Grid inside window
                lbsr    dt_load_files
                lbsr    dt_draw_footer
                lbsr    dt_draw_grid
                rts

; Draw centered window title badge with volume name or 'TIGER'
dt_update_title_badge
                ldx     #rbf_tmp_ptr
                jsr     GetPtrCurDkNm
                ldy     rbf_tmp_ptr
                lda     ,y
                beq     dt_utb_tiger
                cmpa    #$A0
                beq     dt_utb_tiger
                ldx     #s_dt_diskname
                ldb     #12
dt_utb_cp       lda     ,y+
                beq     dt_utb_end
                cmpa    #$A0
                beq     dt_utb_end
                sta     ,x+
                decb
                bne     dt_utb_cp
dt_utb_end      clr     ,x
                bra     dt_utb_draw
dt_utb_tiger    ldx     #s_dt_diskname
                lda     #'T
                sta     ,x+
                lda     #'I
                sta     ,x+
                lda     #'G
                sta     ,x+
                lda     #'E
                sta     ,x+
                lda     #'R
                sta     ,x+
                clr     ,x
dt_utb_draw     lda     #1
                jsr     SetPattern
                lda     #18
                sta     <r2L
                lda     #26
                sta     <r2H
                ldd     #86
                std     <r3
                ldd     #134
                std     <r4
                jsr     Rectangle
                ldd     #s_dt_diskname
                std     <r0
                ldd     #96
                std     <r11
                lda     #24
                sta     <r1H
                lda     #SET_BOLD|SET_REVERSE
                sta     <currentMode
                jsr     PutString
                clr     <currentMode
                rts

; Draw footer with dog-ear gadget, page string, file count, capacity gauge, free space
dt_draw_footer
                ; Separator line at y = 126
                lda     #126
                sta     <r11L
                ldd     #2
                std     <r3
                ldd     #217
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                ; Footer background: white, x 3..216, y 127..137
                clra
                jsr     SetPattern
                lda     #127
                sta     <r2L
                lda     #137
                sta     <r2H
                ldd     #3
                std     <r3
                ldd     #216
                std     <r4
                jsr     Rectangle

                ; Page gadget at x 6..14, y 128..136 (folded page icon)
                lda     #128
                sta     <r2L
                lda     #136
                sta     <r2H
                ldd     #6
                std     <r3
                ldd     #14
                std     <r4
                lda     #$FF
                jsr     FrameRectangle
                lda     #128
                sta     <r11L
                ldd     #12
                std     <r3
                ldd     #14
                std     <r4
                clra
                jsr     HorizontalLine
                lda     #130
                sta     <r11L
                ldd     #12
                std     <r3
                ldd     #14
                std     <r4
                lda     #$FF
                jsr     HorizontalLine

                ; Page text 'p / n' at x = 18, y = 134
                lbsr    dt_page_text
                ldd     #dt_page_buf
                std     <r0
                ldd     #18
                std     <r11
                lda     #134
                sta     <r1H
                jsr     PutString

                ; File count text at x = 32, y = 134
                lbsr    dt_files_text
                ldd     #dt_files_buf
                std     <r0
                ldd     #32
                std     <r11
                lda     #134
                sta     <r1H
                jsr     PutString

                ; Capacity gauge box: FrameRectangle at x 53..183, y 131..135
                lda     #131
                sta     <r2L
                lda     #135
                sta     <r2H
                ldd     #53
                std     <r3
                ldd     #183
                std     <r4
                lda     #$FF
                jsr     FrameRectangle

                ; The bar's fill comes from the GEOS call, not from fixed
                ; proportions: CalcBlksFree returns the free block count in
                ; r4, exactly as the GEOS spec says. The mockup drew two
                ; accent segments, but the API gives one boundary - used
                ; against free - so the bar has one.
                jsr     CalcBlksFree
                ldd     <r4
                std     dt_free_sec     ; PutDecimal reuses r4 as its digit buffer

                ; Used width: px = (used / 2) * 129 / (total / 2). Halving
                ; first keeps the multiply inside 16 bits.
                ldd     rbf_total
                beq     dgauge_none     ; no disk read: leave the bar empty
                subd    dt_free_sec
                lsra
                rorb
                std     <a0
                ldd     #129
                std     <a1
                ldx     #a0
                ldy     #a1
                jsr     DMult
                ldd     rbf_total
                lsra
                rorb
                std     <a1
                ldx     #a0
                ldy     #a1
                jsr     Ddiv            ; a0 = used width in pixels
                ldd     <a0
                cmpd    #129
                blo     dgauge_px
                ldd     #129
                bra     dgauge_px
dgauge_none     ldd     #0
dgauge_px       std     dt_used_px

                ; Used part: x 54 .. 53+px (pattern 10), skipped when empty
                ldd     dt_used_px
                beq     dgauge_free
                addd    #53
                std     <r4
                lda     #10
                jsr     SetPattern
                lda     #132
                sta     <r2L
                lda     #134
                sta     <r2H
                ldd     #54
                std     <r3
                jsr     Rectangle

                ; Free part: the rest of the bar, white
dgauge_free     ldd     dt_used_px
                addd    #54
                cmpd    #182
                bhi     dgauge_text     ; bar completely full
                std     <r3
                clra
                jsr     SetPattern
                lda     #132
                sta     <r2L
                lda     #134
                sta     <r2H
                ldd     #182
                std     <r4
                jsr     Rectangle

                ; Free space as 'NNNK' at x = 186. A 256-byte sector is a
                ; quarter of a K. The mockup's ' free' does not fit beside
                ; a wide bar on a 256-pixel screen; the bar says 'free'.
dgauge_text     ldd     dt_free_sec
                lsra
                rorb
                lsra
                rorb
                std     <r0
                ldd     #186
                std     <r11
                lda     #134
                sta     <r1H
                lda     #$C0            ; left justified, no leading zeroes
                jsr     PutDecimal
                ldd     #s_dt_k
                std     <r0
                jsr     PutString
                rts

; Draw drive borders: active drive gets Pattern 34 Red, inactive gets Pattern 10 Blue
dt_draw_drive_borders
                ; Drive A: y 16..49
                lda     #10
                tst     dt_cur_drive
                bne     ddb_a_set
                lda     #34
ddb_a_set       sta     dt_f_pat
                ldd     #220
                std     dt_f_x0
                ldd     #255
                std     dt_f_x1
                lda     #16
                sta     dt_f_y0
                lda     #49
                sta     dt_f_y1
                lbsr    dt_frame_box

                ; Drive B: y 51..84
                lda     #10
                lda     dt_cur_drive
                cmpa    #1
                bne     ddb_b_set
                lda     #34
ddb_b_set       sta     dt_f_pat
                lda     #51
                sta     dt_f_y0
                lda     #84
                sta     dt_f_y1
                lbsr    dt_frame_box

                ; Drive C: y 86..119
                lda     #10
                lda     dt_cur_drive
                cmpa    #2
                bne     ddb_c_set
                lda     #34
ddb_c_set       sta     dt_f_pat
                lda     #86
                sta     dt_f_y0
                lda     #119
                sta     dt_f_y1
                lbsr    dt_frame_box

                ; Drive D: y 121..154
                lda     #10
                lda     dt_cur_drive
                cmpa    #3
                bne     ddb_d_set
                lda     #34
ddb_d_set       sta     dt_f_pat
                lda     #121
                sta     dt_f_y0
                lda     #154
                sta     dt_f_y1
                lbsr    dt_frame_box
                rts

; Draw 1-pixel frame around dt_f_x0..dt_f_x1, dt_f_y0..dt_f_y1 with dt_f_pat
dt_frame_box
                lda     dt_f_pat
                jsr     SetPattern
                lda     dt_f_y0
                sta     <r2L
                sta     <r2H
                ldd     dt_f_x0
                std     <r3
                ldd     dt_f_x1
                std     <r4
                jsr     Rectangle

                lda     dt_f_pat
                jsr     SetPattern
                lda     dt_f_y1
                sta     <r2L
                sta     <r2H
                ldd     dt_f_x0
                std     <r3
                ldd     dt_f_x1
                std     <r4
                jsr     Rectangle

                lda     dt_f_pat
                jsr     SetPattern
                lda     dt_f_y0
                sta     <r2L
                lda     dt_f_y1
                sta     <r2H
                ldd     dt_f_x0
                std     <r3
                addd    #1
                std     <r4
                jsr     Rectangle

                lda     dt_f_pat
                jsr     SetPattern
                lda     dt_f_y0
                sta     <r2L
                lda     dt_f_y1
                sta     <r2H
                ldd     dt_f_x1
                subd    #1
                std     <r3
                ldd     dt_f_x1
                std     <r4
                jsr     Rectangle
                rts

; Select drive A (A=0), B (A=1), C (A=2), D (A=3)
dt_select_drive
                cmpa    dt_cur_drive
                beq     dtd_done
                sta     dt_cur_drive
                cmpa    #2
                bhs     dtd_nodisk
                adda    #8
                jsr     SetDevice
                jsr     OpenDisk
dtd_nodisk      lbsr    dt_draw_drive_borders
                lbsr    dt_update_title_badge
                lbsr    dt_load_files
                lbsr    dt_draw_footer
                lda     #$FF
                sta     dt_selected
                lbsr    dt_redraw_canvas
dtd_done        rts

; Redraw window canvas
dt_redraw_canvas
                clra
                jsr     SetPattern
                lda     #29
                sta     <r2L
                lda     #125
                sta     <r2H
                ldd     #3
                std     <r3
                ldd     #216
                std     <r4
                jsr     Rectangle
                lbra    dt_draw_grid

; Load directory entries from disk into fileTrScTab ($8300)
dt_load_files
                clr     dt_cur_page     ; a fresh listing always starts at page 1
                jsr     OpenDisk
                ldd     #fileTrScTab
                std     <r6
                clr     <r7L            ; match all GEOS files
                lda     #15
                sta     <r7H            ; up to 15 files
                ldd     #0
                std     <r10            ; any class
                jsr     FindFTypes
                sta     dt_file_count
                rts

; Draw the 8 file slots in the window
dt_draw_grid
                clr     dt_clk_slot
dt_dg_lp        lda     dt_clk_slot
                cmpa    #8
                lbhs    dt_dg_done
                lbsr    dt_slot_fidx    ; slot -> file index on this page
                lbhs    dt_dg_done

                ; Slot position: col = slot & 3, row = slot >> 2
                anda    #3
                sta     dt_slot_col
                lda     dt_clk_slot
                lsra
                lsra                    ; 0 or 1
                bne     dt_dg_r1

                ; Row 0: y = 33, label_y = 59
                lda     #33
                sta     dt_slot_y
                bra     dt_dg_col
dt_dg_r1        lda     #78
                sta     dt_slot_y

dt_dg_col       ldb     dt_slot_col
                cmpb    #0
                bne     dt_c1
                lda     #3              ; col 0: byte col 3 (x=24)
                sta     dt_slot_col
                ldd     #10             ; text x = 10
                std     dt_slot_x
                bra     dt_c_set
dt_c1           cmpb    #1
                bne     dt_c2
                lda     #9              ; col 1: byte col 9 (x=72)
                sta     dt_slot_col
                ldd     #58             ; text x = 58
                std     dt_slot_x
                bra     dt_c_set
dt_c2           cmpb    #2
                bne     dt_c3
                lda     #16             ; col 2: byte col 16 (x=128)
                sta     dt_slot_col
                ldd     #114            ; text x = 114
                std     dt_slot_x
                bra     dt_c_set
dt_c3           lda     #22             ; col 3: byte col 22 (x=176)
                sta     dt_slot_col
                ldd     #166            ; text x = 166
                std     dt_slot_x

dt_c_set

                ; Fetch file name from fileTrScTab (17 bytes per entry)
                lda     dt_clk_slot
                lbsr    dt_slot_fidx
                ldb     #17
                mul
                ldu     #fileTrScTab
                leau    d,u

                ; Clean name into dt_name_buf
                ldx     #dt_name_buf
                ldb     #16
dt_cptxt        lda     ,u+
                beq     dt_cpt_end
                cmpa    #$A0
                beq     dt_cpt_end
                sta     ,x+
                decb
                bne     dt_cptxt
dt_cpt_end      clr     ,x

                ; Select icon bitmap based on name prefix
                leax    dt_ic_doc,pcr
                lda     dt_name_buf
                cmpa    #'G             ; GeoPaint or GeoWrite
                bne     dt_chk_c
                lda     dt_name_buf+3
                cmpa    #'P             ; GeoPaint
                bne     dt_ic_ok
                leax    dt_ic_paint,pcr
                bra     dt_ic_ok
dt_chk_c        cmpa    #'C             ; Calc09
                bne     dt_chk_n
                leax    dt_ic_calc,pcr
                bra     dt_ic_ok
dt_chk_n        cmpa    #'N             ; Notes
                beq     dt_ic_note
                cmpa    #'T             ; TIGER Guide
                bne     dt_ic_ok
dt_ic_note      leax    dt_ic_notepad,pcr

dt_ic_ok        stx     <r0
                lda     dt_slot_col
                sta     <r1L
                lda     dt_slot_y
                sta     <r1H
                lda     #2              ; width = 2 bytes (16 pixels)
                sta     <r2L
                lda     #20             ; height = 20 rows
                sta     <r2H
                jsr     BitmapUp

                ; Draw filename label
                ldd     #dt_name_buf
                std     <r0
                ldd     dt_slot_x
                std     <r11
                lda     dt_slot_y
                adda    #27             ; baseline = top_y + 27
                sta     <r1H

                ; If slot is selected, draw red selection border around slot
                lda     dt_clk_slot
                cmpa    dt_selected
                bne     dt_lbl_norm
                lda     #34             ; Pattern 34 = Red
                sta     dt_f_pat
                lda     dt_slot_y
                suba    #1
                sta     dt_f_y0
                adda    #33
                sta     dt_f_y1
                ldd     dt_slot_x
                subd    #3
                std     dt_f_x0
                addd    #48
                std     dt_f_x1
                lbsr    dt_frame_box
                lda     #SET_BOLD
                sta     <currentMode
                jsr     PutString
                clr     <currentMode
                bra     dt_dg_next
dt_lbl_norm     jsr     PutString

dt_dg_next      inc     dt_clk_slot
                lbra    dt_dg_lp
dt_dg_done      rts

; DeskTop main application entry point
app_start
                ; Prompt for artifact color calibration on cold boot
                lbsr    dt_boot_calibrate

                ldx     #0
                stx     appMain
                stx     inputVector
                stx     mouseFaultVec
                ldx     #dt_click
                stx     otherPressVec
                ldx     #app_key
                stx     keyVector

                ; Enable mouse pointer
                orcc    #CC_C
                ldd     <mouseXPos
                std     <r11
                ldy     #0
                ldb     <mouseYPos
                leay    b,y
                jsr     StartMouseMode

                ; Menus
                leax    app_menu,pcr
                stx     <r0
                clra
                jsr     DoMenu
                jmp     MainLoop

; Mouse click handler
dt_click
                tst     <mouseData      ; button press? (bit 7 clear)
                lbmi    dt_clk_done

                ; Check if click is on surface drive icons: x 220..255
                ldd     <mouseXPos
                cmpd    #220
                lblo    dt_chk_win
                cmpd    #255
                lbhi    dt_clk_done

                ; Check Drive A: y 16..49
                lda     <mouseYPos
                cmpa    #16
                lblo    dt_clk_done
                cmpa    #49
                lbhi    dt_chk_drvb
                ; Clicked Drive A!
                clra
                lbsr    dt_select_drive
                rts

dt_chk_drvb     cmpa    #51
                lblo    dt_clk_done
                cmpa    #84
                lbhi    dt_chk_drvc
                ; Clicked Drive B!
                lda     #1
                lbsr    dt_select_drive
                rts

dt_chk_drvc     cmpa    #86
                lblo    dt_clk_done
                cmpa    #119
                lbhi    dt_chk_drvd
                ; Clicked Drive C!
                lda     #2
                lbsr    dt_select_drive
                rts

dt_chk_drvd     cmpa    #121
                lblo    dt_clk_done
                cmpa    #154
                lbhi    dt_chk_trash
                ; Clicked Drive D!
                lda     #3
                lbsr    dt_select_drive
                rts

dt_chk_trash    cmpa    #156
                lblo    dt_clk_done
                cmpa    #188
                lbhi    dt_clk_done
                ; Clicked Trash can!
                lbra    act_delete

dt_chk_win      ; Check if click is inside the window canvas: x 4..215, y 30..125
                ldd     <mouseXPos
                cmpd    #4
                lblo    dt_clk_done
                cmpd    #215
                lbhi    dt_clk_done
                lda     <mouseYPos
                cmpa    #30
                lblo    dt_clk_done
                cmpa    #125
                lbhi    dt_clk_done

                ; Inside grid! Determine col (0..3) and row (0..1)
                ; Col = (mouseXPos - 4) / 53
                subd    #4
                clra
dt_div53        cmpb    #53
                blo     dt_col_fnd
                subb    #53
                inca
                cmpa    #3
                blo     dt_div53
dt_col_fnd      tfr     a,b             ; B = col (0..3)
                lda     <mouseYPos
                suba    #30
                cmpa    #46
                blo     dt_row0
                addb    #4              ; Row 1: slot = col + 4
dt_row0         tfr     b,a             ; A = slot (0..7)
                cmpa    dt_file_count
                bhs     dt_clk_empty

                ; Check double click
                cmpa    dt_selected
                bne     dt_clk_new
                tst     dblClickCount
                beq     dt_set_dbl
                ; Double click on selected file!
                clr     dblClickCount
                lbra    act_open        ; open file picker / launch
dt_set_dbl      lda     #DBL_CLICK_TIME
                sta     dblClickCount
                rts

dt_clk_new      sta     dt_selected
                lda     #DBL_CLICK_TIME
                sta     dblClickCount
                lbsr    dt_redraw_canvas
                rts

dt_clk_empty    lda     #$FF
                sta     dt_selected
                lbsr    dt_redraw_canvas
dt_clk_done     rts

; String constants
s_dt_time       fcn     "12:00"
s_dt_diskname   fcc     "TIGER"
                zmb     13
s_dt_page       fcn     "1 / 1"
s_dt_files      fcc     "8 files"
                fcb     0
s_dt_k          fcn     "K"
s_dt_sys        fcn     "System"
s_dt_dsk        fcn     "Disk"
s_dt_drv        fcn     "Drive"
s_dt_drva_l2    fcn     "A"
s_dt_drvb_l2    fcn     "B"
s_dt_drvc_l2    fcn     "C"
s_dt_drvd_l2    fcn     "D"
s_dt_drva       fcn     "Drive A"
s_dt_drvb       fcn     "Drive B"
; Disk name per drive, 0 where no disk has been read yet. Drive A shares
; s_dt_diskname with the window title: the notes require the title and
; the drive's label to always show the same name and change together.
dt_drv_disk     fdb     s_dt_diskname,0,0,0

s_dt_trash      fcn     "Trash"
s_dt_printer    fcn     "Printer"

; Menu bar definition
app_menu        fcb     0,12
                fdb     0,213
                fcb     HORIZONTAL|7
                fdb     mt_geos
                fcb     SUB_MENU
                fdb     m_geos
                fdb     mt_file
                fcb     SUB_MENU
                fdb     m_file
                fdb     mt_view
                fcb     SUB_MENU
                fdb     m_view
                fdb     mt_disk
                fcb     SUB_MENU
                fdb     m_disk
                fdb     mt_select
                fcb     SUB_MENU
                fdb     m_select
                fdb     mt_page
                fcb     SUB_MENU
                fdb     m_page
                fdb     mt_options
                fcb     SUB_MENU
                fdb     m_options

m_geos          fcb     12,24
                fdb     0,76
                fcb     VERTICAL|1
                fdb     mt_about
                fcb     MENU_ACTION
                fdb     act_about

m_file          fcb     12,56
                fdb     20,104
                fcb     VERTICAL|4
                fdb     mt_open
                fcb     MENU_ACTION
                fdb     act_open
                fdb     mt_dup
                fcb     MENU_ACTION
                fdb     act_dup
                fdb     mt_rename
                fcb     MENU_ACTION
                fdb     act_rename
                fdb     mt_delete
                fcb     MENU_ACTION
                fdb     act_delete

m_view          fcb     12,34
                fdb     42,100
                fcb     VERTICAL|2
                fdb     mt_byicon
                fcb     MENU_ACTION
                fdb     act_redraw
                fdb     mt_byname
                fcb     MENU_ACTION
                fdb     act_redraw

m_disk          fcb     12,45
                fdb     64,126
                fcb     VERTICAL|3
                fdb     mt_dopen
                fcb     MENU_ACTION
                fdb     act_redraw
                fdb     mt_rename
                fcb     MENU_ACTION
                fdb     act_rename
                fdb     mt_dread
                fcb     MENU_ACTION
                fdb     act_disk

m_select        fcb     12,34
                fdb     88,136
                fcb     VERTICAL|2
                fdb     mt_selall
                fcb     MENU_ACTION
                fdb     act_selall
                fdb     mt_none
                fcb     MENU_ACTION
                fdb     act_selnone

m_page          fcb     12,34
                fdb     118,204
                fcb     VERTICAL|2
                fdb     mt_nextp
                fcb     MENU_ACTION
                fdb     act_nextpage
                fdb     mt_prevp
                fcb     MENU_ACTION
                fdb     act_prevpage

m_options       fcb     12,34
                fdb     120,213
                fcb     VERTICAL|2
                fdb     mt_reset
                fcb     MENU_ACTION
                fdb     act_reset
                fdb     mt_colors
                fcb     MENU_ACTION
                fdb     act_calib

mt_geos         fcn     "geos"
mt_file         fcn     "file"
mt_view         fcn     "view"
mt_disk         fcn     "disk"
mt_select       fcn     "select"
mt_page         fcn     "page"
mt_options      fcn     "options"

mt_about        fcn     "about TIGER"
mt_open         fcn     "open"
mt_dup          fcn     "duplicate"
mt_rename       fcn     "rename"
mt_delete       fcn     "delete"
mt_byicon       fcn     "by icon"
mt_byname       fcn     "by name"
mt_dopen        fcn     "open"
mt_dread        fcn     "read sector"
mt_selall       fcn     "all"
mt_none         fcn     "none"
mt_nextp        fcn     "next page"
mt_prevp        fcn     "previous page"
mt_reset        fcn     "reset"
mt_colors       fcn     "artifact colors..."

act_redraw      jsr     GotoFirstMenu
                jmp     ReDoMenu

; A = slot 0..7 -> A = index into fileTrScTab for the page on show.
; Returns the flags of CMPA dt_file_count: BLO = a real file, BHS = this
; slot is past the end of the list. B is preserved.
dt_slot_fidx    pshs    b
                ldb     dt_cur_page
                lslb
                lslb
                lslb                    ; B = page * 8
                pshs    a
                addb    ,s+             ; + slot
                tfr     b,a
                cmpa    dt_file_count
                puls    b,pc            ; PULS without CC keeps the flags

; "p / n" into dt_page_buf for the footer
dt_page_text    lda     dt_cur_page
                adda    #'1
                sta     dt_page_buf
                lda     #$20            ; space
                sta     dt_page_buf+1
                lda     #'/
                sta     dt_page_buf+2
                lda     #$20            ; space
                sta     dt_page_buf+3
                lbsr    dt_last_page
                adda    #'1
                sta     dt_page_buf+4
                clr     dt_page_buf+5
                rts

; "<n> files" into dt_files_buf. dt_load_files asks for at most 15, so a
; single leading '1' covers the tens; the old code did ADDA #'0' into one
; byte, which printed ';' once the disk held eleven files.
dt_files_text   ldx     #dt_files_buf
                lda     dt_file_count
                cmpa    #10
                blo     dft_ones
                suba    #10
                pshs    a
                lda     #'1
                sta     ,x+
                puls    a
dft_ones        adda    #'0
                sta     ,x+
                leay    s_files_sfx,pcr
dft_cp          lda     ,y+
                sta     ,x+
                bne     dft_cp
                rts
s_files_sfx     fcn     " files"

; A = index of the last page (0 when the disk is empty or has <= 8 files)
dt_last_page    lda     dt_file_count
                beq     dlp_zero
                deca
                lsra
                lsra
                lsra
                rts
dlp_zero        clra
                rts

; Clear the window interior (y 29..125, x 3..216: below the title bar's
; rule, above the footer) and draw the current page into it.
dt_page_redraw  lda     #$FF            ; the page's files are different ones
                sta     dt_selected
                clra                    ; pattern 0 = white
                jsr     SetPattern
                lda     #29
                sta     <r2L
                lda     #125
                sta     <r2H
                ldd     #3
                std     <r3
                ldd     #216
                std     <r4
                jsr     Rectangle
                lbsr    dt_draw_footer
                lbra    dt_draw_grid

act_nextpage    jsr     GotoFirstMenu
                lbsr    dt_last_page
                cmpa    dt_cur_page
                bls     anp_no          ; already on the last page
                inc     dt_cur_page
                lbra    dt_page_redraw
anp_no          rts

act_prevpage    jsr     GotoFirstMenu
                lda     dt_cur_page
                beq     app_no
                dec     dt_cur_page
                lbra    dt_page_redraw
app_no          rts

act_selall      jsr     GotoFirstMenu
                clr     dt_selected
                lbsr    dt_draw_grid
                rts

act_selnone     jsr     GotoFirstMenu
                lda     #$FF
                sta     dt_selected
                lbsr    dt_draw_grid
                rts

act_reset       jsr     GotoFirstMenu
                jmp     JT_WARM         ; the Kernal's fixed warm-start entry ($9803)

; Helper: Get null-terminated name of selected file into dt_name_buf
dt_get_selected_name
                lda     dt_selected
                cmpa    #$FF
                beq     dgsn_none
                lbsr    dt_slot_fidx
                ldb     #17
                mul
                ldu     #fileTrScTab
                leau    d,u
                ldx     #dt_name_buf
                ldb     #16
dgsn_lp         lda     ,u+
                beq     dgsn_end
                cmpa    #$A0
                beq     dgsn_end
                sta     ,x+
                decb
                bne     dgsn_lp
dgsn_end        clr     ,x
dgsn_none       rts

; File > open: Open selected file or show file picker
act_open        jsr     GotoFirstMenu
                lda     dt_selected
                cmpa    #$FF
                bne     ao_have_sel

                ; No file selected: show File Picker dialog via DBGETFILES
                ldx     #open_buf
                stx     <r5
                clr     <r7L            ; match all GEOS files
                lda     #15
                sta     <r7H            ; up to 15 files
                ldd     #0
                std     <r10            ; any class
                leax    dlg_file_picker,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OPEN
                lbne    ao_cancel
                ; Copy picked name to dt_name_buf
                ldx     #open_buf
                ldy     #dt_name_buf
                ldb     #16
ao_cpop         lda     ,x+
                sta     ,y+
                decb
                bne     ao_cpop
                clr     ,y
                bra     ao_launch

ao_have_sel     lbsr    dt_get_selected_name

ao_launch       clr     dataFileName    ; clear document filename
                ldx     #dt_name_buf
                stx     <r6
                jsr     FindFile
                lbcs    ao_err

                ; Check file type: APPLICATION (6) vs APPL_DATA (9)
                lda     dirEntryBuf+OFF_GFILE_TYPE
                cmpa    #APPL_DATA
                bne     ao_direct

                ; Document file: copy doc name to dataFileName ($8442)
                ldx     #dt_name_buf
                ldy     #dataFileName
                ldb     #16
ao_cpdoc        lda     ,x+
                sta     ,y+
                decb
                bne     ao_cpdoc
                clr     ,y

                ; Find creator application for this class
                ldx     #dirEntryBuf
                stx     <r9
                jsr     GetFHdrInfo
                lbcs    ao_err

                ldx     #open_buf
                stx     <r6
                lda     #APPLICATION
                sta     <r7L
                lda     #1
                sta     <r7H
                leax    fileHeader+O_GHCLASS,pcr
                stx     <r10
                jsr     FindFTypes
                tsta
                beq     ao_noapp

                ; Found creator app in open_buf! Launch it
                ldx     #open_buf
                stx     <r6
                jmp     GetFile

ao_direct       ldx     #dt_name_buf
                stx     <r6
                jmp     GetFile

ao_noapp        leax    dlg_noapp,pcr
                stx     <r0
                jsr     DoDlgBox
ao_err
ao_cancel       rts

; File > delete (or Trash icon clicked)
act_delete      jsr     GotoFirstMenu
                lda     dt_selected
                cmpa    #$FF
                lbeq    dt_no_sel
                lbsr    dt_get_selected_name
                leax    dlg_throw,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #YES
                bne     adt_done
                ldx     #dt_name_buf
                stx     <r0
                jsr     DeleteFile
                lda     #$FF
                sta     dt_selected
                lbsr    dt_load_files
                lbsr    dt_draw_footer
                lbsr    dt_redraw_canvas
adt_done        rts

; File > rename
act_rename      jsr     GotoFirstMenu
                lda     dt_selected
                cmpa    #$FF
                lbeq    dt_no_sel
                lbsr    dt_get_selected_name
                ldx     #dt_name_buf
                ldy     #nm_buf
                ldb     #16
arn_c1          lda     ,x+
                sta     ,y+
                decb
                bne     arn_c1
                clr     ,y
                ldx     #nm_buf
                stx     <r5
                leax    dlg_rename,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OK
                beq     arn_do
                cmpa    #DBGETSTRING
                bne     arn_done
arn_do          tst     nm_buf
                beq     arn_done
                ldx     #dt_name_buf
                stx     <r6
                ldx     #nm_buf
                stx     <r0
                jsr     RenameFile
                lda     #$FF
                sta     dt_selected
                lbsr    dt_load_files
                lbsr    dt_redraw_canvas
arn_done        rts

; File > duplicate
act_dup         jsr     GotoFirstMenu
                lda     dt_selected
                cmpa    #$FF
                lbeq    dt_no_sel
                lbsr    dt_get_selected_name
                lbsr    dt_prep_dup_name
                ldx     #nm_buf
                stx     <r5
                leax    dlg_dup,pcr
                stx     <r0
                jsr     DoDlgBox
                lda     <r0L
                cmpa    #OK
                beq     adup_do
                cmpa    #DBGETSTRING
                bne     adup_done
adup_do         tst     nm_buf
                beq     adup_done
                lbsr    dt_duplicate_file
                lda     #$FF
                sta     dt_selected
                lbsr    dt_load_files
                lbsr    dt_draw_footer
                lbsr    dt_redraw_canvas
adup_done       rts

dt_prep_dup_name
                ldx     #nm_buf
                leay    s_copy_of,pcr
dpn_c1          lda     ,y+
                beq     dpn_c2
                sta     ,x+
                bra     dpn_c1
dpn_c2          ldy     #dt_name_buf
                ldb     #8
dpn_c3          lda     ,y+
                beq     dpn_done
                sta     ,x+
                decb
                bne     dpn_c3
dpn_done        clr     ,x
                rts

dt_no_sel       leax    dlg_nosel,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

act_dlg         stx     <r0
                jsr     DoDlgBox
                rts

; Dialog box definitions
dlg_file_picker fcb     DEF_DB_POS|1
                fcb     DBGETFILES,4,4
                fcb     OPEN,17,8
                fcb     CANCEL,17,40
                fcb     0

dlg_throw       fcb     DEF_DB_POS|1
                fcb     DB_USR_ROUTINE
                fdb     dt_prep_throw_msg
                fcb     DBTXTSTR,16,22
                fdb     dt_throw_msg
                fcb     DBTXTSTR,16,36
                fdb     s_undone
                fcb     YES,4,52
                fcb     NO,16,52
                fcb     0

dt_prep_throw_msg
                ldx     #dt_throw_msg
                leay    s_throw_pre,pcr
dpt_lp1         lda     ,y+
                beq     dpt_nm
                sta     ,x+
                bra     dpt_lp1
dpt_nm          ldy     #dt_name_buf
dpt_lp2         lda     ,y+
                beq     dpt_suf
                sta     ,x+
                bra     dpt_lp2
dpt_suf         lda     #'"
                sta     ,x+
                lda     #'?
                sta     ,x+
                clr     ,x+
                rts

dlg_rename      fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_rn_title
                fcb     DBGETSTRING,16,34,r5,16
                fcb     DBTXTSTR,16,58
                fdb     s_nm2
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0

dlg_dup         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_dup_title
                fcb     DBGETSTRING,16,34,r5,16
                fcb     DBTXTSTR,16,58
                fdb     s_nm2
                fcb     OK,2,72
                fcb     CANCEL,16,72
                fcb     0

dlg_noapp       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_noapp1
                fcb     DBTXTSTR,16,38
                fdb     s_noapp2
                fcb     OK,10,54
                fcb     0

dlg_nosel       fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,28
                fdb     s_nosel
                fcb     OK,10,50
                fcb     0

s_copy_of       fcn     "Copy "
s_throw_pre     fcn     'Throw away "'
s_undone        fcn     "This can't be undone."
s_rn_title      fcn     "Rename file to:"
s_dup_title     fcn     "Duplicate as:"
s_noapp1        fcn     "Application not found"
s_noapp2        fcn     "for this document."
s_nosel         fcn     "Please select a file first."
s_nm2           fcn     "(left arrow erases)"

open_buf        zmb     18
nm_buf          zmb     18
dt_throw_msg    zmb     36

; view > read sector: read track 3 sector 100 and show its first four
; bytes. It used the Phase 1 console; now it builds the text and shows it
; in a dialog, the same way the rest of the deskTop reports things.
act_disk        jsr     GotoFirstMenu
                lda     #3
                sta     <r1L
                lda     #100
                sta     <r1H
                ldx     #ad_buf
                stx     <r4
                jsr     GetBlock
                ldy     #ad_text
                bcc     ad_ok
                tfr     x,d             ; failed: show the error code
                tfr     b,a
                lbsr    ad_hex
                lda     #'?
                sta     ,y+
                bra     ad_show
ad_ok           ldx     #ad_buf
                ldb     #4
ad_lp           lda     ,x+
                lbsr    ad_hex
                decb
                bne     ad_lp
ad_show         clr     ,y              ; terminate
                jsr     DoneWithIO
                leax    dlg_sector,pcr
                stx     <r0
                jsr     DoDlgBox
                rts

; A -> two hex characters at ,Y++; keeps B and X
ad_hex          pshs    a
                lsra
                lsra
                lsra
                lsra
                bsr     ad_nib
                puls    a
                anda    #$0F
ad_nib          cmpa    #10
                blo     ad_dig
                adda    #'A-10
                sta     ,y+
                rts
ad_dig          adda    #'0
                sta     ,y+
                rts

ad_buf          zmb     256
ad_text         zmb     10
dlg_sector      fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,24
                fdb     s_sector
                fcb     DBTXTSTR,16,38
                fdb     ad_text
                fcb     OK,10,54
                fcb     0
s_sector        fcn     "Track 3 sector 100:"

; Typing handler. The Phase 1 console is gone, so nothing is echoed to the
; screen; k_lastkey ($6A) is what simboot reports as "last key", and the
; automated tests read it from RAM, not from the display.
app_key         lda     keyData
                sta     <k_lastkey
                rts
