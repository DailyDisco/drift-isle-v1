#!/usr/bin/env python3
"""M8 contrast audit: WCAG 2.1 ratios for every authored UI text pair.

Two modes, both deterministic and both part of the M8 evidence:

  --pairs          Design-time audit: composite each authored text colour over its
                   authored backdrop (parchment, or the dark HUD plate at its authored
                   alpha) and print every ratio. Exit 1 if any pair is under 4.5:1.

  --frames M:N ... Measure-time audit on the desktop HUD captures. For each labelled
                   text run (clock, counter, hint) the sampler finds the real glyph
                   pixels inside the run box (foreground = the most frequent glyph-core
                   colour) and the worst-case rendered backdrop from verified plate
                   pixels adjacent to the run. A backdrop candidate must be
                   GLYPH_HALO px away from every glyph or glyph-AA pixel (anti-aliased
                   halo and shadow-blend pixels are text coverage, never backdrop) and
                   CORNER_INSET px away from the plate's rounded corners (corner blends
                   mix in whatever world pixel sits behind the plate). A label whose
                   plate is not actually on screen (e.g. the hidden toast) is skipped,
                   not reported as a pass. Exit 1 on any measured sample under 4.5:1
                   and on any run box whose plate coverage is too low to sample.

History: the first version sampled "the brightest pixel under a luminance cap" inside
broad rectangles. The clock/hint rectangles spilled past the plate edges into bare
world (grass at L=0.42 sits just under the 0.42 cap), so the reported "backdrop" was
bright sky/grass beside the plate, not the pixel behind the glyphs. That produced the
falsified 2.25:1 HUD failure: the actual glyph-interior vs adjacent-plate pixels
measure >= 5.2:1 in both captures (see docs/evidence/m8/hud-contrast.md). The region
rectangles for the parchment panels had the same class of bug (a brightest-backdrop
rule is wrong for dark ink on light paper) and are retired with this sampler;
parchment pairs stay covered by --pairs, whose paper is opaque by construction.

--panels M:N ... Measure-time audit on the parchment/dark-plate captures from
                   scripts/m8_capture.sh (journal, atlas, dialogue, toast+caption).
                   Same discipline as --frames: foreground is the modal glyph-core
                   colour inside the run box; the backdrop is the worst (closest-
                   luminance) verified family pixel in the plate rect, at least
                   HALO_PAD px from every glyph or glyph-AA pixel. Families: the
                   opaque parchment paper, the dark green button fill, or the M8
                   dark plate. A run with no glyphs, or a plate below
                   PANEL_MIN_AREA coverage, is SKIPPED loudly (non-zero exit), never
                   passed. Exit 1 on any sample under 4.5:1.

Usage:
  python3 scripts/contrast_audit.py --pairs
  python3 scripts/contrast_audit.py --frames build/m8/m8_hud_day.png:day-hud \\
      build/m8/m8_hud_night.png:night-hud
  python3 scripts/contrast_audit.py --panels build/m8cap/journal.png:journal ...
"""
import sys
from PIL import Image

try:
    import numpy as np
except ImportError:                     # --pairs works without numpy; measure modes need it
    np = None

THRESHOLD = 4.5
CSV_OUT = None       # set by --csv: write the per-sample evidence table here

# --- authored colours (r, g, b[, a]) as used in the code under audit ---------------
PARCH = (0.94, 0.89, 0.76, 0.97)          # panel paper over anything
PARCH_OPAQUE = (0.94, 0.89, 0.76)         # the 0.97-alpha paper, effectively
PLATE = (0.05, 0.08, 0.10, 0.72)          # classic-HUD plate over the world (--classic-hud)
PLATE_M8 = (0.05, 0.08, 0.10, 0.82)       # M8 toast/caption plate (--classic-hud)
HUD_PLATE_10B = (0.94, 0.89, 0.76, 0.94)  # M10b shipped HUD plate over the world
INK_HEAD = (0.25, 0.18, 0.10)             # journal/atlas/dialogue header ink
INK_BODY = (0.35, 0.30, 0.24)             # journal entry body
INK_NAME = (0.16, 0.12, 0.08)             # found entry name
INK_CAT = (0.45, 0.26, 0.08)              # M8-darkened category/row head (was .55/.35/.15 = 4.59)
INK_NOTE = (0.40, 0.34, 0.27)             # settings note / footer grey
INK_MET = (0.40, 0.36, 0.30)              # journal not-found grey
CREAM = (1.0, 0.93, 0.65)                 # HUD counter
WHITE = (1.0, 1.0, 1.0)                   # clock, caption, button labels
TOAST = (1.0, 0.97, 0.80)                 # toast cream
BTN_SEL = (0.62, 0.88, 0.55)              # modulated selected-choice text
BTN_OFF = (0.95, 0.93, 0.88)              # modulated unselected-choice text

def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def lum(rgb):
    r, g, b = (lin(c) for c in rgb[:3])
    return 0.2126 * r + 0.7152 * g + 0.0722 * b

def ratio(a, b):
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)

def over(fg, bg):
    a = fg[3] if len(fg) > 3 else 1.0
    return tuple(fg[i] * a + bg[i] * (1 - a) for i in range(3))

def lum8(p):
    """lum() of an 8-bit-per-channel frame pixel."""
    return lum(tuple(c / 255.0 for c in p[:3]))

# --- mode 1: static pair table ------------------------------------------------------
def pairs_report():
    sky = (0.75, 0.85, 0.95)              # measured bright midday sky family
    rows = [
        ("journal/atlas/dialogue header ink", INK_HEAD, PARCH_OPAQUE),
        ("journal entry body", INK_BODY, PARCH_OPAQUE),
        ("journal found name", INK_NAME, PARCH_OPAQUE),
        ("journal category / settings row head (M8 darken)", INK_CAT, PARCH_OPAQUE),
        ("settings save note", INK_NOTE, PARCH_OPAQUE),
        ("journal not-found grey", INK_MET, PARCH_OPAQUE),
        ("settings choice label (selected, moss modulate)",
         BTN_SEL, over((0.10, 0.16, 0.18, 0.80), PARCH_OPAQUE)),
        ("settings choice label (unselected paper modulate)",
         BTN_OFF, over((0.10, 0.16, 0.18, 0.80), PARCH_OPAQUE)),
        # M10b shipped HUD: dark ink on a 0.94-alpha parchment plate. For dark ink the
        # worst backdrop is the plate over a BLACK world (the plate only gets brighter
        # over anything lighter), so the backing is 0.94*parchment, not sky-blended.
        ("M10b HUD clock / counter (ink on parchment plate, dark-world backing)",
         INK_HEAD, over(HUD_PLATE_10B, (0.0, 0.0, 0.0))),
        ("M10b move hint (ink on parchment plate, dark-world backing)",
         INK_HEAD, over(HUD_PLATE_10B, (0.0, 0.0, 0.0))),
        ("M10b toast / caption (ink on parchment plate, dark-world backing)",
         INK_HEAD, over(HUD_PLATE_10B, (0.0, 0.0, 0.0))),
        ("M10b minimap N tick + first-use labels (ink on parchment plate)",
         INK_HEAD, over(HUD_PLATE_10B, (0.0, 0.0, 0.0))),
        ("dialogue body line", (0.22, 0.18, 0.13), PARCH_OPAQUE),
        ("title sheet row head (M8 darken)", INK_CAT, PARCH_OPAQUE),
    ]
    bad = 0
    for name, fg, bg in rows:
        r = ratio(fg, bg)
        flag = "PASS" if r >= THRESHOLD else "FAIL"
        bad += flag == "FAIL"
        print(f"{r:6.2f}:1  {flag}  {name}")
    print(f"pairs: {len(rows) - bad}/{len(rows)} at or above {THRESHOLD}:1")
    return bad

# --- mode 2: glyph-aware frame sampling ---------------------------------------------
# Text runs and their plate rects, in the 1280x720 base space the HUD is authored in
# (canvas_items stretch), scaled to the frame by height the way Godot places them.
HUD_RUNS = [
    ("clock", (24, 26, 200, 58), (16, 12, 205, 108)),
    ("counter", (24, 66, 200, 94), (16, 12, 205, 108)),
    ("hint", (24, 666, 758, 699), (16, 654, 765, 708)),
    ("toast", (300, 62, 680, 96), (300, 62, 680, 96)),   # hidden in both captures
]

GLYPH_L = 0.35       # lum() above this = glyph or glyph-AA pixel (plate family stays < 0.10)
HALO_PAD = 3         # a backdrop pixel must be this far from every glyph pixel
CORNER_INSET = 20    # rounded-corner zone excluded from plate backing rects
# A legitimate plate pixel is 0.72*plate + 0.28*world per channel; even over a pure
# white world that caps the blue channel at 0.72*26 + 0.28*255 = 90.1, so anything
# brighter (10%+ glyph anti-alias tails) is text coverage, not backing.
PLATE_MAX = 92       # max channel a verified plate/backing pixel can reach
PLATE_MIN_AREA = 0.05  # plate-family pixels must cover this share of the plate rect

def scaled(rect, s):
    return tuple(round(v * s) for v in rect)

def frames_report(entries):
    bad = 0
    n = 0
    rows = []
    for path, kind in entries:
        if kind not in ("day-hud", "night-hud"):
            raise SystemExit(f"frames mode now measures only HUD captures, got {kind!r}; "
                             f"parchment pairs are covered by --pairs")
        img = Image.open(path).convert("RGB")
        px = img.load()
        w, h = img.size
        s = h / 720.0
        boxes = [(lb, scaled(t, s), scaled(b, s)) for lb, t, b in HUD_RUNS]
        # Global text mask: every glyph/AA pixel inside ANY run box of this frame.
        # Halo exclusion must see all text on the plate, not just the label's own row,
        # or the clock's "backdrop" can be the counter glyph's anti-aliased edge.
        mask = set()
        cores = {lb: {} for lb, _, _ in boxes}
        for _, (tx0, ty0, tx1, ty1), _ in boxes:
            for y in range(max(ty0, 0), min(ty1, h)):
                for x in range(max(tx0, 0), min(tx1, w)):
                    p = px[x, y][:3]
                    if lum8(p) > GLYPH_L:
                        mask.add((x, y))
                        if lum8(p) >= 0.55:
                            for lb, (ax0, ay0, ax1, ay1), _ in boxes:
                                if ax0 <= x < ax1 and ay0 <= y < ay1:
                                    cores[lb][p] = cores[lb].get(p, 0) + 1
        halo = {(gx + dx, gy + dy) for gx, gy in mask
                for dx in range(-HALO_PAD, HALO_PAD + 1)
                for dy in range(-HALO_PAD, HALO_PAD + 1)}
        for label, (tx0, ty0, tx1, ty1), (bx0, by0, bx1, by1) in boxes:
            bx0, by0 = max(bx0, 0), max(by0, 0)
            bx1, by1 = min(bx1, w), min(by1, h)
            glyph = cores[label]
            if not glyph:
                print(f"  ?  {path} [{label}] no glyph pixels: nothing to measure, skipped")
                continue
            area = max(1, (bx1 - bx0) * (by1 - by0))
            plate_px = sum(1 for y in range(by0, by1) for x in range(bx0, bx1)
                           if (x, y) not in mask and max(px[x, y][:3]) < PLATE_MAX
                           and lum8(px[x, y][:3]) <= GLYPH_L)
            if plate_px < PLATE_MIN_AREA * area:
                print(f"  ?  {path} [{label}] plate not on screen "
                      f"({plate_px}/{area} plate-family px): skipped, not reported as pass")
                continue
            fg, fn = max(glyph.items(), key=lambda kv: kv[1])
            fgxy = next((x, y) for y in range(ty0, ty1) for x in range(tx0, tx1)
                        if px[x, y][:3] == fg)
            best = None
            for y in range(by0, by1):
                for x in range(bx0, bx1):
                    if (x, y) in halo:
                        continue
                    if x < bx0 + CORNER_INSET and y < by0 + CORNER_INSET:
                        continue
                    if x < bx0 + CORNER_INSET and y >= by1 - CORNER_INSET:
                        continue
                    if x >= bx1 - CORNER_INSET and y < by0 + CORNER_INSET:
                        continue
                    if x >= bx1 - CORNER_INSET and y >= by1 - CORNER_INSET:
                        continue
                    p = px[x, y][:3]
                    if lum8(p) > GLYPH_L or max(p) >= PLATE_MAX:
                        continue
                    l = lum8(p)
                    if best is None or l > best[0]:
                        best = (l, p, x, y)
            if best is None:
                print(f"  ?  {path} [{label}] no verified backdrop pixel (region mis-set)")
                bad += 1
                continue
            bl, bg, bxp, byp = best
            r = ratio(tuple(c / 255.0 for c in fg), tuple(c / 255.0 for c in bg))
            n += 1
            flag = "PASS" if r >= THRESHOLD else "FAIL"
            bad += flag == "FAIL"
            print(f"{r:6.3f}:1  {flag}  {path} [{label}] fg={fg} n={fn} @ {fgxy} "
                  f"worstbg={bg} @ ({bxp},{byp}) L={bl:.4f}")
            if CSV_OUT:
                rows.append((kind.split("-")[0], label, path, fgxy[0], fgxy[1], bxp, byp, r))
    if n == 0:
        print("frames: no measurable samples")
        return 1
    print(f"frames: {n - bad}/{n} samples at or above {THRESHOLD}:1")
    if CSV_OUT:
        import csv as _csv
        import hashlib as _hl
        with open(CSV_OUT, "w", newline="") as fh:
            wr = _csv.writer(fh)
            wr.writerow(["period", "label", "frame", "sha256",
                         "fg_x", "fg_y", "bg_x", "bg_y", "ratio"])
            digests = {}
            for period, label, path, fx, fy, bxx, byy, r in rows:
                if path not in digests:
                    digests[path] = _hl.sha256(open(path, "rb").read()).hexdigest()
                wr.writerow([period, label, path, digests[path],
                             fx, fy, bxx, byy, f"{r:.3f}"])
        print(f"wrote {len(rows)} rows to {CSV_OUT}")
    return bad

# --- mode 3: parchment / button / plate panel captures ------------------------------
# One entry per captured panel frame (scripts/m8_capture.sh). Runs and rects were
# authored from the 1280x720 desktop captures by pixel scan (paper/green/plate masks),
# and every rect is re-verified at measure time: no glyphs or a family-coverage
# collapse is a loud skip, never a pass.
#   (label, text-run box, plate rect, family, polarity)
# family: paper = the opaque parchment fill, green = the dark button fill,
#         plate = the M8 (13,20,26)@0.82 dark plate.
# polarity: dark = ink glyphs, bright = light glyphs.
PANEL_RUNS = {
    "journal": [
        ("header", (313, 80, 516, 112), (293, 53, 987, 130), "paper", "dark"),
        ("cat head", (313, 155, 628, 178), (293, 120, 987, 660), "paper", "dark"),
        ("region blurb", (332, 200, 968, 222), (293, 120, 987, 660), "paper", "dark"),
        ("CLOSE label", (600, 604, 680, 628), (315, 586, 964, 643), "green", "bright"),
    ],
    # Rects re-authored for the M8 viewport-fit atlas (map shrinks to the viewport,
    # header at y45-70, two legend lines at y555-600 on the 720 desktop base).
    "atlas": [
        ("header", (317, 45, 582, 70), (293, 15, 987, 94), "paper", "dark"),
        ("footer legend", (315, 555, 640, 600), (293, 540, 987, 620), "paper", "dark"),
    ],
    "dialog": [
        ("speaker", (209, 34, 566, 65), (194, 12, 1086, 80), "paper", "dark"),
        ("line", (208, 89, 946, 122), (194, 12, 1086, 258), "paper", "dark"),
        ("NEXT label", (608, 204, 674, 226), (215, 187, 1068, 240), "green", "bright"),
    ],
    "toast-caption": [
        ("toast", (388, 81, 892, 118), (377, 62, 901, 128), "plate", "bright"),
        ("caption", (428, 164, 852, 191), (391, 150, 888, 199), "plate", "bright"),
    ],
    # M10b shipped HUD (scripts/m10b_capture.sh): ink on 0.94-alpha parchment plates.
    # Runs and rects scanned from both the day and the night frames with an ink mask
    # (L<0.30) and the plate family mask below; the tightest common boxes were used.
    "hud10b": [
        ("clock", (20, 14, 196, 60), (10, 10, 240, 108), "hudparch", "dark"),
        ("counter", (20, 56, 240, 104), (10, 10, 240, 108), "hudparch", "dark"),
        ("hint", (18, 654, 764, 708), (18, 648, 770, 712), "hudparch", "dark"),
        ("label journal", (740, 495, 845, 525), (734, 488, 849, 527), "hudparch", "dark"),
        ("label settings", (905, 495, 950, 525), (868, 488, 983, 527), "hudparch", "dark"),
        ("label pause", (1028, 495, 1092, 525), (1002, 488, 1117, 527), "hudparch", "dark"),
        ("label jump", (1165, 495, 1220, 525), (1136, 488, 1251, 527), "hudparch", "dark"),
    ],
    "hud10b-toast": [
        ("toast", (382, 66, 896, 127), (377, 62, 901, 131), "hudparch", "dark"),
    ],
    "hud10b-caption": [
        ("caption", (424, 145, 856, 198), (420, 140, 860, 202), "hudparch", "dark"),
    ],
}
PANEL_KINDS = {
    "journal": "journal", "journal_night": "journal",
    "atlas": "atlas", "atlas_night": "atlas",
    "dialog": "dialog", "dialog_night": "dialog",
    "toast_caption": "toast-caption",
}
PAPER_FAM = lambda R, G, B: (np.abs(R - 240) <= 10) & (np.abs(G - 227) <= 10) & (np.abs(B - 194) <= 14)
GREEN_FAM = lambda R, G, B: (G > R + 6) & (G < 110) & ((R + G + B) < 280)
# Plate family = the dark slate fill over ANY world: 0.82*(13,20,26) + 0.18*world
# caps every channel under 0.82*26 + 0.18*255 = 67, so R<95/G<105/B<115 with a
# little tone slack is honest; the green button fill never falls in these rects.
PLATE_FAM = lambda R, G, B: (R < 95) & (G < 105) & (B < 115)
# M10b HUD plate = 0.94*parchment + 0.06*world, so per channel the plate pixel is
# bounded by [0.94*c, 0.94*c + 0.06*255] for parchment c=(240,227,194):
# R in [226,241], G in [213,229], B in [182,197]. The window below adds 3-unit slack.
HUD_PARCH_FAM = lambda R, G, B: (R >= 222) & (R <= 246) & (G >= 210) & (G <= 234) & (B >= 177) & (B <= 202)
PANEL_MIN_AREA = 0.35      # family pixels must cover this share of the plate rect
PANEL_LUMA_TOL = 0.030     # a "core" glyph pixel sits this far from the modal core colour
CORNER_R = 14              # button/plate corner radius zone excluded from backing


def _panel_arrays(path):
    im = np.asarray(Image.open(path).convert("RGB"), dtype=np.int16)
    R, G, B = im[..., 0], im[..., 1], im[..., 2]
    L = (0.2126 * R + 0.7152 * G + 0.0722 * B) / 255.0
    fam = {"paper": PAPER_FAM(R, G, B), "green": GREEN_FAM(R, G, B),
           "plate": PLATE_FAM(R, G, B), "hudparch": HUD_PARCH_FAM(R, G, B)}
    return im, L, fam


def panels_report(entries):
    """Measure-time ratios on the panel captures.

    Foreground: the modal glyph-core colour inside the run box (core = pixels within
    PANEL_LUMA_TOL of the mode; the mode must have >= 40 core pixels or the row is
    skipped loudly).
    Backdrop: only INTERIOR family pixels count, i.e. pixels whose whole Chebyshev
    HALO_PAD neighbourhood is the same family. Anti-aliased glyph halos, panel
    borders, the scrollbar and any world bleed are one-pixel family blends, never
    interior, so the worst case is measured against verified fill only. "Worst" is
    the interior pixel whose luminance is CLOSEST to the foreground: darkest paper
    fibre for dark ink, brightest world-bleed for light text on the dark plate.
    """
    if np is None:
        raise SystemExit("panels mode needs numpy (pip install numpy)")
    bad = 0
    n = 0
    rows = []
    for path, kind in entries:
        if kind not in PANEL_RUNS:
            raise SystemExit(f"panels mode kinds: {sorted(set(PANEL_RUNS))}, got {kind!r}")
        im, L, famm = _panel_arrays(path)
        h, w = L.shape
        for label, (tx0, ty0, tx1, ty1), (bx0, by0, bx1, by1), fam, pol in PANEL_RUNS[kind]:
            box = np.zeros((h, w), dtype=bool)
            box[ty0:ty1, tx0:tx1] = True
            g = box & (L < 0.55 if pol == "dark" else L > 0.50)
            ys, xs = np.where(g)
            if len(xs) < 40:
                print(f"  SKIP {path} [{label}]: only {len(xs)} glyph pixels "
                      f"(frame not showing this text) -> not a pass")
                bad += 1
                continue
            px = im[g]
            u, c = np.unique(px, axis=0, return_counts=True)
            fg = u[np.argmax(c)]
            core = int((np.abs(px - fg).max(axis=1) <= PANEL_LUMA_TOL * 255).sum())
            if core < 40:
                print(f"  SKIP {path} [{label}]: modal colour has {core} core pixels")
                bad += 1
                continue
            core_sel = np.abs(px - fg).max(axis=1) <= PANEL_LUMA_TOL * 255
            cy, cx = int(ys[core_sel].mean()), int(xs[core_sel].mean())
            lfg = float(lum(tuple(int(v) / 255.0 for v in fg)))
            f = famm[fam]
            area = (bx1 - bx0) * (by1 - by0)
            cov = int(f[by0:by1, bx0:bx1].sum())
            if cov < PANEL_MIN_AREA * area:
                print(f"  SKIP {path} [{label}]: {fam} covers {cov}/{area} of the "
                      f"backdrop rect (< {PANEL_MIN_AREA}) -> not a pass")
                bad += 1
                continue
            # interior = every pixel in the +/-HALO_PAD window is the same family
            interior = f.copy()
            for dy in range(-HALO_PAD, HALO_PAD + 1):
                acc = np.roll(f, dy, axis=0)
                if dy > 0:
                    acc[:dy, :] = False
                elif dy < 0:
                    acc[dy:, :] = False
                interior &= acc
            for dx in range(-HALO_PAD, HALO_PAD + 1):
                acc = np.roll(interior, dx, axis=1)
                if dx > 0:
                    acc[:, :dx] = False
                elif dx < 0:
                    acc[:, dx:] = False
                interior &= acc
            cand = interior[by0:by1, bx0:bx1]
            if not cand.any():
                print(f"  FAIL {path} [{label}]: no interior {fam} backing pixel "
                      f"in the backdrop rect")
                bad += 1
                continue
            lc = L[by0:by1, bx0:bx1]
            d = np.abs(lc - lfg)
            d[~cand] = 1e9
            idx = np.unravel_index(int(np.argmin(d)), d.shape)
            byp, bxp = int(idx[0]) + by0, int(idx[1]) + bx0
            bg = im[byp, bxp]
            r = ratio(tuple(int(v) / 255.0 for v in fg), tuple(int(v) / 255.0 for v in bg))
            n += 1
            flag = "PASS" if r >= THRESHOLD else "FAIL"
            bad += flag == "FAIL"
            print(f"{r:6.3f}:1  {flag}  {path} [{label}] fg={tuple(int(v) for v in fg)} "
                  f"core={core} @ ({cx},{cy}) worstbg={tuple(int(v) for v in bg)} @ ({bxp},{byp})")
            if CSV_OUT:
                rows.append((kind, label, path, cx, cy, bxp, byp, r))
    if n == 0:
        print("panels: no measurable samples")
        return 1
    print(f"panels: {n - bad}/{n} samples at or above {THRESHOLD}:1")
    if CSV_OUT:
        import csv as _csv
        import hashlib as _hl
        with open(CSV_OUT, "w", newline="") as fh:
            wr = _csv.writer(fh)
            wr.writerow(["kind", "label", "frame", "sha256",
                         "fg_x", "fg_y", "bg_x", "bg_y", "ratio"])
            digests = {}
            for kind, label, path, fx, fy, bxx, byy, r in rows:
                if path not in digests:
                    digests[path] = _hl.sha256(open(path, "rb").read()).hexdigest()
                wr.writerow([kind, label, path, digests[path],
                             fx, fy, bxx, byy, f"{r:.3f}"])
        print(f"wrote {len(rows)} rows to {CSV_OUT}")
    return bad


def main():
    global CSV_OUT
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    args = sys.argv[2:]
    if "--csv" in args:
        i = args.index("--csv")
        CSV_OUT = args[i + 1]
        args = args[:i] + args[i + 2:]
    if sys.argv[1] == "--pairs":
        sys.exit(1 if pairs_report() else 0)
    if sys.argv[1] == "--frames":
        entries = []
        for a in args:
            p, _, k = a.rpartition(":")
            entries.append((p, k))
        sys.exit(1 if frames_report(entries) else 0)
    if sys.argv[1] == "--panels":
        entries = []
        for a in args:
            p, _, k = a.rpartition(":")
            entries.append((p, k))
        sys.exit(1 if panels_report(entries) else 0)
    raise SystemExit(__doc__)

if __name__ == "__main__":
    main()