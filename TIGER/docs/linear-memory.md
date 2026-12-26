# Linear memory (2026-12-22; 24-bit 2026-12-26)

A program names a byte of a VM handle by one 24-bit position and gets an ordinary pointer to it. It is a file a program
includes, `apps/linmem.asm` (about 670 bytes), on the VM Manager's calls (docs/virtual-memory.md). The Kernal is
unchanged, and the same source runs on every machine.

## Calls

| Call | In | Out |
|---|---|---|
| lm_alloc | D = K bytes (1-16376) | A = a handle |
| lm_open | U = a cursor (9 bytes), A = handle, X = another cursor or 0 | |
| lm_ptr | U, B:X = position, A = 0 read / 1 write | X = address, D = bytes to the page's end |
| lm_ld / lm_st | U, B:X (lm_st: A = the byte) | A = the byte |
| lm_ldw / lm_stw | U, B:X (lm_stw: Y = the word) | D = the word |
| lm_read / lm_write | U, B:X, Y = memory; the count pushed by the caller | Y past the bytes |
| lm_drop | U | the cursor's page let go |

Free a handle with VMFree after `lm_drop` on its cursors. Carry set means an error, X holds it. r0-r4 may change.

A pointer from lm_ptr is good until the next call on that cursor or its other one, or another VM call. Loop over
runs for bulk work: lm_ptr, work through D bytes from X, ask again.

## Cost

With the page already mapped: lm_ld 62 cycles, lm_st 75, lm_ptr 103, lm_ldw 67, lm_stw 71 (the call to
them not counted). A word in a page's last 256 bytes takes the long way. VGetByte is about 150.

For a byte read in a loop, the macro `LM_HIT miss` does the check in line: 41 cycles against 71 for the call and
lm_ld. It reads the byte at B:X into A and does not keep B or X. When the page isn't mapped it branches to `miss`
with B:X as they were; there, call lm_ld and go back. Sequential work is still cheapest by runs (lm_ptr, then
`lda ,x+`).

A new page is a VMMapW. **On a machine with room for one frame only, two cursors in two pages take turns:** each turn
moves one page (512 bytes to 2K, as memory allows) out and another in (on a MOOH a fraction of a second; from a swap file longer). Keep far-apart data
in the same page where possible, or copy a piece to the program's own memory with lm_read.

## Size: ordinary and big handles

lm_alloc takes VMAllocW (docs/virtual-memory.md section 15). Up to 128K (64 pages of 2K) it is an ordinary small-page
handle, as before. Past that it is a **big handle**, up to 16376K (32752 pages of 512 bytes, two sectors each), whose pages live in the part of a
swap file past its pool of 255 slots, so the swap file must be longer than that (a 6MB file gives about 4MB of big
memory after the pool). A page never written reads as zeros. Positions are 24 bits: B = bits 16-23, X = bits 0-15.

- A page needs somewhere to live: extra RAM (MOOH, Color Computer 3) or a swap file. A big handle needs the swap file.
- Sector numbers are still 16 bits, so the volume holding the swap file is 16MB at most.
- Not yet: a big handle on a MOOH with a HyFS drive (the pool has no room left for a frame; see section 15's limits).

## Tests

`tools/test_linmem.py` (in `make tests`): the library against a strict model of the VM calls with one and two frames.
"Linear Test" on the test disk: 40K on the real VM Manager. Run so far in XRoar on a stock 64K machine (swap file on an RBF drive and on a HyFS volume) and on a MOOH (RBF drive).
"Big Linear Test" (`make build/coco2/hyfsbig.dsk`; `tools/check_hyfsbig.sh`): 3000K, words written 61K apart over
30 pages and read back, an unwritten page checked for zeros. Not yet run: a Color Computer 3, real hardware.
