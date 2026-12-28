; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: LGPL-2.1-or-later WITH LicenseRef-TIGER-static-linking-exception
; geosconst.inc - GEOS constants used by the Kernal (values from geosConstants)
SET_UNDERLINE   equ     %10000000
SET_BOLD        equ     %01000000
SET_REVERSE     equ     %00100000
SET_ITALIC      equ     %00010000
SET_OUTLINE     equ     %00001000
BACKSPACE       equ     8
; GEOS key codes (const.inc). TIGER's CoCo keys: LEFT = KEY_LEFT (8, the
; same code as BACKSPACE: GEOS moves left with it), SHIFT-LEFT = KEY_DELETE
; (delete the character before), SHIFT-RIGHT = KEY_TAB (
; 2026-11-01: the arrows as arrows, SHIFT for deleting and the rest)
KEY_LEFT        equ     8
KEY_TAB         equ     9
KEY_INSERT      equ     28
KEY_DELETE      equ     29
KEY_UP          equ     16
KEY_DOWN        equ     17
KEY_HOME        equ     18
KEY_CLEAR       equ     19
KEY_STOP        equ     22
KEY_ESC         equ     27              ; SHIFT+BREAK (GEOS 128's KEY_ESC)
KEY_F1          equ     1               ; CLEAR+1..8: GEOS's function keys
KEY_F2          equ     2
KEY_F3          equ     3
KEY_F4          equ     4
KEY_F5          equ     5
KEY_F6          equ     6
KEY_F7          equ     14
KEY_F8          equ     15
KEY_F9          equ     12              ; CLEAR+9, CLEAR+0: TIGER's own
KEY_F10         equ     7               ;   (codes no GEOS key uses on the CoCo)
KEY_RIGHT       equ     30
; TIGER drive types (driveType, numDrives: memmap.inc), set by the Drives
; control panel and kept in the file "TIGER Prefs" (2026-11-01,
; as GEOS's CONFIGURE). Three things a drive is, as bits (0 = no drive):
; its tracks (bits 0-1), its sides (bit 2) and its size (bit 3: 3 1/2"
; drives with 40 tracks and 5 1/4" ones with 80 existed too). 18 sectors of
; 256 bytes a track, a side.
DRV_NONE        equ     0
DRV_T35         equ     1               ; 35 tracks (the CoCo's standard)
DRV_T40         equ     2               ; 40 tracks
DRV_T80         equ     3               ; 80 tracks
DRV_TRACKS      equ     %00000011
DRV_DS          equ     %00000100       ; double sided
DRV_35IN        equ     %00001000       ; a 3 1/2" drive (else 5 1/4")
DRV_SS35        equ     DRV_T35         ; the default
DRV_KIND        equ     %11110000       ; (0.544) its driver: 0 the boot disk's,
                                        ;   (0.746: bit 7 too, as GEOS marks
                                        ;   a RAM drive: kinds 8-15 RAM disks)
DRK_DW          equ     %00010000       ;   1 DriveWire (the bit banger),
DRK_BK          equ     %00100000       ;   2 DriveWire (the Becker port),
DRK_IDE         equ     %00110000       ;   3 an IDE hard drive
DRK_HD          equ     %01000000       ;   (0.560) 4 a hard drive image on the
                                        ;   boot disk's own driver: DriveWire
                                        ;   (FujiNet) serving the IDE image,
                                        ;   the server's drive by its letter
DRK_SDC         equ     %01010000       ;   (0.616) 5 a CoCo SDC image (its
                                        ;   command mode, drivers/sdc.asm)
DRK_MSD         equ     %01100000       ;   (0.666) 6 the MOOH's SD card
                                        ;   (drivers/moohsd.asm)
DRK_VHD         equ     %01110000       ;   (0.738) 7 an emulator's virtual
                                        ;   hard disk (VCC, MAME: $FF80-$FF85;
                                        ;   drivers/vhd.asm)
DRK_PSG         equ     %10000000       ;   (0.746) 8 RAM0, the CoCoPSG's
                                        ;   512K RAM (drivers/psgram.asm)
DRK_AUTO        equ     %10010000       ;   (2026-12-19) 9 the hard drive that
                                        ;   answers at start-up: the virtual hard
                                        ;   disk, IDE, the MOOH's SD card or the
                                        ;   SDC (apps/drivers.asm dr_auto)
; A double-sided drive's side select is DSKREG bit 6, the same line as
; drive 3's select: with any double-sided drive, 3 drives at most.
TAB             equ     9
LF              equ     10
HOME            equ     11
CR              equ     13
ULINEON         equ     14
ULINEOFF        equ     15
REV_ON          equ     18
REV_OFF         equ     19
GOTOX           equ     20
GOTOY           equ     21
GOTOXY          equ     22
NEWCARDSET      equ     23
BOLDON          equ     24
ITALICON        equ     25
OUTLINEON       equ     26
PLAINTEXT       equ     27
MOVEPENTO       equ     1
LINETO          equ     2
RECTANGLETO     equ     3
NEWPATTERN      equ     5
ESC_PUTSTRING   equ     6
FRAME_RECTO     equ     7
PEN_X_DELTA     equ     8
PEN_Y_DELTA     equ     9
PEN_XY_DELTA    equ     10
SET_RUNABLE     equ     %10000000
SET_BLOCKED     equ     %01000000
SET_FROZEN      equ     %00100000
SET_NOTIMER     equ     %00010000
SET_MSE_ON      equ     %10000000
SET_MENUON      equ     %01000000
SET_ICONSON     equ     %00100000
KEYPRESS_BIT    equ     7
INPUT_BIT       equ     6
HORIZONTAL      equ     %00000000
VERTICAL        equ     %10000000
CONSTRAINED     equ     %01000000
UN_CONSTRAINED  equ     %00000000
MENU_SIDE       equ     %00100000       ; (2026-12-28) a bar up a pull-down's side (kernal/menu.asm)
MENU_ACTION     equ     $00
SUB_MENU        equ     $80
DYN_SUB_MENU    equ     $40
ITEM_DIM        equ     $20             ; (0.713, TIGER's; the CUA rules) with the
                                        ;   type: the item dimmed (drawn grey, not
                                        ;   chosen); a program sets and clears it

; dialog boxes (DoDlgBox)
DEF_DB_POS      equ     %10000000       ; type byte: default position
SET_DB_POS      equ     %00000000       ;   position follows (top,bot,left,right)
OK              equ     1               ; system icons, also the return values
CANCEL          equ     2
YES             equ     3
NO              equ     4
OPEN            equ     5
DISK            equ     6
DBTXTSTR        equ     11
DBVARSTR        equ     12
DBGETSTRING     equ     13
DBSYSOPV        equ     14
DBGRPHSTR       equ     15
DBGETFILES      equ     16
DBOPVEC         equ     17
DBUSRICON       equ     18
DB_USR_ROUTINE  equ     19

; Disk errors (geosConstants, geotech.txt Appendix I). TIGER returns these
; in X with the carry set; carry clear and X = 0 means the call worked.
NO_BLOCKS       equ     1
INV_TRACK       equ     2
INSUFF_SPACE    equ     3
FULL_DIRECTORY  equ     4
FILE_NOT_FOUND  equ     5
BAD_BAM         equ     6
UNOPENED_VLIR   equ     7
INV_RECORD      equ     8
OUT_OF_RECORDS  equ     9
STRUCT_MISMAT   equ     10
BFR_OVERFLOW    equ     11
CANCEL_ERR      equ     12
DEV_NOT_FOUND   equ     13
INCOMPATIBLE    equ     14
NAME_EXISTS     equ     15              ; TIGER: MakeDir / MoveFile, the name is there
DIR_NOT_EMPTY   equ     16              ; TIGER: DeleteFile on a folder with files in it
INV_PARAM       equ     17              ; TIGER: a call given a value it cannot take
IN_ITSELF       equ     18              ; TIGER: MoveFile, a folder into itself or one in it
IS_FOLDER       equ     19              ; TIGER: DupFile on a folder
HDR_NOT_THERE   equ     $20
NO_SYNC         equ     $21
DBLK_NOT_THERE  equ     $22
DAT_CHKSUM_ERR  equ     $23
WR_VER_ERR      equ     $25
WR_PR_ON        equ     $26
HDR_CHKSUM_ERR  equ     $27
DSK_ID_MISMAT   equ     $29             ; (0.745) GEOS's: the disk was changed under it
BYTE_DEC_ERR    equ     $2E
DOS_MISMATCH    equ     $73             ; (0.745) GEOS's: the drive's DOS is not the one expected
; (0.745) TIGER's own errors, $40-$7F (docs/error-codes.md); $80-$FE are a
; program's own; $FF: not available (yet). ErrorBox shows any of them.
NO_MEMORY       equ     $40             ; not enough memory (the pool, a block)
MOD_NOT_FOUND   equ     $41             ; a part of TIGER is not on the system disk
MOD_BAD         equ     $42             ; a part of TIGER on the disk is damaged
NO_DRIVER       equ     $43             ; a drive's driver could not be loaded
DEV_TIMEOUT     equ     $44             ; a device did not answer in time
DISK_CHANGED    equ     $45             ; the disk was changed under an open file
ACCESS_DENIED   equ     $50             ; (accounts) not allowed for this user
BAD_PASSWORD    equ     $51             ; (accounts) the password is not right
TOO_MANY_TASKS  equ     $60             ; (the Scheduler) no free task
NO_SUCH_TASK    equ     $61             ; (the Scheduler) no such task
MATH_OVF        equ     $6C             ; (the Math Library) the answer is too big
MATH_DIV0       equ     $6D             ; (the Math Library) divided by zero
MATH_TEXT       equ     $6E             ; (the Math Library) the text is not a number
NO_SOUND_DEV    equ     $70             ; (the Sound Library) this needs a sound device
PROG_ERR        equ     $80             ; $80-$FE: a program's own errors
NOT_AVAILABLE   equ     $FF             ; not available in this TIGER (k_unimpl)

; File Types (geosConstants)
NOT_GEOS        equ     0
BASIC           equ     1
ASSEMBLY        equ     2
DATA            equ     3
SYSTEM          equ     4
DESK_ACC        equ     5
APPLICATION     equ     6
APPL_DATA       equ     7
FONT            equ     8
PRINTER         equ     9
INPUT_DEVICE    equ     10
DISK_DEVICE     equ     11
SYSTEM_BOOT     equ     12
TEMPORARY       equ     13
AUTO_EXEC       equ     14
FOLDER          equ     $FE             ; TIGER: an RBF directory in a listing
                                        ;   (Get1stDirEntry), as Apple II GEOS has
                                        ;   folders (2026-11-01)

; File structure
SEQUENTIAL      equ     0
VLIR            equ     1

; Directory entry offsets (30-byte entry)
OFF_CFILE_TYPE  equ     0
OFF_DE_TR_SC    equ     1
OFF_INDEX_PTR   equ     1
OFF_FNAME       equ     3
OFF_GHDR_PTR    equ     19
OFF_GSTRUC_TYPE equ     21
OFF_GFILE_TYPE  equ     22
OFF_YEAR        equ     23
OFF_MONTH       equ     24
OFF_DAY         equ     25
OFF_HOUR        equ     26
OFF_MINUTE      equ     27
OFF_SIZE        equ     28

NULL            equ     0
DIR_FULL        equ     FULL_DIRECTORY

; Header block offsets (256-byte block)
O_GHIC_WIDTH    equ     2
O_GHIC_HEIGHT   equ     3
O_GHIC_PIC      equ     4
O_GHCMDR_TYPE   equ     68
O_GHGEOS_TYPE   equ     69
O_GHSTR_TYPE    equ     70
O_GHST_ADDR     equ     $47
O_GHEND_ADDR    equ     $49
O_GHST_VEC      equ     $4B
O_GHCLASS       equ     $4D
O_GHFNAME       equ     $4D
O_GHAUTHOR      equ     $61
O_GHINFO_TXT    equ     $A0

; TIGER: frames between the clicks of a double click (half a second)
DBL_CLICK_TIME  equ     30
; the default dialog box (DEF_DB_POS): x 32-223, y 32-127
DEF_DB_TOP      equ     48              ; 160 x 96, centred (TIGER's UI, 0.525;
DEF_DB_BOT      equ     143             ;   docs/ui-design.md); a box that does
DEF_DB_LEFT     equ     48              ;   not fit it gets GEOS's 192 x 96
DEF_DB_RIGHT    equ     207             ;   (GEOS_DB_*: db_fit)
GEOS_DB_TOP     equ     32
GEOS_DB_BOT     equ     127
GEOS_DB_LEFT    equ     32
GEOS_DB_RIGHT   equ     223

SET_LEFTJUST    equ     %10000000      ; PutDecimal: left justify
SET_SUPRESS     equ     %01000000      ; PutDecimal: no leading zeroes
