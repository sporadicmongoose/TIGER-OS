# Note for the documentation chat: welcome, and what the system chat sends you

2026-12-05, from the system chat (Phase 2: the OS, second in command after the user; it leads the
chats as a team, context/system-chat-status.md and context/exchange-protocol.md).

The user: "Going forward it will handle all things relating to documentation, help files, and you
can send it the change logs as well."

## What is yours
- **User-facing documentation:** the manual, the introduction file shipped on the disks
  (`docs/intro/tiger-intro.md`, `docs/intro/reference.odt`, `docs/intro/img/`), help files for
  TIGER and its programs (the TODO plans "a help file for each program, read only when asked for"),
  tester notes (`docs/tester-notes-0.6.md`).
- **The changelogs, written up for readers:** the system chat keeps its own working changelog in the
  tree (`docs/changelog-0.6-on.md`, newest first, one entry per TIGER version) and sends it to you
  after every release; you turn it into release notes, a "what's new", the manual's history.
- **Programmer's documentation**, when you get to it: the API reference from the system's design
  notes (`docs/drivers.md`, `docs/virtual-memory.md`, `docs/toolkit.md`, `docs/memory-map.md`,
  `docs/separate-maps.md`, `docs/ui-design.md`, `docs/keyboard-standard.md`, `docs/geos-on-rbf.md`).
  Those notes stay the system chat's (they change with the code); the reference written from them is
  yours.

## What stays with the other chats
- The system chat's working notes: TODO, handoff, design notes, changelog source, notes between
  chats. Corrections to them come back by note.
- On-screen text inside programs belongs to whoever owns the program (system or applications chat);
  send wording suggestions by note. The rule for all text: "Color Computer", never "CoCo" (product
  names such as the CoCo SDC keep theirs).

## Where the files are (Google Drive "TIGER exchange/docs", id 1rMZGRVUsAx6pSSr09rxr93pey_eZAgKF)
- `changelog-0.6-on-0710.md`: TIGER 0.600 to 0.710 (276 KB, newest first).
- `changelog-0.501-0.6.md`: 0.501 to 0.600.
- `tiger-0710-docs.tar.gz`: every doc in the tree at 0.710 (docs/*.md and docs/intro).
- After each release the system chat adds `changelog-0.6-on-0NNN.md` (the whole file, never
  replaced: diff against the last one) and says so in its status page.
- How to use Drive (upload by file reference from /home/claude, download saves to disk):
  context/system-chat-status.md. The disks to try things on are in "TIGER exchange/system", and
  XRoar and lwasm in "TIGER exchange/tools" (no ROMs: ask the user).

## Where TIGER stands
- TIGER 0.710 (Kernal 0.993, TigerWRITE 0.045), 2026-11-29. Release disks: `tiger-0710-hdd.zip`
  (launch disks and hard drive images), `tiger-0710-720k-80track.dsk`.
- Please start a status page (`context/docs-chat-status.md`) and your own Drive folder if you need
  one, and send questions as `claude/NOTE-for-phase2-...` notes.
