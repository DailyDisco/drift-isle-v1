#!/usr/bin/env python3
"""Generate Drift Isle's ambient audio: looping ocean, wind, pad + a discovery chime.
Pure stdlib; deterministic. Writes into game/audio/."""
import math, os, struct, wave

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "audio")
os.makedirs(OUT, exist_ok=True)
RATE = 22050


def wav(name, samples):
    path = os.path.join(OUT, name)
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", max(-32767, min(32767, int(s * 32767)))) for s in samples))
    print(name, round(os.path.getsize(path) / 1024), "KB")


def write(name, seconds, fn):
    n = int(RATE * seconds)
    wav(name, [fn(i / RATE) for i in range(n)])


# --- ocean: filtered brown noise with a slow swell envelope, seamless via crossfade
def ocean():
    brown = 0.0
    def fn(t):
        nonlocal brown
        white = math.sin(t * 12345.678) * 0.5  # cheap deterministic pseudo-noise
        h = int(t * RATE)
        white = math.sin(h * 12.9898) * 43758.5453 % 1 - 0.5
        brown = brown * 0.985 + white * 0.015
        swell = 0.55 + 0.45 * (0.5 - 0.5 * math.cos(2 * math.pi * t / 8.0))
        return brown * 26.0 * swell
    return fn

def wind():
    def fn(t):
        h = int(t * RATE)
        white = math.sin(h * 78.233) * 12543.987 % 1 - 0.5
        gust = 0.4 + 0.6 * (0.5 - 0.5 * math.cos(2 * math.pi * t / 11.0))
        tone = 0.06 * math.sin(2 * math.pi * 196.0 * t * (1.0 + 0.02 * gust))
        return (white * 0.35 + tone) * gust * 0.8
    return fn

def pad():
    # slow Am - F - C - G pad, one chord per 4 s, gentle attack/release, seamless
    chords = [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [130.81, 196.0, 261.63], [196.0, 246.94, 293.66]]
    def fn(t):
        ci = int(t / 4.0) % 4
        local = (t % 4.0) / 4.0
        env = min(1.0, local / 0.25) * min(1.0, (1.0 - local) / 0.25)
        s = 0.0
        for f in chords[ci]:
            s += math.sin(2 * math.pi * f * t) * 0.09
            s += math.sin(2 * math.pi * f * 2.001 * t) * 0.03
        return s * env
    return fn

def chime():
    def fn(t):
        if t > 0.9:
            return 0.0
        env = math.exp(-t * 4.5)
        return env * (math.sin(2 * math.pi * 880.0 * t) * 0.5 + math.sin(2 * math.pi * 1318.5 * t) * 0.3 + math.sin(2 * math.pi * 1760 * t) * 0.15) * 0.6
    return fn

write("ocean.wav", 8.0, ocean())
write("wind.wav", 11.0, wind())
write("pad.wav", 16.0, pad())
write("chime.wav", 0.9, chime())
print("ok")