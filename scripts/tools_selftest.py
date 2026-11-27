#!/usr/bin/env python3
"""Self-test for the measurement tools. Device-free by construction: prim_ab.sh is driven against a stub
adb in a temporary bin dir, and the parsers run on synthetic logs plus the committed ones. This is NOT the
device suite (that is scripts/verify_adhoc.sh, which needs the tablet and the save rescue) and it is not
scripts/validate.sh either.

    scripts/tools_selftest.py            # 23 checks, a few seconds, no tablet

It exists because the frame-budget work leans on these tools for every number in
docs/POLISH-REPORT.md, and each of them was rewritten under time pressure at least once, twice with
findings already quoted from a broken version. What it holds is the behaviour a silent break would cost
hours to notice: what a sample is, where it happened, whether low frames run together, and whether a
measured row can still prove which build, hour and view it came from.
"""
import importlib.util
import os
import shutil
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SH = os.path.join(REPO, "scripts/prim_ab.sh")
SHAPE = os.path.join(REPO, "scripts/dip_shape.py")
STATS = os.path.join(REPO, "scripts/session_stats.py")
SESSION_LOG = os.path.join(REPO, "docs/evidence/polish/final/session/engine.log")
W = tempfile.mkdtemp(prefix="driftisle-selftest-")
res = []
check = lambda name, ok, detail="": res.append((name, bool(ok), detail))


def perf(fps, x=-60.0, z=120.0, y=3.0):
    """A log whose PERF lines carry exactly these fps values, one per second, standing at pos."""
    return "".join("11-24 10:%02d:%02d.000 I/godot (1): PERF fps=%d draw=100 prim=900 vram=212.7 "
                   "found=12 pos=%.0f,%.0f,%.0f\n" % (i // 60, i % 60, f, x, y, z)
                   for i, f in enumerate(fps))


def shape(text):
    p = os.path.join(W, "in.log")
    open(p, "w").write(text)
    return subprocess.run([sys.executable, SHAPE, p], capture_output=True, text=True).stdout


def stats(arg):
    return subprocess.run([sys.executable, STATS, arg], capture_output=True, text=True).stdout


try:
    # ---- what a sample is ---------------------------------------------------------------------
    spec = importlib.util.spec_from_file_location("ss", STATS)
    assert spec and spec.loader
    ss = importlib.util.module_from_spec(spec)
    argv, sys.argv = sys.argv, ["session_stats.py"]  # import its functions, not its CLI
    spec.loader.exec_module(ss)
    sys.argv = argv
    check("T1 discoverables are read out of the content file, not hardcoded here",
          len(ss.finds()) > 20 and dict((i, (x, z)) for i, x, z in ss.finds())["cove"] == (-60.0, 120.0))
    r = ss.samples("x PERF fps=50 draw=100 prim=9 vram=1.0 found=1 pos=-60,3,120")
    check("T2 a PERF line parses to (fps, draw, prim, vram, found, x, z, shafts)",
          r and r[0][:2] == (50, 100) and r[0][5:7] == (-60.0, 120.0))
    cx, cz = [f[1:] for f in ss.finds() if f[0] == "cove"][0]
    sx, sz = [f[1:] for f in ss.finds() if f[0] == "stones"][0]
    mixed = "\n".join(
        "11-24 10:%02d:%02d.000 I/godot (1): PERF fps=%d draw=%d prim=900 vram=212.7 found=12 "
        "pos=%.0f,3,%.0f" % (i // 6, i % 6, 50 if i % 2 == 0 else 60, 250 if i == 3 else 100,
                             cx if i % 2 == 0 else sx, cz if i % 2 == 0 else sz) for i in range(24))
    log = os.path.join(W, "x.log")
    open(log, "w").write(mixed)
    out = stats("s=" + log)
    check("T3 a dip is billed to the place the player stood, by position",
          "cove 100%/12" in out and "stones 0%/12" in out, out.strip()[:60])
    check("T4 the under-55 share and the worst draw step against the median are computed correctly",
          "n=24" in out and "under55=50.0%" in out and "2.50x" in out, out.strip()[:60])

    # ---- whether low frames are load or hitches ----------------------------------------------
    check("T5 consecutive low samples count as runs, and the longest is the headline",
          "low 4 in 2 run(s), longest 3" in shape(perf([60, 60, 50, 49, 48, 60, 60, 52, 60, 60])))
    check("T6 a log that starts low and ends low counts both open runs",
          "low 4 in 2 run(s), longest 2" in shape(perf([50, 49, 60, 60, 50, 49])))
    check("T7 an all-low log is one run of the whole length, not one per sample",
          "low 6 in 1 run(s), longest 6" in shape(perf([50] * 6)))
    check("T8 the threshold is single-sourced: 54 counts, 55 and 56 do not",
          "low 1 in 1 run(s), longest 1" in shape(perf([ss.UNDER - 1, ss.UNDER, ss.UNDER + 1, 60, 60])))
    check("T9 a clean log says so rather than printing an empty table",
          "low 0 in 0 run(s), longest 0" in shape(perf([60] * 30)))
    real = shape(open(SESSION_LOG, errors="replace").read())
    check("T10 the floor-session figures quoted in the report reproduce from its log",
          "n=455" in real and "low 56 in 17 run(s), longest 15" in real and "'cove': 37" in real,
          real.strip()[:60])
    p = os.path.join(W, "long.log")
    open(p, "w").write(perf([60] * 60))
    check("T11 a tail window cuts a long log (boundary inclusive) so unequal runs stay comparable",
          "n=60" in stats("s=" + p) and "n=26" in stats("s=" + p + "#25"))
    mint = subprocess.run([sys.executable, os.path.join(REPO, "scripts/minute_table.py"), SESSION_LOG],
                          capture_output=True, text=True).stdout
    check("T20 the dip-minutes evidence reproduces, including the 63.3% minute at the shoreline",
          "455 samples over 914 s, 56 under-55" in mint and "63.3%" in mint
          and "161342" in mint.splitlines()[-2], mint.strip().splitlines()[-2][:52])
    # Height and speed are the two axes that finally located the session's dips, so both are pinned here on
    # a log with a known shape: twelve samples wading (y=-1), six of them low, twelve on shore (y=3) with none,
    # all standing. Twenty-plus samples because report() refuses a smaller run rather than quoting a median of
    # three frames, and speed is then measured over the 23 intervals between them.
    wet = "".join("11-24 10:00:%02d.000 I/godot (1): PERF fps=%d draw=100 prim=900 vram=212.7 "
                  "found=12 pos=-60,%.0f,120\n" % (i, f, y) for i, (f, y) in enumerate(
                      [(50, -1)] * 6 + [(60, -1)] * 6 + [(60, 3)] * 12))
    wp = os.path.join(W, "wet.log")
    open(wp, "w").write(wet)
    wout = stats("s=" + wp)
    check("T21 the wading state is billed apart: dips at y=-1 land in the water bucket, not the shore one",
          "below 0 (in water) 50%/12" in wout and "(eye height on shore) 0%/12" in wout,
          [l for l in wout.splitlines() if "player height" in l][0][-52:])
    check("T22 fps is also billed against ground speed, so a standing run cannot look like a driven one",
          "still <0.5 m/s n=23 under55=22%" in wout,
          [l for l in wout.splitlines() if "speed:" in l][0][-44:])
    drive = "".join("11-24 10:00:%02d.000 I/godot (1): PERF fps=60 draw=100 prim=900 vram=212.7 "
                    "found=12 pos=%.0f,3,60\n" % (i, -60 + 8 * i) for i in range(24))
    dp = os.path.join(W, "drive.log")
    open(dp, "w").write(drive)
    check("T23 8 m covered between 1-second samples bills as running; standing samples never do",
          "run 3-8 n=23" in stats("s=" + dp) and "still <0.5 m/s n=59" in stats("s=" + p),
          stats("s=" + dp).splitlines()[-1][-44:])
    # shell=True on a pipeline of constants only (interpreter, repo script, path made above); nothing
    # user-supplied reaches it. This guards a real annoyance: piping the report into head tracebacked.
    pipe = subprocess.run("%s %s s=%s | head -1" % (sys.executable, STATS, p), shell=True,
                          capture_output=True, text=True)
    check("T12 piping the report into head exits cleanly instead of tracebacking",
          pipe.returncode == 0 and "Traceback" not in pipe.stderr, pipe.stderr.strip()[:40])

    # ---- a measured row must still prove what it measured --------------------------------------
    head = ("I/godot: SAVE lane=polish\nI/godot: DEMO climb start at=4.0 (4.0s)\nI/godot: DEMO DONE\n"
            "I/godot: DEVAT player=(-60.0, 3.0, 120.0)\n")

    def canned(hour):
        return head + "I/godot: CLOCK pinned hour=%.2f\n" % hour + perf([60 if i % 3 else 50 for i in range(30)])

    staged, calls = os.path.join(W, "canned.txt"), os.path.join(W, "adb-calls.txt")
    bin_ = os.path.join(W, "bin")
    os.makedirs(bin_)
    stub = os.path.join(bin_, "adb")
    open(stub, "w").write('#!/bin/bash\necho "$*" >> "$STUB_LOG"\ncase "$*" in\n  *"logcat -d"*) cat "%s" ;;\n'
                          '  *save_player.json*) echo abc ;;\nesac\nexit 0\n' % staged)
    os.chmod(stub, 0o755)

    def go(tag, log, route="at", **over):
        open(staged, "w").write(log)
        open(calls, "w").close()
        env = dict(os.environ, PATH=bin_ + ":" + os.environ["PATH"], DUR="1", DEVICE="STUB",
                   STUB_LOG=calls, W=os.path.join(W, "w" + tag), OUT=os.path.join(W, "o" + tag),
                   ROUTE=route, CONFIGS="base", **over)
        p = subprocess.run(["bash", SH], cwd=REPO, env=env, capture_output=True, text=True)
        tsv = os.path.join(W, "o" + tag, "ab", "attribution.tsv")
        rows = open(tsv).read().splitlines() if os.path.exists(tsv) else []
        return p.returncode, p.stdout + p.stderr, rows, open(calls).read()

    rc, out, rows, args = go("noon", canned(12.0))
    check("T13 the default hour is noon, and args, guard and provenance line all say it",
          rc == 0 and "--hour 12.00" in args and "hour pinned 12.00" in "\n".join(rows), out.strip()[-40:])
    rc, out, rows, args = go("ten", canned(10.0), HOUR="10")
    check("T14 HOUR=10 reaches the engine, the guard accepts it, the table records it",
          rc == 0 and "--hour 10.00" in args and "hour pinned 10.00" in "\n".join(rows), out.strip()[-40:])
    rc, out, rows, args = go("mismatch", canned(12.0), HOUR="10")
    check("T15 a run whose clock is not the asked-for hour is refused and tabulates nothing",
          rc != 0 and "not pinned to hour 10.00" in out and not any(l.startswith("base\t") for l in rows))
    rc, out, rows, args = go("demo", canned(12.0), route="demo")
    check("T16 the scripted route still runs, asks for --demo, and is not sent a park teleport",
          rc == 0 and "--demo" in args and "--at" not in args)
    check("T17 the table starts with its columns row, under the provenance comment",
          len(rows) > 2 and rows[0].startswith("#") and rows[1].startswith("config\tflags\t"))
    rc, out, rows, args = go("noat", canned(12.0).replace("I/godot: DEVAT player=(-60.0, 3.0, 120.0)\n", ""))
    check("T18 a parked run where the teleport never landed is refused", rc != 0 and "no DEVAT line" in out,
          out.strip().splitlines()[-1][:48])
    check("T19 a parked run keeps the last PERF position as proof the player stayed put",
          "pos=-60" in open(os.path.join(W, "wten", "base.park.txt")).read())

    # ---- edge_scan.py: a panel touching the rim is a FAIL, world art at the rim is not --------
    EDGE = os.path.join(REPO, "scripts/edge_scan.py")

    def synth(name, top=None, bottom=None, left=None, right=None):
        import struct
        import zlib

        w, h = 240, 160
        cols = {id(top): (238, 226, 193), id(bottom): (48, 56, 56), id(left): (44, 92, 76), id(right): (36, 42, 44)}
        def px(x, y):
            for band in (top, bottom, left, right):
                if not band:
                    continue
                y0, y1, x0, x1 = band
                if y0 <= y <= y1 and x0 <= x <= x1:
                    return cols[id(band)]
            return (128, 168, 96)   # world green: never a UI surface
        raw = b"".join(b"\x00" + b"".join(bytes(px(x, y)) for x in range(w)) for y in range(h))
        def chunk(tag, data):
            c = tag + data
            return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c))
        png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
               + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
        p = os.path.join(W, name)
        open(p, "wb").write(png)
        return p

    rc = subprocess.run([sys.executable, EDGE, synth("clean.png")], capture_output=True, text=True)
    check("T24 edge_scan passes a frame whose rim is all world art", rc.returncode == 0 and "OK " in rc.stdout,
          rc.stdout.strip()[:60])
    rc = subprocess.run([sys.executable, EDGE, synth("clipped.png", top=(0, 50, 10, 230))], capture_output=True, text=True)
    check("T25 a UI-coloured blob on the top strip is a CLIP FAIL", rc.returncode == 1 and "CLIP" in rc.stdout,
          rc.stdout.strip()[:60])
    spec = importlib.util.spec_from_file_location("es", EDGE)
    es = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(es)
    check("T26 the dusk sky (255,220,174) is world-backed; panel paper (238,226,193) is a UI surface",
          not es.ui_backdrop((255.0, 220.0, 174.0)) and es.ui_backdrop((238.0, 226.0, 193.0)))
finally:
    shutil.rmtree(W, ignore_errors=True)

bad = [x for x in res if not x[1]]
for name, ok, detail in res:
    print("%s %-74s %s" % ("PASS" if ok else "FAIL", name, detail[:48]))
print("\n%d/%d PASS%s" % (len(res) - len(bad), len(res),
                          "" if os.path.exists(W) else ", scratch removed"))
sys.exit(1 if bad else 0)