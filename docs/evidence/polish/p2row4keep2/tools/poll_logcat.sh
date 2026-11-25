#!/usr/bin/env bash
# Poll-based engine-log collector: read-only `adb logcat -d` dumps into <dir>/poll/, every <interval> s,
# until <dir>/poll/STOP appears. A streaming `adb logcat` pipe dies silently on its own in this
# environment (measured: 46 s and 30 s into two 15-minute sessions), and a dead pipe is invisible from the
# outside, so a session's measurement can be 18 samples while the run reports success. Repeated `-d` dumps
# duplicate lines - merge them later, keeping first-appearance order - but they cannot lose a window that the
# 16 MiB device buffer still holds. Each cycle also records whether a streaming pipe is still alive, which is
# the only evidence available about when it died. This script never clears the buffer.
set -u
DIR=$1
INTERVAL=${2:-45}
SERIAL=${DEVICE:-TABLET_SERIAL}
mkdir -p "$DIR/poll"
rm -f "$DIR/poll/STOP"
n=0
while [ ! -f "$DIR/poll/STOP" ]; do
	n=$((n + 1))
	f="$DIR/poll/dump-$(printf %03d "$n").log"
	adb -s "$SERIAL" logcat -d -s godot:V > "$f" 2>/dev/null
	echo "dump $n epoch=$(date +%s) stream_pipe_procs=$(pgrep -f 'logcat -v time -s godot' | wc -l | tr -d ' ') lines=$(wc -l < "$f" | tr -d ' ')" \
		>> "$DIR/poll/collector-status.log"
	sleep "$INTERVAL"
done
echo "poll collector stopped after $n dumps"