# Why the A/B prints never appeared

Symptom: every `build/m14e_*.log` contains zero `^AB ` lines, which reads as "the switches never
fired".

Cause: they fire. `scripts/run_desktop.sh` line 18 runs the game as

```
"$G" --path game ... -- ${EXTRA:---shot} >build/run.log 2>&1 &
```

so the game's stdout goes to `build/run.log`, not to the caller's log, and each run truncates it.
The `EXTRA` flags do arrive (the shots render with them), and `print("AB ...")` runs; the text just
never reaches `build/m14e_*.log`. `PROBE G` lines show up only because the harness forwards those
itself.

Fix in the probe, one line per run:

```
cp build/run.log "build/ab_${name}.log"
grep -c '^AB ' "build/ab_${name}.log"
```

Then bisect on `build/ab_*.log`, not on `build/m14e_*.log`. A probe run whose `AB` count is zero is
still diagnostic: it means the flag was not in `EXTRA`, or the app did not restart.

Keep the switches; they are the right instrument.
