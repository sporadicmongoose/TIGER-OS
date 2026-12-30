; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
;----------------------------------------------------------------------
; vmcommon.inc - what the VM Manager (vmmgr.asm) and its on-demand streams
; module (vmstream.asm) both use: the manager's variables, the table
; sizes and flags, a stream's state, and the two bytes of the pieces'
; I/O they share (VM_SHARE, memmap.inc).
;----------------------------------------------------------------------
vm_n            equ     VM_VARS+0
vm_n2           equ     VM_VARS+1
vm_h            equ     VM_VARS+2
vm_vp           equ     VM_VARS+3
vm_ovp          equ     VM_VARS+4
vm_fr           equ     VM_VARS+5
vm_best         equ     VM_VARS+6
vm_bage         equ     VM_VARS+7
vm_wr           equ     VM_VARS+8
vm_odrv         equ     VM_VARS+9
vm_tmp          equ     VM_VARS+10
vm_pp           equ     VM_VARS+12
vm_op           equ     VM_VARS+14
vm_slot         equ     VM_VARS+16
vm_mem          equ     VM_VARS+18
vm_lsn          equ     VM_VARS+20
vm_swe          equ     VM_VARS+22

VM_PAGES        equ     128             ; virtual pages in all (1MB)
VM_OBJS         equ     16
VM_FRAMES       equ     4
VM_FPG          equ     32              ; a frame: 32 pool pages (8K)
VM_SPG          equ     8               ; (2026-12-26) a small page's: 2K

VP_USED         equ     $80             ; page table entry: flags, location
VP_RAM          equ     $40             ;   in frame (location)
VP_SWAP         equ     $20             ;   a swap copy in slot (location +
VP_CHG          equ     $10             ;   bits 0-1 of flags: the high part)
VP_MAP          equ     $08             ;   mapped now: not to be moved
VP_HI           equ     $03             ;   changed since its swap copy

FR_PG           equ     0               ; frame entry: its first page (0 none)
FR_VP           equ     1               ;   the page in it ($FF none)
FR_AGE          equ     2               ;   when last mapped
FR_SZ           equ     3               ;   its pool pages: VM_FPG or VM_SPG
FR_ENT          equ     4

; (2026-12-23: backed pages) a handle's pages can live in a list of runs of
; sectors instead of swap slots (docs/virtual-memory.md). Such a page's
; "slot" is BK_SLOT + its page number; no bit in VM_SB is used.
BK_SLOT         equ     $0380
HY_SLOT         equ     $0300           ; (2026-12-27) + the page: its place on HyFS
                ifndef  VMCORE
BK_N            equ     4               ; handles backed at once
                else
BK_N            equ     2               ; (the program's code, an accessory's)
                endc
BK_RUNS         equ     16              ; runs each
BK_H            equ     0               ; its handle ($FF free)
BK_DRV          equ     1
BK_NR           equ     2
BK_R            equ     3               ; (first sector 2, sectors 2)
; (2026-12-27) a program's code, in its own file (VMLoadVLIR with r0 = 0):
; BK_DRV's bit 7 set: never written, and each unit's addresses corrected as
; it is read (vmmgr.asm cd_fix)
BK_BS           equ     BK_R+BK_RUNS*4  ;   the program's first page in memory
BK_UN           equ     BK_BS+1         ;   a unit's sectors: 8 (2K) or 32
BK_ENT          equ     BK_UN+1
; the far calls' return (farcall.asm fc_ret), from the vector's address on: by it
; the manager finds who waits (vmmgr.asm ci_wait; farcall.asm checks it)
FC_RETO         equ     126

SS_H            equ     0               ; a stream's state: the handle,
SS_P            equ     1               ;   the page mapped ($FF none),
SS_A            equ     2               ;   its address,
SS_D            equ     4               ;   written to
SS_ENT          equ     5

; the first piece of an I/O, and how many (32: the page): in fixed RAM,
; for the manager and the streams module both
pv_pc           equ     VM_SHARE+2
pv_np           equ     VM_SHARE+3
; (2026-12-27) how many waiting code segments each frame belongs to (its
; "homes": apps/farcall.asm); such a frame is never given back to the pool,
; and only lent to data
fc_cnt          equ     VM_SHARE+4      ; (VM_FRAMES bytes)
; (2026-12-27) the handle of the program's own code + 1, 0 none ($FF while
; it is made): it needs no place on HyFS
cd_h            equ     VM_SHARE+8
; (2026-12-27) the running desk accessory's own code: its handle + 1, bit 7 as
; vmCode's; 0 none (vmCode and cd_h stay the application's)
cd_d            equ     VM_SHARE+9
; a page's flags while it is in a frame: a program's own code (cd_fix)
VP_COD          equ     $02
; vmCode's bit 7: 8K pages whose far calls count 2K pieces (page = piece / 4)
CD_PCS          equ     $80
