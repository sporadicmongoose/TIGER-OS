#!/bin/sh
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# Start TIGER in XRoar: 64K CoCo 2 with Disk BASIC, tiger.dsk in drive 0, boot with DOS.
# Keep this file next to tiger.dsk.  chmod +x run-tiger.sh  then  ./run-tiger.sh
XROAR=${XROAR:-xroar}
# Right joystick: kjoy0 = XRoar's keyboard joystick (cursor keys move, Alt fires),
# mjoy0 = the host mouse, joy0 = a real gamepad/joystick.  e.g. JOY=joy0 ./run-tiger.sh
JOY=${JOY:-kjoy0}
cd "$(dirname "$0")"
exec "$XROAR" -m coco2bus -ram 64 -joy-right "$JOY" -load-fd0 tiger.dsk -type 'DOS\r'
