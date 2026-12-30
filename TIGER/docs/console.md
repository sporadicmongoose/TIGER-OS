# The Console

The Console is a text window that any TIGER program can use: a shell, a BASIC's immediate mode, an adventure game's
player, the recovery disk. The first user is TigerSHELL.

The calls are in `include/conlib.inc`, and the code in `apps/conlib.asm`. For now a program includes the code. The
system will make it a module of its own (see "Becoming a system module" below); programs then only change the `CN`
macro.

## Model

- **A console is a record** of `CN_SIZE` bytes in the program's memory. U points at it for every call, so a program
  may have several consoles.
- **The program fills in the window:**
  - its top line (`CN_TOP`), rows (`CN_ROWS`) and row height (`CN_LH`, 8 or more);
  - its left dot (`CN_LEFT`, a multiple of 8) and columns (`CN_COLS`, even);
  - the input line's buffer (`CN_LBUF`, `CN_LMAX`);
  - a history buffer (`CN_HBUF`, `CN_HSIZE`; 0 for none);
  - the output vector (`CN_OUTV`, 0 for the window);
  - how many rows a scroll moves (`CN_SCRL`);
  - the cell's width (`CN_CW`: 4, 6 or 8 dots) and, if it likes, a fixed-width font of its own (`CN_FONT`).

  Then it calls `CN_OPEN`, or `CN_MODE`, which works out the window's place and size for a text mode.
- **Text is drawn with the Kernal's text calls** (LoadCharSet, PutString, PutChar) and scrolled with the Display
  manager's `DM_SCROLL`. The console never touches screen memory.
- **A row's text is drawn in one go** when the row ends, at a control character, before input, or at `CN_FLUSH`. A
  program that writes and then waits for something other than a line calls `CN_FLUSH`.
- **Output goes through `CN_OUTV` when it is set.** The routine is called with a character in A and U the record, and
  keeps every register. A shell points it at a file, a device or a pipe to redirect a command's output, and the command
  never knows. This is why TigerSHELL's commands write only through the console: when the character devices and
  pipes come, `>`, `<`, `>>` and `|` need no change to any command.

## Text modes

A text mode is a number of columns and the cell they use. `CN_MODE` (A = the columns, B = the rows, 0 for as many as
fit) picks the widest cell that fits the screen, centres the window on a whole byte, and works out the rows below
`CN_TOP`:

| Columns | Cell | Font | Width on a 256-dot screen |
|---|---|---|---|
| 32 | 8 dots | the system font, each character centred in its cell | 256 |
| 40 | 6 dots | the system font, centred | 240 |
| 64 | 4 dots | TIGER 4 | 256 |

- **Other column counts work too.** The columns are rounded down to whole bytes: 6-dot cells four at a time, 4-dot
  cells two at a time. On wider screens the same rule gives more, for example 80 columns of 8 dots on a 640-dot
  screen. `CN_MAXC` (80) is the most.
- **The 32- and 40-column modes carry no font.** They use the system font, which is always in memory, so they follow
  whatever system font is installed. A program can give its own fixed-width font in `CN_FONT`.
- **Rows** are `CN_LH` dots apart (8 or more). 24 rows of 8 dots are the whole 192-line screen, so a program that
  wants them gives up its menu bar. TigerSHELL does that: `MODE 32 24` puts its menu bar away, and a mode that fits
  under the bar brings it back.
- **A mode change keeps the history.** It clears the old window where it was drawn (the console remembers that,
  whatever the program has changed in the record for the new one), and an open input line is closed.

## The window's text (`CN_SBUF`, 2026-12-28)

A program may give the console `CN_ROWS * CN_COLS` bytes in `CN_SBUF` (0: none). The console then keeps what the window
shows. It scrolls as a view (`docs/scrolling.md`): moved by the Display Manager, or drawn again from this text where that
can't be had. Without the text there is nothing to draw again, and such a scroll leaves the window white. On a machine
without extended memory it is always drawn again: the Display Manager and the I/O Library that loads it take 34 pages,
which a program of any size does not leave there. A windowed console will redraw from the same text. `CN_MODE` and
`CN_FIT` do not check the size: the program does.

TigerSHELL gives these pages up when a pipe or a file needs the room (`give_txt`, `apps/shell.asm`): first the idle Display
Manager goes, then the text. Without it only the Display Manager can scroll; found that no room, scrolled rows would be white.

**The same text in a larger or smaller window** (`CN_FIT`, 2026-12-30): give the new place to the call and do not change
`CN_TOP` or `CN_LH` yourself while an input line is open. The cursor is taken off by the old ones; with the new ones it
would be drawn below the screen. TigerSHELL's full screen is the example.

## Calls

Every register not returned is kept; carry is clear unless said.

| Call | In | Out / what it does |
|---|---|---|
| `CN_OPEN` | the record filled | window cleared, cursor at the top left |
| `CN_CLOSE` | | output drawn, cursor off; the window's area is the program's again |
| `CN_CLS` | | cleared, cursor at the top left |
| `CN_PUTC` | A = a character | printable 32-126; CR or LF a new line (none straight after a full row wrapped); 8 back one; 9 to the next column of 8; 12 clear |
| `CN_PUTS` | X = 0-ended string | |
| `CN_PUTN` | D = a number | written in decimal (unsigned) |
| `CN_PUTHEX` | A = a byte | two hex digits |
| `CN_GOTO` | A = column, B = row | |
| `CN_NL` | | a new line (scrolls at the bottom) |
| `CN_TAB` | A = a column | spaces up to it (none if past it) |
| `CN_EDIT` | | an input line starts at the cursor (the prompt is already written) |
| `CN_KEY` | A = a key (keyData) | A = 0 taken; 1 the line is done (X = it; it went into the history); 2 TAB (complete it with `CN_INSERT`); 3 cancelled (BREAK; X = an empty line); 4 a key the line does not use (B = the key) |
| `CN_INSERT` | X = a string | put into the input line at its cursor |
| `CN_CURSOR` | A = 0 hidden, 1 shown | |
| `CN_SETLINE` | X = a string | the input line replaced by it |
| `CN_FLUSH` | | output still waiting drawn |
| `CN_MODE` | A = columns, B = rows (0: as many as fit) | the text mode set, the window opened; carry: too many columns for the screen (nothing changed) |
| `CN_FIT` | A = the new top line, X = a row's height, B = rows (0: as many as fit) | the same columns in another place, the text kept in `CN_SBUF` drawn again, an open input line and the cursor with it; with fewer rows the oldest go. Carry: no text is kept, so the window is empty and the input line closed |

## The input line

- **Typing:** printable keys type, inserting at the cursor.
- **Deleting:** LEFT (the Color Computer's backspace) deletes before the cursor; SHIFT+LEFT deletes at it.
- **Moving:** CLEAR+LEFT and RIGHT move; CLEAR+RIGHT goes to the end; HOME (CLEAR+UP) to the start.
- **History:** UP and DOWN go through the history.
- **Other keys:** CLEAR empties the line, ENTER ends it, BREAK cancels it, and SHIFT+RIGHT (TAB) asks the program to
  complete the word.

The history keeps lines one after another, the oldest going when there is no room. A line the same as an empty one is
not kept.

## Becoming a system module

Proposed for the system chat:

- **A module, "Console", in System**, loaded in the pool on first use, like the Display Manager. Its entry table is
  the `cn_tab` list in `apps/conlib.asm`: call numbers 0, 3, 6 and on, as IOCall's.
- **Reached through a Kernal stub** (`ConCall`, or IOCall numbers of its own). `CN` in `include/conlib.inc` becomes
  `JSR ConCall / FCB n`; programs are reassembled with no other change.
- **The TIGER 4 font** comes from the Font Library (or stays in the module). The 32- and 40-column modes need no font
  of their own.
- **Later:**
  - a console as a window of the window manager (item 5), redrawn on expose from a text buffer the console keeps;
  - `CN_OUTV` and an input vector set by the shell for redirection;
  - a console on a serial port or DriveWire, with the same calls and no window.

## What the system needs to look at

- **A program of about 10.7K (code and workspace) crashes on its first Display manager call.** While the text modes
  were being made, TigerSHELL briefly carried two fonts of its own (7.8K of code, 10.7K with its workspace). Its first
  `DM_SCROLL`, the call that makes the I/O Library load the Display Manager, then blanked the screen and stopped the
  machine, in every mode. The same code without the fonts (6.1K) works. A load that does not fit should fail with an
  error, not crash.

- **`DM_SCROLL` is slow.** It copies byte by byte, with two address calculations each: about 0.5 s a row's worth on a
  Color Computer 2. A row copy of whole bytes would make a console scroll quick. TigerSHELL scrolls 6 rows at a time
  meanwhile (`CN_SCRL`).
- **`DM_SCROLL` moves only the front screen.** A program drawing to both screens (`dispBufferOn` $C0, so menus and boxes
  put back what was under them) gets old text back under a menu or a box after a scroll. `DM_SCROLL` should move the
  back screen too when `dispBufferOn` has it.
