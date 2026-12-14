#!/bin/bash
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# Needs XRoar built with SDL2 at /tmp/xroar-src (SDL2 from GitHub in /opt/sdl2: the
# package servers are unreachable here), Xvfb and ImageMagick, and the ROMs in ~/.xroar/roms
# (2026-11-01; never in git). Shows what a composite TV shows: artifact colour.
# xr_shot.sh DISK SECONDS OUT.png [TVINPUT]: real XRoar (SDL) on a virtual
# screen, composite by default; photographs the window after SECONDS
DISK=$1; T=$2; OUT=$3; TV=${4:-cmp-br}
Xvfb :77 -screen 0 1024x768x24 >/dev/null 2>&1 & XV=$!
sleep 1
DISPLAY=:77 LD_LIBRARY_PATH=/opt/sdl2/lib /tmp/xroar-src/src/xroar -ui sdl -ao null -m coco2bus \
  -tv-input $TV -load "$DISK" -type 'DOS\r' -geometry 1024x768+0+0 >/dev/null 2>&1 & XR=$!
sleep $T
DISPLAY=:77 import -window root "$OUT"
kill $XR $XV 2>/dev/null; wait 2>/dev/null
