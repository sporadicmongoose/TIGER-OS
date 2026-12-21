# TIGER release disk images

One folder per release, named by TIGER's version (`0.720/` and on). Earlier releases were not kept here.

- `tiger-0NNN-hdd.zip`: the hard drive images (TIGERHD.VHD, TIGER2MB.DSK), the 156K launch disks
  and the MOOH SD card image.
- `tiger-0NNN-720k.zip`: the 720K pair, TIGEROS.DSK (drive A, boots) and APPS.DSK (drive B).
- `tiger-0NNN-360k.zip` (from 0.723): the 360K disks (40 tracks, two sides): OS360.DSK (drive A,
  boots), APPS360.DSK (drive B) and, from 0.760, EXTRA360.DSK: the wallpapers and the fonts the
  OS disk has no room for. To use one, copy it from the Extras disk into the OS disk's System
  folder.
- `tiger-0NNN-ttgo.zip` (from 0.753): the same disks set up for the TTGO VGA32 board's mouse.

Each zip has a README.TXT saying which file is which. File names inside are 8.3, as the CoCo SDC
needs. What changed: each folder's `WHATSNEW.md` (added and changed) and `FIXES.md` (fixed) cover
the versions since the folder before it. Both are made by `TIGER/tools/relnotes.py` from
`TIGER/docs/release-notes/whatsnew.md`; the technical log is `TIGER/docs/changelog-0.6-on.md`.
