# The keepsake shelf sheet had no bound: title and CLOSE fell off the tablet

Found while shooting the store's shelf screenshot (M15 asset work, M14 code scope).
`_paint_shelf` built its rows straight into the panel's VBox with no scroll and no height
cap. A save with ten keepsakes and ten letters made the panel taller than the screen, so
the sheet's title was clipped at the top and its CLOSE button sat below the bottom edge.
The player could not close the sheet without a back gesture.

## Measure before the fix (device TABLET_SERIAL, build 1.0/100 without the patch)

Command: `--warmthspot shelf --lane store-6-shelf --hour 12.0 --skip-title`, then tap the
shelf prompt; the harness prints `SHELFPOINT` from the built controls.

```
SHELFPOINT read_res_maren=1472,3916 ... close=1472,5710
```

The tablet is 2944x1840, so every coordinate from y=1840 down is off-screen; CLOSE at
y=5710 is far below the bottom edge.

## Fix

`game/scripts/ui_layer.gd`, `_paint_shelf`: the rows go into a `ScrollContainer`
(vertical only, `clip_contents`, minimum height 62% of the viewport) and CLOSE stays in
the panel below it. The title is painted outside the scroll, so it is always readable.

## Measure after the fix (same command and save)

```
SHELFPOINT read_res_maren=1462,4036 ... close=1472,1593
SHELF panel closed
```

CLOSE is on screen at y=1593, a thumb tap on it closes the sheet (log line above), and a
vertical swipe inside the sheet scrolls the rows (frame in `build/store/tablet/6-shelf.png`
and the scrolled capture taken in the same run). `./scripts/validate.sh` passes
(`BOOT OK`, `VALIDATE OK`) both before and after the patch.
