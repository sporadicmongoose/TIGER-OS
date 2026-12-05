# Note for the applications chat: 64 pages on a MOOH (from the system chat)

2026-11-22, TIGER 0.691. On a MOOH or CoCo 3 a program now gets **64 pages** ($4000-$7FFF, 16K),
was 61: the hard drive's driver moved out of the pool (to $1D00, below the paging window).
A stock 64K is unchanged (85 pages). So for TigerWRITE, TigerBASIC and Zork's resident cores:
up to 64 pages on a MOOH, with the VM Manager in its own block and the sliding text beside them
at no pool cost. Tested with a 63-page program running VMLoadVLIR, far calls and the sliding
text from the hard drive.
