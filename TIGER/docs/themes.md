# Themes (0.713)

See also docs/tigerdraw.md: the scripts in the record.

A theme is data, not code: one record of up to 512 bytes (256 before version 4) that says how TIGER
draws its parts. The record's layout is `include/theme.inc`.

## How it gets loaded

1. At every start the Kernal sets `thmPtr` ($84B0-$84B1) to 0.
2. Start-up looks for a file **TIGER Theme** (the current folder, then
   System, as any file is found) and reads it: one sector for version 3,
   two for version 4 (2026-12-22). A record of version 3 to 10 is used.
3. No such file, a bad read or an older version: **TIGER's own theme**,
   built into Start-up, is used. So no disk needs a theme file; one is only
   for a different look.
4. Start-up takes one pool page at the pool's top (`mm_newtop`), two for a
   version 4 record, copies the record there and points `thmPtr` at it.
5. Before Start-up runs (or if the pool has no page) `thmPtr` is 0 and the
   Kernal's own TigerDraw scripts draw: square boxes.

The pages cost 256 bytes of the pool, 512 for a version 4 record. TigerWRITE still opens on a stock
64K Color Computer (tested on `tigerwrite156.dsk`).

## The record

| Offset | Name | Meaning | TIGER's value |
|---|---|---|---|
| 0 | TH_VER | the record's version | 4 |
| 1 | TH_SWIN | shadow under windows (0/1) | 1 |
| 2 | TH_SBTN | shadow under buttons (0/1) | 1 |
| 3 | TH_SPART | shadow under small parts (0/1) | 0 |
| 4 | TH_DESK | the desk's pattern ($FF: Display's choice) | $FF |
| 5 | (TH_TITLE) | retired in 0.714: the title bar is a script; free | 0 |
| 6 | (TH_DIM) | retired in 0.714: the grey script; free | 0 |
| 7 | TH_FOCUS | the focus outline's line ($AA dotted) | $AA |
| 8 | TH_BARH | a title bar's height in rows | 11 |
| 9 | TH_ITEMH | a menu item's height in rows | 12 |
| 10 | TH_BORDER | a frame's width in pixels | 1 |
| 11 | TH_ACCENT | the accent (Color Computer 3 palette slot) | 0 |
| 12 | TH_SEL | selection style (0 inverted) | 0 |
| 13 | TH_TITLEA | the title: 0 centred in its box, 1 at its left | 0 |
| 14 | TH_CLOCK | the menu bar's clock | 0 |
| 15 | TH_MENUS | where a program's menus are | 0 |
| 16-47 | TH_SCR | TigerDraw's script table: 16 words (version 4; 8 bytes in version 3), script n's offset in the record, high byte first (0 = the Kernal's own) | 48, 68, ... |
| 48- | | the scripts (docs/tigerdraw.md): 0 box, 1 grey, 2 focus, 3 title bar, 4 button, 5 check box / radio button, 6 and 7 the scroll bars, 8 slider, 9 tab, 10 resize grip, 11 pop-up | 392 bytes in all |

## Who reads what today

- **TigerDraw** (`kernal/uidraw.asm`): the scripts, for RoundBox (every
  box, menu and button), dimmed menu items and the focus outline.
- **UI Library** (`apps/uilib.asm`, `uw_rbx`): the three shadow flags.
- **tools/mktheme.py** writes TH_FOCUS into the focus script. The other
  fields are written down but not read yet; the UI side wires them up (as
  scripts or as fields) as the new look comes in.

## Reading a field

```
        ldx     thmPtr
        beq     use_default     ; no theme: your own default
        lda     TH_BARH,x
```

Never write the record. A program that wants its own look draws its own.

## Making a theme

`tools/mktheme.py OUT [--name NAME]` writes a record from the `THEMES`
table at the top of the script. The Makefile builds `theme.bin` and Start-up
includes it as TIGER's own. To try another look, put a record on a disk as
`SYSTEM:TIGER Theme` (mkdsk `--file "SYSTEM:TIGER Theme=..."`).

To add a field: the header is full, so a new field needs the table moved (raise `TH_VERSION`); and
give the old value as the default when a program finds an older record.
Start-up accepts versions 3 to 10, so records with new fields still load on
an older system.
