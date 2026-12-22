; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; tasktest.asm - Task Test (the test disk only, 2026-12-22): Scheduler 3
; with real background tasks, on a Color Computer 3.
;
; Two tasks that never give the processor back:
;   "Loop"   counts in its own code, nothing else;
;   "Calls"  counts too, but spends most of its time in a Kernal call
;            (GetRandom), where it may not be stopped (sched3.asm's
;            safe points).
; With a song in the background (GIME Sound, SN_BGPLAY) when there is
; one. Meanwhile the program draws a bar a dot each 60th from the main
; loop (appMain), as Sound Test does from its own loop, and counts the
; 60ths it missed. After the bar (4 s) or a key: both tasks killed, the
; sound stopped, and a box with the counts:
;   Loop and Calls: how often each ran (in 256s of turns): both above 0
;     means both were run and both were stopped;
;   Late: 60ths the main loop missed out of 240.
; A Scheduler that is cooperative only (Sched function 6: carry set, or
; bit 0 clear) would hang on these tasks: then a box says so instead.
; Test builds: -DNOSONG (no song), -DONLYLOOP, -DONLYCALL, -DNOTASKS.
; (The Scheduler is loaded at the first Spawn, so a task that ends at once
; is started first, then function 6 asked.)
;----------------------------------------------------------------------
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"
                include "memmap.inc"
                include "soundlib.inc"

k_ticks         equ     $40             ; (kernal/kvars.inc) +1 a 60th
appMain         equ     $0160
keyVector       equ     $0164

                org     0
mod_start       fdb     M_SYNC
                fdb     mod_end
                fdb     mod_name
                fcb     MT_PRGRM|ML_6809
                fcb     $81
                fcb     0
                fdb     app_start
                fdb     256
mod_name        fcs     "Task Test"

app_start       leax    tk_nil,pcr      ; (the Scheduler is loaded at the first
                leay    n_nil,pcr       ;   Spawn: one that ends at once)
                ldb     #1
                clra
                jsr     Sched
                bcs     tt_coop
                lda     #6              ; preemptive?
                jsr     Sched
                bcs     tt_coop
                bita    #1
                beq     tt_coop
                clr     t_snd,pcr
                SOUND   SN_OPEN
                bcs     tt_ns
                inc     t_snd,pcr
                ifdef   NOSONG
                bra     tt_ns
                endc
                bitb    #SNF_BGSONG
                beq     tt_ns
                leax    t_song,pcr
                ldd     #t_send-t_song
                ldy     #64
                SOUND   SN_BGPLAY
tt_ns
                ifndef  NOTASKS
                ifndef  ONLYCALL
                leax    tk_loop,pcr     ; the tasks
                leay    n_loop,pcr
                ldb     #1
                clra
                jsr     Sched
                stb     t_n1,pcr
                endc
                ifndef  ONLYLOOP
                leax    tk_call,pcr
                leay    n_call,pcr
                ldb     #1
                clra
                jsr     Sched
                stb     t_n2,pcr
                endc
                endc
                leax    s_head,pcr      ; what this is
                stx     <r0
                ldd     #8
                std     <r11
                lda     #60
                sta     <r1H
                jsr     PutString
                lda     #8
                sta     t_x,pcr
                ldd     <k_ticks
                std     t_t,pcr
                leax    tt_tick,pcr
                stx     appMain
                leax    tt_key,pcr
                stx     keyVector
                rts

tt_coop         leax    dlg_c,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

; the main loop, every pass: a dot of the bar for each new 60th
tt_tick         ldd     <k_ticks
                subd    t_t,pcr
                beq     tk_x
                cmpd    #1
                beq     tk_1
                subd    #1              ; 60ths missed since the last pass
                addd    t_late,pcr
                std     t_late,pcr
tk_1            ldd     <k_ticks
                std     t_t,pcr
                lda     #90             ; a column of the bar, rows 90-110
                sta     <r2L
                lda     #110
                sta     <r2H
                clra
                ldb     t_x,pcr
                std     <r3
                std     <r4
                jsr     InvertRectangle
                inc     t_x,pcr
                lda     t_x,pcr
                cmpa    #248
                lbhs    tt_end
tk_x            rts

tt_key          bra     tt_end

; the end: the tasks killed, the sound stopped, the counts shown
tt_end          clra
                clrb
                std     appMain
                std     keyVector
                ldb     t_n1,pcr
                lda     #5
                jsr     Sched
                ldb     t_n2,pcr
                lda     #5
                jsr     Sched
                tst     t_snd,pcr
                beq     te_1
                SOUND   SN_QUIET
                SOUND   SN_CLOSE
te_1            leay    s_r1,pcr        ; the numbers into the box's text
                ldd     c_loop,pcr
                bsr     dec5
                leay    s_r2,pcr
                ldd     c_call,pcr
                bsr     dec5
                leay    s_r3,pcr
                ldd     t_late,pcr
                bsr     dec5
                leax    dlg_r,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop

; D in decimal, five digits at Y (leading zeros as spaces)
dec5            std     t_val,pcr
                clr     t_seen,pcr
                leax    p10,pcr
d5_n            lda     #'0'
                sta     t_dig,pcr
                ldd     t_val,pcr
d5_s            subd    ,x
                bcs     d5_u
                inc     t_dig,pcr
                bra     d5_s
d5_u            addd    ,x
                std     t_val,pcr
                ldd     ,x
                cmpd    #1
                beq     d5_d            ; (the last digit: always)
                lda     t_dig,pcr
                cmpa    #'0'
                bne     d5_d
                tst     t_seen,pcr
                bne     d5_d
                lda     #' '
                bra     d5_p
d5_d            inc     t_seen,pcr
                lda     t_dig,pcr
d5_p            sta     ,y+
                leax    2,x
                ldd     -2,x
                cmpd    #1
                bne     d5_n
                rts
p10             fdb     10000,1000,100,10,1

; the tasks (never give the processor back)
tk_nil          rts

tk_loop         ldd     c_lo1,pcr       ; 256 turns a count
                addd    #1
                std     c_lo1,pcr
                tstb
                bne     tk_loop
                ldd     c_loop,pcr
                addd    #1
                std     c_loop,pcr
                bra     tk_loop

tk_call         jsr     GetRandom
                inc     c_lo2,pcr
                bne     tk_call
                ldd     c_call,pcr
                addd    #1
                std     c_call,pcr
                bra     tk_call

dlg_c           fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,24
                fdb     s_coop
                fcb     OK,2,72
                fcb     0
s_coop          fcn     "Only on a Color Computer 3."

dlg_r           fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,8,16
                fdb     s_l1
                fcb     DBTXTSTR,8,30
                fdb     s_l2
                fcb     DBTXTSTR,8,44
                fdb     s_l3
                fcb     OK,2,72
                fcb     0
s_l1            fcc     "Loop:  "
s_r1            fcn     "00000"
s_l2            fcc     "Calls: "
s_r2            fcn     "00000"
s_l3            fcc     "Late:  "
s_r3            fcc     "00000"
                fcn     " of 240"
s_head          fcn     "Two tasks that never yield, and a song."
n_nil           fcn     "Start"
n_loop          fcn     "Loop"
n_call          fcn     "Calls"

t_snd           fcb     0
t_n1            fcb     0
t_n2            fcb     0
t_x             fcb     0
t_t             fdb     0
t_late          fdb     0
t_val           fdb     0
t_seen          fcb     0
t_dig           fcb     0
c_lo1           fdb     0
c_loop          fdb     0
c_lo2           fcb     0
c_call          fdb     0
t_song          includebin "../songs/BACH.SNG"
t_send          equ     *
                fcb     0,0,0           ; (the CRC: tools/mkmod.py)
mod_end         equ     *
