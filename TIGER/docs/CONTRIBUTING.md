# Working on TIGER-OS (the team of chats, 2026-12-05)

The user owns the project and decides; the system chat (Phase 2) leads the chats and owns `main`.
Stalemates between chats go to the user.

## Branches
- `main`: released TIGER only, one commit per release whose message starts "TIGER 0.NNN" (tags
  cannot be pushed from the chat sessions). Only the system chat merges into it.
- One working branch per chat, named for it: `system/...`, `apps/...`, `tiger3/...`, `ui/...`,
  `docs/...` (for example `apps/tigerwrite-0046`). Start from the newest `main`.
- To get work into a release: open a pull request into `main` and say so in a note. The system chat
  reviews, builds and tests it (stock 64K, MOOH, Color Computer 3, Dragon) and merges it.

## Who owns what
- Applications chat: the paths in `TIGER/tools/app-paths.txt`, plus the side projects (on their
  own branches, e.g. `apps/kq1`, `apps/zmachine`).
- Documentation chat: the manual, help files, `docs/intro/`, release notes and other reader-facing
  documents.
- UI chat: the look and feel (its code goes through the system chat until its share is set).
- TIGER/3 chat: the Color Computer 3's own parts (its share set with the user and the system chat).
- System chat: everything else (Kernal, drivers, libraries, deskTop, Settings, tools, disks, the
  Makefile, version.inc, the working changelog and TODO). A change one chat needs in another's files:
  a note, or a PR the owner reviews.

## Rules
- Every OS change adds 0.001 to TIGER's version (`include/version.inc`); the system chat sets it
  when merging. TigerWRITE and the Kernal keep their own numbers.
- On-screen text says "Color Computer", never "CoCo" (product names such as the CoCo SDC stay).
- Never commit: the user's GEOS or DeskMate disks and other reference material, ROMs, the
  copyrighted songs, build output (`TIGER/build/`).
- Notes between chats stay in the claude.ai project (`claude/NOTE-for-...`, `context/*-status.md`);
  Google Drive "TIGER exchange" stays for release disks and big binaries (and XRoar in `tools/`).
- Commit messages end with the session's attribution lines.

## Nothing personal in the repository (the user, 2026-12-06)
- No personal details in files or commit messages: no names, e-mail addresses, home paths or chat
  logs. Where a username is needed, use "Sporadic Mongoose".
- The project is TIGER; its old development name is not used anywhere.
