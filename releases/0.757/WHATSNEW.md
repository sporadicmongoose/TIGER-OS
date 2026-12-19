# What's new in TIGER 0.757 (19 December)

- **Printing.** *Settings > Printer*, or a click on the Printer on the desk, sets the printer on the serial port: None, Text only, or Epson ESC/P and compatibles; its speed (600 to 9600 baud); its busy line (wait or none); and its line ends (CR or CR+LF). When you choose OK with a printer set, TIGER offers a test page. The “None” printer takes everything and sends nothing, so programs can be tried without a printer.
- **A redesigned Settings window.** One window lists the categories at the left (Display, Keyboard, Joystick, Sound, Printer, Clock, Drives, Memory, Multi-Pak if present, and System Info), with the chosen one’s name and a short summary at the right. UP and DOWN choose, ENTER (or a second click) opens, BREAK closes. The panels still open in their own windows for now.
- **Task Manager in the geos menu.** Before, only SHIFT+CLEAR+BREAK opened it. Its Devices page now lists the printer (SP0:).
- **For programmers:** six new I/O Library calls print text and graphics: PR\_OPEN, PR\_TEXT, PR\_GFX, PR\_PAGE, PR\_CLOSE and PR\_DIMS (Kernal 0.2.18).

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
