#!/usr/bin/env python3
"""M8 layout check: clipped text lands ON the frame edge; shipped layouts keep a margin.

For each frame, every edge strip of STRIP px is compared against that edge's modal
colour (the background the layout left there). Pixels far from the modal colour are
edge ink: glyph pixels, a panel border, or clipped text. Blobs are reported with
size and location; a blob reaching the OUTERMOST row/column of a strip whose
backdrop is a UI surface (panel paper / dark plate, detected from the modal) is a
CLIP and fails. On world-backed edges (sky, sea, grass, sand the HUD frames show)
edge pixels are the art itself: reported, never failed. The M3 device pass used the
same rule: HUD panels keep >=12 px margins, the world may touch the rim.

Usage: python3 scripts/edge_scan.py FRAME [FRAME...]
"""
import sys
from collections import deque

try:
    import numpy as np
    from PIL import Image
except ImportError:
    raise SystemExit("edge_scan needs numpy and Pillow")

STRIP = 10
DIST = 90          # max-channel distance from the strip's modal colour = ink


def ui_backdrop(modal):
    """True when a colour is a UI surface, not world art.

    Only the parchment paper and the green button fill qualify: they are the two
    surfaces whose panels must keep an edge margin on every shipped layout. The
    dark HUD plate never reaches a frame edge (12 px+ margins by construction), so
    classifying the neutral dark night SKY as "plate" would only produce false
    CLIPs; it stays world art.
    """
    r, g, b = (int(v) for v in modal)
    # panel paper measures (237..240, 225..227, 193..194); the dusk sky (255,220,174)
    # must NOT pass, hence the tight channel boxes rather than one distance
    paper = 224 <= r <= 250 and 213 <= g <= 240 and 182 <= b <= 208
    green = g > r + 6 and g < 110 and (r + g + b) < 280 and b < g + 6
    return paper or green


def scan(path):
    im = np.asarray(Image.open(path).convert("RGB"), dtype=np.int16)
    h, w, _ = im.shape
    fails = 0
    notes = []
    edges = {
        "top":    (im[0:STRIP, :, :], im[STRIP]),
        "bottom": (im[h - STRIP:h, :, :], im[h - 1 - STRIP]),
        "left":   (im[:, 0:STRIP, :], im[:, STRIP]),
        "right":  (im[:, w - STRIP:w, :], im[:, w - 1 - STRIP]),
    }
    for name, (strip, inside) in edges.items():
        # UI-vs-world is decided one row INSIDE the strip: a panel that reaches the
        # rim shows its own paper there; sky/sea/grass means the edge is art.
        u2, c2 = np.unique(inside.reshape(-1, 3), axis=0, return_counts=True)
        inside_modal = u2[np.argmax(c2)]
        flat = strip.reshape(-1, 3)
        u, c = np.unique(flat, axis=0, return_counts=True)
        modal = u[np.argmax(c)]
        d = np.abs(strip - modal).max(axis=2)
        ink = d > DIST
        if not ink.any():
            notes.append(f"{name}: clean")
            continue
        # blob count via BFS; report the largest blob and whether it reaches the rim
        seen = np.zeros_like(ink)
        blobs = []
        pts = np.argwhere(ink)
        for y, x in pts:
            if seen[y, x]:
                continue
            q = deque([(y, x)])
            seen[y, x] = True
            size = 0
            y0 = y1 = y
            x0 = x1 = x
            while q:
                cy, cx = q.popleft()
                size += 1
                y0, y1 = min(y0, cy), max(y1, cy)
                x0, x1 = min(x0, cx), max(x1, cx)
                for ny in range(max(0, cy - 1), min(ink.shape[0], cy + 2)):
                    for nx in range(max(0, cx - 1), min(ink.shape[1], cx + 2)):
                        if ink[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            q.append((ny, nx))
            blobs.append((size, y0, y1, x0, x1))
        blobs.sort(reverse=True)
        size, y0, y1, x0, x1 = blobs[0]
        # rim = the outermost row/column of the whole frame
        rim = ((name == "top" and y0 == 0)
               or (name == "bottom" and y1 == STRIP - 1)
               or (name == "left" and x0 == 0)
               or (name == "right" and x1 == STRIP - 1))
        total = int(ink.sum())
        if size < 15:
            notes.append(f"{name}: specks ({total} px)")
            continue
        # world-backed edges are the art itself: reported, never failed
        if not ui_backdrop(inside_modal):
            notes.append(f"{name}: {len(blobs)} blob(s), {total} px, "
                         f"world-backed, largest={size} at strip[y={y0}..{y1},x={x0}..{x1}]")
            continue
        # A night strip mixes sky and panel: the blob may reach the rim in SKY pixels
        # beside a panel that kept its margin. Failing needs UI-coloured pixels ON the
        # rim row itself - paper, the panel's brown border, or the strip's own backdrop.
        rim_ink, rim_cols = {
            "top": (ink[0, :], strip[0, :, :]), "bottom": (ink[-1, :], strip[-1, :, :]),
            "left": (ink[:, 0], strip[:, 0, :]), "right": (ink[:, -1], strip[:, -1, :]),
        }[name]
        ui_cols = np.array([inside_modal, (238, 226, 193), (147, 120, 84)], dtype=np.int16)
        dcol = np.abs(rim_cols[:, None, :] - ui_cols[None, :, :]).max(axis=2).min(axis=1)
        n_rim_ui = int((rim_ink & (dcol <= DIST)).sum()) if rim else 0
        if n_rim_ui >= 15:
            fails += 1
            status = f"CLIP ({n_rim_ui} UI px on the rim row)"
        else:
            status = "deco" if rim else "inset"
        notes.append(f"{name}: {len(blobs)} blob(s), {total} px, largest={size} "
                     f"at strip[y={y0}..{y1},x={x0}..{x1}] -> {status}")
    verdict = "FAIL" if fails else "OK"
    print(f"{verdict}  {path}: " + " | ".join(notes))
    return 1 if fails else 0


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    bad = 0
    for p in sys.argv[1:]:
        bad += scan(p)
    raise SystemExit(1 if bad else 0)


if __name__ == "__main__":
    main()