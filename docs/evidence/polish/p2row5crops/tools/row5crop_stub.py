#!/usr/bin/env python3
"""Stub adb + PNG generator for build/row5-crop.sh's self-test (no device involved).

  python3 row5crop_stub.py <bin_dir>          install the fake adb
  python3 row5crop_stub.py --shot <flat|noisy> <out.png>   make a test screenshot

Fake adb answers only what the wrapper asks. ADBSTUB selects a failure:
  never_ready   no PERF line ever           (the wrapper must refuse to photograph a loader)
  wrong_lane    clock pinned to another hour (the wrapper must refuse the framing)
  empty_save    the save read returns nothing (must abort before any device traffic)
  flat_shot     a large single-colour PNG    (must be refused as a failed capture)
"""
import os, random, struct, sys, zlib


def noisy_png(path, w=640, h=480, flat=False):
    rows = bytearray()
    for _ in range(h):
        rows.append(0)
        rows += bytes(128 for _ in range(w * 3)) if flat else bytes(random.randrange(256) for _ in range(w * 3))

    def chunk(t, d):
        c = t + d
        return struct.pack(">I", len(d)) + c + struct.pack(">I", zlib.crc32(c))
    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(bytes(rows), 0))
           + chunk(b"IEND", b""))
    open(path, "wb").write(png)


# Shot mode is handled before anything is created. This script used to install the stub at
# sys.argv[1] unconditionally, so `row5crop_stub.py --shot noisy out.png` created a directory
# literally named `--shot` in whatever directory the test ran from.
if "--shot" in sys.argv:
    i = sys.argv.index("--shot")
    noisy_png(sys.argv[i + 2], flat=(sys.argv[i + 1] == "flat"))
    raise SystemExit(0)

BIN = sys.argv[1]
os.makedirs(BIN, exist_ok=True)
ME = os.path.abspath(__file__)

stub = f'''#!/usr/bin/env bash
# fake adb: answers only what build/row5-crop.sh asks, and can be told to fail specific proofs
ARGS="$*"
STUB=${{ADBSTUB:-ok}}
case "$ARGS" in
  *"get-state"*) exit 0 ;;
  *"exec-out run-as"*"save_player.json"*)
      [ "$STUB" = empty_save ] && exit 0
      echo '{{"lane":"live","pos":[0,30,0]}}'; exit 0 ;;
  *"logcat -c"*) exit 0 ;;
  *"logcat -d"*)
      [ "$STUB" = never_ready ] && exit 0
      printf 'godot : PERF fps=60 draw=43 prim=84476 vram=219.2 found=37 pos=-60,1,120 stam=0 climb=0 glide=0\\n'
      printf "godot : SAVE lane=${{LANE:-p5crop}}\\n"
      [ "$STUB" = wrong_lane ] && printf 'godot : CLOCK pinned hour=14.0\\n' && exit 0
      printf 'godot : CLOCK pinned hour=12.0\\n'
      printf 'godot : DEVAT hollow_pool=(-12.0, 1.0, 30.0)\\n'
      exit 0 ;;
  *"exec-out screencap"*)
      P="${{TMPDIR:-/tmp}}/row5crop_stub_shot_$$.png"
      if [ "$STUB" = flat_shot ]; then
          python3 {ME} --shot flat "$P"
      else
          python3 {ME} --shot noisy "$P"
      fi
      cat "$P"; exit 0 ;;
  *"dumpsys battery"*) echo "    level: 40"; exit 0 ;;
  *"am start"*|*"am force-stop"*|*"run-as"*|*"input keyevent"*|*monkey*) exit 0 ;;
esac
exit 0
'''
open(os.path.join(BIN, "adb"), "w").write(stub)
os.chmod(os.path.join(BIN, "adb"), 0o755)
print("stub installed at", BIN)