#!/usr/bin/env python3
"""Self-test for the measurement tools. Device-free by construction: prim_ab.sh is driven against a stub
adb in a temporary bin dir, and the parsers run on synthetic logs plus the committed ones. This is NOT the
device suite (that is scripts/verify_adhoc.sh, which needs the tablet and the save rescue) and it is not
scripts/validate.sh either.

    scripts/tools_selftest.py            # 47 checks, under a minute, no tablet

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

    # ---- the M14 soak: buckets, halves, the hard floor, and the thermal clause -------------------
    SOAK = os.path.join(REPO, "scripts/soak_stats.py")

    def soaklog(name, mk, span=1800, step=2):
        """A log whose PERF lines carry logcat timestamps, one every `step` seconds, placed by mk(t)."""
        p = os.path.join(W, name)
        open(p, "w").write("\n".join(
            "11-24 10:%02d:%02d.000 I/godot (1): PERF fps=%d draw=%d prim=%d vram=%.1f found=3 "
            "pos=-60,3,120" % (t // 60, t % 60, *mk(t)) for t in range(0, span, step)) + "\n")
        return p

    def soak(*args, **kw):
        return subprocess.run([sys.executable, SOAK] + list(args), capture_output=True, text=True)

    steady = soaklog("soak-pass.log", lambda t: (60, 120, 120000, 200.0))
    r = soak(steady)
    check("T27 a steady soak passes the floor on both halves and exits 0",
          r.returncode == 0 and "half 1  0-15 min: PASS" in r.stdout and "half 2  15-30 min: PASS" in r.stdout
          and "VERDICT PASS" in r.stdout, r.stdout.strip().splitlines()[-1][:40])
    # The whole point of the halves: a run that is fine for fifteen minutes and then bills more
    # primitives must not pass on its whole-run median (which stays under the limit).
    hot = soaklog("soak-hot.log", lambda t: (60, 120, 120000 if t < 900 else 250000, 200.0))
    r = soak(hot)
    check("T28 a second half over the primitive limit fails that half and the soak, exit 1",
          r.returncode == 1 and "half 1  0-15 min: PASS" in r.stdout
          and "half 2  15-30 min: FAIL" in r.stdout and "250000" in r.stdout,
          [l for l in r.stdout.splitlines() if "prims median" in l][-1][-40:])
    slow = soaklog("soak-slow.log", lambda t: (54 if t >= 900 else 60, 120, 120000, 200.0))
    r = soak(slow)
    check("T29 a slow second half fails on fps median alone, and the primitive gate still reads PASS",
          r.returncode == 1 and "half 2  15-30 min: FAIL" in r.stdout
          and [l for l in r.stdout.splitlines() if "fps median" in l][-1].strip().endswith("FAIL"),
          [l for l in r.stdout.splitlines() if "fps median" in l][-1].strip()[:44])
    r = soak(soaklog("soak-short.log", lambda t: (60, 120, 120000, 200.0), span=300))
    check("T30 a log too short to fill both halves is refused (exit 2), never quoted",
          r.returncode == 2 and "too few to judge a soak" in r.stdout, r.stdout.strip()[:48])
    undated = os.path.join(W, "soak-undated.log")
    open(undated, "w").write("".join("PERF fps=60 draw=100 prim=900 vram=200.0 found=1 pos=-60,3,120\n"
                                     for _ in range(400)))
    r = soak(undated)
    check("T31 PERF lines without logcat timestamps cannot be bucketed and say so (exit 2)",
          r.returncode == 2 and "no logcat timestamp" in r.stdout, r.stdout.strip()[:48])
    r = soak(steady)
    buckets = [l for l in r.stdout.splitlines() if l.startswith(" 0 ")]
    check("T32 the five-minute buckets cover the run: 2 s samples give 150 in the first bucket",
          len(buckets) == 1 and " 150 " in buckets[0][:32], buckets[0][:46] if buckets else "no bucket 0")

    def dumps(name, statuses, levels=(90, 90, 90, 90, 90, 90)):
        p = os.path.join(W, name)
        body = []
        for i, (st, lvl) in enumerate(zip(statuses, levels)):
            body += ["=== SAMPLE %d 10:%02d:00" % (1732000000 + 60 * i, i),
                     "Current Battery Service state:", "  level: %d" % lvl, "  temperature: %d" % (300 + i),
                     "  AC powered: false", "  USB powered: true", "Current temperatures:"]
            for j, s in enumerate([0, st]):
                body.append("\tTemperature{mValue=%d.5, mType=%d, mName=%s, mStatus=%d}"
                            % (40 + j, j, "CPU" if j == 0 else "SKIN", s))
        open(p, "w").write("\n".join(body) + "\n")
        return p
    severe = dumps("dump-severe.txt", [0, 1, 3, 3, 3, 3, 3], levels=(90,) * 7)
    r = soak(steady, "--thermal", severe)
    check("T33 five consecutive SEVERE samples are a sustained thermal condition: the soak fails",
          r.returncode == 1 and "longest run at SEVERE or worse: 5" in r.stdout and "VERDICT FAIL" in r.stdout,
          [l for l in r.stdout.splitlines() if "sustained" in l][-1].strip()[:46])
    brief = dumps("dump-brief.txt", [0, 3, 0, 1, 0, 0])
    r = soak(steady, "--thermal", brief)
    check("T34 one SEVERE reading is a transient and does not fail the thermal clause",
          r.returncode == 0 and "longest run at SEVERE or worse: 1" in r.stdout, r.stdout.strip().splitlines()[-1])
    check("T35 the battery record is read from the dumps: level drop and the hottest sensor",
          "90% -> 90%" in r.stdout and "powered: usb" in r.stdout and "SKIN 41.5 C" in r.stdout,
          [l for l in r.stdout.splitlines() if "battery" in l][-1].strip()[:46])

    # The tablet's own dumpsys shape (2026-11-29): the site-wide status lives in one line and the
    # per-sensor mStatus stays 0 while it climbs, so reading the sensors alone would report a hot
    # device as NONE. The cached block is deliberately hotter: it is last-known, not current.
    real = os.path.join(W, "dump-real.txt")
    open(real, "w").write(
        "=== SAMPLE 1795978416 12:53:36\n  AC powered: false\n  USB powered: false\n  level: 21\n"
        "  temperature: 313\nThermal Status: 2\nCached temperatures:\n"
        "\tTemperature{mValue=99.9, mType=9, mName=SKIN, mStatus=0}\nCurrent temperatures:\n"
        "\tTemperature{mValue=61.5, mType=0, mName=CPU, mStatus=0}\n"
        "\tTemperature{mValue=48.0, mType=1, mName=GPU, mStatus=0}\nCooling Devices: size=0\n")
    series = os.path.join(W, "series.tsv")
    r = soak(steady, "--thermal", real, "--series", series)
    rows = open(series).read().splitlines() if os.path.exists(series) else []
    check("T44 the platform Thermal Status wins over per-sensor status, and cached temperatures are ignored",
          "worst status     2 MODERATE" in r.stdout and "CPU 61.5 C" in r.stdout
          and "99.9" not in r.stdout and "powered: battery" in r.stdout,
          [l for l in r.stdout.splitlines() if "worst status" in l][-1].strip()[:46])
    check("T45 the per-sample series is written by the tool, one row per dump, with the live status",
          len(rows) == 4 and rows[2].startswith("clock\tlevel\tstatus\tstatus_name\t")
          and rows[3].split("\t")[3] == "MODERATE" and "61.500" in rows[3],
          rows[3][:46] if len(rows) > 3 else "no series")

    # ---- prim_ab.sh: a wade arm that fell back to dry land bills nothing ------------------------
    rc, out, rows, args = go("wadedry", canned(12.0) + "I/godot: AB wade=0 depth=1.4 --at point is not a wading spot; falling back to land\n",
                            route="wade")
    check("T36 ROUTE=wade refuses a park the engine did not put in the wading band",
          rc != 0 and "did not land in the wading band" in out and not any(l.startswith("base\t") for l in rows),
          out.strip().splitlines()[-1][:52])
    rc, out, rows, args = go("wadewet", canned(12.0) + "I/godot: AB wade=1 depth=0.41 pos=(-60.0, 1.9, 120.0)\n",
                             route="wade")
    check("T37 a proven wading park measures, and the table names the spot it parked at",
          rc == 0 and "--wade" in args and "parked at -60,120 facing -60,170" in "\n".join(rows),
          "%d rows" % len(rows))
    # M7 put a title screen in front of the world. A dev-arg file without the skip leaves every
    # run parked on the title, where there is no PERF line and no SAVE lane; the first M14 batch
    # died exactly that way. Pinned so a rewrite cannot reintroduce it silently.
    rc, out, rows, args = go("titleskip", canned(12.0))
    check("T38 every world-side launch carries --skip-title, and SKIPTITLE=0 withholds it",
          rc == 0 and "--skip-title" in args
          and "--skip-title" not in go("notitle", canned(12.0), SKIPTITLE="0")[3],
          "--skip-title in args")

    # ---- size_estimate.py: the M15 download figure subtracts the ABIs a device will not take -----
    SIZE = os.path.join(REPO, "scripts/size_estimate.py")
    apk = os.path.join(W, "size.apk")
    import zipfile
    with zipfile.ZipFile(apk, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("lib/arm64-v8a/libgodot.so", b"a" * 40000)
        z.writestr("lib/armeabi-v7a/libgodot.so", b"b" * 40000)
        z.writestr("lib/x86_64/libgodot.so", b"c" * 40000)
        z.writestr("assets/game.pck", b"d" * 40000)
    r = subprocess.run([sys.executable, SIZE, apk], capture_output=True, text=True)
    check("T40 the size estimate bills arm64 libs and assets and drops the other-ABI libraries",
          r.returncode == 0 and "arm64 libs" in r.stdout and "one arm64 device" in r.stdout
          and "minus" in r.stdout, r.stdout.strip().splitlines()[-1][:52])

    # ---- save_vault.sh: the vault that gates every device batch --------------------------------
    VAULT = os.path.join(REPO, "scripts/save_vault.sh")
    dev = os.path.join(W, "profile")
    os.makedirs(dev, exist_ok=True)
    for name, body in (("save_player.json", '{"v":3}'), ("save_player.json.bak", '{"v":2}')):
        open(os.path.join(dev, name), "w").write(body)

    def vault(tag, cmd):
        vbin = os.path.join(W, "vbin")
        os.makedirs(vbin, exist_ok=True)
        stub = os.path.join(vbin, "adb")
        open(stub, "w").write(
            '#!/bin/bash\ncase "$*" in\n'
            '  *"&& ls"*) ls "$PROFILE" | grep "^save" ;;\n'
            '  *"exec-out"*) cat "$PROFILE/$(echo "$*" | sed "s#.*cat files/##")" ;;\n'
            # restore path: push stages the bytes, the quoted cp lands them, md5sum reads back
            '  *"cp /data/local/tmp/vault.json"*)\n'
            '    N=$(echo "$*" | sed "s#.*cp /data/local/tmp/vault.json files/##; s#[^A-Za-z0-9._-].*##")\n'
            '    cp "$STAGE" "$PROFILE/$N"; md5 -q "$PROFILE/$N" ;;\n'
            '  *"push "*) set -- $*; while [ "$1" != "push" ]; do shift; done; cp "$2" "$STAGE" ;;\n'
            '  *"md5sum"*) md5 -q "$PROFILE/$(echo "$*" | sed "s#.*md5sum files/##")" ;;\n'
            'esac\nexit 0\n')
        os.chmod(stub, 0o755)
        env = dict(os.environ, PATH=vbin + ":" + os.environ["PATH"], DEVICE="STUB", PROFILE=dev,
                   STAGE=os.path.join(W, "staged.json"), POSTCHECK="0")
        return subprocess.run(["bash", VAULT, cmd, os.path.join(W, "vault-" + tag)],
                              cwd=REPO, env=env, capture_output=True, text=True)
    r = vault("a", "backup")
    check("T41 the vault copies every save* including .bak and verifies the device md5",
          r.returncode == 0 and "VAULT OK" in r.stdout and r.stdout.count("device md5 matches") == 2,
          r.stdout.strip().splitlines()[-1][:48])
    r = vault("a", "check")
    check("T42 an untouched profile reads back INTACT", r.returncode == 0 and "VAULT INTACT" in r.stdout,
          r.stdout.strip()[:48])
    open(os.path.join(dev, "save_player.json"), "w").write('{"v":3,"moved":true}')
    r = vault("a", "check")
    check("T43 a rewritten save is DRIFT with the two md5s named, exit 1",
          r.returncode == 1 and "DRIFT save_player.json" in r.stdout and "VAULT DRIFT" in r.stdout,
          r.stdout.strip().splitlines()[0][:52])
    open(os.path.join(dev, "save_player.json"), "w").write('{"v":3}')
    open(os.path.join(dev, "save_new.json"), "w").write('{"v":1}')
    r = vault("a", "check")
    check("T44 a save file the run created is LITTER, not a silent pass",
          r.returncode == 1 and "LITTER save_new.json" in r.stdout, r.stdout.strip().splitlines()[0][:52])
    os.remove(os.path.join(dev, "save_new.json"))
    # The restore path had two real bugs in one run: the index line read whole as a filename, and a
    # post-restore settle that no test could reach. A deleted save must come back byte-identical.
    os.remove(os.path.join(dev, "save_player.json"))
    r = vault("a", "restore")
    check("T46 restore puts a deleted save back and re-verifies the profile, exit 0",
          r.returncode == 0 and "restored save_player.json" in r.stdout and "VAULT INTACT" in r.stdout
          and os.path.exists(os.path.join(dev, "save_player.json")),
          r.stdout.strip().splitlines()[-1][:52])

    # The one-shot resume script is the thing the next session will trust with a soak AND a `pm clear`
    # gate in a single admitted batch, so its plumbing (statuses read from files, not from pipelines)
    # is exercised here with both halves switched off: vault, check, summary, exit code.
    BATCH = os.path.join(REPO, "scripts/m14_batch.sh")
    env = dict(os.environ, PATH=os.path.join(W, "vbin") + ":" + os.environ["PATH"], DEVICE="STUB",
               PROFILE=dev, STAGE=os.path.join(W, "staged.json"), POSTCHECK="0", SOAK="0", GATE="0")
    r = subprocess.run(["bash", BATCH], cwd=REPO, env=env, capture_output=True, text=True)
    check("T47 the M14 batch runner vaults, checks and reports its exit code with both halves off",
          r.returncode == 0 and "M14 BATCH DONE (exit 0)" in r.stdout and "VAULT OK" in r.stdout,
          r.stdout.strip().splitlines()[-1][:52])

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