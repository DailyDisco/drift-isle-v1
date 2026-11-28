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


# --- ocean: filtered brown noise with a slow swell envelope, seamless via a periodic
#     noise source and a pre-warmed filter state (M9: the first take restarted the
#     hash noise at sample 0 and left a 0.10 sample-step at the wrap, a real loop click)
def ocean():
    n = int(RATE * 8.0)
    src = noise_fn(n, 12.9898, 43758.5453)  # the frame hash repeats every 8 s exactly
    brown = [0.0]
    def fn(t):
        brown[0] = brown[0] * 0.985 + src(t) * 0.015
        swell = 0.55 + 0.45 * (0.5 - 0.5 * math.cos(2 * math.pi * t / 8.0))
        # shipped file saturated the int16 clamp at 0 dBFS; M9 audio_check needs <= -3 dB headroom
        return brown[0] * 26.0 * swell * 0.277
    for j in range(2 * n):  # drive the brown state into its periodic steady state
        fn(j / RATE)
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

# --- shared helpers for the M9 additions; nothing above this line changes

def noise_fn(period_samples, k, c):
    # deterministic pseudo-noise; the frame hash repeats every period_samples so the
    # signal loops seamlessly when the file is exactly that many samples long
    def fn(t):
        h = int(t * RATE) % period_samples
        return math.sin(h * k) * c % 1 - 0.5
    return fn

def snap(freq, length):
    # nearest frequency with an integer number of cycles per file (loop-safe tone)
    return round(freq * length) / length

def make_lp(cut):
    # one-pole lowpass; state lives in the closure across the write() sweep
    a = math.exp(-2 * math.pi * cut / RATE)
    state = [0.0]
    def fn(x):
        state[0] = a * state[0] + (1.0 - a) * x
        return state[0]
    return fn

def make_bp(freq, q):
    # two-pole bandpass resonance; state lives in the closure across the sweep
    w = 2 * math.pi * freq / RATE
    r = math.exp(-w / q)
    b = 1.0 - r
    s = [0.0, 0.0]
    def fn(x):
        s[1] = r * s[1] + b * x
        s[0] = r * s[0] + b * s[1]
        return s[0]
    return fn


# --- music beds: tones snapped to multiples of 1/length, envelope and tremolo periods
#     divide the file length exactly, and pluck or bell tails either decay to silence
#     before the seam or wrap around it, so the loop is continuous

def music_day():
    # brighter major-key plucked arpeggio (C G Am F, one chord per 4 s) over a quiet pad
    L = 32.0
    chords = [[snap(f, L) for f in c] for c in
              ([261.63, 329.63, 392.0], [196.0, 246.94, 392.0],
               [220.0, 261.63, 329.63], [174.61, 220.0, 261.63])]
    arp = [0, 1, 2, 1, 0, 2, 1, 2]
    def pluck(s, slot, d):
        f = chords[(slot // 8) % 4][arp[slot % 8]]
        tau = 1.0 + 0.3 * ((slot % 4) == 0)
        env = 0.4 * min(1.0, d / 0.008) * math.exp(-d / tau)
        return s + env * (math.sin(2 * math.pi * f * d) + 0.32 * math.sin(2 * math.pi * f * 2 * d)
                          + 0.12 * math.sin(2 * math.pi * f * 3 * d))
    def fn(t):
        ci = int(t / 4.0) % 4
        local = (t % 4.0) / 4.0
        swell = 0.5 - 0.5 * math.cos(2 * math.pi * local)  # zero at every chord edge
        s = 0.0
        for f in chords[ci]:  # quiet pad an octave below the chord, silent at chord edges
            s += math.sin(2 * math.pi * (f * 0.5) * t) * 0.03
        s *= swell
        slot = int(t / 0.5)
        if slot < 64:
            s = pluck(s, slot, t - slot * 0.5)
        if t < 5.0:  # wrap-around tails of the last bar's plucks keep the seam alive
            for wslot in range(56, 64):
                d = t - (wslot * 0.5 - L)
                if d < 5.0:
                    s = pluck(s, wslot, d)
        return s * 0.62
    return fn

def music_dusk():
    # warmer, slower minor-7 chord swells, one chord per 3 s over a 36 s bed; the
    # raised-cosine swell is exactly zero at every chord edge, seam included
    L = 36.0
    chords = [[snap(f, L) for f in c] for c in
              ([220.0, 261.63, 329.63, 392.0], [196.0, 246.94, 293.66, 349.23],
               [174.61, 220.0, 261.63, 311.13], [164.81, 207.65, 246.94, 293.66])]
    def fn(t):
        ci = int(t / 3.0) % 4
        local = (t % 3.0) / 3.0
        swell = 0.5 - 0.5 * math.cos(2 * math.pi * local)
        s = 0.0
        for f in chords[ci]:
            s += math.sin(2 * math.pi * f * t) * 0.07
            s += math.sin(2 * math.pi * f * 2.0 * t) * 0.02
        return s * swell * 0.68
    return fn

def music_night():
    # sparse low sustained pad (Cmaj7 voicing, tones snapped to 1/40 Hz so the 40 s
    # loop is exact), slow breath, and two very soft high bells well inside the window
    L = 40.0
    parts = [snap(f, L) for f in (65.41, 98.0, 130.81, 164.81)]
    bells = [snap(1568.0, L), snap(2349.3, L)]
    def fn(t):
        s = 0.0
        for f in parts:
            s += math.sin(2 * math.pi * f * t) * 0.075
            s += math.sin(2 * math.pi * f * 2 * t) * 0.02
        s *= 0.72 + 0.28 * math.sin(2 * math.pi * t / 8.0)  # 8 s breath, divides 40
        for bt in (9.0, 25.0):
            if bt <= t < bt + 3.0:
                d = t - bt
                env = min(1.0, d / 0.02) * math.exp(-d / 1.1)  # -42 dB before the window ends
                s += env * 0.05 * (math.sin(2 * math.pi * bells[0] * d)
                                   + 0.3 * math.sin(2 * math.pi * bells[1] * d))
        return s * 0.8
    return fn


# --- forest ambience: wrap-periodic noise wind and leaf rustle; tremolo periods divide
#     the 9 s length and the lowpass is pre-warmed to its periodic steady state, so the
#     seam is continuous; bird chirps sit inside the window

def forest():
    n = int(RATE * 9.0)
    slow = noise_fn(n, 12.9898, 43758.5453)
    fast = noise_fn(n, 78.233, 12543.987)
    lp = make_lp(420.0)
    for j in range(2 * n):  # drive the lowpass into its periodic steady state
        lp(slow(j / RATE))
    def fn(t):
        w = lp(slow(t)) * 1.5
        wt = 0.6 + 0.4 * (0.5 - 0.5 * math.cos(2 * math.pi * t / 4.5))  # 4.5 s divides 9
        rust = (fast(t) - fast((t - 1.0 / RATE) % 9.0)) * 0.7  # highpassed rustle, wrap-safe
        rt = 0.5 + 0.5 * (0.5 - 0.5 * math.cos(2 * math.pi * t / 3.0))  # 3 s divides 9
        s = w * wt * 0.30 + rust * rt * 0.16
        for ct in (2.5, 6.5):
            if ct <= t < ct + 0.34:
                d = t - ct
                f = 2600.0 + 1500.0 * (d / 0.3)
                env = math.exp(-(d / 0.07) ** 2) * 0.5 * (0.5 - 0.5 * math.cos(2 * math.pi * d / 0.04))
                s += env * 0.08 * math.sin(2 * math.pi * f * d)
        return s * 0.85
    return fn


# --- one-shot cues

def gull():
    # two descending vibrato wails, second a fifth lower
    def fn(t):
        s = 0.0
        for st, f0, f1 in ((0.02, 820.0, 540.0), (0.6, 620.0, 410.0)):
            d = t - st
            if 0.0 <= d < 0.5:
                g = min(1.0, d / 0.04) * min(1.0, (0.5 - d) / 0.12)
                f = f0 + (f1 - f0) * (d / 0.5)
                s += g * math.sin(2 * math.pi * f * d + 0.7 * math.sin(2 * math.pi * 7.0 * d))
        return s * 0.62
    return fn

def fire():
    # deterministic crackle bursts over a low rumble (lowpassed period-2.5 s noise)
    rum = noise_fn(int(RATE * 2.5), 12.9898, 43758.5453)
    nz = noise_fn(1 << 30, 91.7, 24634.6341)
    lp = make_lp(120.0)
    def fn(t):
        s = lp(rum(t)) * 5.0
        s *= 0.7 + 0.3 * math.sin(2 * math.pi * t / 1.25)  # 1.25 s divides 2.5
        for ct, amp in ((0.1, 0.30), (0.35, 0.22), (0.7, 0.34), (1.05, 0.18),
                        (1.4, 0.30), (1.75, 0.24), (2.1, 0.20)):
            d = t - ct
            if 0.0 <= d < 0.04:
                s += (nz(t) - nz(max(0.0, t - 1.0 / RATE))) * amp * math.exp(-d * 180.0) * 2.0
        return s * 0.8
    return fn

def mill():
    # slow wood creak: one-pole sweep with rising cutoff (150 -> 1100 Hz) plus a soft thud
    nz = noise_fn(1 << 30, 12.9898, 43758.5453)
    state = [0.0]
    def fn(t):
        s = 0.0
        if t < 1.4:
            a = math.exp(-2 * math.pi * (150.0 + 950.0 * (t / 1.4)) / RATE)
            state[0] = a * state[0] + (1.0 - a) * nz(t)
            s = state[0] * 3.2 * (0.25 + 0.75 * abs(math.sin(2 * math.pi * t / 0.45))) \
                * min(1.0, t / 0.15) * min(1.0, (1.4 - t) / 0.3)
        d = t - 1.5
        if d >= 0.0:
            s += 0.45 * math.exp(-d / 0.09) * math.sin(2 * math.pi * 68.0 * d)
        return s * 0.7
    return fn

def lighthouse():
    # deep foghorn: 110 Hz pair with slight detune, 0.25 s attack, 1.2 s hold, decay
    def fn(t):
        env = min(1.0, t / 0.25) * math.exp(-max(0.0, t - 1.45) / 0.28)
        s = math.sin(2 * math.pi * 110.0 * t) + 0.8 * math.sin(2 * math.pi * 110.7 * t)
        s += 0.25 * math.sin(2 * math.pi * 220.0 * t)
        return s * env * 0.24
    return fn


# --- footsteps: each a distinct spectral character

def foot_sand():
    # lowpassed noise puff
    lp = make_lp(600.0)
    def fn(t):
        nz = noise_fn(1 << 30, 12.9898, 43758.5453)
        env = (0.5 - 0.5 * math.cos(2 * math.pi * t / 0.12)) ** 1.5
        return lp(nz(t)) * 2.5 * env * 0.72
    return fn

def foot_grass():
    # highpassed noise rustle
    def fn(t):
        nz = noise_fn(1 << 30, 78.233, 12543.987)
        hp = nz(t) - nz(max(0.0, t - 1.0 / RATE))
        env = 0.5 - 0.5 * math.cos(2 * math.pi * t / 0.1)
        return hp * 0.86 * env * 0.7
    return fn

def foot_rock():
    # short bright tick
    def fn(t):
        nz = noise_fn(1 << 30, 91.7, 24634.6341)
        hp = nz(t) - nz(max(0.0, t - 1.0 / RATE))
        env = math.exp(-t / 0.016) * min(1.0, t / 0.0015)
        return hp * 1.05 * env * 0.6
    return fn

def foot_wood():
    # damped low-mid knock: filtered click plus a short 180 Hz damped sine
    def fn(t):
        nz = noise_fn(1 << 30, 12.9898, 43758.5453)
        hp = (nz(t) - nz(max(0.0, t - 1.0 / RATE))) * 3.0 * math.exp(-t / 0.006)
        body = 0.4 * math.exp(-t / 0.022) * math.sin(2 * math.pi * 180.0 * t)
        return (hp + body) * 0.25
    return fn

def foot_water():
    # bandpassed noise burst, fast attack, ~150 ms decay
    bp = make_bp(900.0, 1.6)
    def fn(t):
        nz = noise_fn(1 << 30, 78.233, 12543.987)
        env = min(1.0, t / 0.005) * math.exp(-max(0.0, t - 0.01) / 0.15)
        return bp(nz(t)) * 4.0 * env * 0.7
    return fn


# --- UI

def click():
    # very short soft highpass tick
    def fn(t):
        nz = noise_fn(1 << 30, 91.7, 24634.6341)
        hp = (nz(t) - nz(max(0.0, t - 1.0 / RATE))) * 1.5
        env = math.exp(-t / 0.008) * min(1.0, t / 0.001)
        return hp * env * 0.6
    return fn

def blip():
    # 520 Hz sine, 60 ms decay, quiet second harmonic
    def fn(t):
        env = min(1.0, t / 0.003) * math.exp(-t / 0.06)
        return env * (math.sin(2 * math.pi * 520.0 * t) + 0.22 * math.sin(2 * math.pi * 1040.0 * t)) * 0.5
    return fn

write("ocean.wav", 8.0, ocean())
write("wind.wav", 11.0, wind())
write("pad.wav", 16.0, pad())
write("chime.wav", 0.9, chime())

write("music_day.wav", 32.0, music_day())
write("music_dusk.wav", 36.0, music_dusk())
write("music_night.wav", 40.0, music_night())
write("forest.wav", 9.0, forest())
write("gull.wav", 1.2, gull())
write("fire.wav", 2.5, fire())
write("mill.wav", 1.8, mill())
write("lighthouse.wav", 2.2, lighthouse())
write("foot_sand.wav", 0.12, foot_sand())
write("foot_grass.wav", 0.1, foot_grass())
write("foot_rock.wav", 0.08, foot_rock())
write("foot_wood.wav", 0.1, foot_wood())
write("foot_water.wav", 0.18, foot_water())
write("click.wav", 0.06, click())
write("blip.wav", 0.09, blip())
print("ok")
