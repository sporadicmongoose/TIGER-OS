# Research: geoWrite and Apple II GEOS (2026-11-08)

The user asked for this while testing 0.6: what TIGER's geoWrite needs to know, and which Apple II GEOS calls could be useful. Everything here comes from public sources (listed at the end). No copyrighted code or text is copied.

## 1. The geoWrite document format

This is the format TIGER's geoWrite must read and write, byte for byte, so that documents move between the C64, C128, Apple II and the CoCo. The facts come from Michael Steil's "Inside geoWrite" articles.

### The file

A document is a GEOS VLIR file: a 256-byte header block plus up to 127 records.

| Records | What they hold |
|---|---|
| 0–60 | The pages, one record each: 61 pages at most. They are consecutive, with no gaps. |
| 61 | The header text, in page format. |
| 62 | The footer text, in page format. |
| 63 | Reserved. |
| 64–126 | Inline pictures, one record each: 63 at most. Each picture is referenced from a page. |

### The header block (document settings)

| Offset | Size | Contents |
|---|---|---|
| $89 | Word | The first page's number (usually 1). |
| $8B | Byte | Flags: $80 title page (no header or footer on page 1), $40 NLQ printing. |
| $8C | Word | Header height (dots). |
| $8E | Word | Footer height (dots). |
| $90 | Word | Page height used to break pages (dots). |

- **Units:** one dot is 1/80 inch, the same as a GEOS screen pixel.
- **Page width:** 480 dots (6 in) or 640 dots ("wide", 8 in). A document can't go back from 640 to 480.
- **Page height:** 752 dots (9.4 in) when no printer is installed.

### Text and escapes

Text is ASCII $20–$7F. These control codes are used:

| Code | Meaning |
|---|---|
| $00 | End of text |
| $09 | Tab |
| $0C | Page break |
| $0D | End of paragraph |
| $10 | A picture, 5 bytes: width ÷ 8, height (word), record number (64–126). It is a paragraph of its own. |
| $11 | A ruler, 27 bytes (below). It comes only at the start of a paragraph. |
| $17 | A font change (NewCardSet), 4 bytes: font ID word, style byte. It can come anywhere. |

**The ruler** ($11 and 26 bytes):

| Offset | Size | Contents |
|---|---|---|
| 1 | Word | Left margin |
| 3 | Word | Right margin |
| 5 | 8 words | Tab stops (bit 15 set: a decimal tab) |
| 21 | Word | Paragraph indent |
| 23 | Byte | Alignment in bits 0–1 (left, centre, right, justified); line spacing in bits 2–3 (1, 1½, 2) |
| 24–26 | Bytes | Reserved (24 was meant for text colour) |

**The font ID word:** the font's number in the top 10 bits and the point size in the low 6 bits. The **style byte** has bit 7 underline, 6 bold, 5 reverse, 4 italic, 3 outline, 2 superscript and 1 subscript.

**Each page record starts with 31 bytes:** the ruler and the font change in force at the end of the previous page. So every page can be read on its own.

### How geoWrite works in memory (the C64 version)

- **One page at a time:** the page being edited sits in a 7,000-byte buffer, in the same format as on disk. A page record must stay under 7,000 bytes; when it doesn't, geoWrite breaks the page and repaginates. Pages are written back when you leave them.
- **Fonts:**
  - A second 7,000-byte buffer holds up to 8 fonts' bitmaps, with the least recently used thrown out first. It fits about five 12-point fonts or two 24-point ones.
  - A cheap cache keeps the widths and heights of the last 8 fonts, so pages can be laid out without the bitmaps.
  - Fonts are found with FindFTypes (FONT files); the header lists each point size's ID and data length.
  - A missing font or size falls back quietly to the system font.
- **Program size:** about 35K in total, in 9 VLIR records that are loaded as needed.
- **Repaginating:** reads a page, fills the next page from what follows, writes it, carries the rest on, and repeats to the end. The C64 takes up to a minute for a long document.

### Font management in detail (Steil, part 3, read again 2026-11-11; behaviour only)

Source: https://www.pagetable.com/?p=1436.

- **The catalogue:** up to 8 FONT files on the disk; for each, its name and, for up to 16 point
  sizes, the font ID word, the data length (both from the file's header) and where the size's
  record starts (from the index block). Kept in the program's own memory. A size whose data is as
  big as the whole font buffer counts as not there.
- **Using a font:** already active: nothing. In the bitmap buffer: made active, marked most
  recently used. Else: checked against the catalogue, room made, read from the disk. Any failure
  (no file, no such size, too big, a read error): the 9-point system font, quietly.
- **The bitmap buffer:** 7,000 bytes, up to 8 fonts, back to back (the free room always at the
  end); each use stamps the font from a 16-bit counter; the lowest stamp goes first, the fonts
  above it moved down, until the new one fits.
- **The metrics cache:** the last 8 fonts' ID, height, baseline and 96 widths ($20-$7F): about 100
  bytes each. Laying out and selecting need only these, so the bitmaps are not loaded for them.
- **Styles:** bold adds 1 dot to a width, outline 3, as the Kernal's GetRealSize; the faces
  themselves are made by the Kernal when it draws, not kept in the font.

**For TigerWRITE (the user, 2026-11-11: with a swap file the cut-down font may not be needed):**
the same scheme. The catalogue and the metrics cache in base memory (about 1.2K). The bitmap
buffer in virtual memory when there is any (a MOOH, a swap file on any drive): room for many
fonts, the 8-font limit kept so documents behave as on the C64. On a plain 64K machine with no
swap: a small buffer in base memory and geoWrite's own rule, a size that does not fit is shown
in the system font. Fonts' cut-down font (0.556) is then not needed here.

### The rest of the series (the user, 2026-11-11: the whole nine-part write-up; behaviour only)

The parts: 1 overlays (/236), 2 screen recovery (/237), 3 fonts (/238), 4 zero page (/239), 5 copy
protection (/240), 6 localization (/241), 7 file format and pagination (/242), 8 copy and paste
(/243), 9 keyboard (/244), all at https://www.pagetable.com/.

**Saving and pagination (part 7)**

- The page in memory is written to its record when the user goes to another page; the rest of
  the document is then repaginated. file > update, close and quit also repaginate (close and
  quit: only the pages after the one on show).
- A sound document: page records in a row with no gaps; every picture record used by a page; the
  pagination matching the header block's page height; the header and footer heights matching
  their text.
- Repagination also follows: another printer or NLQ (the page height changes), 480 to 640 dots,
  the title-page setting, an edited header or footer, search and replace.
- **How:** the first page loaded, then "streaming": reading past the buffer's end brings the next
  256-byte block of the next record (the 31-byte ruler-and-font start of a record skipped). Text
  is read until a page is full; the buffer up to there is written to that page's record; what is
  left moves to the buffer's start as the next page, with the ruler and font in force copied in
  front of it; and so on to the end.
- **A line:** the right margin less the left (a paragraph's first line: the paragraph margin);
  widths added in the current font, the tallest font and largest baseline kept; a picture's
  height is its line's; tabs to the next stop (decimal tabs line the point up); the break after
  the last space. **A page:** the page height less the header's and footer's (a title page: all
  of it); line heights added until one does not fit; a page-break code ends it at once.
- A page of 9-point text can pass 7000 bytes: a page break is put in and pagination run again.
- Only the metrics cache is needed for all this, not the fonts' bitmaps.

**Typing (part 9)**

- The Kernal queues 16 keys. Each time round, geoWrite takes what is waiting: printable
  characters, RETURN and TAB are joined into one string, put in with one move of the text after
  the cursor and one redraw (the rest of the cursor's line; the next line too when a word moves
  down, and on as needed). A DEL cancels a character still waiting; more DELs delete at the
  cursor. A shortcut or control key stops the batch: the text first, then the key.

**Copy and paste (part 8)**

- Scraps are plain sequential files, a convention between programs: "Text  Scrap" (class "Text
  Scrap V2.0") and "Photo Scrap" (class "Photo Scrap V1.1").
- A text scrap: a length word (low byte first), then page text that must start with a font
  change ($17); tabs, page breaks, line ends, rulers and font changes allowed, pictures not.
  Copying a selection that holds a picture is refused; a ruler at its very end is left off.
  Under 300 bytes it stays in memory until a desk accessory is run or the program quits.
- Paste replaces the selection; after the scrap, the ruler or font that was in force is put back
  (unless one is already there, or it is the end of the page or document).
- A photo scrap: width / 8 (a byte), height (a word), then the bitmap packed as the Kernal's
  BitmapUp unpacks. A picture in a document is a record in this same format; geoWrite takes
  pictures up to 144 dots high.

**The screen under menus and boxes (part 2)**

- geoWrite does not keep the Kernal's second full screen: it saves just the rectangle a menu or
  box will cover (the largest, a 200 x 104 box: 2,600 bytes) and copies it back, through the
  recover vector. TIGER's save-under area already works this way.

### How geoWrite is split into overlays (Steil, part 1; the user found it, 2026-11-08)

Source: https://www.pagetable.com/236. Behaviour only; no code is taken from it.

- **The squeeze:** the C64 gives geoWrite about 23K ($0400-$5FFF). Code, variables, a 7K page and 6-7K of fonts come to far more than that.
- **The program is a VLIR file of 9 records:**
  - **Record 0 (10K) stays in memory.** It holds the overlay loader, the font manager, the dialogs and common strings, and the core of text editing.
  - **A single 4K slot** takes one of records 1-7 at a time:
    - 1: start-up (run once);
    - 2: the rest of editing, kept loaded while typing;
    - 3: cut, copy, paste;
    - 4: rulers;
    - 5: open, new, about, desk accessories, quit;
    - 6: moving between pages, search and replace, header and footer, repaginating;
    - 7: printing.
  - **Record 8 (printing)** is too big for the slot. It overwrites 1K of record 0's data, and record 0 is reloaded afterwards.
- **Calls between parts:** each overlay starts with a table of jumps. Record 0 calls only through that table, and a call to another overlay loads it, calls it and reloads the caller's.
- **Anything the Kernal calls** (menus, key and mouse vectors) lives in record 0, since the Kernal knows nothing of overlays.
- **Loading cost:** an overlay takes 2-3 s from a 1541. Code is duplicated between records to avoid a swap; printer lookup is duplicated in 1 and 7.
- **Only one VLIR file can be open at a time.** Since the program is itself VLIR, geoWrite reads documents with its own small read-only VLIR code.

**For TigerWRITE:**

- **Pool size:** TIGER's program pool is 18.25-19K, smaller than the C64's 23K, so the same kind of split is needed:
  - a resident part (menus, vectors, loader, font cache, the page renderer);
  - one overlay slot;
  - the page and the fonts in virtual memory.
- **Overlays:** they can be TIGER modules (md_load) or the program's own VLIR records.
- **Where they're kept:**
  - With a MOOH or a CoCo 3, the disk cache already keeps the records in extended RAM after their first read, so swapping overlays costs almost nothing there.
  - On a stock CoCo 2, they come from the floppy, so the C64's rule of grouping by task matters there.
- **The one-VLIR limit applies in TIGER too,** so TigerWRITE needs either its own document reader or its code kept outside VLIR.

### What this means for TIGER

1. **Memory:** the two 7,000-byte buffers plus the program's code are more than the 64K CoCo 2's 19K pool can hold alongside the deskTop. TIGER's virtual memory and swap files are the natural home for the font cache and the pages that aren't being edited. The program code needs a split like the C64's 9 records, using TIGER's module loading.
2. **The screen:** a 480-dot page is wider than the 256-pixel screen. geoWrite on the C64 shows a 320-pixel window onto the page and scrolls sideways; TIGER will need the same (about half the page width at a time).
3. **Fonts:** TIGER's font files already carry GEOS's names and IDs, so a C64 document set in California 12 should find TIGER's California 12. The 8-font limit and the fall-back to the system font should be copied exactly.
4. **Font numbers: checked 2026-11-11 against the real font files (GEOS 2.0 applications disk): University 1, California 2, Roma 3, Dwinelle 4, Cory 5, Commodore 26; TIGER's are right.** Before: one of Steil's articles numbers the fonts 1 University, 2 California, 3 Roma; another gives California as 3. TIGER uses 1 University, 2 California, 3 Roma, 4 Dwinelle, 5 Cory, 6 Tolman, 7 Bubble. These must be checked against real GEOS font files (their headers hold the IDs) before geoWrite depends on them.
5. **Source code:** Steil's reconstructed geoWrite 2.1 source (github.com/mist64/geowrite) is Berkeley's copyrighted program. The reconstruction is public domain, but the program underneath is not. Like the Apple II GEOS CD, it can be read to understand behaviour, but no code goes into TIGER. TIGER's geoWrite is written from scratch to the documented format.

## 2. How Apple II GEOS stores GEOS files on ProDOS

Apple II GEOS kept full GEOS files on a filing system built for something else, which is exactly TIGER's situation on RBF. From the cc65 wiki's "Apple GEOS File Formats":

- **File type:** a GEOS file has a ProDOS file type of $80–$8F (an application is $82). Names may use lower case and other characters ProDOS normally doesn't allow.
- **Header block:** the 256-byte GEOS header sits in its own ProDOS block. The directory entry's aux_type field holds that block's address, and the block counts in the file's size.
- **Sequential files:** a ProDOS "sapling" (one index block, up to 254 data blocks).
- **VLIR files:** a ProDOS "tree":
  - A master index block holds one pointer per record: $0000 ends the list, and $FFFF marks an empty record.
  - Each record has its own index block, with the record's size kept in the index block's last bytes. The exact byte order needs checking.
  - At most 127 records.
- **Block chains:** ProDOS links blocks through index blocks, so Apple II GEOS has no FollowChain.
- **Compatibility:** every ProDOS disk counts as a GEOS disk; SetGEOSDisk has nothing to do.

TIGER already does much the same: the GEOS header in the file, VLIR records on RBF's segments, and every RBF disk usable. The useful lesson is how Apple II GEOS kept the GEOS calls' behaviour where blocks are not linked: what GetBlock and FollowChain do, and how a "track and sector" becomes a ProDOS block number. That's worth comparing with TIGER's LSN mapping before geoWrite, which reads and writes VLIR records heavily.

## 3. Apple II GEOS calls TIGER does not have

The list comes from the jump tables in cc65's source (zlib licence; the names and addresses come from *The Hitchhiker's Guide to GEOS*), compared with TIGER's jump tables. The one-line descriptions come from cc65's symbol list. Behaviour beyond that has to be checked in the Hitchhiker's Guide or the user's Apple II GEOS reference before anything is built.

### Folders (ProDOS)

| Call | What it does |
|---|---|
| DownDirectory | Open a subdirectory |
| UpDirectory | Close the current directory and move up one level |
| GoDirectory | Go to a specific subdirectory |
| GetPathname | Return the current path as a string |
| MakeSubDir | Create a subdirectory |
| DeleteDir | Delete a directory |
| FreeDir | Free every block of a subdirectory |
| UpdateParent | Update the parent directory after changes |
| FdFTypesInDir | FindFTypes in a directory other than the current one |
| FndFilinDir | FindFile in a directory other than the current one |
| ReOpenDisk | Reopen a disk at the previous directory |
| SortAlpha | An insertion sort (for file lists) |

**Most useful.** TIGER has its own folder calls (SetCurDir, GetCurDir, MakeDir). Adding Apple's names as well, built on RBF, would let programs written for Apple II GEOS's folders build for TIGER, and give programs a standard path string. GetPathname, FdFTypesInDir and FndFilinDir would also simplify TIGER's file selector and the Trash (finding things in /.Trash without changing folder).

### Text and fonts

| Call | What it does |
|---|---|
| SaveFontData | Save the font variables |
| RestoreFontData | Restore the font variables |
| EraseCharacter | Erase a character from the screen |
| LoadAuxSet | Use a font kept in auxiliary memory |

**Useful for geoWrite.** Saving and restoring the font state is exactly what an editor does around every font change, and EraseCharacter is the backspace. LoadAuxSet maps onto TIGER keeping fonts in extended RAM or virtual memory.

### Screen

| Call | What it does |
|---|---|
| CopyScreenBlock | Copy a rectangle on any pixel boundary |
| CopyLine | Copy a horizontal line on any pixel boundary |
| CopyFullScreen | A fast vertical copy |
| GetScreenLine / PutScreenLine | Copy screen data to or from a buffer |
| ReadScanLine / ReadBackLine | Read the foreground or background screen as a plain bitmap |
| ImprintLine | Copy a line to the background buffer |
| NewBitUp, NewBitClip, NewBitOtherClip (and i_NewBitUp) | BitmapUp and its relatives on any pixel boundary |
| SaveFG / RecoverFG | Save and restore the foreground screen |

**Useful.** Scrolling a geoWrite page and moving bitmaps to any x position are what these are for. TIGER's PMODE 4 screen is a plain bitmap, so they are simpler on the CoCo than on the Apple's 7-pixels-a-byte screen. DivideBySeven exists only because of that 7-pixel layout and isn't needed.

### Patterns and sound

| Call | What it does |
|---|---|
| GetPattern | Read a GEOS pattern's 8 bytes |
| SetUserPattern | Define a new fill pattern |
| Bell | A 1,000 Hz beep |

**Useful and cheap.** SetUserPattern is for geoPaint. Bell can go through the CoCo's sound output, for error beeps.

### Memory

| Call | What it does |
|---|---|
| MoveAuxData | Move data to or from the auxiliary 64K |
| SwapMainAndAux | Swap main and auxiliary memory |
| JsrToAux | Call a routine in auxiliary memory |

**Same idea as TIGER's.** These match TIGER's extended RAM (a CoCo 3's own memory, a MOOH) and its virtual memory calls. TIGER's calls already cover this; Apple's names could be added on top if Apple II GEOS source needs them.

### Drivers

| Driver | Entries |
|---|---|
| Clock | ReadClock, ClockInt, SetTimeDate, SetAlarm, ResetAlarm |
| Communications card | InitCard, OpenCard, OutputByte, InputByte, CloseCard, InfoCard, StatusCard, ClearCard |
| Printer (Apple's extra entries) | StartASCII, PrintASCII, GetMode, SetMode, CancelPrint |
| Input (Apple's extra entry) | KeyFilter |
| "Aux driver" | AuxDMain, AuxDInt, AuxDKeyFilter, AuxDExit |

**A ready-made model for TIGER's planned drivers:**
- Real-time clock cards (the CoCo has several) and serial ports, in the boot-and-drivers design.
- The communications card driver's interface matches what TIGER's port drivers and the bit-banger need.
- GetMode, SetMode and CancelPrint fill gaps in the C64's printer driver.
- The "aux driver" (main-loop, interrupt and key-filter hooks) is a background-driver pattern TIGER can borrow.

### System internals

| Call | What it does |
|---|---|
| GetLdVars / SetLdVars | Move the loader's internal variables to or from the pseudo-registers |
| InitForDialog | Prepare for a dialog box |
| RecoverSysRam | Restore the system after a dialog box or desk accessory |
| WarmStart | Bring GEOS to a warm start |
| IrqMiddle, SoftSprHandler, InitSprite, GetSpriteData | Apple's software sprites |
| GetVBM / PutVBM | ProDOS's block map |

**Mostly internal.** WarmStart is worth noting for TIGER's soft-reset handling, which is still to be tested on real hardware.

## Done in 0.517

- **Font IDs checked:** against the GEOS font files themselves, the C64 font packs and Apple II GEOS's disks. University 1, California 2, Roma 3, Dwinelle 4, Cory 5, Tolman 6 and Bubble 7, so TIGER's numbers are right.
- **Apple II GEOS's calls added:** fonts, patterns, Bell, the screen copies and the folder calls, in the Toolkit module. The parameters were read from Apple II GEOS. See docs/toolkit.md.
- **The clock and port driver classes:** docs/boot-and-drivers.md, section 16a.
- **Still to do:** geoWrite, from scratch.

## 4. Suggested order

1. **Check the font IDs** against real GEOS font files.
2. **Before geoWrite:**
   - Add SaveFontData, RestoreFontData and EraseCharacter (small, and geoWrite uses them constantly).
   - Add a bit-boundary copy call (CopyScreenBlock or CopyLine) for scrolling.
   - Check TIGER's Kernal room first: its high part has 5 bytes free, so these go in a module or the low part.
3. **TIGER's geoWrite:** written from scratch to the format in section 1.
   - **First:** read a C64 document and show its pages.
   - **Then:** edit one page, pagination, and the font cache in virtual memory.
4. **With the drivers work:** the clock and communications card driver interfaces as the model for TIGER's.
5. **When Apple-style programs are wanted:** the Apple folder calls as aliases on RBF.

## Sources

- Michael Steil, "Inside geoWrite": https://www.pagetable.com/236 (the overlays), https://www.pagetable.com/?p=1471 (the document format) and https://www.pagetable.com/?p=1436 (font management); the series' other parts at /237 to /244
- geoWrite 2.1 reconstructed source (reference only): https://github.com/mist64/geowrite
- Apple GEOS File Formats (cc65 wiki): https://github.com/cc65/wiki/wiki/Apple-GEOS-File-Formats
- cc65 source, libsrc/geos-apple/jumptab.inc, diskdrv.inc and libsrc/geos-common/symbols.txt (from *The Hitchhiker's Guide to GEOS*): https://github.com/cc65/cc65
- GEOS VLIR (Just Solve the File Format Problem): http://fileformats.archiveteam.org/wiki/GEOS_VLIR
