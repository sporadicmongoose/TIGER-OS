# TIGER change log: 0.501 to 0.6

From TIGER 0.501 (Kernal 0.901), the build with testers, to TIGER 0.516 (Kernal 0.910), the 0.6 release. Newest first.

## 0.516 (Kernal 0.910)

- **Neko is renamed Tora**, in the geos menu and the Applications folder. Its icon is the tora cat's striped head.

## 0.515 (Kernal 0.910)

- **Neko uses oneko's striped "tora" cat.** Tora is Japanese for tiger. The cat keeps the same outlines, masks and size.

## 0.514 (Kernal 0.910)

- **Neko**, a new desk accessory: a cat that chases the pointer.
  - The cat is oneko's, which is public domain. It is 32 × 32 and runs in 8 directions.
  - Left alone it sits, washes, scratches, yawns and sleeps. Held at the screen's edge, it claws at it.
  - A click or any key sends it away, and the screen is left as it was.
  - It is 8.4K and fits beside the deskTop on a 64K machine.
- **The geos menu lists up to 6 desk accessories** (it was 4).

## 0.513 (Kernal 0.910)

- **Document fonts fitted to GEOS sizes:** each 24-point size is 22–24 rows tall and under 4.3K. University's Q was trimmed.
- **The Fonts accessory** shows sizes up to 4,352 bytes, so every 24-point size now appears.

## 0.512 (Kernal 0.910)

- **New document fonts** with GEOS's names and IDs:
  - University (1), Dwinelle (4), Cory (5), Tolman (6) and Bubble (7).
  - They are drawn from fonts under the SIL Open Font License. Their licences are on the disk as System/Font Licences, together with Cronyx's terms for California, Roma and Manx.
- **deskTop split, part 2:** file > rename, file > duplicate and folder > create now run from a new "File Name" accessory. An unused test routine was removed. The deskTop went from 14.4K to 13.3K.
- **"K in Trash":** the Trash window's info line shows how much the Trash holds.
- **Fix:** the Trash accessory always worked on drive A. It now works on the drive the deskTop is showing.
- The System folder grows as needed, so it is never too full to build.

## 0.511 (Kernal 0.910)

- **The system font (BSW 8) redrawn from scratch for TIGER.** Every letter keeps BSW 8's width, so menus and dialogs lay out as before. The old font made from Berkeley's BSW 9 is gone.

## 0.510 (Kernal 0.909)

- **Joystick panel** (geos > Settings): the right or left port, the pointer speed and the double-click speed.

## 0.509 (Kernal 0.908)

- **Less flicker when dragging:** a dragged icon moves in 8-pixel steps and is redrawn just after the screen refresh begins.

## 0.508 (Kernal 0.907)

- **disk > eject** (CLEAR+E): closes the window, forgets the disk and stops the drive, so the disk can come out safely. It is refused while memory is kept in that disk's swap file.

## 0.507 (Kernal 0.907)

- **The clock is offered at a cold start**, starting from the time last set (saved in TIGER Prefs).

## 0.506 (Kernal 0.906)

- **CLEAR+SHIFT+BREAK** returns to the deskTop from a program that has stopped responding.
- **Write-protected disks no longer freeze the machine:** TIGER says the disk is write-protected (or is an RS-DOS disk).
- **Fix:** pressing Escape in a desk accessory no longer leads to "insert the system disk". The accessory's memory is now freed.

## 0.505 (Kernal 0.905)

- **6309 fix:** TIGER hung on a CoCo 3 or CoCo 2 with a Hitachi 6309 ("Please insert the TIGER system disk"). On a 6309, every sector was read from track 0. Fixed and tested in XRoar on both machines.

## 0.504 (Kernal 0.904)

- **The Trash:**
  - Every disk has its own hidden Trash. Deleting a file moves it there. If the Trash already holds that name, the file becomes "name 2" up to "name 9".
  - The waste basket shows full or empty. Clicking it opens the Trash window, which has its own **trash** menu: put back, delete for good, and empty trash.
  - Put Back returns a file to the folder it came from. If that folder is gone, the file goes to USER.
- **New full-Trash icon:** the empty can's size, no lid, with a few angular paper wads.
- **Fix:** moving a file failed with "name exists" when a file with the same name was elsewhere on the path.

## 0.503 (Kernal 0.903)

- **deskTop split, part 1:** TIGER Info, Clock Info (the analog clock) and the Settings box are separate accessories, so programs fit beside the deskTop on a 64K machine.
- **Every program opens on a stock 64K machine**, on both disks.
  - Display can load its Video driver again.
  - Opening "Clock Info" no longer opens the Clock panel, and "Notepad Notes" no longer opens the Notepad program. A name ending in a space was being treated as padding.
  - VM Test explains when there is too little swap ("needs 48K of swap").
- **Faster listings:** the apps and geos menus are rebuilt only for another disk or drive, or after a program is added or removed. Opening a disk's top level now takes about 24 sector reads instead of 207.

## 0.502 (Kernal 0.902)

- **The Classic GEOS look is the default.** TIGER's own look stays selectable in Settings > Display.
- **Artifact colour removed:** green and buff only.
- **PAL and NTSC:** the tick rate is measured at start-up (50 or 60 Hz). Checked in XRoar PAL, where the clock kept time.
- **Screen size from the Kernal** (scrWidth, scrHeight): programs read the screen's size and never assume it.
- **TempHideMouse** (a GEOS 128 call) added.
- **Fix:** System Info's page 2 no longer shows page 1's last line.

## Known issues at 0.6

- **CoCo 3 with a MOOH:** TIGER uses only the CoCo 3's own memory. The MOOH copies the GIME's memory-mapping registers, so the two can't be told apart.
- **Not implemented yet:** view by size, type, date or name, and file > print.
- **Cory 12:** its symbols (# % & ~) are rough.
- **Still to come:** the CoCo 3's system font sizes (BSW 9 and the 640-wide variant).
