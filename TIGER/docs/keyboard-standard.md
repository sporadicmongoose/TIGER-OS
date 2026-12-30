# TIGER keyboard standard

2026-11-01: use GEOS 128's and Apple II GEOS's keyboard controls where they exist, and give TIGER a
standard set of shortcuts every program follows. Sources: Apple II GEOS User's Manual (ch. 2 Tutorial, 4-33 deskTop
quick reference, 5-39 geoPaint, 6-36 geoWrite), the GEOS 128 User's Manual (ch. 2, keyboard cursor keys), and the
GEOS 2.0 / Wheels Kernal sources (dialog keys).

## 1. The keys (CoCo 2)

| Keys | Code | Notes |
|---|---|---|
| CLEAR + key | key + $80 (letters lower case) | the shortcut key: GEOS's Commodore key, Apple's open-apple |
| SHIFT + CLEAR + key | shifted key + $80 (letters upper case) | a second set of shortcuts |
| CLEAR + 1..8 | KEY_F1..KEY_F8 (1-6, 14, 15) | GEOS's function-key codes |
| CLEAR + 9, CLEAR + 0 | KEY_F9 (12), KEY_F10 (7) | TIGER's own |
| BREAK | KEY_STOP (22) | |
| SHIFT + BREAK | KEY_ESC (27) | GEOS 128's ESC |
| SHIFT + CLEAR + BREAK | (the Kernal's) | (written so on screen and in documents: SHIFT is pressed first on a CoCo 2) once: the Task Manager; twice within two seconds: back to the deskTop, whatever the program does; seven times within two seconds: TIGER starts again (0.729) |
| CLEAR alone / SHIFT + CLEAR alone | KEY_CLEAR (19) / KEY_HOME (18) | on release |
| LEFT, RIGHT, UP, DOWN | 8, 30, 16, 17 | arrows are arrows |
| SHIFT + LEFT / SHIFT + RIGHT | KEY_DELETE (29) / KEY_TAB (9) | editing |
| SHIFT + 0 | (caps lock) | |

CoCo 3 (later): ALT can also act as the shortcut key; F1 and F2 give KEY_F1 and KEY_F2 (the same codes as
CLEAR+1 and CLEAR+2), so programs behave the same on both machines.

## 2. Everywhere (the Kernal)

Dialog boxes without a text field (GEOS 2.0, Apple II GEOS, Wheels):

| Key | Answers |
|---|---|
| ENTER | OK, or Open |
| BREAK or ESC | Cancel, or No |
| Y / N / O / C / D | Yes / No / Open / Cancel / Disk |

ENTER never answers Yes: a Yes (often "throw away", "erase") has to be typed or clicked. Only buttons the box has
count. A box with a text field: ENTER closes it (as before).

Desk accessories: BREAK closes them.

## 3. The deskTop

The menus' letters: section 7 (until 2026-12-29 Apple II GEOS's set).

Plain keys (Apple II GEOS): A-D select that drive; LEFT / RIGHT previous / next page; 1-9 go to that page; UP the
folder above; CLEAR + UP the disk's top folder. F2 renames and DELETE deletes what is chosen.

## 4. Programs (the standard)

Reserved in every TIGER program, so the same keys always do the same thing (2026-12-29: today's letters in place
of GEOS's). A program never gives one of them another meaning, even if it lacks the function. On a Color Computer 3
CTRL is the same as CLEAR:

| Keys | Does | From |
|---|---|---|
| CLEAR + X, C, V | cut, copy, paste | today's standard |
| CLEAR + A | select all | today's standard |
| CLEAR + Z | undo | today's standard |
| CLEAR + F | find | today's standard |
| CLEAR + N, O, S | new, open, save | today's standard |
| CLEAR + P | print | today's standard |
| CLEAR + W | close the window | today's standard |
| CLEAR + Q | quit to the deskTop | geoPaint, geoWrite, today's standard |
| F2 (CLEAR + 2) | rename | today's standard |
| DELETE (SHIFT + LEFT) | delete | |
| F1 (CLEAR + 1) | help | TIGER |
| F10 (CLEAR + 0) | the menu bar from the keyboard | TIGER (section 5) |
| ESC | leave the current mode / tool; cancel | GEOS 128 |
| BREAK | stop (printing, a long operation) | |

Everything else follows the program's GEOS original, as far as the letters above leave room. SHIFT + CLEAR + letter
is free for each program's own extras.

## 5. Menus and the pointer from the keyboard (done 2026-11-02)

- **Menus:** CLEAR+0 takes the menu bar (its first item highlighted). On the bar LEFT / RIGHT move,
  DOWN or ENTER opens the pull-down (or runs a bar action); in a pull-down UP / DOWN move (wrapping), ENTER chooses,
  RIGHT opens a submenu item, LEFT / RIGHT otherwise go to the neighbouring pull-down on the bar. CLEAR+BREAK (or
  ESC) leaves. While the menus have the keyboard every key goes to them; a mouse click gives them back to the mouse.
  Kernal: mn_key (menu.asm), called by MainLoop before keyVector.
- **Keyboard mouse:** CLEAR+@ turns it on and off. Its keys move the pointer (the joystick's
  acceleration) and one is the button; they are kept from programs while it is on. Default: the arrows and SPACE.
  The keys are configurable: kmsKeys ($85B6: up, down, left, right, button, as keyboard matrix indexes row*8 +
  column), e.g. WASD = 2*8+7, 2*8+3, 0*8+1, 0*8+4 and a button key. Settings (input) will set them and keep
  them in TIGER Prefs. (GEOS 128 moves the pointer with the cursor keys; Apple II GEOS's keyboard driver with
  open-apple + U I O / J L / M , . and K to click.)

## 6. Planned
- **A SHIFT symbol** in menus for SHIFT + CLEAR shortcuts.
- **ESC / BREAK in text dialogs** (Cancel while typing).

## 7. The deskTop's menu letters (2026-12-30)

| Item | Key | Item | Key |
|---|---|---|---|
| file: open | CLEAR + O | file: delete | CLEAR + K, or DELETE |
| file: duplicate | CLEAR + D | file: info | CLEAR + I |
| file: rename | F2 | file: print | CLEAR + P |
| file: cut, copy, paste | CLEAR + X, C, V | folder: create | CLEAR + N |
| folder: up, top | CLEAR + \, / | disk: close | CLEAR + W |
| disk: eject | CLEAR + E | | |

None: the view items, disk open and utilities, RESET. The letters come from tools/mkmenus.py.

## CTRL+ENTER: window or full screen (0.8.80)

CTRL+ENTER on a Color Computer 3, CLEAR+ENTER on every machine, takes a program's window to the whole screen and back, if the program
supports it (`docs/window-or-full-screen.md`). It is not used for anything else. The start menu comes by CLEAR alone, with the menus.
