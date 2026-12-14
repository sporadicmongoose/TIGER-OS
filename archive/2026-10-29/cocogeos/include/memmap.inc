; memmap.inc - CoCo 2 memory map (CoCo GEOS)
;
; All addresses live here and nowhere else (coding rule 3).
; Matches "CoCo 2 memory budget (draft)" in the design document.

DIRECT_PAGE     equ     $0000           ; $0000-$00FF  r0-r15, a0-a15, Kernal variables
SECVECS         equ     $0100           ; $0100-$0111  secondary vectors (JMPs), as Color BASIC
RESET_STUB      equ     $0112           ; $0112-$011F  reset hook stub (must be below $8000)
KEYBUF          equ     $0120           ; $0120-$012F  keyboard ring buffer, 16 bytes
SYS_TABLES      equ     $0130           ; $0130-$01FF  allocator bitmap, handles, swap tables
M_SAVE          equ     $01E0           ; $01E0-$01F3  pointer save-under (10 rows x 2)
PROC_TAB        equ     $0200           ; $0200-$027F  GEOS process table (16 x 8 bytes)
STACK_BASE      equ     $0280           ; $0280-$03FF  system stack (grows down from STACK_TOP)
STACK_TOP       equ     $0400
SCREEN          equ     $0400           ; $0400-$1BFF  PMODE 4 screen, 6K
SCREEN_SIZE     equ     6144
BACKBUF         equ     $1C00           ; $1C00-$33FF  background buffer, 6K
FREE_POOL       equ     $3400           ; $3400-$97FF  app, overlays, data, RAM cache
FREE_POOL_END   equ     $9800
KERNAL          equ     $9800           ; $9800-$FEFF  Kernal, drivers, system font, jump table
KERNAL_END      equ     $FF00
BUS_HOLE        equ     $BFE0           ; $BFE0-$BFFF  unusable in all-RAM mode (bus contention,
BUS_HOLE_END    equ     $C000           ;               The FACTS); nothing may be stored here
GEOS_JT         equ     KERNAL+$10      ; GEOS jump table: entry = GEOS_JT + (C64 address - $C100)

; Screen geometry (PMODE 4)
SCR_WIDTH       equ     256
SCR_HEIGHT      equ     192
SCR_BPR         equ     32              ; bytes per row

; Boot track as loaded by Disk BASIC 1.1's DOS command
; (checklist item 1: believed to load track 34 to $2600 and require "OS").
BOOT_LOAD       equ     $2600
BOOT_SIZE       equ     18*256          ; one full track
BOOT_END        equ     BOOT_LOAD+BOOT_SIZE

; Where the Phase 1 disk keeps the Kernal image: fixed sectors starting
; at track 28 (tracks 28-33 hold up to 108 sectors). The native file
; system (Phase 3) will reserve these as a system area.
KERNAL_TRACK    equ     28
