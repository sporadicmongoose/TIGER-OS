# TIGER 0.6 — notes for testers

TIGER 0.516, Kernal 0.910.

TIGER is a GEOS-compatible operating system for the Tandy Color Computer 2 (CoCo 3 support is still in progress).

## The disks

- **tiger-720k-80track.dsk**: 80 tracks, double sided, no swap file. This is the main test disk.
- **tiger-360k-40track-swap32k.dsk**: 40 tracks, double sided, with a 32K swap file, for 40-track drives.

To start TIGER, boot the disk with `DOS` from Disk BASIC. NTSC machines are the main target, and PAL is supported (TIGER measures the frame rate at start-up).

## What's new since 0.501

- **The Classic GEOS look** is now the default. TIGER's own theme is still available in Settings > Display.
- **Programs fit on a stock 64K machine.** Every program on both disks now opens. Display can load its Video driver again.
- **The Trash.** Every disk has its own hidden Trash.
  - Deleting a file moves it to the Trash. If the Trash already has a file with that name, it is renamed "name 2" up to "name 9".
  - The waste basket looks full when the Trash holds something. Click it to open the Trash window, which has its own **trash** menu: put back, delete (for good), and empty trash.
  - Put Back returns a file to the folder it came from. If that folder is gone, the file goes to USER.
  - The window's info line shows how much the Trash holds ("n K in Trash").
- **disk > eject** (CLEAR+E) closes the window and stops the drive so the disk can come out. It refuses while memory is kept in that disk's swap file.
- **The clock is offered at start-up**, starting from the last time you set.
- **Joystick panel** (geos > Settings): choose the right or left port, the pointer speed and the double-click speed.
- **CLEAR+SHIFT+BREAK** returns to the deskTop from a program that has stopped responding.
- **Write-protected disks** no longer freeze the machine. TIGER says the disk is write-protected.
- **Fonts.**
  - The system font has been redrawn from scratch for TIGER. Letter widths are unchanged.
  - New document fonts with GEOS's names and IDs: University, Dwinelle, Cory, Tolman and Bubble. California, Roma and Manx are still included.
- **Tora** (geos menu, or Applications): a cat that chases the pointer. Leave the pointer still and it sits, washes, scratches, yawns and falls asleep; move it and the cat wakes and runs. Held at the screen's edge, it claws at it. A click or any key sends it away. The cat is oneko's own striped "tora" cat (tora is Japanese for tiger; public domain), after the PC-9801 original and the Mac version.
- **Faster folder listings.** Opening the disk's top level used to take about 207 sector reads; it now takes about 24.
- **Smoother dragging:** a dragged icon moves in 8-pixel steps and flickers less.
- **6309 fix:** TIGER no longer hangs on a machine with a Hitachi 6309.
- **Under the hood:**
  - file > rename, file > duplicate and folder > create now run from the "File Name" accessory.
  - TIGER Info, Clock Info, Settings and the Trash are accessories too.
  - Splitting these out keeps the deskTop small enough for 64K.

## Please try

1. Delete a file, open the waste basket, put it back, then empty the Trash.
2. Delete two files with the same name from different folders.
3. Rename and duplicate a file, and create a folder, on drive A and on drive B.
4. Use eject with the 360K disk while a program is using swap memory, and again with nothing running.
5. Use the left joystick port (Joystick panel).
6. Press the reset button while the deskTop is showing (a warm start), and tell us what happens.
7. On a PAL machine, check that the clock keeps time.
8. Open Tora, lead the cat around, let it fall asleep, then send it away: the screen should be left as it was.
9. Use a write-protected disk: try to delete, rename, or copy to it.

## Known issues and limits

- **CoCo 3 with a MOOH:** TIGER uses the CoCo 3's own memory and not the MOOH's. The two cannot be told apart, because the MOOH copies the GIME's registers. System Info counts only the CoCo 3's own memory.
- **Not implemented yet:** view by size, type, date or name, and file > print. These show "not yet".
- The document fonts are first drafts: Cory 12's symbols (# % & ~) are rough, and some sizes will be touched up.
- Font sizes on the disk: University, Cory and Tolman 12 and 24; Dwinelle 18 and 24; Bubble 16 and 24.
- The 640-wide and CoCo 3 versions of the system font are still to come.
- **Speech/Sound Pak: plug the mouse or joystick into the LEFT port** and choose Left in the Joystick panel. The CoCo uses one switch to choose both the joystick axis being read and the sound heard. On the right port, each of the mouse's 60 reads a second briefly switches the speaker to the DAC, which buzzes under the cartridge's music and speech. On the left port, reading X keeps the speaker on the cartridge and reading Y only silences it for a few microseconds, so the sound is clean.
- **The Productivity disk (0.607):** with the 156K disks, put Productivity in drive B (set two drives in Settings > Drives) and open it: Tora, Music and Say & Play are in the apps menu. It is not bootable. (0.609: the Calculator is back on the OS disk.)
- **Sound devices (0.606):** Music and Say & Play play on whatever there is: the Speech/Sound Cartridge if it is plugged in, else the computer's own sound. An Orchestra-90 or a Games Master Cartridge cannot be detected: choose it in Settings > Sound (the Games Master's Multi-Pak slot too). On a CoCo 2, the computer's own sound is made with interrupts off: the pointer rests while a song plays, and any key or click stops it. On a CoCo 3 the pointer keeps moving. (0.611) Set the Games Master Cartridge's own Multi-Pak slot in Settings > Sound: if the slot chosen is the floppy controller's (or "no Multi-Pak" with a Multi-Pak), TIGER does not use the GMC and plays on the CoCo's own sound instead.

## Reporting

Please include:

- your machine (CoCo 2 or 3, NTSC or PAL, 6809 or 6309, and how much memory);
- your drives (40 or 80 tracks);
- what you did, what you saw, and a photo of the screen if you can.
