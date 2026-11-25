#!/usr/bin/env python3
"""Two-finger routing test on the tablet (ad-hoc probe, not part of any suite).

The report: "I can't look around while walking at the same time." `adb shell input swipe` is
single-pointer, so it can never express the question. This drives the real touchscreen through
`sendevent` with two slots: the joystick finger is held in the move half while a second finger presses
and drags somewhere in the camera half, and the verdict comes from the engine's own `--touchlog` lines.

  DEVICE=TABLET_SERIAL TARGET=jump ./scripts/../build/touch2_test.py     # today's build, on the dead box
  EXTRA=--hudpass TARGET=jump ./build/touch2_test.py                # the same, with the fix armed

TARGET: jump (2642,1575, the JUMP button centre the game itself printed), open (2000,900, camera half
with nothing over it), preview (the atlas panel in the top-right), or "x,y".
"""
import hashlib
import os
import re
import subprocess
import sys
import time

S = os.environ.get("DEVICE", "TABLET_SERIAL")
PKG = "com.craftdigital.driftisle"
LANE = os.environ.get("LANE", "touch2")
EXTRA = os.environ.get("EXTRA", "").strip()
TARGET = os.environ.get("TARGET", "jump")
ROUNDS = int(os.environ.get("ROUNDS", "3"))
OUT = os.environ.get("OUT", "build/touch2")
LAUNCH_WAIT = int(os.environ.get("LAUNCH_WAIT", "25"))
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def sh(*args, **kw):
    return subprocess.run(args, capture_output=True, text=True, **kw)


def adb(*args, **kw):
    return sh("adb", "-s", S, *args, **kw)


def die(msg):
    print("TOUCH2 FAIL:", msg)
    sys.exit(1)


os.makedirs(OUT, exist_ok=True)

# ---- the touchscreen device node and its coordinate space -------------------------------------------------
cap = adb("shell", "getevent", "-pl").stdout
node = None
mx = my = None
for block in re.split(r"\nadd device \d+:\s*", cap):
    if "ABS_MT_TRACKING_ID" not in block or "ABS_MT_POSITION_X" not in block:
        continue
    node = "/dev/input/" + block.splitlines()[0].strip().split("/")[-1]
    for code, name in (("ABS_MT_POSITION_X", "x"), ("ABS_MT_POSITION_Y", "y")):
        # real `getevent -pl` prints `0035 (ABS_MT_POSITION_X): value 0, min 0, max 2943, fuzz 0, ...`
        m = re.search(re.escape(code) + r"\)?:\s*value\s+-?\d+,?\s*min\s+(-?\d+),?\s*max\s+(\d+)", block)
        if not m:
            die(f"no range for {code} on {node}")
        if name == "x":
            mx = int(m.group(2))
        else:
            my = int(m.group(2))
    break
if not node:
    die("no multi-touch device found in getevent -pl")

size = adb("shell", "wm", "size").stdout
pw, ph = (int(v) for v in re.search(r"(\d+)x(\d+)", size).groups())
sx, sy = mx / (pw - 1), my / (ph - 1)
print(f"TOUCH2 node={node} panel={pw}x{ph} abs={mx}x{my} scale={sx:.3f},{sy:.3f}")

targets = {"jump": (2642, 1575), "open": (2000, 900), "preview": (2700, 240)}
tx, ty = targets[TARGET] if TARGET in targets else (int(v) for v in TARGET.split(","))
joy = (345, 1450)          # the move-half point every scripted walk in this repo already uses

# ---- the sendevent script: hold finger A, press+drag+release finger B, per round --------------------------
def ev(t, c, v):
    return f"sendevent {node} {t} {c} {v}"


lines = []
for _ in range(ROUNDS):
    ax, ay = int(joy[0] * sx), int(joy[1] * sy)
    # finger A down in the move half (slot 0)
    lines += [ev(3, 47, 0), ev(3, 45, 0), ev(3, 53, ax), ev(3, 54, ay), ev(3, 58, 100), ev(1, 330, 1), ev(0, 0, 0)]
    # finger B down in the camera half (slot 1) and dragged sideways over ~320 panel px
    bx, by = int(tx * sx), int(ty * sy)
    lines += [ev(3, 47, 1), ev(3, 45, 1), ev(3, 53, bx), ev(3, 54, by), ev(3, 58, 100), ev(0, 0, 0)]
    for i in range(1, 9):
        nx = bx + int(40 * i * sx)
        lines += [ev(3, 47, 1), ev(3, 53, nx), ev(3, 54, by), ev(3, 58, 100), ev(0, 0, 0)]
    # lift B, keep A, then lift A
    lines += [ev(3, 47, 1), ev(3, 45, -1), ev(0, 0, 0)]
    lines += [ev(3, 47, 0), ev(3, 45, -1), ev(1, 330, 0), ev(0, 0, 0)]
script = "\n".join(lines) + "\n"
local = f"{OUT}/fingers.sh"
open(local, "w").write(script)
adb("push", local, "/data/local/tmp/fingers.sh")
adb("shell", "chmod", "755", "/data/local/tmp/fingers.sh")

# ---- launch with the log armed, on a disposable lane, and prove the player's save is untouched ------------
def player_md5():
    r = adb("exec-out", "run-as", PKG, "cat", "files/save_player.json")
    if not r.stdout:
        die("could not read files/save_player.json (empty read)")
    return hashlib.md5(r.stdout.encode() if isinstance(r.stdout, str) else r.stdout).hexdigest()


md5_pre = player_md5()
adb("shell", "am", "force-stop", PKG)
time.sleep(1)
args = f"--fresh --lane {LANE} --hour 10 --touchlog" + (f" {EXTRA}" if EXTRA else "")
adb("shell", f"run-as {PKG} sh -c 'echo \"{args}\" > files/dev_args.txt'")
adb("shell", "logcat", "-c")
adb("shell", "monkey", "-p", PKG, "-c", "android.intent.category.LAUNCHER", "1")
print(f"TOUCH2 lane={LANE} args='{args}' save md5 pre {md5_pre}")
time.sleep(LAUNCH_WAIT)

wake = adb("shell", "dumpsys", "power")
if "mWakefulness=Awake" not in wake.stdout:
    adb("shell", "input", "keyevent", "KEYCODE_WAKEUP")
    adb("shell", "wm", "dismiss-keyguard")
    time.sleep(4)

adb("shell", "sh", "/data/local/tmp/fingers.sh")
time.sleep(2)
log = adb("shell", "logcat", "-d", "-s", "godot:V").stdout
open(f"{OUT}/engine-{TARGET}{('-' + EXTRA.replace('--', '')) if EXTRA else ''}.log", "w").write(log)
md5_post = player_md5()
bat = adb("shell", "dumpsys", "battery").stdout
batt = re.search(r"level:\s*(\d+)", bat).group(1)
adb("shell", "am", "force-stop", PKG)

press = re.findall(r"TOUCHLOG press idx=(\d+) x=(-?\d+) y=(-?\d+) joy=(-?\d+) cam=(-?\d+)", log)
drags = re.findall(r"TOUCHLOG camdrag idx=(\d+) rel=(-?[\d.]+) yaw=(-?[\d.]+)", log)
laned = "SAVE lane=%s" % LANE in log
yaws = [float(d[2]) for d in drags]

print(f"TOUCH2 target={TARGET} at ({tx},{ty}) rounds={ROUNDS} battery={batt}")
for p in press:
    print("  press idx=%s at %s,%s -> joy=%s cam=%s" % p)
for d in drags[:4]:
    print("  camdrag idx=%s rel=%s yaw=%s" % d)
print(f"TOUCH2 lane proven={laned} presses={len(press)} camdrags={len(drags)}")
print(f"TOUCH2 save md5 post {md5_post} ({'unchanged' if md5_post == md5_pre else 'CHANGED - STOP'})")
if not laned:
    die("engine never reported the lane, so this run proves nothing")
if md5_post != md5_pre:
    die("player save moved during a disposable-lane probe; stop and re-check before anything else")
if not press:
    print(f"TOUCH2 VERDICT: pad received NO touch at {TARGET} - the touch never reaches ui_layer")
    sys.exit(3)
look_taken = any(p[4] != "-1" for p in press)
if look_taken and len(drags) >= 1 and len(set(yaws)) > 1:
    print(f"TOUCH2 VERDICT: look finger accepted while walking, yaw moved {min(yaws):.4f}..{max(yaws):.4f}"
          f"  -> INPUT WORKS at {TARGET}")
    sys.exit(0)
if look_taken:
    print(f"TOUCH2 VERDICT: look finger accepted at {TARGET} but no yaw change - investigate the drag path")
    sys.exit(4)
print(f"TOUCH2 VERDICT: pad saw the touch at {TARGET} but assigned it neither finger -> DEAD BOX")
sys.exit(5)