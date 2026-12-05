# The deskTop split: a shell and a File Manager (design, 2026-11-15)

The user, 2026-11-15: "split the desktop into chunks. this will also allow icons to be placed on
the desktop as well and give us a chance to add multi-window support as well. on KDE and windows
their file managers are independent of their desktops." Also: "can backgrounds be added now?"

## Why

- The deskTop is 55 of its 55 pages (0.638): nothing new fits; a fix needs room made first.
- One window's listing is woven through the whole program; a second window is not possible.
- KDE's Plasma and Dolphin, Windows' Explorer shell and its folder windows: the desk is one
  program, the file windows another.

## The two pieces

**The shell (the program "DESK TOP", what EnterDeskTop runs):**
- the desk: its background (pattern now; a picture later, below), the menu bar and its menus,
  the clock box;
- the desk's icons: the drives column, the Trash, and later icons the user places on the desk
  (programs, documents, folders: a small table in TIGER Prefs or a "Desk" file);
- launching programs and desk accessories, the appls and geos menus, the utilities;
- the keyboard and the press dispatch: a press in a File Manager window goes to it;
- one record per open window (FM_REC, below).

**The File Manager (a SYSTEM module "File Manager", loaded by the shell):**
- a window: its frame, title bar, path line, info line, the listing (views, sort, scroll bar),
  icons and names, selection;
- folders (into, up, top), the names (the path) of its own window;
- the file operations and their dialogs: open (handed back to the shell to run), rename,
  duplicate, new folder, move (drag between windows or onto a folder), delete (to the Trash),
  info;
- everything it knows about a window lives in the window's record, so one copy of its code
  serves every window.

Each under the 8K rule (docs: "Rules to keep"): one block each on a MOOH or a CoCo 3.

## How they talk

- The shell loads the File Manager as the Kernal loads its libraries: its own descriptor
  ($FF, kind, name, 0) and md_load / mdl_d (aksyms.inc: the deskTop has these already, for its
  sort's pages). No Kernal change (its low part has 2 bytes free; its high part's free room is
  the floppy driver's).
- A jump table at the module's start: FM_OPEN (a record: draw the window), FM_DRAW (again),
  FM_PRESS (x, y: what it did - nothing, a file to open, a drag started, the window closed),
  FM_DROP (a drop from another window or the desk), FM_KEY, FM_MENU (a file/view/folder menu
  item for the front window), FM_INFO, FM_CLOSE.
- U = the window's record on every call (as the UI Library's ui_rec): drive, folder (GetCurDir
  value), the path names, view and sort, the first row, the selection, the window's rectangle,
  the names table's place (pool pages, not in the module: 16-64 files x 17 bytes).
- Where the File Manager sits:
  - 64K: in the pool beside the shell (the same total as today, but each piece with room to
    grow; the File Manager is let go before a program runs, as the deskTop is now).
  - MOOH, CoCo 3: in its own 8K block, through the window $6000-$7FFF as a window library
    (block C). wl_go already keeps what the window showed across a nested UI Library call, so
    the File Manager can call the UI Library. The one rule of window libraries holds: it never
    hands the UI Library a pointer into its own block (titles, paths and strings it passes are
    copied into the record first).

## Starting to a blank desk (the user, 2026-11-15: "can it be configured so that we go to a
blank desktop once started (no file manager?)")

A setting, "Open a window at start-up" (TIGER Prefs, Settings > Display), off by default: TIGER
starts to the desk alone - the menu bar, the drive icons, the Trash, the desk's own icons - and
the File Manager is not read until a window is opened (a drive icon double-clicked, disk >
open, or a desk icon of a folder). With it on, the window on USER as now. The deskTop already
has a closed window (its close box: dt_win_open); the setting chooses that at start-up. The
memory it saves comes with stage 2, when the window's code is the File Manager's.

## The File Manager on its own (the user, 2026-11-15: "if the file manager was separate, it can be
moved anywhere in available memory, but it can work as either a module for the desktop or other
programs or work on its own")

The aim: one module, three uses. (1) The deskTop's windows. (2) Other programs': a File Manager
window or a file picker for any program (TigerWRITE's open and save). (3) On its own: a small
"File Manager" application that runs it with its own menu bar, the deskTop not loaded (a crowded
64K machine; a runtime disk's whole shell). It is position independent (anywhere in the pool, or
its own 8K block on a MOOH or CoCo 3). For that it must depend on nothing of the deskTop's: all
its state in its window's record (one record per window: multi-window too), its calls only to the
Kernal and the UI Library. The run-time link to the deskTop (below) is a help while code moves;
at the end the File Manager has no deskTop relocations at all (fmlink: 0).
The user, 2026-11-15: "the file manager can work like dolphin on KDE and File explorer in windows.
this could also allow the file manager to handle tasks with either icons or file picker like
before": (4) the system's file picker too - a program's DBGETFILES box (today the File Selector
module, apps/fsel.asm) and TigerWRITE's open and save shown by the File Manager, icons or a list,
folders and drives; programs call as before.
Re-entrant (the user, 2026-11-15: "this also can work with re-entrant since it can be run
multiple times (allowing multiple windows) if the system has the ram"): as OS-9's modules, one
copy of the code, never written to while it runs; each window only its data (its record and its
names table, a page or two), so as many windows as there is RAM. (The run-time links of 0.643
patch the code: they go when the move is done.)

## Moving code (0.643)

The File Manager is linked to the deskTop at run time: moved code names the deskTop's labels as
it did (tools/fmsyms.py: SHB+offset), tools/fmlink.py finds the words that hold them (two builds,
SHB 0 and $1000) and fm_main adds the deskTop's real address (FM_SB) to each. In moved code, a
deskTop label is reached absolutely: "lda dt_x" (not ",pcr"), "jsr name" (not lbsr), "ldx #name"
(not leax ,pcr); the File Manager's own labels stay ",pcr". The deskTop calls a moved routine
through a stub: "name ldb #FM_n / lbra fm_call". Opening: a File Manager window from a drive
icon's double-click and a "File Manager" item in the geos menu (the user, 2026-11-15: "the file
manager no longer has to start with the desktop ... clicking on the drive icons can call the
file manager or treat it as an app ... and place it in the menu"); a module, not an application
(TIGER runs one application at a time: an application would take the desk's place).

## Progress
- 0.649 stage 4 begun: the window's record (dt_wrec, 488 bytes); the sort's keys in the icon cache.
- 0.646 the wallpapers (Settings > Display, the File Manager paints them: fm/paper.asm).
- 0.640 the module and its gate; 0.643 the run-time link; 0.645 the view and its sort moved
  (deskTop 53 pages), the File Manager a window library (block B) on a MOOH or CoCo 3.

Order next (the user, 2026-11-15): 4 the window record, 1 the file operations, 2 the listing,
3 the window's drawing, 5 the start-up setting, the drive icons and menu, the API document.

## Stages (each tested and released on its own)

1. (0.640: the gate done, geos > deskTop info moved, tested on 64K and the MOOH; fm_main swaps
   appBase so moved tables work unchanged) The module and its gate: the File Manager module built, loaded by the shell, a call made
   through the table; the record defined; the first piece moved (the file operations and their
   dialogs: the least drawn, the most rarely used).
2. The listing and the window's drawing moved (read, sort, views, slots, names, scroll bar, info
   and path lines); the shell keeps only the record and the dispatch.
3. The window's state wholly in the record (no window variable left in either piece): two
   records possible.
4. Multi-window: a second window (CoCo 3 first, on its 640 screen; the CoCo 2's 256 x 192
   allows two small ones), the front window, drag between windows (copy or move).
5. Desk icons: the user places a program, document or folder on the desk; kept in TIGER Prefs
   or a "Desk" file in System.
6. Backgrounds (the user, 2026-11-15): today the desk is one of the patterns (Settings >
   Display). A picture as the background: 6K for a 256 x 192 two-colour screen; on a MOOH or
   CoCo 3 kept in an 8K block and copied in where windows close (no room on a 64K CoCo 2 beside
   the shell: patterns there); the CoCo 3's 640-wide screen later. A picture format: a plain
   6K screen dump first (TIGER's own), then perhaps GEOS paint files.
   **Wallpapers (the user, 2026-11-15: "add a 'Background' option to the screen settings with
   maybe 2 or 3 full screen wallpapers in pmode 4 artifact colors"):** Settings > Display's
   Background: the patterns as now, and 2 or 3 full-screen pictures in artifact colour (256 x
   192, red, blue, black and buff by the phase the start-up asks), TIGER's own art (original:
   no logos, no copied pictures). 6K each. Where it is kept for redrawing the desk (the user,
   2026-11-15: "on a 64k the redraw window still is the same since its only keeping one thing
   running at a time (unless the HDD swap is in place)"): a 64K CoCo 2 on floppies reads it from
   the disk when the desk is drawn (start-up, a program quits, a window closes: the rows
   uncovered only), no memory taken; with a hard drive's swap file, kept in a swap slot (the VM
   Manager); a MOOH or CoCo 3, an 8K block. With Green or a CoCo 3, shown as black and white
   (Green) or the CoCo 3's palette later.
   **(Done in 0.641, in the Clock panel's start-up page: "What color is this box?" Red / Blue.)**
   **The artifact colours' question at start-up (the user, 2026-11-15: "if someone adds pmode 4
   artifact colored backgrounds, then a 'is this box red or blue' on boot with the clock would be
   needed as well like it is on CoCo 2 deskmate"):** a CoCo 2's PMODE 4 artifact colours swap
   from one power-on to the next. When the screen is set to artifact colour (Settings > Display)
   or a colour background is chosen, the start-up asks once, beside the clock's question: a box
   in pattern 34, "Is this box red or blue?", Red / Blue; the answer to ArtPhase (the Kernal
   keeps it until power-off: kernal/graph.asm, already made for this; the deskTop never asked).
   Not on a CoCo 3 (its RGB/composite palette is set, no phase) nor in black and white.
   The user's rule (2026-11-15): after the clock's question at start-up, the colour question
   comes only with PMODE 4's buff-and-black colour set (CSS 1); with the green-and-black set
   (CSS 0, the "green screen" setting) it is skipped. (TIGER has it: Settings > Display, "Screen:
   Black and white / Green", vidCfg 0, apps/video.asm; "buff" is the manual's white; the user,
   2026-11-15.) The answer goes to ArtPhase, and the background's
   artifact patterns (10 and 34, and a colour picture's bytes) are drawn the right way round.
   Skipped too on PAL machines (a Dragon, a PAL CoCo: no artifact colours) and the CoCo 3.
7. Several programs at once with more than 64K (the user, 2026-11-15: "this will also allow the
   desktop to be possibly patched to allow multiple apps and windows with more than 64k of ram"):
   on a MOOH or CoCo 3, each program in its own 8K blocks; switching saves its screen and its
   system state (vectors, menus, the fixed GEOS variables and buffers at $8000, its direct page)
   to a spare block and brings another's back - cooperative, as the Mac's MultiFinder and GEOS
   128's switcher (one program running, the others waiting). The screen is not the obstacle (the
   user, 2026-11-15: "we no longer have to worry about the GEOS-style programs since thats covered
   in the windowing/re-targetable screen calls": a program draws through TIGER's calls into its
   window, so no screen to swap); what is swapped is each program's state and blocks. Cooperative
   because the Kernal is not re-entrant (one program in it at a time); true multitasking would
   need that first. The desk and the File Manager's windows the shell around them. A 64K CoCo 2: one
   program at a time as now.
