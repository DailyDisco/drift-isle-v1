#!/usr/bin/env python3
"""The M14 sustained-soak report: five-minute buckets and the two 15-minute halves against the hard floor.

    scripts/soak_stats.py docs/evidence/m14/session/engine.log [--thermal docs/evidence/m14/soak/dumps.txt]

The roadmap's section 2.2 floor (owner amendment of 25 Nov) is three gates:
fps median >= 58, primitives median <= 230k, VRAM < 250 MB. M14 applies that floor to EACH 15-minute
half of a 30-minute soak, so a run that is fine for a quarter of an hour and then cooks does not pass on
its whole-run average. fps p5, minimum, under-55 share and draw median/max are REPORTED, never gated:
the owner withdrew those clauses because one scripted walk measures under-55 anywhere from 8.4% to 45.0%
across builds that differ only in look terms (docs/POLISH-BRIEF.md, amendment of 25 Nov).

Thermal: pass `--thermal` at the raw `dumpsys battery` + `dumpsys thermalservice` samples that
scripts/soak.sh collected. The clause is "no sustained severe thermal condition", so this reads the
worst temperature status per sample (Android: 0 NONE, 1 LIGHT, 2 MODERATE, 3 SEVERE, 4 CRITICAL,
5 EMERGENCY, 6 SHUTDOWN) and flags the longest consecutive run at SEVERE or worse. Five consecutive
minutes (five samples at the sampler's 60 s cadence) is the line: a single reading at SEVERE is a
transient, a sustained one is the condition the milestone forbids.

Exit: 0 both halves meet the floor, 1 a gate miss or a sustained severe thermal run (or a half too
short to judge), 2 the log cannot answer the question at all (no timestamps, too few samples).
"""
import importlib.util
import math
import os
import re
import statistics
import sys

_spec = importlib.util.spec_from_file_location(
    "ss", os.path.join(os.path.dirname(os.path.abspath(__file__)), "session_stats.py"))
assert _spec and _spec.loader
ss = importlib.util.module_from_spec(_spec)
_argv, sys.argv = sys.argv, ["session_stats.py"]
_spec.loader.exec_module(ss)
sys.argv = _argv

# The hard floor (docs/ROADMAP-1.0.md 2.2). Single-sourced here because every M14 number is judged by it.
FPS_MED = 58
PRIM_MED = 230_000
VRAM_MAX = 250.0
# Windows. A 30-minute soak is two 15-minute halves, bucketed by five minutes for the shape of the run.
HALF_S = 900
BUCKET_S = 300
# The engine prints PERF every 2-3 s, so a 900 s half carries 300-450 samples. Demanding 200 (one per
# 4.5 s) refuses a log that lost most of a half without failing a run whose cadence slowed.
MIN_HALF_SAMPLES = 200
SEVERE = 3          # ThermalStatus.SEVERITY_SEVERE
SUSTAINED = 5       # consecutive 60 s samples at SEVERE or worse


def pct(values, p):
    """Nearest-rank percentile: the slow sample a player would have felt one time in twenty.

    Nearest rank rather than an interpolated quantile because the engine reports integer fps, and an
    interpolated p5 of 54.6 would print a frame rate the device never produced.
    """
    s = sorted(values)
    return s[max(0, math.ceil(p / 100.0 * len(s)) - 1)]


def timed(text):
    """(elapsed seconds from the first PERF line, row) for every PERF line that carries a timestamp.

    Buckets are wall-clock spans, so a log without logcat timestamps cannot be bucketed at all and
    this returns the rows it could place plus a count it could not. Refusing is the point: spreading
    samples evenly over an assumed cadence would invent the shape of the run.
    """
    out, undated, t0 = [], 0, None
    for line in text.splitlines():
        if "PERF" not in line:
            continue
        got = ss.samples(line)
        if not got:
            continue
        t = ss.stamp(line)
        if t is None:
            undated += 1
            continue
        if t0 is None:
            t0 = t
        out.append(((t - t0).total_seconds(), got[0], t))
    return out, undated


def metrics(rows):
    fps = [r[1][0] for r in rows]
    draw = [r[1][1] for r in rows]
    prim = [r[1][2] for r in rows]
    vram = [r[1][3] for r in rows]
    return {
        "n": len(rows), "fps_p5": pct(fps, 5), "fps_med": statistics.median(fps), "fps_min": min(fps),
        "fps_max": max(fps), "under": 100.0 * sum(1 for f in fps if f < ss.UNDER) / len(fps),
        "prim_med": statistics.median(prim), "prim_max": max(prim),
        "draw_med": statistics.median(draw), "draw_max": max(draw), "vram_peak": max(vram),
    }


def gates(m):
    """The three hard gates as (name, measured, limit, ok). Nothing report-only appears here."""
    return [("fps median", m["fps_med"], ">= %d" % FPS_MED, m["fps_med"] >= FPS_MED),
            ("prims median", int(m["prim_med"]), "<= %dk" % (PRIM_MED // 1000), m["prim_med"] <= PRIM_MED),
            ("VRAM peak", m["vram_peak"], "< %.0f MB" % VRAM_MAX, m["vram_peak"] < VRAM_MAX)]


def parse_dumps(text):
    """One row per `=== SAMPLE <epoch> <hh:mm:ss>` block of raw dumpsys output.

    Read where the platform's own output is stable, and read defensively where it is not:

    * `Thermal Status: N` is the platform's global status, which is what throttling acts on. The
      per-sensor `mStatus` values stay 0 while the global one is already MODERATE, so the global line
      wins and the sensor maximum is only a fallback.
    * only the `Current temperatures:` block counts. `Cached temperatures:` holds values from before
      the dumps ran and would let a stale hot reading pass as the current one; a dumpsys without a
      current block falls back to whatever temperature lines it does have.
    * a block with no temperature status at all yields `status=None`, never a guessed zero, so "never
      read" cannot print as "cool".
    """
    rows, cur, in_current, saw_current = [], None, False, False

    def finish(c):
        temps = c["current"] if saw_current else c["all"]
        c["sensors"] = len(temps)
        c["sensor"] = max((t[2] for t in temps), default=None)
        c["hottest"] = max(((t[0], t[1]) for t in temps), key=lambda t: t[1], default=None)
        c["status"] = c["plat"] if c["plat"] is not None else c["sensor"]
        c["named"] = {}
        for name, val, _ in temps:   # last value per sensor name wins, which is the fresh one
            c["named"][name] = val
        return c

    for line in text.splitlines():
        if line.startswith("=== SAMPLE "):
            if cur:
                rows.append(finish(cur))
            parts = line.split()
            cur = {"clock": parts[3] if len(parts) > 3 else "", "current": [], "all": [],
                   "plat": None, "batt": None, "batt_temp": None, "powered": ""}
            in_current, saw_current = False, False
            continue
        if cur is None:
            continue
        stripped = line.strip()
        if stripped == "Current temperatures:":
            in_current, saw_current = True, True
            continue
        if in_current and line[:1] not in ("", "\t"):
            in_current = False   # a top-level section header ended the current-temperature list
        m = re.search(r"Temperature\{mValue=([\d.-]+).*?mName=([A-Za-z0-9_]+).*?mStatus=(\d+)", line)
        if m:
            t = (m[2], float(m[1]), int(m[3]))
            cur["all"].append(t)
            if in_current:
                cur["current"].append(t)
            continue
        m = re.search(r"^Thermal Status:\s*(\d+)", stripped)
        if m:
            cur["plat"] = int(m[1])
            continue
        m = re.search(r"^level:\s*(\d+)", stripped)
        if m:
            cur["batt"] = int(m[1])
            continue
        m = re.search(r"^temperature:\s*(\d+)", stripped)
        if m:
            cur["batt_temp"] = int(m[1]) / 10.0
            continue
        m = re.match(r"^(AC|USB) powered:\s*true", stripped)
        if m:
            cur["powered"] = m[1].lower()
    if cur:
        rows.append(finish(cur))
    return rows


SERIES_COLS = ("CPU", "SOC", "SKIN", "BATTERY")


def write_series(path, rows, names):
    """The per-sample record, written by the tool so the table in the report is reproducible.

    Columns: clock, battery %, live Thermal Status, and the sensor values the dump carried (last value
    per name). The thermalservice temperature block is HAL-pushed and holds its last value between
    pushes, so a flat column means no threshold crossing, not a frozen sensor; say so in the header.
    """
    with open(path, "w") as fh:
        fh.write("# Per-sample thermal and battery series written by scripts/soak_stats.py --series.\n")
        fh.write("# Thermal Status is the platform's live global status; sensor columns are the "
                 "Temperature lines the dumpsys carried.\n")
        fh.write("clock\tlevel\tstatus\tstatus_name\t"
                 + "\t".join(SERIES_COLS) + "\tbatt_C\tpowered\n")
        for r in rows:
            cells = ["%s" % (r["named"].get(n, "-") if isinstance(r["named"].get(n), str)
                             else ("%.3f" % r["named"][n] if n in r["named"] else "-"))
                     for n in SERIES_COLS]
            fh.write("\t".join([r["clock"], "" if r["batt"] is None else str(r["batt"]),
                                "" if r["status"] is None else str(r["status"]),
                                names.get(r["status"], "NOT READ") if r["status"] is not None else "NOT READ"]
                               + cells
                               + ["" if r.get("batt_temp") is None else "%.1f" % r["batt_temp"],
                                  r["powered"] or "battery"]) + "\n")


def thermal_report(rows):
    if not rows:
        print("thermal            no samples: the run has no battery or thermal record")
        return False, None
    batt = [r["batt"] for r in rows if r.get("batt") is not None]
    btemp = [r["batt_temp"] for r in rows if r.get("batt_temp") is not None]
    read = [r for r in rows if r["status"] is not None]
    print("thermal            %d samples, %d with a temperature status" % (len(rows), len(read)))
    if batt:
        print("  battery          %d%% -> %d%% (%+d), max battery temp %.1f C, powered: %s" % (
            batt[0], batt[-1], batt[-1] - batt[0], max(btemp) if btemp else float("nan"),
            ",".join(sorted({r["powered"] for r in rows if r["powered"]})) or "battery"))
    if not read:
        print("  status           NOT READ: no Temperature lines in the dumps, so the thermal clause "
              "cannot be judged from this run")
        return False, None
    names = {0: "NONE", 1: "LIGHT", 2: "MODERATE", 3: "SEVERE", 4: "CRITICAL", 5: "EMERGENCY", 6: "SHUTDOWN"}
    worst = max(r["status"] for r in read)
    at = [r for r in read if r["status"] == worst][0]
    runs, cur = [], 0
    for r in read:
        cur = cur + 1 if r["status"] >= SEVERE else 0
        runs.append(cur)
    longest = max(runs) if runs else 0
    peak = max((h for h in (r["hottest"] for r in read) if h), default=None)
    print("  worst status     %d %s (%s %s), reached at %s" % (
        worst, names.get(worst, "?"), (at["hottest"] or ("?", "?"))[0], (at["hottest"] or ("?", "?"))[1],
        at["clock"]))
    print("  hottest sensor   %s %.1f C" % peak if peak else "  hottest sensor   not read")
    print("  sustained severe longest run at SEVERE or worse: %d samples (limit %d, sampler 60 s)"
          % (longest, SUSTAINED))
    return longest < SUSTAINED, longest


def main(argv):
    path, thermal_path, series_path = None, None, None
    i = 0
    while i < len(argv):
        if argv[i] == "--thermal":
            i += 1
            thermal_path = argv[i]
        elif argv[i] == "--series":
            i += 1
            series_path = argv[i]
        elif argv[i].startswith("--"):
            sys.exit("unknown option %s (usage: soak_stats.py ENGINE.log [--thermal DUMPS.txt])" % argv[i])
        else:
            path = argv[i]
        i += 1
    if not path:
        sys.exit("usage: soak_stats.py ENGINE.log [--thermal DUMPS.txt]")
    text = open(path, errors="replace").read()
    rows, undated = timed(text)
    if not rows and undated:
        print("%s: %d PERF lines carry no logcat timestamp; buckets are wall-clock spans, so this log "
              "cannot be read as a soak" % (path, undated))
        return 2
    if len(rows) < MIN_HALF_SAMPLES:
        print("%s: %d timed PERF samples%s - too few to judge a soak (need %d per half)"
              % (path, len(rows), " (%d lines without a timestamp)" % undated if undated else "",
                 MIN_HALF_SAMPLES))
        return 2
    if undated > len(rows):
        print("%s: %d PERF lines carry no logcat timestamp; buckets are wall-clock spans, so this log "
              "cannot be read as a soak" % (path, undated))
        return 2

    span = rows[-1][0]
    print("%s: %d samples over %.0f s, %d under-55 (report-only)" % (
        path, len(rows), span, sum(1 for _, r, _ in rows if r[0] < ss.UNDER)))
    print()
    print("bucket  window       n   fps p5/med/min   under-55   prim med   draw med/max   vram peak")
    nb = int(span // BUCKET_S) + 1
    for b in range(nb):
        g = [(s, r) for s, r, _ in rows if b * BUCKET_S <= s < (b + 1) * BUCKET_S]
        if not g:
            continue
        m = metrics(g)
        print("%2d      %2d:%02d-%2d:%02d  %4d   %3d/%3d/%3d    %6.1f%%   %8d   %4d/%4d      %6.1f" % (
            b, b * 5 // 60, b * 5 % 60, (b + 1) * 5 // 60, (b + 1) * 5 % 60, m["n"],
            m["fps_p5"], m["fps_med"], m["fps_min"], m["under"], m["prim_med"],
            m["draw_med"], m["draw_max"], m["vram_peak"]))
    print()
    ok = True
    for h in range(2):
        g = [(s, r) for s, r, _ in rows if h * HALF_S <= s < (h + 1) * HALF_S]
        label = "half %d  %d-%d min" % (h + 1, h * 15, (h + 1) * 15)
        if len(g) < MIN_HALF_SAMPLES:
            print("%s: %d samples, not enough to judge (need %d)  -> FAIL" % (label, len(g), MIN_HALF_SAMPLES))
            ok = False
            continue
        m = metrics(g)
        verdict = all(ok_ for *_, ok_ in gates(m))
        ok = ok and verdict
        print("%s: %s" % (label, "PASS" if verdict else "FAIL"))
        print("  report-only      fps p5 %d, min %d, max %d, under-55 %.1f%%, draw %d/%d" % (
            m["fps_p5"], m["fps_min"], m["fps_max"], m["under"], m["draw_med"], m["draw_max"]))
        for name, got, limit, good in gates(m):
            print("  %-15s %8s  %-9s %s" % (name, got if isinstance(got, float) else got,
                                            limit, "PASS" if good else "FAIL"))
    tail = [(s, r) for s, r, _ in rows if s >= 2 * HALF_S]
    if tail:
        print("tail: %d samples past %d s were not judged (outside the 30-minute contract)" % (
            len(tail), 2 * HALF_S))
    allc = metrics([(s, r) for s, r, _ in rows])
    print()
    print("whole run: fps p5 %d / median %d / min %d, under-55 %.1f%%, prim median %d, draw %d/%d, "
          "VRAM peak %.1f MB (not a gate, for the record)" % (
              allc["fps_p5"], allc["fps_med"], allc["fps_min"], allc["under"], allc["prim_med"],
              allc["draw_med"], allc["draw_max"], allc["vram_peak"]))
    if thermal_path and os.path.exists(thermal_path):
        dumps = parse_dumps(open(thermal_path, errors="replace").read())
        fine, _ = thermal_report(dumps)
        ok = ok and fine
        if series_path and dumps:
            write_series(series_path, dumps, {0: "NONE", 1: "LIGHT", 2: "MODERATE", 3: "SEVERE",
                                              4: "CRITICAL", 5: "EMERGENCY", 6: "SHUTDOWN"})
            print("  series written   %s (%d samples)" % (series_path, len(dumps)))
    print()
    print("VERDICT %s" % ("PASS" if ok else "FAIL"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
