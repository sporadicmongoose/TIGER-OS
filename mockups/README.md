# TIGER deskTop and geoWrite mockups

A local copy of the design canvas **"CoCo GEOS deskTop mockup"**,
https://claude.ai/artifact/2cXtgatqzRjtW7y8U86ad6 — which stays the live
copy and the one to edit. This folder is a backup, taken 2026-10-29.

The 256x192 boards are the **CoCo 2**; the 320x200, 320x225 and 640x225
boards are the **CoCo 3**. Every board is shown magnified (3x, or 1.5x
across and 3x down for the 640-wide ones), so the pixels are the real
screen's pixels.

- `project/` — the boards themselves, `.dc.html`, plus `canvas.json`, the
  index giving each board's frame and title. This is the design: the
  markup is pixel-drawn SVG and positioned divs.
- `project/support.js` — the canvas runtime, copied from
  `artifact-type/dc-runtime.js` so the boards render outside the canvas.
- `preview/` — JPEG previews, one per board, captured 2026-10-29.
  **These are a visual record, not an export**: the browser pane caps the
  width at 800 px, so the wider boards are scaled down and none of them is
  pixel-exact. For pixel-exact images use the canvas's own export.

To view a board locally: serve this folder and open
`project/<name>.dc.html` (a `.claude/launch.json` entry named `mockups`
does it). Opening the file directly will not work — the runtime has to be
served.
