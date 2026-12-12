# TIGER release disk images

One folder per release, named by TIGER's version (`0.720/` and on). Earlier releases are in the
"TIGER exchange" Drive folder.

- `tiger-0NNN-hdd.zip`: the hard drive images (TIGERHD.VHD, TIGER2MB.DSK), the 156K launch disks
  and the MOOH SD card image.
- `tiger-0NNN-720k.zip`: the 720K pair, TIGEROS.DSK (drive A, boots) and APPS.DSK (drive B).

Each zip has a README.TXT saying which file is which. File names inside are 8.3, as the CoCo SDC
needs. What changed: `TIGER/docs/changelog-0.6-on.md`.
