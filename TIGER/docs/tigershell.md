# TigerSHELL

A shell on Unix's model for TIGER, in a Console window (docs/console.md). 0.2 (2026-12-28). It is in Applications; its
commands are in the folder Commands there.

## A line
| Written | Does |
|---|---|
| `ls -l; date` | one command, then the next |
| `cat notes \| grep -i tiger \| wc` | a pipe: what one writes, the next reads |
| `ls > list`, `>> list`, `< list` | to a file, added to it, from it |
| `rm old && echo gone`, `cd x \|\| echo none` | the second only if the first went well, or only if it did not |
| `*.txt`, `a?` | the names that fit; none: the text as it is |
| `"two words"`, `'$ as it is'` | one word; in `'...'` nothing is put in |
| `NAME=value`, `$NAME`, `$?`, `~` | a variable, its value, the last status, `$HOME` (/User) |
| `# text` | a remark |

Paths: `/` the drive's top, `..` one up, `FD1:/User/x` another drive. Small and capital letters are the same in names.

**Keys the Color Computer lacks:** `|` is CLEAR+/, and `!` is a pipe too, as on OS-9; `~` is CLEAR+. (full stop); `_` is
CLEAR+-. TAB (SHIFT+RIGHT) completes a name, UP and DOWN recall lines, BREAK stops a command.

**The whole screen:** CTRL+ENTER on a Color Computer 3, CLEAR+ENTER on every machine, or shell > Full Screen: the menu bar
goes, 24 rows of 64 (28 on a screen of 225 lines). The same key brings the bar back. What was on the screen and the line
being typed stay; under the bar there is room for fewer rows, so the oldest go. After `mode 64 24` no text is kept and the
screen comes back empty, with the line that was being typed.

## Commands
In the shell: `cd pwd echo set unset sh exit clear mode true false`.

In files: `ls cat more head tail wc grep sort cut tr uniq cmp diff od find du cp mv rm mkdir rmdir touch clip paste date cal df
free uname help man shutdown`. **`man ls` shows a command's page**, `man` alone the pages there are. 0.1's names still work:
`dir type copy del ren md cls ver`.

The options are Unix's, those that there are: `ls -l -a`, `head -n N`, `tail -n N`, `grep -i -v -n -c`, `sort -r`,
`echo -n`, `uname -a`, `cut -c -f -d -s`, `tr -d -s`, `uniq -c -d -u`, `cmp -l -s`, `od -b -c -x -v`, `find -name -type`,
`du -s`. The status is 0, or 1 for a fault (grep: nothing found), or 130 after BREAK.

`shutdown` asks, then goes to RS-DOS, as options > shut down does; `shutdown -y` does not ask. Every other answer than
"y" leaves TIGER as it is, status 1.

(2026-12-30) What differs from Unix's own: `find -name` takes small and capital letters as the same, as all names here;
`od` shows words with the high byte first; `diff` gives Unix's plain form, but goes through the files 34 lines at a time,
so more changed lines than that in one place come out in several parts (right, if longer); `cut` and `uniq` look at a line's first
200 characters. Files may be of any size.

A name that is no command: a program of that name is started; a text file is run as a script.

## Scripts
A text file, a command line on each line: `sh file one two`, or `file one two`. `$1` to `$9` are its arguments, `$#` how
many, `$0` its name; `exit N` ends it. Not yet: `if`, `for`, and a script inside a pipe. `sh` ends the line it is on.

## Limits
- **A stock 64K:** a pipe or a file written holds about 1.3K, or some 4K before the first file has been made in the
  session. With extended memory: 32K, in far memory. Files that are only read may be any size.
- `sort`: about 500 characters.
- `cp` to another folder: text files. In the same folder: any file.
- **On a stock 64K with a HyFS drive** a file written takes about ten seconds: File Tools and HyFS's writer are brought in for it
  twice, in pages TigerSHELL lends (docs/hyfs.md, "Borrowed pages").

## How it is built
**Two of the same source.** "TigerSHELL" (apps/shstart.asm, 231 bytes) starts `shell.64k`, whole, on a stock machine, or
`shell.banks` with extended memory: 4.3K in the 64K, the rest run from its file (docs/virtual-memory.md, section 16).

**Pipes run one after the other,** as there is one task: the first command to its end, its output kept in a store
(apps/shio.inc), then the second.

**A file is made** (2026-12-30) by File Tools' FdMake and FdSize, as files by handles are (apps/fdlib.asm), so RBF and HyFS
are alike. Until 0.8.81 a folder was made and its descriptor written over: right on RBF, but on a HyFS drive it left a
damaged descriptor.

**`man`'s pages** are one text, `apps/manual.txt`, in the file `manual` beside the commands: each from a line `.name` (or `.name
othername`) to the next. A new command gets its page there; `make tests` looks for it. Lines of 50 characters at most.

## A command of your own
A position-independent program of at most 768 bytes, its variables included, in a plain file in Commands
(include/shellcmd.inc). a0 to a15, 32 bytes of the direct page, are its own too, which makes it smaller. The shell calls it with the arguments and a table of calls. The names and meanings are C's and
Unix's where there is one:

| Call | C / Unix |
|---|---|
| Y, B at the start | `argv`, `argc` (B counts the name, as argc does) |
| SH_GETCHAR (carry: the end) | `getchar`, EOF |
| SH_PUTCHAR, SH_PUTS | `putchar`, `fputs(s, stdout)` (no new line added) |
| SH_ARGF | the files named, or stdin: what `cat` does, as perl's `<>` |
| SH_CREAT | `freopen(name, "w", stdout)` |
| SH_STAT, SH_READDIR | `stat`, `readdir` (the entry is TIGER's, in dirEntryBuf) |
| SH_CHDIR | `chdir`, for this command only |
| SH_ISATTY | `isatty(1)`; A is the window's columns |
| SH_EXIT, or RTS | `exit(n)`; RTS is `exit(0)` |
| SH_ERRX, SH_PERROR | `errx(1, ...)`, `perror` and `exit(1)` |
| SH_PUTN, SH_NL, SH_TAB, SH_AT, SH_BACK, SH_KEY, SH_CHK | TIGER's own, for short |

    ; hi: says hello to each name
                    include "shellcmd.inc"
                    org     0
                    SHCMD
                    leay    2,y             ; past argv[0]
    next            decb
                    beq     done
                    leax    hello,pcr
                    SH      SH_PUTS
                    ldx     ,y++
                    SH      SH_PUTS
                    SH      SH_NL
                    bra     next
    done            rts
    hello           fcn     "Hello, "

`lwasm --6809 --format=raw -I include -o hi hi.asm`, and put `hi` in Commands.

Two files at once: `apps/cmds/twofile.inc` (cmp, diff). A folder and all in it: `apps/cmds/walk.inc` (find, du).

**Tests:** `tools/test_cmds.py` (in `make tests`; `test_cmds.py 200` for more) runs each in the simulator beside Unix's own on
files made up at random; `tools/check_cmds.py` runs a script of them in XRoar from a HyFS and an RBF drive and reads what they wrote.
