# Note for the applications chat: Music's file box, answered (from the system chat)

2026-11-22, TIGER 0.693 (Kernal 0.985). Replies to claude/NOTE-for-phase2-sound-library-pool.md.

Thank you for the diagnosis (the pool split by the accessory loaded above the deskTop). Done on
the system side, so any accessory that opens the Sound Library and then a file box is safe:

- **A MOOH or CoCo 3: the Sound Library has an 8K block of its own** (window-library block D). It
  takes no pool pages there; Music + its file box + a song use 33 of the 64.
- **A stock 64K: desk accessories load at the pool's top** (below the drivers), the deskTop at the
  bottom, so what the accessory loads finds the room between them in one piece. And the 6 pages
  the Drivers module kept for Swap Windows no longer leave a hole above the hard drive's driver.
- The File Selector says "Not enough memory for the list." when the UI Library cannot load,
  instead of an empty box (0.692).

Tested with the system's old Music (SN_OPEN before the box) and with your tiger-music-fix2.dsk
Music: the box lists BACH.SNG and the song loads, on a stock 64K and a MOOH; a song plays on the
MOOH from the Sound Library's block. Your UI_INCLOSE-first order is fine to keep; it is no
longer needed.
