# The TIGER SDK

Everything you need to write programs for TIGER on a PC: the headers, a module builder, a tool that puts your program on a TIGER disk, four example programs and two example disk drivers to start from.

You do not need TIGER's source. Your program can have any licence you like, closed source included.

## What you need

- **lwasm**, the 6809 assembler from [lwtools](http://www.lwtools.ca/).
- **Python 3** and **make**.
- **A TIGER disk image** from a [release](https://github.com/sporadicmongoose/TIGER-OS/releases), such as `OS360.DSK` from the 360K set.
- To run it on the PC: **XRoar** or [xroar-dev](https://github.com/milliluk/xroar-dev), with the Color Computer's ROMs.

## Your first program

```
cd examples/hello
make                              # hello.mod
make disk DISK=~/OS360.DSK        # hello.dsk: a copy of that disk, with Hello in Applications
make run  DISK=~/OS360.DSK        # the same, then the emulator
```

Your own `DISK` is never changed. With `make run` an application starts by itself in place of the deskTop, which saves time while you work. Its Quit goes to the deskTop as usual. `make run AUTO=` starts the deskTop instead. `make run` needs a floppy image that starts TIGER; `make disk` takes a hard drive image too.

For another emulator, set `XROAR` to the program, or `RUN` to the whole command: `make run RUN="xroar-dev counter.dsk"`.

**To start a program of your own**, copy `examples/hello` beside the others, rename `hello.asm`, and set `PROG` and `NAME` in its Makefile. If you move it out of `examples/`, change the path on the `include` line too.

## The examples

| Example | Shows |
|---|---|
| `hello` | The smallest program: a dialog box |
| `counter` | A full application: menu bar, keyboard, pointer, redrawing, MainLoop |
| `today` | A desk accessory: opens over any program and ends with `RstrAppl` |
| `bigmem` | Linear memory: more than the 64K, by 24-bit positions, and what to do when there is no room |
| `draw` | The Draw Library: a drawing record, shapes and text, an origin and a clip box |
| `virtualhd` | A disk driver for the simplest hardware there is |
| `ide` | A disk driver for real hardware: finding it, waiting, trying again |

They are CC0: copy from them freely.

## How a program is made

- **It is a module.** It starts with a 13-byte header, then its name, and ends with three zero bytes. `mkmod.py` fills in the header's parity and turns those three bytes into a CRC. If you leave them out, the CRC goes over your last three bytes; mkmod warns you.
- **It runs anywhere in memory.** Assemble at `org 0`. Reach your own code with `bsr`, `lbsr` and `bra`, and your own data with `,pcr`. **`jsr`, `jmp` and `ldx #label` on your own labels will crash.** Use `jsr` for TIGER's calls only.
- **Tables hold offsets.** In menu and dialog tables, write `fdb label`. TIGER adds your program's address when it reads them.
- **It hands control over.** Set your vectors (`keyVector`, `otherPressVec`, `appMain`), then `jmp MainLoop`. TIGER calls you when something happens; you answer with `rts`.
- **It leaves cleanly.** An application ends with `jmp EnterDeskTop`, an accessory with `jmp RstrAppl`.

## Rules that keep a program working on every machine

1. **Call by name**, never by address. The calls are listed in `docs/calls.md`; the TIGER manual says what each one does.
2. **Never write to the screen's memory or to the hardware.** Draw with the calls and the Display Manager (`DM`, in `displib.inc`).
3. **Never assume 256 x 192.** Read `scrWidth` and `scrHeight`.
4. **Set `recoverVector`** to a routine that draws your screen again. TIGER calls it when it had no room to keep what a menu or box covered.
5. **Test the carry after a call that can fail.** The error is in X; `ErrorBox` shows it to the user.
6. **Say "Color Computer"** on the screen.

On a stock 64K machine a program and its data share a pool of about 21K with the libraries it uses.

## Write it ready for far memory

Write every program, desk accessory and library so that it can be divided into pieces that run from far memory, with only a small part in the 64K. It still runs on a stock 64K Color Computer 2. The build does the dividing; your part is to write source that allows it.

**The kit does not divide programs yet.** `make` builds them whole. A program that follows these rules is ready for when it does.

**Code**

1. **Position independent.** No address of its own as a plain number. (A module has to be, anyway.)
2. **Every routine ends cleanly** (`rts`, `jmp`, `bra`, `puls ...,pc`). A program is cut only where control can't run on.
3. **Keep a routine under 2K** where you can. That is the size of a piece on a stock machine.
4. **Pass nothing on the stack to another routine:** no arguments, no reading your caller's return address. A call between pieces moves them. Use registers or variables. A routine may push and pull its own.
5. **Don't change your own code.** A piece can be dropped and read again from the file.

**What TIGER calls back**

6. **Keep the routine addresses you give TIGER in plain sight:** menus, icons, dialog boxes, vectors, `appMain`. Keep them together in tables, and list them at the top of the source.

**Data**

7. **Data that many routines share goes in one block,** apart from the code. It stays in the 64K, so keep it small.
8. **A table or text that only one routine uses stands beside that routine.**
9. **Anything large is not in your program's own memory:** documents, pictures, lists, undo. Put it in linear memory (below).
10. **What a routine maps, it lets go before it returns.** With linear memory, `lm_drop` each cursor you used; `bigmem`'s `walk` does. Otherwise the caller may be unable to come back, and TIGER stops.

**Test it** on a stock 64K started from a HyFS hard drive: start the program, open a file, save it, and open a dialog box and a desk accessory over it.

Some things are never divided: code an interrupt runs, and disk drivers.

## What trips people up

- **"Byte overflow" from lwasm** means a short branch cannot reach. Use the long form: `lbra`, `lbeq`, `lbsr`.
- **A call may change U.** If you keep an address there, load it again after each call.
- **Labels are shared by every file you include.** Give each file's labels a prefix of their own.
- **A program that worked until it grew.** Aim to stay under about 10K, code and data together, if you use the Display Manager: TIGER loads it beside your program at your first `DM` call.
- **Full-screen graphics may be refused.** `DM_FULL` returns carry set when the machine has no such mode or there is no room. Have something to fall back on.
- **`ReadFile` adds no 0 after a text.** Clear the buffer first, or put the 0 there yourself.
- **Keys:** LEFT is also backspace (8), and TAB is SHIFT+RIGHT (9). With CLEAR held, a key's code has $80 added.

## The headers

`include "tiger.inc"` brings in all of the usual ones. These are added when you need them:

| Header | For |
|---|---|
| `soundlib.inc` | Sound, music and speech |
| `fontlib.inc` | Fonts by size and name |
| `sprites.inc` | Sprites |
| `devtab.inc` | A device's descriptor (with `IO_DEVFIND`) |
| `mathlib.inc` | The Math Library: real numbers, sines, logs, numbers to text |
| `diskdrv.inc` | A disk driver: everything but your hardware |
| `linmem.asm` | Linear memory (see below). Code, not equates: include it once, after your own code |

`tigerpub.inc`, which comes with `tiger.inc`, names the system memory a program may read: the screen's size, what the machine can do, the document to open. Anything not in it may move in the next version.

The comments at the top of each header are its reference.

## Writing a disk driver

TIGER does the files, folders, partitions and caching. A driver only moves one 256-byte sector at a time, and `diskdrv.inc` has everything that is the same in every driver. **You write three routines:**

| Routine | Does |
|---|---|
| `dev_find` | Finds the hardware at start-up, and makes it ready |
| `dev_read` | Reads one sector into a buffer |
| `dev_write` | Writes one sector from a buffer |

What each is given and must answer is at the top of `include/diskdrv.inc`.

1. **Copy an example.** `examples/virtualhd` if your hardware is quick, `examples/ide` if it makes you wait or sits in a Multi-Pak.
2. **Write `device.py`:** a small model of your hardware, what its registers answer. The examples have one each.
3. **`make test`** runs the driver on the PC against that model, called as TIGER calls it. It tries high sector numbers, missing hardware, hardware that never answers, and a driver that was moved, and it stops a driver that touches memory that isn't its own.
4. **`make disk DISK=...`** puts it on a copy of a launch disk or a hard drive image. **Try it on images and disks you can afford to lose.**

**The rules:**

- **768 bytes at most.**
- **It runs anywhere, and TIGER may move it once** after `dev_find`. Never keep the address of anything inside the driver.
- **Never wait for ever.** Count, then answer `DEV_NOT_FOUND`.
- **Put the hardware back.** If you choose a Multi-Pak slot, choose the old one again before you return: the floppy controller shares the addresses.
- **Only the addresses TIGER hands you.** `diskdrv.inc` gets them at start-up, so your driver works on with later versions. On an older TIGER, which has no such table, it answers `DEV_NOT_FOUND` and touches nothing.

**The name matters.** TIGER picks a driver by its file name, and it only knows these so far: `DriveWire`, `Becker`, `IDE`, `SDC`, `MOOH SD`, `Virtual HD`, `PSG RAM`. For now your driver has to take the place of one you don't use: set `NAME` to it, and choose that kind in Settings > Drives. Don't rely on the launch disks' automatic search: it looks for TIGER's own hardware, not yours.

Printers, sound, video and keyboards can't be added this way yet.

## Linear memory: more than the 64K

`include "linmem.asm"` puts the linear memory library in your program (about 670 bytes). It works the same on every machine: a stock 64K, a MOOH, a Color Computer 3.

1. `lm_alloc`: D = how many K you want (1-16376) gives A = a handle.
2. `lm_open`: U = a cursor of your own (`LC_SIZE` bytes), A = the handle, X = 0.
3. Name any byte by its position, B:X (24 bits: B is bits 16-23). `lm_ld` and `lm_st` take one byte, `lm_ldw` and `lm_stw` a word. For many bytes, `lm_ptr` gives the address of one and how many follow it in memory; work through them with `,x+`, then ask again.
4. `lm_drop` each cursor before the routine that used it returns (rule 10 above). When done with the memory, `VMFree` with the handle.

The comments at the top of `linmem.asm` are its reference; `bigmem` shows all of it.

- **An address from `lm_ptr` lasts until your next `lm_` call or VM call.** Ask again rather than keeping it.
- **Where the memory really is,** a MOOH's or Color Computer 3's RAM, a HyFS drive or a swap file, is TIGER's business. Your program sees positions only.
- **"No room" can come late.** TIGER finds a home for each page when it is first used, so `INSUFF_SPACE` can come from `lm_ptr` or `lm_st`, not only from `lm_alloc`. Give the memory back and ask for less, as `bigmem` does.
- **Keep data used together close together.** Bytes far apart may need TIGER to swap pages on a machine with little RAM.
- **Use linmem, not the VM calls.** `VMAllocW`, `VMMapW` and `VMUnmapW` are what linmem is built on. They may change; linmem's calls won't.
- **`VMFlush`** (A = a handle) writes changed pages back to the file that holds them. It does nothing on ordinary memory.

## The disk tool

```
tools/tigerdisk.py ls    DISK.DSK Applications
tools/tigerdisk.py put   DISK.DSK game.mod "My Game" --icon game.txt --info "By me."
tools/tigerdisk.py copy  DISK.DSK level1.bin "Level 1" --folder USER
tools/tigerdisk.py start DISK.DSK "My Game"
tools/tigerdisk.py get   DISK.DSK "USER/Level 1" level1.bin
```

It works on floppy and hard drive images (`.dsk`, `.vhd`) in TIGER's standard format. It does not handle HyFS volumes or partitioned drives yet.

**Icons** are plain text, 21 rows of 24 characters, `#` for black: see `icons/program.txt`. Set `ICON` in your Makefile.

## Licences

| Part | Licence |
|---|---|
| `examples/`, `icons/` | CC0-1.0 |
| `include/` (with `linmem.asm`), `tiger.mk` | LGPL-2.1-or-later with TIGER's static-linking exception: no conditions on your program |
| `tools/` | GPL-2.0-or-later; what they make is yours |
| This guide | CC BY-SA 4.0 |
