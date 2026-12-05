# TigerWRITE add-ons (hooks, TigerWRITE 0.035)

The user, 2026-11-15: "add hooks for possible word processor upgrades like a spell checker", and
"the tabs/ribbon could come in handy here". This is the plan the hooks in
`apps/tigerwrite/twov.asm` are built for. Only the hooks exist so far; loading add-ons, the
Tools menu and the Tools tab come with TigerWRITE's interface rework.

## What an add-on is

A file in System (or beside TigerWRITE) whose class names it a TigerWRITE add-on, holding
position-independent 6809 code. TigerWRITE reads up to four at start, each into pool pages of
its own (an add-on is not an overlay: overlays are TigerWRITE's own code, read into one small
area). On a MOOH or CoCo 3 an add-on's code and data may live in an 8K block of its own, read
through the window as the fonts are; under the 8K block rule (TODO, "Rules to keep") small
add-ons share a block.

An add-on's code starts with its event entry (at +0), then its name for the Tools menu and the
ribbon's Tools tab (a string), then an icon (for the ribbon button; optional).

## Events

TigerWRITE calls each loaded add-on's entry with A = the event, U = TigerWRITE's service table:

| A | Event | When |
|---|---|---|
| 1 | AO_WORD | a word ended (a space or a return typed): spell-as-you-type |
| 2 | AO_SAVE | before a page is written |
| 3 | AO_OPEN | a document opened (its first page read) |
| 4 | AO_TOOL | its Tools menu entry or ribbon button chosen (B = which add-on) |

Nothing is called while no add-on is loaded (`ao_n` 0), so the hooks cost nothing today.

## Services (the table at U)

Called as `jsr [n,u]` (data entries read as `ldx n,u`). The order is fixed; entries are only
ever added at the end, so an add-on checks the version at +0.

| Offset | Service |
|---|---|
| 0 | the table's version (1) |
| 2 | the page's buffer: the address of `gw_buf` |
| 4 | the cursor: the address of `gw_cur` |
| 6 | the selection: the address of `ed_sa` (then `ed_sb`) |
| 8 | the page drawn again (`ed_refresh`) |

Still to add with the loader: insert text at the cursor, delete a range, select a range, show a
dialog box, read the word before the cursor, ask for memory (pool pages or a VM block), and
the document's name. A spell checker then needs: AO_WORD (check the word before the cursor,
mark it), AO_TOOL (check the page, offer corrections in a dialog), its word list in a VM block
or a file.

## Where they show

The Tools menu (one entry an add-on) and, on the ribbon planned for the interface rework, a
Tools tab with one button an add-on (its icon and name).
