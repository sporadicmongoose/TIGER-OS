---
title: "TIGER"
subtitle: "An introduction to the TRS-80 Interactive Graphical Environment and Research Operating System"
date: "TIGER Level I 0.621 · Kernal 0.965 · November 2026"
---

# What TIGER is

TIGER is a graphical operating system for the Tandy Color Computer 2. It gives the CoCo a desktop you work with by pointer: windows, icons, pull-down menus, dialog boxes and desk accessories, all on a stock 64K machine with floppy drives.

TIGER follows GEOS 2.0, the graphical system of the Commodore 64 and Apple II. Its programming interface is GEOS's, rewritten for the 6809 rather than ported, so GEOS programmers will find the calls they know. Its documents are compatible with GEOS's. Its second inspiration is OS-9: TIGER's disks use the OS-9 file system, and its memory management borrows OS-9's ideas of modules loaded when needed and memory handled in 8K blocks.

![The TIGER Info box: "TRS-80 Interactive Graphical Environment Reimagined, GEOS 2.0 API Compatible System".](img/tigerinfo.png){width=11cm}

# What you need

- **A Color Computer 2 with 64K**, NTSC or PAL (TIGER measures the frame rate when it starts). Both the Motorola 6809 and the Hitachi 6309 work. CoCo 3 support is in progress, and a Dragon 64 version is planned.
- **A floppy drive**: 35, 40 or 80 tracks, single or double sided.
- **A joystick**, or the keyboard: TIGER has a keyboard mouse (see *Keyboard controls*).
- **Optional:**
  - a MOOH memory cartridge (512K) for extended memory;
  - an IDE hard drive, or a CoCo SDC (its SD card's images as floppies and as a hard drive);
  - DriveWire or the Becker port, which is how FujiNet connects.

## The disks

TIGER comes as tiger-0NNN-hdd.zip: a hard drive image and a launch floppy for each way of reaching it.

| Disk | For |
|---|---|
| tiger-0NNN-15mb-harddrive.vhd | The hard drive: one image for IDE, FujiNet/DriveWire and the Becker port |
| tiger-0NNN-156k-launch-ide.dsk | Starts TIGER from an IDE hard drive |
| tiger-0NNN-156k-launch-fujinet-drivewire.dsk | Starts TIGER from FujiNet or DriveWire |
| tiger-0NNN-156k-launch-becker.dsk | Starts TIGER over the Becker port |
| tiger-0NNN-156k-launch-cocosdc.dsk | Starts TIGER on a CoCo SDC (the image in its drive 1) |
| tiger-0NNN-2mb-harddrive-xroar-cocosdc-test.dsk | A small CoCo SDC hard drive for testing in XRoar |
| tiger-0NNN-156k-launch-mooh-sd.dsk | Starts TIGER from a MOOH's own SD card |
| tiger-0NNN-30mb-mooh-sd-card.img | The MOOH's SD card: write it to a microSD card with a raw-image writer |

# Starting TIGER

Every launch disk starts three ways:

**Disk BASIC 1.1** (the usual CoCo 2 cartridge, and every CoCo 3): put the launch disk in drive 0 and type `DOS`.

**Disk BASIC 1.0**, which has no `DOS` command: type `RUN"TIGER"` (or `LOADM"BOOT":EXEC`). The launch disk is also an RS-DOS disk with TIGER.BAS and BOOT.BIN on it; BOOT.BIN reads the disk's start-up track and runs it, just as `DOS` does. (The disk shows as full to BASIC, so nothing can be saved over TIGER's files.)

**A Dragon 64** (DragonDOS): type `BOOT`. TIGER on the Dragon is preliminary. It starts from a launch disk and runs from a hard drive, as on a CoCo: an IDE interface or a CoCo SDC beside the DragonDOS controller in a Multi-Pak (IDE or CoCo SDC launch disk), or DriveWire through the Dragon DriveWire adapter on the printer port (FujiNet/DriveWire launch disk). The Dragon's keyboard works as its keys are marked. Its printer and serial port are still to come, and its screen is black and white (the Dragon is PAL: no artifact colours).

**From a hard drive or a CoCo SDC:** start the matching launch floppy (IDE, FujiNet/DriveWire, Becker or CoCo SDC) with `DOS`. TIGER then runs from the hard drive, drive C. The same 15MB image serves all of them; on the CoCo SDC put the launch disk in its drive 0 and the image in its drive 1.

The Clock panel appears first, starting from the last time you set. Press OK and the deskTop opens.

![The Clock panel at start-up: time, date, and how they are shown.](img/clock.png){width=10cm}

# The deskTop

The deskTop is TIGER's file manager and home screen. A window shows the files and folders of a disk. The icons down the right are the drives, with the waste basket (the Trash) below them. The printer icon sits at the lower left. The menu bar runs across the top, with the date and time at the right.

![The top folder of the 720K disk: System, Storage, Applications and USER.](img/desktop.png){width=12cm}

## The menus

| Menu | What it holds |
|---|---|
| TIGER (the logo at the left) | TIGER info, deskTop info, Settings, System Info, and the desk accessories |
| apps | The applications and accessories on the disk |
| file | Open, duplicate, rename, delete, info, print |
| folder | Create a folder, go to the disk's top folder, go up a folder |
| view | Show files by icon, size, type, date or name, or show only the applications or the accessories |
| disk | Open, close, eject, and Disk Utilities (rename, copy, verify, format) |
| options | deskTop options |

![The TIGER menu, with the desk accessories below the line.](img/geosmenu.png){width=10cm}

![The file and disk menus. The symbol before each letter is the CLEAR key: CLEAR+Z opens a file, CLEAR+D opens Disk Utilities.](img/filemenu.png){width=10cm}

![](img/diskmenu.png){width=10cm}

## Working with files

- **Open** a folder, or start a program, by double-clicking it.
- **Copy** a file or a folder by dragging it onto another drive's icon. It goes into that drive's top folder. If a file with that name is already there, TIGER asks before replacing it.
- **Folders** can hold folders. The bar under a window's title shows the path, such as /USER. *folder > up* goes up a level and *folder > top* goes to the top.
- **Delete** moves a file to the Trash. Every disk has its own hidden Trash. The waste basket looks full when it holds something. Click it to open the Trash window, which can put files back where they came from, delete them for good, or empty the Trash.
- **Eject** (*disk > eject*) closes the disk's window and stops the drive so the disk can come out. TIGER refuses while memory is kept in that disk's swap file.

## Drives

TIGER names drives A to D, as Disk BASIC numbers them 0 to 3. Each drive can be a floppy, a hard drive, or a DriveWire or Becker disk (*Settings > Drives*).

With a hard drive, TIGER runs from it. A small launch floppy starts the machine, then everything else comes from the hard drive. The hard drive shows as drive C, here alongside two floppy drives.

![Running from the hard drive: drive C, 14MB free.](img/harddrive.png){width=12cm}

# Applications and desk accessories

Desk accessories open over whatever you are doing and close with BREAK or their close box. Applications take the screen and return to the deskTop when they quit.

| Program | What it does |
|---|---|
| Notepad | Up to 64 pages of notes (32 on the 360K disk, 16 on the 156K disks), kept on disk |
| Calculator | A calculator with square, square root, percent and reciprocal |
| Clock / Clock Info | Set the time and date; an analogue clock |
| Fonts | See every font on the disk, in each of its sizes |
| Tora | A cat that chases the pointer |
| System Info | The machine, its memory, drives and cartridges |
| Settings | Drives, swap files, the clock, display, joystick and keyboard mouse |
| Disk Copy | Copies a whole disk, with one drive or two |
| File Copy | Copies files and folders between drives |
| Disk Utilities | Rename, copy, verify and format a disk, from the disk menu |
| File Info | A file's details |

![Notepad: turn pages with the scroll bar or the arrow keys.](img/notepad.png){width=11cm}

![The Calculator.](img/calculator.png){width=11cm}

![Fonts: California at 10, 12 and 14 point.](img/fonts.png){width=11cm}

![Tora runs to the pointer. Leave the pointer still and the cat sits, washes, yawns and falls asleep. A click or any key sends it away.](img/tora.png){width=9cm}

![](img/tora-asleep.png){width=9cm}

![Settings: each icon opens a panel.](img/settings.png){width=11cm}

TigerWRITE, a word processor that reads and writes geoWrite documents, is in development.

# The file system

TIGER's disks use OS-9's RBF file system, so an OS-9 system can read them. On top of it TIGER keeps everything a GEOS file has:

- **A header** with the file's icon, its type (application, desk accessory, document, font and so on), its creator, and a description.
- **Sequential or VLIR files.** VLIR is GEOS's record-based format, used for fonts, documents and programs in overlays.
- **Folders within folders**, which GEOS on the C64 never had.

The system disks are laid out like this:

| Folder | Holds |
|---|---|
| System | TIGER itself: the deskTop, the system accessories, TIGER Prefs and the System Font |
| System/Libraries | Shared code loaded when needed: the UI Library, Toolkit, Sprites, Panels |
| System/Drivers | Drivers for drives and devices: Drivers, IDE, DriveWire, Becker |
| System/Fonts | Document fonts |
| Applications | Programs |
| USER | Your documents |
| Storage | Anything else |

TIGER finds programs, libraries, drivers and fonts along a search path (System, then its Libraries, Drivers and Fonts), so a program can be anywhere along it.

**Settings** are kept in TIGER Prefs on the boot disk: the drives, the clock format and the input device, among others.

**The system font is a file.** TIGER reads it from System when it starts, so a new font needs no new TIGER.

# Memory

## The 64K map

A stock CoCo 2 has 64K of memory, and the 6809 sees all of it at once. TIGER divides it like this:

| Addresses | Holds |
|---|---|
| $0000-$03FF | The 6809's working area, the stack and the interrupt vectors |
| $0400-$1BFF | The screen: 256 × 192 pixels, black and white (PMODE 4) |
| $1C00-$27FF | The save-under area (3K): what a dialog or menu covers, put back when it closes |
| $2800-$7CFF | The workspace (21K, 85 pages of 256 bytes): programs, libraries and their data |
| $7D00-$7FFF | The system font |
| $8000-$97FF | TIGER's buffers and tables, the disk cache and the memory manager |
| $9800-$FEFF | The Kernal: TIGER's core |
| $FF00-$FFFF | The CoCo's hardware |

![System Info's memory page, on a CoCo 2 with a MOOH: 64K of RAM, 13K of the 21K workspace free with the deskTop and System Info open, and the cartridge's extended memory.](img/sysinfo-memory.png){width=11cm}

## Programs share the workspace

21K is not much, so TIGER loads things only while they are needed, OS-9 fashion:

- **Modules.** Libraries and drivers (the UI Library, File Tools, the Toolkit, drive drivers) load when a program first calls them and leave when the room is needed.
- **The deskTop steps aside.** It is 15K. When a program needs the room, the deskTop leaves, and it comes back when the program ends.
- **Programs read data as they need it.** Tora reads its animation frames from its own file. Fonts reads one font record at a time. Notepad keeps one page in memory and the rest on disk.

## Extended memory and swap files

When there is more memory than 64K, TIGER uses it:

- **A MOOH cartridge**, or a CoCo 3's own memory, gives TIGER more memory:
  - a disk cache, so recently read sectors come back from memory instead of the drive;
  - virtual memory for programs.
- **Swap files** give virtual memory without extra hardware. A swap file is a file on a floppy or on the hard drive (.swap at the disk's top), set up in *Settings > Swap Files*. On a hard drive it is almost as quick as memory.
- **Virtual memory** works in 8K pages, like OS-9 Level II's memory blocks. A page lives in the MOOH, in a swap file, or, while a program works on it, in the workspace. Programs read and write it a byte or a block at a time. TIGER fills the MOOH first, then the swap files.
- **Base memory first.** Every program uses the 64K first and reaches for extended memory only when that runs out, so the same disk works on every machine. With a MOOH or a hard-drive swap file, Disk Copy reads a whole 720K disk in one pass, where a stock machine needs a pass for every 12K or so.

# Keyboard controls

The CLEAR key is TIGER's command key, like the Commodore key in GEOS 64 or the open-apple key on the Apple II. Menus show it as a small square before the letter.

## The keys

| Keys | Gives |
|---|---|
| CLEAR + a key | A shortcut (the menus show which) |
| SHIFT + CLEAR + a key | A second set of shortcuts |
| CLEAR + 1 to 8 | The function keys F1 to F8 (CLEAR + 9 and 0: F9 and F10) |
| BREAK | Stop; cancel |
| SHIFT + BREAK | ESC |
| SHIFT + LEFT / SHIFT + RIGHT | Delete / Tab |
| SHIFT + 0 | Caps lock |
| CLEAR + SHIFT + BREAK | Back to the deskTop from a program that has stopped answering |

## Dialog boxes

| Key | Answers |
|---|---|
| ENTER | OK, or Open |
| BREAK or ESC | Cancel, or No |
| Y, N, O, C, D | Yes, No, Open, Cancel, Disk |

ENTER never answers Yes. A Yes often means "throw away" or "erase", so it has to be typed or clicked.

## The deskTop

| CLEAR + | Does |
|---|---|
| Z, H, M, X, Q, P | file: open, duplicate, rename, delete, info, print |
| U, /, \\ | folder: create, top, up |
| G, S, T, Y, N | view: by icon, size, type, date, name |
| O, J, E, D | disk: open, close, eject, utilities |
| UP | The disk's top folder |

Without CLEAR, the keys A to D choose a drive, UP goes up a folder, LEFT and RIGHT turn a window's pages, and 1 to 9 go straight to a page.

## Every program

| Keys | Does |
|---|---|
| CLEAR + Q | Quit to the deskTop |
| CLEAR + X / C / T | Cut / copy / paste text |
| CLEAR + U | Undo |
| SHIFT + CLEAR + S | Save |
| SHIFT + CLEAR + C | Close the document |
| CLEAR + 1 (F1) | Help |
| ESC | Leave the current mode; cancel |

## Menus and the pointer from the keyboard

- **The menus.** CLEAR + 0 (F10) takes the menu bar. LEFT and RIGHT move along it, DOWN or ENTER opens a menu, and UP and DOWN move in it. ENTER chooses, and BREAK or ESC leaves.
- **The keyboard mouse.** CLEAR + @ turns it on and off. The arrow keys move the pointer, speeding up as you hold them, and SPACE is the button. 

# The look

TIGER draws in black and white on the CoCo's 256 × 192 screen, in the Classic GEOS style. *Settings > Display* chooses the look. A modernised look and colour themes for the CoCo 3 are planned.

# What is coming

- **Larger windows.** A small window keeps using the 3K save-under area. A larger one sends the deskTop to extended memory or the swap file and brings it back afterwards, or reloads it from disk on a stock machine.
- **TigerWRITE**, for geoWrite documents. It will use virtual memory for long documents and many fonts.
- **Printing**, with a printer driver.
- **The CoCo 3:** its 640-wide screen and colors, and TIGER/3, which runs programs in their own memory blocks, as OS-9 Level II does.
- **The Dragon 64.**
