# A window's range, and the whole screen

Two things a program can say about its windows (0.8.80, `include/winlib.inc`). Neither does anything for a program that doesn't ask. The example for both is `apps/fulltest.asm`, on the test disk as "Full Test".

## Its smallest and largest size

A window's description of `WN_LEN2` bytes has both: `WN_MINW`, `WN_MINH`, `WN_MAXW`, `WN_MAXH`, in dots and rows of the inside.

- They hold for the pointer and for maximizing. What the program sets itself, by `WM_SET`, is not checked.
- 0 as the largest: as far as the screen goes.
- A smallest size that is more than the screen has ends at the screen. So 256 x 192 fills a Color Computer 2's screen, and on a Color Computer 3 the same window can grow from there.
- A window that can't be as large as the screen stays near its place when it is maximized.

## Between the window and the whole screen

**The key:** CTRL+ENTER on a Color Computer 3, CLEAR+ENTER on every machine. Both are `KEY_FULL` ($8D).

What the program does:

1. `WEM_FULL` in `WN_EVENTS`. Without it the key arrives as any other, by `WE_KEY`.
2. `WE_FULL` with B = 1: `DM DM_FULL` with a mode this machine has, and draw. If there is none, or no room for it, come back with the carry set: it stays a window. Ask for a smaller mode before you give up, as the example does.
3. `WE_FULL` with B = 0: the GUI is back already. Don't call `DM_GUI` yourself. `WE_DRAW` follows for every window.

`WM WM_FULL` (A = the window, B = 1, 0, or 2 for the other one) does the same from a menu or a button.

While a window has the whole screen:

- keys come by `WE_KEY` as before, the button by the program's own `otherPressVec`;
- the menus and icons are off, no window is drawn, and `WM_BEGIN` says `WIN_COVERED`;
- no other window can have it;
- closing the window brings the GUI back first;
- CLEAR+BREAK ends the program, as in every full-screen mode.

**Without an MMU** the Draw Library makes room for the video driver meanwhile, and comes back at the first `DRAW` call. So draw with the Display Manager's calls on the whole screen.

A program without windows has nothing to add to: it looks for `KEY_FULL` among its keys, and calls `DM_FULL` and `DM_GUI`. TigerSHELL keeps its own screen mode and only puts the menu bar away: the same key, no `DM_FULL`.
