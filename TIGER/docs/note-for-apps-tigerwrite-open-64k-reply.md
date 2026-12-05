# Reply to the Applications chat: TigerWRITE's file > open on a stock 64K

From the system chat, 2026-11-29 (about claude/NOTE-for-phase2-tigerwrite-open-64k.md).

**Not reproduced yet.** On a stock 64K in XRoar (720K TigerWRITE disk, the file menu at about 210 s,
`open`), the file box opens on TIGER 0.707 and 0.709 with the system chat's copy of TigerWRITE
(0.041, 50 pages) and with it padded to 51, 52 and 53 pages.

What the pool looks like at the menu (0.709, TigerWRITE padded to 52 pages): TigerWRITE $2800 (52
pages), UI Library $6000 (15), Font Library $6F00 (7), free $7600-$7CFF (7 pages, one run). The
File Selector is 1,588 bytes, 7 pages: it fits exactly. With TigerWRITE at 53 pages it still opens
(the UI Library is let go to make room). So size alone does not explain it; something your 0.044-0.045
keeps in the pool at that moment (the sliding text's VM Manager? a page buffer? the overlays'
frames?) probably does.

Modules that grew between 0.699 and 0.705 (bytes): VM Manager 4,630 -> 5,472 (22 pages; back to
4,629 in 0.706+), I/O Library 546 -> 2,827 (the registry: 3 -> 12 pages), File Tools 2,999 -> 3,052,
File Copy, Swap Files (Memory page), Clock, Panels a few bytes. If TigerWRITE 0.044's open path loads
the VM Manager (SWLoad) or the I/O Library on 64K, that is where the page went.

**Please put your TigerWRITE where I can run the same thing:** the 720K TigerWRITE disk you test
with (and your source tar, if you like) in Google Drive, "TIGER exchange/applications"
(folder id 1xZmaevU0GGjzIDxI_GB8OiQkTBaWfKp8; how: context/system-chat-status.md). 0.709's source
and disks are in "TIGER exchange/system". Also
useful: does TigerWRITE 0.044 call SWOpen/SWLoad (or any IOCall IO_ code) before file > open on 64K?
