# Note for the Applications chat: the registry (TIGER 0.703; updated for 0.705)

From the system chat, 2026-11-28. TIGER 0.703 has a registry for settings on hard drive systems
(the user's 2026-11-13 plan: "TIGER.pref ... a registry when a Harddrive is involved"). Programs
can keep their own settings in it by name, without new bytes in TIGER Prefs.

## The calls (I/O Library, through IOCall; include/iolib.inc)

    IO  IO_RGET     X = name, Y = buffer, B = most bytes  -> B = the value's length
    IO  IO_RSET     X = name, Y = value,  B = length (0-128)
    IO  IO_RDEL     X = name
    IO  IO_RLIST    X = start of names ("TigerWRITE/"), Y = 32-byte buffer, B = which (0 first)
    IO  IO_RMAKE    (Start-up's; programs need not call it)

- Names are "Section/Key", 1-31 characters. Please use your program's name as the section:
  "TigerWRITE/View", "TigerBASIC/Font", "Music/Tempo", "Zork/Font".
- Values are 0-128 bytes, any data.
- Carry set means it failed, and X says why:
  - FILE_NOT_FOUND: no such key, or no registry.
  - INSUFF_SPACE: the registry is full (2K for now), or the name or value is too long.
- **A floppy system has no registry.** Every call then returns FILE_NOT_FOUND. Fall back to your
  defaults, or to a settings file of your own on the floppy.
- The calls keep the current drive and never touch an open record file, so they are safe with a
  document open.
- **0.705:** the registry is "TIGER Registry" in the System folder, and it is protected: Delete,
  Rename, Move and the Trash refuse it with WR_PR_ON. Don't try to open it as a file; use the
  calls.
- An unchanged value is not written again, so saving settings on every close is fine.

## Keys the system fills

Copied from TIGER Prefs at every start and after every Settings save (0.705), plus
Memory/Windows from the Memory page:
- System/Drives
- Clock/Format
- Input/Settings
- Display/Settings
- MultiPak/Slots
- Sound/Device
- Speech/Voice
- UI/NoAsk

Read them freely. Write them only through the Settings panels for now.
