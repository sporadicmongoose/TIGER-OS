# TIGER release disk images

One folder per release, named by TIGER's version (`0.720/` and on). Earlier releases were not kept here.

- `tiger-0NNN-hdd.zip`: the hard drive images (TIGERHD.VHD, TIGER2MB.DSK), the 156K launch disks
  and the MOOH SD card image.
- `tiger-0NNN-720k.zip`: the 720K disk, TIGEROS.DSK (drive A, boots): the system and the programs
  (from 0.8.40; until 0.8.39 also APPS.DSK, for drive B).
- `tiger-0NNN-install.zip` (from 0.8.21): the install disk, INSTALL.DSK (720K; since 0.8.82 two, INSTALL1.DSK and INSTALL2.DSK; three 360K disks from
  0.8.36 to 0.8.39), and Thistle's disk, which starts the hard drive.
- `tiger-0NNN-360k.zip` (0.723 to 0.8.39): the 360K disks (40 tracks, two sides): OS360.DSK (drive A,
  boots), APPS360.DSK (drive B) and EXTRA360.DSK (wallpapers and fonts). Not made any more.
- `tiger-0NNN-ttgo.zip` (from 0.753): the same disks set up for the TTGO VGA32 board's mouse.

Each zip has a README.TXT saying which file is which. File names inside are 8.3, as the CoCo SDC
needs. What changed: each folder's `WHATSNEW.md` (added and changed) and `FIXES.md` (fixed) cover
the versions since the folder before it. Both are made by `TIGER/tools/relnotes.py` from
`TIGER/docs/release-notes/whatsnew.md`; the technical log is `TIGER/docs/changelog-0.6-on.md`.
