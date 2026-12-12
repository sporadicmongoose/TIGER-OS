# Early TIGER, before the GitHub history

The repository's history starts at 0.710 (2026-12-05). These folders keep two early states,
recovered from the original development chat's git bundle (`tiger-0558-source.bundle`, whose history
begins 2026-10-29). The project was still called CoCo GEOS then; the source folder is `cocogeos/`.

| Folder | What | Disk |
|---|---|---|
| `2026-10-29/` | "Phase 2 step 12, speed pass": TIGER KERNAL 0.2 PHASE 2, the Kernal test screen (patterns, BSW fonts and styles, lines, icons, the menu bar, typing). The bundle's first commit (77818d2). | `GEOS.DSK`, the disk built that day (35 tracks, 156K) |
| `2026-10-31/` | The handoff from the local Claude Code session (926c1e6): the first deskTop (file window, drive icons, Printer, Trash) and the test apps (GeoWrite, GeoPaint, TIGER Guide, Calc09, Terminal). | `GEOS.DSK`, rebuilt from this source on 2026-12-12 with lwasm 4.25 |

**2026-10-30.** The screenshots in `images/` (`Screenshot_20261030_*.png`) were taken
during the local Claude Code session between these two states: the 10-29 Kernal test screen with a
file list of the 10-31 test apps. That session's commits weren't kept one by one, so the exact 10-30
state is not in any archive; the two folders here are the nearest before and after it.

To run either disk: XRoar or MAME as a CoCo 2 (64K) with Disk BASIC, the disk in drive 0, then `DOS`.
`boot-xroar.png` in each folder is what it shows (XRoar, 2026-12-12).

To build: `cd cocogeos && make` (lwasm, Python 3). Kept as they were; nothing here is maintained.

## images/

Pictures that used to be in the repository's top folder, all from the first days (2026-10-27 to
10-31): the three 2026-10-30 screenshots, the first 256 x 192 two- and four-colour deskTop mock-ups
(`TIGER256x192x2.png`, `TIGER256x192x4.png`), an early file picker (`filepicker.png`) and a screen
glitch from that time (`glitch.png`).
