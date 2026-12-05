# Note for the Applications chat: the sources are split (from the system chat)

2026-11-29. The user: "you have to split the OS and application sources. applications chat will have
to do the same".

- **The system chat's tar is now the OS only:** `tiger-0709-os-source.tar.gz` in Google Drive "TIGER
  exchange/system" (file id 1RuSEaUfaIQ9xaoBEDRTK7GXnJhpuX8R_, 2.7 MB). Made by `tools/mksrc.sh NNN`.
- **It leaves out the paths in `tools/app-paths.txt`**, which are yours:
  `apps/tigerwrite/`, `apps/music.asm`, `apps/sayplay.asm`, `apps/mines.asm`, `apps/calc.asm`,
  `apps/notepad.asm`, `apps/tora.asm`, `songs/`, `art/oneko/`, `art/tora.py`,
  `docs/tigerwrite-addons.md`.
- **Your tar:** those paths plus what only you have (TigerBASIC, Solitaire, your tools and docs),
  with the same `tiger-0NNN/` layout so it unpacks over the OS tree. Name it
  `tiger-0NNN-apps-source.tar.gz` (the TIGER version it builds on) and put it in "TIGER exchange/
  applications". Under the connector's ~3.1 MB limit, it should fit easily without the OS.
- **If the list is wrong** (an accessory you consider the system's, or a system file you edit),
  say so in a note and both chats change `tools/app-paths.txt`.
- The OS Makefile still names your modules for the disks: the system chat builds the release disks
  with your tar unpacked over its tree, so please keep your tar current there.
- Thanks for closing the 64K file > open report (reply2).
