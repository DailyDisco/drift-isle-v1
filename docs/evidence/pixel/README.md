# Pixel 9a, first run

Device: Pixel 9a (`tegu`), Android 17, SDK 37, 1080x2424 at 420 dpi, reached over Tailscale as
`PHONE_IP:45881`. Build: `33f575cc…`, the same APK installed on the tablet, version 0.2.1
(code 3). Lane `pixel`, fresh save.

## What works

- Boots to `WORLD READY` and renders the full island. `SCALING fsr 0.70` is applied, so the
  mobile path is the same one the tablet uses.
- `PERF fps=60 draw=193 prim=120496 vram=110.9` at spawn, steady across samples. Frames are
  cheaper here than on the tablet (110k prims, 110.9 MB VRAM) because the viewport is smaller.
- Pause menu: all five rows render, are legible and are reachable by touch; the thumb cluster and
  the corner HUD hide behind the panel correctly.
- Thumb cluster fits the 2424 px width. My first read of a compressed screenshot suggested the
  rightmost disc was clipped; a 360 px crop of the live screen shows the pause and jump discs
  fully inside the frame, so the cluster is fine on this device. Recorded here so the wrong
  reading is not repeated.

## What is wrong

- **The caption overlaps the clock plate.** At phone width the onboarding line runs from under
  the clock plate to the right edge, so the first third of the sentence is behind the plate and
  the rest is pale text over pale sky. On the tablet the line starts clear of the plate. The spec
  already requires the caption to be constrained to its text and its contrast to clear 4.5:1; on
  a phone it also has to clear the clock's bounds.
- The caption's contrast over sky matches the measured cream-on-parchment problem (1.12:1
  between cream text and parchment); over pale sky it is no better.

## Not a defect

- The game paused on its own between two captures. Godot pauses on focus loss, and taking a
  screenshot or opening a panel is exactly that. It is the same behaviour the tablet shows, not a
  phone regression.

## Evidence

- `pixel-gameplay.png`: spawn, HUD, onboarding caption.
- `pixel-hud-clean.png`: the pause panel, with the cluster hidden behind it.
- `pixel-right-edge.png`: the 360 px crop that disproved the clipping claim.
