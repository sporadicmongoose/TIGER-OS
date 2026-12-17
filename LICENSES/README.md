# Licenses

This folder holds the full text of every license used in the TIGER source
tree, named by its SPDX identifier. `LICENSE` in the top folder gives the
overview, and each source file names its own license on its first lines.

## Which license is used where

| Text in this folder | Used by |
| --- | --- |
| `GPL-2.0-or-later.txt` | The Kernal, managers, drivers, system programs and tools (with the program exception) |
| `LicenseRef-TIGER-program-exception.txt` | The GPL exception that lets any program running on TIGER use any license |
| `LGPL-2.1-or-later.txt` | The UI Library, Toolkit, headers, start-up code, macros and jump-table stubs (with the static-linking exception) |
| `LicenseRef-TIGER-static-linking-exception.txt` | The LGPL exception that lets you link TIGER's libraries into a program under any license |
| `CC-BY-SA-4.0.txt` | Manuals, help files, release notes and design documents; also the Tandy 1000 font in `TIGER/fonts/tandy1k/` |
| `CC0-1.0.txt` | Sample code in the programmer's reference |
| `OFL-1.1.txt` | The SIL Open Font License fonts in `TIGER/fonts/ofl/` and the document fonts made from them |
| `GPL-3.0-or-later.txt` | Test tools that come from XRoar and VCC: `TIGER/tools/xroar-patches/` and `TIGER/tools/vccfdc.py` |
| `LicenseRef-Cronyx.txt` | The Cronyx Cyrillic fonts in `TIGER/fonts/cronyx/` |
| `LicenseRef-Public-Domain.txt` | oneko's cat in `TIGER/art/oneko/` |

Your own program that runs on TIGER may use any license you like, closed
source included.
