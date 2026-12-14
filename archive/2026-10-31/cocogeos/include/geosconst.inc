; geosconst.inc - GEOS constants used by the Kernal (values from geosConstants)
SET_UNDERLINE   equ     %10000000
SET_BOLD        equ     %01000000
SET_REVERSE     equ     %00100000
SET_ITALIC      equ     %00010000
SET_OUTLINE     equ     %00001000
BACKSPACE       equ     8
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
MENU_ACTION     equ     $00
SUB_MENU        equ     $80
DYN_SUB_MENU    equ     $40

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
HDR_NOT_THERE   equ     $20
NO_SYNC         equ     $21
DBLK_NOT_THERE  equ     $22
DAT_CHKSUM_ERR  equ     $23
WR_VER_ERR      equ     $25
WR_PR_ON        equ     $26
HDR_CHKSUM_ERR  equ     $27
BYTE_DEC_ERR    equ     $2E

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

