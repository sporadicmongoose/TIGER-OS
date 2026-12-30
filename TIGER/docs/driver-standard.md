# TIGER's driver standard, version 1 (2026-12-28)

What a driver is, how TIGER talks to it and how the control panel shows it, for **any hardware**: inside the computer, on a port, in the cartridge slot or a Multi-Pak; TIGER's own drivers and other people's; hardware that exists and hardware to come. The constants are in `include/driver.inc`, `include/module.inc` and `include/panels.inc`.

**What is built (0.8.55):** the two parts, the match by name, far memory, the classes, and the calls FEATURES, APPLY, INFO and STATUS. The display driver uses them, and Settings > Display draws its FEATURES. The Color Computer 3's 320 x 225 screen (a test build) has the low part's calls. **What isn't yet** is in section 10. Write to the standard all the same: it is fixed.

## 1. Two parts
| | The low part | The full part |
|---|---|---|
| Where | near memory, while the device is in use | far memory; on a stock 64K read in for the call and let go |
| What | talks to the hardware, nothing else | all settings and configuration, features, name, pictures, status, slow work |
| Hardware ports | only here | **never** |
| Interrupts | may run in one | never |
| Size | as small as it can be: 1K is a good aim | up to 8K, simple or elaborate, as its developer likes |

- Two files, matched by name.
- The low part works alone, with the settings it was given.
- Timed work stays low: drawing, samples, sectors. A storage driver's low part does all the reading and writing itself.
- A full part never gives out a pointer into itself: it copies into the caller's buffer.

## 2. They find each other by name
Each driver has a **pipe name**, `Class.Name`, 28 characters at most: `Display.GIME`, `Sound.SpeechPak`. What follows the dot is also the driver's **short name**, 13 characters at most, which the control panel puts on its tab. The pipe name stands in the card of both parts, and the full part's file has that name. The full part compares the two cards (standard, class, name) and refuses another driver's. So any number of drivers can be loaded, each with its own partner.

Today the call goes straight through. When TIGER has a pipe manager it goes in underneath, in `include/drvlow.inc` alone; no driver changes.

## 3. Classes
**By what the hardware does.** This is the entry in the control panel, and the first word of the name.

| No. | Class | Name | For example |
|---|---|---|---|
| 1 | Display | `Display.` | VDG, GIME |
| 2 | Input | `Input.` | keyboard, joystick, mouse, Hi-Res interface, CoCo Max |
| 3 | Storage | `Storage.` | floppy, IDE, CoCo SDC, SD card, DriveWire, RAM disk |
| 4 | Printer | `Printer.` | serial printers |
| 5 | Serial | `Serial.` | the bit-banger port, RS-232 Pak |
| 6 | Sound | `Sound.` | Speech/Sound Cartridge, Games Master, Orchestra-90, the built-in sound |
| 7 | Clock | `Clock.` | clock chips, DriveWire's time |
| 8 | Memory | `Memory.` | a Color Computer 3's, MOOH, other RAM boards |
| 9 | Network | `Network.` | FujiNet |
| 10 | Expansion | `Expansion.` | Multi-Pak |
| 127 | Other | `Other.` | what fits nowhere yet |

**By how it is connected** (DRB_): 0 inside the computer, 1 the cartridge slot or a Multi-Pak's, 2 the serial port, 3 a joystick port, 4 the cassette port, 5 through another device.

- A board that does several jobs has a driver for each: `Memory.MOOH` and `Storage.MOOHSD`. Its INFO text may say they are one board.
- New hardware starts in Other. A new class gets the next number, from the system chat and the SDK together.

## 4. The card
At the start of both parts, after the module's header (`DRIVER_CARD`):

| Offset | What |
|---|---|
| 0 | "DR" |
| 2 | the version of this standard, 1 |
| 3 | class |
| 4 | kind: a number of the driver's own, to tell variants apart |
| 5 | machines (bits): 1 Color Computer 1/2, 2 Color Computer 3, 4 Dragon, 8 needs a MOOH |
| 6 | flags (bits): 1 interrupts, 2 the machine waits while it works, 4 kept free, 8 no full part, 128 this is a full part |
| 7 | connection |
| 8 | the pipe name, 0 after it |

The module's type is `MT_DRIVR`, with the class at +13 and the lowest Kernal version at +14. The card is at +15.

## 5. The calls
**The low part's,** the first in its export table, for START, STOP and looking:

| | Call | What |
|---|---|---|
| 0 | FIND | is the device there? Carry set if not. Leaves the hardware as it was |
| 1 | START | take the device, with the settings block in X. Carry set, X = the error: nothing has changed |
| 2 | STOP | give everything back. May be called twice. Carry set, X = DEVICE_BUSY: something is using it (a program laid out for this screen), nothing has changed |
| 3 up | the class's | display: 3 HIDE and 4 SHOW (a full-screen program comes and goes; no memory is given back), 5 COLOURS (the monitor or the palette changed), 6 PUT, 7 GET and 8 COPY (a piece of one row, a bit a dot: below), 9 SCREEN (X = its size, colours, bytes a row, bits a dot and blocks now: DSC_ in driver.inc), 10 FILL, 11 TEXT, 12 FILL256 and 13 THEME (below) |

**PUT, GET, COPY:** A = the row, B = the first group of 8 dots, X = how many groups, Y = the dots (1 = black; COPY: the row to copy from, in its own colours), U = which of the dots to draw (PUT). Always inside the screen; every register kept. The Display Manager draws with these alone and knows no screen of its own. A fill is Rectangle, a scroll is COPY row by row.

**TEXT:** A = the letters' color from now on, B = what is behind them, a color, or bit 7: nothing.

**FILL:** A = one of the 16 colors by its number, the rectangle as for Rectangle; every register kept. Only a screen with 16 colors needs it. The numbers are EGA's: 0 black, 15 white, the opposite of n is 15 - n. A screen with fewer colors gets dots, and the Display Manager makes them (DM_COLOR), once for all drivers. On a screen of 4 colors the driver applies the shared table (include/inks4.inc).

**FILL256, and the 256 color slots:** as FILL, but A = the color itself, one byte `RRRGGGBB` (8 reds, 8 greens, 4 blues). It means a color, never a place in a palette, so a program that uses it runs unchanged on better video hardware. **Only a driver whose SCREEN says 256 colors has this call,** and shows the byte as it is. For screens with fewer the Display Manager turns the byte into a mix of the colors there are, by its own tables, once for all drivers; a driver may bring a better table. (The program's call and the tables: not built yet, section 10.)

**THEME (2026-12-30; both color screens have it since 0.8.78):** X = the theme's second record (docs/themes.md, XT_), or 0: the driver's own colors again. The driver copies what fits its screen, XT_PAL16, or XT_PAL4 and XT_MIX4, for the monitor set; an offset of 0 there: it keeps its own. No address is kept, every register is.

What only START and STOP need may be let go in between: the module is loaded again for them, and only what works stays in near memory. 1K is the aim; a screen's drawing takes more (the first is 3.8K, in the old screen's place).

**The full part's,** in this order:

A call it doesn't have answers carry set, X = INV_PARAM. "U card" is the caller's card.

| | Call | In | Out |
|---|---|---|---|
| 0 | FEATURES | X buffer, D size, U card | the settings and buttons (docs/drivers.md, 2) in the buffer; Y = its pages' names, 0 if none |
| 1 | APPLY | A = the setting changed | used at once |
| 2 | INFO | X buffer, D size, U card | who it is |
| 3 | PANEL | A = 0 draw, 1 a click, 2 a key, 3 closing | its own page, if it has one |
| 4 | STATUS | X buffer, D size, U card | how it is now |
| 5 | ACTION | A = the button, X buffer, Y size, U card | what to say after it (empty: nothing) |
| 6 up | the class's | | display: 6 MODES |

**INFO's record** (DRI_: places from its start, 0 for what isn't there): name, maker, text, icon, logo, and the smallest screen its own page needs. The texts and pictures follow. A picture is: bytes a row, rows, then the dots, 1 bit each, 1 = black. Icon: 24 x 21 at most. Logo: 96 x 40 at most.

**STATUS:** lines, each a label and a value, both ended by 0; an empty label ends them. "Slot" / "2", "Card" / "none in", "Free" / "12 MB". It reads, it changes nothing.

**Buttons** stand in FEATURES among the settings: kind `ST_BUTTON` (9), its number, its label. "Test sound", "Print a test page". What destroys something (Format) asks first; the driver's text says what will be lost.

**A setting that waits for the next start** (a screen's size: programs lay themselves out when they start) has ST_NEXT (+ $40) on its kind. The control panel says so beside it; APPLY keeps it and changes nothing.

**The least a driver must give:** the card, a name in INFO (28 characters at most), and FEATURES (an empty table will do).

## 6. The control panel
**It knows nothing about hardware. It draws what drivers give it.**

1. **It finds the drivers by looking:** the files in System with type `MT_DRIVR`, DRF_FULL in the card and this machine's bit. No list is kept anywhere else.
2. **One entry in the list for each class,** in the order of section 3. (A pak is shown under Multi-Pak as well: section 8.) A class without a driver isn't shown.
3. **One tab for each driver of that class,** with its short name (section 2). The one in use is marked. With one driver there is no row of tabs. More than fit: arrows at the ends. So two drivers never share a page, and none can touch another's.
4. **On the tab, the system draws:** icon or logo, name, maker and text; STATUS; then the settings and buttons from FEATURES, on the driver's own pages if it names some.
5. **Or the driver draws its own page** (PANEL), like a plug-in. If it can't be opened or doesn't fit the screen, the system's page is shown.
6. **The user may change** a device's name and icon. Kept with the user's settings, never in the driver.
7. **OK keeps the settings, Cancel applies the old ones.** A button acts at once.

**Any screen size.** A driver says *what* there is; the control panel decides *where* it goes.
- FEATURES has no positions and never will: more columns on a wide screen, more pages or scrolling on a small one.
- A page of the driver's own is told its place (r2L, r2H top and bottom, r3, r4 left and right) and must fit the smallest screen its machine normally has: **256 x 192** for a Color Computer 1 or 2 and the Dragon, **320 x 225** for a driver that is only for a Color Computer 3.
- Pictures aren't scaled. The logo is left out before a control is.

**What isn't hardware isn't in a driver.** Wallpaper, background and icon names go to an entry of their own, Desktop. (The display driver still carries them until that entry exists.)

**A driver's features are only its own, and true now.** What can't be used is left out, not greyed.

## 7. Keeping the settings
Each driver has its own space in TIGER's settings, under its pipe name: 64 bytes at most, or a file of its own for more. FEATURES' table names the settings' block in memory; its place in TIGER Prefs is $FF for "under my name". The drivers with a fixed place there now keep it until they are moved over.

## 8. The Multi-Pak
`Expansion.MultiPak` is **the only driver that switches slots.**
- A cartridge driver asks it for its slot, does its work and gives it back; the slot chosen before returns. It holds it for a whole sector, not a byte.
- **Its entry has a tab for each pak:** first its own, with the four slots and what is in each, then one for every driver whose card says "cartridge slot" and whose device was found: Orchestra-90, the floppy controller (RS-DOS), IDE and so on, in the order of their slots.
- **A pak's tab there is the driver's own page, the same one its class shows,** not a copy: the control panel asks the same driver the same calls. One set of settings; a change in one place is a change in the other. The driver does nothing for it and doesn't know where it is shown.
- **The slot** comes from the driver's STATUS: a line with the label "Slot" and the value 1 to 4, or "?" where it can't be told. Every cartridge driver gives this line.
- A device that answers in every slot (a MOOH) is placed there by the user.
- With no Multi-Pak the call does nothing and succeeds, so a cartridge driver needn't know.

## 9. The rules
0. **While `scrWidth` isn't 256 nothing may write at SCREEN ($0400):** a larger screen's driver runs there. Draw through the calls.
1. Only low parts touch hardware, each only its own device.
2. A driver asks nothing about its caller. What it needs comes in registers.
3. What it takes it gives back: memory, blocks, vectors, jump-table entries, interrupts, the slot.
4. It keeps a copy of every register it writes and never reads back one that can't be read.
5. Its part of a frame's interrupt is short. With interrupts off for longer than a frame it puts the clock right after (AddTicks).
6. **A driver never changes the computer's speed;** its delays are right at the speed set. If its device has trouble at that speed, the driver slows its own dealings with the device (waits between accesses) and leaves the computer's speed alone.
7. A call it doesn't have is an error, never a crash and never silence.
8. It says what it can do, never more.
9. Looking for the device harms nothing: several cartridges answer at the same addresses, so it reads before it writes and puts back what it changed. If it can't be found safely the user chooses it.
10. On screen it says "Color Computer", and names the device as its box does.
11. The full part follows the program rules: any address, no ports.

## 10. Not built yet, and whose
| What | Who |
|---|---|
| The control panel of section 6: finding drivers, classes, driver tabs, INFO, STATUS, buttons, PANEL, the user's names and icons; the paks' tabs under Multi-Pak; the Desktop entry | applications; its look: UI |
| Settings kept under a driver's name; the loader refusing a wrong class or a newer version | the system |
| The Multi-Pak's driver, and the cartridge drivers asking it | the system |
| The low part's FIND, START and STOP for the drivers there are (TIGER/3's 320 x 225 screen has them) | the system |
| The 256 color slots for programs: the call in the Display Manager and its tables for 16, 4 and 2 colors, in far memory | TIGER/3; the tables: UI |
| The template, `drvtest.py` and the guide | SDK |
| The other drivers moved over: sound, input, printer, then storage last, as its interface is published | the system, with their owners |

## 11. Writing one
```
; the low part                              ; the full part, file "Sound.MyPak"
        include "driver.inc"                        include "driver.inc"
card    DRIVER_CARD MC_SOUND,1,3,0,1        card    DRIVER_CARD MC_SOUND,1,3,DRF_FULL,1
        fcn     "Sound.MyPak"                       fcn     "Sound.MyPak"

        clr     dl_fx,pcr   ; FEATURES      features leay   table,pcr
        leau    card,pcr                            pshs    d
        ; X = a buffer, D = its size                ldd     #table_end-table
        lbsr    drv_call                            std     dr_n,pcr
        ...                                         puls    d
DL_N    equ     DRX_CLASS                           ; falls into drv_answer
        include "drvlow.inc"                        include "drvfull.inc"
```
The control panel opens a full part the same way: `drvlow.inc`, with a copy of the card it read from the file. A whole example: `drivers/video.asm` and `drivers/vidfull.asm`; its test: `tools/test_video3.py`.

## 12. What may change
Version 1 stands: the classes, the card, the names, the order of calls 0 to 5, INFO's record and the settings table's kinds stay as they are. New calls and kinds are added after the ones there are. Anything that would break a driver made to version 1 makes version 2, and TIGER goes on taking version 1.
