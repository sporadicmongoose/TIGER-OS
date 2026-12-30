; SPDX-FileCopyrightText: 2026 The TIGER contributors
; SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
; help: the commands
; a TigerSHELL command (include/shellcmd.inc, docs/tigershell.md)
                include "geosregs.inc"
                include "geosconst.inc"
                include "geosapi.inc"
                include "geosvars.inc"
                include "memmap.inc"
                include "shellcmd.inc"
                org     0
                SHCMD
                leax    s,pcr
                SH      SH_PUTS
                rts
s               fcc     "ls [-l]        list      cat FILE       show"
                fcb     13
                fcc     "cd DIR  pwd    folders   more FILE      by the page"
                fcb     13
                fcc     "cp FROM TO     copy      head tail FILE"
                fcb     13
                fcc     "mv FROM TO     move      grep TEXT FILE"
                fcb     13
                fcc     "rm FILE        delete    sort uniq wc FILE"
                fcb     13
                fcc     "mkdir rmdir    folders   cut  tr        parts, letters"
                fcb     13
                fcc     "touch FILE     make      cmp  diff      two files"
                fcb     13
                fcc     "find  du       all in    od FILE        its bytes"
                fcb     13
                fcc     "clip [FILE]    copy      paste          clipboard"
                fcb     13
                fcc     "df  free  date  cal  uname  echo  clear  mode 32|40|64"
                fcb     13
                fcc     "sh FILE  set NAME=VALUE  unset  exit"
                fcb     13
                fcc     "shutdown       TIGER ended"
                fcb     13,13
                fcc     "man NAME       more of one: man ls"
                fcb     13
                fcc     "A | B  a pipe  > >> <  files  ; && ||  in turn"
                fcb     13
                fcc     "* ?  names   $NAME $1 $?   ~ home   # a remark"
                fcb     13
                fcc     "TAB completes, UP recalls, BREAK stops"
                fcb     13
                fcc     "Type | as CLEAR+/ or !, ~ as CLEAR+."
                fcb     13,0
