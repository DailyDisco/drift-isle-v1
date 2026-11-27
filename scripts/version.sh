#!/usr/bin/env bash
# M4 release engineering (docs/ROADMAP-1.0.md M4, work item 1).
#
#   scripts/version.sh bump patch|minor|major
#
# One source of truth: game/export_presets.cfg (version/name, version/code).
# Bumps the name (semver-style), increments version/code by 1, prepends a dated
# entry to CHANGELOG.md, and prints the new version. NOTE="..." sets the bullet
# text of the changelog entry; edit it afterwards as needed.
#
# This never touches keystores, secrets, or anything outside those two files.
set -u
cd "$(dirname "$0")/.."
CFG=game/export_presets.cfg
CHANGELOG=CHANGELOG.md

CMD=${1:-}
KIND=${2:-}
if [ "$CMD" != "bump" ]; then
  echo "usage: scripts/version.sh bump patch|minor|major"
  exit 1
fi
case "$KIND" in patch|minor|major) ;; *)
  echo "FAIL: unknown bump kind '$KIND' (want patch, minor, or major)"
  exit 1 ;;
esac
[ -f "$CFG" ] || { echo "FAIL: missing $CFG"; exit 1; }

name=$(sed -nE 's/^version\/name="(.*)"$/\1/p' "$CFG" | head -1)
code=$(sed -nE 's/^version\/code=([0-9]+)$/\1/p' "$CFG" | head -1)
if [ -z "$name" ] || [ -z "$code" ]; then
  echo "FAIL: could not read version/name or version/code from $CFG"
  exit 1
fi

# Normalise to three components so patch bumps have something to increment.
IFS='.' read -r X Y Z <<<"$name"
Z=${Z:-0}
case "$X.$Y.$Z" in
  ''.*|*[^0-9.]*) echo "FAIL: version/name '$name' is not numeric"; exit 1 ;;
esac
case "$code" in ''|*[!0-9]*) echo "FAIL: version/code '$code' is not numeric"; exit 1 ;;
esac

case "$KIND" in
  major) X=$((X + 1)); Y=0;  Z=0 ;;
  minor) Y=$((Y + 1)); Z=0 ;;
  patch) Z=$((Z + 1)) ;;
esac
NEW_NAME="$X.$Y.$Z"
NEW_CODE=$((code + 1))

python3 - "$CFG" "$CHANGELOG" "$name" "$NEW_NAME" "$code" "$NEW_CODE" "$KIND" "${NOTE:-initial entry}" <<'PYEOF'
import datetime, os, sys
cfg_path, cl_path, old_name, new_name, old_code, new_code, kind, note = sys.argv[1:9]

s = open(cfg_path).read()
old_line_name = 'version/name="%s"' % old_name
old_line_code = 'version/code=%s' % old_code
assert s.count(old_line_name) == 1, "expected exactly one %r in %s" % (old_line_name, cfg_path)
assert s.count(old_line_code) == 1, "expected exactly one %r in %s" % (old_line_code, cfg_path)
s = s.replace(old_line_name, 'version/name="%s"' % new_name)
s = s.replace(old_line_code, 'version/code=%s' % new_code)
open(cfg_path, "w").write(s)

header = ("# Changelog\n\n"
          "All notable changes to Drift Isle, newest version first. Entries are prepended by\n"
          "`scripts/version.sh bump` (see `docs/RELEASE.md`); edit the bullet text afterwards as needed.\n\n")
entry = "## %s (code %s) - %s (%s bump)\n\n- %s\n\n" % (
    new_name, new_code, datetime.date.today().isoformat(), kind, note)
old = open(cl_path).read() if os.path.exists(cl_path) else ""
if not old.strip():
    old = header
lines = old.split("\n")
idx = next((i for i, l in enumerate(lines) if l.startswith("## ")), len(lines))
lines.insert(idx, entry.rstrip("\n") + "\n")
open(cl_path, "w").write("\n".join(lines))
PYEOF
rc=$?
[ $rc -eq 0 ] || { echo "FAIL: version rewrite aborted (nothing changed if this printed first)"; exit 1; }

grep -E '^version/(name|code)=' "$CFG" | sed 's/^/  /'
echo "VERSION $NEW_NAME (code $NEW_CODE)"