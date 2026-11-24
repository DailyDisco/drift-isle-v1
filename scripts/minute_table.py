#!/usr/bin/env python3
"""Minute-by-minute dips: when a long log loses frames, and what the player was doing there.

    scripts/minute_table.py path/to/engine.log [minutes...]

Medians answer "what did the run cost" and say nothing about "when did it hurt", which is the question a
15-minute session asks: a 12% under-55 share is either a spread of hitches or a few bad minutes, and only
one of those is a bug you can walk back to a place. Prints one row per minute with the under-55 share and
the last position seen in it, so a bad minute can be read straight back as coordinates. Optionally pass
minute numbers to get every sample in those minutes instead, which is how a bad minute gets read against
the engine's own event lines.
"""
import importlib.util
import os
import statistics
import sys
from datetime import datetime

_spec = importlib.util.spec_from_file_location(
    "ss", os.path.join(os.path.dirname(os.path.abspath(__file__)), "session_stats.py"))
assert _spec and _spec.loader
ss = importlib.util.module_from_spec(_spec)
_argv, sys.argv = sys.argv, ["minute_table.py"]
_spec.loader.exec_module(ss)
sys.argv = _argv


def stamp(line):
    """logcat's leading `MM-DD HH:MM:SS.mmm`, or None for a line that is not one."""
    try:
        return datetime.strptime("2000 " + line[:18], "%Y %m-%d %H:%M:%S.%f")
    except ValueError:
        return None


def timed(path):
    out, t0 = [], None
    for line in open(path, errors="replace"):
        if "PERF" not in line:
            continue
        t, s = stamp(line), ss.samples(line)
        if not (t and s):
            continue
        if t0 is None:
            t0 = t
        out.append(((t - t0).total_seconds(), s[0]))
    return out


path = sys.argv[1]
want = [int(a) for a in sys.argv[2:]]
rows = timed(path)
if not rows:
    sys.exit("%s: no PERF samples" % path)
print("%s: %d samples over %.0f s, %d under-55" % (
    os.path.basename(path), len(rows), rows[-1][0], sum(1 for _, r in rows if r[0] < ss.UNDER)))
if want:
    for s, r in rows:
        if int(s // 60) in want:
            print("  +%4.0fs fps=%-3d draw=%-4d prim=%-7d pos=%.0f,%.0f" % (
                s, r[0], r[1], r[2], r[5], r[6]))
    sys.exit(0)
print("min   n  under-55  fps med  prim med  draw med  last pos seen in the minute")
for m in range(int(rows[-1][0] // 60) + 1):
    g = [r for s, r in rows if m * 60 <= s < (m + 1) * 60]
    if not g:
        continue
    low = sum(1 for r in g if r[0] < ss.UNDER)
    print("%3d  %3d  %7.1f%%  %7d  %8d  %8d   %6.0f,%6.0f" % (
        m, len(g), 100.0 * low / len(g), statistics.median([r[0] for r in g]),
        statistics.median([r[2] for r in g]), statistics.median([r[1] for r in g]),
        g[-1][5], g[-1][6]))