"""Synthesises the promo's soundtrack (original, no samples) into work/music.wav.

120 BPM (a beat = 0.5 s) so cuts land on beats. Timeline matches index.html:
0-4 intro | 4-10 footage | 10-20 evolution | 20-23 logo | 23-35 app | 35-42 battle | 42-47 outro
"""

from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

SR = 44100
DUR = 47.0
N = int(SR * DUR)
rng = np.random.default_rng(7)
L = np.zeros(N)
R = np.zeros(N)


def note(name):
    names = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}
    return 440.0 * 2 ** ((names[name[:-1]] + 12 * (int(name[-1]) - 4)) / 12)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, "low", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x)


def add(t0, sig, gain=1.0, pan=0.0):
    i = int(t0 * SR)
    if i >= N:
        return
    sig = sig[: N - i]
    L[i : i + len(sig)] += sig * gain * (1 - max(0, pan))
    R[i : i + len(sig)] += sig * gain * (1 + min(0, pan))


def env(n, a=0.005, d=0.2):
    t = np.arange(n) / SR
    return np.minimum(1, t / a) * np.exp(-t / d)


def saw(f, dur):
    t = np.arange(int(dur * SR)) / SR
    return 2 * ((t * f) % 1) - 1


def kick(gain=1.0):
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    f = 45 + 110 * np.exp(-t * 30)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7) * gain


def snare():
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    return hp(rng.standard_normal(n), 1200) * np.exp(-t * 18) * 0.5 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 25) * 0.5


def hat(open_=False):
    n = int((0.18 if open_ else 0.05) * SR)
    return hp(rng.standard_normal(n), 7000, 4) * env(n, 0.001, 0.06 if open_ else 0.015)


def boom():
    n = int(2.0 * SR)
    t = np.arange(n) / SR
    f = 38 + 60 * np.exp(-t * 6)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 1.6)
    s += lp(rng.standard_normal(n), 900) * np.exp(-t * 4) * 0.6
    return s


def riser(dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    k = t / dur
    noise = hp(rng.standard_normal(n), 2000) * k**2 * 0.35
    f = 200 + 1600 * k**2
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * k**2 * 0.15
    return noise + tone


def whoosh(dur=0.4):
    n = int(dur * SR)
    t = np.arange(n) / SR
    shape = np.sin(np.pi * t / dur) ** 2
    return lp(rng.standard_normal(n), 2500) * shape * 0.5


def zap():
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    f = 1800 * np.exp(-t * 14) + 120
    return np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.exp(-t * 12) * 0.25


def pad(freqs, t0, dur, gain=0.12, cutoff=1400):
    sig = sum(saw(f * d, dur) for f in freqs for d in (0.996, 1.004))
    n = len(sig)
    t = np.arange(n) / SR
    shape = np.minimum(1, t / 0.4) * np.minimum(1, (dur - t) / 0.3)
    s = lp(sig, cutoff) * shape / len(freqs)
    add(t0, s, gain, -0.3)
    add(t0, s, gain, 0.3)


CHORDS = {
    "Am": ["A3", "C4", "E4"], "F": ["F3", "A3", "C4"], "C": ["C4", "E4", "G4"], "G": ["G3", "B3", "D4"],
    "A": ["A3", "C#4", "E4"], "D": ["D4", "F#4", "A4"], "E": ["E3", "G#3", "B3"],
}
ROOT = {"Am": "A1", "F": "F1", "C": "C2", "G": "G1", "A": "A1", "D": "D2", "E": "E1"}
PROG = ["Am", "F", "C", "G"]


def chord_at(t):
    return PROG[int(t // 2) % 4]


def bass_bar(t0, ch, gain=0.35, eighths=True):
    f = note(ROOT[ch])
    for i in range(4 if not eighths else 8):
        st = 0.5 if not eighths else 0.25
        s = lp(saw(f, st * 0.9), 500) * env(int(st * 0.9 * SR), 0.004, 0.18)
        add(t0 + i * st, s, gain)


def arp_bar(t0, ch, gain=0.08):
    fs = [note(n) * 2 for n in CHORDS[ch]]
    for i in range(16):
        f = fs[[0, 1, 2, 1][i % 4]] * (2 if i % 8 >= 4 else 1)
        t = np.arange(int(0.12 * SR)) / SR
        s = np.sign(np.sin(2 * np.pi * f * t)) * np.exp(-t * 22)
        add(t0 + i * 0.125, lp(s, 3500), gain, 0.4 if i % 2 else -0.4)


def drums(t0, t1, snares=True, fast_hats=False):
    t = t0
    while t < t1 - 1e-6:
        add(t, kick(), 0.9)
        add(t + 0.25, hat(), 0.25)
        if fast_hats:
            add(t + 0.125, hat(), 0.15)
            add(t + 0.375, hat(), 0.15)
        beat = int(round((t - t0) / 0.5))
        if snares and beat % 2 == 1:
            add(t, snare(), 0.45)
        t += 0.5


# ---- arrangement ----
# 0-4 intro
pad([note(n) for n in CHORDS["Am"]] + [note("A2")], 0.0, 4.0, 0.10, 900)
add(0.3, boom(), 0.35)
add(3.0, riser(1.0), 0.8)
# 4-10 footage groove
for b in range(3):
    t0 = 4 + b * 2
    ch = chord_at(t0)
    bass_bar(t0, ch)
    pad([note(n) for n in CHORDS[ch]], t0, 2.0, 0.08)
drums(4, 9.5, snares=False)
add(9.0, riser(1.0), 0.9)
# 10-20 evolution: full, an impact per stage
for b in range(5):
    t0 = 10 + b * 2
    ch = chord_at(t0)
    bass_bar(t0, ch, 0.38)
    arp_bar(t0, ch, 0.07 + b * 0.008)
    pad([note(n) for n in CHORDS[ch]], t0, 2.0, 0.09, 1800)
drums(10, 20)
for st in (10.0, 12.5, 15.0, 17.5):
    add(st, boom(), 0.7)
for st in (12.5, 15.0, 17.5):
    add(st - 0.7, riser(0.7), 0.6)
add(19.0, riser(1.0), 0.9)
# 20-23 logo: breath
add(20.0, boom(), 0.9)
pad([note(n) for n in CHORDS["C"]] + [note("C3")], 20.0, 3.0, 0.12, 2200)
add(22.0, riser(1.0), 0.7)
# 23-35 app showcase
for b in range(6):
    t0 = 23 + b * 2
    ch = PROG[b % 4]
    bass_bar(t0, ch, 0.36)
    pad([note(n) for n in CHORDS[ch]], t0, 2.0, 0.07)
    add(t0 - 0.2 if b else t0, whoosh(), 0.5)
drums(23, 35)
add(34.0, riser(1.0), 0.8)
# 35-42 battle
add(35.0, boom(), 0.9)
for b in range(2):
    t0 = 35 + b * 1.25
    bass_bar(t0, "Am" if b == 0 else "F", 0.4)
drums(35, 37.25, snares=True, fast_hats=True)
for z in (36.25, 36.55, 36.85):
    add(z, zap(), 0.8, 0.3)
add(37.0, riser(0.78), 1.0)
add(37.78, boom(), 1.1)
add(37.78, hp(rng.standard_normal(int(0.6 * SR)), 3000) * env(int(0.6 * SR), 0.001, 0.15), 0.5)
add(38.2, lp(rng.standard_normal(int(1.4 * SR)), 5000) * env(int(1.4 * SR), 0.01, 0.5), 0.25)  # deletion crackle
for b, ch in enumerate(["F", "G", "A"]):
    t0 = 39.2 + b * 0.9
    pad([note(n) for n in CHORDS[ch]] + [note(ROOT[ch]) * 2], t0, 0.95 if b < 2 else 2.0, 0.14, 2600)
    add(t0, kick(), 0.9)
# 42-47 outro
add(42.0, boom(), 0.8)
pad([note(n) for n in CHORDS["Am"]] + [note("A2"), note("E4") * 2], 42.0, 5.0, 0.12, 2000)
drums(42, 44, snares=True)
bass_bar(42, "Am", 0.35)
bass_bar(44, "F", 0.25, eighths=False)

# ---- master ----
mix = np.stack([L, R], 1)
mix = np.tanh(mix * 1.2)
fade = np.ones(N)
fade[-int(1.2 * SR):] = np.linspace(1, 0, int(1.2 * SR))
mix *= fade[:, None]
mix /= np.max(np.abs(mix)) + 1e-9
out = Path(__file__).resolve().parent / "work" / "music.wav"
wavfile.write(out, SR, (mix * 0.89 * 32767).astype(np.int16))
print("wrote", out)
