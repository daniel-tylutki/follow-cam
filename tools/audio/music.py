"""Three looping tracks. Each has a full mix and an "air" stem (same tempo and key, no drums) that the game fades
to while the rider is off the ground. Notes wrap around the loop end, reverb and echo are circular: no seams."""
from functools import lru_cache
import numpy as np
from dsp import *

HZ = lambda m: 440.0 * 2 ** ((m - 69) / 12)


class Track:
    def __init__(self, bpm, bars):
        self.beat = 60.0 / bpm
        self.n = int(round(bars * 4 * self.beat * SR))
        self.bars = bars
        self.dry = np.zeros((2, self.n))
        self.wet = np.zeros((2, self.n))

    def add(self, beat, x, gain=1.0, pan=0.0, send=0.0):
        i = int(beat * self.beat * SR) % self.n
        lr = np.array([[np.cos((pan + 1) * np.pi / 4)], [np.sin((pan + 1) * np.pi / 4)]]) * gain
        k = min(len(x), self.n - i)          # the rest wraps around to the start of the loop
        for b, g in ((self.dry, 1.0), (self.wet, send)):
            if g:
                b[:, i:i + k] += x[:k] * lr * g
                if k < len(x):
                    b[:, :len(x) - k] += x[k:] * lr * g

    def reverb(self, sec=2.6, tone=4200, seed=5):
        out = np.zeros_like(self.wet)
        for c in range(2):
            ir = np.zeros(self.n)
            k = min(int(sec * SR), self.n)
            ir[:k] = lowpass(rng(seed + c).standard_normal(k) * np.exp(-np.arange(k) / SR * 6.2 / sec), tone)
            ir /= np.sqrt(np.sum(ir ** 2))
            out[c] = np.fft.irfft(np.fft.rfft(self.wet[c]) * np.fft.rfft(ir), self.n)
        return out

    def echo(self, beats=0.75, fb=0.42, tone=2800):
        """Ping-pong echo of the send bus."""
        d = int(beats * self.beat * SR)
        out = np.zeros_like(self.wet)
        for k in range(1, 6):
            src = lowpass(self.wet, tone / k ** 0.5)
            out += np.roll(src[::-1] if k % 2 else src, d * k, axis=1) * fb ** k
        return out


# ---- voices -------------------------------------------------------------------------------------------------
@lru_cache(None)
def pluck(m, sec=1.2, bright=0.5):
    """Karplus-like string made of decaying harmonics."""
    x, f = t(sec), HZ(m)
    y = np.zeros(len(x))
    for k in range(1, int(min(26, 11000 / f)) + 1):
        y += np.sin(2 * np.pi * f * k * x * (1 + 0.00012 * k * k)) * np.exp(-x * (2.2 + k * (1.7 - bright))) / k ** (1.35 - 0.4 * bright)
    return fade(y * np.minimum(x / 0.003, 1), 0, 0.03)


@lru_cache(None)
def saws(m, sec, cut0, cut1, spread=0.010, attack=0.02, release=0.08, voices=3):
    """Detuned saw stack with a moving low-pass, additive so it never aliases."""
    x, f = t(sec), HZ(m)
    u = x / sec
    cut = cut1 + (cut0 - cut1) * np.exp(-u * 4)
    y = np.zeros(len(x))
    r = rng(int(m * 7))
    for v in range(voices):
        fv = f * (1 + spread * (v - (voices - 1) / 2) / max(voices - 1, 1))
        for k in range(1, int(min(30, 9000 / fv)) + 1):
            y += np.sin(2 * np.pi * fv * k * x + r.random() * 6.28) / k / (1 + (fv * k / cut) ** 4)
    a = np.minimum(x / attack, 1) * np.minimum((sec - x) / release, 1)
    return y * np.clip(a, 0, 1) / voices


@lru_cache(None)
def keys(m, sec):
    """Soft electric piano."""
    x, f = t(sec), HZ(m)
    mod = np.sin(2 * np.pi * f * 2 * x) * np.exp(-x * 5) * 0.8 + np.sin(2 * np.pi * f * 14 * x) * np.exp(-x * 18) * 0.12
    return fade(np.sin(2 * np.pi * f * x + mod) * np.exp(-x * 1.5) * (1 + 0.12 * np.sin(2 * np.pi * 4.6 * x)), 0.004, 0.06)


@lru_cache(None)
def bass(m, sec, grit=0.25):
    x, f = t(sec), HZ(m)
    y = np.sin(2 * np.pi * f * x) + grit * np.sin(4 * np.pi * f * x) + grit * 0.5 * np.sin(6 * np.pi * f * x)
    return fade(soft(y, 1.4) * np.exp(-x * 1.1), 0.006, 0.04)


@lru_cache(None)
def lead(m, sec, vib=0.006):
    x, f = t(sec), HZ(m)
    ph = 2 * np.pi * f * np.cumsum(1 + vib * np.sin(2 * np.pi * 5.2 * x) * np.minimum(x / 0.3, 1)) / SR
    y = np.sin(ph) + 0.33 * np.sin(3 * ph) + 0.14 * np.sin(5 * ph) + 0.4 * np.sin(2 * ph)
    return fade(y * np.exp(-x * 0.9), 0.012, 0.08)


@lru_cache(None)
def kick(punch=1.0):
    return fade(sweep(170 * punch, 46, 0.34, 11) * env(int(0.34 * SR), 0.001, 0.12) + highpass(noise(0.34, 80), 1500) * env(int(0.34 * SR), 0.0005, 0.004) * 0.4, 0, 0.02)


@lru_cache(None)
def snare(tone=190, sec=0.24, dirt=1.0):
    n = int(sec * SR)
    return fade(np.sin(2 * np.pi * tone * t(sec)) * env(n, 0.001, 0.05) * 0.7 + band(noise(sec, 81), 900, 8000, 1) * env(n, 0.001, 0.075) * dirt, 0, 0.02)


@lru_cache(None)
def clap():
    x = band(noise(0.25, 82), 900, 5200, 1)
    e = sum(np.roll(env(len(x), 0.0005, 0.008), int(d * SR)) * (np.arange(len(x)) >= int(d * SR)) for d in (0, 0.011, 0.023)) + env(len(x), 0.026, 0.07) * 0.7
    return fade(x * e, 0, 0.02)


@lru_cache(None)
def hat(sec=0.06, seed=83):
    n = int(sec * SR)
    return fade(highpass(noise(sec, seed), 7000, 2) * env(n, 0.0005, sec * 0.3), 0, 0.005)


@lru_cache(None)
def shaker(seed=84):
    n = int(0.09 * SR)
    return fade(band(noise(0.09, seed), 4000, 10000, 1) * np.sin(np.pi * np.arange(n) / n) ** 2, 0, 0)


@lru_cache(None)
def riser(sec, seed=85):
    n = int(sec * SR)
    return whitesweep(sec, seed) * (np.arange(n) / n) ** 2


def whitesweep(sec, seed):
    x = noise(sec, seed)
    u = np.arange(len(x)) / len(x)
    return sum(peaks(x, [(c, c * 0.25, 1)]) * np.exp(-((u - i / 7) / 0.18) ** 2) for i, c in enumerate(np.geomspace(500, 7000, 8)))


def pump(n, beat, depth=0.55, rel=0.55):
    """Side-chain style ducking on every beat."""
    p = (np.arange(n) / SR / beat) % 1.0
    return 1 - depth * np.exp(-p / rel * 4)


def master(x, level=0.17, drive=1.3):
    x = x - x.mean(1, keepdims=True)
    # small speakers first: a little less sub, a little more air
    x = shape(x, lambda f: (0.60 + 0.40 / (1 + (110 / np.maximum(f, 1)) ** 4)) * (1 + 0.55 / (1 + (2400 / np.maximum(f, 1)) ** 2)) * (f > 30))
    x = x / np.sqrt(np.mean(x ** 2)) * level
    return np.clip(soft(x * 1.0, drive) if drive else x, -0.97, 0.97)


# ---- tracks -------------------------------------------------------------------------------------------------
def first_chair():
    """Free ride: warm, sunny, 96 bpm. D major 7ths, plucked guitar, soft drums."""
    bpm, bars = 96, 16
    chords = [(50, (57, 61, 66, 69)), (47, (57, 62, 66, 69)), (43, (59, 62, 66, 69)), (45, (55, 61, 64, 69))]
    tune = [(0, 78, 1), (1, 76, .5), (1.5, 74, 1), (3, 73, .5), (3.5, 74, 1.5), (5.5, 69, .5), (6, 71, 1), (7, 74, 1),
            (8, 78, 1), (9, 81, .5), (9.5, 78, 1), (11, 76, .5), (11.5, 74, 1.5), (13, 73, 1), (14, 69, 1), (15, 71, 1)]
    a, b = Track(bpm, bars), Track(bpm, bars)
    r = rng(1)
    for bar in range(bars):
        root, ch = chords[bar % 4]
        o = bar * 4
        for trk, g in ((a, 0.55), (b, 0.8)):
            for i, m in enumerate(ch):
                trk.add(o, saws(m, 4 * trk.beat + 0.3, 900, 620, 0.012, 0.35, 0.5), 0.085 * g, (i - 1.5) * 0.4, 0.5)
        pat = [0, 2, 1, 3, 2, 1, 3, 2]
        for i in range(8):
            m = ch[pat[(i + bar) % 8] % 4] + (12 if i in (3, 6) else 0)
            sw = 0.04 if i % 2 else 0
            a.add(o + i * 0.5 + sw, pluck(m, 1.3, 0.55), 0.14 * (1.0 if i % 2 == 0 else 0.7), -0.35 if i % 2 else 0.35, 0.35)
            b.add(o + i * 0.5 + sw, pluck(m + 12, 1.5, 0.35), 0.075, -0.5 if i % 2 else 0.5, 0.9)
        for p, d in ((0, 1.4), (1.5, 0.45), (2.5, 1.2)):
            a.add(o + p, bass(root - 12 if root > 45 else root, d * a.beat, 0.22), 0.34)
        b.add(o, bass(root, 3.5 * b.beat, 0.05), 0.16)
        for p in (0, 2.5) + ((3.75,) if bar % 4 == 3 else ()):
            a.add(o + p, kick(0.9), 0.62)
        for p in (1, 3):
            a.add(o + p, snare(200, 0.22, 0.9), 0.30, 0, 0.12)
        for i in range(8):
            a.add(o + i * 0.5 + (0.04 if i % 2 else 0), hat(0.05, 83 + i), 0.10 * (1 if i % 2 else 0.6) * r.uniform(0.8, 1.1), 0.2)
            a.add(o + i * 0.5 + 0.25, shaker(90 + i), 0.05, -0.3)
    for rep, oct in ((4, 0), (8, 0), (12, 0)):
        for p, m, d in tune:
            if rep == 8 and p >= 8:
                continue
            a.add(rep * 4 + p, keys(m + oct, d * a.beat + 0.5), 0.12, 0.1, 0.45)
            b.add(rep * 4 + p, keys(m + oct, d * b.beat + 0.9), 0.07, -0.1, 0.9)
    full = a.dry + a.reverb(2.2) * 0.34 + a.echo(0.75, 0.4) * 0.22
    air = b.dry + b.reverb(3.4) * 0.8 + b.echo(0.75, 0.5) * 0.45
    return master(full), master(air, 0.12, 1.1)


def send_it():
    """Missions and One Take: 124 bpm, driving, A minor with a big hook."""
    bpm, bars = 124, 16
    chords = [(45, (57, 60, 64)), (41, (57, 60, 65)), (48, (55, 60, 64)), (43, (55, 59, 62))]
    hook = [(0, 76), (.75, 76), (1.5, 74), (2, 72), (2.75, 74), (3.5, 76), (4, 77), (4.75, 76), (5.5, 74), (6, 72), (7, 69),
            (8, 72), (8.75, 72), (9.5, 74), (10, 76), (10.75, 79), (11.5, 76), (12, 74), (12.75, 71), (13.5, 74), (14, 76), (15, 74)]
    a, b = Track(bpm, bars), Track(bpm, bars)
    for bar in range(bars):
        root, ch = chords[bar % 4]
        o = bar * 4
        hi = bar >= 8
        for i in range(16):
            if i % 4 == 0:
                continue
            a.add(o + i * 0.25, bass(root - 12 + (12 if i % 4 == 3 else 0), 0.22 * a.beat, 0.6), 0.27 if i % 2 == 0 else 0.20)
        for p in ((0, .75, 1.5, 2.5, 3.25) if hi else (0, 1.5, 2.5)):
            for i, m in enumerate(ch):
                a.add(o + p, saws(m + 12, 0.34, 4200, 900, 0.016, 0.004, 0.06, 4), 0.085, (i - 1) * 0.7, 0.3)
        for i, m in enumerate(ch + (ch[0] + 12,)):
            a.add(o, saws(m, 4 * a.beat + 0.2, 700, 1100 + 60 * bar, 0.014, 0.2, 0.3), 0.045, (i - 1.5) * 0.4, 0.4)
            b.add(o, saws(m, 4 * b.beat + 0.4, 700, 1500, 0.014, 0.5, 0.5), 0.085, (i - 1.5) * 0.5, 0.6)
        for i in range(8):
            b.add(o + i * 0.5, pluck(ch[i % 3] + 12 + (12 if i % 4 == 3 else 0), 0.9, 0.7), 0.085, 0.6 if i % 2 else -0.6, 0.8)
        for q in range(4):
            a.add(o + q, kick(1.15), 0.66)
            a.add(o + q + 0.5, hat(0.13, 60), 0.15, 0.15)
        for p in (1, 3):
            a.add(o + p, clap(), 0.36, 0, 0.18)
            a.add(o + p, snare(210, 0.2, 0.7), 0.18)
        for i in range(16):
            a.add(o + i * 0.25, hat(0.035, 61 + i % 5), 0.055 * (1.3 if i % 4 == 2 else 0.8), -0.25)
        if bar % 8 == 7:
            for i in range(8):
                a.add(o + 2 + i * 0.25, snare(220 + i * 9, 0.14, 0.8), 0.12 + i * 0.02, 0, 0.2)
            a.add(o + 1, riser(3 * a.beat), 0.16, 0, 0.3)
    for rep in (4, 8, 12):
        for p, m in hook:
            a.add(rep * 4 + p, lead(m, 0.42), 0.085 if rep > 4 else 0.055, 0.12, 0.5)
            if rep == 12:
                a.add(rep * 4 + p, lead(m + 12, 0.35), 0.030, -0.3, 0.6)
    pm = pump(a.n, a.beat)
    full = a.dry * (0.35 + 0.65 * pm) + (a.reverb(1.7) * 0.30 + a.echo(0.75, 0.38) * 0.24) * pm
    air = b.dry + b.reverb(3.0) * 0.7 + b.echo(0.75, 0.5) * 0.4
    return master(full, 0.19, 1.5), master(air, 0.13, 1.1)


def night_shift():
    """Starlight Park and Fang: 108 bpm, neon, F# minor, arpeggios over a slow half-time beat."""
    bpm, bars = 108, 16
    chords = [(42, (57, 61, 66)), (38, (57, 62, 66)), (45, (57, 61, 64)), (40, (56, 59, 64))]
    tune = [(0, 73, 2), (2, 76, 1), (3, 78, 1), (4, 81, 2.5), (6.5, 80, .5), (7, 78, 1), (8, 76, 2), (10, 73, 1), (11, 71, 1), (12, 68, 3), (15, 71, 1)]
    a, b = Track(bpm, bars), Track(bpm, bars)
    for bar in range(bars):
        root, ch = chords[bar % 4]
        o = bar * 4
        seq = [ch[0], ch[1], ch[2], ch[0] + 12, ch[2], ch[1], ch[0] + 12, ch[1] + 12]
        for i in range(16):
            m = seq[i % 8]
            open_ = 1500 + 2200 * (0.5 - 0.5 * np.cos(2 * np.pi * (bar * 16 + i) / (bars * 16)))
            a.add(o + i * 0.25, saws(m + 12, 0.17, open_, 500, 0.01, 0.003, 0.04, 2), 0.10 * (1.2 if i % 4 == 0 else 0.8), 0.5 * np.sin(i * 0.8), 0.45)
            if i % 2 == 0:
                b.add(o + i * 0.25, saws(m + 12, 0.30, 1700, 600, 0.01, 0.01, 0.1, 2), 0.075, 0.6 * np.sin(i * 0.5), 0.9)
        for i, m in enumerate(ch):
            for trk, g in ((a, 0.05), (b, 0.09)):
                trk.add(o, saws(m, 4 * trk.beat + 0.4, 600, 900, 0.018, 0.4, 0.5, 4), g, (i - 1) * 0.7, 0.5)
        for i in range(8):
            a.add(o + i * 0.5, bass(root - (12 if root > 40 else 0), 0.42 * a.beat, 0.5), 0.27 * (1 if i % 2 == 0 else 0.7))
        for p in (0, 1.75, 2.5):
            a.add(o + p, kick(1.0), 0.62)
        a.add(o + 2 if bar % 2 else o + 2, snare(170, 0.34, 1.0), 0.40, 0, 0.55)
        for i in range(8):
            a.add(o + i * 0.5, hat(0.05, 71 + i), 0.09 if i % 2 else 0.05, 0.25)
        if bar % 4 == 3:
            for i, m in enumerate((3, 3.25, 3.5, 3.75)):
                a.add(o + m, snare(130 - i * 12, 0.16, 0.5), 0.2, (i - 1.5) * 0.5, 0.3)
    for rep in (4, 8, 12):
        for p, m, d in tune:
            a.add(rep * 4 + p, lead(m, d * a.beat * 0.95), 0.085, 0.0, 0.7)
            b.add(rep * 4 + p, lead(m, d * b.beat * 0.95), 0.05, 0.0, 1.0)
    full = a.dry + a.reverb(2.6) * 0.42 + a.echo(0.75, 0.45) * 0.28
    air = b.dry + b.reverb(3.6) * 0.8 + b.echo(0.75, 0.5) * 0.4
    return master(full, 0.17, 1.4), master(air, 0.13, 1.1)


TRACKS = {"first_chair": first_chair, "send_it": send_it, "night_shift": night_shift}
