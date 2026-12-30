# The clipboard

Cut, copy and paste, within a program and between programs. The calls are in `include/clip.inc`; the code is the system
library "Clip Library" (`apps/clipbd.asm`, 1.4K), reached through IOCall 58-61.

- **On a MOOH and a Color Computer 3** it lies in block D of extended memory, beside the Sound Library, and takes nothing of
  the program's memory. Is there no room in the block, it goes the way of a stock machine.
- **On a stock 64K** it is read into the pool for a call and goes again after it. A program has nothing to let go of.

## The calls

| Call | |
|---|---|
| `CB_CLEAR` | a new copy begins; told how much is coming, it says at once if there is no room, and the copy before stays |
| `CB_PUT` | a kind of the copy, whole or piece by piece |
| `CB_KINDS` | which kinds are there |
| `CB_GET` | a kind, from any place on |

A copy may be there in several kinds at once, 8 at most: a word processor puts its styled text and then the plain text of it,
and a program that knows only plain text takes that. A program that pastes takes the best kind it knows.

`cbSeq` (`include/memmap.inc`) is another number after every change, 0 if nothing was copied since the start. A menu looks at
it, and asks `CB_KINDS` again only when it changed.

`apps/clipstub.asm` has `clip_put` and `clip_get`, for one kind that is in near memory whole.

## Where it is kept

In a file, "Clipboard" in System on the system drive: 32K, so a copy may have 32,512 bytes. It is on the hard drive's image
from the start (`tools/mkhdd.py`), in one run of sectors, and is only written into. So a copy needs no HyFS Write and no
allocating: on HyFS its sectors are written past the view, as the registry's are.

- Its first sector says what is there: "TCLP", a version, `cbSeq` then, the kinds and their lengths, and a kind that is not
  whole yet. The bytes follow, one kind after the other.
- It counts only if its number is `cbSeq`, which Start-up clears: what was copied before a start is gone.
- **Without the file** (a hard drive from an older version) the library makes it when something is copied: "Handles"
  (`include/tty.inc`, `file.inc`) opens it and gives it its 32K, and is let go of again if it wasn't in before. On a stock 64K
  there is no room for that beside a program, so Start-up has it made there (`kc_clip`); started from HyFS a stock 64K has no
  room at start-up either, and a copy says "no room". A floppy never gets the file.
- Is the drive so full of small gaps that there is no run of 32K, a copy may have what the file's first run holds.

## Kinds

| Kind | What it is |
|---|---|
| `CBK_TEXT` | characters 32 to 126, 13 a new line |
| `CBK_TSCRAP` | GEOS's text scrap, without the length word at its start |
| `CBK_PSCRAP` | GEOS's photo scrap |
| `CBK_FILES` | files, to be copied or moved where they are pasted: a byte, 0 copy or 1 move; for each file its drive (1), its folder's descriptor (3) and its name, 0-ended; a 0 at the end. The deskTop puts one, and pastes the first |
| `CBK_CELLS`, `CBK_COLOR` | a sheet's cells, a picture in colors: kept free, not laid out |
| 128 and up | a program's own |

## In programs

- **Notepad:** drag over text, or CLEAR+M and the arrows, to select. CLEAR+X cuts, CLEAR+C copies, CLEAR+V pastes, CLEAR+A
  selects the page. Typing replaces what is selected.
- **The deskTop** (`apps/fm/clip.asm`): a file or a folder; file > cut, copy, paste, CLEAR+X, C, V. A cut icon is grey, BREAK
  takes the cut back. Pasted into the front window's folder; where it came from, it becomes "copy of ...". Within a drive a cut
  is a move; all else is File Copy's work (`utilCmd` 1 copy, 2 move), which deletes what was cut only once its copy is whole.
  With no MMU the deskTop keeps the cut itself (the clipboard has no room beside it) until a program is started.
- **TigerSHELL:** `clip FILE` copies a file's text, `ls | clip` what a command writes; `paste` writes the clipboard:
  `paste > FILE`, `paste | wc`.

Files on the deskTop: `tools/check_paste.py`. Test: `tools/test_clip.py`, against a model: RBF and HyFS drives, the file missing or short, the library read again at any time.
