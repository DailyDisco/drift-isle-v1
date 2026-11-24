#!/usr/bin/env python3
"""Are the low-frame samples sustained load, or one-frame hitches? The answer changes the fix.

A run of consecutive under-55 samples is a stretch of work the tablet cannot do; a single sample between
good ones is a stall (shader compile, instantiation, load). Prints, per log: sample count, fps minimum and
median, how many low samples there are, how many runs they fall into, the longest run, and which
discoverable the player stood by for each low sample.

Place attribution, the under-55 threshold and the PERF parsing come from session_stats.py so the two tools
can never disagree about what a sample is.

  scripts/dip_shape.py docs/evidence/polish/final/session/engine.log build/ab11/base.log
"""
import collections
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PATHS = sys.argv[1:]
_spec = importlib.util.spec_from_file_location("ss", os.path.join(HERE, "session_stats.py"))
assert _spec and _spec.loader
ss = importlib.util.module_from_spec(_spec)
sys.argv = ["session_stats.py"]  # imported for its functions only; its CLI must not run
_spec.loader.exec_module(ss)
FINDS = ss.finds()


def place(r):
    """Nearest discoverable within 60 m, else how far the open ground is from it."""
    best = min(FINDS, key=lambda f: (r[5] - f[1]) ** 2 + (r[6] - f[2]) ** 2)
    d = ((r[5] - best[1]) ** 2 + (r[6] - best[2]) ** 2) ** 0.5
    return best[0] if d < 60.0 else "open %.0fm" % d


for path in PATHS:
    rows = ss.samples(open(path, errors="replace").read())
    if not rows:
        print("%-24s no PERF samples" % os.path.basename(path))
        continue
    runs, cur = [], 0
    for r in rows:
        if r[0] < ss.UNDER:
            cur += 1
        elif cur:
            runs.append(cur)
            cur = 0
    if cur:
        runs.append(cur)
    low = [r for r in rows if r[0] < ss.UNDER]
    med = lambda v: sorted(v)[len(v) // 2]
    print("%-24s n=%-4d fps %d/%d  low %d in %d run(s), longest %d  draws med %d  places %s" % (
        os.path.basename(path), len(rows), min(r[0] for r in rows), med([r[0] for r in rows]),
        len(low), len(runs), max(runs) if runs else 0, med([r[1] for r in rows]),
        dict(collections.Counter(place(r) for r in low).most_common(5))))