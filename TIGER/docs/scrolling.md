# Scrolling text on graphics screens

For a terminal, a word processor, a list: any program whose window shows part of something longer. The calls are in
`include/scroll.inc`, the code in `apps/scrlib.asm` (754 bytes). For now a program includes the code; as a system module
only the `SC` macro changes.

## Where the model comes from

- **GEOS on the Commodore 64** has no scrolling call. It gives hooks: `StringFaultVec` (text reached a margin) and
  `mouseFaultVec` (the pointer reached the edge of its area). TIGER has both.
- **The later GEOS for the PC** has one, `GenView`: a view that knows the document's bounds, its place in it (the
  origin) and how far a line is, scrolls by line, page or to an end, makes a place visible, and asks the program to draw
  what was uncovered. **This is what TIGER follows.**
- Windows and OS/2 split the same work between a scroll bar's numbers (range, page, position) and a call that moves a
  rectangle (`ScrollWindowEx`, `WinScrollWindow`, `VioScrollUp`). `SC_BAR` and `SC_ROLL` are those two.

| TIGER | GenView | Windows |
|---|---|---|
| `SC_DOCLEN` | SET_DOC_BOUNDS | SetScrollInfo, range and page |
| `SC_TO` | SET_ORIGIN | SetScrollInfo, position, and ScrollWindowEx |
| `SC_BY` | SCROLL | ScrollWindowEx |
| `SC_DO` | SCROLL_UP, _DOWN, _PAGE_UP, _PAGE_DOWN, _TOP, _BOTTOM | WM_VSCROLL's codes |
| `SC_SHOW` | MAKE_RECT_VISIBLE | EnsureVisible |
| `SC_DRAW` (the program's) | MSG_META_EXPOSED | WM_PAINT |
| `SC_ROLL` | | ScrollConsoleScreenBuffer |

## Using it

1. Fill a record: the view's place on the screen, a row's height, the rows, the document's length, the drawing routine.
2. `SC SC_OPEN`. The routine is called for the rows to draw.
3. On a key: `SC SC_DO` with an action. After typing: `SC SC_SHOW` with the cursor's line.
4. When one of these answers A = 1 the place moved: `SC SC_BAR`, then `UI UI_PAGER` with the same registers. On a click,
   `UI UI_PGHIT` and then `SC SC_HIT`.

A document with lines of different heights is measured in dots: a row's height of 1.

**The document can be larger than memory.** A place in it is 24 bits (B:X, as in linear memory), so it may have 8,388,607
lines. The view only asks for the rows it shows; where they come from is the program's: near or far memory, or a file.

**A terminal** doesn't move through a document; its text moves in the window. It moves its own text first and then calls
`SC_ROLL` with the rows and how far. A scroll region, a line put in and a line taken out are the same call.

## What it takes care of

- **Any screen.** It draws through the Kernal and the Display Manager and never touches screen memory.
- **No room for the Display Manager.** The view is drawn again from the program's text. The view remembers that, so it
  doesn't cost a disk search at every line.
- **A program that wants the Display Manager to stay out** on a stock 64K sets `SCF_DRAW`.

## Not yet

- Sideways scrolling (a page wider than its window).
- Holding the thumb and seeing the text move.
- `DM_SCROLL` moves the front screen only; a program drawing to both gets old text back under a menu after a scroll.

Test: `tools/test_scroll.py`, thousands of random calls against a model. First user: the Console (`apps/conlib.asm`), and so
TigerSHELL.
