#!/bin/bash
# The roadmap section 2.1 save vault: take every save* file off the tablet, prove the copy with the
# device's own md5sum AND the local md5, and later prove the profile still holds exactly those bytes.
#
#   ./scripts/save_vault.sh backup  build/save-vault/m14-soak-20261129-1430
#   ./scripts/save_vault.sh check   build/save-vault/m14-soak-20261129-1430
#   ./scripts/save_vault.sh restore build/save-vault/m14-soak-20261129-1430
#
# Why it exists: scripts/verify_adhoc.sh rescues the saves it is about to have wiped by `pm clear`, but
# that rescue lives inside the gate and is overwritten by the next gate run. M14 spends device time in
# three separate batches, and section 2.1 asks for a backup that is verified before the work, re-checked
# after it, and re-checked again at milestone close. `backup` is a stop, not a warning, on any file that
# exists but cannot be read, is empty, or is not JSON (a rescue holding "No such file or directory"
# restores as a save and destroys the lane it replaced). Recorded absence is state too: `presence.txt`
# is the full list as it was, so `check` can tell a vanished file from one that never existed and
# `restore` can sweep test litter the run created.
#
# Never commit the vault: it lives under build/ (gitignored) and holds player bytes.
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
cmd=${1:-}
D=${2:-}

die() { echo "VAULT STOP: $1"; exit 2; }
[ -n "$cmd" ] && [ -n "$D" ] || die "usage: save_vault.sh backup|check|restore <dir>"

# The list has to come from the device, never from a fixed name list: M1 added `.bak` and
# `.corrupt.<epoch>` siblings, and a vault that assumes two names loses whatever a later milestone adds.
device_list() {
	adb -s "$S" shell "run-as $PKG sh -c 'cd files 2>/dev/null && ls'" 2>/dev/null </dev/null \
		| tr -d '\r' | grep -E '^save' | sort
}
device_md5() {
	adb -s "$S" shell "run-as $PKG md5sum files/$1" 2>/dev/null </dev/null | awk '{print $1}' | tr -d '\r'
}

case "$cmd" in
backup)
	[ -e "$D" ] && die "$D already exists; use a fresh timestamped vault directory"
	mkdir -p "$D" || die "cannot create $D"
	device_list > "$D/presence.txt" || die "cannot list files/ on $S"
	: > "$D/index.tsv"
	[ -s "$D/presence.txt" ] || { echo "VAULT NOTE: no save* file on the device (a fresh install is an empty profile, not a failure)"; }
	while IFS= read -r SV; do
		[ -n "$SV" ] || continue
		adb -s "$S" exec-out "run-as $PKG cat files/$SV" > "$D/$SV" 2>/dev/null </dev/null \
			|| die "$SV exists on the device but could not be copied (section 2.1: stop before the work)"
		[ -s "$D/$SV" ] || die "$SV copied empty"
		case "$SV" in
		*.corrupt.*|*.tmp) : ;;   # quarantined and partial payloads are copied verbatim by definition
		*) python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$D/$SV" 2>/dev/null </dev/null \
			|| die "$SV copied but the bytes are not JSON (contaminated read?)" ;;
		esac
		LOCAL=$(md5 -q "$D/$SV")
		REMOTE=$(device_md5 "$SV")
		[ "$LOCAL" = "$REMOTE" ] || die "$SV: local md5 $LOCAL != on-device md5 ${REMOTE:-unreadable}"
		printf "%s\t%s\t%s\n" "$SV" "$(wc -c < "$D/$SV" | tr -d ' ')" "$LOCAL" >> "$D/index.tsv"
		echo "  vault: $SV $(wc -c < "$D/$SV" | tr -d ' ') bytes, md5 $LOCAL (device md5 matches)"
	done < "$D/presence.txt"
	echo "VAULT OK $D ($(wc -l < "$D/index.tsv" | tr -d ' ') file(s))"
	;;
check)
	[ -f "$D/index.tsv" ] && [ -f "$D/presence.txt" ] || die "$D is not a vault (no index.tsv/presence.txt)"
	NOW=$(mktemp)
	device_list > "$NOW" || { rm -f "$NOW"; die "cannot list files/ on $S"; }
	drift=0
	while IFS= read -r SV; do
		[ -n "$SV" ] || continue
		WANT=$(awk -F'\t' -v n="$SV" '$1==n{print $3}' "$D/index.tsv")
		[ -n "$WANT" ] || continue
		LIVE=$(device_md5 "$SV")
		if [ -z "$LIVE" ]; then echo "  DRIFT $SV is gone from the device"; drift=1
		elif [ "$LIVE" != "$WANT" ]; then echo "  DRIFT $SV device md5 $LIVE != vault $WANT"; drift=1; fi
	done < "$D/presence.txt"
	while IFS= read -r SV; do
		[ -n "$SV" ] || continue
		grep -qx "$SV" "$D/presence.txt" || { echo "  LITTER $SV was not on the device when the vault was taken"; drift=1; }
	done < "$NOW"
	rm -f "$NOW"
	if [ $drift -eq 0 ]; then echo "VAULT INTACT $D (every save* md5 matches, no new save* files)"; exit 0; fi
	echo "VAULT DRIFT $D - restore before launching the game (scripts/save_vault.sh restore $D)"
	exit 1
	;;
restore)
	[ -f "$D/index.tsv" ] || die "$D is not a vault (no index.tsv)"
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1 </dev/null
	# index.tsv is name<TAB>bytes<TAB>md5: read the fields, not the whole line as a filename (the first
	# run of this loop handed `save_audit.json\t5375\t...` to `[ -f ]` and stopped the restore).
	while IFS=$'\t' read -r SV _ _; do
		[ -n "$SV" ] || continue
		[ -f "$D/$SV" ] || die "$SV is in the index but not in $D"
		WANT=$(md5 -q "$D/$SV")
		adb -s "$S" push "$D/$SV" /data/local/tmp/vault.json >/dev/null 2>&1 </dev/null \
			|| die "push failed for $SV"
		adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && cp /data/local/tmp/vault.json files/$SV && md5sum files/$SV'" \
			2>/dev/null </dev/null | grep -qi "$WANT" || die "$SV did not restore to md5 $WANT"
		adb -s "$S" shell rm -f /data/local/tmp/vault.json >/dev/null 2>&1 </dev/null
		echo "  restored $SV (md5 $WANT)"
	done < "$D/index.tsv"
	# Test litter: a .bak the run rotated or a lane it created is not the player's game.
	device_list > /tmp/vault-now.txt || die "cannot list files/ after restore"
	while IFS= read -r SV; do
		[ -n "$SV" ] || continue
		grep -qx "$SV" "$D/presence.txt" || {
			adb -s "$S" shell "run-as $PKG rm -f files/$SV" >/dev/null 2>&1 </dev/null
			echo "  removed test-created $SV (absent when the vault was taken)"
		}
	done < /tmp/vault-now.txt
	# Android can bring the app back and autosave over the restore; the gate enforces 25 s (POSTCHECK
	# overrides it only for the self-test), and the
	# vault's own re-check runs here so a caller that ignores the drift line cannot miss a bad restore.
	sleep "${POSTCHECK:-25}"
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1 </dev/null
	exec "$0" check "$D"
	;;
*) die "unknown command '$cmd' (backup check restore)" ;;
esac
