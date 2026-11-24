#!/usr/bin/env python3
"""Session frame stats for one or more engine logs, placed on the island.

    scripts/session_stats.py LABEL=path/to/engine.log [LABEL=path#SECONDS ...]

Numbers the POLISH-BRIEF gates are judged on: share of samples under 55 fps, fps/draw/primitive
medians, and the largest draw step as a multiple of the median (the brief allows no step over 2x).

Every PERF line carries the player's position, so each sample is placed by it and a dip can be
attributed to a place instead of inferred from a proxy. Two honest notes:

  * `MARK near=N of=M r=46` is NOT a location. `r` is the constant SHAFT_NEAR and `near` counts the
    light shafts currently visible inside it. An earlier version of this script keyed its tables on
    that number, so its "region #12" labels were wrong; the axis survives below as shaft density,
    which is the thing the number really measures.
  * "near find" is a distance rule: a sample between two finds belongs to whichever is closer. The
    ids and coordinates are read out of game/scripts/island.gd at run time, never retyped here.

Append #SECONDS to a path to measure only that final window. Use it whenever two logs cover different
lengths of run: the scripted route ends on high ground, so a short log is a different PART of the
island as well as a smaller sample, and shares taken over whole files compare apples to oranges.
"""
import math
import os
import re
import statistics
import sys

UNDER = 55
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def finds():
    """(id, x, z) for every discoverable, straight out of the content file."""
    src = open(os.path.join(REPO, "game/scripts/island.gd")).read()
    return [(m.group(1), float(m.group(2)), float(m.group(3))) for m in re.finditer(
        r'\{"id": "([a-z0-9_]+)".*?"x": (-?[\d.]+), "z": (-?[\d.]+)', src)]


def window(text, tail_s):
    if not tail_s:
        return text
    rows = [(re.match(r"\d\d-\d\d (\d\d):(\d\d):(\d\d)", line), line) for line in text.splitlines()]

    def secs(m):
        return 3600 * int(m.group(1)) + 60 * int(m.group(2)) + int(m.group(3))
    live = [secs(m) for m, line in rows if m]
    if not live:
        return text
    cut = max(live) - tail_s
    return "\n".join(line for m, line in rows if m and secs(m) >= cut)


def samples(text):
    """(fps, draw, prim, vram, found, x, z, shafts_near) for each PERF line."""
    marks = [(m.start(), int(m.group(1))) for m in re.finditer(r"MARK near=(\d+) of=", text)]
    out = []
    for m in re.finditer(r"PERF fps=(\d+) draw=(\d+) prim=(\d+) vram=([\d.]+) found=(\d+)"
                         r" pos=(-?[\d.]+),-?[\d.]+,(-?[\d.]+)", text):
        shafts = 0
        for pos, cnt in marks:
            if pos >= m.start():
                break
            shafts = cnt
        out.append((int(m.group(1)), int(m.group(2)), int(m.group(3)), float(m.group(4)),
                    int(m.group(5)), float(m.group(6)), float(m.group(7)), shafts))
    return out


def tally(rows, key, label, top=8):
    buckets = {}
    for r in rows:
        k = key(r)
        lo, tot = buckets.get(k, (0, 0))
        buckets[k] = (lo + (r[0] < UNDER), tot + 1)
    scored = sorted(((100.0 * lo / tot, tot, k) for k, (lo, tot) in buckets.items() if tot >= 6),
                    reverse=True)
    print("    %-13s %s" % (label, ", ".join("%s %.0f%%/%d" % (k, pct, tot) for pct, tot, k in scored[:top])
                            or "nothing with 6+ samples"))


def report(label, text):
    rows = samples(text)
    if len(rows) < 20:
        print("%-18s only %d PERF samples, not enough to take a median" % (label, len(rows)))
        return
    fps, draw, prim = [r[0] for r in rows], [r[1] for r in rows], [r[2] for r in rows]
    med = statistics.median(draw)
    print("%-18s n=%d  under%d=%.1f%%  fps %d/%d/%d  draw %d/%d/%d  worst draw step=%.2fx median"
          "  prim %d/%d/%d  vram %.1f" % (
              label, len(rows), UNDER, 100.0 * sum(1 for f in fps if f < UNDER) / len(fps),
              min(fps), statistics.median(fps), max(fps), min(draw), med, max(draw),
              max(d / med for d in draw), min(prim), statistics.median(prim), max(prim),
              max(r[3] for r in rows)))
    F = finds()

    def near_find(r):
        best = min(F, key=lambda f: math.hypot(r[5] - f[1], r[6] - f[2]))
        d = math.hypot(r[5] - best[1], r[6] - best[2])
        return best[0] if d < 60.0 else "open ground (%s %.0fm)" % (best[0], d)
    tally(rows, near_find, "near find")
    tally(rows, lambda r: "shafts " + ("0-5" if r[7] < 6 else "6-11" if r[7] < 12
                                       else "12-19" if r[7] < 20 else "20+"), "shaft density")
    tally(rows, lambda r: "found %d+" % (r[4] // 10 * 10), "route stage", top=5)


for arg in sys.argv[1:]:
    label, path = arg.split("=", 1)
    tail = None
    if "#" in path:
        path, sec = path.split("#", 1)
        tail, label = int(sec), label + "<%ss" % sec
    try:
        with open(path, errors="replace") as fh:
            report(label, window(fh.read(), tail))
    except BrokenPipeError:
        sys.exit(0)  # a reader such as `head` stopped reading; not our problem