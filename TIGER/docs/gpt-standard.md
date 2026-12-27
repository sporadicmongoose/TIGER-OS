<!--
SPDX-FileCopyrightText: 2026 The TIGER contributors
SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
-->
# The GPT standard for Color Computer drives, version 2 (2026-12-27)

For TIGER, Thistle and Moto-DOS, and any other Color Computer or Dragon system. **All three agreed to this text on 2026-12-27.** Version 2 adds packed OS-9 volumes (sections 3, 5 and 8), proposed by Thistle; nothing else has changed. TIGER keeps the text. A change needs a yes from all three and a new version number.

## 1. The aim
**A real GPT,** as the UEFI specification lays it out: a PC's partition tools can list it, and every system leaves the others' partitions alone.

## 2. Half sectors
Drives have 512-byte sectors. TIGER's drivers, like HDB-DOS's and NitrOS-9's, use only the first 256 bytes of each. GPT entries are 128 bytes, four to a sector, so **our tools fill only entries 1, 2, 5, 6, 9, 10 and so on.** The others stay empty, which GPT allows. That leaves 64 of the 128.

## 3. Terms
- **LBA n:** the drive's sector n.
- **Half-form volume** (TIGER, OS-9, RS-DOS, FLEX): its 256-byte sector n is the first half of LBA (start + n).
- **Packed volume** (OS-9 or NitrOS-9 with a 512-byte driver): both halves are used; its logical sector n is half (n and 1) of LBA (start + n/2).
- **Whole-sector volume** (FAT, Moto-DOS's swap): uses all 512 bytes. A partition's type says which kind it is.
- **Half-form image** (.vhd, 256 bytes a sector): LBA n is its sector n, the second half reads as zeros. It can't hold a whole-sector volume, and it has no protective MBR.

## 4. The table
1. LBA 0, bytes 446-511: the protective MBR. LBA 1: the header. LBA 2-33: 128 entries of 128 bytes. The last 33 LBAs: the backup entries, then the backup header.
2. **LBA 0, bytes 0-255: a TPT1 table may stand beside it,** with byte $0D = 1 for "this drive has a GPT". It holds the first seven partitions that have a TPT1 type. The GPT is the master: whoever changes it writes TPT1 to match, last. A program that knows only TPT1 must not change a table whose byte $0D is 1.
3. Numbers in the GPT are little-endian. GUIDs: use the byte strings in section 5.
4. Partitions start on a multiple of 2,048 LBAs; on small images 64 is allowed.
5. Names are UTF-16, up to 36 characters; we use the plain ASCII ones.
6. A partition we use lies wholly below LBA 16,777,216. An entry with anything in the higher bytes is skipped.
7. **Attribute bit 2 = can be started.** Whoever makes a partition startable must set it; a partitioning tool may set it in advance for an installer that can't. Swap never has it. Bits 48-63 belong to each type's owner.
8. **Never write to a partition whose type you don't know,** and never drop its entry when saving the table.

## 5. Types
| Type | GUID | As the 16 bytes on the drive | TPT1 |
|---|---|---|---|
| TIGER HyFS | 5DBC5CCC-2D32-48ED-96F4-B9BC000ACB86 | CC5CBC5D322DED4896F4B9BC000ACB86 | $54 |
| TIGER RBF | EFE0CC5C-4E87-4190-A99E-166C2D25A8C0 | 5CCCE0EF874E9041A99E166C2D25A8C0 | $54 |
| OS-9 / NitrOS-9 RBF | 9EAC8B06-9739-44FE-944D-956FD7D64577 | 068BAC9E3997FE44944D956FD7D64577 | $4F |
| RS-DOS disks (630 sectors each) | 8DCB002E-0FA9-4EBC-8023-1E29BED4C331 | 2E00CB8DA90FBC4E80231E29BED4C331 | $52 |
| FLEX | A1F37D24-3986-414D-AADA-CFDE85714F32 | 247DF3A186394D41AADACFDE85714F32 | none |
| FAT-12 / FAT-16 (a PC opens it) | EBD0A0A2-B9E5-4433-87C0-68B6B72699C7 | A2A0D0EBE5B9334487C068B6B72699C7 | $01 / $06 |
| Moto-DOS swap | 6A22863E-D1C0-4BE3-B72B-9C7AF06D1739 | 3E86226AC0D1E34BB72B9C7AF06D1739 | $4D |
| Thistle's own | 02A244A3-B806-4332-94D0-60A8D3FD2A10 | A344A20206B8324394D060A8D3FD2A10 | none |

TIGER's old swap partition ($82) has no GPT type.

**OS-9 / NitrOS-9 volumes may be half-form or packed;** the type doesn't say which. The first LBA does: its second half is logical sector 1, the start of the allocation map, on a packed volume, and zeros on a half-form one. A driver that can't read second halves can look for the root directory instead (TIGER's docs/partitions.md): on a packed volume it is at half its number. **Never write to a volume in the other form.**

## 6. Reading it
1. LBA 1 begins `EFI PART`, or the first copy is gone.
2. The entries are at the LBA in bytes 72-79, 128 bytes long (bytes 84-87); if not, stop.
3. Look at every entry you can see. 16 zeros is an empty one: go on. **A system that reads whole sectors looks at all four in each;** a PC's tool will fill entries 3 and 4 too.
4. Start = bytes 32-39, last LBA = bytes 40-47, included.

- **A partition program** checks both CRC32s and uses the backup if the first copy is bad.
- **A boot loader** may check the header's CRC only. It may use the backup header **only when sector 0 says there is a GPT** (the protective MBR, or TPT1's byte $0D), so that an old copy on a reformatted drive isn't believed.

## 7. Writing it
- Only a partition program or an installer writes a table, and only when the user asks.
- Order: backup entries, backup header, entries, header, then sector 0. If the end of the drive can't be reached, don't write.
- **Sector 0 is written whole.** A 256-byte write would clear the MBR.

## 8. Starting a partition
- **The start-up track** is 4,608 bytes that begin `OS`, loaded at $2600 and entered at $2602.
  - **FAT** (the volume's first sector begins $EB or $E9 and ends $55 $AA): the volume's sectors 1-9, all 512 bytes of each. They must be reserved sectors.
  - **Any other volume:** at the sector in DD.BT (bytes $15-$17 of its first sector), 18 sectors of 256; if there is none, at sector 612; or, on a packed volume, in LBAs start + 306 to start + 314, all 512 bytes of each.
- **Thistle's information block,** from its version 2 on: bytes 39-43 hold the kind of device and the volume's first LBA. A system reads them when byte 39 is not 0, whatever the version.
- **Each system** opens the types it knows, in the table's order.
- **No GPT:** a TPT1 table, or a volume from sector 0, as before.

## 9. Existing drives
Nothing is converted by itself. Conversion needs LBA 1-33 and the last 33 free, so a first partition may have to be moved. A TIGER start-up track holds its volume's first sector, so moving the partition means rewriting it.

## 10. Where each stands (2026-12-27)
| | Reads GPT | Still to do |
|---|---|---|
| Thistle | yes, and starts TIGER and Moto-DOS from it | nothing |
| Moto-DOS | yes; its disk images carry GPT and TPT1 | nothing |
| TIGER | not yet: it finds its partition through TPT1. It refuses a drive with only a GPT (0.8.26), and its Partitions program writes nothing on a shared drive (0.8.28) | reading it; whole-sector access in the IDE and MOOH SD drivers; then Partitions and the installer |

Tested in XRoar only, not on real hardware.
