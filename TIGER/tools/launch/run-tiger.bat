REM SPDX-FileCopyrightText: 2026 The TIGER contributors
REM SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
@echo off
rem Start TIGER in XRoar: 64K CoCo 2 with Disk BASIC, tiger.dsk in drive 0, boot with DOS.
rem Keep this file next to tiger.dsk. If xroar.exe is not on your PATH, put its full path below.
set XROAR=xroar.exe
rem Right joystick: kjoy0 = keyboard (cursor keys, Alt fires), mjoy0 = mouse, joy0 = gamepad
set JOY=kjoy0
cd /d "%~dp0"
"%XROAR%" -m coco2bus -ram 64 -joy-right %JOY% -load-fd0 tiger.dsk -type "DOS\r"
