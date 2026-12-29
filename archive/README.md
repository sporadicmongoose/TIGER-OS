# Early TIGER, before the GitHub history

The repository's history starts at 0.710 (2026-12-05). These folders keep two early states,
recovered from an early git bundle of the project (history from 2026-10-29). The project was still called CoCo GEOS then; the source folder is `cocogeos/`.

| Folder | What | Disk |
|---|---|---|
| `2026-10-28/phase0/` | The boot test, the first TIGER code that ran: does the boot track load, does all-RAM mode work, where do interrupts go. | `BOOTTEST.DSK` |
| `2026-10-28/phase1/` | The first Kernal, 0.1: 2,096 bytes. Start-up, the 60 Hz interrupt, the keyboard and the reset button; it echoes what is typed. | `KERNAL01.DSK` |
| `2026-10-29/` | "Phase 2 step 12, speed pass": TIGER KERNAL 0.2 PHASE 2, the Kernal test screen (patterns, fonts and styles, lines, icons, the menu bar, typing). | `TIGER.DSK` |
| `2026-10-31/` | The first deskTop (file window, drive icons, Printer, Trash) and the test apps (GeoWrite, GeoPaint, TIGER Guide, Calc09, Terminal). | `TIGER.DSK` |

**2026-10-28** is as it was. Both disks are the originals, byte for byte. The source was recovered from
that day's assembly listings and builds exactly those disks; the Makefiles are new.

**2026-10-29 and 2026-10-31** are that day's code with TIGER's own font (TIGER 8), fill patterns and
dialog buttons in place of GEOS's (2026-12-29), so they build again. The disks were rebuilt from this source.

**2026-10-30.** The screenshots in `images/` (`Screenshot_20261030_*.png`) were taken
between these two states: the 10-29 Kernal test screen with a
file list of the 10-31 test apps. That work wasn't committed step by step, so the exact 10-30
state is not in any archive; the two folders here are the nearest before and after it.

To run a disk: XRoar or MAME as a Color Computer 2 (64K) with Disk BASIC, the disk in drive 0, then `DOS`.
`boot-xroar.png` in each folder is what it shows.

To build: `make` in `phase0/`, `phase1/` or `cocogeos/` (lwasm, Python 3). Nothing here is maintained.
In the 2026-10-29 tree `make test` stops at the old boot test, which no longer assembles there (use
`2026-10-28/phase0/`), and in the 2026-10-31 tree one check fails (GeoWrite's code at $4050). Both were so at the time.

The older copy of the design document (`TIGER-Design-Document-2026-10.md`) and the first
mock-ups (`mockups/`) are here too.

## images/

Pictures that used to be in the repository's top folder, all from the first days (2026-10-27 to
10-31): the three 2026-10-30 screenshots, the first 256 x 192 two- and four-colour deskTop mock-ups
(`TIGER256x192x2.png`, `TIGER256x192x4.png`), an early file picker (`filepicker.png`) and a screen
glitch from that time (`glitch.png`).

Removed for the GPL licensing: a GEOS disk that was never part of TIGER and GEOS 2.0's fill patterns
(2026-12-14), and the Berkeley fonts and the tools that worked on them (2026-12-29). The pictures in `images/`
and `mockups/` were made before that and still show the old font.
