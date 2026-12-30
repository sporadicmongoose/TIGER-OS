# Testing TIGER on a real Color Computer

TIGER has been tested in emulators; reports from real machines are what it needs most. Half an hour with the first list
below helps. So does "it didn't start", if you say what you saw.

## Before you start
- **TIGER is experimental. Use a card or a drive with nothing on it that you need.** Never try it on your only copy.
- Writing an image to a CF or SD card erases that card. The install disk erases the drive or partition you choose.
- You need a Color Computer 2 or 3 with 64K or more, Extended BASIC and Disk BASIC 1.1 (or SDC-DOS), a mouse or
  joystick in the right port, and a hard drive or an SD card. A floppy alone isn't enough to use TIGER.

## Starting it
| You have | Do this |
|---|---|
| CoCo SDC | Copy TIGERHY.VHD to the SD card. `DRIVE 0,"TIGERHY.VHD"`, then `DOS`. Use drive 0: from drive 1 it doesn't start yet |
| IDE (Glenside, SuperIDE) with a CF card | Write TIGERHY.VHD to the card with a PC's imaging program. THISTLE.DSK on a real floppy in drive 0, then `DOS` |
| DriveWire, FujiNet | LNCHHD.DSK as the floppy, TIGERHD.VHD on the server, 57,600 bps |
| MOOH with an SD card | Write MOOHSD.IMG to the card; LNCHHD.DSK in drive 0, then `DOS` |

If TIGERHY.VHD (TIGER's new file system) doesn't start, try TIGERHD.VHD the same way and tell us which of them did.
Starting takes one to two minutes on a Color Computer 2.

## 1. The first half hour
1. Does it start? If not: what was the last thing on the screen?
2. Go through "Set up TIGER". Is the text sharp, are the colors right?
3. Does the pointer follow the mouse or joystick smoothly, into all four corners?
4. Open the drive (HD0: or SD0:), then a folder in it.
5. Open Calculator, then Notepad. Write a line, close Notepad (it saves by itself), open it again. Is the line there?
6. Duplicate a file, rename the copy, drag it into a folder, then drag it to the Trash and put it back.
7. Wait until the drive has been quiet for ten seconds, switch off, start again. Is everything where you left it?

## 2. If you have more time
- The beep when TIGER warns you: does it sound like one? Nobody has listened to it on a real machine yet.
- With a Speech/Sound Cartridge, an Orchestra-90 or a Games Master Cartridge: Music, and Say & Play. How do they sound?
- Solitaire or Chess, then back to the deskTop.
- Settings > Display: each screen offered. On which monitor or TV?
- The reset button while the deskTop shows.
- Leave it on for an hour. Does the clock keep time?
- INSTALL1.DSK and INSTALL2.DSK (720K floppies) on an empty drive.
- A 6309, 50 Hz, a Multi-Pak with several cartridges: just say that you have it. That alone is useful.

## What to send
Copy this and fill in what you know:

    TIGER version:
    Computer (1, 2, 3; NTSC or PAL):
    Memory; 6809 or 6309:
    Disk ROM (Disk BASIC 1.1, SDC-DOS, HDB-DOS...):
    Drive (CoCo SDC, IDE + card, DriveWire...):
    Multi-Pak, and what is in each slot:
    Mouse or joystick; monitor or TV:
    Which file you started:
    What worked (numbers from the lists):
    What didn't, and what the screen said:

A photo of the screen is worth more than a long description. If a disk was damaged, please keep it as it is: the damage
shows what went wrong.
