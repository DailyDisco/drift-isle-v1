# Phase 4 item 3 - parchment atlas and journal on paper (desktop)

Every shot here is a **desktop** capture (`run_desktop.sh` SNAPSHOT, 1280x720,
lane `gatecheck --fresh --hour 12.0`), the same comparison surface as the item 2
board. Device pricing of the bake is not needed: the map is baked once at boot and
never touched per frame - the `--mapclassic` arm exists so `prim_ab.sh` can price it
on the tablet if that is ever doubted.

## Files

| file | how captured | shows |
| --- | --- | --- |
| `atlas.png` | `--revealall --mapopen` | the shipped chart: parchment panel with paper border + ink rule under the header, 3 m ink contours, heavier coastline stroke, red discovery stamp (the revealall cairn), round red player marker with white keyline |
| `classic.png` | `--revealall --mapopen --mapclassic` | the old relief bake for comparison (self-verified by `AB mapclassic=1` in the run log) |
| `journal.png` | `--journal` | Field Journal on paper: parchment page, paper border, ink rule, dark-brown headings |
| `plain.png` | plain boot | fresh-run HUD with the minimap at opaque parchment fog |
| `reveal.png` | `--revealall` | minimap after full reveal: terrain colors + contours visible (was a dark void; see the bug below) |

## Text contrast on paper (WCAG computed from the exact style colors)

| text | color | ratio | note |
| --- | --- | --- | --- |
| heading | (0.25, 0.18, 0.10) | 10.2:1 | |
| entry body | (0.35, 0.30, 0.24) | 6.5:1 | |
| undiscovered region name | (0.40, 0.36, 0.30) | 5.2:1 | was (0.50, 0.46, 0.38) = 3.5:1, under the item 2 floor, darkened |
| region header | (0.55, 0.35, 0.15) | 4.6:1 | |

## Bugs this item caught (both real, both fixed here)

1. **The minimap never drew the base map.** `set_base_map()` parented the preview base
   `TextureRect` *then* applied `PRESET_FULL_RECT`; measured `UIBASE rect=S:(0,0)` in the
   run log - the rect existed but was zero-size, so the minimap showed only the fog layer.
   Invisible in normal play (opaque parchment fog covers the base anyway); it showed as a
   dark void once fog was explored away. Fix: configure-then-parent (the order
   `_preview_tex` already used). Proven by `reveal.png`.
2. **Journal entries painted under the CLOSE button.** `ScrollContainer` does not clip by
   default; the last entry was half-covered. Fix: `clip_contents = true`. Proven in
   `journal.png` (list ends cleanly above the button).

## Dev switches added

- `--mapclassic` (world.gd, `AB mapclassic=` line, `prim_ab.sh` arm): restores the old
  relief bake (0.22 paper blend, no ink) to price the parchment/ink look.
- `--revealall` / `--mapopen` / `--journal` (world.gd, `DEBUG` prints): view hooks used to
  capture these shots; the first pass of `--revealall` revealed a 5 m puddle because the
  radius is in metres, not map pixels - fixed to `Island.SIZE * 1.5` and it cleared
  147427/147456 fog px (printed `DEBUG revealall=1 fog_clear=`).