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
