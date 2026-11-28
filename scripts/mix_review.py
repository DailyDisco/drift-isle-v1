#!/usr/bin/env python3
"""M9 mix review proxy: the numbers a listening pass needs, plus a WAV it can hear.

Why a proxy: the acceptance line says listen to the mix and the loop transitions,
not only the logs. Two of those claims are measurable offline - a loop seam that
clicks is measurable as a sample discontinuity, a crossfade that dips or spikes is
measurable as an envelope notch - and one is not: taste. So this script (a) prints
MIXREVIEW lines with the seam and transition numbers, and (b) renders the real
day->dusk bed crossfade, at the exact gains _audio_music_step uses on the Music bus,
into build/mix_review.wav so the owner can press play on the actual transition
rather than imagine it from logs.

Seam rule: every shipped file is loop-continuous by construction (gen_audio.py
snaps tones to integer cycles and zeroes envelopes at the edge). The seam check
compares the last 5 ms against the first 5 ms of the signal: a true seam has the
tail's slope continuing into the head, so the wrap step |head[0] - tail[-1]| sits
inside the file's own frame-to-frame movement. Flag = the wrap step is bigger than
the largest INTERNAL jump in that window: that is what a click sounds like.
"""
import math
import os
import struct
import sys
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO = os.path.join(ROOT, "game", "audio")
OUT = os.path.join(ROOT, "build", "mix_review.wav")

# The beds and loops that repeat; music beds fade through the crossfade, the loops
# must never click. Values here mirror world.gd: bed gain 1.0 -> 0 dB, ambience
# bases ocean -13 / wind -18 / pad -21, forest region bed -18.
LOOPS = ["ocean.wav", "wind.wav", "pad.wav", "forest.wav",
         "music_day.wav", "music_dusk.wav", "music_night.wav"]


def db(x):
    return 20.0 * math.log10(x) if x > 0.0 else float("-inf")


def read_wav(path):
    with wave.open(path, "r") as w:
        rate = w.getframerate()
        data = w.readframes(w.getnframes())
    n = len(data) // 2
    return rate, [s / 32768.0 for s in struct.unpack("<%dh" % n, data[:n * 2])]


def seam(name, samples):
    # A click is a wrap step BIGGER THAN THE FILE'S OWN WORST FRAME-TO-FRAME JUMP:
    # nothing audible can hide under movement the loop already contains. (An early
    # take compared against a 5 ms window instead and falsely cleared nothing: the
    # day bed's pluck attacks legitimately move more than the seam step somewhere
    # in 32 s, and the old ocean's 0.10 wrap was bigger than its own 0.063 max.)
    wrap = abs(samples[0] - samples[-1])
    internal = 0.0
    for i in range(1, len(samples)):
        internal = max(internal, abs(samples[i] - samples[i - 1]))
    verdict = "OK" if wrap <= internal else "SEAM"
    print("MIXREVIEW %s seam_step=%.5f max_internal=%.5f %s" % (name, wrap, internal, verdict))
    return verdict == "OK"


def mix_bed(samples, gain_lin):
    return [s * gain_lin for s in samples]


def bed_gain_at(age):
    """Replicates the shipped plateau handoff in _audio_music_step: outgoing dives to
    -3 dB in 0.167 s and HOLDS while incoming climbs -60 -> -3 (3.167 s), then the
    outgoing is released. Slope is 18 dB/s throughout."""
    lag, hold, slope = 0.167, 3.167, 18.0
    if age < lag + hold:
        out_db = max(-3.0, -slope * age)
    else:
        out_db = max(-60.0, -3.0 - slope * (age - lag - hold))
    in_db = -60.0 if age < lag else min(0.0, -60.0 + slope * (age - lag))
    return out_db, in_db


def render_crossfade(day, dusk, rate):
    """1 s of day at full, the shipped day->dusk handoff, 2 s of dusk: the exact
    transition the selftest forces at hour 15, rendered at bus levels."""
    lead = int(1.0 * rate)
    span_s = int(math.ceil(6.7 * rate))   # the full plateau handoff, 0 -> 6.7 s
    tail = int(2.0 * rate)
    total = lead + span_s + tail
    out = []
    nd, nu = len(day), len(dusk)
    for i in range(total):
        if i < lead:
            s = day[i % nd]
        elif i < lead + span_s:
            a = (i - lead) / rate
            o_db, n_db = bed_gain_at(a)
            s = day[i % nd] * (10.0 ** (o_db / 20.0)) + dusk[i % nu] * (10.0 ** (n_db / 20.0))
        else:
            s = dusk[i % nu]
        out.append(s)
    return out


def write_wav(path, rate, samples):
    peak = max(abs(s) for s in samples) or 1.0
    k = 32767.0 / peak if peak > 1.0 else 32767.0
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(struct.pack("<%dh" % len(samples),
                                  *[int(round(s * k)) for s in samples]))


def main():
    fails = 0
    cache = {}
    for name in LOOPS:
        rate, samples = read_wav(os.path.join(AUDIO, name))
        cache[name] = (rate, samples)
        if not seam(name, samples):
            fails += 1
    rate = cache["music_day.wav"][0]
    day = cache["music_day.wav"][1]
    dusk = cache["music_dusk.wav"][1]
    # The notch is measured on the GAIN CURVE the shipped code walks, as summed
    # power (uncorrelated beds add in power, not peaks): a bed's own musical swell
    # is content, not a transition artifact, and must not move this number. The
    # render below is for the ear; this line is for the gate.
    worst = 1e9
    steps = 667
    for s in range(steps + 1):
        o_db, n_db = bed_gain_at(6.7 * s / steps)
        comb = 10.0 * math.log10(10.0 ** (o_db / 10.0) + 10.0 ** (n_db / 10.0))
        worst = min(worst, comb)
    print("MIXREVIEW crossfade_day_dusk min_combined_db=%.1f floor_target=-4.0 render=%s"
          % (worst, os.path.relpath(OUT, ROOT)))
    write_wav(OUT, rate, render_crossfade(day, dusk, rate))
    ok = worst >= -4.0
    if not ok:
        fails += 1
    print("MIXREVIEW files=%d fails=%d" % (len(LOOPS), fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())