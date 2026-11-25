#!/usr/bin/env bash
# Row 4's missing half: the shipped canopy look over a 15-minute touch walk, with a log collector that
# survives. `audit_probe.sh phase_session` streams one `adb logcat` pipe and that pipe died 46 s and 30 s
# into the last two runs (cause unidentified), so this run adds a second, poll-based collector beside it:
# read-only `logcat -d` dumps every 45 s into $OUT/poll/, which is duplicate-generating (so it is merged
# later, first-appearance order) but cannot lose a window the 16 MiB device buffer still holds. The same
# loop records whether the streaming pipe is alive, each cycle, which is the only evidence available about
# when it died. Nothing here clears the buffer and nothing else may touch the tablet while it runs.
cd "$(git rev-parse --show-toplevel)" || exit 1
S=TABLET_SERIAL
PKG=com.craftdigital.driftisle
OUT=${OUT:-docs/evidence/polish/p2row4keep2}
LANE=${LANE:-p4keep2}
SESSION_MINUTES=${SESSION_MINUTES:-15}
mkdir -p "$OUT/poll"
rm -f "$OUT/poll/STOP"
player_md5() { adb -s "$S" exec-out run-as "$PKG" cat files/save_player.json 2>/dev/null | md5 -q; }
# `exec-out` is an adb subcommand, not a shell one: `adb shell exec-out ...` prints
# "/system/bin/sh: exec-out: inaccessible or not found" and hashes the EMPTY string (d41d8cd9...), which makes
# a pre/post comparison pass vacuously on a dead save read. Refuse to start unless the hash is real.
SAVE_PRE_CHECK=$(player_md5)
if [ -z "$SAVE_PRE_CHECK" ] || [ "$SAVE_PRE_CHECK" = "d41d8cd98f00b204e9800998ecf8427e" ]; then
	echo "FATAL: save read returned nothing (md5 $SAVE_PRE_CHECK); fix the save path before spending a session" >&2
	exit 1
fi
{
	echo "HEAD=$(git rev-parse --short HEAD)"
	echo "ARM=shipped canopy look (no EXTRA)"
	date -Iseconds
	echo "BATTERY_START=$(adb -s "$S" shell dumpsys battery | grep -m1 level | tr -d '\r')"
	echo "SAVE_PRE=$(player_md5)"
	bash build/poll_logcat.sh "$OUT" 45 > "$OUT/poll/poll.log" 2>&1 &
	POLL=$!
	OUT="$OUT" LANE="$LANE" DEVICE="$S" SEGS=3 SESSION_MIN="$SESSION_MINUTES" ./scripts/audit_probe.sh session
	echo "SESSION_EXIT=$?"
	touch "$OUT/poll/STOP"
	wait "$POLL" 2>/dev/null
	echo "SAVE_POST=$(player_md5)"
	echo "BATTERY_END=$(adb -s "$S" shell dumpsys battery | grep -m1 level | tr -d '\r')"
} > "$OUT/runner-protocol.log" 2>&1
echo "RUNNER_A2_EXIT=$?"