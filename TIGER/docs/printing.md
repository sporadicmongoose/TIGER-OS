<!--
SPDX-FileCopyrightText: 2026 The TIGER contributors
SPDX-License-Identifier: CC-BY-SA-4.0
-->
# Printing (0.757; Tandy printers 0.758)

A program never names a printer. It opens "the printer", sends text and
graphics rows, and closes it; the printer set in Settings > Printer decides
what goes out. The calls are numbered with the I/O Library's
(`include/iolib.inc`), but since 0.785 they are the Print Library's
(`apps/printer.asm`, `apps/iolprn.asm`): a module of their own, about 7
pages with its data, loaded into the pool at the first call and let go at
EnterDeskTop. The Kernal's IOCall sends 42-57 there. (In the I/O Library
they needed all of its 26 pages beside the printing program.)

## The calls

| Call | In | Out |
|---|---|---|
| `PR_OPEN` | | A = the printer's model, B = its flags. Carry set: X = DEV_NOT_FOUND (no printer set up) |
| `PR_TEXT` | X = text, 0 at its end | CR ends a line; a line feed is added after it when the printer is set to need one |
| `PR_GFX` | X = 640 bytes: 8 lines of 640 dots (80 bytes a line, the top line first, a byte's bit 7 its leftmost dot) | printed at 80 dots an inch, the paper moved on 8 dots. A text-only printer leaves it out |
| `PR_PAGE` | | the page out (a form feed) |
| `PR_CLOSE` | | the printer's line spacing as it was |
| `PR_DIMS` | | A = the model, B = dots an inch across (80), X = dots across (640), Y = graphics rows a page (90: 10 inches) |

The output calls return carry set and X = DEV_TIMEOUT when the printer stays
busy about 10 seconds (off, or out of paper).

`PR_GFX`'s row is GEOS's print buffer: a program that prints its screen or a
page sends it 8 lines at a time. 640 dots at 80 an inch is 8 inches, as GEOS
prints.

    IO   PR_OPEN          ; (IO: JSR IOCall / FCB n)
    bcs  noprinter
    leax text,pcr
    IO   PR_TEXT
    leax row,pcr          ; 640 bytes
    IO   PR_GFX
    IO   PR_PAGE
    IO   PR_CLOSE

`apps/prntest.asm` (Print Test) is a complete example.

## The printers

| Model | | |
|---|---|---|
| 0 | None | takes everything and sends nothing: printing can be written and tried with no printer |
| 1 | Text only | any printer: text, no graphics |
| 2 | Epson ESC/P | the Epson FX-80 and the many printers that follow it (most parallel printers of the time, the Tandy DMP printers in their IBM/Epson mode): text, and graphics with ESC * 4 (80 dots an inch, 72 down), as GEOS's Epson driver prints |
| 3 | Tandy DMP, LP VII/VIII | Tandy's own serial printers of the 1980s (DMP 100 to 430, LP VII and VIII): text, and graphics in their graphics mode (the DMP 132's manual, chapter 6): CHR$(18) in, CHR$(30) out, 480 dot columns of 7 dots (128 + the dots, the top dot 1), a line feed 7/72" |

**Tandy graphics.** A row from `PR_GFX` is 640 dots across and 8 lines
down; the Tandy printers print 480 columns of 7 dots. Every fourth column is
left out (the picture stays 8 inches wide, at 60 dots an inch), and the
lines go out 7 a pass: the lines a pass does not take wait for the next row
(the Print Library keeps up to 6), and `PR_TEXT`, `PR_PAGE` and `PR_CLOSE`
print any left over before they leave graphics mode. The line-end setting
follows the printer's own DIP switch (the DMP 132's switch 1-2: carriage
return only, or with a line feed); the DMP 132 takes 600, 1200 and 2400
baud.

To come: more printers as drivers of their own, `file > print` in the
deskTop and the programs.

## The port

The Color Computer's serial port (the bit banger), as Color BASIC's `LLIST`
uses it: RS-232 out on PIA1 A bit 1, the printer's busy line on PIA1 B bit 0;
1 start bit, 8 data bits, 2 stop bits. Speeds 600 (Color BASIC's) to 9600
baud. A parallel printer works through a serial-to-parallel converter on the
port. Interrupts are off for each byte (11 bits: at 600 baud about 18 ms).
On a Color Computer 2, 9600 baud runs 3% fast, within what a printer's
receiver takes; 4800 and below are exact to 1%.

## Settings > Printer

The Printer panel (`apps/prnset.asm`; also opened by clicking the Printer on
the desk): the printer, its speed, its busy line (wait for it, or none:
always ready) and its line ends (CR, or CR and LF). They are saved in TIGER
Prefs bytes 48-51:

| Byte | |
|---|---|
| 48 | the model (0-2) |
| 49 | the speed: 0 600, 1 1200, 2 2400, 3 4800, 4 9600 |
| 50 | the busy line: 0 wait for it, 1 none |
| 51 | the line ends: 0 CR, 1 CR and LF |

Start-up puts them into the device table as the printer's descriptor, `SP0`
(`include/devtab.inc`: a DK_CHAR device, DE_DRV = DCK_SPRN; DE_PMODEL,
DE_PBAUD, DE_PNOBUSY, DE_PLF); the printing calls read them there, so a
change in the panel takes effect at once. On OK, with a printer set, the
panel offers a test page.

## Trying it in XRoar

XRoar decodes the serial port into a file:
`-serial-out FILE -serial-out-baud 2400` (the speed set in the panel).

**A virtual Tandy DMP-132.** With the printer set to Tandy DMP, the file
XRoar writes can be turned into pages, as the DMP-132 would print them:

    tools/dmp132.py FILE page.pdf          (or page.png: page-1.png, ...)

It reads the text (10 characters an inch, a line 1/6"), the graphics mode
(CHR$(18) in, CHR$(30) out, columns of 7 dots at 60 an inch, a line 7/72")
and form feeds (a new page) on an 8.5 x 11 inch page. `--lf` makes CR feed
a line too, for the panel's line-feed setting.
