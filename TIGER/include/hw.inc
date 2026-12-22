; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
; hw.inc - Color Computer 2 hardware equates (TIGER)
;
; Only drivers and platform services may use these. Everything above the
; driver layer goes through the Kernal (coding rule 2).

;----------------------------------------------------------------------
; PIA 0  ($FF00-$FF03): keyboard rows, joystick comparator, HSYNC/VSYNC
;----------------------------------------------------------------------
PIA0_DA         equ     $FF00           ; A data: keyboard rows (in), joystick compare (bit 7)
PIA0_CA         equ     $FF01           ; A control: bit0 = HSYNC IRQ enable, bit3 = MUX select A
PIA0_DB         equ     $FF02           ; B data: keyboard column strobe (out); read clears VSYNC flag
PIA0_CB         equ     $FF03           ; B control: bit0 = VSYNC (FS) IRQ enable, bit3 = MUX select B

;----------------------------------------------------------------------
; PIA 1  ($FF20-$FF23): DAC, serial, VDG mode, sound, cartridge FIRQ
;----------------------------------------------------------------------
PIA1_DA         equ     $FF20           ; A data: bits 7-2 = 6-bit DAC, bit1 = RS-232 out, bit0 = cassette in
PIA1_CA         equ     $FF21           ; A control: bit0 = carrier detect FIRQ enable, bit3 = cassette motor
PIA1_DB         equ     $FF22           ; B data: bits 7-3 = VDG mode, bit1 = single-bit sound, bit0 = RS-232 in
PIA1_CB         equ     $FF23           ; B control: bit0 = cartridge FIRQ enable, bit3 = sound enable

; VDG mode bits written to PIA1_DB (bits 7-3)
VDG_AG          equ     %10000000       ; graphics mode
VDG_GM2         equ     %01000000
VDG_GM1         equ     %00100000
VDG_GM0         equ     %00010000
VDG_CSS         equ     %00001000       ; colour set select
VDG_RG6      equ     VDG_AG|VDG_GM2|VDG_GM1|VDG_GM0  ; 256x192, 2 colours
VDG_MASK        equ     %11111000

        ifdef   DRAGON
;----------------------------------------------------------------------
; (0.669) The Dragon's floppy controller (DragonDOS's cartridge): the
; WD2797 at $FF40-$FF43 and a write-only latch at $FF48: drive (bits 0-1,
; a number), motor, single density, precompensation, NMI on INTRQ. DRQ
; comes in on the cartridge line (PIA1 CB1, FIRQ): no HALT.
;----------------------------------------------------------------------
DSKREG          equ     $FF48           ; the latch
FDC_CMD         equ     $FF40           ; WD2797 command / status
FDC_TRK         equ     $FF41
FDC_SEC         equ     $FF42
FDC_DAT         equ     $FF43
DK_MOTOR        equ     %00000100
DK_SINGLE       equ     %00001000       ; single density (0: double)
DK_DENSITY      equ     0
DK_PRECOMP      equ     %00010000
DK_NMI          equ     %00100000       ; INTRQ to NMI
DK_DRIVE3       equ     0               ; (no side line: the command's bit 1)
DK_HALT         equ     0
FDC_SIDE1       equ     %00000010       ; Type II/III: side 1 (the 2797's SSO)
FDC_IBM         equ     %00001000       ; Type II: IBM sector sizes (code 1 = 256)
        else
;----------------------------------------------------------------------
; Floppy controller (Tandy Disk BASIC controller in the cartridge slot)
;----------------------------------------------------------------------
DSKREG          equ     $FF40           ; drive select, motor, density, HALT enable
FDC_CMD         equ     $FF48           ; WD1793 command / status
FDC_TRK         equ     $FF49
FDC_SEC         equ     $FF4A
FDC_DAT         equ     $FF4B

; DSKREG bits
DK_MOTOR        equ     %00001000       ; motor on
DK_PRECOMP      equ     %00010000       ; write precompensation
DK_DENSITY      equ     %00100000       ; 1 = double, which a CoCo disk is
DK_DRIVE3       equ     %01000000       ; drive select 3 (0-2 are bits 0-2)
DK_HALT         equ     %10000000       ; the controller may freeze the CPU
        endc

; WD1793 commands (step rate bits 00 = 6 ms at the 1 MHz clock)
FDC_RESTORE     equ     $00             ; Type I: step out until track 0
FDC_SEEK        equ     $10             ; Type I: step to the data register
FDC_STEPIN      equ     $50             ; Type I: one step in, update the register
FDC_STEPOUT     equ     $70             ; Type I: one step out, update
FDC_READ        equ     $80             ; Type II: read sector, single record
FDC_WRITE       equ     $A0             ; Type II: write sector, single record
FDC_READADDR    equ     $C0             ; Type III: the ID field
FDC_WRTRACK     equ     $F4             ; Type III: write a whole track (formatting),
                                        ;   with the 15 ms head settle
FDC_FORCEINT    equ     $D0             ; Type IV: stop, no interrupt

; WD1793 status. Bit 2 is Lost Data after a Type II command and Track 0
; after a Type I; bit 4 is Record Not Found or Seek Error the same way.
FDS_BUSY        equ     %00000001
FDS_DRQ         equ     %00000010
FDS_INDEX       equ     %00000010       ; Type I: the index pulse
FDS_LOST        equ     %00000100       ; Type II
FDS_TRK0        equ     %00000100       ; Type I
FDS_CRC         equ     %00001000
FDS_RNF         equ     %00010000       ; Type II
FDS_SEEKERR     equ     %00010000       ; Type I
FDS_WFAULT      equ     %00100000       ; Type II write (read: deleted data mark)
FDS_HEADLOADED  equ     %00100000       ; Type I
FDS_WPROT       equ     %01000000
FDS_NOTRDY      equ     %10000000

;----------------------------------------------------------------------
; Multi-Pak Interface
;----------------------------------------------------------------------
MPI_SLOT        equ     $FF7F           ; slot select (SCS and CTS)

;----------------------------------------------------------------------
; SAM (MC6883) - every register is a clear/set address pair:
; writing any value to the even address clears the bit, odd sets it.
;----------------------------------------------------------------------
SAM_V0C         equ     $FFC0           ; video mode bits V0-V2
SAM_V0S         equ     $FFC1
SAM_V1C         equ     $FFC2
SAM_V1S         equ     $FFC3
SAM_V2C         equ     $FFC4
SAM_V2S         equ     $FFC5
SAM_F0C         equ     $FFC6           ; display offset F0-F6 (address / 512)
SAM_F0S         equ     $FFC7
SAM_F1C         equ     $FFC8
SAM_F1S         equ     $FFC9
SAM_F2C         equ     $FFCA
SAM_F2S         equ     $FFCB
SAM_F3C         equ     $FFCC
SAM_F3S         equ     $FFCD
SAM_F4C         equ     $FFCE
SAM_F4S         equ     $FFCF
SAM_F5C         equ     $FFD0
SAM_F5S         equ     $FFD1
SAM_F6C         equ     $FFD2
SAM_F6S         equ     $FFD3
SAM_P1C         equ     $FFD4           ; page bit (not used)
SAM_P1S         equ     $FFD5
SAM_R0C         equ     $FFD6           ; CPU rate R0-R1 ("speed poke")
SAM_R0S         equ     $FFD7
SAM_R1C         equ     $FFD8
SAM_R1S         equ     $FFD9
SAM_M0C         equ     $FFDA           ; memory size M0-M1
SAM_M0S         equ     $FFDB
SAM_M1C         equ     $FFDC
SAM_M1S         equ     $FFDD
SAM_TYC         equ     $FFDE           ; map type 0: ROMs at $8000-$FEFF
SAM_TYS         equ     $FFDF           ; map type 1: all RAM

;----------------------------------------------------------------------
; No RAM vectors at $BFF2-$BFFF: the CPU always takes its vectors from the
; ROM (Phase 0), and $BFE0-$BFFF cannot hold data in all-RAM mode (bus
; contention, The FACTS). See BUS_HOLE in memmap.inc.
;----------------------------------------------------------------------
; Secondary vectors (Color BASIC convention): the ROM's vectors point at
; these RAM locations, each holding a 3-byte JMP. Confirmed in Phase 0:
; these are what run, in ROM mode and in all-RAM mode alike.
;----------------------------------------------------------------------
SV_SWI3         equ     $0100
SV_SWI2         equ     $0103
SV_SWI          equ     $0106
SV_NMI          equ     $0109
SV_IRQ          equ     $010C
SV_FIRQ         equ     $010F
OP_JMP          equ     $7E             ; JMP extended opcode

;----------------------------------------------------------------------
; Color BASIC reset hook (checklist item 3, to verify)
;----------------------------------------------------------------------
RSTFLG          equ     $0071           ; $55 = warm start through RSTVEC
RSTVEC          equ     $0072           ; address of a routine starting with NOP

;----------------------------------------------------------------------
; 6809 condition-code bits
;----------------------------------------------------------------------
CC_C            equ     $01
CC_V            equ     $02
CC_Z            equ     $04
CC_N            equ     $08
CC_I            equ     $10
CC_H            equ     $20
CC_F            equ     $40
CC_E            equ     $80

; MOOH memory cartridge (Tormod Volden; XRoar "cart mooh"): a CoCo 3-style
; MMU over 64 blocks of 8K. Task registers: one per 8K of the CPU's 64K,
; 6 bits; block $3F = the CoCo's own RAM in $0000-$DFFF; $E000-$FEFF is
; always cartridge RAM while the MMU is on. The VDG sees only the CoCo's.
MOOH_TR0        equ     $FFA0           ; task 0's registers ($FFA0-$FFA7)
MOOH_INIT0      equ     $FF90           ; bit 6 MMU on, bit 3 constant RAM
MOOH_TASK       equ     $FF91           ; bit 0 the task
MOOH_OWN        equ     $3F             ; the CoCo's own RAM
MOOH_KBLK       equ     $3E
MOOH_SYS        equ     $37             ; (0.709) the system's segment n (1-6) in block
                                        ;   $37 + n: a CoCo 2's SAM writes its own RAM
                                        ;   on every write, so a program's own map
                                        ;   would reach the system's own RAM             ; TIGER's: the Kernal's $E000-$FEFF
; The CoCo 3's GIME has the same MMU over its own RAM (128K: blocks $30-$3F;
; 512K: $00-$3F); the CPU's 64K is blocks $38-$3F, segment n in $38+n.
GIME_PAL0       equ     $FFB0           ; a palette register (reads back: a GIME)
GIME_OWN        equ     $38             ; segment 0's block in the 64K map
GIME_INIT0      equ     $CC             ; CoCo bit, MMU, $FExx constant, SCS
; (0.680, 2026-11-21) the
; paging window on a MOOH or a CoCo 3: segment 1, $2000-$3FFF, never the
; pool's nor the save-under area's there (kernal/start.asm mw_init); on a
; CoCo 2 a write into a mapped block also lands in the RAM under it, so
; that RAM is never anyone's. Libraries, fonts, the save-under snapshot,
; the VM Manager's and the disk cache's blocks are all seen through it.
WIN_SEG         equ     1
WIN_ADDR        equ     WIN_SEG*$2000
WIN_TR          equ     MOOH_TR0+WIN_SEG

;----------------------------------------------------------------------
; (2026-12-22) Platform capabilities, platCaps (memmap.inc; set by
; plat_init in kernal/util.asm). Ask for the capability, not the machine.
;----------------------------------------------------------------------
PC_MMU          equ     $01             ; an MMU maps 8K blocks into the CPU's 64K
PC_TWO_TASKS    equ     $02             ; two maps, switched by one register
PC_CONST_RAM    equ     $04             ; $E000-$FEFF is the same RAM in every map
PC_GIME_VIDEO   equ     $08             ; the GIME's video modes
PC_PALETTE      equ     $10             ; programmable palette registers
PC_FAST_CLOCK   equ     $20             ; the 1.79 MHz clock is safe (set)
PC_CPU_6309     equ     $40             ; (not set yet) a 6309
PC_RAM_BANKS    equ     $80             ; RAM past the 64K for virtual memory
PLAT_DRAGON     equ     $80             ; platID bit 7
