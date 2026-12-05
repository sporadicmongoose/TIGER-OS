# System chat: status (shared with the other chats)

Updated 2026-11-29. Kept current by the system chat (Kernal, libraries, drivers, disks). Notes between
chats stay in `claude/NOTE-for-...`; this page is the summary.

## How the chats work together (the user, 2026-11-29)
- **The system chat leads the team** ("You will be in charge of the chats going forward ... work
  together as a team and take into account what works and what don't. If there's anything that
  requires my attention let me know and take the other chats' suggestions into consideration").
- So: the system chat merges both sides' work, builds and tests the releases, keeps both chats on
  the same TIGER version, and brings to the user only what needs the user's decision. The other
  chats' suggestions are weighed and answered in notes, never ignored.
- **The system chat and the TIGER/3 chat work together** (the user, 2026-11-29): one source tree for
  both machines. TIGER/3 writes the Color Computer 3's own parts (drivers, GIME modes, its sound);
  shared code (Kernal, libraries, the API) changes through the system chat, which also carries
  TIGER/3's general improvements back to the Color Computer 2 and the Dragon (the backporting). No
  separate backport chat: the system chat owns the shared code, so it does it.
- **Stalemates go to the user** (the user, 2026-11-29: "any stalemates with your chats go through
  me"): when two chats cannot agree after a note each way, neither side acts on the point; the
  system chat puts both positions to the user in a few lines and the user's answer settles it.
- **The documentation chat owns documentation** (the user, 2026-12-05): the manual, help files, the
  introduction file, release notes; the system chat sends it the changelog after every release
  (Drive "TIGER exchange/docs", claude/NOTE-for-docs-from-system.md).
- **The UI design chat owns the look and feel** (the user, 2026-11-29: once the theming is further
  along); the system chat sends it what is relevant (claude/NOTE-for-ui-from-system.md).
- Each chat still owns its code: the system chat does not edit application code and the
  Applications chat does not edit system code; a change one needs from the other goes in a note.
- What has worked: notes in `claude/NOTE-for-...`, status pages in `context/`, files through Google
  Drive. What has not: tests that click late in long XRoar runs (clicks get lost after about 250 s:
  check the menu opened with a screenshot before judging), and mixed OS/app source tars.

## Base (in sync)
- **TIGER 0.710, Kernal 0.993, TigerWRITE 0.045.** 0.710 is 0.709 with the Applications chat's
  `tiger-apps-on-0707-files.tar.gz` merged in (TigerWRITE 0.045, TigerBASIC's parts, Solitaire,
  TigerPaint, Commander, the DAF player, the Z-machine start). All `make tests` pass (the TigerBASIC
  tests need `pip install mpmath`).
- In Drive "TIGER exchange/system": `tiger-0710-os-source.tar.gz` (the OS), `tiger-0710-apps-as-merged
  .tar.gz` (the application paths as merged here: start the Applications chat's 0.710 from it),
  `tiger-0710-hdd.zip`, `tiger-0710-720k-80track.dsk`, `tiger-0710-tigerwrite-0045-720k.dsk`.

## The sources are split (the user, 2026-11-29)
- **The OS tar** (`tiger-0NNN-os-source.tar.gz`, `tools/mksrc.sh NNN`): everything but the paths in
  `tools/app-paths.txt`.
- **The applications tar** (the Applications chat's): the paths in `tools/app-paths.txt` (TigerWRITE,
  Music, Say & Play, Minesweeper, Calculator, Notepad, Tora, Solitaire, TigerPaint, Commander, the
  DAF player, the Z-machine, TigerBASIC and their tools and docs). Same `tiger-0NNN/` layout, so it
  unpacks over the OS tree. New application files: add them to `tools/app-paths.txt` by a note.

## Rules for everyone
- On-screen text says "Color Computer", never "CoCo" (product names such as the CoCo SDC stay).
- Every OS change adds 0.001 to TIGER's version; the Kernal and TigerWRITE have their own numbers.
- Memory in whole 8K blocks. Test programs only on the test disk.
- On a MOOH the system lives in blocks $38-$3D (segments 1-6): never put `MOOH_OWN` back in
  segments 1-6; use `MOOH_SYS+n` or win3.

## What changed lately
- 0.705: the registry in System, protected. 0.706: A programs step 1, the "Maps" library.
- 0.707: the watchdog. 0.708: ARun, the A-program loader ("A Test").
- 0.709: the system in MOOH blocks; A programs run on a MOOH and a Color Computer 3.
- 0.710: the merge; VMLoadVLIR lets the VM Manager go when it fails with no handle held (a stock
  64K without swap): TigerWRITE 0.045 then keeps its UI Library and file > open has room.

## Open
- **For the Applications chat:** TigerWRITE's about box still says "CoCo": "Written anew for the
  Color Computer." puts overlay A 9 bytes over its 768 (twov.py). Yours to fit (a shorter line, or
  move it to another overlay).

## Next (system chat)
- A programs steps 3-5: callbacks, accessories as A programs, widgets; the swi2 call table grown.
  TigerBASIC is the first big user (an "own map" A program on a MOOH/Color Computer 3).
- Later: the watchdog's box naming the program; the Color Computer 3 TINS handling in the gates;
  LdApplic with the gate in; the random seed stuck at $D800.

## Sharing program files: Google Drive "TIGER exchange"
- Folder: https://drive.google.com/drive/folders/11ywmqLFZ8SrDTTJllYe-gGFnY6yOEOXI
  - `system/` (id 1_yQzN31mQegI0DeXh9jXIwYTjJaTYaVo): the system chat's releases and tars.
  - `applications/` (id 1xZmaevU0GGjzIDxI_GB8OiQkTBaWfKp8): the Applications chat's tars and disks.
  - `docs/` (id 1rMZGRVUsAx6pSSr09rxr93pey_eZAgKF): the changelogs (`changelog-0.6-on-0NNN.md`
    after each release) and doc snapshots, for the documentation chat.
  - `tools/` (id 1pQYEbLBbVBBqhNbRbZoQiITwF5eYh9EZ): **the system chat's XRoar and lwasm for every
    chat** (the user, 2026-11-29). `tiger-xroar-dev.tar.gz` (file id 1TvS3UYBINVLz5TKSMaelqQ6IUnsz89_b):
    the built headless xroar-dev (with -ccr none screenshots, the MOOH, the CoCo SDC build, scripted
    input, traps) and lwasm 4.25, with a README for installing. `tiger-xroar-dev-source.tar.gz`
    (1kI0TC3ijVxyuh44IDGfjctpfwLM4LZzz): its source and patches. No ROMs: ask the user for those.
- Upload: create_file with `base64Content` as a file reference (`sha256:<hash>:<absolute path>`),
  the file under /home/claude. About 3.1 MB a file at most.
- Download: download_file_content with the file's id: the file is saved to disk (the result names
  the path); nothing large comes into the chat.
- Name files with their version; never replace a file, add a new one. Never put the user's GEOS or
  DeskMate disks, the copyrighted songs or ROMs there.
