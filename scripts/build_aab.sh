#!/usr/bin/env bash
# Build an Android App Bundle, the format Play internal testing wants.
#
# What this honestly produces on this machine: an AAB signed with the local debug key.
# game/export_presets.cfg has no release keystore (keystore/release is empty), so there is nothing
# here that Play would accept for upload. This script exists to prove the packaging path works end
# to end and to say plainly what is missing; see docs/PLAY-LISTING.md, "Exact blocker".
#
# Nothing is uploaded, no account is touched, nothing is bought.
set -u
cd "$(dirname "$0")/.."
G=${GODOT_BIN:-/opt/homebrew/bin/godot}
PRESET=${PRESET:-Android}
OUT=build/game-release.aab
LOG=build/aab.log
mkdir -p build

./scripts/validate.sh || { echo "ABORT: validate.sh failed; refusing to package a broken build"; exit 1; }

if grep -qE '^keystore/release=""' game/export_presets.cfg; then
  echo "NOTE: keystore/release is empty -> the AAB is debug-signed and NOT uploadable to Play."
fi

cp game/export_presets.cfg build/export_presets.cfg.bak
restore() { cp build/export_presets.cfg.bak game/export_presets.cfg; }
trap restore EXIT

# export_format=1 is AAB; the checked-in preset builds an APK (0) for the device gate.
python3 - <<'PYEOF'
p = "game/export_presets.cfg"
s = open(p).read()
assert s.count("gradle_build/export_format=0") == 1
open(p, "w").write(s.replace("gradle_build/export_format=0", "gradle_build/export_format=1"))
print("preset switched to AAB for this export only")
PYEOF

rm -f "$OUT"
# Godot 4 spells this --export-debug with hyphens. The Godot 3 underscore form is not an
# export flag at all, so passing it silently starts the game headless and "builds" nothing.
# A hung export must not stall the whole pipeline: 12 minutes is well past the ~4 the APK takes.
TO=timeout
command -v "${TO}" >/dev/null || TO=gtimeout
if ! command -v "${TO}" >/dev/null; then echo "NOTE: no timeout binary; running the export uncapped"; fi
"${TO}" 900 "$G" --headless --path game --export-debug "$PRESET" "$PWD/$OUT" >"$LOG" 2>&1
code=$?
restore
trap - EXIT

if [ ! -f "$OUT" ]; then
  echo "== AAB BUILD FAILED (godot exit $code) =="
  grep -E "ERROR|error:|FAILURE|What went wrong" -A3 "$LOG" | head -30
  exit 1
fi
size=$(du -h "$OUT" | cut -f1)
echo "PASS AAB written: $(pwd)/$OUT ($size)"
python3 - "$OUT" <<'PYEOF'
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
names = z.namelist()
need = ["AndroidManifest.xml", "base/lib/arm64-v8a/libgodot.android.so"]
for n in ["BUNDLE-METADATA", "base/manifest/AndroidManifest.xml"]:
    print("  has %s: %s" % (n, any(x.startswith(n) or x == n for x in names)))
libs = [x for x in names if x.startswith("base/lib/")]
print("  native libs: %s" % ", ".join(sorted({x.split("/")[2] for x in libs})))
print("  entries: %d" % len(names))
PYEOF
grep -E "FAILURE|BUILD FAILED" "$LOG" >/dev/null && { echo "FAIL gradle reported failure"; exit 1; }
echo "AAB OK (debug-signed; see docs/PLAY-LISTING.md before any upload)"