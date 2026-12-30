; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
; memmap.inc - CoCo 2 memory map (TIGER)
;
; All addresses live here and nowhere else (coding rule 3).
; Matches "CoCo 2 memory budget (draft)" in the design document.

DIRECT_PAGE     equ     $0000           ; $0000-$00FF  r0-r15, a0-a15, Kernal variables
SECVECS         equ     $0100           ; $0100-$0111  secondary vectors (JMPs), as Color BASIC
RESET_STUB      equ     $0112           ; $0112-$011F  reset hook stub (must be below $8000)
KEYBUF          equ     $0120           ; $0120-$012F  keyboard ring buffer, 16 bytes
SYS_TABLES      equ     $0130           ; $0130-$01FF  allocator bitmap, handles, swap tables
M_SAVE          equ     $01E0           ; $01E0-$01F3  pointer save-under (10 rows x 2)
msDrvV          equ     $01F4           ; $01F4-$01F5  (0.717) the pointing device's own
                                        ;   reader (0: the Kernal's joystick zones): a
                                        ;   hi-res interface's, set up by Start-up. In
                                        ;   SYS_TABLES: k_start clears it
PROC_TAB        equ     $0200           ; $0200-$026F  GEOS process table (14 x 8 bytes)
A_STUB          equ     $0270           ; $0270-$027F  (0.706) the A programs' stubs: the
                                        ;   same in every map (apps/vmatask.asm)
STACK_BASE      equ     $0280           ; $0280-$03FF  system stack (grows down from STACK_TOP)
STACK_TOP       equ     $0400
SCREEN          equ     $0400           ; $0400-$1BFF  PMODE 4 screen, 6K
SCREEN_SIZE     equ     6144
SV_AREA         equ     $1C00           ; $1C00-$27FF  the save-under area, 3K (0.525: the
                                        ;   back screen's 6K is gone; kernal/saveunder.asm)
sv_sp           equ     $1C00           ; $1C00-$1C01  the stack's top
sv_drop         equ     $1C02           ; $1C02        pushes that had no room at all
sv_xon          equ     $1C03           ; $1C03        the extended-RAM snapshot is in use
sv_blk          equ     $1C04           ; $1C04        its 8K block ($FF: no extended RAM)
recoverVector   equ     $1C05           ; $1C05-$1C06  GEOS: the program redraws r2-r4 (0: none)
sv_ft           equ     $1C07           ; $1C07-$1C0D  an entry: top, bottom, column,
sv_fb           equ     $1C08           ;   width, kind, its bytes' address
sv_fc           equ     $1C09
sv_fw           equ     $1C0A
sv_fk           equ     $1C0B
sv_fd           equ     $1C0C
sv_nc           equ     $1C0E           ; $1C0E-$1C10  a new entry: column, width; a row
sv_nw           equ     $1C0F
sv_r            equ     $1C10
ov_ux           equ     $1C11           ; $1C11-$1C12  a protected row's bytes under the box
sv_fp           equ     $1C13           ; $1C13-$1C14  an entry's rows in the pool (0.535), less k rows
sv_nb           equ     $1C15           ; $1C15-$1C16  a new entry's bytes
sv_k            equ     $1C17           ; $1C17        an entry: its first k rows are here ($FF: all)
sv_fdat         equ     $1C18           ; $1C18-$1C19  where they start
spr_save        equ     $1C1A           ; $1C1A-$1C6D  (2026-12-28; out of the Kernal, for room)
                                        ;   what sprite 1 covers: 21 rows x 4 (mouse.asm)
ffs_tab         equ     $1C6E           ; $1C6E-$1C81  (2026-12-28; kernal/files.asm's, for room
la_hdr          equ     $1C82           ; $1C82-$1C8E    too) FindFile's search path; the header of a
md_l            equ     $1C8F           ; $1C8F-$1C98    module being loaded; MakeDir's descriptor and
mv_cd           equ     $1C99           ; $1C99-$1C9C    sectors; MoveFile's folder
SV_BUF          equ     $1C9E           ; $1C9E-$27FF  the entries
SV_END          equ     $2800
FREE_POOL       equ     $2800           ; $2800-$7CFF  app, overlays, data, RAM cache (21K)
FREE_POOL_END   equ     $7D00
SYSFONT         equ     $7D00           ; $7D00-$7FFF  the system font (0.565,
SYSFONT_SZ      equ     $8000-SYSFONT   ;   2026-11-10: out of the Kernal, so a new font
                                        ;   needs no new Kernal): System's "System Font",
                                        ;   read at start-up after TIGER Prefs (cf_boot)

; GEOS standard disk and file buffers ($8000-$84FF)
diskBlkBuf      equ     $8000           ; $8000-$80FF  256-byte disk sector buffer
fileHeader      equ     $8100           ; $8100-$81FF  256-byte file header / VLIR index
curDirHead      equ     $8200           ; $8200-$82FF  256-byte BAM / volume header buffer
fileTrScTab     equ     $8300           ; $8300-$83FF  256-byte track/sector table
dirEntryBuf     equ     $8400           ; $8400-$841D  30-byte directory entry
DrACurDkNm      equ     $841E           ; $841E-$842F  18-byte drive 0 volume name
DrBCurDkNm      equ     $8430           ; $8430-$8441  18-byte drive 1 volume name
dataFileName    equ     $8442           ; $8442-$8452  17-byte data file name
dataDiskName    equ     $8453           ; $8453-$8464  18-byte data disk name
DrCCurDkNm      equ     $8465           ; $8465-$8476  18-byte drive 2 volume name (0.545:
DrDCurDkNm      equ     $8477           ; $8477-$8488  drive 3's; C and D had none: their
                                        ;   names fell on dataFileName: a hard drive as C)
sndCfg          equ     $84A1           ; $84A1-$84A4  (0.606) the sound device (Settings > Sound;
                                        ;   TIGER Prefs 42-45): 0 found by TIGER, 1 the
                                        ;   Speech/Sound Cartridge, 2 the Orchestra-90, 3 the
                                        ;   Games Master Cartridge, 4 the CoCo's own sound;
                                        ;   then the Games Master's Multi-Pak slot (0 none, 1-4);
                                        ;   (0.612) the software voice: 0 male, 1 female; its
                                        ;   speed: 0 normal, 1 slower, 2 faster
kbDrvV          equ     $84A5           ; $84A5-$84A6  (0.614) the keyboard driver's scan
                                        ;   routine (kernal/kbd.asm; KeyDriver)
DT_PATHN        equ     $84A7           ; $84A7        (0.638) the deskTop's folders deep (DT_PATH),
DT_PATHD        equ     $84A8           ; $84A8          their drive ($FF none),
DT_PATHC        equ     $84A9           ; $84A9-$84AA    the folder they lead to (GetCurDir); kept
                                        ;   out of its module, valid with DTK_V
bw_p            equ     $84AB           ; $84AB  (2026-12-28) the page hyborrow.asm chose
cbSeq           equ     $84AC           ; $84AC-$84AD  (2026-12-29) the clipboard: a number, another after each
                                        ;   change; 0 (Start-up): nothing copied yet (apps/clipbd.asm)
DT_WOPEN        equ     $84AE           ; $84AE        (0.652) the File Manager window open (not 0),
                                        ;   kept while programs run; a fresh start: closed
                                        ;   (2026-11-15: a bare desk at start-up)
DT_CURDRV       equ     $84AF           ; $84AF        (0.720) the deskTop's current drive (0 = A), kept
                                        ;   while programs run, so it comes back to the drive
                                        ;   a program was opened from; $FF: the system drive
thmPtr          equ     $84B0           ; $84B0-$84B1  (0.713) the theme in use: its record
                                        ;   (include/theme.inc), 0 none: the Kernal's own
                                        ;   shape and the defaults
db_itab         equ     $84B2           ; $84B2-$84FD  (0.713) the dialog box's icons (count,
                                        ;   3 bytes, then 9 of 8): out of the Kernal's
                                        ;   code for room (kernal/dlgbox.asm)
devTab          equ     $84FE           ; $84FE        (0.722) the I/O manager's device
                                        ;   table: its page (include/devtab.inc),
                                        ;   made by Start-up; 0 none
stLast          equ     $84FF           ; $84FF        (2026-12-19) Settings: the category
                                        ;   last opened (apps/settings.asm); bit 7: open
                                        ;   Settings again when its panel closes
win3            equ     $84A0           ; $84A0        (0.600) what the window (0.680: $2000-$3FFF)
                                        ;   shows between uses: the CoCo's own RAM, or a
                                        ;   window library's block while it runs (kernal/
                                        ;   fontx.asm); every use of the window puts it back
;----------------------------------------------------------------------
; (2026-12-22) Platform capabilities, platCaps (below; set by
; plat_init in kernal/util.asm). Ask for the capability, not the machine.
; (2026-12-22: moved here from hw.inc, so programs can test them)
;----------------------------------------------------------------------
PC_MMU          equ     $01             ; an MMU maps 8K blocks into the CPU's 64K
PC_TWO_TASKS    equ     $02             ; two maps, switched by one register
PC_CONST_RAM    equ     $04             ; $E000-$FEFF is the same RAM in every map
PC_GIME_VIDEO   equ     $08             ; the GIME's video modes
PC_PALETTE      equ     $10             ; programmable palette registers
PC_FAST_CLOCK   equ     $20             ; the 1.79 MHz clock is safe (set)
PC_CPU_6309     equ     $40             ; a 6309 (the CPU, not the machine)
PC_RAM_BANKS    equ     $80             ; RAM past the 64K for virtual memory
platID          equ     $848A           ; $848A        (2026-12-22) the machine, set at start-up (plat_init):
                                        ;   0 Color Computer 2 as it is, 1 with a MOOH cartridge, 2 a
                                        ;   Color Computer 3; bit 7: a Dragon (-DDRAGON)
platCaps        equ     $848C           ; $848C        (2026-12-22) what the machine can do (PC_* above):
                                        ;   code asks for a capability, never for the machine
isGEOS          equ     $848B           ; $848B        GEOS format flag ($FF = GEOS)
numDrives       equ     $848D           ; $848D        GEOS: drives on the system (1-4)
driveType       equ     $848E           ; $848E-$8491  GEOS: each drive's type (DRV_*,
                                        ;              geosconst.inc; 0 = none)
mpiCfg          equ     $8492           ; $8492-$8493  the cartridges whose Multi-Pak slot cannot
                                        ;   be read, as the user placed them (0.548; Settings >
                                        ;   Multi-Pak; TIGER Prefs 40-41): the MOOH's slot, the IDE
                                        ;   interface's (1-4; 0: not placed, the IDE found by trying)
; ($8494-$8495: sndCfg until 0.612, moved to $84A1 for its voice)
dskReg          equ     $8494           ; $8494        (0.616) DSKREG's shadow (the latch is
                                        ;   write only): the floppy driver's, kept here so the
                                        ;   CoCo SDC driver, which shares $FF40, puts it back
                                        ;   when it leaves its command mode
joyPort         equ     $8495           ; $8495        (0.618) the joystick port in use (0 right,
                                        ;   1 left): InpApply copies inpCfg+13 here; the
                                        ;   Joystick panel only on OK (a port changed at
                                        ;   once took the pointer away from OK)
curRecord       equ     $8496           ; $8496        current VLIR record number
usedRecords     equ     $8497           ; $8497        number of VLIR records in file
fileWritten     equ     $8498           ; $8498        VLIR file modified flag
fileSize        equ     $8499           ; $8499-$849A  16-bit file size in blocks
DTK_ID          equ     $849B           ; $849B-$849C  (0.558) the deskTop's menus are of this
DTK_DRV         equ     $849D           ; $849D          disk (ID) and drive, kept out of its
DTK_NDA         equ     $849E           ; $849E          module so a deskTop read again from the
DTK_V           equ     $849F           ; $849F          disk need not look through the folders
                                        ;                for them: DT_DANM's count, DTK_V $5A
                                        ;                valid (cleared by cf_boot)

; Memory manager tables. The design document reserves SYS_TABLES
; ($0130-$01FF) for "allocator bitmap, handles, swap tables", but that
; area is now full of GUI and GEOS state (see kvars.inc), so the tables
; sit above the GEOS file buffers instead, in the region between them and
; the Kernal that belonged to nothing else.
ALLOC_MAP       equ     $8500           ; $8500-$851F  256 pages, one bit each
HANDLE_TAB      equ     $8520           ; $8520-$859F  32 handles x 4 bytes
diskChanged     equ     $85A0           ; $85A0        a utility changed the disk: the
                                        ;              deskTop reads it again
utilCmd         equ     $85A1           ; $85A1        what the deskTop asks a utility
                                        ;              to do (Format: 0 format, 1 erase)
utilDrive       equ     $85A2           ; $85A2        the drive a utility works on (the
                                        ;              deskTop's; utilities load from A)
utilDest        equ     $85A3           ; $85A3        File Copy: the drive to copy to
utilName        equ     $85A4           ; $85A4-$85B4  File Copy: the file's name (17)
kmsOn           equ     $85B5           ; $85B5        keyboard mouse on (CLEAR+@ toggles)
trashLsn        equ     $85B6           ; $85B6-$85B7  the deskTop's disk's /.Trash (FD LSN) for the Trash accessory
clkAsked        equ     $85B8           ; $85B8        the Clock panel offered since start-up (cleared by cf_boot)
dtApA           equ     $85B9           ; $85B9        drive A's applications in DT_APNM (the deskTop; cleared by cf_boot)
sysDrv          equ     $85BA           ; $85BA        the system drive (0-3): where System, the
                                        ;   deskTop and TIGER Prefs are read (0.546: drive A, the
                                        ;   boot disk, until a hard drive with a System folder
                                        ;   takes over; cleared by cf_boot; apps/drivers.asm)
swOnly          equ     $8489           ; $8489        the only drive whose swap file is used
                                        ;   ($FF: every drive's; 0.545, 2026-11-09:
                                        ;   with a hard drive, its swap file alone, at any
                                        ;   size: apps/drivers.asm sets it)
VM_VARS         equ     $85BB           ; $85BB-$85D2  the VM Manager's variables (it is a
                                        ;              module: its own code is read-only)
clkFmt          equ     $85D3           ; $85D3        the clock's format (Clock panel, TIGER
                                        ;   Prefs byte 7): bit 0 24-hour; bits 1-2
                                        ;   the date: 0 MM/DD/YY, 1 DD/MM/YY, 2 YY-MM-DD
CLK_24H         equ     $01
CLK_DMY         equ     $02
CLK_YMD         equ     $04
vidFull         equ     $85D4           ; $85D4        a full-screen mode is on: PMODE + 1 (0: the GUI)
vidQuit         equ     $85D5           ; $85D5        CLEAR+BREAK pressed in full-screen mode
vidCfg          equ     $85D6           ; $85D6-$85DD  the video driver's settings (TIGER Prefs 24-31):
                                        ;   0 screen (0 black and white, 1 artifact colour),
                                        ;   1 colours (the artifact phase: 0 normal, 1 swapped)
                                        ;   2 the desk's background; 3 (2026-12-27) the
                                        ;   names under icons: 0 the system font, 1 small
                                        ;   5 the wallpaper; 6 (2026-12-19) the Color
                                        ;   Computer 3's monitor: 0 RGB, 1 composite; 7 the
                                        ;   machine, set by Start-up: 3 a Color Computer 3,
                                        ;   else 0 (the Display panel's condition)
uiTheme         equ     vidCfg+4        ;   4 the theme: 0 TIGER's (the only one; kept for
                                        ;   themes later: docs/ui-design.md). The Classic
                                        ;   GEOS look is gone (0.527-0.532)
inpCfg          equ     $85DE           ; $85DE-$85ED  the Input settings (TIGER Prefs 8-23; the Input panel):
kmsKeys         equ     inpCfg          ;   0-4 the keyboard mouse's keys, as matrix indexes (row*8 +
                                        ;   column): up, down, left, right, button; 5 its speed,
                                        ;   6 delay until repeat, 7 repeat speed, 8 double-click
                                        ;   speed (levels 0-4, 2 the default); 9 the double-click
                                        ;   time in frames (from 8); 15 "I" (the block is set)
dblClkTime      equ     inpCfg+9
kmsSpd          equ     inpCfg+10       ;   10-12 the keyboard mouse's start, acceleration and top
                                        ;   speed (from 5; the joystick's: m_min, m_acc, m_max)
VM_SS           equ     $85EE           ; $85EE-$85F7  the stream registers' state (2 x 5: the
                                        ;   handle and page mapped ($FF none), its address,
                                        ;   written to)
moohN           equ     $85F8           ; $85F8  MOOH cartridge: its 8K blocks virtual memory
                                        ;   uses (0: no MOOH; blocks 0 to moohN-1)
mmuKind         equ     $85F9           ; $85F9  the RAM behind an MMU: 0 none, 1 a MOOH
                                        ;   cartridge, 2 a CoCo 3's own (
                                        ;   2026-11-03: Level I uses only its RAM)
moohB0          equ     $85FA           ; $85FA  the first of moohN blocks ($30: a 128K CoCo 3)
scrWidth        equ     $85FB           ; $85FB-$85FC  the screen's width in pixels (
                                        ;   2026-11-07: programs read the screen's size, as
                                        ;   geoWrite 128 reads graphMode, and never assume it)
scrHeight       equ     $85FD           ; $85FD  its height (256 x 192 on a CoCo 2)
tickRate        equ     $85FE           ; $85FE  vertical syncs a second: 60 NTSC, 50 PAL (measured
                                        ;   at start-up; 2026-11-07: NTSC first, PAL too)
daReply         equ     $85FF           ; $85FF  a deskTop accessory's answer (TIGER Info, Clock Info,
                                        ;   Settings): nonzero = run the panel named in utilName next
MAPBUF          equ     $8600           ; $8600-$86FF  a sector of the allocation map
                                        ;              (720K disks: 2 sectors of map)
DT_ICACHE       equ     $8700           ; $8700-$8AFF  the deskTop's caches, kept out of its
                                        ;   (16 header icons)
DT_DANM         equ     $8B00           ; $8B00-$8B65    the desk accessories' names (6 x 17)
DT_APNM         equ     $8B66           ; $8B66-$8BFE    the applications' names (9 x 17; the
                                        ;   user, 2026-11-03: they live in folders)
m_image         equ     $8C00           ; $8C00-$8D3F  the pointer: 8 shifts x 10 rows x halo,
                                        ;   arrow words (0.525: out of the Kernal; SetMsePic)
gde_tab         equ     $8D40           ; $8D40-$8E7F  (0.714) GetDirEntries' table: 64 x (FD,
                                        ;   directory sector, offset), out of the
                                        ;   Kernal's code for room (kernal/files.asm)
db_sv_vec       equ     $8E80           ; $8E80-$8ECB  (0.714) out of the Kernal's code for
db_sv_font      equ     $8E90           ;   room: what a dialog box (kernal/dlgbox.asm)
da_sv_vec       equ     $8EA0           ;   and a desk accessory (kernal/files.asm) keep
da_sv_font      equ     $8EB0           ;   of the program's vectors, font and
da_sv_vreg      equ     $8EC0           ;   registers while they run
dc_desc         equ     $8EDA           ; $8EDA-$8EDF  (2026-12-28) "Display Calls", loaded by the
                                        ;   Display Manager (apps/tdraw.asm): its descriptor
barStyle        equ     $8ECE           ; $8ECE  (2026-12-30) the menu bar or the task bar, as it is to
                                        ;   be now (include/barstyle.inc makes it at start-up; the
                                        ;   registry's Taskbar/Style):
BS_MENU         equ     0               ;   the menu bar, never a task bar
BS_WIN          equ     1               ;   the menu bar; the task bar over programs with windows
BS_TASK         equ     2               ;   the task bar, the deskTop's too
glPage          equ     $8ECF           ; $8ECF  (2026-12-30) a graphics card's table: its page
                                        ;   (include/tigergl.inc), 0 none; cleared by Start-up
barRows         equ     $8EFD           ; $8EFD  the rows at the screen's foot that are the bar's (0:
                                        ;   none): windows and the deskTop stay above them
textTo          equ     $8EFE           ; $8EFE-$8EFF  (2026-12-29) where PutChar draws: 0 the
                                        ;   screen, else a record: fdb row 0's address, fcb bytes a
                                        ;   row (a bit a dot, 1 white). r11, r1H, windowTop,
                                        ;   windowBottom, rightMargin: dots and rows there. Record
                                        ;   and rows not in $2000-$3FFF (a font in extended RAM is
                                        ;   read there). Set, draw, 0 again before anything else
VM_SHARE        equ     $8ED0           ; $8ED0-$8EDF  (2026-12-27) the VM Manager's core and its
                                        ;   on-demand parts: +0..+1 the core's data base (not yet
                                        ;   used), +2 pv_pc and +3 pv_np (the pieces' first and
                                        ;   how many: the core and "VM Streams" both), +4..+7
                                        ;   fc_cnt (far calls: the frames kept for waiting
                                        ;   segments), +8 cd_h (its own code), +9 cd_d (an
                                        ;   accessory's), +10 dc_desc.
fc_ctx          equ     $8ECD           ; $8ECD        (2026-12-28) far calls: who runs, a bit: the
                                        ;   program $80, a background task $40-$08
dt_wpy          equ     $8EEC           ; $8EEC  (2026-12-28) how far the deskTop's window is
dt_wpx          equ     $8EED           ; $8EED-$8EEE  moved from its first place: rows, dots,
dt_wpc          equ     $8EEF           ; $8EEF    the dots in bytes
BW_SEG          equ     3               ; $8EF0-$8EFA  (2026-12-27) a program's pages lent
bw_n            equ     $8EF0           ;   (drivers/hyborrow.asm): pieces lent, the area's
bw_cnt          equ     $8EF1           ;   next sector, what File Tools says of its call, where
bw_ix           equ     $8EF2           ;   the caller's r0-r15 are on the stack, and the
bw_sp           equ     $8EF3           ;   pieces: first page, last page (none: $FF, 0)
bw_tab          equ     $8EF5
bw_lsn          equ     $8EFB           ; $8EFB-$8EFC  the bootstrap area's first LSN, 0 none
DT_POS          equ     $8EE0           ; $8EE0-$8EEB  (2026-12-28) the desk's icons (4 drives,
DT_POSN         equ     12              ;   Trash, Printer): each one's byte column and
                                        ;   top row, 0 its own place (TIGER Prefs 64-75;
                                        ;   apps/desktop/desktop.asm, dt_place)
gimeNat         equ     $8ECC           ; $8ECC  (2026-12-27) a Color Computer 3's INIT0 ($FF90, which
                                        ;   can't be read) as last written, EOR GIME_INIT0: bit 7
                                        ;   the GIME's own video modes (the video drivers'), bit 4
                                        ;   its FIRQs on (GIME Sound's, Scheduler 3's). Whoever
                                        ;   writes INIT0 changes its own bit here, IRQs held, and
                                        ;   writes GIME_INIT0 EOR this. Cleared by Start-up
DT_TITLE        equ     $8F00           ; $8F00-$8F9F    module so the accessories fit beside
DT_PATH         equ     $8FA0           ; $8FA0-$9027    it: header icons (32), title, folders
VM_PT           equ     $9028           ; $9028-$9127  virtual memory: page table (128 x 2)
VM_SB           equ     $9128           ; $9128-$9187  swap slots in use (1 bit each: 768)
FC_WT           equ     $9188           ; $9188-$91A7  (2026-12-27) far calls: the pieces that wait
                                        ;   (or run): 16 x (page's number + $80, 0 none; its
                                        ;   frame + the bits, as fc_ctx, of who waits there).
                                        ;   No gaps. Cleared with the tables around it
VM_FR           equ     $91A8           ; $91A8-$91B7  RAM frames (4 x 4)
VM_OBJ          equ     $91B8           ; $91B8-$91D7  VM handles (16 x 2: first page, count)
VM_AGE          equ     $91D8           ; $91D8        the mapping clock
VM_END          equ     $91D9
DC_TAG          equ     $91D9           ; $91D9-$91E4  disk cache: 3 x (drive, LSN, age)
DC_ID           equ     $91F1           ; $91F1-$91F8  each drive's disk ID, as last seen
DC_CLK          equ     $91F9           ; $91F9        the cache's use clock
wAddr           equ     $91E5           ; $91E5-$91EC  the window registers' addresses (VMSync:
                                        ;   where w0-w3's pages are, 2 bytes each)
VM_WC           equ     $91ED           ; $91ED-$91F0  the pages windows 0-3 hold now ($FF none)
vmCode          equ     $91FA           ; $91FA  far calls: the VM handle holding the code segments
fc_cur          equ     $91FB           ; $91FB  the segment running now ($FF: resident code)
fc_base         equ     $91FC           ; $91FC-$91FD  where it is
tkIx            equ     $91FE           ; $91FE  the Toolkit call being made (3 x its number)
uiNoAsk         equ     $91FF           ; $91FF  (0.631) questions not to ask again:
                                        ;   bit 0 the joystick-port one (TIGER Prefs 46;
                                        ;   apps/portask.inc); bit 1 (2026-12-19) the
                                        ;   Color Computer 3's RGB or composite one,
                                        ;   answered (apps/clock.asm mon_ask);
                                        ;   bit 2 (2026-12-27, reserved) colour
                                        ;   fills on (RG6's artifact colours): the
                                        ;   red or blue question asked
                                        ;   bits 6-7 (2026-12-30) the user's choice of
UB_MENU         equ     $40             ;   the menu bar
UB_TASK         equ     $80             ;   or the task bar; neither: by the machine
DC_DATA         equ     $9200           ; $9200-$94FF  disk cache: 3 sectors (
                                        ;              2026-11-02; the I/O manager's)
MM_BASE         equ     $9500           ; $9500-$97FF  the memory manager (out of the
                                        ;              Kernal, 2026-11-02); the
                                        ;              Kernal image is loaded from here

KERNAL          equ     $9800           ; $9800-$FEFF  Kernal, drivers, system font, jump table
KERNAL_END      equ     $FF00
BUS_HOLE        equ     $BFE0           ; $BFE0-$BFFF  unusable in all-RAM mode (bus contention,
BUS_HOLE_END    equ     $C000           ;               The FACTS); nothing may be stored here
GEOS_JT         equ     KERNAL+$10      ; GEOS jump table: entry = GEOS_JT + (C64 address - $C100)
TIGER_JT        equ     GEOS_JT+$200    ; TIGER's own calls (tools/tiger_jumptable.txt)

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
