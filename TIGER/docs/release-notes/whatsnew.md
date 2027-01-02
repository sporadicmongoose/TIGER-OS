# What's new in TIGER: 0.720 to now

As of 2 January 2027

TIGER went from 0.720 to 0.8.85 between 12 December 2026 and 2 January 2027. The biggest changes are a Task Manager you can open from anywhere with SHIFT+CLEAR+BREAK, background tasks, devices shown by name instead of drive letters, errors explained in plain words, disk partitions, keyboard control of menus, dialog boxes and windows, printing, one Settings control panel, a launch disk for any hard drive, the Color Computer 3's own video modes, the Display manager for programs' graphics, TIGER's own file system (HyFS), blocks of memory of up to 16MB kept on a HyFS hard drive, a Math Library, a command shell, an SDK for writing programs on a PC, and an open-source licence that lets anyone choose the licence for their own programs.

Each version below is split into **Added** (new things), **Changed** (things that work differently) and **Fixed** (things that were broken). Each release folder in the repository has the same notes for the versions it covers: `WHATSNEW.md` (added and changed) and `FIXES.md` (fixed).

## Highlights

- **Task Manager.** Press SHIFT+CLEAR+BREAK once to open it over whatever is running, twice to go back to the deskTop, seven times within two seconds to restart TIGER. It shows live CPU, memory and swap graphs, your devices, TIGER's modules and any background tasks.
- **Background tasks.** Programs can start tasks that run beside them. TIGER loads this only when a program first needs it.
- **Devices by name.** Drives are shown as FD0: (floppy), HD0: (hard drive), SD0: (SD card), DW0: (DriveWire) and RAM0:, with the disk's name beside them. Drive letters remain only for old GEOS programs.
- **Errors in plain words.** When something fails, TIGER says what went wrong and what to do, with the error's number and name under it.
- **Open source.** TIGER is under the GNU General Public License, version 2 or later. Anyone can write a program for TIGER and choose any licence for it.
- **Partitions.** A disk can be divided into partitions, and the Partitions tool creates, deletes, renames and retypes them.
- **Keyboard control.** Every dialog box, the menus and the deskTop's windows can be used without the mouse.
- **Printing** on Epson-compatible and Tandy printers, set up in Settings.
- **The Color Computer 3's own screens.** Every GIME graphics mode is available to programs full screen, and the start-up asks once whether your monitor is RGB or composite.
- **The Display manager.** Programs draw, copy, scroll and fill through TIGER instead of writing to screen memory, so the same program works on every screen.
- **HyFS, TIGER's own file system,** can be read and written: a HyFS hard drive volume opens on the deskTop like any other, on a 64K Color Computer 2 too.
- **Large memory on HyFS.** A program can use blocks of up to 16MB, kept in a temporary file on a HyFS hard drive.
- **TigerSHELL,** a command shell in a window.
- **TIGER needs a hard drive or an SD card** to operate. Floppies are for starting the machine, installing and recovery.
- **Installing on a hard drive.** A 720K disk puts TIGER on a hard drive, or updates the one there and keeps your files. A second one adds games, demos and wallpapers.
- **Thistle,** a boot manager on one disk, starts TIGER from the hard drive and hands it your machine's settings.
- **HyFS drives start by themselves,** on every machine with 64K or more. TIGERHY.VHD is a ready one.
- **The desk's icons can be moved,** and two folder windows can be open at once.
- **Default programs.** Double-click a song, a text or a picture and the deskTop starts the program for it.
- **The TIGER SDK** and the Math Library, for people who write programs.

## Version by version

Newest first. The Kernal's number is in brackets where it changed.

### 0.8.85 (2 January) [Kernal 0.2.72]

#### Added

- **The task bar on a 64K Color Computer 2,** without a MOOH, when TIGER starts from a hard drive or an SD card. It is the default there too.
- **A new account gets its own folders** at its first start: Documents, Pictures, Music and Downloads, with the samples from System/Examples in them (one song so far). TIGER says so meanwhile; on a 64K machine it takes about 25 seconds, once.

#### Changed

- **A new hard drive's name is TIGER OS,** and the name is on its icon from the start. Longer names than before fit there.
- **Settings > Memory** says in plain words what it shows, and no longer asks where the screen behind windows is kept: TIGER decides that.
- **Known fault: the install disk stops with "there is not enough memory" on a 64K machine.** Use the ready-made drive image (TIGERHY.VHD) there. The installer is worked on again before 1.0.

#### Fixed

- **Renaming a HyFS drive** (Disk Utilities) said the disk could not be written.
- **On a 64K machine started from a HyFS drive the first account got no folder.**
- **On a 64K machine a second account was not saved** ("Account not saved.").
- **Anyone could add, change and delete accounts.** Now only an administrator can; a standard user sees the list.
- **On a 64K machine a window could come back without its frame** and background after a disk utility.

### 0.8.84 (30 December) [Kernal 0.2.71]

#### Added

- **The task bar is the default** on a MOOH and a Color Computer 3 with 512K that start from a hard drive or an SD card. The emblem opens the start menu, each open folder has a button, and the clock is at the right. **The menus are in the windows** and there is no menu bar at the top. A 64K machine and the floppies have the menu bar, as before.
- **Ten commands for TigerSHELL:** cut, tr, uniq, cal, od, cmp, diff, find, du and man. `man ls` shows a page about ls.
- **Settings > Sound has a page for each sound device,** with only the settings it has.

#### Changed

- **The User folder is for accounts alone:** samples are in System/Examples now, and the Boing Balls' data in System/Libraries. A drive that is updated keeps the old copies in User; you can delete them.
- The manual covers 0.8.82.

#### Fixed

- **TigerSHELL damaged files on HyFS drives** on a MOOH and a Color Computer 3, when a command's output went to a file, and with `cp` to another folder and `touch`. If you used these, run Verify Disk on the drive.
- TigerSHELL can write files on a 64K machine with a HyFS drive.
- A script went wrong after a command that had read a file.
- An accessory with a menu of its own spoiled the menu bar of the program beneath it.

### 0.8.83 (30 December)

#### Added

- **For the system: task bar or menu bar is a setting now,** kept with your other settings, with a default by machine. The page for it in Settings and the deskTop above the task bar come next; until then the deskTop has its menu bar.
- **For driver writers: a graphics card can take over drawing calls** from programs that were never made for it (`docs/drivers.md`, "A graphics card"). "Card Test" on the test disk shows it with a card that isn't there: Boing Ball 3, unchanged, has a blue ball.

#### Fixed

- The notes of 0.8.80 promised more than there is: only the two window tests on the test disk show the task bar so far.

### 0.8.82 (30 December) [Kernal 0.2.70]

#### Added

- **"Computer" in the TIGER menu:** your drives with their disks' full names, and the screen, keyboard, sound, printer and clock. A second click or ENTER opens a drive, or the device's page in Settings.
- **A volume for all of TIGER's sound, and a mute,** in Settings > Sound. It works on the Games Master, the Speech/Sound Cartridge and the Orchestra-90; TIGER's own beep can be on or off.
- **TigerSHELL on the whole screen:** CTRL+ENTER on a Color Computer 3, CLEAR+ENTER on every machine, or Full Screen in its menu. The same key brings the window back.
- **A second install disk,** INSTALL2.DSK, with the games, demos and wallpapers. Install TIGER asks for it at the end; you can skip it.

#### Changed

- **More memory for programs** on a 64K machine with a hard drive: 7 pages (1.75K).
- INSTALL.DSK is INSTALL1.DSK now, and has room to spare again.
- **640 color screens:** clearer letters.
- The stripes in the TIGER menu and the start menu match the title bars.

#### Fixed

- **A Color Computer 3 with 128K** opens the programs in the TIGER menu again. It could not since 0.8.77.
- Install TIGER asks for all the memory it needs on a 64K machine.
- TigerSHELL's last lines could be written over other memory on a color screen of 225 lines.
- **A new folder on a 64K machine takes seconds,** not 40. So does everything else that takes or gives back space on a hard drive there.
- Menus are exactly as high as their items, whatever the letters' height. At 640 the TIGER menu ran a line past its box.
- A drive's name too long for its icon was cut to "Hard ...". The device's name stands there now.

### 0.8.81 (30 December)

#### Added

- **"Programs" sorts by what a program is:** Utilities, Games, Office, Graphics, Sound and Music, System, Programming, Demos. The label is in the program itself; without one, its folder counts. For programmers: `docs/program-categories.md`.

#### Changed

- **"Programs" needs less than half the memory** and opens over a program's windows more often.
- **The 640 color screens leave more room for programs:** their letters are out of the program memory.

#### Fixed

- On a 64K machine, a program chosen in a folder of Applications was not found.
- On a 64K machine started from the launch floppy with its system on an RBF hard drive, the clock and the windows' frames were missing.
- Settings > Display closed without a word when there was no memory for it. It says so now.

### 0.8.80 (30 December)

#### Added

- **The task bar and the start menu** show wherever a program has windows of the new kind (so far Window Test and Full Test, on the test disk). The emblem opens the start menu; each window has a button. A machine started from a floppy with only 64K, or a Color Computer 3 with 128K, has none.
- **Window or full screen with one key:** CTRL+ENTER on a Color Computer 3, CLEAR+ENTER on every machine, in programs that support it. For programmers: `docs/window-or-full-screen.md`.
- **Windows can have a largest size** as well as a smallest one, chosen by the program.

#### Changed

- **The 640 color screens have proper proportions:** windows and icons look as they do at 320, with sharp 80-column letters and all 16 colors as mixes.
- **Settings > Display lists the screens in a drop-down list.**
- **TigerPAINT is off the disks** until its new version is ready.
- The manual covers 0.8.79.

### 0.8.79 (30 December) [Kernal 0.2.69]

#### Added

- **200 lines on both color screens,** in Settings > Display: 320 x 200 in 16 colors and 640 x 200 in 4.
- **"This box is: Red / Blue"** in Settings > Display, for a Color Computer 1 or 2 on a color TV: it puts red and blue the right way round at once.
- **About** in Settings > Display: which driver is in use, what it can do and who made it.
- **For programs: drop-down lists** (`docs/drop-down-lists.md`). Scrolling (`scroll.inc`) and the lists are in the SDK.
- **For the system: code outside the 64K that belongs to no program** (`SysPiece`), which the task bar will use.

#### Changed

- **A plain X closes a window,** without the white box round it.

#### Fixed

- Display could close without a word on a MOOH, when memory was short by one page.

### 0.8.78 (30 December)

#### Added

- **`shutdown` in TigerSHELL.** It asks first; `shutdown -y` does not.
- **A theme can set the colors of both color screens,** 320 and 640. They show in programs that draw in color; the desk itself is still black and white.

#### Changed

- **The USER folder is now called User,** like the other folders' names. A drive you have already keeps USER, and it works as before: TIGER doesn't distinguish capitals in names.
- **A new hard drive's name is Hard Disk,** no longer HARD DISK.

#### Fixed

- **A hard drive started from the launch floppy, with a color screen chosen, did not reach the deskTop:** it asked for the TIGER system disk again and again (0.8.75 to 0.8.77). Started by Thistle it worked.
- **Tora froze the machine on the color screens.** Where the cat has been on a color picture, the picture stays black and white.

### 0.8.77 (30 December) [Kernal 0.2.68]

#### Added

- **Cut, copy and paste of files** on the deskTop's file menu, on every machine, one file at a time.
- **A stock 64K can copy files onto a HyFS drive.** The copy gets today's date.

#### Changed

- **New quick keys on the deskTop,** all with CLEAR: O open, D duplicate, X C V cut, copy and paste, F2 rename, K or DELETE delete, I info, P print, N new folder, W close, E eject.
- **More of the Kernal lives in far memory:** about 1.8K more is free in high memory.
- **Restart TIGER after an update on a hard drive.** The Kernal and the file "Kernal Part 2" must be of the same version.

#### Fixed

- Two slow clicks no longer open a file, and on a 64K machine a double click is no longer missed now and then.
- On a stock 64K, windows open without reading parts of the Kernal over and over.
- A folder deleted alone from the Trash is deleted with what is in it.

### 0.8.76 (30 December)

#### Added

- **Two screens for programs,** on a Color Computer 3: a program draws on the hidden one and then shows it, so a picture is never seen half drawn (`DM_FULL` with $80 added to B, and `DM_FLIP`; `include/displib.inc`).

#### Changed

- **Boing Ball 3** uses it: the ball is no longer torn while it moves. It says that it needs 512K.

### 0.8.75 (30 December)

#### Added

- **The desk at 640 x 225 in 4 colors,** on a Color Computer 3 with 512K.
- **Both color screens can be chosen** in Settings > Display: "320, 16 colors" and "640, 4 colors". The screen changes at the next start, and so does going back to another screen.

### 0.8.74 (30 December)

#### Fixed

- **Format erased the wrong drive.** Since 0.721 it could format another drive than the one it named: asked about FD0:, it erased the disk in FD1:. In an older version, take the disks out of the other drives before you format one.
- **Format asks again before it erases a TIGER system disk.** That question had been missing.
- **Partitions** no longer offers New on the drive TIGER runs from, and asks first when there is a volume on the drive.

### 0.8.73 (30 December)

#### Added

- **A theme can have a second part, "Theme Extras",** on machines with extended RAM: how menus, the task bar, messages and markers are drawn, the colors for 16 and 4 colors, the fonts by use and the small pictures. The interface doesn't draw with it yet; it is on the test disk.

### 0.8.72 (30 December)

#### Changed

- **options > shut down** takes the place of BASIC. It asks, finishes with the drives and goes to RS-DOS; then the computer can be switched off.

### 0.8.71 (30 December)

#### Added

- **The demos,** on the Applications disk and the hard drive images: 3D Pipes, Shaded 3D and Boing Ball for every machine, Boing XL for a MOOH or a Color Computer 3, Boing Ball 3 for a Color Computer 3. Q leads back to the deskTop.

#### Fixed

- **The demos of November on a Color Computer 3:** the ball showed only in part, as they draw on the screen themselves.

### 0.8.70 (29 December)

#### Added

- **Boing Ball 3:** the bouncing ball on a Color Computer 3, 320 x 225 in 16 colors, drawn only through the Display Manager's calls. The palette turns the ball. M: the sound, SPACE: hold, Q: the deskTop.

#### Changed

- **Pictures in the Color Computer 3's full-screen modes are drawn several times as fast.** A plain copy at a whole byte (DM_BLIT, mode 0, no clip box) goes to the driver in one call, not byte by byte. Programs don't change.

### 0.8.69 (29 December)

#### Added
- **A memory pool on the hard drive.** The ready-made HyFS drive TIGERHY.VHD now has 640K behind its file system for programs' memory. It is set aside when the drive is made, no file can reach it, and it takes nothing from the drive's free space. Until now each program made a hidden file for this. Drives without a pool, and drives set up by the installer, go on as before.
- Asking for memory on the drive needs about 1.3K of a stock 64K's memory while it is done, not 4.4K.

#### Changed
- Notepad's file on a newly installed drive has 32 pages, not 64: the install disk was full.

### 0.8.68 (29 December)

#### Added
- **Room for the Kernal behind a HyFS volume.** The ready-made drive TIGERHY.VHD keeps 128K behind its file system, in 16 banks of 8K, with the drivers and modules that start TIGER. TIGER starts from there, and falls back to the files in its System folder when the banks are missing, damaged or of another version. Files can't reach that room, and formatting the volume leaves it alone. Drives made earlier start as before.

### 0.8.67 [Kernal 0.2.67] (29 December)

#### Added
- **The CTRL key.** On a Color Computer 3, the CTRL key works for every shortcut: CTRL+C copies, CTRL+V pastes. The CLEAR key does the same, as before.

### 0.8.66 (29 December)

**Please update if you use a MOOH or a Color Computer 3.** Files of more than about 7K that you copied there with an earlier version, by dragging them to another drive or with Disk Copy, are probably damaged, without a message, and Verify Disk can't see it. Copy them again from the originals.

#### Fixed
- **File Copy and Disk Copy damaged everything after the first 7K or so** on a MOOH and a Color Computer 3, on every kind of drive. Seen as far back as 0.8.45; earlier versions were not looked at. A stock 64K should not have it (by the code; not tried).
- Asking for the folder a program is in (`FD_GETCWD`) wrote a drive's name to an address that was never set, and could stop the program on a MOOH and a Color Computer 3. Commander did the same when it showed a drive's name, and on those machines read the name from the wrong memory.

### 0.8.65 [Kernal 0.2.66] (29 December)

#### Added
- **A terminal for programs** (`include/tty.inc`): the screen and the keyboard as handles 0, 1 and 2, read and written like files, with line editing and the VT100/ANSI sequences. 64 x 24 characters on a 256-dot screen, on a stock 64K too. No program of TIGER's uses it yet. Not in it: colors, bold, the serial line, programs ended by BREAK.
- **A task bar, first part:** a button for each window, to bring it to the front, minimize it or bring it back. "Task Bar" on the test disk turns it on and off. It shows while a program with windows is in front; a MOOH or a Color Computer 3 is needed.
- Text and numbers can be drawn into pictures in far memory.
- `textTo` (`include/memmap.inc`): PutChar draws to another place than the screen.

#### Changed
- A window can have a menu of its own (WN_MENU), and the deskTop's old menu bar no longer stays over a program that has none.

#### Fixed
- On a MOOH and a Color Computer 3 a program with windows did not start from the apps menu.
- Double clicks made while a program was busy came out as one click, or as two single ones.
- On a stock 64K started from a hard drive, a floppy's window had no title and no frame; after Verify Disk no window had.

### 0.8.64 (29 December)

**If you copy files onto a HyFS drive, please update when you can** (below, Fixed); Verify Disk finds and repairs the damage.

#### Fixed
- **File Copy could damage a HyFS drive:** a file that had to be put down in more than two pieces was lost, and the drive's map no longer agreed. It takes a drive that has been used for a while, with its free space in pieces.
- A folder could not be made under a name that the top folder has.

### 0.8.63 [Kernal 0.2.65] (29 December)

#### Added
- **Verify Disk checks and repairs a HyFS drive.** It looks first and writes nothing, says what is wrong, and repairs when you say Yes. Files that no folder names any more go into "Lost Files". **If you moved folders on a HyFS drive with 0.8.58 or earlier, run it once** (Settings, Disk Utilities); a Trash that can't be emptied is such a case. `tools/hyfs.py` has `repair` for images.
- For the SDK: a way to load a module "Terminal" for the terminals to come.

#### Changed
- Programs are placed as high in memory as they go, so what is free stays in one piece: larger programs with windows start on a stock 64K.
- When memory is short, the message is "not enough memory" (error 64). Error 3 now always means that the disk is full. A program that tests for 3 after loading a library must test for 64.

#### Known issue
- **File Copy can damage a HyFS drive.** If the drive's free space is in pieces, as after many deletions, a file dragged onto it from another drive can be lost and the drive's map damaged. Don't copy files onto a HyFS drive you want to keep until the disks after 0.8.63 are out; a fresh drive is fine. Verify Disk finds and repairs the damage.

#### Fixed
- Verify Disk took a HyFS drive for one of the older kind.

### 0.8.62 [Kernal 0.2.64] (29 December)

#### Added
- The main loop has a place for a task bar (`barVec`, `barRows` in `include/memmap.inc`). There is no bar yet.

#### Changed
- The window manager is smaller: on a stock 64K a program with windows has about 2.8K of near memory now (1.5K in 0.8.60).

#### Fixed
- Window manager: on a MOOH, a Color Computer 3 and real machines a window could fail to open, as its table was not cleared; and closing or minimizing one of many windows could write over the program's own hooks.

### 0.8.61 (29 December)

#### Added
- **Pictures in far memory for programs** (`DR_NEWPIC`, `include/draw.inc`): up to 1023 x 255 dots, drawn into with the same calls as the screen and copied to and from it. For a MOOH and a Color Computer 3; a stock 64K answers "no room". "Picture Test" on the test disk shows it.

#### Changed
- A stock 64K has a drawing library of its own ("Draw 64K" in System, without pictures), which leaves programs 512 bytes more. If you update by hand, copy it too.

#### Fixed
- One file could not be deleted from the Trash on a stock 64K started from a HyFS drive ("not enough room for this", with megabytes free).

### 0.8.60 (29 December)

#### Added
- **Pipes for programs** (`FD_PIPE`, `include/file.inc`): two at a time, 256 bytes each, read and written with the same calls as files.
- **Window manager, second part** (`include/winlib.inc`): windows sized with the pointer, minimized and brought back, panels that close at a press outside them, boxes that hold the button until they are answered. On a stock 64K a program with windows has about 1.5K of near memory left.
- The SDK kit has the headers of the clipboard and the window manager.

#### Changed
- **The clipboard makes its own file** on a hard drive that hasn't got it: at the first copy, and on a stock 64K as TIGER starts. (On a stock 64K started from HyFS there is no room for that; the HyFS image of 0.8.59 has the file.)

#### Fixed
- TigerSHELL: "not enough memory for that much" when one command's output of more than a page or so went to another, on a Color Computer 3 and on a stock 64K with a hard drive.

### 0.8.59 [Kernal 0.2.63] (29 December)

**If you use a HyFS hard drive, please update:** moving a folder with an earlier version can damage what is in it (below, Fixed).

#### Added
- **Drawing calls for programs** (`include/draw.inc`): lines, boxes, polygons, circles and arcs, text, small pictures and copies of the screen, by one record that says the color, the line's width, the origin and the area to stay in. The same calls draw on every screen TIGER has.
- **Files by handles** (`include/tty.inc`, `include/file.inc`): open, read, write, seek, close, rename, folders and the rest, named and used as in POSIX, on floppies and HyFS.
- **A clipboard with room for 32K** (docs/clipboard.md), in several kinds at once: Notepad has Cut, Copy and Paste, and TigerSHELL has `clip` and `paste`. It works on the hard drive images of this version; on a drive installed or updated another way a copy says "no room" for now.
- **A window manager for programs,** first part (`include/winlib.inc`): up to 8 windows over one another, brought to the front by a click, moved, maximized and closed. "Window Test" on the test disk shows it. No program of TIGER's uses it yet.

#### Changed
- A program that doesn't fit in memory now says so in a box; it went back to the deskTop without a word.
- A Color Computer 3 with 512K has 4K more memory for programs.
- The Math Library no longer stays in memory after its program ends on a stock 64K.

#### Known issue
- **File Copy can damage a HyFS drive.** If the drive's free space is in pieces, as after many deletions, a file dragged onto it from another drive can be lost and the drive's map damaged. Don't copy files onto a HyFS drive you want to keep until the disks after 0.8.63 are out; a fresh drive is fine. 0.8.63's Verify Disk finds and repairs the damage.

#### Fixed
- **HyFS: moving a folder spoilt the second file in it.** "The folder above" was wrong there too.
- **TigerSHELL could crash when one command's output went to another** (`ls | wc`) and memory was short, as on a MOOH started from a HyFS drive. The pipe has the memory it needs there now.
- **HyFS: a folder made where a deleted file had been could become a plain file.** Drives written by earlier versions are handled as well.

### 0.8.58 [Kernal 0.2.59] (29 December)

#### Added
- **The Kernal is in two parts** (docs/kernal-parts.md). Dialog boxes, folders and record files are in "Kernal Part 2" in System, outside the 64K, and come in when they are called. No call has changed. This file and the Kernal belong together: copy both when you update by hand.
- Scrolling for programs works with documents of up to 16MB: places are 24 bits.

#### Changed
- The 320 x 225 test build draws faster.
- DM_COLOR answers a value it doesn't know with an error instead of drawing something else.
- LNCHHD.DSK, the launch disk for a hard drive, is a 720K disk now.
- A stock 64K started from a floppy has 2K less memory for programs. Hard drives are not affected.

#### Fixed
- **A stock 64K started from a HyFS hard drive didn't save its settings or accounts.** The account's own folder is still not made there.
- The 320 x 225 test build: a window moved to the right stayed grey.

### 0.8.57 [Kernal 0.2.58] (28 December)

#### Added
- **Scrolling for any program** (docs/scrolling.md): by line, page or to the ends, a line made visible, a part of the screen, and the scroll bar's numbers. The program gives one drawing routine. TigerSHELL uses it.
- System fonts drawn for screens 320 and 640 dots wide. Nothing uses them yet.

#### Changed
- The 156K TIGER disks are gone from the build. TIGER still reads 35-track disks.

#### Fixed
- TigerSHELL didn't start from a floppy on a MOOH or a Color Computer 3.
- TigerSHELL wrote new lines over old ones where there was no room for the Display Manager.

### 0.8.56 [Kernal 0.2.58] (28 December)

#### Changed
- **A Color Computer 3 keeps its full speed with the Speech/Sound Cartridge.** Music and speech sound as before. A real, unmodified cartridge may be faint at that speed; it hasn't been tried on one.

### 0.8.55 [Kernal 0.2.58] (28 December)

#### Added
- DM_COLOR draws text in a color too, with a color or nothing behind it.

#### Changed
- Four of the 16 colors' looks: dark grey and light red in dots, green and yellow on a composite monitor.
- The driver standard: no driver changes the computer's speed.

### 0.8.54 [Kernal 0.2.58] (28 December)

#### Added
- **The TIGER menu has TIGER OS up its side.**
- **16 colors by number,** EGA's, with TIGER's orange for brown. DM_COLOR draws an area or a line in a color, or as what it is (selected, unavailable, shadow), on any screen: in color where there are 16, in dots where there are 2.

#### Changed
- **Faster hard drives:** reading a sector takes a quarter less time on IDE and a third less on the MOOH's SD card; writing to the SD card takes two fifths less.
- The I/O Library leaves memory when nobody uses it and room is short.

#### Fixed
- The 320 x 225 test build: Set Up's second page was skipped, text disappeared, and the TIGER menu hung. TIGER's watchdog had taken the screen driver for damage.

### 0.8.53 [Kernal 0.2.57] (28 December)

#### Changed
- **The Display Manager draws on any screen,** through the screen's driver. It no longer knows a screen's address, size or colours. For programs nothing changes.
- Settings > Memory and the User Manager run from far memory.

#### Fixed
- Programs divided for far memory could be cut in the middle of a routine, after a call to a library.
- The User Manager's window stayed empty on a 64K machine started from HyFS.

### 0.8.52 [Kernal 0.2.57] (28 December)

#### Added
- **The deskTop on the Color Computer 3's own 320 x 225 screen,** drawn straight on it in 16 colours' worth of screen, black and white so far. Only in a test build (`make FULL320=1`) and with 512K; ordinary disks start as before. A full-screen mode and back works. The Display Manager's windows came in 0.8.53.

#### Changed
- HyFS: 32 sectors of temporary space instead of 16, so the whole picture under a window goes to the drive.
- Set Up runs from far memory.

#### Fixed
- Set Up drew over itself on a Color Computer 3 started from an RBF hard drive. Any accessory in pieces could have, with no program under it.
- Set Up's round buttons were missing on a 64K machine.

### 0.8.51 [Kernal 0.2.56] (28 December)

#### Added
- **The driver framework** (docs/driver-standard.md): a driver is two parts, a small one that talks to the hardware and a full one in far memory with its settings, its features, its name and its picture. They find each other by name.
- Drivers are classed by what their hardware does (Display, Input, Storage, Printer, Serial, Sound, Clock, Memory, Network, Expansion, Other) and by how it is connected.

#### Changed
- The video driver is the first made this way. Settings > Display shows what the driver of this machine's screen passes to it, and nothing else.
- For programs: VidSettings, VidModes and DM_MODES copy their list into a buffer of the caller's (X, its size in D).

#### Fixed
- When the System folder had no free place, TIGER's registry file couldn't be made, and the 2K it had taken was lost at that start. The folder now grows first.
- HyFS: a block added to a folder is sealed at once.

### 0.8.50 [Kernal 0.2.56] (28 December)

#### Changed
- **HyFS on a 64K machine:** the picture under a big window is kept on the drive, not in the program's memory. It used to take up to 3.25K from the program, or was lost.
- A screen's driver can take over the Kernal's drawing. Nothing looks different yet; it is the second step to a Color Computer 3's larger screens.

### 0.8.49 [Kernal 0.2.55] (28 December)

#### Added
- **Nine programs run from far memory:** Calculator, Minesweeper, Notepad, System Info, Task Manager, Clock, Drives, Thistle and Settings. A program can now be larger than the memory it runs in.
- **Background tasks whose code is in far memory** work on a Color Computer 2, with or without a memory board.

#### Changed
- The Kernal keeps the screen's size in variables. Nothing looks different yet; it is the first step to a Kernal that draws on a Color Computer 3's larger screens.
- Sound drivers may be told the note that comes next (docs/drivers.md).

#### Fixed
- **Speech/Sound Cartridge music.** The notes of a chord began up to 18 thousandths of a second apart, and a Color Computer 3 changed speed at every rest. They now begin together, as near as the cartridge can, and the speed stays the same for the whole song.
- A Color Computer 3 could stop after a program's full-screen mode.

### 0.8.48 [Kernal 0.2.54] (28 December)

#### Changed
- **Color Computer 3: TIGER starts in the right screen.** The video driver loads first and sets the mode and colors before anything is drawn. The old 256 x 192 screen with the white border no longer shows for ten seconds first; the screen is dark until the driver is in.
- **Color Computer 3: TIGER runs at 0.89 MHz while a Speech/Sound Cartridge plays or speaks.** The cartridge was made for that speed.

#### Fixed
- **The Speech/Sound Cartridge played an octave too high, and spoke too fast, on a Color Computer 3.**
- **Music on the Speech/Sound and Games Master Cartridges popped between notes.** The sound stays on for the whole song now.
- Settings could stop a MOOH or a Color Computer 3.
- The tone a program can play on the computer's own sound had a buzz in it.
- Task Manager's Devices page could hang when a floppy drive was empty.
- On a 64K machine the disk ran all the time while some accessories were open.

### 0.8.47 [Kernal 0.2.53] (28 December)

#### Added
- **Programs can ask what the sound device can do:** its name, its voices, its range, and whether it plays music, noise or speech.
- A tone of any pitch, volume and length for programs, on every machine.

#### Changed
- **Music and speech need a sound device:** a Speech/Sound Cartridge, a Games Master Cartridge or an Orchestra-90, chosen in Settings > Sound. The computer's own sound makes tones and beeps only, on a Color Computer 3 too. Music and Say & Play say so when there is no device.
- "Ad-hoc", the Color Computer 3's own music in the background, is gone from Settings.
- **The beep no longer stops the computer** for a tenth of a second.
- **The Sound Library takes half the memory it did.** Each sound device's driver is a file of its own, and only the one in use is loaded.

### 0.8.46 [Kernal 0.2.52] (28 December)

#### Changed
- **TigerWRITE and TigerBASIC are not on the disks.** New versions of both are being made. Until then, text files have no default program. An update leaves the copies already on your hard drive where they are.
- **Settings > Sound has "Ad-hoc"** for a Color Computer 3's own sound in the background. It is used only when you choose it.
- The memory a program reaches beyond its 64K is called **far memory**; it was "24-bit memory".

#### Fixed
- **Color Computer 3: opening Settings or an accessory froze the computer** when TIGER ran from a HyFS drive (0.8.42 to 0.8.45).
- **A 128K Color Computer 3 froze at the deskTop** from a HyFS drive (0.8.42 to 0.8.45): the deskTop showed but didn't react. It works now.
- MOOH: the deskTop didn't always come back after an accessory.
- Color Computer 3: programs in far memory can use the GIME's full-screen modes.

### 0.8.45 (28 December)

#### Added
- **TESTING.TXT,** in every zip: how to try TIGER on a real Color Computer, and what to tell us.
- The manual follows 0.8.44.

#### Changed
- **Thistle 0.7** is the boot disk. It starts drives from a DriveWire server at 38,400 bps too, recognises a FujiNet, silences the Games Master Cartridge's sound chip, and its `RUN"THISTLE"` works on a Color Computer 2.

#### Fixed
- **Color Computer 3:** a program in banks with background tasks could freeze the computer.
- Color Computer 3: when a screen chosen in Settings can't be shown for lack of memory, Settings keeps the one that is on.

### 0.8.44 [Kernal 0.2.51] (28 December)

#### Changed
- Duplicating a file and making a folder are much faster: 12 seconds for a 17K file on a MOOH with a HyFS drive, where it took over a minute.
- Every failed file command says why.
- Windows open faster on a 64K Color Computer 2.

#### Fixed
- **Duplicating a file that lies in several pieces** made a copy that shared sectors with the original. Deleting one damaged the other. All earlier versions have this fault.
- **HyFS: moving a folder's first file,** or putting it in the Trash, could damage the folder.
- **A folder can no longer be moved into itself,** which lost everything in it.
- Renaming a file to a name already in use made two files of that name.
- Duplicating a file works on a 64K Color Computer 2 with a HyFS drive.
- HyFS remembers more folders at a time.

### 0.8.43 (28 December)

#### Added
- **TIGERHY.VHD,** a ready hard drive image in HyFS, in the hard drive set. THISTLE.DSK starts it.
- Settings says "Set in Thistle" on the Joystick, Sound, Printer and Monitor pages when Thistle gave the value. Change it there and TIGER keeps yours.

#### Changed
- **Color Computer 3: its own screens redraw two to three times as fast,** and background tasks no longer hold up the pointer and windows.
- **Color Computer 3: a song in the background takes 30% of the processor;** it was 50%. Without a hard drive there is no background sound.

### 0.8.42 [Kernal 0.2.50] (28 December)

#### Added
- **A HyFS hard drive runs TIGER on a Color Computer 3 with 128K.** Until now it needed 512K.
- **For programmers:** a program in banks can be divided by a measured profile (`apps/NAME.prof`), so code that works together stays together.

#### Changed
- **The deskTop runs from 24-bit memory,** the File Manager in it. It takes 5.75K of the 64K where the two took 17K, so it stays in memory beside more programs, and windows open and come forward faster on a 64K Color Computer 2.

#### Fixed
- A click made while TIGER was busy was lost. It counts now, if it is not older than a second and a half.
- After a file was moved on a 64K Color Computer 2 with a HyFS drive, the window's inside stayed grey.
- Folders with many files open on a 64K Color Computer 2.
- Copying from the hard drive to a floppy said "not enough memory" on a 64K Color Computer 2.

### 0.8.41 [Kernal 0.2.49] (27 December)

#### Added
- TIGER starts by itself from a HyFS hard drive, through Thistle. Until now a HyFS drive needed a launch disk.

#### Changed
- Hard drives are faster: finding a sector near the end of a large drive took up to 60 ms longer than it needed. Moving a file on a 64K Color Computer 2 takes about 5 seconds instead of 14.
- HyFS checks its records four times as fast.

#### Fixed
- Moving, renaming and deleting files, and the Trash, work on a HyFS drive with a 64K Color Computer 2. There was not enough memory for it.
- Install TIGER: a key pressed while the files are copied no longer closes the last page.

### 0.8.40 [Kernal 0.2.48] (27 December)

#### Changed
- **TIGER is on one 720K disk,** TIGEROS.DSK: the system, the programs, all the fonts and all the wallpapers. There is no separate Applications disk any more.
- **One install disk,** INSTALL.DSK (720K), in place of three. It copies everything without asking for another disk.
- **720K is TIGER's floppy.** The 360K set isn't made any more. TIGER still reads, writes and formats 360K disks.

#### Fixed
- **Deleting or replacing a file could damage another one.** When a disk's free space was in pieces, a TIGER file could be split right after its first sector. Deleting such a file then also marked a sector of another file as free, and opening it could show the wrong icon or details. If you have deleted or updated files on a nearly full disk, copy what matters to a new one.

### 0.8.39 [Kernal 0.2.47] (27 December)

#### Added
- **Drag the desk's icons.** The drives, Trash and Printer can be put anywhere and stay there; view > clean up puts them back. The window moves by its title bar.
- **Two folder windows** on a system that runs from a hard drive. Files can be dragged from one to the other.
- **TigerSHELL 0.2,** a shell on Unix's model: pipes, redirection, wildcards, variables, scripts and 19 commands.
- **Settings > Thistle:** choose what TIGER takes from Thistle at each start.
- **Thistle 0.6** as the boot disk. It also starts the MOOH's SD card, the CoCo SDC and DriveWire, finds and lists the drives, and has a Disk page to set them by hand.
- New icons for TigerBASIC, Solitaire, Chess, Commander, Minesweeper, TigerPAINT, TigerSHELL, Disk Utilities and Install TIGER.
- **For programmers:** desk accessories can run in banks too, beside a program in banks.

#### Changed
- The desk's standard background is a 50% grey.
- The University font and Wallpaper 2 are on the Extras disk, no longer on the 360K system disk, which had no room left to save anything.

#### Fixed
- **The CoCo SDC in a Multi-Pak.** TIGER took an empty slot for it and could not start.
- On a MOOH or Color Computer 3, memory a program did not give back when it ended stayed taken until the next cold start.

### 0.8.38 (27 December)

#### Added
- **HyFS as the system drive on a MOOH and a 512K Color Computer 3.** HyFS's code now has 8K of extended memory of its own, so TIGER starts from a HyFS hard drive on these machines and saving needs no room in the 64K. TigerWRITE is too big to run from such a drive there, and a Color Computer 3 with 128K still lacks the memory.

### 0.8.37 [Kernal 0.2.46] (27 December)

#### Added
- **For programmers: programs in banks.** An ordinary program, its source unchanged, can be divided by a tool so that a small part stays in the 64K and the rest runs from the program's own file, 8K at a time, on every machine. No program on the disks uses it yet.
- **A new Thistle.** Every Thistle disk gets a number of its own when its settings are first saved, and docs/settings.md in its source describes the saved settings for any system.

#### Changed
- **Thistle's settings are taken at every start,** not only the first one: printer, sound, joystick or mouse, monitor and the floppy drives. The drives' step rate is not used yet.
- When memory runs out, code that a program in banks isn't using makes room first.
- Wallpaper 5 is on the Extras disk only, no longer on the 360K system disk.

- With 512K, the I/O Library has an 8K block of its own, which leaves programs 6K more memory while it is in use.

#### Fixed
- **Set Up on a Color Computer 3 with a hard drive.** It never appeared, for lack of memory: no account was made, the date was not asked, and Thistle's settings were not taken.
- **Large memory:** only two of the four places for a program's blocks were used, and a wrong one could be freed.

### 0.8.36 (27 December)

#### Added
- **Install disks.** Three 360K disks put TIGER on a hard drive from one window: choose the drive, choose a partition or make one, and watch it copy. An installed TIGER can be updated with your files kept.
- **The Thistle boot disk.** One disk, THISTLE.DSK, starts TIGER from the hard drive image on IDE, in XRoar and on the kind of hard drive VCC has. It replaces the separate launch disks. LNCHHD.DSK stays for the drives Thistle can't start yet: the MOOH's SD card, an image in the CoCo SDC's drive 1, FujiNet and DriveWire.
- **Partitions** can make a partition table on a disk that has none.

#### Changed
- The install disks are in a zip of their own, tiger-0.8.36-install.zip.
- Thistle's source comes with TIGER, as thistle-0.1-source.tar.gz: in the repository, in the release folder and, as THISTLE.TGZ, beside the disk in the zips.

### 0.8.35 [Kernal 0.2.45] (27 December)

#### Added
- **First settings from Thistle.** Started by the Thistle boot manager, TIGER takes the printer, floppy drives, joystick or mouse, sound and monitor from what you saved in Thistle's Setup, so it asks less the first time. The drives' step rate is not used yet.

### 0.8.34 (27 December)

#### Changed
- **A Color Computer 3 starts in 320 x 225** the first time. A machine already set up keeps its screen. The 640 x 225 and 320 x 225 screens now also work with 128K.

#### Fixed
- **NitrOS-9 hard drives in its newer 512-byte form** are left alone. TIGER opened them as if they were in the older form and could have damaged them. This holds for IDE drives and the MOOH's SD card. **Don't use 0.8.33 or older with such a drive.**
- On a Color Computer 3, starting or stopping GIME sound or background tasks no longer changes the screen mode.

### 0.8.33 [Kernal 0.2.44] (27 December)

#### Changed
- **For programmers: far calls,** which let a program be larger than the 64K, are faster (1.4 ms a call and its return on a 64K machine) and have left the Kernal, which has more room for it.

#### Fixed
- **For programmers:** on a machine without extra memory a program running in pieces could crash when a piece came back to another place in memory.

#### Tested
- In an emulator only, not on a real Color Computer.

### 0.8.32 [Kernal 0.2.43] (27 December)

#### Fixed
- **Color Computer 3 with 128K:** opening a disk gave "Error 3", and the menu bar had no clock. Both work again.
- **Color Computer 3, color screens:** the deskTop said "Not enough memory to load the deskTop."

#### Known problem
- **On a 128K Color Computer 3 the 640 x 225 and 320 x 225 screens stay black and white:** there is not enough memory for them. Colour works.

### 0.8.31 (27 December)

#### Changed
- **The system font, TIGER 8N,** has 15 letters and figures cut on the slant of the title bar's stripes. Every letter keeps its width.

### 0.8.30 (27 December)

#### Added
- **"Set up TIGER", one box for the first start:** your account, the date and time, and the screen, in place of up to four boxes one after another. Later starts ask only for the date and time.
- **A choice for color televisions** at the first start, "Color fills". It is kept, but nothing uses it yet.

#### Fixed
- **Install TIGER could leave a drive that did not start by itself,** when memory was in small pieces while it ran.

#### Tested
- All of this in an emulator only, not on a real Color Computer.

### 0.8.29 (27 December)

#### Changed
- **Settings > Display** asks for a look, White or Green (clearer on a TV), and has the names under icons on its first page. Background and Wallpaper are on the second.

#### Fixed
- **The wallpaper's picture no longer covers its label** in Settings.

### 0.8.28 (27 December)

#### Fixed
- **Partitions no longer changes a drive shared with other systems.** Apply could clear a PC's own partition table there. It now says so and writes nothing.

### 0.8.27 (27 December)

#### Fixed
- **A hard drive that is one FAT volume, with no partition table,** is left alone too. Install TIGER took it for an empty drive.

### 0.8.26 [Kernal 0.2.42] (27 December)

#### Fixed
- **Install TIGER could erase other systems.** On a hard drive with a partition table but no TIGER or NitrOS-9 partition, it offered to install over the whole drive. TIGER now leaves such a drive alone: no program can read or write it, except Partitions, which can add a TIGER partition. Drives with a PC's GPT table are left alone too. **If you share a hard drive with other systems, use this release's install disk.**

#### Known problem
- **Apply in Partitions clears a PC's own partition table** (an MBR) if one shares the drive's first sector with TIGER's.

### 0.8.25 [Kernal 0.2.41] (27 December)

#### Added
- **A smaller font for the names under icons,** as a choice in Settings.
- **Songs (.SNG files) have their own icon.**

#### Changed
- **A narrower system font, TIGER 8N:** about 60 letters across the screen instead of 55, so longer names fit.
- **The virtual memory manager takes 512 bytes less,** which leaves more room for programs on a 64K machine.

#### Fixed
- **Drives that cannot be used are no longer shown.** After starting from a hard drive with no floppy driver, FD0: and FD1: stood on the deskTop and did nothing.

### 0.8.24 (27 December)

#### Changed
- **The account boxes** (the first start, signing in and the User Manager) are worded more formally.

### 0.8.23 [Kernal 0.2.40] (27 December)

#### Added
- **TIGER runs from a HyFS hard drive on a 64K machine:** the start-up, the deskTop, folders and programs. This is for trying out: the hard drive images still use the older file system, large programs such as TigerWRITE cannot save to HyFS on 64K yet, and a Color Computer 3 or a MOOH cannot start from HyFS yet.

#### Changed
- **More room for the deskTop on a 64K machine with a HyFS hard drive:** 18 pages in one piece beside it, where there were 13 in two.

#### Fixed
- **HyFS could damage a folder.** After other folders had been read, a change to a folder could be written in the wrong form, and its files lost. Names in a HyFS folder could also show as garbage.
- **A crash on a Color Computer 3 with a hard drive,** when making a folder or opening another small window soon after starting.
- **The Clock box was skipped at start-up** when memory was short.
- **Less room after making a folder on a 64K machine:** the deskTop came back in the middle of memory, and a window could then be empty.

### 0.8.22 [Kernal 0.2.39] (27 December)

#### Added
- **TIGER works with Thistle, the boot manager.** Thistle starts a drive that Install TIGER prepared, from its own menu, with no TIGER floppy. The date and time set in Thistle carry over, so the Clock box is skipped.
- **24-bit memory on a stock 64K with a HyFS hard drive,** up to blocks of several megabytes, with no swap file.
- **New Settings and System Info windows.**

#### Changed
- **Install TIGER** says what to choose in Thistle's menu when Thistle started it.

#### Fixed
- **The TIGER menu on a 64K machine** had a blank item, and System Info, the Task Manager and the other accessories were missing.

### 0.8.21 [Kernal 0.2.38] (27 December)

#### Added
- **An install disk, INSTALL.DSK (360K).** It starts by itself, finds your hard drive and puts TIGER on it: IDE, CoCo SDC, MOOH SD card, DriveWire or an emulator's hard disk. It can erase the drive, or update the TIGER on it and keep your files.
- **A hard drive starts TIGER by itself.** An installed drive carries its own boot track, which a boot manager, SDC-DOS or HDB-DOS can load. The launch floppy is no longer needed then.

#### Changed
- **New deskTop icons,** drawn as real objects. TigerWRITE, TigerPAINT, TigerSHELL, Music, Say & Play, Fonts and Settings have their own.
- **Copying a folder is much faster:** each file no longer reads the whole folder again.

#### Fixed
- **A folder could hold only 32 files** made on TIGER itself; it now grows as needed.
- **Files late in a large folder were not found** when the folder was in several pieces, as folders from OS-9 can be.
- **The "any hard drive" launch disks took every floppy controller for a CoCo SDC,** so DriveWire was never found.
- **Two extra hard drive icons** after starting from a hard drive image.

### 0.8.20 [Kernal 0.2.37] (27 December)

#### Added
- **A new Task Manager,** with four pages: Tasks, Performance, Devices and Modules. The graphs scroll as they go. End task closes a background task or the running program, after asking.
- **Linear memory in the SDK,** with an example program, Big Memory.

#### Changed
- **The Color Computer 3's video driver is split into smaller modules,** so a program's colour screen has room to load.
- **The manual** covers 0.8.19: linear memory, the Math Library, TigerSHELL, default programs and the SDK.

#### Fixed
- **Memory paged to a swap file was never given back** until the program ended, for the 2K pages linear memory uses. A program could run out of memory by reading its own data again.
- **"Please insert the TIGER system disk" after leaving a program with background tasks, on a Color Computer 3.** The tasks and the Scheduler now end with the program, so the deskTop has room to load. On every machine, tasks left behind no longer go on running in memory that has been given back.
- **The deskTop says "Not enough memory"** when that is the reason it cannot load, instead of asking for the disk.
- **"Please insert the TIGER system disk" with a Color Computer 3's four-colour desk on.** The desk left the deskTop too little room to load.
- **A crash in the Color Computer 3's 320 x 225 screen of 16 colours (mode $24).**

### 0.8.19 [Kernal 0.2.36] (27 December)

#### Changed
- **The memory manager is smaller.** Its stream calls (VGetByte, VPutByte, VRead, VWrite, VFlush) are now a module of their own, "VM Streams", loaded when a program first uses them. This is the first step towards a small memory core that always stays loaded. Programs don't change.

#### Added
- **A disk driver template in the SDK,** with its test, so new drive types can be written against a documented interface.
- **Stream Test** (`tools/check_stream.py`), the first test of the stream calls.

### 0.8.18 (26 December)

#### Added
- **A 64K bootstrap area on every HyFS hard drive volume.** It's reserved when the volume is made, named in its header and hidden, like the free-space map. The memory manager will use it as the second 64K of memory from the moment HyFS loads, so a 64K Color Computer 2 doesn't need free memory to set up programs' memory files. `tools/hyfs.py boot` adds one to an older volume.

#### Fixed
- The HyFS module grew past the 10 pages the Drivers module counted for it at start-up, which made HyFS drives fail to open. The build now checks the count.

### 0.8.17 [Kernal 0.2.35] (26 December)

#### Added
- **Big memory on HyFS, up to 16MB.** Programs' linear memory takes 24-bit addresses and blocks of up to 16MB, in 512-byte pages, kept in the program's HyFS temporary file (a record per block) with no swap file. Pages never written read as zeros. The file is deleted when the last block is freed or the program ends. Checked: 3MB on a Color Computer 2 with a MOOH and a HyFS hard drive, every word back (`tools/check_hyfsbig.sh --mooh`).
- **Memory Speed** test (`tools/check_speed.py`) and **SW Test** for the sliding text (`tools/check_sw.py`).

#### Changed
- **The VM Manager fits its own memory block again on a MOOH or Color Computer 3.** The sliding text (used by TigerWRITE) is now its own module, "VM Text", loaded when first used. The system calls are unchanged.

### 0.8.16 (26 December)

#### Added
- **Memory backed by HyFS files, with no swap.** On a HyFS drive a program's memory is a hidden temporary file, one per program, each block of memory a record of it. The file system reserves room without writing it, lists the sectors, and deletes the file at once when the memory is freed; whatever a crash leaves behind is deleted the first time memory is asked for after the next start-up. Checked on a 64K Color Computer 2 with HyFS Memory Test (`tools/check_hyfsmem.sh`). The memory manager moves onto it next.

#### Changed
- **No swap file on HyFS.** HyFS hard drive images no longer get `/.swap`, and the HyFS reader no longer looks for one. Swap files stay on other drives.

#### Fixed
- HyFS Write could read past its map buffer when looking for a free cluster on a large volume.

### 0.8.15 (26 December)

#### Added
- **TIGER starts from a HyFS hard drive.** The HyFS reader is now loaded before TIGER looks for the system drive, so a hard drive in HyFS can hold System, Applications and USER and become the system drive, its swap file used for memory. `tools/mkhdd.py --hyfs` makes such an image (launched from a floppy for now). Work in progress: the deskTop does not yet finish starting from it.

### 0.8.14 (26 December)

#### Added
- **Memory paged to HyFS works on a stock 64K.** Programs' linear memory uses small 2K pages on a stock 64K, where an 8K page found no room, and those pages go out to a HyFS hard drive's swap file and come back: 40K on a 64K Color Computer 2, checked byte by byte (`tools/check_hyfsswap.sh`).
- **The System Info > Memory page** is drawn (a design to build against): free for programs first, then what the system uses.

#### Fixed
- **A HyFS hard drive's swap file is found again.** Reading the swap file's place when the volume was mounted spoiled the disk's identification, so its swap file was never matched.
- **Solitaire's winning cards** leave the screen cleanly at its edges.
- **Commander** offers every disk device (up to eight), with their own names.

### 0.8.13 (26 December) [Kernal 0.2.34]

#### Added
- **VMFlush** writes a file-backed memory handle's changed pages to the file, so it is safe before the handle is let go. VMBack, which ties a handle to a file's sectors, is for the system only.

#### Fixed
- **Asking for 0 pages of memory is an error again**, as programs expect.

### 0.8.12 (23 December) [Kernal 0.2.33]

#### Fixed
- **Programs draw properly on a MOOH.** With enough RAM, the Display Manager now has a memory block of its own, so a big program such as Chess no longer leaves it without room: the board, the pieces and round menus are back.
- **Chess's check for the Display Manager** no longer needs the video driver.

### 0.8.11 (23 December)

#### Added
- **Memory backed by a file's sectors.** A program's virtual memory can live in any runs of sectors on a drive, such as a file's, instead of the swap file: a page is read from its place when used and written back only when changed. Tried on a stock 64K Color Computer 2 and with a MOOH. This is the memory side of HyFS-backed RAM.

### 0.8.10 (23 December)

#### Added
- **Memory paged to a HyFS volume, step 1.** A HyFS hard drive can hold the swap file (`/.swap`, made with `tools/hyfs.py swap`). TIGER finds it at start-up and writes pages to it directly, without the HyFS writing module.

#### Changed
- **Chess says when it can't draw** (not enough memory beside it) instead of showing an empty board.

### 0.8.9 (23 December) [Kernal 0.2.32]

#### Added
- **The hard drive image has every program:** TigerBASIC, Solitaire, Chess, Commander and TigerPAINT joined TigerWRITE and the accessories in Applications.

#### Fixed
- **Leaving for BASIC** (options > BASIC) no longer freezes a Color Computer 2 with a MOOH, and the Kernal's own way back to BASIC works on every machine.
- **The Trash on a MOOH:** no more error 3 after a few uses, and clicking the Trash's own drive leaves the Trash.

### 0.8.8 (23 December)

#### Added
- **Default programs.** Double-clicking a file that isn't a program or a GEOS document opens it in its default program, chosen by its name's extension: .SNG in Music, .TXT, .ASC, .DOC and .MD in TigerWRITE, .SCR and .PIC in TigerPAINT, .DAF in the DAF Player, .Z3 and .Z5 in Zork (`docs/defaults.md`).

#### Changed
- **Music plays the song it was opened for,** with no file box.

### 0.8.7 (23 December)

#### Changed
- **The 360K set is split into a System disk and an Applications disk.** The System disk keeps only what TIGER needs to run. Every program and desk accessory (Calculator, Notepad, Minesweeper, Say & Play, Music, Fonts, Tora, TigerSHELL) is on the Applications disk, with the sample song. Open the Applications disk's window and its accessories fill the TIGER menu.

#### Fixed
- **Partitions is in the hard drive's Applications folder** again, beside Disk Utilities.
- **TigerSHELL is on the 360K Applications disk,** where 0.8.6 said it was.

### 0.8.6 (23 December)

#### Added
- **TigerSHELL 0.1,** a command shell in a window: dir, cd (folders, drives such as FD1:, paths), type, copy, rename, delete, makedir, run, devices, date, echo, cls, ver, exit, MODE for 32, 40 or 64 columns, with history and TAB to complete names. On the 360K set it's on the Applications disk.
- **The Console,** the text window TigerSHELL runs in, for any program to use (`include/conlib.inc`).

#### Changed
- **TigerPaint and TigerWRITE draw through the Display Manager** in place of writing the screen themselves.
- **The Math Library has a 6309 version** that multiplies and divides two to three times faster. It comes onto the disks once TIGER picks it by itself on a 6309.

### 0.8.5 (23 December) [Kernal 0.2.31]

#### Added
- **The Math Library,** for any program: real numbers (add, subtract, multiply, divide, compare, square root, logarithms, powers, sines and the rest), to and from text and whole numbers, and polynomials. Programs call it with `MA` (`include/mathlib.inc`); it loads on the first call and works on every machine. Later versions will use a 6309's multiply and divide, and a maths co-processor if there is one.
- **TIGER measures the CPU's speed at start-up.**

#### Changed
- **Faster linear memory for programs:** words read and written in about half the time, and a quicker way to read single bytes in a loop.
- **No test program can reach a release image:** `make release` checks every image it ships.

### 0.8.4 (23 December)

#### Changed
- **TigerBASIC's new core runs whole programs** (statements, loops, blocks, SELECT CASE, DATA, INPUT and more), through hooks so it can sit on the Console. It isn't on the disks yet: the TigerBASIC you start is still the first interpreter.
- **The SDK's headers no longer name two system-only variables,** and the six GEOS 128 calls TIGER won't have are off its list of calls.

### 0.8.3 (23 December)

#### Changed
- **The SDK gives programs `tigerpub.inc`** in place of the whole memory map: the screen's size, what the machine can do, the document to open, the disk buffers and the user's clock settings. Anything not in it may move between versions. The kit also has a README.TXT at its top and a list of what trips people up.

### 0.8.2 (23 December) [Kernal 0.2.30]

#### Added
- **TIGER knows a 6309 processor.** It's detected at start-up, and programs can test for it (`PC_CPU_6309` in `platCaps`).
- **Linear memory, first step, for programs:** a program can name any byte of up to 512K of virtual memory by one position and get an ordinary pointer to it (`apps/linmem.asm`, described in `docs/linear-memory.md`). It runs on every machine, using the virtual memory TIGER already has.

#### Changed
- **The main loop is quicker when nothing is waiting on a timer.** It used to check every timer slot each time round, which took about a quarter of an idle machine's time.

### 0.8.1 (22 December)

#### Changed
- **TIGER's version is numbered as the Kernal's: MAJOR.MINOR.REVISION.** 0.800 is 0.8.0; each change now adds 1 to the last number (0.8.1, 0.8.2, ...), so the numbers never run out. The middle number marks the milestones: 0.9.0 when HyFS is the default on hard drives, 0.95.0 with full Color Computer 3 support, and 1.0.0, TIGER 1.0. Each series' releases are in a folder of their own in the repository, such as `releases/0.8/0.8.1/`.

### 0.800 (22 December) [Kernal 0.2.29]

#### Fixed
- **Writing to a HyFS hard drive on a stock 64K Color Computer 2 hung after making a folder, and could empty the whole volume.** TIGER unloaded File Tools while one of its own calls was still running. A HyFS volume written on a 64K machine with 0.793 to 0.799 may be damaged: check it with `tools/hyfs.py check`, or make it again.

### 0.799 (22 December)

#### Added
- **The TIGER SDK,** for writing TIGER programs on a PC: the headers, a module builder, a tool that puts a program on a TIGER floppy or hard drive image, three examples to start from and a guide. It comes with each release as `tiger-0NNN-sdk.zip`. Programs made with it can have any licence.

#### Changed
- **Programs can test what the machine can do** (an MMU, the GIME's modes, a palette and more) with the names in memmap.inc, without the hardware header.

### 0.798 (22 December) [Kernal 0.2.28]

#### Fixed
- **Full-screen modes on a MOOH and a Color Computer 3:** the Display Manager now loads above the memory window it maps the screen through, so it no longer maps over its own code. On a MOOH the CG3 mode's bottom third showed the old screen; it's drawn right now.

### 0.797 (22 December)

#### Fixed
- **Floppy Format's last bytes were overwritten by its own checksum,** which broke the end of the Dragon's track-writing path. The build now warns about any module made that way.

### 0.796 (22 December)

#### Added
- **Chess:** a full application, against the computer (three levels) or for two players, on a 2D board or a 3D one, with promotion, taking back a move, check, checkmate and stalemate.

#### Changed
- **TIGER's built-in theme is the TIGER Look Book's** (the title at the left); the old one stays as "Classic". Every deskTop, Settings and Disk Utilities icon is now drawn in the Look Book's style.

#### Fixed
- **The File Selector shows its list on a 64K Color Computer 2 again** (since 0.789 it said "Not enough memory for the list").

### 0.795 (22 December)

#### Added
- **HyFS writes files in many pieces:** a file whose space is spread over more than two runs of the disk (up to 41) is now written, with an extent block; before, such writes were refused. Large files and the 24-bit memory's backing files need this.

### 0.794 (22 December)

#### Changed
- **New icons from the TIGER Look Book** on the deskTop: documents, TigerWRITE, Calculator, Notepad, folders, Printer, Trash and the drives.
- **The Color Computer 3's 640 x 225 and 320 x 225 desks can show a full-size screen** (not yet offered in Settings: it comes when TIGER draws at those sizes).

### 0.793 (22 December) [Kernal 0.2.27]

#### Changed
- **The Display Manager is one module:** TigerDraw (how boxes, menus and windows are drawn) and the Display manager's calls for programs (drawing pictures, reading them back, scrolling, filling, full-screen modes, palettes and the vertical blank) now live together, as the design intends. The I/O Library is 1.7K smaller.
- **Full-screen modes are no longer refused on a MOOH or a Color Computer 3.**

### 0.792 (22 December)

#### Added
- **User accounts,** on a system that starts from a hard drive, an SD card or DriveWire:
  - At the first start, TIGER asks for your name and makes your account, an admin, with a home folder (USER/your name, with Documents, Pictures and Downloads).
  - With one account TIGER starts straight to the deskTop; with two or more, a sign-in box lists them.
  - **Settings > Users** (the User Manager) adds accounts, makes an account an admin or a standard user, and deletes accounts. At least one admin always stays, and the signed-in account can't be deleted. A deleted account's home folder is kept.
  - Passwords come later.

### 0.791 (22 December)

#### Changed
- **The Color Computer 3's colour and wide desks take less of the processor:** their background refresh only converts rows that changed.

### 0.790 (22 December) [Kernal 0.2.26]

#### Added
- **Two sharper desks on the Color Computer 3:** Settings > Display > Screen offers 640 x 225 and 320 x 225, shown in the GIME's own modes.
- **A Color Computer 3 with a 6309** copies screen rows several times faster, and Scheduler 3 keeps the 6309's extra register across task switches.
- **TIGER records which machine it runs on and what it can do** (memory mapping, GIME video, fast clock and so on), so programs and drivers can ask for a feature rather than a machine.

#### Changed
- **Background tasks on a Color Computer 3 no longer slow the deskTop to half speed.** Scheduler 3 shares one time budget between its tasks and switches a task out as soon as a system call it was in returns.
- **TigerPaint, TigerBASIC and Zork update at once on the colour desks.**

### 0.789 (22 December) [Kernal 0.2.25]

#### Added
- **A four-colour desk on the Color Computer 3.** Settings > Display > Screen offers **Colour** on a Color Computer 3: the deskTop is shown in black, blue, orange and white, as artifact colours look on a Color Computer 2.

#### Changed
- **Scroll bars are drawn plainly when memory is short,** instead of not at all.

### 0.788 (22 December) [Kernal 0.2.24]

#### Added
- **Files and folders can be written on HyFS volumes,** on a 64K Color Computer 2 too: new folders, new files and records. TIGER loads the HyFS writer only while a file is being written.
- **The Color Computer 3 gets its own scheduler** (Scheduler 3, on the GIME's timer), picked by TIGER at start-up.

#### Fixed
- **The File Selector froze** on a 64K Color Computer 2 when memory was short (since 0.787). It now opens with its list and buttons.

### 0.787 (22 December)

#### Added
- **TigerWRITE can print** (File > Print, draft quality), on a 64K Color Computer 2 too. TigerWRITE is now version 0.050.

#### Changed
- **Scroll bars are 8 dots wide,** as in the Look Book, and drawn by the theme. Windows and lists gain 4 dots for their contents.

#### Fixed
- **Dialog boxes and windows were drawn without their white box and frame** (since 0.779). The Clock panel, the deskTop's windows and other boxes show properly again.

### 0.786 (22 December)

#### Added
- **Background music on the Color Computer 3.** A program can start a song and carry on while it plays (SN_BGPLAY), using the Color Computer 3's timer. With nothing playing, it costs nothing.
- **For programmers on the Color Computer 3:** parts of the screen can be saved and put back in packed form (DvSave, DvRestore).

#### Fixed
- **The printer chosen in Settings was never used:** at start-up TIGER always set the printer to None, so nothing was printed.
- The video drivers' last three bytes of data were overwritten when they were built.

### 0.785 (22 December, Kernal 0.2.23)

#### Changed
- **Printing needs much less memory.** The printing calls are in a small module of their own, the Print Library (about 7 pages), instead of the whole I/O Library (about 26). A program printing on a 64K Color Computer 2 now has room to do it.

#### Fixed
- A program's Print could fail with error 3 (not enough room), as TigerWRITE's did.

### 0.784 (22 December)

#### Added
- **For theme makers:** a theme can be up to 512 bytes and hold 16 shapes. New shapes: a horizontal scroll bar, a slider, a tab, a window's resize grip and a pop-up menu.

#### Changed
- Themes made for earlier versions still work.

### 0.783 (22 December)

#### Added
- **For theme makers:** themes carry shapes for push buttons, check boxes, radio buttons and vertical scroll bars, ready for the interface to draw them.

#### Fixed
- A theme's title bar drew its close box without the dash.
- TIGER builds with lwtools 4.24 as well as 4.25.

### 0.782 (22 December)

#### Added
- **HyFS volumes can be written to.** On a hard drive volume in TIGER's own format, folders can be made, files made, written, moved, renamed and deleted, as on any other disk. A new module, HyFS Write, is loaded only while a file operation runs. On a 64K Color Computer 2 it needs about 15 pages of free memory; with less, the operation reports the volume as write-protected.

### 0.781 (21 December)

#### Changed
- **HyFS volumes use 256-byte clusters,** so TIGER can soon write to them as well as read them. Volumes made with larger clusters can still be read.

### 0.780 (21 December, Kernal 0.2.22)

#### Changed
- **TIGER's own file system is renamed HyFS, the Hybrid File System** (it was RIBF). Its module is called "HyFS", and a volume is marked "HyFS" at its start. No released disk used the old mark.

#### Fixed
- **"Error 3" (not enough room) when opening a hard drive's window** on a 64K Color Computer 2, which then worked a little later. The box-drawing module, kept in memory after the first box, is now let go when a program or the deskTop needs its room.

### 0.779 (21 December)

#### Added
- **For programmers:** TigerDraw scripts take four values from the caller (P0 to P3), so one script can draw a button as wide as its label, a scroll bar's thumb in its place, or a check box on or off. New commands: TD_MEASURE (a label's width), TD_PARAM, TD_PADD and TD_IFP.

### 0.778 (20 December, Kernal 0.2.21)

#### Added
- **For video drivers:** the Kernal reports every row of the screen it changes, through a hook a video driver can take over. This prepares the four-colour desktop on the Color Computer 3.

#### Changed
- Some of the Kernal's messages moved to make room. You will notice nothing.

### 0.777 (20 December)

#### Changed
- **The video driver is split in two.** "Video" is loaded on every machine; "GIME Video" is loaded only when a program asks for one of the Color Computer 3's own screens, so a Color Computer 2 keeps that memory.
- **Video modes are named as the chips name them:** System Info shows "256 x 192, RG6" for the desktop's screen.
- The deskTop's About box describes TIGER as GEOS-inspired.

#### Added
- **For programmers:** TigerDraw gains lines, dots, shapes joined by lines, circles, triangles and placed text (TD_LINE, TD_PSET, TD_POLY, TD_CIRCLE, TD_TRI, TD_TEXT), for drawing the interface's controls.

### 0.775 (20 December, Kernal 0.2.20)

#### Added
- **RIBF volumes can be read.** A hard drive volume in RIBF (renamed HyFS in 0.780), TIGER's own file system, opens on the deskTop and in programs like any other: its folders, its files and their contents. The RIBF module is loaded only when a drive holds such a volume. Writing to an RIBF volume comes later; for now it answers "write protected".

### 0.774 (20 December, Kernal 0.2.19)

#### Changed
- **TigerDraw is a module of its own.** The box, menu and dialog drawing engine moved out of the Kernal and loads with the first box, which frees 818 bytes in the Kernal for what comes next. On a 64K Color Computer 2 the first menu after start-up may take a moment longer to open.

### 0.773 (20 December)

#### Changed
- **Settings:** the chosen category's highlight covers the whole row.
- **TigerPaint:** ENTER saves in the Save box, and pictures are written as record files.

#### Fixed
- **TigerPaint** on a 64K Color Computer 2: the Save, Open, About and Help boxes now show properly, and the picture is redrawn after them.
- **TigerPaint's** menu bar is cleared across the whole screen.

### 0.772 (20 December)

#### Changed
- **Settings > Drives is a list.** Up to four floppy drives, each with its tracks, sides and size, then every other drive by its device name, scrolling when there are more than fit. "Add a drive..." is at the end; a chosen drive's settings appear under the list, with Change kind and Remove for drives that are not floppies. The arrow keys move the choice.
- The note after changing drives speaks of device names, not drive letters.

### 0.771 (20 December)

#### Changed
- **The folder line leaves out the volume's name,** which is already the window's title: it reads HD0:/USER/PETE, and HD0:/ at the top.

### 0.770 (20 December)

#### Changed
- **The clock is an object of its own on the menu bar.** It sits at the bar's right end on any screen width and, when there is room, shows the date, the time and AM or PM, as GEOS does. A theme may leave it out.

### 0.769 (20 December)

#### Added
- **For programmers on the Color Computer 3:** the video driver draws, fills, scrolls and flips screens for the Display manager, sets the palette, and offers two screens for smooth animation. The RG6 screen can be shown full screen in its artifact colours on the GIME, and a composite monitor gets the right colours.

#### Changed
- **Solitaire** draws only through the Display manager.

#### Fixed
- **Display manager:** a picture partly past the screen's left or top edge now draws its visible part. Before, it drew nothing.

### 0.768 (20 December)

#### Added
- **Full-screen graphics for programs,** through the Display manager: a program asks for a mode, draws in it, and returns to the desktop. The modes on offer are listed, with waiting for the frame and setting colours. Full screen works on a stock Color Computer 2 for now.

### 0.767 (19 December)

#### Added
- **The Display manager's drawing calls for programs:** copy a picture to the screen (plain, black only or through a mask, at any position, cut at the edges), read part of the screen back, scroll an area and fill it with a pattern. Programs no longer need to touch screen memory.

### 0.766 (19 December)

#### Added
- **The Color Computer 3's graphics modes** are available to programs as full-screen modes: from 128 to 640 dots across in 2 colours, up to 640 in 4, up to 320 in 16, at 192, 200 or 225 lines. The desktop itself is unchanged.

#### Changed
- **Solitaire** has a new full-resolution black-and-white deck with drawn court cards, fans the top three cards in Draw 3, closes up tall columns to fit, and bounces the cards across the screen when you win.

#### Fixed
- **Solitaire:** a column drew part of the screen in place of the card.

### 0.765 (19 December)

#### Added
- **Hi-res mouse interfaces:** Settings > Joystick offers the CoCo Max 3 hi-res adapter (right or left port) and Colorware's CoCo Max Hi-Res Input Module. A choice with more than six options is shown in two columns.

### 0.764 (19 December)

#### Changed
- **The deskTop lays out its desk from the screen's size:** the drives, the Trash, the Printer, the clock and the menu bar are placed for the screen in use. The 256 x 192 screen looks as before.

### 0.763 (19 December)

#### Added
- **RGB or composite on the Color Computer 3.** The start-up asks once which kind of monitor you have, in place of the red or blue box (which stays on the Color Computer 1 and 2). The answer is remembered, and Settings > Display has a Monitor choice to change it.

#### Changed
- **The Task Manager** is kept in the System folder with the other system programs and has its own icon. It is listed with the accessories in the TIGER menu.

### 0.762 (19 December)

#### Added
- **The any-hard-drive launch disk on 40-track disks:** LNCHHD40.DSK (180K, one side) and LNCHHD36.DSK (360K, two sides) beside the 156K LNCHHD.DSK.

### 0.761 (19 December)

#### Added
- **One launch disk for any hard drive (LNCHHD.DSK).** HD0: is the first hard drive that answers at start-up: an emulator's virtual hard disk, IDE, the MOOH's SD card, the CoCo SDC, the Becker port, or else DriveWire on the serial port. Settings > Drives has a matching "Hard drive (auto)" kind.

### 0.760 (19 December)

#### Added
- **A 360K Extras disk** (EXTRA360.DSK): the eight wallpapers and six fonts the 360K OS disk has no room for. Copy one into the OS disk's System folder to use it.

#### Changed
- The 360K OS disk carries no wallpapers now, which gives the system room. The 720K and hard drive disks keep them all.

### 0.759 (19 December)

#### Changed
- **Settings is one control panel.** A category's page opens inside the Settings window, and closing it with OK or Cancel returns to the list on that category. Close (or BREAK) leaves Settings. The summaries are reworded to fit.

### 0.758 (19 December)

#### Added
- **Tandy's printers:** the DMP 100 to 430 and the LP VII and VIII, in graphics mode, are a fourth choice in Settings > Printer.

#### Changed
- The 360K OS disk leaves out the parrot wallpapers, for room.

#### Fixed
- **Printing:** text sent after graphics was lost when the printer left graphics mode.

### 0.757 (19 December)

#### Added
- **Printing.** *Settings > Printer*, or a click on the Printer on the desk, sets the printer on the serial port: None, Text only, or Epson ESC/P and compatibles; its speed (600 to 9600 baud); its busy line (wait or none); and its line ends (CR or CR+LF). When you choose OK with a printer set, TIGER offers a test page. The "None" printer takes everything and sends nothing, so programs can be tried without a printer.
- **For programmers:** six I/O Library calls print text and graphics: PR\_OPEN, PR\_TEXT, PR\_GFX, PR\_PAGE, PR\_CLOSE and PR\_DIMS.

#### Changed
- **A redesigned Settings window.** One window lists the categories at the left (Display, Keyboard, Joystick, Sound, Printer, Clock, Drives, Memory, Multi-Pak if present, and System Info), with the chosen one's name and a short summary at the right. UP and DOWN choose, ENTER (or a second click) opens, BREAK closes.
- **The Task Manager is in the TIGER menu** as well as on SHIFT+CLEAR+BREAK. Its Devices page lists the printer (SP0:).

### 0.756 (19 December)

#### Added
- **Partitions can be changed.** The Partitions tool has a row of buttons: New, Delete, Name, Type, Undo, Apply and Close (keys N, D, R, T, U, A). New, on free space, asks for a name, then a size in K. Type steps through TIGER, NitrOS-9, RS-DOS and Swap. Nothing is written until you choose Apply; Undo takes back the last four changes. A partition that a drive is using cannot be deleted or retyped, only renamed.

#### Changed
- In dialog boxes, the arrow keys reach a program's own icons too, and ENTER runs the one with the focus. Disk Utilities can be used from the keyboard.

#### Fixed
- Reading the partition table could leave it in the disk cache in place of the volume's first sector.

### 0.755 (19 December, Kernal 0.2.18)

#### Added
- **Dialog boxes from the keyboard.** RIGHT, DOWN or TAB move the dotted focus to the next button, LEFT or UP to the one before. ENTER presses the button with the focus.
- **The deskTop from the keyboard.** With a window open, the arrows move the selection and ENTER opens the selected file or folder. With no window open, ENTER opens the selected disk.

#### Changed
- CLEAR+1 also opens the menu bar, as CLEAR and CLEAR+0 already did.
- LEFT and RIGHT no longer turn the deskTop's pages; the keys 1 to 9 still do.

### 0.754 (19 December)

#### Changed
- The TIGER Info box spells out TIGER's full name: "TRS-80 Interactive Graphical Environment and Research Operating System", "GEOS 2.0 API Compatible System".

### 0.753 (15 December)

#### Added
- **Mouse mode for the pointer.** *Settings > Joystick* offers "Right mouse" and "Left mouse": the stick's position is the pointer's position, for devices that report a position, such as Tandy's Color Mouse. It takes effect from the next start-up.

#### Fixed
- **Start-up from a launch disk to a hard drive** skipped the Start-up module, so there was no theme, no pointer reader and no device names. It is now found on every launch disk.

### 0.752 (15 December, Kernal 0.2.17)

#### Fixed
- Text in the outline and italic styles was not spaced correctly and could crash.
- A crash during start-up from a hard disk on a 64K machine when memory was short.
- A virtual hard disk launch disk now reaches the deskTop on emulated systems where it stopped before.

### 0.751 (15 December, Kernal 0.2.16)

#### Fixed
- **Floppy controllers that show no index pulses** were taken for an empty drive, so TIGER could not read its system disk and the start-up box had no text. The floppy driver now asks the controller for a track ID instead.

### 0.750 (15 December)

#### Added
- **Partitions, the first stage.** A new tool, Partitions, in System and in Disk Utilities, shows a disk's partitions as a bar to scale and a list of each one's name, type, size and the drive using it.

#### Changed
- The 360K system disk's swap file is 24K, down from 32K, to make room.

### 0.749 (15 December, Kernal 0.2.15)

#### Changed
- If the File Manager cannot be read for a listing, the deskTop shows an error message instead of an empty window.

#### Fixed
- **Folder windows** on a 64K Color Computer 2 with a hard-disk or RAM0 driver loaded opened showing "0 files".

### 0.748 (15 December)

#### Added
- **Partition tables.** A disk's first sector can carry up to seven partitions, each with a type (TIGER, NitrOS-9, RS-DOS or swap), a start and size, a name and an ID. At start-up TIGER gives each drive a partition. A disk with no table works as before.

### 0.747 (15 December, Kernal 0.2.14)

#### Changed
- **For driver writers:** disk drivers receive 24-bit sector numbers and a drive's starting sector, so a drive can begin part-way into a disk. A volume is still 16MB at most.

### 0.746 (15 December, Kernal 0.2.13)

#### Added
- **RAM0, a RAM disk on the CoCoPSG.** Its 512K works as a drive named RAM0:, chosen in *Settings > Drives*. TIGER sets it up at start-up with a 256K swap file. It keeps its contents over a reset but not over power-off.

#### Changed
- **RAM0 is the swap drive,** ahead of any hard drive, because it is the fastest.

### 0.745 (14 December, Kernal 0.2.12)

#### Added
- **Errors are explained.** A failed disk or file action shows a message in plain words, then what it concerns, then the error's number and name. For example: "The drive does not answer, or there is no disk in it. FD1: Error 13 (DEV\_NOT\_FOUND)".
- **For programmers:** ErrorBox and ErrorText show an error or return its message. Every error is listed in the manual's Appendix B.

### 0.744 (14 December, Kernal 0.2.11)

#### Changed
- **TIGER is open source.** The source is under the GNU General Public License, version 2 or later, with an exception that lets a program running on TIGER use any licence. The libraries are under the Lesser General Public License with a linking exception.
- **TIGER's own fonts and patterns.** TIGER carries its own fonts (TIGER 8 and TIGER 9) and fill patterns. The plain patterns keep the numbers GEOS programs expect.

### 0.743 (14 December, Kernal 0.2.10)

#### Changed
- **System Info's memory page names swap files by device,** such as "HD0: 1024K", where it said "C:".
- Room freed in the Kernal by moving the swap-file scan into File Tools.

### 0.742 (14 December, Kernal 0.2.9)

#### Changed
- **The deskTop is smaller:** building the apps and accessories menus moved into the File Manager.

#### Fixed
- **The File Selector** had no room on a 64K Color Computer 2.
- **The File Selector did not come back after an accessory** on a 64K machine.

### 0.741

#### Added
- A Look Book theme, with window titles at the left (not on the disks yet).

#### Fixed
- The status line was not cleared after Put back in the Trash.

### 0.740 (13 December)

#### Changed
- **Devices by name everywhere.** The deskTop's window title is the volume's name and its path line reads like FD0:/Volume/Folder. The File Selector, messages, the apps menu, Format, Disk Utilities, Disk Copy, File Copy, Swap Files, System Info and Settings do the same.
- **The File Selector on a MOOH or Color Computer 3** lives in memory block C; its list holds 40 names, where it held 64.
- The Task Manager knows the virtual hard disk.

#### Fixed
- *file > open* with nothing selected did nothing.

### 0.739 (13 December)

#### Added
- **Two hard disks** from an emulator work, as hard disks 0 and 1.
- System Info names the "virtual hard disk".

#### Fixed
- **TIGER did not start from the virtual hard disk:** the drive was not counted as a hard disk, so TIGER asked for the system disk.

### 0.738 (13 December)

#### Added
- **A Virtual HD driver** for the hard disk that emulators give a Color Computer. Boot LNCHVHD.DSK from floppy drive 0 with TIGERHD.VHD attached as the hard disk.

### 0.737 (13 December)

#### Changed
- The Trash's rarely used parts load only when used, giving the deskTop more room.

#### Fixed
- **The Trash did not open** on a disk whose Trash folder had not been looked at yet.

### 0.736 (13 December)

#### Changed
- The Scheduler loads only when a program first starts a task.

#### Fixed
- **Windows on a 64K Color Computer 2** had lost their frame, title bar and path line, and the menu bar its clock (since 0.733).
- **The WD1770 and WD1772 floppy controllers** were not recognised.

### 0.735 (13 December)

#### Changed
- A little room freed in the Kernal. You will notice nothing.

### 0.734 (13 December)

#### Changed
- The Scheduler is smaller.

#### Fixed
- **A Color Computer 3 did not start from an IDE hard drive** (since 0.733).
- **The Task Manager's Devices page** showed blank or garbled volume names on a MOOH or Color Computer 3.

### 0.733 (13 December)

#### Added
- **Background tasks.** A Scheduler module runs tasks beside the program, and a new call, Sched, starts, lists and ends them.
- **The Task Manager** lists background tasks as Running or Asleep.

### 0.732 (13 December)

#### Added
- New device icons for mouse, keyboard, joystick, serial, clock, screen and network.

#### Changed
- **Title alignment is part of the theme:** centred, or at the left after the close box. A long title is cut at a whole word.

### 0.731 (13 December)

#### Changed
- **Title bar text** is centred between set margins and never runs into the stripes, which are white on every screen.
- **On the Color Computer 2 the interface stays black and white.** Artifact colour is for programs' own content.

### 0.730 (12 December)

#### Changed
- **Themes know what screen they draw on:** black and white, or artifact colour on an NTSC television, where the title bar's stripes can be orange.
- **The Kernal's version number has three parts** (0.2.0). The old 0.001 to 0.999 series is renamed 0.1.1 to 0.1.999.

### 0.729 (Kernal 0.1.999)

#### Added
- **A CPU graph** in the Task Manager shows whether the processor is idle, working for TIGER or working for a program.
- **More device names:** KBD0:, MS0:, JOY0:, JOY1:, SND0:, CLK0: and SCR0:.

#### Changed
- **SHIFT+CLEAR+BREAK** has three jobs: once opens the Task Manager, twice returns to the deskTop, seven times within two seconds restarts TIGER.
- **The Task Manager is in the TIGER menu,** after Settings.
- **Smoother graphs** that sweep across the screen, far quicker on a Color Computer 2.

### 0.728 (Kernal 0.1.998)

#### Changed
- **Dimmed menu items are easier to read:** one dot in four is lit instead of a checkerboard.

#### Added
- New default icons for the deskTop to use later.

### 0.727

#### Added
- **The Task Manager shows TIGER's managers:** Memory, I/O, UI and Sound, with their parts.

#### Changed
- **Devices are named, not lettered:** FD0:, FD1: and so on, with the disk's name beside each.

### 0.726

#### Changed
- **The I/O Manager** loads as a module at start-up, freeing room in the Kernal and the floppy driver.
- The key is called SHIFT+CLEAR+BREAK on screen and in documents.

### 0.725

#### Added
- **The Task Manager, first version,** with four pages: Tasks, Performance (live memory and swap graphs), Devices and Modules.

### 0.724 (Kernal 0.1.997)

#### Changed
- One Floppy Format module serves both the Color Computer and the Dragon.

### 0.723

#### Added
- **A 360K disk pair,** OS360.DSK and APPS360.DSK (40 tracks, two sides).

#### Changed
- **156K disks are retired** except for TIGER's own tests.
- The Dragon's floppy driver is named Dragon Floppy.

### 0.722

#### Added
- **A device table:** TIGER lists its drives at every start and gives each a short name: FD0, FD1, HD0, SD0 or DW0.
- **For programmers:** three calls list, describe and find devices.

#### Changed
- The 156K disk no longer carries the Becker driver, to make room.

#### Fixed
- Formatting on a Dragon loaded the Color Computer's module.

### 0.721

#### Changed
- Formatting is a separate module (Floppy Format), freeing space in the boot driver.

### 0.720

#### Fixed
- **A program started from drive B's window** came back to drive A's window when it quit. TIGER now returns to the same drive, window and folder.

#### Known issue
- In an emulator, about 4% of floppy reads fail once and succeed on retry. The data is right, but reads are a little slower.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
