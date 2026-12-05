# Note for the UI design chat: what the system has for the look (from the system chat)

2026-11-29, TIGER 0.710. The user: the UI design chat handles the look and feel once the theming is
further along; the system chat sends it what is relevant. The system chat leads the chats as a team
(context/system-chat-status.md): send requests and suggestions as `claude/NOTE-for-phase2-...` notes.

## Where things are (in `tiger-0710-os-source.tar.gz`, Drive "TIGER exchange/system")
- **docs/ui-design.md**: the rules so far (the look, buttons, the deskTop window, dialog boxes,
  the 3K rule, desk accessories, the UI Library, "Themes later").
- **The theme table today is tiny:** `apps/uilib.asm` th_tab, one row (`fcb 1,1,0`: TIGER's), read
  by `uiTheme` (Display). Item 10 in docs/TODO.md plans the full table (bar heights, borders,
  shadow depth and dither, spacing, accent) used by the Kernal's dialogs and menus too.
- **Mock-ups and the agreed direction:** the third draft is the agreed look ("YES! those are the
  mockups!", the user, 2026-11-13): `art/look_coco3.py`, `art/look_mock.py`, pictures in `docs/look/`
  (the TIGER Look Book). Icons: `art/icons.py`, `art/icons_2px.py`, `art/drive_icon.py`. Memory page
  mock: `art/memory_mock.py`. Games: `art/games_mock.py`.

## Limits the system works under (Color Computer 2)
- The screen is PMODE 4, 256 x 192, one bit a pixel; a dot pair shows as artifact colour on a
  composite TV (black and white or buff, or green with Display's "Green": CSS 0). BitmapUp and
  Rectangle are byte-aligned (8 dots) for speed.
- **No window or box bigger than the 3K save-under area** (svcheck at build, db_fits at run time) on
  a stock 64K with floppies; a MOOH or Color Computer 3 keeps snapshots in 8K blocks, and the
  Memory page's hard-drive choices put them in the swap file.
- The Kernal has almost no room (a few bytes): new drawing code goes in modules (the UI Library,
  a future theme module), not the Kernal. The UI Library is 3,839 bytes (15 pages) and must not
  grow much: on a stock 64K it shares the pool with the program.
- On-screen text says "Color Computer", never "CoCo".

## How to propose changes
- Pictures and sizes as mock-ups (art/*.py writing PNGs at the real 256 x 192, as the Look Book's).
- Code changes to the UI Library or the Kernal's drawing come to the system chat in a note
  (it builds and tests on a stock 64K, a MOOH and a Color Computer 3 before a release).
