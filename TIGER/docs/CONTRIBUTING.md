# Contributing to TIGER-OS

## How changes get in
- `main` is the only lasting branch. Work arrives as patches (`git format-patch`) on the newest `main`; it is
  built and tested before it goes in.
- From outside the team: pull requests are off. Please open an issue or a discussion; a patch may be attached.

## Areas
- Applications: the paths in `TIGER/tools/app-paths.txt`, plus the side projects on their own
  branches (e.g. `apps/kq1`, `apps/zmachine`).
- Documentation: the manual, help files, `docs/intro/`, release notes and other reader-facing
  documents.
- UI: the look and feel (themes, TigerDraw scripts).
- TIGER/3: the Color Computer 3's own parts.
- System: everything else (Kernal, drivers, libraries, deskTop, Settings, tools, disks, the
  Makefile, version.inc, the changelog and TODO).

A change one area needs in another's files goes in as a patch the area's owner reviews.

## Rules
- Versions are MAJOR.MINOR.REVISION; every OS change adds 1 to the revision (`include/version.inc`), set
  when merging.
  TigerWRITE and the Kernal keep their own numbers.
- On-screen text says "Color Computer", never "CoCo" (product names such as the CoCo SDC stay).
- Never commit: GEOS or DeskMate disks and other reference material, ROMs, copyrighted songs,
  build output (`TIGER/build/`).
- Release disk images go in `releases/X.Y/X.Y.Z/` (`make release` puts them there); file names inside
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

## Every program is made far-memory ready (2026-12-27)
TIGER's programs run from far memory (what is beyond the 64K, which is near memory), with a small part in the 64K. The build divides a program; its source has to
allow it. For every new or changed program, accessory, panel and library:

1. Position-independent code; no address of its own as a plain number.
2. Routines end cleanly (`rts`, `jmp`, `bra`, `puls ...,pc`), and stay under 2K where they can.
3. Nothing on the stack for another routine (arguments, the caller's return address): registers or variables.
4. It doesn't change its own code.
5. Every routine address given to the Kernal (menus, icons, dialog boxes, vectors, `appMain`) stands in tables, listed
   at the top of the source.
6. Data shared by many routines is in one small block; a table one routine uses stands beside it.
7. Anything large (documents, pictures, lists, undo) is in far memory (`VMAlloc`), not the program's own.
8. What a routine maps, it lets go (`VMUnmap`) before it returns.
9. Tried on a stock 64K from a HyFS hard drive: start, open, save, a dialog box and a desk accessory over it.

A patch that adds or changes a program says "far-memory ready", or "not yet" and what is missing. Never in pieces: what an
interrupt runs, disk drivers, the HyFS reader, the VM core. How it works: docs/virtual-memory.md, sections 10 and 12.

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
