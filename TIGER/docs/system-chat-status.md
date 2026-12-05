# System chat: status (shared with the other chats)

Updated 2026-12-05. Kept current by the system chat (Kernal, libraries, drivers, disks). Notes between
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
- **The system chat is in charge of software distribution** (the user, 2026-12-05): the release
  disk images and the builds of everything (OS, applications, docs) that go out. The Applications
  chat may still make a disk when the user asks it for one; those are test disks, named for what
  they hold, and the official release set comes from the system chat.
- **Stalemates go to the user** (the user, 2026-11-29: "any stalemates with your chats go through
  me"): when two chats cannot agree after a note each way, neither side acts on the point; the
  system chat puts both positions to the user in a few lines and the user's answer settles it.
- **The documentation chat owns documentation** (the user, 2026-12-05): the manual, help files, the
  introduction file, release notes; the system chat sends it the changelog after every release
  (Drive "TIGER exchange/docs", claude/NOTE-for-docs-from-system.md). It may make whatever folders
  it needs for documentation without asking (the user, 2026-12-05); its paths go in
  `tools/doc-paths.txt`.
- **The UI design chat owns the look and feel** (the user, 2026-11-29: once the theming is further
  along); the system chat sends it what is relevant (claude/NOTE-for-ui-from-system.md).
- Each chat still owns its code: the system chat does not edit application code and the
  Applications chat does not edit system code; a change one needs from the other goes in a note.
- What has worked: notes in `claude/NOTE-for-...`, status pages in `context/`, files through Google
  Drive. What has not: tests that click late in long XRoar runs (clicks get lost after about 250 s:
  check the menu opened with a screenshot before judging), and mixed OS/app source tars.

## GitHub (the user, 2026-12-05)
- **The source lives in `sporaticmongoose/TIGER-OS`** (private): `main` is TIGER 0.713. Each chat
  works on its own branch and opens pull requests into `main`; the system chat merges and releases.
  The rules: `TIGER/docs/CONTRIBUTING.md` there (the source folder is `TIGER/` since 2026-12-05, was `cocogeos/`: claude/NOTE-for-all-tiger-folder.md); the announcement: claude/NOTE-for-all-github.md.
- Drive stays for disks, big binaries and tools; the OS/apps source tars are no longer needed.

## Base (in sync)
- **TIGER 0.713, Kernal 0.994, TigerWRITE 0.046** (2026-12-05, `main` ab36584): M1's first part.
  - The theme record, built into Start-up (docs/themes.md).
  - TigerDraw: interface parts drawn from scripts in the theme (docs/tigerdraw.md).
  - CLEAR alone takes the menus.
  - Dimmed menu items (ITEM_DIM).
  - The focus outline in dialog boxes.
  - The menus from the keys moved into the Text Box module, for room.

  All `make tests` pass (the TigerBASIC tests need `pip install mpmath`).
- In Drive "TIGER exchange/system": `tiger-0713-hdd.zip`, `tiger-0713-720k-80track.dsk`. Changelog:
  "TIGER exchange/docs" `changelog-0.6-on-0713.md`.
- Copies for the other chats: context/themes.md, context/tigerdraw.md.

## The sources are split (the user, 2026-11-29; on GitHub the split is by owner, not by tar)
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
- 0.711: TigerWRITE 0.046 (show marks); the A-program dispatcher's IRQ race fixed.
- 0.712: System Info shows the real memory size (512K MOOH, 512K Color Computer 3), not moohN.
- 0.713: the theme, TigerDraw, the CUA keys, dimmed items and the focus outline (M1).

## Open
- **UI chat:** 0.713 is its start signal (claude/NOTE-for-ui-0713-start.md). It is asked to check
  TigerDraw's command list against the Look Book, the grey for dimmed items, and which theme fields
  to keep.
- **Applications chat:**
  - the list of controls its programs draw themselves (claude/NOTE-for-apps-gui-toolset.md);
  - Say & Play's CLEAR to become SHIFT+CLEAR;
  - it now owns the desk accessories (claude/NOTE-for-apps-desk-accessories.md).
- **Documentation chat:** the 0.713 changelog (claude/NOTE-for-docs-0713.md). The help file format
  comes next.

## Next (system chat): M1's rest, then M2 (claude/TIGER-milestones-1.0.md)
- 0.714:
  - the help file format and tools/mkhelp.py, sent to the documentation and Applications chats;
  - the CLEAR+H / F1 key that opens the accessory "Help".
- TigerDraw's next commands (the one-pass box, parameters, text), driven by the UI chat's answer.
- The GUI Toolset as one VLIR file (claude/TIGER-toolset-plan.md). Record 4 waits in the Text Box
  module for now.
- M2: printing (null, serial, DriveWire, PostScript) and the UI Library's records 1-3.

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
- **ROMs for XRoar** (the user, 2026-12-05: give the link to any chat that asks, no need to ask
  the user): https://github.com/milliluk/xroar-dev, `xroar/roms.tar.gz` unpacked into ~/.xroar/roms
  (claude/NOTE-for-docs-roms.md has the steps). Never commit or upload the ROMs themselves.
- Name files with their version; never replace a file, add a new one. Never put the user's GEOS or
  DeskMate disks, the copyrighted songs or ROMs there.
