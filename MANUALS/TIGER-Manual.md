# TIGER Manual

As of 30 December 2026, TIGER 0.8.82

This manual covers TIGER, the GEOS-inspired operating system for the Color Computer 2, with the Color Computer 3 and the Dragon 64 versions in development: what it is, how to use it, how to write programs for it, and every call in its API.

## How to use this manual

A new operating system can look like a lot to learn. This manual is built so you can start on the first page and be working in minutes, and come back later when you want the details.

It has four parts and a set of appendices. Each part has its own tab. The manual covers the operating system and the programs that come with it. Applications have their own documentation.

- **Part 1, Introduction,** says what TIGER is, what you need to run it, how to start it, and takes you through a first session.
- **Part 2, Using TIGER,** is the user's guide: the deskTop, your drives and files, the keyboard, the programs that come with TIGER, and what to do when something goes wrong.
- **Part 3, Programming TIGER,** explains how TIGER is built and walks you through writing programs for it. Each chapter opens with a worked example, then gives the facts to look up.
- **Part 4, API reference,** lists every call TIGER provides, each in the same fixed format.

| If you want to | Read |
| --- | --- |
| Run TIGER and use its programs | Parts 1 and 2 |
| Write a program for TIGER | Part 3, then Part 4 as you need it |
| Look up one call | Part 4 |
| Find a key, an error message or a word | The appendices |

### Conventions

- **Machines.** TIGER runs on the Color Computer 2. TIGER/3, the version for the Color Computer 3, is in development, and the Dragon 64 version is preliminary. Where a feature differs, the text says which.
- **Keys.** Key names are in capitals. A combination is written modifier first, joined with plus signs, as in SHIFT+CLEAR+BREAK.
- **Numbers.** A number with a dollar sign in front is hexadecimal, as in $FFF8. Any other number is decimal.
- **Names.** Devices end with a colon, as in FD0: or HD0:. Program and file names appear exactly as the screen shows them.
- **What you type.** Text to type, and code, is set in a fixed-width face.
- **Notes and warnings.** A note adds something worth knowing. A warning tells you about something that can lose data or stop a program from working.
- **Registers.** Part 3 and Part 4 name the 6809 registers as A, B, D, X, Y, U and CC.

## Contents

- 1 Introduction: welcome, what you need, starting TIGER, a sample session
- 2 Using TIGER: the deskTop, drives and files, the keyboard and pointer, the system programs, settings and the Task Manager, troubleshooting
- 3 Programming TIGER: architecture, memory maps, devices and volumes, programs and modules, writing a program, background tasks, drivers, building, licensing
- 4 API reference: how to read an entry, the Kernal, the Display Manager and Toolkit, the I/O Manager, the Memory Manager, the Sound Manager and Scheduler, GEOS compatibility, error codes
- Appendices: key combinations, error messages, file types, memory map tables, version history, glossary

## Licence

This manual is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/). The sample code in it is released under CC0, so you can copy it into your own programs.

TIGER's source is open source under the GNU General Public License, version 2 or later. Its libraries and headers use the Lesser General Public License with an exception for linking, so a program written for TIGER can carry any licence its author chooses, including a closed-source one. The chapter "Licensing and your programs" in Part 3 gives the exact terms.

The fonts that ship with TIGER keep their own licences.

# Part 1: Introduction

Part 1 explains what TIGER is, what you need to run it, how to start it and how a first session goes.

## Welcome to TIGER

TIGER (TIGER-OS) stands for TRS-80 Interactive Graphical Environment and Research Operating System. It is a graphical operating system for the Tandy Color Computer. It gives the machine a desktop you work with by pointer: windows, icons, pull-down menus, dialog boxes and desk accessories. It runs on a stock 64K Color Computer 2 with a hard drive or an SD card, and it uses extra memory and the other hardware it finds.

TIGER is GEOS-inspired. Its programming interface is GEOS's, rewritten for the 6809 and not ported, so GEOS programmers find the calls they know. It borrows from OS-9 too. TIGER's disks use the OS-9 file system, programs and drivers are OS-9-style modules, and memory is handled in 8K blocks.

TIGER is not a version of OS-9, and it does not run beneath another system. It owns the machine, as GEOS does on the Commodore 64.

### Machines

- **TIGER** runs on the Color Computer 2.
- **TIGER/3** is the version for the Color Computer 3. It is still in development.
- A **Dragon 64** version is preliminary.

A program written for the Color Computer 2 runs unchanged on the other machines.

## What you need

- **A Color Computer 2 with 64K**, NTSC or PAL. TIGER measures the frame rate when it starts. Both the Motorola 6809 and the Hitachi 6309 work.
- **A hard drive or an SD card.** TIGER needs one to operate, and runs from it: an IDE hard drive, a CoCo SDC, a MOOH’s SD card, or a hard drive image served over DriveWire or the Becker port (which is how FujiNet connects).
- **A pointer.** A joystick, or the keyboard: TIGER has a keyboard mouse.

### Optional hardware

- A MOOH memory cartridge (512K) for extended memory.
- A floppy drive, to start the machine, install TIGER, recover a system and exchange files. The Thistle boot disk works in any drive; the install disk needs 80 tracks and two sides.
- An Epson-compatible or Tandy printer on the serial port.
- A CoCoPSG, whose 512K RAM TIGER can use as a RAM disk (RAM0).
- A Speech/Sound Cartridge or an Orchestra-90, for more voices and speech.

### The files

Each release has a zip for each way of using TIGER. The disk images in them are:

| File | For |
| --- | --- |
| `INSTALL1.DSK` | The first 720K install disk. It puts all that TIGER needs on your hard drive |
| `INSTALL2.DSK` | The second 720K install disk: the games, demos and wallpapers. You can leave it out |
| `THISTLE.DSK` | The boot disk. It starts TIGER from a hard drive |
| `TIGERHD.VHD` | A ready 15MB hard drive image, for IDE, DriveWire, the CoCo SDC or an emulator |
| `TIGERHY.VHD` | The same in HyFS, TIGER’s own file system. `THISTLE.DSK` starts it, on IDE or as an emulator’s hard disk |
| `TIGER2MB.DSK` | A small hard drive image that starts by itself on a CoCo SDC |
| `MOOHSD.IMG` | A 30MB image for a MOOH's SD card. Write it to a microSD card with a raw-image writer |
| `LNCHHD.DSK` | A 720K launch disk for an image in the CoCo SDC’s drive 1, which Thistle cannot start yet |
| `TIGEROS.DSK` | The 720K recovery disk. It starts the machine when the hard drive cannot, and holds the system and the programs |

THISTLE.DSK and LNCHHD.DSK hold only what is needed to start the machine. Everything else comes from the hard drive.

## Installing TIGER on a hard drive

Put `INSTALL1.DSK` in an 80-track, double-sided drive and type `DOS`. Install TIGER opens in one window and takes four steps:

1. **Drive.** Choose from the hard drives that answer: IDE, a CoCo SDC image, the MOOH’s SD card, DriveWire or an emulator’s hard disk.
2. **Space.** Choose a TIGER partition, or the whole drive if it has no partitions. Partitions... opens the Partitions tool, which can make a table and a partition for you.
3. **Copy.** If TIGER is there already, tick “Keep my files” to update it: the system and the programs are replaced, and your files and settings stay. Otherwise the place you chose is erased. The page says so before you press Install.
4. **Finish.** Start the drive with the Thistle disk.

ENTER presses the solid button and BREAK the other. UP and DOWN choose, P opens Partitions, and K keeps your files. A stock 64K machine takes about ten minutes to copy.

TIGER leaves other systems’ drives alone. On a drive with partitions it touches only its own. A drive with a PC’s partition table, a FAT volume or NitrOS-9’s 512-byte form is not offered. **Releases before 0.8.34 could damage such drives, so use this release’s disk.**

**The second disk.** After the copy, Install TIGER asks for `INSTALL2.DSK`, with the games, demos and wallpapers. Any floppy drive will do. Press ENTER to copy it, or BREAK to skip it: TIGER is complete without it. To add it later, install again with “Keep my files” ticked. A 64K machine takes about ten minutes for the first disk.

On a CoCo SDC, put the install disk in drive 0 and the hard drive image in drive 1. To start TIGER afterwards, mount the image in drive 0. Install TIGER makes drives in the RBF file system; for a HyFS drive, use `TIGERHY.VHD`.

**Updating.** Restart TIGER after you update it on a hard drive. The Kernal is in two parts, `.KERNAL` and the file “Kernal Part 2” in System, and both must be of the same version. If you update by hand, copy both.

Each zip also has `TESTING.TXT`, which says how to try TIGER on a real Color Computer and what to tell us.

## Starting TIGER

A TIGER disk starts in one of three ways.

- **Disk BASIC 1.1** (the usual Color Computer 2 cartridge, and every Color Computer 3): put the launch disk in drive 0 and type `DOS`.
- **Disk BASIC 1.0**, which has no `DOS` command: type `RUN"TIGER"`, or `LOADM"BOOT":EXEC`. The launch disk is also an RS-DOS disk holding `TIGER.BAS` and `BOOT.BIN`. BOOT.BIN reads the disk's start-up track and runs it, as `DOS` does. The disk shows as full to BASIC, so nothing can be saved over TIGER's files.
- **A Dragon 64** (DragonDOS): type `BOOT`.

### Starting from a hard drive with Thistle

Thistle is a boot manager and setup program for the Color Computer. Put `THISTLE.DSK` in drive 0 and type `DOS`. TIGER starts from the hard drive after ten seconds. ENTER starts it at once, and BREAK opens Thistle’s Setup, where you describe your machine: its drives, printer, sound, joystick or mouse, monitor and clock.

TIGER takes those settings from Thistle at every start. *Settings > Thistle* chooses which ones it takes. The drives always follow Thistle.

### The first screen

The first time, one box called “Set up TIGER” asks for what it needs: your account’s name, the date and time, and how the screen should look. A Color Computer 3 is also asked which monitor it has. Press Finish and the deskTop opens. Later starts ask only for the date and time, and not even those if Thistle gave them.

### Safe starting

Holding SHIFT while TIGER starts loads only the drivers the core cannot run without, so a bad driver cannot stop it from starting.

## A sample session

This short session shows the deskTop. You need TIGER started and the deskTop open.

1. **Look around.** The window shows the files and folders of a disk. The icons down the right are the drives, with the Trash below them. The menu bar runs across the top, with the date and time at the right.
2. **Open a folder.** Double-click the `User` folder. The bar under the window's title shows its path, `/User`.
3. **Make a folder.** Choose *folder > create*, or press CLEAR+N. Type a name and press ENTER.
4. **Copy a file.** Drag a file from the window onto another drive's icon. It goes into that drive's top folder. If a file with that name is there already, TIGER asks before replacing it.
5. **Throw it away.** Select a file and choose *file > delete*, or press CLEAR+K. It moves to the Trash.
6. **Get it back.** Click the Trash. Its window can put a file back where it came from, delete files for good, or empty the Trash.
7. **Go back up.** Choose *folder > up*, or press UP.
8. **Open the Task Manager.** Press SHIFT+CLEAR+BREAK once. It shows what is running and how much memory is in use. Press BREAK, or close it, to return.

You have now opened a folder, made a folder, copied a file, used the Trash and seen the Task Manager. Part 2 covers each in detail.

# Part 2: Using TIGER

Part 2 is the user's guide: the deskTop, your files and drives, the keyboard, the system programs, and what to do when something goes wrong.

## The deskTop

The deskTop is TIGER's file manager and home screen. It is an ordinary program on the system disk, not part of the Kernal.

A window shows the files and folders of a disk. The icons down the right are the drives, with the Trash below them. The printer icon sits at the lower left. The menu bar runs across the top, with the clock at the right end, showing the date, the time and AM or PM when there is room.

### The menus

| Menu | What it holds |
| --- | --- |
| TIGER (the logo at the left) | TIGER info, deskTop info, Computer, Settings, System Info, and the desk accessories |
| apps | The applications and accessories on the disk |
| file | Open, duplicate, cut, copy, paste, rename, delete, info, print |
| folder | Create a folder, go to the disk's top folder, go up a folder |
| view | Show files by icon, size, type, date or name, show only the applications or the accessories, or clean up the desk’s icons |
| disk | Open, close, eject, and Disk Utilities (rename, copy, verify, format, partitions) |
| options | RESET, which starts TIGER again, and shut down |

The menus show a small square before a shortcut's letter. The square stands for the CLEAR key: CLEAR+O opens a file. On a Color Computer 3 the CTRL key does the same as CLEAR.

**Copying with cut and paste.** Select a file and choose *file > copy* or *file > cut*. Open the folder it should go to and choose *file > paste*. This works with one file at a time.

**Switching off.** Choose *options > shut down* before you switch the computer off. TIGER asks, finishes with the drives and goes to Disk BASIC. Then it is safe to switch off. In TigerSHELL, the command shutdown does the same.

### Windows

Open a folder, or start a program, by double-clicking it. The bar under a window's title shows the path, such as `/User`. A window with many files has pages. Use the scroll bar, or press a number from 1 to 9 to go straight to a page. The X on the title bar closes the window.

Move a window by its title bar. Two folder windows can be open at once, and you can drag files from one to the other.

The drives, the Trash and the Printer can be dragged anywhere on the desk, and they stay where you put them. *view > clean up* puts them back.

### Computer

Choose *Computer* in the TIGER menu to see your machine in one window: the drives with their disks’ full names, and the screen, keyboard, sound, printer and clock. Click an item twice, or choose it with the arrow keys and press ENTER. A drive opens on the deskTop, and a device opens its page in Settings. BREAK closes the window.

On the desk, a disk’s name that is too long for its icon is replaced by the device’s name, such as `HD0:`.

### Programs

*apps > All programs...* lists every program by what it is: Utilities, Games, Office, Graphics, Sound and Music, System, Programming, Demos. A program without a label is listed under the name of its folder, or under Other.

### The task bar and the start menu

When a program opens windows of its own, a task bar shows along the bottom of the screen, with a button for each window. The emblem at its left opens the start menu. The deskTop does not have the bar yet, and no program on the release disks opens such windows so far, so you will see it when later programs do. A 64K machine started from a floppy has no task bar, and neither has a Color Computer 3 with 128K started that way.

### Window or whole screen

CTRL+ENTER on a Color Computer 3, or CLEAR+ENTER on any machine, takes a program from its window to the whole screen. The same key brings the window back. It works in programs that support it, such as TigerSHELL.

### Opening a file in its default program

Double-click a program and it runs. Double-click a GEOS document and it opens in the program that made it. Any other file opens in its default program, which the deskTop chooses by the extension of the file’s name:

| Extension | Program |
| --- | --- |
| `.SNG` | Music |

The deskTop looks for the program beside the file, then on the system drive. If the program is not there, or the extension is not in the table, the deskTop says the file is not a program or document. Music plays the song it was opened for.

TigerWRITE, TigerBASIC and TigerPAINT are being made again, and are out until their new versions are ready. Until then, text files and pictures have no default program.

### Desk accessories

A desk accessory opens over whatever you are doing and closes with BREAK or its close box. An application takes the whole screen and returns to the deskTop when it quits.

## Drives, devices and files

### Names

TIGER names every drive and device. A name is letters and a unit number, ended by a colon:

| Name | Device |
| --- | --- |
| `FD0:` | A floppy drive |
| `HD0:` | A hard drive or hard drive image |
| `SD0:` | An SD card |
| `DW0:` | A DriveWire server |
| `RAM0:` | A RAM disk |

The letters A to D still work for the first four drives, as Disk BASIC numbers them 0 to 3. Each drive can be a floppy, a hard drive, or a DriveWire or Becker disk. Choose them in *Settings > Drives*.

TIGER runs from a hard drive or an SD card, and needs one. The Thistle disk starts the machine, then everything else comes from that drive.

### The system disk

TIGER's disks use OS-9's RBF file system, so an OS-9 system can read them. The system disk is laid out like this:

| Folder | Holds |
| --- | --- |
| `System` | TIGER itself: the deskTop, the system accessories, TIGER Prefs and the system font |
| `System/Libraries` | Shared code loaded when needed: the UI Library, Toolkit, Sprites, Panels |
| `System/Drivers` | Drivers for drives and devices |
| `System/Fonts` | Document fonts |
| `Applications` | Programs |
| `User` (`USER` on drives made before 0.8.78) | Your documents |
| `Storage` | Anything else |

TIGER finds programs, libraries, drivers and fonts along a search path (System, then its Libraries, Drivers and Fonts), so a program can be anywhere along it. Settings are kept in TIGER Prefs on the boot disk.

Floppies are for starting, installing, recovery and exchanging files, not for running TIGER day to day. The recovery disk is one 720K disk, `TIGEROS.DSK`, with the system, the programs, the fonts and the wallpapers. TIGER still reads, writes and formats 360K disks.

### Copying and moving files

Drag a file or folder onto another drive's icon to copy it. It goes into that drive's top folder. Folders can hold folders.

### The Trash

Delete moves a file to the Trash. Every disk has its own hidden Trash. The Trash icon looks full when it holds something. Click it to open the Trash window. From there you can put files back where they came from, delete them for good, or empty the Trash.

### Ejecting

Choose *disk > eject* to close the disk's window and stop the drive so the disk can come out. TIGER refuses while memory is kept in that disk's swap file.

### Checking and formatting a disk

**Verify Disk** checks a disk and, on a HyFS drive, repairs it. It looks first and writes nothing, says what is wrong, and repairs only when you say Yes. Files that no folder names any more go into a folder called “Lost Files”.

Run Verify Disk once on a HyFS drive that was used with an earlier version. Before 0.8.59, moving a folder could damage what was in it. Before 0.8.64, copying files onto a well-used HyFS drive could lose one.

**Format** erases a disk. It names the drive and asks again before it erases a TIGER system disk. **In versions from 0.721 to 0.8.73, Format could erase another drive than the one it named.** If you still use one of those, take the disks out of the other drives first.

## The keyboard and pointer

The CLEAR key is TIGER's command key, as the Commodore key is in GEOS 64 and the open-apple key on the Apple II.

### The keys

| Keys | Gives |
| --- | --- |
| CLEAR + a key | A shortcut. The menus show which |
| SHIFT+CLEAR + a key | A second set of shortcuts |
| CLEAR + 1 to 8 | Function keys F1 to F8. CLEAR+9 and CLEAR+0 give F9 and F10 |
| BREAK | Stop, or cancel |
| SHIFT+BREAK | ESC |
| SHIFT+LEFT, SHIFT+RIGHT | Delete, Tab |
| SHIFT+0 | Caps lock |
| SHIFT+CLEAR+BREAK | Task Manager once. Back to the deskTop twice within two seconds. Restart TIGER seven times within two seconds |

### Dialog boxes

| Key | Answers |
| --- | --- |
| ENTER | OK, or Open |
| BREAK or ESC | Cancel, or No |
| Y, N, O, C, D | Yes, No, Open, Cancel, Disk |

ENTER never answers Yes. A Yes often means "throw away" or "erase", so it has to be typed or clicked.

The arrow keys work in a dialog box too. RIGHT, DOWN or TAB move the dotted focus to the next button, and LEFT or UP to the one before, going round at the ends. ENTER then presses the button that has the focus. A box with no default button, such as Yes or No, starts with none: the first arrow key puts the focus on the first or last button. The arrows also reach a program’s own icons in the box, and ENTER runs the one with the focus, so a box such as Disk Utilities can be used from the keyboard.

### On the deskTop

| CLEAR + | Does |
| --- | --- |
| O, D | file: open, duplicate |
| X, C, V | file: cut, copy, paste |
| 2 (F2) | file: rename |
| K, or DELETE (SHIFT+LEFT) | file: delete |
| I, P | file: info, print |
| N, /, \\ | folder: create, top, up |
| W, E | disk: close, eject |

Without CLEAR, the keys A to D choose a drive and 1 to 9 go straight to a page. With a window open, the arrow keys move the selection (LEFT and RIGHT one file, UP and DOWN one row, the view scrolling as needed) and ENTER opens the selected file or folder. With no window open, ENTER opens the selected disk. UP with nothing selected goes up a folder. CLEAR+UP goes to the disk's top folder.

### In every program

TIGER uses the same keys as other systems do today. Programs take them on as they are updated. Notepad already has cut, copy, paste and select all.

| Keys | Does |
| --- | --- |
| CLEAR+X, CLEAR+C, CLEAR+V | Cut, copy, paste |
| CLEAR+A | Select all |
| CLEAR+Z | Undo |
| CLEAR+N, CLEAR+O, CLEAR+S | New, open, save |
| CLEAR+P, CLEAR+F | Print, find |
| CLEAR+W, CLEAR+Q | Close the window, quit to the deskTop |
| F1 (CLEAR+1) | Help |
| ESC | Leave the current mode, or cancel |

On a Color Computer 3, CTRL works in place of CLEAR for all of these.

### Menus from the keyboard

CLEAR, CLEAR+0 (F10) or CLEAR+1 takes the menu bar. LEFT and RIGHT move along it. DOWN or ENTER opens a menu, and UP and DOWN move in it. ENTER chooses, and BREAK or ESC leaves. A mouse click gives the menus back to the mouse.

### The keyboard mouse

CLEAR+@ turns the keyboard mouse on and off. The arrow keys move the pointer, speeding up as you hold them, and SPACE is the button. *Settings > Input* changes the keys, the speed and the double-click time.

## The system programs

These programs come with TIGER itself.

### The deskTop

The deskTop opens when TIGER starts. It shows your drives and files and starts every other program. See "The deskTop" earlier in this part.

### The File Selector

When a program needs a file, it shows the File Selector: a list of the files on a disk. Choose a drive, open folders to find the file, select it and choose Open, or choose Cancel. The same keys as other dialog boxes work: ENTER opens, and BREAK or ESC cancels.

### System Info

System Info, in the TIGER menu, shows the machine, its memory, its drives and the cartridges it found. It names the screen’s mode as the chips do, such as 256 x 192, RG6. Its memory page shows how much of the pool is free and how much extended memory there is. If the deskTop cannot read the File Manager to list a folder, it shows an error box that says why, such as NO\_MEMORY.

### Settings

Settings, in the TIGER menu, has an icon for each panel. See "Settings and the Task Manager".

### The Task Manager

Press SHIFT+CLEAR+BREAK once to open it. See "Settings and the Task Manager".

### TigerSHELL

TigerSHELL is a command shell in a window, for people who would rather type. It works as a Unix shell does. It is in Applications, with its commands in the folder `Commands` there. Type `help` for the list.

CTRL+ENTER on a Color Computer 3, CLEAR+ENTER on any machine, or *shell > Full Screen* gives it the whole screen: 24 rows of 64 characters, or 28 rows on a screen of 225 lines. The same key brings the menu bar back. What was on the screen stays, but with fewer rows the oldest ones go.

| Commands | For |
| --- | --- |
| `ls` `cd` `pwd` `mkdir` `rmdir` | Folders |
| `cat` `more` `head` `tail` `cp` `mv` `rm` `touch` | Files |
| `grep` `sort` `wc` | Finding, sorting and counting text |
| `date` `df` `free` `uname` `mode` `clear` `help` | The system and the window |
| `echo` `set` `unset` `sh` `true` `false` `exit` | Variables and scripts. The commands clip and paste use the clipboard |

The names `dir`, `type`, `copy`, `del`, `ren`, `md`, `cls` and `ver` work too. `mode 32`, `mode 40` and `mode 64` set the number of columns.

| You type | What happens |
| --- | --- |
| `ls -l; date` | One command, then the next |
| `cat notes \| grep tiger` | A pipe: the second command reads what the first writes |
| `ls > list`, `ls >> list` | The output goes to a file, or is added to it |
| `sort < list` | The input comes from a file |
| `rm old && echo gone` | The second runs only if the first worked. With two bars in place of `&&`, only if it failed |
| `*.txt`, `a?` | The names that fit |
| `NAME=value`, `$NAME` | Sets a variable; its value |
| `cd FD1:/User` | Another drive. `/` is the drive’s top, `..` one folder up |
| `sh file one two` | Runs a text file as a script. `$1` to `$9` are its arguments |

The Color Computer has no key for some of these characters. CLEAR+/ types the bar, CLEAR+. types `~`, and CLEAR+- types the underline.

| Key | Does |
| --- | --- |
| UP, DOWN | Go back and forward through earlier commands |
| TAB (SHIFT+RIGHT) | Completes a name |
| LEFT | Deletes the character before the cursor |
| CLEAR | Empties the line |
| BREAK | Cancels the line, or stops a command |

On a stock 64K machine a pipe or a written file holds about 1.3K. With extended memory it holds 32K. Between folders, cp copies text files only.

### Partitions

The Partitions tool is in System. Open it from disk > Disk Utilities, on the second row of icons. It shows a disk's partition table (see Appendix C). Choose a drive with the < and > buttons or the left and right keys.

The tool shows the disk's ID, and the disk drawn as one bar to scale: TIGER partitions in black, NitrOS-9 in grey, RS-DOS in lines, swap in diamonds and free space in white. Below the bar is a list of each partition's name, type and size, and the drive that uses it, with the free space between. The selected partition's start and ID are shown under the list. The tool has a row of buttons: New, Delete, Name, Type, Undo, Apply and Close (keys N, D, R, T, U, A). New, on a free space, asks for a name, then a size in K, with all the free space offered. Type steps through TIGER, NitrOS-9, RS-DOS and Swap. A partition that a drive is using cannot be deleted or retyped, but it can be renamed.

Nothing is written until you choose Apply. Undo takes back the last change, up to four deep. Apply writes the table, gives each new TIGER or NitrOS-9 partition an empty volume and each new swap partition its header, then tells you to restart to use them. On a disk with no table, New makes one. Partitions writes nothing to a drive that also has a PC’s partition table. Resizing and moving come in a later release.

## Settings and the Task Manager

### Settings

Settings is one window. The categories are listed at the left: Display, Keyboard, Joystick, Sound, Printer, Clock, Drives, Memory, Users, Thistle, Multi-Pak (if there is one) and System Info. The chosen category’s name and a short summary show at the right, with Open and Close at the bottom. UP and DOWN choose, ENTER (or a second click) opens the category’s page inside the window (OK or Cancel returns to the list), and BREAK closes the window. Settings keeps its choices in TIGER Prefs on the boot disk, and in the registry on a hard drive. The panels are:

- **Drives:** a list of up to four floppy drives, each with its tracks, sides and size, then every other drive by its device name, scrolling when there are more than fit. “Add a drive...” is at the end. A chosen drive’s settings show under the list, with Change kind and Remove for drives that are not floppies. A drive can be a floppy, a hard drive (auto, or an image), DriveWire, Becker, IDE, an SD card or a RAM disk. The arrow keys move the choice.
- **Swap Files:** the size of the swap file on each disk. A disk can hold a swap file of 0K or more, in steps of 8K. A HyFS hard drive needs none: TIGER makes hidden temporary files there as programs ask for memory, and deletes them afterwards.
- **Clock:** the time and date, and how they are shown: 12 or 24 hours, and the order of the date.
- **Display:** black and white or artifact colour, on a Color Computer 3 the kind of monitor, RGB or composite (start-up asks once, and the answer is kept), a White or a Green look (Green is clearer on a TV), the size of the names under icons, and the desk's background and wallpaper.
- **Input:** the joystick, the hi-res mouse interfaces (the CoCo Max 3 adapter on the right or left port, and Colorware’s CoCo Max Hi-Res Input Module) and the keyboard mouse: its keys, speed and the double-click time.
- **Sound:** the sound device, and the voice used for speech. Music and speech need one: a Speech/Sound Cartridge, a Games Master Cartridge or an Orchestra-90. The computer’s own sound makes tones and beeps only. The volume and the mute are for everything TIGER plays. Beeps and speech are only on or off.

Settings that change what the hardware does take effect when you leave the panel.

**Settings from Thistle.** When Thistle started TIGER, *Settings > Thistle* has a check box for each thing TIGER can take from it at every start: the date and time, cartridges, the printer and serial port, sound, the joystick or mouse, and the monitor. The drives always follow Thistle and have no box. A page that shows a value from Thistle says “Set in Thistle”. Change the value there and TIGER keeps yours from then on.

### Printing

TIGER prints to a printer on the serial port. Choose *Settings > Printer*, or click the Printer on the desk, and set:

- **The printer:** None, Text only, Epson ESC/P and compatibles, or Tandy’s DMP 100 to 430 and LP VII and VIII printers in graphics mode.
- **Its speed:** 600 to 9600 baud.
- **Its busy line:** wait for it, or ignore it.
- **Line ends:** CR, or CR+LF.

When you choose OK with a printer set, TIGER offers a test page. The None printer takes everything and sends nothing, so a program’s File > print can be tried without a printer. If a printer stays busy, or is off, for about 10 seconds, TIGER shows an error. A Text only printer leaves graphics out. Programmers: see “Printing” in Part 3.

### Users and signing in

TIGER has user accounts. At the first start, Set up TIGER asks for your name and makes your account: an admin, with a home folder at `User/your name` holding Documents, Pictures and Downloads. With one account TIGER starts straight to the deskTop. With two or more, a sign-in box lists them.

*Settings > Users* (the User Manager) adds accounts, makes an account an admin or a standard user, and deletes accounts. At least one admin always stays, and the account you are signed in to cannot be deleted. A deleted account’s home folder is kept. Passwords are planned.

### The screen

On a Color Computer 3, *Settings > Display > Screen* chooses how the deskTop is shown. Color shows it in black, blue, orange and white, as artifact colors look on a Color Computer 2. 640 x 225 and 320 x 225 give sharper desks in the GIME’s own modes, with 128K or more. A new Color Computer 3 system starts in 320 x 225.

With 512K there are two color screens as well: 320 dots across in 16 colors, and 640 dots across in 4 colors. Each can have 225 or 200 lines. At 640, windows and icons have the same proportions as at 320, with sharper letters. They are used from the next start, and so is the change back. For now the desk itself stays black and white on them, and programs that draw in color show their colors. In 0.8.75 to 0.8.77 a hard drive started from the launch floppy did not reach the deskTop with a color screen chosen. Update to 0.8.78 or later if you use one.

A Color Computer 3 with a 6309 copies screen rows several times faster.

On a Color Computer 1 or 2 with a color TV, red and blue can come out the wrong way round. *Settings > Display* shows a box and asks whether it is red or blue. Your answer puts the colors right at once. About, in the same place, names the display driver in use, what it can do and who made it.

### The Task Manager

Choose Task Manager in the TIGER menu (the logo at the left), or press SHIFT+CLEAR+BREAK once, to open it from the deskTop or from a program that has stopped answering. It has these pages:

- **Tasks:** the programs and background tasks, with their state: running, waiting or asleep. End task closes a background task or the running program, after asking. It also lists TIGER's own parts: the managers and drivers.
- **Performance:** how busy the processor is, how much memory is in use, and how busy each disk is, in graphs that scroll as they go.
- **Devices:** each volume and device, with its name and kind, including the printer (SP0:).
- **Modules:** the managers, drivers and libraries, and whether each is resident, loaded or not loaded.

If a program stops answering, press SHIFT+CLEAR+BREAK twice within two seconds to go back to the deskTop. If TIGER itself will not answer, press it seven times within two seconds to restart. Unsaved disk-cache data is written first if it can be. There is no confirmation.

## Troubleshooting

| Problem | What to do |
| --- | --- |
| A program has stopped answering | Press SHIFT+CLEAR+BREAK twice within two seconds to return to the deskTop |
| TIGER does not answer at all | Press SHIFT+CLEAR+BREAK seven times within two seconds to restart it |
| `DOS` does nothing | You may have Disk BASIC 1.0. Type `RUN"TIGER"` instead |
| A message says a part of TIGER is missing or damaged | The system disk is incomplete or damaged. Copy the files again from a release (errors `MOD_NOT_FOUND` and `MOD_BAD`) |
| "The disk is write-protected" | Remove the write-protect from the disk |
| "The drive does not answer, or there is no disk in it" | Check the drive and the disk. Check the drive's kind in Settings > Drives |
| "There is not enough memory" | Close a program, or a desk accessory, then try again. A swap file or extra memory gives more room |
| A box shows only a number, such as `Error 13` | TIGER could not load its message text. Look the number up in Appendix B |
| A window opens with "0 files" on a machine with a hard drive on a third drive | A known fault on a 64K Color Computer 2 with a three-page drive driver loaded. Restart TIGER |
| The disk will not eject | TIGER keeps memory in that disk's swap file. Free the memory first, or move the swap file to another disk |

Appendix B lists every error message.

# Part 3: Programming TIGER

Part 3 explains how TIGER is built and walks you through writing programs for it. Each chapter opens with a worked example and ends with the facts to look up.

## Architecture

TIGER is a small Kernal core with four managers under a fixed jump table. A program calls the jump table and never needs to know which manager answers.

### One API, two machines

TIGER is a native 6809 implementation of the GEOS API, not a port of the 6502 code. GEOS 128 is the specification. The Color Computer 2 version implements a slimmed-down subset of it. TIGER/3, for the Color Computer 3, is in development and is planned to implement the full set, in the way GEOS 64 relates to GEOS 128.

- A program written for the Color Computer 2 runs unchanged on the Color Computer 3.
- A program written for TIGER/3 is planned to be able to use banked memory, wider screens and more colours, and is not expected to run on a Color Computer 2.
- Programs check system flags and ask the managers what the machine can do. They do not assume.

TIGER owns the machine, as GEOS does on the Commodore 64. No other operating system runs beneath it.

### The layers

From the hardware up:

1. **Platform services:** the interrupt handlers, SAM and PIA set-up, the timer and the Multi-Pak slot routine.
2. **Drivers:** video, keyboard, pointer, disk, clock, sound, serial and printer.
3. **Managers:** Memory, I/O, UI and Sound, with the Scheduler beside them.
4. **The GEOS API:** graphics and text, fonts, menus, icons, dialogs, MainLoop and processes, pointer handling, desk accessories and error handling.
5. **The jump tables:** the only entry point a program uses.

The deskTop is an ordinary program on the system disk. It is not part of the Kernal.

*Diagram: A program sees only the jump tables; the managers and drivers sit behind them (architecture · 2 jump tables, 4 managers, their drivers, the Kernal core)*

Programs: the deskTop, applications and desk accessories\
Jump tables · GEOS table at \$9810, TIGER table at \$9A10. Each entry points straight into its manager.\
Memory Manager · the pool · virtual memory · swap, caches\
I/O Manager · device table and names · storage and files · character devices\
UI Manager · drawing, pointer · menus, dialogs · fonts\
Sound Manager · Sound Library · speech\
Drivers · none\
Drivers · floppy, CoCo SDC, IDE, · DriveWire, Becker, MOOH SD · keyboard, joystick, mouse, · clock, printer, serial\
Drivers · 6847 video · GIME on TIGER/3\
Drivers · DAC · Speech/Sound Cartridge · Orchestra-90 · Games Master Cartridge\
Kernal core · interrupts, start-up and reset, the module loader, MainLoop and dispatch · The Scheduler is a module it loads the first time a program starts a task

A program reaches the system only through the two jump tables. Each entry points into the manager that serves it, and each manager reaches its hardware only through its own drivers.

### A call, followed

The smallest useful call finds a device by its name. A program asks the I/O Manager for `HD0`, the first hard drive.

```
        ldx     #name           ; X = the name, ended by 0
        ldb     #0              ; B = 0: look up by name
        IO      IO_DEVFIND      ; JSR IOCall, then a function byte
        bcs     nodev           ; carry set: X = DEV_NOT_FOUND
        sta     devnum          ; A = the device number
                                ; X = its descriptor
name    fcc     "HD0"
        fcb     0
```

The `IO` macro assembles a `JSR` to `IOCall` followed by one function byte. The I/O Library calls take their arguments in registers as the call lists them, and report an error with carry set and the code in X. GEOS calls report errors the same way. Part 4 gives each call's convention in its entry.

### The Kernal core

The Kernal keeps only what everything else needs:

- interrupts, start-up and reset
- the module directory
- the jump tables
- MainLoop and dispatch
- loading managers and drivers
- the two vectors the Scheduler uses
- switching the Color Computer 2's CPU speed

Everything else is a manager.

### The managers

Each manager sits between the Kernal and its drivers. A driver talks only to its own manager.

| Manager | What it does | Drivers under it |
| --- | --- | --- |
| Memory | The pool, the save-under pages, virtual memory (the VM Manager), swap, the disk cache and the RAM cache in front of swap | none |
| I/O | Every input and output operation. It keeps the device table, descriptors and names. Under it, storage and files (file systems on top, the block layer below) and character devices (keyboard, joystick and mouse, clock, serial, printer) | floppy, CoCo SDC, IDE, DriveWire, Becker, MOOH SD card; keyboard, joystick and mouse, clock, printer, serial |
| UI | The display core (drawing, patterns, icons, letters, the pointer), the GUI (menus, dialogs, text input, the theme) and the Font Manager | the video drivers: the 6847, and the GIME on TIGER/3 |
| Sound | The Sound Library and speech | the DAC, the Speech/Sound Cartridge, the Orchestra-90, the Games Master Cartridge |

The managers are arriving one at a time, and programs do not notice. In TIGER 0.744:

- The Memory Manager sits outside the Kernal in an area of its own. The VM Manager is a module that loads on the first virtual-memory call.
- The I/O Manager began with the device table (0.722) and gained its block layer in 0.726.
- The Scheduler is a module that loads the first time a program starts a task (0.733).
- The UI, Font and Sound Managers are still the UI Library, the Font Library and the Sound Library. Their files keep their names until each moves into its manager. The calls do not change.

### How a call reaches a manager

The GEOS jump table and TIGER's own jump table stay at fixed addresses, `$9810` and `$9A10`. When a manager loads, the Kernal points the matching entries straight into it. A call costs nothing extra, because the jump table is not a second hop.

### One system, drivers for each machine

Both machines run the same Kernal core, managers and API. What differs is the drivers beneath. The Color Computer 2's are fitted to the 6847, the DAC, the 60 Hz tick and polled floppies. The Color Computer 3's, still in development, are planned to use the GIME's modes and palette, the MMU, the timer and FIRQ, and faster disk access. A program asks the managers what the machine can do, so one program runs on both and does more on the Color Computer 3.

### Scheduling

Scheduling is cooperative and goes by priority. On the Color Computer 2 there are no preemptive threads. Each pass of MainLoop runs the highest level that has work waiting:

1. **Kernal:** interrupts. The 60 Hz tick draws the pointer, scans the keyboard and keeps the clock. It is kept short.
2. **GUI:** input events, menus, dialogs and drawing waiting to be done.
3. **Application:** the running program's event handlers.
4. **Background:** disk-cache writes, swap read-ahead, printing, sound sequencing and idle reloading.

When the GUI has nothing to do, its time goes to the program, then to the background. Background work comes in small steps, such as one sector or one buffer, so a click is answered within a frame. The background is guaranteed a small slice every few frames, so it is slowed but never stopped. Sound's sample-by-sample timing runs on the FIRQ, above everything.

Managers keep no hidden state between calls beyond what the caller passes in, and they protect shared tables with short sections that block interrupts. That keeps real task switching open for the Color Computer 3 later, with the same priority order.

### When nothing answers: SHIFT+CLEAR+BREAK

The Kernal checks SHIFT+CLEAR+BREAK in the 60 Hz interrupt, so it works however stuck MainLoop is.

- Press it once to open the Task Manager.
- Press it twice quickly to go straight back to the deskTop.
- Press it seven times within two seconds to restart TIGER. Unsaved disk-cache data is written first if it can be, within a short time limit, and then the Kernal and system reload from the system volume. There is no confirmation.

## Memory maps

TIGER owns all 64K of the Color Computer's address space. This chapter shows where everything sits, from the bottom of memory to the top. Addresses are in hex. Programs never hard-code these places except the ones the Kernal documents; a program asks the Memory Manager for room and the Kernal for the rest.

### The Color Computer 2 map (64K)

| Range | Size | What lives there |
| --- | --- | --- |
| `$FF00-$FFFF` | 256 | Input and output: PIAs, SAM, the disk controller, the CPU vectors |
| `$9800-$FEFF` | 26K | The Kernal: the jump tables ($9810 GEOS, $9A10 TIGER), the core, the drivers and the system font |
| `$9500-$97FF` | 768 | The Memory Manager. The Kernal image loads from here |
| `$9200-$94FF` | 768 | The disk cache (three sectors) |
| `$8500-$91FF` | 3K | Manager tables and system variables: virtual memory tables, the pointer image, the deskTop's caches, settings |
| `$8000-$84FF` | 1.25K | GEOS disk and file buffers |
| `$7D00-$7FFF` | 768 | The system font |
| `$2800-$7CFF` | 21K | The free pool. Your program, its data, desk accessories and loaded modules go here |
| `$1C00-$27FF` | 3K | The save-under area: what a menu or dialog covers is kept here |
| `$0400-$1BFF` | 6K | The screen: PMODE 4, 256 by 192 pixels |
| `$0280-$03FF` | 384 | The stack |
| `$0270-$027F` | 16 | Program stubs |
| `$0200-$026F` | 112 | The process table |
| `$0130-$01FF` | 208 | System tables |
| `$0120-$012F` | 16 | The keyboard buffer |
| `$0100-$011F` | 32 | Vectors and the reset stub |
| `$0000-$00FF` | 256 | The direct page: registers r0 to r15, a0 to a15 and the Kernal's variables |

Two spans are off limits. `$BFE0-$BFFF` cannot be used in all-RAM mode because of bus contention, so nothing may be stored there. And the screen must stay where it is, because the 6847 can only show the low part of RAM.

### MOOH, and TIGER/3 (in development)

A Color Computer 2 with a MOOH cartridge has a memory management unit. It cuts the 64K into eight 8K blocks and lets the system choose which block of real RAM appears in each. TIGER uses that for virtual memory on the MOOH today:

- The same low map applies, so a program sees the same machine.
- The 8K block at `$2000-$3FFF` becomes a paging window. The Kernal maps window libraries, fonts and virtual-memory pages into it, one register write each.
- The extra RAM is a tier of virtual memory, ahead of swap files.
- A stock 64K Color Computer 2 has no blocks to map. It keeps programs in the pool and splits large ones into a core plus records.

TIGER/3, for the Color Computer 3, is still in development. Its memory map is not final and is not described here. This chapter will cover it when it is settled.

Part 4 lists the Memory Manager calls that allocate pages and map them into windows.

## Devices and volumes

A TIGER program never talks to a drive by its slot number. It asks the I/O Manager for a device by name and gets a number and a descriptor back. This chapter explains the names, the device table and the three calls that read it.

### Names

Every device has a short name made of letters and a unit number, and a volume has the name its disk was given.

| Name | Device |
| --- | --- |
| `FD0:` | A floppy drive |
| `HD0:` | A hard drive or hard drive image |
| `SD0:` | An SD card (the CoCo SDC or the MOOH's SD card) |
| `DW0:` | A DriveWire server |
| `RAM0:` | A RAM disk (the CoCoPSG's 512K RAM) |
| `KBD0:`, `MS0:`, `JOY0:` | The keyboard, mouse and joysticks |
| `SND0:`, `CLK0:`, `SCR0:` | Sound, the clock and the screen |

The letters `A` to `D` still work as legacy names for the first four disk drives. A name may end with a colon.

These names are reserved for TIGER's future use: `S0:` to `S255:`, `N0:`, `WF0:`, `P0:` and `SP0:`. Do not use them for your own files or volumes.

### The device table

Start-up builds the device table at every start. It is one page near the top of the pool. A 32-byte header (the text `TDEV`, a format number and the count of descriptors in use) is followed by up to seven descriptors of 32 bytes each. A device's number is the place of its descriptor in the table, counting from 0.

A descriptor holds:

| Offset | Field | Meaning |
| --- | --- | --- |
| 0 | `DE_KIND` | `DK_DISK`, `DK_CHAR`, `DK_SOUND`, `DK_VIDEO` or `DK_INPUT`. 0 is a free place |
| 1 | `DE_FLAGS` | Flags, below |
| 2 | `DE_UNIT` | A disk's drive slot (0 to 3) |
| 3 | `DE_DRV` | The kind of driver behind it |
| 4 | `DE_LTR` | The legacy letter, `A` to `D`, or 0 |
| 5 | `DE_FS` | The file system as last read: `FS_NONE`, `FS_RBF` or (later) `FS_RSDOS` and `FS_FAT` |
| 6 | `DE_SNAME` | The short name, such as `HD0` (up to 5 characters, ended by 0) |
| 12 | `DE_ID` | The disk's ID |
| 14 | `DE_DAT` | The disk's creation date (5 bytes). With the ID, it identifies the volume |
| 19 | `DE_TOT` | The disk's sectors (3 bytes) |
| 22, 23, 24 | `DE_TRK`, `DE_SIDES`, `DE_SPT` | Tracks, sides and sectors a track (0 tracks: not a floppy) |
| 25 | `DE_SWPRI` | The priority of a swap area on it; 0 for none |
| 26 | `DE_PSTART` | A partition's first sector (3 bytes); 0 for the whole device |
| 31 | `DE_ICON` | Which icon the deskTop shows |

The flags are `DF_REM` (removable), `DF_RO` (read-only), `DF_SYS` (the system volume), `DF_SWAP` (may carry swap), `DF_SLOW` (its driver needs the normal CPU speed), `DF_HAND` (set by hand in Settings), `DF_MEDIA` (a disk was read at the last look) and `DF_BOOT` (the boot device).

The driver kinds in `DE_DRV` are `DVK_FLOPPY`, `DVK_DW`, `DVK_BECKER`, `DVK_IDE`, `DVK_HDIMG`, `DVK_SDC`, `DVK_MOOH`, `DVK_VHD` and `DVK_PSG`. All of these constants are in `include/devtab.inc`. A program reads the table only through the calls below, never by address.

### Finding a device

The three calls are in the I/O Library and are called with the `IO` macro.

- `IO_DEVFIND` finds a device by name, or by a disk's ID.
- `IO_DEVINFO` brings a descriptor up to date (it reads the disk's first sector) and returns the volume's name.
- `IO_DEVLIST` walks the devices in use, one at a time.

This program lists every device:

```
        clra                    ; start at device 0
next    IO      IO_DEVLIST      ; A = the next device, X = its descriptor
        bcs     done            ; carry set: no more
        pshs    a
        leay    DE_SNAME,x      ; Y = the short name, to show
        ; ... show the name here ...
        puls    a
        inca                    ; the next place
        bra     next
done    rts
```

Part 4 gives the registers for each call.

### Partitions and the volume's sector

A disk device may carry a partition table (Appendix C). Each drive then has a partition start, `dv_part` (3 bytes). The Kernal adds it to the volume's sector number, and passes the sum to the driver as `dv_alsn` (3 bytes). A driver must use `dv_alsn`, not `dv_lsn`, for the sector it sends to its hardware. The Drivers module sets `dv_part` at start-up: an IDE drive takes its partition, or a 16MB slice if the device has no table, and the other drivers start at 0.

A volume is at most 65,536 sectors (16MB) until the file system's sector numbers are 24 bits. A driver should not count the drives of its kind to pick a slice. Counting to pick a separate image or server drive, as the DriveWire, SDC and virtual hard disk drivers do, is fine.

### File systems

TIGER's disks use the standard RBF file system. RBF is never extended, so floppies and exchange with NitrOS-9 stay compatible. A native file system for hard drive and SD partitions, HyFS (Hybrid File System), offers larger volumes, files up to 4GB made of records, names up to 255 bytes and file permissions. TIGER reads and writes HyFS volumes: folders and files can be made, written, moved, renamed and deleted, as on any other disk. The writer is a module, HyFS Write, loaded only while a file operation runs. TIGER can run from a HyFS hard drive on every machine with 64K or more, started by Thistle. RBF is still the default, and Install TIGER makes RBF drives only. A HyFS file may be in many pieces (up to 41 runs of the disk). Volumes use 256-byte clusters, and volumes made with larger clusters can still be read. Compression is planned for a later version of HyFS, set per file, folder or volume as on NTFS; swap files will never be compressed. The layout is in the file hyfs.md in the TIGER documents.

## Programs and modules

Everything TIGER loads from disk, other than data, is a module: a program, a driver, a system part or a library. TIGER uses the module header that OS-9 uses. A TIGER module is a valid OS-9 module, so the OS-9 tools can read our disks.

### The module header

Every module starts with a nine-byte header:

| Offset | Field | Meaning |
| --- | --- | --- |
| 0 | `M_ID` | The sync marker `$87CD` |
| 2 | `M_SIZE` | The whole module in bytes, header and CRC included |
| 4 | `M_NAME` | The offset from the module's start to its name |
| 6 | `M_TYPE` | The type in the high nibble and the language in the low nibble |
| 7 | `M_REVS` | Attributes and revision |
| 8 | `M_PARITY` | Header parity: the other eight bytes EORed together, then complemented |

Program and driver modules continue with the offset of the entry point (`M_EXEC`, at 9) and the stack the module needs in bytes (`M_MEM`, at 11). A TIGER driver then adds its class (`M_CLASS`, at 13) and the lowest Kernal version it works with (`M_MINVER`, at 14). The last three bytes of every module are its 24-bit CRC, as in OS-9.

### Types and classes

| Type | Value | Use |
| --- | --- | --- |
| `MT_PRGRM` | `$10` | An application |
| `MT_SBRTN` | `$20` | An overlay or library module |
| `MT_MULTI` | `$30` | Several modules in one file |
| `MT_DATA` | `$40` | Data |
| `MT_SYSTM` | `$C0` | A system module |
| `MT_FLMGR` | `$D0` | A file manager |
| `MT_DRIVR` | `$E0` | A driver |
| `MT_DEVIC` | `$F0` | A device descriptor |

The low nibble is the language. `ML_6809` (1) is 6809 object code. A driver's class is `MC_VIDEO`, `MC_INPUT`, `MC_DISK`, `MC_PRINTER`, `MC_SERIAL`, `MC_SOUND` or `MC_CLOCK`.

### Loading

The Kernal keeps a module directory. It loads managers and drivers when they are first needed and checks the sync marker, the header parity and the CRC before it runs anything. A module that fails the check is not run, and the call reports `MOD_BAD`. A module that cannot be found on the system disk reports `MOD_NOT_FOUND`. Loaded modules live in the pool, so a program that needs a module counts its size as part of its own.

The constants are in `include/module.inc`.

## Windows and menus

A TIGER program draws its own windows and menus with the GEOS calls and the UI Library. The Kernal supplies the menu bar and dialog boxes. The UI Library supplies the rounded window, title bar, buttons, lists and scroll bars that give TIGER its look.

### The UI Library

A program keeps one window record (`UR_SIZE`, 20 bytes) and calls the library with the `UI` macro, which loads the record's address into U, calls `UICall` and follows it with a function byte:

```
        UI      UI_WIN          ; draw the window described in r2-r4
```

For a window, set `r2L` and `r2H` to the top and bottom rows and `r3` and `r4` to the left and right columns, and point X at the title. `UI_WIN` draws the rounded window with its one-pixel shadow, a black title bar with the title reversed, and a close box at the right. `UI_FRAME` draws the same window without a title bar.

The main calls are:

| Group | Calls |
| --- | --- |
| Windows | `UI_WIN`, `UI_FRAME`, `UI_TITLE`, `UI_INCLOSE`, `UI_INRECT` |
| Buttons | `UI_BTN`, `UI_INV`, `UI_LBTN`, `UI_BUTTON`, `UI_PAIR`, `UI_PAIRHIT` |
| Lists | `UI_LIST`, `UI_LROWS`, `UI_LROW`, `UI_LSEL`, `UI_LHIT`, `UI_LSCROLL` |
| Scroll bars | `UI_PAGER`, `UI_PGHIT` |
| Controls | `UI_RADIO`, `UI_SPIN`, `UI_PATH` |
| Status and progress | `UI_STATUS`, `UI_STCLR`, `UI_PBOX`, `UI_PBAR` |

A list keeps a record of its own (`UL_SIZE`, 14 bytes) that names its position, rows, entries and the selected row. If the library cannot be loaded, a call returns carry set with the error in X and draws nothing.

### Menus

The menu bar is the GEOS one. A menu is a table, and `DoMenu` shows it. Point `r0` at the table, put the first item to select in A, and call `DoMenu`. The pointers in a table are offsets from the start of the program module, as in a dialog table.

A menu table holds:

- the top and bottom rows (a byte each), then the left and right columns (a word each);
- a byte with the menu's direction and its item count: `HORIZONTAL` for the bar, `VERTICAL` for a pull-down, and optionally `CONSTRAINED`;
- for each item, a pointer to its text, a type byte, and a pointer.

An item's type is `MENU_ACTION` (the pointer is a routine to run), `SUB_MENU` (the pointer is another menu table) or `DYN_SUB_MENU` (the program's routine builds the menu when it opens). Add `ITEM_DIM` to the type to show an item greyed out and make it unselectable. A program sets and clears that bit itself.

This bar has one pull-down with two actions:

```
bar     fcb     0,12            ; top, bottom
        fdb     0,105           ; left, right
        fcb     HORIZONTAL|1    ; a bar with 1 item
        fdb     mt_file
        fcb     SUB_MENU
        fdb     m_file

m_file  fcb     12,34
        fdb     0,85
        fcb     VERTICAL|2
        fdb     mi_about
        fcb     MENU_ACTION
        fdb     act_about
        fdb     mi_quit
        fcb     MENU_ACTION
        fdb     act_quit
```

The keyboard can drive the menus too. Press CLEAR+0 to take the menu bar. LEFT and RIGHT move along the bar, DOWN or ENTER opens a pull-down, UP and DOWN move within it, and ENTER chooses. BREAK or ESC leaves. A mouse click hands the menus back to the mouse.

### Dialog boxes

`DoDlgBox` shows a dialog box from a table, as in the Hello example in the next chapter. The table lists the box's parts: text (`DBTXTSTR`, `DBVARSTR`), a text field (`DBGETSTRING`), a file list (`DBGETFILES`), your own icons (`DBUSRICON`), a routine of your own (`DB_USR_ROUTINE`) and the system buttons `OK`, `CANCEL`, `YES`, `NO`, `OPEN` and `DISK`. A box with the default position (`DEF_DB_POS`) is 160 by 96 pixels and centred on the screen.

In a dialog box without a text field, ENTER answers OK or Open, BREAK or ESC answers Cancel or No, and the letters Y, N, O, C and D answer Yes, No, Open, Cancel and Disk. ENTER never answers Yes.

## The pointer and keyboard from a program

A program reads the pointer and the keys through the GEOS variables and vectors. Each machine's mouse, joystick or keyboard mouse feeds the same ones, so a program does not care which is in use.

### The pointer

- `mouseXPos` and `mouseYPos` hold the pointer's position.
- `mouseData` holds the button. Bit 7 is set when the button is up.
- `mouseVector` names a routine the Kernal calls when the button is pressed outside the menus and icons. Set it before MainLoop.

The keyboard mouse is a pointer driven from the keys. CLEAR+@ turns it on and off, and while it is on its keys are kept from programs. The Input panel in Settings chooses its keys, speed and the double-click time.

### The keyboard

The Kernal's 60 Hz scan queues key codes. When a key arrives the Kernal calls `keyVector`, with the key in `keyData`. The codes are GEOS's own:

| Code | Key |
| --- | --- |
| `KEY_LEFT` (8) | LEFT |
| `KEY_TAB` (9) | SHIFT+RIGHT |
| `KEY_UP`, `KEY_DOWN` (16, 17) | UP, DOWN |
| `KEY_HOME` (18), `KEY_CLEAR` (19) | SHIFT+CLEAR, CLEAR (on release) |
| `KEY_STOP` (22) | BREAK |
| `KEY_ESC` (27) | SHIFT+BREAK |
| `KEY_DELETE` (29) | SHIFT+LEFT |
| `KEY_F1` to `KEY_F8` | CLEAR+1 to CLEAR+8 |
| `KEY_F9`, `KEY_F10` | CLEAR+9, CLEAR+0 |

CLEAR works as the shortcut key, as the Commodore key does in GEOS. CLEAR plus a key gives the key's code plus `$80`, with letters in lower case. SHIFT+CLEAR plus a key gives the same with upper case, a second set for your own commands. SHIFT+CLEAR+BREAK belongs to the Kernal and never reaches a program.

The Kernal gives every dialog box keyboard control without any work from your program: the arrows and TAB move the focus between buttons, and ENTER presses the focused button. In your own windows, follow the same rules. The arrows move the selection or the cursor, ENTER is the default action, and BREAK cancels or leaves. Do not use CLEAR+1: it opens the menu bar.

On the Color Computer 3, CTRL with a key gives the same code as CLEAR with it, and F1 and F2 give the same codes as CLEAR+1 and CLEAR+2, so a program behaves the same on both.

### Keys every program should honour

So that the same keys always do the same thing, TIGER reserves these:

| Keys | Does |
| --- | --- |
| CLEAR+X, CLEAR+C, CLEAR+V | Cut, copy, paste |
| CLEAR+A | Select all |
| CLEAR+Z | Undo |
| CLEAR+N, CLEAR+O, CLEAR+S | New, open, save |
| CLEAR+P, CLEAR+F | Print, find |
| CLEAR+W | Close the window |
| CLEAR+Q | Quit to the deskTop |
| F1 (CLEAR+1) | Help |
| F2 (CLEAR+2) | Rename |
| SHIFT+LEFT | Delete |
| F10 (CLEAR+0) | The menu bar from the keyboard |
| ESC | Leave the current mode or tool, or cancel |
| BREAK | Stop printing or a long operation |

SHIFT+CLEAR plus other letters is free for a program's own commands.

## Program information

**The category.** An application or desk accessory can say what kind of program it is, and “Programs” lists it there. The label is three bytes at $9D of the information block: the letters “CT” and a number. 1 is Utilities, 2 Games, 3 Office, 4 Graphics, 5 Sound and Music, 6 System, 7 Programming and 8 Demos.

TIGER records what a file is in two places: its file type, kept in the directory entry, and, for a program module, its module header (see Programs and modules).

### File types

The type constants are GEOS's, in `include/geosconst.inc`:

| Name | Value | Use |
| --- | --- | --- |
| `NOT_GEOS` | 0 | A file that is not a TIGER file |
| `BASIC` | 1 | A BASIC program |
| `ASSEMBLY` | 2 | An assembly program |
| `DATA` | 3 | Data |
| `SYSTEM` | 4 | A system file |
| `DESK_ACC` | 5 | A desk accessory |
| `APPLICATION` | 6 | An application |
| `APPL_DATA` | 7 | A document made by an application |
| `FONT` | 8 | A font |
| `PRINTER` | 9 | A printer driver |
| `INPUT_DEVICE` | 10 | An input driver |
| `DISK_DEVICE` | 11 | A disk driver |
| `SYSTEM_BOOT` | 12 | A boot file |
| `TEMPORARY` | 13 | A temporary file, removed at the next start |
| `AUTO_EXEC` | 14 | A program run automatically at start-up |

The structure of a file is `SEQUENTIAL` (0) or `VLIR` (1), a file made of records.

The deskTop uses the type to choose an icon and to decide what a double click does: an application is run, a document opens its application, and a desk accessory opens over the running program.

### Icons

A program's icon appears in the deskTop's file view. Drives get an icon of their own by kind: `DI_FLOPPY`, `DI_FLOPPY35`, `DI_HARD`, `DI_SD`, `DI_NET` and `DI_RAM`.

The finer details of a program's file header, such as its icon, author and class text, follow the GEOS layout and are given in the entry for `GetFHdrInfo` in Part 4.

## Writing a program

The smallest TIGER program is `Hello`, which ships in the source tree as `apps/hello.asm`. It is a program module that shows a dialog box and returns to the deskTop. This chapter builds on it.

### Hello TIGER

```
                include "geosregs.inc"
                include "geosconst.inc"
                include "module.inc"
                include "geosapi.inc"

                org     0
mod_start       fdb     M_SYNC          ; module header
                fdb     mod_end         ;   size, CRC included
                fdb     mod_name        ;   name (an offset)
                fcb     MT_PRGRM|ML_6809
                fcb     $81             ;   reentrant, revision 1
                fcb     0               ;   parity: filled in by mkmod.py
                fdb     app_start       ;   entry (an offset)
                fdb     256             ;   stack and data it needs
mod_name        fcs     "Hello"

app_start       leax    app_dlg,pcr
                stx     <r0
                jsr     DoDlgBox
                jmp     EnterDeskTop    ; give the pages back

app_dlg         fcb     DEF_DB_POS|1
                fcb     DBTXTSTR,16,20
                fdb     s_title
                fcb     DBTXTSTR,16,34
                fdb     s_line1
                fcb     OK,2,72
                fcb     0

s_title         fcb     BOLDON
                fcc     "Hello from TIGER"
                fcb     PLAINTEXT,0
s_line1         fcn     "Loaded as a module."

                fcb     0,0,0           ; CRC: filled in by mkmod.py
mod_end         equ     *
```

Three rules show in this program, and every TIGER program follows them:

- **A module header.** The program is an OS-9-style module, so the Kernal can check and load it anywhere.
- **Position independence.** The program is assembled at origin 0, so every label is an offset from the start of the module. Code reaches its own data with `,pcr` and the Kernal through the jump table. The pointers in a dialog or menu table are offsets, and the Kernal adds the module's base when it follows them.
- **A clean exit.** `EnterDeskTop` frees the program's pages and returns to the deskTop.

### Adding a window

Set the rectangle in `r2` to `r4`, point X at a title and call the UI Library:

```
                lda     #30
                sta     <r2L            ; top
                lda     #150
                sta     <r2H            ; bottom
                ldd     #40
                std     <r3             ; left
                ldd     #215
                std     <r4             ; right
                leax    s_win,pcr
                UI      UI_WIN
```

The program keeps the window record the `UI` macro refers to (`ui_rec`, `UR_SIZE` bytes).

### Adding a menu and the main loop

Point `r0` at a menu table and call `DoMenu`, as in the previous chapter. Then set the vectors you need (`appMain`, `mouseVector`, `keyVector`) and call `MainLoop`. MainLoop does not return: it calls your vectors as events arrive. A menu action quits the program by calling `EnterDeskTop`.

### Adding a file

Open a file with the GEOS file calls (`FindFile`, `OpenRecordFile`, `ReadRecord` and `WriteRecord`) and test the carry after each call. When one fails, hand the code in X to `ErrorBox` so the user sees a message instead of a number (see Appendix B).

### Rules for program authors

1. Never assume the machine. Read the screen's size from the system, and ask the managers what the machine can do.
2. Take memory from the Memory Manager. Do not use fixed addresses in the pool.
3. Use the jump table only. A program that follows these rules runs on both machines.

## Drawing and full-screen graphics

A program never reads or writes screen memory. It draws with the Kernal’s graphics routines (GEOS’s lines, rectangles, patterns, text and bitmaps) and with the Display manager’s calls. That lets TIGER draw on any screen the machine has, and lets a program written for the Color Computer 2 run unchanged on the Color Computer 3.

### Drawing from a program

Four calls move pictures in and out of the screen. They live in the Display Manager, one module that also holds TigerDraw; it loads on first use and is let go when the deskTop starts. Programs reach them through `IOCall` with the `DM` macro in `include/displib.inc`: `DM DM_BLIT`.

A picture is a buffer of 1-bit dots, its rows in order, each `r1L` bytes wide. Bit 7 is the left dot, and a set bit is black. Positions are in dots, with x in a word and y in a byte. A clip box in `r5` keeps a picture out of an area, such as the menu bar: it points to four bytes, the top and bottom lines and the left and right columns (the dot column divided by 8). With `r5` zero the whole screen is the box. A picture partly past the left or top edge draws its visible part.

- **DM\_BLIT** draws a buffer. Mode 0 copies it, mode 1 draws only its black dots, and mode 2 copies it through a mask, leaving the screen as it was where the mask is clear.
- **DM\_READ** copies a rectangle of the screen into a buffer, to save what a moving picture covers.
- **DM\_SCROLL** moves an area up or down by whole rows, and fills the rows it frees with the current pattern.
- **DM\_FILL** fills a rectangle with a pattern of your own, eight bytes, aligned to the screen as GEOS patterns are.

To bounce a card across the screen: DM\_READ what is under the card, DM\_BLIT the card in mode 2 with its mask and a clip box that avoids the menu bar, then DM\_BLIT the saved picture back before the next move. Part 4 gives each call’s registers.

### Full-screen graphics

A game, a paint program or a slide show may take the whole screen in a mode the machine offers. It still never sees screen memory: it asks the Display manager, draws through the same four calls, and gives the screen back.

1. `DM_MODES` returns the list of modes this machine has, so a program picks one that exists.
2. `DM_FULL` switches to a mode and returns a record of its width, lines, colours, bytes a row and size. It sets carry if the machine cannot show the mode.
3. Draw. While a full-screen mode is on, DM\_BLIT, DM\_READ, DM\_SCROLL and DM\_FILL draw in that mode, with buffers in its own packing (1, 2 or 4 bits a dot, as the screen holds them). DM\_FILL and DM\_SCROLL work in whole bytes. `DM_VSYNC` waits for the next frame, so movement does not tear, and `DM_PALETTE` sets the colours on a screen that has a palette.
4. `DM_GUI` brings back the deskTop, with the screen, the palette, the pointer and the menus as they were.

Whatever a program does, CLEAR+BREAK returns to the deskTop. A program should still call `DM_GUI` before it ends. On the Color Computer 2, the modes are the VDG’s RG2, CG3, RG3 and CG6. On the Color Computer 3, they are the GIME’s: 2 colours at 128 to 640 dots across, 4 colours at up to 640, and 16 colours at up to 320, at 192, 200 or 225 lines. A program must be ready for carry set, if a machine cannot show the mode.

**Two screens.** In a GIME mode a program can draw on one screen while the other shows. Add $80 to B for `DM_FULL`, draw, then call `DM_FLIP`: the finished picture is shown from the next frame. The screen you draw on next holds the picture before the one now shown, so redraw what moved in the last two pictures. Two screens take twice the memory. If `DM_FULL` answers carry set, ask again without the $80 and use `DM_VSYNC` instead.

### Drawing with a record: the Draw Library

The Draw Library follows X11’s idea. One record says how to draw: colors, line width, origin, clip box, font and style. Each call says only what to draw and where. Nothing is drawn outside the clip box or the screen, and the calls work on any of the deskTop’s screens.

1. Reserve `GC_SIZE` bytes for the record, point U at it and call `DR_INIT`. It is set to the whole screen, black on white, lines 1 dot wide.
2. Change what you need, such as `GC_FG` for the color or `GC_LW` for the line width.
3. Call `DR_FILL`, `DR_LINES`, `DR_TEXT` and the others, with a list of shapes in X and how many there are in B.

The library also keeps pictures in far memory, up to 1023 by 255 dots, and draws into them as on the screen. A stock 64K machine has none, so a program must be ready for carry set. The SDK’s `draw` example shows the start of all this.

### The video drivers

Program authors do not call the video driver; the Display manager does. It knows no screen of its own: it asks the driver to put, get, copy and fill pieces of rows. A new screen therefore needs a driver and no change to any program. Colors have numbers, 0 to 15 in EGA’s order, and `DM_COLOR` draws with them. A screen with fewer colors shows dots.

### How the interface is drawn

The windows, menus, dialog boxes and buttons are drawn from small scripts held in the theme, not from code. TigerDraw, a module that loads with the first box, runs them. A script is a GEOS graphics string with TIGER’s commands added: filled and framed boxes with rounded corners, lines, dots, circles, triangles, placed text, and tests that choose a picture for the screen in use. Four values passed by the caller let one script draw a button as wide as its label, a scroll bar’s thumb in its place, or a check box on or off. A theme can change the look of every control by changing its scripts. A theme is up to 512 bytes and holds up to 16 shapes: boxes, title bars, push buttons, check boxes, radio buttons, vertical and horizontal scroll bars, sliders, tabs, a window’s resize grip and pop-up menus. TIGER’s built-in theme is drawn from the TIGER Look Book; the earlier one stays as “Classic”, and themes made for earlier versions still work. The commands are listed in Part 4.

## Printing

A program never names a printer. It opens “the printer”, sends text and graphics rows, and closes it. The printer set in *Settings > Printer* decides what goes out. The calls are in the Print Library, a small module of its own, and are made with the `IO` macro.

| Call | In | Does |
| --- | --- | --- |
| `PR_OPEN` |  | Opens the printer. A = its model, B = its flags. Carry set and X = `DEV_NOT_FOUND` if no printer is set up |
| `PR_TEXT` | X = text, ended by 0 | Prints text. CR ends a line, and a line feed is added when the printer is set to need one |
| `PR_GFX` | X = 640 bytes | Prints 8 lines of 640 dots at 80 dots an inch, then moves the paper on 8 dots. A Text only printer leaves it out |
| `PR_PAGE` |  | Ends the page (a form feed) |
| `PR_CLOSE` |  | Puts the printer’s line spacing back as it was |
| `PR_DIMS` |  | A = the model, B = dots an inch across (80), X = dots across (640), Y = graphics rows a page (90, for 10 inches) |

The output calls return carry set and X = `DEV_TIMEOUT` when the printer stays busy for about 10 seconds, because it is off or out of paper. The None printer takes everything and sends nothing.

The graphics row is GEOS’s print buffer: 8 lines of 80 bytes, the top line first, with bit 7 of a byte its leftmost dot. A program that prints its screen or a page sends it 8 lines at a time. 640 dots at 80 an inch make 8 inches, as GEOS prints.

```
        IO      PR_OPEN
        bcs     noprinter
        leax    text,pcr
        IO      PR_TEXT
        leax    row,pcr         ; 640 bytes
        IO      PR_GFX
        IO      PR_PAGE
        IO      PR_CLOSE
```

The program `apps/prntest.asm` (Print Test) is a complete example.

## Large data: linear memory

A program that needs more data than the 64K map holds can use linear memory. It names a byte by a handle and one 24-bit position, and gets back an ordinary pointer. The code is a file the program includes, `apps/linmem.asm` (about 670 bytes), built on the Memory Manager’s calls, and the same source runs on every machine.

1. Call `lm_alloc` with the size in K. It returns a handle.
2. Call `lm_open` to tie a cursor, 9 bytes of the program’s own memory, to the handle.
3. Call `lm_ptr` with a position. X is the address, and D is how many bytes follow it in the same page.
4. Work through those D bytes, then call `lm_ptr` again for the next run.
5. When finished, call `lm_drop` on each cursor and `VMFree` on the handle.

A pointer is good until the next call on its cursor or on the cursor paired with it, or until any other Memory Manager call. Keep data that is used together close together. On a machine with room for one page at a time, two cursors far apart make TIGER move pages in and out at every turn.

A block of up to 128K uses extra RAM or a swap file. A larger block, up to 16MB, is kept in a temporary file on a HyFS hard drive. It reads as zeros until it is written, and the file is deleted when the last large block is freed or the program ends. A program may have four large blocks at once. This works on a stock 64K Color Computer 2 too. A program must still be ready for carry set, when there is no room. Part 4 lists the calls.

## Large programs: code in banks

A program can be larger than the memory it runs in. `tools/mkprog.py` divides an ordinary program, its source unchanged: a small part stays in the 64K, and the rest runs from the program’s own file. The same file runs on a stock 64K machine, a MOOH and a Color Computer 3, and needs no swap file. The deskTop is made this way.

```
make build/coco2/banks/chess.mod        # apps/chess.asm, divided
```

- **What stays in the 64K:** all data, code that runs in an interrupt or changes itself, branch tables, and anything the source names with `resident LABEL`. The tool finds these itself, and `--report` lists them.
- **What your source must do:** be position independent, as every module is, and let go of a page mapped with `VMMap` before the routine returns. An application should set `recoverVector` to a routine that draws its whole screen.
- **Speed:** a call from one piece to another takes about 1.5 ms on a stock 64K machine when both are in memory. Otherwise 2K is read from the drive. Menus, boxes and drawing show no difference. A loop that calls back and forth does, so keep it in one group of routines or name it `resident`.
- **Measuring:** a profile of a real run, `apps/NAME.prof`, tells the tool which routines to keep together. Make one for a program that thinks or draws much.

One application and one desk accessory can run in banks at a time. Libraries cannot yet. Leave a program that fits well as it is. The tool is in TIGER’s source, not in the SDK.

## Arithmetic: the Math Library

The Math Library gives every program real numbers: 5 bytes each, in Microsoft BASIC’s form, good to about 9 digits. It loads on the first call. Call it with the `MA` macro in `include/mathlib.inc`. X points at the first number, which is also where the answer goes, and Y points at the second:

```
        leax    total,pcr
        leay    price,pcr
        MA      MA_ADD          ; total = total + price
        bcs     toobig          ; carry set: X = the error
```

The numbers must not be in `a0` to `a9`, nor in `$2000` to `$3FFF` on a machine with more than 64K, because libraries run there.

## A text window: the Console

The Console is a text window for programs that talk in lines of text, such as a shell or a language. TigerSHELL uses it. A program includes `include/conlib.inc` and `apps/conlib.asm`, fills in a record with the window’s place and size, and calls `CN_OPEN`. It then writes with `CN_PUTS`, and passes keys to `CN_KEY`, which edits the input line, keeps a history and says when ENTER was pressed. `CN_MODE` chooses 32, 40 or 64 columns. A program that writes and then waits for something other than a line calls `CN_FLUSH` first.

## Windows of a program’s own

The window manager, new in 0.8.59, gives a program up to eight windows that can be moved and overlap. The program fills a record with the window’s size, title, menu and event routine, and calls `WM_OPEN`. From then on the system calls the event routine: to draw a part, for a key, for a press of the button, before the window closes. Draw the inside with the Draw Library only, using the record that the event brings. A few calls are not built yet, and Part 4 marks them.

**A window’s range.** A longer record (`WN_LEN2`) has a largest size as well as a smallest one, for the pointer and for maximizing. 0 means as large as the screen.

**The whole screen.** A program can let the user switch between its window and the whole screen, with CTRL+ENTER on a Color Computer 3 or CLEAR+ENTER on any machine (`KEY_FULL`, $8D).

1. Set `WEM_FULL` in the window’s events.
2. On `WE_FULL` with B = 1, call `DM_FULL` with a mode this machine has, and draw with the Display manager’s calls. If no mode will do, return with carry set, and it stays a window.
3. On `WE_FULL` with B = 0, the deskTop’s screen is back already. Do not call `DM_GUI`. `WE_DRAW` follows for every window.

While it has the whole screen, keys still come by `WE_KEY`, the button comes by `otherPressVec`, and `WM_BEGIN` answers `WIN_COVERED`. A program without windows looks for `KEY_FULL` among its keys and calls `DM_FULL` and `DM_GUI` itself.

## Scrolling

A program whose window shows part of something longer uses a view. It says how long the document is, and draws only the rows it is asked for. The view keeps the place, moves what is on the screen and gives the scroll bar its numbers. A document may have up to 8,388,607 lines, kept wherever the program likes. For now a program includes the code, `scrlib.asm`, which is in the SDK with a guide, `docs/scrolling.md`.

## Files by handles, and the terminal

Beside GEOS’s file calls, TIGER has a set that follows POSIX: open, close, read, write, seek, folders and pipes. A file, a pipe and the terminal are all handles, read and written with the same calls. Handles 0, 1 and 2 are the terminal, which understands VT100/ANSI codes. Names use `/`, and `HD0:/...` names another drive. Bytes are never changed on the way.

## The clipboard

Programs share one clipboard. A copy may be there in several kinds at once, the richest first and plain text last, and the program that pastes takes the best kind it knows. It holds up to 32,512 bytes. It stays when the program ends, but not when the computer is started again. For plain text, `clip_put` and `clip_get` in `clipstub.asm` are enough.

## Background tasks with the Scheduler

A program can start tasks that run beside it: printing, sound sequencing, or a long job done in small steps. The Scheduler runs them.

### How it works

The Scheduler is a module that the Kernal loads the first time a program calls `Sched` to start a task. Until then it takes no memory. The Kernal keeps two vectors and one call, so each machine can have a Scheduler of its own with the same calls.

The Color Computer 2's (and the Dragon's) Scheduler is cooperative:

- There are four tasks. While a task runs it has a page at the top of the pool as its stack.
- A task runs until it gives the processor back. Nothing interrupts it.
- The program's registers `r0` to `r15` are saved and restored around each pass. A task's own are not kept across a `Yield`.
- Tasks do not run inside a task's own dialog box.
- Without the module (a launch disk or a rescue disk), `Sched` returns carry set and no task runs.

### The Sched call

`Sched` is in TIGER's jump table. Put the function number in A:

| A | Function | Takes |
| --- | --- | --- |
| 0 | Spawn | X = the task's entry, Y = its name, B = its level. Returns the task's number in B |
| 1 | Yield | Gives the processor back |
| 2 | Exit | Ends the task |
| 3 | Sleep | B = the number of ticks to sleep |
| 4 | List | X = a table, B = its entries, A = an entry's size |
| 5 | Kill | B = a task's number |

A task that returns from its entry ends. Yield, Exit and Sleep called from the program itself return at once.

### A task's entry

Every Scheduler keeps these fields, which the Task Manager reads:

| Field | Meaning |
| --- | --- |
| `TR_STATE` | 0 free, 1 ready, 2 asleep |
| `TR_LEVEL` | 0 system, 1 manager, 2 program |
| `TR_NAME` | The task's name |
| `TR_CPU` | The ticks it has run |

The rest of an entry belongs to the Scheduler.

### Writing a good task

Work in small steps, such as one sector or one buffer, and call `Yield` between them. A click is then answered within a frame. A task that never yields makes the whole system seem stuck, and SHIFT+CLEAR+BREAK is the only way out.

## Drivers

**The driver standard.** Since 0.8.51 a driver can come in two parts that find each other by name. The low part talks to the hardware and stays small, about 1K. The full part has the settings, the name and the slow work, runs in far memory and never touches a hardware port. The names are `Class.Name`, such as `Display.GIME`. The display driver uses the standard now, and new drivers should be written to it. It is in `docs/driver-standard.md` in TIGER’s source.

A driver is a module that connects one manager to one piece of hardware. Drivers are loaded when they are needed, so the Kernal core stays small. This chapter describes disk drivers, the kind that exist today.

### Boot driver and the other drivers

Every drive starts on the boot driver, which sits in the driver area at the end of the Kernal. It is built into the boot image: the floppy driver, or the DriveWire driver. Other drives' drivers are files in the System folder. The Drivers module loads them at start-up when a drive's kind names one, once for all the drives that use it. The kinds are:

| Kind | Driver |
| --- | --- |
| `DVK_FLOPPY` | The floppy controller |
| `DVK_DW` | DriveWire |
| `DVK_BECKER` | Becker port |
| `DVK_IDE` | IDE and CompactFlash |
| `DVK_HDIMG` | A hard drive image |
| `DVK_SDC` | The CoCo SDC |
| `DVK_MOOH` | The MOOH's SD card |
| `DVK_VHD` | An emulator's virtual hard disk |
| `DVK_PSG` | RAM0, the CoCoPSG's RAM disk |

Kinds 8 to 15 are RAM disks, and a RAM disk uses only real RAM. The kind is the high four bits of the drive's type.

### The interface

A disk driver starts with a table of jump entries, defined in `include/drvif.inc`:

| Offset | Entry | Does |
| --- | --- | --- |
| 0 | `DV_INIT` | Start-up and warm start: sets the hardware to a known state |
| 3 | `DV_ON` | The current drive selected and running |
| 6 | `DV_OFF` | The current drive stopped |
| 9 | `DV_LIM` | B = how many tracks the drive has (0: none) |
| 12 | `DV_RW` | Reads or writes one sector. Carry set and X = the error |
| 15 | `DV_NEWDISK` | GEOS's NewDisk |
| 18 | `DV_WTRACK` | Writes a track (Format). `INCOMPATIBLE` if it cannot |
| 22 | `DV_FLAGS` | `DVF_RBACK`: the Kernal reads a sector back to check a write |
| 23 | `DV_NAME` | The driver's name, ended by 0 (System Info shows it) |

`DV_RW` takes the track and sector, or the logical sector number, in registers and the sector's buffer in `r4`. Setting a nonzero write flag makes it a write.

### Rules for a driver

- **A module.** Give it a module header of type `MT_DRIVR`, with its class (`MC_DISK` for a disk) and the lowest Kernal version it works with. An old driver then never loads into a newer Kernal by mistake.
- **Position independent.** A driver is loaded into pages of its own wherever there is room. It calls the Kernal with `JSR`, never with `LBSR`. The build assembles it at two addresses and checks that the bytes are the same.
- **Work through the manager.** A disk driver reads and writes sectors only. The I/O Manager handles names, volumes and file systems above it.

A new driver is a file in the System folder, and the Drivers module learns of it from the drive's kind in TIGER Prefs.

A disk driver receives the sector as `dv_alsn`, the volume's sector plus the drive's partition start (TIGER 0.747). Use `dv_alsn`, never `dv_lsn`, for the address sent to the hardware.

## Building

TIGER and its programs are built with `make` from the source tree.

### What you need

- LWTOOLS (`lwasm`), the 6809 assembler.
- Python 3, for the build tools. Pillow is needed for screen renders.
- A Color Computer emulator such as XRoar to try the result.

### Building the system

```
make                 # Color Computer 2 build: build/coco2/tiger.dsk
make TARGET=3        # Color Computer 3 build: build/coco3/
make tests           # build the disks and run the simulator tests
make release         # the launch disks and the release files
```

The default result is the 720K development disk. Boot it with the `DOS` command from Disk BASIC.

### Building a program

A program is assembled with `lwasm --6809` at origin 0, with `include/` on the include path, so that every label is an offset from the module's start. Then `tools/mkmod.py` fills in the module's header parity and its 24-bit CRC. Without them the Kernal will not load the module.

Programs are built without the option that lets a missing name pass, so a call that is not in the public API is an error at build time.

### Useful tools

| Tool | Does |
| --- | --- |
| `tools/mkmod.py` | Fills in a module's parity and CRC |
| `tools/piccheck.py` | Checks a module is position independent |
| `tools/mkdsk.py`, `tools/mkhdd.py` | Build disk and hard drive images |
| `tools/mkkimg.py` | Builds the Kernal's boot image |
| `tools/sim6809.py` | A 6809 simulator for tests without an emulator |

The tests load the Kernal and a module into the simulator and call each entry through the jump table.

### The TIGER SDK

You do not need TIGER’s source to write a program for it. Each release has an SDK, `tiger-0.8.82-sdk.zip` for this one, with the headers, the module builder, a tool that puts a program on a TIGER disk, and a guide. You need `lwasm`, Python 3 and `make`.

```
cd examples/hello
make                              # hello.mod
make disk DISK=~/TIGEROS.DSK      # a copy of that disk with Hello on it
make run  DISK=~/TIGEROS.DSK      # the same, then the emulator
```

| Example | Shows |
| --- | --- |
| `hello` | The smallest program: a dialog box |
| `counter` | A full application: menu bar, keyboard, pointer, MainLoop |
| `draw` | The Draw Library: a drawing record, shapes and text, an origin and a clip box |
| `bigmem` | Linear memory: more data than the 64K holds, and what to do when there is no room |
| `today` | A desk accessory |
| `virtualhd` | A disk driver for the simplest hardware there is |
| `ide` | A disk driver for real hardware: finding it, waiting, trying again |

The examples are CC0, so copy from them freely. `tigerpub.inc` holds the system variables a program may use. Anything not in it may move between versions. Linear memory is in the SDK as \`include/linmem.asm\`. The Console’s files are not in it yet; take them from TIGER’s source. `drvtest.py` tests a disk driver on the PC.

## Licensing and your programs

You may use any licence you like for your own program that runs on TIGER, closed source included. Nothing in TIGER's licence stops that.

### How TIGER is licensed

| Part | Licence |
| --- | --- |
| The Kernal, managers, drivers, system programs and tools | GPL-2.0-or-later, with the TIGER program exception |
| The UI Library, the Toolkit, the `include/` headers, start-up code, macros and jump-table stubs | LGPL-2.1-or-later, with the TIGER static-linking exception |
| Sample code in this manual | CC0-1.0 |
| Manuals, help files, release notes and design documents | CC BY-SA 4.0 |
| Fonts in `fonts/ofl/` | OFL-1.1 |

The copyright holder is "The TIGER contributors". Each source file names its licence in an SPDX line at the top.

### The two exceptions

- **The program exception.** A program that runs on TIGER and uses it only through its documented interfaces (the Kernal jump tables, the system calls and the definitions in `include/`) is not a derivative work of TIGER because of that use. Its author may distribute it under any licence terms. The exception does not cover copying other TIGER source code into a program, and the output of TIGER's tools is not covered by TIGER's licence.
- **The static-linking exception.** You may link a program with the TIGER libraries, headers, macros and start-up code, statically or at run time, and distribute the result under terms of your choice. Changes you make to the libraries themselves stay under their licence.

### What this means for you

- You can sell a program for TIGER, or give it away, and keep its source private.
- If you change the Kernal, a manager or a driver and distribute it, that change is under the GPL.
- If you copy TIGER's source code into your program, the program is under the GPL too.

This manual is licensed CC BY-SA 4.0. Its sample code is CC0, so you can copy it into your own work freely. The full text of every licence is in `LICENSES/`.

# Part 4: API reference

Part 4 lists every call TIGER provides, each in the same entry, exit and error format, with an example.

## How to read an entry

Each call is described in the same way, in the style of the OS-9 system-call entries:

- **Name and purpose:** the call's name and what it does in one line.
- **Entry:** the registers and variables the call reads. A register not listed is not used.
- **Exit:** the registers the call returns, and which are kept.
- **Errors:** what a failure looks like. Carry set means the call failed, and X holds the code. This is so for GEOS calls and for the library calls (`IOCall`, `UICall` and the Font and Sound calls) alike. Carry clear means the call worked. A call that cannot fail promises nothing about the carry. Codes are in Appendix B.
- **Notes:** anything else a programmer needs to know.

Registers `r0` to `r15` are the GEOS pseudo-registers in the direct page, in 6809 order (high byte first). `rNL` and `rNH` are the low and high bytes of `rN`. If the library behind a call cannot be loaded, the call returns carry set and the error in X, having done nothing.

## Kernal calls and the jump tables

A program calls the Kernal only through two fixed jump tables.

| Table | Address | Holds |
| --- | --- | --- |
| GEOS | `$9810` | The GEOS calls, in GEOS's order |
| TIGER | `$9A10` | TIGER's own calls, appended in order and never reordered |

Each entry is three bytes. Call it with `JSR name`. The names are defined in `geosapi.inc`.

### TIGER's own calls

These are listed in `tools/tiger_jumptable.txt`. Their order is fixed.

| Group | Calls |
| --- | --- |
| Files and folders | `DupFile`, `Get1stDirEntry`, `GetNxtDirEntry`, `SetCurDir`, `GetCurDir`, `MakeDir`, `MoveFile`, `DirSeek`, `ReadLSN`, `WriteLSN`, `WriteTrack`, `DiskStamp` |
| Virtual memory | `VMInfo`, `VMAlloc`, `VMFree`, `VMMap`, `VMUnmap`, `VMSync`, `VMPage`, `VMLoadVLIR`, `VMBlock`, `SwapScan`, `VGetByte`, `VPutByte`, `VRead`, `VWrite`, `VFlush` |
| Sliding text | `SWOpen`, `SWRead`, `SWInsert`, `SWDelete`, `SWPack`, `SWLoad` |
| Display | `ArtPhase`, `ShowPage`, `VidSettings`, `VidApply`, `VidModes`, `VidFull`, `VidGUI`, `VidPhase`, `PutWrap`, `TitleBar`, `RoundBox`, `TigerDraw` |
| Libraries | `UICall`, `IOCall` |
| Input | `InpApply`, `KeyDriver` |
| Timing | `AddTicks` |
| Programs and tasks | `UpperMap`, `ATask`, `ARun`, `Sched` |
| Errors | `ErrorBox`, `ErrorText` |
| Toolkit module | `SaveFontData`, `RestoreFontData`, `EraseCharacter`, `GetPattern`, `SetUserPattern`, `Bell`, `CopyLine`, `CopyScreenBlock`, `CopyFullScreen`, `GetScreenLine`, `PutScreenLine`, `GetPathname`, `DownDirectory`, `UpDirectory`, `GoDirectory`, `DeleteDir`, `FdFTypesInDir`, `FndFilinDir` |

`MakeSubDir` is a second name for `MakeDir`.

The Toolkit calls live in a module that the Kernal loads the first time a program makes one of them, and lets go at `EnterDeskTop`. In them, `U` and `Y` are kept and an error is carry set with the code in X. If the module cannot be loaded the call returns `FILE_NOT_FOUND` or `INSUFF_SPACE`.

### ErrorBox

**Purpose:** show an error to the user in words.

**Entry:** X = the error code exactly as a call returned it. Y = what it concerns (a name ended by 0) or 0.

**Exit:** the user has pressed OK.

**Notes:** the box shows the message, then the name, then the number and its name, such as `Error 13 (DEV_NOT_FOUND)`. If the "Error Messages" module cannot be loaded, the box shows the number alone.

### ErrorText

**Purpose:** get an error's message as one line.

**Entry:** X = the error code. U = an 80-byte buffer.

**Exit:** the message in the buffer. Carry set means only the text "Error 13" was available.

### Sched

See the Scheduler section of this part.

## Display Manager and Toolkit

The graphics, text, menu, icon and dialog calls are GEOS's, at their GEOS jump table addresses. The UI Library adds TIGER's windows, buttons and lists. Part 3, "Windows and menus", describes how to use them.

### UI Library calls

The calls are made with the `UI` macro, which loads the window record into U, calls `UICall` and follows it with a function byte. The result comes back in A and the carry.

| Call | Entry | Does |
| --- | --- | --- |
| `UI_WIN` | r2L, r2H = top and bottom, r3, r4 = left and right, X = title | A rounded window with a shadow, a title bar and a close box |
| `UI_FRAME` | as `UI_WIN` | The same without a title bar |
| `UI_TITLE` | X = the title | The title bar and close box again |
| `UI_INCLOSE` |  | Carry set if the pointer is on the close box |
| `UI_INRECT` | r2 to r4 | Carry set if the pointer is in the rectangle |
| `UI_BTN` | r2 to r4 | A rounded button with a shadow |
| `UI_INV` | r2 to r4 | A rounded button, inverted inside its corners |
| `UI_LBTN` | r2 to r4, X = label, B = state | A small labelled button. Bit 0 chosen, bit 1 unavailable |
| `UI_BUTTON` | X = left (a multiple of 8), A = top, Y = label, B = 1 for the default | The Kernal's dialog button |
| `UI_PAIR` | A = top, X = left label, Y = right label | A Cancel and OK pair, placed by the UI's rule |
| `UI_PAIRHIT` |  | After a click: A = 1 the left button, 2 the right, 0 neither |
| `UI_STATUS`, `UI_STCLR` |  | The status line along the window's bottom, or cleared |
| `UI_PAGER` | A = position, B = the last | The scroll bar |
| `UI_PGHIT` |  | After a press: A = the position asked for, or `$FF` for none |
| `UI_PBOX` | X = a line, Y = a second line or 0 | The standard progress box |
| `UI_PBAR` | X = done, Y = the total, A = pattern | Fills the progress bar |
| `UI_RADIO` | A = top row, X = x (a multiple of 8), B = 0 off, else on | A radio button |
| `UI_SPIN` | A = top row, X = x (a multiple of 8) | A spinner's up and down arrows |
| `UI_PATH` | r2 to r4, X = path, Y = label (0 for an up arrow) | The "where am I" line |
| `UI_CLOCK` | D = the clock's left column | Draws the clock |

The list calls (`UI_LIST`, `UI_LROWS`, `UI_LROW`, `UI_LSEL`, `UI_LHIT`, `UI_LSCROLL`) take a list's record in U, made with the `UIL` macro.

**Drop-down lists.** A closed box shows the chosen entry, and opens a list when it is pressed. The list opens upward if there is no room below, and has a scroll bar only when it needs one. The record is a list’s record and one byte more (`UD_SIZE`, 15 bytes), in U.

| Call | In | Does |
| --- | --- | --- |
| `UI_DROP` | U = the record | Draws the closed box, 13 rows high |
| `UI_DHIT` | U = the record, on a press or a release | A = 0: not the list’s. 1: chosen, B = the entry. 2: the list dealt with it |
| `UI_DKEY` | U = the record, A = a key | Answers as `UI_DHIT`. UP and DOWN choose, ENTER opens and takes, BREAK closes with the choice as it was |

While a list is open, give it every press, release and key first. Set `recoverVector` to redraw your screen, in case there is no memory to keep what the list covers. A list in a window of the window manager has not been tried yet. The SDK’s `docs/drop-down-lists.md` shows the record.

### Display manager calls

Made with the `DM` macro (`JSR IOCall` followed by the function byte), from `include/displib.inc`. Every register is kept and carry is clear on success. A picture is 1 bit a dot, its rows in order, each `r1L` bytes wide, bit 7 the left dot, a set bit black. In a full-screen mode the buffers use that mode’s own packing.

| Call | Number | In | Does |
| --- | --- | --- | --- |
| `DM_BLIT` | 96 | X = buffer, `r1L` = width in bytes, `r1H` = height, `r3` = x (dots, signed), `r2L` = y, B = mode, U = mask buffer (mode 2), `r5` = clip box or 0 | Draws the buffer. B = 0 copies, 1 draws the black dots only, 2 copies through the mask. B bit 7: `r2L` is signed and what is above line 0 is not drawn |
| `DM_READ` | 99 | X = buffer, `r1L`, `r1H`, `r3`, `r2L` as DM\_BLIT, B bit 7 as DM\_BLIT | Copies that part of the screen into the buffer. Outside the screen it reads white |
| `DM_SCROLL` | 102 | `r2L`/`r2H` = top and bottom lines, `r3`/`r4` = left and right dots (`r3` AND 7 = 0, `r4` AND 7 = 7), A = rows (+ up, − down) | Moves the rectangle. The rows left are filled with the current pattern (SetPattern) |
| `DM_FILL` | 105 | `r2L`/`r2H`, `r3`/`r4` = the rectangle (as Rectangle), X = 8 bytes | Fills the rectangle with your own 8 x 8 pattern, aligned to the screen |
| `DM_FULL` | 108 | A = mode (0 to 3: RG2, CG3, RG3, CG6, with B = the colour set; $10 to $24: a GIME mode, with B = lines: 0 for 192, 1 for 200, 2 for 225) | Starts a full-screen mode. X = its record. Carry set if this machine cannot show it (X = the error) |
| `DM_GUI` | 111 |  | Back to the deskTop |
| `DM_PALETTE` | 114 | A = 0 to 15 with B = an RGB code (R1 G1 B1 R0 G0 B0); or A = $FF with X = 16 codes | Sets the colours of a full-screen mode. Carry set if it has no palette |
| `DM_FLIP` | 117 |  | Two screens (DM\_FULL with $80 added to B, a GIME mode only): shows the one drawn on from the next frame, and drawing goes to the other. Waits for the frame. Carry set, X = INV\_PARAM: only one screen |
| `DM_MODES` | 120 |  | X = a buffer, D = its size (169 is enough): the list of this machine’s modes is copied into it. Carry set, X = the error |
| `DM_VSYNC` | 123 |  | Waits for the next frame |
| `DM_COLOR` | 126 | r2L/r2H, r3/r4 = a rectangle, A = a color (0 to 15) or a role (DMC\_), B = 0 an area, 1 a line, 2 the text from now on (X = the color behind it, or $FFFF for none) | Draws in color on the deskTop’s screens. After B = 2, put the text back with A = 0, X = 15. Carry set in a full-screen mode |

DM\_FULL’s record is read with these offsets: `DMR_MODE` 0, `DMR_WIDTH` 1 (2 bytes, dots), `DMR_LINES` 3 (2), `DMR_COLS` 5 (2, 4 or 16), `DMR_BPR` 6 (2, bytes a row) and `DMR_BYTES` 8 (2, the screen’s size). It holds no addresses.

### Draw Library calls

Made with the `DRAW` macro, from `include/draw.inc`. U = the drawing record for every call. Places are signed 16-bit dots from the record’s origin. In a list, X = the shapes one after the other and B = how many. Registers are kept except where one is returned. Carry set: X = the error.

| Call | In | Does |
| --- | --- | --- |
| `DR_INIT` |  | Fills the record: the whole screen, black on white, 1 dot |
| `DR_LINES` | X = points, B | Joined lines |
| `DR_SEGS` | X = pairs of points, B | Separate lines |
| `DR_RECTS` | X = boxes, B | Outlines |
| `DR_FILL` | X = boxes, B | Filled boxes |
| `DR_POLY` | X = points, B (34 at most) | A filled polygon |
| `DR_ARCS`, `DR_FARCS` | X = arcs, B | Arcs as a line, or filled |
| `DR_TEXT` | X = text, B = its length (0: to a 0 byte), Y = a point | Text, its left end on the base line |
| `DR_WIDTH` | X = text, B = its length | D = its width in dots |
| `DR_NUMBER` | X = a number, Y = a point, B = PutDecimal’s bits and width | A number |
| `DR_COPY` | X = a `CP_` record | Copies a part of the screen or of a picture |
| `DR_IMAGE` | X = an `IM_` record | Draws the program’s own bytes, 1 bit a dot |
| `DR_CLEAR` | X = boxes, B | Boxes in the background color |
| `DR_NEWPIC` | X = width, Y = height, B = bits a dot (0: the screen’s) | A = a new picture in far memory, white. Carry set on a stock 64K |
| `DR_FREEPIC` | A = the picture | Lets it go |

The record’s fields are `GC_FUNC` (`GXF_COPY` or `GXF_INVERT`), `GC_FG`, `GC_BG` ($FF: none), `GC_LW`, `GC_PIC` (0: the screen), `GC_X`, `GC_Y`, `GC_L`, `GC_R`, `GC_T`, `GC_B`, `GC_FONT` and `GC_STYLE`. The calls are not for background tasks or full-screen modes.

### Window manager calls

Made with the `WM` macro, from `include/winlib.inc`. A = the window’s handle, 1 to 8.

| Call | In | Does |
| --- | --- | --- |
| `WM_OPEN` | X = a `WN_` record | Opens a window in front. A = its handle |
| `WM_CLOSE` | A | Closes it without asking. When the last one closes, the program ends |
| `WM_DIRTY` | A, B = 0 all, 1 the part in r2L, r2H, r3, r4 | Asks for that part to be drawn again |
| `WM_BEGIN`, `WM_END` | A | Lends a drawing record in X, and takes it back. Carry set, X = `WIN_COVERED`: use `WM_DIRTY` |
| `WM_GET` | A, X = a `WS_` record | Fills it with the window’s place, size and state |
| `WM_SET` | A, B = a `WSET_` field, X = the value | Changes the title, menu, size, place or state |
| `WM_NEXT` | A = 0 the front one, else a window | A = the next one back, 0 for no more |
| `WM_AREA` |  | r2 to r4 = the room for windows, A = `WC_` bits |
| `WM_METRICS` | X = a `WT_` record | Fills it with the sizes of title bars and menus |
| `WM_FULL` | A = a window, B = 1 the whole screen, 0 its window, 2 the other one | Switches, as CTRL+ENTER does. Carry set: the window has no WEM\_FULL, or its program said no |
| `WM_POPUP` | X = a menu table | Not built yet |

The event routine is called with A = the event, X = its record and Y = the window’s own value. The events built so far are `WE_DRAW`, `WE_RESIZE`, `WE_PRESS`, `WE_RELEASE`, `WE_KEY`, `WE_CLOSE` (carry clear to let it close), `WE_FRONT`, `WE_BACK`, `WE_HIDDEN`, `WE_SHOWN` and `WE_MOVE`.

`WE_FULL` comes to a window with `WEM_FULL`: B = 1, take the whole screen; B = 0, the deskTop’s screen is back (Part 3, “Windows of a program’s own”).

### Scrolling calls

Made with the `SCRL` macro, from `include/scroll.inc`. U = the view’s record. B:X = a 24-bit line number.

| Call | In | Does |
| --- | --- | --- |
| `SCRL_OPEN`, `SCRL_ALL` |  | Starts the view, or draws all of it again |
| `SCRL_TO`, `SCRL_BY` | B:X = a line, or a signed number of lines | Goes there, or that far |
| `SCRL_DO` | A = an action, `SCRLA_UP` to `SCRLA_BOTTOM` | Line, page, start or end |
| `SCRL_SHOW` | B:X = a line | Scrolls only as far as needed to show it |
| `SCRL_DOCLEN` | B:X = the new length | The document has changed its length |
| `SCRL_ROLL` | A = rows, X = the first and last row | Moves rows inside the view, as a terminal does |
| `SCRL_REDRAW` | X = the first and last row | Asks for those rows again |
| `SCRL_BAR` |  | A = the position, B = the last, for `UI_PAGER` |
| `SCRL_HIT` | A = `UI_PGHIT`’s answer | Scrolls to where the bar was clicked |

`SCRL_TO`, `SCRL_BY`, `SCRL_DO`, `SCRL_SHOW`, `SCRL_DOCLEN` and `SCRL_HIT` answer A = 1 when the place moved, and the scroll bar must then be drawn again.

### TigerDraw

TigerDraw draws the interface from the scripts in the theme (Part 3, “How the interface is drawn”). It is called with the script number in A (TDS\_BOX 0, TDS\_GREY 1, TDS\_FOCUS 2; a theme holds up to 8), the script’s flags in B, the box’s top and bottom rows in `r2L` and `r2H`, its left and right columns in `r3` and `r4`, and four caller values P0 to P3 in `r5L`, `r5H`, `r6L` and `r6H`. B’s bits 5 to 7 are set by TigerDraw itself, and name the screen: black and white, or artifact colour of one phase or the other.

A rectangle in a script is four bytes, x0, y0, x1, y1. Each is measured from an edge of the box: bit 7 clear is from the left or top, set is from the right or bottom, and bits 0 to 6 are a signed offset. Offsets $40 to $43 mean P0 to P3.

| Code | Name | Then | Does |
| --- | --- | --- | --- |
| 0 |  |  | End of the script |
| 1 to 10 |  |  | GEOS’s graphics string commands |
| 11 | `TD_RECTS` | n, n rectangles | Fills each with the pattern |
| 12 | `TD_FRAME` | rectangle, line byte | Draws its frame ($FF solid, $AA dotted) |
| 13 | `TD_GREY` | rectangle, 2 masks | Greys what is there, one mask for even rows and one for odd |
| 14 | `TD_IF` | mask, skip | Skips the next `skip` bytes unless a flag in the mask is set |
| 15 | `TD_CALL` | n | Runs script n, then goes on |
| 16 | `TD_INVERT` | rectangle | Inverts it |
| 17 | `TD_BITMAP` | x, y, w, h, picture | Draws a 1-bit picture |
| 18 | `TD_BOX` | rectangle, radius, fill, frame | A box with rounded corners, in one pass |
| 19 | `TD_LINE` | x0, y0, x1, y1, ink | A line |
| 20 | `TD_PSET` | x, y, ink | A dot |
| 21 | `TD_POLY` | n, ink, n points | Lines joining the points in turn |
| 22 | `TD_CIRCLE` | x, y, d, fill, frame | A circle, at most 31 dots across |
| 23 | `TD_TRI` | x, y, s, dir, ink | A filled triangle s rows deep, pointing up, down, left or right |
| 24 | `TD_TEXT` | x0, y, x1, mode, string, 0 | Text in the current font, from x0, centred or ending at x1 |
| 25 | `TD_MEASURE` | n, pad, string, 0 | Sets Pn to the string’s width plus twice the padding |
| 26 | `TD_PARAM` | n, value | Sets Pn to a value |
| 27 | `TD_PADD` | n, m | Pn = Pn + Pm, at most 255 |
| 28 | `TD_IFP` | n, skip | Skips the next `skip` bytes unless Pn is not 0 |

The list grows by adding codes at the end, and never by changing one. A button as wide as its label is `TD_MEASURE 0, 4, "Cancel", 0`, then `TD_BOX` with its right edge at P0.

### Font Library calls

A font is named as GEOS names it: an ID word equal to the font's number times 64 plus its point size. These calls are made with the `FONT` macro. They do not keep `r0` to `r15` when they read the disk.

| Call | Entry | Does |
| --- | --- | --- |
| `FN_USE` | D = a font's ID word | Makes that font current. Carry set if it cannot be had; the system font stays current |
| `FN_DROP` |  | Gives the fonts held back to the pool and makes the system font current |
| `FN_FIND` | r0 = a font's file name | D = its ID word for size 0. Carry set: none |
| `FN_LIST` | X = room for names, U = room for ID words | A = how many fonts. Names are 17 bytes each, ID words 2 |
| `FN_SIZES` | D = an ID word, X = 16 bytes | The point sizes its file holds. A = how many |
| `FN_HAVE` | D = a font | Carry clear if the font is held |

Reading a font opens its record file, and only one is open at a time. A record file the program had open is closed.

## I/O Manager

The file calls are GEOS's (`FindFile`, `OpenRecordFile`, `ReadRecord` and the rest) plus TIGER's own folder and sector calls in the Kernal jump tables. The calls below are the I/O Library's. Call them with the `IO` macro, which assembles a `JSR IOCall` followed by a function byte. Every register goes in as the caller left it. An error is carry set with the code in X.

### Devices

**IO\_DEVFIND:** find a device.

- *Entry:* B = 0: X = a name ended by 0 or by a colon (a legacy letter, a short name such as `HD0`, or a volume's name). B = 1: X = a disk ID.
- *Exit:* A = the device number. X = its descriptor.
- *Errors:* carry set, X = `DEV_NOT_FOUND`, also when there is no device table.

**IO\_DEVINFO:** bring a device's descriptor up to date.

- *Entry:* A = a device number.
- *Exit:* X = its descriptor, with a disk's first sector read again. Y = its volume name (ended by 0).

**IO\_DEVLIST:** walk the devices in use.

- *Entry:* A = where to start.
- *Exit:* A = the next device in use. X = its descriptor.
- *Errors:* carry set: no more.

### Printing

These calls, in the Print Library (a small module of about 7 pages, from TIGER 0.785), print through the printer set in Settings. Part 3 explains them and gives an example. Errors: carry set and X = `DEV_NOT_FOUND` (no printer set up) or `DEV_TIMEOUT` (the printer stayed busy for about 10 seconds).

| Call | In | Out |
| --- | --- | --- |
| `PR_OPEN` |  | A = the printer’s model, B = its flags |
| `PR_TEXT` | X = text, ended by 0 | CR ends a line |
| `PR_GFX` | X = 640 bytes (8 lines of 640 dots, 80 bytes a line) | Printed at 80 dots an inch |
| `PR_PAGE` |  | The page out |
| `PR_CLOSE` |  | Line spacing put back |
| `PR_DIMS` |  | A = model, B = dots an inch (80), X = dots across (640), Y = graphics rows a page (90) |

### Memory for copying

**IO\_GETMEM:** take memory for a copy's passes.

- *Entry:* A = the most base memory to take (pages equal sectors). B = the most virtual memory (8K pages of 32 sectors). X = two drives whose swap files must not be used, or `$FF` for none.
- *Exit:* D = the sectors a pass holds. Carry set: none was available.
- *Notes:* virtual memory is asked for first, then base memory, leaving a margin. A swap file on a floppy is not counted. If a swap file is on one of the two drives, no swap file is used at all.

**IO\_FREEMEM:** give all of it back.

**IO\_RDSEC:** read a sector into a slot.

- *Entry:* D = a slot of the pass (0 to `IO_GETMEM`'s D minus 1). Y = a sector of the open disk.
- *Errors:* carry set with X = the error. X = 0 means virtual memory had no room, so the pass ends at this slot and nothing is wrong.

**IO\_WRSEC:** write a slot to a sector.

- *Entry:* D = a slot. Y = a sector of the open disk.
- *Errors:* carry set, X = the error.

**IO\_OPEN:** select a drive and open its disk.

- *Entry:* A = a drive.
- *Errors:* carry set, X = the error.

### The registry

The registry holds named settings, called `Section/Key` (1 to 31 characters), with values of 0 to 128 bytes. It is the file "TIGER Registry" in the System folder of the system drive, when that is not a floppy. DeleteFile, RenameFile and MoveFile refuse it. When TIGER was started from a recovery floppy there is no registry, and the calls return carry set with `FILE_NOT_FOUND`. The calls keep the current drive and never touch an open record file.

**IO\_RGET:** read a value.

- *Entry:* X = a name. Y = a buffer. B = the most bytes to copy.
- *Exit:* B = the value's whole length, with at most B bytes copied.
- *Errors:* carry set, X = `FILE_NOT_FOUND` for no such key, or another error.

**IO\_RSET:** set a value.

- *Entry:* X = a name. Y = the value. B = its length (0 to 128).
- *Notes:* nothing is written if the value is unchanged.
- *Errors:* carry set, X = `INSUFF_SPACE` if the registry is full or a name or value is too long.

**IO\_RDEL:** remove a key.

- *Entry:* X = a name.
- *Errors:* carry set, X = `FILE_NOT_FOUND`.

**IO\_RLIST:** list keys.

- *Entry:* X = the start of names (such as `Sound/`, or an empty string for all). Y = a 32-byte buffer. B = which key (0 the first).
- *Exit:* the B-th key's name in the buffer.
- *Errors:* carry set, X = `FILE_NOT_FOUND`: no more.

**IO\_RMAKE:** make an empty 2K registry if the system drive has none.

**IO\_RSYNC:** write TIGER Prefs' settings, as the Kernal holds them, into the registry by name.

## Memory Manager

A program asks the Memory Manager for room. The calls below are in TIGER's jump table. The 6809 cannot stop a program that touches memory that is not there, so a program owns virtual pages and asks for one to be put in a window when it needs it. The Memory Manager keeps track of where each page is. A page is 8K.

**VMAlloc:** make a block of virtual pages.

- *Entry:* A = the number of pages.
- *Exit:* X = a VM handle.
- *Errors:* carry set: no room.

**VMFree:** give a block back.

- *Entry:* X = a handle.

**VMMap:** put a page in a window.

- *Entry:* X = a handle. A = the page. B = the window.
- *Exit:* Y = the window's address. The page is locked there.
- *Notes:* always use the address returned. Never assume a fixed one.

**VMUnmap:** let a page go.

- *Entry:* B = the window. A = 0 if the page is unchanged, 1 if it was changed.
- *Notes:* the page may move to a slower tier later. An unchanged page backed by a file is simply dropped and read again.

**VMInfo:** report real RAM and extended RAM.

- *Exit:* the total, used and free amounts of each.

**Small pages:** `VMAlloc` with bit 7 of A set makes 1 to 64 pages of 2K instead of 8K. They fit on a stock 64K machine where an 8K page finds no room. The stream calls and the sliding text do not take small pages.

**VMFlush:** write a file-backed handle’s changed pages to its file.

- *Entry:* A = the handle.
- *Notes:* a mapped page counts only for the changes an earlier `VMUnmap` reported. On memory with no file behind it, the call does nothing.

**VMAllocW, VMMapW, VMUnmapW:** the same work for large blocks, in pages of 512 bytes.

| Call | Entry | Exit |
| --- | --- | --- |
| `VMAllocW` | X = pages of 512 bytes (1 to 32,752) | A = the handle |
| `VMMapW` | A = the handle, X = the page | Y = the page’s address |
| `VMUnmapW` | A = the handle, X = the page, Y = 0 unchanged or 1 changed |  |

*Errors:* carry set, X = the code. Most programs use linear memory instead of these calls.

### Linear memory

These are routines a program includes from `apps/linmem.asm`, not calls in the jump table (Part 3, “Large data: linear memory”). U points at a cursor. B:X is a 24-bit position: B holds bits 16 to 23 and X the rest. Carry set means an error, with the code in X. `r0` to `r4` may change.

| Routine | Entry | Exit |
| --- | --- | --- |
| `lm_alloc` | D = the size in K (1 to 16,376) | A = a handle |
| `lm_open` | U = a cursor (9 bytes), A = the handle, X = another cursor or 0 |  |
| `lm_ptr` | U, B:X, A = 0 to read or 1 to write | X = the address, D = the bytes to the page’s end |
| `lm_ld` | U, B:X | A = the byte |
| `lm_st` | U, B:X, A = the byte |  |
| `lm_ldw` | U, B:X | D = the word |
| `lm_stw` | U, B:X, Y = the word |  |
| `lm_read`, `lm_write` | U, B:X, Y = memory, the count pushed on the stack | Y past the bytes |
| `lm_drop` | U | The cursor’s page is let go |

### Streams

Stream registers `v0` and `v1` (direct page `$74` to `$7B`) let a program read and write a handle's pages as a stream of bytes. Each register holds a VM handle and a 24-bit byte position, so a program seeks by writing the position.

| Call | Entry | Does |
| --- | --- | --- |
| `VGetByte` | X = `v0` or `v1` | A = the byte at the position, which then advances |
| `VPutByte` | X = `v0` or `v1`, A = the byte | Writes it and advances |
| `VRead` | X = a stream, r0 = memory, r1 = a count | Copies bytes into memory. r0 is left past them and r1 is 0 |
| `VWrite` | the same | Copies bytes from memory into the pages |
| `VFlush` | X = a stream | Unmaps the stream's page |

*Errors:* carry set with X = `INV_RECORD` (past the handle's pages, or no such handle), `INV_PARAM` (X is not `v0` or `v1`), or `VMMap`'s errors. These calls may change `r0` to `r4`, because a page coming from swap is read with the disk calls.

### Tiers

A page lives in the fastest tier that has room: a RAM frame in the pool, then banked RAM on a MOOH, then a swap file on a drive. Swap files are named `.swap` in a disk's root, in steps of 8K. Settings > Swap Files sets their size. RAM0, when it is present, is the swap drive ahead of any hard drive. A HyFS hard drive has no swap file: large blocks live in a hidden temporary file, one for each program.

The disk cache and the RAM cache are the Memory Manager's too. They need no calls: file reads and writes use them automatically.

## Math Library

Call it with the `MA` macro (`JSR MACall`, then the function byte), from `include/mathlib.inc`. X = the first number and the answer’s place, Y = the second. Every register is kept except those a call answers in. On an error, carry is set, X = the code (`MATH_OVF`, `MATH_DIV0`, `MATH_TEXT`, `INV_PARAM` or `NOT_AVAILABLE`) and the numbers are as they were.

| Call | Number | Does |
| --- | --- | --- |
| `MA_ADD`, `MA_SUB`, `MA_MUL`, `MA_DIV` | 30, 33, 36, 39 | X’s number = X’s number, plus, minus, times or divided by Y’s |
| `MA_CMP` | 42 | A = `$FF`, 0 or 1: X’s number is less, equal or more |
| `MA_INT` | 45 | The whole number not above it |
| `MA_SQR` | 48 | Square root |
| `MA_LOG`, `MA_EXP` | 51, 54 | Natural logarithm, and its reverse |
| `MA_SIN`, `MA_COS`, `MA_TAN`, `MA_ATN` | 57, 60, 63, 66 | In radians |
| `MA_POW` | 69 | X’s number to the power of Y’s |
| `MA_FROMW` | 72 | D (signed) to the number at X |
| `MA_TOW` | 75 | The number at X to D, toward 0 |
| `MA_FROMTXT` | 78 | The text at Y to the number at X. Y is left past it |
| `MA_TOTXT` | 81 | The number at X to text at Y (16 bytes) |
| `MA_POLY` | 84 | A polynomial of X’s number. Y = a count byte, then the numbers, highest first |
| `MA_WHO` | 96 | X = 16 bytes for the engine’s name, or 0. A = 0 for a 6809, or its `MAE_` bits |

The header also names whole-number, angle and list calls. They are not built yet and return `NOT_AVAILABLE`.

## Files by handles

Made with the `TTY` macro, from `include/tty.inc` and then `include/file.inc`. A = the handle, X = a name or a buffer, Y = a count. Handles 0, 1 and 2 are the terminal. There are 16 handles in all, and they are closed when the program ends. The calls are not for background tasks.

| Call | In | Does |
| --- | --- | --- |
| `TTY_OPEN` | X = a name, B = `O_` flags | A = a handle |
| `TTY_CLOSE` | A | Closes it |
| `TTY_READ` | A, X = a buffer, Y = at most | Y = how many bytes came, 0 at the end |
| `TTY_WRITE` | A, X = the bytes, Y = how many | Y = how many were taken |
| `TTY_DUP2` | A = a handle, B = the other | B becomes the same as A |
| `FD_DUP` | A | A = another handle for the same thing |
| `FD_LSEEK` | A, X = 4 bytes (signed), B = `SEEK_SET`, `SEEK_CUR` or `SEEK_END` | Moves the place. The 4 bytes = the new place |
| `FD_STAT`, `FD_FSTAT` | X = a name, or A = a handle; Y = an `ST_` record | Fills in the kind, size, date and owner |
| `FD_UNLINK` | X = a name | Deletes a file. Not while it is open |
| `FD_RENAME` | X = the old name, Y = the new one | On the same drive only |
| `FD_MKDIR`, `FD_RMDIR` | X = a name | Makes a folder, or removes an empty one |
| `FD_CHDIR`, `FD_GETCWD` | X = a name, or X = a buffer and Y = its size | Changes or tells the current folder |
| `FD_OPENDIR`, `FD_READDIR`, `FD_REWINDDIR` | X = a name; A and X = a `DE_` record; A | Reads a folder, one entry at a time. Y = 0 at the end |
| `FD_FTRUNCATE` | A, X = 4 bytes | Sets the length |
| `FD_FSYNC` | A | Writes everything to the disk |
| `FD_PIPE` |  | A = the end to read, B = the end to write. 256 bytes |

The flags are `O_RDONLY`, `O_WRONLY`, `O_RDWR`, `O_NONBLOCK`, `O_CREAT`, `O_TRUNC`, `O_APPEND` and `O_EXCL`. `FD_SPAWN`, `FD_WAIT` and `FD_EXIT` are not built yet, and neither are pseudo-terminals and the serial line.

Three things differ from POSIX. `O_TRUNC` empties the file at once. An open file cannot be unlinked. Writing past the end fills the gap with zeros, which take room on the disk.

| Code | Name | Means |
| --- | --- | --- |
| `$74` | `ESPIPE` | A terminal or a pipe has no place to go to |
| `$75` | `ENOTDIR` | A part of the name is not a folder |
| `$76` | `EMFILE` | All handles are in use |
| `$77` | `EPIPE` | Nobody reads this pipe any more |
| `$78` | `EAGAIN` | Nothing there yet, or no room yet |
| `$79` | `EBADF` | Not an open handle |
| `$7A` | `ENOTTY` | Not a terminal |
| `$7B` | `EBUSY` | The file is open |
| `$7C` | `EINTR` | Interrupted |

## Clipboard

Made with the `CLIP` macro, from `include/clip.inc`. Lengths and places are 24 bits. Buffers and records are in near memory.

| Call | In | Does |
| --- | --- | --- |
| `CB_CLEAR` | B:X = the bytes needed for all kinds, 0 if not known | Begins a new copy. Carry set, X = `INSUFF_SPACE`: no room, and the copy before is still there |
| `CB_PUT` | X = a `CR_` record | Adds a piece to one kind |
| `CB_KINDS` | X = a buffer, A = its size | The kinds, a byte each. A = how many, Y = a number that is another after every change |
| `CB_GET` | X = a `CR_` record | D = how many bytes were read, 0 at the end |

The kinds are `CBK_TEXT` 1, `CBK_TSCRAP` 2, `CBK_PSCRAP` 3 and `CBK_FILES` 4. Kinds from 128 up are a program’s own. For one kind that is in memory whole, `clip_put` (A = the kind, X = the bytes, Y = how many) and `clip_get` (A = the kind, X = a buffer, Y = its size; D = the bytes put there) are enough.

## Console

Call it with the `CN` macro from `include/conlib.inc`, with U pointing at the console’s record. Every register not returned is kept.

| Call | Entry | Does |
| --- | --- | --- |
| `CN_OPEN`, `CN_CLOSE` |  | Clears the window and starts at the top left; takes the cursor off |
| `CN_CLS` |  | Clears the window |
| `CN_PUTC` | A = a character | Writes it. 13 or 10 is a new line, 8 goes back one, 9 is a tab, 12 clears |
| `CN_PUTS` | X = a 0-ended string | Writes it |
| `CN_PUTN`, `CN_PUTHEX` | D = a number; A = a byte | Writes it in decimal; as two hex digits |
| `CN_GOTO` | A = column, B = row | Moves the cursor |
| `CN_NL`, `CN_TAB` | `CN_TAB`: A = a column | A new line; spaces up to the column |
| `CN_EDIT` |  | Starts an input line at the cursor |
| `CN_KEY` | A = a key | A = 0 taken, 1 line done (X = the line), 2 TAB, 3 cancelled, 4 not used (the key is in B) |
| `CN_INSERT`, `CN_SETLINE` | X = a 0-ended string | Puts it into the input line; replaces the line |
| `CN_CURSOR` | A = 0 or 1 | Hides or shows the cursor |
| `CN_FLUSH` |  | Draws output still waiting |
| `CN_MODE` | A = columns, B = rows (0: as many as fit) | Sets the text mode. Carry set: too many columns |

## Sound Manager and Sched

A program never names a sound device. It asks what the device can do and plays notes by voice and piano key, and the driver makes them. The Sound Library loads the first time it is called and is let go at `EnterDeskTop`. Call it with the `SOUND` macro. An error is carry set with the code in X.

**The computer’s own sound is not a music device,** on any machine. It makes tones and beeps. Music and speech need a Speech/Sound Cartridge, a Games Master Cartridge or an Orchestra-90. After `SN_OPEN`, test B for `SNF_MUSIC` or `SNF_SPEECH`, and say so when it is missing. A call the device cannot do returns carry set, X = `NO_SOUND_DEV` or `DEV_NOT_FOUND`, and ErrorBox has the words for both.

### Sound calls

| Call | Entry | Does |
| --- | --- | --- |
| `SN_OPEN` |  | Finds and opens a sound device. A = its voices. B = what it can do (`SNF_` bits). With no sound device it opens the computer’s own sound: A = 0, B = `SNF_TONE` |
| `SN_CLOSE` |  | All quiet; the Color Computer's own sound is put back as it was |
| `SN_CAPS` | X = SC\_SIZE bytes | Fills them with what the device is and can do. Opens it if needed |
| `SN_TONE` | A = piano key (1 to 88), B = volume (0 to 63), X = 60ths of a second (up to 255) | A tone, on every machine. Returns when it has ended |
| `SN_BEEP` |  | A short beep, on every machine. Returns at once |
| `SN_VOLUME` | A = 0 to 63, or SNV\_MUTE, SNV\_SOUND (sounding again), SNV\_FLIP or SNV\_ASK (nothing changed) | The master volume, over everything TIGER plays. A = the volume, B = 1 if muted. It belongs to the user: a program that wants to be quiet plays quietly |
| `SN_NOTE` | A = voice (0 up), B = piano key (1 = A0, 40 = middle C, 88 = C8, 0 = off) | Sets a voice's note. On a software device it is heard only during `SN_RUN` or `SN_PLAY` |
| `SN_QUIET` |  | Every voice off |
| `SN_RUN` | D = 60ths of a second | The notes sound for that long. Carry set if a key or button ended it early |
| `SN_SONG` | X = a DeskMate song in memory, D = its length | A = its tempo, B = its voices, X = its title, Y = its composer. Carry set if it is not a song |
| `SN_PLAY` | X = a song, D = its length, Y = the tempo in 64ths of the song's own (64 as written) | Plays it until it ends or a key or button is pressed |
| `SN_SAY` | r0 = text (ASCII, ended by 0) | Speaks it, on devices that speak. Carry set, X = `DEV_NOT_FOUND` otherwise |
| `SN_PREP` |  | Gets speech ready ahead, so the first `SN_SAY` waits for nothing |
| `SN_STAT` |  | A bit 0 is set while it speaks |
| `SN_VOICE` | A = voice (0 to 2, or 3 for the noise), B = the setting, X = its value | Sets a voice's sound, on devices with `SNF_SYNTH` |
| `SN_REG` | A = an AY-3-8913 register (0 to 13), B = its value | The Speech/Sound Cartridge only |
| `SN_AMBIENT` | X = up to 8 counts of 60ths, or 0 for off | The single-bit sound clicks as each count runs out, under everything. Stopped at `EnterDeskTop` |
| `SN_BGPLAY` | As SN\_PLAY | Returns at once and plays the song in the background, until it ends or SN\_QUIET. Keep the song in memory until then. Only on a device with SNF\_BGSONG. No device has it yet, so it returns carry set |

The `SNF_` bits are `SNF_SPEECH`, `SNF_NOISE`, `SNF_BACKGND` (it plays while the program runs), `SNF_SOFT` (made in software), `SNF_SYNTH`, `SNF_BGSONG` (songs in the background), `SNF_MUSIC` (voices and songs) and `SNF_TONE` (tones: every device).

The settings for `SN_VOICE` are `VS_WAVE` (`VW_PULSE`, `VW_SAW` or `VW_TRI`), `VS_WIDTH` (the pulse's width, 1 to 255 of 256), `VS_SWEEP`, `VS_ENV` (an ADSR envelope, a nibble each) and `VS_VOL` (0 to 15). A song with more voices than the device has loses its highest ones.

### Sched

**Purpose:** start, run and end background tasks.

**Entry:** A = the function: 0 Spawn, 1 Yield, 2 Exit, 3 Sleep, 4 List, 5 Kill. The other registers are as the table in "Background tasks with the Scheduler" gives them.

**Exit:** Spawn returns the task's number in B.

**Errors:** carry set and no task runs if the Scheduler module is not on the disk.

## GEOS compatibility

TIGER is a native 6809 implementation of the GEOS API. GEOS 128 is the specification. The Color Computer 2's TIGER implements a slimmed-down subset of it, and the calls are at their GEOS jump table positions, so a program written to the GEOS calls reaches them by name.

The jump table runs from `InterruptMain` through the drawing, text, menu, icon, dialog, file and process calls that GEOS programmers know. `tools/geos_jumptable.txt` lists every entry and its GEOS address.

### Differences a programmer meets

- **Registers and words.** The pseudo-registers `r0` to `r15` and `a0` to `a15` are in the direct page, and words are in 6809 order, high byte first. Load a word with `LDD <r0`.
- **Errors.** Every call that fails returns carry set with the code in X, GEOS calls included.
- **Position independence.** Programs are modules assembled at origin 0. The pointers in dialog and menu tables are offsets, which the Kernal makes absolute when it follows them.
- **Pixels.** The screen is 256 by 192, and a screen byte holds 8 pixels. Programs read the screen's size from the system and never assume it.
- **Folders.** A folder is named by its RBF descriptor's sector. 0 always means the top folder.
- **Dialog boxes.** The default box is 160 by 96, centred. A box that does not fit it gets GEOS's 192 by 96.
- **Keys.** The Color Computer has no Commodore key. CLEAR is the shortcut key and gives the same codes (the key's code plus `$80`).
- **Apple II GEOS.** Calls from Apple II GEOS are included as the Toolkit, with the same registers as the Apple version where the hardware allows.

Call names, error code names and file formats keep GEOS's own names.

## Error codes

Appendix B lists every error code, its name and its message, and explains the ranges.

In short, a failed call returns carry set with the code in X. Hand the code to `ErrorBox` to show it to the user, or to `ErrorText` to get the message as a line of text.

# Appendices

The appendices hold the tables, messages and terms you look up.

## Appendix A: Key combinations

Keys are written modifier first. CLEAR is TIGER's command key.

| Keys | Does |
| --- | --- |
| CLEAR + a key | A shortcut. A letter gives the key's code plus `$80` in lower case |
| SHIFT+CLEAR + a key | A second set of shortcuts, in upper case |
| CLEAR+1 to CLEAR+8 | F1 to F8 |
| CLEAR+9, CLEAR+0 | F9, F10. F10 takes the menu bar |
| CLEAR alone, SHIFT+CLEAR alone | Clear, Home (on release) |
| BREAK | Stop |
| SHIFT+BREAK | ESC |
| SHIFT+LEFT, SHIFT+RIGHT | Delete, Tab |
| SHIFT+0 | Caps lock |
| CLEAR+@ | Keyboard mouse on or off |
| SHIFT+CLEAR+BREAK | Once: Task Manager. Twice within two seconds: the deskTop. Seven times within two seconds: restart TIGER |
| ENTER | In a dialog box without a text field: OK or Open |
| BREAK, ESC | Cancel or No |
| Y, N, O, C, D | Yes, No, Open, Cancel, Disk |

### The deskTop

| Keys | Does |
| --- | --- |
| CLEAR+O, D | Open, duplicate |
| CLEAR+X, C, V | Cut, copy, paste a file |
| CLEAR+2 (F2) | Rename |
| CLEAR+K, or SHIFT+LEFT | Delete |
| CLEAR+I, P | Info, print |
| CLEAR+N, /, \\ | Create a folder, go to the top, go up |
| CLEAR+W, E | Close, eject a disk |
| CLEAR+1 | Open the menu bar |
| A to D | Choose that drive |
| The arrow keys, ENTER | Move the selection, open what is selected |
| UP, CLEAR+UP | Up a folder (with nothing selected), the disk's top folder |
| 1 to 9 | Go to a window's page |

### Every program

| Keys | Does |
| --- | --- |
| CLEAR+X, C, V | Cut, copy, paste |
| CLEAR+A, Z | Select all, undo |
| CLEAR+N, O, S | New, open, save |
| CLEAR+P, F | Print, find |
| CLEAR+W, Q | Close the window, quit |
| F1 | Help |
| F2 | Rename |
| CTRL+ENTER, CLEAR+ENTER | Window or whole screen, in programs that support it |
| SHIFT+LEFT | Delete |
| BREAK, ESC | Cancel |

On the Color Computer 3, CTRL does the same as CLEAR in every shortcut, and F1 and F2 give the same codes as CLEAR+1 and CLEAR+2.

## Appendix B: Error codes and messages

TIGER keeps the GEOS error codes and adds its own above them. A call that fails returns with carry set and the code in X (the high byte is 0), for every call. TIGER 0.745 added two calls that turn a code into words:

- **ErrorBox:** X = the code as the call returned it, Y = what it concerns (a 0-ended name) or 0. It shows the message, then that name, then the number with its name, for example `Error 13 (DEV_NOT_FOUND)`, and an OK button.
- **ErrorText:** X = the code, U = an 80-byte buffer. It returns the message as one line. Carry set means only `Error 13` style text was available.

The messages are in the system module "Error Messages", loaded from the system disk only while a box is showing. When it cannot be loaded (memory full, or a recovery disk without it), the box shows the number alone, and you can look it up here.

### Ranges

| Codes | Whose |
| --- | --- |
| 1-14, `$20`-`$2E`, `$73` | GEOS's own, unchanged |
| 15-17 | TIGER's earlier codes |
| `$40`-`$7F` | TIGER's own, grouped by subject: `$40` memory and modules, `$50` users, `$60` tasks |
| `$80`-`$FE` | A program's own. The box says "The program reported an error." and the number |
| `$FF` | Not available in this version of TIGER |

A code is never renumbered or reused. Any other code below `$80` shows "Something went wrong." with its number.

### The codes

| Dec | Hex | Name | Message |
| --- | --- | --- | --- |
| 1 | `$01` | NO\_BLOCKS | The disk is full. Delete files to make room. |
| 2 | `$02` | INV\_TRACK | A track or sector number is wrong. The disk may be damaged. |
| 3 | `$03` | INSUFF\_SPACE | There is not enough room for this. Free some space, then try again. |
| 4 | `$04` | FULL\_DIRECTORY | The folder is full. Put the file in another folder. |
| 5 | `$05` | FILE\_NOT\_FOUND | The file was not found. |
| 6 | `$06` | BAD\_BAM | The disk's free-space map is wrong. Check it with Disk Utilities. |
| 7 | `$07` | UNOPENED\_VLIR | The file is not open. (The program's mistake.) |
| 8 | `$08` | INV\_RECORD | That record does not exist. |
| 9 | `$09` | OUT\_OF\_RECORDS | The file has no room for more records. |
| 10 | `$0A` | STRUCT\_MISMAT | The file is not of the expected kind. |
| 11 | `$0B` | BFR\_OVERFLOW | The data is too big for its buffer. |
| 12 | `$0C` | CANCEL\_ERR | Cancelled. |
| 13 | `$0D` | DEV\_NOT\_FOUND | The drive does not answer, or there is no disk in it. |
| 14 | `$0E` | INCOMPATIBLE | This is not a TIGER disk. Format it, or use RS-DOS Disk. |
| 15 | `$0F` | NAME\_EXISTS | That name is already in use. Choose another name. |
| 16 | `$10` | DIR\_NOT\_EMPTY | The folder is not empty. Delete what is in it first. |
| 17 | `$11` | INV\_PARAM | A value given was not valid. (The program's mistake.) |
| 32 | `$20` | HDR\_NOT\_THERE | A sector was not found. Is the disk formatted? |
| 33 | `$21` | NO\_SYNC | The disk could not be read. Is it formatted for this drive? |
| 34 | `$22` | DBLK\_NOT\_THERE | A part of the file is missing. The disk may be damaged. |
| 35 | `$23` | DAT\_CHKSUM\_ERR | The data on the disk is damaged. Try again, or copy what you can. |
| 37 | `$25` | WR\_VER\_ERR | What was written did not read back. The disk may be damaged. |
| 38 | `$26` | WR\_PR\_ON | The disk is write-protected. |
| 39 | `$27` | HDR\_CHKSUM\_ERR | A sector's header is damaged. The disk may be damaged. |
| 41 | `$29` | DSK\_ID\_MISMAT | This is not the disk that was in the drive. Put that one back. |
| 46 | `$2E` | BYTE\_DEC\_ERR | The disk could not be read. The disk may be damaged. |
| 64 | `$40` | NO\_MEMORY | There is not enough memory. Close a program, then try again. |
| 65 | `$41` | MOD\_NOT\_FOUND | A part of TIGER is missing from the system disk. |
| 66 | `$42` | MOD\_BAD | A part of TIGER on the disk is damaged. Copy it from a release. |
| 67 | `$43` | NO\_DRIVER | The drive's driver could not be loaded. |
| 68 | `$44` | DEV\_TIMEOUT | The device did not answer in time. |
| 69 | `$45` | DISK\_CHANGED | The disk was changed. Put back the disk that was there. |
| 80 | `$50` | ACCESS\_DENIED | You are not allowed to do that. |
| 81 | `$51` | BAD\_PASSWORD | The password is not right. |
| 96 | `$60` | TOO\_MANY\_TASKS | Too many tasks are running. |
| 97 | `$61` | NO\_SUCH\_TASK | That task is not running. |
| 104 to 106 | `$68-$6A` | WIN\_BAD, WIN\_FULL, WIN\_COVERED | For programs, with no message of their own: no such window, no more windows can be open, the window is covered. |
| 115 | `$73` | DOS\_MISMATCH | The drive's disk format is not one TIGER knows. |
| 116 to 124 | `$74-$7C` | ESPIPE to EINTR | For programs, with no message of their own: files by handles and terminals. The names are in Part 4, “Files by handles”. |
| 255 | `$FF` | NOT\_AVAILABLE | This is not available in this version of TIGER. |

### Showing an error from a program

```
        jsr     OpenRecordFile
        bcc     ok
        leay    name,pcr        ; what it concerns, or ldy #0
        jsr     ErrorBox        ; X is still the code
```

Return TIGER's codes from your own routines where one fits. Use `$80`-`$FE` for errors only your program has, and explain them in its own help.

## Appendix C: File types and disk formats

### File types

The file types are in "Program information" in Part 3. A file's structure is `SEQUENTIAL` (0) or `VLIR` (1).

### The file system

TIGER's disks use OS-9's RBF file system. On top of it TIGER keeps what a GEOS file has: a header with the file's icon, type, creator and description; sequential or VLIR files; and folders within folders. An OS-9 system can read the disks.

### Floppy disks

A floppy track holds 18 sectors of 256 bytes.

| Disk | Tracks | Sides |
| --- | --- | --- |
| 156K | 35 | 1 |
| 360K | 40 | 2 |
| 720K | 80 | 2 |

TIGER also supports 40-track and 80-track drives, single or double sided. The boot track is track 34. A TIGER disk can also be an RS-DOS disk, and the file manager reads RS-DOS disks.

### Hard drives and images

TIGER runs from a hard drive or an SD card and needs one to operate. The hard drive image is a 15MB `.vhd` file, the same for IDE, FujiNet or DriveWire and the Becker port. A volume is 16MB at most (65,536 sectors) until the file system's sector numbers are widened to 24 bits, so an IDE drive takes a partition of its own, or the next 16MB slice of a drive that has no partition table. A MOOH's SD card image is 30MB.

A drive TIGER was installed on has a start-up track of its own, 18 sectors at sector 612 of the volume, where Thistle, SDC-DOS and HDB-DOS look for one. On a HyFS volume that track is the beginning of `.KERNAL`, one protected file in the root that holds everything needed to start.

### Swap files

A swap file is named `.swap` in a disk's root folder. It is made in one contiguous run, in steps of 8K, so a page's place is its first sector plus 32 sectors for each page. Its first sector is a header that begins with `TIGERSWP`. Every TIGER disk has a swap file of 0K, so its size can be changed from Settings. TIGER does not show names that begin with a full stop.

### Memory on HyFS

A HyFS volume has no swap file. The ready-made drive `TIGERHY.VHD` has a memory pool of 640K behind its file system, where no file can reach it. On other HyFS drives large blocks live in a hidden temporary file, one for each program, which is deleted when the program is done with it. Anything a crash leaves behind is deleted the first time memory is asked for after the next start-up.

`TIGERHY.VHD` also keeps 128K behind its file system for the Kernal, in 16 banks of 8K, with the drivers and modules that start TIGER. If the banks are missing, damaged or of another version, TIGER starts from the files in System. Formatting the volume leaves the banks alone.

A HyFS volume of 1MB or more has a hidden 64K bootstrap area, reserved when the volume is made.

### RAM0

RAM0 is the CoCoPSG's 512K static RAM as a drive. Its volume is 113 tracks of 18 sectors (2,034 sectors), with a 256K swap file. The RAM keeps it over a reset but not over power-off. A RAM disk uses only real RAM.

### Partition tables

Since TIGER 0.748 a hard drive, SD card or image may be divided into up to seven partitions. The table is in the device's sector 0 and is read by the Drivers module at start-up. All numbers are big-endian, and a sector is 256 bytes.

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 4 | The mark `TPT1` |
| 4 | 1 | The version, 1 |
| 5 | 1 | Entries used, 1 to 7 |
| 6 | 3 | The device's sectors |
| 9 | 4 | The disk's ID, chosen at random |
| 13 | 19 | Reserved |
| 32 | 7 x 32 | The entries, from `$20` |

An entry is 32 bytes:

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 1 | Type ID |
| 1 | 1 | Flags: bit 0 the system volume, bit 1 hidden |
| 2 | 3 | Start, in sectors |
| 5 | 3 | Size, in sectors |
| 8 | 4 | The partition's ID, chosen at random and shown as XXXX-XXXX |
| 12 | 16 | Name, ended by 0 |
| 28 | 4 | Reserved |

The type IDs are:

| ID | Holds |
| --- | --- |
| `00` | An empty entry |
| `54` | TIGER: an RBF volume |
| `4F` | NitrOS-9: an RBF volume |
| `52` | RS-DOS: 35 or 40 tracks of 18 sectors |
| `82` | Swap: a header sector, then 8K slots |
| `0B`, `0C` | FAT32: reserved for later |

Any other ID is shown as "Other (xx)". A volume keeps its own ID (`DD.DSK`, two bytes, in sector 0 of the volume), made unique with the partition's ID.

The IDE driver and the MOOH's SD card are one device with many drives: the drives take the TIGER or NitrOS-9 partitions in order. The CoCo SDC, DriveWire and the virtual hard disk keep a separate image for each drive, and each drive takes the first partition of its own image. A device with no table works as before. Floppies and RAM disks have no table. A device may be up to 16 million sectors (4GB), but a volume is still 65,536 sectors at most.

The Partitions tool in Part 2 shows and changes the table. `tools/mkpart.py` builds an image with partitions, for example `mkpart.py OUT.vhd --part tiger:4096:WORK --part swap:1024`, and `--list IMAGE` reads one.

## Appendix D: Memory map tables

These are the addresses on the Color Computer 2. The source of truth is `include/memmap.inc`. A program reaches the Kernal only through the jump tables and should not depend on any other address in these tables.

### Low memory

| Range | What |
| --- | --- |
| `$0000-$00FF` | Direct page: r0 to r15, a0 to a15, the Kernal's variables |
| `$0100-$011F` | Vectors and the reset stub |
| `$0120-$012F` | Keyboard buffer |
| `$0130-$01FF` | System tables, including the GEOS vectors (`appMain`, `mouseVector`, `keyVector`, `inputVector`, `otherPressVec`) |
| `$0200-$026F` | Process table |
| `$0270-$027F` | Program stubs |
| `$0280-$03FF` | Stack |
| `$0400-$1BFF` | The screen, PMODE 4 |
| `$1C00-$27FF` | Save-under area |
| `$2800-$7CFF` | The pool |
| `$7D00-$7FFF` | System font |

### The system area, $8000 to $97FF

| Range | What |
| --- | --- |
| `$8000-$84FF` | GEOS disk and file buffers |
| `$8500-$85FF` | Settings and Kernal variables: the input and video settings, the screen's size, the frame rate, the MOOH's block counts |
| `$8600-$86FF` | A sector of the allocation map |
| `$8700-$8AFF` | The deskTop's caches |
| `$8B00-$8BFF` | Desk accessory and application names |
| `$8C00-$8D3F` | The pointer's images |
| `$8D40-$8E7F` | The directory entries' table |
| `$8E80-$8FFF` | What a dialog box or desk accessory keeps of the program's vectors, font and registers |
| `$9028-$91FF` | Virtual memory: page table, swap slots, RAM frames, handles; disk cache tags |
| `$9200-$94FF` | Disk cache: three sectors |
| `$9500-$97FF` | The Memory Manager |

### The Kernal

| Range | What |
| --- | --- |
| `$9800-$FEFF` | The Kernal, drivers, system font and jump tables |
| `$9810` | The GEOS jump table |
| `$9A10` | TIGER's own jump table |
| `$BFE0-$BFFF` | Unusable in all-RAM mode. Nothing may be stored here |
| `$FF00-$FFFF` | Input and output |

### Screen

The screen is 256 by 192 pixels, 32 bytes a row, in PMODE 4.

## Appendix E: Version history

TIGER and its Kernal each have a number in the form MAJOR.MINOR.REVISION. Every change to any part of TIGER adds 1 to the last number: 0.8.1, 0.8.2 and so on. The middle number marks the milestones: 0.9.0 when HyFS is the default on hard drives, 0.95.0 with full Color Computer 3 support, and 1.0.0 for TIGER 1.0. Before 0.8.1 every change added 0.001, so 0.798 reads as 0.7.98 and 0.800 as 0.8.0. This manual follows TIGER 0.8.82 (Kernal 0.2.70).

| TIGER | What changed |
| --- | --- |
| 0.722 | The I/O Manager began with the device table |
| 0.726 | The I/O Manager's block layer |
| 0.729 | SHIFT+CLEAR+BREAK seven times restarts TIGER |
| 0.730 | The Kernal's number takes the form MAJOR.MINOR.REVISION |
| 0.733 | The Scheduler, a module that loads on the first task |
| 0.740 | A virtual hard disk driver for emulators |
| 0.744 | Licences: the source tree is GPL-2.0-or-later with exceptions that let programs use any licence |
| 0.745 | Error codes and messages: ErrorBox and ErrorText |
| 0.746 | RAM0, the CoCoPSG's RAM disk. A drive's kind is 4 bits |
| 0.747 | A drive's partition start (`dv_part`) is added to a volume's sector by the Kernal; drivers use `dv_alsn` (Kernal 0.2.14) |
| 0.748 | Partition tables (TPT1): up to seven partitions on a device, and which drive gets which |
| 0.749 | The Partitions tool, stage 1 (view). The deskTop shows an error if the File Manager cannot be read. RAM0 lists its files on a 64K machine (Kernal 0.2.15) |
| 0.750 | The Partitions tool shows the disk's ID and a bar drawn to scale. The 360K system disk's swap file is 24K |
| 0.751 | The floppy driver recognises controllers that show no index pulses (Kernal 0.2.16) |
| 0.752 | File Tools is kept while one of its routines runs. Outline and italic text fixed |
| 0.753 | Mouse mode for the pointer. Start-up runs on a launch disk that starts a hard drive |
| 0.754 | The TIGER Info box spells out the full name |
| 0.755 | Keyboard control of dialog boxes, menus and the deskTop’s windows. Text Box routine 2 (Kernal 0.2.18) |
| 0.756 | Partitions stage 2: New, Delete, Name, Type, Undo and Apply. Arrow keys reach a program’s own icons in a dialog box |
| 0.757 | Printing: the PR\_ calls and the Printer panel. A redesigned Settings window. Task Manager in the TIGER menu |

| TIGER | What changed |
| --- | --- |
| 0.758 | Tandy’s printers (DMP 100 to 430, LP VII and VIII) in graphics mode |
| 0.759 | Settings is one control panel: a category’s page opens inside the window |
| 0.760 | EXTRA360.DSK, with the wallpapers and fonts the 360K system disk has no room for |
| 0.761 | LNCHHD.DSK, one launch disk for any hard drive |
| 0.762 | The any-hard-drive launch disk for 40-track disks |
| 0.763 | RGB or composite monitor on the Color Computer 3. The Task Manager in the System folder |
| 0.764 | The deskTop lays out its desk from the screen’s size |
| 0.765 | Hi-res mouse interfaces: CoCo Max 3 and Colorware’s CoCo Max Hi-Res Input Module |
| 0.766 | The Color Computer 3’s graphics modes as full-screen modes |
| 0.767 | The Display manager’s drawing calls: DM\_BLIT, DM\_READ, DM\_SCROLL, DM\_FILL |
| 0.768 | Full-screen graphics for programs: DM\_FULL, DM\_GUI, DM\_PALETTE, DM\_MODES |
| 0.769 | The Color Computer 3’s video driver draws, fills, scrolls and sets the palette for the Display manager |
| 0.770 | The clock is an object of its own on the menu bar |
| 0.771 | A window’s folder line leaves out the volume’s name |
| 0.772 | Settings > Drives is a list |
| 0.773 | TigerPaint saves pictures as record files. The Settings highlight covers the whole row |
| 0.774 | TigerDraw is a module of its own (Kernal 0.2.19) |
| 0.775 | HyFS volumes can be read, then named RIBF (Kernal 0.2.20) |
| 0.777 | The video driver is split in two. Video modes are named as the chips name them. TigerDraw gains lines, shapes and text |
| 0.778 | The Kernal reports each changed screen row through a hook a video driver can take over (Kernal 0.2.21) |
| 0.779 | TigerDraw takes four values from the caller (P0 to P3): TD\_MEASURE, TD\_PARAM, TD\_PADD, TD\_IFP |
| 0.780 | RIBF is renamed HyFS, the Hybrid File System (Kernal 0.2.22) |
| 0.781 | HyFS volumes use 256-byte clusters |
| 0.782 | HyFS volumes can be written to (module HyFS Write) |
| 0.783 | Themes carry shapes for buttons, check boxes, radio buttons and scroll bars |
| 0.784 | Themes may be 512 bytes with 16 shapes, adding a horizontal scroll bar, slider, tab, resize grip and pop-up menu |
| 0.785 | The Print Library: printing needs much less memory (Kernal 0.2.23) |
| 0.786 | Background music on the Color Computer 3 (SN\_BGPLAY). The printer chosen in Settings is used at last |
| 0.787 | TigerWRITE prints. Scroll bars are 8 dots wide |
| 0.788 | HyFS writes on a 64K Color Computer 2. Scheduler 3 for the Color Computer 3 (Kernal 0.2.24) |
| 0.789 | A four-colour desk on the Color Computer 3 (Kernal 0.2.25) |
| 0.790 | 640 x 225 and 320 x 225 desks. A 6309 is used. TIGER records what the machine can do (Kernal 0.2.26) |
| 0.791 | The colour and wide desks take less of the processor |
| 0.792 | User accounts, sign-in and Settings > Users |
| 0.793 | The Display Manager is one module, with TigerDraw. Full-screen modes work on a MOOH and a Color Computer 3 (Kernal 0.2.27) |
| 0.794 | New icons from the TIGER Look Book |
| 0.795 | HyFS writes files in many pieces |
| 0.796 | The TIGER Look Book is the built-in theme; the earlier one is Classic |
| 0.797 | A checksum overwrote Floppy Format’s last bytes: fixed |
| 0.798 | The Display Manager loads above the memory window on a MOOH and a Color Computer 3 (Kernal 0.2.28) |

| TIGER | What changed |
| --- | --- |
| 0.799 | The TIGER SDK, for writing programs on a PC |
| 0.800 | Writing to a HyFS drive on a stock 64K machine could hang and empty the volume: fixed (Kernal 0.2.29) |
| 0.8.1 | Versions are numbered MAJOR.MINOR.REVISION |
| 0.8.2 | A 6309 is detected (`PC_CPU_6309`). Linear memory, first step (Kernal 0.2.30) |
| 0.8.3 | The SDK’s `tigerpub.inc` in place of the whole memory map |
| 0.8.4 | TigerBASIC’s new core, not on the disks yet |
| 0.8.5 | The Math Library (`MACall`). The processor’s speed is measured at start-up (Kernal 0.2.31) |
| 0.8.6 | TigerSHELL and the Console |
| 0.8.7 | The 360K set is a System disk and an Applications disk |
| 0.8.8 | Default programs, chosen by a file’s extension |
| 0.8.9 | Every program on the hard drive image. Exit to BASIC and the Trash fixed on a MOOH (Kernal 0.2.32) |
| 0.8.10 | Memory paged to a HyFS volume, step 1 |
| 0.8.11 | Memory backed by a file’s sectors |
| 0.8.12 | The Display Manager has a memory block of its own on a MOOH (Kernal 0.2.33) |
| 0.8.13 | `VMFlush` (Kernal 0.2.34) |
| 0.8.14 | Small 2K pages. Memory paged to HyFS on a stock 64K machine |
| 0.8.15 | A hard drive in HyFS can be the system drive; the deskTop does not finish starting from it yet |
| 0.8.16 | Memory in HyFS temporary files, with no swap file |
| 0.8.17 | Blocks of up to 16MB on HyFS, with 24-bit positions. The VM Text module (Kernal 0.2.35) |
| 0.8.18 | A 64K bootstrap area on every HyFS volume |
| 0.8.19 | The VM Streams module. A disk driver template in the SDK (Kernal 0.2.36) |

| TIGER | What changed |
| --- | --- |
| 0.8.20 | A new Task Manager. Linear memory in the SDK (Kernal 0.2.37) |
| 0.8.21 | The install disk. A hard drive carries its own start-up track. New icons (Kernal 0.2.38) |
| 0.8.22 | Thistle starts TIGER. Large blocks of memory on a stock 64K machine. New Settings and System Info windows (Kernal 0.2.39) |
| 0.8.23 | TIGER runs from a HyFS drive on a 64K machine (Kernal 0.2.40) |
| 0.8.25 | A narrower system font, TIGER 8N (Kernal 0.2.41) |
| 0.8.26 | Install TIGER leaves other systems’ drives alone (Kernal 0.2.42) |
| 0.8.29 | White and Green looks in Settings > Display |
| 0.8.30 | Set up TIGER, one box for the first start |
| 0.8.32 | Faults on a 128K Color Computer 3 fixed (Kernal 0.2.43) |
| 0.8.33 | Faster far calls, moved out of the Kernal (Kernal 0.2.44) |
| 0.8.34 | A Color Computer 3 starts in 320 x 225. NitrOS-9 drives in 512-byte form are left alone |
| 0.8.35 | Settings taken from Thistle (Kernal 0.2.45) |
| 0.8.36 | The Thistle boot disk replaces the separate launch disks |
| 0.8.37 | Programs in banks. Thistle’s settings taken at every start (Kernal 0.2.46) |
| 0.8.38 | HyFS as the system drive on a MOOH and a 512K Color Computer 3 |
| 0.8.39 | Icons that can be moved, two folder windows, TigerSHELL 0.2, Settings > Thistle (Kernal 0.2.47) |
| 0.8.40 | One 720K TIGER disk and one install disk. A fault that could damage files on a nearly full disk fixed (Kernal 0.2.48) |
| 0.8.41 | TIGER starts by itself from a HyFS drive, through Thistle (Kernal 0.2.49) |
| 0.8.42 | The deskTop runs in banks. HyFS on a 128K Color Computer 3 (Kernal 0.2.50) |
| 0.8.43 | TIGERHY.VHD, a ready HyFS drive. Faster Color Computer 3 screens |
| 0.8.44 | Faults in duplicating, moving and renaming files fixed (Kernal 0.2.51) |

| TIGER | What changed |
| --- | --- |
| 0.8.45 | Thistle 0.7. TESTING.TXT in every zip |
| 0.8.46 | TigerWRITE and TigerBASIC off the disks until their new versions are ready (Kernal 0.2.52) |
| 0.8.47 | Music and speech need a sound device. Tones and beeps on every machine (Kernal 0.2.53) |
| 0.8.48 | A Color Computer 3 starts in the right screen. Speech/Sound Cartridge fixes (Kernal 0.2.54) |
| 0.8.49 | Nine programs run from far memory (Kernal 0.2.55) |
| 0.8.51 | The driver standard: a driver in two parts (Kernal 0.2.56) |
| 0.8.53 | The Display Manager draws on any screen, through its driver (Kernal 0.2.57) |
| 0.8.54 | 16 colors by number (`DM_COLOR`). Faster hard drives (Kernal 0.2.58) |
| 0.8.57 | Scrolling for any program |
| 0.8.58 | The Kernal in two parts (Kernal 0.2.59) |
| 0.8.59 | The Draw Library, files by handles, the clipboard and the window manager. HyFS folder faults fixed (Kernal 0.2.63) |
| 0.8.60 | Pipes. Windows sized and minimized |
| 0.8.61 | Pictures in far memory |
| 0.8.63 | Verify Disk checks and repairs a HyFS drive (Kernal 0.2.65) |
| 0.8.64 | File Copy no longer damages a HyFS drive |
| 0.8.65 | A terminal for programs (Kernal 0.2.66) |
| 0.8.66 | File Copy and Disk Copy damaged files over about 7K on a MOOH and a Color Computer 3: fixed |
| 0.8.67 | The CTRL key on a Color Computer 3 (Kernal 0.2.67) |
| 0.8.68 | Room for the Kernal behind a HyFS volume |
| 0.8.69 | A memory pool on the HyFS hard drive |
| 0.8.70 | Faster pictures in the GIME’s full-screen modes. Boing Ball 3 |
| 0.8.71 | The demos |
| 0.8.72 | options > shut down |
| 0.8.74 | Format erases the drive it names |
| 0.8.75 | Two color screens for a Color Computer 3 with 512K |
| 0.8.76 | Two screens for programs (`DM_FLIP`) |
| 0.8.77 | Cut, copy and paste of files, and new quick keys on the deskTop (Kernal 0.2.68) |
| 0.8.78 | The color screens start from the launch floppy. The USER folder is called User. shutdown in TigerSHELL |
| 0.8.79 | 200 lines on the color screens. Red and blue put right in Display. Drop-down lists for programs (Kernal 0.2.69) |
| 0.8.80 | The task bar and the start menu. Window or whole screen with one key. TigerPAINT off the disks until its new version is ready |
| 0.8.81 | Programs listed by what they are |
| 0.8.82 | Computer. Volume and mute. Two install disks. A Color Computer 3 with 128K opens the TIGER menu’s programs again, which failed since 0.8.77 (Kernal 0.2.70) |

The "What's new in TIGER" page gives the changes release by release.

## Glossary

**Application:** a program that takes the whole screen and returns to the deskTop when it quits.

**Block:** an 8K piece of memory that a memory management unit can map.

**CLEAR:** the key TIGER uses as its command key.

**Desk accessory:** a small program that opens over the running program.

**deskTop:** TIGER's file manager and home screen.

**Descriptor:** the 32-byte entry in the device table that describes one device.

**Device table:** the I/O Manager's list of devices, built at every start.

**Driver:** a module that connects a manager to hardware.

**ErrorBox:** the call that shows an error to the user in words.

**GEOS:** the graphical operating system for the Commodore 64 and Apple II whose programming interface TIGER's follows.

**Jump table:** the fixed list of entry points a program calls.

**Kernal:** TIGER's small core.

**Manager:** a part of TIGER that serves one kind of request: Memory, I/O, UI or Sound.

**MOOH:** a memory cartridge for the Color Computer 2.

**Module:** loadable code with an OS-9-style header.

**Pool:** the free memory that programs and modules share.

**RBF:** the OS-9 random block file system that TIGER's disks use.

**Registry:** named settings kept in a file on the system drive.

**Scheduler:** the module that runs background tasks.

**Swap file:** a file that holds pages of virtual memory.

**Task:** a piece of work the Scheduler runs.

**TIGER/3:** the version of TIGER for the Color Computer 3, in development.

**Virtual memory:** pages that live in RAM, extra memory or swap files, mapped into windows when needed.

**VLIR:** GEOS's record-based file format.

**Volume:** a disk or other store with a name of its own.
