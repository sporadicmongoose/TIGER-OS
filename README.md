# TIGER-OS 
(TRS-80 Interactive Graphical Environment and Research Operating System) 

A research operating system inspired by GEOS for the Tandy Color Computer 2, with further support for the Color
Computer 3 and the Dragon 64 incoming. API-compatible with GEOS, written anew for the 6809.

**TIGER needs a hard drive or an SD card to operate.** Floppies are for starting the machine, installing and recovery.

- Source: `TIGER/` (Kernal, drivers, libraries, deskTop, applications, tools). Build with
  lwasm 4.25 and `make` in `TIGER/` (release disks: `make release`).
- Changes: `TIGER/docs/changelog-0.6-on.md`. Plans: `TIGER/docs/TODO.md`.
- The manual: `MANUALS/` (PDF, ODT and Markdown).
- How to contribute: `TIGER/docs/CONTRIBUTING.md`.
- Early history (October 2026): `archive/`.

## Writing programs for TIGER

Any license is fine for your own program: a program that uses TIGER only
through its documented interfaces (the Kernal jump tables, system calls and
`include/`) may be under any terms, closed source included, and may be built
with TIGER's libraries, headers, macros and start-up code. Contributions to
TIGER itself are accepted under the license of the file they change ("or
later" versions included). See `LICENSE`.
