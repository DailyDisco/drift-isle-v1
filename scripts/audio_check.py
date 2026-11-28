#!/usr/bin/env python3
"""Check every WAV in game/audio for clipping and silence.
Prints one AUDIOCHECK line per file plus a summary; exit 0 only when all OK."""
import math, os, struct, sys, wave

DEFAULT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "audio")


def db(x):
    return 20.0 * math.log10(x) if x > 0.0 else float("-inf")


def check(path):
    with wave.open(path, "r") as w:
        if w.getnchannels() != 1 or w.getsampwidth() != 2:
            return None, "not 16-bit mono pcm"
        data = w.readframes(w.getnframes())
    n = len(data) // 2
    if n == 0:
        return None, "empty"
    samples = struct.unpack("<%dh" % n, data[:n * 2])
    peak = max(abs(s) for s in samples) / 32768.0
    rms = math.sqrt(sum(s * s for s in samples) / n) / 32768.0
    return (db(peak), db(rms)), None


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else DEFAULT
    fails = 0
    files = sorted(f for f in os.listdir(folder) if f.endswith(".wav"))
    for name in files:
        stats, err = check(os.path.join(folder, name))
        if err:
            fails += 1
            print("AUDIOCHECK %s peak_db=-- rms_db=-- FAIL %s" % (name, err))
            continue
        peak_db, rms_db = stats
        reason = None
        if peak_db > -1.0:
            reason = "clip risk"
        elif peak_db < -40.0:
            reason = "silent"
        elif rms_db < -60.0:
            reason = "rms silence"
        status = "OK" if reason is None else "FAIL " + reason
        if reason:
            fails += 1
        print("AUDIOCHECK %s peak_db=%.1f rms_db=%.1f %s" % (name, peak_db, rms_db, status))
    print("AUDIOCHECK files=%d fails=%d" % (len(files), fails))
    sys.exit(0 if fails == 0 else 1)


if __name__ == "__main__":
    main()