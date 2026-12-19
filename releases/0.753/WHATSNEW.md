# What's new in TIGER 0.753 (15 December)

- **Mouse mode for the pointer.** In *Settings > Joystick*, the Port choice gains “Right mouse” and “Left mouse”. In mouse mode the stick’s position is the pointer’s position, instead of “push to move”. It is meant for devices that report a position, such as Tandy’s Color Mouse. Each axis is read at full joystick precision every 60th of a second, so the pointer moves in steps of 4 pixels across and 3 lines down, and every corner of the screen can be reached. The choice takes effect from the next start-up.
- **Start-up works when TIGER is launched from a floppy to a hard drive.** The Start-up module was in System/Drivers, which the Kernal searched before the hard drive’s search path was ready, so it was skipped silently: no theme, no pointer reader and no device names. It now lives in System. This affects every launch disk (IDE, virtual hard disk, CoCo SDC, DriveWire and others).

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
