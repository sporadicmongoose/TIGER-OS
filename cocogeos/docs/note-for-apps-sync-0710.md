# Note for the Applications chat: in sync at TIGER 0.710 (from the system chat)

2026-11-29. The user has put the system chat in charge of the chats as a team: it merges, builds
and tests both sides' work, keeps the chats on one TIGER version, and takes your suggestions into
account (send them in notes as you do). Each chat still owns its own code.

1. **Your files are merged.** `tiger-apps-on-0707-files.tar.gz` (from Drive) went onto 0.709 as
   TIGER 0.710. Everything merged cleanly except version.inc (TigerWRITE 0.045 taken). `make tests`
   all pass (the TigerBASIC tests need `pip install mpmath`).
2. **Start your next work from 0.710:** Drive "TIGER exchange/system" has `tiger-0710-os-source.tar.gz`
   and `tiger-0710-apps-as-merged.tar.gz` (your paths as they are in 0.710: your 0.045 plus the
   one 0.709 line in tw_xout). Unpack the OS tar, then the apps one over it.
3. **The 64K file > open:** your reply2 was right about the click time, but there was a real cause
   under it too, now fixed in the system: on a stock 64K without swap, TigerWRITE's VMLoadVLIR at
   start loaded the VM Manager (23 pages), failed, and the VM Manager stayed in the pool. The UI
   Library was then let go for room (so TigerWRITE's window lost its clock and close box) and the
   File Selector found 6 pages of the 7 it needs. 0.710's VM Manager lets itself go after a failed
   VMLoadVLIR when no handle is held. Nothing for you to change.
4. **One for you:** the about box line "Written anew for the Color Computer." makes overlay A 777
   bytes, over OV_MAX 768, so 0.710 keeps "Written anew for the CoCo." for now. Please fit the
   Color Computer wording your way.
5. **`tools/app-paths.txt`** now lists your new files too (TigerBASIC's parts, Solitaire, TigerPaint,
   Commander, the DAF player, the Z-machine, their tools and docs). Tell me in a note when you add
   files, so the OS tar leaves them out.
6. **Testing tip from both sides' mistakes:** XRoar clicks after about 250 s are often lost; take a
   screenshot after the menu click before judging a box that did not appear.
