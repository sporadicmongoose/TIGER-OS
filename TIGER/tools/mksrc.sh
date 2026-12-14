#!/bin/sh
# SPDX-FileCopyrightText: 2026 The TIGER contributors
# SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
# mksrc.sh NNN: the OS source tar, tiger-0NNN-os-source.tar.gz, without the applications'
# paths (tools/app-paths.txt), the build folder or the reference disks.
set -e
v=$1
cd "$(dirname "$0")/.."
grep -v '^#' tools/app-paths.txt | sed '/^$/d' > /tmp/app-paths.$$
git ls-files | grep -v -i -E "^build/|^refs/.*\.(d64|d81|dsk)$" | grep -v -F -f /tmp/app-paths.$$ > /tmp/list.$$
tar czf /tmp/tiger-0$v-os-source.tar.gz --transform "s,^,tiger-0$v/," -T /tmp/list.$$
rm -f /tmp/list.$$ /tmp/app-paths.$$
ls -l /tmp/tiger-0$v-os-source.tar.gz
