# Contributing to TIGER-OS

## Branches
- `main`: released TIGER only, one commit per release whose message starts "TIGER 0.NNN".
- Work goes on a branch named for its area: `system/...`, `apps/...`, `tiger3/...`, `ui/...`,
  `docs/...` (for example `apps/tigerwrite-0046`). Start from the newest `main`.
- To get work into a release, open a pull request into `main`. It is reviewed, built and tested
  (stock 64K, MOOH, Color Computer 3, Dragon) before it is merged.

## Areas
- Applications: the paths in `TIGER/tools/app-paths.txt`, plus the side projects on their own
  branches (e.g. `apps/kq1`, `apps/zmachine`).
- Documentation: the manual, help files, `docs/intro/`, release notes and other reader-facing
  documents.
- UI: the look and feel (themes, TigerDraw scripts).
- TIGER/3: the Color Computer 3's own parts.
- System: everything else (Kernal, drivers, libraries, deskTop, Settings, tools, disks, the
  Makefile, version.inc, the changelog and TODO).

A change one area needs in another's files goes in a pull request the area's owner reviews.

## Rules
- Every OS change adds 0.001 to TIGER's version (`include/version.inc`), set when merging.
  TigerWRITE and the Kernal keep their own numbers.
- On-screen text says "Color Computer", never "CoCo" (product names such as the CoCo SDC stay).
- Never commit: GEOS or DeskMate disks and other reference material, ROMs, copyrighted songs,
  build output (`TIGER/build/`).
- Release disk images go in `releases/0.NNN/` (`make release` puts them there); file names inside
  are 8.3, as the CoCo SDC needs.

## TIGER is hard-drive centric (2026-12-07)

Most users run a CoCo SDC, DriveWire/FujiNet or an IDE drive, and real floppies are rare and costly.
TIGER assumes a hard drive or SD card (with a swap file), or a MOOH or Color Computer 3:

- **Releases boot from 2MB images**, not floppies. A RESCUE image (2MB, the basic system and the disk
  tools) takes the place of the old rescue floppy. Floppy drives still work as extra drives.
- **No overlay or free-page rule for programs.** (The "6K + 6K" norm of 0.719, overlays and 13 pool
  pages free on a 64K floppy machine, was withdrawn the same day.) A program should run on a stock
  64K with a hard drive's swap file; on a floppy-only 64K it may refuse what does not fit.
- **The one memory rule left** (2026-12-07): the code running at any moment must fit the
  pool (85 pages on a stock 64K, 64 on a MOOH or Color Computer 3). Everything else goes to virtual
  memory: data through the VM Manager, bigger programs as VLIR records called in with VMLoadVLIR
  and far calls. The 2MB system image has a 256K swap file; the 2MB RESCUE image a 128K one.
- Full-screen boxes come from the swap file (Swap Windows) or extended RAM; on a 64K a box may also
  borrow free pool pages (0.719). Still set `recoverVector` for when none of these is there.

## Nothing personal in the repository
- No personal details in files or commit messages: no names, e-mail addresses or home paths.
  Where a username is needed, use "Sporadic Mongoose".
- The project is TIGER; its old development name is not used anywhere.

## Writing programs for TIGER

Any license is fine for your own program: a program that uses TIGER only
through its documented interfaces (the Kernal jump tables, system calls and
`TIGER/include/`) may be under any terms, closed source included, and may be built
with TIGER's libraries, headers, macros and start-up code. Contributions to
TIGER itself are accepted under the license of the file they change ("or
later" versions included). See `LICENSE`.
