#!/usr/bin/env python3
"""Merge the poll collector's `logcat -d` dumps into one engine log and say whether the window is complete.

Repeated `-d` dumps repeat lines, so the merge keeps the first appearance of each line and the order of first
appearance across dumps (dump files in name order, which is time order). The useful part is not the dedupe, it
is the honesty check: a 15-minute session at one PERF line per 2 s is ~440 samples, and a session log that
holds 18 of them is a dead collector, not a fast machine. So this prints the sample count, the wall span, the
largest gap between consecutive PERF lines, and FAILS (exit 1) when a gap is longer than --max-gap seconds, so
a hole cannot be read as a measurement.

    build/merge_poll.py docs/evidence/polish/<run>/poll out.log [--max-gap 30]
"""
import argparse
import datetime
import glob
import os
import re
import sys

TS = re.compile(r"^(\d\d)-(\d\d) (\d\d):(\d\d):(\d\d)\.(\d\d\d)")


def stamp(line):
    m = TS.match(line)
    if not m:
        return None
    mo, d, h, mi, s, ms = (int(x) for x in m.groups())
    # no year in logcat; 2000 anchors arithmetic only, never printed as a date
    return datetime.datetime(2000, mo, d, h, mi, s, ms * 1000)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("poll_dir")
    ap.add_argument("out")
    ap.add_argument("--max-gap", type=float, default=30.0)
    ap.add_argument("--expect-minutes", type=float, default=0.0,
                    help="the run's wall-clock protocol (e.g. 15). A collector that died 46 s in produces a "
                         "short but internally continuous log, which is the failure the gap check cannot see.")
    ap.add_argument("--quiet", action="store_true")
    a = ap.parse_args()

    dumps = sorted(glob.glob(os.path.join(a.poll_dir, "dump-*.log")))
    if not dumps:
        print(f"MERGE FAIL: no dump-*.log under {a.poll_dir}")
        return 1
    seen = set()
    merged = []
    for f in dumps:
        with open(f, errors="replace") as fh:
            for line in fh:
                line = line.rstrip("\n")
                if line and line not in seen:
                    seen.add(line)
                    merged.append(line)
    with open(a.out, "w") as fh:
        fh.write("\n".join(merged) + ("\n" if merged else ""))

    perf = [(stamp(l), l) for l in merged if "PERF fps=" in l]
    perf = [(t, l) for t, l in perf if t is not None]
    perf.sort(key=lambda p: p[0])
    if not perf:
        print(f"MERGE FAIL: {a.out} has 0 PERF samples from {len(dumps)} dumps")
        return 1
    worst = 0.0
    worst_at = None
    for (t0, _), (t1, _) in zip(perf, perf[1:]):
        g = (t1 - t0).total_seconds()
        if g > worst:
            worst, worst_at = g, (t0, t1)
    span = (perf[-1][0] - perf[0][0]).total_seconds()
    status_lines = []
    csl = os.path.join(a.poll_dir, "collector-status.log")
    if os.path.exists(csl):
        status_lines = [l for l in open(csl, errors="replace").read().splitlines() if l]
    died_at = next((l for l in status_lines if "stream_pipe_procs=0" in l), None)

    print(f"MERGE {len(dumps)} dumps -> {a.out}: {len(merged)} lines, {len(perf)} PERF samples")
    print(f"MERGE span {perf[0][0].strftime('%H:%M:%S')}..{perf[-1][0].strftime('%H:%M:%S')} "
          f"({span:.0f}s = {span/60:.1f} min), expected ~{span/2:.0f} samples at one per 2s, got {len(perf)}")
    print(f"MERGE largest gap {worst:.0f}s" + (f" at {worst_at[0].strftime('%H:%M:%S')}..{worst_at[1].strftime('%H:%M:%S')}"
                                               if worst_at else ""))
    if died_at and not a.quiet:
        print(f"MERGE streaming pipe already gone at the first poll: {died_at}")
    if a.expect_minutes and span < 0.9 * a.expect_minutes * 60:
        print(f"MERGE FAIL: the log spans {span:.0f}s but the protocol was {a.expect_minutes:.0f} min - "
              f"this is a collector that died early, not a short run")
        return 1
    if worst > a.max_gap:
        print(f"MERGE FAIL: a {worst:.0f}s hole means this window is not a measurement of the run it claims")
        return 1
    if len(perf) < span / 6.0:
        print(f"MERGE FAIL: {len(perf)} samples is too thin for {span:.0f}s of play (expected one per ~2s)")
        return 1
    print("MERGE OK: the window is continuous enough to be read as a measurement")
    return 0


if __name__ == "__main__":
    sys.exit(main())