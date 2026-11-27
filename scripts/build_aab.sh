#!/usr/bin/env bash
# Build the RELEASE-SIGNED Android App Bundle with the owner's upload key (M4).
#
# Credentials come only from the environment - never from a file in this repo:
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH     absolute path to the .jks (outside the repo)
#   GODOT_ANDROID_KEYSTORE_RELEASE_USER     the key alias
#   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD the keystore password
# With any of them missing this exits 2 and prints the owner commands. The old
# debug-only path is gone on purpose: M4 replaced it, because a debug-signed bundle
# proves nothing about the upload path (docs/ROADMAP-1.0.md M4).
#
# What runs, and why each part is here:
#   validate.sh                    refuse to package a tree that does not boot
#   godot --export-release         Godot reads the three env vars above and signs the
#                                  embedded artifacts with the release keystore
#   jarsigner (sign + verify)      Godot's export leaves the BUNDLE container itself
#                                  unsigned; signing it with the upload key is the
#                                  documented bundle-signing step, and verifying it
#                                  here is what the roadmap asks for
#   bundletool validate            the AAB is structurally a valid bundle
#   signer SHA-256 comparison      the cert on the bundle IS the keystore's cert,
#                                  so an unexpected key can never ship silently
#   bundletool build-apks          APK sets generated from THIS EXACT bundle
#   apksigner verify --print-certs signature schemes + signer on every generated APK
#   zipalign -c -P 16 -v 4         16 KB page alignment of each APK (Android guidance:
#                                  developer.android.com/guide/practices/page-sizes)
#   ELF program-header check       native libraries declare p_align >= 16384
#
# Nothing is uploaded, no account is touched, nothing is bought.
set -u
cd "$(dirname "$0")/.."
G=${GODOT_BIN:-/opt/homebrew/bin/godot}
PRESET=${PRESET:-Android}
OUT=build/game-release.aab
LOG=build/aab-release.log
APKS=build/game-release.apks
VERIFY_LOG=build/aab-verify.log
mkdir -p build

fail() { echo "FAIL: $*"; exit 1; }
KS=${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}
KU=${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-}
if [ -z "$KS" ] || [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-}" ] || [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-}" ]; then
  cat >&2 <<'EOF'
== RELEASE CREDENTIALS MISSING (exit 2) ==
build_aab.sh needs the owner's upload keystore via the environment. One-time setup:

  # 1. Create the upload keystore OUTSIDE this repo and back it up (Play App Signing
  #    will vouch for this key; losing it means talking to Play support).
  mkdir -p ~/keystores
  keytool -genkeypair -v -keystore ~/keystores/driftisle-upload.jks \
    -alias driftisle-upload -keyalg RSA -keysize 4096 -validity 10000

  # 2. Point the build at it in each shell that builds (never in a committed file):
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/keystores/driftisle-upload.jks"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER=driftisle-upload
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD   # then enter when prompted: read -rs ...

  # 3. Build + full verification:
  ./scripts/build_aab.sh

docs/RELEASE.md is the owner's release checklist. The throwaway-keystore proof of this
whole path lives in docs/evidence/m4/acceptance.md. No Play Console action is in scope
here (M15 handles upload).
EOF
  exit 2
fi
[ -f "$KS" ] || fail "keystore file not found: $KS"
for t in bundletool keytool jarsigner unzip; do command -v "$t" >/dev/null || fail "missing tool: $t"; done
SDK=${ANDROID_HOME:-$HOME/Library/Android/sdk}
BT=""
# BSD sort has no -V: pick the newest build-tools with both tools by numeric compare.
for d in "$SDK"/build-tools/*/; do
  v=$(basename "$d"); maj=${v%%.*}
  case "$maj" in ''|*[!0-9]*) continue ;; esac
  [ -x "$d/zipalign" ] && [ -x "$d/apksigner" ] || continue
  if [ -z "$BT" ] || [ "$maj" -gt "${BTMAJ:-0}" ]; then BT="${d%/}"; BTMAJ=$maj; fi
done
[ -n "$BT" ] || fail "no build-tools with zipalign+apksigner under $SDK/build-tools (set ANDROID_HOME)"
"$BT/zipalign" 2>&1 | grep -q -- '-P ' || fail "$BT zipalign does not support -P (needs build-tools >= 35)"
command -v timeout >/dev/null && TO=timeout || { command -v gtimeout >/dev/null && TO=gtimeout || TO=""; }

./scripts/validate.sh || fail "validate.sh failed; refusing to package a broken build"

echo "== expected signer (from the keystore itself)"
# NOTE: this JDK's keytool/jarsigner do NOT expand env:/file: password prefixes (tested
# 2026-11-26, Homebrew OpenJDK 17); the password is piped on stdin so it never lands in
# argv, ps output, or any log. Godot itself and apksigner (env: forms) do support env vars.
printf '%s\n' "$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD" | keytool -list -keystore "$KS" -alias "$KU" -v >build/keytool.tmp 2>&1 \
  || { sed 's/^/  /' build/keytool.tmp; rm -f build/keytool.tmp; fail "keytool could not read alias '$KU' from $KS"; }
EXPECTED=$(grep -m1 -E '^[[:space:]]*SHA256:' build/keytool.tmp | sed -E 's/^[[:space:]]*SHA256:+[[:space:]]*//; s/[:[:space:]]//g' | tr 'A-F' 'a-f')
rm -f build/keytool.tmp
[ -n "$EXPECTED" ] || fail "could not read the keystore certificate SHA-256"
echo "  expected signer SHA-256: $EXPECTED"

# export_format=1 is AAB; the checked-in preset builds an APK (0) for the device gate.
cp game/export_presets.cfg build/export_presets.cfg.bak
restore() { cp build/export_presets.cfg.bak game/export_presets.cfg; }
trap restore EXIT
python3 - <<'PYEOF'
p = "game/export_presets.cfg"
s = open(p).read()
assert s.count("gradle_build/export_format=0") == 1
open(p, "w").write(s.replace("gradle_build/export_format=0", "gradle_build/export_format=1"))
print("preset switched to AAB for this export only")
PYEOF

echo "== godot --export-release (log: $LOG)"
rm -f "$OUT" "$APKS"
# 15 min cap: the gradle AAB build is minutes, but a hung export must not stall a pipeline.
if [ -n "$TO" ]; then "$TO" 900 "$G" --headless --path game --export-release "$PRESET" "$PWD/$OUT" >"$LOG" 2>&1
else "$G" --headless --path game --export-release "$PRESET" "$PWD/$OUT" >"$LOG" 2>&1; fi
code=$?
restore
trap - EXIT
grep -E "FAILURE|BUILD FAILED" "$LOG" >/dev/null && { tail -40 "$LOG"; fail "gradle reported a failed build"; }
[ -f "$OUT" ] || { grep -E "ERROR|error:" -A2 "$LOG" | head -30; fail "no AAB produced (godot exit $code; see $LOG)"; }
size=$(du -h "$OUT" | cut -f1)
echo "  AAB written: $(pwd)/$OUT ($size)"

: >"$VERIFY_LOG"
vlog() { echo "$@" | tee -a "$VERIFY_LOG"; }
vf() { vlog "FAIL: $*"; exit 1; }

vlog "== jarsigner: sign the bundle container with the upload key, then verify"
# Godot's export signs embedded artifacts but leaves the bundle container itself
# unsigned; signing the .aab with the upload key is the documented bundle step.
jarsigner -sigfile DRIFTISL -digestalg SHA-256 -sigalg SHA256withRSA \
  -keystore "$KS" "$OUT" "$KU" >>"$VERIFY_LOG" 2>&1 <<EOF || vf "jarsigner could not sign the bundle"
$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
EOF
jsout=$(jarsigner -verify "$OUT" 2>&1) || vf "jarsigner -verify failed: $jsout"
echo "$jsout" | grep -q "jar verified" || vf "jarsigner did not confirm: $jsout"
vlog "  jar verified (warnings below are normal for AAB metadata)"
echo "$jsout" | grep -vE "jar verified|^$" | sed 's/^/    /' | tee -a "$VERIFY_LOG"

vlog "== signer certificate embedded in the bundle vs the keystore certificate"
sigfile=$(unzip -Z1 "$OUT" 'META-INF/*.RSA' 'META-INF/*.DSA' 'META-INF/*.EC' | head -1)
[ -n "$sigfile" ] || vf "no signature file found inside the bundle"
unzip -p "$OUT" "$sigfile" >build/bundle-signer.tmp 2>/dev/null
actual=$(keytool -printcert -file build/bundle-signer.tmp 2>/dev/null | grep -m1 -E '^[[:space:]]*SHA256:' | sed -E 's/^[[:space:]]*SHA256:+[[:space:]]*//; s/[:[:space:]]//g' | tr 'A-F' 'a-f')
rm -f build/bundle-signer.tmp
[ "$actual" = "$EXPECTED" ] || vf "bundle signer $actual is NOT the upload certificate $EXPECTED"
vlog "  SIGNER SHA-256 $actual  (matches the keystore; recorded, nothing in git)"

vlog "== bundletool validate"
bundletool validate --bundle="$OUT" >>"$VERIFY_LOG" 2>&1 || { tail -20 "$VERIFY_LOG"; vf "bundletool validate rejected the bundle"; }
vlog "  bundle is structurally valid"

vlog "== bundle native libraries (AAB spec stores libs DEFLATEd inside the bundle; the
16 KB question for the bundle is ELF segment alignment, which survives into the APKs -
zip alignment of the final APKs is checked per-APK below with zipalign -P 16)"
python3 - "$OUT" >>"$VERIFY_LOG" 2>&1 <<'PYEOF' || vf "bundle native library ELF check failed (see $VERIFY_LOG)"
import struct, sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
libs = [i for i in z.infolist() if i.filename.startswith("base/lib/") and i.filename.endswith(".so")]
if not libs:
    raise SystemExit("no native libraries in the bundle")
methods = {("stored" if i.compress_type == zipfile.ZIP_STORED else "deflate") for i in libs}
print("  bundle native libs: %d (%s in the bundle container; bundletool re-lays them into the APKs)" % (len(libs), "/".join(sorted(methods))))
for i in libs:
    blob = z.read(i.filename)
    assert blob[:4] == b"\x7fELF" and blob[4] == 2, "not ELF64: %s" % i.filename
    e_phoff = struct.unpack_from("<Q", blob, 0x20)[0]
    e_phentsize = struct.unpack_from("<H", blob, 0x36)[0]
    e_phnum = struct.unpack_from("<H", blob, 0x38)[0]
    for k in range(e_phnum):
        off = e_phoff + k * e_phentsize
        p_type, = struct.unpack_from("<I", blob, off)
        if p_type == 1:  # PT_LOAD
            p_align = struct.unpack_from("<Q", blob, off + 48)[0]
            if p_align < 16384:
                sys.exit("PT_LOAD p_align=%d < 16384 in %s (needs a 16 KB aligned build)" % (p_align, i.filename))
    print("  ELF p_align >= 16384: %s OK" % i.filename)
PYEOF
tail -4 "$VERIFY_LOG"

vlog "== bundletool build-apks: APK set generated from this exact bundle"
# bundletool 1.18 accepts only pass:/file: (no env:); the password lives in a temp file
# under gitignored build/, 600, deleted on exit - never in argv or ps.
KSPW_TMP=$(mktemp build/.ks-pass.XXXXXX)
chmod 600 "$KSPW_TMP"
printf '%s' "$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD" >"$KSPW_TMP"
trap 'rm -f "$KSPW_TMP"' EXIT
rm -rf build/apks-verify; mkdir -p build/apks-verify
bundletool build-apks --bundle="$OUT" --output="$APKS" \
  --ks="$KS" --ks-key-alias="$KU" \
  --ks-pass "file:$KSPW_TMP" --key-pass "file:$KSPW_TMP" >>"$VERIFY_LOG" 2>&1 || { rm -f "$KSPW_TMP"; vf "build-apks failed (see $VERIFY_LOG)"; }
rm -f "$KSPW_TMP"; trap - EXIT
unzip -o -q "$APKS" -d build/apks-verify || vf "could not unpack the APK set"

vlog "== every generated APK: apksigner verify -v --print-certs + zipalign -c -P 16 -v 4 + ELF p_align"
n=0
while IFS= read -r apk; do
  n=$((n + 1))
  base=$(basename "$apk")
  out=$( "$BT/apksigner" verify -v --print-certs "$apk" 2>&1 ) || vf "apksigner rejected $base: $out"
  cert=$(echo "$out" | grep -m1 'certificate SHA-256 digest' | awk '{print $NF}' | tr 'A-F' 'a-f')
  [ "$cert" = "$EXPECTED" ] || vf "$base signer $cert is NOT the upload certificate $EXPECTED"
  echo "$out" | grep -qE "Verified using v(2|3|4) scheme .*: true" || vf "$base has no v2+ signature scheme"
  "$BT/zipalign" -c -P 16 -v 4 "$apk" >>"$VERIFY_LOG" 2>&1 || vf "zipalign -P 16 rejected $base (not 16 KB aligned)"
  python3 - "$apk" <<'PYEOF' || vf "native library p_align < 16384 inside $base (16 KB requirement)"
import struct, sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
for i in z.infolist():
    if not i.filename.endswith(".so"):
        continue
    head = z.read(i.filename)[:0x100]
    if len(head) < 0x40 or head[:4] != b"\x7fELF":
        continue
    assert head[4] == 2, "only ELF64 is expected in Android libs"
    e_phoff = struct.unpack_from("<Q", head, 0x20)[0]
    e_phentsize = struct.unpack_from("<H", head, 0x36)[0]
    e_phnum = struct.unpack_from("<H", head, 0x38)[0]
    blob = z.read(i.filename)[: e_phoff + e_phentsize * e_phnum]
    for k in range(e_phnum):
        off = e_phoff + k * e_phentsize
        p_type, = struct.unpack_from("<I", blob, off)
        if p_type == 1:  # PT_LOAD
            p_align = struct.unpack_from("<Q", blob, off + 48)[0]
            if p_align < 16384:
                sys.exit("PT_LOAD p_align=%d < 16384 in %s" % (p_align, i.filename))
PYEOF
  vlog "  PASS $base (apksigner v2+ OK, zipalign 16 KB OK, ELF p_align OK, signer matches)"
done < <(find build/apks-verify -name '*.apk' | sort)
[ "$n" -gt 0 ] || vf "the APK set contained no APKs"

vlog ""
vlog "AAB OK: $(pwd)/$OUT"
vlog "APK set OK: $(pwd)/$APKS ($n APKs verified, log: $VERIFY_LOG)"
vlog "Signer SHA-256: $EXPECTED"
vlog "Remember: this artifact's upload to Play Console is M15 owner work, not this script."