# Themes (0.713)

See also docs/tigerdraw.md: the scripts in the record.

A theme is data, not code: one record of 256 bytes that says how TIGER
draws its parts. The record's layout is `include/theme.inc`.

## How it gets loaded

1. At every start the Kernal sets `thmPtr` ($84B0-$84B1) to 0.
2. Start-up looks for a file **TIGER Theme** (the current folder, then
   System, as any file is found) and reads its one sector. A record of
   version 3 to 10 is used.
3. No such file, a bad read or an older version: **TIGER's own theme**,
   built into Start-up, is used. So no disk needs a theme file; one is only
   for a different look.
4. Start-up takes one pool page at the pool's top (`mm_newtop`), copies
   the record there and points `thmPtr` at it.
5. Before Start-up runs (or if the pool has no page) `thmPtr` is 0 and the
   Kernal's own TigerDraw scripts draw: square boxes.

The page costs 256 bytes of the pool. TigerWRITE still opens on a stock
64K Color Computer (tested on `tigerwrite156.dsk`).

## The record

| Offset | Name | Meaning | TIGER's value |
|---|---|---|---|
| 0 | TH_VER | the record's version | 3 |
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
| 13-15 | TH_RES | kept for more fields | 0 |
| 16-23 | TH_SCR | TigerDraw's script table: 8 bytes, script n's offset in the record (0 = the Kernal's own) | 24, 44, 52, 0... |
| 24- | | the scripts (docs/tigerdraw.md) | box, grey, focus |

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

To add a field: put it in the next free byte (13), raise `TH_VERSION`, and
give the old value as the default when a program finds an older record.
Start-up accepts versions 3 to 10, so records with new fields still load on
an older system.
