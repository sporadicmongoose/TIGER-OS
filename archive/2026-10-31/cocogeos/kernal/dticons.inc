; dticons.inc - 16x20 DeskTop icons for CoCo 2 (Level 1)

dt_ic_doc
                fcb     $80+40          ; 40 literal bytes for BitmapUp
                fdb     $7FE0
                fdb     $4010
                fdb     $4008
                fdb     $5F04
                fdb     $403E
                fdb     $4002
                fdb     $5FFA
                fdb     $4002
                fdb     $5FFA
                fdb     $4002
                fdb     $5FE2
                fdb     $4002
                fdb     $5F82
                fdb     $4002
                fdb     $4002
                fdb     $4032
                fdb     $407A
                fdb     $4032
                fdb     $7FFE
                fdb     $3FFF

dt_ic_paint
                fcb     $80+40          ; 40 literal bytes for BitmapUp
                fdb     $7FE0
                fdb     $4010
                fdb     $4008
                fdb     $4004
                fdb     $403E
                fdb     $4002
                fdb     $5D5A
                fdb     $5CA6
                fdb     $5D5A
                fdb     $4002
                fdb     $4BBA
                fdb     $555A
                fdb     $4BBA
                fdb     $4002
                fdb     $400A
                fdb     $401A
                fdb     $4432
                fdb     $4E42
                fdb     $7FFE
                fdb     $3FFF

dt_ic_calc
                fcb     $80+40          ; 40 literal bytes for BitmapUp
                fdb     $0000
                fdb     $7FFC
                fdb     $4004
                fdb     $5FE4
                fdb     $52A4
                fdb     $5FE4
                fdb     $4004
                fdb     $5B64
                fdb     $5B64
                fdb     $4004
                fdb     $5B64
                fdb     $5B64
                fdb     $4004
                fdb     $5B64
                fdb     $5B64
                fdb     $4004
                fdb     $5B64
                fdb     $5B64
                fdb     $7FFC
                fdb     $3FFE

dt_ic_notepad
                fcb     $80+40          ; 40 literal bytes for BitmapUp
                fdb     $7FE0
                fdb     $4010
                fdb     $4008
                fdb     $4004
                fdb     $403E
                fdb     $4002
                fdb     $6AA2
                fdb     $6AA2
                fdb     $4002
                fdb     $5FFA
                fdb     $4002
                fdb     $5FFA
                fdb     $4002
                fdb     $5FFA
                fdb     $4002
                fdb     $5FC2
                fdb     $4002
                fdb     $4002
                fdb     $7FFE
                fdb     $3FFF

dt_ic_drive
                fcb     $80+40          ; 40 literal bytes for BitmapUp
                fdb     $0000
                fdb     $0000
                fdb     $7FFE
                fdb     $4002
                fdb     $5FF2
                fdb     $5012
                fdb     $5792
                fdb     $5012
                fdb     $5FF2
                fdb     $4002
                fdb     $4002           ; rows 10-14 left open: the drive's
                fdb     $4002           ; letter (or "?") is drawn in here at
                fdb     $4002           ; run time, as GEOS draws it inside
                fdb     $4002           ; the icon
                fdb     $4002
                fdb     $4002
                fdb     $599A
                fdb     $7FFE
                fdb     $3FFF
                fdb     $0000

dt_ic_trash
                fcb     $80+40          ; 40 literal bytes for BitmapUp
                fdb     $03C0
                fdb     $0420
                fdb     $3FFC
                fdb     $2004
                fdb     $3FFC
                fdb     $1008
                fdb     $1248
                fdb     $1248
                fdb     $1248
                fdb     $1248
                fdb     $1248
                fdb     $1248
                fdb     $1248
                fdb     $1248
                fdb     $1248
                fdb     $1248
                fdb     $1008
                fdb     $0FF0
                fdb     $07E0
                fdb     $0000

dt_ic_printer
                fcb     $80+40          ; 40 literal bytes for BitmapUp
                fdb     $0000
                fdb     $0FF0
                fdb     $0810
                fdb     $0BD0
                fdb     $0810
                fdb     $0BD0
                fdb     $0810
                fdb     $7FFE
                fdb     $4002
                fdb     $5FFA
                fdb     $500A
                fdb     $5FFA
                fdb     $4002
                fdb     $4C32
                fdb     $7FFE
                fdb     $1008
                fdb     $17E8
                fdb     $1008
                fdb     $1FF8
                fdb     $0FF0
