# The Toolkit: Apple II GEOS's calls in TIGER (0.517)

TIGER 0.517 adds 19 calls from Apple II GEOS. Research: docs/research-geowrite-apple2.md.

- **MakeSubDir** is a second name for TIGER's MakeDir.
- **The other 18 live in a module, "Toolkit"**, in the System folder:
  - The Kernal loads it the first time a program makes one of these calls, keeping the program's r0–r15 safe while it loads.
  - EnterDeskTop lets it go, as it does the other modules.
  - The module is 1.6K of the program pool; the Kernal spends 57 bytes of jump table and about 90 bytes of loader on them (kernal/toolstub.asm).
- **Calling:** call them by name from geosapi.inc, as any other call.
  - Registers: U and Y are kept.
  - Errors: carry set and X = the error (geosconst.inc).
  - If the module cannot be loaded, the call returns FILE_NOT_FOUND or INSUFF_SPACE.

## Where the parameters come from

*The Hitchhiker's Guide to GEOS* lists these calls with one line each. The parameters below were read from Apple II GEOS itself (its GEOS.KERNAL, disassembled for reference only; nothing of it is copied), so a program written for Apple II GEOS passes the same registers. Where TIGER differs, the table says so:

- **Pixels:** Apple's screen bytes hold 7 pixels; TIGER's hold 8.
- **Folders:** Apple names a folder by its ProDOS key block; TIGER names it by its RBF descriptor's sector (FD LSN). 0 always means the top folder.

## Fonts

| Call | Pass | What it does |
|---|---|---|
| SaveFontData | — | Copies the 9 font variables (baselineOffset to currentMode, as GEOS's saveFontTab) to a save area. The area is the Toolkit's own, so it is forgotten when the program ends. |
| RestoreFontData | — | Copies them back. |
| EraseCharacter | A = the character, r11 = x just after it, r1H = the baseline | Sets the character's cell to white on the screens dispBufferOn selects, and leaves r11 at the x where the character started. Its width and height come from GetRealSize, with the current style. r2–r4 and the pattern are kept. |

## Patterns and sound

| Call | Pass | What it does |
|---|---|---|
| GetPattern | A = pattern number, r0 → 8 bytes | Copies the pattern into the buffer. GEOS polarity: 1 = black. |
| SetUserPattern | A = pattern number, r0 → 8 bytes | The pattern becomes those bytes and is then the current pattern (as after SetPattern; Apple's does the same). |
| Bell | — | A beep: 1000 Hz for a tenth of a second on the single-bit sound output, with interrupts held. It runs at the same pitch on a CoCo 3 at double speed. |

## The screen

| Call | Pass | What it does |
|---|---|---|
| CopyLine | r0L = source row, r1 = its left x, r2 = its right x, r3L = destination row, r4 = destination's left x | Copies the pixels on any pixel boundary, on the screens dispBufferOn selects. The two rows may be the same. |
| CopyScreenBlock | as CopyLine, with r0L to r0H the source rows | Copies the rectangle to rows from r3L. Overlapping blocks are copied in the safe order, top first when moving up and bottom first when moving down. r0 and r3 are changed (Apple's are too). |
| CopyFullScreen | r0L to r0H = the rows, r3L = where to | Copies whole rows of the front screen (Apple's copies only the foreground too). |
| GetScreenLine | r1L = row, r1H = first byte, r2L = bytes, r0 → buffer | Copies the screen's bytes as they are (TIGER's polarity: 1 = white) to the buffer. It reads the front screen, or the back one when only that is on. |
| PutScreenLine | the same | Copies the buffer to the screen, on the screens dispBufferOn selects. A count past the row's end stops there. |

The pointer is taken off first (TempHideMouse). Speed on a CoCo 2, 100 rows of the full width: CopyScreenBlock 0.25 s (0.32 s shifted by a few pixels), CopyFullScreen 0.05 s.

## Folders

| Call | Pass | What it does |
|---|---|---|
| GetPathname | r2 → buffer, r0L = its size | Gives the current folder's path: "/" at the top, "/USER/Letters" below it. Each name is found in the folder above it, by its descriptor (hidden folders included). BFR_OVERFLOW if the path does not fit. On an RS-DOS disk, the path is "/". |
| DownDirectory | r9 → a folder's directory entry (as FindFile or GetNxtDirEntry left it) | Goes into that folder. STRUCT_MISMAT if the entry is not a folder. |
| UpDirectory | — | Goes to the folder holding this one. INCOMPATIBLE at the top (Apple's error there is $0E too). |
| GoDirectory | r0 = a folder's FD LSN (0: the top) | Goes there (SetCurDir). |
| MakeSubDir | r0 → a name | MakeDir: a new folder in this one. |
| DeleteDir | r0 → the name of a folder in this one | Deletes it. It looks in this folder only, not FindFile's search path. DIR_NOT_EMPTY if anything is in it; STRUCT_MISMAT if the name is a file. |
| FdFTypesInDir | r1 = a folder (0: the top), then FindFTypes's own registers | FindFTypes in that folder; the current folder is left as it was. |
| FndFilinDir | r1 = a folder (0: the top), r6 → a name | FindFile in that folder alone, without FindFile's search path (System, USER, Applications). |

## DupFile, GetString, SetMsePic and the C128's back-RAM calls (0.518-0.522)

- GetString (GEOS) moved here from the Kernal in 0.522, as routine 19.
- SetMsePic (routine 20) and DoBOp (routine 21) carry MoveBData, SwapBData and VerifyBData too; see the change log for their parameters.

## DupFile

TIGER's own call: r6 = a file, r7 = the copy's name, in the current folder. File Tools' since 2026-12-28 (the Toolkit's from 0.518). All
the file's pieces are copied, into as few as the disk has room for. Refused: a name already there (NAME_EXISTS), a folder (IS_FOLDER), too
little room (INSUFF_SPACE; nothing is taken then). It uses fileHeader, fileTrScTab and r10-r15. Until then only the first piece was
copied, and the copy shared the others' sectors with the original.

RenameFile refuses a name another file in the folder has; MoveFile refuses a folder into one inside it (IN_ITSELF).

## Tests

tools/test_toolkit.py (also run by `make tests`) loads the Kernal and the Toolkit into the 6809 simulator and calls each one through the jump table:

- **The screen copies:** checked against a model of CopyLine, with 60 random cases, overlapping blocks in both directions, and both screens.
- **The folder calls:** run on the real 720K disk image, with sectors served by the test. They go down to /USER/TK DIR and back, delete, and check the errors.
- **What it found:** the test caught a Kernal bug, now fixed. When FindFile failed after its search path, it returned the name's address in X instead of FILE_NOT_FOUND.

## Not added

- **Apple-only internals:** DivideBySeven (Apple's 7-pixel bytes), the software sprites, the ProDOS block map (GetVBM, PutVBM), GetLdVars and SetLdVars, InitForDialog and RecoverSysRam.
- **The auxiliary-memory calls:** TIGER's virtual memory calls cover them.
- **The other screen calls (later if needed):** ReadScanLine, ReadBackLine, ImprintLine, NewBitUp and its relatives, SaveFG and RecoverFG.
- **Clock and serial-port drivers:** their interfaces are set out in docs/boot-and-drivers.md, section 16a.
