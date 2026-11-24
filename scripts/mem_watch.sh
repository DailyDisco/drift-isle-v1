#!/usr/bin/env bash
# Watch the game's paging while a run is in flight, on the same clock as the engine log.
#
#   DEVICE=TABLET_SERIAL SECONDS=600 scripts/mem_watch.sh docs/evidence/polish/replay1/mem.tsv
#
# Draw calls and primitive counts measure the work the GPU is told to do. They cannot see the cost of the
# kernel deciding where a byte lives: this tablet idles at 7.5 of 7.8 GB used with gigabytes already in
# swap, so a frame can be late because something had to come back from storage. `majflt` is that count, per
# process, and it is cumulative, so differences between two samples attribute the faults to the interval
# they happened in. Rows carry epoch seconds with a decimal, which is how they get joined to PERF lines
# afterwards (scripts/minute_table.py reads the engine clock the same way).
#
# Read-only: it reads /proc and never touches the game, the save, or logcat.
set -u
D=${DEVICE:-TABLET_SERIAL}
N=${SECONDS:-600}
OUT=${1:?usage: mem_watch.sh path/to/out.tsv}
{
  echo "# epoch	pid	pkg	majflt	minflt	rss_kb	swap_kb	from the kernel's /proc, one row every ${2:-2}s"
  adb -s "$D" shell "
    end=\$(( \$(date +%s) + $N ))
    while [ \$(date +%s) -lt \$end ]; do
      pid=\$(pidof com.craftdigital.driftisle 2>/dev/null | tr ' ' '\n' | head -1)
      if [ -n \"\$pid\" ]; then
        # comm (field 2) may hold spaces and parentheses, so count fields after the last ')':
        # there a[1]=state (field 3), so minflt is a[8] and majflt a[10].
        set -- \$(awk '{i=length(\$0); while (substr(\$0,i,1) != \")\") i--; split(substr(\$0,i+2),a,\" \");
          print a[8], a[10] }' /proc/\$pid/stat 2>/dev/null)
        min=\${1:-0}; maj=\${2:-0}
        rss=\$(awk '{print \$2}' /proc/\$pid/statm 2>/dev/null)
        swp=\$(awk '/VmSwap/{print \$2}' /proc/\$pid/status 2>/dev/null)
        echo \"\$(date +%s.%N)\t\$pid\tdriftisle\t\$maj\t\$min\t\$(( rss * 4 ))\t\${swp:-0}\"
      else
        echo \"\$(date +%s.%N)\t0\tnot-running\t0\t0\t0\t0\"
      fi
      sleep 2
    done
  " 2>/dev/null | tr -d '\r'
} > "$OUT"
awk 'NR>1 && NF' "$OUT" | tail -2
awk 'END{print NR-1" samples -> '"$OUT"'"}' "$OUT"