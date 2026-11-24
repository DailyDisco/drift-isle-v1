#!/usr/bin/env python3
"""Session frame stats for one or more engine logs, with per-region low-frame shares.

    scripts/session_stats.py LABEL=path/to/engine.log [LABEL=path#SECONDS ...]

Numbers the POLISH-BRIEF gates are judged on: share of samples under 55 fps, fps/draw/primitive
medians, and the largest draw step as a multiple of the median (the brief allows no step over 2x).
Each PERF line is attributed to the region named by the last MARK line before it, so a dip can be
placed instead of only counted.

Append #SECONDS to a path to measure only that final window. Use it whenever two logs cover
different lengths of run: the scripted route ends in the hilly moor, so a short log is a different
PART of the island as well as a shorter sample, and shares taken over the whole files compare
apples to oranges.
"""
import re
import statistics
import sys

UNDER = 55


def window(text, tail_s):
    if not tail_s:
        return text
    stamps, secs = [], []
    for line in text.splitlines():
        m = re.match(r"\d\d-\d\d (\d\d):(\d\d):(\d\d)", line)
        stamps.append(line)
        secs.append(None if not m else 3600 * int(m.group(1)) + 60 * int(m.group(2)) + int(m.group(3)))
    live = [s for s in secs if s is not None]
    if not live:
        return text
    cut = max(live) - tail_s
    return "\n".join(l for l, s in zip(stamps, secs) if s is not None and s >= cut)


def report(label, text):
    perf = [(int(a), int(b), int(c), float(d)) for a, b, c, d in re.findall(
        r"PERF fps=(\d+) draw=(\d+) prim=(\d+) vram=([\d.]+)", text)]
    if len(perf) < 20:
        print("%-14s only %d PERF samples, not enough to take a median" % (label, len(perf)))
        return
    fps, draw, prim = [p[0] for p in perf], [p[1] for p in perf], [p[2] for p in perf]
    med = statistics.median(draw)
    low = 100.0 * sum(1 for f in fps if f < UNDER) / len(fps)
    print("%-14s n=%d  under%d=%.1f%%  fps %d/%d/%d  draw %d/%d/%d  worst draw step=%.2fx median"
          "  prim %d/%d/%d  vram %.1f" % (
              label, len(perf), UNDER, low, min(fps), statistics.median(fps), max(fps),
              min(draw), med, max(draw), max(d / med for d in draw),
              min(prim), statistics.median(prim), max(prim), max(p[3] for p in perf)))
    marks = [(m.start(), int(m.group(1))) for m in re.finditer(r"MARK near=(\d+) of=\d+ r=(\d+)", text)]
    seen = {}
    for m in re.finditer(r"PERF fps=(\d+) ", text):
        region = None
        for pos, rid in marks:
            if pos >= m.start():
                break
            region = rid
        if region is not None:
            lo, tot = seen.get(region, (0, 0))
            seen[region] = (lo + (int(m.group(1)) < UNDER), tot + 1)
    worst = sorted(((100.0 * lo / tot, tot, r) for r, (lo, tot) in seen.items() if tot >= 6), reverse=True)
    print("%-14s low-frame regions: %s" % ("", ", ".join(
        "#%d %.0f%%/%d" % (r, pct, tot) for pct, tot, r in worst[:8])))


for arg in sys.argv[1:]:
    label, path = arg.split("=", 1)
    tail = None
    if "#" in path:
        path, sec = path.split("#", 1)
        tail, label = int(sec), label + "<%ss" % sec
    report(label, window(open(path, errors="replace").read(), tail))