#!/usr/bin/env python3
"""WCAG contrast for HUD work, two ways.

1. Named colours, when the pair is known:
     ./scripts/contrast_check.py --fg 0.25,0.18,0.10 --bg 0.94,0.89,0.76
2. Sampled from a frame, when the question is "does this text read on whatever is behind it":
     ./scripts/contrast_check.py --frame docs/evidence/m14d/panel-journal.png --rect 40,80,600,200

The sampled mode takes the darkest 5% and the brightest 95% luminance inside the rectangle and
reports their ratio. That is deliberately pessimistic: on a plate with text it measures the text
against the plate, and on a translucent plate over gameplay it measures the plate's worst pixel
against its best, which is the pair a reader actually has to resolve.

Exit 0 when every reported pair clears the target (default 4.5:1 for body text), 1 otherwise.
Colours are 0..1 floats, matching GDScript's Color(r, g, b) literals.
"""
import argparse
import sys

TARGET = 4.5


def rel_lum(r, g, b):
    def ch(c):
        c = max(0.0, min(1.0, c))
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def ratio(c1, c2):
    l1, l2 = rel_lum(*c1), rel_lum(*c2)
    hi, lo = max(l1, l2), min(l1, l2)
    return (hi + 0.05) / (lo + 0.05)


def parse_rgb(text):
    parts = [float(p) for p in text.replace(' ', '').split(',')]
    if len(parts) != 3:
        raise ValueError('expected r,g,b')
    if any(p > 1.0 for p in parts):
        parts = [p / 255.0 for p in parts]
    return tuple(parts)


def sample_frame(path, rect):
    from PIL import Image
    x, y, w, h = rect
    img = Image.open(path).convert('RGB')
    crop = img.crop((x, y, x + w, y + h)).resize((max(1, w // 4), max(1, h // 4)))
    px = [(r / 255.0, g / 255.0, b / 255.0) for r, g, b in crop.getdata()]
    px.sort(key=lambda c: rel_lum(*c))
    lo = px[int(len(px) * 0.05)]
    hi = px[int(len(px) * 0.95)]
    return lo, hi


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--fg', help='text colour, r,g,b in 0..1 or 0..255')
    ap.add_argument('--bg', help='plate colour, same format')
    ap.add_argument('--frame', help='PNG to sample instead of named colours')
    ap.add_argument('--rect', help='x,y,w,h inside --frame')
    ap.add_argument('--target', type=float, default=TARGET)
    a = ap.parse_args()

    pairs = []
    if a.frame and a.rect:
        rect = tuple(int(v) for v in a.rect.split(','))
        lo, hi = sample_frame(a.frame, rect)
        pairs.append(('frame dark 5%', lo, 'frame light 95%', hi))
    if a.fg and a.bg:
        pairs.append(('fg', parse_rgb(a.fg), 'bg', parse_rgb(a.bg)))
    if not pairs:
        ap.error('give --fg/--bg, or --frame/--rect')

    worst = 99.0
    for na, ca, nb, cb in pairs:
        r = ratio(ca, cb)
        worst = min(worst, r)
        verdict = 'PASS' if r >= a.target else 'FAIL'
        print(f'{verdict} {r:5.2f}:1  {na} {tuple(round(x,3) for x in ca)} vs {nb} {tuple(round(x,3) for x in cb)}')
    return 0 if worst >= a.target else 1


if __name__ == '__main__':
    sys.exit(main())
