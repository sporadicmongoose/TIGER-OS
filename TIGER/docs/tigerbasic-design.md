# TigerBASIC: the core's design (2026-11-21)

2026-11-21: option 2, "start the agreed core now" in place of growing the
integer-only interpreter imported 2026-11-21 (apps/tigerbasic.asm, kept as the reference
for its editor and its TIGER commands). The agreed direction (docs/TODO.md, "Two BASICs"):
geoBASIC's syntax as the base, built on to make it TIGER's own; compiled to a compact form
for speed; named procedures and typed variables; the program able to sit in virtual
memory. Sound: TIGER's Sound Library as it is after the Phase 2 work
.

## Where it stands against geoBASIC (from the manual, 2026-11-21)

Read: the geoBASIC Programming Manual (Berkeley Softworks / RUN, 1990, in the project) and the
tips sheet (refs/geodocs/geobasic_notes.txt); the 128 keywords in tools/gblist.py. Syntax and
behaviour only, as ever.

**The language, as geoBASIC has it:**
- Numbers: Microsoft's 5-byte floating point (1.70141183E+38 to 2.93873588E-39, 9 digits, E
  notation below .01 and above 999999999): apps/tbfloat.asm gives the same, checked against
  the manual's own figures. Integers (A%) -32768..32767. True is -1, false 0. FOR's variable
  must be a float.
- Names: any length but only the first 3 characters count, case-sensitive; the first a letter;
  no keyword inside a name. Types by the last character: $ string, % integer, else float.
- Labels: `@name` first on a line (6 characters count, case-sensitive, 127 at most); a label's
  value is its line number and may be used in expressions; GOTO, GOSUB, ON, LIST, the menu,
  icon, dialog box and sprite resources all take labels.
- Strings to 255 characters; `+` joins; compared character by character (geoBASIC's order is
  the reverse of Commodore BASIC's: a documented quirk).
- Arrays: up to 255 dimensions, subscripts 0..32767, of all three types; an array used without
  DIM gets 0..10 in each dimension; DIM twice is an error.
- Operators, highest first: ^, negation, * /, + -, the relations (= < > <= >= <>), NOT, AND,
  OR; 10 levels of parentheses. AND, OR and NOT are bitwise on 16-bit values.
- Lines: a number on every line, up to 240 characters (an IF may run over several screen
  lines); `:` between statements; `'` for REM.
- Structured: FOR/NEXT (9 deep; NEXT with several variables), WHILE...LOOP, REPEAT...UNTIL,
  GOSUB/RETURN, ON ... GOTO/GOSUB, POP, ONERR, DEF FN / FN.
- Events: MAINLOOP waits; MENU, ICON, BUTTON, REDRAW (after a desk accessory), PROCESS /
  DELPROC (8 timed routines, in 60ths), sprites' timeout and trail-end GOSUBs.

**Commands by group** (have = in the first interpreter, in some form; the rest to do):
- Flow and data: have FOR/NEXT/STEP, GOTO, GOSUB/RETURN, IF/THEN, WHILE/LOOP, REPEAT/UNTIL,
  DATA/READ/RESTORE, END, REM, DIM, INPUT, PRINT, CLS. To do: ON, ONERR, POP, DEF FN/FN, GET,
  TAB(, SPC(, labels.
- Functions: have ABS SGN INT SQR SIN COS RND LEN ASC VAL CHR$ STR$ LEFT$ RIGHT$ MID$
  MOUSEX MOUSEY MOUSEIN. To do: ATN TAN LOG EXP ^ FRE XPOS YPOS EOF TESTPT (the token is
  CHKPT) PEEK DPEEK USR.
- Graphics: have PATTERN RECT FRECT INVRECT LINE WINDOW SETPOS FONT. To do: POINT, SETCOL (a
  line's colour, a frame's dot pattern, rectangles' colours), COLRECT, BITMAP.
- GUI: have MENU DIALOG BUTTON MAINLOOP SYSINFO (part). To do: ICON, MOUSE (on/off and
  limits), PROMPT, DBSTRN (a one-line text box), DBFILE (the file picker), REDRAW, PROCESS,
  DELPROC; SYSINFO's 17 parameters.
- Files (VLIR records): to do, all: CREATE, OPEN, CLOSE, HEADER (type, class, structure),
  PTREC, APPEND, INSERT, DELETE, WRITE, DREAD, RDBYTE, EOF, LOAD and SAVE of memory.
- Sprites: to do: SPRITE (a sprite file from the editor: picture, frames, velocity, trail,
  timeout, linked sprites), SPRT (read or change one while it moves), SPRCOL. TIGER's Sprites
  library is the base (no sprite hardware on a CoCo).
- Sound: SOUND voice, frequency, attack/decay, sustain/release (ADSR, 16 steps each); VOICE
  voice, instrument (noise, woodwind, strings, brass, bell). Through the Sound Library after
  the Phase 2 work; envelopes and instruments are what the DAF engine has (a reason to keep it).
- Printer: PRNTER (PRINT to the printer), PRASCII, PRSCREEN, NEWPAGE: after TIGER's printing API.
- Machine: PEEK, POKE, DPEEK, DPOKE, CALL (address, A, B, X, flags: the 6809's registers in
  place of the 6502's), USR.
- Other tokens with no description in the manual: MACRO, ENDMAC, MACLET, SPRT's attribute
  list; FIND (an editor search, from the tips sheet).

**The environment:**
- Two screens: the editor's text screen and the program's graphics screen (F7 switches).
- The editor: overstrike and insert, tab stops every 4, the cursor by keys or the mouse, LIST
  ranges and labels, F5 pauses a listing. Menus: file (close, update, rename, print, quit),
  edit (list, sprite colours), options (run, renumber by a step, resize the heap, make an
  application), utilities, debug.
- Five resource editors, kept in the program's file: menus (8 menus of 12 items, a GOSUB
  each), bitmaps (to 48 x 42), dialog boxes (OK, CANCEL, YES, NO, OPEN, DISK buttons, fixed
  text, text from an expression, a user icon returning 20-255), icon lists (31 icons, a GOSUB
  each), sprites (6 of them, 8 frames, 3 colours, velocity, trail, timeout, linking).
- A debugger: 4 watched expressions, line and expression breakpoints, RUN, STEP and TRACE.
- Make Appl: the program as a stand-alone application.
- 37 numbered error messages (the list in the manual's chapter 9; SYSINFO 6 gives the last).

**Where a CoCo differs (choices made in the design, to confirm):**
- The screen: 256 x 192 on a CoCo 2, 320 or 640 x 200/225 on a CoCo 3, against the C64's
  320 x 200. Coordinates are TIGER's own (a program asks SYSINFO 4 and 5 for the edges, as
  the manual already says for portable programs); not scaled.
- Colour (SETCOL's colours, COLRECT, SPRCOL): the CoCo 3's palette; on a CoCo 2 (one colour
  bit) colours are taken as patterns or ignored.
- String order: TigerBASIC uses the usual order ("A" < "B"), not geoBASIC's reversed one.
- Names: every character counts in TigerBASIC (geoBASIC's 3), so its programs still run unless
  they rely on two names clashing.
- PEEK, POKE, CALL, USR, LOAD and SAVE address the CoCo's memory (C64 addresses mean nothing).

## 1. Numbers

**Floating point, 5 bytes**, the format of Microsoft's 6502 and 6809 BASICs (Commodore's and
Color BASIC's), so results and printed digits look the same as there (about 9 digits):
byte 0 the exponent with a bias of 128 (0 means the number is 0), bytes 1-4 the mantissa,
0.5 <= m < 1, its top bit (always 1) replaced by the sign. 1.0 is 81 00 00 00 00, 10 is
84 20 00 00 00. Range about 2.9E-39 to 1.7E+38. Our own code (apps/tbfloat.asm): add,
subtract, multiply, divide, compare, to and from a 16-bit integer, INT, and the decimal
conversions; then SQR, SIN, COS, TAN, ATN, LOG, EXP and ^ on top of them.

Unpacked while worked on: two accumulators in the application's pseudo-registers a0-a9
($20-$33; the Kernal does not touch them): FA = exponent, 4 mantissa bytes, a guard byte for
rounding, a sign byte; FB the same. Results rounded to nearest.

**Integer variables** (A%) are 16-bit, as geoBASIC's, and arithmetic between integers stays
integer (the speed: a loop counter or a screen position never goes through the float code).
A constant written without a point or an E, that fits in 16 bits, is an integer constant.

## 2. Variables

Names of any length, all characters significant (geoBASIC counts only the first 3; ours do not
clash), case-sensitive as geoBASIC's. Labels (`@name`) as geoBASIC's, all characters
significant, with the line's number as their value. Types by suffix as geoBASIC's: none for a float,
% for an integer, $ for a string. The compiler gives every variable a slot number when the
program is compiled, so running never looks a name up: a float slot is 5 bytes, an integer 2,
a string a 3-byte descriptor (length, address). Arrays: any number of dimensions, of all three
types, made by DIM (an undeclared array gets 0-10 in each dimension, as in other BASICs).

## 3. Strings

Up to 255 characters. A string heap growing down from the top of the workspace, descriptors
pointing into it; garbage collection (compacting the heap) when it meets the arrays. String
constants in the program are used where they are, not copied.

## 3a. The editor: a full-screen one, as QuickBASIC's (2026-11-21)

"The TIGER version TigerBASIC should have an interactive editor (akin to QuickBASIC or QBasic
on DOS)": not geoBASIC's line editor (type a numbered line, LIST it back). Ideas only, TIGER's
own drawing and the agreed look.
- **One window, the program as a document:** scrolled by keys, the mouse and the scroll bar;
  line numbers optional; the cursor moves freely, insert or overstrike; select, cut, copy,
  paste (the edit library TigerWRITE and Notepad will share); find and change.
- **Each line checked as it is left** (QuickBASIC's way): the line is tokenised and its syntax
  checked at once, keywords put in capitals, a mistake shown in a box there and then, not at
  RUN; so compiling at RUN is quick (the lines are already in their compact form).
- **Procedures shown one at a time:** SUB name(...) ... END SUB and FUNCTION name(...) ... END
  FUNCTION (QuickBASIC's words, in place of the PROC of section 5), each in its own view; a
  list of them to pick from (QuickBASIC's F2); the main program is the first view.
- **The immediate window** under the program: a line or two where a statement is typed and run
  at once (PRINT X, X = 5, a call), as geoBASIC's direct mode and QuickBASIC's Immediate window.
- **Menus** on TIGER's menu bar: File (new, open, save, save as, print, make application,
  quit), Edit (cut, copy, paste, clear), View (procedures, split, the output screen), Search
  (find, change, go to a label), Run (start, restart, continue), Debug (step, procedure step,
  trace, breakpoints, watches: geoBASIC's debugger fits here), Resources (geoBASIC's five
  editors: menus, dialog boxes, icon lists, bitmaps, sprites), Help (each keyword, from a help
  file read when asked).
- **Keys** after QuickBASIC's where the CoCo has them (F keys on a CoCo 3, CLEAR combinations
  on a CoCo 2, as TigerWRITE): run, step, breakpoint, the procedure list, switch to the output
  screen and back (geoBASIC's two screens, its F7).
- **The output screen** separate from the editor's, as both geoBASIC and QuickBASIC have it:
  the program draws, prints and puts up menus and dialog boxes there; a key shows it again
  from the editor.
- **Screen:** TIGER 4 (63 columns) or the system font on a CoCo 2's 256 x 192; 80 columns on a
  CoCo 3's 640 screen; a status line (line, column, insert/overstrike, the procedure).
- **Blocks** a full-screen editor makes natural, alongside geoBASIC's own: IF ... THEN ...
  ELSE ... END IF over several lines, SELECT CASE, DO ... LOOP WHILE/UNTIL, EXIT FOR/DO/SUB;
  geoBASIC's WHILE ... LOOP and REPEAT ... UNTIL kept as they are.
- **Files:** a program is a text file (TigerBASIC's class) with its resources in records beside
  it; plain .BAS text (geoBASIC listings, plain BASIC) can be opened and is given labels and
  lines as they are.
- Memory: the editor is an overlay (section 6); the program text in virtual memory with a
  window onto the part on screen, as TigerWRITE's sliding window.

## 4. The compiled form

The editor keeps the program as text lines (numbers optional: labels and procedures make them
unnecessary; GOTO a line number still works). RUN compiles it to a compact code first (a pass
over the text: expressions to a postfix stack code, names to slots, line numbers and labels to
addresses, constants to binary), then runs the code. Errors found by the compiler are shown
with the line before anything runs. The code is a byte code (one byte an operation, then its
operands): small, and fast to step through on a 6809; a later step may turn the busiest
operations into machine code. Typical cost: an integer add is a few dozen cycles, against
hundreds when the text is read as it runs.

## 5. Procedures

QuickBASIC's form (section 3a; it replaced the PROC first written here):

    SUB name(a, b%, c$) ... END SUB             : name 1, 2, "x"   or   CALL name(1, 2, "x")
    FUNCTION name(a) ... name = value ... END FUNCTION      : X = name(2)

Parameters and LOCAL variables have their own slots on a frame stack; recursion works.
GOSUB and line numbers stay for old listings.

## 6. Memory

The module must start on a MOOH, so 53 pages at most with its workspace (the library window
holds the rest); the rule is "small and resident, the rest in overlays", as TigerWRITE:
- resident: the runner (byte code steps, integer and float arithmetic, strings), about 8-9K;
- overlays, loaded when used: the compiler, the editor, the TIGER commands by group (graphics,
  GUI, files, sound), the maths functions, the resource editors.
The program text, its compiled code and its arrays and strings may sit in virtual memory
(MOOH or CoCo 3 blocks, a hard drive's swap), through the VM Manager's calls: rule 13.

## 7. Stages

1. The numbers: apps/tbfloat.asm, tested against a Python model (tools/test_tbfloat.py,
   in `make tests`). **Done 2026-11-21**: add, subtract, multiply, divide, compare, to and
   from 16-bit integers, INT, decimal text out (BASIC's layout: 9 digits, E notation below
   .01 and from 1E9) and in. 1,975 bytes. Accuracy: + - x / within one unit of the last
   place (a guard byte, rounded half up); text in within 2 units (4 beyond 1E+-13, the power
   made of several exact ones). Speed on a CoCo 2 (0.89 MHz): add 0.46 ms, multiply 1.8 ms,
   divide 5.6 ms, compare 0.06 ms, a number to text or back about 9 ms. Divide is the one to
   speed up later (a 6309's DIVD, or a table of reciprocals).
2. The maths functions: apps/tbmath.asm, its polynomials and constants made by
   tools/mktbmath.py (apps/tbmath_tab.inc; Chebyshev fits with mpmath), tested by
   tools/test_tbmath.py against mpmath at 40 digits (in `make tests`; the workspace needs
   `pip install mpmath`). **Done 2026-11-21:** SQR (three Newton steps from a straight-line
   guess), LOG (z = (m-1)/(m+1), degree 4 in z^2), EXP (ln 2 in two parts, degree 8),
   SIN, COS, TAN (|x| less the nearest multiple of pi/2, pi/2 in two parts, so nothing is
   lost below about 50,000; sine degree 4 and cosine degree 5 on +-pi/4), ATN (1/x above 1,
   pi/6 above tan 15 degrees, degree 5), ^ (whole powers by squaring, x below 0 allowed;
   else e^(y ln x)), RND (32-bit xorshift; RND(x) from 0 up to x, as geoBASIC's).
   Accuracy, in units of the last place: SQR 1, EXP 1.5, LOG 2.5, ATN 2.2, TAN 2.6, SIN and
   COS to about 1E-15 absolute; ^ by e^(y ln x) grows with y ln x (up to about 25 seen).
   Speed on a CoCo 2: 21-33 ms each (TAN 41), RND 3.4 ms; 1,566 bytes (3,543 with the
   number package). Faster later: a 6309's DIVD and MULD in fp_div and fp_mul.
3. Variables, strings and arrays: apps/tbvar.asm, tested by tools/test_tbvar.py (in
   `make tests`). **Done 2026-11-21**, on the four choices as proposed:
   the workspace laid out as variables' slots (temporary descriptors among them), arrays
   growing up, strings growing down; a heap string carries a back-link to its one owner, so
   the garbage collector is one pass from the top down (17 ms for a 480-byte heap full of
   small strings, linear in its size; Microsoft's BASICs search once for each string);
   assignment hands a temporary's string over without copying, copies otherwise; join, part
   (MID$, and LEFT$ and RIGHT$ by it), compare in the usual order; arrays made once by DIM,
   or 0-10 in each dimension on first use, never moved (so a string array's elements are
   owners like any variable), each element 5, 2 or 3 bytes (geoBASIC used 4 for an
   integer), bounds checked; errors out of memory, bad subscript, redimensioned array,
   string too long, illegal quantity. 819 bytes. The runtime keeps its state block in U, so
   the number and maths routines now keep U too (fp_str used it).
4. **An interpreter first** (2026-11-21). Each line is checked and tokenized as it is entered
   (keywords to one byte, numbers to their binary form, names to their variable slot once
   known), and the tokenized program is run directly: no compiled copy in memory. Core
   statements LET, PRINT, INPUT, IF/ELSE, FOR, WHILE, DO/LOOP, GOTO, GOSUB, SUB and FUNCTION,
   labels; then the full-screen editor (section 3a) with its immediate window; the first
   interpreter's TIGER commands carried over. The runtime (tbfloat, tbmath, tbvar and the
   statement routines) is kept separate from the editor and interpreter so the compiler
   can use it unchanged.
   **Done 2026-11-21: the line store** (apps/tbtok.asm, tools/test_tbtok.py, the keywords
   from tools/mktbtok.py): a typed line to tokens (keywords one byte, numbers in binary,
   names by their number in the names table, strings, REM/DATA/' text kept as typed) and
   back to text, spaced one way whatever was typed (QuickBASIC's habit); names keep their
   first spelling; checked against a Python model on written examples and random lines,
   and a listing typed again lists the same. 1.8K. About 28 ms to store a typical line on
   a CoCo 2, 8 ms to list one. Found on the way, in stage 1: a number's exponent past 255
   wrapped round (1E-542 read as 1E-30) and an overflow in the power of ten lost its error
   code; both fixed and in test_tbfloat.
   **Done 2026-11-22: expressions** (apps/tbexpr.asm, tools/test_tbexpr.py): QuickBASIC's
   precedence over the stored tokens (IMP .. ^; true -1), numbers in the float accumulator,
   strings as descriptors in temporaries (a result slides down over the ones its operands
   freed, so long joins do not run out; 32 at once, deep nesting only); variables, arrays
   (made 0-10 on first use), and the functions ABS ATN COS EXP FIX INT LOG RND SGN SIN SQR
   TAN LEN ASC VAL CHR$ STR$ SPACE$ LEFT$ RIGHT$ MID$ UCASE$ LCASE$ INSTR (TAB, SPC, TIMER,
   INKEY$, STRING$ with the statements and the TIGER commands). An error unwinds to the
   statement's saved stack. A name's type is in the top two bits of its token. 2.0K; about
   7,000 cycles (8 ms) for an average expression on a CoCo 2. Checked against a Python model
   of QuickBASIC's rules on 400 random expressions, every function, strings, arrays, errors.
   **Done 2026-12-22: the program and its statements** (apps/tbrun.asm, tools/test_tbrun.py).
   The core now runs whole programs. 4.2K; 12.7K with the rest of the core.
   - *The program:* tokenized lines one after another; a line number and a label (`name:` or
     `@name`) are both optional. A numbered line goes in by its number; one without can be
     put in anywhere (the full-screen editor's way) or run at once.
   - *Statements:* LET, CONST, DIM, SWAP; PRINT with TAB and SPC, CLS, LOCATE; INPUT, LINE
     INPUT; READ, DATA, RESTORE; GOTO, GOSUB, RETURN, ON; IF on one line or as a block with
     ELSEIF and ELSE; SELECT CASE (values, TO, IS); FOR, WHILE, DO, geoBASIC's REPEAT and
     WHILE ... LOOP; EXIT; RANDOMIZE, END, STOP. New functions: STRING$, INKEY$, TIMER.
   - *The screen:* none of its own. Printing, typing, clearing and placing go through hooks,
     so it can sit on the Console and never touches screen memory. A hook before each
     statement lets the caller stop it, or run it in slices from MainLoop, and go on later.
   - *Errors:* a code, a message and the line it happened in.
   - *Speed on a Color Computer 2:* an empty FOR turn 1.6 ms, `a% = a% + 1` 3.4 ms. GOTO
     and GOSUB look for their line from the program's start. To speed up later: whole-number
     FOR loops and sums, and jump targets remembered.
   - *Checked* on about 150 written cases and 2,400 random programs (nested loops, blocks,
     EXITs) against a Python model.
   - *Still to do:* SUB, FUNCTION, CALL, SHARED, STATIC; REDIM; AS types; files (OPEN ...);
     PRINT USING; MID$ on the left of =. CONST does not yet protect its name. Then the
     application itself: apps/tigerbasic.asm still runs the first interpreter.
   **Sized for the paging window** (TIGER 0.680, the system's note of 2026-11-21): on
   a MOOH or CoCo 3, $2000-$3FFF is an 8K window onto blocks and programs run in $4000-$7CFF,
   61 pages (58 while the disk cache module is loaded; 64 when it and the system font move
   to blocks); a stock 64K gives the pool's 85 pages (93 with Swap Windows). So the resident
   part (runtime, interpreter, editor core) is kept to 58 pages, with a size check in the
   build as the Kernal has; the rest (help, rarely used statements, the editor's dialogs)
   becomes VLIR code records of up to 8K assembled for $2000, called through the in-memory
   VLIR calls when they come (mapped from a block on a MOOH, read from the disk on 64K). The
   program's text and variables stay in base memory for now: the window is the libraries'
   during their calls, so data there would mean a map on every access.
5. The TIGER commands, geoBASIC's first: graphics, GUI, files and records, sprites, sound
   (through the Sound Library), printing.
6. The overlays and VM, checked on a stock 64K, a MOOH and a hard drive.
7. **The compiler, a separate application**: it reads a saved TigerBASIC program and writes
   a standalone TIGER application holding the compiled code and only the runtime routines
   it uses. TigerBASIC itself never holds a compiler. Also the resource editors.
