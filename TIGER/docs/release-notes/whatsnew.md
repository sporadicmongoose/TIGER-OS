# What's new in TIGER: 0.720 to now

As of 19 December 2026

TIGER went from 0.720 to 0.757 between 12 and 19 December 2026. The biggest changes are a Task Manager you can open from anywhere with SHIFT+CLEAR+BREAK, background tasks, support for the virtual hard disks that emulators provide, devices shown by name instead of drive letters, a 360K disk pair, errors explained in plain words, a RAM disk on the CoCoPSG, disk partitions, keyboard control of menus, dialog boxes and windows, printing, a redesigned Settings window, and an open-source licence that lets anyone choose the licence for their own programs. Several fixes also make the deskTop's windows and the Trash work properly on a 64K Color Computer 2.

## Highlights

- **Task Manager.** Press SHIFT+CLEAR+BREAK once to open it over whatever is running. Press it twice to go back to the deskTop. Press it seven times within two seconds to restart TIGER. It shows live CPU, memory and swap graphs, your devices, TIGER's modules and any background tasks.
- **Background tasks.** Programs can now start tasks that run beside them. TIGER loads this only when a program first needs it, so it uses no memory otherwise.
- **Starts from an emulator's virtual hard disk.** A new Virtual HD driver lets TIGER boot from the hard disk image that popular emulators attach.
- **Devices by name.** Drives are shown as FD0: (floppy), HD0: (hard drive), SD0: (SD card) and DW0: (DriveWire), with the disk's name beside them. Drive letters remain only for old GEOS programs.
- **Errors in plain words.** When something fails, TIGER now says what went wrong and what to do, for example "The disk is write-protected", with the error's number and name under it. Programs can ask for the same messages.
- **Open source.** TIGER's source is released under the GNU General Public License, version 2 or later. Anyone can write a program for TIGER and choose any licence for it, including a closed-source one.
- **RAM0.** The CoCoPSG's 512K of RAM can be a drive. TIGER also uses it for swap, ahead of any hard drive.
- **A 360K disk pair** for smaller floppy systems and CoCo SDC devices.
- **Fixes you will notice:** windows on a 64K Color Computer 2 have their frame, title bar and clock again; the Trash opens again; a program started from drive B returns to drive B; a Color Computer 3 starts from an IDE hard drive again; and more floppy controllers are recognised.
- **A tidier look.** Title bars have a defined text area and stripes, and the interface stays black and white on a Color Computer 2, with orange stripes possible on NTSC screens.

* **Partitions.** A disk can now be divided into partitions, each with its own type and name, and a new Partitions tool in Disk Utilities shows how a disk is divided. Creating, deleting and resizing partitions follows in later versions.
* **Folder windows work on a 64K machine.** A drive's window no longer opens empty with "0 files" on a 64K Color Computer 2 that has a hard-disk or RAM0 driver loaded.
* **Keyboard control.** Every dialog box, the menus and the deskTop’s windows can now be used without the mouse: arrows move, ENTER chooses, BREAK leaves.
* **Printing.** Settings has a Printer panel, and programs can print text and graphics through TIGER without knowing which printer is attached.
* **A new Settings window.** One window lists the categories at the left; choose one to open its panel.
* **Task Manager in the menu.** It is in the geos menu as well as on SHIFT+CLEAR+BREAK.
* **Partitions can be changed.** The Partitions tool can now create, delete, rename and retype partitions.

## Version by version

Newest first. Dates are 12 to 19 December 2026. The Kernal and TigerWRITE numbers are in brackets where they changed.

### 0.757 (19 December)

- **Printing.** *Settings > Printer*, or a click on the Printer on the desk, sets the printer on the serial port: None, Text only, or Epson ESC/P and compatibles; its speed (600 to 9600 baud); its busy line (wait or none); and its line ends (CR or CR+LF). When you choose OK with a printer set, TIGER offers a test page. The “None” printer takes everything and sends nothing, so programs can be tried without a printer.
- **A redesigned Settings window.** One window lists the categories at the left (Display, Keyboard, Joystick, Sound, Printer, Clock, Drives, Memory, Multi-Pak if present, and System Info), with the chosen one’s name and a short summary at the right. UP and DOWN choose, ENTER (or a second click) opens, BREAK closes. The panels still open in their own windows for now.
- **Task Manager in the geos menu.** Before, only SHIFT+CLEAR+BREAK opened it. Its Devices page now lists the printer (SP0:).
- **For programmers:** six new I/O Library calls print text and graphics: PR\_OPEN, PR\_TEXT, PR\_GFX, PR\_PAGE, PR\_CLOSE and PR\_DIMS (Kernal 0.2.18).

### 0.756 (19 December)

- **Partitions can be changed.** The Partitions tool has a row of buttons: New, Delete, Name, Type, Undo, Apply and Close (keys N, D, R, T, U, A). New, on free space, asks for a name, then a size in K, with all the free space offered. Type steps through TIGER, NitrOS-9, RS-DOS and Swap.
- Nothing is written until you choose Apply. Undo takes back the last four changes. Apply writes the table, gives each new TIGER or NitrOS-9 partition an empty volume and each new swap partition its header, then asks you to restart to use them.
- A partition that a drive is using cannot be deleted or retyped. It can still be renamed.
- In dialog boxes, the arrow keys now reach a program’s own icons too, and ENTER runs the one with the focus. Disk Utilities can be used from the keyboard: disk > utilities, the arrows, ENTER.
- Fixed: reading the partition table could leave it in the disk cache in place of the volume’s first sector.

### 0.755 (19 December, Kernal 0.2.18)

- **Dialog boxes.** RIGHT, DOWN or TAB move the dotted focus to the next button, and LEFT or UP to the one before, going round at the ends. ENTER presses the button that has the focus. A box with no default button, such as Yes or No, starts with none: the first arrow key puts the focus on the first or last button. ENTER with nothing focused works as before.
- **Menus.** CLEAR+1 also opens the menu bar, as CLEAR and CLEAR+0 already did. The arrows move, ENTER chooses and BREAK leaves.
- **The deskTop.** With a window open, the arrows move the selection (LEFT and RIGHT one file, UP and DOWN one row, the view scrolling a row at a time) and ENTER opens the selected file or folder. With no window open, ENTER opens the selected disk. UP with nothing selected still goes to the folder above. LEFT and RIGHT no longer turn pages; the keys 1 to 9 still do.

### 0.754 (19 December)

- The TIGER Info box now spells out TIGER’s full name in four lines: “TRS-80 Interactive Graphical”, “Environment and Research”, “Operating System” and “GEOS 2.0 API Compatible System”.

### 0.753 (15 December)

- **Mouse mode for the pointer.** In *Settings > Joystick*, the Port choice gains “Right mouse” and “Left mouse”. In mouse mode the stick’s position is the pointer’s position, instead of “push to move”. It is meant for devices that report a position, such as Tandy’s Color Mouse. Each axis is read at full joystick precision every 60th of a second, so the pointer moves in steps of 4 pixels across and 3 lines down, and every corner of the screen can be reached. The choice takes effect from the next start-up.
- **Start-up works when TIGER is launched from a floppy to a hard drive.** The Start-up module was in System/Drivers, which the Kernal searched before the hard drive’s search path was ready, so it was skipped silently: no theme, no pointer reader and no device names. It now lives in System. This affects every launch disk (IDE, virtual hard disk, CoCo SDC, DriveWire and others).

### 0.752 (15 December)

- Fixed: text in the outline and italic styles was not spaced correctly and could crash.
- Fixed: a crash during start-up from a hard disk on a 64K machine when memory was short. File Tools is now kept for as long as one of its routines runs.
- A virtual hard disk launch disk now reaches the deskTop on emulated systems where it stopped before.

### 0.751 (15 December, Kernal 0.2.16)

- Floppy controllers that show no index pulses, as some emulated controllers do, were taken for an empty drive. TIGER could not read its system disk, and the start-up box appeared with no text at all. The floppy driver now asks the controller for a track ID when it sees no pulse, and a disk is present if the controller answers within half a second. On real hardware with no disk nothing answers and nothing changes.

### 0.750 (15 December)

- Partitions, the first stage. A new tool, Partitions, is in System and opens from Disk Utilities, where it starts a second row of icons. It shows the drive picker and the disk's ID, the disk drawn as one bar to scale, and a list of each partition's name, type, size and the drive using it, with the free space between. Select a partition to see its start and ID.
- Making, deleting, renaming, resizing and moving partitions come in the next stages, applied together when you choose Apply.
- The 360K system disk's swap file is now 24K, down from 32K, to make room.

### 0.749 (15 December, Kernal 0.2.15)

- The deskTop's folder windows open with their files again on a 64K Color Computer 2 that has a hard-disk or RAM0 driver loaded. When a part of TIGER has no room, File Tools is let go as well.
- If the File Manager cannot be read for a listing, the deskTop shows an error message instead of an empty window.

### 0.748 (15 December)

- Partition tables. A disk's first sector can carry a table of up to seven partitions. Each has a type (TIGER, NitrOS-9, RS-DOS or swap), a start and size, a name of up to 16 characters and its own ID, and the disk has an ID too.
- At start-up TIGER gives each drive a partition. On IDE and the MOOH's SD card, drives take the TIGER or NitrOS-9 partitions in order. On the CoCo SDC, DriveWire and the virtual hard disk, each drive takes the first partition of its own image. A disk with no table works as before.

### 0.747 (15 December, Kernal 0.2.14)

- Disk drivers now receive 24-bit sector numbers and a drive's starting sector, so a drive can begin part-way into a disk. IDE keeps its 16MB slices for now. A volume is still 16MB at most (65,536 sectors).

### 0.746 (15 December)

- **RAM0, a RAM disk on the CoCoPSG.** Its 512K of static RAM works as a drive named RAM0:. Choose it for a drive in *Settings > Drives*. At start-up TIGER writes an empty volume of 2,034 sectors (about 500K) with a 256K swap file if it finds none. It keeps its contents over a reset but not over power-off.
- **RAM0 is the swap drive,** ahead of any hard drive, because it is the fastest swap there is.
- A RAM disk only ever uses real RAM, never flash and never memory that could itself be swapped out.
- **Fixed in 0.749:** on a stock 64K Color Computer 2 with a large drive driver loaded (an IDE drive as a third drive, or RAM0), the deskTop's window for drive A could open showing "0 files".

### 0.745 (14 December)

- **Errors are explained.** A failed disk or file action now shows a message in plain words, then what it concerns, then the error's number and name. For example: "The drive does not answer, or there is no disk in it. FD1: Error 13 (DEV\_NOT\_FOUND)". The deskTop uses it when a program cannot be loaded.
- If TIGER cannot load its message text (memory full, or a recovery disk), it shows the number alone.
- **Two new calls for programmers,** ErrorBox and ErrorText, show an error or return its message as a line of text. Every error code and message is listed in the manual's Appendix B.

### 0.744 (14 December)

- **TIGER is open source.** The source is under the GNU General Public License, version 2 or later, with an exception that lets a program running on TIGER use any licence. The libraries, headers and start-up code are under the Lesser General Public License with an exception for linking. Every source file names its licence, and the full texts are included.
- **No GEOS material.** TIGER now carries its own fonts (TIGER 8 and TIGER 9) and its own fill patterns. The plain patterns keep the numbers GEOS programs expect.

### 0.743 (14 December)

- **System Info's memory page names swap files by device,** such as "HD0: 1024K", where it used to say "C:". A drive that is not set up shows a dash.
- Room was freed in the Kernal by moving the swap-file scan into File Tools.

### 0.742 (14 December)

- **The deskTop is smaller.** Building the apps and accessories menus moved into the File Manager, so the File Selector has room again on a 64K Color Computer 2.
- **The File Selector comes back after an accessory** on a 64K machine. TIGER no longer lets go of the File Manager while it is in use.

### 0.741

- **The status line is clear after Put back** in the Trash.
- **A Look Book theme** is built, with window titles at the left. It is not on the disks yet.

### 0.740 (13 December)

- **Devices by name everywhere.** The deskTop's window title is the volume's name and its path line reads like FD0:/Volume/Folder. A drive whose disk is not known shows its device name, such as FD1:. The File Selector, messages ("There is no disk in FD1:"), the apps menu, Format, Disk Utilities, Disk Copy, File Copy, Swap Files, System Info, Settings and the other system programs do the same.
- **file > open with nothing selected works again.**
- **The File Selector on a MOOH or Color Computer 3** now lives in memory block C beside the VM Manager. Its list holds 40 names, where it held 64 before.
- The Task Manager knows the virtual hard disk.

### 0.739 (13 December)

- **TIGER now starts from the virtual hard disk.** In 0.738 the driver loaded but the drive was not counted as a hard disk, so TIGER asked for the system disk. It now finds its system there, as it does on IDE, CoCo SDC and the MOOH's SD card. Tested with a launch disk in drive 0 and the TIGERHD.VHD image as hard disk 0: the deskTop opens from drive C.
- **Two hard disks work.** The first emulator hard disk is hard disk 0 and the second is hard disk 1.
- System Info names the kind: "virtual hard disk".

### 0.738 (13 December)

- **A Virtual HD driver** for the hard disk that emulators give a Color Computer. The release's TIGERHD.VHD works as that disk as it is. Boot LNCHVHD.DSK (in the hdd zip) from floppy drive 0 with the image attached as the hard disk. Drive C is then the virtual hard disk and drive B stays a floppy. A read-only image gives "write protected", and no image gives "device not found".
- The drive settings name the new kind.

### 0.737 (13 December)

- **The Trash opens again.** On a disk whose Trash folder had not been looked at yet, *file > delete* and double-clicking the waste basket did nothing. That is fixed.
- **The deskTop has more room.** The Trash's rarely used parts (opening it, put back, empty, eject) now load only when used.

### 0.736 (13 December)

- **Windows on a 64K Color Computer 2 are whole again.** Since 0.733 they had lost their frame, title bar and path line, and the menu bar its clock. The Scheduler now loads only when a program first starts a task.
- **More floppy controllers work:** the WD1770 and WD1772 are now recognised on the first Restore. The FD-502's WD1773 already worked.

### 0.735 (13 December)

- **A little room freed in the Kernal.** Three leftover items were removed, as a first step in making room for new features. You will notice nothing.

### 0.734 (13 December)

- **A Color Computer 3 starts from an IDE hard drive again.** 0.733 left the deskTop one page short, so it asked for the system disk. The Scheduler is now smaller.
- **The Task Manager's Devices page** showed blank or garbled volume names on a MOOH or Color Computer 3. That is fixed.

### 0.733 (13 December)

- **Background tasks.** A new Scheduler module runs tasks beside the program. On the Color Computer 2 a task runs until it yields, sleeps or ends, and the main loop runs every ready task once a pass. A new call, Sched, starts, lists and ends tasks.
- **The Task Manager** lists background tasks under Tasks, as Running or Asleep.

### 0.732 (13 December)

- **Title alignment is part of the theme:** centred in the bar (TIGER's own theme) or at the left just after the close box. A long title is cut at a whole word before the stripes.
- **New device icons** for mouse, keyboard, joystick, serial, clock, screen and network, and new mock-ups of the File Selector's list view.

### 0.731 (13 December)

- **Title bar text** is centred between set margins and never runs into the stripes.
- **The title bar's stripes** are white on every screen.
- **On the Color Computer 2 the interface stays black and white.** Artifact colour is only for programs' own content.

### 0.730 (12 December)

- **Themes know what screen they draw on:** black and white, or artifact colour on an NTSC television. The title bar's stripes can then be orange.
- **The Kernal's version number has three parts** (0.2.0 now). The old 0.001 to 0.999 series is renamed 0.1.1 to 0.1.999. TIGER's own number is unchanged.
- **New mock-ups** for the File Selector with device names, the Computer view, and alerts.

### 0.729 (Kernal 0.1.999)

- **SHIFT+CLEAR+BREAK** now has three jobs, counted over two seconds: once opens the Task Manager, twice returns to the deskTop whatever the program is doing, and seven times restarts TIGER.
- **The Task Manager is in the TIGER menu,** after Settings, instead of being hidden among the accessories.
- **A CPU graph** shows whether the processor is idle, working for TIGER or working for a program. "Show Kernal time" draws TIGER's share in black.
- **Smoother graphs.** They now sweep across the screen and redraw one column a second, which is far quicker on a Color Computer 2.
- **More device names:** KBD0: (keyboard), MS0: (mouse), JOY0: and JOY1: (joysticks), SND0: (sound), CLK0: (clock) and SCR0: (screen).

### 0.728 (Kernal 0.1.998)

- **Dimmed menu items are easier to read.** One dot in four is lit instead of a checkerboard, so small text stays legible.
- **New default icons** are in place for the deskTop to use, and new look mock-ups cover sign-in, first start, the User Manager and the Task Manager. The deskTop doesn't use them yet.

### 0.727

- **The Task Manager shows TIGER's managers:** Memory, I/O, UI and Sound, with their parts listed under each.
- **Devices are named, not lettered:** FD0:, FD1: and so on, with the disk's volume name beside each. Reserved names for the future are S0: to S255: (serial), N0: (Ethernet), WF0: (Wi-Fi), P0: (parallel printers) and SP0: (serial printers).

### 0.726

- **The I/O Manager** now loads as a module at start-up, taking the disk cache and the sector-checking code out of the Kernal. You will notice nothing, but it frees room for new features, and the floppy driver now has more space.
- **The key is called SHIFT+CLEAR+BREAK** on screen and in documents from now on.

### 0.725

- **The Task Manager, first version.** A full-screen accessory with four pages: *Tasks*, *Performance* (live memory and swap graphs), *Devices* (by name, with no drive letters) and *Modules*.

### 0.724 (Kernal 0.1.997)

- **One Floppy Format module** now serves both the Color Computer and the Dragon. Formatting works as before.

### 0.723

- **A 360K disk pair:** OS360.DSK and APPS360.DSK, 40 tracks and two sides, for smaller floppy systems and CoCo SDC-type devices. The OS disk carries the California and University fonts, a 16-page Notepad file and a 32K swap file.
- **156K disks are retired.** They are kept only for TIGER's own tests, and new small disks use the 360K format.
- **The Dragon's floppy driver is now named Dragon Floppy.**

### 0.722

- **A device table:** TIGER builds a list of its drives at every start and gives each a short name: FD0, FD1, HD0, SD0 or DW0.
- **Three new calls for programmers** list, describe and find devices by letter, short name, volume name or disk ID.
- **Fixed:** formatting on a Dragon loaded the Color Computer's module.
- **The 156K disk** no longer carries the Becker driver, to make room.

### 0.721

- **Formatting is a separate module** (Floppy Format), freeing space in the boot driver. Formatting works as before.

### 0.720

- **Fixed:** a program started from drive B's window came back to drive A's window when it quit. TIGER now returns to the same drive, window and folder. If a drive is no longer set up in Settings, it falls back to the system drive.
- **Known issue:** in an emulator, about 4% of floppy reads fail once and succeed on retry. The data is right, but reads are a little slower.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
