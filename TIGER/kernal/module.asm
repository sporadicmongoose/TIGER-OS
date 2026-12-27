; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; module.asm - reading an OS-9-style module header (see include/module.inc)
;
; Every loadable thing on TIGER - an application, a driver, an overlay -
; begins with one of these, so the loader can learn a module's size and
; entry point and check it arrived intact before running it. The checks
; are OS-9's own: the $87CD sync marker and the header parity byte, which
; makes the nine header bytes EOR to $FF.
;
; Registers: A, B, X, Y may be changed; U is preserved.
;----------------------------------------------------------------------

;----------------------------------------------------------------------
; md_valid: X = module start.
; Carry clear when the header is sound, and then D = the module's size
; and Y = its entry point as an absolute address. Carry set otherwise,
; with the module left alone.
;----------------------------------------------------------------------
md_valid        pshs    u
                ldd     M_ID,x          ; the sync marker
                cmpd    #M_SYNC
                bne     mdv_bad

                leau    ,x              ; nine header bytes EOR to $FF
                clra
                ldb     #M_IDSIZE
mdv_par         eora    ,u+
                decb
                bne     mdv_par
                cmpa    #$FF
                bne     mdv_bad

                ldd     M_EXEC,x        ; entry offset -> absolute address
                leay    d,x
                ldd     M_SIZE,x
                andcc   #~CC_C
                puls    u,pc

mdv_bad         orcc    #CC_C
                puls    u,pc

;----------------------------------------------------------------------
; md_is_type: X = module start, A = the type nibble wanted (MT_PRGRM and
; the rest). Carry clear when the module is of that type. The language
; nibble is ignored, as OS-9 does when it looks for a program module.
;----------------------------------------------------------------------
md_is_type      anda    #$F0            ; the type asked for
                ldb     M_TYPE,x
                andb    #$F0            ; the module's own type
                pshs    b
                cmpa    ,s+
                bne     mdt_bad
                andcc   #~CC_C
                rts
mdt_bad         orcc    #CC_C
                rts

;----------------------------------------------------------------------
; md_place: X = a module image sitting anywhere in memory, freshly read
; from disk say. Checks it, asks the memory manager for enough pages,
; copies it there and reports where it went.
;
; Carry clear: A = the handle that holds it, X = the module's base,
; Y = its entry point. U is untouched, as the calling convention requires
; (it is the app's data pointer), so the base comes back in X. Carry set if the header is unsound or there is no
; room, and then nothing has been allocated.
;
; The module is position-independent, so placing it is a copy and nothing
; more - no relocation and no load-time fixups (coding rule 8). The base
; matters to the caller because the app needs it to turn the offsets in
; its menu and icon tables into addresses.
;----------------------------------------------------------------------
md_place        stx     md_src
                bsr     md_valid        ; D = size, and X is left alone
                bcs     mdp_bad
                std     md_sz
                ldd     M_EXEC,x        ; keep the entry as an OFFSET: the
                std     md_ent          ;   module is about to move

                ldd     md_sz           ; how many whole pages that needs
                addd    #255
                tfr     a,b             ; B = high byte = page count
                tstb                    ; TFR leaves the flags alone
                beq     mdp_bad
                lbsr    mm_new
                bcs     mdp_bad
                sta     md_h

                lbsr    mm_lock         ; X = where it may live
                bcs     mdp_undo
                stx     md_base

                ldd     md_src          ; MoveData: r0 source, r1 destination,
                std     <r0             ;   r2 length
                ldd     md_base
                std     <r1
                ldd     md_sz
                std     <r2
                jsr     MoveData

                ldx     md_base         ; work out the entry first: LDD would
                ldd     md_ent          ;   clobber A if the handle were in it
                leay    d,x             ; entry, now an address
                lda     md_h
                andcc   #~CC_C
                rts

mdp_undo        lda     md_h            ; locking failed after allocating
                lbsr    mm_dispose
mdp_bad         orcc    #CC_C
                rts

;----------------------------------------------------------------------
; Offset-based tables (coding rule 8). Pointers inside an app's menu, icon,
; dialog and process tables are offsets from the app's module base; the
; Kernal adds appBase when it follows them. appBase is 0 while the Kernal's
; own tables are in use (and for the Kernal-resident deskTop), so absolute
; pointers keep working. 0 stays 0: a null pointer is never relocated
; (offset 0 is the module header, never a valid target).
; t_rel: D = pointer from a table -> D = address. Keeps X, Y, U.
; t_unrel: D = Kernal address -> D = the value that t_rel turns back into
; it (for tables the Kernal builds while an app's base is in force).
;----------------------------------------------------------------------
t_rel           cmpd    #0
                beq     trl_x
                addd    appBase
trl_x           rts
t_unrel         subd    appBase
                rts

appBase         fdb     0               ; base of the running app's module

md_src          fdb     0
md_sz           fdb     0
md_ent          fdb     0
md_base         fdb     0
md_h            fcb     0

;----------------------------------------------------------------------
; dv_sum (0.747; kernal/disk.asm dk_rw, here for the high part's room):
; the sector on the device, dv_alsn = the drive's partition start (dv_part,
; 3 bytes a drive) + dv_lsn: 24 bits for the drivers. All registers kept.
; (2026-12-27) A sector of $FFxxxx: the drive's start was made $FF0000, no part
; of it being TIGER's (Drivers, dr_ptab): dvs_no (kernal/autostart.asm).
;----------------------------------------------------------------------
dv_sum          pshs    d,x
                ldb     curDrive
                andb    #3
                lda     #3
                mul
                ldx     #dv_part
                abx
                ldd     dv_lsn
                addd    1,x
                std     dv_alsn+1
                lda     ,x
                adca    #0
                sta     dv_alsn
                inca
                lbeq    dvs_no
                puls    d,x,pc
dv_alsn         fcb     0,0,0           ; the sector on the device (24 bits)
dv_part         zmb     3*4             ; each drive's partition start (set by
                                        ;   Drivers; 0 the whole device)
